# Proposta — função SQL transacional para a Carteira (T$) · NÃO APLICADA

> Status: **proposta para sua aprovação**. Nada abaixo foi aplicado nem alterou o modelo financeiro atual.

## 1. Problema que resolve
Hoje o "caixa" vive no documento `comp_cart` (JSON), e cada gasto/crédito entra no livro `wg_creditos` com chave única. Não existe, no banco, **uma conta corrente com saldo** que impeça dois débitos simultâneos de passarem do saldo. A trava por conta (`wg_trava`) e o "saldo livre" tornam isso raro, mas não impossível (o fechamento diário e as partidas calculam o saldo fora do banco).

## 2. Desenho
**Nova tabela `wg_saldo`** (uma linha por e-mail): `saldo_centavos` (caixa), `reservado_centavos` (compras agendadas + risco de partidas abertas), `seq`, `atualizado`. Check `saldo_centavos >= 0` e `reservado_centavos >= 0`.
**`wg_creditos` ganha colunas aditivas e opcionais:** `seq bigint` (por e-mail), `saldo_apos_centavos bigint`. Índice único `(email, seq) where seq is not null`. Linhas antigas ficam com `seq` nulo (compatíveis; nada é reescrito).
**Função `wg_movimentar(p_email, p_chave, p_tipo, p_valor_centavos, p_descricao, p_dados, p_exigir_livre)`** — numa única transação: (1) se a `chave` já existe, devolve o lançamento (idempotência); (2) `select … for update` na linha de `wg_saldo`; (3) refaz a checagem de idempotência sob o lock; (4) se for débito e `p_exigir_livre`, exige `saldo − reservado + valor ≥ 0`, senão `raise 'saldo_insuficiente'`; (5) atualiza `wg_saldo`; (6) insere em `wg_creditos` com `seq` e `saldo_apos`; (7) devolve JSON. Também `wg_reservar` / `wg_liberar` para compras agendadas e risco de partida.
**Segurança:** `security definer`, `revoke execute … from public, anon, authenticated`, `grant … to service_role` (só o backend chama). Todas as tabelas com RLS.

## 3. Compatibilidade com o que existe (ponto crítico)
O caixa verdadeiro hoje = `comp_cart.caixa` + créditos ainda não aplicados. Para não haver duas verdades:
1. **Fase 0 — sombra (sem efeito):** criar `wg_saldo`/colunas/função e uma **view de conciliação** que compara `wg_saldo` (derivado) com o caixa do documento. Nenhum código usa a função ainda.
2. **Fase 1 — semente:** em janela curta, `wg_saldo.saldo` ← caixa do documento (já com todos os créditos aplicados), gravando a "semente" em `wg_creditos` como lançamento `tipo='semente'` (rastreável). Rodar a conciliação até zerar divergências.
3. **Fase 2 — Reserva, clãs e guerras** passam a chamar `wg_movimentar` (substitui `_inserir_credito` + `trava`). Rollback: voltar a chamar `_inserir_credito`; o livro é o mesmo.
4. **Fase 3 — liquidação de partidas** (`trader_carteira.liquidar`): crédito/débito via função (perdas não podem ser recusadas: usam `p_exigir_livre=false`, mas passam pela mesma serialização).
5. **Fase 4 — fechamento diário e compras:** a execução de ordens passa a ser **lançamento no livro** (`tipo='ordem'`) via função, e `comp_cart.caixa` vira *derivado* do saldo. É a mudança mais sensível; só depois de 2 semanas de conciliação limpa.
6. **Fase 5 — aplicação:** ligar `p_exigir_livre=true` em todos os caminhos recusáveis.
Cada fase é reversível sem perda: o livro `wg_creditos` continua sendo a trilha de auditoria completa.

## 4. Esboço do SQL (rascunho; será testado em Postgres real antes de qualquer PR de migração)
```sql
create table if not exists wg_saldo (
  email text primary key, saldo_centavos bigint not null default 0 check (saldo_centavos >= 0),
  reservado_centavos bigint not null default 0 check (reservado_centavos >= 0),
  seq bigint not null default 0, atualizado text not null);
alter table wg_creditos add column if not exists seq bigint;
alter table wg_creditos add column if not exists saldo_apos_centavos bigint;
create unique index if not exists ux_wg_creditos_seq on wg_creditos (email, seq) where seq is not null;

create or replace function wg_movimentar(p_email text, p_chave text, p_tipo text, p_valor_centavos bigint,
    p_descricao text, p_dados jsonb, p_exigir_livre boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $$
declare s wg_saldo%rowtype; ja wg_creditos%rowtype; agora text := to_char(now() at time zone 'utc','YYYY-MM-DD"T"HH24:MI:SS.MS"Z"');
begin
  select * into ja from wg_creditos where chave = p_chave;
  if found then return jsonb_build_object('replay', true, 'seq', ja.seq); end if;
  insert into wg_saldo (email, atualizado) values (p_email, agora) on conflict (email) do nothing;
  select * into s from wg_saldo where email = p_email for update;
  select * into ja from wg_creditos where chave = p_chave;                      -- de novo, já sob o lock
  if found then return jsonb_build_object('replay', true, 'seq', ja.seq); end if;
  if p_valor_centavos < 0 and p_exigir_livre and s.saldo_centavos - s.reservado_centavos + p_valor_centavos < 0 then
    raise exception 'saldo_insuficiente' using errcode = 'P0001'; end if;
  update wg_saldo set saldo_centavos = saldo_centavos + p_valor_centavos, seq = seq + 1, atualizado = agora where email = p_email;
  insert into wg_creditos (id, email, conta_id, chave, tipo, valor, dia, descricao, criado_em, dados, seq, saldo_apos_centavos)
  values (gen_random_uuid()::text, p_email, p_email, p_chave, p_tipo, p_valor_centavos / 100.0, left(agora, 10), left(p_descricao, 120), agora, p_dados, s.seq + 1, s.saldo_centavos + p_valor_centavos);
  return jsonb_build_object('replay', false, 'seq', s.seq + 1, 'saldo_centavos', s.saldo_centavos + p_valor_centavos);
end $$;
revoke execute on function wg_movimentar(text,text,text,bigint,text,jsonb,boolean) from public, anon, authenticated;
```
(`wg_reservar`/`wg_liberar` seguem o mesmo molde com `reservado_centavos`.)

## 5. Testes que acompanharão
Postgres real (como `test_clan_postgres.py`): corrida de N débitos simultâneos (só os que cabem passam), idempotência sob concorrência, `saldo_insuficiente`, conciliação view = 0, imutabilidade do livro, permissões (anon/authenticated não executam), e execução repetida da migração.

## 6. Riscos
Dupla fonte de verdade durante as fases 1–4 (mitigada pela conciliação); mudança no fechamento diário (fase 4) é a de maior risco; `wg_creditos.valor` é `real` (float): a função converte de centavos e a conciliação compara em centavos; Supabase REST chama a função por `rpc` (1 round-trip, menos consultas que hoje).

## 7. Decisões que preciso de você
(a) Aprovar as 6 fases e a ordem; (b) janela para a **semente** (fase 1); (c) se perdas de partida podem ficar com `p_exigir_livre=false` (recomendado); (d) se o saldo "reservado" deve incluir o risco de partidas abertas (recomendado).
