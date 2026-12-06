"""Esquema dos AJUSTES do banco de perguntas do Aprender (migração 008). Aditivo; não toca em nada existente.

Guarda só o que a administração edita por cima do conteúdo original (texto da pergunta, explicação, fontes e data de conferência) e as fontes novas
que ela cadastra. As alternativas e a resposta certa NUNCA são editáveis por aqui. Sem estas tabelas o Aprender funciona igual (usa o conteúdo original)."""
from __future__ import annotations

from pathlib import Path

SCHEMA_AJ = 8
DESCRICAO = "Aprender: ajustes do banco de perguntas feitos pela administração"

TABELAS_AJ: dict[str, list[str]] = {
    # uma linha por pergunta ajustada (id = id do exercício, ex.: l_div_1); campos vazios (null) = usa o texto original
    "apr_ajustes": ["id text primary key", "pergunta text", "explicacao text", "fonte text", "validado text",
                    "por_h text not null", "em text not null", "historico text"],
    # fontes cadastradas pela administração (as fontes originais ficam no código)
    "apr_fontes": ["chave text primary key", "titulo text not null", "url text not null", "por_h text not null", "em text not null"],
}
_TABS = list(TABELAS_AJ)


def _ddl_pg() -> list[str]:
    return [f"create table if not exists {t} (\n  " + ",\n  ".join(c) + "\n);" for t, c in TABELAS_AJ.items()]


def sql_subida() -> str:
    """Migração 008 (aditiva e idempotente)."""
    lista = ",".join(f"'{t}'" for t in _TABS)
    p = ["-- Migração 008 · Ajustes do banco de perguntas · ADITIVA e idempotente (pode rodar mais de uma vez). Rode aj_008_validar.sql depois.",
         "begin;", *_ddl_pg(),
         "-- tabelas fechadas para a chave pública: só a chave secreta do servidor entra",
         *[f"alter table {t} enable row level security;" for t in _TABS],
         "do $$ declare r text; t text; begin foreach r in array array['anon','authenticated'] loop if exists (select 1 from pg_roles where rolname = r) then "
         f"foreach t in array array[{lista}] loop execute format('revoke all on table %I from %I', t, r); end loop; end if; end loop; end $$;",
         "insert into schema_versao (versao, aplicada_em, descricao) values "
         f"({SCHEMA_AJ}, to_char(now() at time zone 'utc', 'YYYY-MM-DD\"T\"HH24:MI:SS.MS\"Z\"'), '{DESCRICAO}') on conflict (versao) do nothing;",
         "commit;"]
    return "\n".join(p) + "\n"


def sql_validacao() -> str:
    lista = ",".join(f"'{t}'" for t in _TABS)
    return "\n".join([
        "-- Validação da migração 008: rode tudo de uma vez; a linha deve sair 2 | 0 | 0 | 0 | 1.",
        "select",
        f" (select count(*) from information_schema.tables where table_schema='public' and table_name in ({lista})) as tabelas,  -- 2 como esperado",
        f" (select count(*) from pg_tables where schemaname='public' and tablename in ({lista}) and not rowsecurity) as sem_rls,",
        f" (select count(*) from pg_policies where tablename in ({lista})) as politicas,",
        f" (select count(*) from information_schema.role_table_grants where table_name in ({lista}) and grantee in ('anon','authenticated')) as grants_publicos,",
        f" (select count(*) from schema_versao where versao = {SCHEMA_AJ}) as versao_8;",
        ""])


def sql_reversao() -> str:
    """Apaga só as tabelas de ajustes (as edições feitas). O conteúdo original do Aprender continua no código."""
    return "\n".join(["-- Reversão da migração 008: apaga as edições feitas no painel. Faça backup antes.", "begin;",
                      *[f"drop table if exists {t} cascade;" for t in reversed(_TABS)],
                      f"delete from schema_versao where versao = {SCHEMA_AJ};", "commit;", ""])


def gerar(pasta: Path | None = None) -> None:
    pasta = pasta or Path(__file__).with_name("docs") / "migracoes"
    pasta.mkdir(parents=True, exist_ok=True)
    (pasta / "aj_008_subir.sql").write_text(sql_subida(), encoding="utf-8")
    (pasta / "aj_008_validar.sql").write_text(sql_validacao(), encoding="utf-8")
    (pasta / "aj_008_reverter.sql").write_text(sql_reversao(), encoding="utf-8")


if __name__ == "__main__":
    gerar()
