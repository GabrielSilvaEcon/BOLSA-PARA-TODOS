"""Reserva do Clã · serviço (depósito, resgates, reinvestimento, fechamento semanal, reconciliação). Educacional: T$ virtuais, não é banco nem investimento real.

PRINCÍPIOS
· T$ é a moeda da Carteira (wg_creditos); a Reserva não cria moeda paralela. Valores aqui em CENTAVOS inteiros (1 T$ = 100).
· O LIVRO (clan_reserve_ledger) é a verdade e é imutável. A linha de clan_reserve_accounts é só um cache do último lançamento (autocurável).
· Concorrência: cada lançamento ocupa o próximo `seq` da conta (índice único conta+seq); quem perde a corrida relê e tenta de novo. Nunca há saldo negativo.
· Idempotência: toda operação tem uma `chave`; repetir a mesma chave devolve o resultado anterior sem lançar de novo.
· Sem transação entre tabelas no Supabase: transferências Carteira⇄Reserva são SAGAS com ordem segura e reconciliação:
    entrada de T$ na Reserva: 1) débito na Carteira (chave única) → 2) conta + lançamento.   Falha entre 1 e 2: `reconciliar()` conclui (ou o retry da mesma chave).
    saída de T$ da Reserva:   1) lançamento (débito do saldo) → 2) crédito na Carteira (chave única).   Falha entre 1 e 2: `reconciliar()` credita.
  Em nenhum ponto T$ é criado ou some sem registro: no pior caso fica "em trânsito" até a reconciliação (job diário ou novo retry).
· Rendimento semanal: calculado por clan_reserva_calculo (intervalos e vigência da Selic), gravado primeiro no fechamento (clan_reserve_runs) e só então creditado
  com chaves idempotentes: o job pode cair e recomeçar sem pagar duas vezes nem recalcular.
· Quem saiu no meio da semana recebe a parte proporcional ao tempo no próximo fechamento, direto na Carteira (a conta já está encerrada).
"""
from __future__ import annotations

import hashlib
import json
import uuid
from datetime import datetime, timedelta, timezone

import banco
import clan_reserva_calculo as RC
import seguranca as seg

BRT = timezone(timedelta(hours=-3))
CHAVE_CFG = "clan_reserva"
CONFIG_PADRAO = {
    "ligada": True,                         # chave geral: desligada, não aceita DEPÓSITO novo nem fecha semanas (saídas e saques continuam liberados)
    "emissao_ativa": False,                 # POLÍTICA INICIAL: sem emissão. Só com True (e `emissao_desde`) o fechamento semanal paga rendimento e dividendo
    "emissao_desde": None,                  # ISO UTC: só semanas que COMEÇAM nesta data ou depois rendem (nunca retroativo). Use `ativar_emissao()`
    "deposito_min": 10_000,                 # T$ 100,00
    "deposito_max": 500_000,                # T$ 5.000,00
    "saldo_minimo": 10_000,                 # saldo mínimo da conta após resgate parcial
    "limite_capital_conta": 1_000_000,      # teto de capital aplicado por pessoa (inclui reinvestimento)
    "limite_capital_cla": 10_000_000,       # teto de capital aplicado por clã
    "pct_individual": 90,                   # 90% individual / 10% dividendo coletivo
    "teto_semanal_pct_conta": "0.005",      # rendimento semanal máx. por conta (0,5% do capital médio); None desliga
    "teto_semanal_cla": 500_000,            # emissão máxima de rendimento por clã por semana (centavos)
    "emissao_max_semana_global": 5_000_000, # emissão máxima de rendimento em todos os clãs por semana (centavos)
    "janela_reconciliacao_dias": 14,
}
TIPOS_PARA_CARTEIRA = ("resgate_parcial", "resgate_total", "resgate_expulsao", "saque_rendimento")


class ErroReserva(Exception):
    """Erro de regra: a mensagem é segura para mostrar à pessoa."""


class SaldoInsuficiente(ErroReserva):
    pass


class Conflito(ErroReserva):
    pass


def config() -> dict:
    try:
        c = banco.cfg_ler_cache(CHAVE_CFG) or {}
    except Exception:
        c = {}
    return {**CONFIG_PADRAO, **{k: v for k, v in c.items() if k in CONFIG_PADRAO}}


def _agora(agora: datetime | None) -> datetime:
    return (agora or seg.agora()).astimezone(timezone.utc)


def _epoch(iso: str | None) -> int | None:
    d = seg.de_iso(iso) if iso else None
    return int(d.timestamp()) if d else None


def brl(c: int) -> float:
    return round(c / 100, 2)


def semana_id(ini: datetime) -> str:
    y, w, _ = ini.astimezone(BRT).isocalendar()
    return f"{y}-W{w:02d}"


def periodo_semana_fechada(agora: datetime) -> tuple[datetime, datetime]:
    """Última semana CHEIA fechada: segunda 00:00 BRT até a segunda seguinte 00:00 BRT (em UTC)."""
    b = agora.astimezone(BRT).replace(hour=0, minute=0, second=0, microsecond=0)
    fim = b - timedelta(days=b.weekday())
    return (fim - timedelta(days=7)).astimezone(timezone.utc), fim.astimezone(timezone.utc)


