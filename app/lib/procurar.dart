import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'navegacao.dart' show abrirAba;
import 'partida.dart';
import 'portal.dart';
import 'escola/escola.dart';

/// BATALHAR / Procurar adversário do Trade Battle (partida rápida, X1 online): a interface some e fica só a arena; a porta
/// abre quando o servidor confirma o adversário. Usado pela Home, pelo Social, pelo Aprender e pelo Ranking.
/// Formato escolhido no botão MODO da Home (rápida, intermediária ou longa).
final modoBatalha = ValueNotifier<String>('rapida');

Future<void> procurarAdversario(BuildContext context, Api api) async {
  if (await oferecerTutorial(context, api) || !context.mounted) return;
  if (!await setupsProntos(context, api) || !context.mounted) return;
  return abrirPortal(context,
    api: api,
    rota: '/trade/fila',
    entrar: () => api.post('/trade/fila', {'corrida': modoBatalha.value}),
    confronto: (id) => '/trade/salas/$id/confronto',
    abrir: (id) => PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 500),
          pageBuilder: (_, __, ___) => PartidaTela(api: api, salaId: id),
          transitionsBuilder: (_, a, __, filho) => FadeTransition(opacity: a, child: filho),
        ));
}

/// Antes da Batalha: com a mesa incompleta (menos de 3 cartas), oferece montar na hora ou abrir a Minha Mesa.
/// Devolve true quando pode seguir para a partida. Sem rede, deixa seguir (o servidor confere de novo).
Future<bool> setupsProntos(BuildContext context, Api api) async {
  int faltam(Map d) => ((d['limite'] as num?) ?? 3).toInt() - ((d['equipados'] as List?) ?? const []).length;
  Map<String, dynamic> d;
  try {
    d = await api.get('/setups');
  } catch (_) {
    return true;
  }
  final n = faltam(d);
  if (n <= 0 || !context.mounted) return true;
  final escolha = await showDialog<String>(
    context: context,
    barrierColor: const Color(0xE6030A1C),
    builder: (ctx) => AlertDialog(
      backgroundColor: const Color(0xFF14203B),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: Color(0xFFD9A751), width: 2)),
      title: const Text('Sua mesa está incompleta', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
      content: Text('Falta${n == 1 ? '' : 'm'} $n setup${n == 1 ? '' : 's'} para batalhar. Quer que o jogo monte com os seus melhores?', style: const TextStyle(color: Color(0xFFCFE3FF), height: 1.35)),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop('mesa'), child: const Text('Abrir Minha Mesa')),
        FilledButton(onPressed: () => Navigator.of(ctx).pop('montar'), child: const Text('Montar para mim')),
      ],
    ),
  );
  if (escolha == 'mesa' && context.mounted) {
    Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst); // o que estiver por cima (Amigos) sai da frente da aba
    abrirAba(5);
  }
  if (escolha != 'montar') return false;
  try {
    return faltam(await api.post('/setups/montar', {})) <= 0;
  } catch (_) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Não foi possível montar agora. Tente de novo.')));
    return false;
  }
}

/// Na 1ª Batalha: convida para a Escola do Caçador (quem ainda não fez). Só pergunta uma vez.
/// Devolve true quando abriu o tutorial (aí a busca por adversário não começa).
Future<bool> oferecerTutorial(BuildContext context, Api api) async {
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool('tutorial_trade') == true || (prefs.getStringList('escola_concluido') ?? const []).contains('partida') || !context.mounted) return false;
  await prefs.setBool('tutorial_trade', true);
  final fazer = await showDialog<bool>(
    context: context,
    barrierColor: const Color(0xE6030A1C),
    builder: (ctx) => AlertDialog(
      backgroundColor: const Color(0xFF14284F),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Color(0xFFFFC233), width: 1.5)),
      title: const Text('Sua primeira batalha!', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
      content: const Text('Antes, que tal a Escola do Caçador? Em poucos minutos você aprende a ler o gráfico e faz uma partida de treino guiada, com dinheiro de mentira.', style: TextStyle(color: Color(0xFFCFE3FF), height: 1.35)),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Pular')),
        FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Fazer o treino')),
      ],
    ),
  );
  if (fazer != true || !context.mounted) return false;
  await abrirEscola(context, api);
  return true;
}
