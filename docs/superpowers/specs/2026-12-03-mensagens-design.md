# Mensagens — desenho

Data: 2026-12-03 · Estado: **proposta, aguardando aprovação** · Nada implementado.

## Intenção e porquê
O sino do cabeçalho hoje só lista alertas do sistema (`GET /alertas`). O dono quer uma área **Mensagens**, tipo e-mail: ver tudo o que chega (alertas, avisos do clã, conversas) e **escrever**. Isso também tira da tela do clã o mural e as mensagens privadas, que já saíram na reorganização da tela do clã.

## Decisões do dono
- **Abordagem A:** conversas de verdade (histórico e respostas), numa tabela nova, mais uma caixa de entrada que junta conversas, avisos do clã e alertas.
- **Só amigos** trocam mensagens. Colegas de clã usam o chat do clã.
- **Aviso para o clã: só o líder** (oficiais não).

## Objetivos
1. O sino abre **Mensagens**, com abas **Tudo · Conversas · Avisos · Sistema**, cada item com remetente, trecho, hora e não lida.
2. **Conversa com amigo:** balões como no chat, histórico paginado e campo de resposta.
3. **Escrever:** escolher um amigo (lista de amigos aceitos) e enviar. O **líder** vê também **"Todo o clã"**, que vira aviso.
4. O número do sino passa a somar alertas não lidos, mensagens não lidas e avisos não vistos.
5. **Segurança:** só envia para amigo aceito; bloqueio em qualquer direção impede; limite de envio; denúncia de mensagem.

## Não objetivos
Grupos, anexos, e-mail de verdade, push no celular, mensagens para quem não é amigo, editar ou apagar a mensagem do outro.

## Anti-objetivos (seria falha mesmo funcionando)
- Mostrar o e-mail de alguém. Os amigos são identificados pelo código da conta (o mesmo do Social).
- Spam: um jogador mandando dezenas de mensagens por minuto.
- O bloqueio não funcionar (quem bloqueou continuar recebendo).
- Quebrar o sino atual: os alertas continuam aparecendo e sendo marcados como lidos como hoje.

## Restrições
- Servidor FastAPI (`api/main.py`), banco Supabase com RLS e sem políticas (só a API acessa), padrão da migração 006: arquivos `docs/migracoes/msg_007_subir.sql`, `msg_007_validar.sql` e `msg_007_reverter.sql`, aditivos, idempotentes, com revoke para anon/authenticated e versão 7 em `schema_versao`. **Quem aplica a migração é o dono, no SQL Editor.**
- A mudança no servidor só vale depois de um **deploy manual** no Render (Auto-Deploy está Off).
- App Flutter: o sino está em `app/lib/cabecalho.dart`/`alertas.dart`. A tela nova substitui a `AlertasTela` no toque do sino.

## Abordagens consideradas
| | | |
|---|---|---|
| **A (escolhida)** | Tabela de mensagens entre amigos + caixa que junta conversas, avisos (mural) e alertas | Completa; precisa de migração 007 e deploy |
| B | Mensagem vira notificação no sino do amigo | Sem conversa nem resposta |
| C | Abrir as "privadas" do clã para amigos | Presas ao clã no banco; mais arriscado |

## O desenho
**Banco (migração 007)**
- `msg_mensagens`: `id`, `de_h`, `para_h` (códigos das contas), `texto` (até 1000 caracteres), `chave` (idempotência: única por `de_h`), `criado_em`, `lida_em`, `removida`. Índices: `(para_h, criado_em)` e `(de_h, para_h, criado_em)`.
- `msg_leituras`: `conta_h`, `fonte` (ex.: `aviso:<clan_id>`), `visto_em`, com chave única (`conta_h`, `fonte`). Serve para saber quais avisos do clã a pessoa ainda não viu.
- RLS ligado, sem políticas, revoke para anon/authenticated. Versão 7.

**Servidor**
- `GET /mensagens`: caixa unificada. Traz as conversas (último trecho por amigo e não lidas), os avisos do meu clã (últimos 20, com não vistos) e o sistema (os mesmos itens de `/alertas`).
- `GET /mensagens/conversa/{h}?antes=`: 30 mensagens por página. Ao abrir, marca como lidas as recebidas.
- `POST /mensagens/enviar {para, texto, chave}`: exige amizade aceita e nenhum bloqueio entre os dois. Limite de 30 mensagens por hora por remetente e 1000 caracteres. É idempotente pela `chave`.
- `POST /mensagens/avisos/vistos`: marca os avisos do clã como vistos.
- `POST /mensagens/{id}/denunciar`: reaproveita a validação de denúncia do Social.
- `GET /mensagens/contagem`: número do sino (alertas não lidos + mensagens não lidas + avisos não vistos).
- **Aviso para o clã:** `POST /clas/{id}/aviso {texto, chave}`, **só o líder**. Grava no mural do clã como `tipo='aviso'`. O mural continua aceitando oficiais para os outros tipos, mas no app o mural sai e só o aviso fica.

**App**
- `MensagensTela`: abas Tudo / Conversas / Avisos / Sistema. Toque em conversa abre `ConversaTela`; toque em aviso abre o texto inteiro; toque em alerta marca como lido.
- `ConversaTela`: balões no estilo do chat do clã, com consulta a cada 10 s só com a tela aberta, campo de resposta e menu de denúncia.
- **Escrever** (botão no topo): escolher amigo, escrever e enviar. O líder vê também "Todo o clã".
- O sino passa a mostrar `GET /mensagens/contagem`. Se essa rota falhar (servidor antigo), volta ao número de alertas de hoje.
- No ⚙ da tela do clã, "Aviso para o clã" fica **só para o líder** e abre o Escrever já com "Todo o clã".

## Entrega e segurança
1. Código, testes (Python e Flutter) e PR. **Merge só com autorização.**
2. O dono aplica a migração 007 e roda a validação (como na 006).
3. Deploy manual da API. Conferência de `/saude` e das rotas novas.
4. Publicação do APK e do site.

Até o passo 3, o app novo continua funcionando com o servidor antigo: Mensagens mostra só o Sistema (alertas), e Escrever avisa "indisponível".

## Fica para o construtor
Os textos de vazio e de erro; o limite exato de paginação; o desenho dos balões (reaproveitar o do chat do clã); o tratamento do relógio nas datas.
