"""Mentor: o motor de fatos (`mentor_motor`), a avaliação das decisões e a memória. Tudo é jogado no motor da partida, sem cotação de fora."""
import json
import random

import pytest

import mentor as MT
import mentor_motor as MM
import trader_battle as TB
import trader_qtd as TQ

CAP = 10_000.0


def _vela(o, c, v=100.0, pavio=0.1):
    return {"t": "", "o": o, "h": max(o, c) + pavio, "l": min(o, c) - pavio, "c": c, "v": v}


def _serie(precos, ini=None, **k):
    out, p = [], precos[0] if ini is None else ini
    for x in precos:
        out.append(_vela(p, x, **k))
        p = x
    return out


def _subida(n, ini=90.0, passo=0.5):
    out, p = [], ini
    for k in range(n):
        o = p
        p = p + passo if k % 3 != 2 else p - passo * 0.6       # sobe com respiros: topos e fundos ascendentes
        out.append(_vela(o, p))
    return out


def _parado(e, n):
    return [_vela(e, e) for _ in range(n)]


def mercado(n, direcao="alta", q=50, **k):
    return {"tipo": "mercado", "direcao": direcao, "q": q, "n_rev": n, **k}


def fecha(n, direcao="baixa", q=50):
    return {"tipo": "mercado", "direcao": direcao, "q": q, "n_rev": n}


EST = {"direcao": "alta", "tipo": "continuacao", "marcas": {}}


def jogar(ant, passos, acoes, est=EST, res=None, motivos=None, grupo=None, cap=CAP):
    """Joga no motor da partida e devolve a análise. Sem taxa, para os números ficarem redondos."""
    acoes = [{**a, "ordem": i + 1} for i, a in enumerate(acoes)]
    ref = ant[-1]["c"] if ant else passos[0]["o"]
    st = TQ.simular(passos, acoes, ref, cap, True, 0.0)
    fin = {"fin": {"pnl_bruto": round(sum(t["pnl"] for t in st["trades"]), 2), "aposta": cap}}
    fonte = {"passos": passos, "grupo": grupo, "acoes": acoes, "ref": ref, "cap": cap, "taxa": 0.0, "passo": 1, "seg": 2.5}
    return MT.diagnosticar(st["trades"], passos, est, {**fin, **(res or {})}, ant=ant, motivos=motivos, fonte=fonte)


def fato(d, fid, op=0):
    return next((x for dim in d["ops"][op]["dims"] for x in dim["fatos"] if x["id"] == fid), None)


def dim(d, k, op=0):
    return next(x for x in d["ops"][op]["dims"] if x["id"] == k)


def infos(d, k, op=0):
    return " ".join(x["texto"] for x in dim(d, k, op)["fatos"] if x["s"] == "i")


# ------------------------------------------------------------------------------------------------ os dez casos pedidos
def _boa(ant, extra=None, **k):
    """Compra a favor da tendência, com stop e alvo coerentes."""
    e = ant[-1]["c"]
    return e, mercado(0, stop=e - 1.2, alvo=e + 2.4, **(extra or {}), **k)


def test_1_operacao_vencedora_com_ma_execucao():
    ant = _subida(40)
    e = ant[-1]["c"]
    d = jogar(ant, _serie([e, e + 1, e + 2, e + 2]), [mercado(0), fecha(3)])                    # sem stop nem alvo, e lucrou
    o = d["ops"][0]
    assert o["resultado"] == "lucro" and o["qualidade"] == "ruim" and d["quadrante"] == "lucro_ruim"
    assert d["erro"]["id"] == "sem_stop" and d["diagnostico"].split("\n")[-1] in {MT._GERAL[("ruim", "lucro")], *MT._GERAL_2[("ruim", "lucro")]}


def test_2_operacao_perdedora_com_boa_execucao():
    ant = _subida(40)
    e, a = _boa(ant)
    d = jogar(ant, _serie([e, e - 0.5, e - 1.3, e - 1.3]), [a])
    o = d["ops"][0]
    assert o["resultado"] == "prejuizo" and o["qualidade"] == "boa" and d["quadrante"] == "prejuizo_boa"
    assert fato(d, "stop_respeitado") and d["erro"] is None and "boa_execucao" in d["tags"]


def _rompimento(linha):
    return {"direcao": "alta", "tipo": "rompimento", "marcas": {"niveis": [{"papel": "rompimento", "preco": linha}]}}


def test_3_entrada_precipitada_cita_os_precos_da_propria_operacao():
    ant = _subida(40)
    e = ant[-1]["c"]
    linha = round(e + 0.8, 2)
    d = jogar(ant, _serie([e, e + 1, e + 3, e + 3]), [mercado(0, stop=e - 1.2, alvo=e + 2.4)], _rompimento(linha))
    assert d["erro"]["id"] == "precipitada" and MT._p(linha) in d["erro"]["o_que"] and MT._p(linha) in d["erro"]["como"]
    assert "Aguarde o fechamento de um candle" in d["erro"]["como"]
    ok = jogar(ant, _serie([e + 1, e + 1.1, e + 1.1], ini=e), [mercado(1, stop=e - 0.4, alvo=e + 3)], _rompimento(linha))
    assert fato(ok, "rompimento_confirmado") and "precipitada" not in ok["tags"]


