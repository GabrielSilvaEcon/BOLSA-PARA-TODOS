// Denúncias na administração, punições e contestação de quem foi punido. Fotos: MOD_FOTO=/pasta.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/admin_moderacao.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/opcoes_jogador.dart';
import 'package:tickerhunters/situacao_conta.dart';
import 'package:tickerhunters/treino/comeco.dart';

import 'cla_test.dart' show ApiFalsa, montar;

final _pasta = Platform.environment['MOD_FOTO'];
final _chave = GlobalKey();

Map<String, dynamic> _pun(String tipo, {bool ativa = true, String contestacao = '', String resposta = '', bool anulada = false}) => {
      'id': 'p-$tipo', 'tipo': tipo, 'punicao': const {'advertencia': 'Advertência', 'silencio': 'Conversas bloqueadas', 'suspensao': 'Conta suspensa'}[tipo], 'motivo': 'Ofensa', 'em': '2026-12-27',
      'ate': tipo == 'silencio' ? '2027-01-03' : '', 'ativa': ativa, 'anulada': anulada, 'contestacao': contestacao, 'resposta': resposta,
    };
Map<String, dynamic> _fila() => {
      'contestacoes': [
        {'id': 'h2|p1', 'h': 'h2', 'nome': 'Caio', 'usuario': 'caio', 'avatar_img': null, 'tipo': 'silencio', 'punicao': 'Conversas bloqueadas', 'motivo': 'Ofensa', 'punido_em': '2026-12-26', 'texto': 'Era uma brincadeira entre amigos.', 'em': '2026-12-27T12:00:00Z'}
      ],
      'denuncias': [
        {'id': 'den|1', 'h': 'h1', 'nome': 'Marina', 'usuario': 'marina', 'avatar_img': null, 'motivo': 'Conversa imprópria com menor de idade', 'grave': true, 'texto': '', 'trecho': 'vem no privado', 'origem': 'cla', 'em': '2026-12-27T12:00:00Z', 'pessoas': 2, 'punicoes': 1},
        {'id': 'den|2', 'h': 'h3', 'nome': 'Teo', 'usuario': 'teo', 'avatar_img': null, 'motivo': 'Trapaça nos jogos', 'grave': false, 'texto': '', 'trecho': '', 'origem': 'perfil', 'em': '2026-12-27T13:00:00Z', 'pessoas': 1, 'punicoes': 0},
      ],
    };

