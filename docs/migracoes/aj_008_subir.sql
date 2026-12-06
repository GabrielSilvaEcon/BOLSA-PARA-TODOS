-- Migração 008 · Ajustes do banco de perguntas · ADITIVA e idempotente (pode rodar mais de uma vez). Rode aj_008_validar.sql depois.
begin;
create table if not exists apr_ajustes (
  id text primary key,
  pergunta text,
  explicacao text,
  fonte text,
  validado text,
  por_h text not null,
  em text not null,
  historico text
);
create table if not exists apr_fontes (
  chave text primary key,
  titulo text not null,
  url text not null,
  por_h text not null,
  em text not null
);
-- tabelas fechadas para a chave pública: só a chave secreta do servidor entra
alter table apr_ajustes enable row level security;
alter table apr_fontes enable row level security;
do $$ declare r text; t text; begin foreach r in array array['anon','authenticated'] loop if exists (select 1 from pg_roles where rolname = r) then foreach t in array array['apr_ajustes','apr_fontes'] loop execute format('revoke all on table %I from %I', t, r); end loop; end if; end loop; end $$;
insert into schema_versao (versao, aplicada_em, descricao) values (8, to_char(now() at time zone 'utc', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"'), 'Aprender: ajustes do banco de perguntas feitos pela administração') on conflict (versao) do nothing;
commit;
