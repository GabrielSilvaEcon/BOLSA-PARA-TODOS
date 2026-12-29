"""Sentinela: a segurança do jogo. Percebe comportamento fora do normal, guarda a prova, avisa e age aos poucos. A decisão final é sempre de uma pessoa.

Regras fixas e explicáveis, sem IA e sem adivinhar: cada ocorrência leva os fatos medidos que a causaram. Falha do servidor ou da internet é registrada
como "técnica" e nunca pesa contra o jogador. O Sentinela NUNCA suspende conta sozinho.

Degraus: 1 registrar · 2 avisar a administração · 3 pedir uma confirmação simples · 4 segurar os prêmios da partida (guardados, não perdidos) ·
5 desconectar os aparelhos da conta · 6 decisão da administração. O 3 e o 4 só acontecem no modo "proteger", com risco alto e DOIS sinais diferentes.
O 5 e o 6 são sempre um botão da administração, e tudo pode ser desfeito.

Guardado em config_sistema, sem tabela nova: `sen|<conta>|<dia>|<sinal>` a ocorrência (repetição no mesmo dia soma), `senj|<conta>` o caso.
O código da conta está no nome, então excluir a conta apaga tudo (exclusao_conta.py). Ritmo e contadores da pessoa ficam no estado dela (CHAVE).
Cada ação vai para a tabela `auditoria` ("sentinela.*"), que ninguém edita pelo jogo."""
from __future__ import annotations

import hashlib
import json
import random
import statistics
import threading
import time
from collections import defaultdict
from datetime import datetime, timedelta, timezone

import banco
import seguranca as seg

CHAVE = "sentinela"
JANELA_DIAS = 7                    # sinais mais antigos não contam no risco
GUARDAR_DIAS = 90
MEDIO, ALTO = 30, 60
VALIDADE_H = 24                    # quem confirmou que é uma pessoa não é perguntado de novo neste prazo
ERROS_VALIDAR = 3
RETIDOS_MAX = 60
SESSOES_MAX = 6

# sinal: (peso no risco, nome na tela, o que quer dizer)
SINAIS = {
    "ritmo": (45, "Ritmo de robô", "As jogadas saem em intervalos quase idênticos, partida após partida."),
    "combinado": (40, "Resultados combinados", "Muitos duelos contra a mesma pessoa, quase sempre com o mesmo vencedor e o outro parado."),
    "maratona": (20, "Horas demais", "Joga em mais horas do dia do que uma pessoa aguenta."),
    "ganho": (20, "Ganho fora do normal", "Ganhou hoje muito mais troféus do que o jogo costuma dar."),
    "inundacao": (20, "Pedidos demais", "O aparelho mandou muito mais pedidos do que o jogo manda."),
    "porta": (20, "Acesso proibido", "Tentou usar o que não é dele: administração ou partida de outra pessoa."),
    "compra": (25, "Compra inválida", "Mandou códigos de compra que a loja não reconhece."),
}
LIMITES = {"ritmo_n": 30, "ritmo_cv": 0.06, "maratona_h": 18, "ganho_dia": 900, "combinado_n": 8, "combinado_vit": 0.9, "combinado_parado": 0.6,
           "inundacao": 200, "porta": 5, "compra": 3}
MODOS = ("observar", "proteger")
ESTADOS = {"aberto": "Em observação", "revisao": "Esperando sua decisão", "liberado": "Liberado", "confirmado": "Fraude confirmada"}


class ErroSentinela(ValueError):
    """Ação recusada (mensagem pronta para a tela)."""


def _agora(agora: float | None) -> float:
    return time.time() if agora is None else float(agora)


def _dt(agora: float | None) -> datetime:
    return datetime.fromtimestamp(_agora(agora), timezone.utc)


def _dia(agora: float | None) -> str:
    return (_dt(agora) - timedelta(hours=3)).date().isoformat()


def _iso(agora: float | None) -> str:
    return seg.iso(_dt(agora))


# ------------------------------------------------------------------ configuração (modo e limites aprendidos)
def config() -> dict:
    d = banco.cfg_ler_cache("sentinela_cfg", 60.0) or {}
    return {"modo": d.get("modo") if d.get("modo") in MODOS else "observar", "lim": {**LIMITES, **(d.get("lim") or {})}, "peso": d.get("peso") or {},
            "decisoes": d.get("decisoes") or {}, "calibrado": d.get("calibrado")}


