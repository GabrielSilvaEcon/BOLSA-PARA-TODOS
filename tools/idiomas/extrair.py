"""Lista os textos em português que o app pode mostrar, já com as variáveis trocadas por {}.

Uso: python3 tools/idiomas/extrair.py            -> mostra o que falta traduzir em cada idioma
     python3 tools/idiomas/extrair.py --lista    -> todos os textos, com o arquivo de onde vieram (JSON)
"""
import glob
import json
import os
import re
import sys

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LETRAS = re.compile(r"[A-Za-zÀ-ÿ]{2,}")


def literais(s: str):
    """Cada texto entre aspas de um arquivo Dart (os vizinhos já emendados), inclusive os que estão dentro de ${...}."""
    out, i, n = [], 0, len(s)

    def pula(j):  # espaços e comentários
        while j < n:
            if s[j].isspace():
                j += 1
            elif s.startswith("//", j):
                j = s.find("\n", j)
                j = n if j < 0 else j
            elif s.startswith("/*", j):
                j = s.find("*/", j) + 2
            else:
                break
        return j

    def texto(j, cru):  # j está na aspa de abertura; devolve (conteúdo, posição depois da aspa final)
        q = s[j:j + 3] if s[j:j + 3] in ("'''", '"""') else s[j]
        j += len(q)
        b = []
        while not s.startswith(q, j):
            c = s[j]
            if c == "\\" and not cru:
                e = s[j + 1]
                b.append({"n": "\n", "t": "\t"}.get(e, e))
                j += 2
            elif c == "$" and not cru:
                if s[j + 1] == "{":
                    j = codigo(j + 2, True)
                else:
                    j += 1
                    while j < n and (s[j].isalnum() or s[j] == "_"):
                        j += 1
                b.append("{}")
            else:
                b.append(c)
                j += 1
        return "".join(b), j + len(q)

    def codigo(j, dentro):  # anda pelo código; com [dentro], para no } que fecha a interpolação
        nivel = 0
        while j < n:
            k = pula(j)
            if k >= n:
                return n
            j, c = k, s[k]
            cru = c == "r" and s[j + 1:j + 2] in ("'", '"') and not (s[j - 1].isalnum() or s[j - 1] == "_")
            if c in "'\"" or cru:
                ini, junto = j, ""
                while True:
                    t, j = texto(j + (1 if cru else 0), cru)
                    junto += t
                    k = pula(j)
                    if k < n and s[k] in "'\"":
                        j, cru = k, False
                        continue
                    break
                out.append((ini, junto))
            else:
                nivel += (c == "{") - (c == "}")
                if dentro and nivel < 0:
                    return j + 1
                j += 1
        return j

    codigo(0, False)
    return out


def mostravel(t: str) -> bool:
    """Parece texto de tela (e não chave, caminho, cor ou nome de peça)?"""
    limpo = t.replace("{}", " ").strip()
    if not LETRAS.search(limpo) or re.match(r"(assets/|package:|https?:|/|dart:|\.\.?/)", t) or re.search(r"\.(webp|png|dart|json|ogg|wav)$", t):
        return False
    return not re.fullmatch(r"[a-z0-9_./:?=&|{}$#-]+", t.strip())


def do_app() -> dict[str, str]:
    r: dict[str, str] = {}
    for f in sorted(glob.glob(os.path.join(RAIZ, "app/lib/**/*.dart"), recursive=True)):
        s = open(f, encoding="utf-8").read()
        s = re.sub(r"(?m)^(import|export|part)\b.*;$", "", s)
        for _, t in literais(s):
            if mostravel(t):
                r.setdefault(t, os.path.relpath(f, os.path.join(RAIZ, "app/lib")))
    return r


if __name__ == "__main__":
    app = do_app()
    if "--lista" in sys.argv:
        print(json.dumps(app, ensure_ascii=False, indent=0))
    else:
        for f in sorted(glob.glob(os.path.join(RAIZ, "app/assets/idiomas/*.json"))):
            d = json.load(open(f, encoding="utf-8"))
            falta = [t for t in app if t not in d]
            print(os.path.basename(f), "faltam", len(falta))
            for t in falta[:40]:
                print("  ", repr(t), app[t])
