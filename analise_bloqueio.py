"""Análise de Ativos por plano (monetização). Lógica pura.

Começa DESLIGADO (chave `ligado` no painel, cfg "analise_bloqueio"): enquanto não houver assinatura funcionando, ninguém é bloqueado.
Ligado:
 · Gratuito: 3 ativos diferentes por dia; vê cotação, gráfico, "Em palavras simples" e "A empresa é saudável?" (resumo).
 · Plus: ilimitado + preço justo (Graham e Bazin) e todos os indicadores.
 · Premium: tudo do Plus + Análise do Sistema (nota) e Conclusão.
O servidor tira os dados bloqueados da resposta (não basta esconder na tela)."""
from __future__ import annotations

CFG = "analise_bloqueio"
USO = "analise_uso"
PADRAO = {"ligado": False, "gratis_por_dia": 3}
ORDEM = {"gratuito": 0, "plus": 1, "premium": 2}
EXIGE = {"indicadores": "plus", "preco_justo": "plus", "nota": "premium", "conclusao": "premium"}
INDICADORES_GRATIS = 3


def config(cfg) -> dict:
    c = cfg if isinstance(cfg, dict) else {}
    try:
        n = max(0, min(100, int(c.get("gratis_por_dia", PADRAO["gratis_por_dia"]))))
    except (TypeError, ValueError):
        n = PADRAO["gratis_por_dia"]
    return {"ligado": c.get("ligado") is True, "gratis_por_dia": n}


def pode_abrir(cfg: dict, plano: str, uso, dia: str, ticker: str) -> tuple[bool, dict]:
    """(pode?, novo documento de uso). Plano pago ou bloqueio desligado: sempre pode. Rever o mesmo ativo no dia não gasta."""
    if not cfg["ligado"] or ORDEM.get(plano, 0) >= 1:
        return True, uso if isinstance(uso, dict) else {}
    u = uso if isinstance(uso, dict) and uso.get("dia") == dia else {"dia": dia, "vistos": []}
    vistos = [str(x) for x in (u.get("vistos") or [])][:200]
    if ticker in vistos:
        return True, {"dia": dia, "vistos": vistos}
    if len(vistos) >= cfg["gratis_por_dia"]:
        return False, {"dia": dia, "vistos": vistos}
    return True, {"dia": dia, "vistos": vistos + [ticker]}


def aplicar(out: dict, cfg: dict, plano: str) -> dict:
    """Tira da resposta o que o plano não libera e diz o que ficou bloqueado (o app mostra o cadeado)."""
    if not cfg["ligado"]:
        return {**out, "bloqueios": {}}
    nivel = ORDEM.get(plano, 0)
    bl = {k: p for k, p in EXIGE.items() if nivel < ORDEM[p]}
    o = dict(out)
    if "indicadores" in bl:
        o["indicadores"] = list(o.get("indicadores") or [])[:INDICADORES_GRATIS]
    if "preco_justo" in bl:
        o["preco_justo"] = {}
    if "nota" in bl:
        o["nota"] = None
    if "conclusao" in bl:                                  # a Conclusão da tela é o item "preco" do resumo
        o["resumo"] = [r for r in (o.get("resumo") or []) if not (isinstance(r, dict) and r.get("id") == "preco")]
    o["bloqueios"] = bl
    return o
