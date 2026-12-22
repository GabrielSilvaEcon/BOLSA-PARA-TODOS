"""Job das Guerras de Clãs: apura a Guerra ao vivo que terminou (prêmio e pontos, idempotente) e roda o calendário das guerras antigas. Rodar de novo retoma."""
from __future__ import annotations

import sys

import banco
import clan_guerra as CG

if __name__ == "__main__":
    ok, motivo = banco.pronto(True)
    if not ok:
        print("banco indisponível:", motivo)
        sys.exit(1)
    r = CG.processar()
    try:
        import clan_guerra_viva as GV
        res = GV.apurar()
        r["guerra_viva"] = {"guerra": res["guerra"], "vencedor": res["vencedor"]} if res else "ao vivo"
    except Exception as e:
        banco.registrar_erro("clan_guerra_viva.apurar", e)
        r["erros"] = r.get("erros", 0) + 1
    print(r)
    sys.exit(1 if r.get("erros") else 0)
