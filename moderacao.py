"""Moderação do jogo inteiro: a fila única da administração, as punições e a contestação de quem foi punido.

Chega aqui: denúncia de perfil, de mensagem entre amigos e, do clã, as graves e as que são contra quem modera o clã. As demais do clã continuam com o líder e
os gestores (clan_social.py), e só valem dentro dele.
Punições: advertência; silêncio (7 dias sem escrever em conversa nenhuma, só lê); suspensão (não entra no jogo até a administração desfazer).
Toda punição avisa a pessoa, diz o motivo e pode ser contestada UMA vez. Quem denunciou nunca aparece para o denunciado.

Guardado em config_sistema (sem tabela nova): `den|...` a denúncia aberta (banco.denunciar); `pun|<conta>|<id>` a punição, com a contestação dentro;
`rec|<conta>|<id>` marca contestação esperando resposta. O código da conta está no nome: excluir a conta apaga tudo (exclusao_conta.py)."""
from __future__ import annotations

import uuid
from datetime import datetime, timedelta, timezone

import amigos as AM
import banco
import seguranca as seg

SILENCIO_DIAS = 7
TEXTO_MIN, TEXTO_MAX = 10, 500
TIPOS = {"advertir": "advertencia", "silenciar": "silencio", "suspender": "suspensao"}
NOMES = {"advertencia": "Advertência", "silencio": "Conversas bloqueadas", "suspensao": "Conta suspensa"}
SEM_MOTIVO = "Decisão da administração"


class ErroModeracao(ValueError):
    """Ação recusada (mensagem pronta para a tela)."""


def _agora(agora: datetime | None) -> datetime:
    return agora or datetime.now(timezone.utc)


def _exigir(ator, permissao: str = "admin.usuarios.suspender") -> None:
    banco._exigir(ator, permissao)


def _avisar(email: str, chave: str, titulo: str, texto: str) -> None:
    try:
        banco.sis_notif_inserir(email, {"dedup": chave, "categoria": "sistema", "importancia": "alta", "titulo": titulo, "texto": texto, "origem": "administracao", "pagina": "conta"})
    except Exception as e:
        banco.registrar_erro("moderacao.avisar", e)


# ------------------------------------------------------------------ punições de uma conta
def _ativa(d: dict, agora_iso: str) -> bool:
    return not d.get("anulada") and d.get("tipo") != "advertencia" and (not d.get("ate") or d["ate"] > agora_iso)


def _de(h: str) -> list[dict]:
    pre = f"pun|{h}|"
    return sorted(({**r["dados"], "id": r["id"][len(pre):]} for r in banco._cfg_prefixo(pre, 200)), key=lambda d: str(d.get("em")), reverse=True)


def silenciado_ate(email: str, agora: datetime | None = None) -> str | None:
    """Até quando esta conta está sem escrever, por decisão da administração (vale em todas as conversas)."""
    t = seg.iso(_agora(agora))
    return max((d["ate"] for d in _de(banco._h_conta(email)) if d.get("tipo") == "silencio" and _ativa(d, t)), default=None)


def exigir_voz(email: str, erro: type[Exception], agora: datetime | None = None) -> None:
    ate = silenciado_ate(email, agora)
    if ate:
        raise erro(f"Suas conversas estão bloqueadas até {ate[8:10]}/{ate[5:7]}. Veja o motivo em Configurações.")


def registrar(email: str, tipo: str, motivo: str, agora: datetime | None = None) -> str:
    """Grava a punição e avisa a pessoa. Quem suspende de verdade é `banco.admin_definir_status`."""
    agora = _agora(agora)
    h, pid = banco._h_conta(email), uuid.uuid4().hex[:12]
    ate = seg.iso(agora + timedelta(days=SILENCIO_DIAS)) if tipo == "silencio" else None
    banco.cfg_gravar(f"pun|{h}|{pid}", {"tipo": tipo, "motivo": motivo, "em": seg.iso(agora), "ate": ate})
    if tipo == "advertencia":
        _avisar(email, f"pun|{pid}", "Você recebeu uma advertência", f"Motivo: {motivo}. Se achar que foi engano, conteste em Configurações.")
    elif tipo == "silencio":
        _avisar(email, f"pun|{pid}", "Suas conversas foram bloqueadas por 7 dias", f"Motivo: {motivo}. Se achar que foi engano, conteste em Configurações.")
    return pid