def _cfg_mudar(**k) -> None:
    banco.cfg_gravar("sentinela_cfg", {**(banco.cfg_ler("sentinela_cfg") or {}), **k})


def peso(sinal: str, cfg: dict) -> int:
    return round(SINAIS[sinal][0] * float(cfg["peso"].get(sinal, 1)))


# ------------------------------------------------------------------ ocorrências
def _caso(h: str) -> dict:
    return {"estado": "aberto", "retidos": [], "erros": 0, **(banco.cfg_ler("senj|" + h) or {})}


def _gravar_caso(h: str, c: dict) -> None:
    banco.cfg_gravar("senj|" + h, c)
    _MEMO.pop(h, None)


_MEMO: dict[str, tuple[float, dict | None]] = {}


def caso(h: str) -> dict | None:
    """O caso da conta, se existir. Guardado por 30 s: é consultado em todo fim de partida e quase ninguém tem um."""
    m = _MEMO.get(h)
    if m and time.time() - m[0] < 30:
        return m[1]
    c = banco.cfg_ler("senj|" + h) or None
    if len(_MEMO) > 5000:
        _MEMO.clear()
    _MEMO[h] = (time.time(), c)
    return c


def ocorrencias(h: str, agora: float | None = None, dias: int = JANELA_DIAS) -> list[dict]:
    corte = _dia(_agora(agora) - (dias - 1) * 86400)
    return [{**r["dados"], "id": r["id"]} for r in banco._cfg_prefixo(f"sen|{h}|", 200) if r["id"].split("|")[2] >= corte]


def risco(ocs: list[dict], cfg: dict, desde: str = "") -> tuple[int, list[str]]:
    """(0 a 100, sinais diferentes). Repetir o mesmo sinal não aumenta: só sinais DIFERENTES se somam. `desde`: ignora o que a administração já julgou."""
    s = {o["sinal"] for o in ocs if o.get("sinal") in SINAIS and str(o.get("em")) > desde}
    return min(100, sum(peso(x, cfg) for x in s)), sorted(s)


def nivel(r: int, sinais: list[str]) -> str:
    return "alto" if r >= ALTO and len(sinais) >= 2 else "medio" if r >= MEDIO else "baixo"


def registrar(email: str, sinal: str, fatos: dict, agora: float | None = None) -> dict | None:
    """Degraus 1 e 2: guarda a ocorrência com a prova e avisa a administração quando o risco sobe de nível. Nunca derruba quem chamou."""
    if sinal not in SINAIS:
        raise ValueError(sinal)
    try:
        h, em = banco._h_conta(email), _iso(agora)
        with _trava:
            ch = f"sen|{h}|{_dia(agora)}|{sinal}"
            velho = banco.cfg_ler(ch) or {}
            banco.cfg_gravar(ch, {"sinal": sinal, "em": em, "desde": velho.get("desde") or em, "vezes": int(velho.get("vezes") or 0) + 1, "fatos": _limpos(fatos)})
            cfg, c = config(), _caso(h)
            r, sinais = risco(ocorrencias(h, agora), cfg, str(c.get("julgado") or ""))
            n, antes = nivel(r, sinais), c.get("nivel")
            if c["estado"] in ("liberado",) and n != "baixo":
                c["estado"] = "aberto"                                    # sinais novos depois de liberado: volta a observar
            c.update(risco=r, sinais=sinais, nivel=n, em=em)
            if n == "alto" and c["estado"] == "aberto":
                c["estado"] = "revisao"
            _gravar_caso(h, c)
        if not velho:
            if sinal in ("ritmo", "combinado", "maratona", "ganho"):          # os outros sinais já são anotados onde acontecem
                import cyberguard
                cyberguard.anotar(cyberguard.DO_SENTINELA[sinal])
            banco.auditar(None, "sentinela.ocorrencia", h, {"sinal": sinal, "fatos": _limpos(fatos), "risco": r})
        ordem = ("baixo", "medio", "alto")
        if n != "baixo" and ordem.index(n) > ordem.index(antes if antes in ordem else "baixo"):
            _alertar(h, r, sinais, n)
        return c
    except Exception as e:
        banco.registrar_erro("sentinela.registrar", e)
        return None


_trava = threading.RLock()


def _limpos(fatos: dict) -> dict:
    """Só números e textos curtos, sem e-mail nem segredo."""
    return {str(k)[:40]: (v if isinstance(v, (int, float, bool)) else seg.limpar_para_log(v, 80)) for k, v in list((fatos or {}).items())[:8]}


