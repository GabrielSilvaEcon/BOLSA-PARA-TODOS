"""Aprender para iniciantes · MILHAS E VIAGENS — SÓ DADOS (regras em aprender_iniciante.py: um assunto por lição, sem conta, fonte e data
em cada pergunta). Regras de programas mudam: nenhuma lição apresenta prazo, taxa ou bônus como permanente nem cita programa como recomendação.
A lição "Cashback" não foi reescrita: não achei fonte confiável para sustentar as respostas."""
from __future__ import annotations

V = "2026-12-05"

FONTES = {
    "idec_programas": ("Idec — Como funcionam os programas de pontos ou milhagens",
                       "https://idec.org.br/consultas/dicas-e-direitos/como-funcionam-os-programas-de-pontos-ou-milhagens"),
    "idec_viaje": ("Idec — Viaje mais pagando menos",
                   "https://idec.org.br/consultas/dicas-e-direitos/viaje-mais-pagando-menos-idec-ensina-como-utilizar-melhor-o-seu-programa-de-milhas"),
    "idec_contas": ("Idec — Pagar contas com cartão de crédito nem sempre compensa",
                    "https://idec.org.br/consultas/dicas-e-direitos/pagar-contas-com-carto-de-credito-nem-sempre-compensa"),
    "latam_validade": ("LATAM Pass — Validade dos pontos", "https://latampass.latam.com/pt_br/pontos/como-juntar-pontos/solicitar-pontos-em-voo/validade-dos-pontos"),
    "latam_resgate": ("LATAM Pass — Regras de resgate", "https://latampass.latam.com/pt_br/viagem/usar-milhas-para-voar/regras-de-resgate/latam"),
    "latam_bonus": ("LATAM Pass — Como funcionam as promoções de transferência de pontos",
                    "https://latampass.latam.com/pt_br/vem-com-milhas/como-funcionam-as-promocoes-de-transferencia-de-pontos-para-o-latam-pass"),
    "anac_passageiro": ("ANAC — Cartilha de dicas aos passageiros",
                        "https://www.gov.br/anac/pt-br/centrais-de-conteudo/publicacoes/publicacoes-arquivos/Cartilha_Dicas_aos_Passageiros.pdf"),
    "revenda_milhas": ("O Popular — Negociar venda de milhas aéreas é ilegal e arriscado (alerta de Proteste e Procon-GO)",
                       "https://opopular.com.br/economia/negociar-venda-de-milhas-aereas-e-ilegal-e-arriscado-1.877692"),
    "nomad_clube": ("Nomad — Clube de milhas (fonte comercial)", "https://www.nomadglobal.com/conteudos/clube-de-milhas"),
}


def _q(fonte, **kw):
    return dict(kw, fonte=fonte, validado=V)


_A = dict(dificuldade="iniciante", relacionadas=[], assunto="fundamentos")

NOVAS = ["lb_pontos_milhas", "lb_cartoes_pontuam", "lb_transferencia", "lb_validade", "lb_emissao_terceiros", "lb_clubes"]

