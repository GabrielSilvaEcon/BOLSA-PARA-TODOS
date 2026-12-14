# Guia de arte do avatar · TickerHunters

Como produzir as peças do personagem com IA de forma que **todas encaixem entre si**.
Tudo é feito em etapas. Só avançamos depois de validar a etapa anterior.

---

## 0. Por que a ordem importa (leia antes)

Uma IA de imagem **não garante** a mesma posição em pedidos separados. Se cada peça for gerada do zero, nada encaixa.
A regra deste guia é:

1. Gerar **um único modelo-base** (etapa A) e aprová-lo.
2. Gerar **toda peça a partir da imagem do modelo-base**, usando a função de **editar imagem / imagem de referência** da sua IA.
   Por exemplo: "adicione este cabelo nesta imagem exata, sem mover nada".
   Nunca gere uma peça do zero.
3. Pedir a saída **com fundo transparente** (PNG). Se a IA não fizer transparência, peça **fundo verde chapado #00FF00** e eu recorto.
4. Me mandar a imagem como saiu. Eu confiro no molde, alinho pelos pontos de encaixe, recorto e coloco no app.
   Se uma peça sair torta, eu digo qual refazer.

---

## 1. Molde padrão (anexado)

- `molde_frente.png`
- `molde_tres_quartos.png`
- `molde_perfil.png`

**Tela:** 1024 × 1024 px, quadrada. O personagem vai **da cabeça até o meio do peito** (busto).

**Área segura:** caixa amarela de x = 112 a 912 e y = 60 até a borda de baixo. Nada importante fica fora dela.

| Ponto de encaixe | Altura (y, em px) |
|---|---|
| topo do cabelo (volume máximo) | 110 |
| topo do crânio | 160 |
| sobrancelhas | 370 |
| centro dos olhos | 405 |
| ponta do nariz | 495 |
| boca (linha entre os lábios) | 565 |
| queixo | 650 |
| base do pescoço | 700 |
| linha dos ombros | 770 |

**Linha do centro do rosto (horizontal):**

| Ângulo | Centro do rosto (x) | Centro dos olhos |
|---|---|---|
| Frente | x = 512 | x = 450 e 574 |
| 3/4 (virado para a direita de quem olha) | x = 545 | x = 503 e 587 |
| Perfil (virado para a direita de quem olha) | x = 575 | um olho só, em x ≈ 575 |

**Largura da cabeça na frente:** cerca de 300 px (de orelha a orelha, sem cabelo).

Os três ângulos usam **a mesma altura de todos os pontos**. Só o giro muda.

---

## 2. Padrão visual (vale para TODAS as imagens)

- **Estilo:** personagem humano estilizado com acabamento 3D de jogo mobile premium (estilo render tipo Pixar ou Fortnite, mas adulto).
  Proporção realista levemente estilizada: cabeça um pouco maior que o normal, sem olhos gigantes, sem cara de bebê.
  **Não** é desenho infantil nem ícone chapado.
