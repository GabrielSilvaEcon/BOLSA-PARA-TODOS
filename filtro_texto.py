"""Filtro das conversas (regras puras, sem banco nem rede).

· Palavrão comum: a mensagem passa com a palavra coberta por asteriscos.
· Ofensa grave (racismo, ódio, incentivo a se ferir) e pedido de conteúdo sexual: a mensagem é recusada.
· Dado pessoal (telefone, e-mail, rede social, endereço, documento, cartão) e link: a mensagem é recusada, para ninguém ser levado para fora do jogo.

É um filtro por lista: não entende o sentido da frase e não pega tudo. Por isso existem também a denúncia, o bloqueio e a moderação.
Palavras com outro sentido no mercado ou no português de Portugal ficam de fora de propósito ("retardado" de indicador, "bicha" de fila, "verga")."""
from __future__ import annotations

import re
import unicodedata

MSG_GRAVE = "Essa mensagem não pode ser enviada: tem ofensa grave ou conteúdo impróprio."
MSG_DADOS = "Para sua segurança, não mande telefone, e-mail, rede social, endereço, documento ou link nas conversas."

_LEVES = ("porra caralho merda buceta puta putas putaria putinha puteiro foder fuder fodase fodido fodida cuzao arrombado arrombada viado viadinho corno "
          "vagabunda vadia piroca xoxota xereca punheta boquete mongoloide fdp pqp vtnc vsf tnc krl "
          "fuck fucker fucking motherfucker shit bullshit bitch asshole cunt dickhead whore slut "
          "mierda joder coño gilipollas pendejo pendeja cabron maricon culero chingar chingada hijueputa").split()
_FRASES_LEVES = (r"foda[\s-]se", r"filh[oa]s? da puta", r"tom[ae]r? no cu", r"hijo de puta")
_GRAVES = "nigger nigga faggot nazista kys".split()
_FRASES_GRAVES = (r"seus? macacos?", r"sua macaca", r"preto fedido", r"heil hitler", r"sieg heil", r"estupr(?:a|ar|o|ador|ei)", r"(?:vai|va) se matar", r"se mate", r"suicide se",
                  r"kill (?:yourself|urself)", r"matate", r"nudes?", r"fotos? (?:sua |tua )?(?:pelad[ao]|nua?|sem roupa|intimas?)", r"(?:naked|nude) (?:pics?|photos?)",
                  r"fotos? desnud[ao]", r"porno(?:grafia)?", r"xvideos", r"sexo virtual")
# dentro de um nome (sem espaço), onde não dá para separar as palavras
_EM_NOME = ("caralho", "buceta", "filhadaputa", "merda", "porra", "nazista", "hitler", "arrombad", "cuzao", "fodase", "punheta", "piroca", "xoxota", "nigger", "nigga", "faggot",
            "fuck", "estupr", "pedofil", "motherf", "pornhub", "xvideos")