def test_4_stop_excessivamente_distante():
    ant = _subida(40)
    e = ant[-1]["c"]
    d = jogar(ant, _serie([e, e, e, e]), [mercado(0, stop=e * 0.7, alvo=e * 1.5)])
    x = fato(d, "stop_longe")
    assert x and x["prova"]["candles_medios"] > MT.STOP_LONGE and "risco" == MT.REGRAS["stop_longe"][0]
    perto = jogar(ant, _parado(e, 4), [mercado(0, stop=e - 0.1, alvo=e + 3)])
    assert fato(perto, "stop_curto")


def test_5_saida_antes_do_alvo():
    ant = _subida(40)
    e, a = _boa(ant)
    d = jogar(ant, _serie([e, e + 0.3, e + 0.6, e + 0.6, e + 0.6]), [a, fecha(3)])
    x = fato(d, "saida_antecipada")
    assert x and MT._p(e + 2.4) in x["texto"] and "25%" in x["texto"]


def test_6_operacao_sem_stop():
    ant = _subida(40)
    e = ant[-1]["c"]
    d = jogar(ant, _parado(e, 4), [mercado(0)])
    assert "sem_stop" in d["tags"] and dim(d, "risco")["nota"] < 40 and d["ops"][0]["qualidade"] == "ruim"
    assert d["ops"][0]["med"]["rr_plano"] is None and d["ops"][0]["med"]["r_real"] is None            # sem stop não há risco medido


def test_7_operacao_sem_indicadores_nao_cobra_leitura_de_indicador():
    precos, p = [], 100.0
    for k in range(40):
        p += 1.0 if k % 3 else -0.3
        precos.append(p)
    ant = _serie(precos, 99.7)
    e = ant[-1]["c"]
    com = jogar(ant, _parado(e, 4), [mercado(0, stop=e - 2, alvo=e + 4, ind=["rsi"])])
    sem = jogar(ant, _parado(e, 4), [mercado(0, stop=e - 2, alvo=e + 4, ind=[])])
    nada = jogar(ant, _parado(e, 4), [mercado(0, stop=e - 2, alvo=e + 4)])                          # aplicativo antigo: não diz o que estava ligado
    assert "RSI estava em" in fato(com, "ifr_extremo")["texto"]
    assert "ifr_extremo" not in sem["tags"] and "desligado" in infos(sem, "leitura")
    assert "ifr_extremo" not in nada["tags"] and "desligado" not in infos(nada, "leitura")


def test_8_dados_incompletos_nao_viram_conclusao():
    curto = jogar(_subida(3), _parado(90, 3), [mercado(0, stop=88, alvo=94)])
    assert dim(curto, "entrada")["nota"] is None and dim(curto, "leitura")["nota"] is None and "não dá para concluir" in infos(curto, "entrada")
    assert not {"contra_tendencia", "colado_barreira", "esticado", "sem_volume"} & set(curto["tags"])
    t = {"n": 1, "direcao": "alta", "entrada": 100.0, "i_entrada": 0, "i_saida": None, "saida": None, "motivo": "manual"}
    d = MT.diagnosticar([t], [_vela(100, 100)], {}, {})
    assert d["suficiente"] is False and d["atencao"] is None and d["tags"] == ["sem_dados"]
    # o registro não bate com as operações oficiais: prefere não avaliar
    t = {"n": 1, "direcao": "alta", "entrada": 1.0, "saida": 2.0, "motivo": "manual", "pnl": 9.0, "i_entrada": 0, "i_saida": 1}
    d = MT.diagnosticar([t], _parado(100, 3), EST, {}, fonte={"passos": _parado(100, 3), "acoes": [], "ref": 100, "cap": CAP, "taxa": 0.0, "passo": 1})
    assert d["suficiente"] is False and "Prefiro não avaliar" in d["diagnostico"]


def test_9_boa_relacao_risco_retorno_e_a_do_plano_e_nao_a_do_stop_movido():
    ant = _subida(40)
    e, a = _boa(ant)
    d = jogar(ant, _serie([e, e + 1, e + 1, e + 1]), [a, {"tipo": "mover_stop", "preco": e - 0.01, "n_rev": 2}])
    m = d["ops"][0]["med"]
    assert m["rr_plano"] == 2.0 and "2,0 para 1" in fato(d, "rr_bom")["texto"] and fato(d, "stop_protegido")
    ruim = jogar(ant, _parado(e, 4), [mercado(0, stop=e - 1.2, alvo=e + 0.6)])
    assert "rr_baixo" in ruim["tags"]


def test_10_plano_integralmente_respeitado():
    ant = _subida(40)
    e, a = _boa(ant)
    d = jogar(ant, _serie([e, e + 1, e + 2, e + 3]), [a])
    assert d["quadrante"] == "lucro_boa" and d["erro"] is None and dim(d, "execucao")["nota"] >= 80
    assert {"seguiu_plano", "stop_respeitado", "alvo_atingido"} <= {x["id"] for x in dim(d, "execucao")["fatos"]}
    assert d["ops"][0]["med"]["r_real"] == 2.0


# ------------------------------------------------------------------------------------------------ a fala conta a partida
def test_a_fala_conta_quando_entrou_como_saiu_e_o_que_o_preco_fez():
    ant = _subida(40)
    e = ant[-1]["c"]
    d = jogar(ant, _serie([e, e, e, e + 2, e - 3, e - 3]), [mercado(2), fecha(5)])                 # subiu 2, virou e saiu 3 abaixo, sem stop
    l = d["diagnostico"].split("\n")
    assert l[0] == f"Você fez uma operação e terminou com {MT._sinal(d['ops'][0]['med']['peso_pct'])}."
    assert l[1] == f"Aos 0:05 de partida, você comprou a {MT._p(e)} e saiu em {MT._p(e - 3)}."
    assert l[2] == "O preço chegou a ir a seu favor, mas virou antes de você sair."
    ant2 = jogar(ant, _serie([e, e - 1.3, e - 1.3]), [mercado(0, stop=e - 1.2, alvo=e + 2.4)])["diagnostico"]
    assert "Logo no começo" in ant2 and f"o stop fechou a operação em {MT._p(e - 1.2)}" in ant2 and "O preço foi contra você desde a entrada." in ant2


