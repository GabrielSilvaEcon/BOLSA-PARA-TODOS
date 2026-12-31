"""TickerCoins (TC): moeda virtual interna do TickerHunters. Módulo sem Streamlit (as telas ficam em tickercoins_app.py).

O que é e o que NÃO é
 · É um crédito de uso DENTRO do app: ganha-se por estudo (e, no futuro, por anúncios recompensados) e gasta-se na Loja Ticker.
 · NÃO é dinheiro, investimento nem valor mobiliário; não tem saque, conversão, transferência entre pessoas nem negociação.
 · É independente do XP da Jornada, da carteira de investimentos e dos pontos do Wallet Game: nenhum desses sistemas é alterado.

Como o saldo é protegido (tudo no servidor)
 · Livro-razão (tabela tc_livro): cada movimentação é uma linha com número de ordem (seq) por conta e o saldo depois dela. O saldo é a
   última linha; nunca vem do navegador e nunca fica só em st.session_state.
 · Idempotência: cada lançamento tem uma `chave` única ("rec:licao:L1", "compra:<req>"). Repetir o pedido devolve o lançamento já feito.
 · Concorrência: índice único (conta_id, seq). Dois pedidos simultâneos tentam o mesmo seq; o segundo falha, relê o saldo e tenta de
   novo, então um débito nunca passa do saldo. Funciona igual no SQLite e no Supabase (REST), sem depender de transação SQL.
 · Saldo negativo é impossível: o débito confere o saldo antes e a corrida é resolvida pelo seq.
 · Quem pede nunca informa a quantidade: valores vêm da configuração (config_sistema, chave tc_config) ou do catálogo.
Configuração (preços, recompensas, limites, campanhas) em `config()`; o administrador altera pelo painel, sem mexer no código.
"""
from __future__ import annotations

import hashlib
import json
import threading
import time
import uuid
from datetime import datetime, timedelta, timezone

import banco
import loja_catalogo as LC
import permissoes

MOEDA = {"id": "tickercoin", "nome": "TickerCoins", "simbolo": "TC"}
AVISO = ("TickerCoins são créditos de uso dentro do app. Não são dinheiro, investimento nem valor mobiliário, "
         "não podem ser sacadas, transferidas, vendidas ou convertidas em dinheiro.")
MAX_VALOR = 100_000

ESTADOS = ("confirmada", "pendente", "cancelada", "estornada")
ROTULO_ESTADO = {"confirmada": "Confirmada", "pendente": "Pendente de validação", "cancelada": "Cancelada", "estornada": "Estornada"}


class ErroTC(Exception):
    """Erro de regra (mensagem própria para a pessoa)."""


class SaldoInsuficiente(ErroTC):
    pass


# ------------------------------------------------------------------ tempo
def _agora(agora: datetime | None = None) -> datetime:
    return (agora or datetime.now(timezone.utc)).astimezone(timezone.utc)


def _iso(dt: datetime) -> str:
    return dt.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.%f")[:-3] + "Z"


def _de_iso(txt: str | None) -> datetime | None:
    try:
        return datetime.strptime(str(txt)[:19], "%Y-%m-%dT%H:%M:%S").replace(tzinfo=timezone.utc)
    except Exception:
        return None


def inicio_do_dia(agora: datetime | None = None) -> datetime:
    """Meia-noite de Brasília (UTC-3) do dia de `agora`, em UTC."""
    loc = _agora(agora) - timedelta(hours=3)
    return loc.replace(hour=0, minute=0, second=0, microsecond=0) + timedelta(hours=3)


def fim_do_dia(agora: datetime | None = None) -> datetime:
    return inicio_do_dia(agora) + timedelta(days=1)


# ------------------------------------------------------------------ configuração (administrador altera; nada de preço fixo no código)
CFG_PADRAO = {
    # estudo não paga TC (ver recompensar_sessao)
    "recompensas": {
        "licao": {"rotulo": "Concluir uma lição pela primeira vez", "valor": 5, "ativo": False},
        "licao_perfeita": {"rotulo": "Lição sem nenhum erro (primeira vez)", "valor": 2, "ativo": False},
        "revisao": {"rotulo": "Concluir uma revisão de erros (1 por dia)", "valor": 1, "ativo": False},
        "conquista": {"rotulo": "Desbloquear uma conquista da Jornada", "valor": 10, "ativo": False},
        "desafio": {"rotulo": "Concluir um desafio educativo", "valor": 8, "ativo": True},
    },
    "limite_diario_ganhos": 40,                 # teto de TC por dia vindos de atividades (anúncios têm limite próprio)
    "inicio": 100,                              # TC que a conta nova ganha, uma vez, no cofre de boas-vindas
    "anuncios": {"ativo": True, "valor": 2, "limite_dia": 5, "intervalo_min": 10},   # só funciona com o bloco do AdMob (anuncio_admob.BLOCO)
    "mentor": {"gratis_dia": 3},                # análises grátis por dia; depois, só com vídeo (nunca com TC)
    "bau_diario": {"ativo": True, "premios": {"comum": {"valor": 3, "peso": 65}, "raro": {"valor": 6, "peso": 25},
                                              "epico": {"valor": 12, "peso": 9}, "lendario": {"valor": 25, "peso": 1}}},
    "bau_marco": {"ativo": True, "premios": {"comum": 4, "raro": 8, "epico": 15, "lendario": 40}},
    "bau_vitoria": {"ativo": True, "premios": {"comum": 4, "raro": 8, "epico": 15, "lendario": 40}},
    # T$ dos cofres do app antigo. No jogo, o que sai de cada cofre está em baus.PREMIOS.
    "bau_ts": {"ativo": True, "diario": {"comum": 300, "raro": 600, "epico": 1200, "lendario": 2500}, "multiplo_progresso": 10},
    "bau_semanal": {"ativo": True, "premios": {"comum": {"valor": 8, "peso": 55}, "raro": {"valor": 15, "peso": 30},
                                               "epico": {"valor": 30, "peso": 13}, "lendario": {"valor": 60, "peso": 2}}},
    "campanhas": [],                            # [{"id","rotulo","multiplicador","inicio","fim"}] (datas ISO); multiplica recompensas de atividade
    "produtos": {},                             # {produto_id: {"preco","ativo","validade_h"}}: sobrescreve o catálogo
}
_CFG = {"v": None, "t": 0.0}
_LOCK = threading.Lock()


def _mesclar(base: dict, extra: dict) -> dict:
    out = json.loads(json.dumps(base))
    for k, v in (extra or {}).items():
        if isinstance(v, dict) and isinstance(out.get(k), dict) and k != "produtos":
            for k2, v2 in v.items():
                if isinstance(v2, dict) and isinstance(out[k].get(k2), dict):
                    out[k][k2].update(v2)
                else:
                    out[k][k2] = v2
        else:
            out[k] = v
    return out


def config(forcar: bool = False) -> dict:
    """Configuração em vigor (padrão + o que o administrador salvou). Cache curto; falha do banco usa o padrão."""
    if not forcar and _CFG["v"] is not None and time.time() - _CFG["t"] < 30:
        return _CFG["v"]
    salvo = {}
    try:
        salvo = banco.cfg_ler("tc_config") or {}
    except Exception:
        pass
    _CFG["v"], _CFG["t"] = _mesclar(CFG_PADRAO, salvo), time.time()
    return _CFG["v"]


