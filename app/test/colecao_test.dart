import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/colecao.dart';
import 'package:tickerhunters/item_palco.dart';
import 'package:tickerhunters/personagem/aro_vip.dart';
import 'package:tickerhunters/personagem/personagem.dart';
import 'package:tickerhunters/revelacao.dart';
import 'package:tickerhunters/som.dart';

Map<String, dynamic> _item(String peca, String nome, {bool tem = false, bool uso = false, bool novo = false, String campo = 'cenario'}) => <String, dynamic>{
      'id': 'av_${campo}_$peca',
      'nome': nome,
      'kind': 'avatar',
      'previa': {'tipo': 'avatar', 'campo': campo, 'peca': peca},
      'tem': tem,
      'em_uso': uso,
      'tira': uso && campo == 'chapeu',
      'novo': novo,
      'preco': 250,
      'raridade': {'rotulo': 'Raro', 'cor': '#4DA3FF'},
    };

class _Api extends Api {
  _Api() : super(tokenAtual: () => null);
  final posts = <(String, Map<String, dynamic>)>[];
  String uso = 'brasil';
  final tem = {'brasil', 'africa'};
  bool touca = true, vip = false, golpes = false;
  String? soLiga;

  @override
  Future<Map<String, dynamic>> get(String rota) async {
    if (rota != '/colecao') return {};
    final cen = [for (final (i, n) in const [('brasil', 'Brasil'), ('africa', 'África'), ('mexico', 'México')]) _item(i, n, tem: tem.contains(i), uso: uso == i, novo: i == 'africa' && uso != i)..['so_liga'] = i == soLiga ? 'Tubarão' : null];
    return {
      'abas': [
        {'id': 'avatar', 'nome': 'Avatar', 'grupos': [{'nome': 'Cabeça', 'tem': 1, 'total': 1, 'itens': [_item('touca', 'Touca', tem: true, uso: touca, campo: 'chapeu')]}]},
        {'id': 'cenario', 'nome': 'Cenários', 'grupos': [{'nome': 'Culturas do mundo', 'tem': tem.length, 'total': 3, 'itens': cen}]},
        {'id': 'velas', 'nome': 'Gráfico', 'grupos': []},
        {'id': 'fundo_batalha', 'nome': 'Batalha', 'grupos': []},
        if (golpes)
          {
            'id': 'golpe',
            'nome': 'Setups',
            'grupos': [
              {
                'nome': 'Setups especiais', 'tem': 1, 'total': 2,
                'itens': [
                  {'id': 'golpe_energia', 'nome': 'Energia', 'kind': 'golpe', 'previa': {'tipo': 'golpe', 'golpe': 'energia'}, 'tem': true, 'em_uso': false},
                  {'id': 'golpe_sino', 'nome': 'Sino da Bolsa', 'kind': 'golpe', 'previa': {'tipo': 'golpe', 'golpe': 'sino'}, 'tem': false, 'em_uso': false, 'preco': 750, 'so_em': {'texto': 'Cofre Lendário', 'como': 'sai do Cofre Lendário'}},
                ],
              },
            ],
          },
      ],
      'tem': tem.length + 1,
      'total': 4,
      'personagem': {...personagemPadrao, 'cenario': uso, if (vip) 'vip': '2026-12'},
      'saldo': 300,
    };
  }

  @override
  Future<Map<String, dynamic>> post(String rota, [Map<String, dynamic>? corpo]) async {
    posts.add((rota, corpo ?? const {}));
    final peca = '${corpo?['id'] ?? corpo?['pid']}'.split('_').last;
    if (rota == '/loja/comprar') tem.add(peca);
    if (rota == '/colecao/usar') {
      if (peca == 'touca') {
        touca = corpo?['tirar'] != true;
      } else {
        uso = peca;
      }
    }
    return {'ok': true};
  }
}

