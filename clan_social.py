"""Clãs · social: chat coletivo (polling), mural, mensagens privadas, denúncias/moderação/silenciamento/antispam e sucessão automática da liderança.

PRIVACIDADE E PERMISSÕES (aplicadas no servidor)
· Só membros ATIVOS do clã leem/escrevem no chat e no mural. Conversa privada: só os dois participantes leem; moderadores NÃO listam conversas privadas — quando uma
  mensagem privada é denunciada, a denúncia guarda só um trecho (a própria mensagem) e é só isso que o moderador vê.
· Nenhuma função daqui devolve saldo/Reserva de ninguém; oficiais e líder não têm acesso financeiro por este módulo.
· Moderação: oficial modera veteranos e membros; líder modera todos, exceto a si; ninguém modera o líder.
CUSTO: cada consulta de chat = 2 leituras (membro + mensagens novas, por índice). `proximo_ms` = 5000 (o app para de consultar em segundo plano).
SUCESSÃO: líder sem abrir o clã por 30 dias → 1º aviso aos 23 dias; aos 30: oficial ativo mais antigo assume; sem oficial ativo, votação de 72 h entre membros ativos (empate/sem voto → mais antigo).
"""
from __future__ import annotations

import time
import uuid
from datetime import datetime, timedelta, timezone

import banco
import clan_servico as S
import seguranca as seg

CHAVE_CFG = "clan_social"
CONFIG_PADRAO = {
    "poll_ms": 5000, "poll_minimo_ms": 2000,
    "msg_max": 500, "pagina_max": 50,
    "spam_rajada_n": 5, "spam_rajada_s": 10,          # no máximo 5 mensagens a cada 10 s
    "spam_janela_n": 30, "spam_janela_s": 300,        # e 30 a cada 5 min
    "spam_repetida_s": 30,                            # mesma mensagem repetida em 30 s é barrada
    "denuncias_para_ocultar": 3,                      # 3 membros diferentes denunciando ocultam a mensagem até a revisão
    "silencio_max_horas": 24 * 14,
    "fixados_max": 3, "mural_max": 2000, "titulo_max": 80,
    "sucessao_dias": 30, "sucessao_aviso_dias": 23, "sucessao_voto_horas": 72,
}


def config() -> dict:
    try:
        c = banco.cfg_ler_cache(CHAVE_CFG) or {}
    except Exception:
        c = {}
    return {**CONFIG_PADRAO, **{k: v for k, v in c.items() if k in CONFIG_PADRAO}}


def _iso(d): return seg.iso(d)
def _agora(a): return (a or seg.agora()).astimezone(timezone.utc)


def _membro(clan_id: str, email: str) -> dict:
    m = S.membro(clan_id, email)
    if not m:
        raise S.ErroCla("Só membros do clã podem fazer isso.")
    return m


def _limpo(txt: str, maximo: int) -> str:
    t = "".join(ch for ch in str(txt or "") if ch == "\n" or ch >= " ").strip()
    if not t:
        raise S.ErroCla("Escreva alguma coisa.")
    if len(t) > maximo:
        raise S.ErroCla(f"Máximo de {maximo} caracteres.")
    return t


def _notificar(email: str, dedup: str, titulo: str, texto: str, importancia: str = "media", dados: dict | None = None) -> None:
    try:
        banco.sis_notif_inserir(email, {"dedup": dedup, "categoria": "sistema", "importancia": importancia, "titulo": titulo, "texto": texto, "origem": "cla", "pagina": "cla", "dados": dados or {}})
    except Exception as e:
        banco.registrar_erro("clan_social.notificar", e)


# ------------------------------------------------------------------ silêncio e antispam
def silenciado_ate(clan_id: str, email: str, agora: datetime) -> str | None:
    rows = banco._selecionar("clan_moderation", {"clan_id": clan_id, "alvo_email": email, "tipo": "silenciar", "ate": ("gt", _iso(agora))}, ["ate"], ordem="ate", desc=True, limite=1)
    return rows[0]["ate"] if rows else None


def _antispam(clan_id: str, email: str, texto: str, agora: datetime, cfg: dict) -> None:
    recentes = banco._selecionar("clan_messages", {"clan_id": clan_id, "de_email": email, "criado_em": ("gte", _iso(agora - timedelta(seconds=cfg["spam_janela_s"])))},
                                 ["texto", "criado_em"], ordem="criado_em", desc=True, limite=cfg["spam_janela_n"] + 1)
    if len(recentes) >= cfg["spam_janela_n"]:
        raise S.ErroCla("Você enviou mensagens demais; espere alguns minutos.")
    rajada = _iso(agora - timedelta(seconds=cfg["spam_rajada_s"]))
    if sum(1 for r in recentes if r["criado_em"] >= rajada) >= cfg["spam_rajada_n"]:
        raise S.ErroCla("Calma: muitas mensagens em poucos segundos.")
    rep = _iso(agora - timedelta(seconds=cfg["spam_repetida_s"]))
    if any(r["texto"] == texto and r["criado_em"] >= rep for r in recentes):
        raise S.ErroCla("Mensagem repetida.")


