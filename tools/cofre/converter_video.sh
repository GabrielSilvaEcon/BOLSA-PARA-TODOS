#!/usr/bin/env bash
# Converte o vídeo de abertura de um cofre (mp4/mov/webm) no WebP animado que o app toca, e já o coloca em app/assets/cofre.
#   uso: tools/cofre/converter_video.sh <video> <raridade>        raridade: comum | raro | epico | lendario | diario
# O app descobre o arquivo sozinho (video_<raridade>.webp): não precisa mexer no código.
# Regras do vídeo: 9:16, 3 a 4 segundos, câmera fixa, fundo escuro, cofre vazio no fim. Passa de 4 s? Corta (ou use DUR=5.5 na frente do comando); passa de 24 quadros por segundo? Reduz.
# O cofre saiu pequeno no vídeo? CROP=largura:altura:x:y aproxima. A abertura demora? INICIO=0.3 pula o começo.
set -euo pipefail
[ $# -eq 2 ] || { echo "uso: $0 <video> <comum|raro|epico|lendario|diario>"; exit 1; }
video="$1"; rar="$2"
case "$rar" in comum|raro|epico|lendario|diario) ;; *) echo "raridade inválida: $rar"; exit 1;; esac
[ -f "$video" ] || { echo "arquivo não encontrado: $video"; exit 1; }
destino="$(cd "$(dirname "$0")/../.." && pwd)/app/assets/cofre/video_${rar}.webp"
# 24 quadros/s, 360 px de largura (o app mostra o cofre em ~300 px), sem som, toca uma vez (-loop 1) e fica no último quadro
ffmpeg -y -loglevel error -ss "${INICIO:-0}" -t "${DUR:-4}" -i "$video" -an -vf "${CROP:+crop=$CROP,}fps=24,scale=${LARG:-360}:-2:flags=lanczos" -c:v libwebp -lossless 0 -q:v 70 -compression_level 6 -loop 1 "$destino"
tam=$(du -k "$destino" | cut -f1)
echo "ok: $destino (${tam} KB)"
[ "$tam" -le 2500 ] || echo "AVISO: arquivo grande (>2,5 MB). Use um vídeo mais curto ou com menos movimento no fundo."
