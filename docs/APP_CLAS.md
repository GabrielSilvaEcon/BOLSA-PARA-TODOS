# App Flutter — Clãs, Reserva e Guerras (PR 7)

Princípio: **o app só mostra e pede**. Nenhuma regra de negócio, juro, rateio, limite, calendário, pontuação ou permissão é calculada no Flutter; o servidor decide e o app exibe a resposta. Toda operação financeira ou de escrita repetível leva uma `chave` (`chaveOp()`), gerada uma vez por intenção e reaproveitada se a pessoa tocar de novo — o servidor não duplica.

## Arquivos (todos novos, em `app/lib/cla/`)
| Arquivo | O que tem |
|---|---|
| `cla_tema.dart` | Identidade roxo + dourado escura (`ClaTema`, `ClaTela`, `ClaPainel`, `ClaBotao`, `ClaChip`, `ClaEstado` = carregando / erro com "Tentar de novo" / vazio com o urso), formatadores (`tcentavos`, `dataBr`). O urso só aparece em estados vazios e na vitória. |
| `cla_api.dart` | `ClaApi`: todas as chamadas (clãs, social, Reserva, guerras) + `CacheCla` (validade 30 s, invalidação por prefixo) + `chaveOp()`. |
| `cla_chat_controle.dart` | `ChatEstado` (junta por id, cursor, paginação para trás, ritmo do servidor) e `Polling` (consulta só com a tela à frente **e** o app em primeiro plano). |
| `cla_inicio.dart` | Página inicial do clã (abas e menu), privadas. |
| `cla_criar.dart` | Criação do clã: prévia, brasão, campos, quem pode entrar. Criar é grátis. |
| `cla_editar.dart` | Edição do clã (só o líder): abre a tela de criar já preenchida; nome e sigla não mudam. |
| `cla_aviso.dart` | Aviso para o clã (só o líder): escreve, vê como vai chegar e consulta os últimos avisos (`GET /mensagens`); envia por `POST /clas/{id}/aviso`. |
| `cla_moderacao.dart` | Moderação (líder e gestores): uma linha por mensagem denunciada (`GET /clas/{id}/moderacao`), uma aberta por vez, e as decisões arquivar, advertir, silenciar 24h e remover. Quem denunciou nunca sai do servidor; ninguém vê nem decide denúncia contra si. |
| `../mensagens.dart` | Mensagens (o sino), Conversa e Nova mensagem, com as peças do clã (`AbasMoldura`, `BalaoCla`, `BarraEscreverCla`, `SeloCla`). |
| `cla_recrutar.dart` | Recrutar: amigos sem clã, busca por nome ou @usuário (`GET /clas/{id}/recrutar`) e pedidos de entrada. O e-mail nunca aparece. |
| `cla_social.dart` | Chat (geral e privado) e mural. |
| `cla_reserva.dart` | Reserva do Clã. |
| `cla_guerra.dart` | Hub da guerra (desafio, aceitação, escalação, sábado, domingo, resultado), desafiar, escalar, histórico/conquistas, ranking. |
Alterado: `app/lib/home.dart` (+1 item "Clãs" na lista da Home). Backend: ver "Mudanças no servidor".

## Telas (as 19 da especificação)
1 Página inicial dos clãs (`ClaInicio`) · 2 Perfil do clã (`ClaPerfil`) · 3 Busca (`ClaBusca`) · 4 Criação (`ClaCriar`) · 5 Recrutar (`ClaRecrutar` + entrar/pedir no perfil) · 6 Lista de membros (no perfil, com cargo e online) · 7 Chat (`ClaChat`) · 8 Mural (`ClaMural`) · 9 Reserva (`ClaReserva`) · 10 Histórico de guerras (`ClaGuerraHistorico`) · 11 Desafio (`ClaGuerraDesafio`) · 12 Aceitação/recusa (hub, estado `desafio`) · 13 Escalação (`ClaGuerraEscalacao`) · 14 Sábado (hub, estado `sabado`) · 15 Classificação de sábado (hub) · 16 Classificados para domingo (hub) · 17 Domingo (hub, estado `domingo`) · 18 Resultado final (hub, `finalizada`/`anulada`) · 19 Ranking competitivo (`ClaRanking`). Extras: moderação, cargos, privadas.

## Navegação
Home → "Clãs" → `ClaInicio` → atalhos (perfil, chat, privadas, mural, Reserva, guerra, ranking; gestão e moderação conforme o cargo). A guerra joga os gráficos pela `PartidaTela` existente (`/clas/{id}/guerras/{gid}/jogar`): mesma mesa, sem duplicar o motor.

## Chat: polling, presença, cache e paginação
* Primeira carga: 30 mensagens mais recentes; `depois=<cursor>` a cada `proximo_ms` (5 s) traz só o novo; rolar para cima pede `antes=<mais antiga>`; lista invertida e preguiçosa (`ListView.builder`).
* `Polling` não consulta com o app em segundo plano nem com outra tela por cima, e consulta na hora ao voltar.
* Presença: o servidor renova `ultimo_acesso` quando a pessoa abre o clã **ou usa o chat** (no máximo 1 escrita/min).
* Erro de envio (ex.: silenciado) aparece em faixa acima do campo, sem cobrir o botão; o texto fica.

