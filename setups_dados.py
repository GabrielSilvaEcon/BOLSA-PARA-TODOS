"""Setups colecionáveis · leitura e gravação no banco e ligação com os baús e com a partida X1.

- Coleção de cada pessoa: banco.sis_estado (chave CH_COLECAO), separada da coleção de cartas. Toda mudança passa pelas regras de setups.py.
- O que foi conquistado fica para sempre; só se equipa o setup cuja carta a pessoa tem. Os setups equipados (até 3) valem sozinhos nas partidas X1 (congelados no começo).
"""
from __future__ import annotations

import functools
import threading

import banco
import cartas_dados as CD
import setups as SU
from paralelo import paralelo

CH_COLECAO = "setups_colecao"
PRESENTE_ID = "setup_classico"        # o setup de boas-vindas: o mais simples, para todo mundo começar com um
PRESENTE_REF = "presente:inicial"


_TRAVA_COPIAS = threading.RLock()          # uma mudança de cópias por vez: numa troca, as duas coleções mudam juntas


def _uma_por_vez(f):
    @functools.wraps(f)
    def g(*a, **k):
        with _TRAVA_COPIAS:
            return f(*a, **k)
    return g


def _em_dia(bruto) -> dict:
    """A coleção conferida, com a proposta de troca vencida já desfeita (a carta aparece de volta na hora, sem depender de tarefa agendada)."""
    doc = SU.normalizar(bruto)
    SU.vencer_troca(doc, CD._agora_iso())
    return doc


def ler(email: str) -> dict:
    """Leitura para MOSTRAR (telas, setups equipados): se o banco falhar devolve uma coleção vazia, para a tela não quebrar. NUNCA use para gravar de volta."""
    try:
        return _em_dia(banco.sis_estado_ler(email, CH_COLECAO))
    except Exception:
        return SU.colecao_vazia()


def ler_para_gravar(email: str) -> dict:
    """Leitura de quem vai gravar de volta (ler, mudar, gravar): se o banco falhar, LEVANTA o erro em vez de devolver uma coleção vazia. Antes, uma falha passageira
    de leitura fazia a gravação seguinte trocar TODO o histórico (conquistas, setups em uso e estatísticas) por só a última partida."""
    return _em_dia(banco.sis_estado_ler(email, CH_COLECAO))


def gravar(email: str, doc: dict) -> None:
    banco.sis_estado_gravar(email, CH_COLECAO, doc)


def equipados(email: str) -> list[str]:
    """Os setups equipados (até 3), já conferidos contra as cartas que a pessoa realmente tem (a conferência é de `normalizar`)."""
    return ler(email)["equipados"]


def niveis_equipados(email: str) -> dict:
    """Nível (1..5) de cada carta equipada: congelado no começo da partida para o bônus de nível."""
    d = ler(email)
    return {sid: SU.nivel(d, sid) for sid in d["equipados"]}


def _visao(s: dict, doc: dict) -> dict:
    meu = doc["itens"].get(s["id"]) or {}
    return {**s, "desde": meu.get("desde"), "origem": meu.get("origem") or "liberado", "equipado": s["id"] in doc["equipados"],
            "estatisticas": SU.estatisticas(doc, s["id"])}


def trofeus(email: str) -> int:
    """Os troféus que abrem setups novos: o recorde da vida. A virada da temporada zera os troféus, mas não fecha o que já abriu."""
    import caminho_liga as CL
    import trofeus as TF
    try:
        bruto = banco.sis_estado_ler(email, "trofeus") or {}
        d = TF.sanear(bruto, str(bruto.get("temp") or ""))[0]
        return max(CL.recorde(d, j) for j in TF.JOGOS)
    except Exception:
        return 0


def _mil(n: float) -> str:
    return f"{int(-(-n // 1)):,}".replace(",", ".")


def _bloqueado(s: dict, doc: dict, rec: int) -> dict:
    import trofeus as TF
    m = SU.trofeus_de(s["id"])
    return {"id": s["id"], "nome": s["nome"], "tipo": s.get("tipo"), "direcao": s.get("direcao"), "resumo": s.get("resumo"), "carta": s.get("carta"), "cores": s.get("cores"),
            "arte": s.get("arte"), "frag": int(doc["frag"].get(s["id"], 0)), "custo": SU.custo(s["id"]), "trofeus": m,
            "liga_nome": TF.divisao(m)["nome"], "aberto": m <= rec}