def _admins() -> list[str]:
    import contas
    base = [r["email"] for r in banco._selecionar("contas", {"papel": "admin"}, ["email"], limite=50)]
    return sorted(set(base) | set(contas.admins_dos_secrets()))


def _alertar(h: str, r: int, sinais: list[str], n: str) -> None:
    txt = f"Risco {r} de 100: " + ", ".join(SINAIS[s][1].lower() for s in sinais) + ". Abra a Central de segurança."
    for e in _admins():
        try:
            banco.sis_notif_inserir(e, {"dedup": f"sen|{h}|{n}|{seg.iso()[:10]}", "categoria": "sistema", "importancia": "alta" if n == "alto" else "media",
                                        "titulo": "Alerta de segurança", "texto": txt, "origem": "sentinela", "pagina": "conta"})
        except Exception as e2:
            banco.registrar_erro("sentinela.alertar", e2)


# ------------------------------------------------------------------ detecção no fim de cada partida online
def _estado(email: str) -> dict:
    d = banco.sis_estado_ler(email, CHAVE) or {}
    return {"ritmo": list(d.get("ritmo") or []), "dias": dict(d.get("dias") or {}), "adv": dict(d.get("adv") or {}), "sess": list(d.get("sess") or [])}


def intervalos(acoes: list[dict], email: str) -> list[float]:
    """Tempo entre as jogadas da própria pessoa. Linhas de stop e alvo que o servidor mexe sozinho não entram: só o que ela mandou."""
    t = [float(a["t"]) for a in acoes if a.get("jogador") == email and isinstance(a.get("t"), (int, float))]
    return [round(b - a, 3) for a, b in zip(t, t[1:]) if b - a > 0]


def partida(email: str, pid: str, acoes: list[dict], adversario: str | None, venceu: bool, adv_operou: bool, trofeus_hoje: int, agora: float | None = None) -> None:
    """Chamada uma vez por pessoa em cada partida online, na trava da conta. `adversario`: a outra PESSOA (None contra bot)."""
    try:
        cfg, d, dia = config(), _estado(email), _dia(agora)
        lim = cfg["lim"]
        h = d["dias"].setdefault(dia, {"n": 0, "h": [], "g": 0})
        h["n"] += 1
        h["g"] = int(trofeus_hoje or 0)
        hora = (_dt(agora) - timedelta(hours=3)).hour
        h["h"] = sorted(set(h["h"]) | {hora})
        d["dias"] = dict(sorted(d["dias"].items())[-JANELA_DIAS:])
        d["ritmo"] = (d["ritmo"] + intervalos(acoes, email))[-60:]
        achou = []
        if len(d["ritmo"]) >= lim["ritmo_n"]:
            m = statistics.fmean(d["ritmo"])
            cv = statistics.pstdev(d["ritmo"]) / m if m else 1.0
            if cv < lim["ritmo_cv"]:
                achou.append(("ritmo", {"jogadas": len(d["ritmo"]), "intervalo_medio_s": round(m, 2), "variacao_pct": round(cv * 100, 1), "normal_acima_de_pct": lim["ritmo_cv"] * 100}))
        if len(h["h"]) >= lim["maratona_h"]:
            achou.append(("maratona", {"horas_do_dia": len(h["h"]), "partidas": h["n"], "normal_ate": lim["maratona_h"] - 1}))
        if h["g"] >= lim["ganho_dia"]:
            achou.append(("ganho", {"trofeus_hoje": h["g"], "partidas": h["n"], "normal_abaixo_de": lim["ganho_dia"]}))
        if adversario:
            a = banco._h_conta(adversario)
            l = [x for x in d["adv"].get(a) or [] if x[0] >= _dia(_agora(agora) - (JANELA_DIAS - 1) * 86400)] + [[dia, int(venceu), int(adv_operou)]]
            d["adv"][a] = l[-40:]
            if len(d["adv"]) > 30:
                d["adv"] = dict(sorted(d["adv"].items(), key=lambda kv: kv[1][-1][0])[-30:])
            vit, parado = sum(x[1] for x in l) / len(l), sum(1 - x[2] for x in l) / len(l)
            if len(l) >= lim["combinado_n"] and vit >= lim["combinado_vit"] and parado >= lim["combinado_parado"]:
                f = {"duelos_7_dias": len(l), "vitorias_pct": round(vit * 100), "adversario_parado_pct": round(parado * 100)}
                achou.append(("combinado", f))
                registrar(adversario, "combinado", {**f, "papel": "perdeu parado"}, agora)
        banco.sis_estado_gravar(email, CHAVE, d)
        for s, f in achou:
            registrar(email, s, {**f, "partida": str(pid)[:40]}, agora)
    except Exception as e:
        banco.registrar_erro("sentinela.partida", e)


