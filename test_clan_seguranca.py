"""Isolamento das tabelas de Clãs/Reserva: só o backend com a chave secreta acessa; nenhuma chave privilegiada no repositório; toda rota exige login."""
import base64
import json
import pathlib
import re

import api.main as API
import banco
import clan_schema as S

RAIZ = pathlib.Path(__file__).parent


def _jwt(papel):
    p = base64.urlsafe_b64encode(json.dumps({"role": papel}).encode()).decode().rstrip("=")
    return f"eyJhbGciOiJIUzI1NiJ9.{p}.assinatura"


def test_chave_publica_e_recusada_e_so_a_secreta_passa(monkeypatch):
    for chave, esperado in ((_jwt("anon"), "publica"), ("sb_publishable_x", "publica"), (_jwt("service_role"), "secreta"), ("sb_secret_x", "secreta"), ("lixo", "desconhecida")):
        monkeypatch.setattr(banco, "_supabase", lambda c=chave: ("https://x.supabase.co", c))
        assert banco.tipo_de_chave() == esperado
    monkeypatch.setattr(banco, "_supabase", lambda: ("https://x.supabase.co", "sb_publishable_x"))
    monkeypatch.setattr(banco, "_selecionar", lambda *a, **k: [{"versao": 99}])
    banco._pronto_cache.clear()
    ok, motivo = banco.pronto(True)
    assert not ok and "pública" in motivo                                   # com a chave pública o backend se recusa a operar


def test_toda_tabela_nova_tem_rls_e_revoke_na_migracao():
    sub = S.sql_subida()
    for t in S.TABELAS_CLA:
        assert f"alter table {t} enable row level security;" in sub
    assert "revoke all on" in sub and "'anon','authenticated'" in sub
    assert "create policy" not in sub.lower()                               # sem política = nenhum acesso pela chave pública


def test_repositorio_nao_tem_chave_privilegiada_nem_o_app_acessa_tabelas_direto():
    padrao = re.compile(r"sb_secret_[A-Za-z0-9_\-]{10,}|eyJ[A-Za-z0-9_\-]{20,}\.[A-Za-z0-9_\-]{20,}\.[A-Za-z0-9_\-]{10,}")
    for p in RAIZ.rglob("*"):
        if p.suffix in (".py", ".yml", ".yaml", ".dart", ".html", ".md", ".sql", ".json") and ".git" not in p.parts and "build" not in p.parts and p.is_file() and p.name != pathlib.Path(__file__).name:
            txt = p.read_text(errors="ignore")
            assert not padrao.search(txt), f"possível chave em {p}"
    for p in list((RAIZ / "app").rglob("*.dart")) + [RAIZ / "trader_front" / "index.html"]:
        if p.exists():
            txt = p.read_text(errors="ignore")
            assert "rest/v1/clan_" not in txt and "rest/v1/wg_" not in txt and "from('clan_" not in txt   # o app só fala com a API do backend


def test_rotas_de_clas_exigem_login():
    rotas = [r for r in API.app.routes if getattr(r, "path", "").startswith("/clas")]
    assert rotas
    for r in rotas:
        deps = [d.call for d in r.dependant.dependencies]
        assert API.quem in deps, r.path
