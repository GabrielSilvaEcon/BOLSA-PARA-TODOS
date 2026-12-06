-- Reversão da migração 008: apaga as edições feitas no painel. Faça backup antes.
begin;
drop table if exists apr_fontes cascade;
drop table if exists apr_ajustes cascade;
delete from schema_versao where versao = 8;
commit;