# ------------------------------------------------------------------ livro
def _por_chave(chave: str) -> dict | None:
    r = banco._selecionar("clan_reserve_ledger", {"chave": chave}, None, limite=1)
    return r[0] if r else None


def _ultimo(conta_id: str) -> dict | None:
    r = banco._selecionar("clan_reserve_ledger", {"conta_id": conta_id}, None, ordem="seq", desc=True, limite=1)
    return r[0] if r else None


def _lancar(conta: dict, tipo: str, d_cap: int | None, d_disp: int | None, chave: str, agora: datetime, *, validar=None,
            periodo: tuple[str | None, str | None] = (None, None), taxa: str | None = None, origem: str = "", ref: str = "", dados: dict | None = None) -> dict:
    """Um lançamento no livro. d_cap/d_disp None = "tudo" (resgate total). Devolve a linha; `_replay` indica que a chave já existia."""
    for _ in range(12):
        ja = _por_chave(chave)
        if ja:
            return {**ja, "_replay": True}
        ult = _ultimo(conta["id"])
        seq0, cap0, disp0 = (ult["seq"], ult["capital_apos"], ult["disponivel_apos"]) if ult else (0, 0, 0)
        dc = -cap0 if d_cap is None else int(d_cap)
        dd = -disp0 if d_disp is None else int(d_disp)
        cap1, disp1 = cap0 + dc, disp0 + dd
        if cap1 < 0 or disp1 < 0:
            raise SaldoInsuficiente("Saldo insuficiente.")
        if validar:
            validar(cap0, disp0, cap1, disp1)
        linha = {"id": uuid.uuid4().hex, "conta_id": conta["id"], "clan_id": conta["clan_id"], "email": conta["email"], "seq": seq0 + 1, "tipo": tipo,
                 "delta_capital": dc, "delta_disponivel": dd, "capital_apos": cap1, "disponivel_apos": disp1, "taxa_aa": taxa,
                 "periodo_ini": periodo[0], "periodo_fim": periodo[1], "origem": origem, "ref": ref, "estorna": None, "chave": chave,
                 "criado_em": seg.iso(agora), "dados": banco._js(dados or {})}
        try:
            banco._inserir("clan_reserve_ledger", linha)
        except banco.Duplicado:
            continue                                         # outro lançamento ocupou o seq (ou a mesma chave): relê e decide de novo
        _cache(conta["id"], cap1, disp1, seq0 + 1, agora)
        return linha
    raise Conflito("Muitas operações ao mesmo tempo; tente de novo.")


def _cache(conta_id: str, cap: int, disp: int, seq: int, agora: datetime) -> None:
    banco._atualizar_n("clan_reserve_accounts", {"id": conta_id, "seq": ("lt", seq)},
                       {"capital": cap, "disponivel": disp, "seq": seq, "atualizado": seg.iso(agora)})


def reparar_conta(conta: dict, agora: datetime | None = None) -> dict:
    """Se a conta ficou para trás do livro (queda entre o lançamento e a atualização do cache), alinha com o livro."""
    ult = _ultimo(conta["id"])
    if ult and ult["seq"] > int(conta.get("seq") or 0):
        _cache(conta["id"], ult["capital_apos"], ult["disponivel_apos"], ult["seq"], _agora(agora))
        conta = {**conta, "capital": ult["capital_apos"], "disponivel": ult["disponivel_apos"], "seq": ult["seq"]}
    return conta


# ------------------------------------------------------------------ Carteira (T$)
def _wg():
    import wallet_game as WG
    return WG


def _conta_wallet(email: str) -> str:
    import trader_carteira as TCA
    return TCA.conta_id(email) or email


def caixa_virtual(email: str) -> float:
    """Caixa da Carteira já com todos os créditos/débitos do livro, SEM gravar nada."""
    WG = _wg()
    import competicao as C
    cart = banco.sis_estado_ler(email, WG.CH_CART) or {}
    perfil = banco.sis_estado_ler(email, WG.CH_PERFIL) or {}
    base = cart if cart.get("v") == 1 else C.novo_estado(perfil.get("entrada") or WG.hoje_brt().isoformat())
    novo, _ = C.aplicar_creditos(base, WG.creditos_do_email(email))
    return float(novo.get("caixa", 0.0))


def _mov_carteira_tipo(email: str, chave: str, centavos: int, descricao: str, agora: datetime, dados: dict, tipo: str) -> bool:
    WG = _wg()
    return WG._inserir_credito(email, _conta_wallet(email), chave, tipo, brl(centavos), agora.astimezone(BRT).date().isoformat(), descricao, dados, agora)


def _mov_carteira(email: str, chave: str, centavos: int, descricao: str, agora: datetime, dados: dict) -> bool:
    """Débito (negativo) ou crédito (positivo) na Carteira, idempotente pela chave. True se gravou agora."""
    return _mov_carteira_tipo(email, chave, centavos, descricao, agora, dados, "reserva")


