// Tira as fotos das telas usadas na página da Google Play, nos 4 idiomas. Não roda no `flutter test` normal:
//   flutter test --enable-impeller test/capturas_play_test.dart --dart-define=CAPTURAS=/pasta/das/fotos
// Depois, `node tools/loja/montar.mjs /pasta/das/fotos` põe a legenda e a moldura (docs/play/<idioma>).
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickerhunters/aprender.dart';
import 'package:tickerhunters/barra.dart';
import 'package:tickerhunters/cla/cla_inicio.dart';
import 'package:tickerhunters/estrategia.dart';
import 'package:tickerhunters/grafico/grafico.dart' show GraficoNativo;
import 'package:tickerhunters/home.dart';
import 'package:tickerhunters/idioma/arte_idioma.dart';
import 'package:tickerhunters/idioma/idioma.dart';
import 'package:tickerhunters/mesa/mesa_nativa.dart';
import 'package:tickerhunters/personagem/personagem.dart';
import 'package:tickerhunters/ranking.dart';
import 'package:tickerhunters/resultado_partida.dart';
import 'package:tickerhunters/som.dart';

import 'cla_guerra_viva_test.dart' show aoVivo;
import 'cla_test.dart' show ApiFalsa, detalheCla;
import 'mesa_nativa_test.dart' show comSetup, fixture;

const _pasta = String.fromEnvironment('CAPTURAS');
String _rosto(Map<String, String> p) => 'pg:${jsonEncode(personagemDe(p))}';
const _meu = {'cabelo': 'short16', 'pele': 'pele3', 'fundo': 'ceu'};
final _eu = _rosto(_meu);
final _clube = {'ana@x': _eu, 'bia@x': _rosto({'cabelo': 'long12', 'pele': 'pele4', 'fundo': 'ouro'}), 'caio@x': _rosto({'cabelo': 'short09', 'pele': 'pele7', 'fundo': 'menta'})};
final _adv = _rosto({'cabelo': 'long05', 'pele': 'pele6', 'fundo': 'ouro'});

Map<String, String> _dicionario(String p) => (jsonDecode(File('assets/idiomas/$p.json').readAsStringSync()) as Map).cast<String, String>();
final _loja = jsonDecode(File('test/fixtures/loja.json').readAsStringSync()) as Map<String, dynamic>;

/// A partida contra outro jogador: os dois no topo, com o resultado de cada um.
Map<String, dynamic> _partida(double meu, String adv, String corAdv) {
  final d = fixture('mesa_inicio')..remove('tutorial');
  return {
    ...d,
    'multi': true,
    'seg': 74,
    'placar': {
      ...d['placar'] as Map,
      'jogadores': [
        {'rotulo': 'Você', 'voce': true, 'pos': 1, 'txt': '+T\$ ${meu.toStringAsFixed(2).replaceAll('.', ',')}', 'cor': 'up'},
        {'rotulo': 'Alex', 'voce': false, 'pos': 2, 'txt': adv, 'cor': corAdv},
      ],
    },
  };
}

Map<String, dynamic> _comPosicao() {
  final d = _partida(12.15, '+T\$ 4,30', 'up');
  return {
    ...d,
    'mesa': {
      ...d['mesa'] as Map,
      'posicao': {'direcao': 'alta', 'preco_entrada': 49.78, 'indice_entrada': 283, 'stop': 49.3, 'alvo': null, 'q': 9, 'trail': null},
      'ordens': [{'id': 'stop', 'preco': 49.3}],
      'aberto_val': 12.15, 'aberto_pct': 2.43, 'total_val': 12.15, 'total_pct': 2.43, 'aberto_txt': '+T\$ 12,15', 'acum_txt': '+T\$ 12,15', 'cor_aberto': 'up', 'cor_acum': 'up',
      'pode_reduzir': true, 'pode_encerrar': true, 'pode_gerir': true,
    },
  };
}

