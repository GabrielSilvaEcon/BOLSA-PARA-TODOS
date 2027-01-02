"""Partida corrida do Trade Battle no motor: uma rodada longa, quantidade livre, capital de 5% do caixa, ativo oculto até o fim."""
import pytest

import trader_battle as TB
import trader_dados as TD
import trader_leitura as TL


def partida(formato="rapida", cap=10_000.0, pat=500_000.0):
    cen = TD.demo_corrida(formato, 11)
    sp = TB.CORRIDAS[formato]
    p = TB.nova_partida(cen, sp["tf"], ["eu@x.com"], 1000.0, apostas={"eu@x.com": {"stake": cap, "pat": pat}}, corrida=formato)
    return p, cen


def test_tres_duracoes_com_os_tempos_graficos_pedidos_e_historico_3x():
    assert {f: s["tf"] for f, s in TB.CORRIDAS.items()} == {"rapida": "15m", "intermediaria": "1h", "longa": "1d"}
    assert {f: s["sub"] for f, s in TB.CORRIDAS.items()} == {"rapida": "5m", "intermediaria": "5m", "longa": "1h"}
    assert all(s["n_analise"] >= 300 for s in TB.CORRIDAS.values())          # 3x o histórico de antes (100 a 120 candles)
    for f in TB.CORRIDAS:
        p, cen = partida(f)
        cfg = TB.cfg_de(p)
        assert cfg["rodadas"] == 1 and cfg["qtd"] and cfg["n_velas"] == TB.CORRIDAS[f]["n_replay"] and cfg["n_replay"] == len(cen["grupo"])
        assert cfg["t_replay_s"] == TB.CORRIDAS[f]["n_replay"] * TB.SEG_POR_CANDLE


def test_partida_inteira_com_quantidade_e_resultado_em_dinheiro():
    p, cen = partida()
    TB.salvar_estrategia(p, "eu@x.com", {"direcao": "alta", "tipo": "continuacao", "confianca": 3}, None, 0, 1002.0)
    TB.iniciar_replay(p, "eu@x.com", 1002.0)
    t = 1002.0 + 2 * TB.SEG_POR_CANDLE + 0.1                                    # 2 candles revelados
    TB.registrar_acao(p, cen, "eu@x.com", {"aid": "a1", "tipo": "mercado", "direcao": "alta", "q": 100}, t)
    TB.registrar_acao(p, cen, "eu@x.com", {"aid": "a2", "tipo": "mercado", "direcao": "alta", "q": 10_000}, t)      # pediu demais: entra com o que cabe
    v = TB.visao(p, cen, t + 3 * TB.SEG_POR_CANDLE, "eu@x.com")
    assert v["mesa"]["qtd"] and 100 < v["mesa"]["posicao"]["q"] < 10_100 and v["oculto"] and v["ticker"] == "Ativo oculto"
    fim = 1002.0 + TB.cfg_de(p)["t_replay_s"] + 1
    TB.avancar(p, fim, TD.por_id([cen]))
    assert p["fase"] == "resultado"
    res = p["resultados"]["1:eu@x.com"]
    assert res["qtd"] and res["fin"]["n_ops"] == 1 and res["fin"]["aposta"] == 10_000.0
    TB.proxima_rodada(p, fim + 1)
    assert p["fase"] == "fim"
    vf = TB.visao(p, cen, fim + 2, "eu@x.com")
    assert not vf["oculto"] and vf["revelado"]["ticker"] == "DEMO3" and vf["revelado"]["demo"]


def test_partidas_antigas_continuam_com_a_aposta_fixa():
    cen = TD.demo_cenario("15m", 3, b24=True)
    p = TB.nova_partida(cen, "15m", ["eu@x.com"], 1000.0, formato="rapida")
    assert not TB.qtd_de(p) and TB.cfg_de(p)["rodadas"] == 3


def test_cenario_de_outra_duracao_e_recusado():
    cen = TD.demo_corrida("longa", 1)
    with pytest.raises(TB.ErroTrader):
        TB.nova_partida(cen, "5m", ["eu@x.com"], 0.0, corrida="rapida")


