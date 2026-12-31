"""Aprender para iniciantes · INVESTIMENTOS ("Comece por aqui") — SÓ DADOS (mesmas regras de aprender_iniciante.py: um assunto por lição,
sem conta, fonte e data em cada pergunta; nada de taxa, limite ou regra variável apresentada como permanente)."""
from __future__ import annotations

V = "2026-12-06"

FONTES = {
    "gov_apostila06": ("gov.br/investidor (CVM) — Programa Bem-Estar Financeiro, apostila 06: investimentos",
                       "https://www.gov.br/investidor/pt-br/educacional/programa-bem-estar-financeiro/programa-bem-estar-financeiro-arquivos/apostila-06.pdf"),
    "b3_liquidez": ("B3 (Bora Investir) — Glossário: liquidez", "https://borainvestir.b3.com.br/glossario/liquidez/"),
    "b3_renda_fixa": ("B3 (Bora Investir) — Glossário: renda fixa", "https://borainvestir.b3.com.br/glossario/renda-fixa/"),
    "b3_renda_variavel": ("B3 (Bora Investir) — Glossário: renda variável", "https://borainvestir.b3.com.br/glossario/renda-variavel/"),
    "b3_rf_rv": ("B3 (Bora Investir) — Diferenças entre renda fixa e variável",
                 "https://borainvestir.b3.com.br/tipos-de-investimentos/quais-as-diferencas-entre-renda-fixa-e-variavel-entenda/"),
    "td_comecar": ("Tesouro Direto — O que é o Tesouro Direto?", "https://www.tesourodireto.com.br/b/como-comecar-a-investir-no-td"),
    "b3_tesouro": ("B3 — Tesouro Direto", "https://www.b3.com.br/para-voce/tipos-de-investimentos/renda-fixa/tesouro-direto"),
    "gov_tesouro_selic": ("gov.br/investidor — Tesouro Selic",
                          "https://www.gov.br/investidor/pt-br/investir/tipos-de-investimentos/titulos-publicos/tesouro-selic"),
    "b3_cdb": ("B3 (Bora Investir) — Glossário: CDB", "https://borainvestir.b3.com.br/glossario/cdb-certificado-de-deposito-bancario/"),
    "fgc": ("FGC — Fundo Garantidor de Créditos", "https://www.fgc.org.br/"),
    "b3_acoes": ("B3 (Bora Investir) — Glossário: ações", "https://borainvestir.b3.com.br/glossario/acoes/"),
    "gov_acoes_ganha": ("gov.br/investidor — O que você ganha por ser acionista",
                        "https://www.gov.br/investidor/pt-br/investir/tipos-de-investimentos/acoes/o-que-voce-ganha-por-ser-acionista"),
    "gov_acoes_riscos": ("gov.br/investidor — Riscos relacionados aos investimentos em ações",
                         "https://www.gov.br/investidor/pt-br/investir/tipos-de-investimentos/acoes/riscos-relacionados-aos-investimentos-em-acoes"),
    "b3_fii": ("B3 (Bora Investir) — Glossário: fundo de investimento imobiliário (FII)",
               "https://borainvestir.b3.com.br/glossario/fundo-de-investimento-imobiliario-fii/"),
    "b3_fii_guia": ("B3 (Bora Investir) — O que são FIIs",
                    "https://borainvestir.b3.com.br/tipos-de-investimentos/renda-variavel/fundos-investimento/o-que-sao-fiis-veja-como-investir-no-setor-de-imoveis/"),
    "b3_diversificacao": ("B3 (Bora Investir) — Diversificação de investimentos",
                          "https://borainvestir.b3.com.br/objetivos-financeiros/investir-melhor/diversificacao-de-investimentos-por-que-e-tao-importante-e-como-fazer/"),
    "cvm_golpe": ("gov.br/investidor (CVM) — Teste: quase metade cairia em golpe de investimentos",
                  "https://www.gov.br/investidor/pt-br/em-um-teste-da-cvm-quase-metade-dos-participantes-cairia-em-golpe-de-investimentos-sera-que-voce-tambem"),
}

