"""Barra de nível do clã: pontos que faltam para o próximo nível."""
import clan_servico as CS


def test_nivel_fim_acompanha_os_pontos_e_some_no_ultimo_nivel():
    for pontos, fim in ((0, 100), (99, 100), (100, 300), (1180, 1500), (10000, None), (50000, None)):
        assert CS.nivel_fim(pontos) == fim, pontos
