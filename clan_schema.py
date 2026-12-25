"""Clãs, Guerras e Reserva · esquema de dados (aditivo; nada existente é alterado).

Convenções do projeto: chaves por e-mail, datas ISO-8601 UTC em texto, dinheiro em CENTAVOS inteiros
(T$ = a moeda da Carteira; não existe moeda paralela), RLS ligado em todas as tabelas (só a chave secreta do servidor entra).
Livros-razão são imutáveis (gatilho barra UPDATE/DELETE) e idempotentes (chave única).
"""
SCHEMA_CLA = 6
DESCRICAO = "Clãs, Guerras de Clãs e Reserva do Clã: tabelas, índices e livro imutável"

TABELAS_CLA: dict[str, list[str]] = {
    # ---------------------------------------------------------------- trava de Carteira (exclusão mútua entre quem debita T$)
    "wg_trava": ["email text primary key", "dono text not null", "expira_em text not null"],
    # ---------------------------------------------------------------- clãs
    "clan_clans": [
        "id text primary key",
        "nome text not null", "nome_norm text not null",          # nome_norm = minúsculas sem acento: unicidade sem diferença de maiúsculas
        "sigla text not null", "sigla_norm text not null",
        "lema text not null default ''", "descricao text not null default ''",
        "brasao text not null default ''", "capa text not null default ''",
        "publico integer not null default 1", "deposito_minimo integer not null default 0",   # centavos
        "regras {JSON}",                                           # regras de recrutamento
        "lider text not null references contas(email)",
        "nivel integer not null default 1", "pontos_guerra integer not null default 0",      # progressão permanente (separada do ranking competitivo)
        "membros integer not null default 0",
        "estado text not null default 'ativo' check (estado in ('ativo','dissolvido'))",
        "criado_em text not null", "atualizado text not null"],
    "clan_members": [
        "id text primary key",                                     # clan_id|email
        "clan_id text not null references clan_clans(id)",
        "email text not null references contas(email)",
        "cargo text not null default 'membro' check (cargo in ('lider','oficial','veterano','membro'))",
        "entrada_em text not null", "saida_em text", "motivo_saida text",
        "ativo integer not null default 1",                        # índice único: ninguém fica em dois clãs
        "ultimo_acesso text"],
    "clan_invites": [
        "id text primary key", "clan_id text not null references clan_clans(id)",
        "de_email text not null", "para_email text not null",
        "estado text not null default 'pendente' check (estado in ('pendente','aceito','recusado','expirado','cancelado'))",
        "criado_em text not null", "expira_em text not null"],
    "clan_join_requests": [
        "id text primary key", "clan_id text not null references clan_clans(id)", "email text not null",
        "mensagem text not null default ''",
        "estado text not null default 'pendente' check (estado in ('pendente','aceito','recusado','cancelado'))",
        "decidido_por text", "criado_em text not null", "decidido_em text"],
    "clan_history": [
        "id text primary key", "clan_id text not null", "email text not null",
        "tipo text not null",                                      # entrou | saiu | expulso | promovido | rebaixado | lider_alterado ...
        "detalhe {JSON}", "criado_em text not null"],
    "clan_messages": [
        "id text primary key", "clan_id text not null",
        "canal text not null default 'geral' check (canal in ('geral','privada','mural'))",
        "de_email text not null", "para_email text",               # só nas privadas
        "texto text not null", "criado_em text not null",
        "chave text",                                               # idempotência do envio (duplo toque não duplica)
        "conversa text",                                            # nas privadas: "emailA|emailB" ordenado; uma consulta traz a conversa
        "removida integer not null default 0", "removida_por text"],
    "clan_announcements": [
        "id text primary key", "clan_id text not null", "autor text not null",
        "titulo text not null default ''", "texto text not null", "fixado integer not null default 0",
        "tipo text not null default 'comunicado' check (tipo in ('comunicado','aviso','publicacao'))",
        "chave text", "criado_em text not null", "removido integer not null default 0", "removido_por text"],
    "clan_moderation": [
        "id text primary key", "clan_id text not null",
        "tipo text not null check (tipo in ('denuncia','silenciar','remover_mensagem','advertencia'))",
        "alvo_email text", "mensagem_id text", "autor text not null", "motivo text not null default ''",
        "estado text not null default 'aberta' check (estado in ('aberta','resolvida','arquivada'))",
        "trecho text not null default ''",                          # cópia do trecho denunciado (nas privadas, só a mensagem denunciada: moderador não lê a conversa)
        "decisao text", "decidido_por text",
        "criado_em text not null", "resolvido_em text", "ate text"],
    "clan_reads": ["id text primary key", "clan_id text not null", "email text not null", "escopo text not null", "visto_em text not null"],
    "clan_succession": [
        "id text primary key", "clan_id text not null",
        "estado text not null default 'aberta' check (estado in ('aberta','concluida','cancelada'))",
        "metodo text not null default 'votacao' check (metodo in ('oficial','votacao','criterio'))",
        "lider_antigo text not null", "lider_novo text", "inativo_dias integer not null default 0",
        "candidatos {JSON}", "criterio text not null default ''", "abre_em text not null", "encerra_em text",
        "criado_em text not null", "concluida_em text", "dados {JSON}"],
    "clan_succession_ballots": [
        "id text primary key", "sucessao_id text not null references clan_succession(id)", "email text not null", "candidato text not null", "criado_em text not null"],
    "clan_expulsion_votes": [
        "id text primary key", "clan_id text not null", "alvo_email text not null", "aberta_por text not null",
        "motivo text not null", "motivo_norm text not null default ''",
        "estado text not null default 'defesa' check (estado in ('defesa','votando','aprovada','rejeitada','sem_quorum','cancelada'))",
        "defesa_ate text not null", "encerra_em text not null",    # 24 h de defesa antes de votar
        "defesa_texto text not null default ''", "elegiveis integer not null default 0",
        "sim integer not null default 0", "nao integer not null default 0",
        "criado_em text not null", "encerrada_em text"],
    "clan_expulsion_ballots": [
        "id text primary key",                                     # votacao|email: um voto por membro
        "votacao_id text not null references clan_expulsion_votes(id)", "email text not null",
        "voto text not null check (voto in ('sim','nao'))", "criado_em text not null"],
    "clan_leader_log": [
        "id text primary key", "clan_id text not null", "de_email text", "para_email text not null",
        "motivo text not null", "criado_em text not null"],
    # ---------------------------------------------------------------- Reserva do Clã
    "clan_reserve_accounts": [
        "id text primary key",                                     # clan_id|email
        "clan_id text not null", "email text not null",
        "capital integer not null default 0 check (capital >= 0)",       # aplicado (rende)
        "disponivel integer not null default 0 check (disponivel >= 0)", # rendimento/dividendo sacável
        "deposito_inicial integer not null default 0",
        "reinvestir integer not null default 0",
        "seq integer not null default 0",                          # último lançamento do livro (compare-and-set)
        "aberta_em text not null", "encerrada_em text", "atualizado text not null"],
    "clan_reserve_ledger": [
        "id text primary key", "conta_id text not null",           # = clan_reserve_accounts.id
        "clan_id text not null", "email text not null",
        "seq integer not null",
        "tipo text not null check (tipo in ('deposito','resgate_parcial','resgate_total','rendimento_individual','dividendo','reinvestimento','saque_rendimento','resgate_expulsao','ajuste'))",
        "delta_capital integer not null default 0", "delta_disponivel integer not null default 0",
        "capital_apos integer not null", "disponivel_apos integer not null",
        "taxa_aa text", "periodo_ini text", "periodo_fim text",
        "origem text not null default ''", "ref text not null default ''", "estorna text",   # lançamento compensado (nunca se edita)
        "chave text not null unique",                              # idempotência
        "criado_em text not null", "dados {JSON}"],
    "clan_reserve_rates": [
        "vigencia text primary key",                               # a taxa vale a partir deste instante, sem retroagir
        "taxa_aa text not null",                                   # fração anual efetiva (ex.: 0.1475)
        "fonte text not null", "coletada_em text not null", "dados {JSON}"],
    "clan_reserve_runs": [
        "id text primary key",                                     # semana|clan_id: impede pagar duas vezes
        "clan_id text not null", "semana text not null",
        "estado text not null default 'calculando' check (estado in ('calculando','concluido','falhou'))",
        "periodo_ini text not null", "periodo_fim text not null",
        "rendimento_total integer not null default 0", "individual_total integer not null default 0",
        "dividendos_total integer not null default 0",
        "auditoria {JSON}", "criado_em text not null", "concluido_em text"],
    # ---------------------------------------------------------------- Guerras de Clãs
    "clan_battles": [
        "id text primary key", "semana text not null",
        "formato integer not null check (formato in (5,10,20))",
        "a_clan text not null", "b_clan text not null",
        "estado text not null default 'desafio' check (estado in ('desafio','aceita','escalacao','sabado','intervalo','domingo','apurando','finalizada','anulada','cancelada'))",
        "origem text not null default 'desafio' check (origem in ('desafio','automatico'))",
        "inicio_em text", "fim_em text", "vencedor text", "motivo_fim text",
        "versao integer not null default 1",                        # compare-and-set
        "criado_em text not null", "atualizado text not null", "dados {JSON}"],
    "clan_battle_rosters": [
        "id text primary key",                                     # batalha|clan|email
        "battle_id text not null references clan_battles(id)", "clan_id text not null", "email text not null",
        "posicao integer not null default 0", "origem text not null default 'ranking'",   # ranking | substituicao
        "substituiu text", "feito_por text", "criado_em text not null", "ativo integer not null default 1"],
    "clan_battle_scenarios": [
        "id text primary key", "battle_id text not null references clan_battles(id)",
        "dia text not null check (dia in ('sabado','domingo'))", "indice integer not null",
        "ativo_ticker text not null", "periodo {JSON}",             # janela histórica fixada pelo servidor
        "capital integer not null", "tempo_grafico text not null", "taxas {JSON}", "criado_em text not null"],
    "clan_battle_matches": [
        "id text primary key", "battle_id text not null references clan_battles(id)",
        "scenario_id text not null", "clan_id text not null", "email text not null",
        "partida_id text not null default ''",
        "estado text not null default 'aberta' check (estado in ('aberta','finalizada','expirada','desistiu'))",
        "posicao integer not null default 0", "dia text not null default 'sabado'",
        "resultado_liquido real not null default 0", "drawdown real not null default 0", "ops_lucrativas integer not null default 0", "n_ops integer not null default 0",
        "retorno_pct real not null default 0", "aproveitamento real not null default 0",
        "pontos_estrategicos real not null default 0", "pontos_total real not null default 0", "iniciada_em text", "finalizada_em text", "dados {JSON}"],
    "clan_battle_operations": [
        "id text primary key", "match_id text not null references clan_battle_matches(id)",
        "seq integer not null", "lado text not null", "preco real not null", "quantidade real not null",
        "resultado integer not null default 0", "criado_em text not null", "dados {JSON}"],
    "clan_battle_scores": [
        "id text primary key",                                     # battle|clan
        "battle_id text not null references clan_battles(id)", "clan_id text not null",
        "pontos_liquidos integer not null default 0", "pontos_estrategicos real not null default 0",
        "drawdown real not null default 0", "ops_lucrativas integer not null default 0", "jogadas integer not null default 0", "esperadas integer not null default 0",
        "participacao real not null default 0", "total real not null default 0", "auditoria {JSON}", "calculado_em text not null"],
    "clan_season_stats": [
        "id text primary key", "clan_id text not null", "temporada text not null", "pontos integer not null default 0", "guerras integer not null default 0",
        "vitorias integer not null default 0", "empates integer not null default 0", "derrotas integer not null default 0", "divisao text not null default 'Bronze'", "atualizado text not null"],
    "clan_achievements": ["id text primary key", "clan_id text not null", "chave text not null", "em text not null"],
    "clan_battle_rewards": [
        "id text primary key", "battle_id text not null", "clan_id text not null", "email text",
        "tipo text not null check (tipo in ('ts','pontos_guerra','xp'))", "valor integer not null", "semana text not null default ''",
        "chave text not null unique",                              # idempotência: recompensa nunca sai duas vezes
        "criado_em text not null", "dados {JSON}"],
}