def salvar_config(ator, novo: dict, justificativa: str = "") -> dict:
    """Só administrador (permissão admin.tickercoins). Valida, grava e audita."""
    exigir(ator, "admin.tickercoins")
    cfg = _mesclar(CFG_PADRAO, banco.cfg_ler("tc_config") or {})
    cfg = _mesclar(cfg, novo or {})
    _validar_config(cfg)
    banco.auditar(ator.id, "tc.config", None, {"just": str(justificativa)[:160]}, obrigatorio=True)
    banco.cfg_gravar("tc_config", cfg)
    _CFG["v"] = None
    return cfg


def _validar_config(cfg: dict) -> None:
    for k, r in cfg["recompensas"].items():
        if not isinstance(r.get("valor"), int) or not (0 <= r["valor"] <= 1000):
            raise ErroTC(f"Valor inválido na recompensa “{k}”.")
    if not (0 <= int(cfg["limite_diario_ganhos"]) <= 10_000):
        raise ErroTC("Limite diário inválido.")
    a = cfg["anuncios"]
    if not (0 <= int(a["valor"]) <= 1000 and 0 <= int(a["limite_dia"]) <= 100 and 0 <= int(a["intervalo_min"]) <= 1440):
        raise ErroTC("Valores de anúncio inválidos.")
    m = cfg["mentor"]
    if not 0 <= int(m["gratis_dia"]) <= 100:
        raise ErroTC("Valores do Mentor inválidos.")
    if not (isinstance(cfg["inicio"], int) and 0 <= cfg["inicio"] <= 1000):
        raise ErroTC("TC inicial inválido.")
    b = cfg["bau_diario"]
    for r, o in b["premios"].items():
        if r not in ("comum", "raro", "epico", "lendario") or not (isinstance(o.get("valor"), int) and 0 <= o["valor"] <= 1000
                                                                    and isinstance(o.get("peso"), int) and 0 <= o["peso"] <= 1000):
            raise ErroTC(f"Prêmio do cofre inválido: “{r}”.")
    if b.get("ativo") and sum(int(o["peso"]) for o in b["premios"].values()) <= 0:
        raise ErroTC("O cofre diário precisa de ao menos um prêmio com peso.")
    for r, v in cfg["bau_marco"]["premios"].items():
        if r not in ("comum", "raro", "epico", "lendario") or not (isinstance(v, int) and 0 <= v <= 1000):
            raise ErroTC(f"Prêmio do cofre de marco inválido: “{r}”.")
    bs = cfg["bau_semanal"]
    for r, o in bs["premios"].items():
        if r not in ("comum", "raro", "epico", "lendario") or not (isinstance(o.get("valor"), int) and 0 <= o["valor"] <= 1000
                                                                    and isinstance(o.get("peso"), int) and 0 <= o["peso"] <= 1000):
            raise ErroTC(f"Prêmio do cofre semanal inválido: “{r}”.")
    if bs.get("ativo") and sum(int(o["peso"]) for o in bs["premios"].values()) <= 0:
        raise ErroTC("O cofre semanal precisa de ao menos um prêmio com peso.")
    for pid, o in cfg["produtos"].items():
        if "preco" in o and not (isinstance(o["preco"], int) and 0 <= o["preco"] <= MAX_VALOR):
            raise ErroTC(f"Preço inválido em “{pid}”.")


def exigir(ator, permissao: str) -> None:
    if not ator or not permissoes.tem(getattr(ator, "papel", None), permissao):
        raise banco.SemPermissao("Sem permissão para esta operação.")


# ------------------------------------------------------------------ disponibilidade do banco
_DISP = {"ok": None, "t": 0.0}


def disponivel() -> tuple[bool, str]:
    """(ok, motivo). No Supabase as tabelas tc_* precisam ter sido criadas com o script SQL (Administração > Banco)."""
    if _DISP["ok"] is not None and time.time() - _DISP["t"] < 60:
        return _DISP["ok"]
    try:
        banco.pronto()
        banco._contar("tc_livro", {"id": "-"})
        banco._contar("tc_compras", {"id": "-"})
        res = (True, "")
    except Exception:
        res = (False, "As tabelas do TickerCoins ainda não existem no banco. O administrador precisa rodar o script SQL atualizado.")
    _DISP["ok"], _DISP["t"] = res, time.time()
    return res


# ------------------------------------------------------------------ livro-razão
def _ultimo(conta_id: str) -> tuple[int, int]:
    r = banco._selecionar("tc_livro", {"conta_id": conta_id}, ["seq", "saldo_apos"], ordem="seq", desc=True, limite=1)
    return (int(r[0]["seq"]), int(r[0]["saldo_apos"])) if r else (0, 0)


SALDO_INFINITO = 9_999_999                  # o que a tela mostra para quem tem TC infinito (o livro guarda o saldo de verdade)


def infinito(conta_id: str) -> bool:
    """TC infinito: só a conta de administrador. A lista guardada só escolhe quem conferir; o papel é lido no banco nesta hora."""
    import contas
    if not conta_id or conta_id not in contas.admins():
        return False
    c = banco.sis_conta_por_id(conta_id)
    return bool(c) and c.get("status") == "ativa" and contas.papel_da_conta(c) == "admin"


def saldo_real(conta_id: str) -> int:
    """Saldo do livro (última linha). Conta sem lançamentos = 0 (a carteira nasce sozinha no primeiro lançamento)."""
    return _ultimo(conta_id)[1] if conta_id else 0


def saldo(conta_id: str) -> int:
    """Saldo que a pessoa vê e pode gastar."""
    return SALDO_INFINITO if infinito(conta_id) else saldo_real(conta_id)


def _por_chave(chave: str) -> dict | None:
    r = banco._selecionar("tc_livro", {"chave": chave}, None, limite=1)
    return _tratar(r[0]) if r else None


def _tratar(r: dict) -> dict:
    r = dict(r)
    r["dados"] = banco._de_js(r.get("dados")) if r.get("dados") is not None else {}
    return r


def _valor_ok(v) -> int:
    if isinstance(v, bool) or not isinstance(v, int) or v <= 0 or v > MAX_VALOR:
        raise ErroTC("Valor inválido.")
    return v


def _lancar(conta_id: str, tipo: str, delta: int, estado: str, origem: str, descricao: str, chave: str,
            ref: str = "", dados: dict | None = None, exige_saldo: bool = False, agora: datetime | None = None) -> dict:
    """Grava uma linha do livro. Devolve a linha (com "duplicado": True se a chave já existia: nada foi lançado de novo)."""
    if not conta_id or not chave:
        raise ErroTC("Conta ou chave ausente.")
    for _ in range(8):
        antigo = _por_chave(chave)
        if antigo:
            antigo["duplicado"] = True
            return antigo
        seq, sal = _ultimo(conta_id)
        novo = sal + delta
        if exige_saldo and novo < 0:
            raise SaldoInsuficiente(f"Saldo insuficiente: você tem {sal} TC e precisa de {-delta}.")
        linha = {"id": uuid.uuid4().hex, "conta_id": conta_id, "seq": seq + 1, "delta": int(delta), "saldo_apos": novo, "tipo": tipo,
                 "estado": estado, "origem": str(origem)[:60], "descricao": str(descricao)[:200], "chave": str(chave)[:120],
                 "ref": str(ref)[:120], "criado_em": _iso(_agora(agora)), "dados": banco._js(dados or {})}
        try:
            banco._inserir("tc_livro", linha)
            linha["dados"] = dados or {}
            linha["duplicado"] = False
            return linha
        except banco.Duplicado:
            continue                      # outro pedido ocupou este seq (ou esta chave): relê e tenta de novo
    raise ErroTC("O saldo está sendo atualizado por outro pedido. Tente de novo.")


