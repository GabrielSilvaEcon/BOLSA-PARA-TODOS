"""Guerra de Clãs AO VIVO · 48 horas, todos os clãs contra todos, no mercado do jogo (moedas fictícias, `mercado_jogo.py`).

REGRAS (todas no servidor; o app só mostra e pede)
· A guerra começa sempre no mesmo dia/hora (padrão: sábado 00:00 de Brasília) e dura 48 horas. Não há adversário fixo: todos os clãs disputam o mesmo placar.
· Banca IGUAL para todo mundo: T$ 10.000 de uso exclusivo da guerra (dinheiro de jogo da guerra; NUNCA sai nem entra na Carteira). Quem não joga não perde nada.
· UM ativo por guerra, igual para todos: o servidor sorteia entre as moedas do jogo quando a guerra começa (antes disso ninguém sabe qual é) e guarda em `config_sistema` (`gva:<id>`).
· Preço = o do mercado simulado do jogo, lido PELO SERVIDOR na hora da ordem. O app nunca manda preço. Comprar (alta) ou vender a descoberto (queda), sem alavancagem.
· A mesa é a da batalha: uma posição por vez, com preço médio; ordem contrária reduz ou zera. Stop e alvo são vigiados pelo servidor, com o app aberto ou fechado.
· Placar do clã = lucro ou prejuízo somado, em T$, de todos os jogadores que operaram: vence quem lucra mais ou, se todos perderem, quem perde menos.
  Clã só entra na disputa com o mínimo de jogadores (padrão 1).
· Ao fim, posições abertas fecham sozinhas no preço do último minuto da guerra. Empate: mais jogadores, depois menor id.
· Prêmio FIXO em T$ para o clã vencedor, dividido igualmente entre os jogadores dele que operaram. Crédito idempotente (chave única por guerra e jogador).
  Os demais clãs qualificados ganham pontos de clã (progressão permanente, sem T$).
· Nenhuma tabela nova: a conta da guerra de cada jogador fica no estado dele (`guerra_viva`) e o resultado em `config_sistema` (`gv:<id>`).
"""
from __future__ import annotations

import secrets
import time
import uuid
from datetime import datetime, timedelta, timezone

import banco
import clan_base as B
import clan_servico as S
import mercado_jogo as MJ
import seguranca as seg
from paralelo import paralelo

CHAVE_CFG = "clan_guerra_viva"
CH_ESTADO = "guerra_viva"
CH_LUCRO = "gv_lucro"                      # lucro acumulado de cada clã nas guerras (config_sistema)
BRT = timezone(timedelta(hours=-3))
CONFIG_PADRAO = {
    "ativa": True,
    "inicio_dia_semana": 5,            # 0 = segunda ... 5 = sábado
    "inicio_hora_brt": 0,
    "duracao_horas": 48,
    "banca": 1_000_000,                # centavos: T$ 10.000 (igual para todos)
    "premio": 500_000,                 # centavos: prêmio fixo do clã vencedor (valor provisório; balancear no fim do app)
    "min_ordem": 10_000,               # centavos: T$ 100 por ordem
    "custo_pct": 0.1,                  # % cobrado na abertura e no fechamento (evita ganhar com micro-oscilações)
    "min_jogadores": 1,
    "pontos_vencedor": 30,
    "pontos_participante": 10,
}
NOMES = MJ.NOMES
_memo: dict = {}


def config() -> dict:
    try:
        c = banco.cfg_ler_cache(CHAVE_CFG) or {}
    except Exception:
        c = {}
    return {**CONFIG_PADRAO, **{k: v for k, v in c.items() if k in CONFIG_PADRAO}}


def _agora(a) -> datetime:
    return (a or seg.agora()).astimezone(timezone.utc)


def _iso(d: datetime) -> str:
    return seg.iso(d)


