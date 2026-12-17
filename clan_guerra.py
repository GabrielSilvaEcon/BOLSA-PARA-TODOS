"""Guerras de Clãs · serviço (desafio, calendário, escalação, partidas, apuração, recompensas em T$ com orçamento, pontos permanentes, temporadas, conquistas).

PRINCÍPIOS
· Tudo no servidor: o app só mostra. O placar sai do resultado do MOTOR do jogo (partida guardada no servidor), nunca de número enviado pelo cliente.
· Mesmo capital, mesmos gráficos e mesmas regras para os dois clãs: os gráficos são sorteados e gravados pelo servidor por posição (clan_battle_scenarios);
  ninguém escolhe gráfico e cada gráfico só pode ser jogado uma vez por jogador (índice único).
· Resultado fechado é imutável: placar em tabela insert-only (gatilho), estado muda por compare-and-set e nenhuma função reabre uma guerra apurada.
· T$ só nasce de recompensa: cada emissão é uma linha insert-only (clan_battle_rewards, chave única) ANTES do crédito na Carteira, dentro do orçamento semanal e do teto
  por jogador. Pontos permanentes = soma das linhas 'pontos_guerra' (derivado, refeito do livro: repetir não soma duas vezes). O nível do clã NÃO entra na Reserva.
· Suspeita de manipulação segura as emissões (T$ e pontos) até revisão; o resultado esportivo continua registrado.
"""
from __future__ import annotations

import hashlib
import random
import uuid
from datetime import datetime, timedelta, timezone

import banco
import clan_guerra_calculo as G
import clan_servico as S
import seguranca as seg

CHAVE_CFG = "clan_guerra"
ESTADOS_ATIVOS = ("desafio", "escalacao", "sabado", "domingo", "apurando")


def config() -> dict:
    try:
        c = banco.cfg_ler_cache(CHAVE_CFG) or {}
    except Exception:
        c = {}
    return {**G.CONFIG_PADRAO, **{k: v for k, v in c.items() if k in G.CONFIG_PADRAO}}


def _iso(d): return seg.iso(d)
def _agora(a): return (a or seg.agora()).astimezone(timezone.utc)
def _utc(txt: str) -> datetime: return datetime.fromisoformat(txt.replace("Z", "+00:00"))


def fonte_cenarios(corrida: str) -> list[dict]:
    """Índice dos gráficos reais guardados ({id, ticker, de, ate}). Separado para os testes poderem trocar a fonte."""
    import trader_dados as TD
    return TD.listar_corrida(corrida)


def guerra(bid: str) -> dict:
    r = banco._selecionar("clan_battles", {"id": bid}, None, limite=1)
    if not r:
        raise S.ErroCla("Guerra não encontrada.")
    return r[0]


def _dados(b: dict) -> dict:
    return banco._de_js(b["dados"]) if b.get("dados") else {}


def _janela(b: dict) -> dict:
    d = _dados(b)["janela"]
    return {k: _utc(v) for k, v in d.items() if k != "semana"} | {"semana": d["semana"]}


def _lado(b: dict, clan_id: str) -> str:
    if clan_id == b["a_clan"]:
        return "a"
    if clan_id == b["b_clan"]:
        return "b"
    raise S.ErroCla("Este clã não participa desta guerra.")


def _ativas_do_cla(cl: str) -> list[dict]:
    out = []
    for st in ESTADOS_ATIVOS:
        for col in ("a_clan", "b_clan"):
            out += banco._selecionar("clan_battles", {col: cl, "estado": st}, ["id"], limite=3)
    return out


def _cas(b: dict, campos: dict, estado_de: tuple | str | None = None) -> bool:
    """Atualiza a guerra só se ninguém mexeu antes (versão) — e, opcionalmente, só se ainda está no estado esperado."""
    f = {"id": b["id"], "versao": b["versao"]}
    if isinstance(estado_de, str):
        f["estado"] = estado_de
    return bool(banco._atualizar_n("clan_battles", f, {**campos, "versao": b["versao"] + 1, "atualizado": _iso(seg.agora())}))


# ------------------------------------------------------------------ desafio
def desafiar(clan_a: str, autor: str, clan_b: str, formato: int, agora: datetime | None = None) -> dict:
    agora, cfg = _agora(agora), config()
    if formato not in (5, 10, 20):
        raise S.ErroCla("Formato inválido (5×5, 10×10 ou 20×20).")
    precisa = formato * cfg["graficos_por_jogador"]                # cada posição do clã joga gráficos próprios: sem repetir entre colegas
    if len(fonte_cenarios(cfg["corrida"])) < precisa:
        raise S.ErroCla(f"Ainda não há gráficos suficientes para uma guerra {formato}×{formato} sem repetir gráficos entre membros do clã. Tente um formato menor.")
    if clan_a == clan_b:
        raise S.ErroCla("Escolha outro clã.")
    ma = S.membro(clan_a, autor)
    if not ma or ma["cargo"] != "lider":
        raise S.ErroCla("Só o líder desafia outro clã.")
    ca, cb = S._cla_ativo(clan_a), S._cla_ativo(clan_b)
    j = G.semana_alvo(agora, cfg)
    if int(ca["membros"]) < formato or int(cb["membros"]) < formato:
        raise S.ErroCla(f"Os dois clãs precisam ter pelo menos {formato} membros para o formato {formato}×{formato}.")
    for cl in (clan_a, clan_b):
        if _ativas_do_cla(cl):
            raise S.ErroCla("Um dos clãs já tem desafio ou guerra em andamento.")
    bid = "w" + hashlib.sha1(f"{clan_a}|{clan_b}|{_iso(agora)}".encode()).hexdigest()[:18]
    dados = {"janela": {k: _iso(v) if isinstance(v, datetime) else v for k, v in j.items()}, "corrida": cfg["corrida"], "formato": formato}
    try:
        banco._inserir("clan_battles", {"id": bid, "semana": j["semana"], "formato": formato, "a_clan": clan_a, "b_clan": clan_b, "estado": "desafio", "origem": "desafio",
                                        "inicio_em": _iso(j["sabado"]), "fim_em": _iso(j["fim"]), "versao": 1, "criado_em": _iso(agora), "atualizado": _iso(agora), "dados": banco._js(dados)})
    except banco.Duplicado:
        ex = banco._selecionar("clan_battles", {"id": bid}, ["estado"], limite=1)
        if ex:
            raise S.ErroCla("Já existe um desafio entre esses clãs.")
        raise S.ErroCla("Um dos clãs já tem desafio ou guerra em andamento.")
    for cl in (clan_a, clan_b):                                   # corrida: dois desafios ao mesmo tempo envolvendo o mesmo clã (os índices só pegam o mesmo lado)
        if len(_ativas_do_cla(cl)) > 1:
            _cas(guerra(bid), {"estado": "cancelada", "motivo_fim": "conflito de agenda (sem penalidade)"}, "desafio")
            raise S.ErroCla("Um dos clãs já tem desafio ou guerra em andamento.")
    return {"guerra_id": bid, "semana": j["semana"], "responde_ate": _iso(j["fecha_escalacao"])}


FILA = "fila:"                                                     # b_clan de quem ainda procura adversário (único por clã: respeita o índice de guerra ativa)