# ------------------------------------------------------------------ consultas
def conta_aberta(clan_id: str, email: str) -> dict | None:
    r = banco._selecionar("clan_reserve_accounts", {"clan_id": clan_id, "email": email}, None, limite=200)
    abertas = [x for x in r if not x.get("encerrada_em")]
    return reparar_conta(abertas[0]) if abertas else None


def _geracao(clan_id: str, email: str) -> int:
    return len(banco._selecionar("clan_reserve_accounts", {"clan_id": clan_id, "email": email}, ["id"], limite=200))


def _chave_cliente(email: str, clan_id: str, chave: str, op: str) -> str:
    """Chave que o app manda, no escopo da conta e do clã: a mesma chave de outra pessoa nunca casa com a sua (e cabe nos 140 caracteres do livro da Carteira)."""
    h = hashlib.sha1(f"{email}|{clan_id}|{op}".encode()).hexdigest()[:16]
    return f"{h}:{str(chave)[:80]}"


def emissao_permitida(cfg: dict, ini: datetime | None = None) -> tuple[bool, str]:
    """A semana que começa em `ini` pode render? Não, se a emissão está desligada, sem data de início, ou se a semana é anterior à data de início (sem retroativo)."""
    if not cfg.get("ligada"):
        return False, "reserva_desligada"
    if not cfg.get("emissao_ativa"):
        return False, "emissao_desligada"
    if not cfg.get("emissao_desde"):
        return False, "emissao_sem_data_de_inicio"
    if ini is not None and seg.iso(ini) < str(cfg["emissao_desde"]):
        return False, "semana_anterior_ao_inicio_da_emissao"
    return True, ""


def ativar_emissao(agora: datetime | None = None, desde: datetime | None = None) -> str:
    """Liga o pagamento de rendimento/dividendo A PARTIR DA PRÓXIMA SEGUNDA 00:00 (Brasília): semanas passadas nunca são pagas depois. Devolve o instante de início."""
    agora = _agora(agora)
    if desde is None:
        b = agora.astimezone(BRT).replace(hour=0, minute=0, second=0, microsecond=0)
        desde = (b + timedelta(days=7 - b.weekday())).astimezone(timezone.utc)
    atual = banco.cfg_ler(CHAVE_CFG) or {}
    banco.cfg_gravar(CHAVE_CFG, {**atual, "emissao_ativa": True, "emissao_desde": seg.iso(desde)})
    return seg.iso(desde)


def desativar_emissao() -> None:
    atual = banco.cfg_ler(CHAVE_CFG) or {}
    banco.cfg_gravar(CHAVE_CFG, {**atual, "emissao_ativa": False})


def _exigir_ligada():
    if not config()["ligada"]:
        raise ErroReserva("A Reserva do Clã está temporariamente desligada.")


# ------------------------------------------------------------------ depósito (entrada única)
def depositar(clan_id: str, email: str, valor: int, chave: str | None = None, agora: datetime | None = None, exigir_membro: bool = True) -> dict:
    """Depósito ÚNICO e inicial. Idempotente por `chave`. Saga: débito na Carteira → conta → lançamento."""
    agora = _agora(agora)
    cfg = config()
    valor = int(valor)
    ja_conta = conta_aberta(clan_id, email)
    ger = _geracao(clan_id, email)
    if chave is None:
        chave = f"dep:{clan_id}:{email}:{ger if ja_conta else ger + 1}"
    ja = _por_chave(chave)
    if ja:                                                   # repetição da mesma operação: devolve o resultado, sem lançar de novo
        return {"replay": True, "lancamento": ja, "conta_id": ja["conta_id"]}
    ck = f"reserva:db:{chave}"
    deb = _wg()._por_chave(ck)
    if deb:                                                  # a operação caiu depois do débito: só conclui (não cobra de novo nem reconfere o saldo)
        if _wg()._por_chave(f"reserva:est:{chave}"):
            raise ErroReserva("Este depósito foi estornado por saldo insuficiente; faça um novo pedido.")
        return _concluir_deposito(banco._de_js(deb["dados"]), agora)
    _exigir_ligada()
    if ja_conta:
        raise ErroReserva("Você já tem depósito neste clã: a Reserva aceita um único depósito inicial.")
    if not (cfg["deposito_min"] <= valor <= cfg["deposito_max"]):
        raise ErroReserva(f"O depósito deve ficar entre T$ {brl(cfg['deposito_min']):.2f} e T$ {brl(cfg['deposito_max']):.2f}.")
    clan = banco._selecionar("clan_clans", {"id": clan_id}, ["id", "estado", "deposito_minimo"], limite=1)
    if not clan or clan[0]["estado"] != "ativo":
        raise ErroReserva("Clã não encontrado.")
    if valor < int(clan[0]["deposito_minimo"] or 0):
        raise ErroReserva(f"Este clã exige depósito mínimo de T$ {brl(int(clan[0]['deposito_minimo'])):.2f}.")
    if exigir_membro and not banco._selecionar("clan_members", {"clan_id": clan_id, "email": email, "ativo": 1}, ["id"], limite=1):
        raise ErroReserva("Só membros do clã podem depositar.")
    abertas = banco._selecionar_todos("clan_reserve_accounts", {"clan_id": clan_id}, ["capital", "encerrada_em"])
    if sum(int(x["capital"]) for x in abertas if not x.get("encerrada_em")) + valor > cfg["limite_capital_cla"]:
        raise ErroReserva("O limite de capital da Reserva deste clã foi atingido.")
    conta_id = f"{clan_id}|{email}|g{ger + 1}"
    dados = {"op": "deposito", "clan_id": clan_id, "email": email, "valor": valor, "chave": chave, "conta_id": conta_id}
    try:
        with _wg().trava(email):                             # exclusão mútua: conferir saldo livre e debitar acontecem sem outra operação no meio
            cx = _wg().caixa_livre(email)                    # livre = caixa − compras agendadas − piso de risco das partidas
            if cx["livre"] * 100 + 1e-6 < valor:
                raise SaldoInsuficiente(f"Saldo livre insuficiente na Carteira (livre: T$ {cx['livre']:.2f}; o restante cobre ordens agendadas e o risco das partidas).")
            _mov_carteira(email, ck, -valor, "Depósito na Reserva do Clã", agora, dados)             # 1) débito (chave única)
            if caixa_virtual(email) < -1e-6:                 # rede de segurança final (não deveria ocorrer sob a trava)
                _mov_carteira(email, f"reserva:est:{chave}", valor, "Estorno do depósito (saldo insuficiente)", agora, {**dados, "estorno": True})
                raise SaldoInsuficiente("Saldo insuficiente na Carteira.")
    except _wg().TravaOcupada as e:
        raise Conflito(str(e))
    return _concluir_deposito(dados, agora)


