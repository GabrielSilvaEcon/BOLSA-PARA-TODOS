"""Aprender para iniciantes · TRADING (lendo gráficos) — SÓ DADOS (mesmas regras de aprender_iniciante.py: um assunto por lição, sem conta,
fonte e data em cada pergunta). As figuras são desenhadas pelo app a partir do campo `grafico` (candles de EXEMPLO didático, nunca preço real).

Formato de `grafico`:
  tipo   "velas" (dados = [[abertura, máxima, mínima, fechamento], ...]) ou "linha" (dados = [preço, ...])
  linhas [{y, rotulo?, cor}]            linha horizontal (cor: suporte | resistencia | neutra)
  pontos [{i, y, rotulo, lado, cor?}]   marca num ponto (lado: esq | dir | acima | abaixo)
  legenda  texto curto sob a figura"""
from __future__ import annotations

V = "2026-12-05"

FONTES = {
    "b3_analise_tecnica": ("B3 (Bora Investir) — Glossário: análise técnica", "https://borainvestir.b3.com.br/glossario/analise-tecnica/"),
    "b3_vela": ("B3 (Bora Investir) — Glossário: candle", "https://borainvestir.b3.com.br/glossario/candle/"),
    "b3_suporte": ("B3 (Bora Investir) — Glossário: suporte", "https://borainvestir.b3.com.br/glossario/suporte/"),
    "b3_resistencia": ("B3 (Bora Investir) — Glossário: resistência", "https://borainvestir.b3.com.br/glossario/resistencia/"),
    "b3_lateralizacao": ("B3 (Bora Investir) — Glossário: lateralização", "https://borainvestir.b3.com.br/glossario/lateralizacao/"),
    "b3_breakout": ("B3 (Bora Investir) — Glossário: breakout (rompimento)", "https://borainvestir.b3.com.br/glossario/breakout/"),
    "bb_velas": ("Investalk (Banco do Brasil) — Como ler o gráfico de velas",
                 "https://investalk.bb.com.br/noticias/quero-aprender/como-ler-grafico-de-velas-candlesticks"),
    "rico_tendencia": ("Rico — Tendências no mercado de ações", "https://riconnect.rico.com.vc/analises/tendencias-investimento-bolsa/"),
}

NOVAS = ["lb_grafico_precos", "lb_candle", "lb_corpo_sombras", "lb_tendencia", "lb_lateralizacao", "lb_suporte", "lb_resistencia", "lb_rompimento"]


def _q(fonte, grafico=None, **kw):
    d = dict(kw, fonte=fonte, validado=V)
    if grafico:
        d["grafico"] = grafico
    return d


# ------------------------------------------------------------------------------------------------ figuras de exemplo (didáticas)
def _velas(fech, ab0, pav=0.4):
    """Candles de exemplo a partir dos fechamentos: cada abertura é o fechamento anterior; os pavios variam um pouco."""
    o, out = ab0, []
    for i, c in enumerate(fech):
        h = max(o, c) + pav * (1 + (i % 3) * 0.3)
        l = min(o, c) - pav * (1 + ((i + 1) % 3) * 0.3)
        out.append([round(o, 2), round(h, 2), round(l, 2), round(c, 2)])
        o = c
    return out


def _g(tipo, dados, legenda, linhas=None, pontos=None):
    return {"tipo": tipo, "dados": dados, "legenda": legenda, "linhas": linhas or [], "pontos": pontos or []}


_ALTA = [10, 11.5, 10.8, 12.4, 11.6, 13.3, 12.5, 14.2, 13.4, 15.1, 14.3, 16.0]
_BAIXA = [16, 14.5, 15.2, 13.6, 14.4, 12.8, 13.5, 11.9, 12.6, 11.0, 11.7, 10.2]
_LADO = [11, 12.6, 11.2, 12.8, 10.9, 12.5, 11.1, 12.7, 10.8, 12.4, 11.3, 12.6]
_SUPORTE = [13, 12, 11, 10.5, 11.6, 12.4, 11.0, 10.5, 11.8, 12.6, 11.2, 10.5, 12.0, 13.0]
_RESIST = [11, 12, 13, 13.6, 12.5, 11.7, 13.1, 13.6, 12.3, 11.5, 12.9, 13.6, 12.2, 11.2]
_ROMP_ALTA = [11, 12.6, 11.2, 12.8, 11.0, 12.7, 11.3, 13.6, 14.4, 15.0, 15.8]
_ROMP_BAIXA = [13, 11.6, 12.8, 11.2, 12.6, 11.4, 12.7, 9.6, 8.8, 8.2, 7.6]

