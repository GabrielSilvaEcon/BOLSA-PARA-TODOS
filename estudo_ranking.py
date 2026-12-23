"""Ranking de estudo (aba Ranking → Estudo). Lógica pura.

Regras pedidas: só a PRIMEIRA conclusão de cada lição pontua (refazer não pontua; revisão, simulado e nivelamento também não),
e o placar é da semana (segunda a domingo, horário de Brasília): zera toda segunda. Cada conta grava só o próprio documento
`estudo_semana` = {semana, pts}. O XP do jogo não muda: este placar é à parte."""
from __future__ import annotations

from datetime import date

CHAVE = "estudo_semana"
PTS_LICAO = 10
PTS_PERFEITA = 5            # acertou tudo de primeira
PTS_MAX = 100_000           # teto de sanidade


def semana_id(d: date) -> str:
    ano, sem, _ = d.isocalendar()
    return f"{ano}-W{sem:02d}"


def pontos(primeira_vez: bool, perfeita: bool) -> int:
    return (PTS_LICAO + (PTS_PERFEITA if perfeita else 0)) if primeira_vez else 0


def pts_da_semana(doc, semana: str) -> int:
    d = doc if isinstance(doc, dict) else {}
    if d.get("semana") != semana:
        return 0
    try:
        return max(0, min(PTS_MAX, int(d.get("pts") or 0)))
    except (TypeError, ValueError):
        return 0


def pts_do_dia(doc, dia: str) -> int:
    d = doc if isinstance(doc, dict) else {}
    if d.get("dia") != dia:
        return 0
    try:
        return max(0, min(PTS_MAX, int(d.get("pts_dia") or 0)))
    except (TypeError, ValueError):
        return 0


def pts_da_temporada(doc, temp: str) -> int:
    d = doc if isinstance(doc, dict) else {}
    if d.get("temp") != temp:
        return 0
    try:
        return max(0, min(PTS_MAX, int(d.get("pts_temp") or 0)))
    except (TypeError, ValueError):
        return 0


def somar(doc, semana: str, pts: int, dia: str = "") -> dict:
    novo = {"semana": semana, "pts": min(PTS_MAX, pts_da_semana(doc, semana) + max(0, int(pts)))}
    if dia:                                           # pontos de hoje ("+N hoje" do Ranking) e da temporada (o mês, no Relatório do Trader)
        temp = dia[:7]
        novo.update(dia=dia, pts_dia=min(PTS_MAX, pts_do_dia(doc, dia) + max(0, int(pts))),
                    temp=temp, pts_temp=min(PTS_MAX, pts_da_temporada(doc, temp) + max(0, int(pts))))
    return novo