- **Luz:** principal suave vindo de **cima à esquerda** (45°), luz de contorno azul neon (#2E8BFF) vindo de **trás à direita**, sombra suave embaixo do queixo.
  **A mesma luz em todas as peças.**
- **Expressão neutra-confiante.** Boca fechada, a não ser na peça "sorriso".
- **Câmera:** na altura dos olhos, lente normal (~50 mm), sem perspectiva exagerada.
- **Fundo:** transparente (ou verde #00FF00 chapado, sem sombra no chão).
- **Sem** texto, logotipo, moldura, cenário ou marca d'água.
- **Peças que mudam de cor** (pele, cabelo, sobrancelha, barba, roupa): gerar em **cinza claro neutro** (como argila cinza clara, com luz e sombra) **sem cor**.
  O app pinta com a cor escolhida pelo jogador. Assim uma imagem serve para todas as cores.
  Olhos, boca, óculos e acessórios vêm **coloridos de verdade**.

**Trecho fixo** para colar no fim de TODO prompt (em inglês, porque as IAs entendem melhor):

> stylized 3D mobile game character render, premium AAA mobile game quality, adult proportions, soft key light from top-left at 45 degrees, subtle blue neon rim light from back-right, soft ambient occlusion, clean smooth shading, eye-level camera, 50mm lens, centered, 1:1 square image 1024x1024, transparent background, no text, no logo, no frame, no scenery

---

## 3. Etapa A: modelo-base (a primeira e mais importante)

Gere **três imagens**, uma por ângulo. A de frente sai primeiro e é aprovada antes das outras.

**A1. Frente** (anexe o `molde_frente.png` como referência de posição):

> Bust portrait of a bald adult human mannequin character, head and upper chest, facing the camera straight on, neutral confident expression, mouth closed, no hair, no eyebrows, no beard, no clothes (simple smooth neutral torso), skin rendered in neutral light grey clay color (no skin tint), head top at 16% of the image height, eyes at 40% of the image height, chin at 63%, shoulders at 75%, head width about 30% of the image width, perfectly centered horizontally, + [trecho fixo]

**A2. 3/4:** use a A1 aprovada como imagem de referência.

> Same exact character as the reference image, same size, same head height, same eye line and chin line, but head and shoulders turned 35 degrees to the right (three-quarter view), + [trecho fixo]

**A3. Perfil:** use a A1 aprovada como imagem de referência.

> Same exact character as the reference image, same size and same heights, full side profile facing right (90 degrees), + [trecho fixo]

**Arquivos que você me manda:** `base_frente.png`, `base_tres_quartos.png`, `base_perfil.png`.

✅ **Validação:** eu sobreponho o molde e confiro olhos, nariz, boca, queixo e ombros. Só depois seguimos.

---

## 4. Etapa B: rostos e traços (sempre editando a imagem base aprovada)

Para **cada peça**, nos três ângulos (use a base do mesmo ângulo como referência).
Comece pedindo **"keep everything else identical"**.

**Formato do rosto** (`rosto`: oval, redondo, quadrado, longo, coracao):

> Edit the reference image: change only the face and jaw shape to a [OVAL / ROUND / SQUARE jawline / LONG narrow / HEART-shaped] face. Keep the eyes, nose, mouth, head height, eye line, chin line, camera and lighting identical. Grey clay skin. + [trecho fixo]

**Olhos** (`olhos`: amendoa, redondos, puxados, caidos, estreitos). Sai **só a camada dos olhos**:

> Using the reference image only as position guide, render ONLY the two eyes (eyeballs, iris, eyelids and lashes), [almond-shaped / round / monolid East Asian / downturned / narrow] eyes, dark brown iris, realistic stylized game shading, everything else fully transparent, eyes exactly at the reference eye positions. + [trecho fixo]

**Sobrancelhas** (`sobrancelhas`: retas, arqueadas, grossas, finas). Em cinza:

> Render ONLY the eyebrows, [straight / arched / thick / thin] eyebrows, neutral light grey hair color (no tint), exactly at the reference eyebrow line, everything else transparent. + [trecho fixo]

**Nariz** (`nariz`: reto, largo, fino, arrebitado):

> Render ONLY the nose as a soft shading overlay ([straight / wide / thin / upturned] nose), neutral grey clay, nose tip exactly at the reference nose line, everything else transparent. + [trecho fixo]

**Boca** (`boca`: sorriso, neutra, carnuda, fina, confiante):

> Render ONLY the mouth and lips, [gentle closed smile / neutral / full lips / thin lips / confident smirk], natural lip color, exactly at the reference mouth line, everything else transparent. + [trecho fixo]

---

## 5. Etapa C: cabelo, barba, óculos e acessórios

Todos em **cinza neutro**, menos óculos e acessórios. Sempre editando a base do mesmo ângulo.

**Cabelo** (`cabelo`: raspado, curto, topete, ondulado, cacheado, black, tranças, longo_liso, longo_ondulado, coque).
Cabelos longos têm **duas partes**: a da frente (`cabelo`) e a de trás do pescoço (`cabelo_tras`).

> Render ONLY the hair: [buzz cut / short classic cut / pompadour quiff / short wavy / curly / afro / braids / long straight / long wavy / bun] hairstyle fitted exactly on the reference head, neutral light grey hair color (no tint), hairline matching the reference forehead, everything else transparent. + [trecho fixo]

Para os longos, peça também:

> Render ONLY the part of the hair that falls BEHIND the neck and shoulders, everything else transparent.

**Barba** (`barba`: rala, cavanhaque, bigode, cheia):

> Render ONLY the facial hair: [light stubble / goatee / mustache / full beard], neutral light grey, fitted to the reference jaw and mouth, everything else transparent. + [trecho fixo]

**Óculos** (`oculos`: redondo, quadrado, aviador, visor_neon). Coloridos:

> Render ONLY [round black frame / square black frame / gold aviator / futuristic blue neon visor] glasses fitted exactly on the reference eyes, everything else transparent. + [trecho fixo]

**Acessório** (`acessorio`: brinco, fone, bone, headset_pro). Colorido:

> Render ONLY [a small gold stud earring on the visible ear / over-ear headphones / a baseball cap / a pro gaming headset with blue neon lights] fitted on the reference head, everything else transparent. + [trecho fixo]

---

## 6. Etapa D: roupas (cinza neutro)

**Roupa** (`roupa`: camiseta, polo, jaqueta, moletom, esportiva, terno, futurista, armadura_neon).
Mostra do pescoço até a borda de baixo:

> Render ONLY the clothing on the reference torso: [crew-neck t-shirt / polo shirt / bomber jacket over t-shirt / hoodie / sports jersey / blazer over shirt / futuristic tech jacket with glowing seams / neon armor (premium)], neutral light grey fabric (no tint), neckline fitting the reference neck, shoulders on the reference shoulder line, cropped at the bottom edge, everything else transparent. + [trecho fixo]

Detalhes que não devem mudar de cor (zíper, costura neon, logo do TickerHunters) podem vir coloridos **numa imagem separada** com o nome `<id>_detalhe`.

---

## 7. Nomes dos arquivos (o que o app espera)

**Formato:** PNG com transparência, 1024 × 1024. Eu converto para .webp.

**Pasta:** `personagem/<ângulo>/<camada>/<id>.png`

- **Ângulos:** `frente`, `tres_quartos`, `perfil`
- **Camadas e ids:** os mesmos do jogo, listados nas etapas acima. Exemplos:
  - `personagem/frente/cabelo/cacheado.png`
  - `personagem/frente/cabelo_tras/longo_liso.png`
  - `personagem/tres_quartos/olhos/amendoa.png`
  - `personagem/perfil/roupa/jaqueta.png`
  - `personagem/frente/base/base.png` (o modelo-base)

**Ordem de montagem, de trás para a frente:** cabelo_tras → roupa → base (pescoço e pele) → rosto → boca → nariz → olhos → sobrancelhas → barba → cabelo → óculos → acessório.

Se for mais fácil, mande com qualquer nome e diga qual peça é. Eu renomeio.

---

## 8. Quantidade total

| Etapa | Peças | Imagens (× 3 ângulos) |
|---|---|---|
| A · base | 1 | 3 |
| B · rosto, olhos, sobrancelhas, nariz, boca | 5 + 5 + 4 + 4 + 5 | 69 |
| C · cabelos (+ 3 de trás), barbas, óculos, acessórios | 10 + 3 + 4 + 4 + 4 | 75 |
| D · roupas | 8 | 24 |

**Sugestão de piloto:** base + 1 rosto + 1 olho + 1 boca + 2 cabelos + 1 roupa, **só de frente**.
Validamos a qualidade e o encaixe no app antes de produzir o resto.
