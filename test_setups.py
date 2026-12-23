"""Setups colecionáveis do Trade Game: catálogo e artes modulares, detectores, coleção, baús, e a ativação ao vivo no X1 (pausa sincronizada,
janela de 5 s, aceitar e recusar, ausência de sinais retroativos)."""
import copy
import json

import pytest

import cartas_catalogo as CAT
import setups as SU
import setups_vivo as SV
import trader_battle as TB
import trader_dados as TD
from test_api import cli  # noqa: F401  (fixture: um jogador com conta e sessão)
from test_social_api import dois  # noqa: F401  (fixture: dois jogadores com conta e sessão)

A, B = "a@x.com", "b@x.com"
T0 = 1002.0                                   # instante em que o replay começa nas partidas montadas abaixo
AG = "2026-11-25T10:00:00"


@pytest.fixture(autouse=True)
def _cartas_valem(monkeypatch):
    """Os testes abaixo cobrem o jogo por cartas (sem a carta, sem o setup). A liberação geral tem os seus testes mais adiante."""
    monkeypatch.setattr(SU, "LIBERAR_TODOS", False)


# ====================================================================================== catálogo e artes modulares
def test_catalogo_tem_os_setups_com_todos_os_campos():
    cat = {s["id"]: s for s in SU.catalogo()}
    assert {"larry_williams", "turtle_trading", "mark_minervini", "setup_classico", "martelo", "engolfo_alta", "estrela_cadente"} <= set(cat)
    assert set(cat) == set(SU.DETECTORES) | set(SU.PADROES)
    for s in cat.values():
        assert s["nome"] and s["resumo"] and s["caracteristicas"] and s["indicadores"] and s["regra"]["compra"] and s["raridade"] in CAT.RARIDADES
        assert set(s["assets"]) == {"carta", "ativacao", "moldura", "icone", "efeitos"} and s["cores"]["principal"]
        assert s["id"] in SU.DETECTORES or s["id"] in SU.PADROES


def test_so_a_arte_que_existe_vale_e_o_setup_se_declara_provisorio_sozinho():
    larry = SU.info("larry_williams")
    assert larry["assets"]["carta"] == "assets/setups/larry_williams/carta.jpg"      # a arte enviada, usada como veio
    assert larry["assets"]["ativacao"] is None and larry["provisorio"]               # falta a arte da animação: ainda provisório
    for sid in ("turtle_trading", "mark_minervini"):                                  # as artes enviadas, usadas como vieram
        assert SU.info(sid)["assets"]["carta"] == f"assets/setups/{sid}/carta.jpg" and SU.info(sid)["provisorio"]
    assert SU.info("setup_classico")["assets"]["carta"] == "assets/setups/setup_classico/carta.jpg" and SU.info("setup_classico")["provisorio"]


def test_trocar_arte_provisoria_pela_definitiva_nao_pede_codigo(tmp_path, monkeypatch):
    """Basta copiar o arquivo para a pasta do setup e escrever o nome no setup.json. Nome digitado errado não vira link quebrado."""
    pasta = tmp_path / "turtle_trading"
    pasta.mkdir()
    base = json.loads(open(f"{SU.PASTA}/turtle_trading/setup.json", encoding="utf-8").read())
    monkeypatch.setattr(SU, "PASTA", str(tmp_path))

    def carregar(assets):
        (pasta / "setup.json").write_text(json.dumps({**base, "assets": assets}), encoding="utf-8")
        SU.recarregar()
        return SU.info("turtle_trading")
    try:
        assert carregar({"carta": "carta.webp"})["assets"]["carta"] is None            # o arquivo ainda não existe
        (pasta / "carta.webp").write_bytes(b"x")
        (pasta / "ativacao.webp").write_bytes(b"x")
        (pasta / "fx.webp").write_bytes(b"x")
        s = carregar({"carta": "carta.webp", "ativacao": "ativacao.webp", "efeitos": ["fx.webp", "nao_existe.webp"]})
        assert s["assets"]["carta"] == "assets/setups/turtle_trading/carta.webp" and not s["provisorio"]
        assert s["assets"]["efeitos"] == ["assets/setups/turtle_trading/fx.webp"]       # só os que existem
    finally:
        monkeypatch.undo()
        SU.recarregar()


def test_setup_json_invalido_falha_alto(tmp_path, monkeypatch):
    pasta = tmp_path / "turtle_trading"
    pasta.mkdir()
    base = json.loads(open(f"{SU.PASTA}/turtle_trading/setup.json", encoding="utf-8").read())
    monkeypatch.setattr(SU, "PASTA", str(tmp_path))
    try:
        for ruim, msg in (({"id": "outro"}, "id precisa ser igual"), ({"raridade": "mitica"}, "raridade inválida"), ({"nome": " "}, "falta o nome")):
            (pasta / "setup.json").write_text(json.dumps({**base, **ruim}), encoding="utf-8")
            SU.recarregar()
            with pytest.raises(SU.ErroSetup, match=msg):
                SU.catalogo()
    finally:
        monkeypatch.undo()
        SU.recarregar()


# ====================================================================================== detectores
def velas(closes, amp=0.004, vol=1000.0):
    out, ant = [], closes[0]
    for i, c in enumerate(closes):
        out.append({"t": str(i), "o": ant, "c": c, "h": max(ant, c) * (1 + amp / 2), "l": min(ant, c) * (1 - amp / 2), "v": vol})
        ant = c
    return out


def sinais(setup_id, v, desde=0):
    """Todos os sinais que o detector daria olhando um candle de cada vez, como o jogo faz."""
    return [(i, SU.detectar(setup_id, v[:i + 1])) for i in range(desde, len(v)) if SU.detectar(setup_id, v[:i + 1])]


def _turtle_serie(partes, amp=0.002):
    """Série de fechamentos montada por trechos: ('plano', n, preço) ou ('rampa', n, preço_final)."""
    c = []
    for tp, n, pr in partes:
        ini = c[-1] if c else pr
        c += [pr] * n if tp == "plano" else [ini + (pr - ini) * (k + 1) / n for k in range(n)]
    return velas(c, amp=amp)


def test_turtle_rompimento_de_20_dias_nos_dois_sentidos_so_o_primeiro_candle():
    alta = _turtle_serie([("plano", 70, 100.0), ("rampa", 1, 102.0), ("rampa", 2, 104.0)])
    s = sinais("turtle_trading", alta, 60)
    assert [(i, x["direcao"]) for i, x in s] == [(70, "alta")]                  # só o primeiro: os seguintes não são sinal novo
    x = s[0][1]
    assert x["stop"] < alta[70]["c"] and "alvo" not in x and "gatilho" not in x   # stop de 2N; sem alvo fixo (a saída é na mínima de 10 dias)
    baixa = _turtle_serie([("plano", 70, 100.0), ("rampa", 1, 98.0), ("rampa", 2, 96.0)])
    sb = sinais("turtle_trading", baixa, 60)
    assert [(i, x["direcao"]) for i, x in sb] == [(70, "baixa")] and sb[0][1]["stop"] > baixa[70]["c"]       # os Turtles também vendiam
    assert sinais("turtle_trading", _turtle_serie([("plano", 71, 100.0)]), 60) == []     # sem superar o canal: nada


def test_turtle_sistema_1_pula_o_rompimento_se_o_anterior_teria_dado_lucro_mas_o_de_55_dias_nao_pula():
    ganhou = [("plano", 60, 100.0), ("rampa", 5, 110.0), ("rampa", 9, 101.0), ("plano", 25, 101.0), ("rampa", 8, 108.0)]
    v = _turtle_serie(ganhou)
    assert sinais("turtle_trading", v, 90) == []                                # novo rompimento de 20 dias, mas o anterior deu lucro: o Sistema 1 pula
    perdeu = [("plano", 60, 100.0), ("rampa", 1, 102.0), ("rampa", 3, 96.0), ("plano", 30, 99.0), ("rampa", 1, 102.0)]
    v = _turtle_serie(perdeu)
    assert [x["direcao"] for _, x in sinais("turtle_trading", v, 90)] == ["alta"]       # o anterior perdeu (stop de 2N): pega este
    de55 = _turtle_serie([("plano", 60, 100.0), ("rampa", 5, 110.0), ("rampa", 9, 101.0), ("plano", 25, 101.0), ("rampa", 8, 112.0)])
    assert [x["direcao"] for _, x in sinais("turtle_trading", de55, 90)] == ["alta"]    # passou da máxima de 55 dias: o Sistema 2 entra sempre


def test_turtle_precisa_de_historico_suficiente():
    assert SU.detectar("turtle_trading", velas([100.0] * 30 + [110.0])) is None


def _serie_classico(vol_final=2000.0, depois=()):
    closes = [100.0] * 40 + [101.0, 102.0, 103.0, 104.0] + [103.0, 102.5, 102.0] + [105.0] + list(depois)
    v = velas(closes)
    v[44]["h"] = v[44]["c"] * 1.001                                       # o candle seguinte ao topo abre abaixo dele (sem empate de máximas)
    v[47]["v"] = vol_final                                                # o candle do rompimento
    return v


def test_classico_rompimento_do_pivo_de_alta_com_volume():
    v = _serie_classico()
    s = sinais("setup_classico", v, 30)
    assert [(i, x["direcao"]) for i, x in s] == [(47, "alta")]            # só no candle que rompe o pivô
    x = s[0][1]
    assert x["stop"] < v[47]["c"] and x["stop"] == round(min(c["l"] for c in v[43:48]), 4)         # stop no fundo do pivô
    assert x["alvo"] == pytest.approx(v[47]["c"] + 2 * (v[47]["c"] - x["stop"]), abs=1e-3)           # alvo 2:1, como na carta
    assert sinais("setup_classico", _serie_classico(vol_final=1000.0), 30) == []                     # sem aumento de volume: nada
    assert sinais("setup_classico", _serie_classico(depois=[106.0, 107.0]), 46) == [(47, s[0][1])]   # os candles seguintes não são sinal novo
    assert sinais("setup_classico", velas([100.0 + (i % 2) * 0.01 for i in range(80)])) == []        # mercado parado: nada


def _tendencia_com_recuo(recuo=True, tendencia=1):
    base = [100 * (1 + 0.003 * tendencia) ** i for i in range(120)]
    if recuo:
        for _ in range(4):
            base.append(base[-1] * (1 - 0.008 * tendencia))
        base.append(base[-1] * (1 + 0.015 * tendencia))
    return base


def test_larry_williams_arma_na_virada_da_mme9_e_so_depois_o_preco_dispara():
    v = velas(_tendencia_com_recuo())
    arm = [(i, x) for i, x in sinais("larry_williams", v, 100) if x["direcao"] == "alta"]
    assert len(arm) == 1                                                   # uma virada para cima, um gatilho: depois de acionado não se entra de novo
    i, x = arm[0]
    a = v[i]
    assert x["direcao"] == "alta" and "gatilho" in x                       # armado, não dispara sozinho
    assert x["gatilho"] == a["h"] and x["stop"] == a["l"]                  # gatilho na máxima e stop na mínima do candle de virada
    assert "alvo" not in x and x["validade"] == 1                          # sem alvo fixo: a saída do 9.1 é a média virar contra


def test_larry_williams_opera_os_dois_sentidos_e_reposiciona_o_gatilho_enquanto_a_media_segue():
    queda = velas(_tendencia_com_recuo(tendencia=-1))
    venda = [(k, x) for k, x in sinais("larry_williams", queda, 100) if x["direcao"] == "baixa"]
    assert len(venda) == 1                                                 # a média vira para baixo: venda na perda da mínima
    assert venda[0][1]["gatilho"] == queda[venda[0][0]]["l"] and venda[0][1]["stop"] == queda[venda[0][0]]["h"]
    base = _tendencia_com_recuo()
    base += [base[-1] * 1.01, base[-1] * 1.02, base[-1] * 1.03]            # a média segue para cima depois da virada
    v = velas(base)
    i = [k for k, x in sinais("larry_williams", v, 100) if x["direcao"] == "alta"][0]
    v2 = velas(base)
    v2[i + 1]["h"] = v2[i]["h"] * 0.9999                                    # o candle seguinte NÃO supera a máxima: o gatilho não é acionado
    rearma = [(k, x) for k, x in sinais("larry_williams", v2, 100) if k > i and x["direcao"] == "alta"]
    assert rearma and rearma[0][0] == i + 1 and rearma[0][1]["gatilho"] == v2[i + 1]["h"]       # e passa para a máxima do novo candle


