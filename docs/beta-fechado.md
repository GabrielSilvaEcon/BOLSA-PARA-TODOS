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

## 3. Textos da ficha da loja (prontos para colar)
**Nome do app (até 30):**
> TickerHunters: Trade e Bolsa

**Descrição curta (até 80):**
> Aprenda a operar na bolsa jogando: batalhas de trade com dinheiro virtual.

**Descrição completa (até 4.000):**
> Já pensou em aprender a operar na bolsa sem arriscar um centavo? No TickerHunters você treina com gráficos de verdade, enfrenta outros jogadores e evolui a cada partida.
>
> ⚔️ BATALHAS DE TRADE
> • Partidas contra outros jogadores com gráficos reais de ações e criptomoedas.
> • Compre, venda, use stop, alvo, stop móvel e ordens limitadas, como numa mesa de verdade.
> • Placar ao vivo, emotes e ranking a cada partida.
>
> 📈 FERRAMENTAS DE TRADER
> • Indicadores: médias móveis, RSI, Bandas de Bollinger, MACD e ATR.
> • Suportes e resistências marcados no gráfico.
> • Setups colecionáveis que aparecem durante a partida: aceite ou recuse a jogada.
>
> 💼 CARTEIRA DE INVESTIMENTOS
> • Monte uma carteira virtual com ativos reais e receba dividendos.
> • Ficou sem saldo no Trade? Resgate da sua Carteira ou mande os dividendos para o Trade.
>
> 🎓 APRENDA DE VERDADE
> • Tutorial guiado na primeira partida.
> • Mentor que comenta suas operações.
> • Trilhas de estudo sobre gráficos, investimentos e criptomoedas.
>
> 🏆 JOGUE COM AMIGOS
> • Ligas, ranking semanal e clãs.
>
> Importante: todo dinheiro do jogo (T$) é virtual, não tem valor real e não pode ser sacado. O TickerHunters é um jogo educativo de simulação; nada no app é recomendação de investimento.

**Categoria:** Jogos → Simulação. **Tags:** simulação, educativo, finanças.
**E-mail de contato:** TickerHunters@gmail.com
**Política de privacidade:** https://tickerhunters-api.onrender.com/privacidade
**Link de exclusão de conta:** https://tickerhunters-api.onrender.com/excluir-conta

**Notas da versão (beta):**
> Primeira versão de teste! Mesa de trade nova, mais leve; resgate da Carteira e dividendos para o Trade; cartão de patrimônio na tela inicial. Conte pra gente o que achou e o que deu errado.

**Imagens (prontas em `docs/play/`):** `icone-512.png` (ícone), `destaque-1024x500.png` (imagem de destaque) e as capturas 1080×1920 `1-mesa.png`, `2-setup.png` e `3-tutorial.png`. Para refazer as capturas: `cd app && flutter test test/capturas_play_test.dart --dart-define=CAPTURAS=true`.

> **Pagamentos:** a versão da Play (`app_playstore.yml`, com `VERSAO_PLAY=true`) não vende nada: os Planos aparecem como "Assinatura em breve". A compra pelo Mercado Pago continua só no APK de teste e na web. Para vender na Play, será preciso usar o faturamento da Google Play.

## 4. Formulário "Segurança dos dados" (base: o que o código coleta hoje)
| Pergunta | Resposta |
|---|---|
| Coleta ou compartilha dados? | Sim, coleta |
| Dados criptografados em trânsito? | Sim (HTTPS) |
| O usuário pode pedir exclusão? | Sim: no app (Tela inicial → engrenagem (Configurações)) e em https://tickerhunters-api.onrender.com/excluir-conta |
| **Informações pessoais → E-mail** | Coletado · obrigatório · funcionalidade do app e gerenciamento da conta |
| **Informações pessoais → Nome** (apelido) | Coletado · obrigatório · funcionalidade do app |
| **Atividade no app → Interações / histórico** (partidas, progresso) | Coletado · funcionalidade do app |
| **Informações financeiras → Histórico de compras** | Coletado se comprar TickerCoins · o pagamento é processado pelo Mercado Pago |
| **Identificadores do dispositivo** (publicidade) | Coletado e compartilhado com o Google AdMob, só quando a pessoa escolhe assistir a um vídeo premiado · opcional · publicidade |
| Usa SDK de publicidade ou analytics? | Sim: Google AdMob (vídeo premiado). Analytics: nenhum |
| O app contém anúncios? (Conteúdo do app → Anúncios) | Sim |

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