def na_fila(b: dict) -> bool:
    return str(b.get("b_clan") or "").startswith(FILA)


def procurar(clan_id: str, autor: str, formato: int, agora: datetime | None = None, checar_cenarios: bool = True) -> dict:
    """Guerra por PAREAMENTO ALEATÓRIO (sem escolher o adversário): o líder entra na fila do formato; se outro clã já espera, a guerra
    começa na hora (escalação de 24 h, depois Dia 1 e Dia 2). Prefere o clã de nível mais próximo; entre iguais, o que espera há mais tempo."""
    agora, cfg = _agora(agora), config()
    if formato not in (5, 10, 20):
        raise S.ErroCla("Formato inválido (5×5, 10×10 ou 20×20).")
    if checar_cenarios and len(fonte_cenarios(cfg["corrida"])) < formato * cfg["graficos_por_jogador"]:
        raise S.ErroCla(f"Ainda não há gráficos suficientes para uma guerra {formato}×{formato}. Tente um formato menor.")
    m = S.membro(clan_id, autor)
    if not m or m["cargo"] != "lider":
        raise S.ErroCla("Só o líder procura guerra.")
    eu = S._cla_ativo(clan_id)
    if int(eu["membros"]) < formato:
        raise S.ErroCla(f"Seu clã precisa ter pelo menos {formato} membros para o formato {formato}×{formato}.")
    if _ativas_do_cla(clan_id):
        raise S.ErroCla("Seu clã já está procurando ou já está em guerra.")
    for _ in range(5):
        fila = [b for b in banco._selecionar("clan_battles", {"estado": "desafio", "origem": "automatico", "formato": formato}, None, ordem="criado_em", limite=50)
                if na_fila(b) and b["a_clan"] != clan_id and agora < _janela(b)["fecha_escalacao"]]
        if not fila:
            break
        niveis = {c["id"]: int(c.get("nivel") or 1) for c in banco._selecionar("clan_clans", {"id": ("in", [b["a_clan"] for b in fila])}, ["id", "nivel"], limite=50)}
        alvo = min(fila, key=lambda b: (abs(niveis.get(b["a_clan"], 1) - int(eu.get("nivel") or 1)), b["criado_em"]))
        j = G.semana_alvo(agora, cfg)
        dados = {**_dados(alvo), "janela": {k: _iso(v) if isinstance(v, datetime) else v for k, v in j.items()}}
        if _cas(alvo, {"b_clan": clan_id, "estado": "escalacao", "semana": j["semana"], "inicio_em": _iso(j["sabado"]), "fim_em": _iso(j["fim"]), "dados": banco._js(dados)}, "desafio"):
            return {"guerra_id": alvo["id"], "estado": "escalacao", "adversario": alvo["a_clan"]}
    j = G.semana_alvo(agora, cfg)
    bid = "w" + hashlib.sha1(f"fila|{clan_id}|{_iso(agora)}".encode()).hexdigest()[:18]
    dados = {"janela": {k: _iso(v) if isinstance(v, datetime) else v for k, v in j.items()}, "corrida": cfg["corrida"], "formato": formato}
    try:
        banco._inserir("clan_battles", {"id": bid, "semana": j["semana"], "formato": formato, "a_clan": clan_id, "b_clan": FILA + clan_id, "estado": "desafio", "origem": "automatico",
                                        "inicio_em": _iso(j["sabado"]), "fim_em": _iso(j["fim"]), "versao": 1, "criado_em": _iso(agora), "atualizado": _iso(agora), "dados": banco._js(dados)})
    except banco.Duplicado:
        raise S.ErroCla("Seu clã já está procurando ou já está em guerra.")
    return {"guerra_id": bid, "estado": "procurando"}


def responder(clan_b: str, autor: str, bid: str, aceitar: bool, agora: datetime | None = None) -> dict:
    agora = _agora(agora)
    b = guerra(bid)
    if b["b_clan"] != clan_b:
        raise S.ErroCla("Este desafio não é para o seu clã.")
    m = S.membro(clan_b, autor)
    if not m or m["cargo"] != "lider":
        raise S.ErroCla("Só o líder responde ao desafio.")
    if b["estado"] != "desafio":
        raise S.ErroCla("Este desafio já foi respondido ou expirou.")
    if agora >= _janela(b)["fecha_escalacao"]:
        _cas(b, {"estado": "cancelada", "motivo_fim": "desafio expirou"}, "desafio")
        raise S.ErroCla("O prazo para responder terminou.")
    if aceitar:
        if int(S._cla_ativo(b["b_clan"])["membros"]) < b["formato"] or int(S._cla_ativo(b["a_clan"])["membros"]) < b["formato"]:
            raise S.ErroCla("Algum clã não tem mais membros suficientes para este formato.")
        ok = _cas(b, {"estado": "escalacao"}, "desafio")
    else:
        ok = _cas(b, {"estado": "cancelada", "motivo_fim": "recusado"}, "desafio")
    if not ok:
        raise S.ErroCla("O desafio mudou enquanto você respondia; confira e tente de novo.")
    return {"estado": "escalacao" if aceitar else "cancelada"}


def cancelar_desafio(clan_a: str, autor: str, bid: str) -> dict:
    b = guerra(bid)
    m = S.membro(clan_a, autor)
    if b["a_clan"] != clan_a or not m or m["cargo"] != "lider" or b["estado"] != "desafio":
        raise S.ErroCla("Só o líder pode cancelar a busca antes de achar adversário.")
    if not _cas(b, {"estado": "cancelada", "motivo_fim": "busca cancelada" if na_fila(b) else "cancelado por quem desafiou"}, "desafio"):
        raise S.ErroCla("O desafio mudou; confira e tente de novo.")
    return {"estado": "cancelada"}


# ------------------------------------------------------------------ escalação
def _elegiveis(clan_id: str, agora: datetime, cfg: dict) -> list[dict]:
    corte = _iso(agora - timedelta(days=cfg["nova_conta_dias"]))
    ms = banco._selecionar("clan_members", {"clan_id": clan_id, "ativo": 1}, ["email", "cargo", "entrada_em"], limite=50)
    return sorted([m for m in ms if m["entrada_em"] <= corte], key=lambda m: (m["entrada_em"], m["email"]))


def sugestao(clan_id: str, agora: datetime | None = None) -> list[str]:
    """Ordem sugerida para a escalação: quem tem mais tempo de clã primeiro (critério objetivo e estável)."""
    return [m["email"] for m in _elegiveis(clan_id, _agora(agora), config())]


def roster(bid: str, clan_id: str) -> list[dict]:
    return sorted(banco._selecionar("clan_battle_rosters", {"battle_id": bid, "clan_id": clan_id, "ativo": 1}, ["email", "posicao", "origem", "substituiu", "feito_por"], limite=50),
                  key=lambda r: r["posicao"])