def _serie_minervini(final_vol=1600.0, final_close=1.01, profundidades=(0.15, 0.061, 0.03), vol_base=1000.0, vol_seca=600.0):
    """Tendência de alta de 220 candles e uma base com 3 contrações (cada uma mais rasa) com o volume secando; o último candle rompe o pivô."""
    c = [100 * 1.0025 ** i for i in range(220)]
    topo = c[-1]
    # pontos de passagem: topo -> fundo1 -> topo1 -> fundo2 -> topo2 -> fundo3 -> topo3
    d1, d2, d3 = profundidades
    wp = [(topo * (1 - d1), 8), (topo * 0.985, 8), (topo * 0.985 * (1 - d2), 6), (topo * 0.99, 6), (topo * 0.99 * (1 - d3), 5), (topo * 0.985, 5)]
    atual = topo
    for alvo, n in wp:
        c += [atual + (alvo - atual) * (k + 1) / n for k in range(n)]
        atual = alvo
    c.append(topo * final_close)
    v = velas(c, amp=0.004)
    for x in v:
        x["v"] = vol_base
    ini_seca = 220 + 8 + 8 + 6 + 6                                           # da última contração até o candle antes do rompimento
    for x in v[ini_seca - 1:-1]:
        x["v"] = vol_seca
    v[-1]["v"] = final_vol
    return v


def test_minervini_trend_template_vcp_e_rompimento_do_pivo_com_volume():
    v = _serie_minervini()
    s = SU.detectar("mark_minervini", v)
    assert s and s["direcao"] == "alta"
    fundo = min(x["l"] for x in v[-12:-1])
    assert s["stop"] == pytest.approx(max(fundo, v[-1]["c"] * 0.92), abs=0.05) and s["stop"] < v[-1]["c"]       # stop no fundo da última contração (máx. 8%)
    assert s["alvo"] == pytest.approx(v[-1]["c"] + 3 * (v[-1]["c"] - s["stop"]), abs=1e-3)                        # alvo 3:1
    assert SU.detectar("mark_minervini", _serie_minervini(final_close=0.985)) is None                              # não rompeu o pivô
    assert SU.detectar("mark_minervini", _serie_minervini(final_vol=1100.0)) is None                               # volume sem os 40% a mais
    assert SU.detectar("mark_minervini", _serie_minervini(vol_seca=1500.0)) is None                                # o volume não secou na contração
    assert SU.detectar("mark_minervini", _serie_minervini(profundidades=(0.06, 0.12, 0.03))) is None              # as contrações não vão diminuindo
    assert SU.detectar("mark_minervini", _serie_minervini(profundidades=(0.20, 0.15, 0.14))) is None              # a última contração não é curta
    queda = velas([100 * 0.998 ** i for i in range(260)])
    assert SU.detectar("mark_minervini", queda) is None                                                             # sem tendência de alta
    assert SU.detectar("mark_minervini", velas([100.0] * 100)) is None                                              # histórico curto demais


def test_detector_so_olha_para_tras():
    """Acrescentar candles ao FIM nunca muda o que o detector disse sobre os candles anteriores: não há por onde o futuro entrar."""
    v = velas(_tendencia_com_recuo())
    for sid in SU.DETECTORES:
        for i in range(100, len(v) - 1):
            assert SU.detectar(sid, v[:i + 1]) == SU.detectar(sid, copy.deepcopy(v[:i + 1]))
    assert SU.detectar("larry_williams", []) is None and SU.detectar("inexistente", v) is None


# ====================================================================================== coleção e baús
def test_conquista_e_permanente_e_so_se_equipa_o_que_se_tem():
    d = SU.colecao_vazia()
    assert SU.conquistar(d, "turtle_trading", "bau_raro", AG) is True
    assert SU.conquistar(d, "turtle_trading", "bau_raro", AG) is False             # não duplica
    with pytest.raises(SU.ErroSetup, match="carta"):
        SU.equipar(d, "larry_williams", AG)                                         # sem a carta, sem o setup
    with pytest.raises(SU.ErroSetup, match="desconhecido"):
        SU.equipar(d, "inventado", AG)
    assert SU.equipar(d, "turtle_trading", AG) == {"equipados": ["turtle_trading"]}
    SU.conquistar(d, "martelo", "bau_comum", AG)
    assert SU.equipar(d, "martelo", AG) == {"equipados": ["turtle_trading", "martelo"]}                   # 2 ao mesmo tempo: 1 estratégia + 1 padrão de candle
    assert SU.equipar(d, "martelo", AG)["equipados"] == ["turtle_trading", "martelo"]                     # repetir não duplica
    SU.conquistar(d, "larry_williams", "bau_comum", AG)
    assert SU.equipar(d, "larry_williams", AG)["equipados"] == ["turtle_trading", "martelo", "larry_williams"]   # qualquer tipo: 2 estratégias juntas
    SU.conquistar(d, "engolfo_alta", "bau_comum", AG)
    assert SU.equipar(d, "engolfo_alta", AG)["equipados"] == ["martelo", "larry_williams", "engolfo_alta"]   # cheio: sai a mais antiga
    assert SU.desequipar(d, "larry_williams", AG) == {"equipados": ["martelo", "engolfo_alta"]}


def test_colecao_do_formato_antigo_vira_lista_e_mais_de_dois_equipados_adulterados_sao_cortados():
    d = SU.colecao_vazia()
    for i in ("turtle_trading", "larry_williams", "mark_minervini"):
        SU.conquistar(d, i, "t", AG)
    antigo = {k: v for k, v in d.items() if k != "equipados"} | {"equipado": "larry_williams"}
    assert SU.normalizar(antigo)["equipados"] == ["larry_williams"]
    SU.conquistar(d, "martelo", "t", AG)
    d["equipados"] = ["turtle_trading", "larry_williams", "mark_minervini", "martelo", "turtle_trading", "inventado"]
    assert SU.normalizar(d)["equipados"] == ["turtle_trading", "larry_williams", "mark_minervini"]   # no máximo 3, de qualquer tipo


def test_normalizar_nunca_perde_conquista_mas_descarta_equipado_invalido():
    d = SU.colecao_vazia()
    SU.conquistar(d, "turtle_trading", "t", AG)
    d["equipados"] = ["larry_williams"]                                             # adulterado: equipado sem ter a carta
    n = SU.normalizar(d)
    assert "turtle_trading" in n["itens"] and n["equipados"] == []
    assert SU.normalizar(None) == SU.colecao_vazia() and SU.normalizar({"v": 9}) == SU.colecao_vazia()


def test_tres_decks_salvos_trocar_guarda_o_atual_e_equipa_o_escolhido():
    d = SU.colecao_vazia()
    for i in ("turtle_trading", "engolfo_alta"):
        SU.conquistar(d, i, "t", AG)
    SU.equipar(d, "martelo", AG)
    SU.equipar(d, "turtle_trading", AG)
    assert d["decks"][0] == ["martelo", "turtle_trading"]
    assert SU.trocar_deck(d, 1, AG) == {"equipados": [], "deck_ativo": 1}                       # deck 2 começa vazio
    SU.equipar(d, "engolfo_alta", AG)
    assert d["decks"] == [["martelo", "turtle_trading"], ["engolfo_alta"], []]
    assert SU.trocar_deck(d, 0, AG)["equipados"] == ["martelo", "turtle_trading"]               # volta ao deck 1 como estava
    n = SU.normalizar(d)
    assert n["deck_ativo"] == 0 and n["decks"][1] == ["engolfo_alta"] and n["equipados"] == ["martelo", "turtle_trading"]
    for ruim in (3, -1, True, "1"):
        with pytest.raises(SU.ErroSetup):
            SU.trocar_deck(d, ruim, AG)
    d["decks"][2] = ["larry_williams", "inventado"]                                              # adulterado: carta que não tem
    assert SU.normalizar(d)["decks"][2] == []


def test_api_trocar_deck(cli):
    c = cli
    r = c.post("/setups/equipar", json={"id": "martelo"}).json()
    assert r["deck_ativo"] == 0 and "martelo" in r["decks"][0]
    r = c.post("/setups/deck", json={"n": 2}).json()
    assert r["deck_ativo"] == 2 and r["equipados"] == [] and "martelo" in r["decks"][0]
    assert c.post("/setups/deck", json={"n": 5}).status_code == 400


def test_api_evoluir_trocar_no_lugar_e_montar(cli):
    from test_api import EU
    import setups_dados as SD
    import tickercoins as TC
    cid, preco = "id-" + EU, SU.tc_nivel("martelo", 1)
    assert cli.post("/setups/evoluir", json={"id": "martelo", "tc": preco}).status_code == 400    # sem cartas repetidas
    doc = SD.ler_para_gravar(EU)
    doc["frag"]["martelo"] = 11
    SD.gravar(EU, doc)
    base = TC.saldo(cid)
    if base:
        TC.debitar(cid, base, "teste", "zera", "zera:evoluir")
    e = cli.post("/setups/evoluir", json={"id": "martelo", "tc": preco})                          # tem as cartas, faltam as Ticker Coins
    assert e.status_code == 400 and SD.ler_para_gravar(EU)["frag"]["martelo"] == 11
    TC.creditar(cid, preco + 3, "teste", "Moedas de teste", "teste:evoluir")
    for tc in (None, preco - 1):                                                                  # app antigo ou preço diferente do que a pessoa viu: não cobra
        assert cli.post("/setups/evoluir", json={"id": "martelo", "tc": tc}).status_code == 400
    assert TC.saldo(cid) == preco + 3
    m = next(i for i in cli.get("/setups").json()["itens"] if i["id"] == "martelo")
    assert m["tc"] == preco and cli.get("/setups").json()["saldo_tc"] == preco + 3
    r = cli.post("/setups/evoluir", json={"id": "martelo", "tc": preco}).json()
    m = next(i for i in r["itens"] if i["id"] == "martelo")
    assert r["evoluiu"] == {"id": "martelo", "nivel": 2} and m["nivel"] == 2 and m["frag"] == 1 and r["saldo_tc"] == 3
    assert cli.post("/setups/evoluir", json={"id": "martelo", "tc": SU.tc_nivel("martelo", 2)}).status_code == 400 and TC.saldo(cid) == 3
    r = cli.post("/setups/montar").json()
    assert set(r["equipados"]) == set(SU.INICIAIS) and r["equipados"][0] == "martelo"            # a de maior nível em cima
    _conquistar(EU, "ind_ifr")
    r = cli.post("/setups/equipar", json={"id": "ind_ifr", "lugar": 1}).json()
    assert r["equipados"][1] == "ind_ifr" and r["equipados"][0] == "martelo" and len(r["equipados"]) == 3
    assert cli.post("/setups/equipar", json={"id": "martelo", "lugar": 9}).status_code == 400
    assert all(b["direcao"] in ("compra", "venda", "ambos") for b in r["bloqueados"])


def test_bau_e_deterministico_e_so_traz_setup_que_ela_ainda_nao_tem():
    d = SU.colecao_vazia()
    baus = CAT.BAUS
    todos = {s["id"] for s in SU.catalogo()}
    assert SU.sortear_do_bau("s1", "lendario", d, baus, {"lendario": 1.0}) == SU.sortear_do_bau("s1", "lendario", d, baus, {"lendario": 1.0})
    ganhos = set()
    for i in range(len(todos)):
        sid = SU.sortear_do_bau(f"x{i}", "lendario", d, baus, {"lendario": 1.0})
        assert sid in todos and sid not in d["itens"]
        SU.conquistar(d, sid, "t", AG)
        ganhos.add(sid)
    assert ganhos == todos                                                          # sem repetir, até acabar
    assert SU.sortear_do_bau("y", "lendario", d, baus, {"lendario": 1.0}) is None   # tem todos: nada mais sai


def test_bau_sem_chance_nao_traz_setup_e_a_raridade_segue_os_pesos_do_proprio_bau(monkeypatch):
    d = SU.colecao_vazia()
    assert all(SU.sortear_do_bau(f"z{i}", "comum", d, CAT.BAUS, {"comum": 0.0}) is None for i in range(200))
    assert SU.sortear_do_bau("w", "tier_que_nao_existe", d, CAT.BAUS) is None        # tier sem chance configurada: nada

    monkeypatch.setattr(SU, "catalogo", lambda: [{"id": "a", "raridade": "comum"}, {"id": "b", "raridade": "epica"}])      # os setups de verdade são todos épicos

    def parte_de_epica(tier):          # a fatia de épicos acompanha os pesos do baú
        n = sum(SU.sortear_do_bau(f"{tier}{i}", tier, d, CAT.BAUS, {tier: 1.0}) == "b" for i in range(3000))
        return n / 3000
    comum, lendario = parte_de_epica("comum"), parte_de_epica("lendario")
    assert comum < 0.10 and 0.45 < lendario < 0.62 and lendario > 5 * comum          # baú melhor favorece setup mais raro


