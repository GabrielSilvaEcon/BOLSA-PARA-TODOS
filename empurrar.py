"""Avisos no celular mandados pelo servidor (push), pelo Firebase Cloud Messaging do Google, que é gratuito.

Servem para o que acontece com o jogo fechado: pedido de amizade, mensagem de amigo, desafio, recados do clã e decisões da administração. Os lembretes
com hora marcada (cofres, guerra, temporada) continuam sendo dados pelo próprio celular, sem servidor.
Regras: só para quem ligou "Amigos e mensagens" e deu a permissão no aparelho; nunca o texto da mensagem; nunca das 22h às 8h de Brasília; no máximo um aviso do mesmo
assunto a cada 10 minutos e 15 por dia. Aviso que não sai agora não é guardado: ele já está dentro do jogo.
Sem a conta de serviço (google_conta) nada é enviado. Endereços dos aparelhos: "push" em monitor_estado {ap: [{t, idioma, em}], dia, n, ult}."""
from __future__ import annotations

import json
import re
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone
from pathlib import Path

import banco
import google_conta as G

CH = "push"
ESCOPO = "https://www.googleapis.com/auth/firebase.messaging"
APARELHOS, POR_DIA, PAUSA_S = 5, 15, 10 * 60
IDIOMAS = ("pt-BR", "pt-PT", "en", "es")
_FILA = ThreadPoolExecutor(max_workers=2, thread_name_prefix="push")
_TRAVA = threading.Lock()
_DIC: dict[str, tuple[dict, list]] = {}


# ------------------------------------------------------------------ aparelhos
def registrar(email: str, t: str, idioma: str) -> None:
    """Este aparelho recebe os avisos desta conta, e de nenhuma outra: quem entrou por último no celular é quem recebe."""
    t = str(t or "")
    if not re.fullmatch(r"[A-Za-z0-9_:\-]{20,400}", t):
        raise ValueError("Aparelho inválido.")
    curto, eu = _curto(t), banco._h_conta(email)
    donos = [r["id"].split("|")[1] for r in banco._selecionar("config_sistema", {"id": ("contem", f"|{curto}")}, ["id"], limite=10)]
    for h in donos:
        if h != eu:
            outro = banco.sis_perfis_por_hash().get(h)
            if outro:
                esquecer(outro[0], t)
            banco.cfg_apagar(f"push|{h}|{curto}")
    with _TRAVA:
        d = banco.sis_estado_ler(email, CH) or {}
        ap = [a for a in d.get("ap") or [] if a["t"] != t] + [{"t": t, "idioma": idioma if idioma in IDIOMAS else "pt-BR", "em": int(time.time())}]
        banco.sis_estado_gravar(email, CH, {**d, "ap": ap[-APARELHOS:]})
    if eu not in donos:
        banco.cfg_gravar(f"push|{eu}|{curto}", {"em": int(time.time())})


def _curto(t: str) -> str:
    import hashlib
    return hashlib.sha256(t.encode()).hexdigest()[:32]


def esquecer(email: str, t: str) -> None:
    """Saiu da conta, desligou os avisos ou o aparelho não existe mais."""
    with _TRAVA:
        d = banco.sis_estado_ler(email, CH) or {}
        fica = [a for a in d.get("ap") or [] if a["t"] != t]
        if len(fica) != len(d.get("ap") or []):
            banco.sis_estado_gravar(email, CH, {**d, "ap": fica})


# ------------------------------------------------------------------ texto no idioma do aparelho (os mesmos dicionários do app)
def _dicionario(idioma: str) -> tuple[dict, list]:
    if idioma not in _DIC:
        try:
            exatas = json.loads((Path(__file__).parent / "app/assets/idiomas" / f"{idioma}.json").read_text(encoding="utf-8"))
        except (OSError, ValueError):
            exatas = {}
        moldes = [(re.compile("(.+?)".join(re.escape(p) for p in k.split("{}"))), v) for k, v in exatas.items() if "{}" in k and len(k.replace("{}", "").strip()) > 5]
        _DIC[idioma] = (exatas, sorted(moldes, key=lambda m: -len(m[0].pattern)))
    return _DIC[idioma]