Map<String, dynamic> _comMartelo() {
  final d = comSetup(_partida(6.40, '−T\$ 2,10', 'down')), ev = (d['setup'] as Map)['evento'] as Map;
  (ev['setup'] as Map)['resumo'] = 'Padrão de candle: possível reversão de alta quando o preço rejeita um suporte.';
  ((ev['padrao'] as Map)['licao'] as Map)['ideia'] = 'Os vendedores empurraram o preço para baixo, mas os compradores o devolveram até perto da abertura.';
  return d..addAll({'setup': {...d['setup'] as Map, 'evento': {...ev, 'preco': 51.13, 'stop': 50.63, 'alvo': 52.13, 'nivel': 3}}});
}

final _fim = {
  'resultado': {'pontos': 42.8, 'fin': {'pnl': 42.8, 'pct_aposta': 8.56, 'bonus_cartas': []}},
  'revelado': {'ticker': 'PMPLN', 'nome': 'Pampolim Alimentos', 'de': '', 'ate': '', 'tf_nome': '15 min', 'demo': true},
  'placar': [{'rotulo': 'Você', 'voce': true, 'pos': 1, 'pontos': 42.8}, {'rotulo': 'Alex', 'voce': false, 'pos': 2, 'pontos': 18.5}],
  'xp': {'xp': 40},
  'trofeus': {
    'delta': 30, 't': 1430, 'divisao': 'Peixe-Espada', 'resultado': 'vitoria', 'cofre': 'raro', 'passe': {'pts': 10},
    'dv': {'id': 'ouro', 'nome': 'Peixe-Espada', 'cor': '#F2B84B', 'nivel': 2, 'pct': 0.54, 'min': 1000, 'falta': 370, 'prox': {'nome': 'Tubarão', 'min': 1800}},
  },
  'mentor': {'notas': [{'nome': 'Leitura de tendência', 'valor': 82}, {'nome': 'Momento da entrada', 'valor': 74}, {'nome': 'Gestão de risco', 'valor': 90}]},
};

ApiFalsa _apiHome() => ApiFalsa({
      'GET /eu': (_) => {'perfil': {'usuario': 'Hunter', 'nome': 'Hunter', 'personagem': _meu}, 'nivel': {'nivel': 14, 'pct': 0.62, 'xp_no_nivel': 620, 'xp_faixa': 1000}, 'moedas': 240, 'avatar_img': _eu},
      'GET /trade/saldo': (_) => {'saldo': 12480},
      'GET /mensagens/contagem': (_) => {'n': 0},
      'GET /loja': (_) => {'saldo': 240, 'cofres_hoje': 2, 'baus': [{'indice': 0, 'rotulo': 'Baú da Vitória', 'raridade': 'raro'}, {'indice': 1, 'rotulo': 'Baú do passe', 'raridade': 'epico'}]},
      'GET /home': (_) => {
            'cla': {'nome': 'Hunters'}, 'setups': 9, 'passe': {'nivel': 7, 'no_nivel': 6, 'pontos_nivel': 10, 'prontos': 1}, 'amigos': {'pedidos': 0},
            'competicao': {'t': 1430, 'premios': 2, 'divisao': {'id': 'ouro', 'nome': 'Peixe-Espada', 'cor': '#F2B84B', 'pct': 0.54, 'falta': 370, 'premio': 25, 'prox': {'id': 'platina', 'nome': 'Tubarão', 'min': 1800}}},
          },
    });

Map<String, dynamic> _cla() {
  final d = detalheCla();
  return {...d, 'nome': 'Market Wolves', 'sigla': 'WLF', 'nivel': 4, 'pontos_guerra': 210, 'membros_lista': [for (final m in (d['membros_lista'] as List).cast<Map>()) {...m, 'avatar_img': _clube[m['email']] ?? _adv}]};
}