# ====================================================================================== ativação ao vivo (sobre o estado da partida)
@pytest.fixture
def jogo(monkeypatch):
    monkeypatch.setattr(TB, "SEG_POR_CANDLE", 4.0)                                         # estes testes cobrem os setups no ritmo de 4 s por candle
    cen = TD.demo_corrida("rapida", 11)
    sp = TB.CORRIDAS["rapida"]
    jogs = [A, B]
    p = TB.nova_partida(cen, sp["tf"], jogs, 1000.0, pid="sala1", multi=True, apostas={j: {"stake": 10_000.0, "pat": 500_000.0} for j in jogs}, corrida="rapida")
    for j in jogs:
        TB.salvar_estrategia(p, j, {"direcao": "alta", "tipo": "continuacao", "confianca": 3}, None, 0, T0)
    assert p["fase"] == "replay" and p["t_fase"] == T0
    p["setups"] = SV.iniciar(jogs, {A: ["turtle_trading"], B: []})
    return p, cen


def tick(p, cen, t):
    """O que o servidor faz a cada consulta: aplica o relógio e depois os setups."""
    TB.avancar(p, t, TD.por_id([cen]))
    return SV.processar(p, cen, t)


def sempre(monkeypatch, direcao="alta"):
    monkeypatch.setattr(SU, "detectar", lambda sid, v: {"direcao": direcao, "motivo": "teste"})


def ini_de(p, cen):
    return TB.inicio_rodada(cen, p["rodada"], int(TB.cfg_de(p)["n_replay"]))


def test_o_historico_da_analise_nunca_gera_sinal(jogo, monkeypatch):
    p, cen = jogo
    sempre(monkeypatch)                                                   # um detector que SEMPRE acharia sinal em qualquer candle
    assert tick(p, cen, T0 - 0.5) is False and p["setups"]["evento"] is None              # antes do replay: nada
    assert tick(p, cen, T0 + 0.5) is False and p["setups"]["evento"] is None              # nenhum candle do replay fechou ainda
    assert tick(p, cen, T0 + SV.TB.SEG_POR_CANDLE + 0.2)                                    # fechou o 1º candle do replay: agora sim
    sinal = p["setups"]["sinais"][0]
    assert sinal["candle"] == ini_de(p, cen)                                                # o 1º candle do replay, nunca um da análise
    assert all(x["candle"] >= ini_de(p, cen) for x in p["setups"]["sinais"])


def test_candle_que_ja_envelheceu_nao_vira_sinal(jogo, monkeypatch):
    p, cen = jogo
    sempre(monkeypatch)
    tick(p, cen, T0 + 5 * 4.0 + 3.9)                                                       # o 5º candle fechou há 3,9 s (limite 3 s): descartado
    assert p["setups"]["sinais"] == [] and p["setups"]["varrido"][A] == 5                  # e não volta a ser avaliado depois
    assert tick(p, cen, T0 + 6 * 4.0 + 0.2)                                                # o 6º, recém-fechado, vale


def test_so_quem_tem_setup_equipado_ativa_e_o_estado_antigo_nao_quebra(jogo, monkeypatch):
    p, cen = jogo
    sempre(monkeypatch)
    p["setups"]["equip"][A] = []
    assert tick(p, cen, T0 + 4.2) is False and p["setups"]["sinais"] == []                 # ninguém equipou nada
    del p["setups"]
    assert tick(p, cen, T0 + 8.2) is False and SV.visao(p, A, T0 + 8.2) is None            # partida sem setups: tudo segue igual


def test_ativacao_pausa_a_partida_para_os_dois_e_o_relogio_do_replay_congela(jogo, monkeypatch):
    p, cen = jogo
    sempre(monkeypatch)
    t = T0 + 4.2
    assert tick(p, cen, t) and TB.pausada(p)
    ev = p["setups"]["evento"]
    assert ev["prazo"] == pytest.approx(t + SV.ANIM_S + SV.JANELA_S)                       # 4 s de animação + a janela de decisão (19 s)
    n0 = TB.n_revelados(p, t)
    assert TB.n_revelados(p, t + 6.0) == n0                                                # o replay não anda enquanto o evento está aberto
    for jog in (A, B):                                                                       # nenhum dos dois opera durante a pausa
        with pytest.raises(TB.ErroTrader, match="pausa"):
            TB.registrar_acao(p, cen, jog, {"aid": "x" + jog, "tipo": "mercado", "direcao": "alta", "q": 1}, t + 1)


def test_os_dois_veem_o_evento_mas_so_o_dono_decide_e_o_adversario_nao_ve_o_stop(jogo, monkeypatch):
    p, cen = jogo
    ini = ini_de(p, cen)
    monkeypatch.setattr(SU, "detectar", lambda sid, v: {"direcao": "alta", "gatilho": 0.01, "stop": 1.5, "alvo": 99.0, "validade": 1, "motivo": "armado"}
                        if len(v) == ini + 3 else None)
    tick(p, cen, T0 + 3 * 4.0 + 0.2)                                                       # candle 3 fecha: o setup ARMA, mas ainda não ativa
    assert p["setups"]["evento"] is None and p["setups"]["armado"][A]
    assert tick(p, cen, T0 + 3 * 4.0 + 1.5)                                                # o preço supera o gatilho no candle seguinte: ativa
    t = T0 + 3 * 4.0 + 1.5
    dono, outro = SV.visao(p, A, t + 1)["evento"], SV.visao(p, B, t + 1)["evento"]
    assert dono and outro and dono["sinal"] == outro["sinal"] and dono["setup"]["nome"] == outro["setup"]["nome"] == "Turtle Trading"
    assert dono["pode_decidir"] and dono["voce_e_dono"] and dono["dono"] == "Você"
    assert dono["nivel"] == outro["nivel"] >= 1                                            # "Nome Nv.N" aparece igual para os dois
    dk = SV.visao(p, A, t + 1)["deck"]
    assert dk and all({"id", "nome", "tipo", "nivel", "armado", "ativou"} <= set(c) for c in dk)
    assert sum(c["ativou"] for c in dk) == 1                                               # a carta que ativou conta 1
    assert [c["id"] for c in SV.visao(p, B, t + 1)["deck"]] == p["setups"]["equip"][B]     # cada um vê só as suas cartas
    assert not outro["pode_decidir"] and not outro["voce_e_dono"] and outro["dono"] == "Jogador 1"
    assert dono["stop"] == 1.5 and dono["alvo"] == 99.0                                    # o dono vê as proteções
    assert outro["stop"] is None and outro["alvo"] is None and outro["motivo"] == ""       # o adversário não
    assert dono["restante_ms"] == outro["restante_ms"] == int((SV.ANIM_S + SV.JANELA_S - 1) * 1000)         # mesmo prazo nas duas telas (vem do servidor)
    assert dono["anim_ms"] == 4000 and dono["janela_ms"] == int(SV.JANELA_S * 1000)
    assert "equip" not in json.dumps(SV.visao(p, B, t))                                    # quem equipou o quê nunca vai para o adversário
    with pytest.raises(TB.ErroTrader, match="só quem ativou"):
        SV.decidir(p, cen, B, True, None, t + 1)


def test_aceitar_manda_ordem_a_mercado_pelo_sistema_atual_retoma_e_nao_duplica(jogo, monkeypatch):
    p, cen = jogo
    sempre(monkeypatch)
    t = T0 + 4.2
    tick(p, cen, t)
    sinal = p["setups"]["sinais"][0]
    r = SV.decidir(p, cen, A, True, None, t + 2)
    assert r["resultado"] == "aceito" and not TB.pausada(p) and p["setups"]["evento"] is None
    a = p["acoes"][-1]
    assert a["aid"] == f"setup:{sinal['id']}" and a["tipo"] == "mercado" and a["direcao"] == "alta" and a["jogador"] == A and a["sinal"] == sinal["id"]
    assert sinal["estado"] == "aceito" and sinal["aid"] == a["aid"]                         # a operação fica ligada ao sinal
    assert a["q"] == TB.lote_de(p, A, cen["candles"][ini_de(p, cen) - 1]["c"])             # sem quantidade informada: 1 lote
    with pytest.raises(TB.ErroTrader, match="não há setup"):
        SV.decidir(p, cen, A, True, None, t + 3)                                           # clicar de novo não faz nada
    assert len([x for x in p["acoes"] if x["aid"] == a["aid"]]) == 1
    n = TB.n_revelados(p, t + 2)
    assert TB.n_revelados(p, t + 6) > n                                                    # a partida voltou a andar


def test_aceitar_usa_a_quantidade_da_boleta_e_o_motor_valida_os_limites(jogo, monkeypatch):
    p, cen = jogo
    sempre(monkeypatch)
    t = T0 + 4.2
    tick(p, cen, t)
    assert SV.decidir(p, cen, A, True, 10_000_000, t + 1)["resultado"] == "aceito"        # quantidade absurda: entra com o máximo que cabe no capital
    assert 0 < p["acoes"][-1]["q"] < 10_000_000


def test_stop_e_alvo_do_setup_vao_na_ordem_e_se_o_motor_recusar_entra_sem_eles(jogo, monkeypatch):
    p, cen = jogo
    ini = ini_de(p, cen)
    preco = cen["candles"][ini - 1]["c"]
    for stop, alvo, protegido in ((preco * 0.98, preco * 1.04, True), (preco * 1.5, preco * 1.04, False)):       # o 2º tem o stop do lado errado
        p2, cen2 = copy.deepcopy(p), cen
        monkeypatch.setattr(SU, "detectar", lambda sid, v, s=stop, a=alvo: {"direcao": "alta", "gatilho": 0.01, "stop": s, "alvo": a, "validade": 1, "motivo": "x"}
                            if len(v) == ini + 1 else None)
        tick(p2, cen2, T0 + 4.2)
        tick(p2, cen2, T0 + 5.5)
        assert p2["setups"]["evento"], "o setup armado deveria ter ativado"
        assert SV.decidir(p2, cen2, A, True, None, T0 + 6.5)["resultado"] == "aceito"
        a = p2["acoes"][-1]
        assert p2["setups"]["sinais"][0]["protegido"] is protegido
        assert (a.get("stop") is not None) is protegido and (a.get("alvo") is not None) is protegido       # a entrada nunca se perde por causa da proteção


def test_recusar_nao_executa_nada_e_retoma_a_partida(jogo, monkeypatch):
    p, cen = jogo
    sempre(monkeypatch)
    t = T0 + 4.2
    tick(p, cen, t)
    assert SV.decidir(p, cen, A, False, None, t + 1)["resultado"] == "recusado"
    assert p["setups"]["sinais"][0]["estado"] == "recusado" and not TB.pausada(p) and not p.get("acoes")


def test_sem_resposta_em_5_segundos_vira_recusa_automatica_e_a_partida_retoma(jogo, monkeypatch):
    p, cen = jogo
    sempre(monkeypatch)
    t = T0 + 4.2
    tick(p, cen, t)
    assert tick(p, cen, t + SV.ANIM_S + SV.JANELA_S - 0.1) is False and TB.pausada(p)      # ainda dentro do prazo
    assert tick(p, cen, t + SV.ANIM_S + SV.JANELA_S + 0.1)                                  # estourou: o servidor resolve na consulta de qualquer um
    assert p["setups"]["sinais"][0]["estado"] == "expirado" and not TB.pausada(p) and not p.get("acoes")


def test_decidir_depois_do_prazo_nao_executa_nada(jogo, monkeypatch):
    p, cen = jogo
    sempre(monkeypatch)
    t = T0 + 4.2
    tick(p, cen, t)
    assert SV.decidir(p, cen, A, True, None, t + SV.ANIM_S + SV.JANELA_S + 1)["resultado"] == "expirado"             # o relógio é do servidor: cliente atrasado perde
    assert not p.get("acoes") and p["setups"]["sinais"][0]["estado"] == "expirado" and not TB.pausada(p)


def test_tempo_parado_nao_conta_e_o_replay_continua_de_onde_parou(jogo, monkeypatch):
    p, cen = jogo
    sempre(monkeypatch)
    t = T0 + 4.2
    tick(p, cen, t)
    antes = TB.n_revelados(p, t)
    SV.decidir(p, cen, A, False, None, t + 3.0)                                              # recusou depois de 3 s de pausa
    assert TB.n_revelados(p, t + 3.0) == antes                                               # exatamente onde parou
    assert TB.n_revelados(p, t + 3.0 + 4.0) > antes


