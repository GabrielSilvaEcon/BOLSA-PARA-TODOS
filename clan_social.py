"""Clãs · social: chat coletivo (polling), mural, mensagens privadas, denúncias/moderação/silenciamento/antispam e sucessão automática da liderança.

PRIVACIDADE E PERMISSÕES (aplicadas no servidor)
· Conta de 16 e 17 anos só lê e escreve (chat, mural e privadas) se o responsável liberou; ninguém recebe mensagem de quem bloqueou (protecao.py).
· Só membros ATIVOS do clã leem/escrevem no chat e no mural. Conversa privada: só os dois participantes leem; moderadores NÃO listam conversas privadas — quando uma
  mensagem privada é denunciada, a denúncia guarda só um trecho (a própria mensagem) e é só isso que o moderador vê.
· Nenhuma função daqui devolve saldo/Reserva de ninguém; oficiais e líder não têm acesso financeiro por este módulo.
· Moderação: gestor (oficial) modera olheiros (veterano) e membros; líder modera todos, exceto a si; ninguém modera o líder.
CUSTO: cada consulta de chat = 2 leituras (membro + mensagens novas, por índice). `proximo_ms` = 5000 (o app para de consultar em segundo plano).
SUCESSÃO: líder sem abrir o clã por 30 dias → 1º aviso aos 23 dias; aos 30 assume, sem votação, o membro ativo de maior cargo (gestor, olheiro, membro); no empate, o mais antigo no clã.
"""
from __future__ import annotations

import time
import uuid
from datetime import datetime, timedelta, timezone

import banco
import clan_servico as S
import filtro_texto as FT
import moderacao as MO
import protecao as PT
import seguranca as seg
from paralelo import paralelo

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
    "sucessao_dias": 30, "sucessao_aviso_dias": 23,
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


def _exigir_conversa(email: str) -> None:
    if not PT.pode(email, "cla"):
        raise S.ErroCla(PT.MSG["cla"])


_BLOQUEADOS: dict[str, tuple[float, set[str]]] = {}


def _bloqueados(email: str) -> set[str]:
    """Códigos das contas que `email` bloqueou (guardado 30 s: o chat consulta a cada 5 s)."""
    k, t = f"{banco.ident_bd()}|{email}", time.monotonic()
    c = _BLOQUEADOS.get(k)
    if not c or t - c[0] > 30:
        eu = f"blq|{banco._h_conta(email)}|"
        if len(_BLOQUEADOS) > 20000:
            _BLOQUEADOS.clear()
        c = _BLOQUEADOS[k] = (t, {r["id"][len(eu):] for r in banco._cfg_prefixo(eu)})
    return c[1]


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


def _conferido(texto: str) -> str:
    """O texto como ele pode aparecer para os outros (filtro_texto.py)."""
    if (r := FT.recusa(texto)):
        raise S.ErroCla(r)
    return FT.cobrir(texto)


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
    MO.exigir_voz(de, S.ErroCla, agora)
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


def _chave_do_app(chave: str | None) -> str | None:
    """A chave que o app manda nunca se passa por um cartão de replay."""
    return f"app:{chave}" if chave and chave.startswith(_REPLAY) else chave


def enviar_chat(clan_id: str, email: str, texto: str, chave: str | None = None, agora: datetime | None = None) -> dict:
    agora = _agora(agora)
    _membro(clan_id, email)
    _exigir_conversa(email)
    _presenca(clan_id, email, agora)
    return _enviar(clan_id, email, _conferido(texto), None, _chave_do_app(chave), agora)


# O replay de um duelo é uma mensagem comum do chat (vale denúncia, remoção, silêncio e limite de envio). Os dados do cartão vão na `chave`:
# "replay|<partida>|<resultado>|<placar de quem mandou>|<placar do rival>|<ativo>". Repetir o mesmo replay dá a mesma chave, então não duplica.
_REPLAY = "replay|"
_RESULTADO = {"vitoria": "Vitória", "empate": "Empate", "derrota": "Derrota"}


def _t_ds(v: float) -> str:
    return ("−" if v < 0 else "") + "T$ " + f"{abs(v):,.2f}".replace(",", "x").replace(".", ",").replace("x", ".")