def _concluir_deposito(dados: dict, agora: datetime) -> dict:
    """2) conta + lançamento. Idempotente: pode rodar de novo (retry ou reconciliação) sem duplicar."""
    cid, clan_id, email, valor, chave = dados["conta_id"], dados["clan_id"], dados["email"], int(dados["valor"]), dados["chave"]
    try:
        banco._inserir("clan_reserve_accounts", {"id": cid, "clan_id": clan_id, "email": email, "capital": 0, "disponivel": 0, "deposito_inicial": valor,
                                                  "reinvestir": 0, "seq": 0, "aberta_em": seg.iso(agora), "encerrada_em": None, "atualizado": seg.iso(agora)})
    except banco.Duplicado:
        pass
    conta = banco._selecionar("clan_reserve_accounts", {"id": cid}, None, limite=1)[0]
    lan = _lancar(conta, "deposito", valor, 0, chave, agora, origem="deposito_inicial", ref=f"reserva:db:{chave}", dados={"carteira_chave": f"reserva:db:{chave}"})
    return {"replay": bool(lan.get("_replay")), "lancamento": lan, "conta_id": cid}


# ------------------------------------------------------------------ saídas e reinvestimento
def _saida(conta: dict, tipo: str, d_cap, d_disp, chave: str, agora: datetime, descricao: str, validar=None, origem: str = "") -> dict:
    lan = _lancar(conta, tipo, d_cap, d_disp, chave, agora, validar=validar, origem=origem)
    _creditar_saida(lan, descricao, agora)
    return {"replay": bool(lan.get("_replay")), "lancamento": lan, "pago": -(lan["delta_capital"] + lan["delta_disponivel"])}


def _creditar_saida(lan: dict, descricao: str, agora: datetime) -> None:
    pago = -(int(lan["delta_capital"]) + int(lan["delta_disponivel"]))
    if pago > 0:
        _mov_carteira(lan["email"], f"reserva:cr:{lan['chave']}", pago, descricao, agora, {"op": lan["tipo"], "ledger": lan["chave"], "conta_id": lan["conta_id"]})
    if lan["tipo"] in ("resgate_total", "resgate_expulsao"):
        banco._atualizar_n("clan_reserve_accounts", {"id": lan["conta_id"]},
                           {"encerrada_em": lan["criado_em"], "atualizado": lan["criado_em"]})


def _conta_ou_erro(clan_id: str, email: str) -> dict:
    c = conta_aberta(clan_id, email)
    if not c:
        raise ErroReserva("Você não tem Reserva aberta neste clã.")
    return c


def resgatar_parcial(clan_id: str, email: str, valor: int, chave: str, agora: datetime | None = None) -> dict:
    agora, cfg, valor = _agora(agora), config(), int(valor)
    chave = _chave_cliente(email, clan_id, chave, "resgate")
    ja = _por_chave(chave)
    if ja:
        _creditar_saida(ja, "Resgate parcial da Reserva do Clã", agora)
        return {"replay": True, "lancamento": ja, "pago": -(ja["delta_capital"] + ja["delta_disponivel"])}
    if valor <= 0:
        raise ErroReserva("Informe um valor positivo.")
    conta = _conta_ou_erro(clan_id, email)

    def regra(cap0, disp0, cap1, disp1):
        if cap1 < cfg["saldo_minimo"]:
            raise ErroReserva(f"O saldo aplicado não pode ficar abaixo de T$ {brl(cfg['saldo_minimo']):.2f}; para sair do clã, faça o resgate total.")
    return _saida(conta, "resgate_parcial", -valor, 0, chave, agora, "Resgate parcial da Reserva do Clã", regra, "resgate_parcial")