def test_recarga_e_teto_de_ativacoes_por_jogador(jogo, monkeypatch):
    p, cen = jogo
    sempre(monkeypatch)
    t, disparos = T0 + 4.2, []
    for _ in range(400):
        antes = len(p["setups"]["sinais"])
        tick(p, cen, t)
        if len(p["setups"]["sinais"]) > antes:
            disparos.append(p["setups"]["sinais"][-1]["candle"])
            SV.decidir(p, cen, A, False, None, t + 0.5)
        t += 0.5
    assert 1 <= len(disparos) <= SV.TETO
    assert all(b - a >= SV.RECARGA for a, b in zip(disparos, disparos[1:]))                  # espaço mínimo entre duas ativações


def test_marcas_levam_stop_alvo_e_protecao_so_para_o_dono(jogo, monkeypatch):
    p, cen = jogo
    monkeypatch.setattr(SU, "detectar", lambda sid, v: {"direcao": "alta", "stop": round(v[-1]["c"] * 0.99, 2), "alvo": round(v[-1]["c"] * 1.02, 2), "motivo": "t"})
    tick(p, cen, T0 + SV.TB.SEG_POR_CANDLE + 0.2)
    ev = p["setups"]["evento"]
    assert ev
    dono = SV.visao(p, A, T0 + 5)["marcas"][0]
    assert dono["meu"] and dono["stop"] is not None and dono["alvo"] is not None and dono["protegido"] is None        # ainda sem decisão
    outro = SV.visao(p, B, T0 + 5)["marcas"][0]
    assert not outro["meu"] and "stop" not in outro and "alvo" not in outro and "protegido" not in outro               # o adversário nunca vê os níveis
    SV.decidir(p, cen, A, True, 2, T0 + 5)
    assert SV.visao(p, A, T0 + 6)["marcas"][0]["protegido"] is True                                                    # entrou com stop e alvo


def test_dois_setups_equipados_sao_avaliados_cada_um_e_so_um_evento_por_vez(jogo, monkeypatch):
    p, cen = jogo
    ini = ini_de(p, cen)
    p["setups"]["equip"][A] = ["turtle_trading", "larry_williams"]
    vistos = []
    monkeypatch.setattr(SU, "detectar", lambda sid, v: vistos.append(sid) or (
        {"direcao": "alta", "stop": 1.0, "alvo": 99.0, "motivo": sid} if sid == "larry_williams" and len(v) == ini + 3 else None))
    tick(p, cen, T0 + 3 * 4.0 + 0.2)
    assert {"turtle_trading", "larry_williams"} <= set(vistos), "os dois equipados são avaliados"
    ev = p["setups"]["evento"]
    assert ev and next(x for x in p["setups"]["sinais"] if x["id"] == ev["sinal"])["setup"] == "larry_williams"


def test_setup_armado_que_o_preco_nao_alcanca_expira_sem_evento(jogo, monkeypatch):
    p, cen = jogo
    ini = ini_de(p, cen)
    monkeypatch.setattr(SU, "detectar", lambda sid, v: {"direcao": "alta", "gatilho": 1e9, "stop": 1.0, "alvo": 2e9, "validade": 1, "motivo": "x"}
                        if len(v) == ini + 2 else None)
    for k in range(1, 8):
        tick(p, cen, T0 + k * 2.0)
    assert p["setups"]["sinais"] == [] and not any(p["setups"]["armado"].values()) and p["setups"]["evento"] is None


def test_sinal_armado_nao_vale_se_o_rompimento_ja_e_velho(jogo, monkeypatch):
    p, cen = jogo
    ini = ini_de(p, cen)
    monkeypatch.setattr(SU, "detectar", lambda sid, v: {"direcao": "alta", "gatilho": 0.01, "stop": 0.005, "alvo": 9.0, "validade": 1, "motivo": "x"}
                        if len(v) == ini + 1 else None)
    tick(p, cen, T0 + 4.2)                                                                    # arma no 1º candle
    assert p["setups"]["armado"][A]
    tick(p, cen, T0 + 4.0 + 4.0 + 3.9)                                                        # só consultaram 3,9 s depois de o preço romper: velho
    assert p["setups"]["sinais"] == []


def test_a_pontuacao_e_o_resultado_nao_mudam_com_os_setups(jogo, monkeypatch):
    """Recusar não deixa rastro no motor: a partida termina igual a uma sem setups."""
    p, cen = jogo
    q = copy.deepcopy(p)
    del q["setups"]
    sempre(monkeypatch)
    t = T0 + 4.2
    tick(p, cen, t)
    SV.decidir(p, cen, A, False, None, t)
    fim = T0 + TB.cfg_de(p)["t_replay_s"] + 1
    for x in (p, q):
        TB.avancar(x, fim, TD.por_id([cen]))
    assert p["fase"] == q["fase"] == "resultado" and p["resultados"].keys() == q["resultados"].keys()
    for k in p["resultados"]:
        assert p["resultados"][k]["pontos"] == q["resultados"][k]["pontos"]


# ====================================================================================== X1 de verdade (sala, banco, CAS) e API
def _conquistar(email, *ids, equipar=None):
    import setups_dados as SD
    d = SD.ler(email)
    for i in ids:
        SU.conquistar(d, i, "teste", AG)
    for e in ([equipar] if isinstance(equipar, str) else equipar or []):
        SU.equipar(d, e, AG)
    SD.gravar(email, d)


def test_x1_com_banco_congela_o_setup_e_mostra_o_mesmo_evento_para_os_dois(monkeypatch):
    import trader_online_dados as OL
    from test_trader_mesa import EMAILS, TS, _contas, banco_isolado, livro
    monkeypatch.setattr(TD, "escolher_corrida", lambda f, s, banco=None, permitir_demo=False: TD.demo_corrida(f, s))
    dono, outro = EMAILS[0], EMAILS[1]
    with banco_isolado():
        _contas()
        with livro(pat=300_000.0, caixa=200_000.0):
            _conquistar(dono, "turtle_trading", "larry_williams", equipar="turtle_trading")
            r = OL.criar_sala(dono, "15m", TS, corrida="rapida")
            OL.entrar_na_sala(outro, r["codigo"], TS + 1)
            OL.iniciar(r["id"], dono, TS + 2)
            pid = r["id"]
            assert OL._row(pid)["dados"]["p"]["setups"]["equip"] == {dono: ["turtle_trading"], outro: []}
            _conquistar(dono, "larry_williams", equipar="larry_williams")                      # equipar outro na central DEPOIS de começar
            assert OL._row(pid)["dados"]["p"]["setups"]["equip"][dono] == ["turtle_trading"]       # não muda a partida em andamento
            t0 = TS + 10
            for e in (dono, outro):
                OL.salvar(pid, e, {"direcao": "alta", "tipo": "continuacao"}, None, t0)
            sempre(monkeypatch)
            ev_dono = OL.ler(pid, dono, t0 + 4.2)
            ev_outro = OL.ler(pid, outro, t0 + 4.3)
            a, b = ev_dono["p"]["setup"]["evento"], ev_outro["p"]["setup"]["evento"]
            assert a and b and a["sinal"] == b["sinal"] and a["setup"]["nome"] == b["setup"]["nome"] == "Turtle Trading"
            assert ev_dono["v"]["pausada"] and ev_outro["v"]["pausada"]                         # a partida parou para os dois
            assert a["pode_decidir"] is True and b["pode_decidir"] is False
            assert abs(a["restante_ms"] - b["restante_ms"]) <= 200                                # o mesmo cronômetro, o do servidor
            with pytest.raises(TB.ErroTrader, match="só quem ativou"):
                OL.decidir_setup(pid, outro, True, None, t0 + 5)
            with pytest.raises(TB.ErroTrader, match="pausa"):
                OL.agir(pid, outro, {"aid": "z1", "tipo": "mercado", "direcao": "alta", "q": 1}, t0 + 5)
            assert OL.decidir_setup(pid, dono, True, 5, t0 + 6) == {"resultado": "aceito", "aid": f"setup:{a['sinal']}"}
            dados = OL._row(pid)["dados"]["p"]
            assert dados["acoes"][-1]["aid"] == f"setup:{a['sinal']}" and dados["acoes"][-1]["q"] == 5
            depois = OL.ler(pid, outro, t0 + 7)
            assert not depois["v"]["pausada"] and depois["p"]["setup"]["evento"] is None        # retomou nas duas telas
            assert [m["estado"] for m in depois["p"]["setup"]["marcas"]] == ["aceito"]            # e a marca do sinal ativado aparece para o adversário
            with pytest.raises(TB.ErroTrader, match="não há setup"):
                OL.decidir_setup(pid, dono, True, 5, t0 + 7)


def test_x1_sem_resposta_o_servidor_recusa_na_consulta_de_qualquer_jogador(monkeypatch):
    import trader_online_dados as OL
    from test_trader_mesa import EMAILS, TS, _contas, banco_isolado, livro
    monkeypatch.setattr(TD, "escolher_corrida", lambda f, s, banco=None, permitir_demo=False: TD.demo_corrida(f, s))
    dono, outro = EMAILS[0], EMAILS[1]
    with banco_isolado():
        _contas()
        with livro(pat=300_000.0, caixa=200_000.0):
            _conquistar(dono, "turtle_trading", equipar="turtle_trading")
            r = OL.criar_sala(dono, "15m", TS, corrida="rapida")
            OL.entrar_na_sala(outro, r["codigo"], TS + 1)
            OL.iniciar(r["id"], dono, TS + 2)
            pid, t0 = r["id"], TS + 10
            for e in (dono, outro):
                OL.salvar(pid, e, {"direcao": "alta", "tipo": "continuacao"}, None, t0)
            sempre(monkeypatch)
            assert OL.ler(pid, dono, t0 + 4.2)["p"]["setup"]["evento"]
            v = OL.ler(pid, outro, t0 + 4.2 + SV.ANIM_S + SV.JANELA_S + 0.2)                    # o ADVERSÁRIO consulta depois do prazo
            assert v["p"]["setup"]["evento"] is None and not v["v"]["pausada"]
            assert [m["estado"] for m in v["p"]["setup"]["marcas"]] == ["expirado"]
            assert not OL._row(pid)["dados"]["p"].get("acoes")



def test_api_meus_setups_comeca_com_os_iniciais_e_mostra_os_bloqueados_com_fragmentos(cli):
    from test_api import EU
    r = cli.get("/setups").json()
    assert [i["id"] for i in r["itens"]] == sorted(SU.INICIAIS, key=lambda x: [s["id"] for s in SU.catalogo()].index(x)) and r["conquistados"] == len(SU.INICIAIS) and r["liga"] == 0
    assert len(r["bloqueados"]) == len(SU.catalogo()) - len(SU.INICIAIS) and all(b["frag"] == 0 and b["custo"] == SU.custo(b["id"]) for b in r["bloqueados"])
    est = next(b for b in r["bloqueados"] if b["id"] == "estrela_cadente")
    turtle = next(b for b in r["bloqueados"] if b["id"] == "turtle_trading")
    assert est["aberto"] and est["custo"] == 1 and not turtle["aberto"] and turtle["liga_nome"] == "Platina" and turtle["custo"] == 1
    assert r["bloqueados"][0]["aberto"] and r["bloqueados"][0]["liga"] == 0                           # o que já dá para juntar vem primeiro
    assert cli.post("/setups/equipar", json={"id": "turtle_trading"}).status_code == 400            # ainda bloqueado
    assert cli.post("/setups/equipar", json={"id": "inventado"}).status_code == 400
    assert cli.post("/setups/equipar", json={"id": "setup_classico"}).json()["equipados"] == ["setup_classico"]
    assert cli.post("/setups/equipar", json={"id": "martelo"}).json()["equipados"] == ["setup_classico", "martelo"]
    _conquistar(EU, "turtle_trading")
    assert cli.post("/setups/equipar", json={"id": "turtle_trading"}).json()["equipados"] == ["setup_classico", "martelo", "turtle_trading"]   # qualquer tipo
    assert cli.get("/setups").json()["conquistados"] == len(SU.INICIAIS) + 1


@pytest.fixture
def so_estrela_no_bronze(monkeypatch):
    """Deixa só a Estrela Cadente aberta no Bronze (os outros padrões comuns vão para a Lenda), para os testes saberem onde o fragmento cai."""
    for x in ("martelo_invertido", "enforcado", "ind_ifr"):
        monkeypatch.setitem(SU.LIGA_SETUP, x, 5)


