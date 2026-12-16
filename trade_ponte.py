"""Ponte Carteira → Trade Game (T$ virtuais; o dinheiro só muda de lugar, nunca é criado).

· Resgate: com o saldo do Trade abaixo de RESGATE_LIMITE, a pessoa traz T$ do caixa livre da Carteira até completar RESGATE_ALVO. 1 vez por semana.
· Dividendos: os proventos recebidos pela Carteira na semana passada podem ir para o Trade (1 vez por semana).
Cada transferência é um lançamento no livro `wg_creditos` (tipo "ponte", negativo: sai do caixa da Carteira como retirada, sem virar prejuízo) e um lançamento no saldo do Trade
com a MESMA chave. As duas pontas são idempotentes: repetir o pedido nunca transfere duas vezes."""
from __future__ import annotations

from datetime import date, datetime, timedelta

import banco
import trader_carteira as TCA
import wallet_game as WG

RESGATE_LIMITE = 3_000.0
RESGATE_ALVO = 10_000.0


class ErroPonte(Exception):
    pass


def _semana(hoje: date) -> str:
    return WG.inicio_semana(hoje)


def _dividendos_semana_passada(est: dict, hoje: date) -> float:
    fim = date.fromisoformat(_semana(hoje))
    ini = fim - timedelta(days=7)
    tot = 0.0
    for x in est.get("ext") or []:
        if x.get("tipo") != "provento":
            continue
        try:
            d = date.fromisoformat(str(x.get("d"))[:10])
        except ValueError:
            continue
        if ini <= d < fim:
            tot += float(x.get("v") or 0)
    return round(max(0.0, tot), 2)


def _chaves(email: str, sem: str) -> tuple[str, str]:
    return f"ponte:resgate:{email}:{sem}", f"ponte:div:{email}:{sem}"


def situacao(email: str, agora: datetime | None = None) -> dict:
    agora = WG.agora_utc(agora)
    hoje = WG.hoje_brt(agora)
    sem = _semana(hoje)
    saldo = TCA.saldo_trade(email)
    ch_r, ch_d = _chaves(email, sem)
    tem = WG._participa(email)                         # sem Carteira aberta não há de onde tirar: nada é criado
    livre = WG.caixa_livre(email)["livre"] if tem else 0.0
    div = _dividendos_semana_passada(WG.sincronizar(email), hoje) if tem else 0.0
    falta = round(max(0.0, RESGATE_ALVO - saldo), 2)
    ur, ud = WG._por_chave(ch_r) is not None, WG._por_chave(ch_d) is not None
    return {
        "saldo_trade": saldo, "caixa_livre": livre, "semana": sem, "tem_carteira": tem,
        "resgate": {"limite": RESGATE_LIMITE, "alvo": RESGATE_ALVO, "usado": ur,
                    "valor": round(min(falta, livre), 2), "pode": tem and saldo < RESGATE_LIMITE and livre > 0 and not ur},
        "dividendos": {"valor": round(min(div, livre), 2), "usado": ud, "pode": tem and div > 0 and livre > 0 and not ud},
    }


def _pendente(email: str, chave: str) -> bool:
    """Saiu da Carteira mas não chegou no Trade (caiu no meio)?"""
    return WG._por_chave(chave) is not None and chave not in TCA._estado_trade(email)["feitos"]


def _transferir(email: str, chave: str, valor: float, descricao: str, agora: datetime) -> float:
    """Tira `valor` do caixa da Carteira e põe no Trade. Se a chave já existe, só termina a ponta do Trade (caso tenha caído no meio)."""
    feito = WG._por_chave(chave)
    if feito is None:
        if valor <= 0:
            raise ErroPonte("Nada para transferir.")
        WG._inserir_credito(email, TCA.conta_id(email) or "", chave, "ponte", -valor, WG.hoje_brt(agora).isoformat(), descricao, {"ponte": True}, agora)
        feito = WG._por_chave(chave) or {"valor": -valor}
    v = round(-float(feito["valor"]), 2)
    TCA.lancar_trade(email, chave, v)
    return v


def resgatar(email: str, agora: datetime | None = None) -> dict:
    agora = WG.agora_utc(agora)
    with WG.trava(email):
        s = situacao(email, agora)
        r = s["resgate"]
        ch = _chaves(email, s["semana"])[0]
        if _pendente(email, ch):                              # terminar a transferência que caiu no meio
            return {"transferido": _transferir(email, ch, 0.0, "", agora), "saldo_trade": TCA.saldo_trade(email)}
        if not s["tem_carteira"]:
            raise ErroPonte("Você ainda não abriu sua Carteira. Abra a Carteira para poder trazer dinheiro dela.")
        if r["usado"]:
            raise ErroPonte("Você já fez o resgate desta semana. Volta na segunda!")
        if s["saldo_trade"] >= RESGATE_LIMITE:
            raise ErroPonte(f"O resgate libera quando o saldo do Trade fica abaixo de {WG.moeda(RESGATE_LIMITE)}.")
        if r["valor"] <= 0:
            raise ErroPonte("Sua Carteira não tem caixa livre agora. Venda algum ativo na Carteira e tente de novo.")
        v = _transferir(email, ch, r["valor"], "Resgate para o Trade Game", agora)
    return {"transferido": v, "saldo_trade": TCA.saldo_trade(email)}


def mandar_dividendos(email: str, agora: datetime | None = None) -> dict:
    agora = WG.agora_utc(agora)
    with WG.trava(email):
        s = situacao(email, agora)
        d = s["dividendos"]
        ch = _chaves(email, s["semana"])[1]
        if _pendente(email, ch):
            return {"transferido": _transferir(email, ch, 0.0, "", agora), "saldo_trade": TCA.saldo_trade(email)}
        if not s["tem_carteira"]:
            raise ErroPonte("Você ainda não abriu sua Carteira.")
        if d["usado"]:
            raise ErroPonte("Os dividendos desta semana já foram para o Trade.")
        if d["valor"] <= 0:
            raise ErroPonte("Sua Carteira não recebeu dividendos na semana passada.")
        v = _transferir(email, ch, d["valor"], "Dividendos para o Trade Game", agora)
    return {"transferido": v, "saldo_trade": TCA.saldo_trade(email)}
