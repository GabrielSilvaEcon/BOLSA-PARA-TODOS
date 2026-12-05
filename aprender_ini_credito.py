"""Aprender para iniciantes · CRÉDITO E CARTÕES — SÓ DADOS (mesmas regras de aprender_iniciante.py: um assunto por lição, sem conta,
fonte e data em cada pergunta). Lições novas entram na trilha "Comece por aqui"; as existentes mantêm o id e ganham aula e perguntas novas."""
from __future__ import annotations

V = "2026-12-05"

FONTES = {
    "fazenda_cartao": ("Ministério da Fazenda — Guia do Cartão de Crédito (Desenrola Brasil)",
                       "https://www.gov.br/fazenda/pt-br/acesso-a-informacao/acoes-e-programas/desenrola-brasil/educacao-financeira/guia-cartao-credito_atualizacao-ago2023-1.pdf"),
    "bcb_encargos": ("Banco Central — Resolução CMN 4.558/2017 (encargos por atraso)",
                     "https://normativos.bcb.gov.br/Lists/Normativos/Attachments/50345/Res_4558_v2_L.pdf"),
    "bcb_portabilidade": ("Banco Central — Resolução CMN 4.292/2013 (portabilidade de crédito)",
                          "https://www.bcb.gov.br/pre/normativos/res/2013/pdf/res_4292_v1_o.pdf"),
    "gov_portabilidade": ("Ministério da Justiça — Portabilidade eletrônica de crédito",
                          "https://www.gov.br/mj/pt-br/assuntos/noticias/comeca-a-vigorar-a-portabilidade-eletronica-de-credito"),
    "gov_cadastro": ("gov.br — Cadastro Positivo", "https://www.gov.br/pt-br/noticias/financas-impostos-e-gestao-publica/2020/01/cadastro-positivo-ja-esta-no-ar"),
    "lc166": ("Lei Complementar 166/2019 — Cadastro Positivo", "https://www.planalto.gov.br/ccivil_03/leis/lcp/lcp166.htm"),
    "serasa_score": ("Serasa — O que é score de crédito", "https://www.serasa.com.br/score/blog/o-que-e-score-de-credito/"),
    "procon_cartao": ("Procon-SP — Cartão de crédito", "https://www.procon.sp.gov.br/wp-content/uploads/2021/02/CartaodeCredito.pdf"),
    "procon_pr_fechamento": ("Procon-PR — Data de fechamento das faturas",
                             "https://www.justica.pr.gov.br/Noticia/Procon-PR-notifica-bancos-por-suposta-alteracao-de-data-de-fechamento-das-faturas-de-cartao"),
    "caixa_cartoes": ("Caixa — Perguntas frequentes sobre cartões", "https://www.caixa.gov.br/voce/cartoes/perguntas-frequentes/Paginas/default.aspx"),
    "bcb_consignado": ("Banco Central — Estudo sobre o empréstimo consignado", "https://bcb.gov.br/nor/relcidfin/docs/art7_emprestimo_consignado.pdf"),
}


def _q(fonte, **kw):
    return dict(kw, fonte=fonte, validado=V)


_A = dict(dificuldade="iniciante", relacionadas=[], assunto="fundamentos")

# Ordem da trilha "Comece por aqui: crédito e cartões" (as já existentes seguem nas suas trilhas de origem).
NOVAS = ["lb_o_que_credito", "lb_debito_credito", "lb_limite", "lb_pag_minimo", "lb_juros_atraso", "lb_score", "lb_cadastro_positivo",
         "lb_emprestimo", "lb_consignado", "lb_portabilidade", "lb_usar_cartao"]