def test_sala_online_corrida_capital_5_por_cento_do_saldo_do_trade(monkeypatch):
    import trader_online_dados as OL
    from test_trader_mesa import EMAILS, TS, _contas, banco_isolado, livro
    monkeypatch.setattr(TD, "escolher_corrida", lambda f, s, banco=None, permitir_demo=False: TD.demo_corrida(f, s))
    with banco_isolado():
        _contas()
        with livro(pat=300_000.0, caixa=200_000.0) as lanc:
            r = OL.criar_sala(EMAILS[0], "15m", TS, corrida="rapida")
            OL.entrar_na_sala(EMAILS[1], r["codigo"], TS + 1)
            OL.iniciar(r["id"], EMAILS[0], TS + 2)
            v = OL.ler(r["id"], EMAILS[0], TS + 3)["v"]
            assert (v["motor"], v["formato"], v["rodadas"], v["tf"]) == (2, "rapida", 1, "15m") and v["ticker"] == "Ativo oculto"
            d = OL._row(r["id"])["dados"]
            assert d["p"]["stakes"]["1:" + EMAILS[0]]["stake"] == 500.0            # 5% do saldo do Trade (T$ 10.000 no começo), não da Carteira
    with banco_isolado():
        _contas()
        with livro(pat=300_000.0, caixa=1_000.0):
            OL.criar_sala(EMAILS[0], "15m", TS, corrida="rapida")         # Carteira sem caixa: joga igual, o Trade tem saldo próprio


def test_resultado_da_partida_vira_um_lancamento_na_carteira():
    import trader_carteira as TCA
    from test_trader_mesa import livro
    p, cen = partida()
    p["apostas"] = {"eu@x.com": {"stake": 10_000.0, "pat": 500_000.0, "conta": "c1"}}
    TB.salvar_estrategia(p, "eu@x.com", {"direcao": "alta", "tipo": "continuacao", "confianca": 3}, None, 0, 1002.0)
    TB.iniciar_replay(p, "eu@x.com", 1002.0)
    TB.registrar_acao(p, cen, "eu@x.com", {"aid": "a1", "tipo": "mercado", "direcao": "alta", "q": 200}, 1002.0 + 0.1)
    TB.avancar(p, 1002.0 + TB.cfg_de(p)["t_replay_s"] + 1, TD.por_id([cen]))
    pnl = p["resultados"]["1:eu@x.com"]["fin"]["pnl"]
    with livro() as lanc:
        assert TCA.liquidar(p) == (1 if pnl else 0)
        assert TCA.liquidar(p) == 0                                              # nunca lança duas vezes
        if pnl:
            (chave, l), = lanc.items()
            assert chave == f"trader:{p['id']}:1:eu@x.com" and l["valor"] == pnl and "partida" in l["desc"]


def _fim_com(trades_fn, est=None):
    p, cen = partida()
    TB.salvar_estrategia(p, "eu@x.com", est or {"direcao": "alta", "tipo": "continuacao", "confianca": 5}, None, 0, 1002.0)
    TB.iniciar_replay(p, "eu@x.com", 1002.0)
    trades_fn(p, cen)
    TB.avancar(p, 1002.0 + TB.cfg_de(p)["t_replay_s"] + 1, TD.por_id([cen]))
    return p["resultados"]["1:eu@x.com"]


def test_placar_da_partida_e_o_lucro_com_o_bonus_das_linhas():
    r = _fim_com(lambda p, cen: TB.registrar_acao(p, cen, "eu@x.com", {"aid": "a", "tipo": "mercado", "direcao": "alta", "q": 200}, 1002.1))
    b = 5.0 if r["bonus"]["direcao_ok"] else 0.0                                        # sem linhas: só o bônus da direção certa
    assert r["pontos"] == round(r["fin"]["pnl"] + r["reta_final"]["pnl"], 2) and r["fin"]["bonus_pct"] == b and r["fin"]["pnl"] == TL.aplicar_bonus(r["fin"]["pnl_bruto"], b, r["bonus"]["alivio_pct"])
    assert 0 <= r["qualidade_nota"] <= 100