AULAS = [
    dict(_A, id="ab_cartoes_pontuam", titulo="Cartões que pontuam", min=3, fontes=["latam_pontos", "serasa_milhas", "idec_contas"],
         iniciante="Alguns cartões de crédito **dão pontos** a cada compra. Esses pontos ficam num programa ligado ao banco ou ao cartão.\n\n"
                   "**O que muda de um cartão para outro:** a **regra de acúmulo** (quantos pontos cada compra rende), as **parcerias** e as **condições** de uso. "
                   "Tudo isso está no regulamento do programa, e pode mudar.\n\n"
                   "**O cuidado principal:** pontos não são de graça. Quem gasta mais só para pontuar, ou paga contas no cartão sem planejar, "
                   "pode gastar mais do que ganha. O Idec alerta que acumular pontos assim nem sempre compensa.\n\n"
                   "**Exemplo do dia a dia:** Heitor já pagava as contas de casa no cartão. Ele passou a concentrar os gastos num só cartão com programa de pontos "
                   "e acumulou sem gastar nada além do normal.\n\n"
                   "**Em uma frase:** cartão que pontua só vale a pena quando você acumula com gastos que já faria, sem gastar mais por causa dos pontos."),
    dict(_A, id="ab_transferencia", titulo="Transferência de pontos", min=3, fontes=["serasa_milhas", "latam_bonus"],
         iniciante="**Transferir pontos** é mandar os pontos do programa do banco ou do cartão para o programa de uma companhia aérea, onde viram milhas.\n\n"
                   "**O que você precisa saber antes:**\n"
                   "- Cada programa define a **taxa de conversão**: quantas milhas você recebe por ponto.\n"
                   "- Existe um **valor mínimo** para transferir.\n"
                   "- As milhas podem levar um **prazo** para aparecer na conta de destino.\n"
                   "- Você precisa ter **conta nos dois programas**.\n\n"
                   "**Exemplo do dia a dia:** Ana tinha pontos no programa do banco e queria uma passagem. Antes de transferir, conferiu no programa da companhia aérea se havia passagem disponível "
                   "para a data dela. Só então fez a transferência.\n\n"
                   "**Cuidado:** transfira só quando for usar as milhas. Conferir antes evita o risco de ficar com milhas paradas.\n\n"
                   "**Em uma frase:** transferir é converter pontos em milhas pelas regras de cada programa, e o melhor é só fazer quando você já sabe como vai usá-las."),
    dict(_A, id="ab_validade", titulo="Validade dos pontos", min=3, fontes=["latam_validade", "idec_viaje"],
         iniciante="Pontos e milhas **vencem**. Se você não os usa ou renova a tempo, eles podem ser perdidos.\n\n"
                   "**O que muda:** o prazo depende do **programa**, da **origem** dos pontos (compra, voo, transferência, promoção) e da **categoria** do cliente. "
                   "Pontos de promoção podem ter validade diferente dos demais.\n\n"
                   "**Como não perder:** confira o **extrato** do programa, que mostra a data de vencimento de cada lote, e o Idec recomenda concentrar os pontos em um só programa "
                   "para facilitar o controle.\n\n"
                   "**Cuidado:** \"não expira\" depende de cumprir as condições do programa ou do plano. Leia o regulamento atual.\n\n"
                   "**Exemplo do dia a dia:** Joana viu no extrato que parte dos pontos venceria em dois meses. Ela planejou uma viagem e os usou a tempo.\n\n"
                   "**Em uma frase:** pontos e milhas têm validade, e o jeito de não perder é olhar o extrato com frequência."),
    dict(_A, id="ab_emissao_terceiros", titulo="Emissão para terceiros", min=3, fontes=["idec_programas", "revenda_milhas"],
         iniciante="**Emitir para terceiros** é usar as suas milhas para comprar passagem para outra pessoa, como um parente. Cada programa tem as suas regras sobre quem pode ser beneficiário "
                   "e quantos nomes você pode cadastrar por ano.\n\n"
                   "**Antes de emitir:** leia a regra do seu programa. O Idec lembra que as regras mudam de uma empresa para outra e que a transferência de milhas entre pessoas, em geral, "
                   "é restrita.\n\n"
                   "**O grande perigo:** a **venda de milhas** entre pessoas, no mercado paralelo. Proteste e Procon-GO alertam que ela é arriscada, vai contra o contrato dos programas e, "
                   "em alguns casos, o comprador fica com a senha da conta do titular.\n\n"
                   "**Exemplo do dia a dia:** Luiz emitiu uma passagem para a mãe usando as regras do próprio programa. Já recusou uma proposta de vender as milhas para um desconhecido.\n\n"
                   "**Em uma frase:** emitir para a família dentro das regras do programa é seguro, e vender milhas ou entregar a senha da sua conta é arriscado."),
    dict(_A, id="ab_clubes", titulo="Clubes de milhas", min=3, fontes=["nomad_clube", "idec_viaje"],
         iniciante="Um **clube de milhas** é uma **assinatura mensal**: você paga uma mensalidade e recebe uma quantidade fixa de milhas ou pontos todo mês.\n\n"
                   "**O que ele faz e o que não faz:** a assinatura gera **saldo de milhas**. Ela **não compra a passagem**. A utilidade depende de você resgatar, das datas disponíveis, das taxas e das regras do programa.\n\n"
                   "**O que conferir antes de assinar:** o **tempo mínimo de permanência**, o que acontece no **cancelamento** e a **validade** das milhas recebidas.\n\n"
                   "**Cuidado:** sem planejamento, o clube vira só mais uma despesa mensal. Quem não viaja com frequência pode acumular milhas que vencem.\n\n"
                   "**Exemplo do dia a dia:** Marta viaja todo ano em julho. Ela assinou o clube, acompanhou o saldo e usou as milhas antes de vencerem.\n\n"
                   "**Em uma frase:** clube de milhas é assinatura que gera saldo, e só compensa para quem planeja o uso e confere as regras."),
    # ------------------------------------------------------------------ reescritas
    dict(_A, id="ab_r_programas", titulo="Programas de fidelidade", min=3, fontes=["idec_programas", "serasa_milhas"],
         iniciante="Um **programa de fidelidade** é um sistema em que a empresa dá **pontos ou milhas** a quem compra ou viaja com ela, para trocar depois por benefícios.\n\n"
                   "**Os dois tipos mais comuns:**\n"
                   "- Programas de **bancos, cartões e lojas**: acumulam pontos.\n"
                   "- Programas de **companhias aéreas**: acumulam milhas.\n\n"
                   "**O ponto mais importante:** cada programa tem o seu **regulamento**. O Idec recomenda ler o contrato, porque as regras mudam de empresa para empresa e "
                   "podem mudar com o tempo: validade, valor mínimo para resgatar e quem pode usar.\n\n"
                   "**Exemplo do dia a dia:** Raul se cadastrou num programa e, antes de usá-lo, leu o regulamento para saber a validade e o mínimo para resgate.\n\n"
                   "**Em uma frase:** programa de fidelidade troca compras e voos por pontos ou milhas, e as regras são sempre as do regulamento de cada um."),
    dict(_A, id="ab_r_acumular", titulo="Como acumular milhas", min=3, fontes=["serasa_milhas", "idec_viaje", "idec_contas"],
         iniciante="Há várias formas de acumular pontos e milhas.\n\n"
                   "- **Voando** com a companhia aérea ou com parceiras.\n"
                   "- **Usando o cartão** de um programa de pontos.\n"
                   "- **Comprando em parceiros** do programa.\n"
                   "- **Transferindo** pontos de bancos e cartões.\n\n"
                   "**Dica do Idec:** concentrar os pontos em **um programa** costuma render mais do que espalhar em vários.\n\n"
                   "**O que evitar:** gastar mais do que o normal só para pontuar. O Idec mostra que pagar contas no cartão para ganhar pontos nem sempre compensa.\n\n"
                   "**Exemplo do dia a dia:** Sílvia passou todas as compras que já fazia para um único cartão com programa de pontos e acumulou sem aumentar os gastos.\n\n"
                   "**Em uma frase:** acumule com o que você já gasta, concentre num programa só e não gaste a mais por causa dos pontos."),
    dict(_A, id="ab_r_bonificadas", titulo="Transferências bonificadas", min=3, fontes=["latam_bonus", "serasa_milhas"],
         iniciante="Uma **transferência bonificada** é uma promoção em que o programa dá **milhas extras** quando você transfere pontos. É um bônus por transferir durante a campanha.\n\n"
                   "**Como funciona:** o programa anuncia um período e uma regra de bônus. Quem transfere nesse período recebe as milhas normais e o bônus por cima.\n\n"
                   "**O que conferir:**\n"
                   "- Algumas promoções exigem **cadastro prévio** na página da campanha.\n"
                   "- As milhas bônus podem ter **validade diferente** das milhas comuns.\n"
                   "- As promoções são **temporárias**.\n\n"
                   "**Cuidado:** nem sempre vale a pena. Considere o custo dos pontos de origem e se você realmente vai usar as milhas.\n\n"
                   "**Exemplo do dia a dia:** Paulo só transferiu pontos durante a promoção porque já tinha uma viagem planejada, e usou as milhas antes de vencerem.\n\n"
                   "**Em uma frase:** transferência bonificada dá milhas extras por tempo limitado, mas só compensa para quem vai usar as milhas."),
    dict(_A, id="ab_r_passagens", titulo="Passagens com milhas", min=3, fontes=["latam_resgate", "anac_passageiro", "idec_viaje"],
         iniciante="Resgatar uma **passagem com milhas** é trocar as milhas pelo bilhete de avião.\n\n"
                   "**O que você paga além das milhas:** a **taxa de embarque** e os impostos. Nos programas, as milhas não pagam essa taxa: ela é paga em dinheiro ou cartão no momento do resgate. "
                   "A ANAC explica que a taxa é repassada ao aeroporto e varia conforme o tipo de aeroporto e de viagem.\n\n"
                   "**Dicas do Idec:** planeje com **antecedência**, principalmente para feriados e férias, e fique atento a promoções.\n\n"
                   "**Antes de confirmar:** o programa mostra, antes de concluir, o que será cobrado em taxas. Leia a etapa final.\n\n"
                   "**Exemplo do dia a dia:** Camila resgatou a passagem com meses de antecedência e, na tela final, viu a taxa de embarque que pagaria em dinheiro.\n\n"
                   "**Em uma frase:** passagem com milhas ainda tem taxa de embarque em dinheiro, e quem planeja com antecedência tem mais opções."),
    dict(_A, id="ab_r_valor_milha", titulo="Quanto vale uma milha", min=3, fontes=["idec_contas", "idec_viaje"],
         iniciante="Uma milha não tem um valor fixo. O que vale é **quanto você economiza** ao usá-la, comparando com o **preço da mesma passagem em dinheiro**.\n\n"
                   "**A ideia:** olhe o preço da passagem em reais e o preço em milhas para o mesmo voo. Se o resgate sai bem mais barato do que pagar em dinheiro, as milhas valeram a pena.\n\n"
                   "**O que muda o valor:** a data, a demanda, o programa e a forma como você conseguiu as milhas. O Idec mostra que acumular pontos a um custo alto pode não compensar.\n\n"
                   "**Exemplo do dia a dia:** Eduardo comparou o preço da passagem em dinheiro com o preço em milhas e viu que, naquela data, pagar em dinheiro era mais vantajoso.\n\n"
                   "**Em uma frase:** a milha vale o quanto ela economiza em relação ao preço da passagem em dinheiro, e isso muda de voo para voo."),
]