def _cartao_replay(chave: str | None) -> dict | None:
    c = str(chave or "").split("|", 5)
    if c[0] + "|" != _REPLAY or len(c) != 6:
        return None
    return {"pid": c[1], "resultado": c[2], "eu": float(c[3]), "adv": float(c[4]), "ativo": c[5]}


def enviar_replay(clan_id: str, email: str, partida: dict, agora: datetime | None = None) -> dict:
    """`partida`: o duelo como está no histórico de quem manda (historico_jogos.batalhas): os números nunca vêm do app."""
    agora = _agora(agora)
    _membro(clan_id, email)
    _exigir_conversa(email)
    _presenca(clan_id, email, agora)
    res, ativo = str(partida.get("resultado") or ""), str(partida.get("ativo") or "").replace("|", " ")[:40]
    eu, adv = (round(float((partida.get(k) or {}).get("placar") or 0), 2) for k in ("eu", "adv"))
    texto = f"🎬 Replay{f' em {ativo}' if ativo else ''}: {_RESULTADO.get(res, 'Duelo')}, {_t_ds(eu)} contra {_t_ds(adv)}"      # o que o app antigo mostra
    r = _enviar(clan_id, email, texto, None, f"{_REPLAY}{partida['id']}|{res}|{eu}|{adv}|{ativo}", agora)
    if r.get("replay"):
        raise S.ErroCla("Você já mandou este replay no chat do clã.")
    return r


def replay_do_chat(clan_id: str, email: str, msg_id: str) -> dict:
    """Qual partida abrir ao tocar no cartão, para quem pode ler o chat: {"pid", "de", "resultado", "ativo"}."""
    _membro(clan_id, email)
    _exigir_conversa(email)
    m = banco._selecionar("clan_messages", {"id": str(msg_id)[:40], "clan_id": clan_id, "canal": "geral", "removida": 0}, ["de_email", "chave"], limite=1)
    c = _cartao_replay(m[0]["chave"]) if m else None
    if not c or banco._h_conta(m[0]["de_email"]) in _bloqueados(email):
        raise S.ErroCla("Este replay não está mais disponível.")
    return {**c, "de": m[0]["de_email"]}


def _pub(m: dict) -> dict:
    c = None if m["removida"] else _cartao_replay(m.get("chave"))
    return {"id": m["id"], "de": m["de_email"], "texto": "" if m["removida"] else m["texto"], "removida": bool(m["removida"]), "em": m["criado_em"],
            **({"replay": {k: c[k] for k in ("resultado", "eu", "adv", "ativo")}} if c else {})}


def ler_chat(clan_id: str, email: str, depois: str | None = None, antes: str | None = None, limite: int = 30, agora: datetime | None = None) -> dict:
    """`depois` (inclusive): só o que chegou desde o cursor; o app descarta repetidas pelo id. `antes`: página anterior (rolar para cima). Sem nenhum: as mais recentes."""
    agora, cfg = _agora(agora), config()
    _membro(clan_id, email)
    _exigir_conversa(email)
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
    rows = banco._selecionar("clan_messages", f, ["id", "de_email", "texto", "criado_em", "removida", "chave"], ordem="criado_em", desc=not depois, limite=limite + 1)
    mais = len(rows) > limite and not depois
    rows = rows[:limite]
    rows.sort(key=lambda r: (r["criado_em"], r["id"]))
    cursor = rows[-1]["criado_em"] if rows else (depois or _iso(agora))
    fora = _bloqueados(email) if rows else set()
    return {"itens": [_pub(r) for r in rows if not fora or banco._h_conta(r["de_email"]) not in fora], "cursor": cursor, "tem_mais_antigas": mais, "proximo_ms": cfg["poll_ms"]}