def _enviar(clan_id: str, de: str, texto: str, para: str | None, chave: str | None, agora: datetime) -> dict:
    cfg = config()
    t = _limpo(texto, cfg["msg_max"])
    if chave:
        ja = banco._selecionar("clan_messages", {"clan_id": clan_id, "de_email": de, "chave": chave}, None, limite=1)
        if ja:
            return {"id": ja[0]["id"], "replay": True}
    ate = silenciado_ate(clan_id, de, agora)
    if ate:
        raise S.ErroCla(f"Você está silenciado até {ate[:16].replace('T', ' ')} (UTC).")
    _antispam(clan_id, de, t, agora, cfg)
    linha = {"id": uuid.uuid4().hex, "clan_id": clan_id, "canal": "privada" if para else "geral", "de_email": de, "para_email": para, "texto": t, "criado_em": _iso(agora),
             "chave": (chave or None), "conversa": "|".join(sorted([de, para])) if para else None, "removida": 0, "removida_por": None}
    try:
        banco._inserir("clan_messages", linha)
    except banco.Duplicado:
        return {"id": None, "replay": True}
    return {"id": linha["id"], "criado_em": linha["criado_em"]}


# ------------------------------------------------------------------ chat coletivo
_ULTIMA_CONSULTA: dict = {}
_ULTIMO_BATIMENTO: dict = {}


def _presenca(clan_id: str, email: str, agora: datetime) -> None:
    """Quem usa o chat também está presente: renova `ultimo_acesso` no máximo 1x por minuto por processo (sem consulta extra nas demais chamadas)."""
    k = (clan_id, email)
    t = time.monotonic()
    if t - _ULTIMO_BATIMENTO.get(k, -1e9) < 60:
        return
    if len(_ULTIMO_BATIMENTO) > 20000:
        _ULTIMO_BATIMENTO.clear()
    _ULTIMO_BATIMENTO[k] = t
    try:
        S.batimento(clan_id, email, agora)
    except Exception as e:
        banco.registrar_erro("clan_social.presenca", e)


def enviar_chat(clan_id: str, email: str, texto: str, chave: str | None = None, agora: datetime | None = None) -> dict:
    agora = _agora(agora)
    _membro(clan_id, email)
    _presenca(clan_id, email, agora)
    return _enviar(clan_id, email, texto, None, chave, agora)


def _pub(m: dict) -> dict:
    return {"id": m["id"], "de": m["de_email"], "texto": "" if m["removida"] else m["texto"], "removida": bool(m["removida"]), "em": m["criado_em"]}


def ler_chat(clan_id: str, email: str, depois: str | None = None, antes: str | None = None, limite: int = 30, agora: datetime | None = None) -> dict:
    """`depois` (inclusive): só o que chegou desde o cursor; o app descarta repetidas pelo id. `antes`: página anterior (rolar para cima). Sem nenhum: as mais recentes."""
    agora, cfg = _agora(agora), config()
    _membro(clan_id, email)
    _presenca(clan_id, email, agora)
    limite = max(1, min(int(limite), cfg["pagina_max"]))
    k = (clan_id, email)
    t = time.monotonic()
    if depois and t - _ULTIMA_CONSULTA.get(k, -1e9) < cfg["poll_minimo_ms"] / 1000:          # consulta rápida demais: devolve vazio sem ir ao banco
        return {"itens": [], "cursor": depois, "proximo_ms": cfg["poll_ms"], "limitado": True}
    if len(_ULTIMA_CONSULTA) > 20000:
        _ULTIMA_CONSULTA.clear()
    _ULTIMA_CONSULTA[k] = t
    f: dict = {"clan_id": clan_id, "canal": "geral"}
    if depois:
        f["criado_em"] = ("gte", depois)
    elif antes:
        f["criado_em"] = ("lt", antes)
    rows = banco._selecionar("clan_messages", f, ["id", "de_email", "texto", "criado_em", "removida"], ordem="criado_em", desc=not depois, limite=limite + 1)
    mais = len(rows) > limite and not depois
    rows = rows[:limite]
    rows.sort(key=lambda r: (r["criado_em"], r["id"]))
    cursor = rows[-1]["criado_em"] if rows else (depois or _iso(agora))
    return {"itens": [_pub(r) for r in rows], "cursor": cursor, "tem_mais_antigas": mais, "proximo_ms": cfg["poll_ms"]}


# ------------------------------------------------------------------ mensagens privadas
def enviar_privada(clan_id: str, de: str, para: str, texto: str, chave: str | None = None, agora: datetime | None = None) -> dict:
    agora = _agora(agora)
    _membro(clan_id, de)
    if para == de or not S.membro(clan_id, para):
        raise S.ErroCla("O destinatário precisa ser outro membro ativo do clã.")
    return _enviar(clan_id, de, texto, para, chave, agora)