# ------------------------------------------------------------------ sinais que chegam aos poucos (contados na memória do servidor)
_contas: dict[tuple[str, str, str], int] = defaultdict(int)


def contar(email: str, sinal: str, fatos: dict, agora: float | None = None) -> None:
    """Vira ocorrência quando passa do limite do dia (um erro isolado não é fraude)."""
    k = (email, sinal, _dia(agora))
    if len(_contas) > 5000:
        _contas.clear()
    _contas[k] += 1
    if _contas[k] == config()["lim"][sinal]:
        registrar(email, sinal, {**fatos, "vezes_hoje": _contas[k]}, agora)


# ------------------------------------------------------------------ degrau 3: confirmar que é uma pessoa
def precisa_validar(email: str, agora: float | None = None) -> dict | None:
    """A pergunta para mostrar antes da próxima batalha, ou None. Só no modo "proteger" e com risco alto."""
    h = banco._h_conta(email)
    c = caso(h)
    if not c or config()["modo"] != "proteger" or c.get("nivel") != "alto" or c["estado"] in ("liberado",) or int(c.get("erros") or 0) >= ERROS_VALIDAR:
        return None
    if str(c.get("validado") or "") > _iso(_agora(agora) - VALIDADE_H * 3600):
        return None
    ops = random.sample(range(10, 100), 4)
    c["pergunta"] = max(ops)
    _gravar_caso(h, c)
    return {"msg": "Antes de continuar, toque no MAIOR número.", "opcoes": ops}


def validar(email: str, resposta, agora: float | None = None) -> bool:
    h = banco._h_conta(email)
    c = _caso(h)
    if c.get("pergunta") is None:
        return True
    ok = resposta == c.pop("pergunta")
    if ok:
        c.update(validado=_iso(agora), erros=0)
    else:
        c["erros"] = int(c.get("erros") or 0) + 1
    _gravar_caso(h, c)
    banco.auditar(None, "sentinela.validacao", h, {"certo": ok, "erros": c["erros"]})
    return ok


# ------------------------------------------------------------------ degrau 4: segurar os prêmios
def deve_reter(email: str) -> bool:
    c = caso(banco._h_conta(email))
    if not c:
        return False
    if c["estado"] == "confirmado" or c.get("reter"):                     # a administração mandou
        return True
    return config()["modo"] == "proteger" and c.get("nivel") == "alto" and c["estado"] == "revisao"


def reter(email: str, item: dict, agora: float | None = None) -> bool:
    """Guarda o que a partida pagaria. Devolve False se não deu para guardar: aí o prêmio é pago (na dúvida, a pessoa não perde)."""
    h = banco._h_conta(email)
    with _trava:
        c = _caso(h)
        if any(x["id"] == item["id"] for x in c["retidos"]):
            return True
        if len(c["retidos"]) >= RETIDOS_MAX:
            return False
        c["retidos"] = c["retidos"] + [{**item, "em": _iso(agora)}]
        _gravar_caso(h, c)
    banco.auditar(None, "sentinela.premio_retido", h, {"partida": item["id"]})
    return True


def retida(email: str, iid: str) -> bool:
    c = caso(banco._h_conta(email))
    return bool(c) and any(x["id"] == iid for x in c.get("retidos") or [])


# ------------------------------------------------------------------ degrau 5: aparelhos conectados
def sessao(email: str, sid: str) -> bool:
    """Anota o aparelho (só um código sem volta) e diz se ele pode continuar. Chamado quando o acesso é conferido de novo, não em todo pedido."""
    try:
        s = hashlib.sha256(str(sid).encode()).hexdigest()[:16]
        c = caso(banco._h_conta(email))
        if c and s in (c.get("cortadas") or []):
            return False
        d = banco.sis_estado_ler(email, CHAVE) or {}
        if s not in (d.get("sess") or []):
            banco.sis_estado_gravar(email, CHAVE, {**d, "sess": ((d.get("sess") or []) + [s])[-SESSOES_MAX:]})
    except Exception as e:
        banco.registrar_erro("sentinela.sessao", e)
    return True