Future<void> _passa(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _foto(WidgetTester t, String nome) async {
  if (_pasta == null) return;
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await _passa(t);
  await t.runAsync(() async {
    final i = await (_chave.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
    File('$_pasta/$nome.png').writeAsBytesSync((await i.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
  });
}

Future<void> _toca(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await _passa(t);
}

void main() {
  setUpAll(() async {
    if (_pasta == null) return;
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final f in const [('Rubik', 'assets/fonts/Rubik.ttf')]) {
      if (File(f.$2).existsSync()) await (FontLoader(f.$1)..addFont(rootBundle.load(f.$2))).load();
    }
  });

  testWidgets('a fila mostra contestações e denúncias, a grave marcada, e decide', (t) async {
    final api = ApiFalsa({'GET /admin/moderacao': (_) => _fila(), 'POST /admin/moderacao/denuncia': (_) => {..._fila(), 'contestacoes': []}, 'POST /admin/moderacao/contestacao': (_) => {'denuncias': [], 'contestacoes': []}});
    await montar(t, ModeracaoTela(api: api), foto: _chave);
    await _passa(t);
    await _foto(t, 'fila');
    expect(find.text('vem no privado'), findsOneWidget);
    expect(find.text('GRAVE'), findsOneWidget);
    expect(find.text('2 pessoas denunciaram este jogador'), findsOneWidget);
    await _toca(t, find.byKey(const Key('mod_suspender_den|1')));
    expect(api.quantas('POST'), 0, reason: 'suspender pergunta antes');
    await _toca(t, find.text('SUSPENDER').last);
    expect(api.corpos.last, {'id': 'den|1', 'decisao': 'suspender'});
    expect(t.takeException(), isNull);
    await t.pump(const Duration(seconds: 5));
    await _toca(t, find.byKey(const Key('mod_ok_den|2')));
    expect(api.corpos.last, {'id': 'den|2', 'decisao': 'ok'});
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('retirar a punição pela contestação', (t) async {
    final api = ApiFalsa({'GET /admin/moderacao': (_) => _fila(), 'POST /admin/moderacao/contestacao': (_) => {'denuncias': [], 'contestacoes': []}});
    await montar(t, ModeracaoTela(api: api));
    await _passa(t);
    await _toca(t, find.byKey(const Key('rec_true_h2|p1')));
    expect(api.corpos.last, {'id': 'h2|p1', 'aceitar': true});
    expect(find.text('Nenhuma denúncia aberta.'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('quem foi punido vê o motivo e contesta uma vez', (t) async {
    final api = ApiFalsa({'POST /conta/contestar': (_) => {'suspensa': false, 'itens': [_pun('silencio', contestacao: 'aberta')]}});
    await montar(t, SituacaoConta(api: api, dados: {'suspensa': false, 'itens': [_pun('silencio'), _pun('advertencia', ativa: false, contestacao: 'negada', resposta: 'A mensagem ofendia.')]}), foto: _chave);
    await _passa(t);
    expect(find.text('De 27/12/2026 até 03/01/2027'), findsOneWidget);
    expect(find.text('A mensagem ofendia.'), findsOneWidget);
    await _toca(t, find.byKey(const Key('contestar_p-silencio')));
    await _foto(t, 'punicoes');
    await t.enterText(find.byKey(const Key('contestar_texto')), 'curto');
    await _toca(t, find.byKey(const Key('contestar_enviar')));
    expect(api.quantas('POST'), 0);
    await t.enterText(find.byKey(const Key('contestar_texto')), 'Foi uma brincadeira.');
    await _toca(t, find.byKey(const Key('contestar_enviar')));
    expect(api.corpos.last, {'id': 'p-silencio', 'texto': 'Foi uma brincadeira.'});
    expect(find.text('Contestação enviada. Vamos analisar e avisar você.'), findsOneWidget);
    expect(find.text('CONTESTAR'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('conta suspensa: no lugar do jogo, em qualquer tela', (t) async {
    addTearDown(t.view.reset);
    for (final z in const [Size(320, 568), Size(390, 844), Size(844, 390)]) {
      final api = ApiFalsa({'GET /comeco': (_) => throw ApiErro('Sua conta está suspensa.'), 'GET /conta/situacao': (_) => {'suspensa': true, 'itens': [_pun('suspensao')]}});
      await montar(t, PortaoComeco(key: ValueKey(z), api: api, child: const Text('JOGO')), tela: z, foto: _chave);
      await _passa(t);
      expect(find.text('SUA CONTA ESTÁ SUSPENSA'), findsOneWidget);
      expect(find.text('JOGO'), findsNothing);
      expect(find.byKey(const Key('situacao_sair')), findsOneWidget);
      expect(t.takeException(), isNull, reason: '$z');
      if (z.width == 390) await _foto(t, 'suspensa');
    }
  });

  testWidgets('os motivos graves aparecem e cabem em tela pequena', (t) async {
    for (final z in const [Size(320, 568), Size(390, 844), Size(844, 390)]) {
      String? motivo;
      await montar(t, Builder(builder: (c) => Center(child: TextButton(onPressed: () async => motivo = await motivoDaDenuncia(c, {'nome': 'Marina', 'usuario': 'marina'}), child: const Text('abrir')))), tela: z, foto: _chave);
      await _toca(t, find.text('abrir'));
      if (z.width == 390) await _foto(t, 'motivos');
      await _toca(t, find.text('Conversa imprópria com menor de idade'));
      expect(motivo, 'menor');
      expect(t.takeException(), isNull, reason: '$z');
    }
  });
}
