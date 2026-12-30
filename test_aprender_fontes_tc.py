"""Fontes das perguntas antigas de Trading e Cripto (aprender_fontes_tc.py)."""
import aprender_areas as AA
import aprender_banco_admin as AB
import aprender_fontes_tc as AT
import edu_conteudo as E
import jornada_conteudo as J


def test_toda_pergunta_mapeada_existe_e_ganhou_fonte_e_data():
    assert len(AT.MAPA) >= 30
    for pid, chaves in AT.MAPA.items():
        ex = J.EX_POR_ID[pid]
        assert ex["fonte"] == chaves and ex["validado"] == AT.V, pid
        assert all(c in E.FONTES and E.FONTES[c][1].startswith("https://") for c in chaves), pid


def test_so_trading_as_areas_que_sairam_dele_e_cripto():
    for pid in AT.MAPA:
        assert AA.area_da_licao(J.EX_POR_ID[pid]["licao"]) in ("trading", "tecnica", "risco", "psicologia", "cripto"), pid


def test_painel_sem_fonte_quebrada():
    for a in AB.resumo()["areas"]:
        assert a["contagem"]["fonte_quebrada"] == 0, a["id"]
