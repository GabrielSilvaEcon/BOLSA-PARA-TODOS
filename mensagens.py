"""Mensagens entre amigos e avisos do clã (regras, sem HTTP). Identidade sempre pelo código da conta: nenhum e-mail sai daqui.

· Só amigos aceitos trocam mensagens; bloqueio em qualquer direção impede o envio.
· Texto de 1 a 1000 caracteres; no máximo 30 envios por hora por remetente; envio idempotente pela `chave`.
· Aviso para o clã: só o líder; fica no mural do clã (tipo "aviso") e aparece na caixa de cada membro até ser visto.
"""
from __future__ import annotations

import uuid
from datetime import datetime, timedelta, timezone

import amigos as AM
import banco
import clan_servico as S
import clan_social as K
import filtro_texto as FT
import moderacao as MO
import protecao as PT
import seguranca as seg
from paralelo import paralelo

TEXTO_MAX = 1000
LIMITE_HORA = 30
PAGINA = 30


class ErroMensagem(ValueError):
    """Ação recusada (mensagem pronta para a tela)."""


def _agora(agora: datetime | None) -> datetime:
    return agora or datetime.now(timezone.utc)


def _h(email: str) -> str:
    return banco._h_conta(email)


def _limpo(texto: str) -> str:
    t = "".join(ch for ch in str(texto or "") if ch == "\n" or ch >= " ").strip()
    if not t:
        raise ErroMensagem("Escreva a mensagem.")
    if len(t) > TEXTO_MAX:
        raise ErroMensagem(f"A mensagem passa de {TEXTO_MAX} caracteres.")
    return t


def _sao_amigos(a_h: str, b_h: str) -> bool:
    return (banco.cfg_ler(f"amz|{a_h}|{b_h}") or {}).get("estado") == AM.AMIGOS


def _exigir_conversas(email: str) -> None:
    if not PT.pode(email, "conversas"):
        raise ErroMensagem(PT.MSG["conversas"])


def enviar(de_email: str, para_h: str, texto: str, chave: str, agora: datetime | None = None) -> dict:
    _exigir_conversas(de_email)
    agora, de = _agora(agora), _h(de_email)
    para = str(para_h or "")[:40]
    t = _limpo(texto)
    if chave:
        ja = banco._selecionar("msg_mensagens", {"de_h": de, "chave": str(chave)[:80]}, ["id"], limite=1)
        if ja:
            return {"id": ja[0]["id"], "replay": True}
    MO.exigir_voz(de_email, ErroMensagem, agora)
    if (r := FT.recusa(t)):
        raise ErroMensagem(r)
    t = FT.cobrir(t)
    if not para or para == de or not _sao_amigos(de, para):
        raise ErroMensagem("Você só pode mandar mensagem para amigos.")
    if banco._bloqueio_entre(de, para):
        raise ErroMensagem("Não é possível mandar mensagem para este jogador.")
    dono = banco.sis_perfis_por_hash().get(para)
    if dono and not PT.pode(dono[0], "conversas"):
        raise ErroMensagem(PT.MSG_OUTRO)
    recentes = banco._selecionar("msg_mensagens", {"de_h": de, "criado_em": ("gte", seg.iso(agora - timedelta(hours=1)))}, ["id"], limite=LIMITE_HORA + 1)
    if len(recentes) >= LIMITE_HORA:
        raise ErroMensagem("Você mandou muitas mensagens na última hora. Tente de novo mais tarde.")
    linha = {"id": uuid.uuid4().hex, "de_h": de, "para_h": para, "texto": t, "chave": str(chave)[:80] if chave else None,
             "criado_em": seg.iso(agora), "lida_em": None, "removida": 0}
    try:
        banco._inserir("msg_mensagens", linha)
    except banco.Duplicado:          # a mesma chave chegou junto (toque duplo): devolve a que ficou
        ja = banco._selecionar("msg_mensagens", {"de_h": de, "chave": linha["chave"]}, ["id"], limite=1)
        return {"id": ja[0]["id"] if ja else None, "replay": True}
    import empurrar
    if dono:
        eu = banco.sis_perfis_por_hash().get(de)
        empurrar.avisar(dono[0], f"{((eu or ('', {}))[1] or {}).get('usuario') or 'Um jogador'} mandou uma mensagem", "Toque para ler", "conversas", f"msg|{de}")
    return {"id": linha["id"], "replay": False}


_COLS = ["id", "de_h", "para_h", "texto", "criado_em", "lida_em", "removida"]