# ------------------------------------------------------------------ calendário
def janela(agora: datetime | None = None, cfg: dict | None = None) -> dict:
    """Guerra mais recente que já começou (ao vivo ou encerrada) e o início da próxima."""
    cfg = cfg or config()
    a = _agora(agora)
    brt = a.astimezone(BRT)
    dias = (brt.weekday() - int(cfg["inicio_dia_semana"])) % 7
    ini = (brt - timedelta(days=dias)).replace(hour=int(cfg["inicio_hora_brt"]), minute=0, second=0, microsecond=0)
    if ini > brt:
        ini -= timedelta(days=7)
    fim = ini + timedelta(hours=int(cfg["duracao_horas"]))
    prox = ini + timedelta(days=7)
    return {"id": "gv" + ini.strftime("%Y%m%d"), "inicio": ini.astimezone(timezone.utc), "fim": fim.astimezone(timezone.utc),
            "proxima": prox.astimezone(timezone.utc), "estado": "ao_vivo" if brt < fim else "encerrada"}


# ------------------------------------------------------------------ preços (SÓ do servidor, do mercado do jogo)
def precos_agora(moedas: list[str], cfg: dict | None = None) -> dict[str, float]:
    """{moeda: preço de agora}. Falha = ErroCla: NUNCA se opera com preço velho ou inventado na hora."""
    try:
        agora = time.time()
        return {m: MJ.preco(m, agora) for m in moedas}
    except (MJ.SemDados, ValueError) as e:
        raise B.ErroCla("Preços indisponíveis agora. Tente de novo em instantes.") from e


def preco_no_fim(moeda: str, fim: datetime) -> float:
    """Preço no fim da guerra (o mesmo valor para todos, em qualquer momento da apuração)."""
    try:
        return MJ.preco(moeda, fim.timestamp())
    except (MJ.SemDados, ValueError) as e:
        raise B.ErroCla("Preço de fechamento indisponível. A apuração será refeita em instantes.") from e


def grafico(moeda: str, intervalo: str = "15m", n: int = 96) -> list[dict]:
    """Últimas velas da moeda para o gráfico do app. Só leitura."""
    if moeda not in MJ.MOEDAS:
        raise B.ErroCla("Moeda fora da guerra.")
    try:
        v = MJ.velas(moeda, MJ.INTERVALOS.get(intervalo, 900), max(2, min(int(n), 300)), time.time())
    except MJ.SemDados as e:
        raise B.ErroCla("Gráfico indisponível agora.") from e
    return [{"t": x["s"] * 1000, "a": x["o"], "max": x["h"], "min": x["l"], "f": x["c"], "v": x["v"]} for x in v]


def suportes_resistencias(velas: list[dict]) -> dict:
    """As zonas do indicador Suporte/Resistência, pelas mesmas contas da mesa da batalha."""
    import trader_battle as TB
    try:
        z = TB.indicadores([{"o": x["a"], "h": x["max"], "l": x["min"], "c": x["f"], "v": x["v"], "t": _iso(datetime.fromtimestamp(x["t"] / 1000, timezone.utc))} for x in velas],
                           {"sma": 0, "ema": 0, "rsi": 0, "sr": True})["sr"]
        return {k: [x["preco"] for x in z[k][:3]] for k in ("suportes", "resistencias")}
    except Exception:
        return {"suportes": [], "resistencias": []}


# ------------------------------------------------------------------ ativo da guerra
def _sortear(moedas: list[str]) -> str:
    return secrets.choice(moedas)


def ativo_da(gid: str, cfg: dict) -> str:
    """O ativo desta guerra. Sorteado uma vez só (na primeira consulta depois do início) e guardado."""
    if ("a", gid) in _memo:
        return _memo[("a", gid)]
    m = (banco.cfg_ler("gva:" + gid) or {}).get("moeda")
    if m not in MJ.MOEDAS:                                                    # ainda sem sorteio (ou moeda da época do mercado de verdade)
        with B._wg().trava(f"__gva__:{gid}", espera=10.0):
            m = (banco.cfg_ler("gva:" + gid) or {}).get("moeda")
            if m not in MJ.MOEDAS:
                m = _sortear(list(MJ.MOEDAS))
                banco.cfg_gravar("gva:" + gid, {"moeda": m})
    _memo[("a", gid)] = m
    return m