def test_fragmentos_vao_para_o_que_a_liga_abre_e_completar_libera(so_estrela_no_bronze):
    d = SU.colecao_vazia()
    r = SU.dar_fragmentos(d, "s1", 4, 0, "bau_raro", AG)
    assert r["id"] == "estrela_cadente" and r["liberou"] and d["frag"]["estrela_cadente"] == 3       # a 1ª carta libera; as outras 3 vão para o nível
    assert SU.tem(d, "estrela_cadente") and not SU.tem(d, "engolfo_alta")
    r = SU.dar_fragmentos(d, "s3", 2, 0, "partida", AG)
    assert r["id"] in ("estrela_cadente",) + SU.INICIAIS and not r["liberou"]                         # nada bloqueado aberto: vai para o nível
    ids = {SU.dar_fragmentos(d, f"p{k}", 1, 1, "partida", AG)["id"] for k in range(30)}
    assert len(ids) >= 3
    assert SU.dar_fragmentos(SU.colecao_vazia(), "x", 3, 0, "p", AG) == SU.dar_fragmentos(SU.colecao_vazia(), "x", 3, 0, "p", AG)   # determinístico
    assert SU.dar_fragmentos(d, "z", 0, 0, "p", AG) is None


def test_quem_ja_usava_um_setup_quando_tudo_era_liberado_fica_com_ele():
    antigo = {"v": 1, "itens": {}, "equipados": ["turtle_trading", "engolfo_alta"], "est": {"larry_williams": {"ativacoes": 3}, "mark_minervini": {"ativacoes": 0}}}
    d = SU.normalizar(antigo)
    assert set(d["itens"]) == {"turtle_trading", "engolfo_alta", "larry_williams"} and d["equipados"] == ["turtle_trading", "engolfo_alta"] and d["mig2"] == 1
    assert d["itens"]["turtle_trading"]["origem"] == "ja_usava" and not SU.tem(d, "mark_minervini")
    novo = SU.normalizar({**SU.colecao_vazia(), "equipados": ["turtle_trading"]})                       # já migrado: equipado sem ter não vale
    assert novo["equipados"] == [] and "turtle_trading" not in novo["itens"]


def test_api_bau_da_fragmentos_uma_vez_so_e_nao_mexe_nas_outras_recompensas(cli, monkeypatch, so_estrela_no_bronze):
    import test_api as T
    T._cartas_teste()
    cli.post("/ticker/tutorial/bau")
    r = cli.post("/loja/bau").json()
    assert r["cartas"] and all(c["tk"] and c["raridade"] for c in r["cartas"])                        # as cartas do baú continuam as mesmas
    f = r["fragmentos"]
    assert f["id"] == "estrela_cadente" and f["n"] == SU.FRAG_BAU and f["nome"] and f["liberou"]
    de_novo = cli.post("/loja/bau").json()
    assert "fragmentos" not in de_novo and "cartas" not in de_novo                                    # o mesmo baú não entrega duas vezes


def test_api_carta_nova_libera_com_aviso_no_sino(cli, monkeypatch, so_estrela_no_bronze):
    import setups_dados as SD
    from test_api import EU
    assert SD.fragmentos_partida(EU, "p1", 1) is None                                                  # a partida não dá cartas (a vitória dá o cofre)
    r = SD.recompensa_bau(EU, "c1", "comum")
    assert r["fragmentos"]["liberou"]
    assert "estrela_cadente" in [i["id"] for i in cli.get("/setups").json()["itens"]]
    avisos = [x for x in cli.get("/alertas").json()["itens"] if "LIBERADA" in x["titulo"]]
    assert len(avisos) == 1 and "Estrela" in avisos[0]["titulo"]


def test_api_liga_maior_abre_fragmentos_de_setups_novos(cli):
    import banco
    import setups_dados as SD
    from test_api import EU
    banco.sis_estado_gravar(EU, "trofeus", {"v": 2, "temp": "2026-12", "trade": {"t": 1900, "max": 1900, "n": 1}, "ticker": {"t": 0, "max": 0, "n": 0}, "ids": [], "premios": {}})
    assert SD.liga(EU) == 3
    r = cli.get("/setups").json()
    assert r["liga"] == 3 and all(b["aberto"] == (b["liga"] <= 3) for b in r["bloqueados"])             # Platina: até o Turtle já cai
    assert next(b for b in r["bloqueados"] if b["id"] == "turtle_trading")["aberto"]


def test_api_se_a_roleta_de_setup_falhar_o_bau_continua_igual(cli, monkeypatch):
    import setups_dados as SD
    import test_api as T
    T._cartas_teste()
    cli.post("/ticker/tutorial/bau")
    monkeypatch.setattr(SD, "recompensa_bau", lambda *a: (_ for _ in ()).throw(RuntimeError("falhou")))
    r = cli.post("/loja/bau").json()
    assert r["cartas"] and "setup" not in r and "fragmentos" not in r                                  # as cartas e as moedas não dependem dos setups


def _solo_ate_ativar(cli, monkeypatch, equipar=("turtle_trading",)):
    """Partida solo com o(s) setup(s) equipado(s) e um detector que sempre acha sinal; avança o relógio até o primeiro candle do replay fechar."""
    import api.main as API
    from test_api import EU
    t = {"agora": 7_000_000.0}
    monkeypatch.setattr(API, "_agora", lambda: t["agora"])
    cli.get("/eu")
    cli.post("/setups/desequipar", json={"id": "setup_classico"})
    for sid in equipar:
        _conquistar(EU, sid)
        assert cli.post("/setups/equipar", json={"id": sid}).status_code == 200
    pid = cli.post("/trade/solo", json={"corrida": "rapida"}).json()["id"]
    t["agora"] += 5
    assert cli.post(f"/trade/solo/{pid}/estrategia", json={"direcao": "alta"}).status_code == 200
    return pid, t


def test_api_solo_ativa_o_setup_equipado_pausa_e_aceitar_manda_a_ordem(cli, monkeypatch):
    pid, t = _solo_ate_ativar(cli, monkeypatch)
    sempre(monkeypatch)
    t["agora"] += 4.2
    v = cli.get(f"/trade/solo/{pid}").json()
    ev = v["tela"]["setup"]["evento"]
    assert ev and ev["voce_e_dono"] and ev["pode_decidir"] and ev["janela_ms"] == int(SV.JANELA_S * 1000) and v["tela"]["pausada"]       # a partida para para quem joga
    assert cli.post(f"/trade/solo/{pid}/setup", json={"acao": "talvez"}).status_code == 400
    t["agora"] += 2
    r = cli.post(f"/trade/solo/{pid}/setup", json={"acao": "aceitar", "q": 3})
    assert r.status_code == 200 and r.json()["tela"]["setup"]["evento"] is None and not r.json()["tela"]["pausada"]
    assert r.json()["tela"]["mesa"]["fila"][0]["q"] == 3                                                               # entrou pelo sistema atual de execução
    assert cli.post(f"/trade/solo/{pid}/setup", json={"acao": "aceitar"}).status_code in (400, 409)                    # e não duplica
    assert [m["estado"] for m in r.json()["tela"]["setup"]["marcas"]] == ["aceito"]                                    # a marca no gráfico, só do sinal ativado


def test_api_solo_recusar_e_prazo_vencido_retomam_sem_operar(cli, monkeypatch):
    pid, t = _solo_ate_ativar(cli, monkeypatch)
    sempre(monkeypatch)
    t["agora"] += 4.2
    assert cli.get(f"/trade/solo/{pid}").json()["tela"]["setup"]["evento"]
    r = cli.post(f"/trade/solo/{pid}/setup", json={"acao": "recusar"}).json()
    assert r["tela"]["setup"]["evento"] is None and not r["tela"]["pausada"] and not r["tela"]["mesa"]["fila"]
    assert r["tela"]["setup"]["marcas"][0]["estado"] == "recusado"
    pid2, t2 = _solo_ate_ativar(cli, monkeypatch)
    t2["agora"] += 4.2
    assert cli.get(f"/trade/solo/{pid2}").json()["tela"]["setup"]["evento"]
    t2["agora"] += SV.ANIM_S + SV.JANELA_S + 0.5                                                                       # ninguém respondeu: animação + janela
    r2 = cli.get(f"/trade/solo/{pid2}").json()
    assert r2["tela"]["setup"]["evento"] is None and not r2["tela"]["pausada"] and r2["tela"]["setup"]["marcas"][0]["estado"] == "expirado"


def test_api_solo_sem_setup_equipado_nada_muda_e_equipar_depois_nao_vale_na_partida_em_andamento(cli, monkeypatch):
    import api.main as API
    from test_api import EU
    t = {"agora": 7_100_000.0}
    monkeypatch.setattr(API, "_agora", lambda: t["agora"])
    cli.post("/setups/desequipar", json={"id": "setup_classico"})
    pid = cli.post("/trade/solo", json={"corrida": "rapida"}).json()["id"]
    t["agora"] += 5
    cli.post(f"/trade/solo/{pid}/estrategia", json={"direcao": "alta"})
    _conquistar(EU, "turtle_trading", equipar="turtle_trading")                                                         # equipou DEPOIS de começar
    sempre(monkeypatch)
    t["agora"] += 4.2
    v = cli.get(f"/trade/solo/{pid}").json()
    assert v["tela"]["setup"]["evento"] is None and not v["tela"]["pausada"]                                            # congelado no começo: sem setup, sem evento


def test_api_desafio_do_dia_nao_tem_setups_porque_o_cenario_e_igual_para_todos(dois, monkeypatch):
    import api.main as API
    ana, _ = dois
    t = {"agora": 7_200_000.0}
    monkeypatch.setattr(API, "_agora", lambda: t["agora"])
    ana.get("/eu")
    _conquistar("ana@x.com", "turtle_trading", equipar="turtle_trading")
    r = ana.post("/desafio/jogar")
    assert r.status_code == 200, r.text
    pid = r.json()["id"]
    assert r.json()["tela"].get("setup") is None                                                                         # nenhuma partida do desafio carrega setups
    ana.post(f"/trade/solo/{pid}/estrategia", json={"direcao": "alta", "tipo": "continuacao"})
    sempre(monkeypatch)
    t["agora"] += 6
    v = ana.get(f"/trade/solo/{pid}").json()
    assert v["tela"].get("setup") is None and not v["tela"]["pausada"]


def test_api_x1_de_ponta_a_ponta_com_dois_jogadores(dois, monkeypatch):
    """Sala, equipar, estratégia, ativação, pausa nas duas telas, só o dono decide, aceitar e retomar, tudo pela API."""
    import api.main as API
    ana, bia = dois
    t = {"agora": 5_000_000.0}
    monkeypatch.setattr(API, "_agora", lambda: t["agora"])
    for c in (ana, bia):
        c.get("/eu")
        c.post("/setups/desequipar", json={"id": "setup_classico"})                                 # o brinde de boas-vindas sai do caminho: só a Ana ativa
    _conquistar("ana@x.com", "turtle_trading")
    assert ana.post("/setups/equipar", json={"id": "turtle_trading"}).status_code == 200
    sala = ana.post("/trade/salas", json={"corrida": "rapida"}).json()
    assert bia.post("/trade/salas/entrar", json={"codigo": sala["codigo"]}).status_code == 200
    pid = sala["id"]
    assert ana.post(f"/trade/salas/{pid}/iniciar").status_code == 200
    t["agora"] += 5
    for c in (ana, bia):
        assert c.post(f"/trade/salas/{pid}/estrategia", json={"direcao": "alta"}).status_code == 200
    sempre(monkeypatch)
    t["agora"] += 4.2
    va, vb = ana.get(f"/trade/salas/{pid}").json(), bia.get(f"/trade/salas/{pid}").json()
    ea, eb = va["tela"]["setup"]["evento"], vb["tela"]["setup"]["evento"]
    assert ea and eb and ea["sinal"] == eb["sinal"] and va["tela"]["pausada"] and vb["tela"]["pausada"]
    assert ea["pode_decidir"] and not eb["pode_decidir"]
    assert bia.post(f"/trade/salas/{pid}/setup", json={"acao": "aceitar"}).status_code == 400    # o adversário não decide
    assert ana.post(f"/trade/salas/{pid}/setup", json={"acao": "talvez"}).status_code == 400      # só aceitar ou recusar
    t["agora"] += 2
    r = ana.post(f"/trade/salas/{pid}/setup", json={"acao": "aceitar", "q": 3})
    assert r.status_code == 200 and r.json()["tela"]["setup"]["evento"] is None and not r.json()["tela"]["pausada"]
    assert r.json()["tela"]["mesa"]["fila"][0]["q"] == 3                                          # a ordem entrou no sistema atual de execução
    assert ana.post(f"/trade/salas/{pid}/setup", json={"acao": "aceitar"}).status_code == 400    # e não duplica


# ====================================================================================== todos os setups liberados (por enquanto)
@pytest.fixture
def liberado(monkeypatch):
    monkeypatch.setattr(SU, "LIBERAR_TODOS", True)