def test_fim_da_partida_manda_o_lucro_real_separado_dos_pontos_dobrados():
    p = {"cfg": {"rodadas": 1, "qtd": True}, "jogadores": ["a", "b"], "pontos": {"a": 9.4, "b": 3.4}, "motor": TB.MOTOR_MESA, "multi": True,
         "resultados": {"1:a": {"fin": {"pnl": 4.72}, "pontos": 9.4}, "1:b": {"fin": None, "pontos": 3.4}}}
    assert TB.lucro_real(p, "a") == 4.72 and TB.lucro_real(p, "b") is None


def test_sem_operar_0_ponto_mas_a_leitura_tem_nota_de_qualidade():
    r = _fim_com(lambda p, cen: None)
    assert r["pontos"] == 0.0 and r["qualidade_nota"] is not None
    assert any(t == "Qualidade" for t, _ in TB.explicar_mesa(r))


def test_lucro_pesa_mais_que_a_qualidade():
    # mesma qualidade, resultados opostos: quem lucrou fica à frente mesmo com nota de qualidade menor
    import trader_battle as T
    cen_r = TB.cenario_em_velas(TD.demo_corrida("rapida", 11))
    est = {"direcao": "alta", "tipo": "continuacao", "confianca": 1}
    ganha = [{"direcao": "alta", "entrada": 10.0, "saida": 10.4, "i_exc": 0, "i_saida": 3, "ret": 0.02, "com_stop": False}]
    perde = [{"direcao": "alta", "entrada": 10.0, "saida": 9.6, "i_exc": 0, "i_saida": 3, "ret": -0.02, "com_stop": True}]
    assert T.avaliar_corrida(cen_r, est, ganha)["pontos"] > T.avaliar_corrida(cen_r, est, perde)["pontos"]


def test_placar_guarda_lucro_retorno_qualidade_e_ranking_tem_as_tres_visoes():
    import jogos as J
    docs = {}
    partidas = {"a@x.com": [(500.0, 5.0, 80), (300.0, 3.0, 70), (-100.0, -1.0, 60)],      # lucro alto, qualidade média 70
                "b@x.com": [(50.0, 9.0, 95), (40.0, 8.0, 90), (30.0, 7.0, 85)],            # capital pequeno: lucro baixo, retorno e qualidade altos
                "c@x.com": [(900.0, 4.0, 40)]}                                              # só 1 partida: fica fora das médias
    for em, lista in partidas.items():
        d = J.vazio()
        for i, (lc, rt, ql) in enumerate(lista):
            d, ok = J.registrar_trade(d, f"{em}-{i}", 10, 1, "rapida", None, 2, "2026-11-19 10:00", em.split("@")[0], lucro=lc, retorno=rt, qualidade=ql)
            assert ok
        d, ok = J.registrar_trade(d, f"{em}-0", 10, 1, "rapida", None, 2, "x", lucro=999, retorno=9, qualidade=9)
        assert not ok                                                                       # a mesma partida não soma duas vezes
        docs[em] = d
    linhas = [{"email": e, "dados": d} for e, d in docs.items()]
    luc = J.montar_ranking(J.TRADE, linhas, metrica="lucro")["linhas"]
    assert [x["apelido"] for x in luc] == ["c", "a", "b"] and luc[1]["valor"] == 700.0
    ret = J.montar_ranking(J.TRADE, linhas, metrica="retorno")["linhas"]
    assert [x["apelido"] for x in ret] == ["b", "a"] and ret[0]["valor"] == 8.0           # média; "c" tem só 1 partida
    qual = J.montar_ranking(J.TRADE, linhas, metrica="qualidade")["linhas"]
    assert [(x["apelido"], x["valor"]) for x in qual] == [("b", 90.0), ("a", 70.0)]


