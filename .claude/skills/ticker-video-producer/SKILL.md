---
name: ticker-video-producer
description: Monta, renderiza e valida vídeos verticais do TickerHunters usando Remotion, FFmpeg ou ferramentas já disponíveis.
---

# TickerHunters Video Producer

## Missão
Produzir arquivos de vídeo reproduzíveis a partir de roteiro, cenas, assets e áudio aprovados.

## Inspeção inicial
- Verificar estrutura e dependências do projeto.
- Detectar versões instaladas de Node, Remotion e FFmpeg.
- Reutilizar ferramentas existentes quando possível.
- Não instalar dependências, contratar serviços ou alterar configurações globais sem autorização.
- Manter a produção isolada do app e do backend do TickerHunters.

## Padrões de exportação
Padrão:
- MP4.
- H.264.
- 1080 × 1920.
- 9:16.
- 30 fps.
- Áudio AAC.
- Duração conforme o roteiro.

Ajustar bitrate e qualidade de acordo com a ferramenta e o destino. Não afirmar que o arquivo está pronto até confirmar que existe e pode ser reproduzido.

## Montagem
- Organizar cenas conforme storyboard.
- Sincronizar diálogo, efeitos e música.
- Adicionar legendas com contraste e tamanho legíveis.
- Manter textos dentro das áreas seguras.
- Evitar marcas-d'água e assets sem licença.
- Criar thumbnail/capa quando solicitado.

## Estrutura sugerida
marketing-video/
  characters/
  backgrounds/
  scripts/
  storyboards/
  audio/
  scenes/
  renders/
  thumbnails/
  subtitles/
  templates/
  manifests/

Não mover nem sobrescrever assets do jogo. Usar cópias ou referências controladas.

## Validação
Quando as ferramentas estiverem disponíveis:
- Inspecionar resolução, proporção, fps, codec, duração e áudio.
- Detectar arquivo vazio ou render interrompido.
- Verificar início e fim, quadros pretos inesperados e áudio cortado.
- Gerar uma prévia para revisão humana.
- Guardar fonte e manifesto para reproduzir o render.

## Entrega
Informar caminho exato do MP4, duração, resolução, ferramentas usadas, dependências pendentes e limitações conhecidas.
