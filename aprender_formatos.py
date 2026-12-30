"""Formatos de pergunta das trilhas novas do Aprender, escritos em uma linha cada. Só monta dicionários (sem banco e sem tela).

Dois formatos aproveitam tipos que o app antigo já sabe desenhar, para ninguém ficar preso numa pergunta sem atualizar:
- montar a frase (banco de palavras): é um "ordenar" com `banco`: as palavras não podem se repetir na mesma frase;
- tocar no gráfico: é uma "escolha" com `tocar`: as alternativas A, B, C… são os `pontos` da figura, na mesma ordem."""
from __future__ import annotations


def E(p, op, c, x): return dict(tipo="escolha", pergunta=p, opcoes=op.split("|"), correta=c, explicacao=x)
def C(p, op, c, x): return dict(tipo="completar", pergunta=p, opcoes=op.split("|"), correta=c, explicacao=x)
def V(p, c, x): return dict(tipo="vf", pergunta=p, correta=c, explicacao=x)
def M(p, op, c, x): return dict(tipo="multipla", pergunta=p, opcoes=op.split("|"), correta=c, explicacao=x)
def O(p, it, x): return dict(tipo="ordenar", pergunta=p, itens=it.split("|"), explicacao=x)
def P(p, pr, x): return dict(tipo="pares", pergunta=p, pares=[tuple(y.split("=")) for y in pr.split("|")], explicacao=x)


def W(p, frase, x):
    """Montar a frase: `|` separa os blocos."""
    return dict(tipo="ordenar", banco=True, pergunta=p, itens=frase.split("|"), explicacao=x)


def T(p, g, c, x):
    """Tocar no ponto certo do gráfico."""
    return dict(tipo="escolha", tocar=True, pergunta=p, grafico=g, opcoes=[q["rotulo"] for q in g["pontos"]], correta=c, explicacao=x)


def G(dados, legenda, pontos=(), dados2=None, nomes=None):
    """Figura de linha. pontos = [(índice, y, lado), ...] viram A, B, C…; dados2 é a segunda linha e nomes, o nome das duas."""
    g = {"tipo": "linha", "dados": list(dados), "legenda": legenda, "linhas": [],
         "pontos": [{"i": i, "y": y, "rotulo": "ABCDEF"[n], "lado": lado} for n, (i, y, lado) in enumerate(pontos)]}
    if dados2:
        g.update(dados2=list(dados2), nomes=list(nomes))
    return g
