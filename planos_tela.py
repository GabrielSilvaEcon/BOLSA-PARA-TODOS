"""Tela de Planos do app: plano da pessoa e o que cada plano libera NO JOGO. Sem pagamento (ainda não há cobrança)."""
from __future__ import annotations

import planos as PL

# recursos dos planos que existem no app (os do Streamlit, como IA e comparador, ficam de fora)
DO_APP = ("comp_ordens_dia", "carteira_posicoes", "comp_ligas_entrar", "comp_ligas_criar", "comp_liga_membros")
ROTULO_APP = {
    "comp_ordens_dia": "Ordens na carteira por dia",
    "carteira_posicoes": "Ativos diferentes na carteira",
    "comp_ligas_entrar": "Ligas de amigos que pode entrar",
    "comp_ligas_criar": "Ligas privadas que pode criar",
    "comp_liga_membros": "Membros por liga criada",
}


def montar(assinatura: dict, limite=PL.limite, precos: dict | None = None) -> dict:
    precos = precos or {}
    lista = []
    for pid in PL.PLANOS:
        rec = [{"rotulo": ROTULO_APP[r], "valor": int(limite(pid, r))} for r in DO_APP]
        p = precos.get(pid)
        lista.append({"id": pid, "rotulo": PL.ROTULO[pid], "recursos": rec,
                      "preco": float(p) if isinstance(p, (int, float)) and p > 0 else None})
    a = assinatura or {}
    return {"meu": a.get("plano") or "gratuito", "dias": a.get("dias"), "cancelado": bool(a.get("cancelado")), "planos": lista}