def sacar_rendimento(clan_id: str, email: str, valor: int | None, chave: str, agora: datetime | None = None) -> dict:
    """Saca do saldo DISPONÍVEL (rendimento + dividendos) para a Carteira. valor=None saca tudo."""
    agora = _agora(agora)
    chave = _chave_cliente(email, clan_id, chave, "saque")
    ja = _por_chave(chave)
    if ja:
        _creditar_saida(ja, "Saque de rendimento da Reserva do Clã", agora)
        return {"replay": True, "lancamento": ja, "pago": -(ja["delta_capital"] + ja["delta_disponivel"])}
    if valor is not None and int(valor) <= 0:
        raise ErroReserva("Informe um valor positivo.")
    conta = _conta_ou_erro(clan_id, email)
    return _saida(conta, "saque_rendimento", 0, None if valor is None else -int(valor), chave, agora, "Saque de rendimento da Reserva do Clã", None, "saque")


def resgatar_total(clan_id: str, email: str, chave: str, agora: datetime | None = None, expulsao: bool = False) -> dict:
    """Saída do clã: devolve capital + saldo disponível à Carteira e encerra a conta. Na expulsão o resgate é automático e integral (sem confisco)."""
    agora = _agora(agora)
    tipo = "resgate_expulsao" if expulsao else "resgate_total"
    ja = _por_chave(chave)
    if ja:
        _creditar_saida(ja, "Resgate total da Reserva do Clã", agora)
        return {"replay": True, "lancamento": ja, "pago": -(ja["delta_capital"] + ja["delta_disponivel"])}
    conta = _conta_ou_erro(clan_id, email)
    return _saida(conta, tipo, None, None, chave, agora, "Resgate total da Reserva do Clã", None, "expulsao" if expulsao else "saida")


def reinvestir(clan_id: str, email: str, valor: int | None, chave: str, agora: datetime | None = None) -> dict:
    """Move do saldo disponível para o capital aplicado (passa a render). Não mexe na Carteira. valor=None reinveste tudo."""
    agora, cfg = _agora(agora), config()
    chave = _chave_cliente(email, clan_id, chave, "reinvestimento")
    if valor is not None and int(valor) <= 0:
        raise ErroReserva("Informe um valor positivo.")
    conta = _conta_ou_erro(clan_id, email)

    def regra(cap0, disp0, cap1, disp1):
        if cap1 > cfg["limite_capital_conta"]:
            raise ErroReserva("O limite de capital aplicado por pessoa foi atingido.")
    ult = _ultimo(conta["id"]) or {"disponivel_apos": 0}
    v = int(ult["disponivel_apos"]) if valor is None else int(valor)
    lan = _lancar(conta, "reinvestimento", v, -v, chave, agora, validar=regra, origem="reinvestimento")
    return {"replay": bool(lan.get("_replay")), "lancamento": lan}


def definir_reinvestir_auto(clan_id: str, email: str, ligado: bool, agora: datetime | None = None) -> dict:
    conta = _conta_ou_erro(clan_id, email)
    banco._atualizar("clan_reserve_accounts", {"id": conta["id"]}, {"reinvestir": 1 if ligado else 0, "atualizado": seg.iso(_agora(agora))})
    return {"reinvestir": bool(ligado)}


# ------------------------------------------------------------------ leitura para a tela
def resumo(clan_id: str, email: str) -> dict:
    c = conta_aberta(clan_id, email)
    cfg = config()
    base = {"aberta": bool(c), "config": {k: cfg[k] for k in ("deposito_min", "deposito_max", "saldo_minimo", "pct_individual", "ligada", "emissao_ativa")}}
    if not c:
        return base
    return {**base, "capital": c["capital"], "disponivel": c["disponivel"], "deposito_inicial": c["deposito_inicial"], "reinvestir": bool(c["reinvestir"]), "desde": c["aberta_em"]}


def extrato(clan_id: str, email: str, limite: int = 50, antes_seq: int | None = None) -> list[dict]:
    c = conta_aberta(clan_id, email)
    if not c:
        return []
    f: dict = {"conta_id": c["id"]}
    if antes_seq:
        f["seq"] = ("lt", int(antes_seq))
    cols = ["seq", "tipo", "delta_capital", "delta_disponivel", "capital_apos", "disponivel_apos", "taxa_aa", "periodo_ini", "periodo_fim", "origem", "criado_em"]
    return banco._selecionar("clan_reserve_ledger", f, cols, ordem="seq", desc=True, limite=max(1, min(int(limite), 200)))