INDICES_CLA = [
    "create unique index if not exists ux_clan_msg_chave on clan_messages (clan_id, de_email, chave) where chave is not null",
    "create index if not exists ix_clan_msg_conversa on clan_messages (clan_id, conversa, criado_em)",
    "create unique index if not exists ux_clan_mural_chave on clan_announcements (clan_id, autor, chave) where chave is not null",
    "create unique index if not exists ux_clan_denuncia on clan_moderation (mensagem_id, autor) where tipo = 'denuncia' and mensagem_id is not null",
    "create index if not exists ix_clan_mod_alvo on clan_moderation (alvo_email, tipo, ate)",
    "create index if not exists ix_clan_reads on clan_reads (clan_id, email)",
    "create unique index if not exists ux_clan_sucessao_aberta on clan_succession (clan_id) where estado = 'aberta'",
    "create index if not exists ix_clan_sucessao on clan_succession (clan_id, criado_em)",
    "create unique index if not exists ux_clan_nome on clan_clans (nome_norm) where estado = 'ativo'",
    "create unique index if not exists ux_clan_sigla on clan_clans (sigla_norm) where estado = 'ativo'",
    "create index if not exists ix_clan_busca on clan_clans (estado, publico, nivel)",
    "create unique index if not exists ux_clan_membro_ativo on clan_members (email) where ativo = 1",
    "create index if not exists ix_clan_membros on clan_members (clan_id, ativo)",
    "create unique index if not exists ux_clan_lider_unico on clan_members (clan_id) where ativo = 1 and cargo = 'lider'",
    "create unique index if not exists ux_clan_convite on clan_invites (clan_id, para_email) where estado = 'pendente'",
    "create index if not exists ix_clan_convite_para on clan_invites (para_email, estado)",
    "create unique index if not exists ux_clan_pedido on clan_join_requests (clan_id, email) where estado = 'pendente'",
    "create index if not exists ix_clan_hist on clan_history (clan_id, criado_em)",
    "create index if not exists ix_clan_msg on clan_messages (clan_id, canal, criado_em)",
    "create index if not exists ix_clan_msg_dm on clan_messages (para_email, criado_em)",
    "create index if not exists ix_clan_mural on clan_announcements (clan_id, criado_em)",
    "create index if not exists ix_clan_mod on clan_moderation (clan_id, estado)",
    "create unique index if not exists ux_clan_voto_aberto on clan_expulsion_votes (clan_id, alvo_email) where estado in ('defesa','votando')",
    "create index if not exists ix_clan_voto_motivo on clan_expulsion_votes (clan_id, alvo_email, motivo_norm, criado_em)",
    "create unique index if not exists ux_clan_ballot on clan_expulsion_ballots (votacao_id, email)",
    "create index if not exists ix_clan_leader_log on clan_leader_log (clan_id, criado_em)",
    "create unique index if not exists ux_clan_reserva_conta on clan_reserve_accounts (clan_id, email) where encerrada_em is null",   # reabrir só depois de encerrar
    "create unique index if not exists ux_clan_reserva_seq on clan_reserve_ledger (conta_id, seq)",
    "create index if not exists ix_clan_reserva_clan on clan_reserve_ledger (clan_id, criado_em)",
    "create index if not exists ix_clan_reserva_run on clan_reserve_runs (semana)",
    "create unique index if not exists ux_clan_batalha_ativa_a on clan_battles (a_clan) where estado not in ('finalizada','anulada','cancelada')",
    "create unique index if not exists ux_clan_batalha_ativa_b on clan_battles (b_clan) where estado not in ('finalizada','anulada','cancelada')",
    "create index if not exists ix_clan_batalha_semana on clan_battles (semana, estado)",
    "create unique index if not exists ux_clan_roster on clan_battle_rosters (battle_id, clan_id, email) where ativo = 1",
    "create unique index if not exists ux_clan_cenario on clan_battle_scenarios (battle_id, dia, indice)",
    "create unique index if not exists ux_clan_match on clan_battle_matches (scenario_id, email)",
    "create index if not exists ix_clan_match_battle on clan_battle_matches (battle_id, clan_id)",
    "create unique index if not exists ux_clan_op on clan_battle_operations (match_id, seq)",
    "create unique index if not exists ux_clan_match_aberta on clan_battle_matches (battle_id, email) where estado = 'aberta'",     # um gráfico aberto por jogador (cliques simultâneos)
    "create index if not exists ix_clan_reward on clan_battle_rewards (battle_id)",
    "create index if not exists ix_clan_reward_semana on clan_battle_rewards (tipo, email, semana)",
    "create index if not exists ix_clan_reward_clan on clan_battle_rewards (clan_id, tipo)",
    "create unique index if not exists ux_clan_season on clan_season_stats (clan_id, temporada)",
    "create index if not exists ix_clan_season_rank on clan_season_stats (temporada, pontos)",
    "create unique index if not exists ux_clan_conq on clan_achievements (clan_id, chave)",
]
# Alguém só pode estar em UMA batalha por rodada: (semana, email) via escalação
INDICES_CLA.append("create index if not exists ix_clan_roster_email on clan_battle_rosters (email, battle_id)")

