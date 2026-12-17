"""Mentor: diagnóstico determinístico da partida e memória de comportamento."""
import mentor as MT
import trader_battle as TB


def velas(precos):
    return [{"o": p, "h": p + 0.2, "l": p - 0.2, "c": p} for p in precos]


def op(**k):
    base = {"n": 1, "direcao": "alta", "entrada": 100.0, "i_entrada": 0, "i_exc": 1, "saida": 101.0, "i_saida": 2, "motivo": "manual", "com_stop": True,
            "stop": 98.0, "alvo": 103.0, "stop_ini": 98.0, "alvo_ini": 103.0, "afrouxou": 0}
    base.update(k)
    return base


EST = {"direcao": "alta", "tipo": "continuacao", "marcas": {}}


def ids(d, campo):
    return [x["id"] for x in d[campo]] if isinstance(d[campo], list) else (d[campo] or {}).get("id")


def test_1_saiu_antes_e_o_preco_chegou_ao_alvo():
    d = MT.diagnosticar([op()], velas([100, 100.5, 101, 102, 103.5]), EST, {"fin": {"pnl_bruto": 10}})
    assert d["atencao"]["id"] == "saida_antecipada" and "103" in d["atencao"]["o_que"]
    assert "saida_antecipada" in d["tags"]


def test_2_saida_antes_do_alvo_que_protegeu_o_lucro_nao_e_erro():
    d = MT.diagnosticar([op()], velas([100, 100.5, 101, 99.5, 98]), EST, {"fin": {"pnl_bruto": 10}})
    assert "saida_antecipada" not in d["tags"] and "saida_protegeu" in ids(d, "bem")


def test_3_stop_afastado_e_o_ponto_principal():
    d = MT.diagnosticar([op(afrouxou=2, stop=96.0, saida=96.0, motivo="stop")], velas([100, 98, 97, 96]), EST, {"fin": {"pnl_bruto": -40}})
    assert d["atencao"]["id"] == "stop_afastado" and "98,00" in d["atencao"]["o_que"] and d["quadrante"] == "prejuizo_ma"


def test_4_stop_respeitado_e_reconhecido():
    d = MT.diagnosticar([op(saida=98.0, motivo="stop", alvo=104.0)], velas([100, 99, 98]), EST, {"fin": {"pnl_bruto": -20}})
    assert "stop_respeitado" in ids(d, "bem") and d["quadrante"] == "prejuizo_boa"


def test_5_entrada_antes_do_rompimento():
    est = {"direcao": "alta", "tipo": "rompimento", "marcas": {"niveis": [{"papel": "rompimento", "preco": 101.0}]}}
    d = MT.diagnosticar([op(motivo="alvo", saida=103.0)], velas([100, 101, 103]), est, {"fin": {"pnl_bruto": 30}})
    assert "precipitada" in d["tags"] and d["quadrante"] == "lucro_ma"


def test_6_seguiu_a_estrategia():
    est = {"direcao": "alta", "tipo": "rompimento", "marcas": {"niveis": [{"papel": "rompimento", "preco": 99.0}]}}
    d = MT.diagnosticar([op(motivo="alvo", saida=103.0)], velas([100, 101, 103]), est, {"fin": {"pnl_bruto": 30}})
    assert d["quadrante"] == "lucro_boa" and d["atencao"] is None
    assert {"entrada_confirmada", "alvo_atingido", "seguiu_plano"} <= set(ids(d, "bem"))


def test_7_lucro_com_ma_execucao():
    d = MT.diagnosticar([op(com_stop=False, stop=None, stop_ini=None, saida=102.0)], velas([100, 101, 102]), EST, {"fin": {"pnl_bruto": 20}})
    assert d["quadrante"] == "lucro_ma" and d["atencao"]["id"] == "sem_stop" and "não quer dizer" in d["diagnostico"]


def test_8_prejuizo_com_boa_execucao():
    d = MT.diagnosticar([op(saida=98.0, motivo="stop", alvo=104.0)], velas([100, 99, 98]), EST, {"fin": {"pnl_bruto": -20}})
    assert d["quadrante"] == "prejuizo_boa" and "disciplina" in d["diagnostico"]


