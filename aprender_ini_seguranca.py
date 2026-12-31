"""Aprender para iniciantes · SEGURANÇA FINANCEIRA — SÓ DADOS (regras em aprender_iniciante.py: um assunto por lição, sem conta, fonte e data
em cada pergunta). Não há número de taxa nem promessa de ganho: tudo é conceito e conduta."""
from __future__ import annotations

V = "2026-12-05"

FONTES = {
    "febraban_eng": ("Febraban — Cartilha de engenharia social", "https://cmsarquivos.febraban.org.br/Arquivos/documentos/PDF/cartilha_eng_social_atualizada_20.pdf"),
    "febraban_dicas": ("Febraban — 25 dicas para se prevenir de golpes financeiros", "https://portal.febraban.org.br/noticia/3545/pt-br/"),
    "febraban_pix": ("Febraban — Golpes mais comuns com o Pix", "https://portal.febraban.org.br/noticia/3602/pt-br/"),
    "febraban_semarc": ("Febraban — Apresentação sobre fraudes (SEMARC 2021)", "https://cmsarquivos.febraban.org.br/Arquivos/documentos/PDF/SEMARC%202021%20-%20Bruno%20Fonseca.pdf"),
    "cvm_falsa": ("CVM — Falsa corretora", "https://www.gov.br/cvm/pt-br/assuntos/noticias/2024/quase-metade-das-pessoas-que-acessaram-site-de-falsa-corretora-cairia-em-golpe-financeiro"),
    "cvm_alertas": ("CVM — Alertas de ofertas e atuações irregulares", "https://www.gov.br/cvm/pt-br/assuntos/protecao/alertas/ofertas-atuacoes-irregulares"),
    "cvm_robos": ("CVM — Portal do Investidor: robôs de investimento", "https://investidor.cvm.gov.br/menu/Menu_Investidor/prestadores_de_servicos/robos_investimento.html"),
    "cra_piramide": ("CRA-SP — Pirâmides financeiras: como identificar", "https://crasp.gov.br/admpro/site/fique-por-dentro/piramides-financeiras-como-identificar-que-e-um-golpe-"),
    "se_piramide": ("Governo de Sergipe — Alerta sobre pirâmides financeiras",
                    "https://www.se.gov.br/noticias/seguranca-publica/investimentos_em_ativos_digitais_com_alto_rendimento_em_curto_espaco_de_tempo_sao_piramides_financeiras_alerta_seguranca_publica"),
}


def _q(fonte, **kw):
    return dict(kw, fonte=fonte, validado=V)


_A = dict(dificuldade="iniciante", relacionadas=[], assunto="fundamentos")

NOVAS = ["lb_golpe_pix", "lb_phishing", "lb_engenharia_social", "lb_dados_senhas", "lb_falsa_corretora", "lb_piramide", "lb_rent_garantida"]