Map<String, dynamic> _guerra() => {
      ...aoVivo(),
      'eu': {'caixa': 900000, 'patrimonio': 1042000, 'retorno_pct': 4.2, 'ops': 3, 'jogando': true, 'posicoes': [], 'fechadas': []},
      'ranking': [
        for (final (i, n, s, p, j, b) in [(1, 'Market Wolves', 'WLF', 420000, 12, 'lobo'), (2, 'Bull Run', 'BRN', 290000, 10, 'touro'), (3, 'Night Eagles', 'EAG', 126000, 9, 'aguia'), (4, 'Dragon Club', 'DRG', -66000, 11, 'dragao')])
          {'posicao': i, 'clan_id': 'c$i', 'nome': n, 'sigla': s, 'brasao': b, 'lucro': p, 'jogadores': j, 'qualificado': true},
      ],
      'meu_cla': {
        'clan_id': 'c1', 'posicao': 1,
        'membros': [for (final (e, n, r, o) in [('ana@x', 'ana', 4.2, 3), ('bia@x', 'Bia', 3.8, 5), ('caio@x', 'Leo', 2.5, 2)]) {'email': e, 'nome': n, 'retorno_pct': r, 'lucro': (r * 10000).round(), 'ops': o}],
      },
    };

/// O ranking de troféus, com o jogador entre os dez primeiros.
Map<String, dynamic> _ranking() {
  const nomes = ['Nina', 'Theo', 'Alex', 'Hunter', 'Maya', 'Leo', 'Sofi', 'Max', 'Kira', 'Noah', 'Luna', 'Ravi', 'Eva'], valores = [4620, 4385, 4210, 4150, 3990, 3720, 3410, 3180, 2960, 2790, 2540, 2310, 2080];
  const rostos = [('long12', 'pele3', 'ouro'), ('short09', 'pele6', 'menta'), ('long05', 'pele6', 'ouro'), ('', '', ''), ('long20', 'pele2', 'rosa'), ('short04', 'pele4', 'laranja'), ('long08', 'pele5', 'roxo'), ('short19', 'pele1', 'gelo'), ('long02', 'pele4', 'ceu'), ('short05', 'pele7', 'sol'), ('long15', 'pele3', 'menta'), ('short02', 'pele5', 'laranja'), ('long24', 'pele2', 'roxo')];
  final linhas = [
    for (final (i, n) in nomes.indexed)
      {
        'pos': i + 1, 'nome': n, 'usuario': n, 'h': 'h$i', 'valor': valores[i], 'eu': n == 'Hunter', 'ativo': '', 'hoje': n == 'Hunter' ? 90 : 0,
        'avatar_img': n == 'Hunter' ? _eu : _rosto({'cabelo': rostos[i].$1, 'pele': rostos[i].$2, 'fundo': rostos[i].$3}),
        'divisao': valores[i] >= 4000 ? {'id': 'lenda', 'nome': 'Baleia'} : valores[i] >= 2800 ? {'id': 'diamante', 'nome': 'Orca'} : {'id': 'platina', 'nome': 'Tubarão'},
      },
  ];
  return {'nome': 'Trade Battle', 'total': nomes.length, 'zera_em_dias': 12, 'hora': '10:00', 'linhas': linhas, 'eu': linhas[3]};
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    if (_pasta.isEmpty) return;
    SharedPreferences.setMockInitialValues({});
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    void mudo(String canal) => m.setMockStreamHandler(EventChannel(canal), MockStreamHandler.inline(onListen: (_, __) {}));
    mudo('xyz.luan/audioplayers.global/events');
    m.setMockMethodCallHandler(const MethodChannel('xyz.luan/audioplayers.global'), (_) async => null);
    m.setMockMethodCallHandler(const MethodChannel('xyz.luan/audioplayers'), (c) async {
      if (c.method == 'create') mudo('xyz.luan/audioplayers/events/${(c.arguments as Map)['playerId']}');
      return null;
    });
    Som.ligado.value = false;
    await PecasPersonagem.carregar();
    Future<void> fonte(String nome, Iterable<String> arquivos) async {
      final l = FontLoader(nome);
      for (final a in arquivos) {
        l.addFont(Future.value(ByteData.sublistView(File(a).readAsBytesSync())));
      }
      await l.load();
    }

    const material = '/opt/flutter/bin/cache/artifacts/material_fonts';
    await fonte('Roboto', ['$material/Roboto-Regular.ttf', '$material/Roboto-Medium.ttf', '$material/Roboto-Bold.ttf', '$material/Roboto-Black.ttf']);
    // os símbolos e emojis que no celular vêm do Android
    await fonte('Simbolos', ['/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf']);
    await fonte('Emojis', ['/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf']);
    await fonte('MaterialIcons', ['$material/MaterialIcons-Regular.otf']);
    final nossas = Directory('assets/fonts').listSync().map((f) => f.path).where((p) => p.endsWith('.ttf')).toList();
    for (final (nome, ini) in [('Rubik', 'Rubik'), ('Lilita', 'Lilita'), ('BarlowCondensed', 'Barlow'), ('Barlow', 'Barlow'), ('Baloo2', 'Baloo2'), ('Nunito', 'Nunito'), ('Inter', 'Inter')]) {
      await fonte(nome, nossas.where((p) => p.split('/').last.startsWith(ini)));
    }
  });
  tearDownAll(() => idiomaAtual.value = Idioma.ptBR);

  for (final id in Idioma.values) {
    Future<void> foto(WidgetTester t, String nome, Widget Function() tela, [Future<void> Function()? depois]) async {
      t.view.physicalSize = const Size(1080, 2160);
      t.view.devicePixelRatio = 2.7;
      addTearDown(t.view.reset);
      confrontoPartida = {'voce': {'nome': null, 'avatar_img': _eu}, 'adversarios': [{'nome': 'Alex', 'avatar_img': _adv}]};
      final k = GlobalKey();
      await t.runAsync(() async {
        idiomaAtual.value = id;
        AssetBundle arte = rootBundle;
        if (id != Idioma.ptBR) {
          definirTraducoes(_dicionario(id.codigo), licoes: _dicionario('licoes/${id.codigo}'));
          arte = await ArteIdioma.de(id.codigo);
        }
        await t.pumpWidget(RepaintBoundary(
          key: k,
          child: MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Rubik', fontFamilyFallback: const ['Simbolos', 'Emojis']), home: DefaultAssetBundle(bundle: arte, child: tela())),
        ));
        // as imagens só aparecem na foto depois de decodificadas de verdade
        Future<void> assenta(int vezes) async {
          for (var i = 0; i < vezes; i++) {
            await t.pump(const Duration(milliseconds: 400));
            for (final e in find.byType(Image, skipOffstage: false).evaluate().toList()) {
              await precacheImage((e.widget as Image).image, e, onError: (_, __) {});
            }
            for (final e in find.byType(DecoratedBox, skipOffstage: false).evaluate().toList()) {
              final d = (e.widget as DecoratedBox).decoration;
              if (d is BoxDecoration && d.image != null) await precacheImage(d.image!.image, e, onError: (_, __) {});
            }
            await Future<void>.delayed(const Duration(milliseconds: 40));
          }
        }

        await assenta(3);
        if (depois != null) await depois();
        await assenta(4);
        final img = await (k.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2.7);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File('$_pasta/${id.codigo}_$nome.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 15));
    }

    void captura(String nome, Future<void> Function(WidgetTester) f) => testWidgets('captura ${id.codigo} $nome', f, skip: _pasta.isEmpty);
    Future<void> mesa(WidgetTester t, String nome, Map<String, dynamic> Function() d) {
      final m = MesaNativa(aoEvento: (_) {}, aoPronto: () {});
      return foto(t, nome, () => Scaffold(body: m.widget()), () async {
        m.desenhar(jsonDecode(jsonEncode(d())) as Map<String, dynamic>);
        await t.pump();
        await t.pump(const Duration(seconds: 3));
      });
    }

    captura('batalha', (t) => mesa(t, 'batalha', _comPosicao));
    captura('setup', (t) => mesa(t, 'setup', _comMartelo));
    captura('inicio', (t) => foto(t, 'inicio', () => Scaffold(body: Stack(children: [
          Positioned.fill(child: HomeTela(api: _apiHome())),
          Align(alignment: Alignment.bottomCenter, child: BarraPrincipal(aba: 0, naHome: true, aoTocar: (_) {}, aoBatalhar: () {})),
        ]))));
    captura('estrategia', (t) {
      final d = fixture('mesa_inicio'), c = (d['candles'] as List).cast<Map<String, dynamic>>();
      return foto(t, 'estrategia', () => Scaffold(body: EstrategiaView(api: ApiFalsa({}), base: '/trade/p1', args: {'ticker': 'Ativo oculto', 'tf_nome': '15 minutos', 'candles': c.sublist(c.length - 70), 'seg': 24}, aoResponder: (_) {}, aoVoltar: () {})), () async {
        Future<void> marca(String f, double y) async {
          await t.tap(find.byKey(Key('ferr_$f')));
          await t.pump(const Duration(milliseconds: 400));
          final g = t.getRect(find.byType(GraficoNativo));
          await t.tapAt(Offset(g.left + g.width * .4, g.top + g.height * y));
          await t.pump(const Duration(milliseconds: 800));
        }

        await marca('suporte', .87);
        await marca('resistencia', .13);
        await t.tap(find.text('SUBIR'));
        await t.pump(const Duration(milliseconds: 600));
      });
    });
    captura('vitoria', (t) {
      const tela = {'mesa': {'operacoes': [{'direcao': 'alta', 'q': 9, 'val': 31.2}, {'direcao': 'baixa', 'q': 9, 'val': 16.8}, {'direcao': 'alta', 'q': 9, 'val': -5.2}]}};
      final velas = {'candles': fixture('mesa_inicio')['candles'], 'revelados': 20, ...tela};
      return foto(t, 'vitoria', () => ResultadoPartidaTela(r: ResultadoPartida.de(_fim, velas), continuar: () {}, fim: _fim, tela: velas, jogarNovamente: () {}, voltarAoMenu: () {}));
    });
    captura('ranking', (t) => foto(t, 'ranking', () => Scaffold(body: Stack(children: [
          Positioned.fill(child: RankingTela(api: ApiFalsa({'GET /ranking/trade/tela': (_) => _ranking(), 'GET /trofeus': (_) => <String, dynamic>{}}))),
          Align(alignment: Alignment.bottomCenter, child: BarraPrincipal(aba: 3, naHome: false, aoTocar: (_) {}, aoBatalhar: () {})),
        ]))));
    captura('aprender', (t) => foto(t, 'aprender', () => AreaTela(api: ApiFalsa({'GET /aprender/area/trading': (_) => marcarLicao(_loja['area'])}), area: 'trading', titulo: 'Trading')));
    captura('guerra', (t) => foto(
        t,
        'guerra',
        () => ClaInicio(
              api: ApiFalsa({
                'GET /clas/meu': (_) => {'cla': _cla(), 'convites': [], 'eu': 'ana@x'},
                'GET /clas/c1/nao-lidas': (_) => {'chat': 0, 'privadas': {}},
                'GET /clas/c1/chat': (_) => {'itens': [], 'cursor': '2026-03-01T10:00:03.000Z', 'tem_mais_antigas': false, 'proximo_ms': 5000},
                'GET /clas/c1/guerra-viva': (_) => _guerra(),
              }),
            ),
        () async => t.tap(find.bySemanticsLabel(RegExp(tr('GUERRA'), caseSensitive: false)).first)));
  }
}