def test_9_erro_repetido_vira_habito():
    h = []
    for i, tags in enumerate([["saida_antecipada"], ["saida_antecipada"], ["boa_execucao"], ["saida_antecipada"]]):
        h, _ = MT.registrar(h, f"p{i}", tags)
    p = MT.padroes(h)
    assert p["habitos"][0]["id"] == "saida_antecipada" and "3 das últimas 4" in p["habitos"][0]["texto"]


def test_10_evolucao_de_comportamento():
    h = []
    for i, tags in enumerate([["sem_stop"], ["sem_stop"], ["boa_execucao"], ["boa_execucao"]]):
        h, _ = MT.registrar(h, f"p{i}", tags)
    p = MT.padroes(h)
    assert not p["habitos"] and p["evolucao"][0]["id"] == "sem_stop"


def test_11_dados_insuficientes():
    d = MT.diagnosticar([op(i_saida=None)], velas([100]), {}, {})
    assert d["suficiente"] is False and d["atencao"] is None


def test_12_sem_operacoes():
    d = MT.diagnosticar([], velas([100, 101]), EST, {})
    assert d["suficiente"] is False and "sem_operacao" in d["tags"] and d["desafio"]


def test_historico_nao_duplica_a_mesma_partida_e_guarda_no_maximo_hist_max():
    h, novo = MT.registrar([], "x", ["a"])
    h, novo2 = MT.registrar(h, "x", ["a"])
    assert novo and not novo2 and len(h) == 1
    for i in range(MT.HIST_MAX + 10):
        h, _ = MT.registrar(h, f"p{i}", [])
    assert len(h) == MT.HIST_MAX


def test_licao_muda_com_o_nivel():
    d = MT.diagnosticar([op(afrouxou=1, stop=96.0)], velas([100, 99, 101]), EST, {})
    assert len({d["licoes"][n] for n in MT.NIVEIS}) == 3
    assert MT.nivel_por_partidas(0) == "iniciante" and MT.nivel_por_partidas(10) == "intermediario" and MT.nivel_por_partidas(50) == "avancado"


def test_motor_registra_stop_afastado_na_operacao():
    st = {"pos": None, "pend": None, "trades": [], "bloq": False, "ignoradas": 0, "limite_x": 1.0}
    TB._aplicar(st, {"tipo": "mercado", "direcao": "alta", "stop": 98.0, "alvo": 104.0}, 100.0, 1)
    TB._aplicar(st, {"tipo": "mover_stop", "preco": 97.0}, 99.0, 2)
    TB._aplicar(st, {"tipo": "mover_stop", "preco": 99.5}, 101.0, 3)    # a favor: não conta
    TB._aplicar(st, {"tipo": "encerrar"}, 101.0, 4)
    t = st["trades"][0]
    assert t["afrouxou"] == 1 and t["stop_ini"] == 98.0 and t["stop"] == 99.5 and t["alvo"] == 104.0


def test_partida_real_do_motor_ja_sai_com_o_mentor():
    import test_trader_corrida as TC
    import trader_dados as TD
    p, cen = TC.partida()
    TB.salvar_estrategia(p, "eu@x.com", {"direcao": "alta", "tipo": "continuacao", "confianca": 3}, None, 0, 1002.0)
    TB.iniciar_replay(p, "eu@x.com", 1002.0)
    TB.registrar_acao(p, cen, "eu@x.com", {"aid": "a1", "tipo": "mercado", "direcao": "alta", "q": 100}, 1002.0 + 2 * TB.SEG_POR_CANDLE + 0.1)
    TB.avancar(p, 1002.0 + TB.cfg_de(p)["t_replay_s"] + 1, TD.por_id([cen]))
    m = p["resultados"]["1:eu@x.com"]["mentor"]
    assert m and m["suficiente"] and m["diagnostico"] and m["desafio"] and "sem_stop" in m["tags"]


# ---------------- etapa 1: leitura do gráfico no momento da entrada ----------------
def _vela(o, c, v=100.0):
    return {"o": o, "h": max(o, c) + 0.1, "l": min(o, c) - 0.1, "c": c, "v": v}


