"""Clãs · serviço (criação, entrada com depósito, cargos, convites, solicitações, liderança, saída, expulsão por votação, ranking, histórico, presença).

REGRAS-CHAVE (todas aplicadas no servidor; o app só mostra)
· Entrada = vaga reservada (contador com compare-and-set) → depósito único validado e lançado no livro da Reserva → membro ativo. Falha em qualquer ponto desfaz o passo anterior
  (vaga devolvida, depósito resgatado) e `reparar_orfaos()` conserta quedas no meio. Ninguém entra sem depósito conciliado.
· O líder NÃO tem função alguma que mexa em saldo de outro membro, confisque T$, saque rendimento alheio ou apague o clã com gente dentro. Expulsão só por votação; o resgate é
  automático, integral e vai para a Carteira do próprio expulso.
· Limites e custos em `config_sistema` (chave `clan_regras`): nada fixo no código.
"""
from __future__ import annotations

import hashlib
import re
import unicodedata
import uuid
from datetime import datetime, timedelta, timezone

import banco
import clan_reserva as R
import seguranca as seg

CHAVE_CFG = "clan_regras"
CONFIG_PADRAO = {
    "max_membros": 20,
    "custo_criacao": 50_000,            # centavos de T$ (T$ 500): taxa de criação, queimada (não vai para ninguém)
    "nome_min": 3, "nome_max": 24, "lema_max": 60, "descricao_max": 300,
    "palavras_bloqueadas": [],
    "convite_dias": 7,
    "voto_dias_minimos": 7,             # antiguidade para votar
    "quorum_pct": 50, "aprovacao_pct": 66.67,
    "defesa_horas": 24, "votacao_horas": 48, "revotar_dias": 30,
    "online_segundos": 300, "batimento_segundos": 60,
    "pontos_por_nivel": [0, 100, 300, 700, 1500, 3000, 6000, 10000],      # progressão PERMANENTE por pontos de guerra (separada do ranking competitivo)
    "orfao_minutos": 10,
}
CARGOS = ("lider", "oficial", "veterano", "membro")
PERMISSOES = {                          # ação → cargos que podem
    "convidar": ("lider", "oficial", "veterano"),
    "decidir_solicitacao": ("lider", "oficial"),
    "promover": ("lider",),
    "rebaixar": ("lider",),
    "abrir_expulsao": ("lider", "oficial"),
    "editar_cla": ("lider",),
    "transferir_lideranca": ("lider",),
    "moderar": ("lider", "oficial"),
}


class ErroCla(R.ErroReserva):      # mesma família: a API devolve 400 com a mensagem
    pass


def config() -> dict:
    try:
        c = banco.cfg_ler_cache(CHAVE_CFG) or {}
    except Exception:
        c = {}
    return {**CONFIG_PADRAO, **{k: v for k, v in c.items() if k in CONFIG_PADRAO}}


def _iso(d: datetime) -> str:
    return seg.iso(d)


def _agora(a):
    return (a or seg.agora()).astimezone(timezone.utc)


def norm(txt: str) -> str:
    t = unicodedata.normalize("NFKD", str(txt or "")).encode("ascii", "ignore").decode().lower()
    return re.sub(r"\s+", " ", t).strip()


def nivel_por_pontos(pontos: int, cfg: dict | None = None) -> int:
    lim = (cfg or config())["pontos_por_nivel"]
    return max(1, sum(1 for x in lim if pontos >= x))


# ------------------------------------------------------------------ leitura básica
def cla(clan_id: str) -> dict | None:
    r = banco._selecionar("clan_clans", {"id": clan_id}, None, limite=1)
    return r[0] if r else None


def membro(clan_id: str, email: str) -> dict | None:
    r = banco._selecionar("clan_members", {"clan_id": clan_id, "email": email, "ativo": 1}, None, limite=1)
    return r[0] if r else None


def meu_cla(email: str) -> dict | None:
    r = banco._selecionar("clan_members", {"email": email, "ativo": 1}, None, limite=1)
    return r[0] if r else None


def _cla_ativo(clan_id: str) -> dict:
    c = cla(clan_id)
    if not c or c["estado"] != "ativo":
        raise ErroCla("Clã não encontrado.")
    return c


def _exigir(clan_id: str, email: str, acao: str) -> dict:
    m = membro(clan_id, email)
    if not m or m["cargo"] not in PERMISSOES[acao]:
        raise ErroCla("Você não tem permissão para isso neste clã.")
    return m


def _historico(clan_id: str, email: str, tipo: str, detalhe: dict, agora: datetime) -> None:
    banco._inserir("clan_history", {"id": uuid.uuid4().hex, "clan_id": clan_id, "email": email, "tipo": tipo, "detalhe": banco._js(detalhe), "criado_em": _iso(agora)})


def _ajustar_membros(clan_id: str, delta: int, teto: int | None = None) -> bool:
    """Soma `delta` ao contador de vagas com compare-and-set (atômico no banco). False se estouraria o teto ou o zero."""
    for _ in range(12):
        c = cla(clan_id)
        if not c:
            return False
        n = int(c["membros"]) + delta
        if n < 0 or (teto is not None and n > teto):
            return False
        if banco._atualizar_n("clan_clans", {"id": clan_id, "membros": int(c["membros"])}, {"membros": n}):
            return True
    return False