IMUTAVEIS = ["clan_reserve_ledger", "clan_battle_rewards", "clan_history", "clan_leader_log", "clan_succession_ballots", "clan_battle_scores", "clan_achievements"]

# nestes ninguém edita, mas a linha sai quando a pessoa exclui a conta (exclusao_conta.py); migração 009 em produção
APAGA_COM_A_CONTA = ("clan_history", "clan_leader_log")


def triggers(dialeto: str) -> list[str]:
    """Gatilhos que barram UPDATE/DELETE nos livros (compensa-se com novo lançamento, nunca editando)."""
    out = []
    for t in IMUTAVEIS:
        if dialeto == "sqlite":
            for op in ("update",) if t in APAGA_COM_A_CONTA else ("update", "delete"):
                out.append(f"create trigger if not exists tr_{t}_{op} before {op} on {t} "
                           f"begin select raise(abort, 'livro imutavel: {t}'); end")
        else:
            out.append(f"create or replace function fn_{t}_imutavel() returns trigger language plpgsql as $f$ "
                       f"begin raise exception 'livro imutavel: {t}'; end $f$")
            out.append(f"drop trigger if exists tr_{t}_imutavel on {t}")
            out.append(f"create trigger tr_{t}_imutavel before update{'' if t in APAGA_COM_A_CONTA else ' or delete'} on {t} "
                       f"for each row execute function fn_{t}_imutavel()")
            out.append(f"drop trigger if exists tr_{t}_trunc on {t}")
            out.append(f"create trigger tr_{t}_trunc before truncate on {t} "
                       f"for each statement execute function fn_{t}_imutavel()")
    return out