G_LINHA_SOBE = _g("linha", [10, 10.4, 10.2, 11, 11.5, 11.3, 12.2, 12.8, 12.5, 13.4], "Exemplo didático, não é preço real: o preço ao longo do tempo.")
G_LINHA_DESCE = _g("linha", [13.4, 12.5, 12.8, 12.2, 11.3, 11.5, 11, 10.2, 10.4, 10], "Exemplo didático, não é preço real: o preço ao longo do tempo.")
G_LINHA_LADO = _g("linha", [11, 12, 11.2, 12.1, 11, 12.2, 11.1, 12, 11.2, 12], "Exemplo didático, não é preço real: o preço oscilando sem direção.")

G_CANDLE_ALTA = _g("velas", [[10, 13, 9, 12]], "Candle de alta: o preço fechou acima de onde abriu.",
                   pontos=[{"i": 0, "y": 10, "rotulo": "Abertura", "lado": "esq"}, {"i": 0, "y": 12, "rotulo": "Fechamento", "lado": "dir"},
                           {"i": 0, "y": 13, "rotulo": "Máxima", "lado": "dir"}, {"i": 0, "y": 9, "rotulo": "Mínima", "lado": "esq"}])
G_CANDLE_BAIXA = _g("velas", [[12, 13, 9, 10]], "Candle de baixa: o preço fechou abaixo de onde abriu.",
                    pontos=[{"i": 0, "y": 12, "rotulo": "Abertura", "lado": "esq"}, {"i": 0, "y": 10, "rotulo": "Fechamento", "lado": "dir"},
                            {"i": 0, "y": 13, "rotulo": "Máxima", "lado": "dir"}, {"i": 0, "y": 9, "rotulo": "Mínima", "lado": "esq"}])
Q_CANDLE_ALTA = _g("velas", [[10, 13, 9, 12]], "Exemplo didático, não é preço real.")
Q_CANDLE_BAIXA = _g("velas", [[12, 13, 9, 10]], "Exemplo didático, não é preço real.")
G_CORPO = _g("velas", [[10, 13, 9, 12]], "O corpo vai da abertura ao fechamento; as sombras vão até a máxima e a mínima.",
             pontos=[{"i": 0, "y": 11, "rotulo": "Corpo", "lado": "dir"}, {"i": 0, "y": 12.6, "rotulo": "Sombra superior", "lado": "esq"},
                     {"i": 0, "y": 9.5, "rotulo": "Sombra inferior", "lado": "dir"}])
Q_SOMBRA_INF = _g("velas", [[11.5, 12, 8, 12]], "Exemplo didático, não é preço real.")
Q_SOMBRA_SUP = _g("velas", [[9.5, 13, 9, 10]], "Exemplo didático, não é preço real.")

G_ALTA = _g("velas", _velas(_ALTA, 9.5), "Topos e fundos cada vez mais altos: tendência de alta.",
            pontos=[{"i": 1, "y": 12.0, "rotulo": "Topo", "lado": "acima"}, {"i": 5, "y": 13.9, "rotulo": "Topo", "lado": "acima"}, {"i": 9, "y": 15.7, "rotulo": "Topo", "lado": "acima"},
                    {"i": 2, "y": 10.2, "rotulo": "Fundo", "lado": "abaixo"}, {"i": 6, "y": 11.9, "rotulo": "Fundo", "lado": "abaixo"}, {"i": 10, "y": 13.7, "rotulo": "Fundo", "lado": "abaixo"}])
G_BAIXA = _g("velas", _velas(_BAIXA, 16.8), "Topos e fundos cada vez mais baixos: tendência de baixa.",
             pontos=[{"i": 0, "y": 17.1, "rotulo": "Topo", "lado": "acima"}, {"i": 4, "y": 15.1, "rotulo": "Topo", "lado": "acima"}, {"i": 8, "y": 13.4, "rotulo": "Topo", "lado": "acima"},
                     {"i": 3, "y": 13.0, "rotulo": "Fundo", "lado": "abaixo"}, {"i": 7, "y": 11.3, "rotulo": "Fundo", "lado": "abaixo"}, {"i": 11, "y": 9.6, "rotulo": "Fundo", "lado": "abaixo"}])