def visao_cla(clan_id: str) -> dict:
    """Agregado do clã (sem saldos individuais): capital total, contas e último rendimento."""
    contas = [x for x in banco._selecionar_todos("clan_reserve_accounts", {"clan_id": clan_id}, ["capital", "encerrada_em"]) if not x.get("encerrada_em")]
    runs = banco._selecionar("clan_reserve_runs", {"clan_id": clan_id, "estado": "concluido"}, ["semana", "rendimento_total", "individual_total", "dividendos_total"], ordem="semana", desc=True, limite=1)
    return {"capital_total": sum(int(x["capital"]) for x in contas), "contas": len(contas), "ultimo_fechamento": runs[0] if runs else None}


# ------------------------------------------------------------------ taxas (Selic)
def taxas() -> list[dict]:
    rows = banco._selecionar_todos("clan_reserve_rates", None, ["vigencia", "taxa_aa", "fonte", "coletada_em"], ordem="vigencia")
    return [{"vigencia": _epoch(r["vigencia"]), "taxa_aa": r["taxa_aa"], "fonte": r["fonte"]} for r in rows]


def taxa_atual() -> dict | None:
    """Última taxa conhecida (a que vale hoje) e de onde veio, para a tela mostrar. None se ainda não há nenhuma (nunca se inventa)."""
    rows = banco._selecionar("clan_reserve_rates", None, ["vigencia", "taxa_aa", "fonte", "coletada_em"], ordem="vigencia", desc=True, limite=1)
    return rows[0] if rows else None


def registrar_taxa(vigencia_iso: str, taxa_aa: str, fonte: str, agora: datetime | None = None) -> bool:
    """Grava uma taxa vigente a partir de `vigencia_iso` (imutável: a mesma vigência não é sobrescrita nem retroage). True se gravou."""
    t = RC.D(taxa_aa)
    if not (0 <= t <= RC.D("1.0")):
        raise ErroReserva("Taxa fora do intervalo plausível.")
    try:
        banco._inserir("clan_reserve_rates", {"vigencia": vigencia_iso, "taxa_aa": str(t), "fonte": fonte[:200], "coletada_em": seg.iso(_agora(agora)), "dados": banco._js({})})
        return True
    except banco.Duplicado:
        return False


# ------------------------------------------------------------------ fechamento semanal
def _contas_do_periodo(clan_id: str, ini: datetime, fim: datetime) -> dict:
    ini_iso, fim_iso = seg.iso(ini), seg.iso(fim)
    todas = [reparar_conta(c) for c in banco._selecionar_todos("clan_reserve_accounts", {"clan_id": clan_id, "aberta_em": ("lt", fim_iso)}, None)]
    ativas = [c for c in todas if not c.get("encerrada_em") or c["encerrada_em"] >= ini_iso]
    linhas = banco._selecionar_todos("clan_reserve_ledger", {"clan_id": clan_id, "criado_em": ("gte", ini_iso)}, None, ordem="seq")
    por: dict[str, list[dict]] = {}
    for r in linhas:
        por.setdefault(r["conta_id"], []).append(r)
    ie, fe = int(ini.timestamp()), int(fim.timestamp())
    out = {}
    for c in ativas:
        rows = sorted(por.get(c["id"], []), key=lambda r: r["seq"])
        eff = [(_epoch(r["periodo_fim"]) if r["tipo"] == "reinvestimento" and r["periodo_fim"] else _epoch(r["criado_em"]), r) for r in rows]
        ult = _ultimo(c["id"])
        cap_atual = ult["capital_apos"] if ult else 0
        depois = sum(int(r["delta_capital"]) for t, r in eff if t >= ie)
        cap_ini = cap_atual - depois
        ev = [(t, int(r["capital_apos"])) for t, r in eff if ie <= t < fe and int(r["delta_capital"]) != 0]
        out[c["id"]] = {"capital_inicial": cap_ini, "eventos": ev, "entrada": _epoch(c["aberta_em"]), "saida": _epoch(c["encerrada_em"]) if c.get("encerrada_em") else None,
                        "_conta": c}
    return out


