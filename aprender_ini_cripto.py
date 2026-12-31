"""Aprender para iniciantes · CRIPTOMOEDAS ("Comece por aqui") — SÓ DADOS (mesmas regras de aprender_iniciante.py: um assunto por lição,
sem conta, fonte e data em cada pergunta; nada de preço, regra ou imposto variável apresentado como permanente).

Cuidados desta trilha: o assunto muda rápido, então só entra conceito estável. Fontes institucionais (B3, CVM, Senado) onde havia;
a explicação de chave privada e frase de recuperação vem de materiais de empresas do setor (Coinbase, Ledger), sem fonte oficial achada."""
from __future__ import annotations

V = "2026-12-06"

FONTES = {
    "b3_criptoativos": ("B3 (Bora Investir) — Glossário: criptoativos", "https://borainvestir.b3.com.br/glossario/criptoativos/"),
    "b3_defi": ("B3 (Bora Investir) — Glossário: DeFi", "https://borainvestir.b3.com.br/glossario/defi-decentralized-finance/"),
    "b3_stablecoins": ("B3 (Bora Investir) — Glossário: stablecoins", "https://borainvestir.b3.com.br/glossario/stablecoins/"),
    "senado_cripto": ("Senado Federal — criptoativos e moeda", "https://legis.senado.leg.br/escriba-servicosweb/reuniao/pdf/9350"),
    "blockstream_oferta": ("Blockstream — Por que a oferta de bitcoin é limitada",
                           "https://help.blockstream.com/education/economics/bitcoin-economics/why-is-the-bitcoin-supply-limited"),
    "cvm_alerta_cripto": ("gov.br/investidor (CVM) — Alerta sobre criptoativos (2018)",
                          "https://www.gov.br/investidor/pt-br/educacional/publicacoes-educacionais/alertas/alerta_cvm_criptoativos_10052018.pdf"),
    "cvm_cripto_forex": ("CVM — Criptoativos e Forex: riscos", "https://www.gov.br/cvm/pt-br/assuntos/protecao/mercado-forex"),
    "coinbase_custodia": ("Coinbase — Exchanges e carteiras autocustodiadas",
                          "https://help.coinbase.com/pt-br/coinbase/getting-started/crypto-education/exchanges-self-custody-wallets"),
    "ledger_carteira": ("Ledger Academy — O que é uma carteira de criptomoedas",
                        "https://www.ledger.com/pt-br/academy/basic-basics/2-how-to-own-crypto/what-is-a-crypto-wallet"),
}

NOVAS = ["lb_cr_o_que_sao", "lb_cr_blockchain", "lb_cr_bitcoin", "lb_cr_carteiras", "lb_cr_exchanges", "lb_cr_risco", "lb_cr_stablecoins", "lb_cr_golpes"]


def _q(fonte, **kw):
    return dict(kw, fonte=fonte, validado=V)


_A = dict(dificuldade="iniciante", relacionadas=[], assunto="fundamentos")

