# Guerras de Clãs — regras, fórmulas e operação

Tudo é decidido **no servidor** (`clan_guerra.py`, `clan_guerra_calculo.py`). O app só mostra e joga os gráficos pelas rotas `/trade/solo/{id}`.

## Calendário (horário de Brasília)
| Momento | O que acontece |
|---|---|
| Segunda → sexta 20h | O líder desafia outro clã (formato 5×5, 10×10 ou 20×20); o líder do desafiado aceita ou recusa. Depois do aceite, líder/oficiais definem a escalação. |
| Sexta 20h | Escalação trava. Vaga em aberto é completada pelos membros de **mais tempo de clã**. Clã sem elenco elegível → guerra cancelada **sem penalidade**. Desafio sem resposta expira. |
| Sábado 00h → domingo 00h | Cada escalado joga **5 gráficos** (25/50/100 por clã). |
| Domingo 00h → segunda 00h | Os **2/3/5 melhores** do sábado de cada clã jogam mais 5 gráficos (totais 35/65/125). A guerra dura 48 h. |
| Segunda 00h | Apuração automática. |

Regras de elenco: só entra quem tem **7+ dias no clã**; um clã só tem **uma guerra por vez**; ninguém está em dois clãs. Cada troca de escalação fica registrada (quem saiu, quem entrou, quem fez).

## Gráficos e capital
O servidor sorteia e grava os gráficos (`clan_battle_scenarios`) por **posição** na escalação: o jogador *n* dos dois clãs joga **os mesmos gráficos** com o **mesmo capital** (padrão T$ 5.000, virtual — não sai nem entra na Carteira). Ninguém escolhe gráfico; cada gráfico só pode ser jogado uma vez por jogador (índice único) e há **um gráfico aberto por jogador** (índice único). O resultado vem da partida do motor guardada no servidor, nunca de número enviado pelo app. Gráfico não jogado, desistido ou terminado depois do prazo vale 0.

## Pontuação por gráfico
1. **Lucro líquido** em T$ (com taxas): 1 ponto = T$ 1. É o fator principal.
2. **Bônus de qualidade**, limitado a **5% do capital** do gráfico e só somado se o lucro for ≥ 0:
   `bônus = cap × (0,30·R + 0,20·O + 0,30·A + 0,20·C)` com cada componente em [0,1]:
   R = retorno% ÷ 3% · O = operações ÷ 3 · A = operações lucrativas ÷ operações (exige ≥ 2) · C = 1 − drawdown ÷ 3% do capital.
3. **Placar do clã** = soma dos gráficos jogados.

**Participação mínima:** cada clã precisa ter jogado ≥ 60% dos gráficos esperados. Se qualquer um não alcançar, a guerra é **anulada** (sem vencedor, sem T$, sem pontos): não há vitória por ausência.
**Desempate:** pontuação total → lucro líquido → menor drawdown médio → mais operações lucrativas → **empate oficial**.

## Efeitos (só depois do resultado fechado e sem suspeita)
- **Pontos permanentes do clã** (vitória 30 · empate 15 · derrota 10): cada emissão é uma linha insert-only; o total do clã é a **soma das linhas** (refazer não soma duas vezes). Define o **nível** (limiares configuráveis). **O nível não entra em nenhuma conta da Reserva** (a função de rendimento nem recebe o nível; há teste).
- **Temporada** (mês de Brasília): vitória 3 · empate 1 · derrota 0 pontos. **Divisões** Bronze/Prata/Ouro/Platina/Diamante por pontos da temporada. Ranking e histórico por clã e por temporada.
- **Conquistas** (derivadas das estatísticas, inseridas uma vez): primeira guerra, primeira vitória, 5 e 10 vitórias, 3 seguidas, guerra perfeita (100% de participação).
- **T$**: cada jogador com ≥ 3 gráficos jogados recebe o valor do resultado do clã (vitória T$ 150 · empate T$ 100 · derrota T$ 50), limitado pelo **orçamento semanal global (inicial = T$ 0: nenhuma emissão)** e pelo **teto por jogador/semana**. Pontos, troféus, níveis, conquistas e temporadas funcionam sem T$. Ordem obrigatória: linha de emissão (`clan_battle_rewards`, chave única) → crédito na Carteira (tipo `guerra`, chave única). Se cair no meio, `reconciliar_recompensas` credita. Nada é emitido sem linha.

