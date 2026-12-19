"""(Regra nova: o padrão ativa assim que se forma, sem região marcada.)
Cartas de padrão de candle (Martelo, Engolfo de Alta, Estrela Cadente): nunca ativam só pela aparência do candle.
Precisam do padrão (regras matemáticas), de uma região que o jogador marcou ANTES da partida, do candle FECHADO e das proporções da carta."""
import json

import pytest

import setups as SU
import setups_vivo as SV
import trader_battle as TB
import trader_dados as TD
from test_setups import A, B, T0, tick

DT = 4.0                                   # cada candle do gráfico dura 4 s no replay (3 passos de 4/3 s)


# ------------------------------------------------------------------ montagem
def candle(o, h, l, c, v=1000.0):
    return {"t": "x", "o": o, "h": h, "l": l, "c": c, "v": v}


def martelo(base=100.0):          # corpo pequeno no alto, sombra inferior longa, sombra superior curta
    return candle(base, base + 0.12, base - 1.0, base + 0.10)


def engolfo(base=100.0):          # dois candles: um de baixa e outro de alta que envolve o corpo do anterior
    return [candle(base + 0.5, base + 0.6, base - 0.1, base + 0.0), candle(base - 0.1, base + 0.9, base - 0.2, base + 0.7)]


def estrela(base=100.0):          # corpo pequeno embaixo, sombra superior longa, sombra inferior curta
    return candle(base, base + 1.0, base - 0.12, base - 0.10)


def regiao(tipo, lo, hi):
    return {"id": "r1", "tipo": tipo, "min": lo, "max": hi, "partida": "p", "criada_em": 0.0}


FUNDO = [candle(101, 101.3, 100.7, 101.1)] * 6          # histórico qualquer antes do padrão


# ------------------------------------------------------------------ o detector (cenários 1, 2, 5, 6, 7)


def test_2_martelo_em_suporte_mas_sem_as_proporcoes_nao_ativa():
    reg = [regiao("suporte", 98.5, 99.5)]
    assert SU.detectar("martelo", FUNDO + [martelo()], reg)                                # controle: este é válido
    sombra_curta = candle(100, 100.12, 99.85, 100.10)                                     # sombra inferior < 2x o corpo
    corpo_grande = candle(99.0, 100.1, 98.95, 100.0)                                     # corpo > 35% da amplitude
    sombra_alta = candle(100, 100.4, 99.0, 100.10)                                       # sombra superior grande
    fecha_embaixo = candle(100.0, 100.0, 99.0, 99.2)                                     # fecha na metade de baixo
    for ruim in (sombra_curta, corpo_grande, sombra_alta, fecha_embaixo):
        assert SU.detectar("martelo", FUNDO + [ruim], [regiao("suporte", ruim["l"] - 0.1, ruim["l"] + 0.1)]) is None




def test_engolfo_exige_corpo_envolvendo_por_completo_e_cores_certas():
    reg = [regiao("suporte", 99.7, 100.2)]
    a, b = engolfo()
    assert SU.detectar("engolfo_alta", FUNDO + [a, candle(b["o"], b["h"], b["l"], a["o"] - 0.05)], reg) is None   # o corpo atual não cobre todo o anterior
    assert SU.detectar("engolfo_alta", FUNDO + [candle(a["c"], a["h"], a["l"], a["o"]), b], reg) is None          # o anterior era de alta
    assert SU.detectar("engolfo_alta", FUNDO + [a, candle(b["c"], b["h"], b["l"], b["o"])], reg) is None          # o atual é de baixa






def test_7_padrao_valido_com_regiao_marcada_ativa_com_entrada_stop_e_alvo_2_para_1():
    v = FUNDO + [martelo()]
    s = SU.detectar("martelo", v, [regiao("suporte", 98.5, 99.5)])
    entrada = v[-1]["c"]
    assert s["direcao"] == "alta" and s["stop"] < v[-1]["l"]                              # stop abaixo da mínima do padrão
    assert s["alvo"] == pytest.approx(entrada + 2 * (entrada - s["stop"]), abs=1e-3)      # risco/retorno de 2:1
    assert s["regiao"]["tipo"] == "suporte"
    e = SU.detectar("engolfo_alta", FUNDO + engolfo(), [regiao("suporte", 99.7, 100.2)])
    assert e["stop"] < min(x["l"] for x in engolfo())                                      # abaixo da menor mínima dos dois candles
    c = SU.detectar("estrela_cadente", FUNDO + [estrela()], [regiao("resistencia", 100.5, 101.5)])
    assert c["direcao"] == "baixa" and c["stop"] > estrela()["h"] and c["alvo"] < estrela()["c"]


def test_regioes_das_marcas_guardam_id_tipo_faixa_partida_e_momento():
    marcas = {"niveis": [{"preco": 99.0, "rotulo": "Suporte", "papel": "suporte"}, {"preco": 105.0, "rotulo": "Resistência", "papel": "resistencia"},
                         {"preco": 110.0, "rotulo": "Alvo", "papel": "alvo"}],
              "zonas": [{"i1": 1, "p1": 97.0, "i2": 5, "p2": 96.0, "reacao": "alta"}]}
    r = SU.regioes_das_marcas(marcas, atr=1.0, ref=100.0, partida="p9", jog_n=2, rodada=1, criada_em=123.0)
    assert [x["tipo"] for x in r] == ["suporte", "resistencia", "zona_alta"]               # só o que serve de contexto; o alvo não vira região
    assert all(x["partida"] == "p9" and x["criada_em"] == 123.0 and x["id"].startswith("p9:2:1:") for x in r)
    assert (r[0]["min"], r[0]["max"]) == (98.5, 99.5)                                      # tolerância de meio ATR para cada lado
    assert (r[2]["min"], r[2]["max"]) == (95.5, 97.5)                                      # zona: os limites que o jogador desenhou, mais a tolerância