# ------------------------------------------------------------------ validação de dados do clã
def _validar_dados(d: dict, cfg: dict) -> dict:
    nome = re.sub(r"\s+", " ", str(d.get("nome") or "")).strip()
    sigla = str(d.get("sigla") or "").strip().upper()
    if not (cfg["nome_min"] <= len(nome) <= cfg["nome_max"]):
        raise ErroCla(f"O nome deve ter de {cfg['nome_min']} a {cfg['nome_max']} caracteres.")
    if not re.fullmatch(r"[0-9A-Za-zÀ-ÿ' _\-]+", nome):
        raise ErroCla("O nome tem caracteres não permitidos.")
    if not re.fullmatch(r"[A-Z0-9]{2,4}", sigla):
        raise ErroCla("A sigla deve ter de 2 a 4 letras ou números.")
    lema, desc = str(d.get("lema") or "").strip(), str(d.get("descricao") or "").strip()
    if len(lema) > cfg["lema_max"] or len(desc) > cfg["descricao_max"]:
        raise ErroCla("Lema ou descrição longos demais.")
    texto = norm(" ".join([nome, sigla, lema, desc]))
    if any(norm(p) and norm(p) in texto for p in cfg["palavras_bloqueadas"]):
        raise ErroCla("O texto contém termos não permitidos.")
    rc = R.config()
    dep = int(d.get("deposito_minimo") or rc["deposito_min"])
    if not (rc["deposito_min"] <= dep <= rc["deposito_max"]):
        raise ErroCla(f"O depósito mínimo do clã deve ficar entre T$ {R.brl(rc['deposito_min']):.2f} e T$ {R.brl(rc['deposito_max']):.2f}.")
    regras = d.get("regras") or {}
    return {"nome": nome, "nome_norm": norm(nome), "sigla": sigla, "sigla_norm": norm(sigla), "lema": lema, "descricao": desc,
            "brasao": str(d.get("brasao") or "")[:40], "capa": str(d.get("capa") or "")[:40], "publico": 1 if d.get("publico", True) else 0,
            "deposito_minimo": dep, "regras": banco._js({"aprovacao_manual": bool(regras.get("aprovacao_manual", False))})}


# ------------------------------------------------------------------ criação
def criar(email: str, dados: dict, deposito: int, chave: str, agora: datetime | None = None) -> dict:
    """Cria o clã: taxa (queimada) → clã → depósito do fundador → fundador como líder. Idempotente pela `chave`."""
    agora, cfg = _agora(agora), config()
    clan_id = "c" + hashlib.sha1(f"{email}|{chave}".encode()).hexdigest()[:20]
    ja = cla(clan_id)
    if ja:                                                    # retry: conclui o que faltar
        return _concluir_criacao(ja, email, int(deposito), chave, agora)
    if meu_cla(email):
        raise ErroCla("Você já está em um clã. Saia dele antes de criar outro.")
    v = _validar_dados(dados, cfg)
    if int(deposito) < v["deposito_minimo"]:
        raise ErroCla("O depósito do fundador não pode ser menor que o mínimo do clã.")
    for col, msg in (("nome_norm", "Já existe um clã com esse nome."), ("sigla_norm", "Já existe um clã com essa sigla.")):
        if banco._selecionar("clan_clans", {col: v[col], "estado": "ativo"}, ["id"], limite=1):
            raise ErroCla(msg)
    taxa = int(cfg["custo_criacao"])
    wg = R._wg()
    try:
        with wg.trava(email):
            if taxa and wg.caixa_livre(email)["livre"] * 100 + 1e-6 < taxa + int(deposito):
                raise R.SaldoInsuficiente(f"Para criar o clã você precisa de T$ {R.brl(taxa + int(deposito)):.2f} livres (taxa + depósito).")
            if taxa:
                R._mov_carteira_tipo(email, f"clan:taxa:{clan_id}", -taxa, "Taxa de criação de clã", agora, {"op": "taxa_criacao", "clan_id": clan_id}, "taxa")
    except wg.TravaOcupada as e:
        raise R.Conflito(str(e))
    linha = {"id": clan_id, **v, "lider": email, "nivel": 1, "pontos_guerra": 0, "membros": 1, "estado": "ativo", "criado_em": _iso(agora), "atualizado": _iso(agora)}
    try:
        banco._inserir("clan_clans", linha)
    except banco.Duplicado:
        _estornar_taxa(email, clan_id, taxa, agora)
        raise ErroCla("Já existe um clã com esse nome ou sigla.")
    return _concluir_criacao(linha, email, int(deposito), chave, agora)


def _estornar_taxa(email, clan_id, taxa, agora):
    """Devolve a taxa de criação SÓ se ela foi de fato cobrada, e exatamente o valor cobrado (nunca pelo valor atual da configuração, nunca a quem não pagou)."""
    deb = banco._selecionar("wg_creditos", {"chave": f"clan:taxa:{clan_id}"}, ["email", "valor"], limite=1)
    if not deb:
        return
    centavos = round(-float(deb[0]["valor"]) * 100)
    if centavos > 0:
        R._mov_carteira_tipo(deb[0]["email"], f"clan:taxa-est:{clan_id}", centavos, "Estorno da taxa de criação de clã", agora, {"op": "estorno_taxa", "clan_id": clan_id}, "taxa")