def _subida(n, ini=90.0, passo=0.5):
    out, p = [], ini
    for k in range(n):
        o = p
        p = p + passo if k % 3 != 2 else p - passo * 0.6       # sobe com respiros: topos e fundos ascendentes
        out.append(_vela(o, p))
    return out


def test_8_venda_contra_a_tendencia_de_alta():
    ant = _subida(30)
    e = ant[-1]["c"]
    t = op(direcao="baixa", entrada=e, stop=e + 2, alvo=e - 3, stop_ini=e + 2, saida=e - 0.5, i_entrada=0, i_saida=1)
    d = MT.diagnosticar([t], [_vela(e, e - 0.2), _vela(e - 0.2, e - 0.5)], {"direcao": "baixa", "tipo": "continuacao"}, {"fin": {"pnl_bruto": 5}}, ant=ant)
    assert "contra_tendencia" in d["tags"]
    assert d["leitura"][0]["tendencia"] == "alta" and "alta" in d["leitura"][0]["texto"]


def test_9_compra_a_favor_da_tendencia_e_reconhecida():
    ant = _subida(30)
    e = ant[-1]["c"]
    t = op(entrada=e, stop=e - 2, alvo=e + 3, stop_ini=e - 2, saida=e + 3, motivo="alvo", i_entrada=0, i_saida=1)
    d = MT.diagnosticar([t], [_vela(e, e + 1), _vela(e + 1, e + 3)], EST, {"fin": {"pnl_bruto": 30}}, ant=ant)
    assert "a_favor_tendencia" in ids(d, "bem") and "contra_tendencia" not in d["tags"]


def test_10_nao_usa_velas_futuras_para_julgar_a_entrada():
    """A mesma entrada, com futuros diferentes, recebe a mesma leitura."""
    ant = _subida(30)
    e = ant[-1]["c"]
    t = op(entrada=e, stop=e - 2, alvo=e + 3, stop_ini=e - 2, i_entrada=0, i_saida=1)
    d1 = MT.diagnosticar([t], [_vela(e, e + 2), _vela(e + 2, e + 3)], EST, {"fin": {"pnl_bruto": 1}}, ant=ant)
    d2 = MT.diagnosticar([t], [_vela(e, e - 2), _vela(e - 2, e - 5)], EST, {"fin": {"pnl_bruto": 1}}, ant=ant)
    assert d1["leitura"] == d2["leitura"]


def test_11_poucas_velas_nao_inventa_leitura():
    t = op()
    d = MT.diagnosticar([t], velas([100, 101, 102]), EST, {"fin": {"pnl_bruto": 1}})
    assert d["leitura"][0]["suficiente"] is False
    assert not ({"contra_tendencia", "colado_barreira", "esticado", "sem_volume"} & set(d["tags"]))


def test_12_movimento_esticado():
    ant = [_vela(100 - k * 0.05, 100 - k * 0.05 + 0.02) for k in range(20)] + [_vela(99 + k, 100 + k) for k in range(6)]
    e = ant[-1]["c"]
    t = op(entrada=e, stop=e - 2, alvo=e + 3, stop_ini=e - 2, i_entrada=0, i_saida=1)
    d = MT.diagnosticar([t], [_vela(e, e), _vela(e, e)], EST, {"fin": {"pnl_bruto": 0}}, ant=ant)
    assert "esticado" in d["tags"]


def test_13_rompimento_sem_volume():
    ant = _subida(30)
    ant[-1]["v"] = 30.0
    e = ant[-1]["c"]
    est = {"direcao": "alta", "tipo": "rompimento", "marcas": {"niveis": [{"papel": "rompimento", "preco": e - 0.1}]}}
    t = op(entrada=e, stop=e - 2, alvo=e + 3, stop_ini=e - 2, i_entrada=0, i_saida=1)
    d = MT.diagnosticar([t], [_vela(e, e), _vela(e, e)], est, {"fin": {"pnl_bruto": 0}}, ant=ant)
    assert "sem_volume" in d["tags"]


