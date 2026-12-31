"""Aprender · TRILHAS PARA INICIANTES (lições-piloto) — SÓ DADOS. Formato das lições em jornada_conteudo.py; aulas como em edu_conteudo.py.

Quatro lições-piloto, uma por categoria, para aprovar o tom antes do resto:
Finanças Pessoais · Crédito e Cartões · Milhas e Viagens · Segurança Financeira.

Regras desta camada (docs/superpowers/specs/2026-12-05-aprender-iniciante-design.md):
- UMA lição = UM assunto; as 5 perguntas são só desse assunto.
- NENHUMA pergunta com conta: o que se aprende é conceito.
- Toda pergunta traz `fonte` (chaves de FONTES_NOVAS) e `validado` (data em que a fonte foi conferida).
  Sem fonte que sustente a resposta, a pergunta não entra.
- Nada de taxa, limite ou regra variável apresentada como permanente.
"""
from __future__ import annotations

VALIDADO = "2026-12-05"

FONTES_NOVAS = {
    "bcb_caderno": ("Banco Central — Caderno de Educação Financeira (versão 2026)",
                    "https://www.bcb.gov.br/content/cidadaniafinanceira/documentos_cidadania/Cuidando_do_seu_dinheiro_Gestao_de_Financas_Pessoais/caderno_cidadania_financeira.pdf"),
    "bcb_glossario": ("Banco Central — Glossário de Cidadania Financeira", "https://www.bcb.gov.br/nor/relcidfin/glossario.html"),
    "bcb_med": ("Banco Central — Guia do Mecanismo Especial de Devolução (Pix)",
                "https://www.bcb.gov.br/content/estabilidadefinanceira/pix/Regulamento_Pix/versoes_futuras/Guia_MED-versao4-4.pdf"),
    "gov_pix": ("gov.br — Novas ferramentas de segurança do Pix",
                "https://www.gov.br/pt-br/noticias/financas-impostos-e-gestao-publica/2021/11/novas-ferramentas-de-seguranca-do-pix-facilitam-bloqueio-e-recuperacao-de-recursos-em-casos-de-fraude"),
    "serasa_milhas": ("Serasa — Pontos e milhas", "https://www.serasa.com.br/credito/blog/pontos-milhas/"),
    "latam_pontos": ("LATAM Pass — Programas de pontos de cartão de crédito",
                     "https://latampass.latam.com/pt_br/vem-com-milhas/programas-de-pontos-de-cartao-de-credito-o-que-sao-e-como-funcionam"),
}

# As trilhas entram DENTRO das áreas que já existem e aparecem primeiro nelas.
UNIDADES = [
    dict(id="ub_fin", area="financas", titulo="Comece por aqui: seu dinheiro", icone="🌱", icone_svg="broto", cor="#2DD4A0",
         descricao="O primeiro passo para entender para onde o seu dinheiro vai.", licoes=["lb_para_onde"]),
    dict(id="ub_cred", area="cartoes", titulo="Comece por aqui: crédito e cartões", icone="💳", icone_svg="cofre", cor="#FF8A3D",
         descricao="Débito, crédito e fatura sem complicação.", licoes=["lb_debito_credito"]),
    dict(id="ub_milhas", area="cartoes", titulo="Comece por aqui: pontos e milhas", icone="✈️", icone_svg="grafico", cor="#4DA3FF",
         descricao="O que são pontos, o que são milhas e como se ligam.", licoes=["lb_pontos_milhas"]),
    dict(id="ub_seg", area="especializacoes", titulo="Comece por aqui: proteja o seu Pix", icone="🛡️", icone_svg="escudo", cor="#FF5A7A",
         descricao="Como o golpe do Pix funciona e o que fazer.", licoes=["lb_golpe_pix"]),
    dict(id="ub_inv", area="investimentos", titulo="Comece por aqui: investimentos", icone="🌱", icone_svg="grafico", cor="#4DA3FF",
         descricao="Renda fixa, Tesouro, CDB, ações e FIIs sem conta e sem complicação.", licoes=[]),
    dict(id="ub_cripto", area="cripto", titulo="Comece por aqui: criptomoedas", icone="🪙", icone_svg="cofre", cor="#F7C84A",
         descricao="O que são, como se guardam e como não cair em golpe, sem prometer lucro.", licoes=[]),
    dict(id="ub_mei", area="especializacoes", titulo="Comece por aqui: negócio próprio (MEI)", icone="🧑‍🍳", icone_svg="loja", cor="#38D0E0",
         descricao="O que é ser MEI, o pagamento mensal, separar as contas e pensar no preço.", licoes=[]),
    dict(id="ub_apos", area="especializacoes", titulo="Comece por aqui: aposentadoria", icone="🏛️", icone_svg="cofre", cor="#38D0E0",
         descricao="Previdência Social, extrato no Meu INSS, o MEI e a previdência privada.", licoes=[]),
    dict(id="ub_emp", area="especializacoes", titulo="Empréstimo", icone="🤝", icone_svg="cofre", cor="#38D0E0",
         descricao="Quando pedir, quanto custa, como comparar e como fugir de golpes.", licoes=[]),
    dict(id="ub_trade", area="trading", titulo="Comece por aqui: lendo gráficos", icone="🕯️", icone_svg="velas", cor="#FF5A7A",
         descricao="Candle, tendência, suporte e resistência, com gráficos desenhados para você.", licoes=[]),
]

