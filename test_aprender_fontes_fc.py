"""Fontes das perguntas antigas de Finanças e Cartões (aprender_fontes_fc.py)."""
import aprender_areas as AA
import aprender_banco_admin as AB
import aprender_fontes_fc as AF
import edu_conteudo as E
import jornada_conteudo as J


def test_toda_pergunta_mapeada_existe_e_ganhou_fonte_e_data():
    assert len(AF.MAPA) >= 10
    for pid, chaves in AF.MAPA.items():
        ex = J.EX_POR_ID[pid]
        assert ex["fonte"] == chaves and ex["validado"] == AF.V, pid
        assert all(c in E.FONTES and E.FONTES[c][1].startswith("https://") for c in chaves), pid


def test_so_financas_e_cartoes():
    for pid in AF.MAPA:
        assert AA.area_da_licao(J.EX_POR_ID[pid]["licao"]) in ("financas", "cartoes"), pid


def test_painel_sem_fonte_quebrada():
    for a in AB.resumo()["areas"]:
        assert a["contagem"]["fonte_quebrada"] == 0, a["id"]
