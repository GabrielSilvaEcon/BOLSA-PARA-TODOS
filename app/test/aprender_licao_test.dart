import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/aprender.dart';
import 'package:tickerhunters/aprender_aula.dart';
import 'package:tickerhunters/aprender_licao.dart';
import 'package:tickerhunters/aprender_pecas.dart';
import 'package:tickerhunters/som.dart';

const escolha = {'id': 'e1', 'tipo': 'escolha', 'pergunta': 'O que esse nível virou?', 'opcoes': ['Uma resistência', 'Um suporte']};
const pares = {'id': 'e2', 'tipo': 'pares', 'pergunta': 'Ligue os pares.', 'esquerda': ['Retorno', 'Risco'], 'direita': ['Chance de perder', 'Quanto rendeu']};
const ordem = {'id': 'e3', 'tipo': 'ordenar', 'pergunta': 'Ponha na ordem.', 'itens': ['Enviar', 'Escolher', 'Conferir']};

class _Api extends Api {
  _Api(this.ex, this.respostas, {this.cartao}) : super(tokenAtual: () => null);
  final Map<String, dynamic>? cartao;
  final Map<String, dynamic> ex;
  final List<Map<String, dynamic>> respostas;
  final List<Object?> enviadas = [];
  final List<String> pedidos = [];

  @override
  Future<Map<String, dynamic>> post(String c, [Map<String, dynamic>? corpo]) async {
    pedidos.add(c);
    if (c == '/aprender/responder') {
      enviadas.add(corpo?['resposta']);
      return respostas.removeAt(0);
    }
    return {'sessao': {'titulo': 'Suporte', 'pct': 0.4, 'feitos': 2, 'total': 5}, 'exercicio': ex, if (cartao != null) 'cartao': cartao};
  }

  @override
  Future<Map<String, dynamic>> get(String c) async {
    pedidos.add(c);
    if (c == '/eu') return {};
    if (c.startsWith('/aprender/aula/')) return {'titulo': 'Suporte', 'min': 4, 'texto': '**Suporte:** onde para de cair.\n\n**Na prática:** pense em regiões.', 'graficos': []};
    if (c.startsWith('/aprender/area/certificacoes')) {
      return {'certificacoes': [for (final n in ['CPA', 'C-Pro R', 'C-Pro I']) {'id': n, 'titulo': n, 'descricao': 'Para quem atende investidores em agências e plataformas.', 'feitas': 4, 'total': 11}]};
    }
    return {
      'area': {'id': 'trading'}, 'erros': 0,
      'mapa': [
        {'id': 'u', 'titulo': 'Gráfico', 'feitas': 0, 'total': 1, 'completa': false, 'licoes': [{'id': 'l1', 'titulo': 'Suporte', 'estado': 'proxima', 'exercicios': 5, 'melhor': 0.0, 'aula': 'a1'}]}
      ]
    };
  }
}

