# Clãs — novo visual: plano de implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Dar à seção Clãs do app (19 telas) o visual das referências do dono: urso rei com muralha, brasões, bandeiras e medalhas com arte, tema roxo e dourado com brilho.

**Architecture:** Um script Python corta as peças da folha de arte e grava WebP em `app/assets/cla/`. Um módulo Flutter novo (`cla_arte.dart`) sabe os ids e os caminhos das peças e oferece `BrasaoClan`, `BandeiraClan` e `MedalhaRank`, sempre com reserva para o desenho atual quando a arte falta. O tema (`cla_tema.dart`) ganha brilho e botões novos; as telas só trocam widgets, sem mudar texto, rota ou regra.

**Tech Stack:** Flutter/Dart (`app/`), Python 3.12 + Pillow + OpenCV (`opencv-python-headless`, já instalado) para cortar a arte, pytest na raiz, `flutter_test` em `app/test/cla_test.dart`.

**Spec:** `docs/superpowers/specs/2026-12-02-clas-visual-design.md` (aprovado pelo dono em 02/12/2026)

## Global Constraints
- Nenhuma mudança de regra, saldo, API ou banco; o app só mostra e pede (docs/APP_CLAS.md).
- Limite de **20 membros** continua (`'${cla['membros']}/20'`); "Clãs" continua entrando pela Home, não vira aba.
- **Não alterar nenhum texto exibido nem a `ValueKey`** das telas: os 41 testes procuram por eles. Sem caixa alta forçada.
- Brasões antigos `escudo`, `espada`, `coroa`, `lobo`, `dragao` continuam válidos; id desconhecido ou nulo cai no desenho atual (ícone num círculo roxo).
- Brasões novos (ids exatos, na ordem da folha): `coroa`, `lobo`, `touro`, `aguia`, `leao`, `dragao`, `aguia_azul`, `caveira`. O servidor guarda `brasao` como texto de até 40 caracteres e não valida a lista.
- Medalhas: 1 a 6 com arte; **7 em diante** um hexágono com o número.
- Imagens em WebP; pastas de assets são listadas no `app/pubspec.yaml`.
- **Flutter não existe neste ambiente de sessão** (`flutter: command not found`). `flutter analyze` e `flutter test` rodam no GitHub Actions (workflow `app_apk`, que roda os dois antes de compilar). Reativar `app_apk` ou disparar workflow **exige autorização do dono**. O dono dá a frase; sem ela, só se escreve código e testes.
- **Nada é publicado** (APK no link de teste, app web, deploy) sem frase específica do dono. APK de validação é gerado em branch que não seja `main`, o que pula a publicação.
- Trabalhar no branch `ccr-a050454d-4cwb4r`; PR e merge só com autorização.

## Review Focus
1. **Brasão nulo, vazio ou id desconhecido** (clã antigo ou futuro): mostra o desenho atual, sem erro. (Task 2)
2. **Arte ausente ou corrompida:** `Image.asset` com `errorBuilder` mostra a reserva, sem tela vermelha. (Task 2)
3. **Posição de medalha fora de 1–6** (0, negativa, 7, 150): hexágono com o número, nunca exceção. (Task 3)
4. **Tela de 320 px de largura e fonte do sistema aumentada** (1,3×): banner, ranking e botões sem overflow. (Tasks 4, 5, 6)
5. **Ranking com zero itens ou erro do servidor:** a prévia da tela inicial some ou mostra o estado vazio, os botões Buscar/Criar continuam funcionando. (Task 5)

---

