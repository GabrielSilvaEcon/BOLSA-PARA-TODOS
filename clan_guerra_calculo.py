"""Guerras de Clãs · cálculo PURO (sem banco, sem relógio, sem rede): calendário, pontuação por gráfico, placar, desempate, resultado, divisões.

PONTUAÇÃO POR GRÁFICO (documentada; tudo configurável em `clan_guerra`, ver CONFIG_PADRAO)
  1. Principal: LUCRO LÍQUIDO em T$ da partida (já com taxas; calculado pelo motor do jogo no servidor). 1 ponto = T$ 1 líquido.
  2. Bônus de qualidade (nunca decide sozinho): limitado a `bonus_cap_pct`% do capital do gráfico (padrão 5%) e SÓ somado se o lucro líquido do gráfico for ≥ `bonus_piso`
     (padrão 0: gráfico no prejuízo não ganha bônus). Bônus = cap × (w_ret·R + w_ops·O + w_apr·A + w_cons·C), com cada componente em [0,1]:
       R retorno ........ clip(retorno% / ret_ref_pct, 0, 1)
       O operações ..... min(1, nº de operações / ops_alvo)                      (estimula operar, mas satura cedo: não adianta "girar")
       A aproveitamento  (operações lucrativas / operações), exige ≥ 2 operações para contar (senão 0)
       C consistência .. 1 − min(1, drawdown máx. / (dd_ref_pct% do capital))     (curva de resultado sem tombos)
  3. Gráfico não jogado, expirado ou desistido vale 0 (e conta como "não jogado" na participação). Não existe vitória automática por ausência.
PLACAR DO CLÃ: soma dos pontos de todos os gráficos jogados. Resultado só vale se AMBOS os clãs jogaram ≥ `min_participacao_pct`% dos gráficos esperados;
  senão a guerra é ANULADA (sem vencedor, sem T$, sem pontos), para ninguém ganhar por ausência nem lucrar derrotando quem não apareceu.
DESEMPATE (nesta ordem): 1) maior lucro líquido total em T$; 2) menor drawdown médio; 3) mais operações lucrativas; 4) empate oficial.
"""
from __future__ import annotations

from datetime import datetime, timedelta, timezone

BRT = timezone(timedelta(hours=-3))

CONFIG_PADRAO = {
    "corrida": "rapida",                     # duração dos gráficos (trader_battle.CORRIDAS)
    "capital_partida": 5_000_00,             # centavos de T$ do capital IGUAL para todos (virtual: não sai nem entra na Carteira)
    "graficos_por_jogador": 5,
    "domingo_top": {"5": 2, "10": 3, "20": 5},
    "bonus_cap_pct": 5.0, "bonus_piso": 0.0,
    "pesos": {"ret": 0.30, "ops": 0.20, "apr": 0.30, "cons": 0.20},
    "ret_ref_pct": 3.0, "ops_alvo": 3, "dd_ref_pct": 3.0,
    "margem_fim_s": 30,                      # folga no fim da janela: não se inicia gráfico que não caiba (duração do gráfico + margem)
    "min_participacao_pct": 60.0,            # por clã, sobre os gráficos esperados
    "min_partidas_jogador": 3,               # para o jogador receber recompensa em T$
    "fecha_escalacao": {"dia": 4, "hora": 20},   # sexta (weekday 4) 20h Brasília
    "nova_conta_dias": 7,                    # só entra na escalação quem tem 7+ dias no clã (anti "conta de ocasião")
    "pontos_permanentes": {"vitoria": 30, "empate": 15, "derrota": 10},     # progressão do clã (nível); nunca altera a Reserva
    "pontos_temporada": {"vitoria": 3, "empate": 1, "derrota": 0},
    "divisoes": [["Bronze", 0], ["Prata", 6], ["Ouro", 15], ["Platina", 30], ["Diamante", 60]],
    "recompensa_vitoria": 15_000, "recompensa_empate": 10_000, "recompensa_derrota": 5_000,     # centavos de T$ POR JOGADOR elegível
    "orcamento_semanal": 0,                  # teto de T$ emitido por semana em TODAS as guerras (centavos). INICIAL = 0: pontos, troféus, níveis e temporadas valem, nenhum T$ é emitido
    "teto_jogador_semana": 20_000,           # teto de T$ por jogador por semana
    "cooldown_mesmo_par_dias": 30, "max_guerras_mesmo_par": 2,
    "outlier_pct": 40.0,                     # resultado de um gráfico acima disso (% do capital) vai para revisão
    "espelho_pct": 60.0,                     # % de pares de gráficos "espelhados" (um ganha o que o outro perde) que indica combinação
}


