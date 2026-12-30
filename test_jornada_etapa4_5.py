"""Etapa 4 (revisão, meta e frase da meta) e Etapa 5 (conteúdo completo da jornada). Sem Streamlit real."""
import sys
from collections import Counter
from datetime import datetime, timezone
from unittest.mock import MagicMock

try:
    import streamlit  # noqa: F401
except ImportError:
    sys.modules["streamlit"] = MagicMock()
sys.modules.setdefault("conta_app", MagicMock())          # a tela de conta não é necessária para estes testes

import streamlit as st

import edu_conteudo as E
import educacao as ED
import jornada as JO
import jornada_conteudo as J
from test_jornada import _certo


def test_toda_aula_tem_uma_licao_e_toda_licao_esta_em_uma_unidade():
    # toda aula da biblioteca tem a sua lição; as áreas novas do Aprender (aprender_*.py) trazem aulas próprias, também uma por lição
    novas = {a["id"] for m in J.MODULOS_NOVOS for a in m.AULAS}
    assert {l["aula"] for l in J.LICOES if not l.get("desafio")} == ({a["id"] for a in E.AULAS} - J.AULAS_SUBSTITUIDAS) | novas   # aulas antigas trocadas por aula nova saem da conta
    assert all(a in E.POR_ID for a in novas)
    em_unidades = [lid for u in J.UNIDADES for lid in u["licoes"]]
    assert sorted(em_unidades) == sorted(J.LICAO_POR_ID) and len(em_unidades) == len(set(em_unidades))


def test_licoes_curtas_e_variadas():
    for l in J.LICOES:
        n = len(l["exercicios"])                       # formato novo (tem cartão de abertura): 8 perguntas, e 10 no Desafio que fecha a trilha
        assert n == (10 if l.get("desafio") else 8) if l.get("cartao") else 5 <= n <= 6, l["id"]
        if l["unidade"] != "ue_economizar":            # Economizar segue formato fixo pedido: 4 de resposta única + 1 múltipla
            assert len(Counter(e["tipo"] for e in l["exercicios"])) >= 3, l["id"]
    ids = [e["id"] for l in J.LICOES for e in l["exercicios"]]
    assert len(ids) == len(set(ids))


def test_perguntas_nao_se_repetem_e_opcoes_sao_distintas():
    ps = [e["pergunta"] for l in J.LICOES for e in l["exercicios"] if l["unidade"] != "ue_economizar"]
    assert len(ps) == len(set(ps))
    for l in J.LICOES:
        for e in l["exercicios"]:
            if e["tipo"] in ("escolha", "completar"):
                assert len(set(e["opcoes"])) == len(e["opcoes"]) >= (2 if e.get("tocar") else 3), e["id"]      # tocar numa de duas linhas
            if e["tipo"] == "pares":
                assert len({a for a, _ in e["pares"]}) == len(e["pares"]) and len({b for _, b in e["pares"]}) == len(e["pares"]), e["id"]


def test_a_resposta_certa_nao_e_sempre_a_primeira_opcao():
    """Evita um vício do conteúdo: se todas as certas fossem a opção 0, dava para acertar sem ler."""
    pos = Counter(e["correta"] for l in J.LICOES for e in l["exercicios"] if e["tipo"] in ("escolha", "completar"))
    assert len(pos) >= 2


def test_jornada_inteira_em_ordem_libera_uma_proxima_por_vez():
    p = ED.novo_progresso()
    agora = datetime(2026, 11, 9, 12, 0, tzinfo=timezone.utc)
    for u in J.UNIDADES:
        for lid in u["licoes"]:
            proximas = [l["id"] for un in JO.mapa(p) for l in un["licoes"] if l["estado"] == "proxima"]
            assert proximas == [lid]
            s = JO.iniciar_sessao(lid)
            while not JO.terminada(s):
                ok, s = JO.responder(s, _certo(JO.exercicio_atual(s)))
            p, r = JO.concluir_sessao(p, s, agora)
    assert all(un["completa"] for un in JO.mapa(p)) and not [l for un in JO.mapa(p) for l in un["licoes"] if l["estado"] == "proxima"]


# ------------------------------------------------------------------ Etapa 4: revisão, meta, frase
def _estado():
    st.session_state = {}
    caixa = {"p": ED.novo_progresso()}
    return caixa, (lambda: caixa["p"]), (lambda p: caixa.update(p=p))


if __name__ == "__main__":
    for nome, f in list(globals().items()):
        if nome.startswith("test_"):
            f()
            print("ok", nome)