def creditar(conta_id: str, valor: int, origem: str, descricao: str, chave: str, ref: str = "", dados: dict | None = None,
             agora: datetime | None = None) -> dict:
    return _lancar(conta_id, "credito", _valor_ok(valor), "confirmada", origem, descricao, chave, ref, dados, agora=agora)


def debitar(conta_id: str, valor: int, origem: str, descricao: str, chave: str, ref: str = "", dados: dict | None = None,
            agora: datetime | None = None) -> dict:
    """Gasta moedas. Administrador (TC infinito) não gasta: a linha fica no livro com valor zero e o preço em `dados`, para auditoria.
    Reembolso da loja do celular sai do saldo de verdade, para todos."""
    _valor_ok(valor)
    if origem != "reembolso" and infinito(conta_id):
        return _lancar(conta_id, "debito", 0, "confirmada", origem, f"{descricao} (administrador, sem custo)", chave, ref, {**(dados or {}), "sem_custo": valor}, agora=agora)
    return _lancar(conta_id, "debito", -_valor_ok(valor), "confirmada", origem, descricao, chave, ref, dados, exige_saldo=True, agora=agora)


def estornar(conta_id: str, chave_original: str, motivo: str, agora: datetime | None = None) -> dict:
    """Desfaz um DÉBITO (devolve as moedas). Idempotente. Estornar um crédito é recusado se deixaria o saldo negativo."""
    o = _por_chave(chave_original)
    if not o or o["conta_id"] != conta_id:
        raise ErroTC("Lançamento não encontrado.")
    if o["tipo"] not in ("debito", "credito") or o["estado"] not in ("confirmada", "estornada"):
        raise ErroTC("Este lançamento não pode ser estornado.")
    chave = f"estorno:{chave_original}"
    delta = -int(o["delta"])
    linha = _lancar(conta_id, "estorno", delta, "confirmada", "estorno", f"Estorno: {motivo}"[:200], chave, chave_original,
                    exige_saldo=delta < 0, agora=agora)
    if o["estado"] == "confirmada":
        banco._atualizar("tc_livro", {"id": o["id"]}, {"estado": "estornada"})
    return linha


EXTRATO_LOJA = 60                           # linhas do extrato que a Loja lê


def historico(conta_id: str, limite: int = 100) -> list[dict]:
    if not conta_id:
        return []
    return [_tratar(r) for r in banco._selecionar("tc_livro", {"conta_id": conta_id}, None, ordem="seq", desc=True, limite=limite)]


def conferir_saldo(conta_id: str) -> dict:
    """Recalcula o saldo somando o livro inteiro e compara com a última linha (auditoria de integridade)."""
    linhas = banco._selecionar("tc_livro", {"conta_id": conta_id}, ["seq", "delta", "saldo_apos"], ordem="seq", limite=100_000)
    soma = sum(int(x["delta"]) for x in linhas)
    ultimo = int(linhas[-1]["saldo_apos"]) if linhas else 0
    corrente, ok = 0, True
    for x in linhas:
        corrente += int(x["delta"])
        ok = ok and corrente == int(x["saldo_apos"])
    return {"ok": ok and soma == ultimo and soma >= 0, "soma": soma, "ultimo": ultimo, "linhas": len(linhas)}


def totais(conta_id: str) -> dict:
    """Total recebido e total usado (só lançamentos confirmados)."""
    rec = uso = 0
    for x in banco._selecionar("tc_livro", {"conta_id": conta_id}, ["delta", "tipo", "estado"], limite=100_000):
        if x["estado"] == "pendente" or x["tipo"] == "pendente":
            continue
        d = int(x["delta"])
        if d > 0:
            rec += d
        else:
            uso += -d
    return {"recebido": rec, "usado": uso}


# ------------------------------------------------------------------ recompensas por atividade
def _multiplicador(agora: datetime) -> tuple[int, str]:
    m, rot = 1, ""
    for c in config().get("campanhas") or []:
        ini, fim = _de_iso(c.get("inicio")), _de_iso(c.get("fim"))
        if ini and fim and ini <= agora < fim and int(c.get("multiplicador", 1)) > m:
            m, rot = int(c["multiplicador"]), str(c.get("rotulo", "Campanha"))
    return m, rot


def ganhos_hoje(conta_id: str, agora: datetime | None = None) -> int:
    """TC recebidos hoje por ATIVIDADES (o teto diário vale para eles; ajustes do administrador e estornos não contam)."""
    ini = _iso(inicio_do_dia(agora))
    rows = banco._selecionar("tc_livro", {"conta_id": conta_id, "criado_em": ("gte", ini), "origem": ("comeca", "atividade")},
                             ["delta", "tipo"], limite=500)
    return sum(int(r["delta"]) for r in rows if r["tipo"] == "credito")


def recompensar(conta_id: str, evento: str, ref: str, descricao: str = "", agora: datetime | None = None) -> dict | None:
    """Credita a recompensa de um evento CONCLUÍDO. `ref` identifica o fato (id da lição, da conquista, data da revisão): mesma
    ref = mesma recompensa, uma vez só (atualizar a página ou repetir o pedido não duplica). Devolve None se não houve crédito
    novo (desligada, já paga, teto do dia atingido); caso contrário a linha do livro."""
    if not conta_id:
        return None
    cfg = config()
    r = cfg["recompensas"].get(evento)
    if not r or not r.get("ativo") or int(r.get("valor", 0)) <= 0:
        return None
    agora = _agora(agora)
    chave = f"rec:{evento}:{ref}"
    if _por_chave(chave):
        return None
    mult, camp = _multiplicador(agora)
    valor = int(r["valor"]) * mult
    resta = int(cfg["limite_diario_ganhos"]) - ganhos_hoje(conta_id, agora)
    if resta <= 0:
        return None
    valor = min(valor, resta)
    desc = descricao or r["rotulo"]
    if camp:
        desc += f" ({camp}: x{mult})"
    linha = creditar(conta_id, valor, f"atividade:{evento}", desc, chave, str(ref), agora=agora)
    return None if linha.get("duplicado") else linha


# ------------------------------------------------------------------ Baú diário (1 por dia; o servidor sorteia e credita)
def _dia_bau(agora: datetime | None = None) -> str:
    return _iso(inicio_do_dia(agora))[:10]


def _sortear_bau(conta_id: str, dia: str, premios: dict) -> str:
    """Sorteio determinístico por conta+dia (repetir ou recarregar o pedido nunca muda o resultado). Devolve a raridade."""
    itens = [(r, int(o["peso"])) for r, o in premios.items() if int(o.get("peso", 0)) > 0]
    total = sum(p for _r, p in itens)
    n = int(hashlib.sha256(f"bau:{conta_id}:{dia}".encode()).hexdigest(), 16) % total
    for r, p in itens:
        if n < p:
            return r
        n -= p
    return itens[-1][0]