def _concluir_criacao(c: dict, email: str, deposito: int, chave: str, agora: datetime) -> dict:
    clan_id = c["id"]
    try:
        R.depositar(clan_id, email, deposito, f"dep:{clan_id}:{email}:fundador", agora, exigir_membro=False)
    except Exception:
        if not R.conta_aberta(clan_id, email):               # sem depósito conciliado: desfaz o clã e devolve a taxa
            banco._atualizar("clan_clans", {"id": clan_id}, {"estado": "dissolvido", "membros": 0, "atualizado": _iso(agora)})
            _estornar_taxa(email, clan_id, int(config()["custo_criacao"]), agora)
        raise
    if not membro(clan_id, email):
        try:
            banco._inserir("clan_members", {"id": f"{clan_id}|{email}", "clan_id": clan_id, "email": email, "cargo": "lider", "entrada_em": _iso(agora),
                                            "saida_em": None, "motivo_saida": None, "ativo": 1, "ultimo_acesso": _iso(agora)})
        except banco.Duplicado:
            banco._atualizar("clan_members", {"id": f"{clan_id}|{email}"}, {"cargo": "lider", "ativo": 1, "saida_em": None, "motivo_saida": None, "entrada_em": _iso(agora)})
        _historico(clan_id, email, "criou", {"nome": c["nome"]}, agora)
    return {"clan_id": clan_id, "nome": c["nome"], "sigla": c["sigla"]}


# ------------------------------------------------------------------ entrada (convites, solicitações, depósito)
def _pode_entrar(c: dict, email: str, agora: datetime) -> str:
    """Devolve a origem da permissão ('publico', 'convite', 'solicitacao') ou levanta ErroCla."""
    regras = banco._de_js(c["regras"]) if c.get("regras") is not None else {}
    conv = banco._selecionar("clan_invites", {"clan_id": c["id"], "para_email": email, "estado": "pendente"}, None, limite=1)
    if conv and conv[0]["expira_em"] > _iso(agora):
        return "convite"
    sol = banco._selecionar("clan_join_requests", {"clan_id": c["id"], "email": email, "estado": "aceito"}, ["id"], limite=1)
    if sol:
        return "solicitacao"
    if c["publico"] and not regras.get("aprovacao_manual"):
        return "publico"
    raise ErroCla("Este clã só aceita quem foi convidado ou teve a solicitação aprovada.")


def entrar(clan_id: str, email: str, deposito: int, chave: str, agora: datetime | None = None) -> dict:
    """Entrada com depósito: vaga → depósito (livro) → membro ativo. Idempotente por `chave`; falhas desfazem os passos feitos."""
    agora, cfg = _agora(agora), config()
    if membro(clan_id, email):
        return {"clan_id": clan_id, "ja_membro": True}
    outro = meu_cla(email)
    if outro:
        raise ErroCla("Você já está em um clã.")
    c = _cla_ativo(clan_id)
    origem = _pode_entrar(c, email, agora)
    if int(deposito) < int(c["deposito_minimo"] or 0):
        raise ErroCla(f"Este clã exige depósito mínimo de T$ {R.brl(int(c['deposito_minimo'])):.2f}.")
    if not _ajustar_membros(clan_id, +1, cfg["max_membros"]):
        raise ErroCla("O clã está lotado.")
    ck = f"dep:{clan_id}:{email}:{chave}"
    try:
        R.depositar(clan_id, email, int(deposito), ck, agora, exigir_membro=False)        # só segue com o depósito validado e lançado no livro
    except Exception:
        _ajustar_membros(clan_id, -1)
        raise
    try:
        try:
            banco._inserir("clan_members", {"id": f"{clan_id}|{email}", "clan_id": clan_id, "email": email, "cargo": "membro", "entrada_em": _iso(agora),
                                            "saida_em": None, "motivo_saida": None, "ativo": 1, "ultimo_acesso": _iso(agora)})
        except banco.Duplicado:                                                              # já foi membro antes: reativa a linha
            if not banco._atualizar_n("clan_members", {"id": f"{clan_id}|{email}", "ativo": 0}, {"cargo": "membro", "ativo": 1, "entrada_em": _iso(agora), "saida_em": None, "motivo_saida": None}):
                raise
    except Exception:
        R.resgatar_total(clan_id, email, f"desfaz:{ck}", agora)                              # sem membro, devolve o depósito e a vaga
        _ajustar_membros(clan_id, -1)
        raise ErroCla("Não foi possível concluir a entrada; seu depósito foi devolvido.")
    if origem == "convite":
        banco._atualizar_n("clan_invites", {"clan_id": clan_id, "para_email": email, "estado": "pendente"}, {"estado": "aceito"})
    _historico(clan_id, email, "entrou", {"origem": origem, "deposito": int(deposito)}, agora)
    return {"clan_id": clan_id, "cargo": "membro"}


def convidar(clan_id: str, autor: str, para_email: str, agora: datetime | None = None) -> dict:
    agora, cfg = _agora(agora), config()
    _cla_ativo(clan_id)
    _exigir(clan_id, autor, "convidar")
    para = seg.normalizar_email(para_email)
    if not banco._selecionar("contas", {"email": para}, ["id"], limite=1):
        raise ErroCla("Jogador não encontrado.")
    if meu_cla(para):
        raise ErroCla("Esse jogador já está em um clã.")
    try:
        banco._inserir("clan_invites", {"id": uuid.uuid4().hex, "clan_id": clan_id, "de_email": autor, "para_email": para, "estado": "pendente",
                                        "criado_em": _iso(agora), "expira_em": _iso(agora + timedelta(days=cfg["convite_dias"]))})
    except banco.Duplicado:
        old = banco._selecionar("clan_invites", {"clan_id": clan_id, "para_email": para, "estado": "pendente"}, None, limite=1)
        if old and old[0]["expira_em"] <= _iso(agora):
            banco._atualizar_n("clan_invites", {"id": old[0]["id"]}, {"estado": "expirado"})
            return convidar(clan_id, autor, para_email, agora)
        raise ErroCla("Já existe um convite pendente para esse jogador.")
    return {"ok": True}


