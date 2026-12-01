-- Validação da migração 006: cada consulta deve retornar o esperado.
select count(*) as tabelas_criadas, 22 as esperado from information_schema.tables where table_schema='public' and table_name like 'clan\_%';
select tablename, rowsecurity from pg_tables where schemaname='public' and tablename like 'clan\_%' and not rowsecurity;  -- esperado: 0 linhas
select count(*) as gatilhos_imutaveis, 4 as esperado from pg_trigger where tgname like 'tr\_%\_imutavel' and not tgisinternal;
select count(*) as politicas_clan, 0 as esperado from pg_policies where tablename like 'clan\_%';  -- sem política = acesso negado à chave pública
select grantee, table_name from information_schema.role_table_grants where table_name like 'clan\_%' and grantee in ('anon','authenticated');  -- esperado: 0 linhas
select versao, descricao from schema_versao where versao = 6;  -- esperado: 1 linha