def escalar(bid: str, clan_id: str, autor: str, emails: list[str], agora: datetime | None = None) -> dict:
    """Define (ou troca) a escalação até o fim do prazo de escalação. Líder e oficiais. Cada troca é registrada (quem saiu, quem entrou, quem fez)."""
    agora, cfg = _agora(agora), config()
    b = guerra(bid)
    _lado(b, clan_id)
    m = S.membro(clan_id, autor)
    if not m or m["cargo"] not in ("lider", "oficial"):
        raise S.ErroCla("Só o líder e os oficiais definem a escalação.")
    if b["estado"] != "escalacao" or agora >= _janela(b)["fecha_escalacao"]:
        raise S.ErroCla("A escalação não está aberta.")
    if len(emails) != b["formato"] or len(set(emails)) != len(emails):
        raise S.ErroCla(f"Escale exatamente {b['formato']} jogadores diferentes.")
    ok = {e["email"] for e in _elegiveis(clan_id, agora, cfg)}
    ruins = [e for e in emails if e not in ok]
    if ruins:
        raise S.ErroCla(f"Só entram membros com {cfg['nova_conta_dias']}+ dias no clã. Fora da regra: {', '.join(ruins)}.")
    atual = {r["email"]: r for r in roster(bid, clan_id)}
    novos = [e for e in emails if e not in atual]
    saem = [e for e in atual if e not in emails]
    for e in saem:
        banco._atualizar_n("clan_battle_rosters", {"battle_id": bid, "clan_id": clan_id, "email": e, "ativo": 1}, {"ativo": 0})
    for i, e in enumerate(emails, 1):
        if e in atual:
            banco._atualizar_n("clan_battle_rosters", {"battle_id": bid, "clan_id": clan_id, "email": e, "ativo": 1}, {"posicao": i})
            continue
        sub = saem[novos.index(e)] if atual and novos.index(e) < len(saem) else None
        try:
            banco._inserir("clan_battle_rosters", {"id": uuid.uuid4().hex, "battle_id": bid, "clan_id": clan_id, "email": e, "posicao": i, "origem": "substituicao" if atual else "lider",
                                                   "substituiu": sub, "feito_por": autor, "criado_em": _iso(agora), "ativo": 1})
        except banco.Duplicado:
            raise S.ErroCla("Escalação alterada ao mesmo tempo por outra pessoa; recarregue.")
    if atual:
        S._historico(clan_id, autor, "escalacao_trocada", {"guerra": bid, "saiu": saem, "entrou": novos}, agora)
    return {"escalados": emails}


def _completar_escalacao(b: dict, clan_id: str, agora: datetime, cfg: dict) -> bool:
    """Na hora de fechar: completa o que faltar com os membros de mais tempo de clã. False se o clã não tem gente elegível suficiente."""
    atual = roster(b["id"], clan_id)
    ja = [r["email"] for r in atual]
    for m in _elegiveis(clan_id, agora, cfg):
        if len(ja) >= b["formato"]:
            break
        if m["email"] in ja:
            continue
        try:
            banco._inserir("clan_battle_rosters", {"id": uuid.uuid4().hex, "battle_id": b["id"], "clan_id": clan_id, "email": m["email"], "posicao": len(ja) + 1, "origem": "automatico",
                                                   "substituiu": None, "feito_por": "sistema", "criado_em": _iso(agora), "ativo": 1})
            ja.append(m["email"])
        except banco.Duplicado:
            ja.append(m["email"])
    return len(roster(b["id"], clan_id)) >= b["formato"]


# ------------------------------------------------------------------ calendário: avança a guerra (idempotente; chamado pelo job e pelas leituras)
def _criar_cenarios(b: dict, dia: str, n_pos: int, cfg: dict) -> None:
    ids = sorted(fonte_cenarios(_dados(b)["corrida"]), key=lambda x: x["id"])
    if not ids:
        raise S.ErroCla("Sem gráficos reais disponíveis para a guerra.")
    rng = random.Random(f"{b['id']}|{dia}")
    ordem = rng.sample(ids, len(ids))
    k = 0
    import trader_battle as TB
    tf = TB.CORRIDAS[_dados(b)["corrida"]]["tf"]
    for pos in range(1, n_pos + 1):
        for g in range(1, cfg["graficos_por_jogador"] + 1):
            idx = (pos - 1) * cfg["graficos_por_jogador"] + g
            x = ordem[k % len(ordem)]
            k += 1
            try:
                banco._inserir("clan_battle_scenarios", {"id": f"{b['id']}|{dia}|{idx}", "battle_id": b["id"], "dia": dia, "indice": idx, "ativo_ticker": x.get("ticker") or "",
                                                         "periodo": banco._js({"cenario_id": x["id"], "corrida": _dados(b)["corrida"], "de": x.get("de"), "ate": x.get("ate")}),
                                                         "capital": int(cfg["capital_partida"]), "tempo_grafico": tf, "taxas": banco._js({}), "criado_em": _iso(seg.agora())})
            except banco.Duplicado:
                pass


def precisa_avancar(b: dict, agora: datetime) -> bool:
    """O calendário exige alguma ação agora? Evita reler a guerra e refazer verificações em toda consulta (o hub atualiza várias vezes por minuto)."""
    e = b["estado"]
    if e in ("finalizada", "anulada", "cancelada"):
        return False
    if e == "apurando":
        return True
    fase = G.fase_no_tempo(_janela(b), agora)
    return {"desafio": fase != "escalacao", "escalacao": fase != "escalacao", "sabado": fase != "sabado", "domingo": fase != "domingo"}.get(e, True)


def avancar(bid: str, agora: datetime | None = None, b0: dict | None = None) -> dict:
    agora, cfg = _agora(agora), config()
    for volta in range(6):                               # no máximo alguns saltos de estado por chamada
        b = b0 if (volta == 0 and b0 is not None) else guerra(bid)
        e = b["estado"]
        if e in ("finalizada", "anulada", "cancelada"):
            return {"estado": e}
        j = _janela(b)
        fase = G.fase_no_tempo(j, agora)
        if e == "desafio":
            if fase != "escalacao":
                _cas(b, {"estado": "cancelada", "motivo_fim": "nenhum adversário encontrado" if na_fila(b) else "desafio expirou sem resposta"}, "desafio")
                continue
            return {"estado": e}
        if e == "escalacao":
            if fase == "escalacao":
                return {"estado": e}
            for cl in (b["a_clan"], b["b_clan"]):
                if not _completar_escalacao(b, cl, agora, cfg):
                    _cas(b, {"estado": "cancelada", "motivo_fim": f"elenco insuficiente no clã {cl} (sem penalidade)"}, "escalacao")
                    break
            else:
                if fase in ("pre",):
                    return {"estado": e}                 # escalação completa e travada; espera o sábado
                _criar_cenarios(b, "sabado", b["formato"], cfg)
                _cas(b, {"estado": "sabado"}, "escalacao")
            continue
        if e == "sabado":
            if fase == "sabado":
                return {"estado": e}
            _expirar_abertas(bid, "sabado", agora)
            _abrir_domingo(b, cfg)
            continue
        if e == "domingo":
            if fase == "domingo":
                return {"estado": e}
            _expirar_abertas(bid, "domingo", agora)
            _cas(b, {"estado": "apurando"}, "domingo")
            continue
        if e == "apurando":
            return apurar(bid, agora)
    return {"estado": guerra(bid)["estado"]}