LICOES = [
    dict(id="lb_cartoes_pontuam", unidade="ub_milhas", titulo="Cartões que pontuam", icone="💳", aula="ab_cartoes_pontuam", exercicios=[
        _q(["latam_pontos", "serasa_milhas"], tipo="escolha", pergunta="O que um cartão que pontua faz?",
           opcoes=["Dá pontos a cada compra feita nele", "Dá dinheiro na conta", "Elimina a fatura", "Aumenta o salário"], correta=0,
           explicacao="O cartão acumula pontos em um programa conforme você compra. Cada programa tem a sua regra."),
        _q(["latam_pontos"], tipo="vf", pergunta="A regra de acúmulo é igual para todos os cartões e programas.", correta=False,
           explicacao="Cada cartão e programa define a sua regra de acúmulo, as parcerias e as condições. Por isso é preciso ler o regulamento."),
        _q(["idec_contas"], tipo="escolha", pergunta="Qual é o maior cuidado com cartões que dão pontos?",
           opcoes=["Não gastar mais só para acumular pontos", "Usar todo o limite", "Pagar só o mínimo", "Comprar parcelado"], correta=0,
           explicacao="Gastar além do normal só por causa dos pontos costuma custar mais do que os pontos valem."),
        _q(["idec_contas"], tipo="completar", pergunta="Acumular pontos só vale a pena com gastos que você ___.",
           opcoes=["já faria", "nunca faria", "faria no dobro", "faria só uma vez"], correta=0,
           explicacao="Quando os pontos vêm de gastos que já fazem parte do seu orçamento, eles são um bônus, não um custo."),
        _q(["latam_pontos", "serasa_milhas"], tipo="ordenar", pergunta="Coloque na ordem o uso inteligente de um cartão que pontua.",
           itens=["Ler o regulamento do programa", "Concentrar gastos que já faz no cartão", "Pagar a fatura inteira", "Usar os pontos antes de vencerem"],
           explicacao="Primeiro entender as regras, depois usar nos gastos normais, pagar a fatura inteira e aproveitar os pontos a tempo."),
    ]),
    dict(id="lb_transferencia", unidade="ub_milhas", titulo="Transferência de pontos", icone="🔁", aula="ab_transferencia", exercicios=[
        _q(["serasa_milhas"], tipo="escolha", pergunta="O que é transferir pontos?",
           opcoes=["Mandar os pontos do banco ou cartão para o programa de uma companhia aérea", "Dar os pontos de presente ao banco", "Trocar o cartão por outro", "Apagar os pontos"], correta=0,
           explicacao="A transferência leva os pontos para o programa da companhia aérea, onde viram milhas."),
        _q(["serasa_milhas"], tipo="vf", pergunta="Cada programa define a sua taxa de conversão dos pontos em milhas.", correta=True,
           explicacao="A relação entre pontos e milhas depende das regras de cada programa."),
        _q(["serasa_milhas"], tipo="completar", pergunta="As milhas transferidas podem levar um ___ para aparecer na conta de destino.",
           opcoes=["prazo", "pedágio", "sorteio", "imposto"], correta=0,
           explicacao="O crédito pode demorar. Por isso é bom transferir com antecedência quando houver uma data de viagem."),
        _q(["serasa_milhas", "latam_bonus"], tipo="escolha", pergunta="Qual é o melhor momento para transferir pontos?",
           opcoes=["Quando você já sabe como vai usar as milhas", "Sempre que sobrar ponto", "Só no último dia de validade", "Antes de ler o regulamento"], correta=0,
           explicacao="Transferir sem ter plano pode deixar as milhas paradas e sujeitas a vencer."),
        _q(["serasa_milhas"], tipo="escolha", pergunta="Ana quer transferir pontos para uma passagem. O que ela deve conferir antes?",
           opcoes=["Se há passagem disponível para a data dela", "A cor do cartão", "Quantos amigos têm milhas", "O horário do banco"], correta=0,
           explicacao="Conferir a disponibilidade antes evita transferir e descobrir que não há voo para a data desejada."),
    ]),
    dict(id="lb_validade", unidade="ub_milhas", titulo="Validade dos pontos", icone="⏳", aula="ab_validade", exercicios=[
        _q(["latam_validade", "idec_viaje"], tipo="vf", pergunta="Pontos e milhas podem vencer se não forem usados ou renovados.", correta=True,
           explicacao="Os programas definem prazos de validade. Perder o prazo pode significar perder os pontos."),
        _q(["latam_validade"], tipo="escolha", pergunta="De que depende o prazo de validade dos pontos?",
           opcoes=["Do programa, da origem dos pontos e da categoria do cliente", "Só do dia da semana", "Do banco do vizinho", "Da cor do cartão"], correta=0,
           explicacao="O prazo muda de programa para programa e conforme a origem dos pontos e o perfil do cliente."),
        _q(["idec_viaje"], tipo="escolha", pergunta="Onde você vê quando seus pontos vencem?",
           opcoes=["No extrato do programa", "No jornal", "No cartão físico", "Na conta de luz"], correta=0,
           explicacao="O extrato mostra a data de vencimento de cada lote de pontos."),
        _q(["idec_viaje"], tipo="completar", pergunta="O Idec recomenda concentrar os pontos em ___ programa para controlar melhor.",
           opcoes=["um só", "vários ao mesmo tempo", "nenhum", "qualquer"], correta=0,
           explicacao="Menos programas significam menos prazos para acompanhar e mais chance de usar os pontos a tempo."),
        _q(["latam_validade"], tipo="vf", pergunta="Se um programa diz que as milhas \"não expiram\", você não precisa ler o regulamento.", correta=False,
           explicacao="\"Não expira\" costuma depender de cumprir condições do programa ou do plano. Leia sempre o regulamento atual."),
    ]),
    dict(id="lb_emissao_terceiros", unidade="ub_milhas", titulo="Emissão para terceiros", icone="👨‍👩‍👧", aula="ab_emissao_terceiros", exercicios=[
        _q(["idec_programas"], tipo="escolha", pergunta="O que é emitir passagem para terceiros?",
           opcoes=["Usar as suas milhas para comprar passagem para outra pessoa", "Comprar milhas de outra pessoa", "Dar a senha da sua conta", "Cancelar uma passagem"], correta=0,
           explicacao="Você usa o seu saldo para emitir a passagem em nome de outra pessoa, seguindo as regras do programa."),
        _q(["idec_programas"], tipo="vf", pergunta="As regras para emitir para terceiros são as mesmas em todos os programas.", correta=False,
           explicacao="Cada programa define quem pode ser beneficiário e os limites. O Idec recomenda ler o contrato de cada um."),
        _q(["revenda_milhas"], tipo="escolha", pergunta="Qual é o risco de vender milhas para desconhecidos?",
           opcoes=["Vai contra as regras dos programas e pode expor a sua conta", "Nenhum, é um mercado oficial", "A venda é garantida pelo governo", "O banco devolve o dinheiro"], correta=0,
           explicacao="Proteste e Procon-GO alertam que o mercado paralelo é arriscado e contraria o contrato dos programas."),
        _q(["revenda_milhas"], tipo="completar", pergunta="Nunca entregue a ___ da sua conta de milhas a outra pessoa.",
           opcoes=["senha", "foto", "sombra", "nota"], correta=0,
           explicacao="Quem tem a senha da conta controla o seu saldo e os seus dados."),
        _q(["idec_programas", "revenda_milhas"], tipo="escolha", pergunta="Luiz quer ajudar a mãe a viajar com as milhas dele. Qual é o caminho mais seguro?",
           opcoes=["Emitir a passagem pelas regras do próprio programa", "Vender as milhas para um desconhecido", "Dar a senha para a mãe e um amigo", "Transferir a conta para o nome dela"], correta=0,
           explicacao="Usar o recurso oficial do programa de emissão para terceiros protege a sua conta e as suas milhas."),
    ]),
    dict(id="lb_clubes", unidade="ub_milhas", titulo="Clubes de milhas", icone="🎟️", aula="ab_clubes", exercicios=[
        _q(["nomad_clube"], tipo="escolha", pergunta="O que é um clube de milhas?",
           opcoes=["Uma assinatura mensal que dá uma quantidade fixa de milhas", "Um clube social de viajantes", "Um cartão sem anuidade", "Um sorteio de passagens"], correta=0,
           explicacao="Você paga uma mensalidade e recebe uma quantidade fixa de milhas ou pontos todo mês."),
        _q(["nomad_clube"], tipo="vf", pergunta="Assinar o clube de milhas é o mesmo que comprar uma passagem.", correta=False,
           explicacao="A assinatura só gera saldo. Para viajar, você ainda precisa resgatar, escolher datas e pagar as taxas."),
        _q(["nomad_clube"], tipo="escolha", pergunta="O que conferir antes de assinar um clube?",
           opcoes=["O tempo mínimo de permanência e o cancelamento", "A cor do site", "O nome do gerente", "A cidade do banco"], correta=0,
           explicacao="Os clubes têm condições diferentes. Conferir a permanência e o cancelamento evita surpresas."),
        _q(["nomad_clube", "idec_viaje"], tipo="completar", pergunta="Sem planejamento, o clube de milhas pode virar só mais uma ___.",
           opcoes=["despesa", "poupança", "promoção", "viagem"], correta=0,
           explicacao="Milhas que não são usadas a tempo podem vencer, e a mensalidade foi gasta à toa."),
        _q(["nomad_clube", "idec_viaje"], tipo="escolha", pergunta="Para quem o clube costuma compensar mais?",
           opcoes=["Para quem planeja viagens e acompanha o saldo", "Para quem nunca viaja", "Para quem esquece a senha", "Para quem não quer ler regras"], correta=0,
           explicacao="O benefício vem de usar as milhas. Quem planeja o uso aproveita; quem não usa só paga a mensalidade."),
    ]),
]

