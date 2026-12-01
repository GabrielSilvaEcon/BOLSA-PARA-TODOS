"""Reserva do Clã · motor de cálculo dos rendimentos (módulo PURO: sem banco, sem rede, sem relógio).

A Reserva do Clã é uma funcionalidade educacional do jogo: T$ virtuais, sem dinheiro real. Este módulo só calcula; quem lê o banco, grava o livro-razão e agenda o
fechamento é o serviço da Reserva. Tudo aqui é determinístico e reproduzível: mesma entrada, mesma saída, em qualquer ordem das contas.

FÓRMULAS (documentadas e testadas em test_clan_reserva_calculo.py)

1. Conversão da taxa anual efetiva para o período (NÃO é taxa anual ÷ 52):
       i_d = (1 + i_a) ^ (d / 365) − 1          d = dias do período (fracionários: segundos ÷ 86400)
2. Vigência: o período é cortado nos instantes em que a taxa mudou; cada trecho usa a taxa vigente nele. Uma semana já fechada nunca é recalculada.
   Sem nenhuma taxa vigente no início do período → erro (nunca se inventa taxa). Sem taxa nova → vale a última válida.
3. Rendimento de uma conta no período = Σ capital_k × i_d(k), somado por trecho k entre dois instantes consecutivos (depósito, resgate, saída, reinvestimento ou
   troca de taxa). O capital só muda por evento; o rendimento do período rende composto no fechamento, se for reinvestido (juros compostos semana a semana).
4. Rendimento total do clã no período: W = Σ das contas, arredondado UMA vez para centavos (meio-par).
5. Divisão (percentuais configuráveis; padrão 90/10):
       individual I = ⌊W × pct_individual⌋ , dividendos C = W − I
   · I é repartido proporcionalmente a (capital × tempo) de cada conta;
   · C é repartido em partes IGUAIS, ponderadas só pelo tempo de participação no período (o tamanho do depósito não conta).
6. Arredondamento: todos os valores pagos são inteiros em centavos, repartidos pelo método do MAIOR RESTO com desempate por id: a soma paga é EXATAMENTE W
   (nenhum centavo nasce ou some).
7b. Teto opcional de emissão total (`teto_total`, centavos): W = min(W, teto_total); a divisão 90/10 vale sobre o W já limitado.
7. Teto opcional por conta (`teto_pct_conta`): o rendimento de uma conta não passa de teto_pct_conta × (capital × tempo médio). Desligado por padrão.

Valores monetários são inteiros em CENTAVOS; taxas são frações (0,1475 = 14,75% a.a.). Tempos são segundos Unix (UTC).
"""
from __future__ import annotations

from decimal import ROUND_FLOOR, ROUND_HALF_EVEN, Decimal, getcontext

getcontext().prec = 50
DIA_S = Decimal(86400)
ANO_DIAS = Decimal(365)
CEM = Decimal(100)


class SemTaxa(ValueError):
    """Não há taxa vigente para o início do período: o sistema não inventa taxa."""


def D(x) -> Decimal:
    return x if isinstance(x, Decimal) else Decimal(str(x))


def selic_pct_para_fracao(pct) -> Decimal:
    """14,75 (% a.a., como o Banco Central publica) → 0,1475."""
    return D(pct) / CEM


def taxa_periodo(taxa_anual, dias) -> Decimal:
    """i_d = (1 + i_a)^(d/365) − 1. `dias` pode ser fracionário. d = 0 → 0."""
    d = D(dias)
    if d <= 0:
        return Decimal(0)
    return (1 + D(taxa_anual)) ** (d / ANO_DIAS) - 1


def taxa_vigente(taxas: list[dict], t: int | float) -> Decimal:
    """Taxa anual vigente no instante `t`: a última com `vigencia` <= t. `taxas` = [{"vigencia": segundos, "taxa_aa": fração}, ...]. Levanta SemTaxa se não houver."""
    atual = None
    for x in sorted(taxas, key=lambda r: r["vigencia"]):
        if x["vigencia"] <= t:
            atual = D(x["taxa_aa"])
        else:
            break
    if atual is None:
        raise SemTaxa("nenhuma taxa vigente no início do período")
    return atual


def _cortes(ini: int, fim: int, taxas: list[dict], eventos: list[tuple[int, int]]) -> list[int]:
    pts = {ini, fim}
    pts.update(t for t, _ in eventos if ini < t < fim)
    pts.update(x["vigencia"] for x in taxas if ini < x["vigencia"] < fim)
    return sorted(pts)


def _capital_em(eventos: list[tuple[int, int]], capital_inicial: int, t: int) -> int:
    """Capital da conta logo DEPOIS dos eventos até `t` (inclusive). `eventos` = [(instante, capital_depois_do_evento)]."""
    c = capital_inicial
    for ti, cap in sorted(eventos):
        if ti <= t:
            c = cap
        else:
            break
    return c


