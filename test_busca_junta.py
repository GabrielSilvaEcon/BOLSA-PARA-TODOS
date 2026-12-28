"""Muita gente procurando ao mesmo tempo: todos acham partida, dois a dois, e ninguém fica em duas."""
import threading
import time
from collections import Counter

import banco
import trader_online_dados as OL
from test_perfil_foto import _contas
from test_trader_mesa import banco_isolado, livro


def test_vinte_pessoas_ao_mesmo_tempo():
    es, erros = [f"j{i}@x.com" for i in range(20)], []
    with banco_isolado(), livro(pat=300000.0, caixa=200000.0):
        _contas(banco, *es)
        fim = time.time() + 25

        def joga(e):
            try:
                r = OL.buscar(e, "rapida")
                while r["estado"] != "partida" and time.time() < fim:
                    time.sleep(.15)
                    r = OL.consultar_busca(e)
                    if r["estado"] == "fora":
                        r = OL.buscar(e, "rapida")
                if r["estado"] != "partida":
                    erros.append((e, r))
            except Exception as x:
                erros.append((e, repr(x)))
        ts = [threading.Thread(target=joga, args=(e,)) for e in es]
        [t.start() for t in ts]
        [t.join() for t in ts]
        assert erros == [] and not OL._PAREANDO
        dentro = Counter()
        for r in banco._selecionar("tb_partidas", {"status": "em_jogo"}, ["id", "dados"], limite=100):
            js = [j for j in banco._de_js(r["dados"])["p"]["jogadores"]]
            assert len(js) == 2
            dentro.update(j for j in js if "@" in j)
        assert dentro == Counter(es)
