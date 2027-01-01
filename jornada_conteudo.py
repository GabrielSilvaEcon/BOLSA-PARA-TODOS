"""Jornada de educação financeira (estilo Duolingo) — SÓ DADOS. A lógica fica em jornada.py.

Tipos de exercício e campos:
- escolha:   pergunta, opcoes, correta (índice), explicacao
- completar: pergunta com "___", opcoes, correta (índice), explicacao
- vf:        pergunta (afirmação), correta (True/False), explicacao
- ordenar:   pergunta, itens (JÁ NA ORDEM CORRETA; a tela embaralha), explicacao
- pares:     pergunta, pares [(a, b), ...], explicacao

Ícones: cada unidade/lição usa `icone_svg` (nome em jornada_icones.py); `icone` (emoji) fica só como reserva.
Regras: números de exemplo são HIPOTÉTICOS e dizem isso; nada recomenda compra ou venda.
"""
from __future__ import annotations

TIPOS = ("escolha", "completar", "vf", "ordenar", "pares", "multipla")

UNIDADES = [
    dict(id="u_inicio", titulo="Primeiros passos", icone="🌱", icone_svg="broto", cor="#2DD4A0",
         descricao="Retorno, risco, juros compostos, inflação e reserva de emergência.",
         licoes=["l_risco", "l_juros", "l_inflacao", "l_reserva"]),
    dict(id="u_rf", titulo="Renda fixa", icone="🏦", icone_svg="cofre", cor="#4DA3FF",
         descricao="Como funciona, quem garante e como comparar títulos.",
         licoes=["l_rf_como", "l_rf_taxa"]),
    dict(id="u_onde", titulo="Onde investir", icone="📊", icone_svg="grafico", cor="#FFB84D",
         descricao="Ações, FIIs, ETFs, fundos e criptomoedas.",
         licoes=["l_acoes", "l_fiis", "l_etfs", "l_fundos", "l_cripto"]),
    dict(id="u_carteira", titulo="Montando a carteira", icone="🧩", icone_svg="escudo", cor="#B07CFF",
         descricao="Diversificação, alocação e acompanhamento.",
         licoes=["l_div2", "l_carteira"]),
    dict(id="u_analise", titulo="Análise fundamentalista", icone="🔍", icone_svg="predio", cor="#FF6B8A",
         descricao="O negócio, o lucro, a dívida, os indicadores, os dividendos e o preço justo.",
         licoes=["lfu_intro", "lfu_negocio", "lfu_lucro", "lfu_divida", "lfu_multiplos", "lfu_roe", "l_ind", "l_div", "l_val", "l_fa"]),
    dict(id="u_riscos", titulo="Risco na prática", icone="🌊", icone_svg="alvo", cor="#FF9B3D",
         descricao="Tipos de risco, Sharpe e drawdown.",
         licoes=["l_risc1", "l_risc2"]),
    dict(id="u_imp", titulo="Impostos", icone="🧾", icone_svg="livro", cor="#C5B3FF",
         descricao="Como os investimentos são tributados.",
         licoes=["l_trib"]),
]

