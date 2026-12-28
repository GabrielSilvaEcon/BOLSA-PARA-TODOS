"""Guerra de Clãs ao vivo: calendário de 48 h, ordens com preço do servidor, banca igual, placar, prêmio fixo idempotente."""
from datetime import datetime, timedelta, timezone

import pytest

import banco
import clan_base as R
import clan_guerra_viva as GV
import mercado_jogo as MJ
import clan_servico as S
from test_clan_servico import DIA, T0, U, db, entrar, fundar  # noqa: F401

SAB = datetime(2026, 3, 7, 3, tzinfo=timezone.utc)                    # sábado 00:00 em Brasília
DOM = SAB + timedelta(hours=24)
FIM = SAB + timedelta(hours=48)
APOS = FIM + timedelta(hours=2)
SORTEAR = GV._sortear
PRECO = {"NVRM": 100_000.0, "TRVU": 4_000.0, "KZUL": 200.0, "ZMBC": 600.0, "LMBV": 2.0, "PXLU": 0.2}


@pytest.fixture(autouse=True)
def precos(monkeypatch):
    px = dict(PRECO)
    monkeypatch.setattr(GV, "precos_agora", lambda moedas, cfg=None: {m: px[m] for m in moedas})
    monkeypatch.setattr(GV, "_sortear", lambda moedas: "NVRM")
    monkeypatch.setattr(GV, "preco_no_fim", lambda m, fim: px[m])
    GV._memo.clear()
    yield px
    GV._memo.clear()


def dois_clas():
    a = fundar("u00@x", "ca", dados={"nome": "Alpha Clã", "sigla": "ALP"})
    b = fundar("u10@x", "cb", dados={"nome": "Beta Clã", "sigla": "BET"})
    for i in (1, 2, 3):
        entrar(a, U[i])
        entrar(b, U[10 + i])
    return a, b


def caixa(e):
    return round(R.caixa_virtual(e) * 100)


# ------------------------------------------------------------------ calendário
def test_guerra_comeca_no_sabado_e_dura_48_horas():
    assert GV.janela(SAB - timedelta(minutes=1))["estado"] == "encerrada" and GV.janela(SAB - timedelta(minutes=1))["id"] == "gv20260228"
    j = GV.janela(SAB)
    assert j["estado"] == "ao_vivo" and j["id"] == "gv20260307" and j["fim"] - j["inicio"] == timedelta(hours=48)
    assert GV.janela(FIM - timedelta(minutes=1))["estado"] == "ao_vivo"
    assert GV.janela(FIM)["estado"] == "encerrada" and GV.janela(FIM)["proxima"] == SAB + timedelta(days=7)


# ------------------------------------------------------------------ ordens
def test_compra_lucra_com_a_alta_e_venda_lucra_com_a_queda(db, precos):
    a, _ = dois_clas()
    GV.abrir(a, "u00@x", "NVRM", "compra", 100_000, "k-compra-1", SAB)
    GV.abrir(a, "u01@x", "NVRM", "venda", 100_000, "k-venda-0001", SAB)
    precos["NVRM"] = 90_000.0                                               # -10%: quem vendeu ganha e quem comprou perde
    assert [GV.estado(a, e, DOM)["eu"]["posicoes"][0]["pnl"] for e in ("u00@x", "u01@x")] == [-10_000, 10_000]
    GV.abrir(a, "u00@x", "NVRM", "compra", 100_000, "k-compra-2", SAB)
    precos["NVRM"] = 99_000.0                                               # +10% desde a segunda compra
    e = GV.estado(a, "u00@x", DOM)
    assert [p["pnl"] for p in e["eu"]["posicoes"]] == [9_000] and e["eu"]["posicoes"][0]["preco"] == pytest.approx(200_000 / (1 / .9 + 1) , rel=1e-9)   # as duas compras viram uma, com preço médio
    custo = 2 * 100                                                        # 0,1% de cada abertura
    assert e["eu"]["patrimonio"] == 1_000_000 - custo + 9_000
    for p in e["eu"]["posicoes"]:
        GV.fechar(a, "u00@x", p["id"], DOM)
    e = GV.estado(a, "u00@x", DOM)
    assert e["eu"]["posicoes"] == [] and e["eu"]["caixa"] == 1_000_000 + 9_000 - 200 - 209                         # fecha com custo sobre o valor devolvido