def test_liberado_a_coleta_lista_todos_e_o_jogador_so_escolhe_ate_dois(cli, liberado):
    r = cli.get("/setups").json()
    assert r["todos_liberados"] is True and r["total"] == len(SU.catalogo()) and len(r["itens"]) == len(SU.catalogo()) and r["equipados"] == []
    assert {i["id"] for i in r["itens"]} == {s["id"] for s in SU.catalogo()}
    assert cli.post("/setups/equipar", json={"id": "martelo"}).json()["equipados"] == ["martelo"]                     # sem ter carta nenhuma
    assert cli.post("/setups/equipar", json={"id": "mark_minervini"}).json()["equipados"] == ["martelo", "mark_minervini"]
    assert cli.post("/setups/equipar", json={"id": "turtle_trading"}).json()["equipados"] == ["martelo", "mark_minervini", "turtle_trading"]   # qualquer tipo
    assert cli.post("/setups/equipar", json={"id": "inventado"}).status_code == 400                                    # e o que não existe não vale
    assert cli.post("/setups/desequipar", json={"id": "martelo"}).json()["equipados"] == ["mark_minervini", "turtle_trading"]
    assert cli.post("/setups/equipar", json={"id": "engolfo_alta"}).json()["equipados"] == ["mark_minervini", "turtle_trading", "engolfo_alta"]


def test_liberado_nao_ha_brinde_nem_aviso_e_o_bau_nao_da_fragmentos(cli, liberado):
    import setups_dados as SD
    from test_api import EU
    r = SD.recompensa_bau(EU, "x", "lendario")
    assert SD.presente_inicial(EU) is None and r["setup"] is None and r["fragmentos"] is None and SD.fragmentos_partida(EU, "p", 1) is None
    cli.get("/eu")
    assert not [a for a in cli.get("/alertas").json()["itens"] if "Presente" in a["titulo"]]


def test_liberado_o_que_a_pessoa_ja_conquistou_continua_registrado_e_volta_a_valer_se_a_liberacao_for_desligada(cli, monkeypatch):
    import setups_dados as SD
    from test_api import EU
    _conquistar(EU, "turtle_trading")
    monkeypatch.setattr(SU, "LIBERAR_TODOS", True)
    assert cli.post("/setups/equipar", json={"id": "engolfo_alta"}).status_code == 200
    assert SD.ler(EU)["itens"].keys() == {"turtle_trading"}                                                           # a coleção por cartas não foi tocada
    monkeypatch.setattr(SU, "LIBERAR_TODOS", False)
    r = cli.get("/setups").json()
    assert "turtle_trading" in [i["id"] for i in r["itens"]] and r["equipados"] == [] and r["todos_liberados"] is False   # sem a carta, o engolfo deixa de valer


def test_liberado_a_partida_usa_o_que_o_jogador_escolheu(cli, liberado, monkeypatch):
    import api.main as API
    t = {"agora": 9_000_000.0}
    monkeypatch.setattr(API, "_agora", lambda: t["agora"])
    assert cli.post("/setups/equipar", json={"id": "larry_williams"}).status_code == 200
    pid = cli.post("/trade/solo", json={"corrida": "rapida"}).json()["id"]
    v = cli.get(f"/trade/solo/{pid}").json()
    assert v["tela"]["setup"] is not None and v["tela"]["setup"]["evento"] is None                                      # a partida nasceu com setups ligados


def test_setup_que_ativa_com_posicao_aberta_e_ignorado_sem_pausar_e_avisa(jogo, monkeypatch):
    """Regra do vídeo: com posição aberta (ou entrada pendente) o setup não pausa o jogo nem mexe na posição; o sinal vira aviso e não gasta o teto."""
    p, cen = jogo
    sempre(monkeypatch)
    TB.registrar_acao(p, cen, A, {"aid": "m1", "tipo": "mercado", "direcao": "alta", "q": 1}, T0 + 2.1)       # já está comprado
    tick(p, cen, T0 + 4.2)
    s = p["setups"]
    assert s["evento"] is None and not TB.pausada(p)                                                       # nada de pausa nem janela
    assert [x["estado"] for x in s["sinais"] if x["jogador"] == A] == ["ignorado"]
    assert s["n"].get(A, 0) == 0                                                                           # não gastou uma das 2 ativações
    v = SV.visao(p, A, T0 + 5)
    assert v["marcas"] == [] and "posição aberta" in v["avisos"][0]["texto"] and "COMPRA" in v["avisos"][0]["texto"]
    assert SV.visao(p, B, T0 + 5)["avisos"] == []                                                          # o adversário não vê o aviso do outro


def test_setup_livre_continua_abrindo_a_janela(jogo, monkeypatch):
    p, cen = jogo
    sempre(monkeypatch)
    tick(p, cen, T0 + 4.2)
    assert p["setups"]["evento"] is not None and TB.pausada(p)


def test_padrao_de_candle_manda_os_candles_e_a_licao_para_os_dois_mas_regiao_so_para_o_dono(jogo, monkeypatch):
    p, cen = jogo
    p["setups"]["equip"][A] = ["engolfo_alta"]
    monkeypatch.setattr(SU, "detectar", lambda sid, v, regioes=None: {"direcao": "alta", "stop": 1.0, "alvo": 99.0, "motivo": "t", "regiao": {"tipo": "suporte", "min": 1.0, "max": 2.0}})
    tick(p, cen, T0 + 4.2)
    s = p["setups"]
    assert s["evento"] is not None
    sinal = s["sinais"][0]
    assert len(sinal["padrao"]["candles"]) == 2 and sinal["padrao"]["candles"][-1] == sinal["candle"]       # o engolfo é formado por 2 candles
    dono, outro = SV.visao(p, A, T0 + 5)["evento"], SV.visao(p, B, T0 + 5)["evento"]
    assert dono["padrao"]["candles"] == outro["padrao"]["candles"] and dono["padrao"]["licao"]["ideia"] == outro["padrao"]["licao"]["ideia"]
    assert dono["regiao"] is not None and outro["regiao"] is None and outro["stop"] is None and not outro["pode_decidir"]


def test_padrao_de_candle_ganha_a_fase_de_destaque_antes_da_janela_de_decisao(jogo, monkeypatch):
    p, cen = jogo
    p["setups"]["equip"][A] = ["martelo"]
    monkeypatch.setattr(SU, "detectar", lambda sid, v, regioes=None: {"direcao": "alta", "stop": 1.0, "alvo": 99.0, "motivo": "t", "regiao": None})
    tick(p, cen, T0 + 4.2)
    ev = p["setups"]["evento"]
    assert ev["prazo"] - ev["t_ini"] == pytest.approx(SV.ANIM_S + SV.DESTAQUE_S + SV.JANELA_S)               # mira + destaque (4 a 6 s) + decisão
    assert 4.0 <= SV.DESTAQUE_S <= 6.0
    v = SV.visao(p, A, ev["t_ini"] + 1)["evento"]
    assert v["destaque_ms"] == int(SV.DESTAQUE_S * 1000) and v["padrao"]["licao"]["rotulos"]                  # rótulos de cada parte, para o gráfico
    assert SV.visao(p, B, ev["t_ini"] + 1)["evento"]["destaque_ms"] == v["destaque_ms"]                       # o adversário vê a mesma sequência


def test_setup_que_nao_e_padrao_nao_tem_fase_de_destaque(jogo, monkeypatch):
    p, cen = jogo
    sempre(monkeypatch)
    tick(p, cen, T0 + 4.2)
    ev = p["setups"]["evento"]
    assert ev["prazo"] - ev["t_ini"] == pytest.approx(SV.ANIM_S + SV.JANELA_S)
    assert SV.visao(p, A, ev["t_ini"] + 1)["evento"]["destaque_ms"] == 0


def test_turtle_traz_a_saida_de_referencia_dos_10_candles():
    alta = _turtle_serie([("plano", 70, 100.0), ("rampa", 1, 102.0), ("rampa", 2, 104.0)])
    (i, s), = sinais("turtle_trading", alta, 60)                                                                             # o candle do rompimento
    fechados = alta[:i + 1]
    assert s["direcao"] == "alta" and s["saida_ref"] == round(min(x["l"] for x in fechados[-SU.TURTLE_S1_SAIDA:]), 4)       # mínima dos últimos 10 candles
    assert "alvo" not in s                                                                                                  # continua sem alvo fixo (regra do criador)


def test_cartas_tem_textos_curtos_que_cabem_na_arte():
    """Frente e verso da carta usam os textos de setup.json > carta; sem eles a carta fica vazia, e acima do limite o texto estoura o painel."""
    import setups as SU
    for s in SU.catalogo():
        c = s["carta"]
        assert set(c) == set(SU.LIMITES_CARTA), s["id"]
        for k in ("gatilho", "stop", "alvo", "alvo_curto", "melhor", "autor", "regiao", "saida"):
            assert c[k].strip(), f"{s['id']}: falta carta.{k}"
        bruto = __import__("json").load(open(f"app/assets/setups/{s['id']}/setup.json", encoding="utf-8"))["carta"]
        for k, n in SU.LIMITES_CARTA.items():
            assert len(bruto[k]) <= n, f"{s['id']}: carta.{k} passa de {n} caracteres (o servidor cortaria)"


# ------------------------------------------------------------------ estatísticas pessoais de cada setup
def test_estatistica_soma_uma_vez_por_partida_e_sobrevive_a_normalizar():
    import setups as SU
    doc = SU.colecao_vazia()
    linhas = [{"setup": "martelo", "estado": "aceito", "pct": 1.5}, {"setup": "martelo", "estado": "aceito", "pct": -0.5},
              {"setup": "martelo", "estado": "recusado", "pct": None}, {"setup": "engolfo_alta", "estado": "expirado", "pct": None},
              {"setup": "nao_existe", "estado": "aceito", "pct": 9.0}]
    assert SU.registrar_estatistica(doc, "p1", linhas) is True
    assert SU.registrar_estatistica(doc, "p1", linhas) is False                       # a mesma partida não soma de novo
    assert SU.registrar_estatistica(doc, "p2", []) is False                           # sem ativação não muda nada
    m = SU.estatisticas(doc, "martelo")
    assert (m["ativacoes"], m["entradas"], m["recusadas"], m["com_resultado"], m["vitorias"]) == (3, 2, 1, 2, 1)
    assert m["taxa"] == 50 and m["retorno_medio"] == 0.5
    e = SU.estatisticas(doc, "engolfo_alta")
    assert e["ativacoes"] == 1 and e["expiradas"] == 1 and e["taxa"] is None and e["retorno_medio"] is None      # sem resultado não inventa taxa
    assert SU.estatisticas(doc, "turtle_trading")["ativacoes"] == 0 and "nao_existe" not in doc["est"]
    de_novo = SU.normalizar(json.loads(json.dumps(doc)))                               # gravar e ler do banco não perde nada
    assert de_novo["est"] == doc["est"] and de_novo["est_pids"] == ["p1"]
    assert SU.normalizar({"v": 1, "est": {"martelo": "lixo", 3: {}}})["est"] == {}     # dado estragado é descartado


def test_estatistica_do_jogador_liga_a_entrada_ao_resultado_e_ignora_o_que_nao_decidiu(jogo, monkeypatch):
    p, cen = jogo
    sempre(monkeypatch)
    t = T0 + 4.2
    tick(p, cen, t)
    sinal = p["setups"]["sinais"][0]
    assert SV.decidir(p, cen, A, True, None, t + 2)["resultado"] == "aceito"
    a = p["acoes"][-1]
    ops = [{"i_entrada": a["n_rev"] + 7, "direcao": sinal["direcao"], "ret": 0.5, "pnl": 999.0}, {"i_entrada": a["n_rev"], "direcao": sinal["direcao"], "ret": 0.0123, "pnl": 123.456}]
    linhas = SV.estatistica_do_jogador(p, A, ops)
    assert linhas == [{"setup": sinal["setup"], "estado": "aceito", "pct": 1.23, "pnl": 123.46}]       # pega a operação do mesmo candle, não a primeira da lista (e o lucro em T$ dela)
    assert SV.estatistica_do_jogador(p, B, ops) == []                                   # o adversário não tem nada deste sinal
    assert SV.estatistica_do_jogador(p, A, None)[0]["pct"] is None                      # sem operações (ainda aberta?) fica sem resultado
    # replay com vários passos por candle: i_entrada vem em CANDLES e p_entrada guarda o passo (o mesmo contador de n_rev)
    ops_velas = [{"i_entrada": 3, "p_entrada": a["n_rev"], "direcao": sinal["direcao"], "ret": 0.02, "pnl": 50.0}, {"i_entrada": a["n_rev"], "p_entrada": 999, "direcao": sinal["direcao"], "ret": 0.5, "pnl": 1.0}]
    assert SV.estatistica_do_jogador(p, A, ops_velas) == [{"setup": sinal["setup"], "estado": "aceito", "pct": 2.0, "pnl": 50.0}]
    sinal["estado"] = "ignorado"
    assert SV.estatistica_do_jogador(p, A, ops) == []                                   # ignorado (posição aberta na hora) não é ativação