def recusar_convite(clan_id: str, email: str) -> dict:
    banco._atualizar_n("clan_invites", {"clan_id": clan_id, "para_email": email, "estado": "pendente"}, {"estado": "recusado"})
    return {"ok": True}


def convites_meus(email: str, agora: datetime | None = None) -> list[dict]:
    agora = _agora(agora)
    out = []
    for i in banco._selecionar("clan_invites", {"para_email": email, "estado": "pendente"}, None, limite=50):
        c = cla(i["clan_id"])
        if c and c["estado"] == "ativo" and i["expira_em"] > _iso(agora):
            out.append({"clan_id": c["id"], "nome": c["nome"], "sigla": c["sigla"], "de": i["de_email"], "deposito_minimo": c["deposito_minimo"], "expira_em": i["expira_em"]})
    return out


def solicitar(clan_id: str, email: str, mensagem: str = "", agora: datetime | None = None) -> dict:
    agora = _agora(agora)
    _cla_ativo(clan_id)
    if meu_cla(email):
        raise ErroCla("Você já está em um clã.")
    try:
        banco._inserir("clan_join_requests", {"id": uuid.uuid4().hex, "clan_id": clan_id, "email": email, "mensagem": str(mensagem)[:200], "estado": "pendente", "criado_em": _iso(agora)})
    except banco.Duplicado:
        raise ErroCla("Você já tem uma solicitação pendente neste clã.")
    return {"ok": True}


def solicitacoes(clan_id: str, autor: str) -> list[dict]:
    _exigir(clan_id, autor, "decidir_solicitacao")
    return banco._selecionar("clan_join_requests", {"clan_id": clan_id, "estado": "pendente"}, ["id", "email", "mensagem", "criado_em"], ordem="criado_em", limite=100)


def decidir_solicitacao(clan_id: str, autor: str, solicitacao_id: str, aceitar: bool, agora: datetime | None = None) -> dict:
    agora = _agora(agora)
    _exigir(clan_id, autor, "decidir_solicitacao")
    n = banco._atualizar_n("clan_join_requests", {"id": solicitacao_id, "clan_id": clan_id, "estado": "pendente"},
                           {"estado": "aceito" if aceitar else "recusado", "decidido_por": autor, "decidido_em": _iso(agora)})
    if not n:
        raise ErroCla("Solicitação não encontrada ou já decidida.")
    return {"ok": True}                                                   # aceitar libera a entrada; quem solicitou ainda precisa fazer o depósito


# ------------------------------------------------------------------ cargos e liderança
def definir_cargo(clan_id: str, autor: str, alvo: str, cargo: str, agora: datetime | None = None) -> dict:
    agora = _agora(agora)
    if cargo not in ("oficial", "veterano", "membro"):
        raise ErroCla("Cargo inválido (a liderança só muda por transferência).")
    _cla_ativo(clan_id)
    a = _exigir(clan_id, autor, "promover")
    m = membro(clan_id, alvo)
    if not m or alvo == autor or m["cargo"] == "lider":
        raise ErroCla("Membro inválido para essa mudança.")
    if m["cargo"] == cargo:
        return {"cargo": cargo}
    banco._atualizar_n("clan_members", {"id": m["id"], "ativo": 1}, {"cargo": cargo})
    _historico(clan_id, alvo, "promovido" if CARGOS.index(cargo) < CARGOS.index(m["cargo"]) else "rebaixado", {"de": m["cargo"], "para": cargo, "por": autor}, agora)
    return {"cargo": cargo}


def transferir_lideranca(clan_id: str, autor: str, novo: str, agora: datetime | None = None, motivo: str = "transferência pelo líder") -> dict:
    agora = _agora(agora)
    _cla_ativo(clan_id)
    _exigir(clan_id, autor, "transferir_lideranca")
    alvo = membro(clan_id, novo)
    if not alvo or novo == autor:
        raise ErroCla("Escolha outro membro ativo do clã.")
    return _trocar_lider(clan_id, autor, novo, motivo, agora)


def _trocar_lider(clan_id: str, antigo: str | None, novo: str, motivo: str, agora: datetime) -> dict:
    if antigo and not banco._atualizar_n("clan_members", {"clan_id": clan_id, "email": antigo, "ativo": 1, "cargo": "lider"}, {"cargo": "oficial"}):
        raise ErroCla("A liderança mudou enquanto você pedia; confira e tente de novo.")
    # índice único: nunca dois líderes. O novo líder ganha PRAZO NOVO de presença: sem isso, quem assumiu sem abrir o clã há 30 dias seria deposto pela sucessão automática na hora
    if not banco._atualizar_n("clan_members", {"clan_id": clan_id, "email": novo, "ativo": 1}, {"cargo": "lider", "ultimo_acesso": _iso(agora)}):
        if antigo:
            banco._atualizar_n("clan_members", {"clan_id": clan_id, "email": antigo, "ativo": 1}, {"cargo": "lider"})      # desfaz: o clã nunca fica sem líder
        raise ErroCla("O novo líder não é mais membro ativo do clã.")
    banco._atualizar("clan_clans", {"id": clan_id}, {"lider": novo, "atualizado": _iso(agora)})
    banco._inserir("clan_leader_log", {"id": uuid.uuid4().hex, "clan_id": clan_id, "de_email": antigo, "para_email": novo, "motivo": motivo[:200], "criado_em": _iso(agora)})
    _historico(clan_id, novo, "lider_alterado", {"de": antigo, "motivo": motivo}, agora)
    return {"lider": novo}


