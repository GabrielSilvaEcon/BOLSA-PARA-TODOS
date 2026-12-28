"""Uma operação por vez em cada conta. O estado de uma pessoa é lido, mudado e gravado inteiro: dois pedidos juntos perdiam pontos ou pagavam em dobro.
O servidor do jogo é um processo só, então a trava em memória basta (se um dia houver mais de um, ela precisa ir para o banco, como `wallet_game.trava`)."""
from __future__ import annotations

import threading
from contextlib import contextmanager

ESPERA_S = 8.0
FILA_MAX = 8                       # pedidos da mesma conta esperando a vez; daí em diante é recusa na hora (não ocupa o servidor)


class Ocupada(Exception):
    """Muitos pedidos da mesma conta ao mesmo tempo."""


class _Trava:
    __slots__ = ("lock", "usos")

    def __init__(self):
        self.lock, self.usos = threading.RLock(), 0


_guarda = threading.Lock()
_travas: dict[str, _Trava] = {}


@contextmanager
def de(chave: str, fila_max: int = FILA_MAX, espera: float = ESPERA_S):
    """Reentrante. Nunca pegue a trava da conta de OUTRA pessoa segurando a de uma: use uma chave própria, solta logo em seguida."""
    with _guarda:
        t = _travas.setdefault(chave, _Trava())
        if t.usos >= fila_max:
            raise Ocupada(chave.split("|")[0])
        t.usos += 1
    pegou = False
    try:
        pegou = t.lock.acquire(timeout=espera)
        if not pegou:
            raise Ocupada(chave.split("|")[0])
        yield
    finally:
        if pegou:
            t.lock.release()
        with _guarda:
            t.usos -= 1
            if not t.usos:
                _travas.pop(chave, None)