# ------------------------------------------------------------------ conta da guerra (por jogador)
def _vazia(gid: str, clan_id: str, cfg: dict) -> dict:
    return {"guerra": gid, "clan": clan_id, "caixa": int(cfg["banca"]), "pos": [], "fechadas": [], "ops": 0, "chaves": []}


def _fim_de(gid: str, cfg: dict) -> datetime:
    ini = datetime.strptime(gid[2:], "%Y%m%d").replace(hour=int(cfg["inicio_hora_brt"]), tzinfo=BRT)
    return ini + timedelta(hours=int(cfg["duracao_horas"]))


def _ler(email: str, gid: str, agora: datetime | None = None) -> dict | None:
    """A conta como está em `agora` (nunca depois do fim da guerra): se o preço bateu no stop ou no alvo, a posição já vem fechada, mesmo que o
    jogador estivesse com o app fechado. O mercado do jogo é refeito igual em qualquer hora, então a conta dá sempre o mesmo resultado."""
    d = banco.sis_estado_ler(email, CH_ESTADO) or {}
    if d.get("guerra") != gid:
        return None
    cfg = config()
    _juntar(d)
    _proteger(d, cfg, int(min(_agora(agora), _fim_de(gid, cfg)).timestamp()))
    return d


def _juntar(c: dict) -> None:
    """Uma posição de cada lado, com preço médio (as guerras de antes guardavam cada compra separada)."""
    por: dict[str, dict] = {}
    for p in c["pos"]:
        a = por.get(p["lado"])
        por[p["lado"]] = p if a is None else _somar(a, int(p["valor"]), float(p["preco"]))
    c["pos"] = list(por.values())


def _somar(p: dict, valor: int, preco: float) -> dict:
    total = int(p["valor"]) + valor
    return {**p, "valor": total, "preco": total / (int(p["valor"]) / float(p["preco"]) + valor / preco)}


def _proteger(c: dict, cfg: dict, ate: int) -> None:
    for p in list(c["pos"]):
        stop, alvo = p.get("stop"), p.get("alvo")
        if stop is None and alvo is None or ate <= int(p["visto"]):
            continue
        cima, baixo = (alvo, stop) if p["lado"] == "compra" else (stop, alvo)
        try:
            t = MJ.toque(p["moeda"], int(p["visto"]), ate, cima, baixo)
        except (MJ.SemDados, ValueError) as e:
            raise B.ErroCla("Preços indisponíveis agora. Tente de novo em instantes.") from e
        p["visto"] = ate
        if t:
            no_alvo = t[1] == (p["lado"] == "compra")
            _sair(c, p, float(alvo if no_alvo else stop), cfg, _iso(datetime.fromtimestamp(t[0], timezone.utc)), "alvo" if no_alvo else "stop")


def _sair(c: dict, p: dict, preco: float, cfg: dict, em: str, motivo: str, fracao: float = 1.0) -> int:
    """Fecha a posição (ou uma parte dela) ao preço dado e devolve o lucro em centavos."""
    parte = {**p, "valor": int(p["valor"]) if fracao >= 1 else max(1, min(int(p["valor"]) - 1, round(int(p["valor"]) * fracao)))}
    lucro = pnl_de(parte, preco)
    volta = parte["valor"] + lucro
    c["caixa"] = int(c["caixa"]) + volta - _custo(volta, cfg)
    c["pos"] = [x if x["id"] != p["id"] else {**p, "valor": int(p["valor"]) - parte["valor"]} for x in c["pos"] if x["id"] != p["id"] or fracao < 1]
    c["n_fechadas"] = c.get("n_fechadas", len(c["fechadas"])) + 1
    c["fechadas"] = (c["fechadas"] + [{"moeda": p["moeda"], "lado": p["lado"], "valor": parte["valor"], "preco": p["preco"], "saida": preco, "pnl": lucro, "ini": p["em"], "em": em, "motivo": motivo}])[-60:]
    return lucro