NOVAS = ["lb_inv_o_que_e", "lb_inv_rf_rv", "lb_inv_tesouro", "lb_inv_cdb", "lb_inv_acoes", "lb_inv_fiis", "lb_inv_diversificar", "lb_inv_golpes"]


def _q(fonte, **kw):
    return dict(kw, fonte=fonte, validado=V)


_A = dict(dificuldade="iniciante", relacionadas=[], assunto="fundamentos")

AULAS = [
    dict(_A, id="ab_i_o_que_e", titulo="O que é investir", min=4, fontes=["gov_apostila06", "b3_liquidez"],
         iniciante="**Investir** é usar o dinheiro de hoje esperando receber **mais** no futuro. Em vez de deixar o dinheiro parado, você o aplica em algo "
                   "que pode render.\n\n"
                   "Todo investimento tem três características que você precisa conhecer:\n"
                   "- **Retorno:** quanto o investimento pode render.\n"
                   "- **Risco:** a chance de o resultado ser diferente do esperado, inclusive pior.\n"
                   "- **Liquidez:** a facilidade de transformar o investimento em dinheiro de novo, sem perder valor.\n\n"
                   "As três andam juntas. **Retorno alto sem nenhum risco não existe**: quem busca render mais costuma aceitar mais risco ou abrir mão "
                   "de ter o dinheiro à mão quando quiser.\n\n"
                   "**Exemplo do dia a dia:** Paulo quer guardar dinheiro para uma emergência e outro para uma viagem daqui a alguns anos. "
                   "Para a emergência, ele precisa de **liquidez** e segurança, porque pode precisar do dinheiro a qualquer hora. "
                   "Para a viagem, que está longe, ele pode aceitar um pouco mais de risco.\n\n"
                   "**Em uma frase:** investir é fazer o dinheiro trabalhar, sempre pesando retorno, risco e liquidez."),
    dict(_A, id="ab_i_rf_rv", titulo="Renda fixa e renda variável", min=4, fontes=["b3_renda_fixa", "b3_renda_variavel", "b3_rf_rv"],
         iniciante="Os investimentos se dividem em dois grandes grupos.\n\n"
                   "**Renda fixa:** a forma de remuneração é **conhecida na hora da compra** ou segue um indicador, como a taxa Selic ou o CDI. "
                   "Exemplos: Tesouro Direto, CDB, LCI e LCA. O risco costuma ser menor, mas existe, principalmente quando o título é emitido por um "
                   "banco ou uma empresa que pode não conseguir pagar.\n\n"
                   "**Renda variável:** o retorno **não pode ser previsto**, porque o preço muda todos os dias com a economia, a política e a situação "
                   "da empresa. Exemplos: ações e fundos imobiliários. Em compensação, no longo prazo esses ativos podem render mais, mas "
                   "**dá para perder parte ou todo o dinheiro**.\n\n"
                   "**Nenhum grupo é melhor que o outro.** A escolha depende do seu objetivo e do prazo. Dinheiro que você vai precisar logo "
                   "não combina com risco.\n\n"
                   "**Exemplo do dia a dia:** Ana separa o dinheiro da reserva de emergência em renda fixa e, para um objetivo de muitos anos, "
                   "aceita colocar uma parte em ações.\n\n"
                   "**Em uma frase:** renda fixa tem regra de retorno conhecida, renda variável não, e cada uma serve a um objetivo."),
    dict(_A, id="ab_i_tesouro", titulo="Tesouro Direto", min=4, fontes=["td_comecar", "gov_tesouro_selic", "b3_tesouro"],
         iniciante="O **Tesouro Direto** é um programa em que qualquer pessoa pode comprar **títulos públicos**, ou seja, **emprestar dinheiro ao "
                   "governo federal**. Em troca, o governo promete devolver o valor com juros.\n\n"
                   "Os três tipos mais conhecidos são:\n"
                   "- **Tesouro Selic:** rende conforme a taxa básica de juros, a Selic. É o mais lembrado para a reserva de emergência.\n"
                   "- **Tesouro Prefixado:** você sabe, na hora da compra, qual será a remuneração até o vencimento.\n"
                   "- **Tesouro IPCA+:** paga a inflação medida pelo IPCA mais uma taxa definida na compra, o que ajuda a proteger o poder de compra.\n\n"
                   "**Atenção ao prazo:** se você vender um título antes do vencimento, o preço do dia vale, e isso pode dar **ganho ou perda**, "
                   "principalmente nos títulos prefixados e IPCA+. Esperar até o vencimento garante o que foi contratado.\n\n"
                   "Os valores mínimos, as taxas e os prazos mudam. Consulte sempre o site oficial do Tesouro Direto.\n\n"
                   "**Em uma frase:** no Tesouro Direto você empresta ao governo, e o tipo de título define como você é remunerado."),
    dict(_A, id="ab_i_cdb", titulo="CDB e FGC", min=4, fontes=["b3_cdb", "fgc"],
         iniciante="O **CDB**, Certificado de Depósito Bancário, é um título de renda fixa em que **você empresta dinheiro ao banco**. O banco usa esse "
                   "dinheiro e, depois de um prazo, devolve o valor com juros.\n\n"
                   "A remuneração pode ser **prefixada** (você sabe a taxa na hora), **pós-fixada** (acompanha um indicador como o CDI) ou ligada à "
                   "inflação.\n\n"
                   "**O principal risco é o de crédito:** o banco pode não conseguir devolver o dinheiro. Para reduzir esse susto, existe o **FGC**, o "
                   "Fundo Garantidor de Créditos, uma associação privada mantida pelos bancos. Se uma instituição associada quebrar, o FGC devolve o "
                   "dinheiro ao investidor **até um limite** por pessoa e por instituição. Esse limite e as regras podem mudar, então confira o valor "
                   "atual no site do FGC.\n\n"
                   "Antes de investir, vale olhar o **prazo**, a **taxa** e a **solidez do banco**. Também é bom saber se o CDB permite resgatar "
                   "antes do fim do prazo.\n\n"
                   "**Em uma frase:** CDB é um empréstimo ao banco, e o FGC protege o investidor até um limite se o banco quebrar."),
    dict(_A, id="ab_i_acoes", titulo="Ações", min=4, fontes=["b3_acoes", "gov_acoes_ganha", "gov_acoes_riscos"],
         iniciante="**Ação** é uma pequena parte do capital de uma empresa. Quem compra uma ação vira **sócio** da empresa, mesmo que de uma "
                   "parte minúscula.\n\n"
                   "**Como a pessoa pode ganhar:**\n"
                   "- **Dividendos:** parte do lucro que a empresa distribui aos acionistas. O valor e a frequência dependem do lucro e da política da "
                   "empresa, e **não são garantidos**.\n"
                   "- **Valorização:** se a empresa vai bem e o preço da ação sobe, quem vender por mais do que pagou lucra.\n\n"
                   "**E como pode perder:** o preço da ação muda todos os dias. Se a empresa vai mal, ou se o mercado fica pessimista, a ação pode "
                   "cair e quem vender nesse momento perde dinheiro.\n\n"
                   "**Tipos de ação:** as **ordinárias (ON)** dão direito a voto nas decisões da empresa; as **preferenciais (PN)** em geral não dão "
                   "voto, mas têm prioridade no recebimento de dividendos.\n\n"
                   "**Exemplo do dia a dia:** Lucas compra uma ação de uma empresa de que gosta. Ele não é dono da fábrica, mas é sócio do negócio e "
                   "divide com os outros acionistas tanto os lucros quanto os riscos.\n\n"
                   "**Em uma frase:** comprar ação é virar sócio de uma empresa, com chance de ganhar e também de perder."),
    dict(_A, id="ab_i_fiis", titulo="Fundos imobiliários (FIIs)", min=4, fontes=["b3_fii", "b3_fii_guia"],
         iniciante="Um **fundo de investimento imobiliário (FII)** reúne o dinheiro de muitos investidores para aplicar em **imóveis** ou em "
                   "**papéis ligados ao setor imobiliário**. O patrimônio do fundo é dividido em **cotas**, e cada investidor compra as cotas que "
                   "quiser. As cotas são negociadas na bolsa, a B3.\n\n"
                   "**Tipos mais comuns:**\n"
                   "- **FII de tijolo:** investe em imóveis de verdade, como shoppings, galpões logísticos e prédios comerciais.\n"
                   "- **FII de papel:** investe em títulos ligados ao setor imobiliário, como os CRI e as LCI.\n\n"
                   "Os FIIs costumam **distribuir rendimentos todo mês**, de acordo com o resultado do fundo. Para pessoas físicas, esses rendimentos "
                   "podem ser isentos de imposto de renda, **desde que as regras da Receita Federal sejam cumpridas**. Essas regras mudam, então "
                   "confirme-as antes de contar com a isenção.\n\n"
                   "**Riscos:** o preço das cotas varia todos os dias, os imóveis podem ficar vazios e alguns fundos têm pouca negociação, o que "
                   "dificulta vender na hora desejada. O FII é renda variável.\n\n"
                   "**Em uma frase:** o FII permite investir em imóveis comprando cotas, com rendimentos mensais que não são garantidos."),
    dict(_A, id="ab_i_diversificar", titulo="Diversificar e não apostar tudo num lugar só", min=4, fontes=["b3_diversificacao", "gov_apostila06"],
         iniciante="**Diversificar** é espalhar o dinheiro em **investimentos diferentes**, em vez de colocar tudo em um só. A ideia é simples: "
                   "se um deles for mal, os outros ajudam a segurar o resultado.\n\n"
                   "**Como se diversifica:** misturando tipos de investimento (renda fixa e renda variável), setores e empresas diferentes e prazos "
                   "diferentes. Quem coloca todo o dinheiro em uma única ação depende de uma só empresa.\n\n"
                   "**O limite da diversificação:** ela **reduz** o risco, mas **não o elimina**. Quando acontece algo que afeta o mercado todo, como "
                   "uma crise, muitos ativos caem juntos.\n\n"
                   "**Também importa:** quem concentra tudo em um só ativo pode ganhar mais se a aposta der certo, mas assume um risco bem maior. "
                   "Para quem está começando, espalhar costuma ser mais seguro.\n\n"
                   "**Exemplo do dia a dia:** Marta tem uma parte do dinheiro na reserva de emergência, uma parte em renda fixa e uma parte pequena "
                   "em ações de empresas de setores diferentes. Se um setor vai mal, ela não perde tudo.\n\n"
                   "**Em uma frase:** diversificar é não depender de um só investimento, e isso reduz o risco sem eliminá-lo."),
    dict(_A, id="ab_i_golpes", titulo="Evite golpes de investimento", min=4, fontes=["cvm_golpe"],
         iniciante="Onde há dinheiro, há golpista. Os golpes de investimento prometem muito e entregam nada, e a CVM, que é o órgão que fiscaliza o "
                   "mercado de valores, alerta que muita gente cai neles.\n\n"
                   "**Sinais de alerta:**\n"
                   "- **Retorno alto e garantido:** investimento sério não garante lucro, principalmente em renda variável e em criptomoedas.\n"
                   "- **Pressa:** \"só hoje\", \"últimas vagas\", \"decida agora\".\n"
                   "- **Pedido de dinheiro adiantado** para liberar ou confirmar ganhos.\n"
                   "- **Pirâmide:** o ganho depende de trazer novas pessoas.\n"
                   "- **Falsa imagem de marcas conhecidas**, com nome e logotipo de bancos ou de famosos.\n\n"
                   "**Como se proteger:** confira se a empresa tem autorização da CVM antes de investir, desconfie de quem promete certeza, não decida "
                   "sob pressão e converse com alguém de confiança.\n\n"
                   "**Exemplo do dia a dia:** Rita recebe uma mensagem de um \"consultor\" que promete dobrar o dinheiro em um mês, sem risco. Esse "
                   "é o sinal mais clássico de golpe: não existe retorno alto sem risco.\n\n"
                   "**Em uma frase:** promessa de ganho garantido com pressa é golpe até que se prove o contrário."),
]