# ------------------------------------------------------------------ o motor da partida (cenários 3, 4, 7, 8, 9, 10)
def _plantar(cen, k, o, h, l, c):
    """Troca o candle k do replay (3 passos) por um candle com esse formato."""
    ini = cen["n_analise"]
    cen["candles"][ini + 3 * k] = {**cen["candles"][ini + 3 * k], "o": o, "h": o, "l": l, "c": l}
    cen["candles"][ini + 3 * k + 1] = {**cen["candles"][ini + 3 * k + 1], "o": l, "h": h, "l": l, "c": h}
    cen["candles"][ini + 3 * k + 2] = {**cen["candles"][ini + 3 * k + 2], "o": h, "h": h, "l": min(h, c), "c": c}


def _partida(carta="martelo", marcas="suporte", plantar=True):
    cen = TD.demo_corrida("rapida", 11)
    sp = TB.CORRIDAS["rapida"]
    ref = cen["candles"][cen["n_analise"] - 1]["c"]
    base = round(ref * 0.97, 2)
    if plantar:
        _plantar(cen, 2, base, base + 0.12, base - 1.0, base + 0.10)
    p = TB.nova_partida(cen, sp["tf"], [A, B], 1000.0, pid="sala1", multi=True, apostas={j: {"stake": 10_000.0, "pat": 500_000.0} for j in (A, B)}, corrida="rapida")
    mk = {"niveis": [{"preco": base - 1.0, "rotulo": "Suporte", "papel": marcas}] if marcas else [], "tendencias": [], "notas": [], "zonas": []}
    for j in (A, B):
        TB.salvar_estrategia(p, j, {"direcao": "alta", "tipo": "continuacao", "confianca": 3}, mk if j == A else None, 0, T0)
    p["setups"] = SV.iniciar([A, B], {A: [carta], B: []})
    return p, cen, base










def test_8_o_mesmo_sinal_processado_duas_vezes_ativa_uma_vez_so():
    p, cen, _ = _partida()
    tick(p, cen, T0 + 3 * DT + 0.2)
    tick(p, cen, T0 + 3 * DT + 0.3)
    tick(p, cen, T0 + 3 * DT + 0.4)
    assert len(p["setups"]["sinais"]) == 1




def test_regioes_ficam_congeladas_com_id_tipo_faixa_partida_e_momento():
    p, cen, base = _partida()
    tick(p, cen, T0 + 1.0)
    reg = p["setups"]["regioes"]["1|" + A]
    assert len(reg) == 1 and reg[0]["tipo"] == "suporte" and reg[0]["partida"] == "sala1" and reg[0]["criada_em"] == T0 and reg[0]["id"]
    assert reg[0]["min"] < base - 1.0 < reg[0]["max"]
    antes = json.dumps(reg)
    tick(p, cen, T0 + 5.0)
    assert json.dumps(p["setups"]["regioes"]["1|" + A]) == antes                          # não muda mais durante a partida


def test_10_reinicializacao_ou_reconexao_nao_duplica_sinais():
    p, cen, _ = _partida()
    tick(p, cen, T0 + 3 * DT + 0.2)
    assert len(p["setups"]["sinais"]) == 1
    p2 = json.loads(json.dumps(p))                                                         # o servidor reiniciou: o estado volta do banco
    for t in (T0 + 3 * DT + 0.3, T0 + 3 * DT + 1.0, T0 + 3 * DT + 2.0):                    # o jogador reconecta e consulta várias vezes
        tick(p2, cen, t)
    assert len(p2["setups"]["sinais"]) == 1 and p2["setups"]["sinais"][0]["id"] == p["setups"]["sinais"][0]["id"]


def test_os_tres_padroes_usam_um_motor_so():
    assert {"martelo", "engolfo_alta", "estrela_cadente"} <= set(SU.PADROES)
    assert all(set(v) == {"nome", "direcao", "regioes", "criterio", "n", "licao"} for v in SU.PADROES.values())
    rar = {s["id"]: s["raridade"] for s in SU.catalogo() if s["id"] in SU.PADROES}
    assert (rar["martelo"], rar["engolfo_alta"], rar["estrela_cadente"]) == ("comum", "rara", "comum") and set(rar) == set(SU.PADROES)




# ------------------------------------------------------------------ regra nova: o padrão ativa ao se formar, sem suporte/resistência desenhados
def test_padrao_valido_ativa_sem_nenhuma_regiao():
    assert SU.detectar("martelo", FUNDO + [martelo()], [])
    assert SU.detectar("martelo", FUNDO + [martelo()])
    assert SU.detectar("engolfo_alta", FUNDO + engolfo(), [])
    assert SU.detectar("estrela_cadente", FUNDO + [estrela()], [])


def test_regiao_marcada_nao_muda_o_resultado():
    v = FUNDO + [martelo()]
    for reg in ([regiao("suporte", 90.0, 91.0)], [regiao("resistencia", 98.5, 99.5)]):
        assert bool(SU.detectar("martelo", v, reg)) == bool(SU.detectar("martelo", v, []))


def test_sem_o_padrao_nao_ativa():
    assert SU.detectar("martelo", FUNDO, []) is None
    assert SU.detectar("estrela_cadente", FUNDO + [martelo()], []) is None


@pytest.fixture(autouse=True)
def _ritmo_4s(monkeypatch):
    monkeypatch.setattr(TB, "SEG_POR_CANDLE", 4.0)                  # estes testes usam DT = 4 s por candle
