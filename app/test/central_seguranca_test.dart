import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/central_seguranca.dart';
import 'package:tickerhunters/erros_app.dart';
import 'package:tickerhunters/portal.dart';

import 'cla_test.dart' show ApiFalsa, montar;

final _pasta = Platform.environment['MOD_FOTO'];
final _chave = GlobalKey();

Map<String, dynamic> _painel({String estado = 'revisao', int retidos = 2, String modo = 'observar', bool vazio = false}) => {
      'status': vazio ? 'normal' : 'critico', 'modo': modo,
      'casos': vazio
          ? []
          : [
              {
                'h': 'h1', 'nome': 'Rex Trader', 'usuario': 'rex', 'estado': estado, 'estado_nome': estado == 'revisao' ? 'Esperando sua decisão' : 'Fraude confirmada', 'risco': 85, 'nivel': 'alto', 'retidos': retidos, 'retendo': false, 'desconectada': false,
                'sinais': [
                  {'nome': 'Ritmo de robô', 'explica': 'As jogadas saem em intervalos quase idênticos, partida após partida.', 'vezes': 3, 'em': '2026-12-28T10:00:00.000Z', 'fatos': ['46 jogadas medidas', '1,2 % de variação']},
                  {'nome': 'Resultados combinados', 'explica': 'Muitos duelos contra a mesma pessoa, quase sempre com o mesmo vencedor e o outro parado.', 'vezes': 1, 'em': '2026-12-28T11:00:00.000Z', 'fatos': ['9 duelos em 7 dias']},
                ],
              }
            ],
      'ranking': {'conferidos': 40, 'incoerentes': 0, 'suspeitos_top100': vazio ? 0 : 1}, 'livro': {'conferidas': 40, 'erradas': 0},
      'numeros': {'ameacas': vazio ? 0 : 2, 'revisao': vazio ? 0 : 1, 'retidos': vazio ? 0 : retidos},
      'servidor': {'banco_ms': 41, 'erros_24h': 3, 'tecnicos_24h': 2, 'copia': vazio ? '' : '2026-12-28T07:17:00.000Z', 'tabelas': vazio ? null : 1, 'tabelas_quais': vazio ? [] : ['contas']},
      'incidentes': vazio
          ? []
          : [
              {'evento': 'endereco_bloqueado', 'nome': 'Endereço bloqueado', 'explica': 'Um endereço da internet tentou muitas entradas falsas e ficou bloqueado por alguns minutos.', 'fazer': 'Só desbloqueie se um jogador de verdade reclamar.', 'nivel': 'HIGH', 'nivel_nome': 'Alta', 'n': 1, 'em': '2026-12-28T11:00:00.000Z'},
              {'evento': 'login_falha', 'nome': 'Senha errada', 'explica': 'Alguém errou a senha ao entrar.', 'fazer': 'Nada a fazer se forem poucas. O jogo já trava quem insiste.', 'nivel': 'LOW', 'nivel_nome': 'Baixa', 'n': 12, 'em': '2026-12-28T10:00:00.000Z'},
            ],
      'bloqueios': vazio ? [] : [{'cod': 'abc123', 'motivo': '40 entradas falsas em 10 minutos', 'minutos': 14}],
      'historico': vazio ? [] : [{'em': '2026-12-28T11:00:00.000Z', 'acao': 'Registrou uma ocorrência', 'quem': 'Sentinela', 'jogador': 'Rex Trader'}],
    };

