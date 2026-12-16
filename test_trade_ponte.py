"""Ponte Carteira → Trade: resgate (saldo baixo, 1x/semana) e dividendos da semana passada. O dinheiro só muda de lugar."""
from datetime import datetime, timezone

import pytest

import banco
import trade_ponte as TP
import trader_carteira as TCA
import wallet_game as WG
from test_trader_mesa import banco_isolado, _contas

QUA = datetime(2026, 12, 16, 15, tzinfo=timezone.utc)        # quarta; semana começa 14/12
SEG_SEGUINTE = datetime(2026, 12, 21, 15, tzinfo=timezone.utc)


@pytest.fixture
def carteira(monkeypatch):
    """Carteira de mentira por cima do livro real: caixa = base + soma dos lançamentos do livro."""
    base = {"caixa": 4_000.0, "ext": [{"d": "2026-12-08", "tipo": "provento", "v": 120.0},
                                      {"d": "2026-12-01", "tipo": "provento", "v": 999.0},    # semana retrasada: não conta
                                      {"d": "2026-12-15", "tipo": "provento", "v": 50.0}]}    # esta semana: só na próxima

    def caixa():
        return base["caixa"] + sum(float(c["valor"]) for c in WG.creditos_do_email("ana"))
    monkeypatch.setattr(WG, "sincronizar", lambda e, hoje=None: {"caixa": caixa(), "ext": base["ext"]})
    monkeypatch.setattr(WG, "caixa_livre", lambda e, piso_jogo_pct=0.03: {"livre": max(0.0, caixa())})
    monkeypatch.setattr(WG, "_participa", lambda e: True)
    with banco_isolado():
        _contas(("ana",))
        yield caixa


def test_resgate_so_com_saldo_baixo_completa_ate_10_mil_uma_vez_por_semana(carteira):
    with pytest.raises(TP.ErroPonte, match="abaixo"):
        TP.resgatar("ana", QUA)                                     # começa com 10.000
    TCA.lancar_trade("ana", "p1", -8_000.0)                         # saldo 2.000
    assert TP.situacao("ana", QUA)["resgate"]["pode"]
    r = TP.resgatar("ana", QUA)
    assert r["transferido"] == 4_000.0 and r["saldo_trade"] == 6_000.0   # só o que tinha livre na Carteira
    assert carteira() == 0.0                                        # saiu da Carteira: nada foi criado
    with pytest.raises(TP.ErroPonte, match="já fez"):
        TP.resgatar("ana", QUA)
    assert TCA.saldo_trade("ana") == 6_000.0


def test_resgate_sem_caixa_livre_avisa(carteira, monkeypatch):
    monkeypatch.setattr(WG, "caixa_livre", lambda e, piso_jogo_pct=0.03: {"livre": 0.0})
    TCA.lancar_trade("ana", "p1", -8_000.0)
    with pytest.raises(TP.ErroPonte, match="caixa livre"):
        TP.resgatar("ana", QUA)


def test_dividendos_da_semana_passada_vao_para_o_trade_uma_vez(carteira):
    assert TP.situacao("ana", QUA)["dividendos"]["valor"] == 120.0
    r = TP.mandar_dividendos("ana", QUA)
    assert r["transferido"] == 120.0 and r["saldo_trade"] == 10_120.0
    assert carteira() == 3_880.0
    with pytest.raises(TP.ErroPonte, match="já foram"):
        TP.mandar_dividendos("ana", QUA)
    assert TP.situacao("ana", SEG_SEGUINTE)["dividendos"]["valor"] == 50.0   # semana nova, dividendos novos


def test_transferencia_que_caiu_no_meio_termina_no_proximo_pedido_sem_duplicar(carteira, monkeypatch):
    TCA.lancar_trade("ana", "p1", -8_000.0)
    orig = TCA.lancar_trade
    monkeypatch.setattr(TCA, "lancar_trade", lambda *a: (_ for _ in ()).throw(RuntimeError("caiu")))
    with pytest.raises(RuntimeError):
        TP.resgatar("ana", QUA)
    monkeypatch.setattr(TCA, "lancar_trade", orig)
    assert carteira() == 0.0 and TCA.saldo_trade("ana") == 2_000.0          # saiu da Carteira, não chegou
    assert TP.resgatar("ana", QUA)["transferido"] == 4_000.0                 # o próximo pedido termina
    assert TCA.saldo_trade("ana") == 6_000.0
    with pytest.raises(TP.ErroPonte, match="já fez"):
        TP.resgatar("ana", QUA)
    assert TCA.saldo_trade("ana") == 6_000.0


def test_sem_carteira_aberta_nao_resgata_nada(carteira, monkeypatch):
    monkeypatch.setattr(WG, "_participa", lambda e: False)
    TCA.lancar_trade("ana", "p1", -8_000.0)
    s = TP.situacao("ana", QUA)
    assert not s["tem_carteira"] and not s["resgate"]["pode"] and s["resgate"]["valor"] == 0
    with pytest.raises(TP.ErroPonte, match="Carteira"):
        TP.resgatar("ana", QUA)
    assert carteira() == 4_000.0 and TCA.saldo_trade("ana") == 2_000.0


def test_transferencia_e_retirada_nao_prejuizo_no_retorno():
    import competicao as C
    est = {"caixa": 20_000.0, "apt": 0.0, "ext": []}
    novo, n = C.aplicar_creditos(est, [{"chave": "ponte:resgate:ana:2026-12-14", "tipo": "ponte", "valor": -7_650.0, "dia": "2026-12-16"}])
    assert n == 1 and novo["caixa"] == 12_350.0 and novo["apt"] == -7_650.0
    assert C._liq({"p": novo["caixa"], "a": novo["apt"]}) == 20_000.0         # patrimônio sem aportes/retiradas: igual, retorno 0%


def test_chaves_da_ponte_nao_somem_do_saldo_do_trade(carteira):
    TCA.lancar_trade("ana", "ponte:resgate:ana:x", 1.0)
    for i in range(400):
        TCA.lancar_trade("ana", f"p{i}", 0.0)
    assert not TCA.lancar_trade("ana", "ponte:resgate:ana:x", 1.0)