REESCRITAS = {
    "lc_programas": dict(aula="ab_r_programas", exercicios=[
        _q(["idec_programas"], tipo="escolha", pergunta="O que é um programa de fidelidade?",
           opcoes=["Um sistema que dá pontos ou milhas a quem compra ou viaja", "Um empréstimo", "Um tipo de poupança", "Um seguro de viagem"], correta=0,
           explicacao="A empresa recompensa o cliente com pontos ou milhas, que podem ser trocados por benefícios."),
        _q(["serasa_milhas"], tipo="pares", pergunta="Ligue cada programa ao que ele acumula.",
           pares=[("Programa de banco ou cartão", "Pontos"), ("Programa de companhia aérea", "Milhas")],
           explicacao="Os pontos costumam ser da área de bancos, cartões e lojas, e as milhas, das companhias aéreas."),
        _q(["idec_programas"], tipo="vf", pergunta="O Idec recomenda ler o contrato de cada programa antes de usá-lo.", correta=True,
           explicacao="As regras mudam de empresa para empresa. O contrato ou regulamento é o que vale."),
        _q(["idec_programas"], tipo="completar", pergunta="As regras de um programa podem ___ com o tempo.",
           opcoes=["mudar", "ser as mesmas para sempre", "desaparecer sozinhas", "ficar secretas"], correta=0,
           explicacao="Os programas atualizam regulamentos, prazos e condições. Confira sempre a versão atual."),
        _q(["idec_programas"], tipo="escolha", pergunta="Raul se cadastrou num programa novo. O que ele deve fazer primeiro?",
           opcoes=["Ler o regulamento para ver validade e mínimo de resgate", "Gastar bastante para ganhar pontos", "Dar a senha a um amigo", "Ignorar as regras"], correta=0,
           explicacao="O regulamento mostra o que vale para o programa, como a validade e o mínimo para resgatar."),
    ]),
    "lc_acumular": dict(aula="ab_r_acumular", exercicios=[
        _q(["serasa_milhas"], tipo="escolha", pergunta="Qual dessas é uma forma comum de acumular milhas?",
           opcoes=["Voar com a companhia aérea ou parceiras", "Pagar a fatura atrasada", "Pedir empréstimo", "Fazer uma poupança"], correta=0,
           explicacao="Voos, cartões do programa, parceiros e transferências são os caminhos mais comuns."),
        _q(["idec_viaje"], tipo="vf", pergunta="Concentrar os pontos em um único programa costuma render mais do que espalhar em vários.", correta=True,
           explicacao="O Idec recomenda concentrar os pontos para facilitar o resgate e o controle da validade."),
        _q(["idec_contas"], tipo="escolha", pergunta="Qual atitude pode fazer o acúmulo não compensar?",
           opcoes=["Gastar mais do que o normal só para ganhar pontos", "Pagar contas que já existiam", "Concentrar gastos num cartão", "Ler o regulamento"], correta=0,
           explicacao="O custo do gasto extra pode superar o valor dos pontos."),
        _q(["serasa_milhas"], tipo="completar", pergunta="Comprar em ___ do programa também gera pontos.",
           opcoes=["parceiros", "concorrentes", "lojas sem cadastro", "qualquer loja de bairro"], correta=0,
           explicacao="Os programas têm parceiros que dão pontos a quem compra com eles."),
        _q(["idec_viaje", "idec_contas"], tipo="escolha", pergunta="Sílvia quer acumular. O que é mais prudente?",
           opcoes=["Passar os gastos que já faz para um cartão com pontos", "Aumentar os gastos", "Parcelar tudo", "Usar todo o limite"], correta=0,
           explicacao="Acumular com gastos que já faria dá pontos sem aumentar a despesa."),
    ]),
    "lc_bonificadas": dict(aula="ab_r_bonificadas", exercicios=[
        _q(["latam_bonus"], tipo="escolha", pergunta="O que é uma transferência bonificada?",
           opcoes=["Uma promoção que dá milhas extras ao transferir pontos", "Uma multa por transferir", "Um empréstimo de milhas", "Um tipo de cartão"], correta=0,
           explicacao="O programa dá um bônus de milhas quando você transfere pontos durante a campanha."),
        _q(["latam_bonus"], tipo="vf", pergunta="As promoções de transferência bonificada são temporárias.", correta=True,
           explicacao="Elas têm período definido e regras próprias, que podem mudar a cada campanha."),
        _q(["latam_bonus"], tipo="completar", pergunta="Algumas promoções exigem ___ prévio na página da campanha.",
           opcoes=["cadastro", "pagamento", "sorteio", "voto"], correta=0,
           explicacao="Sem cadastrar antes, a transferência pode não receber o bônus."),
        _q(["latam_bonus"], tipo="escolha", pergunta="As milhas bônus podem ter validade:",
           opcoes=["Diferente das milhas comuns", "Sempre igual às comuns", "Eterna", "Nenhuma"], correta=0,
           explicacao="A validade das milhas bônus pode ser diferente. Confira no regulamento da promoção."),
        _q(["latam_bonus", "serasa_milhas"], tipo="escolha", pergunta="Paulo só transfere pontos durante promoções quando:",
           opcoes=["Já tem uma viagem planejada para usar as milhas", "Sobraram pontos", "Quer ganhar mais bônus sem plano", "Esqueceu de checar o extrato"], correta=0,
           explicacao="O bônus só compensa se as milhas forem usadas antes de vencer."),
    ]),
    "lc_passagens": dict(aula="ab_r_passagens", exercicios=[
        _q(["latam_resgate"], tipo="escolha", pergunta="Numa passagem resgatada com milhas, a taxa de embarque é paga:",
           opcoes=["Em dinheiro ou cartão, além das milhas", "Com milhas, sempre", "Pelo governo", "Não existe"], correta=0,
           explicacao="Nos programas, as milhas não pagam a taxa de embarque nem os impostos: eles são cobrados à parte."),
        _q(["anac_passageiro"], tipo="vf", pergunta="A taxa de embarque é repassada ao aeroporto.", correta=True,
           explicacao="Segundo a ANAC, ela é cobrada na venda e repassada ao aeroporto, com valor que varia conforme o tipo de aeroporto e de viagem."),
        _q(["idec_viaje"], tipo="completar", pergunta="O Idec recomenda planejar o resgate com ___.",
           opcoes=["antecedência", "pressa", "sorte", "silêncio"], correta=0,
           explicacao="Quem planeja antes, principalmente para feriados e férias, tem mais opções."),
        _q(["latam_resgate"], tipo="escolha", pergunta="Onde você vê o que será cobrado de taxas no resgate?",
           opcoes=["Na etapa final, antes de confirmar", "Só depois de viajar", "Não é informado", "Na conta de luz"], correta=0,
           explicacao="O programa mostra os valores antes de concluir. Leia a tela final antes de confirmar."),
        _q(["latam_resgate", "idec_viaje"], tipo="escolha", pergunta="Camila quer viajar nas férias com milhas. O que é mais prudente?",
           opcoes=["Resgatar com muita antecedência e conferir as taxas", "Esperar a semana da viagem", "Ignorar as taxas", "Pagar tudo em milhas"], correta=0,
           explicacao="Planejar cedo aumenta as opções, e conferir as taxas evita surpresas."),
    ]),
    "lc_valor_milha": dict(aula="ab_r_valor_milha", exercicios=[
        _q(["idec_viaje"], tipo="escolha", pergunta="Como saber se as milhas valeram a pena?",
           opcoes=["Comparando o resgate com o preço da mesma passagem em dinheiro", "Pela cor do programa", "Pela quantidade de e-mails recebidos", "Pelo tempo no programa"], correta=0,
           explicacao="O valor da milha é a economia que ela gera em relação ao preço da passagem em dinheiro."),
        _q(["idec_contas"], tipo="vf", pergunta="Acumular pontos a um custo alto pode não compensar.", correta=True,
           explicacao="O Idec mostra que, quando o custo do acúmulo é alto, os pontos podem valer menos do que o que foi gasto."),
        _q(["idec_viaje"], tipo="vf", pergunta="Uma milha tem sempre o mesmo valor, em qualquer voo e data.", correta=False,
           explicacao="O valor muda com a data, a demanda e o programa. Compare cada caso."),
        _q(["idec_viaje"], tipo="completar", pergunta="Antes de resgatar, compare o preço em milhas com o preço em ___.",
           opcoes=["dinheiro", "pontos de outro programa", "passos", "horas"], correta=0,
           explicacao="A comparação com o preço em dinheiro mostra se o resgate é um bom negócio."),
        _q(["idec_viaje", "idec_contas"], tipo="escolha", pergunta="Eduardo viu que, naquela data, pagar em dinheiro era mais vantajoso. O que ele deve fazer?",
           opcoes=["Pagar em dinheiro e guardar as milhas para outra viagem", "Usar as milhas de qualquer jeito", "Cancelar o programa", "Pagar em dobro"], correta=0,
           explicacao="Se o resgate não compensa, guardar as milhas para uma ocasião melhor pode ser a melhor escolha."),
    ]),
}