def listar(email: str) -> dict:
    """Os setups que ela pode usar (iniciais + liberados) e os bloqueados, na ordem em que abrem, com os troféus de cada um."""
    doc = ler(email)
    rec = trofeus(email)
    itens = [{**_visao(s, doc), "frag": int(doc["frag"].get(s["id"], 0)), "nivel": SU.nivel(doc, s["id"]),
              "custo": SU.custo_nivel(s["id"], SU.nivel(doc, s["id"])) or 0, "ts": SU.ts_nivel(SU.nivel(doc, s["id"])) or 0, "nivel_max": SU.NIVEL_MAX}
             for s in SU.catalogo() if SU.tem(doc, s["id"])]
    bloq = [_bloqueado(s, doc, rec) for s in SU.catalogo() if not SU.tem(doc, s["id"])]
    bloq.sort(key=lambda x: x["trofeus"])
    return {"itens": itens, "bloqueados": bloq, "equipados": doc["equipados"], "limite": SU.MAX_EQUIPADOS, "conquistados": len(itens), "total": len(SU.catalogo()),
            "todos_liberados": SU.LIBERAR_TODOS, "recorde": rec, "decks": doc.get("decks") or [doc["equipados"]], "deck_ativo": doc.get("deck_ativo", 0)}


def _avisar_liberado(email: str, sid: str) -> None:
    s = SU.info(sid) or {}
    try:
        banco.sis_notif_inserir(email, {"dedup": "setup_liberado|" + sid, "categoria": "sistema", "importancia": "media",
                                        "titulo": f"🔓 SETUP LIBERADO: {s.get('nome', sid)}!",
                                        "texto": f"O setup {s.get('nome', sid)} é seu. Coloque na sua mesa e use nas partidas X1!",
                                        "origem": "fragmentos", "pagina": "setups"})
    except Exception as e:
        banco.registrar_erro("setups.liberado_aviso", e)


@_uma_por_vez
def fragmentos_partida(email: str, pid: str, placar: float) -> dict | None:
    """Fragmentos de UMA partida online terminada (vitória 2, empate 1, derrota 0). Repetir a mesma partida não entrega de novo."""
    if SU.LIBERAR_TODOS:
        return None
    n = SU.FRAG_VITORIA if placar > 0.5 else (SU.FRAG_EMPATE if placar == 0.5 else 0)
    if n <= 0:
        return None
    doc = ler_para_gravar(email)
    chave = "frag:" + str(pid)[:60]
    if chave in doc["ids"]:
        return None
    doc["ids"] = (doc["ids"] + [chave])[-SU.IDS_MAX:]
    r = SU.dar_fragmentos(doc, f"{banco._h_conta(email)}|{pid}", n, trofeus(email), "partida", CD._agora_iso())
    gravar(email, doc)
    if r and r["liberou"]:
        _avisar_liberado(email, r["id"])
    return {**r, "nome": (SU.info(r["id"]) or {}).get("nome")} if r else None


@_uma_por_vez
def registrar_estatistica(email: str, pid: str, linhas: list[dict]) -> bool:
    """Soma as ativações de uma partida terminada nas estatísticas da pessoa (1 leitura e 1 gravação, e só se houve ativação)."""
    doc = ler_para_gravar(email)
    if not SU.registrar_estatistica(doc, pid, linhas):
        return False
    gravar(email, doc)
    return True


@_uma_por_vez
def equipar(email: str, setup_id: str, lugar: int | None = None) -> dict:
    doc = ler_para_gravar(email)
    r = SU.equipar(doc, setup_id, CD._agora_iso(), lugar)
    gravar(email, doc)
    return r


def evoluir(email: str, setup_id: str, ts: int | None, conta: str | None = None) -> dict:
    """Sobe a carta um nível, gastando as cartas repetidas e o T$ dos prêmios (nunca TC). `ts` = o preço que a pessoa viu: se não for o de agora, não cobra."""
    import trader_carteira as TCA
    with _TRAVA_COPIAS:                                       # dois toques juntos não gastam as mesmas cartas, nem brigam com uma troca
        doc = ler_para_gravar(email)
        SU.pode_evoluir(doc, setup_id)
        nv = SU.nivel(doc, setup_id)
        preco = SU.ts_nivel(nv)
        if ts != preco:
            raise SU.ErroSetup(f"Evoluir este setup custa T$ {_mil(preco)}. Atualize o app ou abra a tela de novo para confirmar.")
        # a chave é única por setup e nível: se a gravação da coleção falhar depois da cobrança, a nova tentativa não cobra outra vez
        falta = TCA.gastar_ts(email, f"evoluir:{setup_id}:{nv + 1}", preco, f"Evoluiu {(SU.info(setup_id) or {}).get('nome', setup_id)} para o nível {nv + 1}", conta)
        if falta:
            raise SU.ErroSetup(f"Faltam T$ {_mil(falta)} para evoluir. Ganhe T$ nos cofres, na liga e no Passe.")
        r = SU.evoluir(doc, setup_id, CD._agora_iso())
        gravar(email, doc)
    return r


