"""Minha Coleção: tudo o que é visual e pode ser da pessoa (avatar, cenários do perfil, cor dos candles, fundo da batalha e golpes), em abas e grupos,
com o que ela já tem, o que está usando e o que falta. Módulo puro: sem banco, não cobra e não entrega nada.
As cartas de setup ficam fora: mudam a batalha e moram em Minha Mesa."""
from __future__ import annotations

from datetime import date, datetime, timedelta

import loja_catalogo as LC
import loja_vitrine as VT
import personagem as PG

ABAS = (("avatar", "Avatar"), ("cenario", "Cenários"), ("velas", "Gráfico"), ("fundo_batalha", "Batalha"), ("golpe", "Golpes"))
GRUPOS_KIND = {"velas": "Cores dos candles", "fundo_batalha": "Fundos da batalha", "golpe": "Golpes especiais"}
DIAS_NOVO = 3                                     # por quantos dias o item que chegou mostra "NOVO"
KINDS = ("avatar", "velas", "fundo_batalha", "golpe")
GOLPE_PADRAO = "golpe_energia"                    # o golpe grátis: vale enquanto nenhum outro está em uso


def partes(item_id: str) -> tuple[str, str] | None:
    """"av_<campo>_<peça>" → (campo, peça) de uma peça que existe; None para os outros itens."""
    for campo in PG.CAMPOS:
        pre = f"av_{campo}_"
        if str(item_id).startswith(pre) and item_id[len(pre):] in PG._ids(campo):
            return campo, item_id[len(pre):]
    return None


def da_para_tirar(item_id: str, kind: str) -> bool:
    """O que tem um "sem nada" para voltar. Cabelo, cor e cenário só se trocam por outro."""
    if kind != "avatar":
        return item_id != GOLPE_PADRAO
    p = partes(item_id)
    return bool(p) and "nenhum" in PG._ids(p[0])


def montar(produtos: list[dict], vigentes: list[dict], equipado: dict, cfg: dict | None, hoje: date, agora: datetime, de_iso) -> dict:
    """`vigentes`: compras e prêmios em vigor. `equipado`: {tipo: id}. `cfg`: personagem salvo. `de_iso`: texto do banco → data."""
    cfg = {**PG.PADRAO, **(PG.normalizar(cfg) or {})}
    ganho = {}
    for c in vigentes:
        ganho.setdefault(c["produto_id"], de_iso(c.get("criado_em")))
    grupos: dict[str, dict[str, list]] = {a: {} for a, _ in ABAS}

    def por(aba, grupo, pid, nome, previa, kind, em_uso, p=None):
        quando = ganho.get(pid)
        tem = p is None or pid in ganho or em_uso
        if not tem and not LC.na_janela(p, hoje):
            return                                                          # item de temporada fora da época: não dá para ter agora
        x = {"id": pid, "nome": nome, "kind": kind, "previa": previa, "tem": tem, "em_uso": em_uso, "tira": em_uso and da_para_tirar(pid, kind),
             "novo": bool(tem and not em_uso and quando and agora - quando < timedelta(days=DIAS_NOVO))}
        if p is not None:
            x.update({"preco": int(p["preco"]), "so_liga": p.get("so_liga"), "so_em": p.get("so_em"), "desc": p.get("desc") or "", "raridade": VT.raridade(p)})
        grupos[aba].setdefault(grupo, []).append(x)

    for peca in PG.CATALOGO["cenario"]["pecas"]:                            # os cenários grátis não são itens da Loja: entram aqui
        if not peca["preco_tc"]:
            por("cenario", peca["colecao"], f"av_cenario_{peca['id']}", peca["nome"], {"tipo": "avatar", "campo": "cenario", "peca": peca["id"]}, "avatar",
                cfg["cenario"] == peca["id"])
    por("golpe", GRUPOS_KIND["golpe"], GOLPE_PADRAO, "Energia", {"tipo": "golpe", "golpe": "energia", "cor": "#FFC23E"}, "golpe", not (equipado or {}).get("golpe"))
    for p in produtos:
        ef = p.get("efeito") or {}
        kind = ef.get("kind")
        if kind not in KINDS:
            continue
        if kind != "avatar":
            por(kind, GRUPOS_KIND[kind], p["id"], p["nome"], VT.previa(p), kind, (equipado or {}).get(kind) == p["id"], p)
            continue
        campo = ef["campo"]
        if campo == "cenario":
            aba, grupo = "cenario", PG._ids(campo)[ef["peca"]]["colecao"]
        else:
            aba, grupo = "avatar", next(n for c, n in PG.ABAS if c == campo)
        por(aba, grupo, p["id"], p["nome"], VT.previa(p), kind, cfg.get(campo) == ef["peca"], p)
    ordem = {n: i for i, n in enumerate(PG.COLECOES)}
    out = []
    for a, nome in ABAS:
        gs = [{"nome": g, "tem": sum(x["tem"] for x in xs), "total": len(xs), "itens": sorted(xs, key=lambda x: (not x["em_uso"], not x["tem"]))}
              for g, xs in grupos[a].items()]
        out.append({"id": a, "nome": nome, "grupos": sorted(gs, key=lambda g: ordem.get(g["nome"], 0))})
    todos = [g for a in out for g in a["grupos"]]
    return {"abas": out, "tem": sum(g["tem"] for g in todos), "total": sum(g["total"] for g in todos), "personagem": cfg}
