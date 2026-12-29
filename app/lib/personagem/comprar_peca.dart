import 'dart:math';

import 'package:flutter/material.dart' hide Semantics, Text;

import '../api.dart';
import '../comprar_tela.dart' show confirmarCompra;
import '../navegacao.dart' show saldoMudou;
import '../perfil_pecas.dart' show ouroMedio;
import '../som.dart';

/// Compra ali mesmo uma peça ou um cenário trancado ([it], do catálogo do avatar), com a mesma janela da Loja. true = agora é da pessoa, e [it] já fica
/// destrancado. false = desistiu. Erro do servidor sobe para quem chamou avisar.
Future<bool> comprarPeca(BuildContext context, Api api, String campo, Map<String, dynamic> it, {Map<String, String>? cfg}) async {
  final id = 'av_${campo}_${it['id']}', nav = Navigator.of(context, rootNavigator: true);
  // a espera cobre a tela: um segundo toque não abre duas compras
  final espera = DialogRoute<void>(context: context, barrierDismissible: false, barrierColor: const Color(0x66000000), builder: (_) => const PopScope(canPop: false, child: Center(child: CircularProgressIndicator(color: ouroMedio))));
  nav.push(espera);
  final Map<String, dynamic> d;
  try {
    d = await api.get('/colecao');
  } finally {
    if (espera.isActive) nav.removeRoute(espera);
  }
  final item = [
    for (final a in ((d['abas'] as List?) ?? const []).whereType<Map>())
      for (final g in ((a['grupos'] as List?) ?? const []).whereType<Map>()) ...((g['itens'] as List?) ?? const []).whereType<Map>(),
  ].where((x) => x['id'] == id).firstOrNull?.cast<String, dynamic>();
  if (item == null) throw ApiErro('Este item não está à venda na Loja.');
  if (item['tem'] != true) {
    if (!context.mounted || !await confirmarCompra(context, item, ((d['saldo'] as num?) ?? 0).toInt(), personagem: cfg ?? d['personagem'] as Map?, vestido: true)) return false;
    await api.post('/loja/comprar', {'pid': id, 'req': '${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(1 << 30)}'});
    Som.tocar('moeda');
    saldoMudou.value++;
  }
  it['liberado'] = true;
  return true;
}