def anular_suspensoes(email: str) -> None:
    h = banco._h_conta(email)
    for d in _de(h):
        if d["tipo"] == "suspensao" and not d.get("anulada"):
            _gravar(h, {**d, "anulada": True})


def _gravar(h: str, d: dict) -> None:
    banco.cfg_gravar(f"pun|{h}|{d['id']}", {k: v for k, v in d.items() if k != "id"})


def situacao(email: str, suspensa: bool, agora: datetime | None = None) -> dict:
    """O que a própria pessoa vê: as punições dela, o motivo e como anda a contestação."""
    agora = _agora(agora)
    t, h = seg.iso(agora), banco._h_conta(email)
    lista = _de(h)
    if suspensa and not any(d["tipo"] == "suspensao" and _ativa(d, t) for d in lista):      # suspensa antes de existir este registro
        registrar(email, "suspensao", SEM_MOTIVO, agora)
        lista = _de(h)
    out = []
    for d in lista:
        r = d.get("recurso") or {}
        out.append({"id": d["id"], "tipo": d["tipo"], "punicao": NOMES[d["tipo"]], "motivo": d.get("motivo") or SEM_MOTIVO, "em": str(d.get("em"))[:10], "ate": (d.get("ate") or "")[:10],
                    "ativa": _ativa(d, t), "anulada": bool(d.get("anulada")), "contestacao": r.get("estado") or "", "resposta": r.get("resposta") or ""})
    return {"suspensa": suspensa, "itens": out}


def contestar(email: str, pid: str, texto: str, agora: datetime | None = None) -> None:
    h = banco._h_conta(email)
    d = next((x for x in _de(h) if x["id"] == str(pid)), None)
    if not d or d.get("anulada"):
        raise ErroModeracao("Punição não encontrada.")
    if d.get("recurso"):
        raise ErroModeracao("Você já contestou esta decisão.")
    t = " ".join(str(texto or "").split())[:TEXTO_MAX]
    if len(t) < TEXTO_MIN:
        raise ErroModeracao("Conte o que aconteceu, com pelo menos 10 letras.")
    try:
        banco._cfg_inserir(f"rec|{h}|{pid}", {"em": seg.iso(_agora(agora))})
    except banco.Duplicado:
        raise ErroModeracao("Você já contestou esta decisão.") from None
    _gravar(h, {**d, "recurso": {"texto": t, "em": seg.iso(_agora(agora)), "estado": "aberta"}})
    for r in banco._selecionar("contas", {"papel": "admin"}, ["email"], limite=50):
        _avisar(r["email"], f"rec|{pid}", "Contestação de punição", f"{NOMES[d['tipo']]}: {t[:200]}")


# ------------------------------------------------------------------ fila da administração
def _quem(perfis: dict, h: str) -> dict:
    p = (perfis.get(h) or (None, {}))[1] or {}
    return {"h": h, "nome": p.get("nome") or p.get("usuario") or "Jogador", "usuario": p.get("usuario") or ""}


def fila(ator) -> dict:
    """Contestações e denúncias abertas. As graves primeiro; depois, da mais antiga para a mais nova. Sem e-mail e sem dizer quem denunciou."""
    _exigir(ator, "admin.usuarios.ver")
    perfis, dens = banco.sis_perfis_por_hash(), banco.sis_denuncias(500)
    vezes: dict[str, set] = {}
    for d in dens:
        vezes.setdefault(d["alvo"], set()).add(d["id"].split("|")[1])
    out = [{"id": d["id"], **_quem(perfis, d["alvo"]), "motivo": AM.MOTIVOS.get(d.get("motivo"), "Outro motivo"), "grave": d.get("motivo") in AM.GRAVES,
            "texto": d.get("texto") or "", "trecho": d.get("trecho") or "", "origem": d.get("origem") or "perfil", "em": str(d.get("em")), "pessoas": len(vezes[d["alvo"]]),
            "punicoes": 0} for d in dens]
    antes = {h: len([x for x in _de(h) if not x.get("anulada")]) for h in vezes}
    for d in out:
        d["punicoes"] = antes[d["h"]]
    recs = []
    for r in banco._cfg_prefixo("rec|", 500):
        _, h, pid = r["id"].split("|")
        d = next((x for x in _de(h) if x["id"] == pid), None)
        if d and d.get("recurso"):
            recs.append({"id": f"{h}|{pid}", **_quem(perfis, h), "tipo": d["tipo"], "punicao": NOMES[d["tipo"]], "motivo": d.get("motivo") or SEM_MOTIVO, "punido_em": str(d.get("em"))[:10],
                         "texto": d["recurso"]["texto"], "em": d["recurso"]["em"]})
    return {"denuncias": sorted(out, key=lambda d: (not d["grave"], d["em"])), "contestacoes": sorted(recs, key=lambda d: d["em"])}