def pnl_de(p: dict, preco: float) -> int:
    """Lucro/prejuízo (centavos) de uma posição ao preço dado. Nunca perde mais que o valor da posição."""
    sinal = 1 if p["lado"] == "compra" else -1
    v = round(int(p["valor"]) * (preco / float(p["preco"]) - 1.0) * sinal)
    return max(-int(p["valor"]), v)


def patrimonio(c: dict, precos: dict[str, float]) -> int:
    return int(c["caixa"]) + sum(int(p["valor"]) + pnl_de(p, precos.get(p["moeda"], p["preco"])) for p in c["pos"])


def retorno_pct(c: dict, precos: dict[str, float], cfg: dict) -> float:
    return round((patrimonio(c, precos) - int(cfg["banca"])) / int(cfg["banca"]) * 100, 2)


def _custo(valor: int, cfg: dict) -> int:
    return round(abs(valor) * float(cfg["custo_pct"]) / 100)


def _exigir_ao_vivo(agora: datetime, cfg: dict) -> dict:
    if not cfg["ativa"]:
        raise B.ErroCla("A guerra de clãs está pausada.")
    j = janela(agora, cfg)
    if j["estado"] != "ao_vivo":
        raise B.ErroCla("Não há guerra em andamento. A próxima começa em breve.")
    return j


def _trava(email: str):
    return B._wg().trava(f"gv:{email}", espera=6.0)


def abrir(clan_id: str, email: str, moeda: str, lado: str, valor: int, chave: str, agora: datetime | None = None) -> dict:
    """Compra ou venda a mercado, como na mesa da batalha: no mesmo lado da posição, soma com preço médio; no lado contrário, reduz ou zera (nunca vira)."""
    agora, cfg = _agora(agora), config()
    j = _exigir_ao_vivo(agora, cfg)
    m = S.membro(clan_id, email)
    if not m:
        raise B.ErroCla("Você não é membro deste clã.")
    ativo = ativo_da(j["id"], cfg)
    if moeda != ativo:                                                         # o app confirma o ativo que está na tela
        raise B.ErroCla(f"Nesta guerra só se opera {NOMES.get(ativo, ativo)}.")
    if lado not in ("compra", "venda"):
        raise B.ErroCla("Escolha comprar ou vender.")
    valor = int(valor)
    if valor <= 0:
        raise B.ErroCla("Informe quanto da banca usar.")
    preco = precos_agora([ativo], cfg)[ativo]                           # preço do servidor, nunca do app
    with _trava(email):
        c = _ler(email, j["id"], agora)
        if c is None:
            c = _vazia(j["id"], clan_id, cfg)
        if c["clan"] != clan_id:
            raise B.ErroCla("Você já está jogando esta guerra por outro clã.")
        if chave in c["chaves"]:
            return {"ok": True, "repetido": True}
        contra = next((p for p in c["pos"] if p["lado"] != lado), None)
        if contra:
            q = valor / preco / (int(contra["valor"]) / float(contra["preco"]))
            lucro = _sair(c, contra, preco, cfg, _iso(agora), "", q if q < .9999 else 1.0)
            c["chaves"] = (c["chaves"] + [chave])[-40:]
            banco.sis_estado_gravar(email, CH_ESTADO, c)
            return {"ok": True, "pnl": lucro, "posicao": next((p for p in c["pos"] if p["id"] == contra["id"]), None)}
        if valor < int(cfg["min_ordem"]):
            raise B.ErroCla(f"A ordem mínima é T$ {B.brl(int(cfg['min_ordem'])):.2f}.")
        custo = _custo(valor, cfg)
        if valor + custo > int(c["caixa"]):
            raise B.ErroCla("Banca da guerra insuficiente para essa ordem.")
        pos = _somar(c["pos"][0], valor, preco) if c["pos"] else {"id": uuid.uuid4().hex[:10], "moeda": moeda, "lado": lado, "valor": valor, "preco": preco, "em": _iso(agora), "visto": int(agora.timestamp())}
        c["caixa"] = int(c["caixa"]) - valor - custo
        c["pos"] = [pos]
        c["ops"] += 1
        c["chaves"] = (c["chaves"] + [chave])[-40:]
        banco.sis_estado_gravar(email, CH_ESTADO, c)
    return {"ok": True, "posicao": pos}


