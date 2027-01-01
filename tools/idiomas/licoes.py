"""Lições em outros idiomas: junta as traduções de uma área em app/assets/idiomas/licoes/<código>.json.

Uso: python3 tools/idiomas/licoes.py <área> <lista.json>                                    guarda os textos da área
     python3 tools/idiomas/licoes.py <área> <lista.json> <traducoes.txt> <portugal.json>    soma as traduções aos arquivos do app
  traducoes.txt   número|inglês|espanhol
  portugal.json   {texto do Brasil: texto de Portugal} (só o que muda)
O arquivo de cada idioma é somado ao que já existe."""
import json
import re
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(RAIZ))
DEST = RAIZ / "app/assets/idiomas/licoes"
INICIO = "Comece por aqui: "                              # o mapa mostra o nome da trilha sem este começo


def pedacos_aula(texto: str) -> list[str]:
    """Os pedaços em que o app divide o texto de uma aula (blocosDaAula, em app/lib/aprender_aula.dart)."""
    out = []
    for linha in texto.split("\n"):
        l = linha.strip()
        if not l:
            continue
        if l.startswith("#"):
            out.append(re.sub(r"^#+\s*", "", l))
            continue
        for parte in re.split(r"(?<=[.!?;]) (?=\*\*[^*]{2,60}[:?]\*\*)", l):
            m = re.match(r"^(?:[-*] )?\*\*([^*]{2,60}?)(:|\?)\*\*\s*(.*)$", parte) or re.match(r"^(?:[-*] )?\*\*([^*]{2,60})\*\*(:)\s*(.*)$", parte)
            if m:
                out.append(m[1] + ("?" if m[2] == "?" else ""))
                out.append(m[3][:1].upper() + m[3][1:])
            else:
                out.append(parte[2:] if parte[:2] in ("- ", "* ") else parte)
    return out


def textos(area: str, trilha: str | None = None) -> list[str]:
    """Todo texto que uma pessoa vê nas lições da área (ou de uma trilha dela), em português do Brasil, sem repetir."""
    import aprender_areas as AA
    import edu_conteudo as E
    import jornada_conteudo as J
    s: list[str] = []

    def grafico(g: dict | None) -> None:
        if g:
            s.append(g.get("legenda") or "")
            s.extend(x.get("rotulo") or "" for x in g.get("linhas", []) + g.get("pontos", []))
            s.extend(g.get("nomes") or [])

    unidades = AA.unidades_da_area(area)
    if area == "certificacoes":                             # cada certificação tem o seu nome e as suas trilhas
        s += [c[k] for c in AA.CERTIFICACOES for k in ("titulo", "sub", "descricao")]
        unidades = [u for c in AA.CERTIFICACOES for u in AA.unidades_da_area(area, c["id"])]
    for u in unidades:
        if trilha and u["id"] != trilha:
            continue
        s += [u["titulo"], u.get("descricao") or ""]
        for l in J.LICOES:
            if l["unidade"] != u["id"]:
                continue
            s += [l["titulo"], l.get("cartao") or ""]
            a = E.POR_ID.get(l.get("aula") or "")
            if a:
                s.append(a["titulo"])
                for modo in ("iniciante", "intermediario", "avancado"):     # a aula muda com o modo de leitura da pessoa
                    s += pedacos_aula(a.get(modo) or "")
                for g in a.get("graficos") or []:
                    grafico(g)
            for e in l["exercicios"]:
                s += [e["pergunta"], e.get("instrucao") or ""]
                grafico(e.get("grafico"))
                s += [str(o) for o in e.get("opcoes", []) + e.get("itens", [])]
                s += [str(x) for p in e.get("pares", []) for x in p]
                s.append(e.get("explicacao") or "")
    return [x for x in dict.fromkeys(t.strip() for t in s) if re.search("[A-Za-zÀ-ÿ]", x)]


def main() -> None:
    if len(sys.argv) == 3:
        json.dump(textos(sys.argv[1]), open(sys.argv[2], "w"), ensure_ascii=False)
        return
    lista = json.load(open(sys.argv[2]))
    linhas = [l.rstrip("\n").split("|") for l in open(sys.argv[3]) if l.strip()]
    assert [int(l[0]) for l in linhas] == list(range(len(lista))), "falta tradução"
    por = {"en": {}, "es": {}, "pt-PT": json.load(open(sys.argv[4]))}
    for pt, (_, en, es) in zip(lista, linhas):
        assert pt.count("___") == en.count("___") == es.count("___"), pt
        assert en.count("**") % 2 == 0 and es.count("**") % 2 == 0, pt
        por["en"][pt], por["es"][pt] = en, es
    DEST.mkdir(parents=True, exist_ok=True)
    for cod, novo in por.items():
        for pt, t in list(novo.items()):
            if pt.startswith(INICIO):
                novo[pt[len(INICIO):]] = re.split(": ", t, maxsplit=1)[1]
        f = DEST / f"{cod}.json"
        tudo = {**(json.load(open(f)) if f.exists() else {}), **novo}
        f.write_text(json.dumps(dict(sorted(tudo.items())), ensure_ascii=False, indent=0) + "\n")
        print(cod, len(novo), "de", len(tudo))


if __name__ == "__main__":
    main()
