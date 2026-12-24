import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickerhunters/anuncio_cartao.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/mentor_tela.dart';
import 'package:tickerhunters/resultado_paineis.dart' show BotaoResultado;

import 'cla_test.dart' show ApiFalsa, montar;

Map<String, dynamic> _anuncio({int vistos = 0, int espera = 0}) =>
    {'disponivel': true, 'valor': 3, 'limite': 5, 'vistos': vistos, 'espera_s': espera, 'bloco': 'b/1', 'conta': 'c1'};

const _analise = {'diagnostico': 'FRASE', 'notas': [], 'licao': 'L', 'desafio': 'D'};

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('vídeo premiado', () {
    Future<List<int>> abre(WidgetTester t, Map<String, dynamic> d, ApiFalsa api, Future<bool> Function() video) async {
      final ganhos = <int>[];
      await montar(
          t,
          Scaffold(
              body: TvAnuncio(
                  u: .33,
                  cabe: true,
                  api: api,
                  dados: d,
                  aoGanhar: ganhos.add,
                  pausa: const Duration(milliseconds: 10),
                  assistir: ({required bloco, required conta}) {
                    expect([bloco, conta], ['b/1', 'c1']);
                    return video();
                  })));
      return ganhos;
    }

    testWidgets('mostra o ganho antes; só avisa quando o servidor confirma', (t) async {
      var n = 0;
      final api = ApiFalsa({'GET /loja/anuncio': (_) => _anuncio(vistos: ++n >= 3 ? 1 : 0, espera: 600)});
      final ganhos = await abre(t, _anuncio(), api, () async => true);
      expect(find.text('+3'), findsOneWidget);
      expect(find.text('0 de 5 hoje'), findsOneWidget);
      await t.tap(find.byKey(const Key('anuncio_assistir')));
      await t.pump(const Duration(milliseconds: 5));
      expect(ganhos, isEmpty);
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 11));
      }
      expect(ganhos, [3]);
      expect(find.text('1 de 5 hoje'), findsOneWidget);
      expect(t.widget<BotaoResultado>(find.byKey(const Key('anuncio_assistir'))).aoTocar, isNull); // espera entre um vídeo e outro
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('fechou antes do fim ou não há vídeo: nada é creditado', (t) async {
      final api = ApiFalsa({});
      var vez = 0;
      final ganhos = await abre(t, _anuncio(), api, () async => vez++ == 0 ? false : throw ApiErro('Nenhum vídeo disponível agora.'));
      await t.tap(find.byKey(const Key('anuncio_assistir')));
      await t.pump(const Duration(milliseconds: 5));
      expect(find.text('Assista até o fim para ganhar os TC.'), findsOneWidget);
      await t.tap(find.byKey(const Key('anuncio_assistir')));
      await t.pump(const Duration(milliseconds: 5));
      expect(find.text('Nenhum vídeo disponível agora.'), findsOneWidget);
      expect(ganhos, isEmpty);
      expect(api.chamadas, isEmpty);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('limite do dia: volte amanhã, sem estourar em tela estreita', (t) async {
      await abre(t, _anuncio(vistos: 5), ApiFalsa({}), () async => true);
      expect(find.text('AMANHÃ'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });

    test('sem o servidor ligado, a TV não abre vídeo', () {
      expect(TvAnuncio.cabe({'disponivel': false}), isFalse);
      expect(TvAnuncio.cabe(null), isFalse); // servidor antigo
    });
  });

  group('limite do Mentor', () {
    Future<List<Object?>> consulta(WidgetTester t, ApiFalsa api) async {
      final saiu = <Object?>[];
      await montar(t, Builder(builder: (c) => Scaffold(body: TextButton(onPressed: () async => saiu.add(await consultarMentor(c, api, 'p1')), child: const Text('vai')))));
      await t.tap(find.text('vai'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      return saiu;
    }

    testWidgets('grátis: abre direto', (t) async {
      final api = ApiFalsa({'POST /mentor/p1': (_) => {'mentor': _analise, 'gratis': 4}});
      final r = (await consulta(t, api)).single as ({Map dados, int gratis});
      expect([r.dados['diagnostico'], r.gratis], ['FRASE', 4]);
      expect(api.corpos, [{'pagar': false}]);
    });

    testWidgets('acabaram as grátis: mostra o preço e só cobra se confirmar', (t) async {
      final api = ApiFalsa({'POST /mentor/p1': (b) => b!['pagar'] == true ? {'mentor': _analise, 'gratis': 0} : {'precisa_pagar': true, 'preco': 3, 'saldo': 10, 'gratis_dia': 5}});
      var saiu = await consulta(t, api);
      expect(find.text('3 TC'), findsOneWidget);
      expect(find.text('Seu saldo: 10 TC'), findsOneWidget);
      await t.tap(find.byKey(const Key('mentor_nao')));
      await t.pump(const Duration(milliseconds: 400));
      expect(saiu, [null]);
      expect(api.corpos, [{'pagar': false}]);
      saiu = await consulta(t, api);
      await t.tap(find.byKey(const Key('mentor_pagar')));
      await t.pump(const Duration(milliseconds: 400));
      expect((saiu.single as ({Map dados, int gratis})).dados['diagnostico'], 'FRASE');
      expect(api.corpos.last, {'pagar': true});
    });

    testWidgets('sem saldo: diz quanto falta e não deixa pagar', (t) async {
      await consulta(t, ApiFalsa({'POST /mentor/p1': (_) => {'precisa_pagar': true, 'preco': 3, 'saldo': 1, 'gratis_dia': 5}}));
      expect(find.text('Seu saldo: 1 TC · faltam 2'), findsOneWidget);
      expect(find.byKey(const Key('mentor_pagar')), findsNothing);
      expect(find.byKey(const Key('mentor_video')), findsNothing); // sem anúncio ligado, não oferece
    });

    testWidgets('vídeo no lugar dos TC: só abre quando o servidor libera, sem cobrar', (t) async {
      var n = 0;
      final api = ApiFalsa({
        'POST /mentor/p1': (_) => ++n >= 3 ? {'mentor': _analise, 'gratis': 0} : {'precisa_pagar': true, 'preco': 3, 'saldo': 0, 'gratis_dia': 5, 'anuncio': {'disponivel': true, 'bloco': 'b/1', 'conta': 'c1'}},
      });
      final pedidos = <String?>[], saiu = <Object?>[];
      var ate = true;
      Future<void> tenta() async {
        await montar(
            t,
            Builder(
                builder: (c) => Scaffold(
                    body: TextButton(
                        onPressed: () async {
                          try {
                            saiu.add(await consultarMentor(c, api, 'p1', pausa: const Duration(milliseconds: 10), assistir: ({required bloco, required conta, para}) async {
                              pedidos.add('$bloco $conta $para');
                              return ate;
                            }));
                          } on ApiErro catch (e) {
                            saiu.add(e.mensagem);
                          }
                        },
                        child: const Text('vai')))));
        await t.tap(find.text('vai'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        await t.tap(find.byKey(const Key('mentor_video')));
        for (var i = 0; i < 8; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
      }

      await tenta();
      expect((saiu.single as ({Map dados, int gratis})).dados['diagnostico'], 'FRASE');
      expect(pedidos, ['b/1 c1 mentor:p1']);
      expect(api.corpos.every((b) => b!['pagar'] == false), isTrue);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      n = 0;
      ate = false;
      saiu.clear();
      await tenta();
      expect(saiu, ['Assista até o fim para abrir a análise.']);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('a tela do Mentor diz quantas sobraram', (t) async {
      await montar(t, const MentorTela(dados: _analise, gratis: 1));
      await t.pump(const Duration(seconds: 1));
      expect(find.text('Você ainda tem 1 consulta grátis hoje'), findsOneWidget);
    });
  });
}