def test_14_oportunidade_de_fora_nao_muda_tags():
    ant = _subida(30)
    topo = max(v["h"] for v in ant[-20:])
    rep = [_vela(ant[-1]["c"], topo + 1, v=500.0)]
    d = MT.diagnosticar([], rep, EST, {}, ant=ant)
    assert d["tags"] == ["sem_operacao"]
    t = op(entrada=topo + 1, i_entrada=5, i_saida=6)
    rep2 = rep + [_vela(topo + 1, topo + 1)] * 6
    d2 = MT.diagnosticar([t], rep2, EST, {"fin": {"pnl_bruto": 0}}, ant=ant)
    assert d2["fora"] and "vela 1" in d2["fora"]["texto"]
    assert "fora" not in d2["tags"]


def test_15_comprar_perto_do_topo_em_tendencia_de_alta_nao_e_erro():
    ant = _subida(30)
    e = ant[-1]["c"]
    t = op(entrada=e, stop=e - 2, alvo=e + 3, stop_ini=e - 2, i_entrada=0, i_saida=1)
    d = MT.diagnosticar([t], [_vela(e, e), _vela(e, e)], EST, {"fin": {"pnl_bruto": 0}}, ant=ant)
    assert "colado_barreira" not in d["tags"]


def test_16_comprar_no_topo_do_mercado_lateral_e_apontado():
    ant = [_vela(100, 101) if k % 2 else _vela(101, 100) for k in range(30)]
    t = op(entrada=101.0, stop=99.0, alvo=104.0, stop_ini=99.0, i_entrada=0, i_saida=1)
    d = MT.diagnosticar([t], [_vela(101, 101), _vela(101, 101)], EST, {"fin": {"pnl_bruto": 0}}, ant=ant)
    assert "colado_barreira" in d["tags"] and d["leitura"][0]["tendencia"] == "lateral"


# ---------------- etapa 2: tamanho da posição ----------------
def test_17_risco_alto_pelo_tamanho_e_pelo_stop():
    t = op(q=100, entrada=100.0, stop=96.0, stop_ini=96.0)               # 100 × 4 = 400 de risco num saldo de 1000 = 40%
    d = MT.diagnosticar([t], velas([100, 100.5, 101]), EST, {"fin": {"pnl_bruto": 100, "aposta": 1000.0}})
    assert "risco_alto" in d["tags"] and d["atencao"]["id"] == "risco_alto" and "40%" in d["atencao"]["o_que"]
    assert d["quadrante"] == "lucro_ma"                                     # lucrou, mas arriscou demais


def test_18_risco_proporcional_e_reconhecido():
    t = op(q=10, entrada=100.0, stop=98.0, stop_ini=98.0)                 # 10 × 2 = 20 num saldo de 1000 = 2%
    d = MT.diagnosticar([t], velas([100, 100.5, 101]), EST, {"fin": {"pnl_bruto": 10, "aposta": 1000.0}})
    assert "risco_ok" in ids(d, "bem") and "risco_alto" not in d["tags"]
    assert "perderia cerca de 2%" in d["leitura"][0]["texto"]


def test_19_sem_quantidade_ou_saldo_nao_inventa():
    d = MT.diagnosticar([op()], velas([100, 100.5, 101]), EST, {"fin": {"pnl_bruto": 10}})
    assert not ({"risco_alto"} & set(d["tags"])) and "risco_ok" not in ids(d, "bem")


def test_20_sem_stop_avisa_que_nao_da_para_medir():
    t = op(q=5, com_stop=False, stop=None, stop_ini=None)
    d = MT.diagnosticar([t], velas([100, 100.5, 101]), EST, {"fin": {"pnl_bruto": 10, "aposta": 1000.0}})
    assert "não dá para medir" in d["leitura"][0]["texto"] and "risco_alto" not in d["tags"]


def test_21_partida_com_quantidade_guarda_stop_inicial_e_afastamento():
    import trader_qtd as TQ
    p = {"direcao": "alta", "stop": None}
    TQ._anota_stop(p, 98.0); p["stop"] = 98.0
    TQ._anota_stop(p, 99.0); p["stop"] = 99.0          # a favor: não conta
    TQ._anota_stop(p, 97.0); p["stop"] = 97.0          # contra: conta
    assert p["stop_ini"] == 98.0 and p["afrouxou"] == 1