def bau_diario(conta_id: str, agora: datetime | None = None) -> dict:
    """{"ativo", "aberto", "raridade", "valor"}: raridade/valor só existem depois de aberto (o prêmio não é revelado antes)."""
    b = config().get("bau_diario") or {}
    out = {"ativo": bool(b.get("ativo")) and bool(conta_id), "aberto": False, "raridade": None, "valor": 0}
    if not out["ativo"]:
        return out
    linha = _por_chave(f"bau:{conta_id}:{_dia_bau(agora)}")
    if linha:
        out.update(aberto=True, raridade=(linha.get("dados") or {}).get("raridade"), valor=int(linha["delta"]))
    return out


def ts_ativo() -> bool:
    """Cofres pagam T$ + item de avatar (em vez de TC)?"""
    return bool((config().get("bau_ts") or {}).get("ativo"))


def ts_do_bau(raridade: str, progresso: bool = False) -> float:
    """T$ que um cofre desta raridade dá (os de progresso, semanal e marco, valem `multiplo_progresso` vezes o diário)."""
    b = config().get("bau_ts") or {}
    v = float((b.get("diario") or {}).get(raridade) or (b.get("diario") or {}).get("comum") or 0)
    return v * (float(b.get("multiplo_progresso") or 1) if progresso else 1)


def _registrar_bau(conta_id: str, origem: str, descricao: str, chave: str, ref: str, raridade: str, agora) -> dict:
    """Marca o cofre como aberto no livro SEM mexer no saldo de TC (linha de valor zero, tipo "ajuste"): a mesma chave idempotente de
    sempre, então "já abriu hoje" e "não abre duas vezes" continuam valendo. O prêmio (T$ e item) é entregue por quem chamou."""
    return _lancar(conta_id, "ajuste", 0, "confirmada", origem, descricao, chave, ref, {"raridade": raridade, "premio": "ts"}, agora=agora)


def conceder_item(conta_id: str, pid: str, req: str, origem: str = "bau", agora: datetime | None = None) -> dict | None:
    """Entrega um item da Loja de graça (preço 0), uma vez por `req`. Já tem o item: não entrega de novo. Devolve a compra ou None."""
    p = produto(pid)
    if not conta_id or not p:
        return None
    cid = f"c_{req}"
    ja = banco._selecionar("tc_compras", {"id": cid}, None, limite=1)
    if ja:
        return _compra(ja[0])
    if any(c["produto_id"] == pid for c in beneficios_ativos(conta_id, agora)):
        return None
    agora = _agora(agora)
    linha = {"id": cid, "conta_id": conta_id, "produto_id": pid, "preco": 0, "estado": "confirmada", "criado_em": _iso(agora),
             "expira_em": None, "usos_restantes": None, "livro_chave": f"presente:{req}", "dados": banco._js({"nome": p["nome"], "origem": origem})}
    try:
        banco._inserir("tc_compras", linha)
    except banco.Duplicado:
        r = banco._selecionar("tc_compras", {"id": cid}, None, limite=1)
        return _compra(r[0]) if r else None
    return _compra(linha)


_RAR_AVATAR = {"comum": ("comum", "raro", "epico", "lendario"), "raro": ("raro", "comum", "epico", "lendario"),
               "epico": ("epico", "raro", "lendario", "comum"), "lendario": ("lendario", "epico", "raro", "comum")}


def _req_avatar(conta_id: str, ref: str) -> str:
    return "bau_" + hashlib.sha256(f"{conta_id}:{ref}".encode()).hexdigest()[:24]


def _escolher_avatar(novos: list[dict], req: str, raridade: str) -> dict | None:
    """O item deste cofre entre os que a pessoa ainda não tem. Cada par (cofre, item) tem um número fixo e vale o maior: ganhar outros itens
    no caminho não troca o que já estava escolhido."""
    for r in _RAR_AVATAR.get(raridade, _RAR_AVATAR["comum"]):
        grupo = [p for p in novos if p.get("raridade") == r]
        if grupo:
            return max(grupo, key=lambda p: hashlib.sha256(f"{req}:{p['id']}".encode()).hexdigest())
    return max(novos, key=lambda p: hashlib.sha256(f"{req}:{p['id']}".encode()).hexdigest()) if novos else None


def _avatar_novos(tem: set[str]) -> list[dict]:
    return [p for p in LC.ITENS_AVATAR if p["id"] not in tem and (produto(p["id"]) or {}).get("ativo", True)]


def itens_avatar_previstos(conta_id: str, pedidos: list[tuple[str, str, bool]], agora: datetime | None = None, fixos: dict[str, str] | None = None,
                             lidas: list[dict] | None = None) -> dict[str, dict | None]:
    """O item de avatar de cada prêmio de uma lista [(ref, raridade, já entregue)], sem repetir entre eles: {ref: item}. Entregue = o que saiu;
    por entregar = o que vai sair. None = não há item novo (vira T$).
    `fixos` {ref: id}: o que já foi mostrado antes; só muda se a pessoa ganhou o item por outro caminho. `lidas`: os benefícios em vigor, se quem chama já leu."""
    lidas = (beneficios_ativos(conta_id, agora) if conta_id else []) if lidas is None else lidas
    saiu, novos, out = {c["id"]: c["produto_id"] for c in lidas}, _avatar_novos({c["produto_id"] for c in lidas}), {}
    guardado = {ref: it for ref, _r, entregue in pedidos if not entregue for it in novos if it["id"] == (fixos or {}).get(ref)}
    novos = [p for p in novos if p not in guardado.values()]
    for ref, raridade, entregue in pedidos:
        req = _req_avatar(conta_id, ref)
        if entregue or f"c_{req}" in saiu:
            out[ref] = produto(saiu.get(f"c_{req}") or "")
            continue
        out[ref] = it = guardado.get(ref) or _escolher_avatar(novos, req, raridade)
        if it in novos:
            novos.remove(it)
    return out


def item_avatar_do_bau(conta_id: str, ref: str, raridade: str, agora: datetime | None = None, item: dict | None = None) -> dict | None:
    """1 item de avatar que a pessoa ainda não tem, da raridade do cofre (ou a mais próxima), sorteado de forma fixa por cofre.
    Uma vez por cofre (`ref`). `item`: o que já foi mostrado (itens_avatar_previstos). Sem itens novos para dar: None."""
    if not conta_id:
        return None
    req = _req_avatar(conta_id, ref)
    ja = banco._selecionar("tc_compras", {"id": f"c_{req}"}, None, limite=1)
    if ja:
        p = produto(ja[0]["produto_id"]) or {}
        return {"id": p.get("id"), "nome": p.get("nome"), "raridade": p.get("raridade"), "efeito": p.get("efeito"), "previa": None}
    escolhido = item or _escolher_avatar(_avatar_novos({c["produto_id"] for c in beneficios_ativos(conta_id, agora)}), req, raridade)
    if not escolhido or not conceder_item(conta_id, escolhido["id"], req, "bau", agora):
        return None
    return {"id": escolhido["id"], "nome": escolhido["nome"], "raridade": escolhido.get("raridade"), "efeito": escolhido.get("efeito")}


def boas_vindas(conta_id: str) -> dict:
    """O TC da conta nova, uma vez na vida (a chave impede repetir)."""
    return creditar(conta_id, int(config()["inicio"]), "bonus:inicio", "Cofre de boas-vindas", f"inicio:{conta_id}")


