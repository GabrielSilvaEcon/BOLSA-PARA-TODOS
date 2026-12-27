"""Excluir conta: apaga o que é da pessoa fora das tabelas que o banco já limpa sozinho (clã, conversas, moedas e recados).

O clã continua: a liderança passa para o membro de maior cargo (no empate, o mais antigo); sem mais ninguém, o clã some junto.
Cada passo é independente: uma falha fica registrada e não impede os outros."""
from __future__ import annotations

import banco
import clan_servico as S

# tabela → colunas que dizem de quem é a linha
_POR_EMAIL = {
    "clan_messages": ("de_email", "para_email"), "clan_announcements": ("autor",), "clan_moderation": ("alvo_email",), "clan_reads": ("email",),
    "clan_invites": ("de_email", "para_email"), "clan_join_requests": ("email",), "clan_history": ("email",), "clan_leader_log": ("de_email", "para_email"),
    "clan_succession_ballots": ("email",), "clan_succession": ("lider_antigo", "lider_novo"), "clan_expulsion_ballots": ("email",), "clan_expulsion_votes": ("alvo_email", "aberta_por"),
    "clan_battle_rosters": ("email",), "clan_battle_matches": ("email",), "clan_battle_rewards": ("email",),
    "clan_reserve_accounts": ("email",), "clan_reserve_ledger": ("email",), "wg_trava": ("email",),
}
# registros de OUTRAS pessoas que citam quem saiu: ficam, sem dizer quem foi
_CITACOES = (("clan_messages", "removida_por", None), ("clan_announcements", "removido_por", None), ("clan_join_requests", "decidido_por", None),
             ("clan_moderation", "decidido_por", None), ("clan_moderation", "autor", ""))
_FICAM = ("resgate|", "teste|")                          # códigos sem nome que impedem usar o mesmo cupom ou teste grátis de novo


def _passo(nome: str, f, *a) -> None:
    try:
        f(*a)
    except Exception as e:
        banco.registrar_erro("exclusao_conta." + nome, e)


def _sair_do_cla(m: dict) -> None:
    cid, email = m["clan_id"], m["email"]
    if m["cargo"] == "lider":
        outros = banco._selecionar("clan_members", {"clan_id": cid, "ativo": 1}, ["email", "cargo", "entrada_em"], limite=200)
        outros = sorted((x for x in outros if x["email"] != email), key=lambda x: (S.CARGOS.index(x["cargo"]), x["entrada_em"], x["email"]))
        if outros:
            novo = outros[0]["email"]
            banco._atualizar("clan_members", {"clan_id": cid, "email": email}, {"cargo": "membro"})      # nunca dois líderes ao mesmo tempo
            S._trocar_lider(cid, None, novo, "o líder excluiu a conta", S._agora(None))
            banco.sis_notif_inserir(novo, {"dedup": f"cla-lider:{cid}:{novo}:saida", "categoria": "sistema", "importancia": "alta", "titulo": "Você é o novo líder do clã",
                                           "texto": "O líder saiu do jogo e a liderança passou para você.", "origem": "cla", "pagina": "cla", "dados": {"clan_id": cid}})
    banco._apagar("clan_members", {"clan_id": cid, "email": email})
    S._ajustar_membros(cid, -1)


def _apagar_cla(cid: str) -> None:
    """Clã sem mais ninguém (ou já encerrado): sai inteiro. Os votos vêm antes, porque apontam para as votações."""
    for t, col in (("clan_expulsion_votes", "votacao_id"), ("clan_succession", "sucessao_id")):
        for r in banco._selecionar(t, {"clan_id": cid}, ["id"], limite=500):
            _passo("votos", banco._apagar, "clan_expulsion_ballots" if t == "clan_expulsion_votes" else "clan_succession_ballots", {col: r["id"]})
    for t, cols in banco.TABELAS.items():
        if t.startswith("clan_") and t != "clan_clans" and any(c.startswith("clan_id ") for c in cols):
            _passo("cla." + t, banco._apagar, t, {"clan_id": cid})
    banco._apagar("clan_clans", {"id": cid})


def _citado_no_historico(clas: set[str], email: str) -> None:
    for t, col in (("clan_history", "detalhe"), ("clan_succession", "candidatos"), ("clan_succession", "dados")):
        for cid in clas:
            for r in banco._selecionar_todos(t, {"clan_id": cid}, ["id", col]):
                if email in str(r[col] or ""):
                    banco._apagar(t, {"id": r["id"]})


def _recados(h: str) -> None:
    for t, cols in (("msg_mensagens", ("de_h", "para_h")), ("msg_leituras", ("conta_h",))):
        for c in cols:
            banco._apagar(t, {c: h})
    for r in banco._selecionar("config_sistema", {"id": ("contem", h)}, ["id"], limite=5000):
        if not r["id"].startswith(_FICAM):
            banco.cfg_apagar(r["id"])


def _partidas(email: str) -> None:
    """Duelos: o adversário continua podendo rever a partida dele, mas sem saber quem estava do outro lado."""
    import uuid
    ninguem = f"conta-excluida-{uuid.uuid4().hex[:12]}"

    def sem_nome(x):
        if isinstance(x, dict):
            meu = x.get("email") == email
            return {(ninguem if k == email else k): ("Jogador" if meu and k in ("nick", "nome") else None if meu and k in ("foto", "avatar_img") else sem_nome(v)) for k, v in x.items()}
        if isinstance(x, list):
            return [sem_nome(v) for v in x]
        return x.replace(email, ninguem) if isinstance(x, str) else x

    for x in banco._selecionar_todos("tb_jogadores", {"email": email}, ["id", "partida_id"]):
        for r in banco._selecionar("tb_partidas", {"id": x["partida_id"], "criador": ("neq", email)}, ["id", "dados"], limite=1):      # as que a pessoa criou saem inteiras com a conta
            banco._atualizar("tb_partidas", {"id": r["id"]}, {"dados": banco._js(sem_nome(banco._de_js(r["dados"]) or {}))})


def apagar_rastros(conta_id: str, email: str) -> None:
    """Chamado por `banco.sis_apagar_conta`, antes de apagar a conta (o clã aponta para ela)."""
    clas = {m["clan_id"] for m in banco._selecionar("clan_members", {"email": email}, ["clan_id"], limite=2000)}
    for m in banco._selecionar("clan_members", {"email": email, "ativo": 1}, ["clan_id", "email", "cargo"], limite=20):
        _passo("sair_do_cla", _sair_do_cla, m)
    _passo("vinculos", banco._apagar, "clan_members", {"email": email})
    for c in banco._selecionar("clan_clans", {"lider": email}, ["id"], limite=500):
        _passo("cla", _apagar_cla, c["id"])
    for t, cols in _POR_EMAIL.items():
        for c in cols:
            _passo(t, banco._apagar, t, {c: email})
    for t, c, vazio in _CITACOES:
        _passo(t, banco._atualizar, t, {c: email}, {c: vazio})
    _passo("historico", _citado_no_historico, clas, email)
    _passo("partidas", _partidas, email)
    _passo("recados", _recados, banco._h_conta(email))
    for t in ("tc_livro", "tc_compras"):
        _passo(t, banco._apagar, t, {"conta_id": conta_id})
