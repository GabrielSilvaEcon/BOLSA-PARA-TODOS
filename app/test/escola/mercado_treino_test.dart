import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/escola/mercado_treino.dart';

void main() {
  test('gráfico de ensino: canal entre suporte e resistência e rompimento na partida', () {
    final v = MercadoTreino.gerarVelas();
    expect(v.length, MercadoTreino.nHistorico + MercadoTreino.nPartida);
    final canal = v.sublist(20, MercadoTreino.nHistorico);
    expect(canal.every((c) => (c['c'] as num) > 19.8 && (c['c'] as num) < 21.1), isTrue);
    expect(v[MercadoTreino.nHistorico + 3]['c'] as num, greaterThan(MercadoTreino.resistencia));
    expect(v.last['c'] as num, greaterThan(21.8));
  });

  test('compra, alvo, lucro e o fim: tudo fictício', () {
    final m = MercadoTreino();
    final eventos = <String>[];
    m.aoEvento = (e, _) => eventos.add(e);
    expect(m.acao({'tipo': 'mercado', 'direcao': 'alta', 'q': 10}), isNotNull); // antes da estratégia, nada
    m.confirmarEstrategia('alta');
    expect(m.acao({'tipo': 'mercado', 'direcao': 'alta', 'q': 100}), isNull);
    final ent = m.posicao!['preco_entrada'] as double;
    expect(m.acao({'tipo': 'definir_alvo', 'preco': ent + 0.5}), isNull);
    expect(m.acao({'tipo': 'definir_stop', 'preco': ent - 0.6}), isNull);
    while (m.fase != 'fim') {
      m.revelarUma();
    }
    expect(m.posicao, isNull);
    expect(m.operacoes.single['motivo'], 'alvo');
    expect(m.total, closeTo(50, 15));
    expect(m.saldo, m.total + MercadoTreino.capitalInicial);
    expect(eventos, containsAllInOrder(['estrategia', 'abriu', 'alvo', 'stop', 'saiu', 'fim']));
    expect(m.resposta()['fim']['treino'], isTrue);
  });

  test('vender ganha na queda e o relógio só anda quando o tutorial deixa', () {
    final m = MercadoTreino(segPorVela: 1);
    m.confirmarEstrategia('baixa');
    m.andar(5);
    expect(m.revelados, 0); // pausado
    m.rodando = true;
    m.andar(3.5);
    expect(m.revelados, 3);
    m.acao({'tipo': 'mercado', 'direcao': 'baixa', 'q': 50});
    m.revelarUma(); // rompimento para cima: quem vendeu perde
    expect(m.aberto, lessThan(0));
    expect(m.acao({'tipo': 'encerrar'}), isNull);
    expect(m.operacoes.single['val'] as double, lessThan(0));
    expect(m.acao({'tipo': 'stop_movel', 'dist': 1}), isNotNull);
  });

  test('ApiTreino responde no formato do servidor sem rede', () async {
    final api = ApiTreino(MercadoTreino());
    final r = await api.post('/treino');
    expect(r['id'], 'treino');
    expect(r['tela']['modo'], 'analise');
    await api.post('/treino/treino/estrategia', {'direcao': 'alta'});
    final r2 = await api.post('/treino/treino/acao', {'dados': {'tipo': 'mercado', 'direcao': 'alta', 'q': 10}});
    expect(r2['tela']['mesa']['posicao']['q'], 10);
    expect(() => api.post('/treino/treino/acao', {'dados': {'tipo': 'zzz'}}), throwsA(isA<Exception>()));
  });
}