# ------------------------------------------------------------------ administração
def agir(ator, h: str, acao: str, motivo: str = "", pagar=None, agora: float | None = None) -> dict:
    """liberar (foi engano: paga o que ficou guardado) · confirmar (é fraude: o guardado não é pago) · reter · soltar · desconectar · reconectar.
    `pagar(email, item)`: entrega um prêmio guardado. Sem registro na auditoria, nada é feito."""
    banco._exigir(ator, "admin.usuarios.suspender")
    if acao not in ("liberar", "confirmar", "reter", "soltar", "desconectar", "reconectar"):
        raise ErroSentinela("Ação inválida.")
    dono = banco.sis_perfis_por_hash().get(str(h))
    if not dono:
        raise ErroSentinela("Esta conta não existe mais.")
    email = dono[0]
    if not caso(h) and acao not in ("reter", "desconectar"):
        raise ErroSentinela("Não há caso aberto para este jogador.")
    banco.auditar(ator.id, "sentinela." + acao, h, {"motivo": str(motivo or "")[:120]}, obrigatorio=True)
    with _trava:
        c = _caso(h)
        guardados = c["retidos"]
        if acao in ("liberar", "confirmar"):
            _aprender(c.get("sinais") or [], engano=acao == "liberar")
            c.update(estado="liberado" if acao == "liberar" else "confirmado", julgado=_iso(agora), risco=0 if acao == "liberar" else c.get("risco", 0),
                     nivel="baixo" if acao == "liberar" else c.get("nivel"), reter=False, erros=0)
            c.pop("pergunta", None)
        elif acao in ("reter", "soltar"):
            c["reter"] = acao == "reter"
        elif acao == "desconectar":
            c["cortadas"] = list((banco.sis_estado_ler(email, CHAVE) or {}).get("sess") or [])
            conta = banco.sis_conta_por_email(email)
            if conta:
                banco.sis_revogar_sessoes_da_conta(conta["id"], None)
        else:
            c["cortadas"] = []
        _gravar_caso(h, c)
    pagos = 0
    if acao in ("liberar", "soltar") and pagar:
        for x in list(guardados):
            try:
                pagar(email, x)
            except Exception as e:                                        # fica guardado: a administração tenta de novo
                banco.registrar_erro("sentinela.pagar", e)
                continue
            pagos += 1
            with _trava:
                c = _caso(h)
                c["retidos"] = [y for y in c["retidos"] if y["id"] != x["id"]]
                _gravar_caso(h, c)
    return {"pagos": pagos}


def definir_modo(ator, modo: str) -> None:
    banco._exigir(ator, "admin.usuarios.suspender")
    if modo not in MODOS:
        raise ErroSentinela("Modo inválido.")
    banco.auditar(ator.id, "sentinela.modo", None, {"modo": modo}, obrigatorio=True)
    _cfg_mudar(modo=modo)


# ------------------------------------------------------------------ aprender com o histórico
def _aprender(sinais: list[str], engano: bool) -> None:
    """Cada decisão da administração ensina: sinal que erra mais do que acerta (com 5 decisões ou mais) passa a pesar a metade."""
    cfg = config()
    dec, pes = {k: dict(v) for k, v in cfg["decisoes"].items()}, dict(cfg["peso"])
    for s in sinais:
        d = dec.setdefault(s, {"engano": 0, "certo": 0})
        d["engano" if engano else "certo"] += 1
        pes[s] = 0.5 if d["engano"] + d["certo"] >= 5 and d["engano"] > d["certo"] else 1
    _cfg_mudar(decisoes=dec, peso=pes)


def calibrar(agora: float | None = None, minimo: int = 50) -> dict:
    """O normal medido no próprio jogo: com 50 jogadores ou mais, o limite de ganho e de horas sobe se os 1% mais ativos chegam perto dele. Só afrouxa,
    nunca aperta sozinho: assim o Sentinela não passa a acusar quem joga muito."""
    dias = [d for r in banco.sis_comp_todos(CHAVE) for d in ((r["dados"] or {}).get("dias") or {}).values() if isinstance(d, dict)]
    pessoas = len(banco.sis_comp_todos(CHAVE))
    lim = dict(config()["lim"])
    if pessoas >= minimo and len(dias) >= minimo:
        p99 = lambda v: sorted(v)[min(len(v) - 1, int(len(v) * .99))]  # noqa: E731
        lim["ganho_dia"] = max(LIMITES["ganho_dia"], round(p99([int(d.get("g") or 0) for d in dias]) * 1.5))
        lim["maratona_h"] = max(LIMITES["maratona_h"], min(23, p99([len(d.get("h") or []) for d in dias]) + 3))
        _cfg_mudar(lim={k: v for k, v in lim.items() if v != LIMITES[k]}, calibrado=_iso(agora))
    return {"jogadores": pessoas, "lim": lim}