_FORA_DO_LUGAR = {("stop", True): "O stop fica abaixo do preço atual", ("stop", False): "O stop fica acima do preço atual",
                  ("alvo", True): "O alvo fica abaixo do preço atual", ("alvo", False): "O alvo fica acima do preço atual"}


def proteger(clan_id: str, email: str, stop: float | None = None, alvo: float | None = None, agora: datetime | None = None) -> dict:
    """Põe ou move o stop e/ou o alvo da posição aberta (None = não mexe). O servidor vigia o preço até o fim da guerra."""
    agora, cfg = _agora(agora), config()
    j = _exigir_ao_vivo(agora, cfg)
    if not S.membro(clan_id, email):
        raise B.ErroCla("Você não é membro deste clã.")
    precos = precos_agora([ativo_da(j["id"], cfg)], cfg)
    with _trava(email):
        c = _ler(email, j["id"], agora)
        if not c or c["clan"] != clan_id or not c["pos"]:
            raise B.ErroCla("Posição não encontrada.")
        p = c["pos"][0]
        px, compra = precos.get(p["moeda"], p["preco"]), p["lado"] == "compra"
        for k, v in (("stop", stop), ("alvo", alvo)):
            if v is None:
                continue
            em_baixo = (k == "stop") == compra
            if not (0 < v < px if em_baixo else px < v < px * 100):
                raise B.ErroCla(_FORA_DO_LUGAR[k, em_baixo])
            p[k] = float(v)
        p["visto"] = int(agora.timestamp())
        banco.sis_estado_gravar(email, CH_ESTADO, c)
    return {"ok": True, "posicao": p}


def fechar(clan_id: str, email: str, posicao_id: str, agora: datetime | None = None) -> dict:
    """Fecha uma posição pelo id, ou todas com "tudo" (o ZERAR da mesa)."""
    agora, cfg = _agora(agora), config()
    j = _exigir_ao_vivo(agora, cfg)
    if not S.membro(clan_id, email):
        raise B.ErroCla("Você não é membro deste clã.")
    precos = precos_agora([ativo_da(j["id"], cfg)], cfg)
    with _trava(email):
        c = _ler(email, j["id"], agora)
        if not c or c["clan"] != clan_id:
            raise B.ErroCla("Posição não encontrada.")
        ps = [x for x in c["pos"] if posicao_id in ("tudo", x["id"])]
        if not ps:
            return {"ok": True, "repetido": True}                             # já fechada (duplo toque, stop ou alvo)
        lucro = sum(_sair(c, p, precos.get(p["moeda"], p["preco"]), cfg, _iso(agora), "") for p in ps)
        banco.sis_estado_gravar(email, CH_ESTADO, c)
    return {"ok": True, "pnl": lucro}


# ------------------------------------------------------------------ placar
def _participantes(gid: str, agora: datetime | None = None) -> dict[str, list[dict]]:
    """{clan_id: [{email, conta}]} dos membros ATIVOS que operaram nesta guerra pelo clã onde ainda estão."""
    out: dict[str, list[dict]] = {}
    for r in banco._selecionar_todos("clan_members", {"ativo": 1}, ["clan_id", "email"]):
        c = _ler(r["email"], gid, agora)
        if c and c["clan"] == r["clan_id"] and int(c["ops"]) >= 1:
            out.setdefault(r["clan_id"], []).append({"email": r["email"], "conta": c})
    return out


def _tabela(gid: str, precos: dict[str, float], cfg: dict, agora: datetime | None = None) -> list[dict]:
    clas = {c["id"]: c for c in banco._selecionar_todos("clan_clans", {"estado": "ativo"}, ["id", "nome", "sigla", "brasao"])}
    linhas = []
    for cl, js in _participantes(gid, agora).items():
        if cl not in clas:
            continue
        linhas.append({"clan_id": cl, "nome": clas[cl]["nome"], "sigla": clas[cl]["sigla"], "brasao": clas[cl]["brasao"], "jogadores": len(js),
                       "lucro": sum(patrimonio(j["conta"], precos) - int(cfg["banca"]) for j in js), "qualificado": len(js) >= int(cfg["min_jogadores"])})
    linhas.sort(key=lambda x: (not x["qualificado"], -x["lucro"], -x["jogadores"], x["clan_id"]))
    for i, x in enumerate(linhas, 1):
        x["posicao"] = i
    return linhas


