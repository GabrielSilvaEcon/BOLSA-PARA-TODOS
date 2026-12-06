import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/admin_banco.dart';
import 'package:tickerhunters/admin_pergunta.dart';
import 'package:tickerhunters/api.dart';
import 'package:tickerhunters/conta.dart';

Map<String, dynamic> _p(String estado, {String fonte = 'Fonte A'}) => {
      'id': 'x_$estado',
      'tipo': 'escolha',
      'pergunta': 'Pergunta $estado?',
      'fontes': estado == 'sem_fonte' ? [] : [{'chave': 'a', 'titulo': fonte, 'url': 'https://exemplo.gov.br', 'existe': true}],
      'validado': estado == 'ok' ? '2026-12-01' : '',
      'dias': estado == 'ok' ? 5 : null,
      'estado': estado,
    };

Map<String, dynamic> _c(int ok, int sem) => {'ok': ok, 'vencida': 0, 'sem_data': 0, 'sem_fonte': sem, 'fonte_quebrada': 0, 'total': ok + sem};

class _ApiFalsa extends Api {
  _ApiFalsa({this.admin = true}) : super(tokenAtual: () => null);
  final bool admin;
  @override
  Future<Map<String, dynamic>> get(String caminho) async {
    if (caminho == '/conta') return {'nome': 'Ana', 'email': 'ana@x.com', 'cadastro': '2026-01-05', 'provedor': 'google', 'tipo': 'Administrador', 'email_verificado': true};
    if (caminho == '/conta/atividades') return {'itens': []};
    if (caminho == '/admin/eu') return {'admin': admin};
    if (caminho == '/admin/aprender/banco') {
      return {
        'validade_dias': 180,
        'hoje': '2026-12-06',
        'geral': _c(1, 1),
        'areas': [
          {'id': 'cripto', 'titulo': 'Criptomoedas', 'icone': '🪙', 'contagem': _c(1, 1), 'trilhas': 1}
        ]
      };
    }
    if (caminho == '/admin/aprender/banco/cripto') {
      return {
        'id': 'cripto',
        'titulo': 'Criptomoedas',
        'contagem': _c(1, 1),
        'trilhas': [
          {
            'id': 'ub_cripto',
            'titulo': 'Comece por aqui: criptomoedas',
            'contagem': _c(1, 1),
            'licoes': [
              {'id': 'l1', 'titulo': 'Lição de teste', 'contagem': _c(1, 1), 'perguntas': [_p('ok'), _p('sem_fonte')]}
            ]
          }
        ]
      };
    }
    if (caminho == '/admin/aprender/fontes') {
      return {
        'fontes': [
          {'chave': 'a', 'titulo': 'Fonte A', 'url': 'https://exemplo.gov.br', 'nova': false},
          {'chave': 'b', 'titulo': 'Fonte B', 'url': 'https://exemplo2.gov.br', 'nova': false}
        ]
      };
    }
    if (caminho == '/admin/aprender/pergunta/x_ok') return _detalhe(editada: salvou);
    throw ApiErro('rota inesperada $caminho');
  }

  bool salvou = false;
  Map<String, dynamic>? enviado;

  @override
  Future<Map<String, dynamic>> put(String caminho, [Map<String, dynamic>? corpo]) async {
    enviado = corpo;
    salvou = true;
    return _detalhe(editada: true, pergunta: '${corpo?['pergunta']}');
  }

  @override
  Future<Map<String, dynamic>> delete(String caminho) async {
    salvou = false;
    return _detalhe(editada: false);
  }
}

Map<String, dynamic> _detalhe({bool editada = false, String pergunta = 'Pergunta ok?'}) => {
      'id': 'x_ok',
      'tipo': 'escolha',
      'licao': 'l1',
      'atual': {'pergunta': pergunta, 'explicacao': 'Explicação.', 'fonte': ['a'], 'validado': '2026-12-01'},
      'original': {'pergunta': 'Pergunta ok?', 'explicacao': 'Explicação.', 'fonte': ['a'], 'validado': '2026-12-01'},
      'editada': editada,
      'alternativas': ['Certa', 'Errada'],
      'certa': 'Certa',
      'historico': editada ? [{'em': '2026-12-06T10:00:00.000Z', 'antes': {'pergunta': 'Pergunta ok?'}}] : [],
    };

void main() {
  testWidgets('painel mostra totais, abre a área e filtra por situação', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: BancoPerguntasTela(api: _ApiFalsa())));
    await t.pumpAndSettle();
    expect(find.text('2 perguntas'), findsOneWidget);
    expect(find.text('Criptomoedas'), findsOneWidget);
    await t.tap(find.text('Criptomoedas'));
    await t.pumpAndSettle();
    expect(find.text('Comece por aqui: criptomoedas'), findsOneWidget);
    await t.tap(find.text('Comece por aqui: criptomoedas'));
    await t.pumpAndSettle();
    expect(find.text('Pergunta ok?'), findsOneWidget);
    expect(find.text('Pergunta sem_fonte?'), findsOneWidget);
    expect(find.textContaining('conferida em 01/12/2026'), findsOneWidget);
    await t.tap(find.widgetWithText(ChoiceChip, 'Sem fonte'));
    await t.pumpAndSettle();
    expect(find.text('Pergunta ok?'), findsNothing);
    expect(find.text('Pergunta sem_fonte?'), findsOneWidget);
  });

  testWidgets('Minha conta mostra o atalho de administração só para administrador', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    for (final admin in [true, false]) {
      await t.pumpWidget(MaterialApp(home: ContaTela(key: ValueKey(admin), api: _ApiFalsa(admin: admin), seguranca: SegurancaConta(alterarSenha: (n) async {}, sairOutros: () async {}, entraComSenha: () => false))));
      await t.pumpAndSettle();
      expect(find.text('Banco de perguntas do Aprender'), admin ? findsOneWidget : findsNothing);
    }
  });

  testWidgets('tela de ajuste: edita o texto, salva e volta ao original', (t) async {
    t.view.physicalSize = const Size(390, 1200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final api = _ApiFalsa();
    await t.pumpWidget(MaterialApp(home: EditarPerguntaTela(api: api, perguntaId: 'x_ok')));
    await t.pumpAndSettle();
    expect(find.text('Ajustar pergunta'), findsOneWidget);
    expect(find.text('Fonte A'), findsOneWidget);
    expect(find.textContaining('✔ Certa'), findsOneWidget);
    expect(find.text('Voltar ao original'), findsNothing);
    await t.enterText(find.byType(TextField).first, 'Pergunta nova?');
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    expect(api.enviado!['pergunta'], 'Pergunta nova?');
    expect(api.enviado!['fonte'], ['a']);
    expect(find.text('Salvo. Já vale para quem estuda.'), findsOneWidget);
    expect(find.text('Voltar ao original'), findsOneWidget);
    await t.tap(find.text('Voltar ao original'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Voltar ao original'));
    await t.pumpAndSettle();
    expect(find.text('Pergunta de volta ao original.'), findsOneWidget);
  });

  testWidgets('tocar numa pergunta do painel abre a tela de ajuste', (t) async {
    t.view.physicalSize = const Size(390, 1200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: AreaBancoTela(api: _ApiFalsa(), areaId: 'cripto', titulo: 'Criptomoedas')));
    await t.pumpAndSettle();
    await t.tap(find.text('Comece por aqui: criptomoedas'));
    await t.pumpAndSettle();
    await t.tap(find.text('Pergunta ok?'));
    await t.pumpAndSettle();
    expect(find.text('Ajustar pergunta'), findsOneWidget);
  });
}