AULAS = [
    dict(_A, id="ab_o_que_credito", titulo="O que é crédito", min=3, fontes=["bcb_caderno", "bcb_glossario"],
         iniciante="**Crédito** é receber dinheiro, ou poder comprar agora, e **pagar depois**. Quem empresta cobra **juros**: é o preço de usar o dinheiro dos outros.\n\n"
                   "Crédito não é dinheiro seu. Ele é uma **dívida** que você assumiu e que precisa ser paga na data combinada.\n\n"
                   "**Onde ele aparece:** no cartão de crédito, no empréstimo e no financiamento de um bem grande, como um carro ou uma casa.\n\n"
                   "**Exemplo do dia a dia:** Paula compra um celular no crédito e só paga na fatura do mês seguinte. Até lá, o celular já é dela, "
                   "mas a dívida também.\n\n"
                   "**Por que isso importa:** crédito bem usado ajuda a organizar compras e imprevistos. Mal usado, os juros pesam mais do que o próprio benefício.\n\n"
                   "**Em uma frase:** crédito é dinheiro de hoje que você paga amanhã, e quem empresta cobra juros por isso."),
    dict(_A, id="ab_limite", titulo="Limite do cartão", min=3, fontes=["fazenda_cartao"],
         iniciante="O **limite** é o valor máximo que você pode usar no cartão de crédito. Quem define esse valor é o **banco que emitiu o cartão**, "
                   "olhando o seu perfil e a sua renda.\n\n"
                   "**Como ele funciona:** cada compra no crédito **diminui o limite disponível**. Quando você paga a fatura, o limite volta a ficar livre.\n\n"
                   "**Limite alto não é renda extra.** Ele só mostra até onde o banco aceita adiantar. Quem usa o limite inteiro tem menos folga para imprevistos "
                   "e mais risco de não conseguir pagar a fatura.\n\n"
                   "**Exemplo do dia a dia:** Rafael tem um limite confortável, mas tenta manter as compras em uma parte dele. Assim, se precisar de algo "
                   "urgente, ainda tem limite livre.\n\n"
                   "**Em uma frase:** o limite é o teto que o banco define para você usar, não o quanto você deve gastar."),
    dict(_A, id="ab_pag_minimo", titulo="Pagamento mínimo", min=3, fontes=["bcb_glossario"],
         iniciante="O **pagamento mínimo** é o **menor valor** que o banco aceita para você pagar da fatura do cartão. Ele existe, mas é uma armadilha para quem não conhece o efeito.\n\n"
                   "**O que acontece:** se você paga só o mínimo, **o restante da fatura não some**. Ele entra no **crédito rotativo**, e os juros passam a ser "
                   "cobrados sobre o que ficou sem pagar. O Banco Central explica que os juros do rotativo estão entre os mais altos do mercado.\n\n"
                   "**Exemplo do dia a dia:** Lúcia não conseguiu pagar a fatura inteira e pagou só o mínimo. Na fatura seguinte, além das compras novas, "
                   "ela encontrou a dívida antiga com juros.\n\n"
                   "**Na prática:** o mínimo serve só como socorro em um aperto. O melhor caminho é pagar a fatura inteira e, se não der, buscar uma alternativa "
                   "mais barata do que o rotativo.\n\n"
                   "**Em uma frase:** pagar o mínimo não quita a fatura, e o resto vira dívida com juros altos."),
    dict(_A, id="ab_juros_atraso", titulo="Juros e multas por atraso", min=3, fontes=["bcb_encargos"],
         iniciante="Quando uma conta ou parcela **atrasa**, o banco pode cobrar um custo extra. O Banco Central limita o que pode ser cobrado: são só estes encargos.\n\n"
                   "- **Juros remuneratórios por dia de atraso:** os mesmos juros do contrato, contados dia a dia sobre o valor vencido.\n"
                   "- **Juros de mora:** juros pelo atraso, seguindo o que a lei determina.\n"
                   "- **Multa:** penalidade pelo atraso, nos termos da lei.\n\n"
                   "**O que o banco não pode:** cobrar qualquer outro valor além desses encargos. E a forma de cobrança tem de estar escrita no contrato.\n\n"
                   "**Exemplo do dia a dia:** Marcos atrasou uma parcela. Na fatura seguinte, viu o valor da parcela mais juros e multa. Cada um aparece "
                   "separado, e ele pôde conferir o que estava no contrato.\n\n"
                   "**Na prática:** o atraso sempre custa mais. Se não for possível pagar, procure o banco **antes** do vencimento para negociar.\n\n"
                   "**Em uma frase:** o atraso gera juros e multa, e o banco só pode cobrar o que o contrato e as regras permitem."),
    dict(_A, id="ab_score", titulo="Score de crédito", min=3, fontes=["serasa_score"],
         iniciante="O **score de crédito** é uma **pontuação** que mostra a chance de uma pessoa pagar as contas em dia. Bancos e lojas usam essa nota para decidir "
                   "se vão dar crédito e em que condições.\n\n"
                   "**Quem calcula:** empresas autorizadas, os chamados birôs de crédito. Cada uma usa o seu próprio modelo, e **você não calcula a nota, só consulta**.\n\n"
                   "**O que costuma pesar:** pagar as contas em dia, o histórico de pagamentos, as dívidas em aberto e a quantidade de pedidos de crédito recentes.\n\n"
                   "**Exemplo do dia a dia:** Helena paga as contas em dia há anos. Quando pediu um cartão, o banco viu a boa nota dela e aprovou.\n\n"
                   "**Atenção:** score alto ajuda, mas não garante aprovação. Cada instituição decide com base na sua própria política.\n\n"
                   "**Em uma frase:** score é a nota que mostra o seu histórico de pagador, e o que mais o melhora é pagar em dia."),
    dict(_A, id="ab_cadastro_positivo", titulo="Cadastro Positivo", min=3, fontes=["gov_cadastro", "lc166"],
         iniciante="O **Cadastro Positivo** é um banco de dados com o **histórico das suas contas pagas em dia**. Ele serve para mostrar que você é bom pagador, "
                   "não só para listar quem deve.\n\n"
                   "**Como você entra:** a inclusão é **automática**. Se quiser sair, pode pedir o cancelamento, de graça, a uma das empresas que administram esses dados.\n\n"
                   "**O que muda:** quem avalia o seu crédito passa a ver o seu histórico completo, e isso tende a ajudar quem paga em dia.\n\n"
                   "**Atenção:** sair do Cadastro Positivo **não apaga dívidas**. Quem está em atraso pode continuar aparecendo nos cadastros de inadimplentes.\n\n"
                   "**Exemplo do dia a dia:** Diego sempre pagou o aluguel e a luz em dia. Com o Cadastro Positivo, essa pontualidade aparece para o banco quando ele pede crédito.\n\n"
                   "**Em uma frase:** o Cadastro Positivo mostra quem paga em dia, entra automático e pode ser cancelado, mas não apaga dívidas."),
    dict(_A, id="ab_emprestimo", titulo="Empréstimo pessoal", min=3, fontes=["procon_cartao", "bcb_caderno"],
         iniciante="No **empréstimo pessoal**, o banco coloca o dinheiro na sua conta e você devolve em **parcelas**, com **juros**. Você usa o dinheiro como quiser, "
                   "mas continua devendo até pagar a última parcela.\n\n"
                   "**O que perguntar antes de assinar:** qual é a **taxa de juros**, qual é o **valor de cada parcela** e qual é o **valor total** que você vai pagar no fim. "
                   "O total é sempre maior do que o valor que você recebeu.\n\n"
                   "**Exemplo do dia a dia:** Sônia precisava de dinheiro para um conserto urgente. Antes de contratar, pediu a simulação de dois bancos e comparou "
                   "o total a pagar em cada um, e não só o valor da parcela.\n\n"
                   "**Cuidado:** parcela pequena pode esconder prazo longo e custo total alto. Compare sempre o custo total.\n\n"
                   "**Em uma frase:** empréstimo é dinheiro emprestado devolvido em parcelas com juros, e o que vale comparar é o custo total."),
    dict(_A, id="ab_consignado", titulo="Crédito consignado", min=3, fontes=["bcb_glossario", "bcb_consignado"],
         iniciante="No **crédito consignado**, a parcela é **descontada direto do seu salário ou benefício**, antes de o dinheiro chegar a você. "
                   "Para isso, é preciso **autorizar** o desconto de forma prévia e expressa.\n\n"
                   "**Por que os juros costumam ser menores:** como o desconto é automático, o banco corre menos risco de não receber. "
                   "O Banco Central aponta essa característica como a razão de ele ser a modalidade de empréstimo pessoal mais barata.\n\n"
                   "**O limite:** existe uma **margem consignável**, que é o teto da renda que pode ser comprometido com essas parcelas.\n\n"
                   "**Exemplo do dia a dia:** Aurora é servidora e contratou um consignado. Todo mês a parcela sai direto do contracheque, e ela já recebe o salário líquido.\n\n"
                   "**Cuidado:** como o desconto é automático, o consignado diminui o que sobra para o resto do mês. Ele só vale a pena quando o dinheiro vai para algo que realmente compensa.\n\n"
                   "**Em uma frase:** consignado é empréstimo descontado em folha, com juros menores, mas que reduz o salário que sobra."),
    dict(_A, id="ab_portabilidade", titulo="Portabilidade de crédito", min=3, fontes=["bcb_portabilidade", "gov_portabilidade"],
         iniciante="**Portabilidade de crédito** é **transferir uma dívida para outro banco**, a seu pedido, para pagar menos juros ou ter condições melhores.\n\n"
                   "**Como funciona:** você negocia um novo crédito com outro banco, e ele paga a dívida no banco antigo. A partir daí, você deve ao banco novo.\n\n"
                   "**Seus direitos:** o banco atual **não pode negar ou dificultar** a saída. A troca é feita por sistema eletrônico entre os bancos, e os custos dessa troca "
                   "**não podem ser repassados a você**.\n\n"
                   "**Os limites:** o valor e o prazo da nova dívida não podem passar do saldo e do prazo que faltavam. O banco novo não é obrigado a aceitar: ele também analisa o seu crédito.\n\n"
                   "**Exemplo do dia a dia:** Caio tinha um empréstimo com juros altos. Ele achou um banco com juros menores, pediu a portabilidade e passou a pagar menos nas parcelas.\n\n"
                   "**Em uma frase:** portabilidade é levar a dívida para o banco que cobra menos, sem o banco antigo poder impedir."),
    dict(_A, id="ab_usar_cartao", titulo="Usar o cartão a seu favor", min=3, fontes=["bcb_glossario", "fazenda_cartao"],
         iniciante="O cartão pode ser aliado ou armadilha. A diferença está em **como você usa**.\n\n"
                   "**Hábitos que funcionam:**\n"
                   "- Pagar a **fatura inteira** todo mês. Assim não há juros.\n"
                   "- Tratar o cartão como **meio de pagamento**, e não como renda extra.\n"
                   "- **Acompanhar a fatura** durante o mês, e não só no vencimento.\n"
                   "- **Não usar o limite inteiro**: deixar folga para imprevistos.\n"
                   "- **Evitar o pagamento mínimo** e o rotativo, que têm juros muito altos.\n\n"
                   "**Exemplo do dia a dia:** Nina só compra no cartão o que já está no orçamento do mês e olha a fatura toda semana. No vencimento, paga tudo e não paga nada a mais.\n\n"
                   "**Em uma frase:** use o cartão só para o que cabe no seu orçamento e pague a fatura inteira."),
    # ------------------------------------------------------------------ reescritas (mesmos ids de lição)
    dict(_A, id="ab_r_fatura", titulo="Como funciona a fatura", min=3, fontes=["fazenda_cartao", "bcb_glossario"],
         iniciante="A **fatura** é o resumo de tudo o que você comprou no cartão de crédito em um período. É nela que você vê quanto deve e até quando pagar.\n\n"
                   "**O que a fatura mostra:** as compras, o **limite** de crédito, a **data de vencimento**, o valor total e a taxa de juros do período atual e do seguinte. "
                   "A opção sugerida de pagamento deve ser o **valor total**.\n\n"
                   "**Por que olhar:** conferir a fatura é a forma de achar compras que você não reconhece e de saber, antes do vencimento, quanto vai precisar pagar.\n\n"
                   "**Exemplo do dia a dia:** Tiago abriu a fatura e viu uma assinatura que tinha esquecido. Ele cancelou na hora e deixou de pagar por ela nos meses seguintes.\n\n"
                   "**Em uma frase:** a fatura é o resumo do que você deve no cartão, e o certo é conferir e pagar o valor total."),
    dict(_A, id="ab_r_datas", titulo="Fechamento e vencimento", min=3, fontes=["procon_pr_fechamento", "caixa_cartoes", "bcb_glossario"],
         iniciante="Duas datas mandam na fatura do cartão.\n\n"
                   "**Fechamento:** é o dia em que a fatura \"fecha\". As compras feitas **depois** dele costumam entrar só na **fatura seguinte**. "
                   "A fatura atual informa a data prevista de fechamento da próxima.\n\n"
                   "**Vencimento:** é o dia limite para **pagar a fatura**. Pagar o total até essa data evita juros.\n\n"
                   "**Dica prática:** comprar logo **depois** do fechamento dá mais tempo até pagar aquela compra. Ela só aparece na fatura do mês seguinte.\n\n"
                   "**Exemplo do dia a dia:** Bruna fez uma compra um dia depois do fechamento. Ela só entrou na fatura seguinte, e o dinheiro ficou na conta por mais tempo.\n\n"
                   "**Atenção:** as datas valem para o seu cartão. Confira no aplicativo ou no contrato do seu banco.\n\n"
                   "**Em uma frase:** o fechamento decide em qual fatura a compra entra, e o vencimento é o último dia para pagá-la."),
    dict(_A, id="ab_r_rotativo", titulo="Juros do cartão e rotativo", min=3, fontes=["bcb_glossario", "procon_cartao"],
         iniciante="O **crédito rotativo** é o que acontece com o valor da fatura que **não foi pago até o vencimento**. Esse saldo passa a render **juros**, e os juros do rotativo "
                   "estão entre os mais altos do mercado, segundo o Banco Central.\n\n"
                   "**Como se cai nele:** pagando só o mínimo, ou pagando um valor menor que o total.\n\n"
                   "**Por que é perigoso:** a dívida cresce rápido e a pessoa pode acabar usando parte do dinheiro do mês só para pagar juros.\n\n"
                   "**Alternativas:** pagar a fatura inteira, ou, se não der, buscar uma dívida **mais barata** para quitar o saldo. O parcelamento da fatura só pode ser feito com a sua autorização expressa, "
                   "e nem sempre a oferta na fatura é a mais barata: vale comparar.\n\n"
                   "**Exemplo do dia a dia:** Fábio entrou no rotativo por dois meses seguidos. Percebeu que a dívida estava maior que as compras e procurou outra forma de quitar.\n\n"
                   "**Em uma frase:** rotativo é o saldo da fatura sem pagar, com juros altos, e o melhor é evitar."),
    dict(_A, id="ab_r_parcelas", titulo="Parcelamentos", min=3, fontes=["procon_cartao"],
         iniciante="Parcelar uma compra no cartão pode ser de dois tipos.\n\n"
                   "- **Parcelado pela loja, sem juros:** o preço é dividido e você paga o mesmo total.\n"
                   "- **Parcelado pela administradora do cartão, com juros:** você paga um total maior que o preço à vista.\n\n"
                   "**O que perguntar:** se há **juros**, qual é a **taxa**, qual é o **valor de cada parcela** e qual é o **valor total** que você vai pagar.\n\n"
                   "**Sobre parcelar a fatura:** a administradora **não é obrigada** a parcelar, e o parcelamento só pode ser feito com a sua **autorização expressa**. "
                   "A condição oferecida na própria fatura nem sempre é a melhor, então vale pesquisar.\n\n"
                   "**Exemplo do dia a dia:** Clara comparou o parcelamento da loja com o do cartão antes de decidir. A loja oferecia sem juros e foi a escolha mais barata.\n\n"
                   "**Cuidado:** muitas parcelas pequenas ocupam o limite e o orçamento dos meses seguintes.\n\n"
                   "**Em uma frase:** parcelar sem juros pela loja é diferente de parcelar com juros pelo cartão, e o total a pagar é o que decide."),
]

