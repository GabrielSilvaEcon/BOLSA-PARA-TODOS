# Clãs, Guerras de Clãs e Reserva do Clã — Auditoria (Etapa 1) e plano técnico

Estado: PLANO, sem nenhuma alteração destrutiva. Nada aqui foi publicado em produção. Tudo abaixo foi conferido no código do repositório.

## 1. O que já existe e será reaproveitado

| Necessidade | O que o projeto já tem | Como será usado |
|---|---|---|
| Banco e migrations | `banco.py`: tabelas em `TABELAS`, índices em `INDICES`, script idempotente `sql_supabase()` para colar no SQL Editor, versões em `schema_versao`, SQLite nos testes, Supabase REST em produção. **Todas as tabelas têm RLS ligado e fechadas à chave pública**: só o servidor (chave secreta) lê e escreve | Novas tabelas `clan_*` entram no mesmo padrão (`TABELAS`+`INDICES`+nova `SCHEMA_CLAS`); migration = trecho SQL idempotente gerado por `sql_supabase()`. As políticas de acesso são do **servidor** (o app nunca fala com as tabelas) |
| Livro-razão com idempotência e concorrência | `tickercoins.py` (`tc_livro`: `seq` por conta + índice único `(conta_id, seq)` + `chave` única) e `wallet_game.py` (`wg_creditos`: `chave` única, aplicada à carteira por `competicao.aplicar_creditos`) | O livro da Reserva segue **o mesmo padrão** (seq + chave única). Não há transação SQL multi-tabela no Supabase REST: operações que tocam duas tabelas viram **sagas idempotentes** (registro de intenção + passos com chave única + retomada) |
| Dinheiro do jogo | Três economias que nunca se misturam: **T$** (Wallet Game, caixa da carteira, dinheiro das partidas), **TC** (TickerCoins) e **XP**. A partida do Trade Battle liquida em T$ (`trader_carteira.liquidar`) | "TS" do pedido é lido como **T$** (ver decisão D1). Débito do depósito = lançamento negativo no `wg_creditos` com chave única; crédito de resgate/rendimento = positivo |
| Configuração sem valores no código | `config_sistema` (chave por módulo, ex.: `tc_config`, `wg_config`) + `cfg_ler/cfg_gravar` | `clan_config` e `clan_reserve_config` no mesmo mecanismo; **nenhum valor econômico fixo no código** (só padrões iniciais, editáveis) |
| Nível do jogador | `nivel.py` (nível sai do XP da Jornada) | Requisito de nível para criar clã |
| Moderação/abuso | `abuso.py` (rajada, suspeitos; nunca suspende sozinho) e denúncias sociais (`/social/denunciar`) | Reuso para denúncia de mensagem e limite de envio; filtro de nomes impróprios será uma lista configurável nova |
| Notificações | `banco.sis_notif_inserir` (sino do app, com `dedup`) | Convites, expulsão, guerra, resgates |
| Amigos/online/chat | `amigos.py`, `/social*`, presença por último acesso | Presença do clã reaproveita o "visto" do jogador |
| Partidas e cenários | Partida solo do Trade Battle (`/trade/solo`), cenários reais gravados (`trader_dados`, `tb_corrida_*`), pontuação 70/30 e relatório; `escolher_corrida(formato, semente)` | Guerra = partidas solo **com cenário imposto pelo servidor** (mesma semente/ID para os dois clãs). O cliente nunca escolhe o gráfico |
| Ranking | `trofeus.py`, ranking semanal já existente (`/ranking/{jogo}` com `semana`) | Seleção inicial da escalação |
| Agendamento | GitHub Actions com cron + trava no banco (ex.: `competicao.yml` + `competicao_job.py`) | Fechamento semanal da Reserva, abertura/fechamento de guerra e votações vencidas rodam em job agendado e idempotente, **sem depender de o jogador abrir o app** |
| Selic | `macro_fontes.py` consulta o Banco Central (SGS 432, meta Selic % a.a.), domínio `bcb.gov.br` já permitido em `http_seguro.py` | Fonte única da taxa; tabela própria `clan_reserve_rates` guarda cada taxa com data de vigência |
| Visual | Roxo/dourado, `FundoCidade`, `Pressionavel`, `Entrada`, cartas e mascote | Telas novas seguem o mesmo kit |

## 2. O que NÃO existe e precisa ser criado

Clãs (cargos, convites, solicitações, votações), chat/mural/DM, guerras (matchmaking entre clãs, escalação, cenários travados, placar por jogador/clã), Reserva (livro, rendimentos, dividendos, saldos por conta), tabela de taxas com vigência, job semanal, telas (~20) e testes.

## 3. Modelo de dados (adaptado ao padrão do projeto)

Prefixo `clan_`. Chaves por e-mail, como o resto do projeto (`contas.email`). Todas com RLS ligado (default-deny para a chave pública).

**Clãs:** `clan_clans` (nome e sigla únicos sem diferença de maiúsculas, brasão, capa, lema, descrição, público/privado, depósito mínimo, nível permanente, pontos de progressão, líder), `clan_members` (cargo, entrada, saída, motivo), `clan_invites`, `clan_join_requests`, `clan_messages` (geral e privadas), `clan_announcements`, `clan_moderation` (denúncias e ações), `clan_expulsion_votes` + `clan_expulsion_ballots` + `clan_succession_ballots` (da votação antiga; sem uso), `clan_leader_log` (sucessão), `clan_history` (entradas e saídas).

**Reserva:** `clan_reserve_accounts` (uma por membro: capital aplicado, saldo disponível, reinvestir sim/não, datas), `clan_reserve_ledger` (**imutável**; seq por conta; saldo antes/depois; taxa; período; origem; chave única), `clan_reserve_rates` (Selic anual efetiva + vigência + fonte + data de coleta), `clan_reserve_runs` (cada fechamento semanal, chave única = semana + clã: impede pagar duas vezes), `clan_reserve_config` (via `config_sistema`).

