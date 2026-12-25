"""E-mails do login: os 4 idiomas têm todos os textos e os arquivos para colar no Supabase estão em dia."""
import importlib.util
import pathlib
import re

RAIZ = pathlib.Path(__file__).parent
_s = importlib.util.spec_from_file_location("emails_montar", RAIZ / "tools/emails/montar.py")
M = importlib.util.module_from_spec(_s)
_s.loader.exec_module(M)


def test_arquivos_em_dia():
    for p, t in M.arquivos().items():
        assert p.read_text(encoding="utf-8") == t, f"rode: python3 tools/emails/montar.py ({p.name})"


def test_todos_os_textos_em_todos_os_idiomas():
    for nome in ("confirmar-conta", "trocar-senha"):
        for lg in M.IDIOMAS:
            t = {**M.TEXTOS["comum"][lg], **M.TEXTOS[nome][lg]}
            assert all(t[c].strip() for c in (*M.CAMPOS, "assunto"))
        assert ".ConfirmationURL" in M.corpo(nome) and "\n" not in M.assunto(nome)


def test_idioma_do_modelo_e_o_que_o_app_grava():
    codigos = set(re.findall(r"\('([a-zA-Z-]+)',", (RAIZ / "app/lib/idioma/idioma.dart").read_text(encoding="utf-8")))
    assert set(M.IDIOMAS) <= codigos
    assert "'idioma': idiomaAtual.value.codigo" in (RAIZ / "app/lib/login.dart").read_text(encoding="utf-8")
