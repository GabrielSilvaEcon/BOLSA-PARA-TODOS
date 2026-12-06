-- Validação da migração 008: rode tudo de uma vez; a linha deve sair 2 | 0 | 0 | 0 | 1.
select
 (select count(*) from information_schema.tables where table_schema='public' and table_name in ('apr_ajustes','apr_fontes')) as tabelas,  -- 2 como esperado
 (select count(*) from pg_tables where schemaname='public' and tablename in ('apr_ajustes','apr_fontes') and not rowsecurity) as sem_rls,
 (select count(*) from pg_policies where tablename in ('apr_ajustes','apr_fontes')) as politicas,
 (select count(*) from information_schema.role_table_grants where table_name in ('apr_ajustes','apr_fontes') and grantee in ('anon','authenticated')) as grants_publicos,
 (select count(*) from schema_versao where versao = 8) as versao_8;