## File Structure
- Create `tools/cortar_arte_cla.py` — corta a folha em peças com transparência.
- Create `docs/arte/cla_folha1.png` — a folha original (fonte; não vai para o app).
- Create `test_cortar_arte_cla.py` — testes do script (pytest, raiz).
- Create `app/assets/cla/*.webp` — peças geradas (committadas).
- Create `app/lib/cla/cla_arte.dart` — ids, caminhos, `BrasaoClan`, `BandeiraClan`, `MedalhaRank`, `ClaBanner`.
- Modify `app/lib/cla/cla_inicio.dart` — remove `BrasaoClan`/`brasoes`/`_brasao` daqui (movem para `cla_arte.dart` e são reexportados), usa banner e prévia do ranking, perfil com bandeira.
- Modify `app/lib/cla/cla_tema.dart` — brilho no `ClaPainel(destaque)`, gradientes no `ClaBotao`.
- Modify `app/lib/cla/cla_editar.dart`, `app/lib/cla/cla_guerra.dart` — seletor de brasão e ranking com medalhas.
- Modify `app/pubspec.yaml` — `assets/cla/`.
- Modify `app/test/cla_test.dart` — testes novos e ajustes.

---

### Task 1: Cortar a arte da folha

**Files:**
- Create: `tools/cortar_arte_cla.py`, `docs/arte/cla_folha1.png`, `test_cortar_arte_cla.py`
- Create (gerados): `app/assets/cla/brasao_<id>.webp` (8), `bandeira_<id>.webp` (8), `medalha_1..6.webp`, `urso_muralha.webp`, `muralha.webp`
- Modify: `app/pubspec.yaml` (lista de assets, junto de `assets/ranking/`)

**Interfaces:**
- Produces: `extrair_pecas(folha: Path) -> dict[str, PIL.Image.Image]` com as chaves `brasao_coroa`…`brasao_caveira`, `bandeira_coroa`…`bandeira_caveira`, `medalha_1`…`medalha_6`, `urso_muralha`, `muralha`; `gravar(pecas, destino: Path) -> list[Path]` (WebP, qualidade 90, canal alfa nos brasões, bandeiras e medalhas).
- Caixas medidas na folha (1024×1536), em `(x0, y0, x1, y1)`: painel dos brasões `(20,485,585,845)`, medalhas `(592,485,1004,845)`, bandeiras `(20,860,1004,1112)`, urso+muralha `(22,45,1003,461)`, muralha `(22,1165,1003,1506)`. Detecção por componentes conexos (>2500 px de área) depois de subtrair a cor mediana do painel: 8 brasões (~105×135), 6 medalhas (88–126 px), 7 componentes de bandeira em que o 6º (218 px de largura) é **duas bandeiras coladas e precisa ser dividido ao meio** (dragão e águia azul).

- [ ] **Step 1: Copiar a folha** de `/root/.claude/uploads/633b71a2-cbba-50b7-b57f-97001e84931c/a010067f-image.png` para `docs/arte/cla_folha1.png`.
- [ ] **Step 2: Escrever os testes que falham** em `test_cortar_arte_cla.py`: `test_extrai_todas_as_pecas` (as 8+8+6+2 chaves exatas), `test_pecas_tem_transparencia_nos_cantos_e_corpo_opaco` (para cada brasão, bandeira e medalha: alfa dos 4 cantos `< 20` e alfa do centro `> 200`), `test_brasoes_tem_tamanho_proximo_de_105_por_135` (largura entre 95 e 125, altura entre 125 e 145), `test_bandeiras_divididas_tem_largura_parecida` (dragão e águia azul com larguras diferindo menos de 15%), `test_gravar_cria_webp_com_alfa` (arquivos `.webp`, modo `RGBA`).
- [ ] **Step 3: Rodar e ver falhar:** `python -m pytest -q -p no:cacheprovider test_cortar_arte_cla.py` → `ModuleNotFoundError: tools.cortar_arte_cla`.
- [ ] **Step 4: Implementar** `tools/cortar_arte_cla.py` (também com `if __name__ == "__main__"` que lê `docs/arte/cla_folha1.png` e grava em `app/assets/cla/`). Abordagem: no recorte de cada componente, o fundo é o que o preenchimento de inundação alcança a partir das bordas da caixa sobre a máscara "diferente da cor do painel"; o corpo é o resto, com buracos preenchidos (`cv2.floodFill` + `findContours`/`drawContours`), borda suavizada com desfoque gaussiano de 1 px no alfa. Urso+muralha e muralha ficam opacos (sem alfa), gravados como RGB.
- [ ] **Step 5: Rodar e ver passar** (mesmo comando) → todos verdes.
- [ ] **Step 6: Gerar** `python tools/cortar_arte_cla.py` e **conferir visualmente** montando uma folha de contato com todas as peças sobre fundo roxo escuro; se algum recorte ficar com borda ruim (escudo da caveira, por ser escuro), ajustar o limiar e repetir. Medir o peso total de `app/assets/cla/` e registrar.
- [ ] **Step 7: Registrar `- assets/cla/`** no `pubspec.yaml`.
- [ ] **Step 8: Commit** `git add tools docs/arte test_cortar_arte_cla.py app/assets/cla app/pubspec.yaml && git commit -m "Clãs: corta a arte da folha em peças com transparência"`.

