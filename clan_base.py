"""Clãs · base comum (erros de regra e acesso à Carteira em T$). Era parte da antiga Reserva do Clã, que foi removida."""
from __future__ import annotations

from datetime import datetime, timedelta, timezone

import banco

BRT = timezone(timedelta(hours=-3))


class ErroCla(Exception):
    """Erro de regra: a mensagem é segura para mostrar à pessoa (a API devolve 400)."""


class SaldoInsuficiente(ErroCla):
    pass


class Conflito(ErroCla):
    pass


def brl(c: int) -> float:
    return round(c / 100, 2)


def _wg():
    import wallet_game as WG
    return WG


def _conta_wallet(email: str) -> str:
    import trader_carteira as TCA
    return TCA.conta_id(email) or email


def _mov_carteira_tipo(email: str, chave: str, centavos: int, descricao: str, agora: datetime, dados: dict, tipo: str) -> bool:
    """Débito (negativo) ou crédito (positivo) na Carteira, idempotente pela chave. True se gravou agora."""
    WG = _wg()
    return WG._inserir_credito(email, _conta_wallet(email), chave, tipo, brl(centavos), agora.astimezone(BRT).date().isoformat(), descricao, dados, agora)


def caixa_virtual(email: str) -> float:
    """Caixa da Carteira já com todos os créditos/débitos do livro, SEM gravar nada."""
    WG = _wg()
    import competicao as C
    cart = banco.sis_estado_ler(email, WG.CH_CART) or {}
    perfil = banco.sis_estado_ler(email, WG.CH_PERFIL) or {}
    base = cart if cart.get("v") == 1 else C.novo_estado(perfil.get("entrada") or WG.hoje_brt().isoformat())
    novo, _ = C.aplicar_creditos(base, WG.creditos_do_email(email))
    return float(novo.get("caixa", 0.0))