def _expirar_abertas(bid: str, dia: str, agora: datetime) -> None:
    for m in banco._selecionar_todos("clan_battle_matches", {"battle_id": bid, "dia": dia, "estado": "aberta"}, ["id"]):
        banco._atualizar_n("clan_battle_matches", {"id": m["id"], "estado": "aberta"}, {"estado": "expirada", "finalizada_em": _iso(agora)})


def _abrir_domingo(b: dict, cfg: dict) -> None:
    k = cfg["domingo_top"][str(b["formato"])]
    dom: dict[str, list[str]] = {}
    for cl in (b["a_clan"], b["b_clan"]):
        pts: dict[str, float] = {}
        for m in banco._selecionar_todos("clan_battle_matches", {"battle_id": b["id"], "clan_id": cl, "estado": "finalizada"}, ["email", "pontos_total"]):
            pts[m["email"]] = pts.get(m["email"], 0.0) + float(m["pontos_total"])
        pos = {r["email"]: r["posicao"] for r in roster(b["id"], cl)}
        dom[cl] = [e for e, _ in sorted(pts.items(), key=lambda kv: (-kv[1], pos.get(kv[0], 99), kv[0]))][:k]       # empate: posição na escalação
    d = _dados(b)
    d["domingo"] = dom
    _criar_cenarios(b, "domingo", k, cfg)
    _cas(b, {"estado": "domingo", "dados": banco._js(d)}, "sabado")


# ------------------------------------------------------------------ partidas
def tempo_do_grafico_s(corrida: str) -> float:
    """Quanto um gráfico leva de verdade no motor: análise da estratégia + replay (candles × segundos por candle)."""
    import trader_battle as TB
    return float(TB.T_ANALISE_S + TB.spec_corrida(corrida)["n_replay"] * TB.SEG_POR_CANDLE)


def revelacao_liberada(match_id: str) -> bool:
    """Ticker e período do gráfico só podem ser mostrados quando a guerra encerrou oficialmente (finalizada, anulada ou cancelada)."""
    m = banco._selecionar("clan_battle_matches", {"id": match_id}, ["battle_id"], limite=1)
    if not m:
        return False
    b = banco._selecionar("clan_battles", {"id": m[0]["battle_id"]}, ["estado"], limite=1)
    return bool(b) and b[0]["estado"] in ("finalizada", "anulada", "cancelada")


def proxima_partida(bid: str, email: str, agora: datetime | None = None) -> dict:
    """Reserva o próximo gráfico do jogador (ou devolve o que está em andamento). Quem monta a partida no motor é a API."""
    agora, cfg = _agora(agora), config()
    avancar(bid, agora)
    b = guerra(bid)
    if b["estado"] not in ("sabado", "domingo"):
        raise S.ErroCla("A guerra não está em período de partidas.")
    dia = b["estado"]
    d = _dados(b)
    meu = next((r for cl in (b["a_clan"], b["b_clan"]) for r in roster(bid, cl) if r["email"] == email), None)
    if not meu:
        raise S.ErroCla("Você não está na escalação desta guerra.")
    cl = _clan_do(b, email)
    if not S.membro(cl, email):                                               # quem saiu ou foi expulso NÃO joga mais pelo clã (nem retoma gráfico aberto)
        S.retirar_de_guerras(cl, email, "não é mais membro do clã", agora)
        raise S.ErroCla("Você não faz mais parte do clã e saiu da escalação desta guerra.")
    if dia == "domingo":
        lista = d.get("domingo", {}).get(cl, [])
        if email not in lista:
            raise S.ErroCla("No domingo jogam só os melhores do sábado do seu clã.")
        pos = lista.index(email) + 1
    else:
        pos = meu["posicao"]
    abertas = banco._selecionar("clan_battle_matches", {"battle_id": bid, "email": email, "estado": "aberta"}, None, limite=1)
    if abertas:
        return _pacote(abertas[0], b)
    j = _janela(b)
    fim_dia = j["domingo"] if dia == "sabado" else j["fim"]
    dur = tempo_do_grafico_s(_dados(b)["corrida"])
    if agora + timedelta(seconds=dur + cfg["margem_fim_s"]) > fim_dia:       # não começa gráfico que não cabe: ele expiraria valendo 0
        raise S.ErroCla(f"Não há mais tempo para concluir um gráfico hoje: cada um leva cerca de {-(-dur // 60):.0f} min e a janela termina às {fim_dia.astimezone(G.BRT).strftime('%H:%M')} (Brasília).")
    feitas = len(banco._selecionar("clan_battle_matches", {"battle_id": bid, "email": email, "dia": dia}, ["id"], limite=50))
    g = feitas + 1
    if g > cfg["graficos_por_jogador"]:
        raise S.ErroCla("Você já jogou todos os seus gráficos deste dia.")
    idx = (pos - 1) * cfg["graficos_por_jogador"] + g
    sid = f"{bid}|{dia}|{idx}"
    mid = f"{sid}|{email}"
    try:
        banco._inserir("clan_battle_matches", {"id": mid, "battle_id": bid, "scenario_id": sid, "clan_id": cl, "email": email, "partida_id": "", "estado": "aberta", "posicao": pos, "dia": dia,
                                               "resultado_liquido": 0, "drawdown": 0, "ops_lucrativas": 0, "n_ops": 0, "retorno_pct": 0, "aproveitamento": 0, "pontos_estrategicos": 0,
                                               "pontos_total": 0, "iniciada_em": _iso(agora), "finalizada_em": None, "dados": banco._js({})})
    except banco.Duplicado:
        pass                                                              # outro clique/aba reservou um gráfico ao mesmo tempo: devolve a reserva que ficou (uma só aberta por jogador)
    ab = banco._selecionar("clan_battle_matches", {"battle_id": bid, "email": email, "estado": "aberta"}, None, limite=1)
    return _pacote(ab[0] if ab else banco._selecionar("clan_battle_matches", {"id": mid}, None, limite=1)[0], b)


def _clan_do(b: dict, email: str) -> str:
    for cl in (b["a_clan"], b["b_clan"]):
        if any(r["email"] == email for r in roster(b["id"], cl)):
            return cl
    raise S.ErroCla("Você não está na escalação desta guerra.")


def _pacote(m: dict, b: dict) -> dict:
    sc = banco._selecionar("clan_battle_scenarios", {"id": m["scenario_id"]}, None, limite=1)[0]
    per = banco._de_js(sc["periodo"])
    return {"match_id": m["id"], "scenario_id": sc["id"], "cenario_id": per["cenario_id"], "corrida": per["corrida"], "capital": sc["capital"] / 100, "dia": m["dia"],
            "partida_id": m["partida_id"], "estado": m["estado"], "indice": sc["indice"]}


def registrar_partida(match_id: str, email: str, pid: str) -> bool:
    return bool(banco._atualizar_n("clan_battle_matches", {"id": match_id, "email": email, "estado": "aberta", "partida_id": ""}, {"partida_id": pid}))


