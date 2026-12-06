"""Última rodada de fontes (aprender_fontes_fim.py) e fecho do programa de fontes."""
import aprender_banco_admin as AB
import aprender_fontes_fim as AM
import edu_conteudo as E
import jornada_conteudo as J


def test_mapeadas_ganharam_fonte_e_data():
    for pid, chaves in AM.MAPA.items():
        ex = J.EX_POR_ID[pid]
        assert ex["fonte"] == chaves and ex["validado"] == AM.V, pid
        assert all(c in E.FONTES and E.FONTES[c][1].startswith("https://") for c in chaves), pid


def test_nenhuma_fonte_quebrada_em_nenhuma_area():
    r = AB.resumo()
    assert r["geral"]["fonte_quebrada"] == 0 and r["geral"]["sem_data"] == 0
    assert r["geral"]["ok"] >= 600