def test_prejuizo_nunca_passa_do_valor_da_posicao(db, precos):
    a, _ = dois_clas()
    GV.abrir(a, "u00@x", "NVRM", "venda", 200_000, "k-short-0001", SAB)
    precos["NVRM"] = 450_000.0                                                  # sobe 350%: venda a descoberto perderia mais que a posição
    e = GV.estado(a, "u00@x", DOM)
    assert e["eu"]["posicoes"][0]["pnl"] == -200_000


def test_banca_e_limites_sao_do_servidor(db):
    a, _ = dois_clas()
    with pytest.raises(R.ErroCla, match="mínima"):
        GV.abrir(a, "u00@x", "NVRM", "compra", 5_000, "k-minimo-001", SAB)
    with pytest.raises(R.ErroCla, match="insuficiente"):
        GV.abrir(a, "u00@x", "NVRM", "compra", 1_000_001, "k-grande-001", SAB)
    with pytest.raises(R.ErroCla, match="só se opera Nuvorim"):
        GV.abrir(a, "u00@x", "TRVU", "compra", 10_000, "k-moeda-001", SAB)
    with pytest.raises(R.ErroCla, match="comprar ou vender"):
        GV.abrir(a, "u00@x", "NVRM", "alavancado", 10_000, "k-lado-0001", SAB)


def test_ordem_contraria_reduz_ou_zera_e_nunca_vira_a_mao(db, precos):
    a, _ = dois_clas()
    GV.abrir(a, "u00@x", "NVRM", "compra", 400_000, "k-reduz-0001", SAB)
    precos["NVRM"] = 110_000.0
    r = GV.abrir(a, "u00@x", "NVRM", "venda", 110_000, "k-reduz-0002", SAB)           # vende 1 das 4 unidades: +10% sobre T$ 1.000
    assert r["pnl"] == 10_000 and r["posicao"]["valor"] == 300_000
    assert GV.abrir(a, "u00@x", "NVRM", "venda", 110_000, "k-reduz-0002", SAB).get("repetido")
    e = GV.estado(a, "u00@x", SAB)["eu"]
    assert e["caixa"] == 1_000_000 - 400_000 - 400 + 110_000 - 110 and e["ops"] == 1 and e["n_fechadas"] == 1
    r = GV.abrir(a, "u00@x", "NVRM", "venda", 900_000, "k-reduz-0003", SAB)           # maior que a posição: só zera
    e = GV.estado(a, "u00@x", SAB)["eu"]
    assert r["pnl"] == 30_000 and e["posicoes"] == [] and e["n_fechadas"] == 2 and e["fechadas"][-1]["preco"] == 100_000.0


def test_posicoes_separadas_de_antes_viram_uma_so_e_zerar_fecha_tudo(db, precos):
    a, _ = dois_clas()
    GV.abrir(a, "u00@x", "NVRM", "compra", 100_000, "k-velha-0001", SAB)
    c = banco.sis_estado_ler("u00@x", GV.CH_ESTADO)
    p = {k: v for k, v in c["pos"][0].items() if k != "visto"}
    c["pos"] = [p, {**p, "id": "b", "valor": 300_000}, {**p, "id": "c", "lado": "venda"}]
    c.pop("n_fechadas", None)
    banco.sis_estado_gravar("u00@x", GV.CH_ESTADO, c)
    assert [(x["lado"], x["valor"]) for x in GV.estado(a, "u00@x", SAB)["eu"]["posicoes"]] == [("compra", 400_000), ("venda", 100_000)]
    GV.fechar(a, "u00@x", "tudo", SAB)
    assert GV.estado(a, "u00@x", SAB)["eu"]["posicoes"] == [] and GV.fechar(a, "u00@x", "tudo", SAB).get("repetido")


def test_o_toque_acha_o_primeiro_segundo_certo(db):
    de = int(SAB.timestamp()) + 1234
    p0 = MJ.preco("NVRM", de)
    seg = [(t, MJ.preco("NVRM", t)) for t in range(de + 1, de + 3 * 3600 + 500)]
    for f in (.001, .003, .006, .5):
        cima, baixo = p0 * (1 + f), p0 * (1 - f)
        certo = next(((t, p >= cima) for t, p in seg if p >= cima or p <= baixo), None)
        assert MJ.toque("NVRM", de, seg[-1][0], cima, baixo) == certo
        if certo:
            assert MJ.toque("NVRM", de, certo[0] - 1, cima, baixo) is None
    assert MJ.toque("NVRM", de, de, p0, p0) is None


