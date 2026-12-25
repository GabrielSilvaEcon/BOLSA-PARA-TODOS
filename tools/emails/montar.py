"""Monta os e-mails do login (confirmar conta, trocar senha) para colar no Supabase: `python3 tools/emails/montar.py`.

Um só modelo por e-mail: ele escolhe o idioma pelo campo `idioma` que o app grava no cadastro (links_email.dart).
`printf` no teste do idioma: em conta sem o campo, comparar direto com `eq` faz o Supabase descartar o modelo."""
import json
import pathlib

RAIZ = pathlib.Path(__file__).resolve().parents[2]
TEXTOS = json.loads((RAIZ / "tools/emails/textos.json").read_text(encoding="utf-8"))
IDIOMAS = ("en", "es", "pt-PT", "pt-BR")                 # o último é o que vale quando o idioma não está gravado
CAMPOS = ("titulo", "texto", "botao", "copie", "aviso", "rodape")


def _escolha(partes: dict[str, str]) -> str:
    out = "".join(f'{{{{ {"else " if i else ""}if eq $i "{lg}" }}}}{partes[lg]}' for i, lg in enumerate(IDIOMAS[:-1]))
    return '{{ $i := printf "%v" .Data.idioma }}' + out + "{{ else }}" + partes[IDIOMAS[-1]] + "{{ end }}"


def assunto(nome: str) -> str:
    return _escolha({lg: TEXTOS[nome][lg]["assunto"] for lg in IDIOMAS})


def corpo(nome: str) -> str:
    def linha(lg: str) -> str:
        t = {**TEXTOS["comum"][lg], **TEXTOS[nome][lg]}
        return "\n" + "".join(f"{{{{ ${c} = {json.dumps(t[c], ensure_ascii=False)} }}}}" for c in CAMPOS) + "\n"
    abre = "".join(f'{{{{ ${c} := "" }}}}' for c in CAMPOS)
    fonte = "font-family:Arial,Helvetica,sans-serif;"
    return abre + "\n" + _escolha({lg: linha(lg) for lg in IDIOMAS}) + f"""
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" bgcolor="#0c1728" style="background:#0c1728"><tr><td align="center" style="padding:28px 12px">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:480px;{fonte}">
<tr><td align="center" style="padding-bottom:20px;font-size:28px;font-weight:bold;letter-spacing:1px"><span style="color:#f2b84b">TICKER</span> <span style="color:#4fc3ff">HUNTERS</span></td></tr>
<tr><td align="center" bgcolor="#132a47" style="background:#132a47;border:2px solid #b6954f;border-radius:14px;padding:28px 22px">
<h1 style="margin:0 0 14px;font-size:22px;color:#f2b84b">{{{{ $titulo }}}}</h1>
<p style="margin:0 0 24px;font-size:16px;line-height:1.5;color:#ffffff">{{{{ $texto }}}}</p>
<a href="{{{{ .ConfirmationURL }}}}" style="display:inline-block;background:#f2b84b;color:#0c1728;font-size:17px;font-weight:bold;text-decoration:none;padding:15px 30px;border-radius:10px">{{{{ $botao }}}}</a>
<p style="margin:26px 0 6px;font-size:13px;line-height:1.5;color:#b9c6d6">{{{{ $copie }}}}</p>
<p style="margin:0;font-size:12px;line-height:1.4;word-break:break-all"><a href="{{{{ .ConfirmationURL }}}}" style="color:#4fc3ff">{{{{ .ConfirmationURL }}}}</a></p>
</td></tr>
<tr><td align="center" style="padding:20px 10px 0;font-size:13px;line-height:1.5;color:#b9c6d6">{{{{ $aviso }}}}<br><br>{{{{ $rodape }}}}</td></tr>
</table></td></tr></table>
"""


def arquivos() -> dict[pathlib.Path, str]:
    d = RAIZ / "docs/emails"
    return {**{d / f"{n}.html": corpo(n) for n in ("confirmar-conta", "trocar-senha")},
            **{d / f"{n}.assunto.txt": assunto(n) + "\n" for n in ("confirmar-conta", "trocar-senha")}}


if __name__ == "__main__":
    for p, t in arquivos().items():
        p.write_text(t, encoding="utf-8")
        print(p.relative_to(RAIZ), len(t))
