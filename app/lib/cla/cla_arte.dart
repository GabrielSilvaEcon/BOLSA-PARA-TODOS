import 'package:flutter/material.dart';

import 'cla_tema.dart';

/// Brasões com arte (na ordem da folha). São os oferecidos na criação e na edição do clã.
const brasoes = ['coroa', 'lobo', 'touro', 'aguia', 'leao', 'dragao', 'aguia_azul', 'caveira'];

/// Brasões de clãs criados antes da arte: continuam válidos, mas aparecem com o desenho de ícone.
const brasoesAntigos = ['escudo', 'espada'];

/// Arquivo da arte do brasão, ou `null` quando o id não tem arte (antigo, vazio ou desconhecido).
String? caminhoBrasao(String? id) => id != null && brasoes.contains(id) ? 'assets/cla/brasao_$id.webp' : null;

/// Arquivo da bandeira do clã, ou `null` quando o id não tem arte.
String? caminhoBandeira(String? id) => id != null && brasoes.contains(id) ? 'assets/cla/bandeira_$id.webp' : null;

IconData _icone(String? b) => switch (b) {
      'espada' => Icons.gavel_rounded,
      'coroa' => Icons.workspace_premium_rounded,
      'lobo' => Icons.pets_rounded,
      'dragao' => Icons.local_fire_department_rounded,
      _ => Icons.shield_rounded,
    };

/// Brasão do clã: a arte quando existe; senão (ou se o arquivo falhar) o círculo roxo com ícone.
class BrasaoClan extends StatelessWidget {
  const BrasaoClan({super.key, required this.brasao, this.tamanho = 48});
  final String? brasao;
  final double tamanho;

  Widget _reserva() => Container(
        width: tamanho,
        height: tamanho,
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: const LinearGradient(colors: [ClaCores.roxo, Color(0xFF3A1F9E)]), border: Border.all(color: ClaCores.ouro, width: 2)),
        child: Icon(_icone(brasao), color: ClaCores.ouroClaro, size: tamanho * .55),
      );

  @override
  Widget build(BuildContext context) {
    final arte = caminhoBrasao(brasao);
    if (arte == null) return _reserva();
    return SizedBox(
      width: tamanho,
      height: tamanho * 1.25,
      child: Image.asset(arte, fit: BoxFit.contain, errorBuilder: (_, __, ___) => Center(child: _reserva())),
    );
  }
}

/// Bandeira (estandarte) do clã: a arte quando existe; senão um cartão roxo com o brasão no meio.
class BandeiraClan extends StatelessWidget {
  const BandeiraClan({super.key, required this.brasao, this.altura = 120});
  final String? brasao;
  final double altura;

  Widget _reserva() => Container(
        width: altura * .55,
        height: altura,
        alignment: Alignment.center,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), gradient: const LinearGradient(colors: [ClaCores.painel2, ClaCores.painel], begin: Alignment.topCenter, end: Alignment.bottomCenter), border: Border.all(color: ClaCores.ouro, width: 2)),
        child: BrasaoClan(brasao: brasao, tamanho: altura * .32),
      );

  @override
  Widget build(BuildContext context) {
    final arte = caminhoBandeira(brasao);
    if (arte == null) return _reserva();
    return Image.asset(arte, height: altura, fit: BoxFit.contain, errorBuilder: (_, __, ___) => _reserva());
  }
}
