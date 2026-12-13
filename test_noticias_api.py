import noticias_api as NA

RSS = """<?xml version="1.0"?><rss><channel>
<item><title>Copom mantém Selic em 15% - G1</title><link>https://g1.globo.com/x</link><pubDate>{d}</pubDate><source url="https://g1.globo.com">G1</source></item>
<item><title>Bitcoin sobe 5% e passa de US$ 100 mil - InfoMoney</title><link>https://www.infomoney.com.br/y</link><pubDate>{d}</pubDate><source url="https://www.infomoney.com.br">InfoMoney</source></item>
</channel></rss>"""


def test_noticias_agrupa_e_filtra_por_tema():
    from email.utils import format_datetime
    from datetime import datetime, timezone
    txt = RSS.format(d=format_datetime(datetime.now(timezone.utc)))
    NA._CACHE.clear()
    r = NA.noticias("juros", baixar=lambda c: txt)
    assert [t["id"] for t in r["temas"]][0] == "juros"
    assert r["itens"] and all(x["tema"] == "juros" for x in r["itens"])
    assert {"titulo", "fonte", "url", "sentimento"} <= set(r["itens"][0])


def test_falha_da_fonte_nao_quebra():
    NA._CACHE.clear()
    assert NA.noticias(baixar=lambda c: None)["itens"] == []