AULAS = [
    dict(_A, id="ab_c_o_que_sao", titulo="O que são criptomoedas", min=4, fontes=["b3_criptoativos", "senado_cripto"],
         iniciante="**Criptoativos**, também chamados de criptomoedas, são **representações digitais de valor** que usam **criptografia** (um código "
                   "que protege as informações) e funcionam em **redes descentralizadas**, ou seja, sem um único dono que controle tudo. Bitcoin e "
                   "Ethereum são os exemplos mais conhecidos.\n\n"
                   "**Não são o dinheiro que você conhece.** O real é emitido pelo Banco Central do Brasil e tem curso legal: todo mundo é obrigado a "
                   "aceitá-lo para pagar dívidas. Os criptoativos **não têm curso legal** e não são emitidos pelo Banco Central.\n\n"
                   "**Também não são um banco.** Não existe um gerente ou uma agência: as transações são registradas pela própria rede.\n\n"
                   "**Para que servem?** Há quem os use como investimento, para enviar valores pela internet ou em serviços novos da internet. "
                   "O valor, porém, **muda muito** e não é garantido por ninguém.\n\n"
                   "**Exemplo do dia a dia:** Júlia ouviu falar de bitcoin e acha que é uma \"moeda nova do governo\". Não é: ninguém é obrigado a aceitar "
                   "bitcoin como pagamento e o Banco Central não o emite.\n\n"
                   "**Em uma frase:** criptoativos são valores digitais que funcionam em rede e sem dono único, mas não são moeda oficial."),
    dict(_A, id="ab_c_blockchain", titulo="Blockchain: o livro de registros", min=4, fontes=["b3_criptoativos", "b3_defi"],
         iniciante="O **blockchain**, ou \"cadeia de blocos\", é a tecnologia por trás da maioria das criptomoedas. Pense nele como um **livro de "
                   "registros** em que ficam anotadas todas as transações da rede.\n\n"
                   "**Como funciona:**\n"
                   "- As transações são reunidas em **blocos**.\n"
                   "- Cada bloco é ligado ao anterior, formando uma **cadeia**, em ordem.\n"
                   "- Esse livro é **público**: qualquer pessoa pode consultá-lo.\n"
                   "- Como os blocos estão ligados, **alterar o passado é muito difícil**.\n\n"
                   "**O que isso traz:** transparência e dificuldade de adulteração. Ninguém precisa confiar em um banco para guardar o registro, "
                   "porque a própria rede o mantém.\n\n"
                   "**Mas atenção:** o fato de o registro ser difícil de alterar não significa que o **preço** é seguro, nem que a pessoa não pode "
                   "perder dinheiro por golpe ou erro. Uma transação enviada ao endereço errado normalmente **não pode ser desfeita**.\n\n"
                   "**Exemplo do dia a dia:** é como um caderno público e numerado, em que cada página cita a anterior. Se alguém tentar mudar "
                   "uma página antiga, todas as seguintes deixam de bater.\n\n"
                   "**Em uma frase:** blockchain é um livro público de transações em blocos ligados, difícil de adulterar."),
    dict(_A, id="ab_c_bitcoin", titulo="Bitcoin", min=4, fontes=["blockstream_oferta", "b3_criptoativos"],
         iniciante="O **Bitcoin** foi a primeira criptomoeda e continua sendo a mais conhecida. Foi apresentado em 2008, em um documento assinado por "
                   "**Satoshi Nakamoto**, um nome que é um **pseudônimo**: ninguém sabe ao certo quem é a pessoa, ou o grupo, por trás dele.\n\n"
                   "**O que o torna especial:**\n"
                   "- **Oferta limitada:** o código do Bitcoin define um **teto** para a quantidade de unidades que podem existir. Por isso muita gente "
                   "o compara a um bem escasso.\n"
                   "- **Rede aberta:** funciona sem um banco ou empresa central controlando.\n"
                   "- **Divisível:** dá para comprar uma fração pequena, não é preciso comprar um inteiro.\n\n"
                   "**Escassez não é garantia de valor:** o fato de a oferta ser limitada não impede que o preço **caia muito**. O preço depende de "
                   "quanta gente quer comprar e vender, a cada momento.\n\n"
                   "**Exemplo do dia a dia:** Pedro quer investir em bitcoin porque \"só existem poucas unidades\". Ele precisa lembrar que a "
                   "escassez ajuda a explicar o interesse, mas o preço pode subir e descer bastante.\n\n"
                   "**Em uma frase:** o Bitcoin foi a primeira criptomoeda, tem oferta limitada pelo código e preço que varia muito."),
    dict(_A, id="ab_c_carteiras", titulo="Carteiras e chaves", min=4, fontes=["coinbase_custodia", "ledger_carteira", "cvm_alerta_cripto"],
         iniciante="Para guardar criptomoedas, você usa uma **carteira**. Ela não guarda moedas \"dentro\" dela: guarda as **chaves** que "
                   "permitem movimentar o seu saldo, que fica registrado no blockchain.\n\n"
                   "**Chave privada:** é como a senha mestra do seu dinheiro. Quem tem a chave privada **controla** os valores.\n\n"
                   "**Frase de recuperação:** é uma sequência de palavras gerada quando a carteira é criada. Ela permite **restaurar** o acesso se você "
                   "perder o aparelho. Quem a tiver também consegue acessar tudo, então ela **nunca** deve ser compartilhada.\n\n"
                   "**Dois jeitos de guardar:**\n"
                   "- **Autocustódia:** você mesmo guarda as suas chaves. O controle é seu, e a responsabilidade também: se perder a frase de "
                   "recuperação, **não há quem recupere**.\n"
                   "- **Custódia por uma corretora:** a empresa guarda as chaves por você. É mais cômodo, mas você depende dela.\n\n"
                   "**Exemplo do dia a dia:** Camila guarda a frase de recuperação no papel, em um lugar seguro. Ela nunca a digita em sites nem a "
                   "fotografa, porque alguém com acesso à frase fica com tudo.\n\n"
                   "**Em uma frase:** quem tem as chaves controla as moedas, e a frase de recuperação deve ser guardada em segredo."),
    dict(_A, id="ab_c_exchanges", titulo="Corretoras de criptomoedas", min=4, fontes=["cvm_alerta_cripto", "cvm_cripto_forex", "coinbase_custodia"],
         iniciante="Para comprar e vender criptomoedas, a maioria das pessoas usa uma **corretora de criptoativos**, também chamada de **exchange**. "
                   "Ela funciona como o balcão em que compradores e vendedores se encontram.\n\n"
                   "**Cuidados antes de escolher uma:**\n"
                   "- **Existência real:** pesquise se a empresa é conhecida, se tem sede e quem responde por ela.\n"
                   "- **Segurança:** exchanges podem sofrer **ataques cibernéticos** e problemas operacionais, e isso pode atingir o saldo dos clientes.\n"
                   "- **Regras claras:** veja como funcionam as taxas, os saques e o atendimento.\n"
                   "- **Autorização:** desconfie de ofertas que prometem ganho certo, mesmo quando usam o nome de uma corretora conhecida.\n\n"
                   "**A CVM alerta** que os criptoativos trazem riscos para os investidores, como fraudes, falhas de custódia e volatilidade alta. "
                   "Mesmo quando a plataforma é séria, o dinheiro nela **não tem a proteção do FGC**, que vale para bancos e não para criptoativos.\n\n"
                   "**Exemplo do dia a dia:** Diego vai usar uma exchange e só deposita um valor que, se der problema, não faria falta. Ele também "
                   "ativa a verificação em duas etapas.\n\n"
                   "**Em uma frase:** a exchange é o balcão de compra e venda, e é preciso escolher bem e não deixar mais dinheiro do que se pode perder."),
    dict(_A, id="ab_c_risco", titulo="Volatilidade e risco", min=4, fontes=["cvm_cripto_forex", "cvm_alerta_cripto"],
         iniciante="Quem investe em criptomoedas precisa saber que o preço varia **muito mais** do que o da maioria dos investimentos. Essa "
                   "oscilação forte é chamada de **volatilidade**.\n\n"
                   "**Por que oscila tanto?** O preço depende de quem quer comprar e vender, de notícias, de decisões de governos e da confiança "
                   "do público. Não há uma empresa ou um lucro por trás que ajudem a medir o valor.\n\n"
                   "**O que a CVM diz:** os criptoativos têm alta volatilidade, e muitas ofertas podem não seguir as regras brasileiras e atrair "
                   "pessoas mal-intencionadas. Por isso, ela recomenda atenção e conhecimento antes de investir.\n\n"
                   "**Boas práticas para quem está começando:**\n"
                   "- Invista apenas o que você **pode perder** sem comprometer as contas do mês.\n"
                   "- **Não use** a reserva de emergência.\n"
                   "- **Não tome dinheiro emprestado** para comprar.\n"
                   "- Desconfie de qualquer promessa de lucro certo.\n\n"
                   "**Exemplo do dia a dia:** Fábio viu a moeda dobrar de preço em uma semana e quis colocar o salário inteiro. Como o preço também "
                   "pode cair rápido, o mais prudente é só investir um valor que ele possa perder.\n\n"
                   "**Em uma frase:** cripto é um investimento de risco alto, e só deve entrar dinheiro que se pode perder."),
    dict(_A, id="ab_c_stablecoins", titulo="Stablecoins", min=4, fontes=["b3_stablecoins"],
         iniciante="**Stablecoins** são criptoativos criados para manter um **valor estável**, ligado a algo de referência, em geral uma moeda como o "
                   "dólar. A ideia é ter as vantagens da rede cripto sem a oscilação forte das outras moedas.\n\n"
                   "**Como a estabilidade é buscada:**\n"
                   "- **Com reservas:** o emissor diz manter dinheiro ou ativos guardados que \"lastreiam\" cada unidade.\n"
                   "- **Com outras criptomoedas como garantia** ou por **regras de computador** que ajustam a oferta.\n\n"
                   "**Riscos:** a estabilidade **não é garantida**. Depende de o emissor realmente ter as reservas, de o mecanismo funcionar e da "
                   "segurança da tecnologia. Já houve stablecoins que perderam a ligação com o valor de referência.\n\n"
                   "**Também importa:** stablecoin não é conta de banco nem tem a proteção do FGC.\n\n"
                   "**Exemplo do dia a dia:** Clara usa uma stablecoin ligada ao dólar para enviar dinheiro a um parente fora do país. Ela escolhe "
                   "uma stablecoin conhecida e confere quem é o emissor, porque o principal risco está nele.\n\n"
                   "**Em uma frase:** stablecoin tenta ter valor estável, mas a estabilidade depende do emissor e do mecanismo."),
    dict(_A, id="ab_c_golpes", titulo="Evite golpes com criptomoedas", min=4, fontes=["cvm_cripto_forex", "cvm_alerta_cripto"],
         iniciante="Como o mercado de cripto é novo e difícil de entender, ele atrai muitos golpistas. A CVM alerta para ofertas que prometem "
                   "**rentabilidade extraordinária**.\n\n"
                   "**Golpes comuns:**\n"
                   "- **Lucro garantido:** \"robôs\" ou \"grupos de sinais\" que prometem ganho certo. Nenhum investimento em cripto garante lucro.\n"
                   "- **Pirâmide:** o ganho depende de trazer novas pessoas.\n"
                   "- **Falsa carteira ou site falso:** páginas que imitam as verdadeiras para roubar a sua senha ou a frase de recuperação.\n"
                   "- **Pedido da frase de recuperação:** nenhuma empresa séria pede essa frase, nem o suporte.\n"
                   "- **Falso suporte e falsos famosos:** mensagens de pessoas que dizem ser do atendimento ou de celebridades.\n\n"
                   "**Como se proteger:** nunca informe a frase de recuperação, confira o endereço do site antes de entrar, use a verificação em "
                   "duas etapas e desconfie de pressa e de promessas de ganho fácil.\n\n"
                   "**Exemplo do dia a dia:** Lia recebe uma mensagem do \"suporte\" pedindo as 12 palavras da carteira para \"liberar o saldo\". "
                   "Esse pedido é golpe: quem tem a frase fica com todo o dinheiro.\n\n"
                   "**Em uma frase:** nunca passe a frase de recuperação a ninguém e desconfie de ganho garantido."),
]