# ---------------- etapa 3: notas ----------------
def _nota(d, k):
    return next(n for n in d["notas"] if n["id"] == k)


def test_22_notas_nao_dependem_do_lucro():
    ant = _subida(30)
    e = ant[-1]["c"]
    t = op(q=10, entrada=e, stop=e - 2, alvo=e + 3, stop_ini=e - 2, i_entrada=0, i_saida=1)
    d1 = MT.diagnosticar([t], [_vela(e, e + 1), _vela(e + 1, e + 2)], EST, {"fin": {"pnl_bruto": 50, "aposta": 1000.0}}, ant=ant)
    d2 = MT.diagnosticar([t], [_vela(e, e + 1), _vela(e + 1, e + 2)], EST, {"fin": {"pnl_bruto": -50, "aposta": 1000.0}}, ant=ant)
    assert d1["notas"] == d2["notas"]
    assert _nota(d1, "tendencia")["valor"] == 100 and "1 de 1" in _nota(d1, "tendencia")["motivo"]


def test_23_contra_tendencia_derruba_a_nota_e_explica():
    ant = _subida(30)
    e = ant[-1]["c"]
    t = op(direcao="baixa", entrada=e, stop=e + 2, alvo=e - 3, stop_ini=e + 2, i_entrada=0, i_saida=1)
    d = MT.diagnosticar([t], [_vela(e, e), _vela(e, e)], {"direcao": "baixa"}, {"fin": {"pnl_bruto": 0}}, ant=ant)
    assert _nota(d, "tendencia")["valor"] <= 20


def test_24_sem_base_a_nota_fica_vazia():
    d = MT.diagnosticar([op()], velas([100, 101, 102]), EST, {"fin": {"pnl_bruto": 1}})
    assert _nota(d, "tendencia")["valor"] is None and _nota(d, "momento")["valor"] is None
    assert _nota(d, "risco")["valor"] is not None and _nota(d, "disciplina")["valor"] is not None


def test_25_sem_stop_e_risco_alto_pesam_no_risco():
    d = MT.diagnosticar([op(com_stop=False, stop=None, stop_ini=None)], velas([100, 101, 102]), EST, {"fin": {"pnl_bruto": 1}})
    assert _nota(d, "risco")["valor"] == 10 and "sem stop" in _nota(d, "risco")["motivo"]
    t = op(q=100, entrada=100.0, stop=96.0, stop_ini=96.0)
    d2 = MT.diagnosticar([t], velas([100, 100.5, 101]), EST, {"fin": {"pnl_bruto": 1, "aposta": 1000.0}})
    assert _nota(d2, "risco")["valor"] < 50 and "grande demais" in _nota(d2, "risco")["motivo"]


# ---------------- etapa 4: memória com números ----------------
def _hist(notas_seq, tipo="rompimento", ops=(1.0,)):
    h = []
    for k, v in enumerate(notas_seq):
        h, _ = MT.registrar(h, f"p{k}", [], [{"id": "risco", "valor": v}], tipo, list(ops))
    return h


def test_26_nota_que_subiu_aparece_com_numeros():
    ev = MT.evolucao_numeros(_hist([30, 40, 50, 70, 80, 90]))
    n = ev["notas"][0]
    assert n["id"] == "risco" and n["de"] == 40 and n["para"] == 80 and "subiu de 40 para 80" in n["texto"]


def test_27_poucas_partidas_nao_tira_conclusao():
    ev = MT.evolucao_numeros(_hist([30, 90, 90, 90, 90]))
    assert ev["notas"] == [] and ev["expectativa"] is None and ev["estrategia"] is None


def test_28_melhor_estrategia_so_com_3_partidas_de_cada():
    h = _hist([50] * 3, "rompimento", [2.0]) 
    for k in range(3):
        h, _ = MT.registrar(h, f"c{k}", [], None, "continuacao", [-1.0])
    ev = MT.evolucao_numeros(h)
    assert ev["estrategia"]["id"] == "rompimento" and "3 partidas" in ev["estrategia"]["texto"]