def concluir_partida(match_id: str, email: str, p: dict, agora: datetime | None = None) -> dict:
    """Chamada quando o MOTOR fecha a partida: lê o resultado que o próprio servidor calculou e grava a pontuação (uma vez; fora do prazo vale 0)."""
    agora, cfg = _agora(agora), config()
    r = banco._selecionar("clan_battle_matches", {"id": match_id}, None, limite=1)
    if not r or r[0]["email"] != email:
        raise S.ErroCla("Partida de guerra não encontrada.")
    m = r[0]
    if m["estado"] != "aberta":
        return {"estado": m["estado"], "ja_registrada": True}
    if m["partida_id"] != p.get("id") or p.get("guerra") != match_id:
        raise S.ErroCla("Esta partida não pertence a este gráfico de guerra.")
    b = guerra(m["battle_id"])
    j = _janela(b)
    fim_dia = j["domingo"] if m["dia"] == "sabado" else j["fim"]
    import trader_battle as TB
    fin = ((p.get("resultados") or {}).get(TB._chave(1, email)) or {}).get("fin")
    if agora >= fim_dia or not fin or b["estado"] not in ("sabado", "domingo"):
        banco._atualizar_n("clan_battle_matches", {"id": match_id, "estado": "aberta"}, {"estado": "expirada" if agora >= fim_dia else "desistiu", "finalizada_em": _iso(agora)})
        return {"estado": "expirada" if agora >= fim_dia else "desistiu"}
    cap = banco._selecionar("clan_battle_scenarios", {"id": m["scenario_id"]}, ["capital"], limite=1)[0]["capital"] / 100
    s = G.pontuar_grafico(fin, cap, cfg)
    ok = banco._atualizar_n("clan_battle_matches", {"id": match_id, "estado": "aberta"},
                            {"estado": "finalizada", "resultado_liquido": s["liquido"], "drawdown": s["drawdown"], "ops_lucrativas": s["ops_lucrativas"], "n_ops": s["n_ops"],
                             "retorno_pct": s["retorno_pct"], "aproveitamento": s["aproveitamento"], "pontos_estrategicos": s["bonus"], "pontos_total": s["total"], "finalizada_em": _iso(agora)})
    return {"estado": "finalizada" if ok else "ja_registrada", "pontos": s["total"]}


# ------------------------------------------------------------------ apuração
def _score_de(m: dict) -> dict:
    return {"jogado": True, "liquido": float(m["resultado_liquido"]), "bonus": float(m["pontos_estrategicos"]), "total": float(m["pontos_total"]), "n_ops": m["n_ops"],
            "ops_lucrativas": m["ops_lucrativas"], "drawdown": float(m["drawdown"]), "retorno_pct": float(m["retorno_pct"]), "aproveitamento": float(m["aproveitamento"])}


def _esperadas(b: dict, cfg: dict) -> int:
    return (b["formato"] + cfg["domingo_top"][str(b["formato"])]) * cfg["graficos_por_jogador"]


def apurar(bid: str, agora: datetime | None = None) -> dict:
    """Fecha a guerra: placar de cada clã, resultado, suspeitas e efeitos (pontos, T$, temporada, conquistas). Idempotente; resultado fechado nunca é recalculado."""
    agora, cfg = _agora(agora), config()
    b = guerra(bid)
    if b["estado"] in ("finalizada", "anulada"):
        return {"estado": b["estado"], "ja_apurada": True}
    if b["estado"] != "apurando":
        raise S.ErroCla("A guerra ainda não terminou.")
    _expirar_abertas(bid, "sabado", agora)
    _expirar_abertas(bid, "domingo", agora)
    ms = banco._selecionar_todos("clan_battle_matches", {"battle_id": bid, "estado": "finalizada"}, None)
    por = {b["a_clan"]: {}, b["b_clan"]: {}}
    for m in ms:
        por[m["clan_id"]][f"{m['dia']}:{m['posicao']}:{m['scenario_id'].rsplit('|', 1)[-1]}"] = _score_de(m)
    esp = _esperadas(b, cfg)
    placar = {cl: G.placar_cla(list(por[cl].values()), esp) for cl in por}
    res = G.resultado(placar[b["a_clan"]], placar[b["b_clan"]], cfg)
    cap = float(cfg["capital_partida"]) / 100
    hist = banco._selecionar("clan_battles", {"a_clan": b["a_clan"], "b_clan": b["b_clan"], "estado": "finalizada", "criado_em": ("gte", _iso(agora - timedelta(days=cfg["cooldown_mesmo_par_dias"])))}, ["id"], limite=20)
    hist += banco._selecionar("clan_battles", {"a_clan": b["b_clan"], "b_clan": b["a_clan"], "estado": "finalizada", "criado_em": ("gte", _iso(agora - timedelta(days=cfg["cooldown_mesmo_par_dias"])))}, ["id"], limite=20)
    flags = G.suspeitas(por[b["a_clan"]], por[b["b_clan"]], cap, len([h for h in hist if h["id"] != bid]), cfg) if res["estado"] != "anulada" else []
    for cl, pl in placar.items():
        try:
            banco._inserir("clan_battle_scores", {"id": f"{bid}|{cl}", "battle_id": bid, "clan_id": cl, "pontos_liquidos": int(round(pl["liquido"])), "pontos_estrategicos": pl["bonus"],
                                                  "drawdown": pl["drawdown"], "ops_lucrativas": pl["ops_lucrativas"], "jogadas": pl["jogadas"], "esperadas": pl["esperadas"],
                                                  "participacao": pl["participacao"], "total": pl["total"], "auditoria": banco._js(pl), "calculado_em": _iso(agora)})
        except banco.Duplicado:
            pass
    venc = {"a": b["a_clan"], "b": b["b_clan"]}.get(res["vencedor"])
    d = _dados(b)
    d.update({"resultado": res, "suspeitas": flags, "revisao": "pendente" if flags else None, "contabilizada": False})
    novo = "anulada" if res["estado"] == "anulada" else "finalizada"
    if _cas(b, {"estado": novo, "vencedor": venc, "motivo_fim": res["criterio"], "dados": banco._js(d)}, "apurando"):
        S._historico(b["a_clan"], b["a_clan"], "guerra_" + novo, {"guerra": bid, "contra": b["b_clan"], "criterio": res["criterio"]}, agora)
        S._historico(b["b_clan"], b["b_clan"], "guerra_" + novo, {"guerra": bid, "contra": b["a_clan"], "criterio": res["criterio"]}, agora)
    if novo == "finalizada" and not flags:
        efeitos(bid, agora)
    return {"estado": novo, "vencedor": venc, "criterio": res["criterio"], "suspeitas": flags}


def abrir_investigacao(bid: str, admin: str, motivo: str, agora: datetime | None = None) -> dict:
    """Retém pontos e T$ de uma guerra enquanto houver investigação (mesmo sem suspeita automática). O resultado esportivo continua valendo. Fica auditado nos dois clãs."""
    agora = _agora(agora)
    b = guerra(bid)
    d = _dados(b)
    if b["estado"] != "finalizada" or d.get("revisao") in ("pendente",):
        raise S.ErroCla("A guerra precisa estar finalizada e fora de revisão.")
    if len(str(motivo or "").strip()) < 10:
        raise S.ErroCla("Descreva o motivo da investigação.")
    d["revisao"] = "pendente"
    d.setdefault("suspeitas", [])
    d["investigacao"] = {"por": admin, "motivo": str(motivo)[:300], "em": _iso(agora)}
    if not _cas(b, {"dados": banco._js(d)}, "finalizada"):
        raise S.ErroCla("A guerra mudou; tente de novo.")
    for cl in (b["a_clan"], b["b_clan"]):
        S._historico(cl, admin, "investigacao_aberta", {"guerra": bid, "motivo": str(motivo)[:200]}, agora)
    return {"revisao": "pendente"}


