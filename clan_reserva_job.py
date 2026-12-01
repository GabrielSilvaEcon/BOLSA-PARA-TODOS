"""Job da Reserva do Clã: coleta a Selic, reconcilia sagas interrompidas e (às segundas) fecha a semana. Roda fora do app (GitHub Actions), tolerante a repetição.

Uso: python clan_reserva_job.py [--fechar] [--agora ISO]. Sem --fechar só coleta e reconcilia; com --fechar também fecha a última semana cheia (idempotente).
Sai com código 1 se algo falhou, para o Actions avisar; rodar de novo retoma de onde parou.
"""
from __future__ import annotations

import sys
from datetime import datetime, timezone

import banco
import clan_reserva as R
import clan_selic as S


def rodar(fechar: bool = False, agora: datetime | None = None, buscar=None) -> dict:
    out: dict = {}
    out["selic"] = S.coletar(buscar, agora)
    out["reconciliacao"] = R.reconciliar(agora)
    import clan_servico as CS
    out["clas"] = {"votacoes_apuradas": CS.apurar_pendentes(agora), "reparos": CS.reparar_orfaos(agora)}
    import clan_social as K
    out["clas"]["sucessao"] = K.verificar_todas(agora)       # expulsões vencidas e entradas interrompidas
    if fechar:
        try:
            out["fechamento"] = R.fechar_semana(agora)
        except Exception as e:                       # ex.: SemTaxa (sem nenhuma taxa vigente): não inventa, avisa e tenta na próxima
            banco.registrar_erro("clan_reserva_job", e)
            out["fechamento"] = {"erro": e.__class__.__name__ + ": " + str(e)[:160], "falhas": [{"erro": str(e)[:160]}]}
    return out


if __name__ == "__main__":
    ag = None
    if "--agora" in sys.argv:
        ag = datetime.fromisoformat(sys.argv[sys.argv.index("--agora") + 1].replace("Z", "+00:00")).astimezone(timezone.utc)
    ok, motivo = banco.pronto(True)
    if not ok:
        print("banco indisponível:", motivo)
        sys.exit(1)
    r = rodar("--fechar" in sys.argv, ag)
    print(r)
    sys.exit(1 if (r.get("fechamento") or {}).get("falhas") else 0)
