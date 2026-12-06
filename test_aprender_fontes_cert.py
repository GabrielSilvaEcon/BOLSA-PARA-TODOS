"""Fontes das perguntas de Certificações (aprender_fontes_cert.py)."""
import aprender_areas as AA
import aprender_banco_admin as AB
import aprender_fontes_cert as AC
import edu_conteudo as E
import jornada_conteudo as J


def test_toda_pergunta_mapeada_existe_e_ganhou_fonte_e_data():
    assert len(AC.MAPA) >= 60
    for pid, chaves in AC.MAPA.items():
        ex = J.EX_POR_ID[pid]
        assert ex["fonte"] == chaves and ex["validado"] == AC.V, pid
        assert all(c in E.FONTES and E.FONTES[c][1].startswith("https://") for c in chaves), pid


def test_so_perguntas_de_certificacoes():
    for pid in AC.MAPA:
        assert AA.area_da_licao(J.EX_POR_ID[pid]["licao"]) == "certificacoes", pid


def test_painel_mostra_fontes_validas():
    c = next(a for a in AB.resumo()["areas"] if a["id"] == "certificacoes")["contagem"]
    assert c["fonte_quebrada"] == 0 and c["ok"] >= len(AC.MAPA) and c["sem_fonte"] <= 150 - len(AC.MAPA)