def traduzir(s: str, idioma: str) -> str:
    if idioma == "pt-BR" or idioma not in IDIOMAS:
        return s
    exatas, moldes = _dicionario(idioma)
    if s in exatas:
        return exatas[s]
    for molde, v in moldes:
        m = molde.fullmatch(s)
        if m and v.count("{}") == len(m.groups()):
            partes = iter(exatas.get(g, g) for g in m.groups())       # o que muda pode ser um nome (fica) ou um texto conhecido
            return re.sub(r"\{\}", lambda _: next(partes), v)
    return s


# ------------------------------------------------------------------ envio
_DESTINO = {"jogos-amigos": "amigos", "conta": "config"}


def destino(pagina: str) -> str:
    """A tela que o toque no aviso abre (nomes de `_tocar`, em app/lib/home.dart). Sem lugar próprio: Mensagens, onde ficam os recados."""
    return _DESTINO.get(pagina, "mensagens")


def _pode(d: dict, assunto: str, agora: float) -> dict | None:
    """O documento já com este aviso contado, ou None se ele não deve sair."""
    br = datetime.fromtimestamp(agora, timezone(timedelta(hours=-3)))
    if not d.get("ap") or not 8 <= br.hour < 22:
        return None
    dia = br.date().isoformat()
    n = int(d.get("n") or 0) if d.get("dia") == dia else 0
    ult = {k: v for k, v in (d.get("ult") or {}).items() if agora - float(v) < PAUSA_S}
    if n >= POR_DIA or assunto in ult:
        return None
    return {**d, "dia": dia, "n": n + 1, "ult": {**ult, assunto: int(agora)}}


def _enviar(email: str, titulo: str, texto: str, pagina: str, assunto: str, agora: float) -> int:
    c = G.conta()
    if not c or not c.get("project_id"):
        return 0
    with _TRAVA:
        d = _pode(banco.sis_estado_ler(email, CH) or {}, assunto, agora)
        if not d:
            return 0
        banco.sis_estado_gravar(email, CH, d)
    foi = 0
    eu = banco._h_conta(email)
    for a in d["ap"]:
        if not banco.cfg_ler(f"push|{eu}|{_curto(a['t'])}"):       # outra conta entrou neste celular depois: ele já não é desta pessoa
            esquecer(email, a["t"])
            continue
        idioma = a.get("idioma") or "pt-BR"
        r = G.pedir("POST", f"https://fcm.googleapis.com/v1/projects/{c['project_id']}/messages:send", ESCOPO, {"message": {
            "token": a["t"], "notification": {"title": traduzir(titulo, idioma)[:120], "body": traduzir(texto, idioma)[:240]}, "data": {"abrir": destino(pagina)},
            "android": {"ttl": "14400s", "collapse_key": "jogo", "notification": {"channel_id": "social", "tag": _curto(assunto)[:16]}}}})
        if r.status_code == 200:
            foi += 1
        elif r.status_code == 404 or (r.status_code == 400 and "INVALID_ARGUMENT" in r.text and "token" in r.text):      # app apagado do celular
            esquecer(email, a["t"])
        else:
            banco.registrar_erro("empurrar", f"HTTP {r.status_code}")
    return foi


def avisar(email: str, titulo: str, texto: str, pagina: str = "", assunto: str = "") -> None:
    """Manda em segundo plano: quem causou o aviso (enviar uma mensagem, pedir amizade) nunca espera nem falha por causa dele."""
    if G.conta() is None:
        return

    def rodar():
        try:
            _enviar(email, titulo, texto, pagina, assunto or titulo, time.time())
        except Exception as e:
            banco.registrar_erro("empurrar", str(e) if isinstance(e, G.SemGoogle) else e)
    _FILA.submit(rodar)
