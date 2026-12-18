import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/home.dart';

void main() {
  test('Clã abre no nível 5', () {
    expect(nivelCla, 5);
    expect(claLiberado(1), isFalse);
    expect(claLiberado(4), isFalse);
    expect(claLiberado(5), isTrue);
    expect(claLiberado(12), isTrue);
    expect(claLiberado(null), isTrue); // enquanto carrega, não bloqueia
  });
}