@_uma_por_vez
def montar(email: str) -> dict:
    doc = ler_para_gravar(email)
    r = SU.montar(doc, CD._agora_iso())
    gravar(email, doc)
    return r


@_uma_por_vez
def desequipar(email: str, setup_id: str) -> dict:
    doc = ler_para_gravar(email)
    r = SU.desequipar(doc, setup_id, CD._agora_iso())
    gravar(email, doc)
    return r


@_uma_por_vez
def trocar_deck(email: str, n: int) -> dict:
    doc = ler_para_gravar(email)
    r = SU.trocar_deck(doc, n, CD._agora_iso())
    gravar(email, doc)
    return r


# ------------------------------------------------------------------ troca de setups no clã


def _membro_cla(clan_id: str, email: str) -> None:
    import clan_servico as CS
    if not CS.membro(clan_id, email):
        raise SU.ErroSetup("Só membros do clã podem fazer isso.")


def _carta_troca(sid: str, doc: dict) -> dict:
    s = SU.info(sid) or {}
    return {**s, "nivel": SU.nivel(doc, sid), "nivel_max": SU.NIVEL_MAX, "tenho": int(doc["frag"].get(sid, 0)), "dono": SU.tem(doc, sid),
            "custo": SU.custo_nivel(sid, SU.nivel(doc, sid)) or 0}


def _utc(iso_br: str) -> str:
    """A hora de Brasília da coleção no formato das mensagens do bate-papo (UTC), para a proposta cair no lugar certo da conversa."""
    from datetime import datetime, timedelta
    try:
        return (datetime.fromisoformat(iso_br[:19]) + timedelta(hours=3)).strftime("%Y-%m-%dT%H:%M:%S.000Z")
    except ValueError:
        return iso_br


def trocas_cla(clan_id: str, email: str) -> dict:
    """As propostas abertas do clã (uma por membro, no máximo), com os dois setups e se eu posso aceitar."""
    par = paralelo({"eu": lambda: _membro_cla(clan_id, email), "membros": lambda: banco._selecionar("clan_members", {"clan_id": clan_id, "ativo": 1}, ["email"], limite=50)})
    par["eu"].get()
    emails = [r["email"] for r in par["membros"].get()]
    with banco.pre_carregar_varios([(email, "trofeus"), *((e, CH_COLECAO) for e in {email, *emails})]):      # uma consulta para todos, e não uma por membro
        meu, rec = ler(email), trofeus(email)
        trocas = {e: (meu if e == email else ler(e)).get("troca") for e in emails}
    out = []
    for e, t in trocas.items():
        if not t or t["cla"] != clan_id:
            continue
        motivo = None if e == email else "Você não tem este setup repetido" if int(meu["frag"].get(t["quer"], 0)) < 1 else \
            None if SU.pode_receber(meu, t["da"], rec) else "O setup oferecido abre com mais troféus"
        out.append({"id": t["id"], "de": e, "meu": e == email, "desde": _utc(t["desde"]), "da": _carta_troca(t["da"], meu), "quer": _carta_troca(t["quer"], meu),
                    "posso": e != email and motivo is None, "motivo": motivo})
    return {"trocas": sorted(out, key=lambda x: x["desde"]), "horas": SU.TROCA_HORAS}


def opcoes_troca(clan_id: str, email: str) -> dict:
    """Para o pop-up "Trocar setup": o que eu posso dar, o que posso querer e a minha proposta aberta, se houver."""
    _membro_cla(clan_id, email)
    doc = ler(email)
    o = SU.opcoes_troca(doc, trofeus(email))
    return {"dar": [_carta_troca(x, doc) for x in o["dar"]], "querer": [_carta_troca(x, doc) for x in o["querer"]], "aberta": doc.get("troca"), "horas": SU.TROCA_HORAS}


def propor_troca(clan_id: str, email: str, da: str, quer: str) -> dict:
    import uuid
    _membro_cla(clan_id, email)
    with _TRAVA_COPIAS:
        doc = ler_para_gravar(email)
        SU.propor_troca(doc, da, quer, clan_id, uuid.uuid4().hex, trofeus(email), CD._agora_iso())
        gravar(email, doc)
    return trocas_cla(clan_id, email)


def cancelar_troca(clan_id: str, email: str) -> dict:
    with _TRAVA_COPIAS:
        doc = ler_para_gravar(email)
        if SU.cancelar_troca(doc):
            gravar(email, doc)
    return trocas_cla(clan_id, email)