def ler_privada(clan_id: str, email: str, com: str, antes: str | None = None, depois: str | None = None, limite: int = 30) -> dict:
    """Só quem participa da conversa lê (a chave `conversa` é montada com o próprio e-mail de quem pede)."""
    _membro(clan_id, email)
    conv = "|".join(sorted([email, com]))
    f: dict = {"clan_id": clan_id, "conversa": conv}
    if depois:
        f["criado_em"] = ("gte", depois)
    elif antes:
        f["criado_em"] = ("lt", antes)
    limite = max(1, min(int(limite), config()["pagina_max"]))
    rows = banco._selecionar("clan_messages", f, ["id", "de_email", "texto", "criado_em", "removida"], ordem="criado_em", desc=not depois, limite=limite + 1)
    mais = len(rows) > limite and not depois
    rows = sorted(rows[:limite], key=lambda r: (r["criado_em"], r["id"]))
    marcar_lido(clan_id, email, f"dm:{com}", rows[-1]["criado_em"] if rows else None)
    return {"itens": [_pub(r) for r in rows], "cursor": rows[-1]["criado_em"] if rows else depois, "tem_mais_antigas": mais, "proximo_ms": config()["poll_ms"]}


def marcar_lido(clan_id: str, email: str, escopo: str, ate: str | None, agora: datetime | None = None) -> None:
    if not ate:
        return
    rid = f"{clan_id}|{email}|{escopo}"
    if not banco._atualizar_n("clan_reads", {"id": rid, "visto_em": ("lt", ate)}, {"visto_em": ate}):
        try:
            banco._inserir("clan_reads", {"id": rid, "clan_id": clan_id, "email": email, "escopo": escopo, "visto_em": ate})
        except banco.Duplicado:
            pass


def nao_lidas(clan_id: str, email: str) -> dict:
    """Contadores para os selos do app (chat e privadas) com 3 consultas no máximo, sem varrer mensagens antigas."""
    _membro(clan_id, email)
    lidos = {r["escopo"]: r["visto_em"] for r in banco._selecionar("clan_reads", {"clan_id": clan_id, "email": email}, ["escopo", "visto_em"], limite=100)}
    chat = banco._selecionar("clan_messages", {"clan_id": clan_id, "canal": "geral", "criado_em": ("gt", lidos.get("chat", "0"))}, ["de_email"], limite=100)
    priv = banco._selecionar("clan_messages", {"clan_id": clan_id, "para_email": email, "canal": "privada"}, ["de_email", "criado_em"], ordem="criado_em", desc=True, limite=100)
    por: dict[str, int] = {}
    for m in priv:
        if m["criado_em"] > lidos.get(f"dm:{m['de_email']}", "0"):
            por[m["de_email"]] = por.get(m["de_email"], 0) + 1
    return {"chat": sum(1 for m in chat if m["de_email"] != email), "privadas": por}


# ------------------------------------------------------------------ mural
def publicar(clan_id: str, autor: str, texto: str, titulo: str = "", tipo: str = "comunicado", fixar: bool = False, chave: str | None = None, agora: datetime | None = None) -> dict:
    agora, cfg = _agora(agora), config()
    m = _membro(clan_id, autor)
    if m["cargo"] not in S.PERMISSOES["moderar"]:
        raise S.ErroCla("Só o líder e os oficiais publicam no mural.")
    if tipo not in ("comunicado", "aviso", "publicacao"):
        raise S.ErroCla("Tipo inválido.")
    t = _limpo(texto, cfg["mural_max"])
    if chave:
        ja = banco._selecionar("clan_announcements", {"clan_id": clan_id, "autor": autor, "chave": chave}, ["id"], limite=1)
        if ja:
            return {"id": ja[0]["id"], "replay": True}
    if fixar:
        _exigir_vaga_fixo(clan_id, cfg)
    if silenciado_ate(clan_id, autor, agora):
        raise S.ErroCla("Você está silenciado.")
    linha = {"id": uuid.uuid4().hex, "clan_id": clan_id, "autor": autor, "titulo": str(titulo or "")[:cfg["titulo_max"]], "texto": t, "fixado": 1 if fixar else 0,
             "tipo": tipo, "chave": chave or None, "criado_em": _iso(agora), "removido": 0}
    try:
        banco._inserir("clan_announcements", linha)
    except banco.Duplicado:
        return {"id": None, "replay": True}
    return {"id": linha["id"]}


def _exigir_vaga_fixo(clan_id: str, cfg: dict) -> None:
    if len(banco._selecionar("clan_announcements", {"clan_id": clan_id, "fixado": 1, "removido": 0}, ["id"], limite=cfg["fixados_max"] + 1)) >= cfg["fixados_max"]:
        raise S.ErroCla(f"No máximo {cfg['fixados_max']} publicações fixadas: desafixe uma antes.")