---

### Task 2: Módulo de arte e brasão com imagem

**Files:**
- Create: `app/lib/cla/cla_arte.dart`
- Modify: `app/lib/cla/cla_inicio.dart:53-67` (sai `_brasao`, `brasoes`, `BrasaoClan`; entra `export 'cla_arte.dart' show BrasaoClan, brasoes;` para os imports atuais continuarem valendo)
- Modify: `app/lib/cla/cla_editar.dart:18,108,126-128` e `app/lib/cla/cla_inicio.dart:451-455` (seletor de brasão passa a oferecer só `brasoes`, os 8 com arte)
- Test: `app/test/cla_test.dart`

**Interfaces:**
- Produces:
  - `const brasoes = ['coroa','lobo','touro','aguia','leao','dragao','aguia_azul','caveira'];` (os oferecidos na criação e edição)
  - `const brasoesAntigos = ['escudo','espada'];` (só reserva)
  - `String? caminhoBrasao(String? id)` → `'assets/cla/brasao_<id>.webp'` se `id` está em `brasoes`, senão `null`
  - `String? caminhoBandeira(String? id)` → `'assets/cla/bandeira_<id>.webp'` ou `null`
  - `class BrasaoClan extends StatelessWidget { const BrasaoClan({super.key, required String? brasao, double tamanho = 48}); }` — com arte: `Image.asset(caminho, width: tamanho, height: tamanho * 1.25, fit: BoxFit.contain, errorBuilder: reserva)`; sem arte ou erro: o círculo roxo com ícone de hoje (`_icone(id)` privado, `espada`/`coroa`/`lobo`/`dragao`/escudo).
  - `class BandeiraClan extends StatelessWidget { const BandeiraClan({super.key, required String? brasao, double altura = 120}); }` — arte da bandeira ou, sem ela, um retângulo roxo com o `BrasaoClan` no meio.

- [ ] **Step 1: Testes que falham** em `cla_test.dart`, grupo `'arte dos clãs'`: `caminhoBrasao('lobo') == 'assets/cla/brasao_lobo.webp'`; `caminhoBrasao('escudo') == null`; `caminhoBrasao(null) == null`; `caminhoBrasao('') == null`; `brasoes.length == 8` sem repetição; widget `BrasaoClan(brasao: 'xyz')` monta sem exceção e mostra `Icons.shield_rounded`; `BrasaoClan(brasao: null)` idem; `BrasaoClan(brasao: 'lobo')` monta um `Image`; `BandeiraClan(brasao: 'xyz')` monta sem exceção.
- [ ] **Step 2: Ver falhar** — `cd app && flutter test test/cla_test.dart --plain-name "arte dos clãs"` (no ambiente com Flutter) → falha de compilação (`cla_arte.dart` não existe).
- [ ] **Step 3: Implementar** o módulo com as assinaturas acima; mover o código antigo do brasão para cá como reserva.
- [ ] **Step 4: Atualizar** os dois seletores para iterar `brasoes` e conferir que o brasão salvo (`_brasao`) de um clã antigo (`escudo`) continua aceito sem aparecer selecionado.
- [ ] **Step 5: Ver passar** o grupo e a suíte de Clãs inteira: `flutter test test/cla_test.dart` → todos verdes (os 41 anteriores e os novos).
- [ ] **Step 6: Commit** `Clãs: brasões e bandeiras com arte (reserva para ids antigos)`.