AULAS = [
    dict(_A, id="ab_phishing", titulo="Phishing", min=3, fontes=["febraban_eng", "febraban_semarc"],
         iniciante="**Phishing** é uma **mensagem falsa** que imita um banco, uma loja ou um órgão para você clicar num link e entregar seus dados.\n\n"
                   "**Como reconhecer:** pressa e ameaça (\"sua conta será bloqueada\"), link estranho, pedido de senha, código ou dados do cartão e erros de escrita.\n\n"
                   "**Regra de ouro:** banco **não pede** confirmação de dados, senha ou cartão por telefone, SMS ou e-mail. Se parecer real, **não clique**: digite o endereço do banco "
                   "direto no navegador, ou abra o aplicativo oficial.\n\n"
                   "**Exemplo do dia a dia:** Renata recebeu um SMS dizendo que a conta seria bloqueada, com um link. Em vez de clicar, abriu o aplicativo do banco e viu que estava tudo certo.\n\n"
                   "**Em uma frase:** mensagem com pressa e link pedindo dados é golpe até prova em contrário: não clique e confirme pelo canal oficial."),
    dict(_A, id="ab_engenharia_social", titulo="Engenharia social", min=3, fontes=["febraban_eng"],
         iniciante="**Engenharia social** é o golpe que **engana a pessoa**, e não a máquina. O golpista manipula você para que **você mesmo** entregue seus dados ou faça uma transferência.\n\n"
                   "**Como age:** finge ser alguém de confiança (banco, empresa, parente), cria **urgência** ou **medo**, e pede algo que parece razoável na hora.\n\n"
                   "**Como se proteger:**\n"
                   "- Dados pessoais, senhas e códigos **não se informam** por telefone, e-mail, redes sociais ou aplicativos de mensagem.\n"
                   "- Desligue e **ligue de volta** pelo número oficial.\n"
                   "- Pare e **pense**: quem tem pressa quer que você erre.\n\n"
                   "**Exemplo do dia a dia:** Rui recebeu uma ligação de um \"gerente\" que sabia seu nome. Ele desligou e ligou para o número do cartão do banco para confirmar.\n\n"
                   "**Em uma frase:** engenharia social engana você, não o computador, e a defesa é desconfiar de pressa e confirmar por conta própria."),
    dict(_A, id="ab_dados_senhas", titulo="Proteção de dados e senhas", min=3, fontes=["febraban_dicas", "febraban_eng"],
         iniciante="Seus dados e suas senhas são as chaves do seu dinheiro.\n\n"
                   "**Cuidados básicos:**\n"
                   "- **Não compartilhe** senhas, códigos e dados do cartão com ninguém.\n"
                   "- **Não anote** senhas em cadernos, arquivos, celular ou navegador.\n"
                   "- Ative a **verificação em duas etapas** sempre que possível: ela cria uma camada extra de proteção no acesso.\n"
                   "- **Dados pessoais, senhas e informações sensíveis** não devem ser passados por telefone, e-mail, redes sociais ou aplicativos de mensagem.\n\n"
                   "**Exemplo do dia a dia:** Sara ativou a verificação em duas etapas no aplicativo do banco. Quando alguém tentou entrar com a senha dela, o acesso foi bloqueado.\n\n"
                   "**Em uma frase:** senha é secreta, não se anota nem se compartilha, e a verificação em duas etapas protege mesmo se a senha vazar."),
    dict(_A, id="ab_falsa_corretora", titulo="Falsa corretora", min=3, fontes=["cvm_falsa", "cvm_alertas"],
         iniciante="Uma **falsa corretora** é um site ou aplicativo que **finge ser uma empresa de investimentos** para receber o seu dinheiro e sumir.\n\n"
                   "**Como os golpistas ganham confiança:** usam nome, CNPJ, site e até documentos de empresas verdadeiras. Por isso a CVM alerta que **não basta** checar se existe registro.\n\n"
                   "**O que fazer antes de investir:**\n"
                   "- Confirme se quem oferece está **autorizado** a oferecer investimentos.\n"
                   "- Confirme se o investimento **existe de verdade**.\n"
                   "- Não faça **Pix, boleto ou cartão** para uma plataforma sem conferir se ela tem registro legal no Brasil.\n"
                   "- Entre sempre pelo **site oficial** da empresa, digitando o endereço.\n\n"
                   "**Exemplo do dia a dia:** Pedro recebeu um anúncio de uma corretora com nome conhecido. Antes de transferir, conferiu o site oficial e viu que o endereço era diferente.\n\n"
                   "**Em uma frase:** corretora de verdade pode ser imitada, então confirme o registro, o endereço oficial e o investimento antes de mandar dinheiro."),
    dict(_A, id="ab_piramide", titulo="Pirâmide financeira", min=3, fontes=["cra_piramide", "se_piramide"],
         iniciante="Uma **pirâmide financeira** é um esquema em que o dinheiro pago aos mais antigos vem das **entradas dos novos participantes**, e não de um investimento real.\n\n"
                   "**Por que ela cai:** precisa de gente nova o tempo todo. Quando os novos participantes acabam, o esquema desaba e os últimos perdem tudo.\n\n"
                   "**Sinais de alerta:**\n"
                   "- Promessa de ganhos altos, em pouco tempo e sem esforço.\n"
                   "- O principal jeito de ganhar é **indicando pessoas**, e não vendendo um produto ou serviço.\n"
                   "- **Urgência** para entrar logo.\n\n"
                   "**Exemplo do dia a dia:** Júlia foi convidada a entrar num grupo em que \"o lucro vem de trazer amigos\". Ela percebeu que não havia produto nenhum e recusou.\n\n"
                   "**Em uma frase:** se o ganho vem de indicar pessoas e não de um produto real, é pirâmide."),
    dict(_A, id="ab_rent_garantida", titulo="Rentabilidade garantida", min=3, fontes=["cvm_robos", "se_piramide"],
         iniciante="Nenhum investimento de verdade **garante um ganho alto e fixo**. Quando alguém promete isso, é o alerta mais clássico de golpe.\n\n"
                   "**Expressões para desconfiar:** \"renda certa\", \"rentabilidade fixa\", \"rentabilidade garantida\" e \"sem risco\".\n\n"
                   "**Por quê:** ganho maior costuma vir com risco maior. Quem garante um ganho alto está escondendo o risco, ou não tem investimento nenhum.\n\n"
                   "**Exemplo do dia a dia:** Marcos recebeu a oferta de \"lucro garantido todo mês, sem risco\". Em vez de aceitar, procurou saber se a empresa era autorizada.\n\n"
                   "**O que fazer:** pesquisar quem está oferecendo, desconfiar de promessas e nunca ter pressa.\n\n"
                   "**Em uma frase:** promessa de ganho alto e garantido é sinal de golpe, porque investimento real sempre tem risco."),
    # ------------------------------------------------------------------ reescritas
    dict(_A, id="ab_r_golpes_comuns", titulo="Evite os golpes mais comuns", min=3, fontes=["febraban_pix", "febraban_eng", "cvm_alertas"],
         iniciante="Os golpes financeiros mudam de roupa, mas quase todos seguem o mesmo roteiro: alguém **finge ser quem não é**, cria **pressa** e pede **dinheiro ou dados**.\n\n"
                   "**Os mais comuns:**\n"
                   "- **Falso parente:** mensagem de um número novo pedindo dinheiro.\n"
                   "- **Falsa central do banco:** ligação dizendo que a conta está em risco.\n"
                   "- **Phishing:** mensagem com link para roubar seus dados.\n"
                   "- **Falso investimento:** promessa de ganho alto e garantido.\n\n"
                   "**O que eles têm em comum:** urgência, pedido de dados ou de transferência e ofertas que parecem boas demais.\n\n"
                   "**Exemplo do dia a dia:** Rosa recebeu uma mensagem de \"filho\" pedindo um Pix. Ela ligou para o número antigo do filho e descobriu que era golpe.\n\n"
                   "**Em uma frase:** desconfie de quem tem pressa e de oferta boa demais, e confirme sempre por outro canal."),
    dict(_A, id="ab_r_protecao", titulo="Como se proteger", min=3, fontes=["febraban_eng", "febraban_dicas", "febraban_semarc"],
         iniciante="Proteger-se não exige conhecimento técnico: exige alguns hábitos.\n\n"
                   "**Hábitos que protegem:**\n"
                   "- **Não clique em links** de mensagens suspeitas. Digite o endereço do banco no navegador ou use o aplicativo oficial.\n"
                   "- **Banco não pede** senha, código ou dados do cartão por telefone, SMS ou e-mail.\n"
                   "- Ative a **verificação em duas etapas**.\n"
                   "- **Não guarde senhas** em cadernos, arquivos, celular ou navegador.\n"
                   "- Se a ligação parecer suspeita, **desligue e ligue de volta** por um número oficial, de outro aparelho se possível.\n\n"
                   "**Exemplo do dia a dia:** Tânia recebeu uma ligação sobre uma compra suspeita. Desligou e ligou para o número do verso do cartão. Era golpe.\n\n"
                   "**Em uma frase:** não clique, não passe dados e confirme sempre pelo canal oficial."),
    dict(_A, id="ab_r_caiu", titulo="Caí num golpe", min=3, fontes=["bcb_med", "gov_pix", "cvm_alertas"],
         iniciante="Cair em golpe não é motivo de vergonha: acontece com gente esperta. O que importa é **agir rápido**.\n\n"
                   "**O que fazer:**\n"
                   "1. **Avise o seu banco na hora**, pelos canais oficiais, e peça o bloqueio e a análise.\n"
                   "2. **Registre um boletim de ocorrência.**\n"
                   "3. No caso de Pix, o banco pode acionar o **MED**, mecanismo do Banco Central para tentar recuperar o dinheiro. Não há garantia de devolução total.\n"
                   "4. **Guarde as provas**: conversas, comprovantes e dados de quem recebeu.\n"
                   "5. Se foi um falso investimento, a CVM mantém canais de denúncia.\n\n"
                   "**Exemplo do dia a dia:** Otávio percebeu o golpe minutos depois do Pix. Ligou para o banco no mesmo instante e registrou o boletim.\n\n"
                   "**Em uma frase:** se caiu, avise o banco imediatamente e registre o boletim de ocorrência: quanto mais rápido, melhor."),
]