def fixar(clan_id: str, autor: str, pub_id: str, fixado: bool) -> dict:
    m = _membro(clan_id, autor)
    if m["cargo"] not in S.PERMISSOES["moderar"]:
        raise S.ErroCla("Só o líder e os oficiais fixam publicações.")
    if fixado:
        _exigir_vaga_fixo(clan_id, config())
    if not banco._atualizar_n("clan_announcements", {"id": pub_id, "clan_id": clan_id, "removido": 0}, {"fixado": 1 if fixado else 0}):
        raise S.ErroCla("Publicação não encontrada.")
    return {"ok": True}


def remover_publicacao(clan_id: str, autor: str, pub_id: str, agora: datetime | None = None) -> dict:
    agora = _agora(agora)
    m = _membro(clan_id, autor)
    p = banco._selecionar("clan_announcements", {"id": pub_id, "clan_id": clan_id}, ["autor"], limite=1)
    if not p or (m["cargo"] not in S.PERMISSOES["moderar"] and p[0]["autor"] != autor):
        raise S.ErroCla("Publicação não encontrada ou sem permissão.")
    banco._atualizar_n("clan_announcements", {"id": pub_id, "removido": 0}, {"removido": 1, "removido_por": autor, "fixado": 0})
    S._historico(clan_id, autor, "mural_removido", {"publicacao": pub_id}, agora)
    return {"ok": True}


def mural(clan_id: str, email: str, antes: str | None = None, limite: int = 20) -> dict:
    """Fixadas primeiro (no máximo 3) e depois as mais recentes, paginadas."""
    _membro(clan_id, email)
    cols = ["id", "autor", "titulo", "texto", "tipo", "fixado", "criado_em"]
    fixadas = [] if antes else banco._selecionar("clan_announcements", {"clan_id": clan_id, "fixado": 1, "removido": 0}, cols, ordem="criado_em", desc=True, limite=config()["fixados_max"])
    f: dict = {"clan_id": clan_id, "fixado": 0, "removido": 0}
    if antes:
        f["criado_em"] = ("lt", antes)
    limite = max(1, min(int(limite), 50))
    rows = banco._selecionar("clan_announcements", f, cols, ordem="criado_em", desc=True, limite=limite + 1)
    return {"fixadas": fixadas, "itens": rows[:limite], "tem_mais": len(rows) > limite}


# ------------------------------------------------------------------ denúncias e moderação
def _pode_moderar(clan_id: str, autor: str, alvo: str) -> dict:
    a = _membro(clan_id, autor)
    if a["cargo"] not in S.PERMISSOES["moderar"]:
        raise S.ErroCla("Você não tem permissão de moderação.")
    t = S.membro(clan_id, alvo)
    if not t or alvo == autor or t["cargo"] == "lider" or (a["cargo"] == "oficial" and t["cargo"] == "oficial"):
        raise S.ErroCla("Você não pode moderar esse membro.")
    return a


def denunciar(clan_id: str, autor: str, mensagem_id: str, motivo: str, agora: datetime | None = None) -> dict:
    agora, cfg = _agora(agora), config()
    _membro(clan_id, autor)
    msg = banco._selecionar("clan_messages", {"id": mensagem_id, "clan_id": clan_id}, None, limite=1)
    if not msg:
        raise S.ErroCla("Mensagem não encontrada.")
    msg = msg[0]
    if msg["canal"] == "privada" and autor not in (msg["de_email"], msg["para_email"]):
        raise S.ErroCla("Mensagem não encontrada.")                               # estranho não confirma nem a existência
    if msg["de_email"] == autor:
        raise S.ErroCla("Você não pode denunciar a própria mensagem.")
    try:
        banco._inserir("clan_moderation", {"id": uuid.uuid4().hex, "clan_id": clan_id, "tipo": "denuncia", "alvo_email": msg["de_email"], "mensagem_id": mensagem_id, "autor": autor,
                                           "motivo": str(motivo or "")[:300], "estado": "aberta", "trecho": msg["texto"][:500], "criado_em": _iso(agora)})
    except banco.Duplicado:
        return {"ok": True, "replay": True}
    if msg["canal"] == "geral":
        n = len(banco._selecionar("clan_moderation", {"mensagem_id": mensagem_id, "tipo": "denuncia"}, ["id"], limite=cfg["denuncias_para_ocultar"] + 1))
        if n >= cfg["denuncias_para_ocultar"] and banco._atualizar_n("clan_messages", {"id": mensagem_id, "removida": 0}, {"removida": 1, "removida_por": "auto:denuncias"}):
            S._historico(clan_id, msg["de_email"], "mensagem_ocultada_auto", {"mensagem": mensagem_id, "denuncias": n}, agora)
    return {"ok": True}


