"""Fontes das perguntas antigas de Investimentos (aprender_fontes_inv.py)."""
import aprender_banco_admin as AB
import aprender_fontes_inv as AF
import edu_conteudo as E
import jornada_conteudo as J


def test_toda_pergunta_mapeada_existe_e_ganhou_fonte_e_data():
    assert len(AF.MAPA) >= 60
    for pid, chaves in AF.MAPA.items():
        ex = J.EX_POR_ID[pid]
        assert ex["fonte"] == chaves and ex["validado"] == AF.V, pid
        assert all(c in E.FONTES and E.FONTES[c][1].startswith("https://") for c in chaves), pid


def test_so_perguntas_de_investimentos_e_nada_de_certificacao():
    import aprender_areas as AA
    for pid in AF.MAPA:
        assert AA.area_da_licao(J.EX_POR_ID[pid]["licao"]) in ("investimentos", "cripto", "risco"), pid   # lições que mudaram de área


def test_painel_mostra_menos_sem_fonte_e_nenhuma_fonte_quebrada():
    inv = next(a for a in AB.resumo()["areas"] if a["id"] == "investimentos")
    assert inv["contagem"]["fonte_quebrada"] == 0
    assert inv["contagem"]["sem_fonte"] <= 115 - len(AF.MAPA)