def limpar(agora: float | None = None) -> int:
    corte, n = _dia(_agora(agora) - GUARDAR_DIAS * 86400), 0
    for r in banco._cfg_prefixo("sen|", 5000):
        if r["id"].split("|")[2] < corte:
            banco.cfg_apagar(r["id"])
            n += 1
    return n


# ------------------------------------------------------------------ central de segurança
_TECNICOS = ("ErroBanco", "ConnectionError", "Timeout", "ReadTimeout", "ConnectTimeout", "OSError", "TravaOcupada")


def painel(ator, agora: float | None = None, inicio: float | None = None) -> dict:
    """Tudo o que a central mostra, só com o que foi medido. Sem e-mail."""
    banco._exigir(ator, "admin.usuarios.ver")
    t0 = time.time()
    banco._contar("contas")
    latencia = round((time.time() - t0) * 1000)
    perfis, cfg = banco.sis_perfis_por_hash(), config()
    nome = lambda h: ((perfis.get(h) or (None, {}))[1] or {}).get("nome") or ((perfis.get(h) or (None, {}))[1] or {}).get("usuario") or "Jogador"  # noqa: E731
    por = defaultdict(list)
    corte = _dia(_agora(agora) - (JANELA_DIAS - 1) * 86400)
    for r in banco._cfg_prefixo("sen|", 2000):
        _, h, dia, _s = r["id"].split("|")
        if dia >= corte:
            por[h].append(r["dados"])
    casos = []
    for r in banco._cfg_prefixo("senj|", 1000):
        h, c = r["id"].split("|")[1], r["dados"]
        if h not in perfis:
            continue
        casos.append({"h": h, "nome": nome(h), "usuario": (perfis[h][1] or {}).get("usuario") or "", "estado": c.get("estado", "aberto"), "estado_nome": ESTADOS.get(c.get("estado"), "Em observação"),
                      "risco": int(c.get("risco") or 0), "nivel": c.get("nivel") or "baixo", "em": c.get("em") or "", "retidos": len(c.get("retidos") or []), "retendo": bool(c.get("reter")),
                      "desconectada": bool(c.get("cortadas")),
                      "sinais": [{"nome": SINAIS[o["sinal"]][1], "explica": SINAIS[o["sinal"]][2], "vezes": o.get("vezes", 1), "em": o.get("em"), "fatos": _fatos_txt(o.get("fatos") or {})}
                                 for o in sorted(por.get(h, []), key=lambda o: str(o.get("em")), reverse=True) if o.get("sinal") in SINAIS]})
    casos.sort(key=lambda c: (c["estado"] != "revisao", -c["risco"], c["nome"]))
    dia1 = seg.iso(_dt(agora) - timedelta(days=1))
    erros = banco._selecionar("erros", {"quando": ("gte", dia1)}, ["quando", "modulo", "tipo"], ordem="quando", desc=True, limite=1000)
    tecnicos = sum(1 for e in erros if e["tipo"] in _TECNICOS)
    acoes = [a for a in banco._selecionar("auditoria", {"acao": ("comeca", "sentinela.")}, ["quando", "ator_id", "acao", "alvo_id", "detalhes"], ordem="quando", desc=True, limite=60)]
    abertos = [c for c in casos if c["estado"] == "revisao"]
    ranking = _ranking(perfis, {c["h"] for c in casos if c["nivel"] == "alto" and c["estado"] != "liberado"})
    livro = _livro()
    tab = banco.cfg_ler("tabelas_abertas") or {}
    status = "critico" if abertos or livro["erradas"] or tab.get("n") else "atencao" if any(c["nivel"] == "medio" and c["estado"] == "aberto" for c in casos) or tecnicos >= 20 or ranking["incoerentes"] else "normal"
    return {"status": status, "modo": cfg["modo"], "casos": casos[:100], "ranking": ranking, "livro": livro,
            "numeros": {"ameacas": sum(len(c["sinais"]) for c in casos), "revisao": len(abertos), "retidos": sum(c["retidos"] for c in casos)},
            "servidor": {"banco_ms": latencia, "erros_24h": len(erros), "tecnicos_24h": tecnicos, "ligado_h": round((time.time() - inicio) / 3600, 1) if inicio else None,
                         "copia": (banco.cfg_ler("copia_seguranca") or {}).get("em") or "", "tabelas": tab.get("n"), "tabelas_quais": (tab.get("quais") or [])[:60]},
            "historico": [{"em": a["quando"], "acao": _ACOES.get(a["acao"][10:], a["acao"][10:]), "quem": "Administração" if a["ator_id"] else "Sentinela",
                           "jogador": nome(a["alvo_id"]) if a["alvo_id"] else ""} for a in acoes]}