**Guerras:** `clan_battles` (formato 5×5/10×10/20×20, estado, semana, clãs), `clan_battle_rosters` (escalação, sugestão do ranking, substituições), `clan_battle_scenarios` (cenários definidos e gravados pelo servidor antes do início), `clan_battle_matches` (uma por jogador por gráfico, ligada à partida solo), `clan_battle_operations`, `clan_battle_scores`, `clan_battle_rewards`.

## 4. Regras financeiras (Reserva do Clã)

1. **Entrada:** depósito único e validado pelo servidor; só então o membro é criado (saga: reserva do valor → conta da reserva → membro ativo; cada passo com chave única; falha em qualquer ponto desfaz pelo passo compensatório).
2. **Sem novos aportes** durante a permanência (o servidor recusa).
3. **Taxa:** `i_d = (1 + i_a)^(d/365) − 1`, com `d` em dias fracionários por segmento de vigência; semana com troca de taxa é cortada nos instantes de vigência; semana fechada nunca é recalculada; sem fonte nova usa-se a última taxa válida (e registra a data dela). Nunca se inventa taxa.
4. **Rendimento do período** = soma, por intervalo entre eventos (depósito, resgate, saída, reinvestimento) e segmentos de taxa, de `capital × i_d`. Capital só muda por evento; o rendimento do período não rende dentro do mesmo período (rende composto no fechamento, se reinvestido).
5. **Divisão:** 90% individual (proporcional a capital × tempo) e 10% dividendos (igual por pessoa, ponderado só pelo tempo de participação, independente do tamanho do depósito). Dividendo vai para saldo disponível; rendimento individual vai para saldo disponível ou para o capital (reinvestir).
6. **Arredondamento:** inteiros em centavos, método do maior resto, desempate determinístico por id: a soma paga **é exatamente** a soma calculada.
7. **Limites** (todos em `clan_reserve_config`, sem valor fixo no código): depósito mínimo/máximo, saldo mínimo, teto de rendimento semanal, teto por pessoa e por clã, emissão máxima por semana, liga/desliga do bônus de nível.
8. **Imutabilidade:** nada é apagado nem alterado; correção = lançamento compensatório com motivo e autor.

## 5. Guerras

- Formato 5×5/10×10/20×20 escolhido pelo líder, aceito pelo adversário; sábado: todos os escalados jogam 5 gráficos; domingo: 2/3/5 melhores jogam mais 5; soma das duas pontuações. Totais por clã 35/65/125 partidas.
- **Cenário igual para os dois clãs:** o servidor sorteia `(ativo, intervalo)` por posição (jogador n, gráfico g) uma vez, grava em `clan_battle_scenarios` e entrega o MESMO ID aos dois lados; ninguém escolhe o gráfico.
- **Pontuação:** 1 ponto por T$ líquido + pontuação estratégica (stop, risco, risco/retorno, disciplina, consistência) limitada a 5% do capital por gráfico e **nunca maior que o necessário para compensar**: o componente estratégico só é somado se o resultado financeiro do gráfico não for inferior a um piso configurável. Fórmula documentada e testada.
- Desempate: TS líquido acumulado → menor drawdown máximo → mais operações lucrativas → empate oficial.
- Escalação fecha sexta 20h (Brasília); ninguém em dois clãs na mesma rodada semanal; sem vitória automática por ausência; pareamento até 30 min, senão cancela sem penalidade.
- Recompensas e pontos de progressão são **parâmetros do servidor** e cada emissão gera lançamento rastreável.

## 6. Entrega em PRs pequenos (cada um com testes, nada vai a produção sem sua autorização)

1. **Reserva — motor de cálculo puro** (Selic→taxa do período, segmentos de vigência, rendimento por intervalo, divisão 90/10, maior resto) com testes matemáticos conhecidos. *Sem banco.*
2. Fundação de dados: tabelas `clan_*`, índices, configuração, livro imutável, `sql_supabase()` atualizado.
3. Reserva — serviço (depósito, resgates, reinvestimento, saga, idempotência, testes de concorrência) + job semanal + coleta da Selic.
4. Clãs — criação, membros, cargos, convites/solicitações, regras de entrada com depósito.
5. Clãs — governança (cargos Líder, Gestor, Olheiro e Membro; só o líder promove, rebaixa e expulsa, sem votação), sucessão, chat, mural, DM, moderação.
6. Guerras — desafio, matchmaking, escalação, cenários, partidas, pontuação, desempate, recompensas.
7. App Flutter — as ~20 telas ligadas aos endpoints reais.
8. Auditoria final (segurança, consultas, integridade contábil).

## 7. Decisões necessárias (bloqueiam partes do trabalho)

- **D1 — Qual é o "TS"?** Lido como **T$** (dinheiro da Wallet Game, usado nos resultados das partidas). Se for **TC** (TickerCoins), a Reserva usa o livro `tc_livro` e a guerra continua pontuando em T$ da partida. Preciso da confirmação.
- **D2 — Migrations no Supabase:** o projeto aplica o SQL colando no SQL Editor. Cada PR de tabelas trará o trecho SQL; **quem aplica é você**, e só depois eu ligo o código em produção.
- **D3 — Quem emite o rendimento?** Rendimento simulado da Selic **cria T$ novos** (emissão). Os tetos acima existem por isso; os valores iniciais serão conservadores e você os ajusta depois da auditoria econômica.
- **D4 — Mensagens privadas e chat:** sem tempo real pago, será atualização por consulta com intervalo curto e cache; mensagens guardam histórico paginado.