def tabela_ao_vivo(gid: str, cfg: dict) -> list[dict]:
    e = _memo.get(("t", gid))
    if e and time.time() - e[0] < 8:
        return e[1]
    t = _tabela(gid, precos_agora([ativo_da(gid, cfg)], cfg), cfg)
    _memo[("t", gid)] = (time.time(), t)
    return t


# ------------------------------------------------------------------ apuração e prêmio
def _fechos(j: dict, cfg: dict) -> dict[str, float]:
    m = ativo_da(j["id"], cfg)
    return {m: preco_no_fim(m, j["fim"])}


def apurar(gid: str | None = None, agora: datetime | None = None) -> dict | None:
    """Fecha a guerra (idempotente): grava o resultado uma vez, paga o prêmio e dá os pontos. Devolve o resultado ou None se ainda está ao vivo."""
    agora, cfg = _agora(agora), config()
    j = janela(agora, cfg)
    if gid and gid != j["id"]:
        return resultado(gid)
    if j["estado"] != "encerrada":
        return None
    gid = j["id"]
    r = banco.cfg_ler("gv:" + gid)
    if r and (r["pago"] or not r["vencedor"]) and r["pontos_ok"] and r.get("lucro_ok"):       # já fechada por inteiro: só ler, sem disputar a trava
        return r
    with B._wg().trava(f"__gv__:{gid}", espera=15.0):
        r = banco.cfg_ler("gv:" + gid)
        if not r:
            fechos = _fechos(j, cfg)
            tab = _tabela(gid, fechos, cfg, j["fim"])
            qual = [x for x in tab if x["qualificado"]]
            for x in tab:
                x["pontos"] = (int(cfg["pontos_vencedor"]) if x is qual[0] else int(cfg["pontos_participante"])) if x["qualificado"] else 0
            r = {"guerra": gid, "inicio": _iso(j["inicio"]), "fim": _iso(j["fim"]), "apurada_em": _iso(agora), "ativo": ativo_da(gid, cfg), "fechos": fechos, "clas": tab,
                 "vencedor": qual[0]["clan_id"] if qual else None, "premio": int(cfg["premio"]), "pago": False, "pontos_ok": False}
            banco.cfg_gravar("gv:" + gid, r)
        if r["vencedor"] and not r["pago"]:
            _pagar(r, agora, cfg)
            r["pago"] = True
            banco.cfg_gravar("gv:" + gid, r)
        if not r["pontos_ok"]:
            for x in r["clas"]:
                if x["qualificado"]:
                    S.creditar_pontos_guerra(x["clan_id"], int(x.get("pontos") or 0))
            r["pontos_ok"] = True
            banco.cfg_gravar("gv:" + gid, r)
        if not r.get("lucro_ok"):
            _somar_lucro(r)
            r["lucro_ok"] = True
            banco.cfg_gravar("gv:" + gid, r)
    return r


def _somar_lucro(r: dict) -> None:
    """Soma o lucro da guerra (centavos, todos os jogadores que operaram pelo clã) ao acumulado de cada clã, uma vez só por guerra."""
    d = banco.cfg_ler(CH_LUCRO)
    feitas = d.get("guerras") or []
    if r["guerra"] in feitas:
        return
    clas = d.get("clas") or {}
    for x in r["clas"]:
        c = clas.setdefault(x["clan_id"], {"lucro": 0, "guerras": 0, "vitorias": 0})
        c["lucro"] += int(x.get("lucro") or 0)
        c["guerras"] += 1
        c["vitorias"] += x["clan_id"] == r["vencedor"]
    banco.cfg_gravar(CH_LUCRO, {"clas": clas, "guerras": [*feitas, r["guerra"]]})