---

### Task 3: Medalha de ranking

**Files:**
- Modify: `app/lib/cla/cla_arte.dart`
- Test: `app/test/cla_test.dart`

**Interfaces:**
- Consumes: constantes de cor de `ClaCores`.
- Produces: `class MedalhaRank extends StatelessWidget { const MedalhaRank({super.key, required int posicao, double tamanho = 44}); }` — posições 1 a 6 usam `assets/cla/medalha_<n>.webp` (com `errorBuilder` para o hexágono); qualquer outro valor (0, negativo, 7 ou mais) mostra o hexágono escuro com borda dourada e o número; `Semantics(label: '${posicao}º lugar')`.

- [ ] **Step 1: Testes** (`grupo 'medalha de ranking'`): posição 1 e 6 montam `Image`; posição 7, 150, 0 e -3 montam o hexágono com `Text('7')`, `Text('150')`, `Text('0')`, `Text('-3')` e nenhuma exceção; a semântica tem `'1º lugar'` para a posição 1.
- [ ] **Step 2: Ver falhar**, **Step 3: implementar** `MedalhaRank` com `CustomPainter` simples para o hexágono, **Step 4: ver passar**, **Step 5: commit** `Clãs: medalha de ranking (1–6 com arte, 7+ hexágono)`.

---

### Task 4: Tema (brilho, botões, banner)

**Files:**
- Modify: `app/lib/cla/cla_tema.dart` (`ClaPainel` ~linha 100, `ClaBotao` ~linha 134)
- Modify: `app/lib/cla/cla_arte.dart` (novo `ClaBanner`)
- Test: `app/test/cla_test.dart`

**Interfaces:**
- Produces: `ClaPainel(destaque: true)` ganha borda dourada e `BoxShadow` dourado difuso (mantendo a assinatura atual); `ClaBotao(texto, aoPressionar:, secundario: false)` passa a ser dourado com degradê quando principal e roxo vivo com degradê quando `secundario: true` (mesma assinatura); `class ClaBanner extends StatelessWidget { const ClaBanner({super.key, required Widget child, double altura = 220}); }` — fundo `assets/cla/urso_muralha.webp` coberto, com degradê escuro à esquerda para a legibilidade do `child`; reserva: degradê roxo escuro sem imagem.

- [ ] **Step 1: Testes:** `ClaBanner(child: Text('x'))` em tela de 320×568 e fator de fonte 1,3 monta sem overflow (`tester.takeException() == null`); sem o asset (reserva) também monta; `ClaBotao('Buscar clãs', aoPressionar: f)` continua achável por texto e dispara `f` ao tocar; `ClaPainel(destaque: true)` tem `BoxShadow`.
- [ ] **Step 2–4:** ver falhar, implementar, ver passar a suíte inteira de Clãs.
- [ ] **Step 5: Commit** `Clãs: tema com brilho, botões dourado/roxo e banner`.

---

### Task 5: Tela inicial sem clã

**Files:**
- Modify: `app/lib/cla/cla_inicio.dart` (`_semCla`, linhas ~140–160; estado `_ClaInicioState` ganha `_top` para a prévia)
- Test: `app/test/cla_test.dart` (ajustar `'início sem clã: convites, buscar e criar; sem estourar em tela pequena'`)