_TROCAS = {"0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "@": "a", "$": "s"}


def _simples(txt: str) -> str:
    """Minúsculas, sem acento e com 0/1/3/4/5/7/@/$ lidos como letra. Um caractere para cada caractere: a posição continua valendo."""
    out = []
    for ch in txt:
        b = (ch.lower() or ch)[0]
        if b != "ñ":
            b = unicodedata.normalize("NFD", b)[0]
        out.append(_TROCAS.get(b, b))
    return "".join(out)


def _palavra(p: str) -> str:
    """Aceita letra repetida (merrrda) e ponto, hífen ou sublinhado no meio (m.e.r.d.a); espaço no meio não, para não juntar palavras inocentes."""
    letras = [c for i, c in enumerate(p) if i == 0 or p[i - 1] != c]
    return r"[._\-]{0,2}".join(re.escape(c) + "+" for c in letras)


def _regex(palavras, frases) -> re.Pattern:
    return re.compile(r"(?<![a-zñ])(?:" + "|".join([*map(_palavra, palavras), *frases]) + r")(?![a-zñ])")


_RE_LEVE, _RE_GRAVE = _regex(_LEVES, _FRASES_LEVES), _regex(_GRAVES, _FRASES_GRAVES)

_REDES = r"(?:whats ?app|whats|wpp|zap ?zap|zap|telegram|discord|instagram|insta|snapchat|snap|tik ?tok|facebook)"
_RE_CONTATO = re.compile(
    rf"\b(?:meu|minha|teu|tua|seu|sua|me chama|me chame|chama|add|adiciona|me segue|passa|manda|my|your|mi|tu)\b[^.!?\n]{{0,18}}\b{_REDES}\b"
    rf"|\b{_REDES}\b ?(?:[:=@]|e @)", re.I)
_RE_EMAIL = re.compile(r"[\w.+\-]+ ?(?:@|\(at\)| arroba ) ?[\w\-]+(?:\.| ponto )\w{2,}|\b(?:gmail|hotmail|outlook)\b", re.I)
_RE_LINK = re.compile(r"https?://|\bwww\.|(?<![\w.])[a-z0-9\-]{2,}(?:\.[a-z0-9\-]+)*\.(?:com|net|org|xyz|site|online|app|io|link)(?:\.[a-z]{2})?(?![\w])|\b(?:t|wa|discord|bit)\.(?:me|gg|ly)/", re.I)
_RE_FONE = (
    re.compile(r"(?<![\d.,])(?:\+?55[\s.\-]?)?\(?[1-9][1-9]\)?[\s.\-]?9[\s.\-]?\d{4}[\s.\-]?\d{4}(?![\d%]|[.,]\d)"),       # celular com DDD
    re.compile(r"(?<![\d.,])9\d{4}-\d{4}(?!\d)|\(\d{2}\)\s?\d{4}[\s\-]?\d{4}(?!\d)"),                                       # celular sem DDD, fixo com DDD
    re.compile(r"\+(?!\d{1,3}(?:\.\d{3})+(?!\d))(?:\d[\s.\-()]{0,2}){10,14}(?![\d,])"))                                     # de outro país (e não "+1.000.000.000")
_RE_ENDERECO = re.compile(r"\b(?:[Rr]ua|[Aa]venida|[Aa]v\.|[Tt]ravessa|[Aa]lameda)\s+(?:d[aeo]s?\s+)?[A-ZÀ-Ý][^\n]{1,40}?\b\d{1,5}\b|\b\d{5}-\d{3}\b")
_RE_CPF = re.compile(r"(?<!\d)\d{3}\.?\d{3}\.?\d{3}-?\d{2}(?!\d)")
_RE_CARTAO = re.compile(r"(?<!\d)(?:\d{4}[ \-]?){3}\d{4}(?!\d)")


def _cpf(s: str) -> bool:
    d = [int(c) for c in s if c.isdigit()]
    if len(set(d)) == 1:
        return False
    for n in (9, 10):
        if sum(x * p for x, p in zip(d[:n], range(n + 1, 1, -1))) * 10 % 11 % 10 != d[n]:
            return False
    return True


def _luhn(s: str) -> bool:
    d = [int(c) for c in s if c.isdigit()][::-1]
    return sum(x if i % 2 == 0 else x * 2 - 9 * (x > 4) for i, x in enumerate(d)) % 10 == 0


def dado_pessoal(texto: str) -> bool:
    t = re.sub(r"[TR]\$ ?[\d.,]+", " ", str(texto or ""))          # valor em dinheiro não é telefone nem documento
    return bool(_RE_EMAIL.search(t) or _RE_LINK.search(t) or any(r.search(t) for r in _RE_FONE) or _RE_CONTATO.search(t) or _RE_ENDERECO.search(t)
                or any(_cpf(m.group()) for m in _RE_CPF.finditer(t)) or any(_luhn(m.group()) for m in _RE_CARTAO.finditer(t)))


def recusa(texto: str) -> str | None:
    """Por que a mensagem não pode ser enviada (pronto para a tela), ou None."""
    if _RE_GRAVE.search(_simples(str(texto or ""))):
        return MSG_GRAVE
    return MSG_DADOS if dado_pessoal(texto) else None


def cobrir(texto: str) -> str:
    """O texto com os palavrões trocados por asteriscos (a primeira letra fica)."""
    t = str(texto or "")
    for m in reversed(list(_RE_LEVE.finditer(_simples(t)))):
        a, b = m.span()
        t = t[:a + 1] + "*" * (b - a - 1) + t[b:]
    return t


def improprio(texto: str) -> bool:
    """Para nome, biografia e texto do clã, que ficam à mostra: aqui o palavrão também é recusado, não coberto."""
    s = _simples(str(texto or ""))
    return bool(_RE_GRAVE.search(s) or _RE_LEVE.search(s)) or any(em_nome(p) for p in str(texto or "").split())


def em_nome(nome: str) -> bool:
    """Palavrão ou ódio colado dentro de um nome (xXmerdaXx, m.e.r.d.a). Também sem os números, que podem ser só enfeite."""
    n = str(nome or "")
    return any(p in v for v in (re.sub(r"[^a-zñ]", "", _simples(n)), re.sub(r"[^a-zñ]", "", _simples(re.sub(r"\d", "", n)))) for p in _EM_NOME)