def editar(clan_id: str, autor: str, campos: dict, agora: datetime | None = None) -> dict:
    agora = _agora(agora)
    _exigir(clan_id, autor, "editar_cla")
    c = _cla_ativo(clan_id)
    novo = {k: campos.get(k, c.get(k)) for k in ("nome", "sigla", "lema", "descricao", "brasao", "capa", "publico", "deposito_minimo")}
    novo["regras"] = campos.get("regras") or (banco._de_js(c["regras"]) if c.get("regras") else {})
    v = _validar_dados(novo, config())
    for col in ("nome_norm", "sigla_norm"):
        o = banco._selecionar("clan_clans", {col: v[col], "estado": "ativo"}, ["id"], limite=2)
        if any(x["id"] != clan_id for x in o):
            raise ErroCla("Nome ou sigla já em uso por outro clã.")
    try:
        banco._atualizar("clan_clans", {"id": clan_id}, {**v, "atualizado": _iso(agora)})
    except banco.Duplicado:
        raise ErroCla("Nome ou sigla já em uso por outro clã.")
    return {"ok": True}


# ------------------------------------------------------------------ saída
def _encerrar_membro(clan_id: str, email: str, motivo: str, chave_resgate: str, agora: datetime, expulsao: bool = False) -> dict:
    """Resgate integral da Reserva (Carteira do próprio membro) → membro inativo → vaga devolvida. Idempotente."""
    pago = 0
    if R.conta_aberta(clan_id, email) or banco._selecionar("clan_reserve_ledger", {"chave": chave_resgate}, ["id"], limite=1):
        pago = R.resgatar_total(clan_id, email, chave_resgate, agora, expulsao=expulsao)["pago"]
    if banco._atualizar_n("clan_members", {"clan_id": clan_id, "email": email, "ativo": 1}, {"ativo": 0, "saida_em": _iso(agora), "motivo_saida": motivo}):
        _ajustar_membros(clan_id, -1)
        _historico(clan_id, email, "expulso" if expulsao else "saiu", {"motivo": motivo, "devolvido": pago}, agora)
    retirar_de_guerras(clan_id, email, "expulso" if expulsao else "saiu do clã", agora)      # idempotente: roda de novo se a queda foi entre os passos
    return {"devolvido": pago}


ESTADOS_GUERRA_VIVA = ["desafio", "escalacao", "sabado", "domingo"]


def retirar_de_guerras(clan_id: str, email: str, motivo: str, agora: datetime) -> int:
    """Quem deixa o clã (saída ou expulsão) sai das escalações das guerras em andamento e perde o gráfico que estava aberto (vale 0). O que já foi jogado e fechado
    continua no placar (resultado esportivo). Devolve em quantas guerras estava escalado."""
    n = 0
    for col in ("a_clan", "b_clan"):
        for b in banco._selecionar("clan_battles", {col: clan_id, "estado": ("in", ESTADOS_GUERRA_VIVA)}, ["id"], limite=5):
            tirou = banco._atualizar_n("clan_battle_rosters", {"battle_id": b["id"], "clan_id": clan_id, "email": email, "ativo": 1}, {"ativo": 0})
            banco._atualizar_n("clan_battle_matches", {"battle_id": b["id"], "email": email, "estado": "aberta"}, {"estado": "desistiu", "finalizada_em": _iso(agora)})
            if tirou:
                n += 1
                _historico(clan_id, email, "escalacao_invalidada", {"guerra": b["id"], "motivo": motivo}, agora)
    return n


def cancelar_guerras_do_cla(clan_id: str, motivo: str, agora: datetime) -> int:
    """Clã dissolvido: as guerras vivas dele são canceladas, sem penalidade para o adversário."""
    n = 0
    for col in ("a_clan", "b_clan"):
        for b in banco._selecionar("clan_battles", {col: clan_id, "estado": ("in", ESTADOS_GUERRA_VIVA)}, ["id", "estado"], limite=5):
            if banco._atualizar_n("clan_battles", {"id": b["id"], "estado": b["estado"]}, {"estado": "cancelada", "motivo_fim": motivo, "atualizado": _iso(agora)}):
                banco._atualizar_n("clan_battle_matches", {"battle_id": b["id"], "estado": "aberta"}, {"estado": "desistiu", "finalizada_em": _iso(agora)})
                n += 1
    return n