def conversa(eu_email: str, outro_h: str, antes: str | None = None, limite: int = PAGINA) -> dict:
    """Mensagens entre mim e o amigo, da mais antiga para a mais nova (página que termina em `antes`). Marca como lidas as que recebi."""
    _exigir_conversas(eu_email)
    eu, outro = _h(eu_email), str(outro_h or "")[:40]
    limite = max(1, min(int(limite), 100))
    corte = {"criado_em": ("lt", str(antes))} if antes else {}
    par = paralelo({f"{de}|{para}": lambda de=de, para=para: banco._selecionar("msg_mensagens", {"de_h": de, "para_h": para, "removida": 0, **corte}, _COLS, ordem="criado_em", desc=True,
                                                                              limite=limite + 1) for de, para in ((eu, outro), (outro, eu))})
    linhas = [r for x in par.values() for r in x.get()]
    linhas.sort(key=lambda r: (r["criado_em"], r["id"]), reverse=True)
    tem_mais = len(linhas) > limite
    pagina = list(reversed(linhas[:limite]))
    ler = [r["id"] for r in pagina if r["para_h"] == eu and not r["lida_em"]]
    quando = seg.iso()
    if ler:                          # a página inteira de uma vez
        banco._atualizar_n("msg_mensagens", {"id": ("in", ler)}, {"lida_em": quando})
    return {"itens": [{"id": r["id"], "meu": r["de_h"] == eu, "texto": r["texto"], "em": r["criado_em"], "lida": bool(r["lida_em"]) or r["id"] in ler}
                      for r in pagina], "tem_mais": tem_mais}


def _perfis(contas: list[str]) -> dict[str, dict]:
    """Nome e personagem de cada conta (por código), como na tela Amigos."""
    import perfis as PF
    try:
        todos = banco.sis_perfis_por_hash(30)                        # quem muda o perfil descarta esta cópia na hora
        return {h: PF.sanear(todos[h][1]) for h in contas if h in todos}
    except Exception:
        return {}


def _visto(conta_h: str, fonte: str) -> str:
    r = banco._selecionar("msg_leituras", {"id": f"{conta_h}|{fonte}"}, ["visto_em"], limite=1)
    return r[0]["visto_em"] if r else ""


def _avisos(eu_email: str, m: dict | None) -> list[dict]:
    """`m`: a linha da pessoa no clã dela (clan_servico.meu_cla)."""
    if not m or not PT.pode(eu_email, "cla"):              # o aviso é texto de outra pessoa: vale a mesma regra do bate-papo
        return []
    cid = m["clan_id"]
    par = paralelo({"visto": lambda: _visto(_h(eu_email), f"aviso:{cid}"), "cla": lambda: S.cla(cid),
                    "rows": lambda: banco._selecionar("clan_announcements", {"clan_id": cid, "tipo": "aviso", "removido": 0}, ["id", "titulo", "texto", "criado_em"],
                                                      ordem="criado_em", desc=True, limite=20)})
    visto, nome, rows = par["visto"].get(), (par["cla"].get() or {}).get("nome") or "Clã", par["rows"].get()
    return [{"id": r["id"], "clan": nome, "titulo": r["titulo"] or "Aviso do clã", "texto": r["texto"], "em": r["criado_em"], "novo": r["criado_em"] > visto}
            for r in rows]


def _avisos_na_caixa(eu_email: str, fora: dict, m: dict | None) -> list[dict]:
    return [a for a in _avisos(eu_email, m) if str(a["id"]) not in fora["avisos"]]


def caixa(eu_email: str) -> dict:
    """Conversas (uma por amigo, a mais recente primeiro, com não lidas) e avisos do meu clã. Os alertas do sistema a API junta."""
    eu, base = _h(eu_email), {"fora": lambda: _dispensadas(eu_email), "cla": lambda: S.meu_cla(eu_email)}
    if not PT.pode(eu_email, "conversas"):
        par = paralelo(base)
        return {"conversas": [], "avisos": _avisos_na_caixa(eu_email, par["fora"].get(), par["cla"].get())}
    par = paralelo({**base, "recebidas": lambda: banco._selecionar("msg_mensagens", {"para_h": eu, "removida": 0}, _COLS, ordem="criado_em", desc=True, limite=500),
                    "enviadas": lambda: banco._selecionar("msg_mensagens", {"de_h": eu, "removida": 0}, _COLS, ordem="criado_em", desc=True, limite=500)})
    recebidas, enviadas = par["recebidas"].get(), par["enviadas"].get()
    por: dict[str, dict] = {}
    for r in recebidas + enviadas:
        outro = r["de_h"] if r["para_h"] == eu else r["para_h"]
        c = por.setdefault(outro, {"com_h": outro, "ultima": "", "em": "", "nao_lidas": 0, "minha": False})
        if r["criado_em"] > c["em"]:
            c["ultima"], c["em"], c["minha"] = r["texto"][:120], r["criado_em"], r["de_h"] == eu
        if r["para_h"] == eu and not r["lida_em"]:
            c["nao_lidas"] += 1
    fora = par["fora"].get()
    conversas = sorted((c for c in por.values() if c["em"] > fora["conversas"].get(c["com_h"], "")), key=lambda c: c["em"], reverse=True)
    perfis = _perfis([c["com_h"] for c in conversas]) if conversas else {}
    for c in conversas:
        p = perfis.get(c["com_h"]) or {}
        c["nome"], c["personagem"] = p.get("nome") or p.get("usuario") or "Jogador", p.get("personagem")
    return {"conversas": conversas, "avisos": _avisos_na_caixa(eu_email, fora, par["cla"].get())}