def abrir_bau_diario(conta_id: str, agora: datetime | None = None) -> dict:
    """Abre o baú do dia (uma vez só por dia e conta; chave idempotente). Não conta no teto diário de atividades."""
    b = config().get("bau_diario") or {}
    if not conta_id or not b.get("ativo"):
        raise ErroTC("O cofre diário está indisponível.")
    dia = _dia_bau(agora)
    r = _sortear_bau(conta_id, dia, b["premios"])
    valor = int(b["premios"][r]["valor"])
    if valor <= 0:
        raise ErroTC("O cofre diário está indisponível.")
    chave = f"bau:{conta_id}:{dia}"
    if ts_ativo():
        linha = _registrar_bau(conta_id, "bonus:bau_diario", f"Cofre diário ({r})", chave, dia, r, agora)
        rr = (linha.get("dados") or {}).get("raridade") or r
        return {"raridade": rr, "valor": int(linha["delta"]), "ts": ts_do_bau(rr), "novo": not linha.get("duplicado")}
    linha = creditar(conta_id, valor, "bonus:bau_diario", f"Cofre diário ({r})", chave, dia, {"raridade": r}, agora=agora)
    return {"raridade": (linha.get("dados") or {}).get("raridade") or r, "valor": int(linha["delta"]), "novo": not linha.get("duplicado")}


# ------------------------------------------------------------------ Baús por progresso (marcos do passe e semana de ofensiva)
def _bau_valido(el: dict) -> tuple[str, str, str | None]:
    """Valida o pedido (origem, ref, raridade). O cliente nunca manda prêmio: só qual baú quer abrir; o valor vem da configuração."""
    import baus as B
    o, ref, rar = str((el or {}).get("origem")), str((el or {}).get("ref") or ""), (el or {}).get("raridade")
    if o not in B.ORIGENS or not ref or len(ref) > 40:
        raise ErroTC("Cofre inválido.")
    if o in ("marco", "vitoria") and rar not in ("comum", "raro", "epico", "lendario"):
        raise ErroTC("Cofre inválido.")
    return o, ref, rar


def _chave_bau(conta_id: str, o: str, ref: str) -> str:
    return f"bau:{o}:{conta_id}:{ref}"


def baus_status(conta_id: str, elegiveis: list[dict]) -> list[dict]:
    """Cada baú com `aberto` (e o prêmio, só depois de aberto). Baús desligados na configuração não aparecem."""
    cfg = config()
    out = []
    for el in elegiveis or []:
        try:
            o, ref, rar = _bau_valido(el)
        except ErroTC:
            continue
        if not (cfg.get("bau_" + o) or {}).get("ativo"):
            continue
        linha = _por_chave(_chave_bau(conta_id, o, ref)) if conta_id else None
        d = dict(el)
        d.update(aberto=bool(linha), valor=int(linha["delta"]) if linha else 0)
        if linha:
            d["raridade"] = (linha.get("dados") or {}).get("raridade") or rar
        out.append(d)
    return out


def abrir_bau(conta_id: str, el: dict, agora: datetime | None = None) -> dict:
    """Abre um baú por progresso (uma vez por baú; chave idempotente). Não conta no teto diário de atividades."""
    o, ref, rar = _bau_valido(el)
    cfg = config()
    if not conta_id:
        raise ErroTC("Cofre indisponível.")
    if o in ("marco", "vitoria"):
        b = cfg["bau_" + o]
        valor = int(b["premios"][rar])
    else:
        b = cfg["bau_semanal"]
        rar = _sortear_bau(conta_id, "sem:" + ref, b["premios"])
        valor = int(b["premios"][rar]["valor"])
    if not b.get("ativo") or valor <= 0:
        raise ErroTC("Este cofre está indisponível.")
    if ts_ativo():
        linha = _registrar_bau(conta_id, f"bonus:bau_{o}", f"Cofre ({o}) {ref}", _chave_bau(conta_id, o, ref), ref, rar, agora)
        rr = (linha.get("dados") or {}).get("raridade") or rar
        return {"raridade": rr, "valor": int(linha["delta"]), "ts": ts_do_bau(rr, progresso=o != "vitoria"), "novo": not linha.get("duplicado")}
    linha = creditar(conta_id, valor, f"bonus:bau_{o}", f"Cofre ({o}) {ref}", _chave_bau(conta_id, o, ref), ref, {"raridade": rar}, agora=agora)
    return {"raridade": (linha.get("dados") or {}).get("raridade") or rar, "valor": int(linha["delta"]), "novo": not linha.get("duplicado")}


def recompensar_sessao(conta_id: str, resultado: dict, conquistas_novas: list | None = None, agora: datetime | None = None) -> list[dict]:
    """Estudar não paga TickerCoins (só XP): TC é moeda paga. Fica aqui, e não na configuração, para nenhum ajuste salvo religar sem querer."""
    return []


# ------------------------------------------------------------------ anúncios recompensados (estrutura pronta; sem provedor = indisponível)
class ProvedorAnuncio:
    """Adaptador de um provedor de anúncios recompensados (AdMob no Android, outro provedor na web).
    Herde, implemente `configurado` e `verificar` e registre com `registrar_provedor`. Nada aqui simula anúncio."""
    nome = "provedor"

    def configurado(self) -> bool:
        return False

    def verificar(self, payload: dict) -> dict | None:
        """Valida a notificação do provedor (assinatura/SSV). Devolve {"tx": id_único_da_transação, "conta_id": quem assistiu,
        "para": o que o vídeo libera (vazio = TC)}
        se for autêntica e a visualização foi concluída; None se for inválida. NUNCA devolve valor: o valor vem da configuração."""
        return None


PROVEDORES: dict[str, ProvedorAnuncio] = {}


def registrar_provedor(p: ProvedorAnuncio) -> None:
    PROVEDORES[p.nome] = p


def anuncios_status() -> dict:
    """{"disponivel": bool, "motivo": str}. Só fica disponível com a opção ligada pelo administrador E um provedor configurado."""
    a = config()["anuncios"]
    if not any(p.configurado() for p in PROVEDORES.values()):
        return {"disponivel": False, "motivo": "Em preparação: ainda não há provedor de anúncios conectado."}
    if not a.get("ativo"):
        return {"disponivel": False, "motivo": "Anúncios recompensados desativados no momento."}
    return {"disponivel": True, "motivo": ""}


def anuncio_conta(conta_id: str, agora: datetime | None = None, recentes: list[dict] | None = None) -> dict:
    """O que a Loja mostra: {"disponivel", "valor", "limite", "vistos", "espera_s"} (espera_s = quanto falta para o próximo vídeo).
    `recentes` = as últimas EXTRATO_LOJA linhas do extrato, já lidas: se cobrem o dia todo, não precisa consultar o livro de novo."""
    a = config()["anuncios"]
    out = {"disponivel": anuncios_status()["disponivel"], "valor": int(a["valor"]), "limite": int(a["limite_dia"]), "vistos": 0, "espera_s": 0}
    if not out["disponivel"] or not conta_id:
        return out
    agora = _agora(agora)
    ini = inicio_do_dia(agora)
    if recentes is not None and (len(recentes) < EXTRATO_LOJA or _de_iso(recentes[-1]["criado_em"]) < ini):
        rows = [r for r in recentes if str(r["origem"]).startswith("anuncio") and _de_iso(r["criado_em"]) >= ini]
    else:
        rows = banco._selecionar("tc_livro", {"conta_id": conta_id, "criado_em": ("gte", _iso(ini)), "origem": ("comeca", "anuncio")},
                                 ["criado_em"], limite=500)
    out["vistos"] = len(rows)
    ult = max((_de_iso(r["criado_em"]) for r in rows), default=None)
    if ult:
        out["espera_s"] = max(0, int(int(a["intervalo_min"]) * 60 - (agora - ult).total_seconds()))
    return out


