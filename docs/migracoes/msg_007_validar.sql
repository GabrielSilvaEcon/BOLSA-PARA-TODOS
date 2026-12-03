-- Validação da migração 007: rode tudo de uma vez; a linha deve sair 2 | 0 | 0 | 0 | 1.
select
 (select count(*) from information_schema.tables where table_schema='public' and table_name in ('msg_mensagens','msg_leituras')) as tabelas,  -- 2 as esperado
 (select count(*) from pg_tables where schemaname='public' and tablename in ('msg_mensagens','msg_leituras') and not rowsecurity) as sem_rls,
 (select count(*) from pg_policies where tablename in ('msg_mensagens','msg_leituras')) as politicas,
 (select count(*) from information_schema.role_table_grants where table_name in ('msg_mensagens','msg_leituras') and grantee in ('anon','authenticated')) as grants_publicos,
 (select count(*) from schema_versao where versao = 7) as versao_7;
