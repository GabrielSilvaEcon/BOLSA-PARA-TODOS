"""Aprender para iniciantes · EMPRÉSTIMO (trilha "Empréstimo", em Especializações) — SÓ DADOS.

Mesmas regras de aprender_iniciante.py: um assunto por lição, sem conta, fonte e data em cada pergunta.
Conteúdo original do jogo; as fontes servem só de referência para conferir os conceitos (não são autoras das perguntas).
As 20 lições do roteiro original foram agrupadas pelos 5 níveis: cada nível é uma lição com aula e 5 perguntas."""
from __future__ import annotations

V = "2026-12-14"

FONTES = {
    "emp_bcb": ("Banco Central do Brasil — Crédito, juros, tarifas e CET", "https://www.bcb.gov.br/"),
    "emp_meubolso": ("Meu Bolso em Dia (Febraban) — Uso consciente do crédito", "https://meubolsoemdia.com.br/"),
    "emp_cdc": ("Código de Defesa do Consumidor — Lei 8.078/1990", "https://www.planalto.gov.br/ccivil_03/leis/l8078compilado.htm"),
    "emp_superend": ("Lei 14.181/2021 — Lei do Superendividamento",
                     "https://www.planalto.gov.br/ccivil_03/_ato2019-2022/2021/lei/l14181.htm"),
    "emp_cidadania": ("Banco Central — Cidadania Financeira", "https://www.bcb.gov.br/cidadaniafinanceira"),
    "emp_consumidor": ("Portal do Consumidor — Governo Federal", "https://www.gov.br/mj/pt-br/assuntos/seus-direitos/consumidor"),
}

TRILHAS = {"ub_emp": ["le_entender", "le_custo", "le_comparar", "le_proteger", "le_decidir"]}
NOVAS = TRILHAS["ub_emp"]


def _q(fonte, **kw):
    return dict(kw, fonte=fonte, validado=V)


_A = dict(dificuldade="iniciante", relacionadas=[], assunto="fundamentos")

