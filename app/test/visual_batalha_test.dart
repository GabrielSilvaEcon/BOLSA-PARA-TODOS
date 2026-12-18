import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/visual_batalha.dart';

void main() {
  test('lê as cores equipadas e cai no padrão quando não há', () {
    final v = VisualBatalha.de({'velas': {'alta': '#00E5FF', 'baixa': '#FF3DCB'}, 'fundo': {'de': '#1A0B3D', 'para': '#02010A'}});
    expect(v.alta, const Color(0xFF00E5FF));
    expect(v.baixa, const Color(0xFFFF3DCB));
    expect(v.fundoDe, const Color(0xFF1A0B3D));
    final p = VisualBatalha.de({'velas': null, 'fundo': null});
    expect(p.alta, isNull);
    expect(p.fundoDe, isNull);
    expect(VisualBatalha.de({'fundo': {'de': '#000000', 'para': '#000000', 'img': 'fbat_arena'}}).imagem, 'assets/batalha/fbat_arena.webp');
  });
}