LICOES = [
    dict(id="lb_o_que_credito", unidade="ub_cred", titulo="O que é crédito", icone="🤝", aula="ab_o_que_credito", exercicios=[
        _q(["bcb_caderno"], tipo="escolha", pergunta="O que é crédito?",
           opcoes=["Receber dinheiro ou comprar agora e pagar depois", "Dinheiro de presente do banco", "Um desconto fixo em todas as compras", "O saldo guardado na poupança"], correta=0,
           explicacao="Crédito é usar agora um dinheiro que você vai pagar depois. Ele nunca é dinheiro seu: é uma dívida."),
        _q(["bcb_caderno"], tipo="escolha", pergunta="Por que quem empresta dinheiro cobra juros?",
           opcoes=["É o preço de usar o dinheiro dos outros", "É uma taxa para abrir a conta", "É um imposto que o banco repassa ao cliente", "É um prêmio para quem pede crédito"], correta=0,
           explicacao="Os juros são o custo de usar um dinheiro que não é seu. Quanto mais tempo você demora a pagar, mais caro fica."),
        _q(["bcb_caderno"], tipo="vf", pergunta="Crédito é dinheiro seu que o banco guarda para você.", correta=False,
           explicacao="Crédito é dinheiro do banco que você assume pagar. Se ele fosse seu, não haveria dívida nem juros."),
        _q(["bcb_caderno", "bcb_glossario"], tipo="completar", pergunta="Cartão de crédito, empréstimo e financiamento são formas de ___.",
           opcoes=["crédito", "investimento", "poupança", "doação"], correta=0,
           explicacao="As três são maneiras de usar dinheiro agora e pagar depois, e todas geram dívida."),
        _q(["bcb_caderno"], tipo="pares", pergunta="Ligue cada forma de crédito ao seu exemplo.",
           pares=[("Cartão de crédito", "Compra paga na fatura do mês seguinte"), ("Empréstimo", "Dinheiro na conta, devolvido em parcelas"),
                  ("Financiamento", "Compra de um bem grande, como um carro ou uma casa")],
           explicacao="Todas são crédito: mudam a forma de receber e o prazo para pagar."),
    ]),
    dict(id="lb_limite", unidade="ub_cred", titulo="Limite do cartão", icone="📏", aula="ab_limite", exercicios=[
        _q(["fazenda_cartao"], tipo="escolha", pergunta="Quem define o limite do seu cartão de crédito?",
           opcoes=["O banco que emitiu o cartão, olhando o seu perfil", "A loja onde você compra", "O governo", "Você mesmo, no aplicativo"], correta=0,
           explicacao="O limite é definido pela instituição emissora, de acordo com o perfil e a renda do cliente."),
        _q(["fazenda_cartao"], tipo="vf", pergunta="Cada compra no crédito diminui o limite que ainda está disponível.", correta=True,
           explicacao="O limite disponível cai a cada compra e é restabelecido quando a fatura é paga."),
        _q(["fazenda_cartao"], tipo="completar", pergunta="O limite do cartão volta a ficar livre quando você ___.",
           opcoes=["paga a fatura", "troca de cartão", "fecha a conta", "faz uma compra grande"], correta=0,
           explicacao="Ao pagar a fatura, o valor volta a ficar disponível para novas compras."),
        _q(["fazenda_cartao"], tipo="escolha", pergunta="Um limite alto no cartão significa que:",
           opcoes=["O banco aceita adiantar mais, mas você não precisa gastar tudo", "Você ganhou dinheiro extra", "Você pode deixar de pagar a fatura", "Você não terá juros em nenhuma situação"], correta=0,
           explicacao="Limite é só o teto que o banco aceita adiantar. Ele não é dinheiro seu e não deve ser tratado como renda."),
        _q(["fazenda_cartao"], tipo="escolha", pergunta="Por que é bom deixar parte do limite livre?",
           opcoes=["Para ter folga em caso de imprevisto", "Para pagar menos juros", "Porque o banco exige", "Para o limite aumentar sozinho"], correta=0,
           explicacao="Quem usa o limite inteiro fica sem margem para uma emergência e corre mais risco de não conseguir pagar a fatura."),
    ]),
    dict(id="lb_pag_minimo", unidade="ub_cred", titulo="Pagamento mínimo", icone="⚠️", aula="ab_pag_minimo", exercicios=[
        _q(["bcb_glossario"], tipo="escolha", pergunta="O que é o pagamento mínimo da fatura?",
           opcoes=["O menor valor que o banco aceita que você pague", "O valor total da fatura", "Um desconto dado pelo banco", "A multa por atraso"], correta=0,
           explicacao="É o menor valor aceito na fatura. Pagar só ele não quita a dívida."),
        _q(["bcb_glossario"], tipo="escolha", pergunta="O que acontece com o que sobrou da fatura se você paga só o mínimo?",
           opcoes=["Entra no rotativo, com juros", "É perdoado pelo banco", "Vira dinheiro do banco", "Fica congelado sem juros"], correta=0,
           explicacao="O restante passa para o crédito rotativo e os juros são cobrados sobre ele."),
        _q(["bcb_glossario"], tipo="vf", pergunta="Pagar o mínimo quita a fatura.", correta=False,
           explicacao="Quitar é pagar o valor total. O mínimo só evita o atraso, e o resto vira dívida com juros."),
        _q(["bcb_glossario"], tipo="completar", pergunta="Os juros do crédito rotativo estão entre os ___ do mercado.",
           opcoes=["mais altos", "mais baixos", "mais estáveis", "mais justos"], correta=0,
           explicacao="O Banco Central avisa que os juros do rotativo estão entre os mais altos do mercado."),
        _q(["bcb_glossario"], tipo="escolha", pergunta="Lúcia não conseguiu pagar a fatura toda. Qual atitude é a mais prudente?",
           opcoes=["Buscar uma alternativa mais barata que o rotativo", "Pagar o mínimo todo mês", "Ignorar a fatura", "Pedir mais limite para pagar a fatura"], correta=0,
           explicacao="O rotativo é caro. Se não dá para pagar tudo, vale procurar outra forma de quitar que custe menos juros."),
    ]),
    dict(id="lb_juros_atraso", unidade="ub_cred", titulo="Juros e multas por atraso", icone="⏰", aula="ab_juros_atraso", exercicios=[
        _q(["bcb_encargos"], tipo="escolha", pergunta="O que acontece com uma parcela que atrasa?",
           opcoes=["O banco pode cobrar juros e multa", "Ela é perdoada", "O banco devolve parte do dinheiro", "Nada muda no valor"], correta=0,
           explicacao="O atraso gera encargos: juros e multa, dentro do que o contrato e as regras permitem."),
        _q(["bcb_encargos"], tipo="pares", pergunta="Ligue cada encargo ao que ele é.",
           pares=[("Juros remuneratórios", "Os juros do contrato, contados dia a dia no atraso"), ("Juros de mora", "Juros pelo atraso, conforme a lei"),
                  ("Multa", "Penalidade pelo atraso, conforme a lei")],
           explicacao="São esses os encargos que o banco pode cobrar pelo atraso, cada um com a sua função."),
        _q(["bcb_encargos"], tipo="vf", pergunta="O banco pode cobrar outros valores além dos encargos previstos nas regras.", correta=False,
           explicacao="O Banco Central proíbe cobrar valores além dos encargos permitidos, e a forma de cobrança tem de constar do contrato."),
        _q(["bcb_encargos"], tipo="completar", pergunta="A forma de cobrança dos encargos por atraso tem de estar no ___.",
           opcoes=["contrato", "cartão", "aplicativo de outra empresa", "extrato do vizinho"], correta=0,
           explicacao="A cobrança precisa estar prevista no contrato, para você saber de antemão o que acontece se atrasar."),
        _q(["bcb_encargos"], tipo="escolha", pergunta="Marcos sabe que vai atrasar uma parcela. O que ele deve fazer?",
           opcoes=["Procurar o banco antes do vencimento para negociar", "Esperar o atraso passar", "Deixar de pagar outras contas", "Trocar de banco sem avisar"], correta=0,
           explicacao="Conversar antes do vencimento dá mais chance de achar uma solução e evita que os encargos cresçam."),
    ]),
    dict(id="lb_score", unidade="ub_cred", titulo="Score de crédito", icone="📊", aula="ab_score", exercicios=[
        _q(["serasa_score"], tipo="escolha", pergunta="O que o score de crédito mostra?",
           opcoes=["A chance de a pessoa pagar as contas em dia", "O quanto a pessoa tem na poupança", "O salário da pessoa", "Quantos cartões ela possui"], correta=0,
           explicacao="O score é uma pontuação sobre o seu comportamento de pagamento. Quanto melhor ele é, mais fácil costuma ser conseguir crédito."),
        _q(["serasa_score"], tipo="vf", pergunta="Você pode calcular a sua pontuação de score sozinho.", correta=False,
           explicacao="O cálculo é feito automaticamente pelos birôs de crédito com modelos próprios. Você só consulta a sua nota."),
        _q(["serasa_score"], tipo="escolha", pergunta="Qual atitude mais ajuda a manter um bom score?",
           opcoes=["Pagar as contas em dia", "Pedir muitos cartões de uma vez", "Deixar contas vencerem sem pagar", "Ignorar o seu histórico"], correta=0,
           explicacao="O histórico de pagamentos em dia é um dos fatores que mais pesam na pontuação."),
        _q(["serasa_score"], tipo="completar", pergunta="Quem usa o score para decidir se dá crédito são bancos e ___.",
           opcoes=["lojas", "escolas", "vizinhos", "taxistas"], correta=0,
           explicacao="Instituições financeiras e lojas que vendem a prazo usam o score como uma das informações para decidir."),
        _q(["serasa_score"], tipo="vf", pergunta="Um score alto garante que o crédito será aprovado.", correta=False,
           explicacao="O score ajuda, mas cada instituição tem a sua própria política e pode negar mesmo com nota boa."),
    ]),
    dict(id="lb_cadastro_positivo", unidade="ub_cred", titulo="Cadastro Positivo", icone="✅", aula="ab_cadastro_positivo", exercicios=[
        _q(["gov_cadastro", "lc166"], tipo="escolha", pergunta="O que é o Cadastro Positivo?",
           opcoes=["Um banco de dados com o histórico de contas pagas em dia", "Uma lista de quem está devendo", "Um tipo de cartão", "Uma conta de investimentos"], correta=0,
           explicacao="Ele reúne o histórico de pagamentos para mostrar que você é bom pagador."),
        _q(["gov_cadastro", "lc166"], tipo="vf", pergunta="A inclusão no Cadastro Positivo é feita automaticamente.", correta=True,
           explicacao="Desde a mudança na lei, a inclusão é automática para quem tem informações financeiras."),
        _q(["gov_cadastro", "lc166"], tipo="vf", pergunta="Cancelar o Cadastro Positivo apaga as suas dívidas.", correta=False,
           explicacao="Cancelar só tira o seu histórico do cadastro. As dívidas continuam existindo e podem aparecer nos cadastros de inadimplentes."),
        _q(["gov_cadastro", "lc166"], tipo="escolha", pergunta="Como alguém que não quer participar pode sair do Cadastro Positivo?",
           opcoes=["Pedindo o cancelamento, de graça, a uma das empresas que administram os dados", "Pagando uma taxa ao banco", "Não é possível sair", "Mudando de cidade"], correta=0,
           explicacao="A lei garante o cancelamento gratuito, solicitado a um dos gestores do cadastro."),
        _q(["gov_cadastro", "lc166"], tipo="completar", pergunta="O Cadastro Positivo mostra principalmente quem paga as contas ___.",
           opcoes=["em dia", "atrasadas", "pela primeira vez", "só em dinheiro"], correta=0,
           explicacao="O foco do cadastro é o histórico de pagamentos em dia, que ajuda quem tem bom comportamento."),
    ]),
    dict(id="lb_emprestimo", unidade="ub_cred", titulo="Empréstimo pessoal", icone="🏦", aula="ab_emprestimo", exercicios=[
        _q(["bcb_caderno"], tipo="escolha", pergunta="Como funciona um empréstimo pessoal?",
           opcoes=["O banco entrega o dinheiro e você devolve em parcelas, com juros", "O banco dá o dinheiro de presente", "Você paga tudo antes de receber", "O dinheiro vem sem nenhum custo"], correta=0,
           explicacao="Você recebe o valor agora e devolve em parcelas, com juros. No fim, paga mais do que recebeu."),
        _q(["procon_cartao"], tipo="escolha", pergunta="Qual informação você deve pedir antes de contratar?",
           opcoes=["A taxa de juros, o valor da parcela e o valor total a pagar", "Só o valor da parcela", "Só o nome do gerente", "Só a data da primeira parcela"], correta=0,
           explicacao="Só olhar a parcela engana. O que mostra o custo real é a taxa e o valor total que você vai pagar."),
        _q(["procon_cartao"], tipo="vf", pergunta="Parcela pequena sempre significa empréstimo barato.", correta=False,
           explicacao="Parcelas pequenas podem esconder um prazo longo e um custo total alto. Compare sempre o valor total."),
        _q(["bcb_caderno"], tipo="completar", pergunta="No empréstimo, o total pago no fim é ___ do que o valor recebido.",
           opcoes=["maior", "igual", "menor", "metade"], correta=0,
           explicacao="Os juros fazem o total pago ser maior do que o valor que você recebeu."),
        _q(["procon_cartao"], tipo="escolha", pergunta="Antes de pegar um empréstimo, qual é a atitude mais prudente?",
           opcoes=["Comparar o total a pagar em mais de um banco", "Aceitar a primeira oferta", "Pegar o maior valor possível", "Assinar sem ler o contrato"], correta=0,
           explicacao="Comparar o total a pagar entre bancos mostra qual oferta realmente custa menos."),
    ]),
    dict(id="lb_consignado", unidade="ub_cred", titulo="Crédito consignado", icone="🧾", aula="ab_consignado", exercicios=[
        _q(["bcb_glossario"], tipo="escolha", pergunta="No crédito consignado, de onde sai a parcela?",
           opcoes=["Direto do salário ou benefício", "Da conta de um parente", "Do cartão de crédito", "De um boleto enviado pelo correio"], correta=0,
           explicacao="A parcela é descontada na folha de pagamento ou no benefício, antes de o dinheiro chegar a você."),
        _q(["bcb_glossario"], tipo="vf", pergunta="O desconto no consignado exige autorização prévia e expressa do cliente.", correta=True,
           explicacao="A consignação em folha depende de autorização prévia e expressa da pessoa para a instituição financeira."),
        _q(["bcb_consignado"], tipo="escolha", pergunta="Por que os juros do consignado costumam ser menores?",
           opcoes=["Porque o desconto automático reduz o risco de o banco não receber", "Porque o governo paga a diferença", "Porque a parcela é sempre pequena", "Porque o banco não precisa de lucro"], correta=0,
           explicacao="Como a parcela sai direto da folha, o risco de calote cai e o banco consegue cobrar menos."),
        _q(["bcb_glossario"], tipo="completar", pergunta="O limite do que pode ser descontado da renda no consignado se chama margem ___.",
           opcoes=["consignável", "tributária", "bancária", "fiscal"], correta=0,
           explicacao="A margem consignável é o teto da renda que pode ser comprometido com esse tipo de empréstimo."),
        _q(["bcb_consignado"], tipo="escolha", pergunta="Qual é o principal cuidado ao contratar um consignado?",
           opcoes=["Ele reduz o salário que sobra todo mês", "Ele não tem nenhum risco", "Ele cobra juros mais altos que o cartão", "Ele só serve para quem não trabalha"], correta=0,
           explicacao="Como o desconto é automático, o dinheiro que sobra para o resto do mês diminui. Vale contratar só quando compensa."),
    ]),
    dict(id="lb_portabilidade", unidade="ub_cred", titulo="Portabilidade de crédito", icone="🔁", aula="ab_portabilidade", exercicios=[
        _q(["bcb_portabilidade", "gov_portabilidade"], tipo="escolha", pergunta="O que é a portabilidade de crédito?",
           opcoes=["Transferir uma dívida para outro banco, a pedido do cliente", "Levar o cartão para outro país", "Pedir dinheiro emprestado a um amigo", "Cancelar uma dívida sem pagar"], correta=0,
           explicacao="É a transferência da dívida para outra instituição, geralmente para conseguir condições melhores."),
        _q(["bcb_portabilidade", "gov_portabilidade"], tipo="vf", pergunta="O banco atual pode negar ou dificultar a portabilidade.", correta=False,
           explicacao="As regras impedem que o banco de origem negue ou dificulte a saída do cliente."),
        _q(["bcb_portabilidade", "gov_portabilidade"], tipo="vf", pergunta="Os custos da troca entre os bancos podem ser repassados ao cliente.", correta=False,
           explicacao="Os custos de troca de informações e de transferência dos recursos entre os bancos não podem ser repassados ao consumidor."),
        _q(["bcb_portabilidade"], tipo="completar", pergunta="O valor e o prazo da nova dívida não podem ser ___ do que faltava na antiga.",
           opcoes=["maiores", "menores", "iguais a zero", "livres"], correta=0,
           explicacao="Na portabilidade, o novo contrato fica limitado ao saldo devedor e ao prazo que ainda restavam."),
        _q(["bcb_portabilidade", "gov_portabilidade"], tipo="escolha", pergunta="Se o novo banco recusar a portabilidade, o que isso significa?",
           opcoes=["Ele não é obrigado a aceitar, pois faz a sua própria análise de crédito", "O banco antigo deve perdoar a dívida", "A dívida some", "Você perde o direito de pedir em outro banco"], correta=0,
           explicacao="O novo banco analisa o seu crédito e pode não aceitar. Você pode tentar com outras instituições."),
    ]),
    dict(id="lb_usar_cartao", unidade="ub_cred", titulo="Usar o cartão a seu favor", icone="🎯", aula="ab_usar_cartao", exercicios=[
        _q(["bcb_glossario"], tipo="escolha", pergunta="Qual é o hábito mais importante para usar bem o cartão de crédito?",
           opcoes=["Pagar a fatura inteira todo mês", "Pagar só o mínimo", "Usar todo o limite", "Parcelar tudo"], correta=0,
           explicacao="Pagando a fatura inteira até o vencimento, o cartão funciona só como meio de pagamento e não gera juros."),
        _q(["bcb_glossario", "fazenda_cartao"], tipo="vf", pergunta="O limite do cartão deve ser tratado como se fosse renda extra.", correta=False,
           explicacao="O limite é dinheiro do banco que você vai ter de pagar. Gastar além do orçamento só gera dívida."),
        _q(["fazenda_cartao"], tipo="completar", pergunta="Acompanhar a fatura durante o mês ajuda a evitar ___.",
           opcoes=["surpresas", "lucros", "juros de poupança", "o vencimento"], correta=0,
           explicacao="Quem confere os gastos ao longo do mês não leva susto no vencimento e identifica compras estranhas."),
        _q(["bcb_glossario"], tipo="escolha", pergunta="Qual dessas práticas deve ser evitada?",
           opcoes=["Entrar no rotativo", "Conferir a fatura", "Deixar parte do limite livre", "Comprar só o que cabe no orçamento"], correta=0,
           explicacao="O rotativo tem juros entre os mais altos do mercado e deve ser evitado."),
        _q(["bcb_glossario", "fazenda_cartao"], tipo="ordenar", pergunta="Coloque na ordem o uso saudável do cartão.",
           itens=["Planejar o que cabe no orçamento", "Comprar só dentro desse plano", "Acompanhar a fatura durante o mês", "Pagar a fatura inteira no vencimento"],
           explicacao="Planejar, comprar dentro do plano, acompanhar e pagar tudo mantém o cartão como aliado."),
    ]),
]