# ---------------------------------------------------------------- migração versionada (Supabase / Postgres)
def _ddl_pg() -> list[str]:
    out = []
    for t, cols in TABELAS_CLA.items():
        c = [x.replace("{JSON}", "jsonb") for x in cols]
        out.append(f"create table if not exists {t} (\n  " + ",\n  ".join(c) + "\n);")
    return out


def sql_subida() -> str:
    """Migração 006 (aditiva e idempotente): só cria; não altera nem apaga nada existente."""
    p = ["-- Migração 006 · Clãs, Guerras e Reserva · ADITIVA e idempotente (pode rodar mais de uma vez).",
         "-- Pré-requisito: tabela contas (Passo 21). Rode a validação (clas_006_validar.sql) depois.",
         "begin;", *_ddl_pg(), *[i + ";" for i in INDICES_CLA], *[g + ";" for g in triggers("postgres")],
         "-- proteção: tabelas fechadas para a chave pública; só a chave secreta do servidor entra",
         *[f"alter table {t} enable row level security;" for t in TABELAS_CLA],
         "-- defesa em profundidade: sem política = negado; também retira os privilégios dos papéis públicos do Supabase (se existirem)",
         "do $$ declare r text; t text; begin foreach r in array array['anon','authenticated'] loop if exists (select 1 from pg_roles where rolname = r) then "
         "for t in select tablename from pg_tables where schemaname='public' and (tablename like 'clan\\_%' or tablename = 'wg_trava') loop execute format('revoke all on %I from %I', t, r); end loop; end if; end loop; end $$;",
         "insert into schema_versao (versao, aplicada_em, descricao) values "
         f"({SCHEMA_CLA}, to_char(now() at time zone 'utc', 'YYYY-MM-DD\"T\"HH24:MI:SS.MS\"Z\"'), '{DESCRICAO}') on conflict (versao) do nothing;",
         "commit;"]
    return "\n".join(p) + "\n"