def liberacao_financeira(b: dict) -> str:
    """Estado da liberação de pontos e T$, SEPARADO do resultado esportivo: ok | retida_investigacao | negada | liberada_apos_revisao."""
    r = _dados(b).get("revisao")
    return {"pendente": "retida_investigacao", "negada": "negada", "liberada": "liberada_apos_revisao"}.get(r, "ok")


def liberar_revisao(bid: str, admin: str, aprovar: bool, agora: datetime | None = None) -> dict:
    """Decisão humana sobre uma guerra com suspeita: aprovar libera pontos e T$; negar mantém só o resultado esportivo (nenhuma emissão)."""
    agora = _agora(agora)
    b = guerra(bid)
    d = _dados(b)
    if b["estado"] != "finalizada" or d.get("revisao") != "pendente":
        raise S.ErroCla("Esta guerra não está aguardando revisão.")
    d["revisao"] = "liberada" if aprovar else "negada"
    d["revisado_por"] = admin
    d["revisado_em"] = _iso(agora)
    if not _cas(b, {"dados": banco._js(d)}, "finalizada"):
        raise S.ErroCla("A guerra mudou; tente de novo.")
    for cl in (b["a_clan"], b["b_clan"]):
        S._historico(cl, admin, "revisao_" + d["revisao"], {"guerra": bid, "suspeitas": d.get("suspeitas")}, agora)       # toda decisão fica na trilha dos dois clãs
    if aprovar:
        efeitos(bid, agora)
    return {"revisao": d["revisao"]}


# ------------------------------------------------------------------ efeitos (pontos, temporada, conquistas, T$)
def _pts_semana(chave_cl: str) -> dict:
    return config()["pontos_permanentes"]


def _resultado_do_cla(b: dict, cl: str) -> str:
    if not b["vencedor"]:
        return "empate"
    return "vitoria" if b["vencedor"] == cl else "derrota"


def efeitos(bid: str, agora: datetime | None = None) -> dict:
    agora, cfg = _agora(agora), config()
    b = guerra(bid)
    d = _dados(b)
    if b["estado"] != "finalizada" or d.get("revisao") in ("pendente", "negada"):
        return {"emitido": False}
    for cl in (b["a_clan"], b["b_clan"]):
        r = _resultado_do_cla(b, cl)
        v = cfg["pontos_permanentes"][r]
        _linha_recompensa(bid, cl, None, "pontos_guerra", int(v), f"pts:{bid}:{cl}", "", {"resultado": r}, agora)
        recalcular_cla(cl, agora)
    n = _pagar_ts(b, d, cfg, agora)
    return {"emitido": True, "recompensas_ts": n}


def _linha_recompensa(bid: str, cl: str, email: str | None, tipo: str, valor: int, chave: str, semana: str, dados: dict, agora: datetime) -> bool:
    try:
        banco._inserir("clan_battle_rewards", {"id": uuid.uuid4().hex, "battle_id": bid, "clan_id": cl, "email": email, "tipo": tipo, "valor": int(valor), "semana": semana,
                                               "chave": chave, "criado_em": _iso(agora), "dados": banco._js(dados)})
        return True
    except banco.Duplicado:
        return False


def _pagar_ts(b: dict, d: dict, cfg: dict, agora: datetime) -> int:
    """T$ por jogador elegível: valor por resultado, limitado pelo orçamento semanal global e pelo teto por jogador. Linha de emissão ANTES do crédito. Sob trava da semana."""
    import wallet_game as WG
    sem = d["janela"]["semana"]
    pagos = 0
    with WG.trava(f"__guerra__:{sem}", espera=10.0):
        usado = sum(int(r["valor"]) for r in banco._selecionar_todos("clan_battle_rewards", {"tipo": "ts", "semana": sem}, ["valor"]))
        for cl in (b["a_clan"], b["b_clan"]):
            res = _resultado_do_cla(b, cl)
            base = int(cfg[{"vitoria": "recompensa_vitoria", "empate": "recompensa_empate", "derrota": "recompensa_derrota"}[res]])
            jogados: dict[str, int] = {}
            for m in banco._selecionar_todos("clan_battle_matches", {"battle_id": b["id"], "clan_id": cl, "estado": "finalizada"}, ["email"]):
                jogados[m["email"]] = jogados.get(m["email"], 0) + 1
            for email in sorted(e for e, n in jogados.items() if n >= cfg["min_partidas_jogador"]):
                chave = f"ts:{b['id']}:{email}"
                if banco._selecionar("clan_battle_rewards", {"chave": chave}, ["id"], limite=1):
                    continue
                ja_jog = sum(int(r["valor"]) for r in banco._selecionar("clan_battle_rewards", {"tipo": "ts", "email": email, "semana": sem}, ["valor"], limite=200))
                v = max(0, min(base, cfg["orcamento_semanal"] - usado, cfg["teto_jogador_semana"] - ja_jog))
                motivo = "ok" if v == base else ("sem_orcamento" if cfg["orcamento_semanal"] - usado < base else "teto_jogador")
                if _linha_recompensa(b["id"], cl, email, "ts", v, chave, sem, {"resultado": res, "base": base, "motivo": motivo}, agora):
                    usado += v
                    pagos += 1 if v else 0
    reconciliar_recompensas(agora)
    return pagos


def reconciliar_recompensas(agora: datetime | None = None, dias: int = 14) -> int:
    """Credita na Carteira as emissões gravadas que ainda não viraram crédito (queda entre a linha e o crédito). Idempotente pela chave do crédito."""
    import wallet_game as WG
    agora = _agora(agora)
    n = 0
    for r in banco._selecionar("clan_battle_rewards", {"tipo": "ts", "criado_em": ("gte", _iso(agora - timedelta(days=dias)))}, None, limite=20000):
        if int(r["valor"]) <= 0 or not r["email"]:
            continue
        ck = f"guerra:{r['chave']}"
        if WG._inserir_credito(r["email"], _conta_wallet(r["email"]), ck, "guerra", int(r["valor"]) / 100, agora.astimezone(G.BRT).date().isoformat(),
                               "Recompensa de guerra de clãs", {"guerra": r["battle_id"], "recompensa": r["id"]}, agora):
            n += 1
    return n


def _conta_wallet(email: str) -> str:
    import trader_carteira as TCA
    return TCA.conta_id(email) or email


