"""As 8 trilhas da vida real (banco, salário, você e o dinheiro, planos, contas, direitos, imposto e seguros): lugar, formato e cuidados."""
import re
from collections import Counter

import aprender_areas as AA
import aprender_vida_compras as VC
import aprender_vida_financas as VF
import aprender_vida_protecao as VP
import edu_conteudo as E
import jornada as JO
import jornada_conteudo as J
from aprender_caderno import Caderno
from aprender_caderno import E as Escolha

ONDE = {"uv_banco": ("financas", 4), "uv_salario": ("financas", 5), "uv_mente": ("financas", 4), "uv_planos": ("financas", 4),
        "uv_contas": ("economizar", 5), "uv_direitos": ("economizar", 4), "uv_ir": ("especializacoes", 5), "uv_seguros": ("especializacoes", 5)}
LICOES = [l for m in (VF, VC, VP) for l in m.LICOES]


def test_cada_trilha_na_categoria_certa():
    assert {u["id"] for m in (VF, VC, VP) for u in m.UNIDADES} == set(ONDE)
    for uid, (area, n) in ONDE.items():
        u = J.UNIDADE_POR_ID[uid]
        assert AA.area_da_unidade(uid) == area and len(u["licoes"]) == n + 1 and u["licoes"][-1] == "l_desafio_" + uid
        assert uid in AA.ORDEM_TRILHAS[area]


def test_licoes_completas_e_variadas():
    for l in LICOES:
        ex = l["exercicios"]
        assert len(ex) == (10 if l.get("desafio") else 8) and 40 <= len(l["cartao"]) <= 200, l["id"]
        assert len({e["tipo"] for e in ex}) >= 5, l["id"]
        if not l.get("desafio"):
            t = E.POR_ID[l["aula"]]["iniciante"]
            assert len(t) >= 500 and t.split("\n\n")[-1].startswith("**Em uma frase:**"), l["id"]
        for e in ex:
            assert len(e["explicacao"]) > 20 and e["validado"] and all(E.FONTES[f][1].startswith("https://") for f in e["fonte"]), e["pergunta"]
            if e["tipo"] in ("escolha", "completar") and not e.get("tocar"):
                assert len(set(e["opcoes"])) == 4, e["pergunta"]
            if e["tipo"] == "completar":
                assert e["pergunta"].count("___") == 1
            if e["tipo"] == "multipla":
                assert JO.corrigir(e, e["correta"]) and not JO.corrigir(e, list(range(len(e["opcoes"]))))
            if e["tipo"] == "ordenar":
                assert len(set(e["itens"])) == len(e["itens"])


def test_resposta_certa_espalhada_sem_trocar_de_texto():
    k = Caderno("2026-12-31")
    k.trilha("x", "financas", "X", "x", "x", "x", "x")
    k.licao("l_x", "X", "x", "x", "iniciante", "cvm", "c", "t", *[Escolha(f"p{i}", "certa|b|c|d", "x") for i in range(16)])
    es = k.licoes[0]["exercicios"]
    assert all(e["opcoes"][e["correta"]] == "certa" for e in es) and set(Counter(e["correta"] for e in es).values()) == {4}


def test_sem_marca_sem_promessa_e_sem_limite_que_vence():
    tudo = " ".join([l["cartao"] + " " + (E.POR_ID[l["aula"]]["iniciante"] if l.get("aula") else "") for l in LICOES])
    assert not re.search(r"R\$|Nubank|Netflix|Uber|Spotify|\bVivo\b|\bClaro\b|ganhe dinheiro", tudo)
    aposta = E.POR_ID["av_mt_apostas"]["iniciante"]
    assert "Não é renda, e não é investimento" in aposta and "autoexclusão" in aposta


def test_contas_das_perguntas():
    """As perguntas com número: a resposta marcada é o resultado da conta."""
    certa = {e["pergunta"]: e["opcoes"][e["correta"]] for l in LICOES for e in l["exercicios"] if e["tipo"] == "escolha" and not e.get("tocar")}
    n = lambda trecho: next(v for p, v in certa.items() if trecho in p)
    assert n("Rui paga um pacote de 30") == str(30 * 12) and n("Um pacote custa 25") == str(25 * 24)
    assert n("Com salário de 2.000, quanto a empresa") == str(2000 * 8 // 100) and n("Gil ganha 5.000") == "3.250"
    assert n("Um aparelho de 1.000 watts") == "90 kWh" and n("O carro de Olga") == "6.600" and n("O sofá novo") == "1.100"
    assert n("Conserto de 8.000") == "2.500" and n("Bruna teve 2.000") == "600" and n("cobrir 3 anos") == "108.000"
