"""Trader Battle × carteira da Wallet Game (sem Streamlit).

Regras:
 · a pessoa só entra com 1% do patrimônio (caixa + posições) e precisa ter esse valor livre no caixa;
 · cada rodada vira UM lançamento no livro `wg_creditos` (tipo "trader", com sinal), com chave única `trader:<partida>:<rodada>:<email>`:
   o mesmo resultado nunca é lançado duas vezes, mesmo que várias sessões tentem ao mesmo tempo;
 · o lançamento mexe no caixa e no patrimônio, mas não conta como aporte: entra no retorno da carteira como resultado de verdade;
 · a pontuação do jogo não muda e não depende deste módulo.
Valores em T$ (dinheiro virtual da Wallet Game)."""
from __future__ import annotations

from datetime import datetime, timezone

import banco
import competicao as C
import trader_battle as TB
import wallet_game as WG


class SemSaldo(Exception):
    pass


def conta_id(email: str) -> str | None:
    try:
        r = banco._selecionar("contas", {"email": email}, ["id"], limite=1)
        return r[0]["id"] if r else None
    except Exception:
        return None


def situacao(email: str) -> dict:
    """Patrimônio e caixa livre de quem joga (a carteira é sincronizada com o livro antes de ler)."""
    est = WG.sincronizar(email)
    return {"pat": round(C.patrimonio(est), 2), "caixa": round(float(est.get("caixa", 0.0)), 2)}


def aposta_de(email: str, conta: str | None = None, mesa: bool = False) -> dict:
    """{'stake', 'pat', 'conta'}: 1% do patrimônio de agora. Levanta SemSaldo se não há patrimônio ou caixa livre.
    Regras antigas: caixa livre ≥ 1% (a aposta). Mesa (`mesa=True`): caixa livre ≥ 3% do patrimônio (o limite de perda da rodada), para que o prejuízo
    máximo previsto caiba no caixa. O caixa nunca é ajustado artificialmente: o que passar disso (gap) é lançado como prejuízo real."""
    s = situacao(email)
    stake = round(s["pat"] * TB.PCT_APOSTA, 2)
    if s["pat"] <= 0 or stake <= 0:
        raise SemSaldo("Você ainda não tem patrimônio na sua carteira para apostar.")
    if mesa:
        minimo = round(s["pat"] * TB.LIMITE_PERDA_PCT_PAT, 2)
        if s["caixa"] < minimo:
            raise SemSaldo(f"Para jogar a mesa você precisa de {WG.moeda(minimo)} livres no caixa (3% do seu patrimônio, o limite de perda da rodada). Hoje o caixa livre é {WG.moeda(s['caixa'])}.")
    elif s["caixa"] < stake:
        raise SemSaldo(f"Para jogar você precisa de {WG.moeda(stake)} livres no caixa (1% do seu patrimônio). Hoje o caixa livre é {WG.moeda(s['caixa'])}.")
    return {"stake": stake, "pat": s["pat"], "conta": conta or conta_id(email) or ""}


# ------------------------------------------------------------------ saldo próprio do Trade Game (separado da Carteira)
SALDO_TRADE_INICIAL = 10_000.0   # todo jogador começa o Trade Game com o mesmo valor
PISO_TRADE = 1_000.0             # o saldo do Trade nunca fica abaixo disso: chegando no piso, a pessoa não perde mais
_CHAVE_TRADE = "saldo_trade"
_FEITOS_MAX = 300


def _estado_trade(email: str) -> dict:
    try:
        st = banco.sis_estado_ler(email, _CHAVE_TRADE) or {}
    except Exception:
        st = {}
    return {"saldo": float(st.get("saldo", SALDO_TRADE_INICIAL)), "feitos": list(st.get("feitos") or [])}


def saldo_trade(email: str) -> float:
    """Saldo do Trade Game de quem joga (T$). Quem nunca jogou começa com SALDO_TRADE_INICIAL."""
    return round(_estado_trade(email)["saldo"], 2)


