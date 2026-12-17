"""Aviso em tempo real das partidas online (Supabase Realtime, canal "Broadcast").

Quando a partida de uma sala muda no banco, o servidor manda um aviso curto ao canal `sala:<id>`. O app, inscrito nesse canal, busca o
estado na hora em vez de esperar a próxima consulta. O aviso não leva dado nenhum da partida (só "mudou"): o estado continua vindo do
servidor, pela rota de sempre. Se o aviso falhar, nada quebra: o app segue consultando a cada segundo, como antes."""
from __future__ import annotations

import threading

import banco

EVENTO = "mudou"


def topico(pid: str) -> str:
    return f"sala:{pid}"


def _enviar(url: str, chave: str, pid: str, versao: int | None) -> None:
    try:
        import requests
        requests.post(f"{url.rstrip('/')}/realtime/v1/api/broadcast",
                      headers={"apikey": chave, "Authorization": f"Bearer {chave}", "Content-Type": "application/json"},
                      json={"messages": [{"topic": topico(pid), "event": EVENTO, "payload": {"v": versao}}]}, timeout=3)
    except Exception:
        pass                                                         # aviso é só um atalho: a consulta normal cobre a falha


def avisar(pid: str, versao: int | None = None, em_segundo_plano: bool = True) -> bool:
    """Manda o aviso sem atrasar a resposta da jogada (linha separada). Devolve False se o Supabase não está configurado (ex.: testes)."""
    cfg = banco.secrets_secao("supabase")
    url, chave = cfg.get("url"), cfg.get("key")
    if not url or not chave:
        return False
    if em_segundo_plano:
        threading.Thread(target=_enviar, args=(url, chave, pid, versao), daemon=True).start()
    else:
        _enviar(url, chave, pid, versao)
    return True
