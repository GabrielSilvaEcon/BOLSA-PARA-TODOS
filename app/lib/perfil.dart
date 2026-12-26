import 'dart:convert';

import 'package:flutter/material.dart';

import 'personagem/personagem.dart';

/// Imagem de avatar vinda do servidor: arquivo do app ("avatares/x.webp") ou data URI. Sem imagem, o mascote.
Widget imagemAvatar(Object? img, {BoxFit fit = BoxFit.cover}) {
  final mascote = Image.asset('assets/home/mascote_principal.webp', fit: fit);
  final t = img is String && img.isNotEmpty ? img : null;
  if (t == null) return mascote;
  if (t == 'sombra') return const RostoSombra();
  if (t.startsWith('pg:')) {
    // personagem criado (jogador ou bot): o servidor manda a configuração e o app desenha
    try {
      final cfg = personagemDe(jsonDecode(t.substring(3)));
      return LayoutBuilder(builder: (_, c) {
        final lado = c.biggest.shortestSide.isFinite ? c.biggest.shortestSide : 48.0;
        return Center(child: PersonagemFigura(cfg: cfg, tamanho: lado, busto: true));
      });
    } catch (_) {
      return mascote;
    }
  }
  if (t.startsWith('data:')) {
    return Image.memory(base64Decode(t.substring(t.indexOf(',') + 1)), fit: fit, errorBuilder: (_, __, ___) => mascote);
  }
  return Image.asset('assets/$t', fit: fit, errorBuilder: (_, __, ___) => mascote);
}