AULAS = [
    dict(_A, id="ae_entender", titulo="Entendendo o empréstimo", min=4, fontes=["emp_cidadania", "emp_meubolso"],
         iniciante="Em um **empréstimo**, um banco ou outra instituição entrega uma quantia de dinheiro que você **precisa devolver** nas condições "
                   "combinadas no contrato. Quase sempre há **juros** e outros custos.\n\n"
                   "**Primeiro, a necessidade.** Antes de pedir crédito, pergunte: para que é esse dinheiro? Ele resolve algo importante? "
                   "Contratar sem necessidade compromete a renda dos próximos meses.\n\n"
                   "**Peça só o necessário.** Se o banco oferece mais do que você precisa, recuse a sobra. Cada real a mais na dívida também paga juros.\n\n"
                   "**Empréstimo não é renda extra.** O dinheiro cai na conta, mas vem junto com parcelas futuras. Gastá-lo como se fosse salário "
                   "desequilibra o orçamento.\n\n"
                   "**Exemplo do dia a dia:** Júlia precisava consertar a geladeira. O banco ofereceu o dobro do valor. Ela pediu só o do conserto "
                   "e já sabia de onde sairiam as parcelas.\n\n"
                   "**Em uma frase:** empréstimo é uma dívida que se paga com juros, então só vale para uma necessidade real e no valor certo."),
    dict(_A, id="ae_custo", titulo="Quanto custa um empréstimo", min=4, fontes=["emp_bcb", "emp_cdc"],
         iniciante="**Juros** são o preço de usar o dinheiro de outra pessoa por um tempo. Quanto maior a taxa e mais longo o prazo, mais você paga.\n\n"
                   "**Taxa ao mês e taxa ao ano.** A taxa pode aparecer por mês ou por ano. Para comparar propostas, coloque as duas no **mesmo período**. "
                   "Como os juros se acumulam, a taxa anual é maior do que a mensal multiplicada pelo número de meses.\n\n"
                   "**O CET.** O **Custo Efetivo Total** junta juros, tarifas, impostos, seguros e outros custos da operação. É o número que mostra "
                   "o custo completo e serve para comparar propostas. O banco deve informá-lo antes da contratação.\n\n"
                   "**Tarifas e seguros.** Uma proposta pode trazer seguro ou serviço junto. Pergunte se é **opcional**, quanto custa e o que cobre. "
                   "Ninguém pode obrigar você a contratar um serviço para liberar o crédito.\n\n"
                   "**Exemplo do dia a dia:** dois bancos anunciavam juros parecidos. Ao pedir o CET, Diego viu que um deles tinha um seguro embutido "
                   "que deixava tudo mais caro.\n\n"
                   "**Em uma frase:** para saber quanto o empréstimo custa de verdade, compare o CET no mesmo período, não só a taxa de juros."),
    dict(_A, id="ae_comparar", titulo="Comparando propostas", min=4, fontes=["emp_bcb", "emp_meubolso"],
         iniciante="**Parcela baixa não quer dizer empréstimo barato.** Muitas vezes a parcela é menor porque o prazo é mais longo, e aí os juros "
                   "correm por mais tempo.\n\n"
                   "**O efeito do prazo.** Esticar o prazo alivia o mês, mas costuma aumentar o total pago. Encurtar o prazo reduz o custo, desde que a "
                   "parcela caiba no orçamento.\n\n"
                   "**Olhe o total a pagar.** Some todas as parcelas: esse é o valor que vai sair do seu bolso. A diferença entre esse total e o que "
                   "você recebeu é o custo do empréstimo.\n\n"
                   "**Comparação justa.** Compare propostas com o mesmo valor pedido e prazos parecidos, olhando juntos o CET, a parcela e o total a pagar.\n\n"
                   "**Exemplo do dia a dia:** Bruna quase escolheu a menor parcela. Ao somar tudo, viu que a outra proposta, com parcela um pouco maior, "
                   "saía bem mais barata no final.\n\n"
                   "**Em uma frase:** compare o total a pagar e o CET, porque a parcela sozinha esconde o custo do prazo longo."),
    dict(_A, id="ae_proteger", titulo="Protegendo o orçamento", min=4, fontes=["emp_superend", "emp_meubolso", "emp_bcb"],
         iniciante="**A parcela precisa caber.** Antes de contratar, some as despesas essenciais, as outras dívidas e as contas do mês. A parcela "
                   "não pode tirar o dinheiro da comida, da moradia ou das contas básicas.\n\n"
                   "**Deixe uma folga.** Imprevistos acontecem. Se a parcela consome todo o dinheiro que sobra, qualquer susto vira atraso.\n\n"
                   "**Se for atrasar, avise antes.** O atraso gera multa, juros de mora e pode sujar o seu nome. Procure o banco **antes** do vencimento "
                   "para buscar uma saída. A Lei do Superendividamento também prevê caminhos para renegociar quando as dívidas ficam impagáveis.\n\n"
                   "**Cuidado com golpes.** Desconfie de quem pede **depósito antecipado** para liberar um empréstimo, promete aprovação garantida ou "
                   "pressiona para decidir na hora. Instituição séria não cobra para liberar crédito.\n\n"
                   "**Exemplo do dia a dia:** Sérgio recebeu uma mensagem com crédito aprovado, bastava pagar uma taxa. Ele desconfiou, não pagou "
                   "e confirmou que a empresa nem existia.\n\n"
                   "**Em uma frase:** só contrate com folga no orçamento, avise o banco antes de atrasar e nunca pague para liberar crédito."),
    dict(_A, id="ae_decidir", titulo="Decidindo com consciência", min=4, fontes=["emp_cidadania", "emp_cdc", "emp_consumidor"],
         iniciante="**Confira a instituição.** Antes de contratar, veja nos canais oficiais do **Banco Central** se a instituição é autorizada. "
                   "Confirme que você está falando com a empresa verdadeira, e não com um perfil falso.\n\n"
                   "**Leia o contrato.** Ele deve mostrar o valor, a taxa, o CET, o número e o valor das parcelas, os vencimentos, os custos por atraso "
                   "e as regras para quitar antes. Se algo não ficou claro, não assine.\n\n"
                   "**Quitar antes do prazo.** O Código de Defesa do Consumidor garante o direito de pagar a dívida antes, no todo ou em parte, "
                   "com **redução proporcional dos juros**. Peça ao banco o cálculo atualizado.\n\n"
                   "**A melhor escolha.** O melhor empréstimo não é o mais rápido nem o de menor parcela: é o que atende a uma necessidade real, "
                   "com instituição confiável, CET competitivo e parcela que cabe no orçamento. Se nenhuma proposta couber, é melhor não contratar.\n\n"
                   "**Exemplo do dia a dia:** Ana recebeu um dinheiro extra e pediu ao banco o saldo para quitar. Pagou menos do que a soma das parcelas "
                   "que faltavam.\n\n"
                   "**Em uma frase:** decida com a instituição conferida, o contrato lido e a parcela cabendo no bolso."),
]