NIVEIS: dict[str, str] = {}

_A = dict(dificuldade="iniciante", relacionadas=[])
AULAS = [
    dict(_A, id="ab_para_onde", titulo="Para onde vai o seu dinheiro", min=3, assunto="fundamentos", fontes=["bcb_caderno"],
         iniciante="Muita gente chega ao fim do mês sem dinheiro e sem saber **para onde ele foi**. O primeiro passo para mudar isso não é cortar gastos: "
                   "é **enxergar** o que acontece.\n\n"
                   "**Anote tudo o que entra e tudo o que sai** por um período, de preferência um mês. O Banco Central ensina que esse é o ponto de partida "
                   "de qualquer orçamento: entender a sua realidade antes de decidir o que mudar.\n\n"
                   "**Os três tipos de gasto:**\n"
                   "- **Fixos:** quase iguais todo mês, como o aluguel.\n"
                   "- **Variáveis:** mudam conforme o consumo, como a conta de luz ou de água.\n"
                   "- **Eventuais:** aparecem só em alguns meses, como impostos, seguros e matrícula escolar.\n\n"
                   "**Exemplo do dia a dia:** Marina vivia sem dinheiro no fim do mês. Ela anotou tudo por quatro semanas e descobriu que boa parte tinha ido "
                   "em pedidos de comida e em assinaturas que ela nem usava. Não mudou de salário: mudou porque passou a ver.\n\n"
                   "**A regra de ouro:** o objetivo é gastar **menos do que se recebe**. A sobra é o que permite guardar e realizar planos.\n\n"
                   "**Em uma frase:** primeiro enxergue para onde o dinheiro vai; depois decida o que fazer."),
    dict(_A, id="ab_debito_credito", titulo="Débito ou crédito", min=3, assunto="fundamentos", fontes=["bcb_glossario"],
         iniciante="Débito e crédito parecem iguais na maquininha, mas funcionam de jeitos bem diferentes.\n\n"
                   "**Débito:** o valor da compra sai **direto da sua conta, na hora**. Se não há saldo, a compra não passa. Você só gasta o que já tem.\n\n"
                   "**Crédito:** o banco que emitiu o cartão **paga a loja por você** e você paga o banco **depois**, na **fatura**, na data de vencimento. "
                   "Por isso o crédito tem um **limite**: o tanto que o banco aceita adiantar.\n\n"
                   "**O ponto mais importante:** se você paga a fatura **inteira** até o vencimento, não há juros e o cartão é só um meio de pagamento. "
                   "Se paga só uma parte, o que ficou sem pagar vira dívida **com juros**, e o Banco Central avisa que os juros do cartão estão entre os mais "
                   "altos do mercado.\n\n"
                   "**Exemplo do dia a dia:** Carlos paga o tênis no débito: o dinheiro sai agora. Ana paga o mesmo tênis no crédito: só desembolsa no "
                   "vencimento da fatura, e, se pagar tudo, não paga nada a mais por isso.\n\n"
                   "**Em uma frase:** débito é dinheiro que você já tem; crédito é dinheiro que você paga depois, e só é barato se a fatura for paga por inteiro."),
    dict(_A, id="ab_pontos_milhas", titulo="Pontos x milhas", min=3, assunto="fundamentos", fontes=["serasa_milhas", "latam_pontos"],
         iniciante="Você já deve ter ouvido que o cartão \"dá pontos\" e que viagens podem ser pagas com \"milhas\". Veja como as duas palavras se ligam.\n\n"
                   "**Pontos:** é a moeda de um programa de bancos, cartões e lojas. Você acumula usando o cartão e comprando em parceiros.\n\n"
                   "**Milhas:** é a moeda dos programas de fidelidade das **companhias aéreas**. Elas servem principalmente para pagar passagens.\n\n"
                   "**A ponte:** muitos programas de pontos permitem **transferir** os pontos para um programa de milhas. Cada programa define a sua taxa de "
                   "conversão, o valor mínimo e o prazo para o crédito aparecer.\n\n"
                   "**Atenção:** algumas empresas usam as duas palavras como se fossem a mesma coisa. Por isso, o que importa é conferir **de qual "
                   "programa** é o saldo e **o que dá para fazer** com ele. As regras variam de programa para programa e podem mudar.\n\n"
                   "**Exemplo do dia a dia:** Bia paga as compras do mês no cartão e acumula pontos no programa do banco. Mais tarde, ela transfere os "
                   "pontos para o programa de uma companhia aérea, onde viram milhas, e usa as milhas para emitir uma passagem.\n\n"
                   "**Em uma frase:** pontos vêm do cartão, milhas são da companhia aérea, e uma coisa pode virar a outra seguindo as regras de cada programa."),
    dict(_A, id="ab_golpe_pix", titulo="Evite golpes no Pix", min=4, assunto="fundamentos", fontes=["bcb_med", "gov_pix"],
         iniciante="O Pix é rápido, e é exatamente isso que o golpista usa: ele cria **pressa** para você não pensar.\n\n"
                   "**Os golpes mais comuns:** mensagem de um \"parente\" que mudou de número e pede um Pix urgente; ligação da \"central do banco\" "
                   "mandando você transferir para \"proteger a conta\"; e vendedor falso que some depois de receber.\n\n"
                   "**Regras simples de proteção:**\n"
                   "- Banco de verdade **nunca** pede que você faça um Pix para proteger, liberar ou estornar algo.\n"
                   "- Pedido de dinheiro por mensagem? **Confirme por outro canal**, ligando para a pessoa no número que você já tinha.\n"
                   "- Antes de confirmar, **leia o nome** de quem vai receber.\n\n"
                   "**Se caiu no golpe:** avise o **seu banco na hora**, pelos canais oficiais, e registre um boletim de ocorrência. O banco pode acionar o "
                   "**MED**, o Mecanismo Especial de Devolução criado pelo Banco Central para tentar recuperar o dinheiro. Quanto mais rápido, melhor. "
                   "Mas **não há garantia**: a devolução depende, entre outras coisas, do dinheiro que ainda estiver na conta do golpista.\n\n"
                   "**Em uma frase:** desconfie de pressa, confirme por outro canal e, se errar, avise o banco imediatamente."),
]