def test_placar_antigo_sem_os_campos_novos_continua_valido():
    import jogos as J
    antigo = {"apelido": "x", "trade": {"pts": 50, "partidas": 2, "vitorias": 1, "melhor": 30, "ids": ["p1", "p2"], "hist": []}}
    d = J.sanear(antigo)
    assert d["trade"]["pts"] == 50 and d["trade"]["n_ret"] == 0 and d["trade"]["lucro"] == 0.0
    assert J.montar_ranking(J.TRADE, [{"email": "x@x.com", "dados": antigo}], metrica="lucro")["total"] == 0
    assert J.montar_ranking(J.TRADE, [{"email": "x@x.com", "dados": antigo}])["total"] == 1


def test_stop_movel_pelo_servidor():
    p, cen = partida()
    TB.salvar_estrategia(p, "eu@x.com", {"direcao": "alta", "tipo": "continuacao", "confianca": 3}, None, 0, 1002.0)
    TB.iniciar_replay(p, "eu@x.com", 1002.0)
    TB.registrar_acao(p, cen, "eu@x.com", {"aid": "a1", "tipo": "mercado", "direcao": "alta", "q": 100}, 1002.1)
    t = 1002.0 + 2 * TB.SEG_POR_CANDLE + 0.1
    with pytest.raises(TB.ErroTrader, match="maior que zero"):
        TB.registrar_acao(p, cen, "eu@x.com", {"aid": "a2", "tipo": "stop_movel", "dist": -1}, t)
    TB.registrar_acao(p, cen, "eu@x.com", {"aid": "a3", "tipo": "stop_movel", "dist": 0.4}, t)
    v = TB.visao(p, cen, t + 0.5, "eu@x.com")
    assert v["mesa"]["posicao"]["trail"] == 0.4 and v["mesa"]["posicao"]["stop"] is not None


def test_trava_ocupada_no_fim_o_t_entra_na_proxima_leitura():
    import contextlib
    import trader_carteira as TCA
    import wallet_game as WG
    from test_trader_mesa import livro
    p, cen = partida()
    p["apostas"] = {"eu@x.com": {"stake": 10_000.0, "pat": 500_000.0, "conta": "c1", "trade": True}}
    TB.salvar_estrategia(p, "eu@x.com", {"direcao": "alta", "tipo": "continuacao", "confianca": 3}, None, 0, 1002.0)
    TB.iniciar_replay(p, "eu@x.com", 1002.0)
    TB.registrar_acao(p, cen, "eu@x.com", {"aid": "a1", "tipo": "mercado", "direcao": "alta", "q": 200}, 1002.1)
    TB.avancar(p, 1002.0 + TB.cfg_de(p)["t_replay_s"] + 1, TD.por_id([cen]))
    if not p["resultados"]["1:eu@x.com"]["fin"]["pnl"]:
        return
    feitos = []
    orig_trava, orig_lancar = WG.trava, TCA.lancar_trade

    @contextlib.contextmanager
    def ocupada(email, **k):
        raise WG.TravaOcupada("ocupada")
        yield

    def lancar(email, chave, pnl):
        if chave in feitos:
            return False
        feitos.append(chave)
        return True
    with livro():
        try:
            TCA.lancar_trade = lancar
            WG.trava = ocupada
            assert TCA.liquidar(p) == 0                                  # fechamento com a trava ocupada: nada lançado
            WG.trava = orig_trava
            assert TCA.liquidar(p) == 1                                  # a leitura seguinte lança o T$
            assert TCA.liquidar(p) == 0                                  # e nunca duas vezes
        finally:
            WG.trava, TCA.lancar_trade = orig_trava, orig_lancar


def test_reta_final_so_conta_o_que_aconteceu_nos_ultimos_30s():
    n = 36
    s = n - int(round(TB.RETA_FINAL_S / TB.SEG_POR_CANDLE))                 # 12 candles finais
    velas = [{"c": 100.0 + i} for i in range(n)]
    antes = {"direcao": "alta", "entrada": 100.0, "saida": 110.0, "i_entrada": 0, "i_saida": s - 2, "q": 10, "pnl": 100.0}       # fechou antes: nada
    cruza = {"direcao": "alta", "entrada": 100.0, "saida": 135.0, "i_entrada": 0, "i_saida": n - 1, "q": 10, "pnl": 350.0}       # só o trecho final
    dentro = {"direcao": "baixa", "entrada": 130.0, "saida": 132.0, "i_entrada": s + 2, "i_saida": s + 5, "q": 10, "pnl": -20.0}  # prejuízo também conta
    rf = TB.reta_final_pnl([antes, cruza, dentro], velas, n)
    assert rf == (135.0 - velas[s - 1]["c"]) * 10 + (-(132.0 - 130.0) * 10)