def creditar_anuncio(provedor: str, payload: dict, agora: datetime | None = None) -> dict | None:
    """Notificação do provedor. None = inválida (não é dele); {"creditado": bool} nos demais casos. Vídeo com `para` não paga TC: devolve também
    {"para", "email"} para quem chamou entregar (ex.: a consulta ao Mentor). Cada visualização paga uma vez só
    (chave = transação) e até o limite do dia. O intervalo entre vídeos vale para OFERECER o vídeo: quem já assistiu recebe o prometido."""
    p = PROVEDORES.get(provedor)
    v = p.verificar(payload) if p else None
    if not v:
        return None
    cid = v["conta_id"]
    conta = banco._selecionar("contas", {"id": cid}, ["email"], limite=1) if cid else None
    if not conta:
        return {"creditado": False}
    if v.get("para"):
        return {"creditado": False, "para": v["para"], "email": conta[0]["email"]}
    a = anuncio_conta(cid, agora)
    if not a["disponivel"] or a["valor"] <= 0 or a["vistos"] >= a["limite"]:
        return {"creditado": False}
    linha = creditar(cid, a["valor"], f"anuncio:{provedor}", "Vídeo premiado", f"anuncio:{provedor}:{v['tx']}", v["tx"], agora=agora)
    return {"creditado": not linha.get("duplicado")}


# ------------------------------------------------------------------ catálogo da Loja Ticker (só o que o app realmente entrega)
CATEGORIAS = {"ferramentas": "Ferramentas e análises", "educacao": "Educação", "personalizacao": "Personalização", "experiencias": "Experiências e desafios"}

# efeito.kind: "distintivo" (mostrado ao lado do nome), "moldura" (aro do avatar), "bonus_limite" (+N no limite DIÁRIO de um recurso até a meia-noite)
# Pacotes de TC em dinheiro: só a vitrine. A venda não existe ainda (o app mostra "em breve").
PACOTES = [{"tc": 120, "reais": "4,90"}, {"tc": 600, "reais": "19,90"}, {"tc": 1300, "reais": "39,90"}]

CATALOGO = [
    {"id": "dist_cacador", "categoria": "personalizacao", "nome": "Distintivo Caçador", "descricao": "Um alvo ao lado do seu nome.",
     "icone": "alvo", "cor": "#8B6CFF", "preco": 30, "validade_h": None, "efeito": {"kind": "distintivo", "emoji": "🎯"}},
    {"id": "dist_estudioso", "categoria": "personalizacao", "nome": "Distintivo Estudioso", "descricao": "Um livro ao lado do seu nome.",
     "icone": "livro", "cor": "#2BA7C9", "preco": 30, "validade_h": None, "efeito": {"kind": "distintivo", "emoji": "📚"}},
    {"id": "dist_touro", "categoria": "personalizacao", "nome": "Distintivo Touro", "descricao": "Um touro ao lado do seu nome.",
     "icone": "grafico", "cor": "#3DDC97", "preco": 45, "validade_h": None, "efeito": {"kind": "distintivo", "emoji": "🐂"}},
    {"id": "dist_foguete", "categoria": "personalizacao", "nome": "Distintivo Foguete", "descricao": "Um foguete ao lado do seu nome.",
     "icone": "raio", "cor": "#FF9B3D", "preco": 60, "validade_h": None, "efeito": {"kind": "distintivo", "emoji": "🚀"}},
    {"id": "mold_ouro", "categoria": "personalizacao", "nome": "Moldura Ouro", "descricao": "Aro dourado no seu avatar.",
     "icone": "estrela", "cor": "#F2B84B", "preco": 80, "validade_h": None, "efeito": {"kind": "moldura", "cor": "#F2B84B"}},
    {"id": "mold_esmeralda", "categoria": "personalizacao", "nome": "Moldura Esmeralda", "descricao": "Aro verde no seu avatar.",
     "icone": "escudo", "cor": "#3DDC97", "preco": 60, "validade_h": None, "efeito": {"kind": "moldura", "cor": "#3DDC97"}},
    {"id": "mold_neon", "categoria": "personalizacao", "nome": "Moldura Neon", "descricao": "Aro roxo brilhante no seu avatar.",
     "icone": "raio", "cor": "#B02FC8", "preco": 70, "validade_h": None, "efeito": {"kind": "moldura", "cor": "#B02FC8"}},
    {"id": "ext_noticias", "categoria": "ferramentas", "nome": "+10 atualizações de notícias hoje",
     "descricao": "Mais 10 atualizações manuais da Central de notícias até a meia-noite.", "icone": "livro", "cor": "#6E8BFF", "preco": 8,
     "validade_h": "meia_noite", "efeito": {"kind": "bonus_limite", "recurso": "noticias_atualizar", "extra": 10}, "planos_excluidos": ["premium"]},
    {"id": "ext_ia", "categoria": "ferramentas", "nome": "+10 mensagens ao assistente hoje",
     "descricao": "Mais 10 mensagens ao assistente de IA até a meia-noite.", "icone": "lupa", "cor": "#FF6B8A", "preco": 12,
     "validade_h": "meia_noite", "efeito": {"kind": "bonus_limite", "recurso": "ia_mensagens", "extra": 10}, "planos_excluidos": ["premium"]},
    {"id": "ext_resumos", "categoria": "ferramentas", "nome": "+10 resumos com IA hoje",
     "descricao": "Mais 10 resumos de ativos com IA até a meia-noite.", "icone": "balanca", "cor": "#FF9B3D", "preco": 12,
     "validade_h": "meia_noite", "efeito": {"kind": "bonus_limite", "recurso": "ia_resumos", "extra": 10}, "planos_excluidos": ["premium"]},
]
# Categorias sem conteúdo real hoje: aparecem como "em preparação", sem preço nem botão de compra (nada é vendido sem ser entregue).
EM_PREPARACAO = {
    "educacao": "Aulas e materiais exclusivos: ainda não há conteúdo exclusivo para desbloquear.",
    "experiencias": "Desafios e experiências extras: ainda não existem desafios adicionais que possam ser liberados sem afetar a classificação do jogo.",
}
for _p in CATALOGO:                                        # itens antigos: raridade "comum" (preços 30 a 80)
    _p.setdefault("raridade", "comum")
CATALOGO += LC.TODOS                                       # itens cosméticos novos vivem em loja_catalogo.py (um lugar só)
_POR_ID = {p["id"]: p for p in CATALOGO}


def produto(pid: str) -> dict | None:
    """Produto com as configurações do administrador (preço, ativo, validade) aplicadas."""
    base = _POR_ID.get(pid)
    if not base:
        return None
    o = (config().get("produtos") or {}).get(pid) or {}
    p = dict(base)
    p["preco"] = int(o.get("preco", base["preco"]))
    p["ativo"] = bool(o.get("ativo", True))
    if "validade_h" in o:
        p["validade_h"] = o["validade_h"]
    return p