def test_29_expectativa_so_com_20_operacoes():
    assert MT.evolucao_numeros(_hist([50] * 6, ops=[2.0, -1.0, 1.0]))["expectativa"] is None    # 18 operações
    ev = MT.evolucao_numeros(_hist([50] * 7, ops=[2.0, -1.0, 1.0]))                            # 21 operações
    e = ev["expectativa"]
    assert e["ops"] == 21 and e["acerto"] == 67 and e["valor"] > 0


def test_30_registrar_continua_idempotente_e_limita_tamanho():
    h = _hist([50] * 40)
    assert len(h) == MT.HIST_MAX
    h2, novo = MT.registrar(h, h[-1]["pid"], [])
    assert not novo and h2 == h


# ---------------- etapa 5: tela ----------------
def test_31_miniatura_so_com_velas_ate_a_entrada():
    ant = _subida(40)
    e = ant[-1]["c"]
    t = op(entrada=e, stop=e - 2, alvo=e + 3, stop_ini=e - 2, i_entrada=2, i_saida=3)
    rep = [_vela(e, e + 1), _vela(e + 1, e + 2), _vela(e + 2, e + 9), _vela(e + 9, e + 9)]
    d = MT.diagnosticar([t], rep, EST, {"fin": {"pnl_bruto": 1}}, ant=ant)
    mini = d["leitura"][0]["mini"]
    assert len(mini["velas"]) == 30 and mini["velas"][-1][3] == round(e + 2, 4)       # última vela: a anterior à entrada
    assert max(v[1] for v in mini["velas"]) < e + 9                                      # nada do futuro


def test_32_desafio_aponta_o_treino_certo_na_escola():
    d = MT.diagnosticar([op(com_stop=False, stop=None, stop_ini=None)], velas([100, 101, 102]), EST, {"fin": {"pnl_bruto": 1}})
    assert d["escola"] == {"modulo": "partida", "passo": "p_stop"}
    assert set(MT.ESCOLA) <= set(MT.TXT) | {"limite"}


# ---------------- "Por que entrou?" ----------------
def test_33_motivo_tendencia_confere_e_nao_confere():
    ant = _subida(30)
    e = ant[-1]["c"]
    rep = [_vela(e, e), _vela(e, e)]
    compra = op(entrada=e, stop=e - 2, alvo=e + 3, stop_ini=e - 2, i_entrada=0, i_saida=1)
    d = MT.diagnosticar([compra], rep, EST, {"fin": {"pnl_bruto": 0}}, ant=ant, motivos=[{"n": 1, "m": "tendencia"}])
    assert "motivo_confere" in ids(d, "bem") and "confere" in d["leitura"][0]["texto"] and d["leitura"][0]["motivo"] == "tendencia"
    venda = op(direcao="baixa", entrada=e, stop=e + 2, alvo=e - 3, stop_ini=e + 2, i_entrada=0, i_saida=1)
    d2 = MT.diagnosticar([venda], rep, {"direcao": "baixa"}, {"fin": {"pnl_bruto": 0}}, ant=ant, motivos=[{"n": 0, "m": "tendencia"}])
    assert "motivo_nao_confere" in d2["tags"] and "não confere" in d2["leitura"][0]["texto"]


def test_34_intuicao_e_resposta_longe_da_entrada():
    ant = _subida(30)
    e = ant[-1]["c"]
    t = op(entrada=e, stop=e - 2, alvo=e + 3, stop_ini=e - 2, i_entrada=0, i_saida=1)
    d = MT.diagnosticar([t], [_vela(e, e)] * 2, EST, {"fin": {"pnl_bruto": 0}}, ant=ant, motivos=[{"n": 1, "m": "intuicao"}])
    assert "intuicao" in d["tags"]
    d2 = MT.diagnosticar([t], [_vela(e, e)] * 2, EST, {"fin": {"pnl_bruto": 0}}, ant=ant, motivos=[{"n": 15, "m": "intuicao"}])
    assert "intuicao" not in d2["tags"] and "motivo" not in d2["leitura"][0]