Future<void> _passa(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 120));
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
  await _passa(t);
  await t.tap(f);
  await _passa(t);
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    if (_pasta == null) return;
    final l = FontLoader('Rubik');
    for (final p in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      l.addFont(Future.value(ByteData.sublistView(File('assets/fonts/Rubik-$p.ttf').readAsBytesSync())));
    }
    await l.load();
  });

  testWidgets('a central mostra os fatos e só confirma a fraude depois de perguntar', (t) async {
    final api = ApiFalsa({'GET /admin/sentinela': (_) => _painel(), 'POST /admin/cyberguard/desbloquear': (_) => _painel(), 'POST /admin/sentinela/caso': (c) => _painel(estado: 'confirmado')});
    await montar(t, CentralSegurancaTela(api: api), foto: _chave);
    await _passa(t);
    await _foto(t, 'central');
    expect(find.text('PRECISA DE VOCÊ'), findsOneWidget);
    await t.dragUntilVisible(find.byKey(const Key('cg_abc123')), find.byType(ListView), const Offset(0, -300));
    await _foto(t, 'central_incidentes');
    expect(find.byKey(const Key('inc_login_falha')), findsOneWidget);
    await _toca(t, find.byKey(const Key('cg_abc123')));
    expect(api.corpos.last, {'cod': 'abc123'});
    await t.dragUntilVisible(find.text('• contas'), find.byType(ListView), const Offset(0, -300));
    expect(find.text('Tabelas abertas para estranhos'), findsOneWidget);
    await t.dragUntilVisible(find.text('• 46 jogadas medidas'), find.byType(ListView), const Offset(0, 300));
    await _toca(t, find.byKey(const Key('sen_confirmar_h1')));
    expect(api.quantas('POST'), 1);
    await _toca(t, find.text('CONFIRMAR').last);
    expect(api.corpos.last, {'h': 'h1', 'acao': 'confirmar'});
    expect(find.text('DESFAZER'), findsOneWidget);
    await _toca(t, find.byKey(const Key('sen_liberar_h1')));
    expect(api.corpos.last, {'h': 'h1', 'acao': 'liberar'});
    expect(t.takeException(), isNull);
    await t.pump(const Duration(seconds: 8));
  });

  testWidgets('sem nada: tudo normal, e ligar a proteção pergunta antes', (t) async {
    final api = ApiFalsa({'GET /admin/sentinela': (_) => _painel(vazio: true), 'POST /admin/sentinela/modo': (_) => _painel(vazio: true, modo: 'proteger')});
    await montar(t, CentralSegurancaTela(api: api));
    await _passa(t);
    expect(find.text('TUDO NORMAL'), findsOneWidget);
    await _toca(t, find.byKey(const Key('central_modo')));
    expect(api.quantas('POST'), 0);
    await _toca(t, find.text('LIGAR').last);
    expect(api.corpos.last, {'modo': 'proteger'});
    expect(find.text('SÓ OBSERVAR'), findsOneWidget);
    await t.pump(const Duration(seconds: 8));
  });

  testWidgets('a busca pede a confirmação e volta para a fila', (t) async {
    var vez = 0;
    final api = ApiFalsa({
      'POST /sentinela/validar': (_) => {'ok': true}, 'POST /trade/fila/sair': (_) => {}, 'GET /trade/fila': (_) => {'estado': 'fila'},
      'POST /trade/fila': (_) => vez++ == 0 ? {'estado': 'validar', 'msg': 'Antes de continuar, toque no MAIOR número.', 'opcoes': [12, 88, 30, 41]} : {'estado': 'fila'},
    });
    await montar(t, PortalBatalhaTela(api: api, rota: '/trade/fila', entrar: () => api.post('/trade/fila', {}), confronto: (id) => '/x/$id', abrir: (_) => MaterialPageRoute<void>(builder: (_) => const SizedBox())), foto: _chave);
    await _passa(t);
    await _foto(t, 'confirmar');
    await t.tap(find.byKey(const Key('numero_88')));
    await _passa(t);
    expect(api.corpos[api.chamadas.indexOf('POST /sentinela/validar')], {'resposta': 88});
    expect(vez, 2);
    expect(find.byKey(const Key('numero_88')), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  test('erro do app: só o tipo e as linhas do nosso código, uma vez cada, no máximo 5', () {
    ErrosApp.esquecer();
    final p = StackTrace.fromString('#0 X (package:flutter/src/a.dart:1:2)\n#1 Y (package:tickerhunters/portal.dart:88:7)\n#2 Z (package:tickerhunters/cla/cla_casa.dart:9:1)');
    expect(ErrosApp.resumo(StateError('ana@x.com'), p), (tipo: 'StateError', onde: 'portal.dart:88 < cla/cla_casa.dart:9'));
    expect(ErrosApp.resumo(StateError('outro'), p), isNull);
    for (var i = 0; i < 4; i++) {
      expect(ErrosApp.resumo(StateError(''), StackTrace.fromString('package:tickerhunters/x.dart:$i:1')), isNotNull);
    }
    expect(ErrosApp.resumo(StateError(''), StackTrace.fromString('package:tickerhunters/x.dart:9:1')), isNull);
  });
}