_V = dict(validado=VALIDADO)
LICOES = [
    dict(id="lb_para_onde", unidade="ub_fin", titulo="Para onde vai o seu dinheiro", icone="🔎", aula="ab_para_onde", exercicios=[
        dict(_V, fonte=["bcb_caderno"], tipo="escolha", pergunta="Por que o primeiro passo é anotar tudo o que entra e tudo o que sai?",
             opcoes=["Para enxergar a realidade antes de decidir o que mudar", "Para pagar menos imposto",
                     "Porque o banco exige esse registro", "Para o dinheiro render mais"], correta=0,
             explicacao="Quem não vê para onde o dinheiro vai só adivinha. Anotar mostra a realidade e é o ponto de partida de qualquer orçamento."),
        dict(_V, fonte=["bcb_caderno"], tipo="pares", pergunta="Ligue cada tipo de gasto ao seu exemplo.",
             pares=[("Fixo", "Aluguel, quase igual todo mês"), ("Variável", "Conta de luz, muda conforme o consumo"),
                    ("Eventual", "Imposto ou matrícula, só em alguns meses")],
             explicacao="Separar os gastos nesses três tipos ajuda a lembrar dos eventuais, que costumam pegar a pessoa de surpresa."),
        dict(_V, fonte=["bcb_caderno"], tipo="vf", pergunta="Gastos pequenos que se repetem não pesam no fim do mês.", correta=False,
             explicacao="Pequenos gastos repetidos somam e passam despercebidos. Anotar tudo é o que revela quais são."),
        dict(_V, fonte=["bcb_caderno"], tipo="completar", pergunta="A regra de ouro do orçamento é gastar ___ do que se recebe.",
             opcoes=["menos", "o mesmo", "mais", "o dobro"], correta=0,
             explicacao="Gastar menos do que recebe cria a sobra, que é o que permite guardar e realizar planos."),
        dict(_V, fonte=["bcb_caderno"], tipo="escolha", pergunta="Marina chega ao fim do mês sem dinheiro e não sabe por quê. O que ela deve fazer primeiro?",
             opcoes=["Anotar durante um mês tudo o que gasta", "Pedir um empréstimo", "Parar de gastar com qualquer coisa", "Começar a investir o que sobrar"], correta=0,
             explicacao="Antes de cortar ou de pedir dinheiro, ela precisa saber para onde ele vai. O registro mostra onde está o problema de verdade."),
    ]),
    dict(id="lb_debito_credito", unidade="ub_cred", titulo="Débito ou crédito", icone="💳", aula="ab_debito_credito", exercicios=[
        dict(_V, fonte=["bcb_glossario"], tipo="escolha", pergunta="Numa compra no débito, quando o dinheiro sai da sua conta?",
             opcoes=["Na hora da compra", "Só no fim do mês", "Só se você parcelar", "Quando a loja resolver cobrar"], correta=0,
             explicacao="No débito o valor é descontado direto da conta de quem comprou. Por isso só passa se houver saldo."),
        dict(_V, fonte=["bcb_glossario"], tipo="escolha", pergunta="Numa compra no crédito, quem paga a loja na hora?",
             opcoes=["O banco que emitiu o cartão", "Você, em dinheiro vivo", "O governo", "A própria loja, do bolso dela"], correta=0,
             explicacao="O banco adianta o pagamento à loja e você o reembolsa depois, na fatura. Por isso o crédito tem limite."),
        dict(_V, fonte=["bcb_glossario"], tipo="vf", pergunta="Se você paga a fatura inteira até o vencimento, não há juros.", correta=True,
             explicacao="Com a fatura paga por inteiro até o vencimento, o cartão funciona só como meio de pagamento e não gera juros."),
        dict(_V, fonte=["bcb_glossario"], tipo="completar", pergunta="A compra no ___ só é aprovada se houver saldo na conta.",
             opcoes=["débito", "crédito", "limite do cartão", "rotativo"], correta=0,
             explicacao="O débito usa o dinheiro que já está na conta. O crédito usa um limite que o banco adianta."),
        dict(_V, fonte=["bcb_glossario"], tipo="pares", pergunta="Ligue cada palavra do cartão ao que ela quer dizer.",
             pares=[("Débito", "Usa o dinheiro que já está na conta"), ("Crédito", "Você paga depois, na fatura"),
                    ("Fatura", "Soma das compras no crédito que você vai pagar"), ("Juros", "Custo cobrado quando a fatura não é paga por inteiro")],
             explicacao="Esses quatro termos explicam quase tudo sobre o cartão. Os juros só aparecem quando a fatura não é paga por inteiro."),
    ]),
    dict(id="lb_pontos_milhas", unidade="ub_milhas", titulo="Pontos x milhas", icone="✈️", aula="ab_pontos_milhas", exercicios=[
        dict(_V, fonte=["serasa_milhas"], tipo="escolha", pergunta="De onde costumam vir os pontos de um programa de cartão?",
             opcoes=["Das compras no cartão e de parceiros do programa", "Só de viagens de avião", "De sorteios obrigatórios", "Do pagamento da fatura atrasada"], correta=0,
             explicacao="Os pontos são acumulados com o uso do cartão e com compras em parceiros. Cada programa tem as suas regras."),
        dict(_V, fonte=["serasa_milhas", "latam_pontos"], tipo="escolha", pergunta="No uso mais comum, o que são milhas?",
             opcoes=["A moeda dos programas de fidelidade das companhias aéreas", "Dinheiro guardado na conta do banco", "Um desconto fixo em todas as compras", "Um imposto sobre viagens"], correta=0,
             explicacao="Milhas são a moeda dos programas das companhias aéreas e servem principalmente para passagens."),
        dict(_V, fonte=["serasa_milhas"], tipo="vf", pergunta="Pontos de bancos e cartões podem, em geral, ser transferidos para programas de milhas, seguindo as regras de cada programa.", correta=True,
             explicacao="Muitos programas permitem a transferência. Cada um define a taxa de conversão, o mínimo e o prazo."),
        dict(_V, fonte=["serasa_milhas", "latam_pontos"], tipo="vf", pergunta="As regras de pontos e milhas são iguais em todos os programas.", correta=False,
             explicacao="As regras variam de programa para programa e mudam com o tempo. Por isso é preciso conferir o regulamento do programa que você usa."),
        dict(_V, fonte=["serasa_milhas"], tipo="ordenar", pergunta="Coloque na ordem o caminho dos pontos até a passagem.",
             itens=["Compra no cartão", "Os pontos entram no programa do banco", "Transferência para o programa da companhia aérea", "Resgate da passagem com milhas"],
             explicacao="Primeiro você acumula pontos, depois transfere para o programa da companhia e só então usa as milhas na passagem."),
    ]),
    dict(id="lb_golpe_pix", unidade="ub_seg", titulo="Evite golpes no Pix", icone="🛡️", aula="ab_golpe_pix", exercicios=[
        dict(_V, fonte=["gov_pix"], tipo="escolha", pergunta="O que os golpistas mais usam para fazer a pessoa errar?",
             opcoes=["Pressa e urgência", "Juros baixos", "Atualização do aplicativo", "Sorteios do banco"], correta=0,
             explicacao="A pressa impede de pensar e de confirmar. Se alguém exige um Pix urgente, esse já é o sinal de alerta."),
        dict(_V, fonte=["gov_pix"], tipo="escolha", pergunta="Chega uma mensagem: \"Oi, mudei de número, faz um Pix urgente pra mim\". Qual é o melhor passo?",
             opcoes=["Ligar para a pessoa no número que você já tinha", "Fazer o Pix e perguntar depois", "Responder enviando seus dados", "Mandar só metade do valor"], correta=0,
             explicacao="Confirmar por outro canal desmonta o golpe do falso parente. Só faça o Pix depois de falar com a pessoa de verdade."),
        dict(_V, fonte=["gov_pix"], tipo="vf", pergunta="Uma central de banco de verdade pode pedir que você faça um Pix para proteger a sua conta.", correta=False,
             explicacao="Banco nunca pede um Pix para proteger, liberar ou estornar algo. Esse pedido é característico do golpe da falsa central."),
        dict(_V, fonte=["gov_pix", "bcb_med"], tipo="completar", pergunta="Se você caiu num golpe de Pix, avise o seu banco ___.",
             opcoes=["imediatamente, pelos canais oficiais", "só no fim do mês", "depois de falar com o golpista", "apenas pelas redes sociais"], correta=0,
             explicacao="Quanto antes o banco for avisado, maior a chance de bloquear e recuperar o valor. Use sempre os canais oficiais."),
        dict(_V, fonte=["bcb_med", "gov_pix"], tipo="escolha", pergunta="O que é o MED do Pix?",
             opcoes=["Um mecanismo do Banco Central para tentar devolver o Pix em caso de golpe ou fraude, sem garantia de devolver tudo",
                     "Um seguro que devolve sempre o valor total", "Um limite de Pix para a noite", "Um tipo de chave Pix"], correta=0,
             explicacao="O MED é o Mecanismo Especial de Devolução. Ele tenta recuperar o valor, mas a devolução depende do que ainda houver na conta do golpista."),
    ]),
]