def recalcular_cla(cl: str, agora: datetime | None = None) -> dict:
    """Refaz do livro/histórico (idempotente): pontos permanentes e nível, estatísticas da temporada, divisão e conquistas."""
    agora, cfg = _agora(agora), config()
    pts = sum(int(r["valor"]) for r in banco._selecionar_todos("clan_battle_rewards", {"clan_id": cl, "tipo": "pontos_guerra"}, ["valor"]))
    banco._atualizar_n("clan_clans", {"id": cl}, {"pontos_guerra": pts, "nivel": S.nivel_por_pontos(pts), "atualizado": _iso(agora)})
    bs = [x for x in banco._selecionar("clan_battles", {"a_clan": cl, "estado": "finalizada"}, None, limite=500) + banco._selecionar("clan_battles", {"b_clan": cl, "estado": "finalizada"}, None, limite=500)
          if _dados(x).get("revisao") not in ("pendente", "negada")]
    bs.sort(key=lambda x: x["inicio_em"])
    temporada_atual = G.temporada_de(agora)
    por_temp: dict[str, dict] = {}
    seq = melhor = 0
    vit = 0
    perfeitas = 0
    scores = {s["battle_id"]: s for s in banco._selecionar_todos("clan_battle_scores", {"clan_id": cl}, ["battle_id", "participacao"])}
    for x in bs:
        t = G.temporada_de(_utc(x["inicio_em"]))
        st = por_temp.setdefault(t, {"pontos": 0, "guerras": 0, "vitorias": 0, "empates": 0, "derrotas": 0})
        r = _resultado_do_cla(x, cl)
        st["guerras"] += 1
        st[{"vitoria": "vitorias", "empate": "empates", "derrota": "derrotas"}[r]] += 1
        st["pontos"] += cfg["pontos_temporada"][r]
        seq = seq + 1 if r == "vitoria" else 0
        melhor = max(melhor, seq)
        vit += 1 if r == "vitoria" else 0
        perfeitas += 1 if float((scores.get(x["id"]) or {}).get("participacao") or 0) >= 100 else 0
    for t, st in por_temp.items():
        linha = {**st, "divisao": G.divisao(st["pontos"], cfg), "atualizado": _iso(agora)}
        if not banco._atualizar_n("clan_season_stats", {"id": f"{t}|{cl}"}, linha):
            try:
                banco._inserir("clan_season_stats", {"id": f"{t}|{cl}", "clan_id": cl, "temporada": t, **linha})
            except banco.Duplicado:
                banco._atualizar_n("clan_season_stats", {"id": f"{t}|{cl}"}, linha)
    total = {"guerras": len(bs), "vitorias": vit, "melhor_sequencia": melhor, "participacao_total": perfeitas}
    for chave in G.conquistas(total):
        try:
            banco._inserir("clan_achievements", {"id": f"{cl}|{chave}", "clan_id": cl, "chave": chave, "em": _iso(agora)})
        except banco.Duplicado:
            pass
    return {"pontos": pts, "nivel": S.nivel_por_pontos(pts), "temporada": por_temp.get(temporada_atual)}


# ------------------------------------------------------------------ consultas
def _placar_vivo(bid: str, b: dict, cfg: dict) -> dict:
    ms = banco._selecionar_todos("clan_battle_matches", {"battle_id": bid, "estado": "finalizada"}, None)
    esp = _esperadas(b, cfg)
    return {cl: G.placar_cla([_score_de(m) for m in ms if m["clan_id"] == cl], esp) for cl in (b["a_clan"], b["b_clan"])}


def detalhe(bid: str, email: str, agora: datetime | None = None, batalha: dict | None = None, meu_clan: str | None = None) -> dict:
    """Visível aos membros dos dois clãs: andamento/resultado por clã. Pontuação individual: só do próprio clã.
    Consultas (hub atualizando a cada 30 s): guerra (se não vier pronta) + clã do jogador (se não vier validado) + partidas + escalação + nomes."""
    agora, cfg = _agora(agora), config()
    b = batalha if batalha is not None else guerra(bid)
    if precisa_avancar(b, agora):
        avancar(bid, agora, b)
        b = guerra(bid)
    cl = meu_clan
    if cl is None:
        m = S.meu_cla(email)
        cl = m["clan_id"] if m and m["clan_id"] in (b["a_clan"], b["b_clan"]) else None
    if cl not in (b["a_clan"], b["b_clan"]):
        raise S.ErroCla("Só membros dos clãs desta guerra veem os detalhes.")
    d = _dados(b)
    ativo = b["estado"] not in ("desafio", "cancelada")
    ms = banco._selecionar_todos("clan_battle_matches", {"battle_id": bid}, ["clan_id", "email", "dia", "estado", "pontos_total", "resultado_liquido", "drawdown", "ops_lucrativas", "n_ops",
                                                                         "pontos_estrategicos", "retorno_pct", "aproveitamento", "finalizada_em"]) if ativo else []
    nomes = {c["id"]: c for c in banco._selecionar("clan_clans", {"id": ("in", [b["a_clan"], b["b_clan"]])}, ["id", "nome", "sigla"], limite=2)}
    esp = _esperadas(b, cfg)
    out = {"id": bid, "estado": b["estado"], "formato": b["formato"], "semana": b["semana"], "a": b["a_clan"], "b": b["b_clan"], "vencedor": b["vencedor"], "motivo": b["motivo_fim"],
           "inicio": b["inicio_em"], "fim": b["fim_em"], "procurando": na_fila(b),
           "placar": {c: G.placar_cla([_score_de(m) for m in ms if m["clan_id"] == c and m["estado"] == "finalizada"], esp) for c in (b["a_clan"], b["b_clan"])} if ativo else None,
           "suspeita_em_revisao": d.get("revisao") == "pendente", "liberacao_financeira": liberacao_financeira(b), "orcamento_ativo": cfg["orcamento_semanal"] > 0, "meu_cla": cl,
           "graficos_por_dia": cfg["graficos_por_jogador"], "classificados_domingo": (d.get("domingo") or {}).get(cl), "resultado": d.get("resultado"),
           "clas": {c: {"nome": (nomes.get(c) or {}).get("nome"), "sigla": (nomes.get(c) or {}).get("sigla")} for c in (b["a_clan"], b["b_clan"])}}
    if ativo:
        out["serie"] = serie_placar(ms, (b["a_clan"], b["b_clan"]))
    if b["estado"] in ("escalacao", "sabado", "domingo", "apurando", "finalizada", "anulada"):
        out["escalacao"] = [{"email": r["email"], "posicao": r["posicao"], "origem": r["origem"]} for r in roster(bid, cl)]
        por: dict[str, dict] = {}
        for m in ms:
            if m["clan_id"] != cl:
                continue
            x = por.setdefault(m["email"], {"jogadas": 0, "pontos": 0.0})
            if m["estado"] == "finalizada":
                x["jogadas"] += 1
                x["pontos"] = round(x["pontos"] + float(m["pontos_total"]), 2)
        out["jogadores"] = [{"email": e, **v} for e, v in sorted(por.items())]
    return out


SERIE_MAX = 120


def serie_placar(ms: list[dict], clas: tuple) -> dict:
    """Gráfico da guerra: para cada clã, o placar acumulado depois de cada gráfico jogado ([quando, total]). Só o total do clã (o mesmo placar que os dois já veem),
    sem nada individual. Muitos pontos: fica com os últimos SERIE_MAX (o último sempre igual ao placar)."""
    out = {}
    for cl in clas:
        acc, pts = 0.0, []
        for m in sorted((m for m in ms if m["clan_id"] == cl and m["estado"] == "finalizada" and m.get("finalizada_em")), key=lambda m: m["finalizada_em"]):
            acc = round(acc + float(m["pontos_total"]), 2)
            pts.append([m["finalizada_em"], acc])
        out[cl] = pts[-SERIE_MAX:]
    return out