def ranking_lucro(email: str, limite: int = 100) -> dict:
    """Ranking dos clãs pelo lucro somado em todas as guerras terminadas. Só entra quem já lutou; "eu" é o clã da pessoa (None se não tem)."""
    campos = ["id", "nome", "sigla", "brasao", "lema", "nivel", "membros", "pontos_guerra", "publico"]
    j = janela()
    par = paralelo({"res": lambda: resultado(j["id"]), "soma": lambda: banco.cfg_ler(CH_LUCRO), "meu": lambda: S.meu_cla(email),
                    "clas": lambda: banco._selecionar_todos("clan_clans", {"estado": "ativo"}, campos)})
    soma = par["soma"].get()
    try:
        if j["estado"] == "encerrada" and not (par["res"].get() or {}).get("lucro_ok"):
            apurar()                                                          # a guerra que acabou agora já entra
            soma = banco.cfg_ler(CH_LUCRO)
    except Exception as e:
        banco.registrar_erro("clan_guerra_viva.ranking_lucro", e)
    soma = soma.get("clas") or {}
    clas = {c["id"]: c for c in par["clas"].get()}
    meu = (par["meu"].get() or {}).get("clan_id")
    vazio, maximo = {"lucro": 0, "guerras": 0, "vitorias": 0}, int(S.config()["max_membros"])

    def linha(pos, cid):
        s = soma.get(cid) or vazio
        return {**clas[cid], "max_membros": maximo, "pos": pos, "valor": round(s["lucro"] / 100, 2), "guerras": s["guerras"], "vitorias": s["vitorias"], "eu": cid == meu}
    ordem = sorted((c for c in soma if c in clas), key=lambda c: (-soma[c]["lucro"], -soma[c]["vitorias"], c))
    linhas = [linha(i, c) for i, c in enumerate(ordem, 1)]
    eu = next((x for x in linhas if x["eu"]), None) or (linha(None, meu) if meu in clas else None)
    return {"jogo": "clas", "nome": "Clãs", "total": len(linhas), "linhas": linhas[:limite], "eu": eu}


def _pagar(r: dict, agora: datetime, cfg: dict) -> None:
    js = _participantes(r["guerra"]).get(r["vencedor"], [])
    if not js:
        return
    parte = int(r["premio"]) // len(js)
    if parte <= 0:
        return
    for j in sorted(js, key=lambda x: x["email"]):
        B._mov_carteira_tipo(j["email"], f"gv:{r['guerra']}:{j['email']}", parte, "Prêmio da Guerra de Clãs", agora,
                             {"op": "guerra_viva", "guerra": r["guerra"], "clan_id": r["vencedor"]}, "guerra")


def resultado(gid: str) -> dict | None:
    return banco.cfg_ler("gv:" + gid) or None


