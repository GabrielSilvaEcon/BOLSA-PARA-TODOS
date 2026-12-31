"""Aprender · leva as trilhas antigas ao formato novo. Chamado por jornada_conteudo.py antes de os ids das perguntas serem gerados.

O que faz, sem mexer no progresso de ninguém (os ids das lições e das perguntas antigas continuam os mesmos):
1. arruma as trilhas: junta as que falavam do mesmo assunto, muda de área o que estava no lugar errado e divide o Trading (TRILHAS);
2. soma a cada lição o cartão de abertura, o que faltava na aula e as perguntas novas, sempre no fim (aprender_reforco_<área>.py);
3. cria o Desafio de cada trilha;
4. espalha a posição da resposta certa nas perguntas antigas, em que ela era quase sempre a primeira."""
from __future__ import annotations

import importlib.util
import re

MODULOS = ("trading", "investimentos", "cripto", "financas", "cartoes", "especializacoes", "certificacoes")
CARTAO_DESAFIO = "Hora de misturar tudo o que você viu nesta trilha. São 10 perguntas, com casos e manchetes inventados."

DESAFIO_ANTIGO = "le_desafio"

# trilha -> o que muda nela: área, título, descrição e as lições, na ordem. O que não aparece aqui fica como está.
TRILHAS: dict[str, dict] = {
    # ---- Educação financeira
    "ub_fin": dict(titulo="Organize o seu dinheiro", descricao="Para onde o dinheiro vai, hábitos, salário, despesas e orçamento.",
                   licoes="lb_para_onde lb_necessidades_desejos lb_habitos lf_salario lf_gastar_menos lf_despesas lf_orcamento"),
    "ub_emp": dict(area="financas", titulo="Empréstimos e crédito", descricao="Tipos de empréstimo, quanto custam, score e como comparar propostas.",
                   licoes="le_entender lb_emprestimo le_custo lb_consignado le_comparar lb_portabilidade lb_score lb_cadastro_positivo le_proteger le_decidir"),
    "ue_financiamento": dict(area="financas", descricao="Qual escolher, carro, casa própria, SAC ou Price, alugar e consórcio.",
                             licoes="le_qual_escolher le_carro le_casa_propria le_sac_price le_alugar le_consorcio le_consorcio_pratica"),
    # ---- Cartões e milhas
    "ub_cred": dict(titulo="Cartão de crédito do zero", descricao="O que é crédito, débito ou crédito, limite, fatura e as datas do cartão.",
                    licoes="lb_o_que_credito lb_debito_credito lc_funciona lb_limite lf_fatura lf_datas"),
    "uf_cartao": dict(area="cartoes", descricao="Pagamento mínimo, rotativo, atraso, parcelamentos e como usar a seu favor.",
                      licoes="lb_pag_minimo lf_rotativo lb_juros_atraso lf_parcelas lb_usar_cartao"),
    "uc_intro": dict(titulo="Escolher bem o cartão", descricao="Como escolher, anuidade, cashback e benefícios sem gastar à toa.",
                     licoes="lc_escolher lc_anuidade lc_cashback lc_beneficios"),
    "ub_milhas": dict(titulo="Pontos e milhas", descricao="O que são, como juntar, transferências, validade e clubes.",
                      licoes="lb_pontos_milhas lb_cartoes_pontuam lc_programas lc_acumular lb_transferencia lc_bonificadas lb_validade lb_clubes"),
    "uc_uso": dict(titulo="Usar as milhas", descricao="Quanto vale uma milha, passagens e emissão para outra pessoa.",
                   licoes="lc_valor_milha lc_passagens lb_emissao_terceiros"),
    # ---- Investimentos
    "u_rf": dict(descricao="Como funciona, quem garante, Tesouro Direto, CDB, LCI, LCA e os índices.", licoes="l_rf_como l_rf_taxa li_tesouro li_cdb_lci li_indexadores"),
    "u_onde": dict(descricao="Ações, FIIs, ETFs e fundos.", licoes="l_acoes l_fiis l_etfs l_fundos"),
    "u_carteira": dict(titulo="Carteira de investimentos", descricao="Diversificar, montar por objetivo, aportar, rebalancear e os impostos.",
                       licoes="l_div2 l_carteira li_objetivos li_aportes li_rebalancear l_trib"),
    # ---- Trading, Análise técnica, Gestão de risco e Psicologia
    "ut_bolsa": dict(descricao="Como a bolsa funciona, tipos de ordem e o book de ofertas.", licoes="lt_bolsa lt_ordens"),
    "ub_trade": dict(area="tecnica"),
    "ut_grafico": dict(area="tecnica", descricao="Candles, tendência, suporte e resistência, volume, price action e indicadores.",
                       licoes="lt_candles lt_tendencia lt_suporte lt_volume lt_price_action l_tec"),
    "ut_analise": dict(area="tecnica"),
    "ut_wyckoff": dict(area="tecnica", descricao="Quem foi Wyckoff, as fases do mercado, as três leis e a leitura de preço com volume.",
                       licoes="ltm_wy_quem lt_wyckoff_fases lt_wyckoff_acumulacao DESAFIO ltm_wy_leis ltm_wy_ler ltm_desafio_wyckoff2"),
    "ut_elliott": dict(area="tecnica"),
    "ut_gestao": dict(area="risco", titulo="Stop, alvo e tamanho da posição", descricao="Onde sair, quanto arriscar para ganhar quanto, e o plano escrito antes.",
                      licoes="lt_stop lt_risco_retorno lt_plano"),
    "u_riscos": dict(area="risco", titulo="Medindo o risco", descricao="Tipos de risco, volatilidade, Sharpe e a maior queda."),
    "ut_emocoes": dict(area="psicologia", licoes="lt_psicologia ltm_emo_medo ltm_emo_fomo ltm_emo_disciplina ltm_desafio_emocoes"),
    # ---- Economia
    "ue_economia": dict(area="economia"),
    # ---- Criptomoedas
    "ub_cripto": dict(titulo="Fundamentos das criptomoedas", descricao="O que são, blockchain, Bitcoin, altcoins e stablecoins.",
                      licoes="lb_cr_o_que_sao lb_cr_blockchain lk_blockchain lb_cr_bitcoin lk_bitcoin lb_cr_stablecoins lk_altcoins"),
    "uk_seg": dict(titulo="Segurança em cripto", descricao="Carteiras, chaves, corretoras e os golpes mais comuns.",
                   licoes="lb_cr_carteiras lk_carteiras lb_cr_exchanges lb_cr_golpes lk_golpes"),
    "uk_avanc": dict(titulo="Riscos e análise", descricao="Volatilidade, riscos, como analisar um projeto e DeFi.",
                     licoes="lb_cr_risco l_cripto lk_riscos lk_analise lk_defi"),
    # ---- Especializações
    "ub_seg": dict(titulo="Proteção contra golpes", descricao="Pix, phishing, falsa corretora, pirâmide, como se proteger e o que fazer se cair.",
                   licoes="lb_golpe_pix lb_phishing lb_engenharia_social lb_dados_senhas lb_falsa_corretora lb_piramide lb_rent_garantida le_golpes_comuns le_protecao le_caiu"),
    "ub_mei": dict(titulo="MEI e negócio próprio", descricao="O que é ser MEI, obrigações, separar as contas, preço e fluxo de caixa.",
                   licoes="lb_mei_o_que_e le_mei lb_mei_das lb_mei_separar le_separar lb_mei_preco le_preco le_caixa"),
    "ub_apos": dict(titulo="Aposentadoria", descricao="Previdência Social, Meu INSS, previdência privada e independência financeira.",
                    licoes="lb_apos_inss le_inss lb_apos_cnis lb_apos_mei lb_apos_privada le_pgbl_vgbl le_independencia"),
}
# trilhas que deixaram de existir: as lições delas estão nas de cima
JUNTADAS = ("uf_orc", "uc_pontos", "ui_rf_pratica", "ui_gestao", "u_imp", "ut_wyckoff2", "uk_fund", "ue_golpes", "ue_mei", "ue_aposentadoria")