# ---------------------------------------------------------------------------------------------------- demais lições
# Cada módulo de categoria traz: FONTES, AULAS, LICOES (novas), NOVAS (ordem na trilha "Comece por aqui") e REESCRITAS
# (lição existente: mesmo id, aula e perguntas novas). Mantém o progresso dos jogadores, que é por id de lição.
REESCRITAS: dict[str, dict] = {}
_TRILHA_DA_CATEGORIA = {"credito": "ub_cred", "milhas": "ub_milhas", "financas": "ub_fin", "seguranca": "ub_seg", "trading": "ub_trade", "investimentos": "ub_inv", "cripto": "ub_cripto"}

import aprender_ini_credito as _credito  # noqa: E402
import aprender_ini_financas as _financas  # noqa: E402
import aprender_ini_milhas as _milhas  # noqa: E402
import aprender_ini_seguranca as _seguranca  # noqa: E402
import aprender_ini_trading as _trading  # noqa: E402
import aprender_ini_investimentos as _investimentos  # noqa: E402
import aprender_ini_cripto as _cripto  # noqa: E402
import aprender_ini_especializacoes as _especializacoes  # noqa: E402
import aprender_ini_emprestimo as _emprestimo  # noqa: E402

for _cat, _m in (("financas", _financas), ("credito", _credito), ("milhas", _milhas), ("seguranca", _seguranca), ("trading", _trading), ("investimentos", _investimentos), ("cripto", _cripto), ("especializacoes", _especializacoes), ("emprestimo", _emprestimo)):
    FONTES_NOVAS.update(_m.FONTES)
    AULAS.extend(_m.AULAS)
    LICOES.extend(_m.LICOES)
    REESCRITAS.update(_m.REESCRITAS)
    for _uid, _ids in (getattr(_m, "TRILHAS", None) or {_TRILHA_DA_CATEGORIA[_cat]: _m.NOVAS}).items():
        next(u for u in UNIDADES if u["id"] == _uid)["licoes"] = list(_ids)                      # a ordem pedagógica da trilha vem do módulo (inclui a lição-piloto)
