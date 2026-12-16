# Beta fechado na Play Store — roteiro do TickerHunters

## 1. Antes de começar (pendências)
- [ ] Servidor do Render atualizado (o "Excluir conta" e a página /excluir-conta dependem disso)
- [ ] Chave de envio criada e os 3 segredos no GitHub (PLAY_KEYSTORE_B64, PLAY_KEY_SENHA, PLAY_KEY_ALIAS)
- [ ] Política de privacidade com os campos [PREENCHER] completos e publicada num link (ex.: página no GitHub Pages)
- [ ] Chave antiga da brapi revogada
- [ ] Conta de desenvolvedor Google Play (taxa única de US$ 25)

> Contas pessoais novas no Play Console precisam de um **teste fechado com pelo menos 12 testadores por 14 dias seguidos** antes de liberar a produção. Confira a regra atual no Play Console.

## 2. Passo a passo no Play Console
1. Criar app → nome **TickerHunters**, idioma Português (Brasil), tipo **Jogo**, **Gratuito**.
2. Ativar **Play App Signing** (o Google guarda a chave final; a sua é só de envio).
3. No GitHub: Actions → **app_playstore** → Run workflow. Baixar o artefato `tickerhunters.aab`.
4. Testes → **Teste fechado** → criar faixa → enviar o `.aab`.
5. Testadores: criar uma lista de e-mails (ou Grupo do Google) com pelo menos 12 pessoas.
6. Preencher a ficha da loja (textos abaixo), o formulário de **Segurança dos dados** e a **Classificação de conteúdo**.
7. Enviar para revisão. Depois de aprovado, mandar o link de participação aos testadores.

## 3. Textos da ficha da loja (rascunho)
**Descrição curta (até 80 caracteres):**
> Aprenda a operar na bolsa jogando: batalhas de trade com dinheiro virtual.

**Descrição completa:**
> TickerHunters é um jogo para aprender a operar na bolsa sem arriscar dinheiro de verdade.
>
> • Batalhas de trade com gráficos de verdade: compre, venda, use stop e alvo.
> • Indicadores como médias, RSI, Bollinger, MACD e ATR.
> • Setups colecionáveis que aparecem durante a partida.
> • Mentor que comenta suas operações e ajuda você a evoluir.
> • Trilhas de estudo sobre gráficos, investimentos e criptomoedas.
> • Ranking, ligas e clãs para jogar com amigos.
>
> Todo dinheiro do jogo (T$) é virtual e não pode ser sacado. O TickerHunters é um jogo educativo de simulação: nada no app é recomendação de investimento.

**Categoria sugerida:** Jogos → Simulação (ou Educativo).

## 4. Formulário "Segurança dos dados" (base: o que o código coleta hoje)
| Pergunta | Resposta |
|---|---|
| Coleta ou compartilha dados? | Sim, coleta |
| Dados criptografados em trânsito? | Sim (HTTPS) |
| O usuário pode pedir exclusão? | Sim: no app (Perfil → Minha conta) e em `<servidor>/excluir-conta` |
| **Informações pessoais → E-mail** | Coletado · obrigatório · funcionalidade do app e gerenciamento da conta |
| **Informações pessoais → Nome** (apelido) | Coletado · obrigatório · funcionalidade do app |
| **Atividade no app → Interações / histórico** (partidas, progresso) | Coletado · funcionalidade do app |
| **Informações financeiras → Histórico de compras** | Coletado se comprar TickerCoins · o pagamento é processado pelo Mercado Pago |
| Compartilhado com terceiros para publicidade? | Não |
| Usa SDK de publicidade ou analytics? | Não (nenhum no código) |

> O IP é usado só na hora do login, contra abuso de senha, e não é guardado como dado de perfil. Revise isso com quem for preencher o formulário.

## 5. Classificação de conteúdo
- Sem violência, sem conteúdo sexual, sem linguagem imprópria.
- **Não há apostas com dinheiro real**: as moedas virtuais não podem ser sacadas.
- **Compras no app:** sim (TickerCoins).

## 6. O que observar no beta
- Telas lentas (servidor do Render "dormindo" no plano grátis)
- Tutorial: COMPRAR, stop, alvo e zerar funcionando no celular e no tablet (inclusive com mouse)
- Excluir conta do começo ao fim
- Compra de TickerCoins (Mercado Pago, inclusive Pix)