_ACOES = {"ocorrencia": "Registrou uma ocorrência", "validacao": "Pediu confirmação", "premio_retido": "Segurou um prêmio", "liberar": "Liberou o jogador", "confirmar": "Confirmou fraude",
          "reter": "Mandou segurar prêmios", "soltar": "Voltou a pagar prêmios", "desconectar": "Desconectou os aparelhos", "reconectar": "Permitiu os aparelhos de novo", "modo": "Mudou o modo"}
_FATOS = {"jogadas": "jogadas medidas", "intervalo_medio_s": "segundos entre jogadas", "variacao_pct": "% de variação", "normal_acima_de_pct": "% é o mínimo normal", "horas_do_dia": "horas diferentes hoje",
          "partidas": "partidas hoje", "normal_ate": "horas é o máximo normal", "trofeus_hoje": "troféus hoje", "normal_abaixo_de": "troféus é o limite normal", "duelos_7_dias": "duelos em 7 dias",
          "vitorias_pct": "% de vitórias", "adversario_parado_pct": "% com o adversário parado", "vezes_hoje": "vezes hoje"}


def _fatos_txt(f: dict) -> list[str]:
    return [f"{str(v).replace('.', ',')} {_FATOS[k]}" for k, v in f.items() if k in _FATOS]


def _ranking(perfis: dict, suspeitos: set[str]) -> dict:
    """Integridade dos troféus: conta impossível (troféus acima do recorde da temporada ou sem partida que os explique) e suspeitos entre os 100 primeiros."""
    linhas = []
    for r in banco.sis_comp_todos("trofeus", cache_s=60):
        g = (r["dados"] or {}).get("trade") or {}
        linhas.append((int(g.get("t") or 0), int(g.get("max") or 0), int(g.get("n") or 0), banco._h_conta(r["email"])))
    linhas.sort(reverse=True)
    ruins = [(h, t, mx, n) for t, mx, n, h in linhas if t > mx or t > n * 40]

    def quem(h):
        u = (perfis.get(h, (None, {}))[1] or {}).get("usuario")
        return ("@" + u) if u else "sem nome"
    return {"conferidos": len(linhas), "incoerentes": len(ruins), "suspeitos_top100": sum(1 for x in linhas[:100] if x[3] in suspeitos),
            "quais_incoerentes": [{"usuario": quem(h), "trofeus": t, "recorde": mx, "partidas": n} for h, t, mx, n in ruins[:60]]}


def _livro() -> dict:
    """Confere o livro de TickerCoins das contas que se moveram nos últimos 7 dias: a soma das linhas tem de dar o saldo."""
    import tickercoins as TC
    try:
        r = banco._selecionar("tc_livro", {"criado_em": ("gte", TC._iso(datetime.now(timezone.utc) - timedelta(days=JANELA_DIAS)))}, ["conta_id"], ordem="criado_em", desc=True, limite=500)
        ids = list(dict.fromkeys(x["conta_id"] for x in r))[:40]
        return {"conferidas": len(ids), "erradas": sum(1 for i in ids if not TC.conferir_saldo(i)["ok"])}
    except Exception as e:
        banco.registrar_erro("sentinela.livro", e)
        return {"conferidas": 0, "erradas": 0}


def sid_do_token(tok: str) -> str | None:
    """O número da sessão dentro do token do Supabase (já conferido por ele antes de chegar aqui)."""
    import base64
    try:
        p = tok.split(".")[1]
        return str(json.loads(base64.urlsafe_b64decode(p + "=" * (-len(p) % 4))).get("session_id") or "") or None
    except Exception:
        return None