def test_stop_e_alvo_valem_com_o_app_fechado_e_ate_o_fim_da_guerra(db, precos, monkeypatch):
    a, b = dois_clas()
    for e, cid, k in (("u00@x", a, "k-prot-00001"), ("u10@x", b, "k-prot-00002")):
        GV.abrir(cid, e, "NVRM", "compra", 500_000, k, SAB)
    for dados, erro in (({"stop": 100_001.0}, "O stop fica abaixo"), ({"alvo": 99_000.0}, "O alvo fica acima"), ({"stop": 0.0}, "O stop fica abaixo")):
        with pytest.raises(R.ErroCla, match=erro):
            GV.proteger(a, "u00@x", agora=SAB, **dados)
    with pytest.raises(R.ErroCla, match="não encontrada"):
        GV.proteger(a, "u01@x", 1.0, agora=SAB)
    vistos = []
    toca = int((SAB + timedelta(hours=5)).timestamp())
    monkeypatch.setattr(MJ, "toque", lambda m, de, ate, cima, baixo: vistos.append((de, ate, cima, baixo)) or ((toca, False) if de < toca <= ate else None))
    assert GV.proteger(a, "u00@x", 98_000.0, 120_000.0, SAB)["posicao"]["stop"] == 98_000.0
    assert GV.estado(a, "u00@x", SAB + timedelta(hours=4))["eu"]["posicoes"][0]["alvo"] == 120_000.0
    precos["NVRM"] = 130_000.0                                                # depois do stop o preço sobe: já não vale para quem saiu
    e = GV.estado(a, "u00@x", DOM)["eu"]
    assert e["posicoes"] == [] and e["fechadas"][-1]["motivo"] == "stop" and e["fechadas"][-1]["pnl"] == -10_000 and e["fechadas"][-1]["em"].startswith("2026-03-07T08:00:00")
    assert vistos[-1][2:] == (120_000.0, 98_000.0)
    vistos.clear()
    r = GV.apurar(None, APOS + timedelta(hours=9))
    assert [x["clan_id"] for x in r["clas"]] == [b, a] and r["clas"][1]["lucro"] == -10_000 - 500 - 490
    assert max(v[1] for v in vistos) == int(FIM.timestamp())                   # o preço de depois do fim não fecha nada


def test_grafico_traz_300_candles_com_volume_e_as_zonas(db, monkeypatch):
    # mercado e hora fixos: cerca de 1 gráfico em 200 não tem nível tocado vezes bastantes para virar zona, e aí o certo é não desenhar nenhuma
    monkeypatch.setattr(MJ, "_segredo", lambda: "mercado-fixo-do-teste")
    monkeypatch.setattr(GV.time, "time", lambda: 1_798_000_000.0)
    v = GV.grafico("NVRM", "15m", 300)
    assert len(v) == 300 and v[0]["v"] > 0 and len(GV.grafico("NVRM", "15m", 2)) == 2
    assert set(GV.suportes_resistencias(v)) == {"suportes", "resistencias"} and any(GV.suportes_resistencias(v).values())


def test_nao_ha_limite_de_operacoes(db):
    a, _ = dois_clas()
    for i in range(40):
        p = GV.abrir(a, "u00@x", "NVRM", "compra", 10_000, f"k-op-{i:05d}", SAB)["posicao"]
        GV.fechar(a, "u00@x", p["id"], SAB)
    assert GV.estado(a, "u00@x", SAB)["eu"]["ops"] == 40


def test_repetir_a_mesma_chave_nao_abre_duas_vezes_e_fechar_duas_vezes_e_seguro(db):
    a, _ = dois_clas()
    r1 = GV.abrir(a, "u00@x", "NVRM", "compra", 50_000, "k-dup-00001", SAB)
    assert GV.abrir(a, "u00@x", "NVRM", "compra", 50_000, "k-dup-00001", SAB).get("repetido")
    e = GV.estado(a, "u00@x", SAB)
    assert len(e["eu"]["posicoes"]) == 1 and e["eu"]["ops"] == 1
    GV.fechar(a, "u00@x", r1["posicao"]["id"], SAB)
    assert GV.fechar(a, "u00@x", r1["posicao"]["id"], SAB).get("repetido")