# ------------------------------------------------------------------ mensagens privadas
def enviar_privada(clan_id: str, de: str, para: str, texto: str, chave: str | None = None, agora: datetime | None = None) -> dict:
    agora = _agora(agora)
    _membro(clan_id, de)
    if para == de or not S.membro(clan_id, para):
        raise S.ErroCla("O destinatário precisa ser outro membro ativo do clã.")
    a, b = banco._h_conta(de), banco._h_conta(para)
    if banco._bloqueio_entre(a, b):
        raise S.ErroCla(PT.MSG_OUTRO)
    if PT.protegida(de) or PT.protegida(para):             # 16 e 17 anos: só com amigos, e com as duas liberações do responsável
        import amigos as AM
        _exigir_conversa(de)
        if not PT.pode(de, "conversas"):
            raise S.ErroCla(PT.MSG["conversas"])
        if not (PT.pode(para, "conversas") and PT.pode(para, "cla")) or (banco.cfg_ler(f"amz|{a}|{b}") or {}).get("estado") != AM.AMIGOS:
            raise S.ErroCla(PT.MSG_OUTRO)
    return _enviar(clan_id, de, _conferido(texto), para, chave, agora)


def ler_privada(clan_id: str, email: str, com: str, antes: str | None = None, depois: str | None = None, limite: int = 30) -> dict:
    """Só quem participa da conversa lê (a chave `conversa` é montada com o próprio e-mail de quem pede)."""
    _membro(clan_id, email)
    _exigir_conversa(email)
    if not PT.pode(email, "conversas"):
        raise S.ErroCla(PT.MSG["conversas"])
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
    if not PT.pode(email, "cla"):
        _membro(clan_id, email)
        return {"chat": 0, "privadas": {}}
    par = paralelo({"eu": lambda: _membro(clan_id, email),
                    "lidos": lambda: banco._selecionar("clan_reads", {"clan_id": clan_id, "email": email}, ["escopo", "visto_em"], limite=100),
                    "priv": lambda: banco._selecionar("clan_messages", {"clan_id": clan_id, "para_email": email, "canal": "privada"}, ["de_email", "criado_em"], ordem="criado_em", desc=True, limite=100)})
    par["eu"].get()
    lidos = {r["escopo"]: r["visto_em"] for r in par["lidos"].get()}
    chat = banco._selecionar("clan_messages", {"clan_id": clan_id, "canal": "geral", "criado_em": ("gt", lidos.get("chat", "0"))}, ["de_email"], limite=100)
    priv = par["priv"].get()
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
        raise S.ErroCla("Só o líder e os gestores publicam no mural.")
    _exigir_conversa(autor)
    if tipo not in ("comunicado", "aviso", "publicacao"):
        raise S.ErroCla("Tipo inválido.")
    t, titulo = _conferido(_limpo(texto, cfg["mural_max"])), _conferido(str(titulo or ""))
    if chave:
        ja = banco._selecionar("clan_announcements", {"clan_id": clan_id, "autor": autor, "chave": chave}, ["id"], limite=1)
        if ja:
            return {"id": ja[0]["id"], "replay": True}
    if fixar:
        _exigir_vaga_fixo(clan_id, cfg)
    if silenciado_ate(clan_id, autor, agora):
        raise S.ErroCla("Você está silenciado.")
    MO.exigir_voz(autor, S.ErroCla, agora)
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
        raise S.ErroCla("Só o líder e os gestores fixam publicações.")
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
    cols = ["id", "autor", "titulo", "texto", "tipo", "fixado", "criado_em"]
    f: dict = {"clan_id": clan_id, "fixado": 0, "removido": 0}
    if antes:
        f["criado_em"] = ("lt", antes)
    limite = max(1, min(int(limite), 50))
    par = paralelo({"eu": lambda: _membro(clan_id, email), "rows": lambda: banco._selecionar("clan_announcements", f, cols, ordem="criado_em", desc=True, limite=limite + 1),
                    "fixadas": lambda: [] if antes else banco._selecionar("clan_announcements", {"clan_id": clan_id, "fixado": 1, "removido": 0}, cols, ordem="criado_em", desc=True, limite=config()["fixados_max"])})
    par["eu"].get()
    _exigir_conversa(email)
    fixadas, rows = par["fixadas"].get(), par["rows"].get()
    return {"fixadas": fixadas, "itens": rows[:limite], "tem_mais": len(rows) > limite}