## Mudanças no servidor feitas junto
Orçamento de recompensas em T$ inicial = 0 · investigação administrativa (`POST /clas/guerras/{id}/investigar`) e `liberacao_financeira` separada do resultado esportivo · presença pelo chat · `detalhe` da guerra com nomes, `classificados_domingo`, `graficos_por_dia`, `resultado` · `/reserva` devolve a Selic vigente e a fonte.

## Testes
* Flutter: `app/test/cla_test.dart` — 41 testes (formatos, cache, estado do chat, polling com ciclo de vida, 19 telas com estados de carregamento/erro/vazio/dados, chaves idempotentes, permissões por cargo, medidas de desempenho). Suíte Flutter inteira: 138 passando.
* Integração app ⇄ servidor: `test_clan_contrato_app.py` — toda rota chamada por `cla_api.dart` existe no FastAPI (método + caminho) e as respostas trazem as chaves que as telas leem; mais o fluxo real de uma partida de guerra pelo motor em `test_clan_guerra.py`.

## Desempenho (medidas dos testes, VM de CI — referência, não promessa de aparelho)
| Cenário | Resultado |
|---|---|
| Chat com 600 mensagens | abre em ~75 ms; **11 balões construídos** de 600 (lista preguiçosa) |
| 60 s com o chat aberto | **13 consultas** (1 inicial + 12 de 5 s); com polling de 1 s seriam 60 |
| 60 s em segundo plano | **0 consultas** |
| Mesclar 4.000 itens (50% repetidos) | ~50–90 ms uma única vez; um polling típico mescla 0–5 itens |
| Busca digitando "lob" | **1 consulta** (espera parar de digitar 450 ms) |
Para aparelhos de entrada: listas paginadas e preguiçosas, sem imagens pesadas (brasão e capa são ícones/gradientes), `const` onde possível, cache de 30 s ao voltar para telas, consultas agregadas (`/clas/meu` traz clã + convites; `/reserva` traz minha conta + agregado + Selic).

## O que NÃO está no app (de propósito)
Cálculo de rendimento, divisão 90/10, rateio de dividendos, limites de depósito/saldo mínimo, calendário da guerra, pontuação, desempate, orçamento de T$ — tudo do servidor. O app mostra mensagens de erro do servidor como vieram.

## Atualização (correções da auditoria)
* **Hub da guerra**: usa o mesmo `Polling` do chat — consulta só com a tela à frente e o app em primeiro plano; 30 s em partida (sábado, domingo, apuração), 2 min na escalação/desafio, 5 min sem guerra; ao voltar de outra tela ou do segundo plano atualiza uma vez. No servidor, cada atualização do hub caiu de 16–18 para 6 consultas.
* **Edição do clã** (`ClaEditar`, só o líder; atalho no perfil e na gestão): lema, descrição, brasão, capa (5 gradientes), clã público/privado, aprovação de solicitações e depósito mínimo. O servidor valida permissão, textos e limites; a mensagem dele aparece como veio. Nome e sigla não mudam por aí.
* **Capa**: o perfil mostra o gradiente da capa escolhida.
* **Reserva**: com a emissão desligada (padrão), a tela avisa que os rendimentos ainda não estão ativos, que resgatar continua permitido e que não haverá pagamento retroativo.
* **Gráfico de guerra**: durante a partida e depois dela o ativo e o período aparecem como "Ativo oculto / Revelado quando a guerra terminar" até o encerramento oficial da guerra.

Placar da guerra: lucro ou prejuízo somado, em T$, de todos os jogadores do clã que operaram. Vence quem lucra mais ou, se todos perderem, quem perde menos.

Guerra: cada guerra tem um ativo só, sorteado pelo servidor quando ela começa e igual para todos (`ativo_da` em `clan_guerra_viva.py`).

Telas da guerra: `cla_guerra_viva.dart` é a aba (no ar: relógio, prêmio, ativo, placar e ENTRAR NA GUERRA; encerrada: pódio, ganhos, destaques e contagem da próxima),
`cla_guerra_jogar.dart` é operar em tela cheia, na mesma mesa da batalha (`mesa_nativa.dart` com `guerra:`; zoom, indicadores, stop e alvo na linha, ZERAR), `cla_guerra_placar.dart` é o placar (aba, troféu e "VER PLACAR COMPLETO") e `cla_guerra_dados.dart` faz as consultas.
Uma posição por vez, com preço médio; a ordem contrária reduz ou zera. `POST /clas/{id}/guerra-viva/protecao` põe o stop e o alvo, que o servidor confere no preço simulado (`MJ.toque`) sempre que a conta é lida, até o fim da guerra. O gráfico vem com 300 candles e depois só com os últimos (`n=3`).
Depois do fim, `GET /clas/{id}/guerra-viva` devolve os retornos no preço de fechamento (`resultado.fechos`), `eu.premio` (o que entrou na Carteira) e `meu_cla.pontos`.