# ------------------------------------------------------------------ calendário (Brasília)
def _brt(d: datetime) -> datetime:
    return d.astimezone(BRT)


def semana_alvo(agora: datetime, cfg: dict | None = None) -> dict | None:
    """Janela da PRÓXIMA guerra para quem desafia/aceita agora, ou None se a escalação já fechou. A guerra roda de sábado 00:00 a segunda 00:00 (48 h)."""
    c = (cfg or CONFIG_PADRAO)["fecha_escalacao"]
    b = _brt(agora)
    seg_ = (b - timedelta(days=b.weekday())).replace(hour=0, minute=0, second=0, microsecond=0)
    fecha = seg_ + timedelta(days=c["dia"], hours=c["hora"])
    if b >= fecha:
        return None
    sab = seg_ + timedelta(days=5)
    return {"fecha_escalacao": fecha.astimezone(timezone.utc), "sabado": sab.astimezone(timezone.utc), "domingo": (sab + timedelta(days=1)).astimezone(timezone.utc),
            "fim": (sab + timedelta(days=2)).astimezone(timezone.utc), "semana": f"{sab.isocalendar()[0]}-W{sab.isocalendar()[1]:02d}"}


def fase_no_tempo(janela: dict, agora: datetime) -> str:
    """Em que ponto do calendário a guerra deveria estar: escalacao | sabado | domingo | apurando."""
    if agora < janela["fecha_escalacao"]:
        return "escalacao"
    if agora < janela["sabado"]:
        return "pre"                                  # escalação fechada, esperando sábado
    if agora < janela["domingo"]:
        return "sabado"
    if agora < janela["fim"]:
        return "domingo"
    return "apurando"


def temporada_de(d: datetime) -> str:
    b = _brt(d)
    return f"{b.year}-{b.month:02d}"


# ------------------------------------------------------------------ pontuação de um gráfico
def drawdown_max(pnls: list[float]) -> float:
    """Maior queda (em T$, positiva) da curva de resultado acumulado, que começa em 0."""
    pico = acum = pior = 0.0
    for x in pnls:
        acum += x
        pico = max(pico, acum)
        pior = max(pior, pico - acum)
    return round(pior, 2)


def pontuar_grafico(fin: dict | None, capital: float, cfg: dict | None = None) -> dict:
    """`fin` = resultado financeiro do MOTOR do jogo ({pnl, n_ops, ops:[{pnl,...}]}). Devolve a pontuação e as métricas, tudo recalculável."""
    c = {**CONFIG_PADRAO, **(cfg or {})}
    if not fin or capital <= 0:
        return {"jogado": False, "liquido": 0.0, "bonus": 0.0, "total": 0.0, "n_ops": 0, "ops_lucrativas": 0, "drawdown": 0.0, "retorno_pct": 0.0, "aproveitamento": 0.0}
    pnl = round(float(fin.get("pnl") or 0.0), 2)
    ops = [round(float(o.get("pnl") or 0.0), 2) for o in (fin.get("ops") or [])]
    n = int(fin.get("n_ops") or len(ops))
    gan = sum(1 for x in ops if x > 0)
    dd = drawdown_max(ops)
    ret = pnl / capital * 100
    apr = gan / n if n >= 2 else 0.0
    R = max(0.0, min(1.0, ret / c["ret_ref_pct"]))
    O = min(1.0, n / c["ops_alvo"]) if c["ops_alvo"] > 0 else 0.0
    C = 1.0 - min(1.0, (dd / capital * 100) / c["dd_ref_pct"]) if n >= 1 else 0.0
    w = c["pesos"]
    qual = w["ret"] * R + w["ops"] * O + w["apr"] * apr + w["cons"] * C
    bonus = round(capital * c["bonus_cap_pct"] / 100 * max(0.0, min(1.0, qual)), 2) if pnl >= c["bonus_piso"] and n >= 1 else 0.0
    return {"jogado": True, "liquido": pnl, "bonus": bonus, "total": round(pnl + bonus, 2), "n_ops": n, "ops_lucrativas": gan, "drawdown": dd,
            "retorno_pct": round(ret, 3), "aproveitamento": round(apr, 3), "componentes": {"R": round(R, 3), "O": round(O, 3), "A": round(apr, 3), "C": round(C, 3)}}