def fechar_cla(clan_id: str, ini: datetime, fim: datetime, agora: datetime | None = None, emissao_restante: int | None = None) -> dict:
    """Fecha a semana de UM clã. Idempotente e recuperável: o resultado é gravado antes de qualquer crédito; recomeçar só repete créditos de chave única."""
    agora, cfg = _agora(agora), config()
    sem = semana_id(ini)
    rid = f"{sem}|{clan_id}"
    run = (banco._selecionar("clan_reserve_runs", {"id": rid}, None, limite=1) or [None])[0]
    if run and run["estado"] == "concluido":
        return {"clan_id": clan_id, "estado": "concluido", "ja_feito": True, "emitido": int(run["rendimento_total"])}
    ok_em, motivo_em = emissao_permitida(cfg, ini)
    if not ok_em:                                                    # sem emissão: nada é calculado, gravado nem creditado (nem "run" vazio)
        return {"clan_id": clan_id, "estado": "desligada", "motivo": motivo_em}
    if not run:
        contas = _contas_do_periodo(clan_id, ini, fim)
        if not contas:
            return {"clan_id": clan_id, "estado": "sem_contas"}
        teto = cfg["teto_semanal_cla"] if emissao_restante is None else min(cfg["teto_semanal_cla"], emissao_restante)
        f = RC.fechar_periodo({k: {x: v for x, v in c.items() if x != "_conta"} for k, c in contas.items()}, int(ini.timestamp()), int(fim.timestamp()), taxas(),
                              pct_individual=cfg["pct_individual"], teto_pct_conta=cfg["teto_semanal_pct_conta"], teto_total=teto)   # SemTaxa sobe: não inventa taxa
        aud = f["auditoria"]
        resultado = {cid: {"email": contas[cid]["_conta"]["email"], "aberta": contas[cid]["saida"] is None, "reinvestir": bool(contas[cid]["_conta"]["reinvestir"]), **v}
                     for cid, v in f["contas"].items()}
        novo = {"id": rid, "clan_id": clan_id, "semana": sem, "estado": "calculando", "periodo_ini": seg.iso(ini), "periodo_fim": seg.iso(fim),
                "rendimento_total": aud["W"], "individual_total": aud["individual_total"], "dividendos_total": aud["dividendos_total"],
                "auditoria": banco._js({**aud, "resultado": resultado}), "criado_em": seg.iso(agora), "concluido_em": None}
        try:
            banco._inserir("clan_reserve_runs", novo)
            run = novo
        except banco.Duplicado:                              # outro processo gravou primeiro: adota o resultado dele (nunca recalcula)
            run = banco._selecionar("clan_reserve_runs", {"id": rid}, None, limite=1)[0]
            if run["estado"] == "concluido":
                return {"clan_id": clan_id, "estado": "concluido", "ja_feito": True, "emitido": int(run["rendimento_total"])}
    aud = banco._de_js(run["auditoria"])
    taxa_txt = ",".join(sorted({t["taxa_aa"] for t in aud.get("trechos_de_taxa", [])}))
    per = (run["periodo_ini"], run["periodo_fim"])
    for cid, r in sorted(aud["resultado"].items()):
        conta = banco._selecionar("clan_reserve_accounts", {"id": cid}, None, limite=1)[0]
        base = f"{sem}:{clan_id}:{cid}"
        email = r["email"]
        if r["individual"] > 0:
            _lancar(conta, "rendimento_individual", 0, r["individual"], f"rend:{base}", agora, periodo=per, taxa=taxa_txt, origem="fechamento_semanal", ref=rid)
        if r["dividendo"] > 0:
            _lancar(conta, "dividendo", 0, r["dividendo"], f"div:{base}", agora, periodo=per, taxa=taxa_txt, origem="fechamento_semanal", ref=rid)
        if not r["aberta"]:                                   # saiu durante a semana: a parte dele vai direto para a Carteira
            tot = r["individual"] + r["dividendo"]
            if tot > 0:
                lan = _lancar(conta, "saque_rendimento", 0, -tot, f"pagsaida:{base}", agora, periodo=per, origem="pagamento_pos_saida", ref=rid)
                _creditar_saida(lan, "Rendimento da Reserva do Clã (semana da saída)", agora)
        elif r["reinvestir"] and r["individual"] > 0:
            _lancar(conta, "reinvestimento", r["individual"], -r["individual"], f"reinv:{base}", agora, periodo=(per[0], per[1]), origem="reinvestimento_automatico", ref=rid)
    banco._atualizar_n("clan_reserve_runs", {"id": rid, "estado": ("neq", "concluido")}, {"estado": "concluido", "concluido_em": seg.iso(agora)})
    return {"clan_id": clan_id, "estado": "concluido", "emitido": int(run["rendimento_total"]), "individual": int(run["individual_total"]), "dividendos": int(run["dividendos_total"])}


def clas_com_reserva(ini: datetime, fim: datetime) -> list[str]:
    """Clãs com alguma conta que existiu no período (lê TODAS as contas, página a página)."""
    return sorted({c["clan_id"] for c in banco._selecionar_todos("clan_reserve_accounts", {"aberta_em": ("lt", seg.iso(fim))}, ["clan_id", "encerrada_em"])
                   if not c.get("encerrada_em") or c["encerrada_em"] >= seg.iso(ini)})


def fechar_semana(agora: datetime | None = None) -> dict:
    """Fecha a última semana cheia para todos os clãs com Reserva. Segura para repetir (cada clã é uma unidade idempotente) e continua mesmo se um clã falhar."""
    agora = _agora(agora)
    ini, fim = periodo_semana_fechada(agora)
    cfg = config()
    ok_em, motivo_em = emissao_permitida(cfg, ini)
    if not ok_em:
        return {"semana": semana_id(ini), "clas": 0, "fechados": [], "falhas": [], "emissao": motivo_em}
    clans = clas_com_reserva(ini, fim)
    ja = sum(int(r["rendimento_total"]) for r in banco._selecionar_todos("clan_reserve_runs", {"semana": semana_id(ini), "estado": "concluido"}, ["rendimento_total"]))
    restante = max(0, cfg["emissao_max_semana_global"] - ja)
    res, falhas = [], []
    for cl in clans:
        try:
            r = fechar_cla(cl, ini, fim, agora, restante)
            restante = max(0, restante - (0 if r.get("ja_feito") else int(r.get("emitido") or 0)))
            res.append(r)
        except Exception as e:                               # um clã com problema não trava os outros; fica 'calculando' e é retomado na próxima execução
            banco.registrar_erro("clan_reserva.fechar", e)
            falhas.append({"clan_id": cl, "erro": e.__class__.__name__ + ": " + str(e)[:120]})
    return {"semana": semana_id(ini), "clas": len(clans), "fechados": res, "falhas": falhas}