LICOES = [
    dict(id="lb_cr_o_que_sao", unidade="ub_cripto", titulo="O que são criptomoedas", icone="🪙", aula="ab_c_o_que_sao", exercicios=[
        _q(["b3_criptoativos"], tipo="escolha", pergunta="O que são criptoativos?",
           opcoes=["Representações digitais de valor que usam criptografia e redes descentralizadas", "Notas de dinheiro emitidas pelo governo", "Contas de poupança em bancos", "Ações de empresas da bolsa"], correta=0,
           explicacao="São valores digitais que funcionam em rede, sem um dono único, protegidos por criptografia."),
        _q(["senado_cripto", "b3_criptoativos"], tipo="vf", pergunta="As criptomoedas são o dinheiro oficial emitido pelo Banco Central.", correta=False,
           explicacao="Quem emite o real é o Banco Central. Os criptoativos não têm curso legal, e ninguém é obrigado a aceitá-los como pagamento."),
        _q(["b3_criptoativos"], tipo="completar", pergunta="Os criptoativos funcionam em redes ___, sem um único dono que controle tudo.",
           opcoes=["descentralizadas", "estatais", "secretas", "proibidas"], correta=0,
           explicacao="A ausência de um dono único é uma característica central dessas redes."),
        _q(["b3_criptoativos"], tipo="vf", pergunta="O valor de uma criptomoeda é garantido por um banco.", correta=False,
           explicacao="Nenhuma instituição garante o preço. O valor muda conforme a procura, e a pessoa pode perder dinheiro."),
        _q(["b3_criptoativos", "senado_cripto"], tipo="pares", pergunta="Ligue cada item à característica correta.",
           pares=[("Real", "Emitido pelo Banco Central, com curso legal"), ("Criptomoeda", "Valor digital em rede, sem curso legal")],
           explicacao="São coisas bem diferentes: uma é a moeda oficial do país, a outra é um ativo digital."),
    ]),
    dict(id="lb_cr_blockchain", unidade="ub_cripto", titulo="Blockchain", icone="⛓️", aula="ab_c_blockchain", exercicios=[
        _q(["b3_criptoativos"], tipo="escolha", pergunta="Qual é a melhor comparação para o blockchain?",
           opcoes=["Um livro público de registros em que cada bloco se liga ao anterior", "Um cofre de banco privado", "Um aplicativo de mensagens", "Uma conta corrente"], correta=0,
           explicacao="O blockchain guarda as transações em blocos ligados em sequência, consultáveis por qualquer pessoa."),
        _q(["b3_criptoativos"], tipo="vf", pergunta="Os blocos do blockchain ficam ligados em sequência, o que dificulta alterar o passado.", correta=True,
           explicacao="Como cada bloco depende do anterior, mudar um registro antigo exigiria mudar todos os seguintes."),
        _q(["b3_criptoativos"], tipo="completar", pergunta="Em um blockchain público, o registro das transações pode ser ___ por qualquer pessoa.",
           opcoes=["consultado", "apagado", "escondido", "vendido"], correta=0,
           explicacao="A transparência é uma das características do blockchain público."),
        _q(["b3_criptoativos", "b3_defi"], tipo="vf", pergunta="Se alguém enviar criptomoedas para o endereço errado, o banco devolve o valor.", correta=False,
           explicacao="Não existe um banco para desfazer: em geral a transação não pode ser revertida. Por isso é preciso conferir o endereço."),
        _q(["b3_criptoativos"], tipo="ordenar", pergunta="Coloque na ordem o que acontece com uma transação.",
           itens=["A pessoa envia a transação", "A transação é reunida em um bloco", "O bloco é ligado à cadeia", "A transação passa a constar no registro público"],
           explicacao="A transação só vale depois de entrar em um bloco e ser ligada à cadeia."),
    ]),
    dict(id="lb_cr_bitcoin", unidade="ub_cripto", titulo="Bitcoin", icone="₿", aula="ab_c_bitcoin", exercicios=[
        _q(["blockstream_oferta", "b3_criptoativos"], tipo="escolha", pergunta="O que é o Bitcoin?",
           opcoes=["A primeira e mais conhecida criptomoeda", "Uma moeda emitida pelo Banco Central", "Uma ação de uma empresa", "Um banco digital"], correta=0,
           explicacao="O Bitcoin foi a primeira criptomoeda e segue sendo a mais conhecida."),
        _q(["blockstream_oferta"], tipo="completar", pergunta="O nome Satoshi Nakamoto é um ___ e ninguém sabe ao certo quem está por trás dele.",
           opcoes=["pseudônimo", "banco", "endereço", "preço"], correta=0,
           explicacao="O criador do Bitcoin usa um pseudônimo. Sua identidade real nunca foi confirmada."),
        _q(["blockstream_oferta"], tipo="vf", pergunta="O código do Bitcoin define um teto para a quantidade de unidades que podem existir.", correta=True,
           explicacao="A oferta limitada está nas regras do protocolo. Por isso se fala em escassez."),
        _q(["blockstream_oferta"], tipo="vf", pergunta="Como a oferta é limitada, o preço do Bitcoin nunca cai.", correta=False,
           explicacao="Escassez não é garantia de valor. O preço depende de quem quer comprar e vender e pode cair bastante."),
        _q(["blockstream_oferta", "b3_criptoativos"], tipo="escolha", pergunta="Pedro quer comprar bitcoin porque \"só existem poucas unidades\". O que ele deve lembrar?",
           opcoes=["A escassez ajuda a explicar o interesse, mas o preço pode subir e descer bastante", "Que o preço só sobe", "Que o governo garante o valor", "Que não existe risco"], correta=0,
           explicacao="O interesse pode vir da escassez, mas o preço continua oscilando e não há garantia."),
    ]),
    dict(id="lb_cr_carteiras", unidade="ub_cripto", titulo="Carteiras e chaves", icone="👛", aula="ab_c_carteiras", exercicios=[
        _q(["ledger_carteira", "coinbase_custodia"], tipo="escolha", pergunta="O que uma carteira de criptomoedas guarda de fato?",
           opcoes=["As chaves que permitem movimentar o saldo", "Moedas físicas dentro do aparelho", "Uma cópia do seu documento", "O extrato do banco"], correta=0,
           explicacao="O saldo fica registrado no blockchain. A carteira guarda as chaves para movimentá-lo."),
        _q(["ledger_carteira", "coinbase_custodia"], tipo="pares", pergunta="Ligue cada termo da carteira ao seu significado.",
           pares=[("Chave privada", "A senha mestra que controla os valores"), ("Frase de recuperação", "Sequência de palavras que restaura o acesso"),
                  ("Autocustódia", "Você mesmo guarda as suas chaves"), ("Custódia pela corretora", "A empresa guarda as chaves por você")],
           explicacao="Quem tem a chave ou a frase controla o dinheiro. Por isso elas precisam ficar em segredo."),
        _q(["ledger_carteira"], tipo="vf", pergunta="É seguro compartilhar a frase de recuperação com o suporte para resolver um problema.", correta=False,
           explicacao="Quem tem a frase fica com todo o saldo. Nenhum suporte sério pede essa informação."),
        _q(["coinbase_custodia"], tipo="completar", pergunta="Na autocustódia, se você perder a frase de recuperação, ___ recuperar.",
           opcoes=["não há quem possa", "o banco consegue", "o governo consegue", "o suporte sempre consegue"], correta=0,
           explicacao="O controle e a responsabilidade são de quem guarda as chaves. Sem elas, o acesso se perde."),
        _q(["coinbase_custodia", "cvm_alerta_cripto"], tipo="escolha", pergunta="Camila guarda a frase de recuperação. Qual é o cuidado mais adequado?",
           opcoes=["Guardar no papel, em lugar seguro, e nunca digitar em sites", "Tirar uma foto e enviar a amigos", "Salvar em um site de notas aberto", "Mandar por mensagem para o suporte"], correta=0,
           explicacao="A frase deve ficar offline e em segredo. Fotos e sites podem ser acessados por outras pessoas."),
    ]),
    dict(id="lb_cr_exchanges", unidade="ub_cripto", titulo="Corretoras de criptomoedas", icone="🏪", aula="ab_c_exchanges", exercicios=[
        _q(["cvm_alerta_cripto"], tipo="escolha", pergunta="O que é uma exchange de criptoativos?",
           opcoes=["Uma plataforma em que se compram e vendem criptomoedas", "Um banco do governo", "Um tipo de carteira de papel", "Um programa de milhas"], correta=0,
           explicacao="A exchange funciona como o balcão em que compradores e vendedores de criptoativos se encontram."),
        _q(["cvm_alerta_cripto", "cvm_cripto_forex"], tipo="vf", pergunta="Uma exchange pode sofrer ataques cibernéticos e falhas, o que pode afetar o saldo dos clientes.", correta=True,
           explicacao="Os riscos operacionais e de segurança existem mesmo em plataformas conhecidas. Por isso não se deve deixar mais do que se pode perder."),
        _q(["cvm_alerta_cripto"], tipo="vf", pergunta="O dinheiro em criptoativos está protegido pelo FGC, como em um CDB.", correta=False,
           explicacao="O FGC protege depósitos e aplicações em instituições financeiras associadas, não os criptoativos."),
        _q(["cvm_cripto_forex"], tipo="completar", pergunta="Desconfie de plataformas que prometem lucro ___.",
           opcoes=["garantido", "variável", "incerto", "possível"], correta=0,
           explicacao="Investimento em cripto não garante lucro. Promessa de ganho certo é sinal de alerta."),
        _q(["coinbase_custodia", "cvm_alerta_cripto"], tipo="escolha", pergunta="Diego vai começar a usar uma exchange. O que é mais prudente?",
           opcoes=["Depositar só um valor que possa perder e ativar a verificação em duas etapas", "Depositar todas as economias", "Compartilhar a senha com um amigo", "Aceitar convites de desconhecidos"], correta=0,
           explicacao="Limitar o valor e reforçar a segurança diminui o dano se algo der errado."),
    ]),
    dict(id="lb_cr_risco", unidade="ub_cripto", titulo="Volatilidade e risco", icone="🎢", aula="ab_c_risco", exercicios=[
        _q(["cvm_cripto_forex"], tipo="escolha", pergunta="O que é volatilidade?",
           opcoes=["A oscilação forte e rápida do preço", "Um imposto sobre ganhos", "Uma taxa de corretagem", "Um tipo de carteira"], correta=0,
           explicacao="Quanto mais o preço sobe e desce, mais volátil é o ativo. Cripto é conhecido por isso."),
        _q(["cvm_cripto_forex", "cvm_alerta_cripto"], tipo="vf", pergunta="A CVM aponta alta volatilidade e a presença de pessoas mal-intencionadas entre os riscos dos criptoativos.", correta=True,
           explicacao="A CVM alerta para esses riscos para que o investidor conheça o mercado antes de aplicar."),
        _q(["cvm_cripto_forex"], tipo="completar", pergunta="Em cripto, invista apenas dinheiro que você ___ perder.",
           opcoes=["pode", "não pode", "nunca", "deve"], correta=0,
           explicacao="Como o risco é alto, só deve entrar o valor cuja perda não compromete o seu orçamento."),
        _q(["cvm_cripto_forex"], tipo="vf", pergunta="A reserva de emergência é um bom dinheiro para investir em criptomoedas.", correta=False,
           explicacao="A reserva precisa de segurança e disponibilidade imediata, o oposto de um ativo que oscila muito."),
        _q(["cvm_cripto_forex", "cvm_alerta_cripto"], tipo="escolha", pergunta="Fábio viu uma moeda dobrar de preço em uma semana e quer colocar o salário todo. O que é mais prudente?",
           opcoes=["Investir só um valor que ele possa perder, sabendo que o preço também pode cair rápido", "Colocar tudo, porque vai subir", "Pedir dinheiro emprestado para aumentar o valor", "Usar o dinheiro das contas do mês"], correta=0,
           explicacao="Uma alta rápida não garante outra. O preço pode cair com a mesma velocidade, e por isso só entra dinheiro que pode ser perdido."),
    ]),
    dict(id="lb_cr_stablecoins", unidade="ub_cripto", titulo="Stablecoins", icone="💵", aula="ab_c_stablecoins", exercicios=[
        _q(["b3_stablecoins"], tipo="escolha", pergunta="O que é uma stablecoin?",
           opcoes=["Um criptoativo criado para manter um valor estável, ligado a uma referência", "Uma criptomoeda que sempre dobra de preço", "Uma moeda emitida pelo Banco Central", "Uma ação de uma empresa"], correta=0,
           explicacao="Ela busca ficar estável em relação a algo de referência, em geral uma moeda como o dólar."),
        _q(["b3_stablecoins"], tipo="vf", pergunta="A estabilidade de uma stablecoin é garantida por lei.", correta=False,
           explicacao="Ela depende de o emissor ter as reservas e de o mecanismo funcionar. Já houve casos de perda da ligação com o valor de referência."),
        _q(["b3_stablecoins"], tipo="completar", pergunta="O principal risco de uma stablecoin está no ___ dela.",
           opcoes=["emissor", "nome", "símbolo", "gráfico"], correta=0,
           explicacao="Se o emissor não tiver as reservas, a promessa de estabilidade pode falhar."),
        _q(["b3_stablecoins"], tipo="vf", pergunta="Stablecoin é uma conta de banco e tem a proteção do FGC.", correta=False,
           explicacao="Stablecoin é um criptoativo e não tem a proteção do FGC."),
        _q(["b3_stablecoins"], tipo="pares", pergunta="Ligue cada forma de buscar estabilidade ao seu jeito de funcionar.",
           pares=[("Com reservas", "O emissor guarda dinheiro ou ativos que sustentam cada unidade"), ("Com outras criptomoedas", "Outras moedas servem de garantia"),
                  ("Por regras de computador", "Um sistema ajusta a oferta para manter o valor")],
           explicacao="São jeitos diferentes, e cada um tem riscos próprios. Conhecer o mecanismo ajuda a avaliar a confiança."),
    ]),
    dict(id="lb_cr_golpes", unidade="ub_cripto", titulo="Evite golpes com criptomoedas", icone="🛡️", aula="ab_c_golpes", exercicios=[
        _q(["cvm_cripto_forex"], tipo="escolha", pergunta="Qual destes é um sinal de golpe com criptomoedas?",
           opcoes=["Promessa de lucro garantido", "Aviso claro sobre os riscos", "Empresa com contato oficial confirmado", "Regras escritas e claras"], correta=0,
           explicacao="Nenhum investimento em cripto garante lucro. A promessa de ganho certo é o sinal mais comum."),
        _q(["ledger_carteira", "cvm_alerta_cripto"], tipo="vf", pergunta="Uma empresa séria pode pedir a sua frase de recuperação para liberar o saldo.", correta=False,
           explicacao="Quem tem a frase controla todo o dinheiro. Esse pedido é típico de golpe."),
        _q(["cvm_cripto_forex"], tipo="completar", pergunta="Uma estrutura em que o ganho depende de trazer novas pessoas é chamada de ___.",
           opcoes=["pirâmide", "carteira", "blockchain", "stablecoin"], correta=0,
           explicacao="A pirâmide só dá ganho a quem entra primeiro e quebra quando faltam novos participantes."),
        _q(["cvm_cripto_forex", "ledger_carteira"], tipo="escolha", pergunta="Lia recebe uma mensagem do \"suporte\" pedindo as palavras da carteira para \"liberar o saldo\". O que fazer?",
           opcoes=["Não informar nada e procurar o canal oficial da empresa", "Enviar as palavras rapidamente", "Enviar só metade das palavras", "Passar o pedido adiante"], correta=0,
           explicacao="Esse pedido é golpe. Procure sempre o canal oficial e nunca dê a frase de recuperação a ninguém."),
        _q(["cvm_cripto_forex", "ledger_carteira"], tipo="pares", pergunta="Ligue cada cuidado ao motivo de fazê-lo.",
           pares=[("Conferir o endereço do site", "Sites falsos imitam os verdadeiros"), ("Ativar verificação em duas etapas", "Protege a conta mesmo se a senha vazar"),
                  ("Desconfiar de pressa", "Golpistas não querem que você pense"), ("Guardar a frase em segredo", "Quem a tem controla o dinheiro")],
           explicacao="Esses quatro cuidados protegem contra a maioria dos golpes do setor."),
    ]),
]

REESCRITAS: dict[str, dict] = {}