def test_reta_final_nunca_passa_do_dobro_do_resultado_nem_troca_o_sinal():
    """Lucro de centavos não vira 9 no placar: o 2x é sobre o resultado da operação, e não sobre o vai e vem do preço."""
    n = 36
    s = n - int(round(TB.RETA_FINAL_S / TB.SEG_POR_CANDLE))

    def rf(ref, entrada, saida, pnl, q=10):
        velas = [{"c": ref if i == s - 1 else entrada} for i in range(n)]
        return TB.reta_final_pnl([{"direcao": "alta", "entrada": entrada, "saida": saida, "i_entrada": 0, "i_saida": n - 1, "q": q, "pnl": pnl}], velas, n)
    assert rf(99.0, 100.0, 100.03, .3) == .3                                  # perdia 10, recuperou: dobra os 0,30, e não a recuperação
    assert rf(101.0, 100.0, 100.03, .3) == 0.0                                # ganhava 10 e devolveu: o lucro que sobrou fica como está
    assert rf(101.0, 100.0, 99.97, -.3) == -.3                                # o prejuízo também só dobra até ele mesmo
    assert rf(99.0, 100.0, 99.97, -.3) == 0.0
    assert rf(100.5, 100.0, 101.0, 10.0) == 5.0                               # metade do lucro veio no fim: só ela vale 2x
    assert rf(99.0, 100.0, 100.01, -.02) == 0.0                               # a taxa comeu o lucro: o placar também é prejuízo


@pytest.mark.parametrize("semente,lado", [(7, "baixa"), (7, "alta"), (52, "baixa"), (1, "alta"), (16, "baixa"), (18, "baixa")])
def test_partida_de_uma_operacao_termina_entre_o_lucro_e_o_dobro_dele(semente, lado):
    cen = TD.demo_corrida("rapida", semente)
    ult, pen = cen["candles"][-1], cen["candles"][-2]
    ult.update(o=pen["c"], h=pen["c"], l=pen["c"], c=pen["c"])                # último preço parado: nada muda depois do último segundo
    p = TB.nova_partida(cen, "15m", ["eu@x.com"], 1000.0, apostas={"eu@x.com": {"stake": 500.0, "pat": 10_000.0}}, corrida="rapida")
    TB.salvar_estrategia(p, "eu@x.com", {"direcao": None, "tipo": "aguardar"}, None, 0, 1002.0)
    TB.iniciar_replay(p, "eu@x.com", 1002.0)
    TB.registrar_acao(p, cen, "eu@x.com", {"aid": "a", "tipo": "mercado", "direcao": lado, "q": 10 ** 6}, 1007.1)
    fim = 1002.0 + TB.cfg_de(p)["t_replay_s"]
    vivo = TB.visao(p, cen, fim - .05, "eu@x.com")["mesa"]["placar_pct"]
    TB.avancar(p, fim + 1, TD.por_id([cen]))
    r = p["resultados"]["1:eu@x.com"]
    lucro = r["fin"]["pnl"]
    assert lucro != 0
    assert min(lucro, 2 * lucro) - .011 <= r["pontos"] <= max(lucro, 2 * lucro) + .011
    assert abs(vivo - TB.pct_total(p, "eu@x.com")) <= .011                    # o topo da mesa e o resultado continuam iguais


