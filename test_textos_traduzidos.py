"""Texto novo do app não pode ficar em português para quem joga em inglês ou espanhol."""
import importlib.util
import json
from pathlib import Path

RAIZ = Path(__file__).parent
_spec = importlib.util.spec_from_file_location("extrair_textos", RAIZ / "tools/idiomas/extrair.py")
X = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(X)

SO_ADMIN = {"admin_banco.dart", "admin_pergunta.dart", "central_seguranca.dart"}       # telas da administração, em português mesmo
SEM_TELA = {"api.dart", "config.dart", "erros_app.dart", "links_email.dart", "login.dart", "main.dart", "notif_icones.dart", "senha_nova.dart", "versao.dart",
            "personagem/personagem.dart", "idioma/idioma.dart", "treino/partida_treino.dart"}      # chaves, desenhos e textos que só se comparam
IGUAIS = {"TickerHunters", "TICKER HUNTER", "TICKER PASS", "Ticker Pass", "Trade Battle", "Google", "ETF", "US$", "XP", "TC", "ABC", "VWAP", "ADX", "MACD", "OBV", "POC",
          "Gap", "RSI", "RSI (14)", "ATR", "Bollinger", "5 min", "15 min", "30 min", "NVRM", "TRVU", "LMBV", "KZUL", "PXLU", "ZMBC"}      # nomes próprios e siglas
FONTES = {"Lilita", "LilitaOne", "Baloo2", "Roboto", "Rubik", "Barlow", "Nunito", "Inter"}
OUTROS = {"Normal", "Difícil", "Mestre", "Exception: ", "Stop: ", "ão", "ões", "Banco de perguntas do Aprender", "Criar clãs de teste"}       # códigos, pedaços e botões da administração


def test_nenhum_texto_novo_sem_traducao():
    """Só os textos inteiros: os que têm partes que mudam ({}) são montados de vários jeitos."""
    app = X.do_app()
    for idioma in ("en", "es"):
        d = json.loads((RAIZ / f"app/assets/idiomas/{idioma}.json").read_text())
        tem = {k.strip().lower() for k in d}
        falta = {t: f for t, f in app.items() if "{}" not in t and t.strip().lower() not in tem and f not in SO_ADMIN | SEM_TELA
                 and t not in IGUAIS | FONTES | OUTROS and not set(t) & set("|^[\\")}
        assert falta == {}, idioma
