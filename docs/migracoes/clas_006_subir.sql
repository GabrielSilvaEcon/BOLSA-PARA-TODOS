-- Migração 006 · Clãs, Guerras e Reserva · ADITIVA e idempotente (pode rodar mais de uma vez).
-- Pré-requisito: tabela contas (Passo 21). Rode a validação (clas_006_validar.sql) depois.
begin;
create table if not exists wg_trava (
  email text primary key,
  dono text not null,
  expira_em text not null
);
create table if not exists clan_clans (
  id text primary key,
  nome text not null,
  nome_norm text not null,
  sigla text not null,
  sigla_norm text not null,
  lema text not null default '',
  descricao text not null default '',
  brasao text not null default '',
  capa text not null default '',
  publico integer not null default 1,
  deposito_minimo integer not null default 0,
  regras jsonb,
  lider text not null references contas(email),
  nivel integer not null default 1,
  pontos_guerra integer not null default 0,
  membros integer not null default 0,
  estado text not null default 'ativo' check (estado in ('ativo','dissolvido')),
  criado_em text not null,
  atualizado text not null
);
create table if not exists clan_members (
  id text primary key,
  clan_id text not null references clan_clans(id),
  email text not null references contas(email),
  cargo text not null default 'membro' check (cargo in ('lider','oficial','veterano','membro')),
  entrada_em text not null,
  saida_em text,
  motivo_saida text,
  ativo integer not null default 1,
  ultimo_acesso text
);
create table if not exists clan_invites (
  id text primary key,
  clan_id text not null references clan_clans(id),
  de_email text not null,
  para_email text not null,
  estado text not null default 'pendente' check (estado in ('pendente','aceito','recusado','expirado','cancelado')),
  criado_em text not null,
  expira_em text not null
);
create table if not exists clan_join_requests (
  id text primary key,
  clan_id text not null references clan_clans(id),
  email text not null,
  mensagem text not null default '',
  estado text not null default 'pendente' check (estado in ('pendente','aceito','recusado','cancelado')),
  decidido_por text,
  criado_em text not null,
  decidido_em text
);
create table if not exists clan_history (
  id text primary key,
  clan_id text not null,
  email text not null,
  tipo text not null,
  detalhe jsonb,
  criado_em text not null
);
create table if not exists clan_messages (
  id text primary key,
  clan_id text not null,
  canal text not null default 'geral' check (canal in ('geral','privada','mural')),
  de_email text not null,
  para_email text,
  texto text not null,
  criado_em text not null,
  chave text,
  conversa text,
  removida integer not null default 0,
  removida_por text
);
create table if not exists clan_announcements (
  id text primary key,
  clan_id text not null,
  autor text not null,
  titulo text not null default '',
  texto text not null,
  fixado integer not null default 0,
  tipo text not null default 'comunicado' check (tipo in ('comunicado','aviso','publicacao')),
  chave text,
  criado_em text not null,
  removido integer not null default 0,
  removido_por text
);
create table if not exists clan_moderation (
  id text primary key,
  clan_id text not null,
  tipo text not null check (tipo in ('denuncia','silenciar','remover_mensagem','advertencia')),
  alvo_email text,
  mensagem_id text,
  autor text not null,
  motivo text not null default '',
  estado text not null default 'aberta' check (estado in ('aberta','resolvida','arquivada')),
  trecho text not null default '',
  decisao text,
  decidido_por text,
  criado_em text not null,
  resolvido_em text,
  ate text
);
create table if not exists clan_reads (
  id text primary key,
  clan_id text not null,
  email text not null,
  escopo text not null,
  visto_em text not null
);
create table if not exists clan_succession (
  id text primary key,
  clan_id text not null,
  estado text not null default 'aberta' check (estado in ('aberta','concluida','cancelada')),
  metodo text not null default 'votacao' check (metodo in ('oficial','votacao','criterio')),
  lider_antigo text not null,
  lider_novo text,
  inativo_dias integer not null default 0,
  candidatos jsonb,
  criterio text not null default '',
  abre_em text not null,
  encerra_em text,
  criado_em text not null,
  concluida_em text,
  dados jsonb
);
create table if not exists clan_succession_ballots (
  id text primary key,
  sucessao_id text not null references clan_succession(id),
  email text not null,
  candidato text not null,
  criado_em text not null
);
create table if not exists clan_expulsion_votes (
  id text primary key,
  clan_id text not null,
  alvo_email text not null,
  aberta_por text not null,
  motivo text not null,
  motivo_norm text not null default '',
  estado text not null default 'defesa' check (estado in ('defesa','votando','aprovada','rejeitada','sem_quorum','cancelada')),
  defesa_ate text not null,
  encerra_em text not null,
  defesa_texto text not null default '',
  elegiveis integer not null default 0,
  sim integer not null default 0,
  nao integer not null default 0,
  criado_em text not null,
  encerrada_em text
);
create table if not exists clan_expulsion_ballots (
  id text primary key,
  votacao_id text not null references clan_expulsion_votes(id),
  email text not null,
  voto text not null check (voto in ('sim','nao')),
  criado_em text not null
);
create table if not exists clan_leader_log (
  id text primary key,
  clan_id text not null,
  de_email text,
  para_email text not null,
  motivo text not null,
  criado_em text not null
);
create table if not exists clan_reserve_accounts (
  id text primary key,
  clan_id text not null,
  email text not null,
  capital integer not null default 0 check (capital >= 0),
  disponivel integer not null default 0 check (disponivel >= 0),
  deposito_inicial integer not null default 0,
  reinvestir integer not null default 0,
  seq integer not null default 0,
  aberta_em text not null,
  encerrada_em text,
  atualizado text not null
);
create table if not exists clan_reserve_ledger (
  id text primary key,
  conta_id text not null,
  clan_id text not null,
  email text not null,
  seq integer not null,
  tipo text not null check (tipo in ('deposito','resgate_parcial','resgate_total','rendimento_individual','dividendo','reinvestimento','saque_rendimento','resgate_expulsao','ajuste')),
  delta_capital integer not null default 0,
  delta_disponivel integer not null default 0,
  capital_apos integer not null,
  disponivel_apos integer not null,
  taxa_aa text,
  periodo_ini text,
  periodo_fim text,
  origem text not null default '',
  ref text not null default '',
  estorna text,
  chave text not null unique,
  criado_em text not null,
  dados jsonb
);
create table if not exists clan_reserve_rates (
  vigencia text primary key,
  taxa_aa text not null,
  fonte text not null,
  coletada_em text not null,
  dados jsonb
);
create table if not exists clan_reserve_runs (
  id text primary key,
  clan_id text not null,
  semana text not null,
  estado text not null default 'calculando' check (estado in ('calculando','concluido','falhou')),
  periodo_ini text not null,
  periodo_fim text not null,
  rendimento_total integer not null default 0,
  individual_total integer not null default 0,
  dividendos_total integer not null default 0,
  auditoria jsonb,
  criado_em text not null,
  concluido_em text
);
create table if not exists clan_battles (
  id text primary key,
  semana text not null,
  formato integer not null check (formato in (5,10,20)),
  a_clan text not null,
  b_clan text not null,
  estado text not null default 'desafio' check (estado in ('desafio','aceita','escalacao','sabado','intervalo','domingo','apurando','finalizada','anulada','cancelada')),
  origem text not null default 'desafio' check (origem in ('desafio','automatico')),
  inicio_em text,
  fim_em text,
  vencedor text,
  motivo_fim text,
  versao integer not null default 1,
  criado_em text not null,
  atualizado text not null,
  dados jsonb
);
create table if not exists clan_battle_rosters (
  id text primary key,
  battle_id text not null references clan_battles(id),
  clan_id text not null,
  email text not null,
  posicao integer not null default 0,
  origem text not null default 'ranking',
  substituiu text,
  feito_por text,
  criado_em text not null,
  ativo integer not null default 1
);
create table if not exists clan_battle_scenarios (
  id text primary key,
  battle_id text not null references clan_battles(id),
  dia text not null check (dia in ('sabado','domingo')),
  indice integer not null,
  ativo_ticker text not null,
  periodo jsonb,
  capital integer not null,
  tempo_grafico text not null,
  taxas jsonb,
  criado_em text not null
);
create table if not exists clan_battle_matches (
  id text primary key,
  battle_id text not null references clan_battles(id),
  scenario_id text not null,
  clan_id text not null,
  email text not null,
  partida_id text not null default '',
  estado text not null default 'aberta' check (estado in ('aberta','finalizada','expirada','desistiu')),
  posicao integer not null default 0,
  dia text not null default 'sabado',
  resultado_liquido real not null default 0,
  drawdown real not null default 0,
  ops_lucrativas integer not null default 0,
  n_ops integer not null default 0,
  retorno_pct real not null default 0,
  aproveitamento real not null default 0,
  pontos_estrategicos real not null default 0,
  pontos_total real not null default 0,
  iniciada_em text,
  finalizada_em text,
  dados jsonb
);
create table if not exists clan_battle_operations (
  id text primary key,
  match_id text not null references clan_battle_matches(id),
  seq integer not null,
  lado text not null,
  preco real not null,
  quantidade real not null,
  resultado integer not null default 0,
  criado_em text not null,
  dados jsonb
);
create table if not exists clan_battle_scores (
  id text primary key,
  battle_id text not null references clan_battles(id),
  clan_id text not null,
  pontos_liquidos integer not null default 0,
  pontos_estrategicos real not null default 0,
  drawdown real not null default 0,
  ops_lucrativas integer not null default 0,
  jogadas integer not null default 0,
  esperadas integer not null default 0,
  participacao real not null default 0,
  total real not null default 0,
  auditoria jsonb,
  calculado_em text not null
);
create table if not exists clan_season_stats (
  id text primary key,
  clan_id text not null,
  temporada text not null,
  pontos integer not null default 0,
  guerras integer not null default 0,
  vitorias integer not null default 0,
  empates integer not null default 0,
  derrotas integer not null default 0,
  divisao text not null default 'Bronze',
  atualizado text not null
);
create table if not exists clan_achievements (
  id text primary key,
  clan_id text not null,
  chave text not null,
  em text not null
);
create table if not exists clan_battle_rewards (
  id text primary key,
  battle_id text not null,
  clan_id text not null,
  email text,
  tipo text not null check (tipo in ('ts','pontos_guerra','xp')),
  valor integer not null,
  semana text not null default '',
  chave text not null unique,
  criado_em text not null,
  dados jsonb
);
create unique index if not exists ux_clan_msg_chave on clan_messages (clan_id, de_email, chave) where chave is not null;
create index if not exists ix_clan_msg_conversa on clan_messages (clan_id, conversa, criado_em);
create unique index if not exists ux_clan_mural_chave on clan_announcements (clan_id, autor, chave) where chave is not null;
create unique index if not exists ux_clan_denuncia on clan_moderation (mensagem_id, autor) where tipo = 'denuncia' and mensagem_id is not null;
create index if not exists ix_clan_mod_alvo on clan_moderation (alvo_email, tipo, ate);
create index if not exists ix_clan_reads on clan_reads (clan_id, email);
create unique index if not exists ux_clan_sucessao_aberta on clan_succession (clan_id) where estado = 'aberta';
create index if not exists ix_clan_sucessao on clan_succession (clan_id, criado_em);
create unique index if not exists ux_clan_nome on clan_clans (nome_norm) where estado = 'ativo';
create unique index if not exists ux_clan_sigla on clan_clans (sigla_norm) where estado = 'ativo';
create index if not exists ix_clan_busca on clan_clans (estado, publico, nivel);
create unique index if not exists ux_clan_membro_ativo on clan_members (email) where ativo = 1;
create index if not exists ix_clan_membros on clan_members (clan_id, ativo);
create unique index if not exists ux_clan_lider_unico on clan_members (clan_id) where ativo = 1 and cargo = 'lider';
create unique index if not exists ux_clan_convite on clan_invites (clan_id, para_email) where estado = 'pendente';
create index if not exists ix_clan_convite_para on clan_invites (para_email, estado);
create unique index if not exists ux_clan_pedido on clan_join_requests (clan_id, email) where estado = 'pendente';
create index if not exists ix_clan_hist on clan_history (clan_id, criado_em);
create index if not exists ix_clan_msg on clan_messages (clan_id, canal, criado_em);
create index if not exists ix_clan_msg_dm on clan_messages (para_email, criado_em);
create index if not exists ix_clan_mural on clan_announcements (clan_id, criado_em);
create index if not exists ix_clan_mod on clan_moderation (clan_id, estado);
create unique index if not exists ux_clan_voto_aberto on clan_expulsion_votes (clan_id, alvo_email) where estado in ('defesa','votando');
create index if not exists ix_clan_voto_motivo on clan_expulsion_votes (clan_id, alvo_email, motivo_norm, criado_em);
create unique index if not exists ux_clan_ballot on clan_expulsion_ballots (votacao_id, email);
create index if not exists ix_clan_leader_log on clan_leader_log (clan_id, criado_em);
create unique index if not exists ux_clan_reserva_conta on clan_reserve_accounts (clan_id, email) where encerrada_em is null;
create unique index if not exists ux_clan_reserva_seq on clan_reserve_ledger (conta_id, seq);
create index if not exists ix_clan_reserva_clan on clan_reserve_ledger (clan_id, criado_em);
create index if not exists ix_clan_reserva_run on clan_reserve_runs (semana);
create unique index if not exists ux_clan_batalha_ativa_a on clan_battles (a_clan) where estado not in ('finalizada','anulada','cancelada');
create unique index if not exists ux_clan_batalha_ativa_b on clan_battles (b_clan) where estado not in ('finalizada','anulada','cancelada');
create index if not exists ix_clan_batalha_semana on clan_battles (semana, estado);
create unique index if not exists ux_clan_roster on clan_battle_rosters (battle_id, clan_id, email) where ativo = 1;
create unique index if not exists ux_clan_cenario on clan_battle_scenarios (battle_id, dia, indice);
create unique index if not exists ux_clan_match on clan_battle_matches (scenario_id, email);
create index if not exists ix_clan_match_battle on clan_battle_matches (battle_id, clan_id);
create unique index if not exists ux_clan_op on clan_battle_operations (match_id, seq);
create unique index if not exists ux_clan_match_aberta on clan_battle_matches (battle_id, email) where estado = 'aberta';
create index if not exists ix_clan_reward on clan_battle_rewards (battle_id);
create index if not exists ix_clan_reward_semana on clan_battle_rewards (tipo, email, semana);
create index if not exists ix_clan_reward_clan on clan_battle_rewards (clan_id, tipo);
create unique index if not exists ux_clan_season on clan_season_stats (clan_id, temporada);
create index if not exists ix_clan_season_rank on clan_season_stats (temporada, pontos);
create unique index if not exists ux_clan_conq on clan_achievements (clan_id, chave);
create index if not exists ix_clan_roster_email on clan_battle_rosters (email, battle_id);
create or replace function fn_clan_reserve_ledger_imutavel() returns trigger language plpgsql as $f$ begin raise exception 'livro imutavel: clan_reserve_ledger'; end $f$;
drop trigger if exists tr_clan_reserve_ledger_imutavel on clan_reserve_ledger;
create trigger tr_clan_reserve_ledger_imutavel before update or delete on clan_reserve_ledger for each row execute function fn_clan_reserve_ledger_imutavel();
drop trigger if exists tr_clan_reserve_ledger_trunc on clan_reserve_ledger;
create trigger tr_clan_reserve_ledger_trunc before truncate on clan_reserve_ledger for each statement execute function fn_clan_reserve_ledger_imutavel();
create or replace function fn_clan_battle_rewards_imutavel() returns trigger language plpgsql as $f$ begin raise exception 'livro imutavel: clan_battle_rewards'; end $f$;
drop trigger if exists tr_clan_battle_rewards_imutavel on clan_battle_rewards;
create trigger tr_clan_battle_rewards_imutavel before update or delete on clan_battle_rewards for each row execute function fn_clan_battle_rewards_imutavel();
drop trigger if exists tr_clan_battle_rewards_trunc on clan_battle_rewards;
create trigger tr_clan_battle_rewards_trunc before truncate on clan_battle_rewards for each statement execute function fn_clan_battle_rewards_imutavel();
create or replace function fn_clan_history_imutavel() returns trigger language plpgsql as $f$ begin raise exception 'livro imutavel: clan_history'; end $f$;
drop trigger if exists tr_clan_history_imutavel on clan_history;
create trigger tr_clan_history_imutavel before update or delete on clan_history for each row execute function fn_clan_history_imutavel();
drop trigger if exists tr_clan_history_trunc on clan_history;
create trigger tr_clan_history_trunc before truncate on clan_history for each statement execute function fn_clan_history_imutavel();
create or replace function fn_clan_leader_log_imutavel() returns trigger language plpgsql as $f$ begin raise exception 'livro imutavel: clan_leader_log'; end $f$;
drop trigger if exists tr_clan_leader_log_imutavel on clan_leader_log;
create trigger tr_clan_leader_log_imutavel before update or delete on clan_leader_log for each row execute function fn_clan_leader_log_imutavel();
drop trigger if exists tr_clan_leader_log_trunc on clan_leader_log;
create trigger tr_clan_leader_log_trunc before truncate on clan_leader_log for each statement execute function fn_clan_leader_log_imutavel();
create or replace function fn_clan_succession_ballots_imutavel() returns trigger language plpgsql as $f$ begin raise exception 'livro imutavel: clan_succession_ballots'; end $f$;
drop trigger if exists tr_clan_succession_ballots_imutavel on clan_succession_ballots;
create trigger tr_clan_succession_ballots_imutavel before update or delete on clan_succession_ballots for each row execute function fn_clan_succession_ballots_imutavel();
drop trigger if exists tr_clan_succession_ballots_trunc on clan_succession_ballots;
create trigger tr_clan_succession_ballots_trunc before truncate on clan_succession_ballots for each statement execute function fn_clan_succession_ballots_imutavel();
create or replace function fn_clan_battle_scores_imutavel() returns trigger language plpgsql as $f$ begin raise exception 'livro imutavel: clan_battle_scores'; end $f$;
drop trigger if exists tr_clan_battle_scores_imutavel on clan_battle_scores;
create trigger tr_clan_battle_scores_imutavel before update or delete on clan_battle_scores for each row execute function fn_clan_battle_scores_imutavel();
drop trigger if exists tr_clan_battle_scores_trunc on clan_battle_scores;
create trigger tr_clan_battle_scores_trunc before truncate on clan_battle_scores for each statement execute function fn_clan_battle_scores_imutavel();
create or replace function fn_clan_achievements_imutavel() returns trigger language plpgsql as $f$ begin raise exception 'livro imutavel: clan_achievements'; end $f$;
drop trigger if exists tr_clan_achievements_imutavel on clan_achievements;
create trigger tr_clan_achievements_imutavel before update or delete on clan_achievements for each row execute function fn_clan_achievements_imutavel();
drop trigger if exists tr_clan_achievements_trunc on clan_achievements;
create trigger tr_clan_achievements_trunc before truncate on clan_achievements for each statement execute function fn_clan_achievements_imutavel();
-- proteção: tabelas fechadas para a chave pública; só a chave secreta do servidor entra
alter table wg_trava enable row level security;
alter table clan_clans enable row level security;
alter table clan_members enable row level security;
alter table clan_invites enable row level security;
alter table clan_join_requests enable row level security;
alter table clan_history enable row level security;
alter table clan_messages enable row level security;
alter table clan_announcements enable row level security;
alter table clan_moderation enable row level security;
alter table clan_reads enable row level security;
alter table clan_succession enable row level security;
alter table clan_succession_ballots enable row level security;
alter table clan_expulsion_votes enable row level security;
alter table clan_expulsion_ballots enable row level security;
alter table clan_leader_log enable row level security;
alter table clan_reserve_accounts enable row level security;
alter table clan_reserve_ledger enable row level security;
alter table clan_reserve_rates enable row level security;
alter table clan_reserve_runs enable row level security;
alter table clan_battles enable row level security;
alter table clan_battle_rosters enable row level security;
alter table clan_battle_scenarios enable row level security;
alter table clan_battle_matches enable row level security;
alter table clan_battle_operations enable row level security;
alter table clan_battle_scores enable row level security;
alter table clan_season_stats enable row level security;
alter table clan_achievements enable row level security;
alter table clan_battle_rewards enable row level security;
-- defesa em profundidade: sem política = negado; também retira os privilégios dos papéis públicos do Supabase (se existirem)
do $$ declare r text; t text; begin foreach r in array array['anon','authenticated'] loop if exists (select 1 from pg_roles where rolname = r) then for t in select tablename from pg_tables where schemaname='public' and (tablename like 'clan\_%' or tablename = 'wg_trava') loop execute format('revoke all on %I from %I', t, r); end loop; end if; end loop; end $$;
insert into schema_versao (versao, aplicada_em, descricao) values (6, to_char(now() at time zone 'utc', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"'), 'Clãs, Guerras de Clãs e Reserva do Clã: tabelas, índices e livro imutável') on conflict (versao) do nothing;
commit;
