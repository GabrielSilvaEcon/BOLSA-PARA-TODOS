-- Validação da migração 006: cada consulta deve retornar o esperado.
select count(*) as tabelas_criadas, 22 as esperado from information_schema.tables where table_schema='public' and table_name like 'clan\_%';
select tablename, rowsecurity from pg_tables where schemaname='public' and tablename like 'clan\_%' and not rowsecurity;  -- esperado: 0 linhas
select count(*) as gatilhos_imutaveis, 4 as esperado from pg_trigger where tgname like 'tr\_%\_imutavel' and not tgisinternal;
select versao, descricao from schema_versao where versao = 6;  -- esperado: 1 linha
