# Balanceamento econômico das Guerras — proposta contra inflação de T$

**Princípio:** guerra é competição de habilidade, não fonte de renda. O capital da partida é virtual (nada entra/sai da Carteira); **só a recompensa é emissão**, e ela é *orçada*, *limitada* e *registrada*.

## 1. O que emite e o que retira T$ (por semana)
| Fonte | Limite duro (padrão) | Onde |
|---|---|---|
| Recompensa de guerra | **T$ 100.000** global · **T$ 200** por jogador | `orcamento_semanal`, `teto_jogador_semana` |
| Rendimento da Reserva | T$ 50.000 global · T$ 5.000 por clã · 0,5% do capital médio por conta | `clan_reserva` |
| **Sumidouro** — taxa de criação de clã | T$ 500 por clã (queimada) | `clan_regras.custo_criacao` |

**Pior caso semanal** = T$ 150.000 (soma dos tetos). Uma guerra 20×20 emite no máximo 20×T$150 + 20×T$50 = **T$ 4.000**; um jogador só recebe de uma guerra por semana (a guerra é semanal e um clã só tem uma por vez), então o teto por jogador (T$ 200) nunca é a restrição normal — é a rede de segurança.

## 2. Por que não infla
1. **Recompensa independe do lucro do gráfico.** Pagar por lucro simulado criaria dinheiro proporcional ao risco assumido; aqui o valor é fixo por resultado → previsível e orçável.
2. **Piso de participação** (≥ 3 gráficos) e **mínimo de 60% de participação do clã**: sem "farm" de quem só entra para receber.
3. **Derrota paga pouco** (T$ 50 contra T$ 150): a diferença entre vencer e perder é pequena demais para compensar combinar resultado, e **combinação é detectada** (espelhamento, par repetido, outlier) e retém a emissão.
4. **Orçamento global**: quando acaba, o pagamento cai para 0 e fica registrado (`sem_orcamento`) — não há "fila" nem emissão extra.
5. **Pontos permanentes e nível não são T$** e não alteram rendimento da Reserva.
6. **Conta de ocasião** não entra (7+ dias no clã), o que encarece criar contas só para guerra.

## 3. Calibração proposta
- Meta: **emissão semanal total (guerras + Reserva) ≤ 1% da soma de Carteira + Reserva** de todos os jogadores. Com T$ 10.000 por jogador, 1% de 1.000 jogadores = T$ 100.000/semana. Os tetos acima respeitam isso a partir de ~1.500 jogadores; abaixo disso, **reduza `orcamento_semanal` proporcionalmente** (regra prática: `orçamento = 0,5% × Σ patrimônio dos jogadores ativos`).
- Revisão mensal com `balanco_emissao(semana)` (uso do orçamento, nº de pagamentos limitados) e `clan_reserve_runs` (rendimento): se o uso do orçamento passar de 80% em 3 semanas seguidas **sem** crescimento de jogadores ativos, reduza os valores de recompensa em 20%.

## 4. Sumidouros adicionais sugeridos (não ativados; decisão sua)
1. **Taxa de inscrição de guerra** (ex.: T$ 20 por jogador escalado, queimada): faz a recompensa líquida da derrota ≈ T$ 30 e inibe escalar quem não vai jogar.
2. **Queima proporcional** (10% de cada recompensa).
3. **Custo de troca de escalação** depois da primeira definição (T$ 10 por troca).
4. **Escalonamento por divisão**: divisões altas pagam o mesmo T$ e ganham *prestígio* (conquistas, ranking), nunca mais moeda.

## 5. Indicadores a acompanhar
`emitido/semana`, `uso_pct` do orçamento, pagamentos limitados, guerras anuladas e com suspeita, guerras entre o mesmo par, razão vitórias/derrotas por clã (clã com 100% de vitórias contra os mesmos adversários), Σ T$ em caixa vs. emissão acumulada.

## 6. Plano de lançamento
Começar com `orcamento_semanal = 0` (guerras funcionam, pontos e ranking valem, **nenhum T$ é emitido**), observar 2–3 semanas de dados reais, e só então subir o orçamento gradualmente (T$ 10.000 → 25.000 → 50.000).