def test_a_fala_e_o_erro_falam_da_operacao_que_decidiu_o_resultado():
    """Na derrota, a que mais perdeu (mesmo que outra tenha rendido mais); na vitória, a que mais rendeu."""
    ant = _subida(40)
    e = ant[-1]["c"]
    perde = jogar(ant, _serie([e, e + 0.2, e + 0.2, e + 0.2, e - 3, e - 3, e - 3]), [mercado(0), fecha(2), mercado(3), fecha(5)])
    l = perde["diagnostico"].split("\n")
    assert l[0].endswith("em 2 operações: 1 com ganho e 1 com perda.") and l[1].startswith("A que mais tirou foi a operação 2, com −")
    assert perde["erro"]["op"] == 2 and "outra operação" not in perde["diagnostico"]
    ganha = jogar(ant, _serie([e, e + 3, e + 3, e + 3, e + 2.5, e + 2.5, e + 2.5]), [mercado(0), fecha(2), mercado(3), fecha(5)])
    assert ganha["diagnostico"].split("\n")[1].startswith("A que mais rendeu foi a operação 1, com +")
    assert ganha["erro"]["op"] == 2 and "O erro principal foi em outra operação: a 2." in ganha["diagnostico"]


def test_a_unica_porcentagem_da_fala_e_a_do_resultado():
    """O jogador vê −9,47% no resultado: o Mentor não pode falar em outra % (a do preço) para a mesma operação."""
    ant = _subida(40)
    e = ant[-1]["c"]
    ac = [{**a, "ordem": i + 1} for i, a in enumerate([mercado(0), fecha(3)])]
    ps = _serie([e, e - 2, e - 3, e - 3])
    st = TQ.simular(ps, ac, e, CAP, True, 0.0)
    fonte = {"passos": ps, "grupo": None, "acoes": ac, "ref": e, "cap": CAP, "taxa": 0.0, "passo": 1, "seg": 2.5}
    d = MT.diagnosticar(st["trades"], ps, EST, {"fin": {}}, ant=ant, fonte=fonte, placar={"pct": -9.47, "ops": {st["trades"][0]["n"]: -9.4}})
    assert "−9,47%" in d["diagnostico"] and d["diagnostico"].count("%") == 1 and "%" not in d["erro"]["como"]
    assert d["ops"][0]["med"]["peso_pct"] == -9.47


def test_perder_muito_nao_tem_nota_alta_nem_elogio():
    ant = _subida(40)
    e, a = _boa(ant)
    n = lambda d: {x["id"]: x["valor"] for x in d["notas"]}  # noqa: E731
    p = _serie([e, e - 1, e - 2])
    st = TQ.simular(p, [{**a, "ordem": 1}], e, CAP, True, 0.0)
    fonte = {"passos": p, "grupo": None, "acoes": [{**a, "ordem": 1}], "ref": e, "cap": CAP, "taxa": 0.0, "passo": 1, "seg": 2.5}
    def com(pct):
        return MT.diagnosticar(st["trades"], p, EST, {"fin": {}}, ant=ant, fonte=fonte, placar={"pct": pct, "ops": {st["trades"][0]["n"]: pct}})
    pouco, muito = com(-0.8), com(-9.47)
    assert n(muito)["risco"] <= 25 < n(pouco)["risco"] and n(muito)["tendencia"] <= 50
    assert pouco["quadrante"] == "prejuizo_boa" and muito["quadrante"] == "prejuizo_regular"


def test_o_acerto_nao_contradiz_o_erro():
    vistos = 0
    for d in [*_partidas(150), *_partidas(60, com_stop=False)]:
        if d["erro"] and d["acerto"]:
            vistos += 1
            assert not ("stop" in d["erro"]["id"] and "stop" in d["acerto"]["id"])
    assert vistos > 20


def test_o_que_o_stop_teria_feito():
    ant = _subida(40)
    e = ant[-1]["c"]
    p = fato(d := jogar(ant, _serie([e, e - 2, e - 5, e - 5]), [mercado(0), fecha(3)]), "sem_stop")["prova"]
    assert d["erro"]["como"] == f"Um stop em {MT._p(e - 1.5 * p['amplitude'])} teria fechado a operação antes, com uma perda menor."
    ok = jogar(ant, _serie([e, e + 1, e + 1, e + 1]), [mercado(0), fecha(3)])["erro"]["como"]
    assert "daria espaço ao preço" in ok                                                              # ganhou: não houve perda para comparar
    d = jogar(ant, _serie([e, e - 0.5, e - 3.5, e - 3.5]), [mercado(0, stop=e - 1.2, alvo=e + 2.4), {"tipo": "mover_stop", "preco": e - 3, "n_rev": 2}])
    assert d["erro"]["id"] == "stop_afastado" and "a perda teria sido menor" in d["erro"]["como"]


def test_partidas_diferentes_nao_repetem_sempre_a_mesma_frase():
    ds = list(_partidas(120))
    assert len({d["licao"] for d in ds}) >= 6 and len({d["diagnostico"].split("\n")[-1] for d in ds}) >= 6
    assert set(MT.PORQUE_2) == set(MT.TXT) and set(MT.LICAO_2) == set(MT.LICAO) and set(MT._GERAL_2) == set(MT._GERAL)