def test_hook_do_fim_da_partida_so_grava_com_ativacao_e_uma_vez(jogo, monkeypatch):
    """O custo no fim da partida: sem ativação nenhuma leitura/gravação; com ativação, uma única vez por partida (as consultas seguintes não repetem)."""
    import api.main as API
    import setups_dados as SD
    chamadas = []
    monkeypatch.setattr(SD, "registrar_estatistica", lambda email, pid, linhas: chamadas.append((email, pid, linhas)) or True)
    API._EST_FEITAS.clear()
    p, cen = jogo
    q = API.Quem(conta={"id": "x"}, email=A, token="t")
    API._registrar_estatistica_setups(q, "semsinal", p, {"operacoes": []})
    assert chamadas == []                                                              # nenhuma ativação: não toca no banco
    sempre(monkeypatch)
    t = T0 + 4.2
    tick(p, cen, t)
    assert SV.decidir(p, cen, A, True, None, t + 2)["resultado"] == "aceito"
    for _ in range(5):                                                                 # a tela de fim consulta várias vezes
        API._registrar_estatistica_setups(q, "p1", p, {"operacoes": []})
    assert len(chamadas) == 1 and chamadas[0][1] == "p1" and chamadas[0][2][0]["estado"] == "aceito"


def test_estatistica_guarda_lucro_total_e_melhor_entrada_em_tc():
    import setups as SU
    doc = SU.colecao_vazia()
    SU.registrar_estatistica(doc, "p1", [{"setup": "martelo", "estado": "aceito", "pct": 1.5, "pnl": 150.0}, {"setup": "martelo", "estado": "aceito", "pct": -0.5, "pnl": -50.25}])
    SU.registrar_estatistica(doc, "p2", [{"setup": "martelo", "estado": "aceito", "pct": 3.0, "pnl": 310.0}])
    m = SU.estatisticas(doc, "martelo")
    assert m["lucro_total"] == 409.75 and m["melhor_entrada"] == 310.0 and m["com_resultado"] == 3 and m["taxa"] == 67
    assert SU.normalizar(json.loads(json.dumps(doc)))["est"] == doc["est"]                  # gravar e ler não perde o lucro
    # sem entrada com resultado (ou de partidas antigas, sem o lucro guardado): nada de inventar zero
    SU.registrar_estatistica(doc, "p3", [{"setup": "engolfo_alta", "estado": "recusado", "pct": None}])
    e = SU.estatisticas(doc, "engolfo_alta")
    assert e["lucro_total"] is None and e["melhor_entrada"] is None
    antigo = SU.colecao_vazia()
    antigo["est"] = {"martelo": {"ativacoes": 2, "entradas": 2, "recusadas": 0, "expiradas": 0, "com_resultado": 2, "vitorias": 1, "soma_pct": 1.0}}
    a = SU.estatisticas(SU.normalizar(antigo), "martelo")
    assert a["taxa"] == 50 and a["lucro_total"] is None and a["melhor_entrada"] is None     # só o que passou a ser guardado depois aparece


def test_falha_de_leitura_nunca_apaga_o_historico_acumulado(cli, monkeypatch):
    """Se a leitura da coleção falhar na hora de gravar as estatísticas de uma partida, o histórico antigo NÃO pode ser trocado por só a última partida."""
    import banco
    import setups_dados as SD
    from test_api import EU
    SD.registrar_estatistica(EU, "p1", [{"setup": "martelo", "estado": "aceito", "pct": 1.0, "pnl": 100.0}])
    SD.registrar_estatistica(EU, "p2", [{"setup": "martelo", "estado": "aceito", "pct": -0.5, "pnl": -50.0}])
    antes = SD.ler(EU)["est"]["martelo"]
    assert antes["entradas"] == 2 and antes["soma_pnl"] == 50.0

    original = banco.sis_estado_ler
    estado = {"falha": True}

    def instavel(email, chave):
        if estado["falha"] and chave == SD.CH_COLECAO:
            estado["falha"] = False                       # o banco engasga UMA vez (Supabase lento, rede)
            raise ConnectionError("banco indisponível")
        return original(email, chave)
    monkeypatch.setattr(banco, "sis_estado_ler", instavel)
    with pytest.raises(Exception):
        SD.registrar_estatistica(EU, "p3", [{"setup": "martelo", "estado": "aceito", "pct": 2.0, "pnl": 200.0}])      # a leitura falhou: não grava nada
    assert SD.ler(EU)["est"]["martelo"] == antes                                                                 # o histórico segue inteiro
    assert SD.registrar_estatistica(EU, "p3", [{"setup": "martelo", "estado": "aceito", "pct": 2.0, "pnl": 200.0}]) is True    # na tentativa seguinte soma normalmente
    depois = SD.ler(EU)["est"]["martelo"]
    assert depois["entradas"] == 3 and depois["soma_pnl"] == 250.0 and depois["melhor_pnl"] == 200.0


def test_equipar_com_leitura_falha_nao_apaga_a_colecao(cli, monkeypatch):
    import banco
    import setups as SU
    monkeypatch.setattr(SU, "LIBERAR_TODOS", True)
    import setups_dados as SD
    from test_api import EU
    SD.registrar_estatistica(EU, "p1", [{"setup": "martelo", "estado": "aceito", "pct": 1.0, "pnl": 100.0}])
    SD.equipar(EU, "martelo")
    original = banco.sis_estado_ler
    monkeypatch.setattr(banco, "sis_estado_ler", lambda e, c: (_ for _ in ()).throw(ConnectionError("x")) if c == SD.CH_COLECAO else original(e, c))
    with pytest.raises(Exception):
        SD.desequipar(EU, "martelo")
    monkeypatch.setattr(banco, "sis_estado_ler", original)
    doc = SD.ler(EU)
    assert doc["equipados"] == ["martelo"] and doc["est"]["martelo"]["entradas"] == 1                          # nada foi trocado por uma coleção vazia


def test_padrao_de_candle_ativa_ao_se_formar_sem_suporte_marcado():
    base = [{"o": 10.0, "h": 10.1, "l": 9.9, "c": 10.0, "v": 1000} for _ in range(5)]
    martelo = {"o": 10.0, "h": 10.05, "l": 9.0, "c": 10.02, "v": 1000}
    sig = SU.detectar("martelo", base + [martelo], None)                       # nenhuma região desenhada pelo jogador
    assert sig and sig["direcao"] == "alta" and sig["regiao"] is None and "formado" in sig["motivo"]
    assert SU.detectar("martelo", base + [martelo], []) == sig


# ---- evolução: as cópias juntam e quem sobe o nível é o jogador
def test_copias_juntam_e_so_o_jogador_evolui():
    doc = SU.colecao_vazia()
    for s in SU.catalogo():
        if s["id"] not in SU.INICIAIS:
            doc["itens"][s["id"]] = {"desde": None, "origem": "teste"}
    assert SU.nivel(doc, "martelo") == 1 and SU.custo_nivel("martelo", 1) == 10 and SU.custo_nivel("martelo", 5) is None
    pronta = False
    for i in range(2000):
        r = SU.dar_fragmentos(doc, f"s{i}", 5, 5, "bau", AG)
        if r is None:                                                    # todas já têm cópias até o nível máximo
            break
        assert r["dono"] and not r["liberou"] and not r["subiu_nivel"]
        pronta |= r["pronta"]
    else:
        raise AssertionError("os cofres deveriam parar de dar cópias que não servem para nada")
    assert pronta and not doc["nv"]                                      # nenhum nível subiu sozinho
    antes = doc["frag"]["martelo"]
    for nv, c in ((2, 10), (3, 20), (4, 40), (5, 80)):
        assert SU.pronta(doc, "martelo") and SU.evoluir(doc, "martelo", AG) == {"id": "martelo", "nivel": nv}
        antes -= c
        assert doc["frag"]["martelo"] == antes
    with pytest.raises(SU.ErroSetup):
        SU.evoluir(doc, "martelo", AG)                                   # nível máximo
    d2 = SU.normalizar(doc)
    assert d2["nv"] == doc["nv"] == {"martelo": 5}


def test_precos_de_evolucao_sobem_com_o_nivel_e_existem_para_todas():
    for s in SU.catalogo():
        for f in (SU.custo_nivel, SU.tc_nivel):
            v = [f(s["id"], n) for n in range(1, SU.NIVEL_MAX)]
            assert v == sorted(set(v)) and v[0] > 0 and f(s["id"], SU.NIVEL_MAX) is None


def test_falha_ao_gravar_a_evolucao_nao_cobra_duas_vezes(cli, monkeypatch):
    from test_api import EU
    import setups_dados as SD
    import tickercoins as TC
    cid, preco = "id-" + EU, SU.tc_nivel("martelo", 1)
    doc = SD.ler_para_gravar(EU)
    doc["frag"]["martelo"] = 10
    SD.gravar(EU, doc)
    TC.creditar(cid, 500, "teste", "Moedas de teste", "teste:evoluir2")
    antes, real = TC.saldo(cid), SD.gravar

    def cai(*a, **k):
        raise RuntimeError("banco fora")
    monkeypatch.setattr(SD, "gravar", cai)
    with pytest.raises(Exception):
        SD.evoluir(EU, "martelo", cid, preco)
    monkeypatch.setattr(SD, "gravar", real)
    assert SD.evoluir(EU, "martelo", cid, preco)["nivel"] == 2
    assert TC.saldo(cid) == antes - preco                                # uma cobrança só, mesmo repetindo


def test_evoluir_exige_a_carta_e_as_copias():
    doc = SU.colecao_vazia()
    doc["frag"]["martelo"] = 3
    doc["frag"]["ind_macd"] = 50
    for sid in ("martelo", "ind_macd", "nao_existe"):
        with pytest.raises(SU.ErroSetup):
            SU.evoluir(doc, sid, AG)
    assert doc["frag"] == {"martelo": 3, "ind_macd": 50} and not doc["nv"]


def test_troca_a_carta_do_monitor_escolhido():
    d = SU.colecao_vazia()
    for x in ("martelo", "setup_classico", "ind_mm_cruzamento"):
        SU.equipar(d, x, AG)
    d["itens"]["ind_ifr"] = {"desde": None, "origem": "teste"}
    SU.equipar(d, "ind_ifr", AG, 1)
    assert d["equipados"] == ["martelo", "ind_ifr", "ind_mm_cruzamento"] == d["decks"][0]
    SU.equipar(d, "martelo", AG, 2)                                         # já está na mesa: os dois monitores trocam
    assert d["equipados"] == ["ind_mm_cruzamento", "ind_ifr", "martelo"]
    for ruim in (3, -1, True):
        with pytest.raises(SU.ErroSetup):
            SU.equipar(d, "setup_classico", AG, ruim)
    vazia = SU.colecao_vazia()
    SU.equipar(vazia, "martelo", AG, 2)                                     # mesa vazia: entra no primeiro lugar livre
    assert vazia["equipados"] == ["martelo"]


def test_montar_para_mim_cobre_alta_e_queda():
    d = SU.colecao_vazia()
    for x in ("engolfo_alta", "harami_alta", "estrela_cadente"):
        d["itens"][x] = {"desde": None, "origem": "teste"}
    d["nv"] = {"engolfo_alta": 4, "harami_alta": 3, "martelo": 3}
    r = SU.montar(d, AG)["equipados"]
    assert r[:2] == ["engolfo_alta", "harami_alta"] and SU.avisa(r[2])[1]   # as melhores só avisam alta: entra uma que avisa queda
    assert d["decks"][0] == r
    n = len(d["log"])
    assert SU.montar(d, AG)["equipados"] == r and len(d["log"]) == n        # já estava montada


def test_nivel_maximo_para_de_receber():
    doc = SU.colecao_vazia()
    ids = [s["id"] for s in SU.catalogo()]
    for x in ids:
        if x not in SU.INICIAIS:
            doc["itens"][x] = {"desde": None, "origem": "teste"}
        doc["nv"][x] = SU.NIVEL_MAX
    assert SU.dar_fragmentos(doc, "x", 5, 5, "bau", "2026-01-01T00:00:00") is None


# ---- cartas de indicador
def test_indicadores_no_catalogo_com_tipo_e_liga():
    ind = [s for s in SU.catalogo() if s["tipo"] == "indicador"]
    assert len(ind) == 12 and all(SU.detectar(s["id"], []) is None for s in ind)
    assert all(s["id"] in SU.LIGA_SETUP for s in ind)
    assert "ind_mm_cruzamento" in SU.INICIAIS