LICOES = [
    dict(id="l_risco", unidade="u_inicio", titulo="Retorno e risco", icone="⚖️", icone_svg="balanca", aula="fund_1", exercicios=[
        dict(tipo="escolha", pergunta="Um investimento promete ganho muito alto e \"sem risco\". O que fazer?",
             opcoes=["Aproveitar rápido, antes que acabe", "Desconfiar: retorno maior costuma vir com risco maior",
                     "Confiar se um amigo indicou", "Investir tudo de uma vez"], correta=1,
             explicacao="Retorno e risco andam juntos. Promessa de ganho alto e garantido é o sinal clássico de fraude ou de risco escondido."),
        dict(tipo="vf", pergunta="Retorno esperado maior costuma vir acompanhado de risco maior.", correta=True,
             explicacao="É a relação básica entre risco e retorno: quem aceita mais incerteza espera ser compensado."),
        dict(tipo="completar", pergunta="Risco é a chance de o resultado ser ___ do esperado.",
             opcoes=["diferente", "igual", "garantido", "menor só para os outros"], correta=0,
             explicacao="Risco é a incerteza: o resultado pode ficar acima ou abaixo do esperado."),
        dict(tipo="pares", pergunta="Ligue cada conceito ao seu significado.",
             pares=[("Retorno", "Quanto o dinheiro rendeu"),
                    ("Risco", "Chance de o resultado fugir do esperado"),
                    ("Liquidez", "Rapidez para virar dinheiro sem perda relevante")],
             explicacao="Retorno, risco e liquidez são as três perguntas básicas antes de qualquer investimento."),
        dict(tipo="vf", pergunta="Se alguém garante ganho alto, o investimento é seguro.", correta=False,
             explicacao="Garantia de ganho alto é alerta de golpe. Na dúvida, consulte as fontes oficiais, como a CVM."),
    ]),
    dict(id="l_juros", unidade="u_inicio", titulo="Juros compostos", icone="📈", icone_svg="grafico", aula="juros_1", exercicios=[
        dict(tipo="escolha", pergunta="No juro composto, os juros de cada período são calculados sobre...",
             opcoes=["só o valor inicial", "o valor inicial mais os juros já acumulados", "só os aportes novos", "nenhum valor"],
             correta=1, explicacao="É o \"juro sobre juro\": a base de cálculo cresce a cada período."),
        dict(tipo="escolha", pergunta="Exemplo hipotético: R$ 1.000 rendendo 10% ao ano, a juros compostos. Quanto após 2 anos?",
             opcoes=["R$ 1.200", "R$ 1.210", "R$ 1.100", "R$ 1.020"], correta=1,
             explicacao="1.000 × 1,10 = 1.100 no 1º ano; 1.100 × 1,10 = 1.210 no 2º. No juro simples seriam R$ 1.200."),
        dict(tipo="ordenar", pergunta="Exemplo hipotético (10% ao ano): coloque os saldos de R$ 1.000 em ordem, do início ao ano 3.",
             itens=["R$ 1.000 (início)", "R$ 1.100 (ano 1)", "R$ 1.210 (ano 2)", "R$ 1.331 (ano 3)"],
             explicacao="Cada ano multiplica o saldo anterior por 1,10, então o ganho em reais aumenta a cada ano."),
        dict(tipo="vf", pergunta="Começar a investir mais cedo tende a aumentar o efeito dos juros compostos.", correta=True,
             explicacao="Mais tempo significa mais períodos de juro sobre juro."),
        dict(tipo="completar", pergunta="No juro composto, o dinheiro cresce em reais cada vez ___ ao longo do tempo.",
             opcoes=["mais rápido", "mais devagar", "igual", "para trás"], correta=0,
             explicacao="A base de cálculo aumenta, então o valor dos juros em reais também aumenta."),
    ]),
    dict(id="l_inflacao", unidade="u_inicio", titulo="Inflação", icone="🛒", icone_svg="carrinho", aula="infl_1", exercicios=[
        dict(tipo="escolha", pergunta="O que é inflação?",
             opcoes=["Queda geral dos preços", "Aumento geral e contínuo dos preços", "Aumento do salário mínimo", "Alta do dólar"],
             correta=1, explicacao="É a perda do poder de compra da moeda: com o mesmo dinheiro, compra-se menos."),
        dict(tipo="vf", pergunta="Se o investimento rende 5% e a inflação é 6% no mesmo período, o poder de compra aumentou.",
             correta=False, explicacao="O dinheiro cresceu menos do que os preços, então o poder de compra caiu (rendimento real negativo)."),
        dict(tipo="completar", pergunta="Rendimento acima da inflação é chamado de rendimento ___.",
             opcoes=["real", "nominal", "bruto", "fixo"], correta=0,
             explicacao="O rendimento real é o que sobra depois de descontar a inflação."),
        dict(tipo="pares", pergunta="Ligue cada termo ao seu significado.",
             pares=[("Taxa nominal", "Rendimento sem descontar a inflação"),
                    ("Taxa real", "Rendimento depois de descontar a inflação"),
                    ("IPCA", "Índice oficial de inflação do Brasil (IBGE)")],
             explicacao="O IPCA, medido pelo IBGE, é a referência oficial de inflação no Brasil."),
        dict(tipo="escolha", pergunta="Dinheiro parado por anos, sem render, em um país com inflação positiva...",
             opcoes=["mantém o poder de compra", "perde poder de compra", "dobra de valor", "fica protegido pelo governo"],
             correta=1, explicacao="Sem rendimento, o valor nominal fica igual, mas os preços sobem: o poder de compra diminui."),
    ]),
]

