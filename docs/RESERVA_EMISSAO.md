# Reserva do Clã — política de emissão (inicial: ZERO)

A Reserva começa **sem emitir T$**: nenhum rendimento e nenhum dividendo é calculado, gravado ou creditado enquanto a emissão estiver desligada. Os tetos de emissão (por conta, por clã e global) **continuam na configuração**; só não são usados até a emissão ser ligada.

## Chaves (config `clan_reserva`, separadas da config das guerras `clan_guerra`)
| Chave | Padrão | Efeito |
|---|---|---|
| `ligada` | `true` | Chave geral. `false`: não aceita **depósito novo** nem fecha semanas. Saídas e saques continuam liberados. |
| `emissao_ativa` | **`false`** | `false`: sem rendimento/dividendo. |
| `emissao_desde` | `null` | Instante (UTC) a partir do qual semanas **que começam nele ou depois** rendem. Sem ele a emissão continua bloqueada. |
| tetos (`teto_semanal_pct_conta`, `teto_semanal_cla`, `emissao_max_semana_global`, limites de depósito/saldo) | como antes | Mantidos; valem quando a emissão for ligada. |

## O que fica permitido e bloqueado com a emissão desligada
**Permitido** (são transferências do próprio jogador, não emissão): depósito inicial na entrada do clã; resgate parcial; resgate integral (saída ou expulsão); saque e reinvestimento de saldo **já existente**; extrato e resumo; coleta da Selic (só dado); reconciliação e auditoria.
**Bloqueado**: fechamento semanal (nenhuma linha de fechamento, nenhum lançamento de rendimento/dividendo/reinvestimento automático, nenhum crédito na Carteira) — também em execução repetida do job.
**Só com a chave geral `ligada=false`**: novo depósito.

## Ligar depois, sem retroativo
`clan_reserva.ativar_emissao()` grava `emissao_ativa=true` e `emissao_desde` = **a próxima segunda 00:00 (Brasília)**. Semanas anteriores nunca são pagas, nem chamando o fechamento direto. `desativar_emissao()` desliga de novo. Nenhuma operação cria saldo ou crédito para "compensar" o período desligado.

## Guerras
Independente: `orcamento_semanal = 0` (padrão) impede qualquer T$ de guerra; pontos, níveis, temporadas e conquistas funcionam.