def sair(clan_id: str, email: str, agora: datetime | None = None) -> dict:
    agora = _agora(agora)
    m = membro(clan_id, email)
    if not m:
        raise ErroCla("Você não é membro deste clã.")
    if m["cargo"] == "lider":
        outros = [x for x in banco._selecionar("clan_members", {"clan_id": clan_id, "ativo": 1}, ["email"], limite=50) if x["email"] != email]
        if outros:
            raise ErroCla("Antes de sair, transfira a liderança para outro membro.")
    r = _encerrar_membro(clan_id, email, "saída voluntária", f"saida:{clan_id}:{email}:{m['entrada_em']}", agora)
    if m["cargo"] == "lider":                                                # último membro: o clã é encerrado (não havia mais ninguém a quem dar conta)
        banco._atualizar("clan_clans", {"id": clan_id}, {"estado": "dissolvido", "atualizado": _iso(agora)})
        _historico(clan_id, email, "dissolvido", {}, agora)
        cancelar_guerras_do_cla(clan_id, "clã dissolvido (sem penalidade)", agora)
    return r


# ------------------------------------------------------------------ expulsão por votação
def _elegiveis(clan_id: str, alvo: str, agora: datetime, cfg: dict) -> list[str]:
    corte = _iso(agora - timedelta(days=cfg["voto_dias_minimos"]))
    return sorted(m["email"] for m in banco._selecionar("clan_members", {"clan_id": clan_id, "ativo": 1}, ["email", "entrada_em"], limite=50)
                  if m["email"] != alvo and m["entrada_em"] <= corte)


def abrir_expulsao(clan_id: str, autor: str, alvo: str, motivo: str, agora: datetime | None = None) -> dict:
    agora, cfg = _agora(agora), config()
    _cla_ativo(clan_id)
    _exigir(clan_id, autor, "abrir_expulsao")
    m = membro(clan_id, alvo)
    if not m or alvo == autor or m["cargo"] == "lider":
        raise ErroCla("Não é possível abrir expulsão contra esse membro.")
    motivo = str(motivo or "").strip()
    if len(motivo) < 10:
        raise ErroCla("Descreva o motivo (mínimo de 10 caracteres): ele fica registrado.")
    mn = norm(motivo)
    desde = _iso(agora - timedelta(days=cfg["revotar_dias"]))
    if banco._selecionar("clan_expulsion_votes", {"clan_id": clan_id, "alvo_email": alvo, "motivo_norm": mn, "criado_em": ("gte", desde)}, ["id"], limite=1):
        raise ErroCla(f"Já houve votação por esse motivo nos últimos {cfg['revotar_dias']} dias.")
    el = _elegiveis(clan_id, alvo, agora, cfg)
    if len(el) < 2:
        raise ErroCla("Não há membros elegíveis suficientes para votar.")
    defesa = agora + timedelta(hours=cfg["defesa_horas"])
    vid = uuid.uuid4().hex
    try:
        banco._inserir("clan_expulsion_votes", {"id": vid, "clan_id": clan_id, "alvo_email": alvo, "aberta_por": autor, "motivo": motivo[:300], "motivo_norm": mn[:300],
                                                "estado": "defesa", "defesa_ate": _iso(defesa), "encerra_em": _iso(defesa + timedelta(hours=cfg["votacao_horas"])),
                                                "elegiveis": len(el), "criado_em": _iso(agora)})
    except banco.Duplicado:
        raise ErroCla("Já existe uma votação aberta contra esse membro.")
    _historico(clan_id, alvo, "expulsao_aberta", {"votacao": vid, "por": autor, "motivo": motivo[:300]}, agora)
    return {"votacao_id": vid, "defesa_ate": _iso(defesa)}


def _votacao(vid: str, clan_id: str) -> dict:
    r = banco._selecionar("clan_expulsion_votes", {"id": vid, "clan_id": clan_id}, None, limite=1)
    if not r:
        raise ErroCla("Votação não encontrada.")
    return r[0]


def defender(clan_id: str, email: str, vid: str, texto: str, agora: datetime | None = None) -> dict:
    agora = _agora(agora)
    v = _votacao(vid, clan_id)
    if v["alvo_email"] != email or v["estado"] != "defesa" or _iso(agora) >= v["defesa_ate"]:
        raise ErroCla("A defesa só pode ser enviada pelo acusado, durante o prazo.")
    banco._atualizar_n("clan_expulsion_votes", {"id": vid}, {"defesa_texto": str(texto)[:500]})
    return {"ok": True}


def votar(clan_id: str, email: str, vid: str, voto: str, agora: datetime | None = None) -> dict:
    agora, cfg = _agora(agora), config()
    if voto not in ("sim", "nao"):
        raise ErroCla("Voto inválido.")
    v = _votacao(vid, clan_id)
    if v["estado"] in ("aprovada", "rejeitada", "sem_quorum", "cancelada"):
        raise ErroCla("Esta votação já foi encerrada.")
    if _iso(agora) < v["defesa_ate"]:
        raise ErroCla("A votação só abre depois do prazo de defesa do acusado.")
    if _iso(agora) >= v["encerra_em"]:
        raise ErroCla("O prazo desta votação acabou.")
    if email not in _elegiveis(clan_id, v["alvo_email"], datetime.fromisoformat(v["criado_em"].replace("Z", "+00:00")), cfg):
        raise ErroCla("Você não pode votar: é preciso ter pelo menos 7 dias no clã na abertura da votação (e o acusado não vota).")
    if v["estado"] == "defesa":
        banco._atualizar_n("clan_expulsion_votes", {"id": vid, "estado": "defesa"}, {"estado": "votando"})
    try:
        banco._inserir("clan_expulsion_ballots", {"id": f"{vid}|{email}", "votacao_id": vid, "email": email, "voto": voto, "criado_em": _iso(agora)})
    except banco.Duplicado:
        raise ErroCla("Você já votou.")
    return {"ok": True}