# opções que só fazem sentido no lugar em que estão
_FIXA = re.compile(r"^(?:[A-F]\)|tod[ao]s\b|nenhum[a]?\b|as duas|os dois|as três|os três|tanto faz|qualquer|ambas|ambos)", re.I)


def modulos() -> list:
    """Os arquivos de conteúdo que já existem."""
    return [importlib.import_module(n) for n in (f"aprender_reforco_{m}" for m in MODULOS) if importlib.util.find_spec(n)]


def _trilhas(unidades: list[dict], licoes: dict[str, dict]) -> None:
    por_id = {u["id"]: u for u in unidades}
    for uid, muda in TRILHAS.items():
        u = por_id[uid]
        u.update({k: v for k, v in muda.items() if k != "licoes"})
        if "licoes" in muda:
            u["licoes"] = muda["licoes"].split()
    unidades[:] = [u for u in unidades if u["id"] not in JUNTADAS]
    for u in unidades:
        for lid in u["licoes"]:
            if lid != "DESAFIO":
                licoes[lid]["unidade"] = u["id"]
    onde = [lid for u in unidades for lid in u["licoes"] if lid != "DESAFIO"]
    assert len(onde) == len(set(onde)) and set(onde) == set(licoes), set(licoes) ^ set(onde)


def _aula(aula: dict, mais: list[str]) -> None:
    """Põe os parágrafos novos na aula; o "Em uma frase" fecha o texto."""
    ps = aula["iniciante"].split("\n\n") + list(mais)
    fim = [p for p in ps if p.startswith("**Em uma frase:**")]
    aula["iniciante"] = "\n\n".join([p for p in ps if p not in fim] + fim[:1])