LICOES = [
    dict(id="le_entender", unidade="ub_emp", titulo="Entendendo o empréstimo", icone="🤝", aula="ae_entender", exercicios=[
        _q(["emp_cidadania"], tipo="escolha", pergunta="O que caracteriza um empréstimo?",
           opcoes=["Dinheiro recebido que precisa ser devolvido conforme o contrato", "Dinheiro dado pelo banco como presente de cliente",
                   "Um desconto que a loja oferece na compra", "Uma aplicação em que o dinheiro fica rendendo"], correta=0,
           explicacao="O empréstimo cria uma dívida: quem recebe o dinheiro assume a obrigação de devolvê-lo nas condições contratadas."),
        _q(["emp_meubolso"], tipo="escolha", pergunta="Qual deve ser o primeiro passo de quem pensa em pedir um empréstimo?",
           opcoes=["Entender para que precisa e se precisa mesmo", "Procurar a aprovação mais rápida", "Pedir o maior valor liberado", "Escolher o maior número de parcelas"], correta=0,
           explicacao="Definir a finalidade evita assumir uma dívida sem benefício claro e ajuda a saber quanto realmente pedir."),
        _q(["emp_meubolso"], tipo="escolha", pergunta="O banco libera mais do que Júlia precisa para o conserto. O que é mais prudente?",
           opcoes=["Pedir só o valor do conserto", "Aceitar tudo e guardar a sobra", "Aceitar tudo, já que foi aprovado", "Pedir ainda mais para garantir"], correta=0,
           explicacao="Pedir só o necessário reduz a dívida e evita pagar juros sobre um dinheiro que nem precisava ser emprestado."),
        _q(["emp_cidadania"], tipo="vf", pergunta="O dinheiro de um empréstimo pode ser tratado como renda extra.", correta=False,
           explicacao="Ele precisa ser devolvido com juros e encargos. Gastá-lo como se fosse salário desequilibra o orçamento dos meses seguintes."),
        _q(["emp_meubolso"], tipo="completar", pergunta="Contratar crédito sem necessidade compromete a renda ___.",
           opcoes=["futura", "passada", "do vizinho", "do banco"], correta=0,
           explicacao="As parcelas ocupam parte do que você vai ganhar nos próximos meses, sobrando menos para o resto."),
    ]),
    dict(id="le_custo", unidade="ub_emp", titulo="Quanto custa um empréstimo", icone="💸", aula="ae_custo", exercicios=[
        _q(["emp_bcb"], tipo="escolha", pergunta="Em um empréstimo, os juros representam:",
           opcoes=["O custo de usar o dinheiro emprestado ao longo do tempo", "Uma recompensa paga ao cliente",
                   "Uma tarifa igual em todos os bancos", "Um desconto sobre o valor recebido"], correta=0,
           explicacao="Os juros são o preço cobrado pelo crédito. Quanto maior a taxa e mais longo o prazo, maior o valor pago."),
        _q(["emp_bcb"], tipo="escolha", pergunta="Uma proposta mostra a taxa ao mês e outra ao ano. O que fazer antes de comparar?",
           opcoes=["Colocar as duas no mesmo período e olhar o CET", "Escolher a que mostra o número menor",
                   "Ignorar a taxa anual, que não vale", "Somar as duas taxas"], correta=0,
           explicacao="Taxas em períodos diferentes não se comparam direto. Além disso, a taxa sozinha não mostra todos os custos."),
        _q(["emp_bcb"], tipo="completar", pergunta="O número que reúne juros, tarifas, impostos e seguros se chama Custo Efetivo ___.",
           opcoes=["Total", "Mensal", "Mínimo", "Bancário"], correta=0,
           explicacao="O CET mostra o custo completo da operação e é o melhor número para comparar propostas de crédito."),
        _q(["emp_cdc", "emp_bcb"], tipo="escolha", pergunta="A proposta veio com um seguro incluído. O que Diego deve fazer?",
           opcoes=["Ver se é opcional, quanto custa e o que cobre", "Aceitar, porque todo seguro é obrigatório",
                   "Ignorar, porque seguro não muda o custo", "Assinar primeiro e perguntar depois"], correta=0,
           explicacao="Serviços extras aumentam o custo. Exigir um serviço para liberar o crédito é venda casada, que o Código do Consumidor proíbe."),
        _q(["emp_bcb"], tipo="vf", pergunta="A taxa de juros sozinha mostra todo o custo de um empréstimo.", correta=False,
           explicacao="Tarifas, impostos e seguros também entram na conta. Por isso o CET é mais completo do que a taxa de juros."),
    ]),
    dict(id="le_comparar", unidade="ub_emp", titulo="Comparando propostas", icone="⚖️", aula="ae_comparar", exercicios=[
        _q(["emp_meubolso"], tipo="escolha", pergunta="Por que escolher sempre a menor parcela pode ser um erro?",
           opcoes=["Ela pode vir de um prazo maior, com mais juros no total", "Parcelas pequenas são proibidas",
                   "A parcela não aparece no contrato", "Toda parcela pequena tem juros zero"], correta=0,
           explicacao="É preciso olhar ao mesmo tempo a parcela, o prazo e o total a pagar."),
        _q(["emp_bcb"], tipo="escolha", pergunta="Mantido o resto igual, o que costuma acontecer quando o prazo aumenta?",
           opcoes=["A parcela cai, mas o total de juros sobe", "A parcela sobe e o custo total cai",
                   "O empréstimo deixa de ter juros", "A dívida acaba mais rápido"], correta=0,
           explicacao="O pagamento fica distribuído por mais tempo. Isso alivia o mês, mas prolonga a cobrança de juros."),
        _q(["emp_meubolso"], tipo="completar", pergunta="Somando todas as parcelas, você descobre o ___ a pagar.",
           opcoes=["total", "limite", "score", "saldo da poupança"], correta=0,
           explicacao="A diferença entre esse total e o dinheiro recebido é o custo do empréstimo."),
        _q(["emp_bcb", "emp_meubolso"], tipo="escolha", pergunta="Qual é a forma mais justa de comparar duas propostas?",
           opcoes=["Mesmo valor e prazo, olhando CET, parcela e total", "Comparar só o nome dos bancos",
                   "Comparar só a velocidade de aprovação", "Escolher a que tem mais parcelas"], correta=0,
           explicacao="Comparar as condições completas evita que uma parcela atraente esconda um custo maior."),
        _q(["emp_meubolso"], tipo="vf", pergunta="Encurtar o prazo costuma reduzir o custo total, se a parcela couber no orçamento.", correta=True,
           explicacao="Com menos tempo de dívida, os juros correm por menos meses. Mas a parcela maior precisa caber no mês."),
    ]),
    dict(id="le_proteger", unidade="ub_emp", titulo="Protegendo o orçamento", icone="🛡️", aula="ae_proteger", exercicios=[
        _q(["emp_superend", "emp_meubolso"], tipo="escolha", pergunta="Qual sinal mostra que a parcela passou da conta?",
           opcoes=["Atrasar contas básicas ou pegar outra dívida para pagá-la", "Saber a data de vencimento",
                   "Ter comparado vários bancos", "Ter recebido a cópia do contrato"], correta=0,
           explicacao="Se é preciso atrasar o essencial ou fazer nova dívida para pagar a parcela, o compromisso não cabe no orçamento."),
        _q(["emp_meubolso"], tipo="vf", pergunta="Uma parcela que consome todo o dinheiro que sobra no mês é um compromisso seguro.", correta=False,
           explicacao="Uma margem ajuda a absorver sustos e reduz o risco de atrasar o pagamento."),
        _q(["emp_bcb", "emp_superend"], tipo="escolha", pergunta="Você percebe que não vai conseguir pagar a próxima parcela. O que fazer?",
           opcoes=["Procurar o banco antes do vencimento e negociar", "Ignorar até ligarem cobrando",
                   "Fazer outro empréstimo sem comparar", "Parar de olhar as contas"], correta=0,
           explicacao="Conversar antes do vencimento abre alternativas e impede que o problema cresça com multa e juros de mora."),
        _q(["emp_bcb", "emp_consumidor"], tipo="escolha", pergunta="Uma empresa pede um depósito para liberar o seu empréstimo. Qual é a melhor atitude?",
           opcoes=["Não pagar e verificar a empresa nos canais oficiais", "Pagar para não perder a oferta",
                   "Pedir dinheiro emprestado para pagar a taxa", "Mandar documentos e senhas para agilizar"], correta=0,
           explicacao="Cobrança antecipada para liberar crédito é um forte sinal de golpe. Não envie dinheiro nem dados sem conferir."),
        _q(["emp_superend"], tipo="completar", pergunta="A lei que trata de quem tem dívidas impagáveis é a Lei do ___.",
           opcoes=["Superendividamento", "Inquilinato", "Trânsito", "Bem de Família"], correta=0,
           explicacao="A Lei do Superendividamento prevê crédito responsável e caminhos para renegociar as dívidas."),
    ]),
    dict(id="le_decidir", unidade="ub_emp", titulo="Decidindo com consciência", icone="✅", aula="ae_decidir", exercicios=[
        _q(["emp_cidadania", "emp_bcb"], tipo="completar", pergunta="Para saber se uma instituição é autorizada, consulte os canais oficiais do ___.",
           opcoes=["Banco Central", "perfil da empresa", "grupo de mensagens", "anúncio da oferta"], correta=0,
           explicacao="A consulta oficial confirma se a instituição é autorizada e reduz o risco de cair em golpe."),
        _q(["emp_cdc"], tipo="escolha", pergunta="O que merece atenção especial antes de assinar o contrato?",
           opcoes=["Valor, CET, prazo, parcelas, encargos e quitação", "Só o valor que cai na conta",
                   "Só a primeira data de vencimento", "Só o nome do atendente"], correta=0,
           explicacao="Essas informações mostram o compromisso assumido, os custos e o que acontece em cada situação."),
        _q(["emp_cdc"], tipo="escolha", pergunta="Ana recebeu um dinheiro extra e quer quitar o empréstimo antes. O que fazer?",
           opcoes=["Pedir ao banco o saldo para quitar e conferir o desconto", "Seguir pagando, porque antecipar é proibido",
                   "Transferir qualquer valor sem pedir o cálculo", "Parar de pagar as parcelas"], correta=0,
           explicacao="O Código de Defesa do Consumidor garante a quitação antecipada com redução proporcional dos juros."),
        _q(["emp_cdc"], tipo="vf", pergunta="Quem quita a dívida antes do prazo tem direito a desconto proporcional nos juros.", correta=True,
           explicacao="A quitação antecipada, total ou parcial, reduz proporcionalmente os juros e os demais acréscimos."),
        _q(["emp_meubolso", "emp_superend"], tipo="escolha",
           pergunta="Uma proposta tem CET menor, mas parcela que aperta o orçamento. A outra tem parcela menor e CET maior. O que fazer?",
           opcoes=["Ver se o ajuste no orçamento é seguro; se não couber, buscar outra saída", "Escolher a menor parcela sem pensar no custo",
                   "Escolher a de CET menor mesmo sem poder pagar", "Contratar as duas para ter mais dinheiro"], correta=0,
           explicacao="O CET menor importa, mas a parcela precisa ser sustentável. Se nenhuma couber, é melhor não assumir a dívida."),
    ]),
]

REESCRITAS: dict[str, dict] = {}