REESCRITAS = {
    "lf_fatura": dict(aula="ab_r_fatura", exercicios=[
        _q(["fazenda_cartao", "bcb_glossario"], tipo="escolha", pergunta="O que é a fatura do cartão de crédito?",
           opcoes=["O resumo das compras do período e do que você deve pagar", "Um boleto de investimento", "Um prêmio do banco", "O comprovante de uma compra à vista"], correta=0,
           explicacao="A fatura reúne as compras do período no crédito e mostra quanto você deve e até quando."),
        _q(["fazenda_cartao"], tipo="escolha", pergunta="Qual dessas informações aparece na fatura?",
           opcoes=["O limite e a data de vencimento", "A senha do cartão", "O saldo da poupança", "A renda do vizinho"], correta=0,
           explicacao="A fatura traz as compras, o limite, o vencimento, o total e a taxa de juros do período."),
        _q(["bcb_glossario"], tipo="vf", pergunta="A opção de pagamento sugerida na fatura deve ser o valor total.", correta=True,
           explicacao="As regras mandam que a opção padrão sugerida seja o valor total da fatura."),
        _q(["fazenda_cartao"], tipo="completar", pergunta="Conferir a fatura ajuda a achar compras que você ___.",
           opcoes=["não reconhece", "ainda vai fazer", "já pagou em dinheiro", "nunca existiram no banco"], correta=0,
           explicacao="Olhar a fatura é a forma de encontrar cobranças indevidas ou assinaturas esquecidas."),
        _q(["fazenda_cartao"], tipo="escolha", pergunta="Tiago viu na fatura uma assinatura esquecida. O que fazer?",
           opcoes=["Cancelar e parar de pagar por ela", "Ignorar, pois é pequena", "Pagar só o mínimo", "Fechar a conta do banco"], correta=0,
           explicacao="Cancelar logo evita pagar por algo que você não usa nos meses seguintes."),
    ]),
    "lf_datas": dict(aula="ab_r_datas", titulo="Fechamento e vencimento", exercicios=[
        _q(["procon_pr_fechamento", "caixa_cartoes"], tipo="escolha", pergunta="O que é o fechamento da fatura?",
           opcoes=["O dia em que a fatura fecha e define quais compras entram nela", "O dia de pagar a fatura", "O dia em que o cartão é cancelado", "O dia em que o limite aumenta"], correta=0,
           explicacao="O fechamento define até que dia as compras entram naquela fatura."),
        _q(["procon_pr_fechamento", "caixa_cartoes"], tipo="vf", pergunta="Compras feitas depois do fechamento costumam entrar só na fatura seguinte.", correta=True,
           explicacao="É o que costuma acontecer. Confira no seu cartão a data de fechamento."),
        _q(["bcb_glossario"], tipo="escolha", pergunta="O que é o vencimento da fatura?",
           opcoes=["O último dia para pagar a fatura", "O dia em que as compras são feitas", "O dia em que o banco abre", "O dia em que o score muda"], correta=0,
           explicacao="Pagar o total até o vencimento evita juros."),
        _q(["procon_pr_fechamento"], tipo="completar", pergunta="Comprar logo depois do ___ dá mais tempo até pagar a compra.",
           opcoes=["fechamento", "vencimento", "cancelamento", "bloqueio"], correta=0,
           explicacao="A compra só aparece na fatura do mês seguinte, e o dinheiro fica mais tempo com você."),
        _q(["caixa_cartoes"], tipo="escolha", pergunta="Onde você confere a data de fechamento do seu cartão?",
           opcoes=["Na fatura, no aplicativo ou no contrato do seu banco", "No jornal", "Na conta de luz", "Não é possível saber"], correta=0,
           explicacao="A fatura atual informa a data prevista do fechamento da próxima, e o aplicativo e o contrato também trazem essa informação."),
    ]),
    "lf_rotativo": dict(aula="ab_r_rotativo", titulo="Juros do cartão e rotativo", exercicios=[
        _q(["bcb_glossario"], tipo="escolha", pergunta="O que é o crédito rotativo do cartão?",
           opcoes=["O saldo da fatura que não foi pago até o vencimento, com juros", "Um tipo de investimento", "Um desconto na fatura", "Um limite extra de graça"], correta=0,
           explicacao="O rotativo é o que sobra da fatura sem pagamento e passa a render juros."),
        _q(["bcb_glossario"], tipo="vf", pergunta="Os juros do rotativo estão entre os mais altos do mercado.", correta=True,
           explicacao="O Banco Central afirma que os juros do rotativo estão entre os mais altos do mercado."),
        _q(["bcb_glossario"], tipo="escolha", pergunta="Qual atitude faz a pessoa cair no rotativo?",
           opcoes=["Pagar menos do que o total da fatura", "Pagar a fatura inteira", "Conferir a fatura", "Cancelar uma assinatura"], correta=0,
           explicacao="Pagar menos que o total, como o mínimo, joga o restante no rotativo."),
        _q(["procon_cartao"], tipo="completar", pergunta="Parcelar a fatura exige a ___ expressa do cliente.",
           opcoes=["autorização", "multa", "reclamação", "recusa"], correta=0,
           explicacao="O parcelamento do saldo devedor não pode ser feito sem a autorização expressa do consumidor."),
        _q(["procon_cartao"], tipo="escolha", pergunta="Se a fatura traz uma oferta de parcelamento, o melhor é:",
           opcoes=["Comparar com outras opções antes de aceitar", "Aceitar sempre, pois é a mais barata", "Ignorar e não pagar nada", "Pedir mais limite"], correta=0,
           explicacao="Nem sempre a condição oferecida na fatura é a mais vantajosa. Pesquisar pode economizar juros."),
    ]),
    "lf_parcelas": dict(aula="ab_r_parcelas", exercicios=[
        _q(["procon_cartao"], tipo="escolha", pergunta="Qual é a diferença entre parcelar sem juros pela loja e parcelar com juros pelo cartão?",
           opcoes=["Na loja sem juros o total é o mesmo do preço, no cartão com juros ele é maior", "Não há diferença", "Parcelar pelo cartão sempre sai mais barato", "A loja sempre cobra mais"], correta=0,
           explicacao="Parcelado pela loja, sem juros, não aumenta o total. Parcelado pela administradora, com juros, o total fica maior."),
        _q(["procon_cartao"], tipo="escolha", pergunta="O que perguntar antes de parcelar?",
           opcoes=["Se há juros, a taxa, o valor da parcela e o total a pagar", "Só a cor do cartão", "Só o nome do vendedor", "Nada, o parcelamento é sempre igual"], correta=0,
           explicacao="Essas quatro informações mostram o custo real do parcelamento."),
        _q(["procon_cartao"], tipo="vf", pergunta="A administradora do cartão é obrigada a parcelar a sua fatura.", correta=False,
           explicacao="A administradora não é obrigada a parcelar o débito do cartão. Você precisa negociar."),
        _q(["procon_cartao"], tipo="completar", pergunta="Muitas parcelas ocupam o ___ dos meses seguintes.",
           opcoes=["orçamento", "feriado", "extrato da loja", "saldo do vizinho"], correta=0,
           explicacao="Parcelas já assumidas reduzem o que sobra do salário nos meses seguintes."),
        _q(["procon_cartao"], tipo="escolha", pergunta="Clara comparou o parcelamento da loja com o do cartão. O que ela deve olhar?",
           opcoes=["O valor total que vai pagar em cada opção", "Só o tamanho da parcela", "A cor da maquininha", "A hora do dia"], correta=0,
           explicacao="O total pago é o que mostra qual opção é mais barata, e não só o valor da parcela."),
    ]),
}