def test_contas_da_partida_batem_com_um_extrato_independente(monkeypatch):
    """Partidas sorteadas: o lucro é o dinheiro que entrou menos o que saiu (com as taxas), nenhum preço sai do candle, e a Reta Final é só o que
    aconteceu depois do corte, mesmo para quem aumentou ou reduziu a posição dentro dela."""
    import random

    import trader_qtd as TQ
    livro, abrir, fechar = [], TQ._abrir, TQ._fechar

    def _abre(st, d, q, px, i, *r):
        livro.append((i, 1 if d == "alta" else -1, q, px))
        return abrir(st, d, q, px, i, *r)

    def _fecha(st, q, px, i, motivo):
        livro.append((i, -1 if st["pos"]["direcao"] == "alta" else 1, min(q, st["pos"]["q"]), px))
        return fechar(st, q, px, i, motivo)
    monkeypatch.setattr(TQ, "_abrir", _abre)
    monkeypatch.setattr(TQ, "_fechar", _fecha)
    n, aumentou = 60, 0
    s = n - int(round(TB.RETA_FINAL_S / TB.SEG_POR_CANDLE))
    for semente in range(600):
        r, velas = random.Random(semente), []
        p = r.uniform(5, 80)
        for _ in range(n):
            c = p * (1 + r.gauss(0, .01))
            velas.append({"o": p, "c": c, "h": max(p, c) * 1.003, "l": min(p, c) * .997})
            p = c
        acoes = []
        for k in range(r.randint(1, 12)):
            i = r.randint(0, n - 1)
            px = velas[0]["o"] if i == 0 else velas[i - 1]["c"]
            acoes.append({"tipo": r.choice(["mercado"] * 5 + ["limite", "stop", "encerrar", "definir_stop", "definir_alvo", "stop_movel"]), "n_rev": i, "ordem": k, "dist": px * .01,
                          "direcao": r.choice(["alta", "baixa"]), "q": max(1, int(r.uniform(.05, .6) * 1000 / px)), "preco": px * (1 + r.uniform(-.02, .02))})
        livro.clear()
        tr = TQ.simular(velas, acoes, velas[0]["o"], 1000.0, True)["trades"]
        caixa = sum(-lado * q * px - TQ.TAXA_B3 * q * px for _, lado, q, px in livro)
        assert abs(caixa - sum(t["pnl"] for t in tr)) <= .006 * max(1, len(tr)), semente
        assert all(velas[i]["l"] - 1e-9 <= px <= velas[i]["h"] + 1e-9 for i, _, _, px in livro), semente
        levava = sum(lado * q for i, lado, q, _ in livro if i < s)
        final = sum(-lado * q * px for i, lado, q, px in livro if i >= s) - levava * velas[s - 1]["c"]
        mov = TB.reta_final_movimentos(tr, velas, n)
        assert abs(sum(mov) - final) <= .011, semente
        for t, m in zip(tr, mov):                                            # o extra de cada operação fica entre zero e o resultado dela
            x = TB.reta_final_pnl([t], velas, n)
            assert min(0, t["pnl"]) - .006 <= x <= max(0, t["pnl"]) + .006 and (x == 0 or x * m > 0) and abs(x) <= abs(m) + .006, semente
        aumentou += any(len(t["lotes"]) > 1 and t["lotes"][-1][0] >= s for t in tr)
    assert aumentou > 20                                                     # o caso que errava está mesmo no sorteio


def test_vence_quem_rende_mais_em_porcento_e_nao_quem_entrou_com_mais_dinheiro():
    from trader_dados import demo_corrida
    a, b = "a@x.com", "b@x.com"
    p = TB.nova_partida(demo_corrida("rapida", 11), TB.CORRIDAS["rapida"]["tf"], [a, b], 1000.0, corrida="rapida", multi=True,
                        apostas={a: {"stake": 1_000.0, "pat": 20_000.0}, b: {"stake": 10_000.0, "pat": 200_000.0}})
    for j in (a, b):
        p["resultados"][f"1:{j}"] = {"operacoes": [{"ret": .01}], "motor": TB.MOTOR_MESA}
    p["pontos"] = {a: 60.0, b: 300.0}                                         # 6% contra 3%
    pl = TB.placar_final(p)
    assert [(x["jog"], x["pos"], x["pct_total"]) for x in pl] == [(a, 1, 6.0), (b, 2, 3.0)]
    p["pontos"] = {a: 60.0, b: 600.0}
    assert all(x["empate"] and x["pos"] == 1 for x in TB.placar_final(p))


