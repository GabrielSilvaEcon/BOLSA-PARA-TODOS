"""Clãs · dados de teste (só administradores): cria jogadores fictícios, um clã adversário com 5 membros e põe 5 fictícios no clã do admin.
Usa o fluxo real (criar/entrar com depósito), então tudo fica igual a um clã de verdade. Pode ser chamado de novo sem duplicar nada."""
from datetime import datetime, timedelta, timezone

import banco
import clan_servico as S

DOMINIO = "@teste.tickerhunters"
DEPOSITO = 20_000                                   # T$ 200,00 por jogador fictício
MEUS = ["Ana Touro", "Beto Candle", "Carla Pivô", "Davi Suporte", "Eva Rompimento"]
RIVAIS = ["Lobo Short", "Mia Gap", "Nico Stop", "Olga Topo", "Paulo Fundo"]
RIVAL = {"nome": "Ursos de Teste", "sigla": "URS", "lema": "Clã fictício para testar guerras",
         "descricao": "Clã de teste criado pela administração.", "publico": True, "deposito_minimo": 10_000}


def _id_rival() -> str:
    """Id do clã rival de teste (determinístico: fundador e chave fixos), para checar sem consultar o banco."""
    import hashlib
    return "c" + hashlib.sha1(f"{_email(RIVAIS[0])}|teste-rival".encode()).hexdigest()[:20]


def _email(nome: str) -> str:
    return "teste." + S.norm(nome).replace(" ", ".") + DOMINIO


def _conta(nome: str, agora: str) -> str:
    e = _email(nome)
    if not banco._selecionar("contas", {"email": e}, ["id"], limite=1):
        banco._inserir("contas", {"id": "teste-" + e.split("@")[0], "email": e, "nome": nome, "papel": "usuario", "status": "ativa",
                                  "email_verificado": 1, "provedor": "teste", "criado_em": agora})
    return e


def semear(email_admin: str, agora: datetime | None = None) -> dict:
    agora = agora or datetime.now(timezone.utc)
    iso = S._iso(agora)
    meu = S.meu_cla(email_admin)
    if not meu:
        raise S.ErroCla("Você precisa estar em um clã para receber os membros de teste.")
    meu_id = meu.get("clan_id") or meu.get("id")
    # 1) clã adversário: o primeiro fictício funda, os outros 4 entram
    rivais = [_conta(n, iso) for n in RIVAIS]
    rival = S.meu_cla(rivais[0])
    rival_id = (rival.get("clan_id") or rival.get("id")) if rival else S.criar(rivais[0], RIVAL, DEPOSITO, "teste-rival", agora)["clan_id"]
    for e in rivais[1:]:
        if not S.meu_cla(e):
            S.entrar(rival_id, e, DEPOSITO, "teste", agora)
    # 2) 5 fictícios no clã do admin (entram como convidados, valendo mesmo se o clã for fechado)
    novos = 0
    for n in MEUS:
        e = _conta(n, iso)
        if S.meu_cla(e):
            continue
        if not banco._selecionar("clan_invites", {"clan_id": meu_id, "para_email": e, "estado": "pendente"}, ["id"], limite=1):
            banco._inserir("clan_invites", {"id": f"teste|{meu_id}|{e}", "clan_id": meu_id, "de_email": email_admin, "para_email": e,
                                            "estado": "pendente", "criado_em": iso, "expira_em": S._iso(agora.replace(year=agora.year + 1))})
        S.entrar(meu_id, e, DEPOSITO, "teste", agora)
        novos += 1
    # 3) fictícios valem para a escalação (exige 7+ dias de clã) e o rival fica na fila do 5×5 para o admin achar guerra
    antigo = S._iso(agora - timedelta(days=8))
    for e in rivais + [_email(n) for n in MEUS]:
        banco._atualizar_n("clan_members", {"email": e, "ativo": 1}, {"entrada_em": antigo})
    import clan_guerra as W
    erro_fila = None
    for x in W._ativas_do_cla(rival_id):           # busca antiga já vencida (24 h) fica presa até alguém avançá-la: encerra antes
        try:
            W.avancar(x["id"], agora)
        except Exception:
            pass
    if not W._ativas_do_cla(rival_id):
        try:                                       # o painel pode não enxergar o índice de gráficos; quem confere é o servidor do jogo, na busca do admin
            W.procurar(rival_id, rivais[0], 5, agora, checar_cenarios=False)
        except Exception as e:
            erro_fila = str(e) or e.__class__.__name__
    return {"meu_cla": meu_id, "novos_no_meu_cla": novos, "cla_rival": rival_id, "rival_procurando": bool(W._ativas_do_cla(rival_id)), "erro_fila": erro_fila, "nome_rival": RIVAL["nome"],
            "membros_meu_cla": (S.cla(meu_id) or {}).get("membros"), "membros_rival": (S.cla(rival_id) or {}).get("membros")}


# ------------------------------------------------------------------ fictícios jogam sozinhos
def ficticio(email: str) -> bool:
    return str(email or "").endswith(DOMINIO)


def jogar_ficticios(bid: str, agora: datetime | None = None) -> int:
    """Na guerra em andamento (Dia 1/Dia 2), cada jogador fictício escalado joga sozinho os gráficos do dia com resultado aleatório.
    Usa o fluxo real (reserva → partida → conclusão com a pontuação do servidor). Devolve quantos gráficos foram jogados agora."""
    import random

    import clan_guerra as W
    import trader_battle as TB
    agora = agora or datetime.now(timezone.utc)
    b = W.guerra(bid)
    if b["estado"] not in ("sabado", "domingo"):
        return 0
    fakes = [r["email"] for cl in (b["a_clan"], b["b_clan"]) for r in W.roster(bid, cl) if ficticio(r["email"])]
    if not fakes:
        return 0
    por = W.config()["graficos_por_jogador"]
    feitos = {}
    for m in banco._selecionar_todos("clan_battle_matches", {"battle_id": bid, "dia": b["estado"]}, ["email", "estado"]):
        if m["estado"] != "aberta":
            feitos[m["email"]] = feitos.get(m["email"], 0) + 1
    n = 0
    for e in fakes:
        rnd = random.Random(f"{bid}|{e}|{b['estado']}")
        for _ in range(por - feitos.get(e, 0)):
            try:
                pk = W.proxima_partida(bid, e, agora)
            except S.ErroCla:
                break                                       # fora do Dia 2 (não classificado), sem tempo, ou já jogou tudo
            pid = pk["partida_id"] or ("teste-" + pk["match_id"][-16:])
            if not pk["partida_id"]:
                W.registrar_partida(pk["match_id"], e, pid)
            ops = [round(rnd.uniform(-120, 220), 2) for _ in range(rnd.randint(2, 5))]
            fin = {"pnl": round(sum(ops), 2), "n_ops": len(ops), "ops": [{"pnl": x} for x in ops]}
            W.concluir_partida(pk["match_id"], e, {"id": pid, "guerra": pk["match_id"], "resultados": {TB._chave(1, e): {"fin": fin}}}, agora)
            n += 1
    return n