# ------------------------------------------------------------------ denúncias e moderação
def _alcanca(meu: str, dele: str) -> bool:
    """O líder modera todos, menos outro líder; o gestor não modera outro gestor."""
    return dele != "lider" and not (meu == "oficial" and dele == "oficial")


def _pode_moderar(clan_id: str, autor: str, alvo: str) -> dict:
    a = _membro(clan_id, autor)
    if a["cargo"] not in S.PERMISSOES["moderar"]:
        raise S.ErroCla("Você não tem permissão de moderação.")
    t = S.membro(clan_id, alvo)
    if not t or alvo == autor or not _alcanca(a["cargo"], t["cargo"]):
        raise S.ErroCla("Você não pode moderar esse membro.")
    return a


def _para_a_administracao(clan_id: str, autor: str, msg: dict, motivo: str) -> None:
    """Denúncia grave, ou contra o líder ou um gestor (ninguém do clã a julgaria com isenção): vai também para a fila da administração."""
    import amigos as AM
    alvo = S.membro(clan_id, msg["de_email"])
    if motivo not in AM.GRAVES and (alvo or {}).get("cargo") not in S.PERMISSOES["moderar"]:
        return
    c = banco.sis_conta_por_email(autor) or {}
    try:
        banco.denunciar(banco.Ator(id=c.get("id") or "", email=autor, papel="usuario"), banco._h_conta(msg["de_email"]), motivo if motivo in AM.MOTIVOS else "outro",
                        "Mensagem no clã", msg["texto"], "cla", msg["id"])
    except AM.ErroAmigos as e:                             # quem nunca abriu o perfil não tem ficha: a denúncia segue no clã
        banco.registrar_erro("clan_social.administracao", e)


def denunciar(clan_id: str, autor: str, mensagem_id: str, motivo: str, agora: datetime | None = None) -> dict:
    """`motivo`: um código de amigos.MOTIVOS; o app antigo manda o texto pronto."""
    import amigos as AM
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
                                           "motivo": AM.MOTIVOS.get(motivo, str(motivo or ""))[:300], "estado": "aberta", "trecho": msg["texto"][:500], "criado_em": _iso(agora)})
    except banco.Duplicado:
        return {"ok": True, "replay": True}
    _para_a_administracao(clan_id, autor, msg, motivo)
    if msg["canal"] == "geral":
        n = len(banco._selecionar("clan_moderation", {"mensagem_id": mensagem_id, "tipo": "denuncia"}, ["id"], limite=cfg["denuncias_para_ocultar"] + 1))
        if n >= cfg["denuncias_para_ocultar"] and banco._atualizar_n("clan_messages", {"id": mensagem_id, "removida": 0}, {"removida": 1, "removida_por": "auto:denuncias"}):
            S._historico(clan_id, msg["de_email"], "mensagem_ocultada_auto", {"mensagem": mensagem_id, "denuncias": n}, agora)
    return {"ok": True}