def _fontes(l: dict, aula: dict | None) -> list[str]:
    """As fontes que as perguntas da lição já citam; sem nenhuma, as da aula."""
    return list(dict.fromkeys(f for e in l["exercicios"] for f in (e.get("fonte") or []))) or list((aula or {}).get("fontes") or [])


def _origem(fontes: list[str], data: str | None) -> dict:
    """Fonte e data que a pergunta nova herda da lição. Sem data de conferência não herda nada: no painel ela aparece como "sem fonte"."""
    return {"fonte": list(fontes), "validado": data} if fontes and data else {}


def espalhar(e: dict, vez: int) -> None:
    """Troca a resposta certa de lugar com a opção da posição da vez. A ordem das outras não muda."""
    ops = e.get("opcoes")
    if e["tipo"] not in ("escolha", "completar") or e.get("tocar") or any(_FIXA.match(str(o).strip()) for o in ops):
        return
    alvo, c = vez % len(ops), e["correta"]
    ops = list(ops)
    ops[c], ops[alvo] = ops[alvo], ops[c]
    e.update(opcoes=ops, correta=alvo)


def aplicar(unidades: list[dict], licoes: list[dict], aulas: dict[str, dict], niveis: dict[str, str]) -> None:
    aux = {l["id"]: l for l in licoes}
    _trilhas(unidades, aux)
    antigas = [l for l in licoes if not l.get("cartao")]
    n = 0
    for l in antigas:
        for e in l["exercicios"]:
            if e["tipo"] in ("escolha", "completar"):
                espalhar(e, n * 3 + n // 4)
                n += 1
    mods = modulos()
    for m in mods:
        for lid, r in m.LICOES.items():
            l = aux[lid]
            aula = aulas.get(l.get("aula") or "")
            fontes = r.get("fontes") or _fontes(l, aula)
            data = max((e["validado"] for e in l["exercicios"] if e.get("validado")), default=None)
            l["cartao"] = r["cartao"]
            if r.get("mais"):
                _aula(aula, r["mais"])
            if lid == DESAFIO_ANTIGO:                       # já fechava a trilha com 5 perguntas; agora tem as 10 dos outros Desafios
                l["desafio"] = True
            l["exercicios"] = list(l["exercicios"]) + [dict(e, **_origem(fontes, data)) for e in r["perguntas"]]
    por_id = {u["id"]: u for u in unidades}
    for m in mods:
        for uid, perguntas in m.DESAFIOS.items():
            u = por_id[uid]
            exs = []
            for de, e in perguntas:
                o = aux[de]
                assert o["unidade"] == uid, (uid, de)
                fontes = _fontes(o, aulas.get(o.get("aula") or ""))
                data = max((x["validado"] for x in o["exercicios"] if x.get("validado")), default=None)
                exs.append(dict(e, **_origem(fontes, data)))
            lid = f"{'l_desafio_' if not u.get('cert') else {'cpa': 'lcpa_', 'cpro_r': 'lcr_', 'cpro_i': 'lci_'}[u['cert']] + 'desafio_'}{uid}"
            nome = u["titulo"].removeprefix("Comece por aqui: ")
            d = dict(id=lid, unidade=uid, titulo="Desafio: " + nome[0].upper() + nome[1:], icone="🏆", icone_svg="estrela", aula=None, desafio=True,
                     cartao=CARTAO_DESAFIO, exercicios=exs)
            licoes.append(d)
            niveis[lid] = "avancado"
            u["licoes"] = [lid if x == "DESAFIO" else x for x in u["licoes"]] if "DESAFIO" in u["licoes"] else u["licoes"] + [lid]
    for u in unidades:                                     # enquanto o conteúdo de uma trilha não chega, ela fica sem Desafio
        u["licoes"] = [x for x in u["licoes"] if x != "DESAFIO"]