LICOES = [
    dict(id="lb_phishing", unidade="ub_seg", titulo="Phishing", icone="🎣", aula="ab_phishing", exercicios=[
        _q(["febraban_eng"], tipo="escolha", pergunta="O que é phishing?",
           opcoes=["Uma mensagem falsa que imita um banco ou empresa para roubar dados", "Um tipo de investimento", "Um programa do banco", "Um cartão sem anuidade"], correta=0,
           explicacao="Phishing é a isca: uma mensagem falsa que leva você a clicar num link e entregar seus dados."),
        _q(["febraban_eng"], tipo="vf", pergunta="Banco de verdade pede senha e código do cartão por SMS ou e-mail.", correta=False,
           explicacao="Bancos não pedem confirmação de dados, senhas ou cartão por telefone, SMS ou e-mail."),
        _q(["febraban_semarc"], tipo="escolha", pergunta="Chegou um SMS dizendo que sua conta será bloqueada, com um link. O melhor é:",
           opcoes=["Não clicar e abrir o aplicativo oficial do banco", "Clicar rápido para evitar o bloqueio", "Responder com seus dados", "Reenviar para os amigos"], correta=0,
           explicacao="Digitar o endereço ou usar o aplicativo oficial evita cair no link falso."),
        _q(["febraban_eng"], tipo="completar", pergunta="Mensagens de golpe costumam criar ___ para você não pensar.",
           opcoes=["pressa", "calma", "desconto", "tempo"], correta=0,
           explicacao="A pressa e a ameaça impedem que você confira. É o sinal clássico do phishing."),
        _q(["febraban_semarc", "febraban_eng"], tipo="ordenar", pergunta="Coloque na ordem o que fazer ao receber uma mensagem suspeita do banco.",
           itens=["Não clicar no link", "Abrir o aplicativo ou site oficial digitando o endereço", "Conferir se há algum aviso real", "Ligar para o número oficial se tiver dúvida"],
           explicacao="Primeiro não clique, depois confirme pelos canais oficiais e, se necessário, ligue para o número oficial."),
    ]),
    dict(id="lb_engenharia_social", unidade="ub_seg", titulo="Engenharia social", icone="🎭", aula="ab_engenharia_social", exercicios=[
        _q(["febraban_eng"], tipo="escolha", pergunta="O que é engenharia social?",
           opcoes=["Manipular a pessoa para ela entregar dados ou dinheiro", "Um curso de engenharia", "Um tipo de investimento", "Um programa do banco"], correta=0,
           explicacao="O golpista engana a pessoa, e não o sistema, para que ela mesma entregue o que ele quer."),
        _q(["febraban_eng"], tipo="vf", pergunta="Dados pessoais e senhas podem ser informados por telefone se a pessoa parece simpática.", correta=False,
           explicacao="Dados pessoais e senhas não devem ser passados por telefone, e-mail, redes sociais ou aplicativos de mensagem."),
        _q(["febraban_eng"], tipo="escolha", pergunta="Alguém liga dizendo ser do banco e sabe o seu nome. O que fazer?",
           opcoes=["Desligar e ligar de volta pelo número oficial", "Passar o código que ele pedir", "Confirmar a senha", "Clicar no link que ele enviar"], correta=0,
           explicacao="Saber o seu nome não prova nada. Ligar de volta pelo número oficial confirma quem está do outro lado."),
        _q(["febraban_eng"], tipo="completar", pergunta="O golpista da engenharia social costuma criar ___ ou medo.",
           opcoes=["urgência", "calma", "desconto", "tempo livre"], correta=0,
           explicacao="Urgência e medo fazem a pessoa agir sem conferir."),
        _q(["febraban_eng"], tipo="escolha", pergunta="Qual hábito protege mais contra a engenharia social?",
           opcoes=["Desconfiar de pressa e confirmar por conta própria", "Responder rápido", "Confiar em quem sabe seu nome", "Passar o código só uma vez"], correta=0,
           explicacao="Parar, desconfiar e confirmar por outro canal desmonta o golpe."),
    ]),
    dict(id="lb_dados_senhas", unidade="ub_seg", titulo="Proteção de dados e senhas", icone="🔑", aula="ab_dados_senhas", exercicios=[
        _q(["febraban_dicas"], tipo="vf", pergunta="É seguro anotar suas senhas num caderno ou no navegador.", correta=False,
           explicacao="A recomendação é não guardar senhas em cadernos, arquivos, celular ou navegador."),
        _q(["febraban_dicas"], tipo="escolha", pergunta="O que é a verificação em duas etapas?",
           opcoes=["Uma camada extra de proteção no acesso", "Dois cartões", "Duas senhas iguais", "Um tipo de seguro"], correta=0,
           explicacao="Além da senha, você confirma o acesso de outra forma, o que protege mesmo se a senha vazar."),
        _q(["febraban_eng"], tipo="escolha", pergunta="Quem pode saber a senha do seu banco?",
           opcoes=["Só você", "Um amigo próximo", "O gerente", "O atendente que ligar"], correta=0,
           explicacao="Senha e códigos são pessoais. Nenhum banco ou atendente precisa deles."),
        _q(["febraban_eng"], tipo="completar", pergunta="Dados pessoais e senhas não devem ser passados por ___ ou aplicativo de mensagem.",
           opcoes=["telefone", "carta registrada", "porta", "presente"], correta=0,
           explicacao="Telefone, e-mail, redes sociais e aplicativos de mensagem são os canais mais usados em golpes."),
        _q(["febraban_dicas"], tipo="escolha", pergunta="Qual atitude protege melhor a sua conta?",
           opcoes=["Ativar a verificação em duas etapas", "Usar a mesma senha em tudo", "Salvar a senha no navegador de um computador público", "Compartilhar o código com um amigo"], correta=0,
           explicacao="A verificação em duas etapas cria uma barreira a mais, mesmo se alguém descobrir a senha."),
    ]),
    dict(id="lb_falsa_corretora", unidade="ub_seg", titulo="Falsa corretora", icone="🏢", aula="ab_falsa_corretora", exercicios=[
        _q(["cvm_falsa"], tipo="escolha", pergunta="O que é uma falsa corretora?",
           opcoes=["Um site ou aplicativo que finge ser uma empresa de investimentos para pegar o seu dinheiro", "Uma corretora com pouco movimento", "Uma corretora autorizada", "Um tipo de fundo"], correta=0,
           explicacao="Golpistas criam sites e aplicativos que imitam empresas de investimento para receber depósitos e sumir."),
        _q(["cvm_falsa"], tipo="vf", pergunta="Basta ver que a empresa tem registro para ter certeza de que o site é verdadeiro.", correta=False,
           explicacao="A CVM alerta que golpistas usam nome, CNPJ e documentos de empresas verdadeiras. Confira também o site oficial."),
        _q(["cvm_alertas"], tipo="escolha", pergunta="Antes de investir com uma empresa que você não conhece, o que fazer?",
           opcoes=["Confirmar se ela está autorizada e se o investimento existe", "Transferir um valor pequeno para testar", "Seguir quem indicou sem checar", "Pagar a taxa de entrada"], correta=0,
           explicacao="A CVM orienta checar se quem oferece está autorizado e se o investimento realmente existe."),
        _q(["cvm_alertas"], tipo="completar", pergunta="Não faça ___ para uma plataforma sem conferir o seu registro legal.",
           opcoes=["transferências", "perguntas", "pesquisas", "capturas de tela"], correta=0,
           explicacao="Pix, boleto ou cartão para uma plataforma sem registro é um risco grande."),
        _q(["cvm_falsa", "cvm_alertas"], tipo="escolha", pergunta="Qual é a forma mais segura de acessar uma corretora?",
           opcoes=["Digitando o endereço oficial no navegador", "Clicando no link de um anúncio", "Entrando por um link enviado por mensagem", "Seguindo um perfil anônimo"], correta=0,
           explicacao="Anúncios e mensagens podem levar para sites falsos. Digitar o endereço oficial é mais seguro."),
    ]),
    dict(id="lb_piramide", unidade="ub_seg", titulo="Pirâmide financeira", icone="🔺", aula="ab_piramide", exercicios=[
        _q(["cra_piramide", "se_piramide"], tipo="escolha", pergunta="De onde vem o dinheiro pago aos participantes mais antigos de uma pirâmide?",
           opcoes=["Do dinheiro que os novos participantes colocam", "De um investimento real e lucrativo", "Do governo", "De um prêmio de loteria"], correta=0,
           explicacao="Na pirâmide, os ganhos dos antigos vêm dos aportes dos novos, e não de um investimento verdadeiro."),
        _q(["cra_piramide"], tipo="vf", pergunta="Se o principal jeito de ganhar é indicar pessoas, é provável que seja uma pirâmide.", correta=True,
           explicacao="Quando o ganho vem sobretudo de trazer gente nova, e não de vender um produto ou serviço, o risco de pirâmide é alto."),
        _q(["cra_piramide"], tipo="completar", pergunta="Uma pirâmide cai quando faltam participantes ___.",
           opcoes=["novos", "antigos", "famosos", "ricos"], correta=0,
           explicacao="Como ela depende de entradas novas, quando elas acabam o esquema desaba."),
        _q(["cra_piramide", "se_piramide"], tipo="escolha", pergunta="Qual destes é um sinal de alerta?",
           opcoes=["Promessa de ganhos altos, em pouco tempo e sem esforço", "Contrato claro e registro na CVM", "Produto real e conhecido", "Taxa de juros explicada com transparência"], correta=0,
           explicacao="Ganho alto, rápido e fácil é o sinal clássico de golpe."),
        _q(["cra_piramide", "se_piramide"], tipo="escolha", pergunta="Júlia foi convidada a entrar num grupo em que o lucro vem de trazer amigos. O que ela deve fazer?",
           opcoes=["Recusar e desconfiar da proposta", "Entrar e convidar todos", "Pagar a taxa para ver como funciona", "Aceitar por ser indicação de amigo"], correta=0,
           explicacao="Sem produto real e com ganho por indicação, é provável que seja pirâmide. Mesmo uma indicação de amigo não garante nada."),
    ]),
    dict(id="lb_rent_garantida", unidade="ub_seg", titulo="Rentabilidade garantida", icone="🚫", aula="ab_rent_garantida", exercicios=[
        _q(["cvm_robos", "se_piramide"], tipo="vf", pergunta="Existe investimento de verdade que garante um ganho alto e fixo todo mês.", correta=False,
           explicacao="Nenhum investimento real garante ganhos altos e fixos. Essa promessa é um dos sinais mais comuns de golpe."),
        _q(["cvm_robos"], tipo="escolha", pergunta="Qual destas expressões deve acender o alerta?",
           opcoes=["\"Renda certa\" e \"rentabilidade garantida\"", "\"Risco moderado\"", "\"Rentabilidade passada não garante futura\"", "\"Leia o regulamento\""], correta=0,
           explicacao="A CVM orienta desconfiar de expressões como renda certa, rentabilidade fixa ou garantida."),
        _q(["cvm_robos", "se_piramide"], tipo="completar", pergunta="Ganho maior costuma vir com risco ___.",
           opcoes=["maior", "menor", "zero", "garantido"], correta=0,
           explicacao="Quem promete ganho alto sem risco está escondendo algo ou não tem investimento algum."),
        _q(["cvm_robos"], tipo="escolha", pergunta="Marcos recebeu a oferta de lucro garantido todo mês, sem risco. O que fazer?",
           opcoes=["Pesquisar quem oferece e desconfiar da promessa", "Aceitar rápido antes que acabe", "Dar os dados do cartão", "Convidar amigos"], correta=0,
           explicacao="Pesquisar e desconfiar protege você. Promessa de lucro garantido sem risco é sinal de golpe."),
        _q(["cvm_robos", "se_piramide"], tipo="escolha", pergunta="Qual é a atitude mais segura diante de uma oferta de investimento por mensagem?",
           opcoes=["Não ter pressa e conferir se a empresa é autorizada", "Transferir logo", "Responder sem ler", "Passar a senha do banco"], correta=0,
           explicacao="Pressa é aliada do golpista. Calma e conferência são as suas melhores defesas."),
    ]),
]