def produtos(categoria: str | None = None, so_ativos: bool = True) -> list[dict]:
    out = [produto(p["id"]) for p in CATALOGO if not categoria or p["categoria"] == categoria]
    return [p for p in out if p and (p["ativo"] or not so_ativos)]


def _expira_em(p: dict, agora: datetime) -> str | None:
    v = p.get("validade_h")
    if v is None:
        return None
    if v == "meia_noite":
        return _iso(fim_do_dia(agora))
    return _iso(agora + timedelta(hours=int(v)))


# ------------------------------------------------------------------ compras e benefícios
def _compra(r: dict) -> dict:
    r = dict(r)
    r["dados"] = banco._de_js(r.get("dados")) if r.get("dados") is not None else {}
    return r


def compras(conta_id: str, limite: int = 200) -> list[dict]:
    if not conta_id:
        return []
    return [_compra(r) for r in banco._selecionar("tc_compras", {"conta_id": conta_id}, None, ordem="criado_em", desc=True, limite=limite)]


def _vigente(c: dict, agora: datetime) -> bool:
    """Benefício em vigor? A validade é conferida aqui, no servidor, a cada leitura: vencido deixa de valer sozinho."""
    if c["estado"] != "confirmada":
        return False
    exp = _de_iso(c.get("expira_em"))
    return exp is None or agora < exp


def vigentes(lista: list[dict], agora: datetime | None = None) -> list[dict]:
    """Dos pedidos já lidos (`compras`), os que estão em vigor agora. Permite ler a lista UMA vez e reaproveitá-la."""
    agora = _agora(agora)
    return [c for c in lista if _vigente(c, agora)]


def beneficios_ativos(conta_id: str, agora: datetime | None = None) -> list[dict]:
    return vigentes(compras(conta_id), agora)


def pode_comprar(conta_id: str, pid: str, plano: str = "gratuito", agora: datetime | None = None, ativos_ja_lidos: list[dict] | None = None) -> tuple[bool, str]:
    """(ok, motivo). Confere disponibilidade, plano (sem cobrar por algo que o plano já cobre) e duplicidade.
    `ativos_ja_lidos`: benefícios em vigor que o chamador acabou de ler (a Loja confere vários produtos de uma vez, e antes relia o banco duas vezes por produto)."""
    p = produto(pid)
    if not p or not p["ativo"]:
        return False, "Produto indisponível."
    if p.get("so_liga"):
        import personagem as PG
        return False, f"Este item não se compra: {PG.como_ganha_liga(p['so_liga'])} para ganhar."
    if p.get("so_em"):
        return False, f"Este item não se vende sozinho: {p['so_em']['como']}."
    todos = ativos_ja_lidos if ativos_ja_lidos is not None else beneficios_ativos(conta_id, agora)
    if not LC.na_janela(p, _agora(agora).date()) and not any(c["produto_id"] == pid for c in todos):
        return False, f"Item de temporada: só pode ser comprado em {LC.texto_janela(p)}."
    if plano in (p.get("planos_excluidos") or []):
        return False, "Seu plano já inclui este recurso em volume maior: não precisa gastar moedas."
    ativos = [c for c in todos if c["produto_id"] == pid]
    if ativos:
        return False, "Você já tem este benefício ativo." if p["validade_h"] is not None else "Você já tem este item."
    return True, ""


def comprar(conta_id: str, pid: str, req_id: str, plano: str = "gratuito", agora: datetime | None = None) -> dict:
    """Compra com débito seguro e entrega. `req_id` (gerado uma vez por confirmação) torna o pedido idempotente: clicar duas vezes
    não cobra duas vezes. Se a entrega falhar, as moedas voltam. Devolve {"ok", "erro", "compra", "duplicada"}."""
    agora = _agora(agora)
    if not conta_id or not req_id:
        return {"ok": False, "erro": "Faça login para comprar."}
    cid = f"c_{req_id}"
    ja = banco._selecionar("tc_compras", {"id": cid}, None, limite=1)
    if ja:
        return {"ok": True, "compra": _compra(ja[0]), "duplicada": True}
    ok, motivo = pode_comprar(conta_id, pid, plano, agora)
    if not ok:
        return {"ok": False, "erro": motivo}
    p = produto(pid)
    chave = f"compra:{req_id}"
    try:
        deb = debitar(conta_id, p["preco"], "loja", f"Compra: {p['nome']}", chave, pid, {"produto": pid}, agora=agora)
    except SaldoInsuficiente as e:
        return {"ok": False, "erro": str(e)}
    except ErroTC as e:
        return {"ok": False, "erro": str(e)}
    linha = {"id": cid, "conta_id": conta_id, "produto_id": pid, "preco": -int(deb["delta"]), "estado": "confirmada", "criado_em": _iso(agora),
             "expira_em": _expira_em(p, agora), "usos_restantes": None, "livro_chave": chave, "dados": banco._js({"nome": p["nome"]})}
    try:
        banco._inserir("tc_compras", linha)
    except banco.Duplicado:
        return {"ok": True, "compra": _compra(banco._selecionar("tc_compras", {"id": cid}, None, limite=1)[0]), "duplicada": True}
    except Exception as e:                                    # falha na entrega: as moedas voltam (estorno idempotente)
        try:
            estornar(conta_id, chave, "falha na entrega do benefício", agora)
        except Exception:
            banco.registrar_erro("tickercoins.estorno", e)
        return {"ok": False, "erro": "Não foi possível entregar o benefício. Suas moedas foram devolvidas."}
    return {"ok": True, "compra": _compra(linha), "duplicada": bool(deb.get("duplicado"))}


def comprar_combo(conta_id: str, combo_id: str, req_id: str, agora: datetime | None = None) -> dict:
    """Compra de uma vez o que falta de um combo: um só débito e todos os itens (ou nenhum). Repetir o mesmo pedido não cobra de novo."""
    agora = _agora(agora)
    c = LC.combo(combo_id)
    if not conta_id or not req_id or not c:
        return {"ok": False, "erro": "Combo indisponível."}
    chave = f"combo:{conta_id}:{req_id}"[:120]
    if banco._selecionar("tc_compras", {"livro_chave": chave}, None, limite=1):
        return {"ok": True, "duplicada": True}
    p = LC.preco_combo(c, {b["produto_id"] for b in beneficios_ativos(conta_id, agora)})
    if not p["faltam"]:
        return {"ok": False, "erro": "Você já tem tudo deste combo."}
    try:
        deb = debitar(conta_id, p["preco"], "loja", f"Compra: Combo {c['nome']}", chave, combo_id, {"itens": p["faltam"]}, agora=agora)
    except ErroTC as e:
        return {"ok": False, "erro": str(e)}
    if deb.get("estado") == "estornada" or deb.get("ref") != combo_id:        # pedido antigo que já foi desfeito: não entrega de graça
        return {"ok": False, "erro": "Este pedido foi cancelado. Tente de novo."}
    itens = (deb.get("dados") or {}).get("itens") or p["faltam"]              # numa repetição, vale o que foi pago
    # o id sai do pedido e do item: dois pedidos iguais ao mesmo tempo não entregam duas vezes
    linhas = [{"id": "cb_" + hashlib.sha256(f"{chave}:{i}".encode()).hexdigest()[:32], "conta_id": conta_id, "produto_id": i, "preco": round(-int(deb["delta"]) * produto(i)["preco"] / sum(produto(x)["preco"] for x in itens)),
               "estado": "confirmada", "criado_em": _iso(agora), "expira_em": None, "usos_restantes": None, "livro_chave": chave,
               "dados": banco._js({"nome": produto(i)["nome"], "combo": combo_id})} for i in itens]
    try:
        banco._inserir_todas("tc_compras", linhas)
    except banco.Duplicado:
        return {"ok": True, "duplicada": True}
    except Exception as e:                                    # falha na entrega: as moedas voltam (estorno idempotente)
        banco.registrar_erro("tickercoins.combo", e)
        try:
            estornar(conta_id, chave, "falha na entrega do combo", agora)
        except Exception as e2:
            banco.registrar_erro("tickercoins.estorno", e2)
        return {"ok": False, "erro": "Não foi possível entregar o combo. Suas moedas foram devolvidas."}
    return {"ok": True, "itens": itens, "duplicada": bool(deb.get("duplicado"))}


