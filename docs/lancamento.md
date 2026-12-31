# Lançamento na Google Play: passo a passo

O que falta depende de contas no nome do dono do jogo. O código já está pronto e desligado onde precisa de conta. Siga na ordem.

Nunca mande por conversa: senhas, a chave JSON da conta de serviço, dados do cartão. Cada segredo vai direto no painel indicado.

## 1. Servidor e login
- [ ] Render → **Manual Deploy** depois de cada publicação.
- [ ] Supabase → colar os 2 e-mails e configurar o SMTP (`docs/emails/LEIA-ME.md`). Sem SMTP, só saem cerca de 2 e-mails por hora: muita gente não conseguiria confirmar a conta.
- [ ] Supabase → SQL Editor → rodar `docs/migracoes/conta_009_subir.sql`. Sem ela, o histórico do clã de quem exclui a conta não sai.
- [ ] Revogar a chave antiga da brapi.

## 2. Conta de desenvolvedor
- [ ] Criar em https://play.google.com/console (taxa única de US$ 25) e confirmar a identidade.
- [ ] Conta pessoal nova precisa de **teste fechado com pelo menos 12 testadores por 14 dias seguidos** antes da produção. Confira a regra atual no Play Console.
- [ ] Para vender: Play Console → Configurações → **Perfil de pagamentos**.

## 3. Pacote do app
1. GitHub → Settings → Secrets and variables → Actions → **New repository secret**: nome `PLAY_KEY_SENHA`, valor com 20 caracteres ou mais, sorteado por um gerenciador de senhas. Guarde a senha: ela abre a chave de envio.
2. GitHub → Actions → **app_playstore** → Run workflow. Na primeira vez a chave de envio é criada e guardada cifrada.
3. Baixe o artefato `tickerhunters.aab`.

## 4. Criar o app no Play Console
1. Criar app: nome **TickerHunters: Duelo de Trade**, idioma Português (Brasil), tipo **Jogo**, **Gratuito**.
2. Ative o **Play App Signing**.
3. Testes → **Teste fechado** → criar faixa → enviar o `.aab` → lista com pelo menos 12 e-mails.
4. Preencha a ficha (seção 8), a segurança dos dados (seção 9) e a classificação (seção 10).
5. Envie para revisão. Depois de aprovado, mande o link de participação aos testadores.
6. **Login com o Google no app da loja:** entre uma vez pelo teste fechado e confirme que funciona.

## 5. Avisos no celular (Firebase, gratuito)
1. https://console.firebase.google.com → Adicionar projeto `TickerHunters`. **Desligue o Google Analytics** (o jogo declara que não usa).
2. Adicionar app **Android**, pacote `com.tickerhunters.tickerhunters`. Baixe o `google-services.json`: ele não é segredo e entra em `app/firebase/`.
3. Configurações do projeto → **Contas de serviço** → **Gerar nova chave privada**. Este arquivo **é segredo**.
4. Render → Environment → nova variável `GOOGLE_CONTA_SERVICO`, colando o conteúdo inteiro do arquivo. Depois apague o arquivo baixado.

## 6. Compras (depois da conta de desenvolvedor)
1. Play Console → Monetização → Produtos → **Produtos únicos**. Crie e ative os 4, com estes códigos exatos:

| Código | Nome | Preço |
|---|---|---|
| `tc_120` | 120 TickerCoins | R$ 4,90 |
| `tc_600` | 600 TickerCoins | R$ 19,90 |
| `tc_1300` | 1300 TickerCoins | R$ 39,90 |
| `passe_premium` | Ticker Pass Premium | R$ 19,90 |

2. https://console.cloud.google.com → mesmo projeto do Firebase → APIs → ative **Google Play Android Developer API**.
3. Play Console → Usuários e permissões → **Convidar**: o e-mail da conta de serviço (campo `client_email` do arquivo), com "Ver dados financeiros" e "Gerenciar pedidos e assinaturas" só neste app. A permissão pode levar horas para valer.
4. Play Console → Configurações → **Teste de licença**: ponha o seu e-mail, para testar compras sem pagar.
5. Render → Environment → `VENDA_LIGADA` = `sim`. Para fechar a venda, apague a variável.
6. Teste pelo app instalado da loja: comprar, comprar de novo, cancelar no meio e reembolsar em Play Console → Pedidos.

Antes de vender: fale com um contador (nota fiscal e imposto) e com um advogado (seção 12).

## 7. Anúncios (AdMob)
- [ ] Controles de bloqueio → Categorias sensíveis: bloqueie apostas, namoro, conteúdo sexual, álcool, política, religião, "fique rico rápido" e referências a drogas.
- [ ] Privacidade e mensagens → crie a mensagem para a Europa (GDPR).
- [ ] Depois de publicado: Apps → vincule à página da Google Play.
- [ ] No Play Console, o **site do desenvolvedor** é `https://tickerhunters-api.onrender.com`. O AdMob lê `https://tickerhunters-api.onrender.com/app-ads.txt`, que já existe no servidor.

