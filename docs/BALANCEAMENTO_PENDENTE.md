# Balanceamento pendente (fazer no fim do app)

Anotações para o balanceamento final da economia (XP, T$, TC, troféus, baús). Nada daqui foi aplicado ainda.

## XP das partidas (situação atual, `trader_battle.py`)
- Colocação: 1º = 20 XP, 2º = 10 XP (salas maiores: até 40). Partida solo: 10 XP.
- Bônus de lucro: +1 XP a cada 10 pontos (placar = lucro em T$). Na prática quase sempre 0 (lucros típicos de T$ 1 a T$ 10).
- Só as 3 primeiras partidas do dia dão XP (`XP_PARTIDAS_DIA = 3`). Da 4ª em diante, 0 XP.
- XP nunca é negativo. A punição da derrota fica nos troféus (vitória +30, derrota −20).

## Problemas
1. O lucro não pesa no XP (bônus quase sempre zero).
2. O corte na 4ª partida desestimula quem está numa boa fase a continuar jogando.

## Ideias aprovadas para estudar
1. XP por faixa de retorno em % (não em T$, para não premiar o all-in): até 1% = +5, 1–3% = +10, 3–5% = +15, acima de 5% = +20 (teto). Prejuízo = 0 de bônus, sem tirar XP.
2. Trocar o corte da 4ª partida por XP decrescente: partidas 1–3 = 100%, 4–6 = 50%, 7+ = 25%.
3. Sequência de vitórias: +5 XP por vitória seguida, até +15.
4. Primeira vitória do dia vale o dobro.
5. XP pequeno por bom processo: operar com stop, seguir o sinal de uma carta do deck.
6. Mostrar a conta do XP na tela de resultado ("+20 vitória · +10 lucro · +5 sequência").
