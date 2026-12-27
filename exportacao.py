"""Cópia dos dados da própria pessoa (LGPD, art. 18): tudo o que o jogo guarda sobre a conta, num só arquivo.

De outras pessoas aparece só o nome de usuário, nunca o e-mail nem o código interno. Ficam de fora, com aviso no próprio arquivo: a senha e o PIN do
responsável (só existem cifrados), o endereço técnico do celular, e quem denunciou a pessoa."""
from __future__ import annotations

import re

import banco
import seguranca as seg

FORA = {"senha e PIN do responsável": "ficam guardados só em código cifrado e não podem ser lidos",
        "endereço do celular para avisos": "é um código técnico do Google; o arquivo diz só quantos aparelhos estão ligados",
        "denúncias recebidas": "para proteger quem denunciou; as punições e os motivos aparecem em punicoes",
        "cadastro no login": "o e-mail e a senha do login ficam no Supabase, que faz a entrada na conta"}
_POR_EMAIL = {                                               # nome no arquivo → (tabela, colunas que dizem de quem é a linha)
    "carteira_virtual_lancamentos": ("wg_creditos", ("email",)), "partidas_online": ("tb_jogadores", ("email",)),
    "cla_participacao": ("clan_members", ("email",)), "cla_mensagens": ("clan_messages", ("de_email", "para_email")), "cla_avisos_publicados": ("clan_announcements", ("autor",)),
    "cla_convites": ("clan_invites", ("de_email", "para_email")), "cla_pedidos_de_entrada": ("clan_join_requests", ("email",)), "cla_historico": ("clan_history", ("email",)),
    "cla_punicoes": ("clan_moderation", ("alvo_email",)), "cla_premios_de_guerra": ("clan_battle_rewards", ("email",)),
}
_SEM = {"autor", "decidido_por", "removida_por", "feito_por", "aberta_por", "chave", "conversa", "seq", "conta_id", "livro_chave"}   # quem moderou e códigos internos


class _Nomes:
    """Troca o e-mail e o código das outras pessoas pelo nome de usuário delas."""

    def __init__(self, email: str):
        self.eu, self.h = email, banco._h_conta(email)
        self.mapa = banco.sis_perfis_por_hash()
        self.por_email = {e: h for h, (e, _p) in self.mapa.items()}

    def de(self, quem: str) -> str:
        if quem in (self.eu, self.h):
            return "você"
        u = (self.mapa.get(self.por_email.get(quem, quem)) or ("", {}))[1].get("usuario")
        return f"@{u}" if u else "outro jogador"

    def limpar(self, x):
        if isinstance(x, dict):
            return {self.limpar(k): self.limpar(v) for k, v in x.items()}
        if isinstance(x, (list, tuple)):
            return [self.limpar(v) for v in x]
        if not isinstance(x, str):
            return x
        x = re.sub(r"[^\s|\"'<>,;:]+@[^\s|\"'<>,;:]+\.[a-zA-Z]{2,}", lambda m: m[0] if m[0] == self.eu else self.de(m[0]), x)
        return re.sub(r"(?<![0-9a-f])[0-9a-f]{24}(?![0-9a-f])", lambda m: self.de(m[0]) if m[0] == self.h or m[0] in self.mapa else m[0], x)


def _linhas(t: str, filtros: dict) -> list[dict]:
    out = []
    for r in banco._selecionar_todos(t, filtros):
        r = {k: v for k, v in r.items() if k not in _SEM and v not in (None, "")}
        if isinstance(r.get("dados"), str):
            r["dados"] = banco._de_js(r["dados"])
        out.append(r)
    return out


def _estados(email: str) -> dict:
    out = {}
    for r in banco._selecionar_todos("monitor_estado", {"email": email}, ["id", "chave", "dados", "atualizado"]):
        d = banco._de_js(r["dados"]) or {}
        if r["chave"] == "protecao":
            d = {**{k: v for k, v in d.items() if k not in ("pin", "erros", "trava")}, "pin_criado": bool(d.get("pin"))}
        elif r["chave"] == "push":
            d = {"aparelhos_ligados": len(d.get("ap") or [])}
        out[r["chave"]] = {"dados": d, "atualizado": r["atualizado"]}
    return out


def _amizades(n: _Nomes) -> dict:
    rel = [(r["id"].split("|")[2], r["dados"]) for r in banco._cfg_prefixo(f"amz|{n.h}|")]
    blq = [r["id"].split("|")[2] for r in banco._cfg_prefixo(f"blq|{n.h}|")]
    return {"amigos_e_pedidos": [{"jogador": n.de(o), "situacao": d.get("estado"), "desde": d.get("em")} for o, d in rel], "bloqueados": [n.de(o) for o in blq]}


def _mensagens(n: _Nomes) -> list[dict]:
    ls = {r["id"]: r for c in ("de_h", "para_h") for r in banco._selecionar_todos("msg_mensagens", {c: n.h, "removida": 0}, ["id", "de_h", "para_h", "texto", "criado_em", "lida_em"])}
    return [{"de": n.de(r["de_h"]), "para": n.de(r["para_h"]), "texto": r["texto"], "em": r["criado_em"], "lida_em": r["lida_em"]} for r in sorted(ls.values(), key=lambda r: r["criado_em"])]


def montar(ator: banco.Ator) -> dict:
    import moderacao as MO
    email = seg.normalizar_email(ator.email)
    n = _Nomes(email)
    partes = {
        "conta": lambda: banco.sis_conta_por_id(ator.id) or {},
        "aprendizado_e_preferencias": lambda: banco.ler_dados(ator, ator.email),
        "jogo": lambda: _estados(email),
        "mensagens_com_amigos": lambda: _mensagens(n),
        "amizades": lambda: _amizades(n),
        "punicoes": lambda: MO.situacao(email, False)["itens"],
        "tickercoins_extrato": lambda: _linhas("tc_livro", {"conta_id": ator.id}),
        "tickercoins_itens": lambda: _linhas("tc_compras", {"conta_id": ator.id}),
        "notificacoes": lambda: [r for a in (False, True) for r in banco.notif_listar(ator, None, a, limite=1000)],
        "atividades": lambda: banco.atividades_do_ator(ator, 1000),
        "sessoes_ativas": lambda: len(banco.sessoes_do_ator(ator)),
        **{nome: (lambda t=t, cols=cols: list({r.get("id") or i: r for c in cols for i, r in enumerate(_linhas(t, {c: email}))}.values())) for nome, (t, cols) in _POR_EMAIL.items()},
    }
    out, faltou = {}, []
    for nome, f in partes.items():
        try:
            out[nome] = f()
        except Exception as e:                               # uma parte que falha é dita no arquivo: nunca entregar incompleto em silêncio
            banco.registrar_erro("exportacao." + nome, e)
            faltou.append(nome)
    banco.auditar(ator.id, "dados.exportados", ator.id)
    return {"gerado_em": seg.iso(), "nao_incluido": FORA, **({"nao_consegui_ler_agora": faltou} if faltou else {}), **n.limpar(out)}