## 8. Página da loja
**Textos nos 4 idiomas:** `docs/play/textos.md`. Comece pelo Português (Brasil) e use "Adicionar tradução" para os outros.
**Categoria:** Jogos → Simulação. **E-mail:** TickerHunters@gmail.com
**Política de privacidade:** https://tickerhunters-api.onrender.com/privacidade (nas traduções, acrescente `?idioma=pt-PT`, `?idioma=en` ou `?idioma=es`)
**Exclusão de conta:** https://tickerhunters-api.onrender.com/excluir-conta
**Imagens:** `docs/play/icone-512.png` e, em `docs/play/<idioma>/`, `destaque.jpg` (1024×500) e as 8 capturas, numeradas na ordem da página. Para refazer: começo de `tools/loja/montar.mjs`.

## 9. Formulário "Segurança dos dados"
Base: o que o código faz hoje. Revise se algo mudar.

- Coleta ou compartilha dados: **sim**. Criptografados em trânsito: **sim**. A pessoa pode pedir a exclusão: **sim** (no app e no link acima).
- Contém anúncios: **sim**. Compras no app: **sim**, quando os produtos existirem.

| Tipo de dado | Resposta |
|---|---|
| Informações pessoais → Nome | Coletado (nome de jogador; nome da Conta Google no login com Google) · app e gerenciamento da conta |
| Informações pessoais → E-mail | Coletado · obrigatório · gerenciamento da conta |
| Informações pessoais → IDs do usuário | Coletado · app, prevenção de fraude |
| Informações pessoais → Outras informações | Coletado: faixa de idade (não a data de nascimento) · app e conformidade |
| Informações financeiras → Histórico de compras | Coletado, só de quem compra · app. **Não** coletamos cartão: é da Google Play |
| Mensagens → Outras mensagens no app | Coletado · opcional · app, segurança |
| Atividade no app → Interações | Coletado: partidas, progresso, dias em que entrou, tempo de uso dos 16 aos 17 anos · app, análise |
| Atividade no app → Outros conteúdos gerados | Coletado: biografia, denúncias · app, segurança |
| IDs do dispositivo ou outros | Coletado: endereço de avisos (Firebase), só com os avisos ligados. Coletado e compartilhado: identificador de publicidade (AdMob), só ao assistir a um vídeo · opcional |
| Localização, contatos, fotos, saúde, navegação, falhas | Não |

O AdMob publica a própria lista do que coleta: confira em https://developers.google.com/admob/android/privacy/play-data-disclosure antes de enviar.

## 10. Público-alvo e classificação
- Público-alvo: **16-17** e **18 ou mais** (igual aos Termos e à pergunta de idade).
- Sinal de idade: o app já lê a faixa da Google Play (Play Age Signals). Em Play Console → **Age signals**, crie as faixas com idade mínima **16** e **18**.
- Questionário, com a verdade: sem violência, sexo ou drogas; **jogadores conversam entre si** (sim); **compras digitais** (sim); **itens aleatórios** (os cofres são sorteados, só se ganham jogando e não são vendidos); **apostas com dinheiro real** (não); simulação do mercado financeiro com dinheiro virtual.
- A nota só sai depois do questionário. Ninguém pode prometer antes.
- Conteúdo de usuários: denunciar e bloquear existem no perfil e em cada mensagem; as denúncias chegam em Configurações → Administração → **Denúncias e contestações**. Olhe todo dia.

## 11. No dia do lançamento
- [ ] Render → `LOJA_ABERTA` = `sim`: os links de convite passam a levar para a loja.
- [ ] `.github/workflows/app_web.yml` → `SO_CONTA=true`: o endereço do navegador passa a servir só para baixar os dados e excluir a conta.
- [ ] Apagar do banco os cenários antigos com cotações reais (Yahoo). O jogo não os usa mais.
- [ ] Desligar o aplicativo antigo em Streamlit, se ainda estiver no ar: ele tem venda antiga pelo Mercado Pago.
- [x] Plano do Render: o pago de US$ 7 por mês, que não dorme.

## 12. Validação profissional
Este roteiro não é parecer jurídico. Leve a um advogado: os Termos e a Privacidade (`api/legal/`), a avaliação de impacto, os cofres ganhos jogando (ECA Digital, art. 20), o vínculo com o responsável aos 16 anos (art. 24), o PIN como autorização de compra e vender como pessoa física ou empresa. No INPI, a pesquisa do nome TickerHunters é gratuita e o registro é pago.

## 13. O que observar no teste
- Compra, reembolso e avisos no celular num aparelho de verdade
- Tutorial: comprar, stop, alvo e zerar, no celular e no tablet
- Conta de 16 ou 17 anos: conversas e compras desligadas até o responsável ligar
- Baixar meus dados e excluir a conta, do começo ao fim
