-- Migração 007 · Mensagens · ADITIVA e idempotente (pode rodar mais de uma vez). Rode msg_007_validar.sql depois.
begin;
create table if not exists msg_mensagens (
  id text primary key,
  de_h text not null,
  para_h text not null,
  texto text not null,
  chave text,
  criado_em text not null,
  lida_em text,
  removida integer not null default 0
);
create table if not exists msg_leituras (
  conta_h text not null,
  fonte text not null,
  visto_em text not null,
  primary key (conta_h, fonte)
);
create unique index if not exists ux_msg_chave on msg_mensagens (de_h, chave) where chave is not null;
create index if not exists ix_msg_para on msg_mensagens (para_h, criado_em);
create index if not exists ix_msg_par on msg_mensagens (de_h, para_h, criado_em);
-- tabelas fechadas para a chave pública: só a chave secreta do servidor entra
alter table msg_mensagens enable row level security;
alter table msg_leituras enable row level security;
do $$ declare r text; t text; begin foreach r in array array['anon','authenticated'] loop if exists (select 1 from pg_roles where rolname = r) then foreach t in array array['msg_mensagens','msg_leituras'] loop execute format('revoke all on table %I from %I', t, r); end loop; end if; end loop; end $$;
insert into schema_versao (versao, aplicada_em, descricao) values (7, to_char(now() at time zone 'utc', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"'), 'Mensagens: conversas entre amigos e leitura de avisos do clã') on conflict (versao) do nothing;
commit;