def apurar(clan_id: str, vid: str, agora: datetime | None = None, forcar: bool = False) -> dict:
    """Encerra a votação (prazo vencido ou todos votaram). Quórum: ≥50% dos elegíveis votaram; aprovação: ≥2/3 dos votos válidos. Aprovada → expulsão com resgate integral."""
    agora, cfg = _agora(agora), config()
    v = _votacao(vid, clan_id)
    if v["estado"] in ("aprovada", "rejeitada", "sem_quorum", "cancelada"):
        return {"estado": v["estado"], "ja_encerrada": True}
    votos = banco._selecionar("clan_expulsion_ballots", {"votacao_id": vid}, ["voto"], limite=100)
    sim, nao = sum(1 for x in votos if x["voto"] == "sim"), sum(1 for x in votos if x["voto"] == "nao")
    todos = len(votos) >= int(v["elegiveis"])
    if _iso(agora) < v["encerra_em"] and not todos and not forcar:
        return {"estado": v["estado"], "parcial": {"sim": sim, "nao": nao, "elegiveis": v["elegiveis"]}}
    quorum = (sim + nao) * 100 >= cfg["quorum_pct"] * int(v["elegiveis"])
    aprovada = quorum and (sim + nao) > 0 and sim * 100 >= cfg["aprovacao_pct"] * (sim + nao)
    novo = "aprovada" if aprovada else ("sem_quorum" if not quorum else "rejeitada")
    if not banco._atualizar_n("clan_expulsion_votes", {"id": vid, "estado": v["estado"]}, {"estado": novo, "sim": sim, "nao": nao, "encerrada_em": _iso(agora)}):
        return {"estado": novo, "ja_encerrada": True}                       # outro processo encerrou primeiro
    _historico(clan_id, v["alvo_email"], "expulsao_" + novo, {"votacao": vid, "sim": sim, "nao": nao, "elegiveis": v["elegiveis"]}, agora)
    if aprovada:
        _encerrar_membro(clan_id, v["alvo_email"], f"expulso por votação ({sim} a {nao}): {v['motivo'][:120]}", f"expulsao:{vid}", agora, expulsao=True)
    return {"estado": novo, "sim": sim, "nao": nao}


def apurar_pendentes(agora: datetime | None = None) -> int:
    agora = _agora(agora)
    n = 0
    for st in ("defesa", "votando"):
        for v in banco._selecionar("clan_expulsion_votes", {"estado": st, "encerra_em": ("lte", _iso(agora))}, ["id", "clan_id"], limite=500):
            apurar(v["clan_id"], v["id"], agora)
            n += 1
    return n


# ------------------------------------------------------------------ consulta: lista, busca, ranking, detalhe, presença
def _publico(c: dict) -> dict:
    return {k: c[k] for k in ("id", "nome", "sigla", "lema", "descricao", "brasao", "capa", "publico", "deposito_minimo", "nivel", "pontos_guerra", "membros")}


def listar(busca: str = "", pagina: int = 0, por_pagina: int = 20, ordem: str = "nivel") -> dict:
    """Clãs ativos para busca e ranking (públicos e privados aparecem na lista; só o conteúdo interno é restrito). Paginado."""
    por_pagina = max(1, min(int(por_pagina), 50))
    f: dict = {"estado": "ativo"}
    if busca:
        f["nome_norm"] = ("contem", norm(busca))
    cols = ["id", "nome", "sigla", "lema", "descricao", "brasao", "capa", "publico", "deposito_minimo", "nivel", "pontos_guerra", "membros"]
    col = {"nivel": "pontos_guerra", "membros": "membros", "nome": "nome_norm"}.get(ordem, "pontos_guerra")
    rows = banco._selecionar("clan_clans", f, cols + ["nome_norm"], ordem=col, desc=(col != "nome_norm"), limite=por_pagina * (int(pagina) + 1) + 1)
    inicio = por_pagina * int(pagina)
    itens = [{k: r[k] for k in cols} for r in rows[inicio:inicio + por_pagina]]
    for i, it in enumerate(itens, inicio + 1):
        it["posicao"] = i
    return {"itens": itens, "tem_mais": len(rows) > inicio + por_pagina}


def detalhe(clan_id: str, email: str, agora: datetime | None = None) -> dict:
    """Clã + (se for membro) a lista de membros com cargo e presença. Sem saldos: nem o líder enxerga o dinheiro de ninguém."""
    agora, cfg = _agora(agora), config()
    c = cla(clan_id)
    if not c or c["estado"] != "ativo":
        raise ErroCla("Clã não encontrado.")
    out = {**_publico(c), "regras": banco._de_js(c["regras"]) if c.get("regras") else {}, "lider": c["lider"] if membro(clan_id, email) else None}
    m = membro(clan_id, email)
    out["meu_cargo"] = m["cargo"] if m else None
    if m:
        limite = _iso(agora - timedelta(seconds=cfg["online_segundos"]))
        rows = banco._selecionar("clan_members", {"clan_id": clan_id, "ativo": 1}, ["email", "cargo", "entrada_em", "ultimo_acesso"], ordem="entrada_em", limite=50)
        nomes = {r["email"]: r["nome"] for r in banco._selecionar("contas", {"email": ("in", [x["email"] for x in rows])}, ["email", "nome"], limite=50)} if rows else {}
        out["membros_lista"] = [{"email": r["email"], "nome": nomes.get(r["email"], r["email"].split("@")[0]), "cargo": r["cargo"], "desde": r["entrada_em"],
                                 "online": bool(r["ultimo_acesso"] and r["ultimo_acesso"] >= limite)} for r in rows]
    return out


