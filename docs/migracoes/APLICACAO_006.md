# Migração 006 — Clãs, Guerras e Reserva: revisão e roteiro de aplicação

**Não aplicada.** Arquivo único a usar: `docs/migracoes/clas_006_subir.sql` (estado final do PR #213).

| Arquivo | SHA-256 |
|---|---|
| `clas_006_subir.sql` (459 linhas) | `39d81d99a9dc216b0d4a1c18e3aed189a0ba68a444096578da869bd1ef56c362` |
| `clas_006_validar.sql` | `ee0c2476e9d1070b90961b4ccb1f7f087bdf6e76e547eae792761f4e9f641fe2` |
| `clas_006_reverter.sql` | `cd39143df234e466223c256604e6e193149a42ba4d6e6c2fb83a82f65c91b4a4` |

Conferir antes de colar: `sha256sum docs/migracoes/clas_006_subir.sql`. O arquivo é gerado por `python3 clan_schema.py` e um teste (`test_clan_schema.py`) falha se estiver diferente de `clan_schema.sql_subida()`. **Não usar versões antigas** (as dos PRs #208–#212 não atualizam colunas de tabelas já criadas).

## Ordem segura (decidida)
1. Backup → 2. aplicar `clas_006_subir.sql` → 3. `clas_006_validar.sql` → 4. só então fazer os merges (#207, #206, #208 … #213) → 5. deploy/restauração dos workflows, cada um com autorização própria.
O código novo EXIGE esta migração (a ausência de `wg_trava` faz liquidação e fechamento falharem de forma explícita, por decisão).

## O que a migração faz (revisado e testado em Postgres 16 com os papéis do Supabase)
Testado sobre o esquema ATUAL (`banco.sql_supabase()` do `main`, 19 tabelas, versões 1–5) com dados de exemplo:
* **Aditiva**: cria 28 tabelas (27 `clan_*` + `wg_trava`), 7 gatilhos de imutabilidade (+ as funções `fn_*_imutavel` e gatilhos de TRUNCATE: 14 objetos de gatilho no catálogo), índices, RLS em todas, `revoke` de `anon`/`authenticated` e 1 linha em `schema_versao` (versão 6).
* **Não altera nenhuma das 19 tabelas atuais**: colunas, índices, constraints, gatilhos, RLS e grants com hash idêntico antes/depois; dados das 18 tabelas de negócio idênticos (contagem + hash do conteúdo). `schema_versao` só ganha a linha 6.
* **Dependências**: apenas `contas(email)` (chave estrangeira) e `schema_versao`. Nenhuma tabela nova referencia `wg_creditos`, `tc_livro` etc.
* **Idempotente**: 2ª execução sem erro e sem diferença. Tempo: ~0,2 s.
* **Segurança**: 0 políticas (acesso negado por padrão com RLS), 0 grants para `anon`/`authenticated` nas novas (mesmo com os privilégios padrão do Supabase ligados), `service_role` lê. UPDATE, DELETE e TRUNCATE nos livros imutáveis são recusados.
* **Compatibilidade com o código antigo**: `banco.pronto()` só confere `schema_versao >= 1`; nada do código atual lê as tabelas novas.
* **Não testado** (depende do projeto real): REST do Supabase (PostgREST) nas tabelas novas, `max_rows` do projeto, plano de backup disponível, permissões do usuário do SQL Editor.

## 1. Backup (antes)
* Painel Supabase → *Database → Backups*: confirmar o backup mais recente (ou gerar um, se o plano permitir).
* Opção `pg_dump` (string de conexão em *Project Settings → Database*): `pg_dump "postgresql://postgres:SENHA@db.<ref>.supabase.co:5432/postgres" --schema=public -Fc -f bkp_antes_006.dump`.
* Mínimo: exportar CSV de `contas`, `perfis`, `wg_creditos`, `tc_livro`, `tc_compras`, `config_sistema`, `schema_versao` (*Table Editor → Export*).
* Como a migração é aditiva, o backup é seguro-extra: nada existente é tocado.

## 2. Aplicação (só com sua autorização)
1. *SQL Editor* → nova consulta → colar **todo** o `clas_006_subir.sql` → *Run*. Esperado: `Success`.
2. Em outra consulta, colar `clas_006_validar.sql` → *Run*. Esperado, nesta ordem:
   * `28 | 28` (tabelas criadas = esperado)
   * nenhuma linha (tabelas sem RLS)
   * `7 | 7` (gatilhos imutáveis)
   * `0 | 0` (políticas)
   * nenhuma linha (grants públicos)
   * `6 | Clãs, Guerras de Clãs e Reserva do Clã: tabelas, índices e livro imutável`
3. Conferir que os testes do app antigo seguem funcionando (`/saude/banco` → `{"ok": true, "banco": true}`).
Se qualquer resultado diferir: **não prosseguir** e me enviar a saída.

## 3. Rollback
* **Antes de qualquer uso real** (nenhum lançamento na Reserva): `clas_006_reverter.sql`. Remove as 28 tabelas, as funções de gatilho e a linha da versão 6. A reversão **recusa** executar se existir lançamento em `clan_reserve_ledger`.
* **Depois de uso real: não reverter por SQL.** Perdas: clãs, membros, Reserva (saldos e livro), convites, chat/mural/mensagens, votações, guerras, placares, recompensas, temporadas e conquistas. Permaneceria em `wg_creditos` o que já saiu das Carteiras (tipos `reserva`, `taxa`, `guerra`): sem a Reserva, esse T$ ficaria sem contrapartida, exigindo créditos compensatórios manuais. Forçar a reversão exige `set clan.forcar = 'sim';` na mesma sessão e backup feito.
* Reversão de código: `git revert` dos merges (na ordem inversa) + novo deploy; o banco com tabelas extras não atrapalha o código antigo.
* Testado em Postgres: reverter sobre banco com 1 crédito `reserva` removeu as tabelas e a versão 6, manteve as 19 tabelas antigas intactas e o crédito `reserva` permaneceu.

## Bloqueios de publicação (estado em 01/12/2026)
| Item | Estado | Como restaurar |
|---|---|---|
| Workflow `app_apk` (id 424439268) | **pausado** (`disabled_manually`) | `gh api -X PUT repos/GabrielSilvaEcon/BOLSA-PARA-TODOS/actions/workflows/424439268/enable` |
| Workflow `app_web` (id 424165110) | **pausado** | `... /workflows/424165110/enable` |
| Render `tickerhunters-api` — Auto-Deploy | **não consigo alterar daqui**: precisa ser desligado por você no painel (*Settings → Build & Deploy → Auto-Deploy: Off*). Original no repositório: `autoDeploy: true` (`render.yaml`); anote o valor do painel antes. | Mesmo caminho, *On* |
| Workflows agendados (`competicao` 410884916, `competicao-ao-vivo` 418849635, `competicao-meio-dia` 411650038, `competicao-parcial` 416294223, `monitor` 407688781, `trader_cenarios` 423365671, `api_acordado` 424672848) | **ativos, rodando código antigo** (o `main` não mudou). Nenhum merge acontece antes da migração. | Para pausar na janela de merges: `gh api -X PUT .../workflows/<id>/disable`; reativar com `/enable` |
| `clan_reserva.yml`, `clan_guerra.yml` | só passam a existir com o merge; Reserva sem emissão e orçamento das guerras T$ 0. Podem ser pausados logo após o merge, antes do 1º horário de cron. | idem |
Execuções em andamento na verificação: **nenhuma** (`in_progress` e `queued` vazios).