def denuncias(clan_id: str, autor: str) -> list[dict]:
    """Fila de moderação: só trecho denunciado, nunca a conversa."""
    a = _membro(clan_id, autor)
    if a["cargo"] not in S.PERMISSOES["moderar"]:
        raise S.ErroCla("Você não tem permissão de moderação.")
    return banco._selecionar("clan_moderation", {"clan_id": clan_id, "tipo": "denuncia", "estado": "aberta"}, ["id", "alvo_email", "mensagem_id", "autor", "motivo", "trecho", "criado_em"], ordem="criado_em", limite=100)


def silenciar(clan_id: str, autor: str, alvo: str, horas: int, motivo: str, agora: datetime | None = None) -> dict:
    agora, cfg = _agora(agora), config()
    _pode_moderar(clan_id, autor, alvo)
    h = int(horas)
    if not (1 <= h <= cfg["silencio_max_horas"]):
        raise S.ErroCla(f"O silêncio vai de 1 hora a {cfg['silencio_max_horas']} horas.")
    if len(str(motivo or "").strip()) < 5:
        raise S.ErroCla("Informe o motivo.")
    ate = _iso(agora + timedelta(hours=h))
    banco._inserir("clan_moderation", {"id": uuid.uuid4().hex, "clan_id": clan_id, "tipo": "silenciar", "alvo_email": alvo, "autor": autor, "motivo": str(motivo)[:300],
                                       "estado": "resolvida", "criado_em": _iso(agora), "ate": ate, "decidido_por": autor})
    S._historico(clan_id, alvo, "silenciado", {"por": autor, "ate": ate, "motivo": str(motivo)[:200]}, agora)
    _notificar(alvo, f"cla-silencio:{clan_id}:{ate}", "Você foi silenciado no clã", f"Você não pode enviar mensagens até {ate[:16].replace('T', ' ')} (UTC). Motivo: {str(motivo)[:120]}", "media")
    return {"ate": ate}


def remover_mensagem(clan_id: str, autor: str, mensagem_id: str, agora: datetime | None = None) -> dict:
    agora = _agora(agora)
    a = _membro(clan_id, autor)
    msg = banco._selecionar("clan_messages", {"id": mensagem_id, "clan_id": clan_id, "canal": "geral"}, ["de_email"], limite=1)
    if not msg:
        raise S.ErroCla("Mensagem não encontrada.")
    if msg[0]["de_email"] != autor:
        _pode_moderar(clan_id, autor, msg[0]["de_email"])
    banco._atualizar_n("clan_messages", {"id": mensagem_id, "removida": 0}, {"removida": 1, "removida_por": autor})
    banco._inserir("clan_moderation", {"id": uuid.uuid4().hex, "clan_id": clan_id, "tipo": "remover_mensagem", "alvo_email": msg[0]["de_email"], "mensagem_id": mensagem_id, "autor": autor,
                                       "motivo": "remoção", "estado": "resolvida", "criado_em": _iso(agora), "decidido_por": autor})
    return {"ok": True}


def resolver_denuncia(clan_id: str, autor: str, denuncia_id: str, decisao: str, horas: int = 0, agora: datetime | None = None) -> dict:
    """decisao: 'arquivar' | 'remover' | 'silenciar' | 'advertir'. Tudo fica registrado (a denúncia muda de estado, nada é apagado)."""
    agora = _agora(agora)
    a = _membro(clan_id, autor)
    if a["cargo"] not in S.PERMISSOES["moderar"]:
        raise S.ErroCla("Você não tem permissão de moderação.")
    d = banco._selecionar("clan_moderation", {"id": denuncia_id, "clan_id": clan_id, "tipo": "denuncia", "estado": "aberta"}, None, limite=1)
    if not d:
        raise S.ErroCla("Denúncia não encontrada ou já resolvida.")
    d = d[0]
    if decisao not in ("arquivar", "remover", "silenciar", "advertir"):
        raise S.ErroCla("Decisão inválida.")
    if decisao != "arquivar":
        _pode_moderar(clan_id, autor, d["alvo_email"])
    if not banco._atualizar_n("clan_moderation", {"id": denuncia_id, "estado": "aberta"}, {"estado": "arquivada" if decisao == "arquivar" else "resolvida", "decisao": decisao, "decidido_por": autor, "resolvido_em": _iso(agora)}):
        raise S.ErroCla("Denúncia já resolvida.")
    if decisao == "remover":
        banco._atualizar_n("clan_messages", {"id": d["mensagem_id"], "removida": 0}, {"removida": 1, "removida_por": autor})
    elif decisao == "silenciar":
        silenciar(clan_id, autor, d["alvo_email"], int(horas) or 24, d["motivo"] or "denúncia procedente", agora)
    elif decisao == "advertir":
        banco._inserir("clan_moderation", {"id": uuid.uuid4().hex, "clan_id": clan_id, "tipo": "advertencia", "alvo_email": d["alvo_email"], "autor": autor, "motivo": d["motivo"] or "advertência",
                                           "estado": "resolvida", "criado_em": _iso(agora), "decidido_por": autor})
        _notificar(d["alvo_email"], f"cla-adv:{denuncia_id}", "Advertência no clã", "Uma denúncia contra uma mensagem sua foi considerada procedente.", "media")
    S._historico(clan_id, d["alvo_email"], "denuncia_" + decisao, {"denuncia": denuncia_id, "por": autor}, agora)
    return {"ok": True, "decisao": decisao}