def _tirar_mensagem(d: dict) -> None:
    ref = d.get("ref")
    if ref and d.get("origem") == "conversa":
        banco._atualizar_n("msg_mensagens", {"id": ref, "de_h": d["alvo"]}, {"removida": 1})
    elif ref and d.get("origem") == "cla":
        banco._atualizar_n("clan_messages", {"id": ref, "removida": 0}, {"removida": 1, "removida_por": "administracao"})
        banco._atualizar_n("clan_moderation", {"mensagem_id": ref, "tipo": "denuncia", "estado": "aberta"},
                           {"estado": "resolvida", "decisao": "remover", "decidido_por": "administracao", "resolvido_em": seg.iso()})


def decidir(ator, den_id: str, decisao: str, agora: datetime | None = None) -> None:
    """decisao: ok (sem problema) | advertir | silenciar | suspender. Punir também tira do ar a mensagem denunciada. Suspender fecha as outras denúncias contra a conta."""
    import admin_jogo as AJ
    _exigir(ator)
    if decisao != "ok" and decisao not in TIPOS:
        raise ErroModeracao("Decisão inválida.")
    d = banco.cfg_ler(den_id) if str(den_id).startswith("den|") else None
    if not d:
        raise ErroModeracao("Denúncia não encontrada ou já resolvida.")
    perfis, fechar = banco.sis_perfis_por_hash(), [den_id]
    if decisao != "ok":
        dono = perfis.get(d["alvo"])
        if not dono:
            raise ErroModeracao("Esta conta não existe mais. Marque como sem problema.")
        motivo = AM.MOTIVOS.get(d.get("motivo"), "Outro motivo")
        if decisao == "suspender":
            AJ.definir_status(ator, dono[0], "suspensa", motivo)
            fechar = [x["id"] for x in banco.sis_denuncias(500) if x.get("alvo") == d["alvo"]] or fechar
        else:
            banco.auditar(ator.id, "punicao." + TIPOS[decisao], None, {"alvo": d["alvo"], "motivo": d.get("motivo")}, obrigatorio=True)
            registrar(dono[0], TIPOS[decisao], motivo, agora)
        _tirar_mensagem(d)
    for i in fechar:
        AJ.resolver_denuncia(ator, i, "ok" if decisao == "ok" else "punido")
        quem = perfis.get(i.split("|")[1])
        if quem:
            _avisar(quem[0], f"den-fim|{i}", "Sua denúncia foi analisada", "Obrigado por ajudar a cuidar do jogo.")


def responder(ator, rec_id: str, aceitar: bool, resposta: str = "", agora: datetime | None = None) -> None:
    """Aceitar desfaz a punição (na suspensão, a conta volta a entrar). Recusar mantém. A pessoa é avisada nos dois casos."""
    import admin_jogo as AJ
    _exigir(ator)
    h, _, pid = str(rec_id).partition("|")
    d = next((x for x in _de(h) if x["id"] == pid), None) if len(h) == 24 else None
    dono = banco.sis_perfis_por_hash().get(h)
    if not d or not dono or (d.get("recurso") or {}).get("estado") != "aberta":
        raise ErroModeracao("Contestação não encontrada ou já respondida.")
    banco.auditar(ator.id, "punicao.contestacao", None, {"alvo": h, "punicao": pid, "aceita": bool(aceitar)}, obrigatorio=True)
    if aceitar and d["tipo"] == "suspensao":
        AJ.definir_status(ator, dono[0], "ativa", "contestação aceita")
    _gravar(h, {**d, **({"anulada": True} if aceitar else {}),
                "recurso": {**d["recurso"], "estado": "aceita" if aceitar else "negada", "resposta": " ".join(str(resposta or "").split())[:300], "respondido_em": seg.iso(_agora(agora))}})
    banco.cfg_apagar(f"rec|{h}|{pid}")
    _avisar(dono[0], f"rec-fim|{pid}", "Sua contestação foi respondida", "A punição foi retirada." if aceitar else "A decisão foi mantida. Veja em Configurações.")