@pytest.mark.parametrize("lingua", ["en", "es"])
def test_toda_fala_do_mentor_tem_traducao(lingua):
    import pathlib
    import re
    m = json.loads((pathlib.Path(__file__).parent / "app/assets/idiomas" / f"{lingua}.json").read_text())
    moldes = [re.compile("(.+?)".join(re.escape(p) for p in k.split("{}"))) for k in m if "{}" in k and len(k) > 12]
    faltam = set()
    for d in [*_partidas(150), *_partidas(60, com_stop=False)]:
        erro = d["erro"] or {}
        for t in [*d["diagnostico"].split("\n"), d["licao"], d["desafio"], *(erro.get(k) for k in ("titulo", "o_que", "porque", "como"))]:
            if t and t not in m and not any(x.fullmatch(t) for x in moldes):
                faltam.add(t)
    fixos = [*MT.PORQUE_2.values(), *(x for v in MT.LICAO_2.values() for x in v), *(x for v in MT._GERAL_2.values() for x in v), *MT._SAIDA.values()]
    assert not faltam and not [x for x in fixos if x not in m]


# ------------------------------------------------------------------------------------------------ nada de futuro
def test_o_futuro_nao_muda_a_avaliacao():
    """A mesma decisão com futuros opostos: mesmas notas, mesmos fatos, mesma qualidade. Só muda o que é mostrado à parte."""
    ant = _subida(40)
    e, a = _boa(ant)
    antes = _serie([e, e + 0.3, e + 0.6])
    ac = [a, fecha(3)]
    sobe = jogar(ant, antes + _serie([e + 0.6, e + 2, e + 4], e + 0.6), ac)
    cai = jogar(ant, antes + _serie([e + 0.6, e - 2, e - 4], e + 0.6), ac)
    x, y = sobe["ops"][0], cai["ops"][0]
    assert {k: v for k, v in x.items() if k != "depois"} == {k: v for k, v in y.items() if k != "depois"}
    assert "chegou ao alvo" in x["depois"] and "Isso não muda a nota" in x["depois"] and x["depois"] != y["depois"]
    assert sobe["notas"] == cai["notas"] and sobe["erro"] == cai["erro"]


def test_a_nota_nao_olha_o_lucro():
    ant = _subida(40)
    e, a = _boa(ant)
    ganha, perde = jogar(ant, _serie([e, e + 1, e + 3]), [a]), jogar(ant, _serie([e, e - 1, e - 2]), [a])
    for k in ("entrada", "risco", "leitura"):
        assert dim(ganha, k)["nota"] == dim(perde, k)["nota"]
    assert ganha["ops"][0]["qualidade"] == perde["ops"][0]["qualidade"] == "boa"


def test_o_grafico_da_analise_e_o_que_estava_na_tela():
    ant, passos = _subida(40), _serie([110, 111, 112, 113, 114, 115], 105)
    g = MM.Grafico(ant, passos, [0, 0, 0, 1, 1, 1], 1.0)
    tela, fechados = g.vista(2)
    assert len(tela) == 41 and tela[-1]["c"] == 111 and len(fechados) == 40                         # candle 1 ainda em formação
    tela, fechados = g.vista(3)
    assert tela == fechados and tela[-1]["c"] == 112
    assert tela[-1] == TB.agrupar(passos[:3], [0, 0, 0])[0]
    e = passos[2]["c"]
    d = jogar(ant, passos, [mercado(3, stop=e - 3, alvo=e + 9, q=10)], grupo=[0, 0, 0, 1, 1, 1])
    assert max(v[1] for v in d["ops"][0]["mini"]["velas"]) < 113 and d["ops"][0]["med"]["vela_entrada"] == 2


def test_o_historico_usado_e_exatamente_o_da_partida():
    """Uma partida inteira do jogo: a linha do tempo refeita é igual às operações oficiais e o Mentor roda dentro do fechamento."""
    import test_trader_corrida as TC
    import trader_dados as TD
    p, cen = TC.partida()
    TB.salvar_estrategia(p, "eu@x.com", {"direcao": "alta", "tipo": "continuacao", "confianca": 3}, None, 0, 1002.0)
    TB.iniciar_replay(p, "eu@x.com", 1002.0)
    TB.registrar_acao(p, cen, "eu@x.com", {"aid": "a1", "tipo": "mercado", "direcao": "alta", "q": 100, "ind": ["rsi", "hack", 7]}, 1002.0 + 2 * TB.SEG_POR_CANDLE + 0.1)
    assert p["acoes"][-1]["ind"] == ["rsi"]                                                        # só nomes conhecidos ficam gravados
    TB.avancar(p, 1002.0 + TB.cfg_de(p)["t_replay_s"] + 1, TD.por_id([cen]))
    m = p["resultados"]["1:eu@x.com"]["mentor"]
    assert m and m["suficiente"] and "sem_stop" in m["tags"] and m["ops"][0]["med"]["duracao_s"] > 0
    n = p["acoes"][-1]["n_rev"]
    rep = cen["candles"][-TB._nrp(p):]
    assert m["ops"][0]["med"]["entrada"] == pytest.approx(rep[n]["o"])


