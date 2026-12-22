"""Aviso das linhas que o JOGADOR desenhou no Gráfico: "PETR4 chegou na resistência que você marcou".

Puro (sem rede e sem banco). O app não opina: só conta que o preço chegou onde a própria pessoa marcou. A conferência olha as velas desde o
momento em que a linha foi feita, então um toque que aconteceu com o app fechado também é encontrado quando a pessoa volta.
"""
from __future__ import annotations

CHAVE = "linhas_grafico"             # em monitor_estado (some junto com a conta)
MAX_LINHAS = 12                      # por ativo
MAX_ATIVOS = 20
TIPOS = {"resistencia": "resistência", "suporte": "suporte"}   # a linha de tendência é inclinada: fica sem aviso
LONGE = 0.003                        # o preço precisa se afastar 0,3% da linha antes de "chegar" nela (senão avisaria na hora do desenho)


def linhas_validas(brutas) -> list[tuple[str, float]]:
    """Só suporte e resistência com preço que faça sentido, sem repetir."""
    out: list[tuple[str, float]] = []
    for x in brutas or []:
        try:
            tipo, preco = str(x.get("tipo")), float(x.get("preco"))
        except (AttributeError, TypeError, ValueError):
            continue
        if tipo in TIPOS and 0 < preco < 1e9:
            k = (tipo, float(f"{preco:.6g}"))
            if k not in out:
                out.append(k)
    return out[-MAX_LINHAS:]


def guardar(doc: dict | None, ativo: dict, linhas: list[tuple[str, float]], agora: str, preco: float | None) -> dict:
    """Troca as linhas de um ativo. As que não mudaram continuam com a hora e o estado antigos; lista vazia tira o ativo."""
    itens = [a for a in (doc or {}).get("itens") or [] if isinstance(a, dict)]
    velho = next((a for a in itens if a.get("caminho") == ativo["caminho"]), {})
    antigas = {(l["tipo"], l["preco"]): l for l in velho.get("linhas") or []}
    itens = [a for a in itens if a.get("caminho") != ativo["caminho"]]
    if linhas:
        novas = [antigas.get(k) or {"tipo": k[0], "preco": k[1], "desde": agora, "px": preco} for k in linhas]
        itens.append({**ativo, "linhas": novas})
    return {"v": 1, "itens": itens[-MAX_ATIVOS:]}


def _longe(p, nivel) -> bool:
    return p is not None and abs(p - nivel) / nivel >= LONGE


def toque(velas: list[dict], linha: dict) -> str | None:
    """Momento da primeira vela, depois do desenho, em que o preço chegou na linha. None se ainda não chegou."""
    nivel, desde, px = linha["preco"], linha["desde"], linha.get("px")
    antes = [v for v in velas if v["t"] <= desde]
    fila = []
    if antes and px is not None:          # a vela em que a linha foi feita: só vale o caminho do preço daquele momento até o fim dela
        c = antes[-1]["c"]
        fila.append({"t": desde, "h": max(px, c), "l": min(px, c), "c": c})
    ant = px if px is not None else (antes[-1]["c"] if antes else None)
    armada = _longe(ant, nivel)
    for v in fila + [v for v in velas if v["t"] > desde]:
        baixo, alto = v.get("l", v["c"]), v.get("h", v["c"])
        if ant is not None:
            baixo, alto = min(baixo, ant), max(alto, ant)      # salto de um dia para o outro também passa pela linha
        if armada and baixo <= nivel <= alto:
            return v["t"]
        ant = v["c"]
        armada = armada or _longe(ant, nivel)
    return None


def juntar(*series: list[dict]) -> list[dict]:
    """Séries da mais detalhada para a menos: cada uma só completa o passado que a anterior não alcança."""
    out: list[dict] = []
    for s in series:
        corte = out[0]["t"][:10] if out else None
        out = [v for v in s or [] if corte is None or v["t"][:10] < corte] + out
    return out


def _preco(v: float) -> str:
    casas = 2 if v >= 1 else 4
    return f"{v:,.{casas}f}".replace(",", "X").replace(".", ",").replace("X", ".")


def notificacao(ativo: dict, linha: dict, quando: str) -> dict:
    """O aviso da caixa de Mensagens. Fato e nada mais: sem dizer o que fazer."""
    nome = TIPOS[linha["tipo"]]
    dia = f"{quando[8:10]}/{quando[5:7]}" + (f" às {quando[11:16]}" if len(quando) >= 16 else "")
    de = "na sua resistência" if linha["tipo"] == "resistencia" else "no seu suporte"
    marcou = "Resistência que você marcou" if linha["tipo"] == "resistencia" else "Suporte que você marcou"
    chave = f"linha|{ativo['caminho']}|{linha['tipo']}|{linha['preco']}"
    return {"dedup": f"{chave}|{linha['desde']}", "regra_id": chave, "categoria": "preco", "importancia": "media", "ativo": ativo["codigo"],
            "titulo": f"{ativo['codigo']} chegou {de}", "origem": "grafico",
            "texto": f"{marcou}: {ativo['moeda']} {_preco(linha['preco'])}. O preço chegou nela em {dia}. Veja no gráfico o que acontece agora. "
                     f"Pode haver atraso. Não é recomendação de investimento.",
            "dados": {"grafico": {k: ativo[k] for k in ("caminho", "codigo", "moeda")}, "linha": nome}}