# ------------------------------------------------------------------ sucessão automática da liderança
def _ativo_desde(m: dict, corte: str) -> bool:
    return (m.get("ultimo_acesso") or m["entrada_em"]) >= corte


def _lider_de(ms: list[dict]) -> dict | None:
    return next((m for m in ms if m["cargo"] == "lider"), None)


def _lider_continua(clan_id: str, email: str) -> bool:
    return bool(banco._selecionar("clan_members", {"clan_id": clan_id, "email": email, "ativo": 1, "cargo": "lider"}, ["email"], limite=1))


def _lider_estavel(clan_id: str, tentativas: int = 6) -> str | None:
    """Líder atual lido com calma: durante uma troca em andamento (rebaixou o antigo, ainda não promoveu o novo) não há líder por alguns milissegundos; espera passar."""
    import time as _t
    for i in range(tentativas):
        r = banco._selecionar("clan_members", {"clan_id": clan_id, "ativo": 1, "cargo": "lider"}, ["email"], limite=1)
        if r:
            return r[0]["email"]
        _t.sleep(0.03 * (i + 1))
    return None


def _falha(clan_id: str, s: dict, motivo: str, ms: list[dict], agora: datetime, detalhe: dict | None = None) -> dict:
    """Sucessão que NÃO se concretizou: fecha o registro como cancelado COM o motivo (nunca como "concluída"), deixa rastro no histórico do clã e não mexe na liderança."""
    d = {**(banco._de_js(s["dados"]) if s.get("dados") else {}), "falha": motivo, **(detalhe or {})}
    banco._atualizar_n("clan_succession", {"id": s["id"], "estado": "aberta"}, {"estado": "cancelada", "concluida_em": _iso(agora), "dados": banco._js(d)})
    S._historico(clan_id, s["lider_antigo"], "sucessao_falhou", {"id": s["id"], "motivo": motivo, **(detalhe or {})}, agora)
    return {"estado": "cancelada", "motivo": motivo}


def _executar_troca(c: dict, s: dict, novo: str, motivo: str, ms: list[dict], agora: datetime, dados_extra: dict | None = None) -> dict:
    """Aplica a troca de liderança e SÓ DEPOIS marca o registro como concluído. Se a liderança já mudou por outro caminho, ou a troca falha, registra a falha explicitamente.
    Retomável: se uma queda ocorreu entre a troca e o registro, a próxima passada vê o novo líder e só completa o registro."""
    clan_id = c["id"]
    atual = _lider_de(banco._selecionar("clan_members", {"clan_id": clan_id, "ativo": 1}, ["email", "cargo", "entrada_em", "ultimo_acesso"], limite=50))
    atual_email = atual["email"] if atual else None
    if atual_email == novo and novo != s["lider_antigo"]:
        pass                                                                   # a troca já aconteceu (queda antes do registro): só completa
    elif atual_email != s["lider_antigo"]:
        return _falha(clan_id, s, "lider_mudou", ms, agora, {"lider_atual": atual_email, "candidato": novo})
    else:
        try:
            S._trocar_lider(clan_id, s["lider_antigo"], novo, motivo, agora)
        except S.ErroCla as e:
            if _lider_estavel(clan_id) != novo:                               # só é falha se a troca NÃO foi feita por outra execução simultânea
                return _falha(clan_id, s, "troca_recusada", ms, agora, {"erro": str(e), "candidato": novo})
    d = {**(banco._de_js(s["dados"]) if s.get("dados") else {}), **(dados_extra or {})}
    campos = {"estado": "concluida", "lider_novo": novo, "concluida_em": _iso(agora), "dados": banco._js(d)}
    if banco._atualizar_n("clan_succession", {"id": s["id"], "estado": "aberta"}, campos):
        _avisar_novo_lider(clan_id, novo, ms, agora)
    elif _lider_estavel(clan_id) == novo:                                      # outra execução fechou o registro como cancelado, mas a troca para `novo` aconteceu: corrige
        banco._atualizar_n("clan_succession", {"id": s["id"], "estado": "cancelada"}, {**campos, "dados": banco._js({**d, "corrigido": True})})
    return {"estado": "concluida", "metodo": s["metodo"], "lider": novo, **(dados_extra or {})}