def test_so_vale_durante_a_guerra_e_so_para_membro(db):
    a, _ = dois_clas()
    with pytest.raises(R.ErroCla, match="em andamento"):
        GV.abrir(a, "u00@x", "NVRM", "compra", 10_000, "k-fora-0001", FIM + timedelta(minutes=1))
    with pytest.raises(R.ErroCla, match="em andamento"):
        GV.abrir(a, "u00@x", "NVRM", "compra", 10_000, "k-fora-0002", SAB - timedelta(hours=1))
    with pytest.raises(R.ErroCla, match="não é membro"):
        GV.abrir(a, "u05@x", "NVRM", "compra", 10_000, "k-intruso-01", SAB)


def test_nao_mexe_na_carteira_do_jogador(db, precos):
    a, _ = dois_clas()
    antes = caixa("u01@x")
    p = GV.abrir(a, "u01@x", "NVRM", "compra", 500_000, "k-carteira-1", SAB)["posicao"]
    precos["NVRM"] = 120_000.0
    GV.fechar(a, "u01@x", p["id"], DOM)
    assert caixa("u01@x") == antes                                         # a banca da guerra é separada da Carteira


def test_quem_troca_de_cla_no_meio_nao_joga_por_outro(db):
    a, b = dois_clas()
    GV.abrir(a, "u01@x", "NVRM", "compra", 10_000, "k-troca-0001", SAB)
    S.sair(a, "u01@x", DOM)
    entrar(b, "u01@x", quando=DOM)
    with pytest.raises(R.ErroCla, match="outro clã"):
        GV.abrir(b, "u01@x", "NVRM", "compra", 10_000, "k-troca-0002", DOM)


# ------------------------------------------------------------------ ativo sorteado
def test_cada_guerra_sorteia_um_ativo_so_igual_para_todos_e_ele_nao_muda(db, monkeypatch):
    a, b = dois_clas()
    fila, sorteios = ["KZUL", "LMBV", "PXLU"], []
    monkeypatch.setattr(GV, "_sortear", lambda moedas: (sorteios.append(list(moedas)), fila[len(sorteios) - 1])[1])
    assert GV.estado(a, "u00@x", SAB)["regras"]["moedas"] == [{"simbolo": "KZUL", "nome": "Kazuleta"}]
    GV._memo.clear()                                                       # servidor reiniciado no meio da guerra
    assert GV.estado(b, "u10@x", DOM)["regras"]["moedas"][0]["simbolo"] == "KZUL"
    assert list(GV.estado(a, "u00@x", DOM)["precos"]) == ["KZUL"]
    with pytest.raises(R.ErroCla, match="só se opera Kazuleta"):
        GV.abrir(a, "u00@x", "NVRM", "compra", 10_000, "k-outro-0001", DOM)
    assert GV.apurar(None, APOS)["ativo"] == "KZUL" and len(sorteios) == 1
    assert GV.estado(a, "u00@x", SAB + timedelta(days=7))["regras"]["moedas"][0]["simbolo"] == "LMBV"      # guerra nova, sorteio novo
    assert sorteios == [list(MJ.MOEDAS)] * 2


def test_o_sorteio_de_verdade_cobre_todas_as_moedas():
    todas = list(MJ.MOEDAS)
    assert {SORTEAR(todas) for _ in range(500)} == set(todas)


# ------------------------------------------------------------------ placar e prêmio
def jogar(cid, emails, ganho_pct, precos):
    """Cada jogador compra NVRM com 100% da banca (menos custo); o retorno final vem do preço de fechamento."""
    for i, e in enumerate(emails):
        GV.abrir(cid, e, "NVRM", "compra", 900_000, f"k-{cid[:4]}-{i}-0001", SAB)