def test_a_porcentagem_ao_vivo_ja_conta_a_reta_final_e_bate_com_o_resultado():
    import trader_grafico as TG
    p, cen = partida()
    TB.salvar_estrategia(p, "eu@x.com", {"direcao": "alta", "tipo": "continuacao", "confianca": 3}, None, 0, 1002.0)
    TB.iniciar_replay(p, "eu@x.com", 1002.0)
    TB.registrar_acao(p, cen, "eu@x.com", {"aid": "a1", "tipo": "mercado", "direcao": "alta", "q": 100}, 1002.0 + 2 * TB.SEG_POR_CANDLE + .1)
    fim = 1002.0 + TB.cfg_de(p)["t_replay_s"]
    antes = TB.visao(p, cen, fim - TB.RETA_FINAL_S - 5, "eu@x.com")["mesa"]
    import trader_qtd as TQ
    saida = antes["preco_atual"] * 100 * TQ.TAXA_B3
    assert antes["placar_pct"] == pytest.approx((antes["total_val"] - saida) / antes["capital"] * 100, abs=.006)  # fora da Reta Final não há 2x; a taxa da saída já conta
    v = TB.visao(p, cen, fim - .05, "eu@x.com")
    m = v["mesa"]
    assert abs(m["placar_pct"] - m["total_val"] / m["capital"] * 100) > .01                                   # dentro dela, há
    assert TG.placar(v)["jogadores"][0]["pct"] == m["placar_pct"]
    TB.avancar(p, fim + 1, TD.por_id([cen]))
    fechado = TB._visao_mesa(p, cen, fim + 1, "eu@x.com")["placar_pct"]
    assert TB.placar_final(p)[0]["pct_total"] == fechado


@pytest.mark.parametrize("com_setup", [False, True])
def test_a_porcentagem_da_mesa_no_fim_e_a_mesma_do_resultado(com_setup):
    """O que o jogador vê no topo da mesa quando a partida acaba é o que aparece no resultado: 2x da Reta Final, taxa da saída e bônus do setup."""
    import mentor as MT
    import trader_grafico as TG
    p, cen = partida()
    ult, pen = cen["candles"][-1], cen["candles"][-2]
    ult.update(o=pen["c"], h=pen["c"], l=pen["c"], c=pen["c"])                                              # último candle parado: nada muda depois do último segundo
    j = "eu@x.com"
    TB.salvar_estrategia(p, j, {"direcao": None, "tipo": "aguardar"}, None, 0, 1002.0)
    TB.iniciar_replay(p, j, 1002.0)
    TB.registrar_acao(p, cen, j, {"aid": "a1", "tipo": "mercado", "direcao": "alta", "q": 100}, 1002.0 + 2 * TB.SEG_POR_CANDLE + .1)
    if com_setup:
        p["setups"] = {**(p.get("setups") or {}), "nivel": {j: {"onda": 5}}, "sinais": [{"jogador": j, "estado": "aceito", "aid": "a1", "setup": "onda", "direcao": "alta"}]}
    fim = 1002.0 + TB.cfg_de(p)["t_replay_s"]
    vivo = TG.placar(TB.visao(p, cen, fim - .05, j))["jogadores"][0]["pct"]
    TB.avancar(p, fim + 1, TD.por_id([cen]))
    fechada = TG.placar(TB.visao(p, cen, fim + 1, j))["jogadores"][0]["pct"]
    final = TB.placar_final(p)[0]["pct_total"]
    assert fechada == final != 0
    assert vivo == pytest.approx(final, abs=.011)
    if com_setup:                                                                                             # o bônus existe mesmo: sem ele, a % seria outra
        fin = p["resultados"]["1:" + j]["fin"]
        assert fin["bonus_cartas"][0]["extra"] / 100 > .011
    m = p["resultados"]["1:" + j]["mentor"]
    assert m["ops"][0]["med"]["peso_pct"] == final and MT._sinal(final) in m["diagnostico"]                   # e o Mentor fala da mesma %
