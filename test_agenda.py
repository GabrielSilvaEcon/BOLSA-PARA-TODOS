"""As datas que a tela inicial manda para os avisos do celular (/home -> agenda)."""
from datetime import datetime, timedelta, timezone

import api.main as M
import clan_guerra_viva as GV

BRT = timezone(timedelta(hours=-3))


def ms(*a) -> int:
    return int(datetime(*a, tzinfo=BRT).timestamp() * 1000)


def test_temporada_acaba_no_primeiro_dia_do_mes_seguinte():
    assert M._agenda(False, datetime(2026, 12, 31, 23, 59, tzinfo=BRT)) == {"temporada_fim": ms(2027, 1, 1), "guerras": []}
    assert M._agenda(False, datetime(2027, 2, 1, tzinfo=BRT))["temporada_fim"] == ms(2027, 3, 1)


def test_guerra_so_para_quem_tem_cla_e_so_as_que_nao_acabaram():
    quarta, domingo = datetime(2027, 1, 6, 15, tzinfo=BRT), datetime(2027, 1, 10, 15, tzinfo=BRT)      # guerra: sábado 9 e domingo 10
    assert M._agenda(True, quarta)["guerras"] == [[ms(2027, 1, 9), ms(2027, 1, 11)], [ms(2027, 1, 16), ms(2027, 1, 18)]]
    assert M._agenda(True, domingo)["guerras"][0] == [ms(2027, 1, 9), ms(2027, 1, 11)]                  # ao vivo: ainda conta
    assert len(M._agenda(True, domingo)["guerras"]) == 3


def test_guerra_desligada_ou_com_erro_nao_derruba_a_tela_inicial(monkeypatch):
    monkeypatch.setattr(GV, "config", lambda: {**GV.CONFIG_PADRAO, "ativa": False})
    assert M._agenda(True)["guerras"] == []
    monkeypatch.setattr(GV, "config", lambda: 1 / 0)
    assert M._agenda(True)["guerras"] == []
