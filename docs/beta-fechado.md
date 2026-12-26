# Beta fechado na Play Store — roteiro do TickerHunters

## 1. Antes de começar (pendências)
- [ ] Servidor do Render atualizado (o "Excluir conta" e a página /excluir-conta dependem disso)
- [ ] Chave de envio criada e os 3 segredos no GitHub (PLAY_KEYSTORE_B64, PLAY_KEY_SENHA, PLAY_KEY_ALIAS)
- [ ] Política de privacidade e termos revisados por um advogado (textos em `api/legal/`, nos 4 idiomas)
- [ ] E-mails do login colados no Supabase e serviço de envio (SMTP) configurado (`docs/emails/LEIA-ME.md`)
- [ ] Migração 009 rodada no Supabase (`docs/migracoes/conta_009_subir.sql`): sem ela, o histórico do clã de quem exclui a conta não sai
- [ ] Chave antiga da brapi revogada
- [ ] Conta de desenvolvedor Google Play (taxa única de US$ 25)

> Contas pessoais novas no Play Console precisam de um **teste fechado com pelo menos 12 testadores por 14 dias seguidos** antes de liberar a produção. Confira a regra atual no Play Console.

**Também falta (vinha do antigo KIT_LOJA.md):**
- [ ] Público-alvo na Play Console: marcar **16-17** e **18 anos ou mais** (igual aos Termos e à pergunta de idade do app)
- [ ] Responder o questionário de classificação etária (jogo de simulação financeira pode cair em faixas diferentes conforme as respostas)
- [ ] Medir no celular: abertura, memória e fluidez
- [ ] Adversários do jogo: a descrição da loja avisa que, sem outro jogador disponível, a partida é contra um adversário controlado pelo jogo

## 2. Passo a passo no Play Console
1. Criar app → nome **TickerHunters: Duelo de Trade**, idioma Português (Brasil), tipo **Jogo**, **Gratuito**.
2. Ativar **Play App Signing** (o Google guarda a chave final; a sua é só de envio).
3. No GitHub: Actions → **app_playstore** → Run workflow. Baixar o artefato `tickerhunters.aab`.
4. Testes → **Teste fechado** → criar faixa → enviar o `.aab`.
5. Testadores: criar uma lista de e-mails (ou Grupo do Google) com pelo menos 12 pessoas.
6. Preencher a ficha da loja (textos abaixo), o formulário de **Segurança dos dados** e a **Classificação de conteúdo**.
7. Enviar para revisão. Depois de aprovado, mandar o link de participação aos testadores.

## 3. Página da loja (pronta para colar)
**Textos nos 4 idiomas:** `docs/play/textos.md` (nome, descrição curta, descrição completa e novidades). No Play Console, comece pelo Português (Brasil) e depois use "Adicionar tradução" para Português (Portugal), Inglês e Espanhol (América Latina).

**Categoria:** Jogos → Simulação. **Tags:** simulação, educativo, finanças.
**E-mail de contato:** TickerHunters@gmail.com
**Política de privacidade:** https://tickerhunters-api.onrender.com/privacidade
(por idioma, para as fichas traduzidas: acrescente `?idioma=pt-PT`, `?idioma=en` ou `?idioma=es`; vale também para a exclusão de conta)
**Link de exclusão de conta:** https://tickerhunters-api.onrender.com/excluir-conta

**Imagens:** `docs/play/icone-512.png` (ícone, igual em todos os idiomas) e, em `docs/play/<idioma>/`, a imagem de destaque (`destaque.jpg`, 1024×500) e as 8 capturas (`1-batalha.jpg` a `8-aprender.jpg`, 1080×1920). Para refazer: as instruções estão no começo de `tools/loja/montar.mjs`.

> **Pagamentos:** o app ainda não vende nada por dinheiro real (Passe Premium e pacotes de TC). Para vender na Play, será preciso ligar o faturamento da Google Play. Até lá, responda "não" em Compras no app.

## 4. Formulário "Segurança dos dados" (base: o que o código coleta hoje)
| Pergunta | Resposta |
|---|---|
| Coleta ou compartilha dados? | Sim, coleta |
| Dados criptografados em trânsito? | Sim (HTTPS) |
| O usuário pode pedir exclusão? | Sim: no app (Tela inicial → engrenagem (Configurações)) e em https://tickerhunters-api.onrender.com/excluir-conta |
| **Informações pessoais → E-mail** | Coletado · obrigatório · funcionalidade do app e gerenciamento da conta |
| **Informações pessoais → Nome** (apelido) | Coletado · obrigatório · funcionalidade do app |
| **Atividade no app → Interações / histórico** (partidas, progresso) | Coletado · funcionalidade do app |
| **Identificadores do dispositivo** (publicidade) | Coletado e compartilhado com o Google AdMob, só quando a pessoa escolhe assistir a um vídeo premiado · opcional · publicidade |
| Usa SDK de publicidade ou analytics? | Sim: Google AdMob (vídeo premiado). Analytics: nenhum |
| O app contém anúncios? (Conteúdo do app → Anúncios) | Sim |

> O IP é usado só na hora do login, contra abuso de senha, e não é guardado como dado de perfil. Revise isso com quem for preencher o formulário.

## 5. Classificação de conteúdo
- Sem violência, sem conteúdo sexual, sem linguagem imprópria.
- **Não há apostas com dinheiro real**: as moedas virtuais não podem ser sacadas.
- **Compras no app:** não, até ligar o faturamento da Google Play.

## 6. O que observar no beta
- Telas lentas (servidor do Render "dormindo" no plano grátis)
- Tutorial: COMPRAR, stop, alvo e zerar funcionando no celular e no tablet (inclusive com mouse)
- Excluir conta do começo ao fim
