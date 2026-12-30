"""Fontes das perguntas antigas de Especializações (aprender_fontes_esp.py)."""
import aprender_areas as AA
import aprender_banco_admin as AB
import aprender_fontes_esp as AE
import edu_conteudo as E
import jornada_conteudo as J


def test_toda_pergunta_mapeada_existe_e_ganhou_fonte_e_data():
    assert len(AE.MAPA) >= 15
    for pid, chaves in AE.MAPA.items():
        ex = J.EX_POR_ID[pid]
        assert ex["fonte"] == chaves and ex["validado"] == AE.V, pid
        assert all(c in E.FONTES and E.FONTES[c][1].startswith("https://") for c in chaves), pid


def test_so_especializacoes():
    for pid in AE.MAPA:
        assert AA.area_da_licao(J.EX_POR_ID[pid]["licao"]) in ("especializacoes", "financas", "economia"), pid   # trilhas que mudaram de área


def test_painel_sem_fonte_quebrada():
    for a in AB.resumo()["areas"]:
        assert a["contagem"]["fonte_quebrada"] == 0, a["id"]