Q_ALTA = _g("velas", _velas(_ALTA, 9.5), "Exemplo didático, não é preço real.")
Q_BAIXA = _g("velas", _velas(_BAIXA, 16.8), "Exemplo didático, não é preço real.")
Q_LADO = _g("velas", _velas(_LADO, 11), "Exemplo didático, não é preço real.")
G_LADO = _g("velas", _velas(_LADO, 11), "Lateralização: o preço oscila entre um piso e um teto.",
            linhas=[{"y": 13.5, "rotulo": "Teto", "cor": "resistencia"}, {"y": 10.3, "rotulo": "Piso", "cor": "suporte"}])

G_SUPORTE = _g("velas", _velas(_SUPORTE, 13.4, 0.25), "O preço chegou várias vezes ao mesmo piso e voltou a subir: é um suporte.",
               linhas=[{"y": 10.0, "rotulo": "Suporte", "cor": "suporte"}])
Q_SUPORTE = _g("velas", _velas(_SUPORTE, 13.4, 0.25), "Exemplo didático, não é preço real.",
               linhas=[{"y": 10.0, "cor": "neutra"}])
G_RESIST = _g("velas", _velas(_RESIST, 10.5, 0.25), "O preço chegou várias vezes ao mesmo teto e voltou a cair: é uma resistência.",
              linhas=[{"y": 14.0, "rotulo": "Resistência", "cor": "resistencia"}])
Q_RESIST = _g("velas", _velas(_RESIST, 10.5, 0.25), "Exemplo didático, não é preço real.",
              linhas=[{"y": 14.0, "cor": "neutra"}])
Q_DUAS = _g("velas", _velas(_LADO, 11), "Exemplo didático, não é preço real.",
            linhas=[{"y": 13.5, "rotulo": "Linha A", "cor": "neutra"}, {"y": 10.3, "rotulo": "Linha B", "cor": "neutra"}])

G_ROMP_ALTA = _g("velas", _velas(_ROMP_ALTA, 10.5), "O preço passou da resistência para cima: rompimento de alta.",
                 linhas=[{"y": 13.3, "rotulo": "Resistência", "cor": "resistencia"}],
                 pontos=[{"i": 7, "y": 14.0, "rotulo": "Rompimento", "lado": "acima"}])
G_ROMP_BAIXA = _g("velas", _velas(_ROMP_BAIXA, 12.5), "O preço passou do suporte para baixo: rompimento de baixa.",
                  linhas=[{"y": 10.8, "rotulo": "Suporte", "cor": "suporte"}],
                  pontos=[{"i": 7, "y": 9.2, "rotulo": "Rompimento", "lado": "abaixo"}])
Q_ROMP_ALTA = _g("velas", _velas(_ROMP_ALTA, 10.5), "Exemplo didático, não é preço real.", linhas=[{"y": 13.3, "cor": "neutra"}])
Q_ROMP_BAIXA = _g("velas", _velas(_ROMP_BAIXA, 12.5), "Exemplo didático, não é preço real.", linhas=[{"y": 10.8, "cor": "neutra"}])

_A = dict(dificuldade="iniciante", relacionadas=[], assunto="analise_tecnica")

