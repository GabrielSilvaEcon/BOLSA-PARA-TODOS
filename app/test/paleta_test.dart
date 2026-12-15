import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/grafico/modelo.dart';

void main() {
  test('a estratégia só tem suporte, resistência, rompimento e apagar', () {
    expect(Ferramenta.paleta, isNot(contains(Ferramenta.alvo)));
    expect(Ferramenta.paleta, isNot(contains(Ferramenta.zonaAlta)));
    expect(Ferramenta.paleta, isNot(contains(Ferramenta.zonaBaixa)));
    expect(Ferramenta.paleta, equals([Ferramenta.suporte, Ferramenta.resistencia, Ferramenta.rompimento, Ferramenta.apagar]));
  });

  test('os valores antigos continuam existindo para o relatório mostrar partidas passadas', () {
    expect(Ferramenta.values, containsAll([Ferramenta.alvo, Ferramenta.zonaAlta, Ferramenta.zonaBaixa]));
  });
}