def batimento(clan_id: str, email: str, agora: datetime | None = None) -> bool:
    """Presença: grava `ultimo_acesso` no máximo uma vez por minuto por membro (uma escrita barata)."""
    agora, cfg = _agora(agora), config()
    corte = _iso(agora - timedelta(seconds=cfg["batimento_segundos"]))
    return bool(banco._atualizar_n("clan_members", {"clan_id": clan_id, "email": email, "ativo": 1, "ultimo_acesso": ("lt", corte)}, {"ultimo_acesso": _iso(agora)}))


def historico(clan_id: str, email: str, limite: int = 50, antes: str | None = None) -> list[dict]:
    if not membro(clan_id, email):
        raise ErroCla("Só membros veem o histórico.")
    f: dict = {"clan_id": clan_id}
    if antes:
        f["criado_em"] = ("lt", antes)
    return banco._selecionar("clan_history", f, ["tipo", "email", "detalhe", "criado_em"], ordem="criado_em", desc=True, limite=max(1, min(int(limite), 100)))


def votacoes(clan_id: str, email: str) -> list[dict]:
    if not membro(clan_id, email):
        raise ErroCla("Só membros veem as votações.")
    return banco._selecionar("clan_expulsion_votes", {"clan_id": clan_id}, ["id", "alvo_email", "motivo", "estado", "defesa_ate", "encerra_em", "elegiveis", "sim", "nao", "defesa_texto"],
                             ordem="criado_em", desc=True, limite=20)


# ------------------------------------------------------------------ progressão permanente (pontos de guerra; usada pelas Guerras)
def creditar_pontos_guerra(clan_id: str, pontos: int) -> int:
    """Soma pontos permanentes (nunca diminuem) e recalcula o nível. Separado do ranking competitivo e sem bônus de rentabilidade por nível."""
    for _ in range(10):
        c = cla(clan_id)
        if not c or pontos <= 0:
            return 0
        novo = int(c["pontos_guerra"]) + int(pontos)
        if banco._atualizar_n("clan_clans", {"id": clan_id, "pontos_guerra": int(c["pontos_guerra"])}, {"pontos_guerra": novo, "nivel": nivel_por_pontos(novo)}):
            return novo
    return 0


# ------------------------------------------------------------------ recuperação
def reparar_orfaos(agora: datetime | None = None) -> dict:
    """Conserta quedas no meio da entrada/criação: contadores de vaga errados, e contas da Reserva abertas sem membro (devolve o depósito)."""
    agora, cfg = _agora(agora), config()
    corte = _iso(agora - timedelta(minutes=cfg["orfao_minutos"]))
    feito = {"contadores": 0, "depositos_devolvidos": 0, "clas_desfeitos": 0}
    for c in banco._selecionar_todos("clan_clans", {"estado": "ativo"}, ["id", "membros", "criado_em", "lider"]):
        ativos = {m["email"] for m in banco._selecionar("clan_members", {"clan_id": c["id"], "ativo": 1}, ["email"], limite=50)}
        contas = banco._selecionar("clan_reserve_accounts", {"clan_id": c["id"]}, ["email", "encerrada_em", "aberta_em"], limite=200)
        for ct in contas:
            if not ct.get("encerrada_em") and ct["email"] not in ativos and ct["aberta_em"] <= corte:
                R.resgatar_total(c["id"], ct["email"], f"orfao:{c['id']}:{ct['email']}:{ct['aberta_em']}", agora)       # depósito sem membro: devolve
                feito["depositos_devolvidos"] += 1
        if not ativos and c["criado_em"] <= corte:                       # criação interrompida (sem fundador): dissolve e devolve a taxa
            banco._atualizar("clan_clans", {"id": c["id"]}, {"estado": "dissolvido", "membros": 0, "atualizado": _iso(agora)})
            _estornar_taxa(c["lider"], c["id"], int(cfg["custo_criacao"]), agora)
            feito["clas_desfeitos"] += 1
            continue
        contas = banco._selecionar("clan_reserve_accounts", {"clan_id": c["id"]}, ["email", "encerrada_em", "aberta_em"], limite=200)     # relê: o loop acima pode ter devolvido depósitos
        abertas = {ct["email"] for ct in contas if not ct.get("encerrada_em")}
        pend = len(abertas - ativos)                                      # depósitos recentes ainda sem membro: entradas em curso, não mexe no contador
        esperado = len(ativos)
        if int(c["membros"]) != esperado and not pend:                    # sem entradas em curso: o contador tem que bater com os membros
            banco._atualizar_n("clan_clans", {"id": c["id"], "membros": int(c["membros"])}, {"membros": esperado})
            feito["contadores"] += 1
        if ativos and not any(m["cargo"] == "lider" for m in banco._selecionar("clan_members", {"clan_id": c["id"], "ativo": 1}, ["cargo"], limite=50)):
            novo = sorted(banco._selecionar("clan_members", {"clan_id": c["id"], "ativo": 1}, ["email", "cargo", "entrada_em"], limite=50),
                          key=lambda m: (CARGOS.index(m["cargo"]), m["entrada_em"]))[0]["email"]
            _trocar_lider(c["id"], None, novo, "líder ausente após falha: assumiu o membro mais graduado e antigo", agora)
    return feito
