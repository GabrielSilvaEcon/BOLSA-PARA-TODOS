-- Reversão da migração 007: apaga as mensagens trocadas. Faça backup antes.
begin;
drop table if exists msg_leituras cascade;
drop table if exists msg_mensagens cascade;
delete from schema_versao where versao = 7;
commit;