# ------------------------------------------------------------------ tela (uma chamada)
def estado(clan_id: str, email: str, agora: datetime | None = None) -> dict:
    agora, cfg = _agora(agora), config()
    j = janela(agora, cfg)
    par = paralelo({"membro": lambda: S.membro(clan_id, email), "conta": lambda: _ler(email, j["id"], agora), "cla": lambda: S.cla(clan_id),
                    "membros": lambda: banco._selecionar("clan_members", {"clan_id": clan_id, "ativo": 1}, ["email"], limite=50)})
    if not par["membro"].get():
        raise B.ErroCla("Você não é membro deste clã.")
    ao_vivo = j["estado"] == "ao_vivo"
    ativo = ativo_da(j["id"], cfg)
    res = None
    if not ao_vivo:
        try:
            res = apurar(j["id"], agora)
        except B.ErroCla:
            res = resultado(j["id"])                                          # preço de fechamento indisponível: tenta de novo na próxima abertura da tela
    out = {"guerra": {"id": j["id"], "estado": j["estado"], "inicio": _iso(j["inicio"]), "fim": _iso(j["fim"]), "proxima": _iso(j["proxima"]), "agora": _iso(agora)},
           "regras": {"banca": int(cfg["banca"]), "premio": int(cfg["premio"]),
                      "min_ordem": int(cfg["min_ordem"]), "custo_pct": float(cfg["custo_pct"]), "min_jogadores": int(cfg["min_jogadores"]),
                      "moedas": [{"simbolo": ativo, "nome": NOMES.get(ativo, ativo)}]},
           "ativa": bool(cfg["ativa"]), "precos": None, "eu": None, "ranking": [], "meu_cla": None, "resultado": res}
    try:
        precos = precos_agora([ativo], cfg) if ao_vivo else None
    except B.ErroCla:
        precos = None
    out["precos"] = precos
    valem = precos if ao_vivo else (res or {}).get("fechos")                  # depois do fim, os retornos são os do preço de fechamento
    c = par["conta"].get()
    if c and c["clan"] != clan_id:
        c = None
    base = c or _vazia(j["id"], clan_id, cfg)
    eu = {"caixa": int(base["caixa"]), "ops": int(base["ops"]), "jogando": bool(c), "posicoes": [], "fechadas": base["fechadas"][-20:], "n_fechadas": base.get("n_fechadas", len(base["fechadas"])), "patrimonio": int(base["caixa"]), "retorno_pct": 0.0, "premio": 0}
    if valem:
        for p in base["pos"]:
            px = valem.get(p["moeda"], p["preco"])
            lucro = pnl_de(p, px)
            eu["posicoes"].append({**p, "preco_atual": px, "pnl": lucro, "pnl_pct": round(lucro / int(p["valor"]) * 100, 2)})
        eu["patrimonio"] = patrimonio(base, valem)
        eu["retorno_pct"] = retorno_pct(base, valem, cfg)
    elif base["pos"]:
        eu["posicoes"] = [{**p, "preco_atual": p["preco"], "pnl": 0, "pnl_pct": 0.0} for p in base["pos"]]
    if c and res and res.get("pago") and res.get("vencedor") == clan_id:      # o que de fato entrou na Carteira deste jogador
        cr = banco._selecionar("wg_creditos", {"chave": f"gv:{j['id']}:{email}"}, ["valor"], limite=1)
        eu["premio"] = round(float(cr[0]["valor"]) * 100) if cr else 0
    out["eu"] = eu
    tab = tabela_ao_vivo(j["id"], cfg) if ao_vivo and precos else (res or {}).get("clas", [])
    mine = next((x for x in tab if x["clan_id"] == clan_id), None)
    out["ranking"] = tab[:20] + ([mine] if mine and mine["posicao"] > 20 else [])
    cl = par["cla"].get() or {}
    out["meu_cla"] = {"clan_id": clan_id, "nome": cl.get("nome"), "sigla": cl.get("sigla"), "brasao": cl.get("brasao"), "posicao": mine["posicao"] if mine else None,
                      "lucro": mine["lucro"] if mine else 0, "jogadores": mine["jogadores"] if mine else 0,
                      "qualificado": bool(mine and mine["qualificado"]), "pontos": int((mine or {}).get("pontos") or 0),
                      "membros": _membros(clan_id, j["id"], valem, cfg, agora, par["membros"].get()) if valem else []}
    return out


def _membros(clan_id: str, gid: str, precos: dict, cfg: dict, agora: datetime | None, rows: list[dict]) -> list[dict]:
    with banco.pre_carregar_varios([(r["email"], CH_ESTADO) for r in rows]):                   # uma consulta para todos, e não uma por membro
        contas = {r["email"]: _ler(r["email"], gid, agora) for r in rows}
    contas = {e: c for e, c in contas.items() if c and c["clan"] == clan_id and int(c["ops"]) >= 1}
    nomes = {r["email"]: r["nome"] for r in banco._selecionar("contas", {"email": ("in", sorted(contas))}, ["email", "nome"], limite=50)} if contas else {}
    out = []
    for e, c in contas.items():
        out.append({"email": e, "nome": nomes.get(e) or "Jogador", "retorno_pct": retorno_pct(c, precos, cfg), "lucro": patrimonio(c, precos) - int(cfg["banca"]), "ops": int(c["ops"])})
    out.sort(key=lambda x: -x["retorno_pct"])
    return out