def verificar_sucessao(clan_id: str, agora: datetime | None = None) -> dict:
    """Uma passada por clã (idempotente; rodada pelo job). Avisa aos 23 dias, aplica aos 30."""
    agora, cfg = _agora(agora), config()
    c = S.cla(clan_id)
    if not c or c["estado"] != "ativo":
        return {"estado": "inexistente"}
    ms = banco._selecionar("clan_members", {"clan_id": clan_id, "ativo": 1}, ["email", "cargo", "entrada_em", "ultimo_acesso"], limite=50)
    lider = _lider_de(ms)
    aberta = banco._selecionar("clan_succession", {"clan_id": clan_id, "estado": "aberta"}, None, limite=1)
    if not lider:
        return {"estado": "sem_lider"}                                        # o reparo do serviço cuida de clã sem líder
    ultimo = lider.get("ultimo_acesso") or lider["entrada_em"]
    dias = (agora - datetime.fromisoformat(ultimo.replace("Z", "+00:00"))).days
    if aberta:
        a = aberta[0]
        if a["metodo"] == "oficial":                                          # reivindicada e interrompida antes de concluir: retoma
            return _executar_troca(c, a, a["lider_novo"], f"sucessão automática: líder inativo há {a['inativo_dias']} dias; oficial mais antigo assumiu", ms, agora)
        if lider["email"] != a["lider_antigo"]:                               # a liderança mudou por outro caminho (transferência manual) durante a votação
            return _falha(clan_id, a, "lider_mudou", ms, agora, {"lider_atual": lider["email"]})
        if ultimo >= a["abre_em"]:                                            # o líder voltou: cancela
            banco._atualizar_n("clan_succession", {"id": a["id"], "estado": "aberta"}, {"estado": "cancelada", "concluida_em": _iso(agora)})
            S._historico(clan_id, lider["email"], "sucessao_cancelada", {"motivo": "líder voltou"}, agora)
            return {"estado": "cancelada"}
        if _iso(agora) >= a["encerra_em"]:
            return _apurar_sucessao(c, a, ms, agora, cfg)
        return {"estado": "votando"}
    if dias >= cfg["sucessao_dias"]:
        return _iniciar_sucessao(c, lider, ms, dias, agora, cfg)
    if dias >= cfg["sucessao_aviso_dias"]:
        falta = cfg["sucessao_dias"] - dias
        for m in ms:
            if m["cargo"] in ("lider", "oficial"):
                _notificar(m["email"], f"cla-suc-aviso:{clan_id}:{ultimo[:10]}:{m['email']}", "Liderança do clã em risco",
                           f"O líder está sem abrir o clã há {dias} dias. Em {falta} dia(s) a liderança passa automaticamente a outro membro.", "alta", {"clan_id": clan_id})
        return {"estado": "aviso", "dias": dias}
    return {"estado": "ok", "dias": dias}


def _iniciar_sucessao(c: dict, lider: dict, ms: list[dict], dias: int, agora: datetime, cfg: dict) -> dict:
    clan_id = c["id"]
    if not _lider_continua(clan_id, lider["email"]):                           # outra execução já trocou a liderança depois da nossa leitura
        return {"estado": "ja_feito"}
    corte = _iso(agora - timedelta(days=cfg["sucessao_dias"]))
    ativos = [m for m in ms if m["email"] != lider["email"] and _ativo_desde(m, corte)]
    oficiais = sorted([m for m in ativos if m["cargo"] == "oficial"], key=lambda m: (m["entrada_em"], m["email"]))
    # chave natural por líder + último acesso + DIA da tentativa: o job repetido/simultâneo no mesmo dia não duplica; uma tentativa falha pode ser refeita no dia seguinte
    sid = f"suc:{clan_id}:{lider['email']}:{(lider.get('ultimo_acesso') or lider['entrada_em'])[:10]}:{_iso(agora)[:10]}"
    base = {"id": sid, "clan_id": clan_id, "lider_antigo": lider["email"], "inativo_dias": dias, "abre_em": _iso(agora), "criado_em": _iso(agora),
            "candidatos": banco._js([m["email"] for m in (oficiais or ativos)])}
    if not ativos:
        return {"estado": "sem_candidatos"}                                    # ninguém ativo: nada a fazer (o clã fica como está)
    if oficiais:
        novo = oficiais[0]["email"]
        try:                                                                   # 1) reivindica (aberta + único por clã) 2) troca 3) conclui: o registro nunca afirma o que não aconteceu
            banco._inserir("clan_succession", {**base, "estado": "aberta", "metodo": "oficial", "lider_novo": novo,
                                               "criterio": "oficial ativo (30 dias) com maior tempo de clã; desempate pelo e-mail"})
        except banco.Duplicado:
            return {"estado": "ja_feito"}
        s = banco._selecionar("clan_succession", {"id": sid}, None, limite=1)[0]
        return _executar_troca(c, s, novo, f"sucessão automática: líder inativo há {dias} dias; oficial mais antigo assumiu", ms, agora)
    try:
        banco._inserir("clan_succession", {**base, "estado": "aberta", "metodo": "votacao", "encerra_em": _iso(agora + timedelta(hours=cfg["sucessao_voto_horas"])),
                                           "criterio": "votação entre membros ativos; empate ou sem votos: maior tempo de clã"})
    except banco.Duplicado:
        return {"estado": "ja_feito"}
    if not _lider_continua(clan_id, lider["email"]):                           # a liderança mudou entre a leitura e a abertura: fecha com motivo e NÃO avisa ninguém
        s = banco._selecionar("clan_succession", {"id": sid}, None, limite=1)[0]
        return _falha(clan_id, s, "lider_mudou", ms, agora)
    for m in ms:
        _notificar(m["email"], f"cla-suc-voto:{sid}:{m['email']}", "Votação para novo líder", f"O líder está inativo há {dias} dias. Vote no novo líder em até {cfg['sucessao_voto_horas']} horas.", "alta", {"clan_id": clan_id, "sucessao": sid})
    S._historico(clan_id, lider["email"], "sucessao_aberta", {"id": sid, "inativo_dias": dias}, agora)
    return {"estado": "votacao_aberta", "sucessao_id": sid}


