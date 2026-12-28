"""Administração do jogo (painel do Streamlit): buscar jogador, denúncias de jogadores e aviso geral para todos.
Sem Streamlit aqui: a tela fica em admin_jogo_app.py. Toda ação passa pela permissão do ator e fica na auditoria."""
from __future__ import annotations

import hashlib
from datetime import datetime, timedelta, timezone

import banco


def _agora_iso() -> str:
    return datetime.now(timezone(timedelta(hours=-3))).replace(microsecond=0).isoformat()


def _exigir(ator, permissao: str = "admin.usuarios.ver") -> None:
    banco._exigir(ator, permissao)


# ------------------------------------------------------------------ jogador
def buscar(ator, termo: str, limite: int = 20) -> list[dict]:
    """Jogadores cujo nome de usuário ou e-mail contém `termo`: [{email, usuario, h}]."""
    _exigir(ator)
    t = str(termo or "").strip().lower()
    if len(t) < 2:
        return []
    out = []
    for h, (email, perfil) in banco.sis_perfis_por_hash().items():
        u = str((perfil or {}).get("usuario") or "")
        if t in u.lower() or t in str(email).lower():
            out.append({"email": email, "usuario": u, "h": h})
            if len(out) >= limite:
                break
    return sorted(out, key=lambda x: x["usuario"].lower())


def ficha(ator, email: str) -> dict:
    """Tudo o que a administração precisa ver de um jogador. Cada parte falha sozinha (vira None) sem derrubar a ficha."""
    _exigir(ator)
    conta = banco.sis_conta_por_email(email) or {}
    f: dict = {"email": email, "conta": {k: conta.get(k) for k in ("id", "nome", "papel", "status", "criado_em", "ultimo_login")}}

    def tentar(nome, fn):
        try:
            f[nome] = fn()
        except Exception:
            f[nome] = None

    tentar("perfil", lambda: banco.sis_estado_ler(email, "perfil_jogador") or {})
    tentar("moedas", lambda: __import__("tickercoins").saldo(conta["id"]) if conta.get("id") else None)

    def _trof():
        import trofeus as TF
        temp = datetime.now(timezone(timedelta(hours=-3))).strftime("%Y-%m")
        d = TF.sanear(banco.sis_estado_ler(email, "trofeus"), temp)[0]
        return {j: {"t": d[j]["t"], "max": d[j]["max"], "divisao": TF.divisao(d[j]["t"]).get("nome")} for j in TF.JOGOS}
    tentar("trofeus", _trof)

    def _placar():
        import jogos as J
        return J.estatisticas(J.sanear(banco.sis_estado_ler(email, "jogos_placar")))
    tentar("partidas", _placar)

    def _cla():
        import clan_servico as CS
        m = CS.meu_cla(email)
        if not m:
            return None
        c = CS.cla(m["clan_id"]) or {}
        return {"nome": c.get("nome"), "cargo": m.get("cargo") or m.get("papel")}
    tentar("cla", _cla)

    def _den():
        h = _h(email)
        return [d for d in banco.sis_denuncias(300) if d.get("alvo") == h]
    tentar("denuncias", _den)
    return f


def _h(email: str) -> str:
    return banco._h_conta(email)


def zerar_pin_responsavel(ator, email: str, justificativa: str) -> None:
    """O responsável esqueceu o PIN e escreveu para o suporte: apaga o PIN e desliga o que estava liberado (volta ao mais protegido)."""
    import protecao as PT
    _exigir(ator, "admin.usuarios.suspender")
    if len(str(justificativa or "").strip()) < 5:
        raise banco.ErroBanco("escreva o motivo")
    PT.zerar_pin(email)
    banco.auditar(ator.id, "responsavel.pin_zerado", (banco.sis_conta_por_email(email) or {}).get("id"), {"motivo": str(justificativa).strip()[:200]})


def ajustar_moedas(ator, email: str, valor: int, justificativa: str) -> dict:
    import tickercoins as TC
    conta = banco.sis_conta_por_email(email) or {}
    if not conta.get("id"):
        raise banco.ErroBanco("conta não encontrada")
    return TC.admin_ajustar(ator, conta["id"], int(valor), justificativa)


def definir_status(ator, email: str, status: str, motivo: str = "") -> None:
    conta = banco.sis_conta_por_email(email) or {}
    if not conta.get("id"):
        raise banco.ErroBanco("conta não encontrada")
    banco.admin_definir_status(ator, conta["id"], status, motivo)
    import moderacao as MO
    if status == "suspensa":
        MO.registrar(email, "suspensao", str(motivo or "").strip()[:120] or MO.SEM_MOTIVO)
    else:
        MO.anular_suspensoes(email)


# ------------------------------------------------------------------ denúncias
def denuncias(ator, limite: int = 200) -> list[dict]:
    """Denúncias abertas, a mais nova primeiro, com o e-mail do denunciado para abrir a ficha."""
    _exigir(ator)
    perfis = banco.sis_perfis_por_hash()
    out = []
    for d in banco.sis_denuncias(limite):
        dono = perfis.get(d.get("alvo") or "")
        out.append({**d, "email": dono[0] if dono else None})
    return out


def resolver_denuncia(ator, den_id: str, decisao: str) -> None:
    """Arquiva a denúncia (some da fila). A decisão ('ok' = sem problema, 'punido') fica na auditoria."""
    _exigir(ator, "admin.usuarios.ver")
    if not str(den_id).startswith("den|"):
        raise banco.ErroBanco("denúncia inválida")
    banco.auditar(ator.id, "denuncia.resolvida", None, {"denuncia": den_id[:80], "decisao": decisao[:20]}, obrigatorio=True)
    banco.cfg_apagar(den_id)


# ------------------------------------------------------------------ aviso geral
def enviar_aviso(ator, titulo: str, texto: str, contas: list[str] | None = None) -> dict:
    """Manda um aviso para todas as contas ativas: chega em Mensagens > Sistema e no sino do app. Devolve quantas receberam."""
    _exigir(ator, "admin.usuarios.suspender")
    titulo, texto = str(titulo or "").strip()[:120], str(texto or "").strip()[:1000]
    if len(titulo) < 3:
        raise banco.ErroBanco("Escreva um título para o aviso.")
    em = _agora_iso()
    aid = hashlib.sha1(f"{titulo}|{texto}|{em}".encode(), usedforsecurity=False).hexdigest()[:12]
    if contas is None:
        contas = [r["email"] for r in banco._selecionar_todos("contas", {"status": "ativa"}, ["email"])]
    n = 0
    for email in contas:
        if banco.sis_notif_inserir(email, {"dedup": f"aviso|{aid}", "categoria": "sistema", "importancia": "alta", "titulo": "📢 " + titulo,
                                           "texto": texto, "origem": "administracao", "pagina": "mensagens"}):
            n += 1
    banco.cfg_gravar(f"aviso_geral|{em}|{aid}", {"titulo": titulo, "texto": texto, "em": em, "enviados": n, "por": getattr(ator, "email", "")})
    banco.auditar(ator.id, "aviso.geral", None, {"titulo": titulo, "enviados": n}, obrigatorio=True)
    return {"id": aid, "enviados": n}


def avisos_enviados(ator, limite: int = 30) -> list[dict]:
    _exigir(ator)
    return sorted((r["dados"] for r in banco._cfg_prefixo("aviso_geral|", limite)), key=lambda d: str(d.get("em")), reverse=True)