def _aleatorio(r):
    p, c, g = 100.0, [], []
    for i in range(90):
        xs = [p]
        for _ in range(4):
            xs.append(xs[-1] * (1 + r.gauss(0, .002)))
        p = xs[-1]
        c.append({"t": "", "o": xs[0], "h": max(xs), "l": min(xs), "c": p, "v": r.uniform(50, 200)})
        g.append(i // 3)
    return c, g


def test_a_linha_do_tempo_bate_com_o_motor_em_partidas_aleatorias():
    r = random.Random(7)
    for _ in range(300):
        c, g = _aleatorio(r)
        ac = []
        for k in range(r.randint(1, 12)):
            n = r.randint(0, 89)
            px = c[n - 1]["c"] if n else 100.0
            a = {"tipo": r.choice(["mercado"] * 4 + ["limite", "stop_entrada", "definir_stop", "mover_stop", "definir_alvo", "stop_movel", "cancelar", "encerrar"]), "n_rev": n,
                 "direcao": r.choice(["alta", "baixa"]), "q": r.choice([10, 20, 37]), "preco": px * (1 + r.gauss(0, .006)), "dist": px * .004, "qual": r.choice(["stop", "alvo", "todas"])}
            if a["tipo"] in ("limite", "stop_entrada") or r.random() < .4:
                s = 1 if a["direcao"] == "alta" else -1
                a["stop"], a["alvo"] = px * (1 - s * .006), px * (1 + s * .009)
            ac.append(a)
        ac = [{**a, "ordem": i + 1} for i, a in enumerate(sorted(ac, key=lambda a: a["n_rev"]))]
        st = TQ.simular(c, ac, 100.0, CAP, True)
        ops, tr = MM.linha_do_tempo(c, ac, 100.0, CAP, TQ.TAXA_B3, TQ.PASSO_ACAO)
        assert MM.confere(st["trades"], tr) and tr == st["trades"]
        assert sorted(n for o in ops for n in o["trades"]) == [t["n"] for t in tr]
        assert sum(o["real"] for o in ops) == pytest.approx(sum(t["pnl"] for t in tr))


# ------------------------------------------------------------------------------------------------ consistência e rastreabilidade
def _partidas(n, com_stop=True, semente=3):
    r = random.Random(semente)
    for _ in range(n):
        ant, _g = _aleatorio(r)
        pas, g = _aleatorio(r)
        k = ant[-1]["c"] / 100.0
        pas = [{**v, **{x: v[x] * k for x in "ohlc"}} for v in pas]
        i, d = r.randint(0, 70), r.choice(["alta", "baixa"])
        px, s = (pas[i - 1]["c"] if i else ant[-1]["c"]), 1 if d == "alta" else -1
        dist = px * r.uniform(.003, .012)
        a = mercado(i, d, 80, **({"stop": px - s * dist, "alvo": px + s * dist * r.uniform(1.5, 2.5)} if com_stop else {}), ind=["rsi", "macd"])
        yield jogar(ant, pas, [a], {"direcao": d, "tipo": "continuacao"}, grupo=g)


_CONTRARIOS = [("a_favor_tendencia", "contra_tendencia"), ("perto_apoio", "colado_barreira"), ("rompimento_confirmado", "precipitada"), ("rompimento_confirmado", "falso_rompimento"), ("com_volume", "sem_volume"),
               ("stop_curto", "stop_longe"), ("stop_medida", "stop_longe"), ("stop_medida", "stop_curto"), ("rr_bom", "rr_baixo"), ("risco_ok", "risco_alto"), ("stop_respeitado", "stop_afastado"),
               ("stop_respeitado", "sem_stop"), ("saida_justificada", "saida_antecipada"), ("corte_justificado", "corte_sem_sinal"), ("seguiu_plano", "contra_plano"), ("direcao_certa", "direcao_errada"),
               ("padrao_a_favor", "padrao_contra"), ("macd_a_favor", "macd_contra"), ("motivo_confere", "motivo_nao_confere"), ("stop_atras", "stop_na_frente")]


def test_mesma_entrada_mesma_analise_e_sem_contradicao():
    a, b = list(_partidas(120)), list(_partidas(120))
    assert json.dumps(a) == json.dumps(b)
    for d in a:
        for k, o in enumerate(d["ops"]):
            ids = {x["id"] for di in o["dims"] for x in di["fatos"]}
            assert not [c for c in _CONTRARIOS if set(c) <= ids], ids


def test_toda_conclusao_tem_prova():
    vistos = set()
    for d in [*_partidas(120), *_partidas(40, com_stop=False)]:
        for o in d["ops"]:
            for di in o["dims"]:
                pesos = [x for x in di["fatos"] if x["s"] != "i"]
                assert (di["nota"] is None) == (not pesos)
                assert di["nota"] is None or di["nota"] == MT._clamp(MT.BASE + sum(MT.REGRAS[x["id"]][1] for x in pesos))
                for x in pesos:
                    vistos.add(x["id"])
                    assert x["prova"] and x["quando"] in ("entrada", "durante", "saida") and x["vela"] is not None, x
        for k in ("acerto", "erro"):
            assert not d[k] or fato(d, d[k]["id"], d[k]["op"] - 1), k
    assert len(vistos) > 15


def test_clique_ao_acaso_com_stop_nao_vira_boa_decisao():
    """O Mentor antigo dava "boa execução" a 99% destas partidas."""
    ops = [o["qualidade"] for d in _partidas(300) for o in d["ops"]]
    assert ops.count("boa") / len(ops) < .5
    ops = [o["qualidade"] for d in _partidas(60, com_stop=False) for o in d["ops"]]
    assert "boa" not in ops


def test_toda_regra_tem_texto_e_todo_erro_tem_nome_de_habito():
    for k, (d, peso, _g) in MT.REGRAS.items():
        assert d in {x[0] for x in MT.DIMS}
        assert (k in MT.BOM) == (peso > 0) and (k in MT.TXT) == (peso < 0) and (k in MT._NOME_HABITO) == (peso < 0), k


# ------------------------------------------------------------------------------------------------ leitura do gráfico
def test_venda_contra_a_tendencia_de_alta():
    ant = _subida(40)
    e = ant[-1]["c"]
    d = jogar(ant, _parado(e, 3), [mercado(0, "baixa", stop=e + 2, alvo=e - 4)], {"direcao": "baixa", "tipo": "continuacao"})
    assert {"contra_tendencia", "direcao_errada"} <= set(d["tags"]) and "Tendência de alta" in d["ops"][0]["cenario"]


def test_comprar_no_topo_da_lateral_e_no_meio_da_faixa():
    ant = _serie([[101, 102, 103, 102, 101, 100][k % 6] for k in range(39)], 100)                   # de 100 a 103, indo e voltando; para em 103
    d = jogar(ant, _parado(103, 3), [mercado(0, stop=101.0, alvo=107.0)])
    assert "colado_barreira" in d["tags"] and "Preço consolidado numa faixa" in d["ops"][0]["cenario"]
    assert "meio_faixa" in jogar(ant[:-1], _parado(101.5, 3), [mercado(0, stop=99.5, alvo=105.5)])["tags"]


def test_comprar_no_meio_de_uma_queda_forte_nao_e_suporte():
    """O fundo que está sendo feito agora não é região: comprar ali não ganha ponto, e entrar contra a força é apontado."""
    ant = [_vela(100, 100.6) if k % 2 else _vela(100.6, 100) for k in range(35)] + _serie([99, 98.2, 97.6, 96.8, 96.4], 100)
    e = ant[-1]["c"]
    d = jogar(ant, _parado(e, 3), [mercado(0, stop=e - 1.5, alvo=e + 3)])
    assert "contra_forca" in d["tags"] and not fato(d, "perto_apoio") and d["ops"][0]["qualidade"] != "boa"
    volta = ant + _serie([97.5, 97.0, 97.6, 97.1, 96.8], e)                                          # o fundo segurou: agora é região
    d = jogar(volta, _parado(96.8, 3), [mercado(0, stop=95.5, alvo=99.4)])
    assert "fundo recente" in fato(d, "perto_apoio")["texto"]


def test_movimento_esticado():
    ant = [_vela(100 - k * 0.05, 100 - k * 0.05 + 0.02) for k in range(34)] + [_vela(98 + k, 99 + k) for k in range(6)]
    e = ant[-1]["c"]
    assert "esticado" in jogar(ant, _parado(e, 3), [mercado(0, stop=e - 2, alvo=e + 4)])["tags"]


def test_rompimento_sem_volume_atrasado_e_falso():
    base = [_vela(100, 100.6) if k % 2 else _vela(100.6, 100) for k in range(40)]
    fraco = base + [_vela(100.2, 101.3, v=30.0)]
    d = jogar(fraco, _parado(101.3, 3), [mercado(0, stop=100.0, alvo=104.0)])
    assert fato(d, "rompimento_confirmado") and "30%" in fato(d, "sem_volume")["texto"]
    longe = base + [_vela(100.2, 101.3), _vela(101.3, 103), _vela(103, 105)]
    assert "entrada_atrasada" in jogar(longe, _parado(105, 3), [mercado(0, stop=103.0, alvo=109.0)])["tags"]
    falso = base + [_vela(100.2, 101.3), _vela(101.3, 100.3)]
    d = jogar(falso, _parado(100.3, 3), [mercado(0, stop=99.0, alvo=103.0)])
    assert "falso_rompimento" in d["tags"] and not fato(d, "rompimento_confirmado")


def test_ordem_que_entra_no_toque_nao_afirma_confirmacao_nem_erro():
    ant = _subida(40)
    e = ant[-1]["c"]
    linha = round(e + 0.5, 2)
    a = {"tipo": "stop_entrada", "direcao": "alta", "q": 20, "preco": linha, "stop": linha - 1.2, "alvo": linha + 3, "n_rev": 0}
    d = jogar(ant, _serie([e, e + 1, e + 1.2, e + 1.2]), [a], _rompimento(linha))
    assert not {"precipitada"} & set(d["tags"]) and not fato(d, "rompimento_confirmado") and "não dá para dizer" in infos(d, "entrada")


def test_indicadores_batem_com_valores_conhecidos():
    i = MM.indicadores(_serie([100 + k for k in range(40)]))
    assert i["rsi"] == 100.0 and i["macd_hist"] is not None
    assert abs((i["bb_sup"] + i["bb_inf"]) / 2 - sum(100 + k for k in range(20, 40)) / 20) < 1e-9
    assert set(MM.indicadores(_parado(100, 10)).values()) == {None}


def test_macd_a_favor_e_contra():
    pre = [100 + (0.2 if k % 2 else 0) for k in range(30)] + [100 + 0.8 * k - (0.5 if k % 3 == 0 else 0) for k in range(1, 11)]
    ant = _serie(pre, 100)
    e = ant[-1]["c"]
    venda = jogar(ant, _parado(e, 3), [mercado(0, "baixa", stop=e + 2, alvo=e - 4, ind=["macd"])], {"direcao": "baixa"})
    assert "macd_contra" in venda["tags"]
    assert fato(jogar(ant, _parado(e, 3), [mercado(0, stop=e - 2, alvo=e + 4, ind=["macd"])]), "macd_a_favor")


# ------------------------------------------------------------------------------------------------ execução
def test_stop_afastado_e_stop_tirado():
    ant = _subida(40)
    e, a = _boa(ant)
    d = jogar(ant, _serie([e, e - 0.5, e - 0.5, e - 0.5]), [a, {"tipo": "mover_stop", "preco": e - 3, "n_rev": 2}])
    assert d["erro"]["id"] == "stop_afastado" and MT._p(e - 1.2) in d["erro"]["o_que"] and d["ops"][0]["qualidade"] == "ruim"
    assert not fato(d, "stop_respeitado") and fato(d, "stop_afastado")["quando"] == "durante"


def test_stop_colocado_tarde():
    ant = _subida(40)
    e = ant[-1]["c"]
    ac = lambda n: [mercado(0), {"tipo": "definir_stop", "preco": e - 1.2, "n_rev": n}]  # noqa: E731
    assert "stop_tarde" in jogar(ant, _parado(e, 10), ac(8))["tags"]                                  # 20 segundos sem proteção
    assert "stop_tarde" not in jogar(ant, _parado(e, 10), ac(2))["tags"]


def test_saidas_parciais_sao_uma_operacao_so():
    ant = _subida(40)
    e, a = _boa(ant)
    d = jogar(ant, _serie([e, e + 1, e + 1, e + 3, e + 3]), [a, fecha(2, q=20)])
    assert len(d["ops"]) == 1 and d["ops"][0]["med"]["partes"] == 2 and d["ops"][0]["trades"] == [1, 2]


def test_aumentar_no_prejuizo():
    ant = _subida(40)
    e, a = _boa(ant)
    d = jogar(ant, _serie([e, e - 0.5, e - 0.6, e - 0.6]), [a, mercado(2, q=30)])
    assert "aumentou_perdendo" in d["tags"] and len(d["ops"]) == 1


def test_contra_o_proprio_plano_e_limite_de_perda():
    ant = _subida(40)
    e = ant[-1]["c"]
    d = jogar(ant, _parado(e, 3), [mercado(0, stop=e - 1.2, alvo=e + 2.4)], {"direcao": "baixa"}, {"limite_atingido": True})
    assert {"contra_plano", "limite"} <= set(d["tags"]) and d["qualidade"] == "ruim"


def test_medidas_de_excursao_e_duracao():
    ant = _parado(100, 40)
    d = jogar(ant, _serie([101, 103, 98, 100, 100], 100), [mercado(0, stop=95.0, alvo=110.0), fecha(4)])
    m = d["ops"][0]["med"]
    assert m["entrada"] == 100 and m["saida"] == 100 and m["duracao_s"] == 10.0 and m["velas"] == 5
    assert m["favor_pct"] == pytest.approx(3.1) and m["contra_pct"] == pytest.approx(2.1) and m["queda"] == pytest.approx(250)      # de +150 a −100


def test_risco_alto_pelo_tamanho_e_pelo_stop():
    ant = _subida(40)
    e = ant[-1]["c"]
    d = jogar(ant, _parado(e, 3), [mercado(0, stop=e - 40, alvo=e + 80, q=100)])
    assert "risco_alto" in d["tags"] and "40%" in fato(d, "risco_alto")["texto"]
    assert fato(jogar(ant, _parado(e, 3), [mercado(0, stop=e - 1.2, alvo=e + 2.4, q=10)]), "risco_ok")


def test_sem_operacoes():
    d = jogar(_subida(30), _parado(100, 3), [])
    assert d["suficiente"] is False and d["tags"] == ["sem_operacao"] and d["desafio"]


def test_oportunidade_de_fora_nao_muda_nota_nem_tag():
    ant = _subida(40)
    topo = max(v["h"] for v in ant[-20:])
    rep = [_vela(ant[-1]["c"], topo + 1, v=500.0)] + _parado(topo + 1, 8)
    d = jogar(ant, rep, [mercado(5, stop=topo, alvo=topo + 4)])
    assert d["fora"] and "candle 1" in d["fora"]["texto"] and "fora" not in d["tags"]


# ------------------------------------------------------------------------------------------------ "Por que entrou?"
def test_motivo_confere_nao_confere_e_intuicao():
    ant = _subida(40)
    e, a = _boa(ant)
    assert fato(jogar(ant, _parado(e, 3), [a], motivos=[{"n": 1, "m": "tendencia"}]), "motivo_confere")
    v = mercado(0, "baixa", stop=e + 2, alvo=e - 4)
    assert "motivo_nao_confere" in jogar(ant, _parado(e, 3), [v], {"direcao": "baixa"}, motivos=[{"n": 0, "m": "tendencia"}])["tags"]
    assert "intuicao" in jogar(ant, _parado(e, 3), [a], motivos=[{"n": 1, "m": "intuicao"}])["tags"]
    assert "intuicao" not in jogar(ant, _parado(e, 3), [a], motivos=[{"n": 15, "m": "intuicao"}])["tags"]     # resposta longe da entrada


def test_registrar_motivo_valida_e_nao_mexe_nas_acoes():
    p = {"jogadores": ["eu"], "fase": "fim", "rodada": 1, "versao": 1}
    with pytest.raises(TB.ErroTrader):
        TB.registrar_motivo(p, "eu", "chute", 0)
    with pytest.raises(TB.ErroTrader):
        TB.registrar_motivo(p, "outro", "tendencia", 0)


# ------------------------------------------------------------------------------------------------ regras antigas (sem lista de ações)
def test_partida_antiga_so_com_o_que_o_trade_guardou():
    ant = _subida(40)
    e = ant[-1]["c"]
    t = {"n": 1, "direcao": "alta", "entrada": e, "i_entrada": 0, "saida": e + 1, "i_saida": 2, "motivo": "manual", "com_stop": True, "stop": e - 3, "alvo": e + 4, "stop_ini": e - 1.2, "afrouxou": 2}
    d = MT.diagnosticar([t], _serie([e, e + 1, e + 1]), EST, {"fin": {"pnl_bruto": 5}}, ant=ant)
    assert d["erro"]["id"] == "stop_afastado" and d["ops"][0]["med"]["queda"] is None


def test_motor_registra_stop_afastado_na_operacao():
    st = {"pos": None, "pend": None, "trades": [], "bloq": False, "ignoradas": 0, "limite_x": 1.0}
    TB._aplicar(st, {"tipo": "mercado", "direcao": "alta", "stop": 98.0, "alvo": 104.0}, 100.0, 1)
    TB._aplicar(st, {"tipo": "mover_stop", "preco": 97.0}, 99.0, 2)
    TB._aplicar(st, {"tipo": "mover_stop", "preco": 99.5}, 101.0, 3)    # a favor: não conta
    TB._aplicar(st, {"tipo": "encerrar"}, 101.0, 4)
    t = st["trades"][0]
    assert t["afrouxou"] == 1 and t["stop_ini"] == 98.0 and t["stop"] == 99.5 and t["alvo"] == 104.0


def test_partida_com_quantidade_guarda_stop_inicial_e_afastamento():
    p = {"direcao": "alta", "stop": None}
    for x in (98.0, 99.0, 97.0):
        TQ._anota_stop(p, x)
        p["stop"] = x
    assert p["stop_ini"] == 98.0 and p["afrouxou"] == 1


# ------------------------------------------------------------------------------------------------ memória
TODAS = ["leitura", "entrada", "risco", "execucao"]


def _hist(seq, av=TODAS, notas=None, tipo="rompimento", ops=(1.0,)):
    h = []
    for k, tags in enumerate(seq):
        h, _ = MT.registrar(h, f"p{k}", tags, notas[k] if notas else None, tipo, list(ops), av)
    return h


def test_habito_so_com_partidas_suficientes():
    s = ["saida_antecipada"]
    p = MT.padroes(_hist([s, s, s, s]))
    assert p["habitos"] == [] and p["faltam"] == 1                                               # quatro partidas ainda não bastam
    p = MT.padroes(_hist([s, [], s, [], s, []]))
    assert p["habitos"][0]["id"] == "saida_antecipada" and "3 das últimas 6" in p["habitos"][0]["texto"] and p["foco"]["id"] == "saida_antecipada"
    assert MT.padroes(_hist([s, [], [], [], [], []]))["habitos"] == []                               # uma vez nunca vira recorrente
    assert MT.padroes(_hist([s, [], s, [], s, []], av=["risco"]))["habitos"] == []                  # partidas em que não dava para avaliar não contam


def test_recomendacao_muda_quando_o_jogador_evolui():
    h = _hist([["sem_stop"]] * 4 + [["precipitada"]] * 3)
    p = MT.padroes(h)
    assert [x["id"] for x in p["habitos"]] == ["precipitada"] and p["evolucao"][0]["id"] == "sem_stop"


def test_perfil_boa_leitura_com_risco_fraco():
    n = [[{"id": "tendencia", "valor": 85}, {"id": "risco", "valor": 40}]] * 5
    p = MT.padroes(_hist([[]] * 5, notas=n))
    assert p["perfil"]["forte"] == "leitura" and p["perfil"]["fraco"] == "risco" and p["foco"]["id"] == "risco"


def test_historico_nao_duplica_e_tem_tamanho_maximo():
    h, novo = MT.registrar([], "x", ["a"])
    h, novo2 = MT.registrar(h, "x", ["a"])
    assert novo and not novo2 and len(h) == 1
    h = _hist([[]] * (MT.HIST_MAX + 10))
    assert len(h) == MT.HIST_MAX
    assert MT.registrar(h, h[-1]["pid"], []) == (h, False)


def _notas(vs):
    return [[{"id": "risco", "valor": v}] for v in vs]


def test_nota_que_subiu_aparece_com_numeros():
    n = MT.evolucao_numeros(_hist([[]] * 6, notas=_notas([30, 40, 50, 70, 80, 90])))["notas"][0]
    assert n["id"] == "risco" and n["de"] == 40 and n["para"] == 80 and "subiu de 40 para 80" in n["texto"]
    ev = MT.evolucao_numeros(_hist([[]] * 5, notas=_notas([30, 90, 90, 90, 90])))
    assert ev["notas"] == [] and ev["expectativa"] is None and ev["estrategia"] is None


def test_melhor_estrategia_so_com_3_partidas_de_cada():
    h = _hist([[]] * 3, ops=[2.0])
    for k in range(3):
        h, _ = MT.registrar(h, f"c{k}", [], None, "continuacao", [-1.0])
    ev = MT.evolucao_numeros(h)
    assert ev["estrategia"]["id"] == "rompimento" and "3 partidas" in ev["estrategia"]["texto"]


def test_expectativa_so_com_20_operacoes():
    assert MT.evolucao_numeros(_hist([[]] * 6, ops=[2.0, -1.0, 1.0]))["expectativa"] is None    # 18 operações
    e = MT.evolucao_numeros(_hist([[]] * 7, ops=[2.0, -1.0, 1.0]))["expectativa"]              # 21 operações
    assert e["ops"] == 21 and e["acerto"] == 67 and e["valor"] > 0
