"""Gestão da carteira para o app: distribuição (classe, setor, país, moeda, fator), concentração e pontos de atenção.
Usa as contas puras de `gestao.py` sobre as posições do resumo da carteira (`carteira_unica.resumo`)."""
from __future__ import annotations

import gestao as G


def _setor(tk: str, classe: str | None) -> str:
    try:
        import ativos_jogo as A
        s = A.setor(tk)
        if s:
            return s
    except Exception:
        pass
    return G.CLASSES.get(classe or "outro", "Outros")


def montar(posicoes: list[dict], disponivel: float = 0.0, setor=_setor) -> dict:
    """posicoes: [{id, classe, valor, ...}]. `disponivel` entra como caixa. Retorna o que a tela mostra."""
    ps = []
    for x in posicoes:
        v = x.get("valor")
        if not G._ok(v) or v <= 0:
            continue
        c = x.get("classe") or "outro"
        p = {"id": x["id"], "nome": x["id"], "classe": c, "valor": float(v), "moeda": G.moeda_do_ticker(x["id"])}
        p["pais"] = G.pais_do_ticker(x["id"], c)
        p["setor"] = setor(x["id"], c)
        p["fator"] = G.fator_de_risco(p)
        ps.append(p)
    if G._ok(disponivel) and disponivel > 0:
        ps.append({"id": "Caixa", "nome": "Caixa", "classe": "caixa", "valor": float(disponivel), "moeda": "BRL", "pais": "Brasil",
                   "setor": "Caixa", "fator": "Juros pós-fixados (CDI)"})
    rot = []
    for p in ps:
        rot.append({**p, "classe": G.CLASSES.get(p["classe"], p["classe"]), "_c": p["classe"]})

    def dist(campo):
        return [{"nome": d["nome"], "valor": round(d["valor"], 2), "pct": round(d["pct"] * 100, 1)}
                for d in G.distribuicao(rot, campo)]
    conc = G.concentracao([p["valor"] for p in ps if p["classe"] != "caixa"])
    try:
        alertas = [{"texto": a["texto"], "tipo": a["tipo"]} for a in G.avaliar_concentracao(ps)]
    except Exception:
        alertas = []
    return {
        "total": round(sum(p["valor"] for p in ps), 2),
        "por": {"classe": dist("classe"), "setor": dist("setor"), "pais": dist("pais"), "moeda": dist("moeda"),
                "fator": dist("fator"), "ativo": dist("nome")},
        "concentracao": ({"n": conc["n"], "n_efetivo": round(conc["n_efetivo"], 1), "top1": round(conc["top1"] * 100, 1),
                          "top3": round(conc["top3"] * 100, 1)} if conc.get("ok") else None),
        "alertas": alertas,
    }