LICOES = [
    dict(id="lb_inv_o_que_e", unidade="ub_inv", titulo="O que é investir", icone="🌱", aula="ab_i_o_que_e", exercicios=[
        _q(["gov_apostila06"], tipo="escolha", pergunta="Quais são as três características que todo investimento tem?",
           opcoes=["Retorno, risco e liquidez", "Nome, cor e tamanho", "Imposto, taxa e multa", "Banco, corretora e bolsa"], correta=0,
           explicacao="Retorno, risco e liquidez descrevem qualquer investimento. Entender as três evita decisões por impulso."),
        _q(["gov_apostila06", "b3_liquidez"], tipo="pares", pergunta="Ligue cada característica ao seu significado.",
           pares=[("Retorno", "Quanto o investimento pode render"), ("Risco", "Chance de o resultado ser diferente do esperado, inclusive pior"),
                  ("Liquidez", "Facilidade de transformar o investimento em dinheiro")],
           explicacao="São três ideias diferentes e todas pesam na escolha de onde colocar o dinheiro."),
        _q(["gov_apostila06"], tipo="vf", pergunta="Existe investimento com retorno alto e sem nenhum risco.", correta=False,
           explicacao="Quanto maior o retorno que se espera, maior costuma ser o risco ou a perda de liquidez. Quem promete o contrário merece desconfiança."),
        _q(["b3_liquidez"], tipo="completar", pergunta="Dinheiro que pode ser necessário a qualquer hora, como a reserva de emergência, precisa de ___.",
           opcoes=["liquidez", "risco alto", "prazo longo e preso", "promessa de lucro"], correta=0,
           explicacao="Para a emergência, o mais importante é conseguir o dinheiro de volta rápido e sem perder valor."),
        _q(["gov_apostila06", "b3_liquidez"], tipo="escolha", pergunta="Paulo quer guardar dinheiro para uma emergência. O que ele deve valorizar mais?",
           opcoes=["Segurança e liquidez", "O maior retorno possível", "O maior risco possível", "Um prazo bem longo e preso"], correta=0,
           explicacao="Quem pode precisar do dinheiro a qualquer momento não pode correr risco nem deixá-lo preso."),
    ]),
    dict(id="lb_inv_rf_rv", unidade="ub_inv", titulo="Renda fixa e renda variável", icone="⚖️", aula="ab_i_rf_rv", exercicios=[
        _q(["b3_renda_fixa", "b3_rf_rv"], tipo="escolha", pergunta="O que caracteriza a renda fixa?",
           opcoes=["A forma de remuneração é conhecida na compra ou segue um indicador", "O retorno muda sem nenhuma regra", "Só dá lucro, nunca prejuízo", "Só pode ser comprada por empresas"], correta=0,
           explicacao="Na renda fixa a regra de remuneração é combinada na compra, prefixada ou ligada a um indicador. Isso dá mais previsibilidade."),
        _q(["b3_renda_fixa", "b3_renda_variavel", "b3_rf_rv"], tipo="pares", pergunta="Ligue cada grupo aos investimentos que fazem parte dele.",
           pares=[("Renda fixa", "Tesouro Direto e CDB"), ("Renda variável", "Ações e fundos imobiliários")],
           explicacao="Títulos públicos e CDB são renda fixa. Ações e FIIs são renda variável, porque o preço muda todos os dias."),
        _q(["b3_renda_variavel"], tipo="vf", pergunta="Na renda variável, é possível perder parte ou todo o dinheiro investido.", correta=True,
           explicacao="O retorno não pode ser previsto. Por isso, existe a chance de perda, que deve ser aceita antes de investir."),
        _q(["b3_rf_rv"], tipo="vf", pergunta="Renda fixa é sempre melhor do que renda variável.", correta=False,
           explicacao="Nenhum grupo é melhor em si. A escolha depende do objetivo, do prazo e de quanto risco a pessoa aceita."),
        _q(["b3_rf_rv"], tipo="completar", pergunta="Dinheiro que será necessário em ___ prazo não combina com risco alto.",
           opcoes=["curto", "longuíssimo", "qualquer", "nenhum"], correta=0,
           explicacao="Quem precisa do dinheiro logo não tem tempo de esperar o mercado se recuperar de uma queda."),
    ]),
    dict(id="lb_inv_tesouro", unidade="ub_inv", titulo="Tesouro Direto", icone="🏛️", aula="ab_i_tesouro", exercicios=[
        _q(["td_comecar", "b3_tesouro"], tipo="escolha", pergunta="O que acontece quando alguém compra um título do Tesouro Direto?",
           opcoes=["Empresta dinheiro ao governo federal", "Vira sócio de uma empresa", "Compra um imóvel", "Abre uma conta no banco"], correta=0,
           explicacao="Título público é um empréstimo ao governo. Em troca, ele devolve o valor com juros."),
        _q(["td_comecar", "gov_tesouro_selic"], tipo="pares", pergunta="Ligue cada título ao jeito como ele remunera.",
           pares=[("Tesouro Selic", "Acompanha a taxa básica de juros"), ("Tesouro Prefixado", "A remuneração é conhecida na compra"),
                  ("Tesouro IPCA+", "Paga a inflação mais uma taxa definida na compra")],
           explicacao="Cada título tem uma forma de remuneração. Saber qual é a base da conta ajuda a escolher o título certo para o seu objetivo."),
        _q(["gov_tesouro_selic"], tipo="completar", pergunta="O título do Tesouro mais lembrado para a reserva de emergência é o Tesouro ___.",
           opcoes=["Selic", "Prefixado longo", "Educa", "Futuro"], correta=0,
           explicacao="O Tesouro Selic acompanha a taxa básica de juros e é o mais citado para quem quer segurança e prazo curto."),
        _q(["td_comecar"], tipo="vf", pergunta="Vender um título prefixado antes do vencimento pode gerar ganho ou perda.", correta=True,
           explicacao="Antes do vencimento vale o preço de mercado do dia, que pode estar acima ou abaixo do preço de compra."),
        _q(["td_comecar", "b3_tesouro"], tipo="vf", pergunta="Os valores mínimos e as taxas do Tesouro Direto nunca mudam.", correta=False,
           explicacao="Esses valores mudam com o tempo. Confira sempre o site oficial do Tesouro Direto antes de investir."),
    ]),
    dict(id="lb_inv_cdb", unidade="ub_inv", titulo="CDB e FGC", icone="🏦", aula="ab_i_cdb", exercicios=[
        _q(["b3_cdb"], tipo="escolha", pergunta="No CDB, você empresta dinheiro a quem?",
           opcoes=["Ao banco que emitiu o título", "Ao governo federal", "A uma empresa de ações", "Ao seu vizinho"], correta=0,
           explicacao="O CDB é um empréstimo ao banco. O banco usa o dinheiro e devolve com juros no fim do prazo."),
        _q(["b3_cdb"], tipo="escolha", pergunta="Qual é o principal risco de um CDB?",
           opcoes=["O banco não conseguir devolver o dinheiro", "O gráfico cair todo dia", "A ação ser rebaixada", "O imóvel ficar vazio"], correta=0,
           explicacao="É o risco de crédito: o emissor pode não pagar. Por isso importa olhar a solidez do banco."),
        _q(["fgc", "b3_cdb"], tipo="completar", pergunta="O FGC devolve o dinheiro ao investidor até um ___, se a instituição associada quebrar.",
           opcoes=["limite", "milhão garantido", "dobro", "prazo infinito"], correta=0,
           explicacao="A proteção do FGC tem limite por pessoa e por instituição. O valor muda e deve ser conferido no site do FGC."),
        _q(["fgc"], tipo="vf", pergunta="O FGC cobre qualquer valor, por maior que seja.", correta=False,
           explicacao="Existe um limite de cobertura. Quem tem muito dinheiro costuma dividi-lo entre instituições diferentes."),
        _q(["b3_cdb"], tipo="ordenar", pergunta="Coloque na ordem o caminho do dinheiro no CDB.",
           itens=["Você aplica o dinheiro no CDB", "O banco usa o dinheiro durante o prazo", "O prazo chega ao fim", "O banco devolve o valor com juros"],
           explicacao="É um empréstimo com prazo combinado: você entrega o dinheiro agora e recebe de volta com juros no vencimento."),
    ]),
    dict(id="lb_inv_acoes", unidade="ub_inv", titulo="Ações", icone="📈", aula="ab_i_acoes", exercicios=[
        _q(["b3_acoes"], tipo="escolha", pergunta="O que acontece quando alguém compra uma ação?",
           opcoes=["Vira sócio de uma empresa", "Empresta dinheiro ao governo", "Compra um imóvel", "Abre uma conta no banco"], correta=0,
           explicacao="A ação é uma pequena parte do capital da empresa. Quem a compra passa a ser sócio dela."),
        _q(["gov_acoes_ganha"], tipo="pares", pergunta="Ligue cada ganho possível de quem tem ações ao que ele significa.",
           pares=[("Dividendos", "Parte do lucro distribuída aos acionistas"), ("Valorização", "O preço da ação sobe em relação ao que você pagou")],
           explicacao="São as duas formas mais comuns de ganhar com ações. Nenhuma das duas é garantida."),
        _q(["gov_acoes_ganha", "b3_acoes"], tipo="vf", pergunta="Os dividendos de uma ação são garantidos todo ano.", correta=False,
           explicacao="Os dividendos dependem do lucro e da política de cada empresa. Podem ser menores, ou até não existir."),
        _q(["gov_acoes_riscos"], tipo="escolha", pergunta="Por que investir em ações é considerado de risco?",
           opcoes=["O preço varia todos os dias e a pessoa pode perder dinheiro", "Porque é proibido para iniciantes", "Porque o governo cobra multa", "Porque nunca se pode vender"], correta=0,
           explicacao="O preço das ações muda com a empresa e com o mercado. Quem vende com o preço abaixo do que pagou tem prejuízo."),
        _q(["b3_acoes"], tipo="completar", pergunta="As ações ordinárias, as ON, dão direito a ___ nas decisões da empresa.",
           opcoes=["voto", "dobrar o dinheiro", "desconto no mercado", "proteção do FGC"], correta=0,
           explicacao="As ordinárias dão voto. As preferenciais, em geral, não dão voto, mas têm prioridade nos dividendos."),
    ]),
    dict(id="lb_inv_fiis", unidade="ub_inv", titulo="Fundos imobiliários (FIIs)", icone="🏢", aula="ab_i_fiis", exercicios=[
        _q(["b3_fii", "b3_fii_guia"], tipo="escolha", pergunta="O que é um fundo de investimento imobiliário?",
           opcoes=["Um fundo que reúne dinheiro de muitos investidores para aplicar em imóveis ou em papéis do setor", "Uma conta que só aceita quem tem um imóvel", "Um empréstimo ao governo", "Um seguro contra incêndio"], correta=0,
           explicacao="O fundo reúne o dinheiro de várias pessoas e investe em imóveis ou títulos ligados ao setor imobiliário."),
        _q(["b3_fii_guia"], tipo="pares", pergunta="Ligue cada tipo de fundo imobiliário ao que ele faz.",
           pares=[("FII de tijolo", "Investe em imóveis de verdade, como shoppings e galpões"), ("FII de papel", "Investe em títulos ligados ao setor imobiliário")],
           explicacao="Os dois são FIIs, mas o risco e o retorno de cada um vêm de fontes diferentes: o imóvel ou o título."),
        _q(["b3_fii"], tipo="vf", pergunta="As cotas dos FIIs são negociadas na bolsa de valores.", correta=True,
           explicacao="As cotas são compradas e vendidas na B3, como as ações. O preço delas muda todos os dias."),
        _q(["b3_fii_guia"], tipo="completar", pergunta="Os FIIs costumam distribuir ___ aos cotistas com frequência mensal.",
           opcoes=["rendimentos", "ações grátis", "imóveis", "dívidas"], correta=0,
           explicacao="Os rendimentos mensais dependem do resultado do fundo e não são garantidos."),
        _q(["b3_fii", "b3_fii_guia"], tipo="vf", pergunta="Fundo imobiliário é renda fixa, então não oscila.", correta=False,
           explicacao="O FII é renda variável: o preço das cotas muda, e os rendimentos também podem mudar."),
    ]),
    dict(id="lb_inv_diversificar", unidade="ub_inv", titulo="Diversificar", icone="🧺", aula="ab_i_diversificar", exercicios=[
        _q(["b3_diversificacao"], tipo="escolha", pergunta="O que é diversificar investimentos?",
           opcoes=["Espalhar o dinheiro em investimentos diferentes", "Colocar tudo em um só investimento", "Trocar de banco todo mês", "Esperar o preço cair"], correta=0,
           explicacao="Diversificar é não depender de um só investimento. Se um for mal, os outros ajudam a equilibrar."),
        _q(["b3_diversificacao"], tipo="vf", pergunta="Diversificar elimina todo o risco de investir.", correta=False,
           explicacao="Diversificar reduz o risco, mas não o elimina. Numa crise, muitos ativos podem cair juntos."),
        _q(["b3_diversificacao"], tipo="completar", pergunta="Quem coloca todo o dinheiro em uma só ação depende de uma só ___.",
           opcoes=["empresa", "conta", "cor", "data"], correta=0,
           explicacao="Se essa empresa for mal, todo o dinheiro sofre. Por isso espalhar costuma ser mais seguro para quem está começando."),
        _q(["b3_diversificacao", "gov_apostila06"], tipo="escolha", pergunta="Marta quer diversificar. Qual é o jeito mais coerente?",
           opcoes=["Misturar renda fixa e renda variável, com setores e prazos diferentes", "Comprar só ações de um mesmo setor", "Colocar tudo na mesma empresa", "Guardar tudo em um único produto"], correta=0,
           explicacao="Misturar tipos, setores e prazos espalha o risco. Concentrar tudo é o contrário da diversificação."),
        _q(["b3_diversificacao"], tipo="pares", pergunta="Ligue cada situação ao seu efeito no risco.",
           pares=[("Tudo em uma única ação", "O risco fica concentrado"), ("Investimentos diferentes e setores variados", "O risco fica espalhado"),
                  ("Crise que afeta o mercado todo", "Mesmo diversificada, a carteira pode cair")],
           explicacao="Espalhar ajuda, mas existem riscos que atingem tudo ao mesmo tempo."),
    ]),
    dict(id="lb_inv_golpes", unidade="ub_inv", titulo="Evite golpes de investimento", icone="🛡️", aula="ab_i_golpes", exercicios=[
        _q(["cvm_golpe"], tipo="escolha", pergunta="Qual destes é um sinal clássico de golpe de investimento?",
           opcoes=["Promessa de retorno alto e garantido", "Explicação clara dos riscos", "Empresa autorizada pela CVM", "Prazo e regras por escrito"], correta=0,
           explicacao="Investimento sério não garante lucro alto. Promessa de ganho certo e sem risco é o alerta mais comum."),
        _q(["cvm_golpe"], tipo="vf", pergunta="Quem pressiona para decidir agora está fazendo uma oferta de confiança.", correta=False,
           explicacao="A pressa impede de pensar e de pesquisar. É uma tática muito usada pelos golpistas."),
        _q(["cvm_golpe"], tipo="completar", pergunta="Antes de investir, confira se a empresa tem ___ da CVM.",
           opcoes=["autorização", "um desconto", "um sorteio", "uma curtida"], correta=0,
           explicacao="Empresas que oferecem investimentos ao público precisam de autorização. Se não aparece ou dificulta a consulta, desconfie."),
        _q(["cvm_golpe"], tipo="escolha", pergunta="Rita recebe uma mensagem de um \"consultor\" prometendo dobrar o dinheiro em pouco tempo, sem risco. O que fazer?",
           opcoes=["Desconfiar, não enviar dinheiro e checar a empresa", "Enviar um valor pequeno para testar", "Passar a oferta para os amigos", "Fornecer os dados da conta"], correta=0,
           explicacao="Dobrar o dinheiro rápido e sem risco não existe. Mesmo um valor pequeno pode ser o primeiro passo de um golpe maior."),
        _q(["cvm_golpe"], tipo="pares", pergunta="Ligue cada sinal de alerta ao motivo de desconfiar.",
           pares=[("Ganho garantido", "Investimento de verdade tem risco"), ("Pressa", "Impede de pensar e conferir"),
                  ("Pirâmide", "O ganho depende de trazer novas pessoas"), ("Pedido de dinheiro adiantado", "Dinheiro enviado para \"liberar\" ganhos some")],
           explicacao="Conhecer esses quatro sinais já protege contra a maioria das ofertas fraudulentas."),
    ]),
]

REESCRITAS: dict[str, dict] = {}
