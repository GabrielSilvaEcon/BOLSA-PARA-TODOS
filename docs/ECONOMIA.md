# Economia do jogo

Os números moram no código (entre parênteses); aqui fica o porquê. Os testes estão em `test_economia.py`.

## Cofres (`baus.py`)
- Cada cofre traz **um** prêmio só (`PREMIOS`):

| Cofre | Cópias de setup | T$ | Peça de avatar |
|---|---|---|---|
| Comum | 5 (72%) | 300 (25%) | rara (3%) |
| Raro | 10 (62%) | 600 (26%) | rara (12%) |
| Épico | 15 (50%) | 1.200 (20%) | épica (30%) |
| Lendário | 30 (40%) | não vem | lendária (60%) |

- Só as 4 primeiras vitórias do dia dão cofre (`VITORIAS_DIA`) e cabem 4 guardados. Sem peça nova ou setup para dar, vira T$ (`TS_NO_LUGAR`).
- Cofre nunca dá TC nem se vende.

## Caminho da liga (`caminho_liga.py`)
- Vale o recorde de troféus da temporada. Na virada todos voltam para a Sardinha e os prêmios voltam junto; o que não foi resgatado se perde.
- Entrar numa liga nova dá o **cenário da arena** dela para o perfil: não se vende, não sai de cofre nem do Passe (`personagem.SO_LIGA`). É uma vez na vida; nas outras temporadas o mesmo ponto dá T$.

## XP das partidas (`trader_battle.py`)
- Colocação (1º = 20, 2º = 10; sozinho = 10) + bônus pelo retorno em %: até 1% = +5, 1 a 3% = +10, 3 a 5% = +15, acima de 5% = +20. Prejuízo não tira XP.
- A primeira vitória do dia vale o dobro. Partidas 1 a 3 do dia pagam tudo, 4 a 6 a metade, da 7ª em diante um quarto.

## TickerCoins (`tickercoins.CFG_PADRAO`)
- TC é moeda paga. De graça só: 100 no cofre de boas-vindas (uma vez) e 2 por vídeo, até 5 por dia.
- 100 TC pagam a primeira evolução de vários setups (10 cada) sem chegar perto de um item da Loja (de 80 em diante) mais o Passe (600).
- Vídeo todo dia dá 300 TC por mês: meio Passe. Quem joga pouco evolui os setups só com vídeo; quem joga muito precisa de mais.
- Mentor: 5 análises grátis por dia, depois 3 TC ou um vídeo.
- Pacotes (ainda só vitrine): 120 TC por R$ 4,90, 600 por R$ 19,90, 1.300 por R$ 39,90. O de 600 é um Passe.

## Desligado
- Torneios (fim de semana e da hora): voltam depois do lançamento (`api.main.TORNEIOS`). O Desafio do Dia foi removido.

## Ideias ainda não aplicadas
- XP extra por sequência de vitórias e por bom processo (operar com stop, seguir o sinal de um setup).

## Avatares mais atrativos (para depois)

- Hoje o avatar principal é o rosto simples (adventurer) e os itens são peças do rosto: pouco atrativo.
- Já existem 58 bichos em `app/assets/avatares` (touro_executivo, panda_analista, pinguim_bitcoin, lobo_eletrico...).
- Passo 1 (sem arte nova): bichos viram o avatar principal (home, perfil, confronto, ranking).
- Passo 2: versões raras de cada bicho (moldura/brilho por raridade); comuns em cofres e no Pass, lendários na loja.
- Itens que valem dinheiro real (só visual, o adversário vê): avatar animado, entrada de batalha no confronto,
  efeito de vitória, moldura de perfil, emotes exclusivos, pacotes do mês por tempo limitado.
- Depende do usuário: artes novas (prompts prontos, um por item) e autorização da cobrança do Google Play.