**Interfaces:**
- Consumes: `ClaBanner`, `MedalhaRank`, `BrasaoClan`, `ClaApi.rankingTemporada()` (→ `{temporada, itens:[{posicao, clan_id, nome, sigla, pontos, divisao, …}]}`).
- Produces: dentro de `_ClaInicioState`, `Widget _previaRanking(List<Map<String,dynamic>> itens)` — até 5 linhas com `MedalhaRank(posicao)`, `BrasaoClan(brasao: x['brasao'])` (campo ausente → reserva), nome e sigla, e `pontos`; mais uma linha tocável "Ranking completo" que abre `ClaRanking`. A prévia é carregada em `_carregar` com `try/catch` próprio: falha ou lista vazia ⇒ não mostra a prévia, o resto da tela segue.
- Os textos `'Entre para um clã'`, `'Buscar clãs'`, `'Criar meu clã'`, `'Ranking'` e a descrição continuam idênticos; os botões continuam abrindo `ClaBusca` e `ClaCriar`.

- [ ] **Step 1: Testes:** (a) mesma tela com a rota `GET /clas/ranking/temporada` devolvendo 6 itens → aparecem 5 `MedalhaRank` e a linha de ranking completo; (b) rota devolvendo `{'itens': []}` → nenhuma medalha, botões Buscar/Criar presentes; (c) rota levantando erro → tela carrega normalmente, sem `Tentar de novo` por causa da prévia; (d) 320×568 sem exceção; (e) os dois botões continuam abrindo busca e criação (reaproveitar as asserções existentes).
- [ ] **Step 2: Ver falhar**, **Step 3: implementar** (`ClaBanner` com o texto e os botões por cima, prévia embaixo), **Step 4: ver passar** a suíte de Clãs, **Step 5: commit** `Clãs: tela inicial com banner e prévia do ranking`.

---

### Task 6: Perfil, tela inicial com clã e ranking completo

**Files:**
- Modify: `app/lib/cla/cla_inicio.dart` (`_comCla` ~linhas 175–185 e `ClaPerfil` ~473–700)
- Modify: `app/lib/cla/cla_guerra.dart` (`_ClaRankingState`, linhas ~620–640)
- Test: `app/test/cla_test.dart`

**Interfaces:**
- Consumes: `BandeiraClan`, `BrasaoClan`, `MedalhaRank`, `ClaChip`.
- Produces: o cartão do clã em `_comCla` e o topo do `ClaPerfil` mostram `BandeiraClan` ao lado do `BrasaoClan` do clã; no `ClaRanking`, `SizedBox(width: 34, child: Text('${x['posicao']}º'…))` vira `MedalhaRank(posicao: x['posicao'])`; o texto `'Temporada … · vitória 3 pts, empate 1'`, o chip da divisão e os pontos ficam como estão.

- [ ] **Step 1: Testes:** perfil de membro e de não membro continuam passando as asserções atuais (nome, `ValueKey`s, botões) e agora têm um `BandeiraClan`; ranking com 8 itens mostra 6 medalhas com imagem e 2 hexágonos (7 e 8); o item do meu clã continua com `destaque`; ranking vazio mantém `'Nenhum clã pontuou nesta temporada ainda.'`.
- [ ] **Step 2–4:** ver falhar, implementar, ver passar a suíte inteira.
- [ ] **Step 5: Commit** `Clãs: perfil e ranking com bandeira, brasão e medalhas`.

---

### Task 7: Busca, criação e edição com brasão de arte

**Files:**
- Modify: `app/lib/cla/cla_inicio.dart` (`_ClaBuscaState`, linhas ~266–390; `_ClaCriarState`, linhas ~400–470)
- Modify: `app/lib/cla/cla_editar.dart` (linhas ~100–130)
- Test: `app/test/cla_test.dart`