def rendimento_conta(conta: dict, ini: int, fim: int, taxas: list[dict]) -> dict:
    """Rendimento EXATO (Decimal, em centavos, sem arredondar) de uma conta no período [ini, fim).

    `conta`: {"capital_inicial": centavos no instante `ini` (ou 0), "eventos": [(t, capital_depois)], "entrada": t, "saida": t | None}.
    Devolve {"rendimento", "capital_tempo" (centavo·dia), "dias_participacao"}. A conta só rende e participa entre `entrada` e `saida`."""
    ev = [(int(t), int(c)) for t, c in conta.get("eventos") or []]
    entrada = int(conta.get("entrada", ini))
    saida = conta.get("saida")
    saida = fim if saida is None else int(saida)
    cap0 = int(conta.get("capital_inicial") or 0)
    rend, cap_tempo, dias_part = Decimal(0), Decimal(0), Decimal(0)
    pts = _cortes(ini, fim, taxas, ev + [(entrada, 0), (saida, 0)])
    for a, b in zip(pts, pts[1:]):
        a2, b2 = max(a, entrada), min(b, saida)
        if b2 <= a2:
            continue
        dias = D(b2 - a2) / DIA_S
        cap = _capital_em(ev, cap0, a2)
        if cap <= 0:
            continue
        rend += D(cap) * taxa_periodo(taxa_vigente(taxas, a2), dias)
        cap_tempo += D(cap) * dias
        dias_part += dias
    return {"rendimento": rend, "capital_tempo": cap_tempo, "dias_participacao": dias_part}


def maior_resto(total: int, pesos: dict[str, Decimal]) -> dict[str, int]:
    """Reparte `total` (centavos inteiros) proporcionalmente a `pesos` sem sobrar nem faltar centavo. Desempate do resto: menor id."""
    ids = sorted(pesos)
    soma = sum((pesos[i] for i in ids), Decimal(0))
    if total <= 0 or soma <= 0:
        return {i: 0 for i in ids}
    cotas = {i: D(total) * pesos[i] / soma for i in ids}
    base = {i: int(cotas[i].to_integral_value(rounding=ROUND_FLOOR)) for i in ids}
    falta = total - sum(base.values())
    ordem = sorted(ids, key=lambda i: (-(cotas[i] - base[i]), i))
    for i in ordem[:falta]:
        base[i] += 1
    return base


def fechar_periodo(contas: dict[str, dict], ini: int, fim: int, taxas: list[dict], pct_individual=90, teto_pct_conta=None, teto_total=None) -> dict:
    """Fecha um período (em geral a semana). `contas` = {id: conta} (ver `rendimento_conta`). Devolve, por conta, `individual` e `dividendo` em centavos inteiros,
    e a auditoria do fechamento (W, I, C, pesos, taxa por trecho). A soma de individual + dividendo de todas as contas é EXATAMENTE W."""
    if fim <= ini:
        raise ValueError("período inválido")
    por_conta = {cid: rendimento_conta(c, ini, fim, taxas) for cid, c in contas.items()}
    if teto_pct_conta is not None:                                         # teto opcional por conta (desligado por padrão)
        for r in por_conta.values():
            if r["dias_participacao"] > 0:
                cap_medio = r["capital_tempo"] / r["dias_participacao"]
                r["rendimento"] = min(r["rendimento"], D(teto_pct_conta) * cap_medio)
    W = int(sum((r["rendimento"] for r in por_conta.values()), Decimal(0)).to_integral_value(rounding=ROUND_HALF_EVEN))
    W_bruto = W
    if teto_total is not None:                                             # teto de emissão do clã no período (proteção contra inflação)
        W = min(W, max(0, int(teto_total)))
    I = int((D(W) * D(pct_individual) / CEM).to_integral_value(rounding=ROUND_FLOOR))
    C = W - I
    ind = maior_resto(I, {cid: r["capital_tempo"] for cid, r in por_conta.items()})
    div = maior_resto(C, {cid: r["dias_participacao"] for cid, r in por_conta.items()})
    saida = {cid: {"individual": ind[cid], "dividendo": div[cid]} for cid in por_conta}
    segmentos = _cortes(ini, fim, taxas, [])
    return {"contas": saida,
            "auditoria": {"W": W, "W_bruto": W_bruto, "individual_total": I, "dividendos_total": C, "pct_individual": str(pct_individual),
                          "trechos_de_taxa": [{"de": a, "ate": b, "taxa_aa": str(taxa_vigente(taxas, a))} for a, b in zip(segmentos, segmentos[1:])],
                          "pesos_individual": {cid: str(r["capital_tempo"]) for cid, r in por_conta.items()},
                          "pesos_dividendo": {cid: str(r["dias_participacao"]) for cid, r in por_conta.items()}}}