def denuncias(clan_id: str, autor: str) -> list[dict]:
    """Fila de moderação: uma linha por mensagem denunciada, só com o trecho. Quem denunciou nunca sai daqui, e ninguém recebe a denúncia contra si."""
    a = _membro(clan_id, autor)
    if a["cargo"] not in S.PERMISSOES["moderar"]:
        raise S.ErroCla("Você não tem permissão de moderação.")
    fila: dict[str, dict] = {}
    for r in banco._selecionar("clan_moderation", {"clan_id": clan_id, "tipo": "denuncia", "estado": "aberta"}, ["id", "alvo_email", "mensagem_id", "motivo", "trecho", "criado_em"], ordem="criado_em", limite=100):
        if r["alvo_email"] == autor:
            continue
        d = fila.setdefault(r["mensagem_id"], {**r, "quantas": 0, "motivos": []})
        d["quantas"] += 1
        if r["motivo"] and r["motivo"] not in d["motivos"]:
            d["motivos"].append(r["motivo"])
    itens = list(fila.values())
    if itens:
        alvos = sorted({d["alvo_email"] for d in itens})
        cargos = {r["email"]: r["cargo"] for r in banco._selecionar("clan_members", {"clan_id": clan_id, "ativo": 1, "email": ("in", alvos)}, ["email", "cargo"], limite=100)}
        nomes = {r["email"]: r["nome"] for r in banco._selecionar("contas", {"email": ("in", alvos)}, ["email", "nome"], limite=100)}
        for d in itens:
            c = d["cargo"] = cargos.get(d["alvo_email"])                          # None = já saiu do clã
            d["nome"] = nomes.get(d["alvo_email"]) or "Jogador"
            d["pode_punir"] = bool(c) and _alcanca(a["cargo"], c)
    return itens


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
    if d["alvo_email"] == autor:
        raise S.ErroCla("Você não pode decidir uma denúncia contra você.")
    if decisao != "arquivar":
        _pode_moderar(clan_id, autor, d["alvo_email"])
    fim = {"estado": "arquivada" if decisao == "arquivar" else "resolvida", "decisao": decisao, "decidido_por": autor, "resolvido_em": _iso(agora)}
    if not banco._atualizar_n("clan_moderation", {"id": denuncia_id, "estado": "aberta"}, fim):
        raise S.ErroCla("Denúncia já resolvida.")
    banco._atualizar_n("clan_moderation", {"clan_id": clan_id, "tipo": "denuncia", "mensagem_id": d["mensagem_id"], "estado": "aberta"}, fim)   # as outras denúncias da mesma mensagem
    if decisao == "remover":
        banco._atualizar_n("clan_messages", {"id": d["mensagem_id"], "removida": 0}, {"removida": 1, "removida_por": autor})
    elif decisao == "silenciar":
        silenciar(clan_id, autor, d["alvo_email"], int(horas) or 24, d["motivo"] if len(str(d["motivo"] or "").strip()) >= 5 else "denúncia procedente", agora)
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
        if a["metodo"] == "votacao":                                          # aberta na regra antiga (por voto): fecha; a próxima passada já escolhe pelo cargo
            return _falha(clan_id, a, "votacao_extinta", ms, agora)
        return _executar_troca(c, a, a["lider_novo"], f"sucessão automática: líder inativo há {a['inativo_dias']} dias", ms, agora)      # interrompida antes de concluir: retoma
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
    ativos = sorted([m for m in ms if m["email"] != lider["email"] and _ativo_desde(m, corte)], key=lambda m: (S.CARGOS.index(m["cargo"]), m["entrada_em"], m["email"]))
    if not ativos:
        return {"estado": "sem_candidatos"}                                    # ninguém ativo: nada a fazer (o clã fica como está)
    novo = ativos[0]["email"]
    # chave natural por líder + último acesso + DIA da tentativa: o job repetido/simultâneo no mesmo dia não duplica; uma tentativa falha pode ser refeita no dia seguinte
    sid = f"suc:{clan_id}:{lider['email']}:{(lider.get('ultimo_acesso') or lider['entrada_em'])[:10]}:{_iso(agora)[:10]}"
    try:                                                                       # 1) reivindica (aberta + único por clã) 2) troca 3) conclui: o registro nunca afirma o que não aconteceu
        banco._inserir("clan_succession", {"id": sid, "clan_id": clan_id, "lider_antigo": lider["email"], "inativo_dias": dias, "abre_em": _iso(agora), "criado_em": _iso(agora),
                                           "candidatos": banco._js([m["email"] for m in ativos]), "estado": "aberta", "metodo": "criterio", "lider_novo": novo,
                                           "criterio": "membro ativo (30 dias) de maior cargo; no empate, maior tempo de clã"})
    except banco.Duplicado:
        return {"estado": "ja_feito"}
    s = banco._selecionar("clan_succession", {"id": sid}, None, limite=1)[0]
    return _executar_troca(c, s, novo, f"sucessão automática: líder inativo há {dias} dias", ms, agora)


def _avisar_novo_lider(clan_id: str, novo: str, ms: list[dict], agora: datetime) -> None:
    for m in ms:
        _notificar(m["email"], f"cla-suc-fim:{clan_id}:{novo}:{_iso(agora)[:10]}:{m['email']}", "Novo líder no clã", "A liderança foi transferida automaticamente por inatividade do líder.", "media", {"clan_id": clan_id, "lider": novo})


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
