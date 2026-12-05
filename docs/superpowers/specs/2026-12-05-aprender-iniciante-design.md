# Aprender para iniciantes — desenho (etapa de conteúdo)

Data: 2026-12-05 · Estado: **proposta, aguardando aprovação do dono** · Nada implementado.

## Intenção
O Aprender hoje é genérico e começa por assuntos avançados. O dono quer **ensinar de verdade quem não sabe nada** (nem investe), no estilo Duolingo: explicação curta, perguntas que fazem a pessoa extrair uma informação útil, feedback que ensina. XP e ranking existem para competir, mas o objetivo é aprender.

## Regras do dono
- Mesmo modelo do app (áreas, trilhas, XP, ofensiva); conteúdo novo de iniciante **dentro** das áreas, sem porta separada. Trilhas avançadas ficam depois, para quem já sabe.
- **Nenhuma pergunta com conta.** Temas numéricos (juros compostos, SAC/Price, valor da milha) viram conceito.
- **Uma lição = um assunto.** Nada de misturar cartão, milhas e financiamento na mesma lição ou questão.
- Sem inventar: toda pergunta com resposta verificável, explicação que ensina, **fonte e data de validação** registradas; sem fonte suficiente, não entra. Taxas/regras variáveis: só com data de referência ou ficam de fora.
- Preservar o progresso dos jogadores (ids de lições existentes não mudam).
- Nome do app: Ticker Hunters.

## Primeira entrega (etapa 2): 4 categorias
Finanças Pessoais · Crédito e Cartões · Milhas e Viagens · Segurança Financeira.
Por lição: introdução curta + explicação + exemplo da vida real + 5 perguntas (escolha com 4 alternativas, V/F, completar, pares, ordenar) + feedback que ensina + resumo.
Legenda: **N** nova · **R** existente a reescrever sem conta (mantém o id) · **D** existente a dividir (hoje mistura assuntos).

### Finanças Pessoais
1. N Para onde vai o seu dinheiro · 2. N Necessidades e desejos · 3. R Organizar o salário · 4. R Controle de despesas · 5. R Orçamento mensal · 6. R Reserva de emergência · 7. R Metas financeiras · 8. N Hábitos financeiros · 9. R Entendendo as dívidas · 10. R Negociar dívidas · 11. R Para não voltar às dívidas · 12. R Juros compostos (só conceito) · 13. R Planejamento de longo prazo

### Crédito e Cartões
1. N O que é crédito · 2. N Débito ou crédito · 3. N Limite do cartão · 4. R Como funciona a fatura · 5. D Fechamento e vencimento · 6. N Pagamento mínimo · 7. R Crédito rotativo · 8. N Juros e multas por atraso · 9. R Parcelamentos · 10. N Score de crédito · 11. N Cadastro positivo · 12. N Empréstimo e consignado · 13. N Portabilidade de crédito · 14. N Usar o cartão a seu favor

### Milhas e Viagens
1. N Pontos x milhas · 2. R Programas de fidelidade · 3. R Como acumular · 4. N Cartões que pontuam · 5. N Transferência de pontos · 6. R Transferências bonificadas · 7. N Validade dos pontos · 8. R Passagens com milhas · 9. N Emissão para terceiros · 10. N Clubes de milhas · 11. R Quanto vale uma milha (conceito) · 12. R Cashback

### Segurança Financeira
1. R Golpes mais comuns · 2. N Phishing · 3. N Golpes no Pix · 4. N Falsa corretora · 5. N Pirâmide financeira · 6. N "Rentabilidade garantida" · 7. N Engenharia social · 8. N Proteção de dados e senhas · 9. R Como se proteger · 10. R Caí num golpe

## Processo de qualidade
Pesquisa em fontes oficiais (Banco Central, CVM, Tesouro, Receita, B3, ANBIMA, Portal do Investidor, Serasa, programas de fidelidade) feita **fora do jogo**; nada é consultado na abertura da lição. Cada pergunta nasce com fonte + data; validação confere assunto, gabarito, explicação, duplicidade e se a fonte sustenta a resposta.

## Entrega em partes (cada uma só avança com aprovação)
1. **Lição-piloto** (uma de cada categoria) para o dono aprovar o tom e o formato.
2. Restante das 4 categorias, trilha por trilha.
3. Depois: estrutura das 10 categorias, painel de administração, Trading com gráficos, modalidades especiais.

## Fica para o construtor
Ordem exata das trilhas na tela; textos de resumo; quais lições antigas ficam como "aprofundamento".