# ------------------------------------------------------------------ reconciliação (recuperação de quedas no meio das sagas)
def reconciliar(agora: datetime | None = None) -> dict:
    agora, cfg = _agora(agora), config()
    desde = seg.iso(agora - timedelta(days=cfg["janela_reconciliacao_dias"]))
    feito = {"depositos": 0, "creditos": 0, "contas_fechadas": 0, "caches": 0}
    # 1) débitos de depósito na Carteira sem lançamento no livro → conclui o depósito
    for d in banco._selecionar_todos("wg_creditos", {"tipo": "reserva", "criado_em": ("gte", desde)}, ["chave", "dados", "valor"]):
        dd = banco._de_js(d.get("dados")) if d.get("dados") is not None else {}
        if dd.get("op") == "deposito" and not dd.get("estorno") and d["chave"].startswith("reserva:db:") and not _por_chave(dd["chave"]):
            if banco._selecionar("wg_creditos", {"chave": f"reserva:est:{dd['chave']}"}, ["chave"], limite=1):
                continue                                      # depósito já estornado
            _concluir_deposito(dd, agora)
            feito["depositos"] += 1
    # 2) lançamentos que pagam à Carteira sem o crédito correspondente
    for lan in banco._selecionar_todos("clan_reserve_ledger", {"criado_em": ("gte", desde), "tipo": ("in", list(TIPOS_PARA_CARTEIRA))}, None):
        if not banco._selecionar("wg_creditos", {"chave": f"reserva:cr:{lan['chave']}"}, ["chave"], limite=1) and -(lan["delta_capital"] + lan["delta_disponivel"]) > 0:
            _creditar_saida(lan, "Reserva do Clã (reconciliação)", agora)
            feito["creditos"] += 1
        elif lan["tipo"] in ("resgate_total", "resgate_expulsao"):
            c = banco._selecionar("clan_reserve_accounts", {"id": lan["conta_id"]}, ["encerrada_em"], limite=1)
            if c and not c[0]["encerrada_em"]:
                banco._atualizar_n("clan_reserve_accounts", {"id": lan["conta_id"]}, {"encerrada_em": lan["criado_em"], "atualizado": seg.iso(agora)})
                feito["contas_fechadas"] += 1
    # 3) cache de contas atrás do livro
    for c in banco._selecionar_todos("clan_reserve_accounts", {"atualizado": ("gte", desde)}, None):
        if reparar_conta(c, agora)["seq"] != c["seq"]:
            feito["caches"] += 1
    return feito


# ------------------------------------------------------------------ auditoria de integridade
def auditar(clan_id: str | None = None) -> dict:
    """Recalcula cada conta a partir do livro e aponta divergências: sequência com buracos, saldo encadeado errado, cache diferente, saldo negativo,
    e T$ em trânsito (lançamento que paga à Carteira sem o crédito). Lista vazia = íntegro."""
    f = {"clan_id": clan_id} if clan_id else None
    contas = banco._selecionar_todos("clan_reserve_accounts", f, None)
    linhas = banco._selecionar_todos("clan_reserve_ledger", f, None, ordem="seq")
    por: dict[str, list[dict]] = {}
    for r in linhas:
        por.setdefault(r["conta_id"], []).append(r)
    problemas = []
    for c in contas:
        cap = disp = 0
        rows = sorted(por.get(c["id"], []), key=lambda r: r["seq"])
        for i, r in enumerate(rows, 1):
            cap, disp = cap + int(r["delta_capital"]), disp + int(r["delta_disponivel"])
            if r["seq"] != i:
                problemas.append({"conta": c["id"], "erro": "buraco na sequência", "seq": r["seq"]})
            if (cap, disp) != (int(r["capital_apos"]), int(r["disponivel_apos"])):
                problemas.append({"conta": c["id"], "erro": "saldo encadeado diverge", "seq": r["seq"]})
            if cap < 0 or disp < 0:
                problemas.append({"conta": c["id"], "erro": "saldo negativo", "seq": r["seq"]})
        if (cap, disp) != (int(c["capital"]), int(c["disponivel"])) and not (rows and int(c["seq"]) < rows[-1]["seq"]):
            problemas.append({"conta": c["id"], "erro": "cache diverge do livro"})
    transito = 0
    for r in linhas:
        if r["tipo"] in TIPOS_PARA_CARTEIRA and -(r["delta_capital"] + r["delta_disponivel"]) > 0:
            if not banco._selecionar("wg_creditos", {"chave": f"reserva:cr:{r['chave']}"}, ["chave"], limite=1):
                transito += -(r["delta_capital"] + r["delta_disponivel"])
    return {"problemas": problemas, "em_transito": transito, "contas": len(contas), "lancamentos": len(linhas)}
