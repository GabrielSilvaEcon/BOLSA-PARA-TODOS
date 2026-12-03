"""Esquema das Mensagens (migração 007): conversas entre amigos e marcação de avisos vistos. Aditivo; não toca em nada existente."""
from __future__ import annotations

SCHEMA_MSG = 7
DESCRICAO = "Mensagens: conversas entre amigos e leitura de avisos do clã"

TABELAS_MSG: dict[str, list[str]] = {
    # mensagem entre duas contas (códigos das contas, nunca e-mail); só amigos trocam (regra no servidor)
    "msg_mensagens": ["id text primary key", "de_h text not null", "para_h text not null", "texto text not null", "chave text",
                      "criado_em text not null", "lida_em text", "removida integer not null default 0"],
    # até quando a pessoa já viu uma fonte (ex.: "aviso:<clan_id>")
    "msg_leituras": ["id text primary key", "conta_h text not null", "fonte text not null", "visto_em text not null"],   # id = conta_h|fonte
}

INDICES_MSG = [
    "create unique index if not exists ux_msg_chave on msg_mensagens (de_h, chave) where chave is not null",
    "create index if not exists ix_msg_para on msg_mensagens (para_h, criado_em)",
    "create index if not exists ix_msg_par on msg_mensagens (de_h, para_h, criado_em)",
]


def _ddl_pg() -> list[str]:
    return [f"create table if not exists {t} (\n  " + ",\n  ".join(c) + "\n);" for t, c in TABELAS_MSG.items()]


def sql_subida() -> str:
    """Migração 007 (aditiva e idempotente)."""
    p = ["-- Migração 007 · Mensagens · ADITIVA e idempotente (pode rodar mais de uma vez). Rode msg_007_validar.sql depois.",
         "begin;", *_ddl_pg(), *[i + ";" for i in INDICES_MSG],
         "-- tabelas fechadas para a chave pública: só a chave secreta do servidor entra",
         *[f"alter table {t} enable row level security;" for t in TABELAS_MSG],
         "do $$ declare r text; t text; begin foreach r in array array['anon','authenticated'] loop if exists (select 1 from pg_roles where rolname = r) then "
         "foreach t in array array['msg_mensagens','msg_leituras'] loop execute format('revoke all on table %I from %I', t, r); end loop; end if; end loop; end $$;",
         "insert into schema_versao (versao, aplicada_em, descricao) values "
         f"({SCHEMA_MSG}, to_char(now() at time zone 'utc', 'YYYY-MM-DD\"T\"HH24:MI:SS.MS\"Z\"'), '{DESCRICAO}') on conflict (versao) do nothing;",
         "commit;"]
    return "\n".join(p) + "\n"


def sql_validacao() -> str:
    return "\n".join([
        "-- Validação da migração 007: rode tudo de uma vez; a linha deve sair 2 | 0 | 0 | 0 | 1.",
        "select",
        " (select count(*) from information_schema.tables where table_schema='public' and table_name in ('msg_mensagens','msg_leituras')) as tabelas,  -- 2 as esperado",
        " (select count(*) from pg_tables where schemaname='public' and tablename in ('msg_mensagens','msg_leituras') and not rowsecurity) as sem_rls,",
        " (select count(*) from pg_policies where tablename in ('msg_mensagens','msg_leituras')) as politicas,",
        " (select count(*) from information_schema.role_table_grants where table_name in ('msg_mensagens','msg_leituras') and grantee in ('anon','authenticated')) as grants_publicos,",
        f" (select count(*) from schema_versao where versao = {SCHEMA_MSG}) as versao_7;",
        ""])


def sql_reversao() -> str:
    """Apaga só as tabelas de mensagens (e as mensagens trocadas). Nada mais do projeto é tocado."""
    return "\n".join(["-- Reversão da migração 007: apaga as mensagens trocadas. Faça backup antes.", "begin;",
                      *[f"drop table if exists {t} cascade;" for t in reversed(list(TABELAS_MSG))],
                      f"delete from schema_versao where versao = {SCHEMA_MSG};", "commit;", ""])