def test_35_rompimento_confere_quando_a_vela_passou_o_topo():
    ant = [_vela(100, 100.5) if k % 2 else _vela(100.5, 100) for k in range(25)] + [_vela(100.4, 102)]
    t = op(entrada=102.0, stop=100.0, alvo=105.0, stop_ini=100.0, i_entrada=0, i_saida=1)
    d = MT.diagnosticar([t], [_vela(102, 102)] * 2, {"direcao": "alta", "tipo": "rompimento"}, {"fin": {"pnl_bruto": 0}}, ant=ant, motivos=[{"n": 0, "m": "rompimento"}])
    assert "motivo_confere" in ids(d, "bem")


def test_36_registrar_motivo_valida_e_nao_mexe_nas_acoes():
    p = {"jogadores": ["eu"], "fase": "fim", "rodada": 1, "versao": 1}
    import pytest
    with pytest.raises(TB.ErroTrader):
        TB.registrar_motivo(p, "eu", "chute", 0)
    with pytest.raises(TB.ErroTrader):
        TB.registrar_motivo(p, "outro", "tendencia", 0)


def test_37_indicadores_batem_com_valores_conhecidos():
    sobe = velas([100 + k for k in range(40)])
    i = MT.indicadores(sobe)
    assert i["rsi"] == 100.0 and i["macd_hist"] is not None
    assert abs((i["bb_sup"] + i["bb_inf"]) / 2 - sum(100 + k for k in range(20, 40)) / 20) < 1e-9
    assert MT.indicadores(velas([100] * 10)) == {"rsi": None, "bb_sup": None, "bb_inf": None, "macd_hist": None, "macd_hist_ant": None}


def test_38_compra_com_rsi_alto_vira_atencao_e_aponta_para_indicadores():
    # zigue-zague subindo forte: sem 5 velas seguidas (não é "esticado"), mas RSI alto
    precos, p = [], 100.0
    for k in range(40):
        p += 1.0 if k % 3 else -0.3
        precos.append(p)
    ant = [{"o": a, "h": max(a, b) + 0.1, "l": min(a, b) - 0.1, "c": b} for a, b in zip([99.7] + precos[:-1], precos)]
    e = ant[-1]["c"]
    t = op(entrada=e, stop=e - 2, alvo=e + 3, stop_ini=e - 2, i_entrada=0, i_saida=1)
    d = MT.diagnosticar([t], [_vela(e, e)] * 2, EST, {"fin": {"pnl_bruto": 0}}, ant=ant)
    assert "ifr_extremo" in d["tags"] and "RSI" in d["leitura"][0]["texto"]
    a = next(x for x in d["diferente"] + ([d["atencao"]] if d["atencao"] else []) if x["id"] == "ifr_extremo")
    assert "RSI estava em" in (a.get("o_que") or a.get("texto") or "")
    assert MT.ESCOLA["ifr_extremo"] == ("grafico", "g_ind")


def test_39_venda_contra_macd_subindo():
    # lateral e depois uma arrancada (alternando cores, sem 5 seguidas): MACD forte a favor da alta
    pre = [100 + (0.2 if k % 2 else 0) for k in range(30)] + [100 + 0.8 * k - (0.5 if k % 3 == 0 else 0) for k in range(1, 11)]
    ant = [{"o": a, "h": max(a, b) + 0.1, "l": min(a, b) - 0.1, "c": b} for a, b in zip([100] + pre[:-1], pre)]
    e = ant[-1]["c"]
    t = op(direcao="baixa", entrada=e, stop=e + 2, alvo=e - 3, stop_ini=e + 2, i_entrada=0, i_saida=1)
    d = MT.diagnosticar([t], [_vela(e, e)] * 2, {"direcao": "baixa", "tipo": "reversao"}, {"fin": {"pnl_bruto": 0}}, ant=ant)
    assert "macd_contra" in d["tags"]
    tt = op(entrada=e, stop=e - 2, alvo=e + 3, stop_ini=e - 2, i_entrada=0, i_saida=1)
    assert "macd_a_favor" in ids(MT.diagnosticar([tt], [_vela(e, e)] * 2, EST, {"fin": {"pnl_bruto": 0}}, ant=ant), "bem")