# ------------------------------------------------------------------------------------------------------------------------ aulas
AULAS = [
    dict(_A, id="ab_t_grafico", titulo="O gráfico de preços", min=3, fontes=["b3_analise_tecnica"], graficos=[G_LINHA_SOBE, G_LINHA_DESCE],
         iniciante="Um **gráfico de preços** conta a história do preço de um ativo: de um lado vai passando o **tempo**, do outro está o **preço**.\n\n"
                   "Olhando o desenho, dá para ver de relance se o preço **subiu**, **caiu** ou ficou **andando de lado**. A **análise técnica** é o jeito de "
                   "estudar esses desenhos: ela usa **dados históricos** de preços para tentar entender a direção do mercado.\n\n"
                   "Um aviso importante: a leitura do gráfico é uma **interpretação**, e pessoas diferentes podem ler o mesmo gráfico de jeitos diferentes. "
                   "Ele ajuda a entender o passado e **não garante** o que vai acontecer amanhã.\n\n"
                   "**Em uma frase:** o gráfico de preços mostra como o preço andou no tempo, e ler esse caminho ajuda, mas não adivinha o futuro."),
    dict(_A, id="ab_t_candle", titulo="O candle", min=3, fontes=["b3_vela"], graficos=[G_CANDLE_ALTA, G_CANDLE_BAIXA],
         iniciante="O **candle**, ou vela, é uma figura que resume o que o preço fez em **um período**: pode ser alguns minutos, uma hora, um dia ou uma semana.\n\n"
                   "Cada candle guarda **quatro preços**: o de **abertura** (onde o período começou), o de **fechamento** (onde terminou), a **máxima** e a **mínima**.\n\n"
                   "**Candle de alta:** o preço fechou **acima** de onde abriu. **Candle de baixa:** fechou **abaixo** de onde abriu. As cores mudam de uma plataforma "
                   "para outra: o mais comum é verde para alta e vermelho para baixa, mas confira sempre a legenda do gráfico que você usa.\n\n"
                   "**Em uma frase:** cada candle resume um período com quatro preços e mostra se ele terminou em alta ou em baixa."),
    dict(_A, id="ab_t_corpo", titulo="Corpo e sombras", min=3, fontes=["b3_vela", "bb_velas"], graficos=[G_CORPO],
         iniciante="O desenho do candle tem duas partes. O **corpo** é o retângulo: ele vai do preço de **abertura** ao de **fechamento**.\n\n"
                   "As **sombras**, também chamadas de **pavios**, são os tracinhos finos. A **sombra superior** sobe do corpo até a **máxima** do período, e a "
                   "**sombra inferior** desce do corpo até a **mínima**.\n\n"
                   "Uma sombra comprida mostra que o preço **foi longe** naquela direção durante o período, mas **não ficou lá** até o fechamento. "
                   "Quando a abertura ou o fechamento coincide com a máxima ou a mínima, o candle pode ficar **sem sombra** de um dos lados.\n\n"
                   "**Em uma frase:** o corpo mostra onde o período começou e terminou, e as sombras mostram até onde o preço foi."),
    dict(_A, id="ab_t_tendencia", titulo="Tendência de alta e de baixa", min=3, fontes=["b3_analise_tecnica", "rico_tendencia"], graficos=[G_ALTA, G_BAIXA],
         iniciante="O preço quase nunca anda em linha reta: ele sobe e desce em ondas. Cada ponto alto da onda é um **topo**, e cada ponto baixo é um **fundo**.\n\n"
                   "**Tendência de alta:** topos **e** fundos cada vez **mais altos**. **Tendência de baixa:** topos **e** fundos cada vez **mais baixos**.\n\n"
                   "Repare que, mesmo numa tendência de alta, existem quedas no caminho. O que define a tendência é a **direção geral**, e não cada dia isolado.\n\n"
                   "**Como identificar:** escolha o período do gráfico, marque os topos e os fundos que aparecem e compare cada um com o anterior. "
                   "Se estão subindo, a tendência é de alta; se estão descendo, é de baixa; se ficam mais ou menos no mesmo lugar, o preço está de lado.\n\n"
                   "**Em uma frase:** olhe os topos e os fundos: se sobem, a tendência é de alta; se descem, é de baixa."),
    dict(_A, id="ab_t_lateral", titulo="Lateralização", min=3, fontes=["b3_lateralizacao", "b3_analise_tecnica", "b3_vela"], graficos=[G_LADO],
         iniciante="Às vezes o preço **não sobe nem desce**: ele fica oscilando dentro de uma faixa horizontal. Isso se chama **lateralização**, ou consolidação.\n\n"
                   "Nessa faixa existem dois níveis: o **piso**, embaixo, e o **teto**, em cima. O preço vai e volta entre eles, e isso costuma refletir uma "
                   "**indecisão** do mercado, em vez de uma direção clara.\n\n"
                   "O **prazo** do gráfico também muda a leitura: cada candle pode ser de minutos, de um dia ou de uma semana. Por isso o mesmo ativo pode parecer "
                   "em alta num gráfico e de lado em outro.\n\n"
                   "**Em uma frase:** na lateralização o preço anda entre um piso e um teto, sem direção definida."),
    dict(_A, id="ab_t_suporte", titulo="Suporte", min=3, fontes=["b3_suporte", "b3_breakout"], graficos=[G_SUPORTE],
         iniciante="**Suporte** é um nível de preço em que os investidores estão **dispostos a comprar**. Por isso ele funciona como um **piso**, uma barreira contra as quedas.\n\n"
                   "No gráfico, você reconhece um suporte quando o preço **chega ao mesmo nível várias vezes e volta a subir**.\n\n"
                   "Mas suporte **não é garantia**: se muita gente passa a vender, o preço pode **romper** o suporte e cair abaixo dele. "
                   "Os analistas também discordam, às vezes, sobre onde exatamente ele está.\n\n"
                   "**Um exemplo do dia a dia:** pense no chão de um quarto. A bola pode quicar várias vezes, e o chão sempre a segura. "
                   "Mas se o chão ceder, ela cai mais fundo. Com o suporte é parecido: ele segura o preço enquanto houver compradores.\n\n"
                   "**Em uma frase:** suporte é o piso onde a queda costuma parar, e ele pode ser rompido."),
    dict(_A, id="ab_t_resistencia", titulo="Resistência", min=3, fontes=["b3_resistencia", "b3_lateralizacao"], graficos=[G_RESIST, G_LADO],
         iniciante="**Resistência** é um nível de preço que o ativo tem **dificuldade de ultrapassar**. Ela funciona como um **teto**.\n\n"
                   "No gráfico, você reconhece uma resistência quando o preço **chega ao mesmo nível várias vezes e volta a cair**.\n\n"
                   "Suporte e resistência andam juntos: quando o preço oscila de lado, o **suporte** é o piso e a **resistência** é o teto. "
                   "Como o suporte, a resistência **não é garantia** e também pode ser rompida.\n\n"
                   "**Um exemplo do dia a dia:** pense no teto de um quarto. A bola sobe, bate nele e volta. Quando o preço chega à resistência, "
                   "muita gente que comprou mais barato aproveita para vender, e isso trava a alta. Se o teto for rompido, o preço pode subir mais.\n\n"
                   "**Em uma frase:** resistência é o teto onde a alta costuma parar."),
    dict(_A, id="ab_t_rompimento", titulo="Rompimento", min=4, fontes=["b3_breakout"], graficos=[G_ROMP_ALTA, G_ROMP_BAIXA],
         iniciante="**Rompimento**, ou *breakout*, acontece quando o preço **passa de um suporte ou de uma resistência**.\n\n"
                   "**Rompimento de alta:** o preço ultrapassa a resistência, para cima. **Rompimento de baixa:** o preço fica abaixo do suporte. "
                   "Muita gente vê o rompimento como sinal de que a tendência pode continuar naquela direção.\n\n"
                   "Cuidado com o **falso rompimento**: o preço passa do nível por um instante e logo **volta** para a faixa anterior. "
                   "Para confirmar, os analistas olham o **volume** de negociação: um rompimento com pouco volume merece desconfiança.\n\n"
                   "**Em uma frase:** rompimento é o preço passando de um suporte ou de uma resistência, e é preciso confirmar para não cair num falso."),
]