def historico(clan_id: str, email: str, limite: int = 20) -> list[dict]:
    if not S.membro(clan_id, email):
        raise S.ErroCla("Só membros veem o histórico de guerras.")
    bs = banco._selecionar("clan_battles", {"a_clan": clan_id}, None, ordem="inicio_em", desc=True, limite=limite) + banco._selecionar("clan_battles", {"b_clan": clan_id}, None, ordem="inicio_em", desc=True, limite=limite)
    bs = [x for x in bs if not na_fila(x)]                  # busca que nunca achou adversário não é guerra
    bs.sort(key=lambda x: x["inicio_em"] or "", reverse=True)
    out = []
    eu = S.cla(clan_id) or {}
    ids = [x["id"] for x in bs[:limite]]
    pts: dict = {}
    if ids:                                                # placar gravado na apuração (clan_battle_scores): uma consulta para todas
        try:
            for r in banco._selecionar("clan_battle_scores", {"battle_id": ("in", ids)}, ["battle_id", "clan_id", "total"], limite=2 * len(ids)):
                pts[(r["battle_id"], r["clan_id"])] = r["total"]
        except Exception:
            pts = {}
    for x in bs[:limite]:
        adv = x["b_clan"] if x["a_clan"] == clan_id else x["a_clan"]
        c = S.cla(adv)
        out.append({"id": x["id"], "estado": x["estado"], "formato": x["formato"], "semana": x["semana"], "adversario": (c or {}).get("nome"), "resultado": _resultado_do_cla(x, clan_id) if x["estado"] == "finalizada" else x["estado"],
                    "motivo": x["motivo_fim"], "inicio": x["inicio_em"], "meu_nome": eu.get("nome"), "meu_brasao": eu.get("brasao"), "adv_brasao": (c or {}).get("brasao"),
                    "meu_placar": pts.get((x["id"], clan_id)), "adv_placar": pts.get((x["id"], adv))})
    return out


def ranking_temporada(temporada: str | None = None, limite: int = 50, agora: datetime | None = None) -> dict:
    t = temporada or G.temporada_de(_agora(agora))
    rows = banco._selecionar("clan_season_stats", {"temporada": t}, ["clan_id", "pontos", "guerras", "vitorias", "empates", "derrotas", "divisao"], ordem="pontos", desc=True, limite=max(1, min(int(limite), 100)))
    nomes = {c["id"]: c for c in banco._selecionar("clan_clans", {"id": ("in", [r["clan_id"] for r in rows])}, ["id", "nome", "sigla", "nivel", "pontos_guerra", "brasao"], limite=100)} if rows else {}
    rows.sort(key=lambda r: (-r["pontos"], -r["vitorias"], r["clan_id"]))
    return {"temporada": t, "itens": [{"posicao": i, **r, "nome": (nomes.get(r["clan_id"]) or {}).get("nome"), "sigla": (nomes.get(r["clan_id"]) or {}).get("sigla"),
                                       "nivel": (nomes.get(r["clan_id"]) or {}).get("nivel"), "brasao": (nomes.get(r["clan_id"]) or {}).get("brasao")} for i, r in enumerate(rows, 1)]}


def conquistas_do_cla(clan_id: str) -> list[dict]:
    return [{"chave": r["chave"], "nome": G.NOMES_CONQUISTAS.get(r["chave"], r["chave"]), "em": r["em"]} for r in banco._selecionar("clan_achievements", {"clan_id": clan_id}, None, ordem="em", limite=50)]


def _contra_teste(b: dict) -> bool:
    import clan_teste
    return clan_teste._id_rival() in (b["a_clan"], b["b_clan"])


def _fictios_jogam(bid: str, agora: datetime | None) -> None:
    """Contas de TESTE (clan_teste) jogam sozinhas; para jogadores reais não faz nada. Nunca derruba a tela por causa disso."""
    try:
        import clan_teste
        clan_teste.jogar_ficticios(bid, agora)
    except Exception as e:
        banco.registrar_erro("clan_guerra.ficticios", e)


def guerra_atual(clan_id: str, email: str, agora: datetime | None = None) -> dict | None:
    """Guerra viva do clã com UMA consulta por lado (estado em lista) e a linha já carregada passada adiante."""
    if not S.membro(clan_id, email):
        raise S.ErroCla("Só membros veem a guerra do clã.")
    for col in ("a_clan", "b_clan"):
        r = banco._selecionar("clan_battles", {col: clan_id, "estado": ("in", list(ESTADOS_ATIVOS))}, None, limite=1)
        if r:
            if r[0]["estado"] in ("sabado", "domingo") and _contra_teste(r[0]):
                _fictios_jogam(r[0]["id"], agora)
                r = banco._selecionar("clan_battles", {"id": r[0]["id"]}, None, limite=1)
            return detalhe(r[0]["id"], email, agora, batalha=r[0], meu_clan=clan_id)
    return None


# ------------------------------------------------------------------ job
def processar(agora: datetime | None = None) -> dict:
    """Job: avança guerras ativas pelo calendário, apura as que terminaram e credita recompensas pendentes. Um erro numa guerra não para as outras."""
    agora = _agora(agora)
    out = {"avancadas": 0, "erros": 0}
    ids = {r["id"] for st in ESTADOS_ATIVOS for r in banco._selecionar_todos("clan_battles", {"estado": st}, ["id"])}
    for bid in sorted(ids):
        try:
            avancar(bid, agora)
            b = guerra(bid)
            if _contra_teste(b):
                _fictios_jogam(bid, agora)
            out["avancadas"] += 1
        except Exception as e:
            banco.registrar_erro("clan_guerra.processar", e)
            out["erros"] += 1
    for b in banco._selecionar_todos("clan_battles", {"estado": "finalizada", "criado_em": ("gte", _iso(agora - timedelta(days=14)))}, ["id", "dados"]):
        d = banco._de_js(b["dados"]) if b.get("dados") else {}
        if d.get("revisao") not in ("pendente", "negada"):
            try:
                efeitos(b["id"], agora)                     # completa o que uma queda tenha deixado pela metade (tudo idempotente)
            except Exception as e:
                banco.registrar_erro("clan_guerra.efeitos", e)
                out["erros"] += 1
    out["creditos"] = reconciliar_recompensas(agora)
    return out


def balanco_emissao(semana: str) -> dict:
    """Indicador para monitorar inflação: T$ emitido por guerras na semana, uso do orçamento e quantos pagamentos foram limitados por teto/orçamento."""
    cfg = config()
    rs = banco._selecionar_todos("clan_battle_rewards", {"tipo": "ts", "semana": semana}, ["valor", "dados"])
    emitido = sum(int(r["valor"]) for r in rs)
    lim = sum(1 for r in rs if banco._de_js(r["dados"]).get("motivo") in ("sem_orcamento", "teto_jogador"))
    return {"semana": semana, "emitido": emitido, "orcamento": cfg["orcamento_semanal"], "uso_pct": round(emitido / cfg["orcamento_semanal"] * 100, 2) if cfg["orcamento_semanal"] else 0.0,
            "pagamentos": len(rs), "limitados": lim}