def sql_009() -> str:
    """Migração 009: o histórico do clã continua sem edição, mas as linhas de quem exclui a conta podem sair."""
    p = ["-- Migração 009 · Excluir conta · pode rodar mais de uma vez. Não apaga nem muda nenhum dado: só deixa sair do histórico do clã quem excluir a conta.", "begin;"]
    for t in APAGA_COM_A_CONTA:
        p += [f"drop trigger if exists tr_{t}_imutavel on {t};",
              f"create trigger tr_{t}_imutavel before update on {t} for each row execute function fn_{t}_imutavel();"]
    return "\n".join(p + ["commit;",
                          "-- conferência: a linha deve sair 2",
                          "select count(*) as certo_se_2 from pg_trigger where tgname in ("
                          + ", ".join(f"'tr_{t}_imutavel'" for t in APAGA_COM_A_CONTA) + ") and (tgtype & 8) = 0;"]) + "\n"


def sql_validacao() -> str:
    n = len(TABELAS_CLA)
    return "\n".join([
        "-- Validação da migração 006: cada consulta deve retornar o esperado.",
        f"select count(*) as tabelas_criadas, {n} as esperado from information_schema.tables where table_schema='public' and (table_name like 'clan\\_%' or table_name = 'wg_trava');",
        "select tablename, rowsecurity from pg_tables where schemaname='public' and (tablename like 'clan\\_%' or tablename = 'wg_trava') and not rowsecurity;  -- esperado: 0 linhas",
        "select count(*) as gatilhos_imutaveis, " + str(len(IMUTAVEIS)) + " as esperado from pg_trigger where tgname like 'tr\\_%\\_imutavel' and not tgisinternal;",
        "select count(*) as politicas_clan, 0 as esperado from pg_policies where tablename like 'clan\\_%' or tablename = 'wg_trava';  -- sem política = acesso negado à chave pública",
        "select grantee, table_name from information_schema.role_table_grants where (table_name like 'clan\\_%' or table_name = 'wg_trava') and grantee in ('anon','authenticated');  -- esperado: 0 linhas",
        f"select versao, descricao from schema_versao where versao = {SCHEMA_CLA};  -- esperado: 1 linha",
        ""])