# ------------------------------------------------------------------ placar e resultado
def placar_cla(partidas: list[dict], esperadas: int) -> dict:
    """`partidas` = pontuações (de `pontuar_grafico`) dos gráficos JOGADOS do clã."""
    jog = [p for p in partidas if p.get("jogado")]
    n = len(jog)
    return {"total": round(sum(p["total"] for p in jog), 2), "liquido": round(sum(p["liquido"] for p in jog), 2), "bonus": round(sum(p["bonus"] for p in jog), 2),
            "drawdown": round(sum(p["drawdown"] for p in jog) / n, 2) if n else 0.0, "ops_lucrativas": sum(p["ops_lucrativas"] for p in jog),
            "jogadas": n, "esperadas": esperadas, "participacao": round(n / esperadas * 100, 2) if esperadas else 0.0}


def resultado(a: dict, b: dict, cfg: dict | None = None) -> dict:
    """{'estado': 'vitoria'|'empate'|'anulada', 'vencedor': 'a'|'b'|None, 'criterio': texto}. `a` e `b` vêm de `placar_cla`."""
    c = {**CONFIG_PADRAO, **(cfg or {})}
    if a["participacao"] < c["min_participacao_pct"] or b["participacao"] < c["min_participacao_pct"]:
        return {"estado": "anulada", "vencedor": None, "criterio": f"participação mínima de {c['min_participacao_pct']:g}% não atingida"}
    for chave, melhor, nome in (("total", "max", "pontuação total"), ("liquido", "max", "lucro líquido"), ("drawdown", "min", "menor drawdown médio"), ("ops_lucrativas", "max", "mais operações lucrativas")):
        va, vb = a[chave], b[chave]
        if abs(va - vb) > 1e-9:
            a_ganha = va > vb if melhor == "max" else va < vb
            return {"estado": "vitoria", "vencedor": "a" if a_ganha else "b", "criterio": nome}
    return {"estado": "empate", "vencedor": None, "criterio": "empate oficial em todos os critérios"}


def divisao(pontos: int, cfg: dict | None = None) -> str:
    nome = "Bronze"
    for n, minimo in (cfg or CONFIG_PADRAO)["divisoes"]:
        if pontos >= minimo:
            nome = n
    return nome


def conquistas(stats: dict) -> list[str]:
    """Chaves das conquistas que o clã merece, derivadas das estatísticas (idempotente: o serviço só insere as que faltam)."""
    out = []
    if stats.get("guerras", 0) >= 1:
        out.append("primeira_guerra")
    if stats.get("vitorias", 0) >= 1:
        out.append("primeira_vitoria")
    if stats.get("vitorias", 0) >= 5:
        out.append("cinco_vitorias")
    if stats.get("vitorias", 0) >= 10:
        out.append("dez_vitorias")
    if stats.get("melhor_sequencia", 0) >= 3:
        out.append("tres_seguidas")
    if stats.get("participacao_total", 0) >= 1:
        out.append("guerra_perfeita")
    return out


NOMES_CONQUISTAS = {"primeira_guerra": "Batismo de fogo", "primeira_vitoria": "Primeira vitória", "cinco_vitorias": "Veterano de guerra (5 vitórias)",
                    "dez_vitorias": "Lenda de guerra (10 vitórias)", "tres_seguidas": "Invencíveis (3 vitórias seguidas)", "guerra_perfeita": "Guerra perfeita (100% de participação)"}


# ------------------------------------------------------------------ detecção de manipulação (pura: recebe os dados)
def suspeitas(partidas_a: dict[int, dict], partidas_b: dict[int, dict], capital: float, historico_par: int, cfg: dict | None = None) -> list[str]:
    """`partidas_x` = {chave_do_gráfico: pontuação}. `historico_par` = guerras recentes entre os mesmos dois clãs. Devolve códigos das suspeitas."""
    c = {**CONFIG_PADRAO, **(cfg or {})}
    flags = []
    if historico_par >= c["max_guerras_mesmo_par"]:
        flags.append("par_repetido")
    todas = [p for d in (partidas_a, partidas_b) for p in d.values() if p.get("jogado")]
    if any(abs(p["retorno_pct"]) > c["outlier_pct"] for p in todas):
        flags.append("resultado_outlier")
    comuns = [k for k in partidas_a if k in partidas_b and partidas_a[k].get("jogado") and partidas_b[k].get("jogado")]
    if len(comuns) >= 6:
        esp = sum(1 for k in comuns if abs(partidas_a[k]["liquido"] + partidas_b[k]["liquido"]) <= max(1.0, 0.01 * capital) and abs(partidas_a[k]["liquido"]) > 0.02 * capital)
        if esp / len(comuns) * 100 >= c["espelho_pct"]:
            flags.append("resultados_espelhados")
    return flags
