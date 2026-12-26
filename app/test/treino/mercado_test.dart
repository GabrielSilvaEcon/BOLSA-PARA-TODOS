import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/treino/controle.dart';
import 'package:tickerhunters/treino/mercado.dart';
import 'package:tickerhunters/treino/passos.dart';

double _c(Map v, [String k = 'c']) => (v[k] as num).toDouble();

void main() {
  for (final lado in ['alta', 'baixa']) {
    test('partida 1: o gráfico anda para o lado escolhido ($lado) e a pessoa vence, saia quando sair', () {
      for (var sai = 4; sai < MercadoTreino.nPartida; sai++) {
        final m = MercadoTreino(Treino.primeira);
        final antes = [for (final v in m.visiveis) _c(v)];
        expect(m.confirmarEstrategia(lado), isNull);
        expect([for (final v in m.visiveis) _c(v)], antes, reason: 'o histórico não muda com a escolha');
        expect(m.acao({'tipo': 'mercado', 'direcao': lado, 'q': 200}), isNull);
        for (var i = 0; i < sai; i++) {
          m.revelarUma();
          expect(m.aberto, greaterThan(0), reason: 'vela $i');
        }
        expect(m.acao({'tipo': 'encerrar'}), isNull);
        expect(m.fase, 'fim'); // uma operação só: guardou o lucro, acabou
        final r = m.resumoFinal();
        expect(r['total'] as double, greaterThan(r['rival'] as double));
      }
    });
  }

  test('partida 1: quem não encerra também vence, no fim do tempo', () {
    final m = MercadoTreino(Treino.primeira)..confirmarEstrategia('baixa');
    m.acao({'tipo': 'mercado', 'direcao': 'baixa', 'q': 100});
    while (m.fase != 'fim') {
      m.revelarUma();
    }
    expect(m.operacoes.single['motivo'], 'fim');
    expect(m.total, greaterThan(m.totalRival));
  });

  test('partida 2: suporte tocado três vezes, Martelo, susto sem encostar no stop e alvo', () {
    final v = MercadoTreino.gerarVelas(Treino.estrategia, 'alta');
    const h = MercadoTreino.nHistorico;
    var toques = 0, longe = true;
    for (final c in v.sublist(14, h + 1)) {
      if (_c(c, 'l') < MercadoTreino.suporte + .08 && longe) (toques, longe) = (toques + 1, false);
      if (_c(c, 'l') > MercadoTreino.suporte + .4) longe = true;
    }
    expect(toques, 3);
    final m = MercadoTreino(Treino.estrategia, segPorVela: 1), ev = <String>[];
    m.aoEvento = ev.add;
    expect(m.confirmarEstrategia('baixa'), contains('suporte'));
    expect(m.fase, 'analise');
    expect(m.confirmarEstrategia('alta'), isNull);
    m.rodando = true;
    m.andar(60);
    expect(m.revelados, MercadoTreino.velaSetup); // a partida para na janela do setup, mesmo com o relógio correndo
    final t = m.tela(), e = (t['setup'] as Map)['evento'] as Map;
    expect(t['pausada'], isTrue);
    expect((e['setup'] as Map)['id'], 'martelo');
    final k = v[h + MercadoTreino.velaSetup - 1], corpo = (_c(k) - _c(k, 'o')).abs(), pavio = (_c(k) < _c(k, 'o') ? _c(k) : _c(k, 'o')) - _c(k, 'l');
    expect(pavio, greaterThan(corpo * 2)); // é mesmo um Martelo
    expect(m.decidirSetup('recusar', 0), isNotNull);
    expect(m.decidirSetup('aceitar', 100), isNull);
    final entrada = m.posicao!['preco_entrada'] as double;
    expect((e['alvo'] as double) - entrada, closeTo(2 * (entrada - (e['stop'] as double)), .02));
    m.revelarUma();
    m.revelarUma();
    m.revelarUma();
    expect(m.aberto, isNot(0));
    expect([for (final c in v.sublist(h + 5, h + 8)) _c(c)].any((x) => x < entrada), isTrue, reason: 'tem susto');
    while (m.fase != 'fim') {
      m.revelarUma();
    }
    expect(m.operacoes.single['motivo'], 'alvo');
    expect(m.total, greaterThan(m.totalRival));
    expect(ev, containsAllInOrder(['estrategia', 'setup', 'abriu', 'saiu', 'fim']));
  });

  test('o Mentor segura o relógio enquanto fala e acompanha o lado escolhido', () {
    final m = MercadoTreino(Treino.primeira, segPorVela: 1), c = ControleTreino(m, limiteDemora: const Duration(hours: 1));
    expect(c.alvos, ['esc_direcao']);
    m.confirmarEstrategia('baixa');
    expect(c.passo.id, 'a_entra');
    expect(c.texto, contains('VENDER'));
    expect(c.alvos, ['esc_vender']);
    m.andar(30);
    expect(m.revelados, 0);
    m.acao({'tipo': 'mercado', 'direcao': 'baixa', 'q': 100});
    m.andar(30);
    expect(m.revelados, 4); // andou só o que o passo pedia
    expect(c.passo.id, 'a_lucro');
    expect(c.leitura, isTrue);
    c.proximo();
    // stop, alvo e zerar: sem fazer, não anda
    expect((c.passo.id, m.linhaPedida, c.leitura), ('a_stop', 'stop', false));
    expect(c.texto, contains('para cima')); // apostou na queda: o stop fica em cima
    m.andar(30);
    m.acao({'tipo': 'definir_stop', 'preco': 20.9});
    expect((c.passo.id, m.linhaPedida), ('a_alvo', 'alvo'));
    m.andar(30);
    expect(m.revelados, 4);
    m.acao({'tipo': 'definir_alvo', 'preco': 19.2});
    expect((c.passo.id, m.linhaPedida), ('a_corre', null));
    m.andar(30);
    expect(m.revelados, 7);
    expect(c.passo.id, 'a_sai');
    m.andar(600);
    expect((m.revelados, m.fase), (7, 'replay'), reason: 'espera a pessoa zerar');
    m.acao({'tipo': 'encerrar'});
    expect(c.terminou, isTrue);
    c.dispose();
  });

  test('duas tentativas erradas: o Mentor ajuda mais', () {
    final c = ControleTreino(MercadoTreino(Treino.estrategia), limiteDemora: const Duration(hours: 1));
    c.proximo();
    c.proximo();
    expect(c.passo.id, 'b_traca');
    final antes = c.texto;
    c.erro();
    c.erro();
    expect(c.texto.length, greaterThan(antes.length));
    c.dispose();
  });

  test('ApiTreino responde no formato do servidor, sem rede', () async {
    final api = ApiTreino(MercadoTreino(Treino.primeira));
    final r = await api.post('/treino');
    expect((r['id'], r['tela']['modo'], r['tela']['simples']), ('treino', 'analise', true));
    await api.post('/treino/treino/estrategia', {'direcao': 'alta'});
    final r2 = await api.post('/treino/treino/acao', {'dados': {'tipo': 'mercado', 'direcao': 'alta', 'q': 10}});
    expect(r2['tela']['mesa']['posicao']['q'], 10);
    expect(() => api.post('/treino/treino/acao', {'dados': {'tipo': 'zzz'}}), throwsA(isA<Exception>()));
  });

  for (final (lado, stop, alvo) in const [('alta', 20.0, 20.76), ('baixa', 21.0, 20.24), ('alta', 20.7, 25.0)]) {
    test('partida 1: stop ou alvo colado no preço não encerra sozinho, a pessoa zera ($lado, $stop, $alvo)', () {
      final m = MercadoTreino(Treino.primeira, segPorVela: 1), c = ControleTreino(m, limiteDemora: const Duration(hours: 1));
      m.confirmarEstrategia(lado);
      m.acao({'tipo': 'mercado', 'direcao': lado, 'q': 100});
      m.andar(30);
      c.proximo();
      m.acao({'tipo': 'definir_stop', 'preco': stop});
      m.acao({'tipo': 'definir_alvo', 'preco': alvo});
      m.rodando = true;
      m.andar(600);
      expect(c.passo.id, 'a_sai');
      expect(m.posicao, isNotNull);
      m.acao({'tipo': 'encerrar'});
      expect(m.operacoes.single['motivo'], 'manual');
      expect(m.total, greaterThan(0));
      c.dispose();
    });
  }
}