def lancar_trade(email: str, chave: str, pnl: float) -> bool:
    """Lança o resultado de uma partida no saldo do Trade, uma vez só por chave, respeitando o piso. Devolve True se lançou.
    É a ÚNICA forma de o saldo do Trade mudar: lucro e prejuízo das operações. Prêmio em T$ vai para a Carteira (`premio_ts`)."""
    st = _estado_trade(email)
    if chave in st["feitos"]:
        return False
    st["saldo"] = round(max(PISO_TRADE, st["saldo"] + float(pnl)), 2)
    st["feitos"] = (st["feitos"] + [chave])[-_FEITOS_MAX:]
    banco.sis_estado_gravar(email, _CHAVE_TRADE, st)
    if chave.startswith("trader:"):
        anotar_semana(email, float(pnl))
    return True


def premio_ts(email: str, ref: str, valor: float, descricao: str, conta: str | None = None, agora: datetime | None = None) -> bool:
    """T$ ganho como prêmio (cofre, passe, medalha, caminho da liga): entra no caixa da CARTEIRA e soma no patrimônio, uma vez só por `ref`.
    É aporte: não conta como lucro no retorno nem no ranking da Carteira. O saldo do Trade NUNCA recebe prêmio: ele só muda com o resultado das partidas."""
    if float(valor) <= 0 or ref in _estado_trade(email)["feitos"]:        # prêmio antigo, da época em que ia para o saldo do Trade: não paga de novo
        return False
    conta = conta or conta_id(email) or email
    agora = agora or datetime.now(timezone.utc)
    if not WG._inserir_credito(email, conta, f"premio:{conta}:{ref}", "premio", float(valor), WG.hoje_brt(agora).isoformat(), descricao, {"ref": ref}, agora):
        return False
    try:
        WG.sincronizar(email)
    except Exception as e:                                                # já está no livro: entra na Carteira na próxima leitura
        banco.registrar_erro("trader_carteira.premio", e)
    return True


_CHAVE_SEMANA = "trade_semana"


def _semana_id(agora: datetime | None = None) -> str:
    a = agora or datetime.now(timezone.utc)
    ano, sem, _ = a.isocalendar()
    return f"{ano}-W{sem:02d}"


def anotar_semana(email: str, pnl: float, agora: datetime | None = None) -> None:
    """Só estatística para o resumo da semana na Home (não mexe no saldo): soma do resultado, partidas e melhor partida."""
    try:
        sid = _semana_id(agora)
        st = banco.sis_estado_ler(email, _CHAVE_SEMANA) or {}
        atual = st.get("atual") or {}
        if atual.get("id") != sid:
            st = {"anterior": atual if atual else st.get("anterior"), "atual": {"id": sid, "total": 0.0, "n": 0, "melhor": None}}
            atual = st["atual"]
        atual["total"] = round(float(atual.get("total") or 0) + pnl, 2)
        atual["n"] = int(atual.get("n") or 0) + 1
        atual["melhor"] = round(pnl, 2) if atual.get("melhor") is None else round(max(float(atual["melhor"]), pnl), 2)
        banco.sis_estado_gravar(email, _CHAVE_SEMANA, st)
    except Exception as e:
        banco.registrar_erro("trader_carteira.anotar_semana", e)


def resumo_semana(email: str, agora: datetime | None = None) -> dict:
    """Resumo desta semana (segunda a domingo) e a comparação com a semana passada."""
    sid = _semana_id(agora)
    st = banco.sis_estado_ler(email, _CHAVE_SEMANA) or {}
    atual, ant = st.get("atual") or {}, st.get("anterior") or {}
    if atual.get("id") != sid:                      # ninguém jogou ainda nesta semana: a "atual" gravada virou a passada
        ant, atual = (atual if atual else ant), {}
    from datetime import timedelta
    passada = _semana_id((agora or datetime.now(timezone.utc)) - timedelta(days=7))
    return {"total": float(atual.get("total") or 0), "partidas": int(atual.get("n") or 0), "melhor": atual.get("melhor"),
            "anterior": float(ant.get("total") or 0) if ant and ant.get("id") == passada else None}


CAPITAL_MIN = 50.0           # 5% do piso do Trade: sempre dá para jogar