from jornada_conteudo_mais import LICOES_MAIS   # lições da Etapa 5 (um arquivo à parte para não crescer demais)
LICOES.extend(LICOES_MAIS)

# ---- áreas novas do Aprender (aprender_areas.py): cada arquivo traz as suas unidades (com "area"), lições e aulas.
# As aulas entram só no índice edu_conteudo.POR_ID (para /aprender/aula), sem mexer na lista de aulas da biblioteca antiga.
import edu_conteudo as _E  # noqa: E402
import aprender_cartoes as _AC  # noqa: E402
import aprender_cpa as _ACPA  # noqa: E402
import aprender_cpro_i as _ACPI  # noqa: E402
import aprender_cpro_r as _ACPR  # noqa: E402
import aprender_cripto as _AK  # noqa: E402
import aprender_especializacoes as _AE  # noqa: E402
import aprender_financas as _AF  # noqa: E402
import aprender_iniciante as _AB  # noqa: E402
import aprender_limpeza as _AL
import aprender_investimentos as _AI  # noqa: E402
import aprender_trading as _AT  # noqa: E402
import aprender_economizar as _AEC  # noqa: E402
import aprender_fundamentalista as _AFU  # noqa: E402
import aprender_economia as _AECO  # noqa: E402
import aprender_declaracao as _ADC  # noqa: E402
import aprender_indicadores as _AIN  # noqa: E402
import aprender_reforma as _ARF  # noqa: E402
import aprender_trading_mais as _ATM  # noqa: E402
import aprender_risco_mente as _ARM  # noqa: E402
import aprender_financiamento as _AFN  # noqa: E402
import aprender_vida_compras as _AVC  # noqa: E402
import aprender_vida_financas as _AVF  # noqa: E402
import aprender_vida_protecao as _AVP  # noqa: E402

MODULOS_NOVOS = (_AEC, _AF, _AC, _AI, _AT, _AK, _AE, _ACPA, _ACPR, _ACPI, _AFU, _AECO, _ARF, _ATM, _ARM, _AFN, _AVF, _AVC, _AVP, _ADC, _AIN, _AB)
_E.FONTES.update(_AB.FONTES_NOVAS)
_E.FONTES.update(_AFU.FONTES_NOVAS)
_E.FONTES.update(_AECO.FONTES_NOVAS)
_E.FONTES.update(_ATM.FONTES_NOVAS)
_E.FONTES.update(_ARM.FONTES_NOVAS)
_E.FONTES.update(_AFN.FONTES_NOVAS)
for _m in (_AVF, _AVC, _AVP, _ARF, _ADC, _AIN):
    _E.FONTES.update(_m.FONTES_NOVAS)
for _m in MODULOS_NOVOS:
    UNIDADES.extend(_m.UNIDADES)
    LICOES.extend(_m.LICOES)
    _E.POR_ID.update({_a["id"]: _a for _a in _m.AULAS})
AULAS_SUBSTITUIDAS: set[str] = set()
# lições existentes reescritas para iniciantes: mesmo id (o progresso não se perde), aula e perguntas novas
_LICAO_AUX = {_l["id"]: _l for _l in LICOES}
for _id, _r in _AB.REESCRITAS.items():
    _l = _LICAO_AUX[_id]
    _velha = _l["aula"]                       # a aula antiga sai (a lição agora tem a aula nova)
    for _m in MODULOS_NOVOS:                  # só sai a aula de módulo; as da biblioteca antiga (edu_conteudo) continuam lá
        if any(_a["id"] == _velha for _a in _m.AULAS):
            _E.POR_ID.pop(_velha, None)
            _m.AULAS[:] = [_a for _a in _m.AULAS if _a["id"] != _velha]
    AULAS_SUBSTITUIDAS.add(_velha)
    _l["aula"] = _r["aula"]
    _l["exercicios"] = _r["exercicios"]
    if _r.get("titulo"):
        _l["titulo"] = _r["titulo"]
