# Economia do jogo

Os números moram no código (entre parênteses); aqui fica o porquê. Os testes estão em `test_economia.py`.

## Cofres (`baus.py`)
- Cada cofre traz **um** prêmio só (`PREMIOS`):

| Cofre | Cópias de setup | T$ | Peça de avatar | Setup especial |
|---|---|---|---|---|
| Comum | 5 (72%) | 300 (25%) | rara (3%) | não vem |
| Raro | 10 (62%) | 600 (26%) | rara (12%) | não vem |
| Épico | 15 (50%) | 1.200 (20%) | épica (30%) | não vem |
| Lendário | 30 (38%) | não vem | lendária (50%) | Sino da Bolsa (12%) |

- Só as 4 primeiras vitórias do dia dão cofre (`VITORIAS_DIA`) e cabem 4 guardados. Sem peça nova ou setup para dar, vira T$ (`TS_NO_LUGAR`).
- Cofre nunca dá TC nem se vende.
- O jogador vê as chances em MEUS COFRES > VER CHANCES. O servidor manda (`GET /loja`, `chances`) a própria tabela do sorteio: mudou `PREMIOS`, mudou a tela.

## Setups especiais (`loja_catalogo.py`, tipo interno `golpe`)
- Só visual: é a animação que o adversário vê enquanto quem ativou o setup decide. Não muda bônus, tempo nem resultado.
- Energia: grátis para todos. Touro e Urso: 450 TC cada. Foguete: só no combo Rumo à Lua (600 TC). Sino: só no Cofre Lendário; quem já tem ganha uma peça lendária. Baleia: não se vende; vem ao entrar na Liga Baleia, junto com o cenário, e fica para sempre.

## Comemorações (`loja_catalogo.py`, tipo `comemoracao`)
- Só visual: o que o personagem de quem venceu faz no pódio do resultado. Os dois jogadores veem. Não muda placar nem prêmio.
- Punhos no Alto: grátis para todos. Rumo ao Topo: 350 TC. Dança do Trader: 400 TC. Chuva de Dinheiro: 450 TC. Estátua de Ouro: 600 TC.
- Trono de Ouro: não se vende; vem na hora ao ativar o Pass Premium (`ITEM_PREMIUM` em `passe_batalha.py`) e fica para sempre.

## Caminho da liga (`caminho_liga.py`)
- Vale o recorde de troféus da temporada. Na virada todos voltam para a Sardinha e os prêmios voltam junto; o que não foi resgatado se perde.
- Entrar numa liga nova dá o **cenário da arena** dela para o perfil: não se vende, não sai de cofre nem do Passe (`personagem.SO_LIGA`). É uma vez na vida; nas outras temporadas o mesmo ponto dá T$.
- Junto vem a **peça de cabeça** da liga (`personagem.CABECAS_LIGA`), também uma vez na vida e sem venda: Boné da Sardinha (100 troféus, com os T$ do ponto), Quepe do Atum, Elmo do Peixe-Espada, Capuz do Tubarão, Capuz da Orca e Coroa da Baleia.

## XP das partidas (`trader_battle.py`)
- Colocação (1º = 20, 2º = 10; sozinho = 10) + bônus pelo retorno em %: até 1% = +5, 1 a 3% = +10, 3 a 5% = +15, acima de 5% = +20. Prejuízo não tira XP.
- A primeira vitória do dia vale o dobro. Partidas 1 a 3 do dia pagam tudo, 4 a 6 a metade, da 7ª em diante um quarto.

## TickerCoins (`tickercoins.CFG_PADRAO`)
- TC é moeda paga. De graça só: 100 no cofre de boas-vindas (uma vez) e 2 por vídeo, até 5 por dia.
- TC só compra **aparência**. Evoluir setup custa só setups repetidos, porque o nível muda o resultado da partida. 100 TC pagam um item barato da Loja (a partir de 50).
- Vídeo todo dia dá 300 TC por mês: um ou dois itens da Loja (a média é 180).
- Mentor: 5 análises grátis por dia, depois uma por vídeo premiado. Não se paga com TC.
- Pacotes (ainda só vitrine): 120 TC por R$ 4,90, 600 por R$ 19,90, 1.300 por R$ 39,90.

## Ticker Pass (`passe_batalha.py`)
- O Premium custa **R$ 19,90 por temporada, só em dinheiro**: TC não compra o Pass. A venda ainda não abriu (falta a cobrança da Google Play); até lá o botão mostra o preço e avisa "em breve".
- A trilha premium dá só aparência: 380 TC no total, 8 visuais e 16 peças de avatar. Nunca setups nem T$ (um teste trava isso).

## Desligado
- Torneios (fim de semana e da hora): voltam depois do lançamento (`api.main.TORNEIOS`). O Desafio do Dia foi removido.

## Ideias ainda não aplicadas
- XP extra por sequência de vitórias e por bom processo (operar com stop, seguir o sinal de um setup).

## Itens que valem dinheiro real (para depois)

- Itens que valem dinheiro real (só visual, o adversário vê): avatar animado, entrada de batalha no confronto,
  efeito de vitória, moldura de perfil, emotes exclusivos, pacotes do mês por tempo limitado.
- Depende do usuário: artes novas (prompts prontos, um por item) e autorização da cobrança do Google Play.