def sql_reversao() -> str:
    """ATENÇÃO: apaga as tabelas de clãs/guerras/reserva e TODOS os dados delas (inclusive livros). Só antes de uso real."""
    p = ["-- Reversão da migração 006. DESTRUTIVA para as tabelas clan_*: faça backup antes (os livros contêm saldos).",
         "-- Nenhuma tabela anterior do projeto é tocada.", "begin;",
         "-- TRAVA: se já existem lançamentos financeiros, a reversão é recusada a menos que se declare, na mesma sessão: set clan.forcar = 'sim';",
         "do $$ begin if to_regclass('public.clan_reserve_ledger') is not null and coalesce(current_setting('clan.forcar', true), '') <> 'sim' "
         "and exists (select 1 from clan_reserve_ledger limit 1) then raise exception 'reversao recusada: ha lancamentos na Reserva (faca backup e use set clan.forcar = ''sim'')'; end if; end $$;"]
    p += [f"drop table if exists {t} cascade;" for t in reversed(list(TABELAS_CLA))]
    p += [f"drop function if exists fn_{t}_imutavel();" for t in IMUTAVEIS]
    p += [f"delete from schema_versao where versao = {SCHEMA_CLA};", "commit;", ""]
    return "\n".join(p)


if __name__ == "__main__":
    import pathlib
    d = pathlib.Path(__file__).with_name("docs") / "migracoes"
    d.mkdir(parents=True, exist_ok=True)
    (d / "clas_006_subir.sql").write_text(sql_subida())
    (d / "clas_006_validar.sql").write_text(sql_validacao())
    (d / "clas_006_reverter.sql").write_text(sql_reversao())
    (d / "conta_009_subir.sql").write_text(sql_009())
