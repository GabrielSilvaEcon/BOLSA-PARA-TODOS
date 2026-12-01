"""Job das Guerras de Clãs: avança o calendário (escalação → sábado → domingo → apuração), apura, paga recompensas pendentes. Idempotente; rodar de novo retoma."""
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
    print(r)
    sys.exit(1 if r.get("erros") else 0)