Future<void> _abre(WidgetTester t, Widget w) async {
  t.view.physicalSize = const Size(1189, 2576);
  t.view.devicePixelRatio = 2.8;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(home: w));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(PecasPersonagem.carregar);
  setUp(() => Som.ligado.value = false);
  Finder cartao(String id, String texto) => find.descendant(of: find.byKey(Key('colecao_$id')), matching: find.text(texto));

  testWidgets('Minha Coleção: usa o que tem, compra o que falta e tira o que dá para tirar', (t) async {
    final api = _Api();
    await _abre(t, ColecaoTela(api: api));
    expect(find.text('3 de 4 itens'), findsOneWidget);
    expect(find.text('2 de 3'), findsOneWidget);
    expect(cartao('av_cenario_brasil', 'EM USO'), findsOneWidget);
    expect(cartao('av_cenario_africa', 'NOVO'), findsOneWidget);
    expect(cartao('av_cenario_mexico', '250 TC'), findsOneWidget);

    await t.tap(find.byKey(const Key('colecao_av_cenario_africa')));
    await t.pumpAndSettle();
    expect(api.posts.last.$1, '/colecao/usar');
    expect(api.posts.last.$2, {'id': 'av_cenario_africa'});
    expect(cartao('av_cenario_africa', 'EM USO'), findsOneWidget);
    expect(cartao('av_cenario_brasil', 'USAR'), findsOneWidget);

    // tocar no cenário em uso não tira nada: só se troca por outro
    final n = api.posts.length;
    await t.tap(find.byKey(const Key('colecao_av_cenario_africa')));
    await t.pumpAndSettle();
    expect(api.posts.length, n);

    // testar mostra no avatar, sem comprar
    await t.tap(find.byKey(const Key('testar_av_cenario_mexico')));
    await t.pumpAndSettle();
    expect(t.widget<ItemPalco>(find.byType(ItemPalco)).vestido, isTrue);
    expect(find.text('COMPRAR'), findsOneWidget);
    await t.tap(find.byKey(const Key('cf_nao')));
    await t.pumpAndSettle();
    expect(api.posts.length, n);

    // comprar sempre passa pela confirmação
    await t.tap(find.byKey(const Key('colecao_av_cenario_mexico')));
    await t.pump(); // a janela tem luzes que não param: nada de pumpAndSettle com ela aberta
    await t.pump(const Duration(milliseconds: 700));
    expect(api.posts.length, n);
    await t.tap(find.byKey(const Key('comprar_sim')));
    await t.pumpAndSettle();
    expect(api.posts.last.$1, '/loja/comprar');
    expect(api.posts.last.$2['pid'], 'av_cenario_mexico');
    expect(cartao('av_cenario_mexico', 'USAR'), findsOneWidget);

    await t.tap(find.byKey(const Key('colecao_aba_avatar')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('colecao_av_chapeu_touca')));
    await t.pumpAndSettle();
    expect(api.posts.last.$1, '/colecao/usar');
    expect(api.posts.last.$2, {'id': 'av_chapeu_touca', 'tirar': true});
    expect(cartao('av_chapeu_touca', 'USAR'), findsOneWidget);
  });

  testWidgets('Minha Coleção: a borda do Premium só aparece para quem tem', (t) async {
    await _abre(t, ColecaoTela(api: _Api()));
    expect(find.byType(ArteVip), findsNothing);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(MaterialApp(home: ColecaoTela(api: _Api()..vip = true))); // a borda brilha sem parar: não dá para esperar assentar
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byType(ArteVip), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Prêmio visual: dá para usar na hora ou ver na coleção', (t) async {
    final api = _Api();
    final premio = Premio.da({'tipo': 'avatar', 'item_id': 'av_cenario_africa', 'nome': 'África', 'raridade': 'epico', 'previa': {'tipo': 'avatar', 'campo': 'cenario', 'peca': 'africa'}});
    expect(premio.single.itemId, 'av_cenario_africa');
    await _abre(t, Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => revelarPremios(c, premio, api: api), child: const Text('abrir')))));
    Future<void> revela(String botao) async {
      await t.tap(find.text('abrir'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await t.tapAt(const Offset(200, 300)); // pula a animação
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.byKey(Key(botao)));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      await t.pumpAndSettle();
    }

    await revela('revelacao_usar');
    expect(api.posts.last.$1, '/colecao/usar');
    expect(api.posts.last.$2, {'id': 'av_cenario_africa'});
    await revela('revelacao_colecao');
    expect(find.byType(ColecaoTela), findsOneWidget);
    expect(find.text('CULTURAS DO MUNDO'), findsOneWidget);
  });

  testWidgets('cenário de liga trancado: diz como ganhar e não abre compra', (t) async {
    final api = _Api()..tem.remove('africa');
    api.soLiga = 'mexico';
    t.view.physicalSize = const Size(1080, 2311);
    t.view.devicePixelRatio = 2.7;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: ColecaoTela(api: api, aba: 'cenario')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('Liga Tubarão'), findsOneWidget);
    await t.tap(find.text('México'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.textContaining(RegExp('chegue à Liga Tubarão', caseSensitive: false)), findsOneWidget);
    expect(api.posts, isEmpty);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('golpes: a aba mostra, toca a prévia e diz de onde vem o que não se vende', (t) async {
    final api = _Api()..golpes = true;
    t.view.physicalSize = const Size(1080, 2311);
    t.view.devicePixelRatio = 2.7;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: ColecaoTela(api: api, aba: 'golpe')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('Cofre Lendário'), findsOneWidget);
    await t.tap(find.text('Sino da Bolsa'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('sai do Cofre Lendário'), findsOneWidget);
    expect(api.posts, isEmpty);
    await t.tap(find.byKey(const Key('ver_golpe_energia')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('PRÉVIA DO SETUP'), findsOneWidget);
    await t.tap(find.byKey(const Key('previa_fechar')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('Energia')); // o grátis volta a valer
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect((api.posts.last.$1, api.posts.last.$2['id']), ('/colecao/usar', 'golpe_energia'));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  test('cofre com golpe: revela o golpe e leva para a aba dele', () {
    final p = Premio.da({'valor': 0, 'golpe': {'item_id': 'golpe_sino', 'nome': 'Sino da Bolsa', 'raridade': 'lendario', 'previa': {'tipo': 'golpe', 'golpe': 'sino'}}});
    expect([for (final x in p) (x.tipo, x.itemId)], [(TipoPremio.item, 'golpe_sino')]);
    expect(abaDaColecao(p.single.previa), 'golpe');
    expect(abaDaColecao(const {'tipo': 'comemoracao'}), 'fundo_batalha');
  });
}