def test_equipa_3_cartas_de_qualquer_tipo():
    d = SU.colecao_vazia()
    for x in ("martelo", "setup_classico", "ind_mm_cruzamento"):
        SU.equipar(d, x, AG)
    assert sorted(d["equipados"]) == sorted(["martelo", "setup_classico", "ind_mm_cruzamento"]) and SU.MAX_EQUIPADOS == 3
    d["itens"]["ind_ifr"] = {"desde": None, "origem": "teste"}
    SU.equipar(d, "ind_ifr", AG)                                            # deck cheio: a mais antiga sai
    assert "ind_ifr" in d["equipados"] and "martelo" not in d["equipados"] and len(d["equipados"]) == 3
    d2 = SU.colecao_vazia()
    for x in ("ind_mm_cruzamento", "ind_ifr"):
        d2["itens"][x] = {"desde": None, "origem": "teste"}
        SU.equipar(d2, x, AG)
    assert d2["equipados"] == ["ind_mm_cruzamento", "ind_ifr"]               # dois do mesmo tipo podem
    assert SU.normalizar(d)["equipados"] == d["equipados"]


def test_sinal_de_indicador_tem_direcao_stop_e_alvo():
    v = [{"o": 100 - i * 0.5, "h": 100.6 - i * 0.5, "l": 99.4 - i * 0.5, "c": 100 - i * 0.5 - 0.3, "v": 100} for i in range(40)]
    v += [{"o": v[-1]["c"] + i, "h": v[-1]["c"] + i + 1.5, "l": v[-1]["c"] + i - 0.2, "c": v[-1]["c"] + i + 1.2, "v": 100} for i in range(1, 15)]
    s = next(SU.detectar("ind_mm_cruzamento", v[:k]) for k in range(30, len(v) + 1) if SU.detectar("ind_mm_cruzamento", v[:k]))
    assert s["direcao"] == "alta" and s["stop"] < v[-1]["c"] and s["alvo"] > s["stop"] and "21" in s["motivo"]


def test_carta_de_indicador_manda_as_linhas_para_o_grafico_da_partida(jogo):
    p, cen = jogo
    p["setups"]["equip"][A] = ["ind_mm_cruzamento"]
    p["setups"]["equip"][B] = []
    IC = SV.IC
    real = IC.DETECTORES["ind_mm_cruzamento"]
    try:
        SU.DETECTORES["ind_mm_cruzamento"] = lambda v: {"direcao": "alta", "stop": 1.0, "alvo": 2.0, "motivo": "teste"}
        assert tick(p, cen, T0 + 4.2)
    finally:
        SU.DETECTORES["ind_mm_cruzamento"] = real
    for jog in (A, B):                                                                       # os dois veem as linhas (contas sobre o gráfico que ambos têm)
        d = SV.visao(p, jog, T0 + 4.5)["evento"]["indicador"]
        assert d["titulo"] == "Médias 9 e 21" and [l["nome"] for l in d["linhas"]] == ["MME 9", "MME 21"]
        pts = d["linhas"][0]["pts"]
        assert pts[-1][0] == 0 and all(o <= 0 for o, _ in pts) and len(pts) <= IC.JANELA   # 0 = candle do sinal; nada do futuro


def test_desenho_de_cada_indicador_so_usa_o_passado():
    import random
    import indicadores_cartas as IC
    r = random.Random(3)
    v, c = [], 100.0
    for i in range(160):
        o = c
        c = max(1.0, c + r.gauss(0, 1.2) + (0.4 if (i // 40) % 2 else -0.4))
        v.append({"o": o, "h": max(o, c) + r.random(), "l": min(o, c) - r.random(), "c": c, "v": 50 + r.random() * 100})
    for sid in IC.DETECTORES:
        d = IC.desenho(sid, v, "alta")
        if d is None:
            assert sid in ("ind_tendencia",)                                                 # sem LTB formada, não há linha a desenhar
            continue
        assert d["titulo"]
        series = d.get("linhas", []) + (d.get("painel") or {}).get("linhas", [])
        assert series or d.get("niveis") or (d.get("painel") or {}).get("barras"), sid
        for l in series:
            assert l["pts"] and all(-IC.JANELA < o <= 0 for o, _ in l["pts"]), sid
        assert IC.desenho(sid, v[:-1] + [dict(v[-1], c=v[-1]["c"] * 1.01)], "alta") is not None or sid == "ind_tendencia"
    assert IC.desenho("martelo", v) is None                                                  # carta que não é de indicador não desenha nada


def test_gap_que_falhou():
    import indicadores_cartas as IC
    v = [{"o": 100 + i * 0.2, "h": 101 + i * 0.2, "l": 99 + i * 0.2, "c": 100.5 + i * 0.2, "v": 100} for i in range(30)]
    ph = v[-1]["h"]
    falhou = v + [{"o": ph + 1.5, "h": ph + 1.8, "l": ph - 0.8, "c": ph - 0.3, "v": 100}]           # abriu com gap de alta e fechou de volta dentro
    s = SU.detectar("ind_gap", falhou)
    assert s and s["direcao"] == "baixa" and s["stop"] > falhou[-1]["h"] and "gap" in s["motivo"]
    segurou = v + [{"o": ph + 1.5, "h": ph + 3.0, "l": ph + 1.2, "c": ph + 2.8, "v": 100}]        # o gap se sustentou: não é este sinal
    assert SU.detectar("ind_gap", segurou) is None
    sem_gap = v + [{"o": v[-1]["c"], "h": ph + 0.5, "l": ph - 2, "c": ph - 1.5, "v": 100}]
    assert SU.detectar("ind_gap", sem_gap) is None
    d = IC.desenho("ind_gap", falhou)
    assert [n["nome"] for n in d["niveis"]] == ["Fim do gap", "Abertura"] and d["niveis"][0]["preco"] == round(ph, 4)
    assert SU._tipo("ind_gap") == "indicador" and SU.LIGA_SETUP["ind_gap"] == 5


# ====================================================================================== COMBO
def _deck(p, detect, monkeypatch):
    p["setups"]["equip"][A] = ["setup_classico", "ind_ifr"]
    p["setups"]["equip"][B] = []
    monkeypatch.setattr(SU, "detectar", lambda sid, v, *a: detect(sid, len(v)))


def test_combo_duas_cartas_no_mesmo_candle_e_sentido(jogo, monkeypatch):
    p, cen = jogo
    ini = ini_de(p, cen)
    _deck(p, lambda sid, n: {"direcao": "alta", "stop": 1.0, "motivo": sid} if n == ini + 2 else None, monkeypatch)
    assert tick(p, cen, T0 + 2 * 4.0 + 0.2)
    x = p["setups"]["sinais"][0]
    assert x["setup"] == "setup_classico" and x["combo"] == ["ind_ifr"]
    risco = x["preco"] - 1.0
    assert x["alvo"] == pytest.approx(x["preco"] + 3 * risco, abs=1e-3)                   # alvo 3:1 no combo
    ev = SV.visao(p, A, T0 + 9)["evento"]
    assert ev["combo"] == [{"id": "ind_ifr", "nome": SU.info("ind_ifr")["nome"]}]
    assert SV.visao(p, B, T0 + 9)["evento"]["combo"]                                         # o adversário também vê o COMBO
    assert SV.visao(p, A, T0 + 9)["marcas"][0]["combo"] is True


def test_combo_vale_ate_2_candles_depois_e_fura_a_recarga(jogo, monkeypatch):
    p, cen = jogo
    ini = ini_de(p, cen)
    _deck(p, lambda sid, n: {"direcao": "baixa", "stop": 999.0, "motivo": sid}
          if (sid == "ind_ifr" and n == ini + 2) or (sid == "setup_classico" and n == ini + 4) else None, monkeypatch)
    assert tick(p, cen, T0 + 2 * 4.0 + 0.2)                                                  # 1º sinal: IFR, comum
    s = p["setups"]
    assert s["sinais"][0].get("combo") is None
    SV.decidir(p, cen, A, False, None, T0 + 2 * 4.0 + 1)                                   # recusou
    t = T0 + 2 * 4.0 + 1.5                                                                  # o relógio do replay volta a andar
    while not s["sinais"][1:] and t < T0 + 60:
        tick(p, cen, t)
        t += 0.5
    assert s["sinais"][1]["setup"] == "setup_classico" and s["sinais"][1]["combo"] == ["ind_ifr"]   # 2 candles depois, mesmo sentido: COMBO, sem esperar a recarga


def test_sem_combo_em_sentidos_opostos_ou_longe_demais(jogo, monkeypatch):
    p, cen = jogo
    ini = ini_de(p, cen)
    _deck(p, lambda sid, n: ({"direcao": "alta", "stop": 1.0, "motivo": sid} if sid == "setup_classico" else {"direcao": "baixa", "stop": 999.0, "motivo": sid})
          if n == ini + 2 else None, monkeypatch)
    assert tick(p, cen, T0 + 2 * 4.0 + 0.2)
    assert not p["setups"]["sinais"][0].get("combo")
    s = {"vistos": {A: [{"setup": "ind_ifr", "direcao": "alta", "candle": 10}]}}
    assert SV._parceiros(s, A, "setup_classico", "alta", 12) == ["ind_ifr"]
    assert SV._parceiros(s, A, "setup_classico", "alta", 13) == []                           # 3 candles depois: longe demais


# ====================================================================================== bônus de nível das cartas
def _p_bonus(nivel, pnl):
    return ({"setups": {"nivel": {A: {"martelo": nivel}},
                        "sinais": [{"jogador": A, "estado": "aceito", "aid": "setup:1", "setup": "martelo", "direcao": "alta"},
                                   {"jogador": A, "estado": "recusado", "setup": "ind_ifr", "direcao": "alta"}]},
             "acoes": [{"jogador": A, "aid": "setup:1", "n_rev": 5}]},
            [{"p_entrada": 5, "direcao": "alta", "ret": 0.02, "pnl": pnl}, {"p_entrada": 9, "direcao": "alta", "ret": 0.01, "pnl": 50.0}])


def test_bonus_de_nivel_soma_no_lucro_e_tira_do_prejuizo():
    p, ops = _p_bonus(3, 100.0)
    b = SV.bonus_cartas(p, A, ops)
    assert len(b) == 1 and b[0]["setup"] == "martelo" and b[0]["nivel"] == 3 and b[0]["extra"] == 3.0     # só a operação aberta pela carta
    p, ops = _p_bonus(3, -100.0)
    assert SV.bonus_cartas(p, A, ops)[0]["extra"] == 3.0                                     # prejuízo de 100 vira 97
    p, ops = _p_bonus(5, 200.0)
    assert SV.bonus_cartas(p, A, ops)[0]["extra"] == 10.0                                    # nível 5 = 5%
    assert SV.bonus_cartas(p, B, ops) == []                                                  # do outro jogador: nada


def test_bonus_entra_no_placar_e_no_que_vai_para_a_carteira():
    p, ops = _p_bonus(2, 100.0)
    fin = {"pnl": 150.0, "aposta": 1000.0, "pat_ini": 10000.0}
    res = {"pontos": 150.0}
    TB._bonus_das_cartas(p, A, ops, fin, res)
    assert fin["pnl"] == 152.0 and fin["pnl_antes_cartas"] == 150.0 and res["pontos"] == 152.0
    assert fin["pct_aposta"] == 15.2 and fin["bonus_cartas"][0]["extra"] == 2.0


def test_nivel_das_cartas_fica_congelado_no_comeco():
    s = SV.iniciar([A, B], {A: ["martelo", "ind_ifr"], B: []}, {A: {"martelo": 4, "ind_ifr": 99}})
    assert s["nivel"] == {A: {"martelo": 4, "ind_ifr": SU.NIVEL_MAX}, B: {}}
    assert SV.iniciar([A], {A: ["martelo"]})["nivel"] == {A: {"martelo": 1}}                # sem nível informado: 1


def test_api_bau_da_ts_e_item_de_avatar_sem_dar_tc(cli, monkeypatch, so_estrela_no_bronze):
    import test_api as T
    T._cartas_teste()
    cli.post("/ticker/tutorial/bau")
    antes = cli.get("/loja").json().get("saldo")
    r = cli.post("/loja/bau").json()
    assert r.get("ts", 0) > 0 and r.get("valor", 0) == 0
    assert r.get("avatar") is None or r["avatar"]["nome"]
    assert cli.get("/loja").json().get("saldo") == antes                                               # TC não muda
    de_novo = cli.post("/loja/bau").json()
    assert "avatar" not in de_novo
