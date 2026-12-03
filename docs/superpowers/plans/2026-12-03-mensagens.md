# Mensagens — plano de implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** O sino vira "Mensagens": caixa com conversas entre amigos, avisos do clã (só o líder envia) e os alertas atuais, mais um botão Escrever.

**Architecture:** Duas tabelas novas (`msg_mensagens`, `msg_leituras`) num módulo de esquema próprio (`msg_schema.py`, migração 007, no mesmo padrão de `clan_schema.py`). As regras ficam em `mensagens.py`, sem FastAPI. As rotas ficam em `api/main.py`. No app, `app/lib/mensagens.dart` substitui a `AlertasTela` no sino.

**Tech Stack:** Python 3.12, FastAPI, SQLite nos testes e Supabase/Postgres em produção; Flutter (`/opt/flutter/bin`).

**Spec:** `docs/superpowers/specs/2026-12-03-mensagens-design.md`

## Global Constraints
- Só **amigos aceitos** (`amigos.AMIGOS`, via `banco.social_relacoes`) trocam mensagens. Bloqueio em qualquer direção (`banco._bloqueio_entre(a_h, b_h)`) impede o envio.
- Identidade nas respostas: **código da conta** (`banco._h_conta(email)`, 24 hex). **Nenhum e-mail** sai nas rotas de mensagens.
- Texto: 1 a **1000** caracteres (aparado). Limite: **30 envios por hora** por remetente. Envio idempotente pela `chave` (mesmo remetente + mesma chave = mesma mensagem).
- **Aviso para o clã: só o líder.** Ele é gravado no mural (`clan_social.publicar`, `tipo="aviso"`).
- Migração **007**: aditiva e idempotente, RLS ligado, sem políticas, revoke para anon/authenticated, `schema_versao` versão 7. **Quem aplica é o dono.**
- Não mudar `GET /alertas` nem `POST /alertas/lidas`, que o app antigo ainda usa.
- O app novo precisa funcionar com o **servidor antigo**: se `/mensagens` falhar, mostra só os alertas e o Escrever avisa "indisponível".
- Nada é publicado sem a frase do dono.

## Review Focus
1. **Mensagem para quem deixou de ser amigo ou bloqueou depois:** recusa com erro claro, e a conversa antiga continua legível. (Task 2)
2. **A mesma `chave` enviada duas vezes** (toque duplo, rede lenta): uma mensagem só. (Task 2)
3. **Avisos de um clã de que a pessoa saiu:** não aparecem mais na caixa nem contam no sino. (Task 2)
4. **Servidor antigo sem `/mensagens`:** a tela não quebra e mostra os alertas. (Task 5)
5. **Texto vazio, só espaços ou com 1001 caracteres:** recusado no servidor, e o app não envia texto vazio. (Tasks 2 e 5)

---

### Task 1: Esquema e migração 007
**Files:** Create `msg_schema.py`, `test_msg_schema.py`, `docs/migracoes/msg_007_subir.sql`, `msg_007_validar.sql`, `msg_007_reverter.sql`. Modify `banco.py:164-165` (`TABELAS.update(_msg.TABELAS_MSG)`).

**Interfaces — Produces:** `SCHEMA_MSG = 7`, `TABELAS_MSG: dict[str, list[str]]` (mesmo formato de `TABELAS_CLA`), `INDICES_MSG: list[str]`, `sql_subida() -> str`, `sql_validacao() -> str`, `sql_reversao() -> str`.
- `msg_mensagens`: `id text primary key`, `de_h text not null`, `para_h text not null`, `texto text not null`, `chave text`, `criado_em text not null`, `lida_em text`, `removida integer not null default 0`; único `(de_h, chave)`; índices `(para_h, criado_em)` e `(de_h, para_h, criado_em)`.
- `msg_leituras`: `conta_h text not null`, `fonte text not null`, `visto_em text not null`, primary key `(conta_h, fonte)`.

- [ ] Testes: `test_tabelas_criadas_no_sqlite` (as 2 tabelas existem no banco de teste); `test_sql_subida_tem_rls_revoke_e_versao_7` (o texto contém `enable row level security` para as 2, `revoke`, `(7,` e `commit;`); `test_subida_idempotente` (todo `create` tem `if not exists`); `test_reversao_so_apaga_msg` (só `drop table if exists msg_`).
- [ ] Ver falhar → implementar → gerar os 3 `.sql` a partir das funções → ver passar → commit.

### Task 2: Regras em `mensagens.py`
**Files:** Create `mensagens.py`, `test_mensagens.py` (reaproveita a fixture `db` de `test_clan_servico`).

**Interfaces — Produces:**
- `class ErroMensagem(ValueError)`
- `enviar(de_email: str, para_h: str, texto: str, chave: str, agora: datetime | None = None) -> dict` → `{"id", "replay": bool}`
- `conversa(eu_email: str, outro_h: str, antes: str | None = None, limite: int = 30) -> dict` → `{"itens": [{"id","meu": bool,"texto","em","lida": bool}], "tem_mais": bool}` (marca como lidas as recebidas)
- `caixa(eu_email: str) -> dict` → `{"conversas": [{"com_h","nome","ultima","em","nao_lidas"}], "avisos": [{"id","clan","titulo","texto","em","novo": bool}], "sistema": [itens de /alertas]}`
- `avisos_vistos(eu_email: str) -> None`
- `nao_lidas(eu_email: str) -> int` (mensagens recebidas não lidas + avisos novos)
- `avisar_cla(clan_id: str, autor_email: str, texto: str, chave: str) -> dict` (só o líder; usa `clan_social.publicar(tipo="aviso")`)