**Interfaces:**
- Consumes: `brasoes`, `BrasaoClan`.
- Produces: cada resultado da busca mostra `BrasaoClan(brasao: item['brasao'])`; os seletores de criação e edição mostram os 8 brasões com arte (grade de 4 por linha) mantendo as chaves `ValueKey('brasao_$b')` e `Semantics(label: 'Brasão $b…')` atuais; ao criar, o corpo enviado traz `'brasao': <id escolhido>`.

- [ ] **Step 1: Testes:** na criação, tocar no brasão `touro` e enviar → o corpo do `POST` contém `'brasao': 'touro'` com a mesma `chave` ao tocar de novo (idempotência já testada continua); na edição de um clã com `brasao: 'escudo'` nenhum dos 8 aparece selecionado e salvar sem tocar mantém `'escudo'`; busca com item sem `brasao` monta a reserva.
- [ ] **Step 2–4:** ver falhar, implementar, ver passar a suíte inteira.
- [ ] **Step 5: Commit** `Clãs: seleção de brasão com arte na criação, edição e busca`.

---

### Task 8 (opcional, só com autorização do dono): campos de brasão e lema no ranking

O ranking do servidor não devolve `brasao`, `lema` nem `membros` por clã (`clan_guerra.py:715-718` seleciona só `nome, sigla, nivel, pontos_guerra`), então a prévia da Task 5 mostra o brasão de reserva. Mostrar a arte do clã no ranking exige **acrescentar esses campos à resposta** de `GET /clas/ranking/temporada`, o que é uma mudança de servidor fora do desenho aprovado e só chega ao app com um deploy da API.

**Files:** `clan_guerra.py` (a consulta de nomes passa a incluir `brasao, lema, membros` e o dicionário de saída os repassa), `test_clan_guerra.py` (ou o teste do ranking existente).

- [ ] Só executar depois de o dono aprovar a mudança de servidor **e** o deploy; teste escrito antes: o item do ranking contém as chaves `brasao`, `lema` e `membros` com os valores do clã.

---

### Task 9: Verificação, APK sem publicar e medidas

**Files:** nenhum arquivo de produto.

- [ ] **Step 1:** `python -m pytest -q -p no:cacheprovider test_cortar_arte_cla.py` e a suíte Python inteira (esperado: tudo verde, sem regressão).
- [ ] **Step 2:** com autorização do dono para reativar `app_apk` e disparar em branch (frase dele), disparar em `ccr-a050454d-4cwb4r`; o job roda `flutter analyze --no-fatal-infos` e `flutter test` e gera o artefato. Esperado: `conclusion=success` e o passo "Publicar o link de teste" **skipped**. Desativar `app_apk` de novo logo depois.
- [ ] **Step 3:** medir o tamanho do APK novo contra os 31,5 MB do atual e registrar o acréscimo; se passar de +4 MB, reduzir a qualidade WebP ou o tamanho das peças e repetir.
- [ ] **Step 4:** o dono baixa o artefato e confere as telas no celular (inicial, perfil, busca, criação, ranking). Ajustes visuais voltam como correções pequenas.
- [ ] **Step 5:** só com frases separadas do dono: PR, merge, publicação do APK no link de teste e do app web.

---

## Self-review
- **Cobertura do desenho:** tela inicial (T5), brasões/bandeiras/medalhas (T1–T3, T6, T7), tema (T4), 19 telas herdando o tema (T4), arquivos com nomes fixos para troca futura (T1), brasões antigos preservados (T2, T7), limite de 20 e navegação intactos (Constraints), publicação separada (T9). Lema de três palavras no ranking e o campo `membros`: dependem do servidor (T8, opcional).
- **Consistência de nomes:** `brasoes`, `caminhoBrasao`, `caminhoBandeira`, `BrasaoClan`, `BandeiraClan`, `MedalhaRank`, `ClaBanner` definidos em T2–T4 e usados com os mesmos nomes em T5–T7.
- **Teste de Flutter não roda neste ambiente:** coberto em Constraints e T9; as tarefas T2–T7 escrevem o teste antes, e a execução fica para o ambiente com Flutter.