_CHAVE_FORA = "msg_dispensadas"


def _dispensadas(eu_email: str) -> dict:
    d = banco.sis_estado_ler(eu_email, _CHAVE_FORA) or {}
    return {"conversas": dict(d.get("conversas") or {}), "avisos": list(d.get("avisos") or [])}


def dispensar(eu_email: str, tipo: str, ident: str, agora: datetime | None = None) -> None:
    """A pessoa arrastou a mensagem para o lado: marca como lida e tira da caixa.
    Conversa: some até chegar mensagem nova daquele amigo (aí volta, com a nova). Aviso do clã: some para sempre. Alertas do sistema: a API arquiva."""
    eu, ident = _h(eu_email), str(ident or "")[:80]
    d = _dispensadas(eu_email)
    if tipo == "conversa":
        quando = seg.iso(_agora(agora))
        for r in banco._selecionar("msg_mensagens", {"para_h": eu, "de_h": ident, "removida": 0}, ["id", "lida_em"], limite=500):
            if not r["lida_em"]:
                banco._atualizar_n("msg_mensagens", {"id": r["id"]}, {"lida_em": quando})
        ult = banco._selecionar("msg_mensagens", {"para_h": eu, "de_h": ident}, ["criado_em"], ordem="criado_em", desc=True, limite=1)
        ult2 = banco._selecionar("msg_mensagens", {"para_h": ident, "de_h": eu}, ["criado_em"], ordem="criado_em", desc=True, limite=1)
        d["conversas"][ident] = max([r["criado_em"] for r in ult + ult2] or [quando])
        if len(d["conversas"]) > 300:
            d["conversas"] = dict(sorted(d["conversas"].items(), key=lambda kv: kv[1])[-300:])
    elif tipo == "aviso":
        if ident not in d["avisos"]:
            d["avisos"] = (d["avisos"] + [ident])[-300:]
    else:
        raise ErroMensagem("Tipo de mensagem inválido.")
    banco.sis_estado_gravar(eu_email, _CHAVE_FORA, d)


def avisos_vistos(eu_email: str, agora: datetime | None = None) -> None:
    m = S.meu_cla(eu_email)
    if not m:
        return
    eu, fonte, quando = _h(eu_email), f"aviso:{m['clan_id']}", seg.iso(_agora(agora))
    chave = f"{eu}|{fonte}"
    if not banco._atualizar_n("msg_leituras", {"id": chave}, {"visto_em": quando}):
        try:
            banco._inserir("msg_leituras", {"id": chave, "conta_h": eu, "fonte": fonte, "visto_em": quando})
        except banco.Duplicado:
            banco._atualizar_n("msg_leituras", {"id": chave}, {"visto_em": quando})


def nao_lidas(eu_email: str) -> int:
    """Número para o sino: mensagens recebidas não lidas + avisos do clã ainda não vistos."""
    eu = _h(eu_email)
    par = paralelo({"rec": lambda: banco._selecionar("msg_mensagens", {"para_h": eu, "removida": 0}, ["lida_em"], limite=1000) if PT.pode(eu_email, "conversas") else [],
                    "fora": lambda: _dispensadas(eu_email), "cla": lambda: S.meu_cla(eu_email)})
    n, fora = sum(1 for r in par["rec"].get() if not r["lida_em"]), par["fora"].get()["avisos"]
    return n + sum(1 for a in _avisos(eu_email, par["cla"].get()) if a["novo"] and str(a["id"]) not in fora)


def avisar_cla(clan_id: str, autor_email: str, texto: str, chave: str) -> dict:
    m = S.membro(clan_id, autor_email)
    if not m or m["cargo"] != "lider":
        raise ErroMensagem("Só o líder pode mandar aviso para o clã.")
    t = _limpo(texto)
    try:
        return K.publicar(clan_id, autor_email, t, titulo="Aviso do líder", tipo="aviso", chave=chave)
    except S.ErroCla as e:
        raise ErroMensagem(str(e)) from e


def recebida(eu_email: str, msg_id: str) -> dict:
    """A mensagem denunciada (quem mandou e o texto) — só para quem a recebeu."""
    r = banco._selecionar("msg_mensagens", {"id": str(msg_id or "")[:40]}, ["id", "de_h", "para_h", "texto"], limite=1)
    if not r or r[0]["para_h"] != _h(eu_email):
        raise ErroMensagem("Mensagem não encontrada.")
    return r[0]