def capital_corrida(email: str, conta: str | None = None) -> dict:
    """Partida corrida: o capital é 5% do saldo do Trade AGORA (saldo próprio, separado da Carteira). Fica gravado na partida e não muda durante ela.
    O resultado (lucro ou prejuízo, que nunca passa do capital) volta para o saldo do Trade no fim, num único lançamento."""
    import trader_qtd as TQ
    sd = saldo_trade(email)
    cap = max(CAPITAL_MIN, TQ.capital_da_partida(sd))
    return {"stake": cap, "pat": sd, "conta": conta or conta_id(email) or "", "trade": True}


def aposta_rodada(email: str, conta: str | None = None) -> dict:
    """Aposta de referência da PRÓXIMA rodada da mesa: 1% do patrimônio de agora (já com os resultados anteriores lançados). Diferente de `aposta_de`, não
    barra a partida no meio: se o caixa não cobre, a aposta fica em 0 (a pessoa continua jogando pelos pontos, sem efeito em dinheiro nessa rodada)."""
    try:
        return aposta_de(email, conta, mesa=True)
    except SemSaldo:
        s = situacao(email)
        return {"stake": 0.0, "pat": max(0.0, s["pat"]), "conta": conta or conta_id(email) or "", "sem_saldo": True}


def liquidar(p: dict, agora: datetime | None = None) -> int:
    """Lança no livro o resultado das rodadas já encerradas que ainda não foram lançadas. Idempotente. Devolve quantos lançamentos novos."""
    n = 0
    apostas = p.get("apostas") or {}
    if not apostas or p.get("guerra") or p.get("tutorial"):                     # gráfico de guerra de clãs: capital virtual igual para todos, nada entra nem sai da Carteira
        return 0
    agora = agora or datetime.now(timezone.utc)
    tocados = set()
    for j, ap in apostas.items():
        for rod in range(1, TB.cfg_de(p)["rodadas"] + 1):         # nº de rodadas DA PARTIDA (3, 5 ou 10; antigas: 10)
            r = p["resultados"].get(f"{rod}:{j}")
            fin = r.get("fin") if r else None
            if not fin or not fin["pnl"]:
                continue
            if ap.get("trade"):                                    # saldo próprio do Trade: não mexe na Carteira
                try:
                    with WG.trava(j):
                        if lancar_trade(j, f"trader:{p['id']}:{rod}:{j}", fin["pnl"]):
                            n += 1
                except WG.TravaOcupada:
                    pass
                except Exception as e:
                    banco.registrar_erro("trader_carteira.trade", e)
                continue
            conta = ap.get("conta") or conta_id(j)
            if not conta:
                continue
            sinal = "lucro" if fin["pnl"] > 0 else "prejuízo"
            nops = f" em {fin['n_ops']} operações" if fin.get("n_ops", 0) > 1 else ""
            desc = (f"Trade Battle · partida: {sinal} de {WG.moeda(abs(fin['pnl']))}{nops} ({fin['pct_aposta']:+.2f}% do capital da partida)" if TB.qtd_de(p)
                    else f"Trade Battle · rodada {rod}: {sinal} de {WG.moeda(abs(fin['pnl']))}{nops} ({fin['pct_aposta']:+.2f}% da aposta)")
            try:
                with WG.trava(j):                                   # exclusão mútua com depósitos da Reserva e outros débitos: o resultado entra com o saldo "congelado"
                    if WG._inserir_credito(j, conta, f"trader:{p['id']}:{rod}:{j}", "trader", fin["pnl"], WG.hoje_brt(agora).isoformat(), desc,
                                           {"partida": p["id"], "rodada": rod, "aposta": fin["aposta"], "pct_aposta": fin["pct_aposta"], "n_ops": fin.get("n_ops", 1)}, agora):
                        n += 1
                        tocados.add(j)
            except WG.TravaOcupada:
                pass                                                # nunca fura a trava: o lançamento é idempotente e a próxima liquidação o grava
            except Exception as e:
                banco.registrar_erro("trader_carteira.liquidar", e)
    for j in tocados:
        try:
            WG.sincronizar(j)
        except Exception as e:
            banco.registrar_erro("trader_carteira.sync", e)
    return n


def liquidar_seguro(p: dict) -> int:
    try:
        return liquidar(p)
    except Exception as e:
        try:
            banco.registrar_erro("trader_carteira", e)
        except Exception:
            pass
        return 0