def test_vence_o_cla_que_mais_lucra_e_o_premio_fixo_e_dividido_e_pago_uma_vez(db, precos):
    a, b = dois_clas()
    ea, eb = ["u00@x", "u01@x", "u02@x"], ["u10@x", "u11@x", "u12@x"]
    for i, e in enumerate(ea):
        GV.abrir(a, e, "NVRM", "compra", 900_000, f"k-a-{i}-00001", SAB)       # alta: lucram
    for i, e in enumerate(eb):
        GV.abrir(b, e, "NVRM", "venda", 900_000, f"k-b-{i}-00001", SAB)        # venda: perdem com a alta
    precos["NVRM"] = 105_000.0
    antes = {e: caixa(e) for e in ea + eb}
    r = GV.apurar(None, APOS)
    assert r["vencedor"] == a and [x["clan_id"] for x in r["clas"]] == [a, b] and r["clas"][0]["lucro"] > 0 > r["clas"][1]["lucro"]
    for e in ea:
        assert caixa(e) == antes[e] + 500_000 // 3                         # prêmio fixo dividido igualmente entre quem jogou
    for e in eb:
        assert caixa(e) == antes[e]
    pontos_a, pontos_b = S.cla(a)["pontos_guerra"], S.cla(b)["pontos_guerra"]
    assert (pontos_a, pontos_b) == (30, 10)
    GV.apurar(None, APOS + timedelta(hours=5))                             # de novo: nada é pago nem somado outra vez
    assert {e: caixa(e) for e in ea + eb} == {e: antes[e] + (500_000 // 3 if e in ea else 0) for e in ea + eb}
    assert (S.cla(a)["pontos_guerra"], S.cla(b)["pontos_guerra"]) == (30, 10)


def test_posicao_aberta_fecha_sozinha_no_preco_do_fim(db, precos):
    a, _ = dois_clas()
    for i, e in enumerate(["u00@x", "u01@x", "u02@x"]):
        GV.abrir(a, e, "NVRM", "compra", 500_000, f"k-aberta-{i}-01", SAB)
    precos["NVRM"] = 110_000.0                                                # +10% no preço final
    r = GV.apurar(None, APOS)
    assert r["clas"][0]["lucro"] == 3 * (50_000 - 500)      # cada um: 500k * 10% = 50k, menos o custo de 0,1% da abertura


def test_cla_com_um_so_jogador_ja_vale_e_pode_vencer(db, precos):
    a, b = dois_clas()
    GV.abrir(a, "u01@x", "NVRM", "compra", 900_000, "k-so-um-0001", SAB)
    precos["NVRM"] = 150_000.0
    r = GV.apurar(None, APOS)
    assert r["vencedor"] == a and r["clas"][0]["qualificado"] is True and r["clas"][0]["jogadores"] == 1
    assert caixa("u01@x") == caixa("u02@x") + 500_000                   # único jogador leva o prêmio inteiro


def test_cla_abaixo_do_minimo_configurado_nao_vence(db, precos):
    banco.cfg_gravar("clan_guerra_viva", {"min_jogadores": 3})
    a, b = dois_clas()
    GV.abrir(a, "u01@x", "NVRM", "compra", 900_000, "k-so-um-0001", SAB)
    precos["NVRM"] = 150_000.0
    r = GV.apurar(None, APOS)
    assert r["vencedor"] is None and caixa("u01@x") == caixa("u02@x") and S.cla(a)["pontos_guerra"] == 0


def test_vence_quem_lucra_mais_no_total_e_nao_quem_tem_a_maior_media(db, precos):
    """Decisão do dono: conta o T$ somado do clã. Dois ganhando 4,5% somam mais do que um só ganhando 6%."""
    a, b = dois_clas()
    GV.abrir(a, "u00@x", "NVRM", "compra", 900_000, "k-a-0-00001", SAB)
    GV.abrir(a, "u01@x", "NVRM", "compra", 900_000, "k-a-1-00001", SAB)
    GV.abrir(b, "u10@x", "NVRM", "compra", 990_000, "k-b-0-00001", SAB)
    precos["NVRM"] = 105_000.0
    r = GV.apurar(None, APOS)
    assert r["vencedor"] == a and [x["lucro"] for x in r["clas"]] == [2 * (45_000 - 900), 49_500 - 990]


def test_se_todos_perdem_vence_quem_perdeu_menos(db, precos):
    a, b = dois_clas()
    GV.abrir(a, "u00@x", "NVRM", "compra", 900_000, "k-a-0-00001", SAB)
    GV.abrir(a, "u01@x", "NVRM", "compra", 100_000, "k-a-1-00001", SAB)
    GV.abrir(b, "u10@x", "NVRM", "compra", 800_000, "k-b-0-00001", SAB)
    precos["NVRM"] = 95_000.0
    r = GV.apurar(None, APOS)
    assert r["vencedor"] == b and 0 > r["clas"][0]["lucro"] > r["clas"][1]["lucro"]


def test_ranking_dos_clas_soma_o_lucro_de_todas_as_guerras_uma_vez_por_guerra(db, precos, monkeypatch):
    a, b = dois_clas()
    monkeypatch.setattr(GV, "janela", lambda agora=None, cfg=None, _j=GV.janela: _j(agora or DOM, cfg))
    assert GV.ranking_lucro("u00@x")["linhas"] == [] and GV.ranking_lucro("u00@x")["eu"]["pos"] is None      # ninguém terminou uma guerra
    GV.abrir(a, "u00@x", "NVRM", "compra", 500_000, "k-lucro-0001", SAB)
    GV.abrir(a, "u01@x", "NVRM", "compra", 100_000, "k-lucro-0002", SAB)
    GV.abrir(b, "u10@x", "NVRM", "venda", 500_000, "k-lucro-0003", SAB)
    precos["NVRM"] = 110_000.0                                                # +10%
    GV.apurar(None, APOS)
    GV.apurar(None, APOS + timedelta(hours=3))                               # de novo: não soma outra vez
    r = GV.ranking_lucro("u10@x")
    # 10% de 5.000 e de 1.000, menos 0,1% de custo de cada abertura
    assert [(x["id"], x["pos"], x["valor"], x["guerras"], x["vitorias"]) for x in r["linhas"]] == [(a, 1, 594.0, 1, 1), (b, 2, -505.0, 1, 0)]
    assert r["eu"]["id"] == b and r["eu"]["pos"] == 2 and r["total"] == 2
    # guerra seguinte: o B lucra mais do que perdeu e passa na frente
    s = timedelta(days=7)
    precos["NVRM"] = 100_000.0
    GV.abrir(b, "u10@x", "NVRM", "venda", 900_000, "k-lucro-0004", SAB + s)
    GV.abrir(b, "u11@x", "NVRM", "venda", 900_000, "k-lucro-0005", SAB + s)
    precos["NVRM"] = 90_000.0
    GV.apurar(None, APOS + s)
    r = GV.ranking_lucro("ninguem@x")
    assert [(x["id"], x["valor"], x["guerras"], x["vitorias"]) for x in r["linhas"]] == [(b, 1277.0, 2, 1), (a, 594.0, 1, 1)]
    assert r["eu"] is None and not any("@" in str(v) for x in r["linhas"] for v in x.values())


def test_apurar_antes_do_fim_nao_faz_nada(db):
    dois_clas()
    assert GV.apurar(None, DOM) is None


def test_tela_traz_o_que_o_app_le(db):
    a, _ = dois_clas()
    GV.abrir(a, "u00@x", "NVRM", "compra", 50_000, "k-tela-00001", SAB)
    e = GV.estado(a, "u00@x", DOM)
    assert {"guerra", "regras", "precos", "eu", "ranking", "meu_cla", "resultado", "ativa"} <= set(e)
    assert {"banca", "premio", "moedas", "min_ordem"} <= set(e["regras"])
    assert {"caixa", "patrimonio", "retorno_pct", "posicoes", "ops"} <= set(e["eu"])
    assert e["guerra"]["estado"] == "ao_vivo" and e["eu"]["posicoes"][0]["moeda"] == "NVRM"
    assert {"brasao", "nome", "jogadores", "lucro", "qualificado", "posicao"} <= set(e["ranking"][0])
    assert e["meu_cla"]["membros"][0]["email"] == "u00@x" and {"nome", "ops", "retorno_pct", "lucro"} <= set(e["meu_cla"]["membros"][0])   # o app acha o rosto pelo e-mail
    ap = GV.estado(a, "u00@x", APOS)
    assert ap["guerra"]["estado"] == "encerrada" and ap["resultado"]["guerra"] == "gv20260307"


def test_depois_do_fim_a_tela_traz_o_retorno_final_o_premio_recebido_e_os_pontos(db, precos):
    a, b = dois_clas()
    GV.abrir(a, "u00@x", "NVRM", "compra", 500_000, "k-fim-00001", SAB)
    GV.abrir(a, "u01@x", "NVRM", "compra", 100_000, "k-fim-00002", SAB)
    GV.abrir(b, "u10@x", "NVRM", "venda", 500_000, "k-fim-00003", SAB)
    precos["NVRM"] = 110_000.0                                                # +10% no fechamento
    GV.apurar(None, APOS)
    precos["NVRM"] = 50_000.0                                                 # o preço de depois não muda mais nada
    e = GV.estado(a, "u00@x", APOS + timedelta(hours=9))
    assert e["precos"] is None and e["eu"]["retorno_pct"] == pytest.approx(4.95, abs=0.01) and e["eu"]["premio"] == 250_000
    assert [(m["email"], m["retorno_pct"]) for m in e["meu_cla"]["membros"]] == [("u00@x", 4.95), ("u01@x", 0.99)]
    assert e["meu_cla"]["pontos"] == 30 and e["meu_cla"]["posicao"] == 1
    assert GV.estado(a, "u02@x", APOS)["eu"]["premio"] == 0                  # do clã vencedor, mas não operou
    p = GV.estado(b, "u10@x", APOS)
    assert p["eu"]["premio"] == 0 and p["eu"]["retorno_pct"] < 0 and p["meu_cla"]["pontos"] == 10 and p["meu_cla"]["posicao"] == 2


def test_cla_fora_dos_vinte_primeiros_ve_a_propria_colocacao(db, monkeypatch):
    a, _ = dois_clas()
    linha = {"nome": "X", "sigla": "X", "brasao": "", "jogadores": 1, "qualificado": True, "lucro": 100}
    monkeypatch.setattr(GV, "tabela_ao_vivo", lambda gid, cfg: [{**linha, "clan_id": f"z{i}", "posicao": i} for i in range(1, 31)] + [{**linha, "clan_id": a, "posicao": 31}])
    e = GV.estado(a, "u00@x", DOM)
    assert [x["posicao"] for x in e["ranking"]] == [*range(1, 21), 31] and e["meu_cla"]["posicao"] == 31


# ------------------------------------------------------------------ API
def test_rotas_da_api(db, monkeypatch):
    from test_clan_api import como
    import api.main as API
    a, b = dois_clas()
    monkeypatch.setattr(GV, "janela", lambda agora=None, cfg=None: {"id": "gv20260307", "inicio": SAB, "fim": FIM, "proxima": SAB + timedelta(days=7), "estado": "ao_vivo"})
    monkeypatch.setattr(GV, "grafico", lambda m, i="15m", n=96: [{"t": 1, "a": 1.0, "max": 2.0, "min": 0.5, "f": 1.5}])
    try:
        c = como("u00@x")
        assert c.get(f"/clas/{a}/guerra-viva").json()["guerra"]["estado"] == "ao_vivo"
        r = c.post(f"/clas/{a}/guerra-viva/abrir", json={"chave": "api-ordem-001", "moeda": "nvrm", "lado": "compra", "valor": 50_000}).json()
        assert r["ok"] and r["posicao"]["moeda"] == "NVRM"
        assert c.post(f"/clas/{a}/guerra-viva/abrir", json={"chave": "x", "moeda": "NVRM", "lado": "compra", "valor": 50_000}).status_code == 400
        assert c.post(f"/clas/{b}/guerra-viva/abrir", json={"chave": "api-ordem-002", "moeda": "NVRM", "lado": "compra", "valor": 50_000}).status_code == 400   # clã alheio
        assert c.get(f"/clas/{a}/guerra-viva/grafico/NVRM").json()["velas"][0]["f"] == 1.5
        assert "sr" in c.get(f"/clas/{a}/guerra-viva/grafico/NVRM?n=300").json()
        assert c.post(f"/clas/{a}/guerra-viva/protecao", json={"stop": 90_000}).json()["posicao"]["stop"] == 90_000
        assert c.post(f"/clas/{a}/guerra-viva/protecao", json={"alvo": 90_000}).status_code == 400
        assert c.post(f"/clas/{a}/guerra-viva/fechar", json={"posicao_id": r["posicao"]["id"]}).json()["ok"]
    finally:
        API.app.dependency_overrides.clear()