def votar_sucessao(clan_id: str, email: str, sid: str, candidato: str, agora: datetime | None = None) -> dict:
    agora, cfg = _agora(agora), config()
    m = _membro(clan_id, email)
    s = banco._selecionar("clan_succession", {"id": sid, "clan_id": clan_id, "estado": "aberta"}, None, limite=1)
    if not s or _iso(agora) >= s[0]["encerra_em"]:
        raise S.ErroCla("Não há votação de liderança aberta.")
    if email == s[0]["lider_antigo"] or m["entrada_em"] > _iso(datetime.fromisoformat(s[0]["abre_em"].replace("Z", "+00:00")) - timedelta(days=S.config()["voto_dias_minimos"])):
        raise S.ErroCla("Você não pode votar: é preciso ter pelo menos 7 dias no clã (e o líder inativo não vota).")
    if candidato not in banco._de_js(s[0]["candidatos"]):
        raise S.ErroCla("Candidato inválido.")
    try:
        banco._inserir("clan_succession_ballots", {"id": f"{sid}|{email}", "sucessao_id": sid, "email": email, "candidato": candidato, "criado_em": _iso(agora)})
    except banco.Duplicado:
        raise S.ErroCla("Você já votou.")
    return {"ok": True}


def _apurar_sucessao(c: dict, s: dict, ms: list[dict], agora: datetime, cfg: dict) -> dict:
    clan_id = c["id"]
    cands = banco._de_js(s["candidatos"])
    votos: dict[str, int] = {}
    for b in banco._selecionar_todos("clan_succession_ballots", {"sucessao_id": s["id"]}, ["candidato"]):
        votos[b["candidato"]] = votos.get(b["candidato"], 0) + 1
    entrada = {m["email"]: m["entrada_em"] for m in ms}
    vivos = [e for e in cands if e in entrada]
    if not vivos:
        return _falha(clan_id, s, "sem_candidato_ativo", ms, agora)
    novo = sorted(vivos, key=lambda e: (-votos.get(e, 0), entrada[e], e))[0]
    return _executar_troca(c, s, novo, f"sucessão automática por votação ({votos.get(novo, 0)} voto(s)): líder inativo há {s['inativo_dias']} dias", ms, agora, {"votos": votos})


def _avisar_novo_lider(clan_id: str, novo: str, ms: list[dict], agora: datetime) -> None:
    for m in ms:
        _notificar(m["email"], f"cla-suc-fim:{clan_id}:{novo}:{_iso(agora)[:10]}:{m['email']}", "Novo líder no clã", "A liderança foi transferida automaticamente por inatividade do líder.", "media", {"clan_id": clan_id, "lider": novo})


def sucessao_atual(clan_id: str, email: str) -> dict | None:
    _membro(clan_id, email)
    r = banco._selecionar("clan_succession", {"clan_id": clan_id, "estado": "aberta"}, ["id", "lider_antigo", "candidatos", "encerra_em", "inativo_dias", "criterio"], limite=1)
    if not r:
        return None
    r[0]["candidatos"] = banco._de_js(r[0]["candidatos"])
    return r[0]


def verificar_todas(agora: datetime | None = None) -> dict:
    """Job: percorre os clãs ativos. Um clã com erro não trava os demais."""
    out: dict = {}
    for c in banco._selecionar_todos("clan_clans", {"estado": "ativo"}, ["id"]):
        try:
            r = verificar_sucessao(c["id"], agora)
        except Exception as e:
            banco.registrar_erro("clan_social.sucessao", e)
            r = {"estado": "erro"}
        out[r["estado"]] = out.get(r["estado"], 0) + 1
    return out
