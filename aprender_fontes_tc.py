"""Aprender · FONTES das perguntas antigas de TRADING e CRIPTOMOEDAS — SÓ DADOS.

Cada pergunta mapeada ganha `fonte` e `validado` quando uma fonte (B3, Banco Central, CVM, bitcoin.org, Blockstream) sustenta o que a pergunta
afirma. Texto, id e posição não mudam (o progresso dos jogadores fica intacto).

Regra: sem fonte que sustente a resposta, a pergunta NÃO entra aqui e segue "sem fonte" no painel.
Ficam de fora: psicologia, plano operacional, risco-retorno, Wyckoff (eventos e fases), análise de projetos (tokenomics), "suporte vira
resistência", slippage e outras que dependem de livro-texto ou opinião, sem página oficial que as sustente.
Validação feita por pesquisa na web em 2026-12-06 (sem revisão de especialista)."""
from __future__ import annotations

V = "2026-12-06"

_B = "https://borainvestir.b3.com.br"
FONTES = {
    "b3_candle": ("B3 (Bora Investir) — Glossário: candle", _B + "/glossario/candle/"),
    "b3_suporte": ("B3 (Bora Investir) — Glossário: suporte", _B + "/glossario/suporte/"),
    "b3_breakout": ("B3 (Bora Investir) — Glossário: breakout (rompimento)", _B + "/glossario/breakout/"),
    "b3_pullback": ("B3 (Bora Investir) — Glossário: pullback (cita médias móveis na tendência)", _B + "/glossario/pullback/"),
    "b3_price_action": ("B3 (Bora Investir) — Glossário: price action", _B + "/glossario/price-action/"),
    "b3_stop_loss": ("B3 (Bora Investir) — Glossário: stop loss", _B + "/glossario/stop-loss/"),
    "b3_home_broker": ("B3 (Bora Investir) — Glossário: home broker", _B + "/glossario/home-broker/"),
    "b3_tipos_ofertas": ("B3 — Tipos de ofertas (regras de negociação)",
                         "https://www.b3.com.br/pt_br/solucoes/plataformas/puma-trading-system/para-participantes-e-traders/regras-e-parametros-de-negociacao/tipos-de-ofertas/"),
    "b3_simuladores": ("B3 (Bora Investir) — Day trade: por que e como usar simuladores antes de operar",
                       _B + "/tipos-de-investimentos/renda-variavel/day-trade/day-trade-por-que-e-como-usar-simuladores-antes-de-operar/"),
    "b3_wyckoff_leis": ("B3 (Bora Investir) — Estratégias de day trade (descreve as três leis de Wyckoff)",
                        _B + "/tipos-de-investimentos/renda-variavel/day-trade/conheca-diferentes-estrategias-de-day-trade-e-suas-diferencas-na-hora-de-operar/"),
    "b3_halving": ("B3 (Bora Investir) — O que é o halving do bitcoin",
                   _B + "/tipos-de-investimentos/renda-variavel/criptoativos/o-que-e-o-halving-do-bitcoin-e-por-que-pode-afetar-o-preco-da-criptomoeda/"),
    "bitcoin_halving": ("bitcoin.org — Halving (página em inglês)", "https://bitcoin.org/en/halving"),
    "bitcoin_glossario": ("bitcoin.org — Vocabulário: mineração (página em inglês)", "https://bitcoin.org/en/vocabulary"),
    "b3_cripto_diferencas": ("B3 (Bora Investir) — Diferenças entre as principais criptomoedas",
                             _B + "/tipos-de-investimentos/renda-variavel/criptoativos/conheca-as-diferencas-entre-as-principais-criptomoedas/"),
    "bcb_psav": ("Banco Central — Regras para prestadoras de serviços de ativos virtuais (nota em inglês)", "https://www.bcb.gov.br/en/pressdetail/2639/nota"),
}


def _m(prefixo: str, numeros: str, *chaves: str) -> dict[str, list[str]]:
    return {f"{prefixo}_{n}": list(chaves) for n in numeros.split()}


MAPA: dict[str, list[str]] = {}
for _d in (
    # Trading
    _m("lt_bolsa", "1 3", "b3_home_broker"),
    _m("lt_ordens", "1 4", "b3_tipos_ofertas"),
    _m("lt_candles", "1 2 4", "b3_candle"),
    _m("lt_tendencia", "4", "b3_pullback"),
    _m("lt_suporte", "1 3 4", "b3_suporte"),
    _m("lt_suporte", "5", "b3_breakout"),
    _m("lt_wyckoff_fases", "3", "b3_wyckoff_leis"),
    _m("lt_wyckoff_acumulacao", "4", "b3_breakout"),
    _m("lt_price_action", "1", "b3_price_action"),
    _m("lt_price_action", "5", "b3_simuladores"),
    _m("l_tec", "1 2", "b3_analise_tecnica"),
    _m("lt_stop", "1", "b3_stop_loss", "b3_tipos_ofertas"),
    # Criptomoedas
    _m("lk_bitcoin", "1", "blockstream_oferta", "bitcoin_halving"),
    _m("lk_bitcoin", "3", "b3_halving", "bitcoin_halving"),
    _m("lk_bitcoin", "4", "b3_criptoativos"),
    _m("lk_blockchain", "1", "b3_criptoativos"),
    _m("lk_blockchain", "5", "bitcoin_glossario", "b3_halving"),
    _m("lk_altcoins", "1", "b3_cripto_diferencas", "b3_stablecoins"),
    _m("lk_altcoins", "2 3 5", "b3_stablecoins"),
    _m("lk_carteiras", "1", "coinbase_custodia", "ledger_carteira"),
    _m("lk_carteiras", "2 3 4 5", "ledger_carteira"),
    _m("lk_golpes", "1 2 3", "cvm_golpe", "cvm_alerta_cripto"),
    _m("lk_defi", "1 2", "b3_defi"),
    _m("lk_riscos", "4", "bcb_psav"),
):
    MAPA.update(_d)