## Detecção de manipulação (segura a emissão até revisão de administrador)
`par_repetido` (mesmos dois clãs ≥ 2 guerras em 30 dias) · `resultado_outlier` (gráfico com retorno > 40% do capital) · `resultados_espelhados` (≥ 60% dos pares de gráficos com resultados opostos e relevantes). Com suspeita, o **resultado esportivo é registrado**, mas pontos e T$ ficam retidos; o administrador aprova (`POST /clas/guerras/{id}/revisao`) ou nega (nada é emitido).

## Proteções
Placar de guerra insert-only (gatilho no banco) · transições de estado por compare-and-set · participantes e gráficos únicos por índice · recompensas e pontos com chave única · um gráfico aberto por jogador · apuração, efeitos e job idempotentes e seguros para execução simultânea.

## Configuração (`config_sistema`, chave `clan_guerra`)
`corrida`, `capital_partida`, `graficos_por_jogador`, `domingo_top`, `bonus_cap_pct`, `bonus_piso`, `pesos`, `ret_ref_pct`, `ops_alvo`, `dd_ref_pct`, `min_participacao_pct`, `min_partidas_jogador`, `fecha_escalacao`, `nova_conta_dias`, `pontos_permanentes`, `pontos_temporada`, `divisoes`, `recompensa_*`, `orcamento_semanal`, `teto_jogador_semana`, `cooldown_mesmo_par_dias`, `max_guerras_mesmo_par`, `outlier_pct`, `espelho_pct`. Para parar toda emissão: `orcamento_semanal = 0`.

## Endpoints
`POST /clas/{id}/guerras` (desafiar) · `POST …/guerras/{gid}/responder` · `…/cancelar` · `GET …/guerras/atual` · `GET …/guerras/historico` · `GET …/guerras/{gid}` · `GET|POST …/guerras/{gid}/escalacao` · `POST …/guerras/{gid}/jogar` · `GET /clas/{id}/conquistas` · `GET /clas/ranking/temporada` · `POST /clas/guerras/{gid}/revisao` (admin). Job: `clan_guerra_job.py` (workflow `clan_guerra.yml`, de hora em hora sexta→segunda).

## Fora desta etapa
Pareamento automático de adversário; pontuação estratégica detalhada do motor (stop/risco/disciplina) — hoje o bônus usa retorno, operações, aproveitamento e consistência; telas Flutter (PR 7).

## Liberação financeira separada do resultado esportivo
`detalhe` expõe `liberacao_financeira` (`ok`, `retida_investigacao`, `negada`, `liberada_apos_revisao`). O administrador pode abrir investigação (`POST /clas/guerras/{id}/investigar`) mesmo sem suspeita automática: pontos e T$ ficam retidos até a decisão (`/revisao`); cada passo entra na trilha (`clan_history`) dos dois clãs. Métricas estratégicas do motor (stop, risco, disciplina) **ainda não vêm no resultado financeiro da partida** (`fin`); o bônus usa retorno, operações, aproveitamento e consistência calculados do `fin`.

## Correções da auditoria (regras acrescentadas)
* **Só joga quem é membro ativo do clã** no momento de reservar ou retomar cada gráfico. Quem sai ou é expulso sai das escalações das guerras vivas (registro `escalacao_invalidada`), perde o gráfico que estava aberto (vale 0) e **não reassume a vaga** se voltar ao clã; o que já foi jogado e fechado continua no placar. Clã dissolvido cancela as guerras vivas sem penalidade para o adversário.
* **Janela do gráfico**: não se inicia um gráfico que não caiba — duração (análise + replay, hoje 344 s) + `margem_fim_s` (30 s) antes do fim do sábado/domingo. Retomar um gráfico já aberto continua permitido dentro da janela.
* **Gráfico oculto**: o id do gráfico nunca vai para o app; ativo e período só são revelados quando a guerra encerra oficialmente (finalizada, anulada ou cancelada), porque o outro clã joga os mesmos gráficos.
* **Administração** (`/revisao`, `/investigar`): vale o papel EFETIVO da conta (gravado no banco ou elevado pela lista de admins dos secrets).