# limpeza das perguntas de conta nas lições existentes: a pergunta fica na mesma posição (mesmo id, mesmo progresso)
_E.FONTES.update(_AL.FONTES)
for _k, _ex in _AL.SUBSTITUICOES.items():
    _lid, _n = _k.rsplit("_", 1)
    _LICAO_AUX[_lid]["exercicios"][int(_n) - 1] = dict(_ex)
for _k, _campos in _AL.AJUSTES.items():
    _lid, _n = _k.rsplit("_", 1)
    _LICAO_AUX[_lid]["exercicios"][int(_n) - 1].update(_campos)
# fontes das perguntas antigas de Investimentos (só onde uma fonte institucional sustenta a resposta; o conteúdo da pergunta não muda)
import aprender_fontes_inv as _AFI  # noqa: E402

_E.FONTES.update(_AFI.FONTES)
for _k, _chaves in _AFI.MAPA.items():
    _lid, _n = _k.rsplit("_", 1)
    _LICAO_AUX[_lid]["exercicios"][int(_n) - 1].update(fonte=list(_chaves), validado=_AFI.V)
# fontes das perguntas de Certificações (idem: só onde a fonte sustenta a resposta)
import aprender_fontes_cert as _AFC  # noqa: E402

_E.FONTES.update(_AFC.FONTES)
for _k, _chaves in _AFC.MAPA.items():
    _lid, _n = _k.rsplit("_", 1)
    _LICAO_AUX[_lid]["exercicios"][int(_n) - 1].update(fonte=list(_chaves), validado=_AFC.V)
# fontes das perguntas antigas de Trading e Criptomoedas (idem)
import aprender_fontes_tc as _AFT  # noqa: E402

_E.FONTES.update(_AFT.FONTES)
for _k, _chaves in _AFT.MAPA.items():
    _lid, _n = _k.rsplit("_", 1)
    _LICAO_AUX[_lid]["exercicios"][int(_n) - 1].update(fonte=list(_chaves), validado=_AFT.V)
# fontes das perguntas antigas de Finanças e Cartões (idem)
import aprender_fontes_fc as _AFF  # noqa: E402

_E.FONTES.update(_AFF.FONTES)
for _k, _chaves in _AFF.MAPA.items():
    _lid, _n = _k.rsplit("_", 1)
    _LICAO_AUX[_lid]["exercicios"][int(_n) - 1].update(fonte=list(_chaves), validado=_AFF.V)
# fontes das perguntas antigas de Especializações (idem)
import aprender_fontes_esp as _AFE  # noqa: E402

_E.FONTES.update(_AFE.FONTES)
for _k, _chaves in _AFE.MAPA.items():
    _lid, _n = _k.rsplit("_", 1)
    _LICAO_AUX[_lid]["exercicios"][int(_n) - 1].update(fonte=list(_chaves), validado=_AFE.V)
# última rodada de fontes (Investimentos: renda fixa, ETFs, risco, cripto)
import aprender_fontes_fim as _AFM  # noqa: E402

_E.FONTES.update(_AFM.FONTES)
for _k, _chaves in _AFM.MAPA.items():
    _lid, _n = _k.rsplit("_", 1)
    _LICAO_AUX[_lid]["exercicios"][int(_n) - 1].update(fonte=list(_chaves), validado=_AFM.V)
NIVEIS_NOVOS = {k: v for _m in MODULOS_NOVOS for k, v in _m.NIVEIS.items()}
# trilhas arrumadas e o formato novo nas lições antigas
import aprender_reforco as _AR  # noqa: E402

_AR.aplicar(UNIDADES, LICOES, _E.POR_ID, NIVEIS_NOVOS)

# ---- índices (ids dos exercícios são gerados: <lição>_<n>)
for _l in LICOES:
    for _i, _e in enumerate(_l["exercicios"], 1):
        _e["id"] = f"{_l['id']}_{_i}"
        _e["licao"] = _l["id"]

LICAO_POR_ID = {l["id"]: l for l in LICOES}
UNIDADE_POR_ID = {u["id"]: u for u in UNIDADES}
EX_POR_ID = {e["id"]: e for l in LICOES for e in l["exercicios"]}
