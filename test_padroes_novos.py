"""Padrões de candle novos: cada um reconhece a forma clássica e recusa a forma parecida que não é ele."""
import setups as SU


def V(o, h, l, c):
    return {"o": o, "h": h, "l": l, "c": c, "v": 1000}


def queda(n=6, ini=110.0):
    return [V(ini - k, ini - k + 0.3, ini - k - 1.2, ini - k - 1) for k in range(n)]


def alta(n=6, ini=90.0):
    return [V(ini + k, ini + k + 1.2, ini + k - 0.3, ini + k + 1) for k in range(n)]


def tem(pid, v):
    return SU.PADROES[pid]["criterio"](v)


def test_martelo_invertido_so_depois_de_queda():
    x = V(104.0, 107.0, 103.9, 104.3)
    assert tem("martelo_invertido", queda() + [x]) and tem("martelo_invertido", queda() + [x])["stop"] < 103.9
    assert not tem("martelo_invertido", alta() + [x])


def test_enforcado_so_depois_de_alta():
    x = V(96.0, 96.1, 93.0, 96.05)
    assert tem("enforcado", alta() + [x])["stop"] > 96.1
    assert not tem("enforcado", queda() + [x])


def test_engolfo_de_baixa():
    assert tem("engolfo_baixa", [V(100, 102.2, 99.8, 102), V(102.3, 102.5, 98.9, 99.2)])
    assert not tem("engolfo_baixa", [V(100, 102.2, 99.8, 102), V(102.3, 102.5, 100.9, 101.2)])     # não engoliu


def test_penetracao_e_nuvem_negra_passam_da_metade_sem_engolir():
    a = V(104, 104.2, 99.8, 100)
    assert tem("penetracao", [a, V(99.5, 103.2, 99.3, 103)])
    assert not tem("penetracao", [a, V(99.5, 101.2, 99.3, 101)])          # não chegou à metade
    assert not tem("penetracao", [a, V(99.5, 105.2, 99.3, 105)])          # engoliu: aí é engolfo
    b = V(100, 104.2, 99.8, 104)
    assert tem("nuvem_negra", [b, V(104.5, 104.7, 100.8, 101)])
    assert not tem("nuvem_negra", [b, V(104.5, 104.7, 102.8, 103)])


def test_harami_de_alta():
    v = queda() + [V(104, 104.1, 99.9, 100), V(100.8, 102.0, 100.6, 101.9)]
    assert tem("harami_alta", v)
    assert not tem("harami_alta", alta() + [V(104, 104.1, 99.9, 100), V(100.8, 102.0, 100.6, 101.9)])   # precisa vir de queda


def test_estrelas_da_manha_e_da_noite():
    assert tem("estrela_manha", [V(105, 105.2, 99.8, 100), V(99.8, 100.2, 99.2, 99.6), V(99.8, 103.6, 99.7, 103.4)])
    assert not tem("estrela_manha", [V(105, 105.2, 99.8, 100), V(99.8, 100.2, 99.2, 99.6), V(99.8, 101.6, 99.7, 101.4)])
    assert tem("estrela_noite", [V(100, 105.2, 99.8, 105), V(105.2, 105.8, 104.9, 105.4), V(105.2, 105.3, 101.4, 101.6)])


def test_tres_soldados_e_tres_corvos():
    s = [V(100, 102.1, 99.9, 102), V(101.5, 103.6, 101.4, 103.5), V(103, 105.1, 102.9, 105)]
    assert tem("tres_soldados", s) and tem("tres_soldados", s)["stop"] < 99.9
    assert not tem("tres_soldados", s[:2] + [V(103, 105.1, 102.9, 103.2)])        # a terceira é fraca
    c = [V(105, 105.1, 102.9, 103), V(103.5, 103.6, 101.4, 101.5), V(102, 102.1, 99.9, 100)]
    assert tem("tres_corvos", c)


def test_todos_os_padroes_tem_carta_liga_e_licao():
    ids = {s["id"] for s in SU.catalogo()}
    for pid, sp in SU.PADROES.items():
        assert pid in ids and sp["licao"]["ideia"] and len(sp["licao"]["rotulos"]) >= 1 and sp["direcao"] in ("alta", "baixa")
        assert SU.info(pid)["tipo"] == "candle" and SU.liga_de(pid) in range(6)
    assert len([x for x in SU.catalogo() if x['tipo'] != 'indicador']) == 17
