import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';

import 'aviso.dart';
import 'idioma/idioma.dart';
import 'idioma/pecas.dart';
import 'resultado_partida.dart' show ResultadoPartida;

/// O link que vai em tudo o que se compartilha. É uma página do nosso servidor (rota /jogar): quando o jogo entrar na Google Play, só ela muda,
/// e os links que já estão espalhados continuam valendo.
const _pagina = 'https://tickerhunters-api.onrender.com/jogar';

String get linkDoJogo => idiomaAtual.value == Idioma.ptBR ? _pagina : '$_pagina?idioma=${idiomaAtual.value.codigo}';

/// As frases, já no idioma da pessoa, e a chamada com o link por último.
String _texto(List<String?> linhas, String chamada) => '${linhas.nonNulls.map(tr).join('\n')}\n\n${tr(chamada)}\n${tr('Jogue grátis:')} $linkDoJogo';

String _pct(double v) => '${v >= 0 ? '+' : ''}${v.toStringAsFixed(2).replaceAll('.', ',')}%';

/// Resultado da partida. O lucro só aparece quando houve, e sempre como dinheiro do jogo.
String textoDoResultado(ResultadoPartida r) {
  final ativo = r.ticker == '—' ? null : r.ticker, lucro = (r.pnl ?? 0) > 0 ? ResultadoPartida.moeda(r.pnl!) : null;
  final liga = '${(r.trofeus?['dv'] as Map?)?['nome'] ?? ''}', trofeus = (r.trofeus?['t'] as num?)?.toInt();
  final ganho = lucro == null ? null : (ativo == null ? '📈 Lucro de $lucro em dinheiro do jogo.' : '📈 Lucro de $lucro em dinheiro do jogo, operando $ativo.');
  final onde = liga.isEmpty ? null : (trofeus == null ? '🌊 Estou na $liga.' : '🌊 Estou na $liga, com $trofeus troféus.');
  return switch (r.estado) {
    'vitoria' => _texto(['🏆 Venci um duelo de trading no TickerHunters!', ganho, onde], 'Você consegue me vencer?'),
    'empate' => _texto(['🤝 Empatei um duelo de trading no TickerHunters. Foi por muito pouco!', ganho, onde], 'Quem vem desempatar?'),
    _ => _texto(['😤 Perdi um duelo de trading no TickerHunters, mas a revanche já está marcada!', ganho, onde], 'Acha que você teria vencido?'),
  };
}

/// Replay da partida: [pct] é o resultado das minhas operações.
String textoDoReplay({required String estado, required String ativo, required double pct}) => _texto([
      ativo.isEmpty ? '🎬 Olha o replay do meu duelo de trading no TickerHunters!' : '🎬 Olha o replay do meu duelo em $ativo no TickerHunters!',
      switch (estado) {
        'vitoria' => pct > 0 ? '🏆 Venci com ${_pct(pct)} nas minhas operações.' : '🏆 Venci a partida!',
        'empate' => '🤝 Terminou empatado.',
        'derrota' => '😤 Dessa vez eu perdi, mas quero a revanche.',
        _ => null,
      },
    ], 'Você teria comprado ou vendido?');

/// Relatório do Trader. [aba]: 0 hoje, 1 semana, 2 temporada.
String textoDoRelatorio(int aba, Map d) {
  final n = (d['partidas'] as num?)?.toInt() ?? 0, acerto = d['acerto'] as num?, total = (d['total'] as num?)?.toDouble() ?? 0;
  return _texto([
    const ['📊 Meu dia de trader no TickerHunters:', '📊 Minha semana de trader no TickerHunters:', '📊 Minha temporada de trader no TickerHunters:'][aba],
    if (n > 0) n == 1 ? '⚔️ 1 partida jogada' : '⚔️ $n partidas jogadas',
    if (n > 0 && acerto != null) '🎯 ${acerto.round()}% de acerto nas operações',
    if (total > 0) '📈 Lucro de ${ResultadoPartida.moeda(total)} em dinheiro do jogo.',
  ], 'Vem treinar trading jogando, sem arriscar dinheiro de verdade!');
}

/// Compartilha e deixa o mesmo texto copiado: alguns apps (Instagram, TikTok) recebem só a imagem ou o vídeo, e aí é só colar.
Future<void> enviarComTexto(BuildContext context, String texto, Future<void> Function() enviar) async {
  final avisos = ScaffoldMessenger.maybeOf(context);
  Clipboard.setData(ClipboardData(text: texto)).ignore();
  avisarEm(avisos, 'Texto com o link copiado! Se o app não colocar sozinho, é só colar.', tom: TomAviso.bom, duracao: const Duration(seconds: 6));
  await enviar();
}
