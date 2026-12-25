-- Migração 009 · Excluir conta · pode rodar mais de uma vez. Não apaga nem muda nenhum dado: só deixa sair do histórico do clã quem excluir a conta.
begin;
drop trigger if exists tr_clan_history_imutavel on clan_history;
create trigger tr_clan_history_imutavel before update on clan_history for each row execute function fn_clan_history_imutavel();
drop trigger if exists tr_clan_leader_log_imutavel on clan_leader_log;
create trigger tr_clan_leader_log_imutavel before update on clan_leader_log for each row execute function fn_clan_leader_log_imutavel();
commit;
-- conferência: a linha deve sair 2
select count(*) as certo_se_2 from pg_trigger where tgname in ('tr_clan_history_imutavel', 'tr_clan_leader_log_imutavel') and (tgtype & 8) = 0;