def estornar_compra(ator, compra_id: str, motivo: str) -> dict:
    """Administrador: devolve as moedas e encerra o benefício. Auditado."""
    exigir(ator, "admin.tickercoins")
    r = banco._selecionar("tc_compras", {"id": compra_id}, None, limite=1)
    if not r:
        raise ErroTC("Compra não encontrada.")
    c = _compra(r[0])
    banco.auditar(ator.id, "tc.estorno", c["conta_id"], {"compra": compra_id, "motivo": str(motivo)[:120]}, obrigatorio=True)
    linha = estornar(c["conta_id"], c["livro_chave"], motivo or "estorno administrativo")
    banco._atualizar("tc_compras", {"livro_chave": c["livro_chave"]} if c["livro_chave"] else {"id": compra_id}, {"estado": "estornada"})   # num combo, volta tudo: foi um pagamento só
    return linha


# bônus de limite diário (usado por planos.py só quando o limite do plano já acabou)
_BONUS = {}


def bonus_limite(conta_id: str, recurso: str, agora: datetime | None = None) -> int:
    """Soma dos '+N' de benefícios comprados e ainda vigentes para um recurso diário. Cache de 15 s por conta. Nunca levanta erro."""
    try:
        if not conta_id:
            return 0
        t = time.time()
        c = _BONUS.get(conta_id)
        if c is None or t - c[0] > 15:
            c = (t, beneficios_ativos(conta_id, agora))
            _BONUS[conta_id] = c
            if len(_BONUS) > 500:
                _BONUS.pop(next(iter(_BONUS)), None)
        total = 0
        for b in c[1]:
            p = _POR_ID.get(b["produto_id"])
            if p and p["efeito"]["kind"] == "bonus_limite" and p["efeito"]["recurso"] == recurso and _vigente(b, _agora(agora)):
                total += int(p["efeito"]["extra"])
        return total
    except Exception:
        return 0


def esquecer_cache(conta_id: str) -> None:
    _BONUS.pop(conta_id, None)


# ------------------------------------------------------------------ itens de personalização (distintivo e moldura equipados)
def _chave_equip() -> str:
    return "tc_equipado"


def equipado(email: str) -> dict:
    try:
        return banco.sis_estado_ler(email, _chave_equip()) or {}
    except Exception:
        return {}


def equipar(conta_id: str, email: str, pid: str | None, tipo: str, agora: datetime | None = None) -> dict:
    """Equipa (ou tira, com pid=None) o distintivo ou a moldura. Só vale para item que a conta possui."""
    if tipo not in LC.equipaveis():
        raise ErroTC("Tipo inválido.")
    atual = dict(equipado(email))
    if pid is None:
        atual.pop(tipo, None)
    else:
        p = _POR_ID.get(pid)
        if not p or p["efeito"]["kind"] != tipo or not any(c["produto_id"] == pid for c in beneficios_ativos(conta_id, agora)):
            raise ErroTC("Você não possui este item.")
        atual[tipo] = pid
    try:
        banco.sis_estado_gravar(email, _chave_equip(), atual)
    except Exception:
        raise ErroTC("Não foi possível salvar a escolha agora.")
    return atual


# ------------------------------------------------------------------ administração (cada operação exige permissão e é auditada)
def admin_ajustar(ator, conta_id: str, valor: int, justificativa: str) -> dict:
    """Adiciona (valor > 0) ou remove (valor < 0) moedas, com justificativa obrigatória. Auditado; remover nunca passa do saldo."""
    exigir(ator, "admin.tickercoins")
    just = str(justificativa or "").strip()
    if len(just) < 5:
        raise ErroTC("Informe a justificativa (mínimo 5 caracteres).")
    if not isinstance(valor, int) or valor == 0 or abs(valor) > MAX_VALOR:
        raise ErroTC("Valor inválido.")
    if not banco.sis_conta_por_id(conta_id):
        raise ErroTC("Conta não encontrada.")
    banco.auditar(ator.id, "tc.ajuste", conta_id, {"valor": valor, "just": just[:160]}, obrigatorio=True)
    chave = f"admin:{uuid.uuid4().hex}"
    linha = _lancar(conta_id, "ajuste", valor, "confirmada", "administrador", f"Ajuste administrativo: {just}"[:200], chave, exige_saldo=valor < 0)
    esquecer_cache(conta_id)
    return linha


def admin_conta(ator, email: str) -> dict | None:
    exigir(ator, "admin.tickercoins.ver")
    c = banco.sis_conta_por_email(email)
    if not c:
        return None
    return {"conta": {"id": c["id"], "email": c["email"], "nome": c.get("nome", "")}, "saldo": saldo(c["id"]), "totais": totais(c["id"]),
            "historico": historico(c["id"], 60), "compras": compras(c["id"], 60), "integridade": conferir_saldo(c["id"])}


def admin_compras_recentes(ator, limite: int = 100) -> list[dict]:
    exigir(ator, "admin.tickercoins.ver")
    return [_compra(r) for r in banco._selecionar("tc_compras", None, None, ordem="criado_em", desc=True, limite=limite)]


def admin_fraudes(ator, limite: int = 100) -> list[dict]:
    exigir(ator, "admin.tickercoins.ver")
    return banco._selecionar("auditoria", {"acao": ("comeca", "tc.fraude")}, None, ordem="quando", desc=True, limite=limite)


def admin_estatisticas(ator) -> dict:
    exigir(ator, "admin.tickercoins.ver")
    rec = uso = 0
    contas = set()
    for x in banco._selecionar("tc_livro", None, ["conta_id", "delta", "tipo"], ordem="criado_em", desc=True, limite=5000):
        if x["tipo"] == "pendente":
            continue
        contas.add(x["conta_id"])
        d = int(x["delta"])
        rec += max(d, 0)
        uso += max(-d, 0)
    compras_ = banco._selecionar("tc_compras", None, ["produto_id", "estado", "preco"], limite=5000)
    por = {}
    for c in compras_:
        if c["estado"] == "confirmada":
            por[c["produto_id"]] = por.get(c["produto_id"], 0) + 1
    return {"contas_com_moedas": len(contas), "recebido": rec, "usado": uso, "compras": sum(por.values()), "por_produto": por,
            "fraudes": banco._contar("auditoria", {"acao": ("comeca", "tc.fraude")}), "amostra": "últimos 5.000 lançamentos"}