def aceitar_troca(clan_id: str, email: str, de: str, tid: str) -> dict:
    """Grava primeiro quem propôs: a proposta some antes de tudo, então repetir o pedido nunca entrega a carta duas vezes."""
    if de == email:
        raise SU.ErroSetup("Esta proposta é sua.")
    _membro_cla(clan_id, email)
    _membro_cla(clan_id, de)
    with _TRAVA_COPIAS:
        dono, eu = ler_para_gravar(de), ler_para_gravar(email)
        r = SU.aceitar_troca(dono, eu, tid, clan_id, trofeus(email), CD._agora_iso())
        gravar(de, dono)
        gravar(email, eu)
    nome = lambda sid: (SU.info(sid) or {}).get("nome", sid)
    if r["liberou"]:
        _avisar_liberado(email, r["recebi"])
    if r["liberou_dono"]:
        _avisar_liberado(de, r["dei"])
    try:
        banco.sis_notif_inserir(de, {"dedup": f"troca|{tid}", "categoria": "sistema", "importancia": "media", "titulo": "🔄 TROCA FEITA!",
                                     "texto": f"Você deu {nome(r['recebi'])} e recebeu {nome(r['dei'])}.", "origem": "cla", "pagina": "colecao"})
    except Exception as e:
        banco.registrar_erro("setups.troca_aviso", e)
    return {**trocas_cla(clan_id, email), "troca": {"dei": _carta_troca(r["dei"], eu), "recebi": _carta_troca(r["recebi"], eu), "liberou": r["liberou"]}}


@_uma_por_vez
def presente_inicial(email: str) -> dict | None:
    """Presente de boas-vindas: a carta do setup básico, uma vez só por conta (contas antigas e novas). Já entra equipada se houver espaço.
    Devolve o setup (com nova=True) quando entregou agora, ou None se já tinha sido entregue (ou a pessoa já tinha o setup)."""
    if SU.LIBERAR_TODOS or SU.INICIAIS:                      # tudo liberado, ou todo mundo já começa com os iniciais: não há brinde nem aviso
        return None
    doc = ler_para_gravar(email)
    if PRESENTE_REF in doc["ids"]:
        return None
    agora = CD._agora_iso()
    doc["ids"] = (doc["ids"] + [PRESENTE_REF])[-SU.IDS_MAX:]
    novo = SU.conquistar(doc, PRESENTE_ID, "presente_inicial", agora)
    if novo and len(doc["equipados"]) < SU.MAX_EQUIPADOS:          # só entra equipado se houver espaço no deck
        SU.equipar(doc, PRESENTE_ID, agora)
    gravar(email, doc)
    if not novo:
        return None
    s = SU.info(PRESENTE_ID)
    try:                                                     # o aviso no sino; se falhar, o presente continua valendo
        banco.sis_notif_inserir(email, {"dedup": "setup_presente|" + PRESENTE_ID, "categoria": "sistema", "importancia": "media",
                                        "titulo": f"🎁 Presente: setup {s['nome']}",
                                        "texto": f"Você ganhou o setup {s['nome']}. Ele já vale nas suas partidas X1 (já está na sua mesa; "
                                                 f"você pode usar até {SU.MAX_EQUIPADOS} ao mesmo tempo).",
                                        "origem": "presente", "pagina": "setups"})
    except Exception as e:
        banco.registrar_erro("setups.presente_aviso", e)
    return {**_visao(s, doc), "nova": True}


@_uma_por_vez
def recompensa_bau(email: str, ref: str, rar_bau: str, n: int | None = None, sid: str | None = None) -> dict:
    """Fragmentos de um baú já aberto. Mesmo baú (mesma `ref`) = mesmo resultado, entregue uma vez só. `sid`: o setup que já foi mostrado (Ticker Pass).
    {'ja': bool, 'fragmentos': {id, nome, n, frag, custo, liberou} | None, 'setup': {...nova: True} se completou e liberou}"""
    if SU.LIBERAR_TODOS:                                     # tudo liberado: o baú não dá fragmentos (não há o que liberar)
        return {"ja": True, "setup": None, "fragmentos": None}
    doc = ler_para_gravar(email)
    chave = "bau:" + ref
    if chave in doc["ids"]:
        return {"ja": True, "setup": None, "fragmentos": None}
    doc["ids"] = (doc["ids"] + [chave])[-SU.IDS_MAX:]
    r = SU.dar_fragmentos(doc, f"{banco._h_conta(email)}|{ref}", n or SU.FRAG_BAU, trofeus(email), "bau_" + rar_bau, CD._agora_iso(), sid)
    gravar(email, doc)
    if r and r["liberou"]:
        _avisar_liberado(email, r["id"])
    return {"ja": False, "fragmentos": {**r, "nome": (SU.info(r["id"]) or {}).get("nome"), "carta": {**_visao(SU.info(r["id"]), doc), "nivel": r["nivel"]}} if r else None,
            "setup": {**_visao(SU.info(r["id"]), doc), "nova": True} if r and r["liberou"] else None}