REESCRITAS = {
    "le_golpes_comuns": dict(aula="ab_r_golpes_comuns", exercicios=[
        _q(["febraban_pix", "febraban_eng"], tipo="escolha", pergunta="O que a maioria dos golpes financeiros tem em comum?",
           opcoes=["Alguém finge ser quem não é, cria pressa e pede dinheiro ou dados", "Sempre começam com um presente", "Só acontecem pessoalmente", "Só atingem quem investe"], correta=0,
           explicacao="Quase todos seguem o mesmo roteiro: falsa identidade, urgência e pedido de dinheiro ou de dados."),
        _q(["febraban_pix"], tipo="pares", pergunta="Ligue cada golpe à sua descrição.",
           pares=[("Falso parente", "Mensagem de um número novo pedindo dinheiro"), ("Falsa central", "Ligação dizendo que a conta está em risco"),
                  ("Phishing", "Mensagem com link para roubar dados"), ("Falso investimento", "Promessa de ganho alto e garantido")],
           explicacao="São os golpes mais comuns. Reconhecê-los é o primeiro passo para não cair."),
        _q(["febraban_eng"], tipo="vf", pergunta="Oferta que parece boa demais costuma ser um sinal de alerta.", correta=True,
           explicacao="Golpes usam ofertas muito vantajosas para atrair. Desconfiar de oportunidades boas demais protege você."),
        _q(["febraban_eng"], tipo="completar", pergunta="Quase todo golpe cria ___ para você não conferir.",
           opcoes=["pressa", "tempo", "descontos", "silêncio"], correta=0,
           explicacao="A pressa é a ferramenta mais usada pelos golpistas."),
        _q(["febraban_eng", "febraban_pix"], tipo="escolha", pergunta="Rosa recebeu uma mensagem de \"filho\" pedindo um Pix. Qual é o melhor passo?",
           opcoes=["Ligar para o número antigo do filho para confirmar", "Fazer o Pix e perguntar depois", "Responder com seus dados", "Ignorar e apagar"], correta=0,
           explicacao="Confirmar por outro canal desmonta o golpe do falso parente."),
    ]),
    "le_protecao": dict(aula="ab_r_protecao", exercicios=[
        _q(["febraban_eng"], tipo="escolha", pergunta="Banco de verdade pede senha ou código do cartão por SMS?",
           opcoes=["Não, bancos não pedem esses dados por telefone, SMS ou e-mail", "Sim, se for urgente", "Sim, se tiver o seu nome", "Só às sextas"], correta=0,
           explicacao="Bancos não pedem confirmação de dados, senhas ou cartão por esses canais."),
        _q(["febraban_semarc"], tipo="vf", pergunta="Para acessar o banco, é mais seguro digitar o endereço no navegador do que clicar em links de mensagens.", correta=True,
           explicacao="Links de mensagens podem levar a sites falsos. O endereço digitado ou o aplicativo oficial são mais seguros."),
        _q(["febraban_dicas"], tipo="completar", pergunta="A verificação em ___ etapas cria uma camada extra de proteção.",
           opcoes=["duas", "nenhuma", "mil", "cem"], correta=0,
           explicacao="A verificação em duas etapas dificulta o acesso de quem descobriu só a sua senha."),
        _q(["febraban_dicas"], tipo="escolha", pergunta="Onde você NÃO deve guardar suas senhas?",
           opcoes=["Em cadernos, arquivos, celular ou navegador", "Na sua memória", "Num gerenciador de senhas confiável", "Em lugar nenhum"], correta=0,
           explicacao="A recomendação é não guardar senhas em cadernos, arquivos, celular ou navegador."),
        _q(["febraban_semarc", "febraban_eng"], tipo="escolha", pergunta="Tânia recebeu uma ligação suspeita sobre uma compra. O que fazer?",
           opcoes=["Desligar e ligar para o número oficial do banco", "Passar os dados pedidos", "Esperar a ligação cair", "Dar o código de segurança"], correta=0,
           explicacao="Ligar de volta pelo número oficial confirma quem está do outro lado."),
    ]),
    "le_caiu": dict(aula="ab_r_caiu", exercicios=[
        _q(["bcb_med", "gov_pix"], tipo="escolha", pergunta="Se você caiu num golpe, qual é o primeiro passo?",
           opcoes=["Avisar o banco na hora, pelos canais oficiais", "Esperar uns dias", "Apagar as conversas", "Responder ao golpista"], correta=0,
           explicacao="Quanto antes o banco for avisado, maior a chance de bloquear e recuperar o valor."),
        _q(["gov_pix", "bcb_med"], tipo="vf", pergunta="Registrar um boletim de ocorrência faz parte do que se deve fazer depois de um golpe.", correta=True,
           explicacao="O boletim ajuda a formalizar o caso e costuma ser exigido para pedidos de devolução."),
        _q(["bcb_med"], tipo="escolha", pergunta="Para que serve o MED, o mecanismo do Banco Central ligado ao Pix?",
           opcoes=["Para tentar recuperar o dinheiro em caso de golpe, sem garantia total", "Um seguro que devolve tudo", "Uma chave Pix", "Um limite noturno"], correta=0,
           explicacao="O MED tenta recuperar o valor, mas a devolução depende do que ainda houver na conta do golpista."),
        _q(["gov_pix"], tipo="completar", pergunta="Depois de um golpe, é importante guardar as ___.",
           opcoes=["provas", "senhas", "chaves", "bolsas"], correta=0,
           explicacao="Conversas, comprovantes e dados de quem recebeu ajudam o banco e a polícia."),
        _q(["cvm_alertas", "gov_pix"], tipo="escolha", pergunta="Otávio percebeu o golpe minutos depois do Pix. Qual é a melhor atitude?",
           opcoes=["Ligar para o banco no mesmo instante e registrar o boletim", "Deixar para o dia seguinte", "Torcer para o dinheiro voltar sozinho", "Culpar-se e não fazer nada"], correta=0,
           explicacao="Agir rápido aumenta a chance de bloqueio. O erro pode acontecer com qualquer pessoa."),
    ]),
}
