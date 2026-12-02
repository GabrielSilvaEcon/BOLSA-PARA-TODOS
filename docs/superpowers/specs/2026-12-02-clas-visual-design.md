# Clãs — novo visual (desenho)

Data: 2026-12-02 · Estado: **proposta, aguardando aprovação** · Nada deste documento foi implementado.

## Intenção e porquê
Dar à seção **Clãs** do app uma identidade visual própria ("original"), no estilo das referências que o dono mandou: urso rei sobre uma muralha ao pôr do sol, brasões e bandeiras de clã, medalhas de ranking douradas e prata/bronze, roxo e dourado com brilho. O visual atual funciona, mas é genérico (painéis e botões do `ClaTema`, brasão desenhado com um ícone num círculo). O objetivo é que o jogador, ao abrir os Clãs, sinta que entrou num "castelo" do seu clã.

## Objetivos
1. Tela inicial dos Clãs fiel à referência: cabeçalho "Clãs · JUNTOS SOMOS MAIS FORTES", banner com urso rei e muralha, botões **Buscar clãs** e **Criar meu clã**, prévia do **ranking de clãs** (medalha, brasão, nome, lema, membros, pontos, temporada) e faixa **Ranking competitivo**.
2. Brasões, bandeiras e medalhas com arte, usados no perfil do clã, na busca, no ranking, na criação/edição e nas guerras.
3. Todas as 19 telas herdam o novo tema (cores, painéis, botões, chips) para ficarem coerentes.
4. Peças de arte em arquivos separados com nomes fixos, para trocar por versões de maior resolução depois, sem mexer em código.

## Não objetivos
- Nenhuma mudança de regra, saldo, servidor, API ou banco. O app continua só mostrando e pedindo.
- "Clãs" **não** vira aba da barra inferior (continua entrando pela Home).
- Não mudar o limite de **20 membros** (o mockup mostra 50; é regra do servidor).
- Não mudar o resto do app (Home, Jogos, Aprender, Loja).
- Não publicar nada (APK, app web, deploy) sem autorização separada.

## Anti-objetivos (seria falha mesmo funcionando)
- Telas lentas ou travando por causa de imagens grandes; o APK crescer além de um acréscimo pequeno.
- Quebrar clãs existentes: brasões antigos (`escudo`, `espada`, `coroa`, `lobo`, `dragao`) precisam continuar aparecendo.
- Texto ilegível sobre a arte; perder a acessibilidade atual (rótulos, alvos de toque).
- Quebrar os 41 testes de tela de Clãs sem atualizá-los.

## Restrições
- Flutter, tema em `app/lib/cla/cla_tema.dart` (`ClaCores`, `ClaTema`, `ClaTela`, `ClaPainel`, `ClaBotao`, `ClaChip`, `ClaEstado`); brasão em `BrasaoClan` (`cla_inicio.dart`), lista `brasoes`.
- O servidor guarda `brasao` (texto, até 40 caracteres) e `capa`. Valores novos de brasão precisam caber nisso e o servidor não valida a lista (confirmar na implementação).
- A arte vem de **folhas** com várias peças por imagem (1024–1536 px de largura); cada escudo tem ~100–150 px. Fundos escuros exigem recorte com transparência.
- Imagens em WebP comprimido; `pubspec.yaml` lista as pastas de assets.

## Abordagens consideradas
| | Descrição | Resultado |
|---|---|---|
| **A** | Cortar as peças das folhas e redesenhar as telas com elas, mais um tema novo | **escolhida pelo desenhista (Claude), por delegação do dono**: fiel às referências |
| B | Escudos e bandeiras desenhados só com código | descartada: não fica parecida com as artes |
| C | Esperar arquivos originais em alta resolução | descartada por ora: atrasa; a troca futura dos arquivos fica prevista em A |

## Decisões
Tomadas pelo desenhista, por delegação do dono ("você decide"). O dono pode corrigir qualquer uma:
- **Folha usada:** folha 1 (a de 1024×1536) para brasões, bandeiras, medalhas, urso rei e muralha.
- **Brasões novos (8):** `coroa`, `lobo`, `touro`, `aguia`, `leao`, `dragao`, `aguia_azul`, `caveira`. Os antigos `escudo` e `espada` continuam com o desenho atual como reserva; qualquer id desconhecido cai no desenho atual.
- **Bandeiras:** as 8 da folha, na mesma ordem dos brasões, mostradas no perfil do clã.
- **Medalhas:** posições 1 a 6 com arte; 7 em diante, número simples num hexágono.
- **Banner da tela inicial:** o painel urso+muralha da folha, recortado, com os botões por cima.
- **Lema:** a linha de três palavras do ranking usa o campo `lema` existente.
- **Cores:** roxo e dourado do `ClaCores`, com brilho dourado nos primeiros lugares; fundo escuro mantido.

## O desenho em partes
1. **Arte:** script que corta as peças da folha, remove o fundo, redimensiona e grava WebP em `app/assets/cla/` (`brasao_<id>.webp`, `bandeira_<id>.webp`, `medalha_<n>.webp`, `urso_rei.webp`, `muralha.webp`). Revisão visual de cada peça antes de usar.
2. **Tema:** `cla_tema.dart` ganha painéis com borda dourada e brilho, botões dourado e roxo vivo (como a referência), cabeçalho de seção e títulos em caixa alta.
3. **Brasão:** `BrasaoClan` mostra a arte quando existir e o desenho atual quando não; seleção de brasão na criação/edição mostra os 8 com arte.
4. **Telas:** reconstruir a tela inicial (banner, botões, ranking), o perfil do clã (bandeira e brasão grandes), a busca e o ranking (medalhas e brasões); as demais telas só herdam o tema.
5. **Medalhas do ranking:** componente próprio com a arte para 1–6 e hexágono numerado para 7+.
6. **Testes:** atualizar `app/test/cla_test.dart`; adicionar testes de brasão com e sem arte, de reserva para id desconhecido e de medalha 7+.

## Entrega e segurança
- Trabalho em branch; abrir PR e **mesclar só com autorização**.
- APK e app web **não** são publicados sem frase específica. Para validar, gerar APK **sem publicar** (como já feito) e instalar manualmente.
- `app_apk`/`app_web` continuam desativados e só são reativados com autorização.

## Fica para o construtor
- Definir os recortes exatos e a qualidade do fundo transparente; se algum recorte ficar ruim, usar a peça sobre um cartão escuro arredondado.
- Tamanhos finais em dp e proporções das telas pequenas; revisar o contraste de texto sobre a arte.
- Confirmar se o servidor aceita os novos ids de brasão (se validar por lista, anotar para decisão do dono).
- Medir o acréscimo no tamanho do APK e reportar.
