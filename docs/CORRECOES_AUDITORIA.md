# Correções da auditoria (PRs #207–#213)

| # | Correção | Onde | Teste |
|---|---|---|---|
| C1 | Admin pelo papel efetivo (inclui secrets) | `api/main.py` (`_exigir_admin`) | `test_clan_guerra_correcoes`, `test_clan_hub_investigacao` |
| C2 | Ex-membro/expulso fora da guerra (gancho na saída + checagem ao reservar) | `clan_servico.retirar_de_guerras`, `clan_guerra.proxima_partida` | `test_clan_correcoes`, `test_clan_guerra_correcoes` |
| C3 | Prazo de presença do novo líder; troca falha explicitamente; registro de sucessão fiel; retomada após queda | `clan_servico._trocar_lider`, `clan_social._executar_troca` | `test_clan_correcoes`, `test_clan_social_correcoes` |
| C4 | Paginação real (`banco._selecionar_todos`) nos caminhos financeiros, fechamento, auditoria, reconciliação, efeitos | `banco.py`, `clan_reserva`, `wallet_game`, `clan_servico`, `clan_social`, `clan_guerra` | `test_banco_paginacao` + testes de cada módulo com corte simulado de 1.000 linhas |
| 5 | Chaves de operação da Reserva por conta/clã/operação | `clan_reserva._chave_cliente` | `test_clan_reserva_correcoes` |
| 6 | Hub (6 consultas), cache de configuração, polling com ciclo de vida | `clan_guerra`, `banco.cfg_ler_cache`, `cla_guerra.dart` | `test_clan_hub_investigacao`, `cla_correcoes_test.dart` |
| 7 | Gráfico só inicia se couber na janela | `clan_guerra.proxima_partida` | `test_clan_guerra_correcoes` |
| 8 | Ativo e período ocultos até o encerramento | `api/main.py`, `clan_guerra.revelacao_liberada` | `test_clan_guerra_correcoes` |
| 9 | Tela de edição do clã | `cla_editar.dart` | `cla_correcoes_test.dart` |
| — | Emissão inicial ZERO (Reserva e guerras), sem retroativo | `clan_reserva`, `clan_guerra_calculo` | `test_clan_reserva_correcoes`, `test_clan_guerra` |

Política da Reserva desligada: ver `docs/RESERVA_EMISSAO.md`.
