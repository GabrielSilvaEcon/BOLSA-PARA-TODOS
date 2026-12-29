"""Administrador: TC infinito (compra sem gastar, tudo no livro) e fora de todos os rankings. Para os outros jogadores nada muda."""
import pytest

import api.main as API
import banco
import contas
import estudo_ranking as ER
import jogos as J
import tickercoins as TC
import trofeus as TF
from test_api import EU, cli  # noqa: F401

ELE = "rival@x.com"
MEU = "id-" + EU
ITEM = "com_estatua"


def _vira_admin():
    banco.sis_atualizar_conta(MEU, {"papel": "admin"})
    contas._ADMINS["lista"] = None


def _compra(cli, req, pid=ITEM):
    return cli.post("/loja/comprar", json={"pid": pid, "req": req})


def test_jogador_comum_nao_tem_tc_infinito(cli):
    assert not TC.infinito(MEU) and TC.saldo(MEU) == TC.saldo_real(MEU) < TC.produto(ITEM)["preco"]
    assert _compra(cli, "a").status_code == 400


def test_admin_compra_sem_gastar_e_a_compra_fica_no_livro(cli):
    TC.creditar(MEU, 7, "teste", "x", "k1")
    _vira_admin()
    assert cli.get("/eu").json()["moedas"] == cli.get("/loja").json()["saldo"] == TC.SALDO_INFINITO
    assert _compra(cli, "a").status_code == 200
    assert TC.saldo(MEU) == TC.SALDO_INFINITO and TC.saldo_real(MEU) == 7 and TC.conferir_saldo(MEU)["ok"]
    lin = TC.historico(MEU)[0]
    assert lin["delta"] == 0 and lin["dados"]["sem_custo"] == TC.produto(ITEM)["preco"] and "administrador" in lin["descricao"]
    assert any(c["produto_id"] == ITEM for c in TC.beneficios_ativos(MEU))
    assert _compra(cli, "b").status_code == 400                                     # já tem o item: não compra de novo


def test_quem_deixa_de_ser_admin_perde_na_hora_mesmo_com_a_lista_guardada(cli):
    _vira_admin()
    assert TC.infinito(MEU)
    banco.sis_atualizar_conta(MEU, {"papel": "usuario"})                            # a lista de 1 minuto ainda tem a conta
    assert MEU in contas.admins() and not TC.infinito(MEU)
    assert _compra(cli, "a").status_code == 400


def test_admin_pelo_email_dos_secrets_tambem_vale(cli, monkeypatch):
    real = banco.secrets_secao
    monkeypatch.setattr(banco, "secrets_secao", lambda n: {"emails": EU} if n == "admin" else real(n))
    assert TC.infinito(MEU) and contas.fora_do_ranking() == {EU}


def test_reembolso_da_loja_do_celular_sai_do_saldo_de_verdade(cli):
    TC.creditar(MEU, 50, "compra", "x", "k1")
    _vira_admin()
    TC.debitar(MEU, 30, "reembolso", "Reembolso", "r1")
    assert TC.saldo_real(MEU) == 20


@pytest.fixture
def gente(cli):
    from test_perfil_foto import _contas
    _contas(banco, ELE)
    temp, sem = API._temporada(), ER.semana_id(API._agora_brt().date())
    for i, e in enumerate((EU, ELE)):
        d = J.vazio()
        d["apelido"] = e[:4]
        d[J.TRADE].update(pts=50 - i, partidas=5, vitorias=2, melhor=3.0)
        d[J.TICKER].update(v=9 - i, e=0, d=1)
        banco.sis_estado_gravar(e, J.CH_PLACAR, d)
        t = TF.vazio(temp)
        t["trade"].update(t=500 - i, max=500, n=20)
        t["ticker"].update(t=500 - i, max=500, n=20)
        banco.sis_estado_gravar(e, API.CHAVE_TROFEUS, t)
    return sem


def _emails(cli, url):
    r = cli.get(url)
    assert r.status_code == 200, r.text
    d = r.json()
    return len(d["linhas"]), any(x.get("eu") for x in d["linhas"]), (d["linhas"] or [{}])[0].get("pos")


@pytest.mark.parametrize("url", ["/ranking/trade", "/ranking/ticker", "/ranking/trade/tela", "/ranking/ticker/tela", "/ranking/ticker/tela?metrica=vitorias"])
def test_admin_sai_dos_rankings_e_os_outros_sobem(cli, gente, url):
    n, estou, _ = _emails(cli, url)
    assert n == 2 and estou
    _vira_admin()
    assert _emails(cli, url) == (1, False, 1)


def test_admin_fora_da_semana_do_estudo_do_torneio_e_do_torneio_da_hora(cli, gente, monkeypatch):
    monkeypatch.setattr(ER, "pts_da_semana", lambda d, s: 10)
    for e in (EU, ELE):
        banco.sis_estado_gravar(e, ER.CHAVE, {"x": 1})
    banco.cfg_gravar(API.CHAVE_TRH.format(hora="H", h="1"), {"email": EU, "lucro": 9})
    assert _emails(cli, "/ranking/estudo/tela")[:2] == (2, True) and _emails(cli, "/ranking/semana/tela")[1] and len(API._trh_classificacao("H")) == 1
    _vira_admin()
    assert _emails(cli, "/ranking/estudo/tela")[:2] == (1, False)
    assert _emails(cli, "/ranking/semana/tela")[:2] == (0, False)
    assert API._trh_classificacao("H") == [] and EU not in [e for e, _ in API._trof_todos()]