- [ ] Testes: `test_envia_so_para_amigo` (sem amizade dá `ErroMensagem`, amigos enviam); `test_bloqueio_impede_nos_dois_sentidos`; `test_texto_vazio_e_longo_recusados` ("", "   ", 1001 caracteres); `test_limite_30_por_hora` (a 31ª dentro da hora falha, e 1 h depois volta a funcionar); `test_mesma_chave_nao_duplica` (`replay=True`, 1 linha); `test_conversa_marca_lidas_e_pagina` (35 mensagens: página de 30 com `tem_mais`, a seguinte pelo `antes`); `test_caixa_agrupa_por_amigo_e_conta_nao_lidas`; `test_ex_amigo_conversa_legivel_mas_nao_envia`; `test_avisos_so_do_meu_cla_e_vistos` (o aviso conta como novo até `avisos_vistos`; quem sai do clã não vê mais); `test_avisar_cla_so_lider` (oficial e membro recebem `ErroMensagem`); `test_nenhum_email_na_caixa` (`"@" not in str(caixa(...))`).
- [ ] Ver falhar → implementar → ver passar → commit.

### Task 3: Rotas da API
**Files:** Modify `api/main.py` (bloco novo depois de `/alertas/lidas`; e `/eu` passa a devolver `"mensagens": nao_lidas`). Create `test_mensagens_api.py`.

**Interfaces — Produces:** `GET /mensagens` → `caixa`; `GET /mensagens/conversa/{h}?antes=`; `POST /mensagens/enviar {para, texto, chave}`; `POST /mensagens/avisos/vistos`; `POST /mensagens/{id}/denunciar {motivo, texto}` (valida com `amigos.validar_denuncia` e grava como as denúncias do social); `POST /clas/{clan_id}/aviso {texto, chave}`. `ErroMensagem` vira 400 com a mensagem.

- [ ] Testes: `test_sem_login_401`; `test_fluxo_amigos_envia_le_e_responde`; `test_nao_amigo_400`; `test_aviso_lider_200_oficial_400`; `test_eu_traz_contagem_de_mensagens`.
- [ ] Ver falhar → implementar → ver passar (incluindo `test_api.py` e `test_clan_api.py`) → commit.

### Task 4: Aviso só para o líder no app
**Files:** Modify `app/lib/cla/cla_inicio.dart` (`_menuGestao`: "Aviso para o clã" aparece só se `cargo == 'lider'` e abre `EscreverTela(paraCla: id)`, que vem da Task 5); `app/test/cla_test.dart` e `cla_correcoes_test.dart`.
- [ ] Testes: oficial não vê "Aviso para o clã" no ⚙; o líder vê e o toque abre o Escrever com "Todo o clã". Ver falhar → implementar → ver passar → commit. (Feita depois da Task 5, porque usa `EscreverTela`.)

### Task 5: Tela de Mensagens no app
**Files:** Create `app/lib/mensagens.dart`, `app/test/mensagens_test.dart`. Modify `app/lib/cabecalho.dart:175-181` e `app/lib/navegacao.dart:122-124` (o sino abre `MensagensTela`); `cabecalho.dart:73` (número = `alertas + mensagens`).

**Interfaces — Produces:** `MensagensTela({required Api api})` com abas `Tudo`, `Conversas`, `Avisos`, `Sistema`; `ConversaTela({required Api api, required String com, required String nome})` (balões, consulta a cada 10 s só com a tela aberta, campo de resposta com `chave` estável por intenção); `EscreverTela({required Api api, String? paraCla, String? para})` (amigos vêm de `GET /social` → `amigos[].h/nome`; com `paraCla`, mostra "Todo o clã" e envia para `/clas/{id}/aviso`).

- [ ] Testes: a caixa lista conversa, aviso e alerta nas abas certas; tocar no alerta chama `POST /alertas/lidas`; tocar na conversa abre a `ConversaTela` com as mensagens; enviar manda a mesma `chave` se tocar de novo e limpa o campo; texto vazio não envia; **servidor antigo** (`/mensagens` dá erro) mostra a aba Sistema com os alertas e Escrever mostra "indisponível"; 320 px com fonte 1,3× sem estouro.
- [ ] Ver falhar → implementar → ver passar (`flutter test` inteiro e `flutter analyze` sem erros) → commit.

### Task 6: Entrega
- [ ] Suíte Python e Flutter inteiras verdes.
- [ ] PR com **merge só com a frase do dono**.
- [ ] O dono aplica `msg_007_subir.sql` e roda `msg_007_validar.sql` (esperado: 2 tabelas, 0 sem RLS, 0 políticas, 0 grants públicos, versão 7).
- [ ] Deploy manual da API (frase do dono); conferir `/saude` e `/mensagens` (401 sem login).
- [ ] Publicar o APK e o site (frase do dono).