# ------------------------------------------------------------------------------------------------------------------------ lições
LICOES = [
    dict(id="lb_grafico_precos", unidade="ub_trade", titulo="O gráfico de preços", icone="📈", aula="ab_t_grafico", exercicios=[
        _q(["b3_analise_tecnica"], G_LINHA_SOBE, tipo="escolha", pergunta="O que um gráfico de preços mostra?",
           opcoes=["Como o preço de um ativo andou ao longo do tempo", "Quanto a empresa lucrou no ano", "Quem comprou o ativo", "Quando a empresa paga dividendos"], correta=0,
           explicacao="O gráfico de preços desenha o caminho do preço no tempo. É isso que permite ver se ele subiu, caiu ou ficou de lado."),
        _q(["b3_analise_tecnica"], G_LINHA_DESCE, tipo="vf", pergunta="Neste gráfico, o preço caiu ao longo do período.", correta=True,
           explicacao="A linha começa no alto e termina embaixo: o preço foi caindo ao longo do tempo."),
        _q(["b3_analise_tecnica"], tipo="completar", pergunta="A análise técnica estuda os gráficos usando dados ___ de preços.",
           opcoes=["históricos", "secretos", "futuros garantidos", "inventados"], correta=0,
           explicacao="Ela parte do que o preço já fez para tentar entender a direção do mercado."),
        _q(["b3_analise_tecnica"], tipo="vf", pergunta="Um gráfico de preços garante qual será o preço amanhã.", correta=False,
           explicacao="O gráfico ajuda a entender o passado, e a leitura dele é uma interpretação. Garantia sobre o futuro ele não dá."),
        _q(["b3_analise_tecnica"], tipo="pares", pergunta="Ligue cada tendência ao que o gráfico mostra.",
           pares=[("Alta", "O preço subindo ao longo do tempo"), ("Baixa", "O preço caindo ao longo do tempo"), ("Lateral", "O preço oscilando numa faixa, sem direção")],
           explicacao="São as três direções possíveis do preço: para cima, para baixo ou de lado."),
    ]),
    dict(id="lb_candle", unidade="ub_trade", titulo="O candle", icone="🕯️", aula="ab_t_candle", exercicios=[
        _q(["b3_vela"], G_CANDLE_ALTA, tipo="escolha", pergunta="Quais preços um candle resume?",
           opcoes=["Abertura, fechamento, máxima e mínima do período", "Só o preço de ontem", "Só o volume negociado", "O lucro da empresa"], correta=0,
           explicacao="Cada candle resume um período com quatro preços: onde começou, onde terminou e até onde o preço foi, para cima e para baixo."),
        _q(["b3_vela"], Q_CANDLE_ALTA, tipo="escolha", pergunta="Neste candle, o preço fechou acima de onde abriu. Que tipo de candle é esse?",
           opcoes=["De alta", "De baixa", "Sem movimento", "Inválido"], correta=0,
           explicacao="Fechar acima da abertura é o que define o candle de alta. Muitas plataformas usam o verde para ele."),
        _q(["b3_vela"], Q_CANDLE_BAIXA, tipo="escolha", pergunta="Neste candle, o preço abriu acima de onde fechou. Que tipo de candle é esse?",
           opcoes=["De alta", "De baixa", "Sem movimento", "Inválido"], correta=1,
           explicacao="Fechar abaixo da abertura é o que define o candle de baixa. Muitas plataformas usam o vermelho para ele."),
        _q(["b3_vela"], tipo="vf", pergunta="Um candle pode representar minutos, horas, dias ou semanas.", correta=True,
           explicacao="O período de cada candle é escolhido por quem monta o gráfico. O desenho é o mesmo, só muda o intervalo de tempo."),
        _q(["b3_vela"], tipo="pares", pergunta="Ligue cada candle ao que ele mostra.",
           pares=[("Candle de alta", "O preço fechou acima da abertura"), ("Candle de baixa", "O preço fechou abaixo da abertura"),
                  ("Máxima", "O preço mais alto do período")],
           explicacao="Quem sabe ler a abertura, o fechamento e a máxima já entende o essencial de um candle."),
    ]),
    dict(id="lb_corpo_sombras", unidade="ub_trade", titulo="Corpo e sombras", icone="🔍", aula="ab_t_corpo", exercicios=[
        _q(["b3_vela"], G_CORPO, tipo="escolha", pergunta="Entre quais preços fica o corpo do candle?",
           opcoes=["Abertura e fechamento", "Máxima e mínima", "Compra e venda", "Ontem e hoje"], correta=0,
           explicacao="O corpo é o retângulo que vai da abertura ao fechamento. O que passa dele, para cima ou para baixo, são as sombras."),
        _q(["b3_vela"], Q_SOMBRA_SUP, tipo="escolha", pergunta="A sombra superior de um candle sobe do corpo até:",
           opcoes=["A máxima do período", "A mínima do período", "A abertura", "O volume"], correta=0,
           explicacao="A sombra superior marca o preço mais alto que foi atingido no período."),
        _q(["b3_vela"], Q_SOMBRA_INF, tipo="completar", pergunta="A sombra inferior de um candle desce do corpo até a ___ do período.",
           opcoes=["mínima", "máxima", "abertura", "média"], correta=0,
           explicacao="A sombra inferior marca o preço mais baixo que foi atingido no período."),
        _q(["b3_vela"], Q_SOMBRA_INF, tipo="vf",
           pergunta="Uma sombra inferior comprida mostra que o preço caiu bastante durante o período, mas voltou a subir antes do fechamento.", correta=True,
           explicacao="A sombra vai até a mínima, e o corpo está lá em cima: o preço foi longe para baixo e não ficou lá."),
        _q(["bb_velas"], tipo="vf", pergunta="Todo candle tem sombras dos dois lados.", correta=False,
           explicacao="Quando a abertura ou o fechamento coincide com a máxima ou a mínima, o candle fica sem sombra daquele lado."),
    ]),
    dict(id="lb_tendencia", unidade="ub_trade", titulo="Tendência de alta e de baixa", icone="📊", aula="ab_t_tendencia", exercicios=[
        _q(["rico_tendencia", "b3_analise_tecnica"], Q_ALTA, tipo="escolha", pergunta="Neste gráfico, os topos e os fundos estão cada vez mais altos. Qual é a tendência?",
           opcoes=["De alta", "De baixa", "Lateral", "Não existe tendência"], correta=0,
           explicacao="Topos e fundos mais altos formam uma tendência de alta, mesmo com algumas quedas no caminho."),
        _q(["rico_tendencia", "b3_analise_tecnica"], Q_BAIXA, tipo="escolha", pergunta="Neste gráfico, os topos e os fundos estão cada vez mais baixos. Qual é a tendência?",
           opcoes=["De alta", "De baixa", "Lateral", "Não existe tendência"], correta=1,
           explicacao="Topos e fundos mais baixos formam uma tendência de baixa."),
        _q(["rico_tendencia"], tipo="vf", pergunta="Uma tendência de alta é feita só de dias de alta, sem nenhuma queda no caminho.", correta=False,
           explicacao="Dentro de uma tendência de alta o preço também cai, mas cada fundo fica mais alto que o anterior."),
        _q(["rico_tendencia"], tipo="completar", pergunta="Na tendência de alta, cada fundo fica ___ que o anterior.",
           opcoes=["mais alto", "mais baixo", "igual", "invisível"], correta=0,
           explicacao="Fundos cada vez mais altos, junto com topos cada vez mais altos, são a marca da tendência de alta."),
        _q(["rico_tendencia", "b3_analise_tecnica"], tipo="ordenar", pergunta="Coloque na ordem os passos para identificar a tendência.",
           itens=["Olhar o gráfico do período escolhido", "Marcar os topos e os fundos", "Ver se eles sobem, descem ou ficam de lado"],
           explicacao="Primeiro o período, depois os topos e fundos, e só então a conclusão sobre a direção."),
    ]),
    dict(id="lb_lateralizacao", unidade="ub_trade", titulo="Lateralização", icone="↔️", aula="ab_t_lateral", exercicios=[
        _q(["b3_lateralizacao"], Q_LADO, tipo="escolha", pergunta="O preço oscila numa faixa horizontal, sem direção clara. Como isso se chama?",
           opcoes=["Lateralização", "Rompimento", "Tendência de alta", "Dividendo"], correta=0,
           explicacao="Quando o preço fica andando de lado dentro de uma faixa, o nome é lateralização, ou consolidação."),
        _q(["b3_lateralizacao"], G_LADO, tipo="vf", pergunta="Na lateralização, o preço oscila entre dois níveis: um piso e um teto.", correta=True,
           explicacao="O piso é o suporte e o teto é a resistência. O preço vai e volta entre eles, formando um canal horizontal."),
        _q(["b3_lateralizacao"], tipo="escolha", pergunta="A lateralização costuma refletir:",
           opcoes=["Indecisão do mercado", "Garantia de alta", "Fim da empresa", "Pagamento de dividendos"], correta=0,
           explicacao="Sem uma direção clara, compradores e vendedores estão em equilíbrio, e o preço fica no mesmo lugar."),
        _q(["b3_vela", "b3_analise_tecnica"], tipo="escolha", pergunta="Por que o mesmo ativo pode parecer em alta num gráfico e de lado em outro?",
           opcoes=["Porque cada gráfico usa um período diferente em cada candle", "Porque a bolsa muda os preços", "Porque o gráfico mente", "Porque depende da cor do candle"], correta=0,
           explicacao="Um candle de um dia e um candle de minutos mostram escalas diferentes da mesma história."),
        _q(["b3_lateralizacao", "b3_analise_tecnica"], tipo="pares", pergunta="Ligue cada situação ao seu nome.",
           pares=[("Topos e fundos mais altos", "Tendência de alta"), ("Topos e fundos mais baixos", "Tendência de baixa"), ("Preço entre um piso e um teto", "Lateralização")],
           explicacao="Reconhecer essas três situações é o primeiro passo para ler qualquer gráfico."),
    ]),
    dict(id="lb_suporte", unidade="ub_trade", titulo="Suporte", icone="🟩", aula="ab_t_suporte", exercicios=[
        _q(["b3_suporte"], Q_SUPORTE, tipo="escolha", pergunta="A linha marcada é um nível em que o preço parou de cair várias vezes. Como ela se chama?",
           opcoes=["Suporte", "Resistência", "Rompimento", "Dividendo"], correta=0,
           explicacao="Um nível em que a queda para e o preço volta a subir é um suporte."),
        _q(["b3_suporte"], tipo="escolha", pergunta="O suporte funciona como uma barreira contra:",
           opcoes=["As quedas do preço", "As altas do preço", "Os dividendos", "As taxas da corretora"], correta=0,
           explicacao="Ele é o piso: nesse nível os investidores estão dispostos a comprar, o que segura a queda."),
        _q(["b3_suporte"], tipo="completar", pergunta="No suporte, os investidores estão dispostos a ___.",
           opcoes=["comprar", "vender tudo", "fechar a corretora", "pagar imposto"], correta=0,
           explicacao="É a vontade de comprar nesse nível que costuma segurar o preço."),
        _q(["b3_suporte", "b3_lateralizacao"], G_LADO, tipo="vf", pergunta="Na faixa em que o preço oscila de lado, o suporte é o piso.", correta=True,
           explicacao="O piso do canal é o suporte, e o teto é a resistência."),
        _q(["b3_suporte", "b3_breakout"], tipo="vf", pergunta="Um suporte garante que o preço nunca vai cair abaixo dele.", correta=False,
           explicacao="O preço pode romper o suporte e continuar caindo. Por isso o suporte é uma referência, e não uma garantia."),
    ]),
    dict(id="lb_resistencia", unidade="ub_trade", titulo="Resistência", icone="🟥", aula="ab_t_resistencia", exercicios=[
        _q(["b3_resistencia"], Q_RESIST, tipo="escolha", pergunta="A linha marcada é um nível que o preço teve dificuldade de passar várias vezes. Como ela se chama?",
           opcoes=["Resistência", "Suporte", "Rompimento", "Dividendo"], correta=0,
           explicacao="Um nível em que a alta para e o preço volta a cair é uma resistência."),
        _q(["b3_resistencia", "b3_lateralizacao"], tipo="escolha", pergunta="Quando o preço oscila de lado, a resistência funciona como:",
           opcoes=["O teto do preço", "O piso do preço", "O dividendo", "O volume"], correta=0,
           explicacao="Na faixa lateral, a resistência é o teto e o suporte é o piso."),
        _q(["b3_resistencia"], tipo="completar", pergunta="Resistência é um nível de preço que o ativo tem ___ de ultrapassar.",
           opcoes=["dificuldade", "facilidade", "obrigação", "proibição"], correta=0,
           explicacao="É uma região em que a alta costuma travar."),
        _q(["b3_resistencia", "b3_lateralizacao"], Q_DUAS, tipo="escolha", pergunta="Neste gráfico, qual linha é a resistência?",
           opcoes=["A Linha A, a de cima", "A Linha B, a de baixo", "As duas", "Nenhuma delas"], correta=0,
           explicacao="A resistência é o teto, então fica em cima. A Linha B, embaixo, é o suporte."),
        _q(["b3_resistencia", "b3_suporte"], tipo="pares", pergunta="Ligue cada nível ao que ele representa.",
           pares=[("Suporte", "O piso: onde a queda costuma parar"), ("Resistência", "O teto: onde a alta costuma parar")],
           explicacao="Os dois níveis são referências para entender onde o preço costuma parar, e nenhum deles é garantia."),
    ]),
    dict(id="lb_rompimento", unidade="ub_trade", titulo="Rompimento", icone="💥", aula="ab_t_rompimento", exercicios=[
        _q(["b3_breakout"], Q_ROMP_ALTA, tipo="escolha", pergunta="Neste gráfico, o preço passou da linha de cima para cima. Como isso se chama?",
           opcoes=["Rompimento de alta", "Rompimento de baixa", "Lateralização", "Dividendo"], correta=0,
           explicacao="Ultrapassar uma resistência, para cima, é um rompimento de alta."),
        _q(["b3_breakout"], Q_ROMP_BAIXA, tipo="escolha", pergunta="Neste gráfico, o preço ficou abaixo da linha de baixo. Como isso se chama?",
           opcoes=["Rompimento de alta", "Rompimento de baixa", "Lateralização", "Dividendo"], correta=1,
           explicacao="Ficar abaixo de um suporte é um rompimento de baixa."),
        _q(["b3_breakout"], tipo="vf", pergunta="Todo rompimento é verdadeiro e o preço continua na mesma direção.", correta=False,
           explicacao="Existe o falso rompimento: o preço passa do nível por pouco tempo e volta para a faixa de antes."),
        _q(["b3_breakout"], tipo="escolha", pergunta="O que é um falso rompimento?",
           opcoes=["O preço passa do nível por pouco tempo e logo volta para a faixa anterior", "Um rompimento que paga dividendos", "Um erro do gráfico", "Um sinal que sempre se confirma"],
           correta=0, explicacao="Quem entra no primeiro movimento pode ser pego quando o preço volta. Por isso se espera uma confirmação."),
        _q(["b3_breakout"], tipo="completar", pergunta="Para confirmar um rompimento, os analistas olham o ___ de negociação.",
           opcoes=["volume", "nome", "endereço", "horário de almoço"], correta=0,
           explicacao="Um rompimento com volume baixo merece desconfiança: pode ser falso. O volume mostra a força por trás do movimento."),
    ]),
]

REESCRITAS: dict[str, dict] = {}