Future<void> passar(WidgetTester t) async {
  for (var i = 0; i < 30; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> abrir(WidgetTester t, Widget w, [Size tela = const Size(393, 800)]) async {
  Som.ligado.value = false;
  t.view.physicalSize = tela * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(key: UniqueKey(), home: w));
  await passar(t);
}

EstadoOpcao estado(WidgetTester t, String texto) => t.widget<OpcaoLicao>(find.ancestor(of: find.text(texto), matching: find.byType(OpcaoLicao))).estado;

void main() {
  testWidgets('errou: mostra a certa em verde, a explicação e volta; acertou: segue até o fim sem prometer TickerCoins', (t) async {
    final api = _Api(escolha, [
      {'ok': false, 'certa': 'Um suporte', 'explicacao': 'Ali aparecem compradores.', 'sessao': {'titulo': 'Suporte', 'pct': 0.6, 'feitos': 3, 'total': 5}, 'exercicio': {...escolha, 'id': 'e9'}},
      {'ok': true, 'certa': 'Um suporte', 'explicacao': 'Isso.', 'fim': {'xp': 10, 'tc': 0, 'ofensiva': 2, 'perfeita': false, 'acertos_primeira': 4, 'total': 5, 'meta_nova': true, 'nivel_antes': 1, 'nivel_depois': 2}},
    ]);
    await abrir(t, LicaoTela(api: api, licao: 'l1'));
    expect(find.text('ESCOLHA A RESPOSTA'), findsOneWidget);
    await t.tap(find.text('VERIFICAR')); // sem escolher nada não envia
    expect(api.enviadas, isEmpty);
    await t.tap(find.text('Uma resistência'));
    await t.pump();
    await t.tap(find.text('VERIFICAR'));
    await passar(t);
    expect(find.text('QUASE!'), findsOneWidget);
    expect(find.text('Resposta certa: Um suporte'), findsOneWidget);
    expect(find.text('Ali aparecem compradores.'), findsOneWidget);
    expect(find.text('Essa pergunta volta no fim da lição.'), findsOneWidget);
    expect(estado(t, 'Um suporte'), EstadoOpcao.certa);
    expect(estado(t, 'Uma resistência'), EstadoOpcao.errada);
    await t.tap(find.text('CONTINUAR'));
    await passar(t);
    expect(find.text('3/5'), findsOneWidget);
    await t.tap(find.text('Um suporte'));
    await t.pump();
    await t.tap(find.text('VERIFICAR'));
    await passar(t);
    expect(find.text('MANDOU BEM!'), findsOneWidget);
    await t.tap(find.text('CONTINUAR'));
    await passar(t);
    expect(api.enviadas, [0, 1]);
    expect(find.bySemanticsLabel('LIÇÃO CONCLUÍDA!'), findsOneWidget);
    expect(find.text('+10 XP'), findsOneWidget);
    expect(find.text('Meta do dia batida!'), findsOneWidget);
    expect(find.text('Você subiu para o nível 2!'), findsOneWidget);
    expect(find.textContaining('Ticker'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('pares e ordem: monta a resposta e, no erro, pinta só o que está fora', (t) async {
    var api = _Api(pares, [{'ok': true, 'certa': 'Retorno = Quanto rendeu; Risco = Chance de perder', 'explicacao': ''}]);
    await abrir(t, LicaoTela(api: api, licao: 'l1'));
    for (final x in ['Retorno', 'Quanto rendeu', 'Risco', 'Chance de perder', 'VERIFICAR']) {
      await t.tap(find.text(x));
      await t.pump(const Duration(milliseconds: 300));
    }
    expect(api.enviadas.single, {'Retorno': 'Quanto rendeu', 'Risco': 'Chance de perder'});
    await passar(t);
    expect(find.text('MANDOU BEM!'), findsOneWidget);

    api = _Api(ordem, [{'ok': false, 'certa': 'Escolher → Conferir → Enviar', 'explicacao': ''}]);
    await abrir(t, LicaoTela(api: api, licao: 'l1'));
    for (final x in ['Enviar', 'Escolher', 'Enviar', 'Enviar', 'Conferir', 'VERIFICAR']) {
      await t.tap(find.text(x)); // Enviar entra, sai e volta em segundo
      await t.pump(const Duration(milliseconds: 300));
    }
    expect(api.enviadas.single, ['Escolher', 'Enviar', 'Conferir']);
    await passar(t);
    expect(estado(t, 'Escolher'), EstadoOpcao.certa);
    expect(estado(t, 'Enviar'), EstadoOpcao.errada);
    expect(find.textContaining('1. Escolher\n2. Conferir\n3. Enviar'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('montar a frase: as palavras sobem na ordem do toque, voltam ao banco e a resposta vai completa', (t) async {
    final ex = {'id': 'e', 'tipo': 'ordenar', 'banco': true, 'pergunta': 'Monte a regra.', 'itens': ['maior', 'Quanto menor a oferta,', 'o preço.']};
    final api = _Api(ex, [{'ok': false, 'certa': 'Quanto menor a oferta, → maior → o preço.', 'explicacao': 'x', 'sessao': {'pct': 0.4}, 'exercicio': ex}]);
    await abrir(t, LicaoTela(api: api, licao: 'l1'));
    expect(find.text('MONTE A FRASE'), findsOneWidget);
    for (final p in ['maior', 'o preço.', 'Quanto menor a oferta,']) {
      await t.tap(find.byKey(Key('banco_$p')));
      await t.pump();
    }
    await t.tap(find.byKey(const Key('frase_maior'))); // devolve ao banco e põe de novo, agora no fim
    await t.pump();
    expect(find.byKey(const Key('frase_maior')), findsNothing);
    await t.tap(find.byKey(const Key('banco_maior')));
    await t.pump();
    await t.tap(find.text('VERIFICAR'));
    await t.pump(const Duration(milliseconds: 600));
    expect(api.enviadas, [['o preço.', 'Quanto menor a oferta,', 'maior']]);
    expect(find.text('Quanto menor a oferta, maior o preço.'), findsOneWidget); // a frase certa, sem setas
    expect(t.takeException(), isNull);
  });

  testWidgets('tocar no gráfico: o ponto tocado é a resposta, e a correção mostra o certo', (t) async {
    final ex = {'id': 'e', 'tipo': 'escolha', 'tocar': true, 'pergunta': 'Toque no equilíbrio.', 'opcoes': ['A', 'B', 'C'], 'grafico': {
      'tipo': 'linha', 'dados': [5, 4, 3, 2, 1], 'dados2': [1, 2, 3, 4, 5], 'nomes': ['Demanda', 'Oferta'], 'legenda': 'Exemplo', 'linhas': [],
      'pontos': [{'i': 0, 'y': 5, 'rotulo': 'A', 'lado': 'dir'}, {'i': 2, 'y': 3, 'rotulo': 'B', 'lado': 'acima'}, {'i': 4, 'y': 5, 'rotulo': 'C', 'lado': 'esq'}]}};
    final api = _Api(ex, [{'ok': false, 'certa': 'B', 'explicacao': 'x', 'sessao': {'pct': 0.4}, 'exercicio': ex}]);
    await abrir(t, LicaoTela(api: api, licao: 'l1'));
    expect(find.text('TOQUE NO GRÁFICO'), findsOneWidget);
    expect(find.text('Oferta'), findsOneWidget);
    expect(find.byType(OpcaoLicao), findsNothing); // sem alternativas embaixo: a resposta é no gráfico
    final a = t.getCenter(find.byKey(const Key('ponto_A'))), b = t.getCenter(find.byKey(const Key('ponto_B'))), c = t.getCenter(find.byKey(const Key('ponto_C')));
    expect(a.dx < b.dx && b.dx < c.dx && a.dy < b.dy && (a.dy - c.dy).abs() < 1, isTrue); // cada botão no seu ponto
    await t.tap(find.byKey(const Key('ponto_C')));
    await t.pump();
    await t.tap(find.text('VERIFICAR'));
    await t.pump(const Duration(milliseconds: 600));
    expect(api.enviadas, [2]);
    expect(find.text('O ponto certo está em verde.'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('cartão de abertura: a cena vem antes da primeira pergunta', (t) async {
    final ex = {'id': 'e', 'tipo': 'vf', 'pergunta': 'Pergunta um?'};
    await abrir(t, LicaoTela(api: _Api(ex, [], cartao: {'icone': '🍋', 'titulo': 'Demanda', 'texto': 'Barraca de limonada.'}), licao: 'l1'));
    expect(find.text('Barraca de limonada.'), findsOneWidget);
    expect(find.text('Pergunta um?'), findsNothing);
    await t.tap(find.text('COMEÇAR'));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Pergunta um?'), findsOneWidget);
  });

  testWidgets('janela da lição: ler a aula antes e, de lá, começar', (t) async {
    final api = _Api(escolha, []);
    await abrir(t, AreaTela(api: api, area: 'trading', titulo: 'Trading'));
    await t.tap(find.byKey(const Key('licao_l1')));
    await passar(t);
    expect(find.text('Trading · Gráfico'), findsOneWidget);
    expect(find.text('5 perguntas'), findsOneWidget);
    await t.tap(find.text('LER A AULA ANTES'));
    await passar(t);
    expect(find.text('Na prática'), findsOneWidget);
    expect(find.text('4 min'), findsOneWidget);
    await t.tap(find.text('COMEÇAR LIÇÃO'));
    await passar(t);
    expect(find.byType(AulaTela), findsNothing);
    expect(api.pedidos, contains('/aprender/licao/l1'));
    expect(t.takeException(), isNull);
  });

  test('o texto da aula vira cartões', () {
    final b = blocosDaAula('Abertura com **negrito**.\n\n- **Risco:** pode cair.\n- **Retorno:** pode render.\n\n**Candle de alta:** subiu. **Candle de baixa:** caiu.\n\n**Sinais:**\n\n- um\n- dois\n\n**Na prática:** treine.\n\n**Quem usa?** Todos.');
    expect([for (final x in b) x.titulo], [null, 'Risco', 'Retorno', 'Candle de alta', 'Candle de baixa', 'Sinais', 'Na prática', 'Quem usa?']);
    expect(b[1].texto, 'Pode cair.');
    expect(b[1].cor, vermelhoTexto);
    expect(b[2].cor, verdeTexto);
    expect(b[5].texto, '•  um\n•  dois');
    expect(b[6].pratica, isTrue);
  });

  testWidgets('nenhuma tela estoura em celular pequeno, alto ou tablet', (t) async {
    final longa = {...escolha, 'pergunta': 'Uma pergunta bem comprida para testar a placa com muitas palavras, do tamanho da maior que existe hoje no conteúdo do jogo?', 'opcoes': [for (var i = 0; i < 4; i++) 'Uma opção comprida, número $i, com bastante texto para ocupar três linhas inteiras do botão da resposta na tela do celular']};
    final grafico = {...escolha, 'grafico': {'tipo': 'velas', 'dados': [[10, 13, 9, 12], [12, 14, 11, 13]], 'legenda': 'Exemplo', 'linhas': [{'y': 9, 'rotulo': 'Suporte', 'cor': 'suporte'}], 'pontos': []}};
    final fim = {'xp': 15, 'ofensiva': 5, 'perfeita': true, 'acertos_primeira': 5, 'total': 5, 'meta_nova': true, 'nivel_antes': 1, 'nivel_depois': 2, 'conquistas_novas': ['Primeira lição perfeita']};
    for (final z in const [Size(320, 520), Size(412, 915), Size(900, 1200)]) {
      for (final ex in [longa, grafico, pares, ordem]) {
        await abrir(t, LicaoTela(api: _Api(ex, []), licao: 'l1'), z);
      }
      final api = _Api(longa, [{'ok': false, 'certa': longa['opcoes'].toString(), 'explicacao': 'Explicação comprida. ' * 8}]);
      await abrir(t, LicaoTela(api: api, licao: 'l1'), z);
      await t.tap(find.textContaining('número 0'));
      await t.pump();
      await t.tap(find.text('VERIFICAR'));
      await passar(t);
      expect(find.text('CONTINUAR').hitTestable(), findsOneWidget);
      await abrir(t, Scaffold(body: FimLicao(titulo: 'Como montar uma reserva de emergência do zero', fim: fim, aoFechar: () {})), z);
      expect(find.text('CONTINUAR').hitTestable(), findsOneWidget);
      for (final ok in [true, false]) {
        await abrir(t, Scaffold(body: FimLicao(titulo: 'Simulado', fim: {'simulado': true, 'cert': 'CPA', 'pct': ok ? .8 : .5, 'aprovado': ok, 'corte': .7, 'acertos_primeira': 16, 'total': 20}, aoFechar: () {})), z);
        expect(find.bySemanticsLabel(ok ? 'ACIMA DA NOTA DE CORTE!' : 'QUASE LÁ!'), findsOneWidget);
      }
      await abrir(t, AulaTela(api: _Api(escolha, []), aula: 'a1', aoComecar: () {}), z);
      await abrir(t, AreaTela(api: _Api(escolha, []), area: 'certificacoes', titulo: 'Certificações'), z);
      expect(find.text('ESCOLHA A SUA PROVA'), findsOneWidget);
      await abrir(t, AreaTela(api: _Api(escolha, []), area: 'trading', titulo: 'Trading'), z);
      await t.tap(find.byKey(const Key('licao_l1')));
      await passar(t);
      expect(t.takeException(), isNull, reason: '$z');
    }
  });
}
