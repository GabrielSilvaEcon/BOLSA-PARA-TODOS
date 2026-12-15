import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'setups.dart' show escolherSetups;

import 'api.dart';
import 'partida.dart';
import 'portal.dart';

/// BATALHAR / Procurar adversário do Trade Battle (partida rápida, X1 online): a interface some e fica só a arena; a porta
/// abre quando o servidor confirma o adversário. Usado pela Home, pelo Social, pelo Aprender e pelo Ranking.
Future<void> procurarAdversario(BuildContext context, Api api) async {
  if (await oferecerTutorial(context, api) || !context.mounted) return;
  if (!await setupsProntos(context, api) || !context.mounted) return;
  return abrirPortal(context,
    api: api,
    rota: '/trade/fila',
    entrar: () => api.post('/trade/fila', {'corrida': 'rapida'}),
    confronto: (id) => '/trade/salas/$id/confronto',
    abrir: (id) => PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 500),
          pageBuilder: (_, __, ___) => PartidaTela(api: api, salaId: id),
          transitionsBuilder: (_, a, __, filho) => FadeTransition(opacity: a, child: filho),
        ));
}

/// Antes da Batalha: sem os 2 setups escolhidos (1 candle + 1 estratégia), mostra o aviso ⚠️ e leva para escolher.
/// Devolve true quando pode seguir para a partida. Sem rede, deixa seguir (o servidor confere de novo).
Future<bool> setupsProntos(BuildContext context, Api api) async {
  Map<String, dynamic> d;
  try {
    d = await api.get('/setups');
  } catch (_) {
    return true;
  }
  final n = (d['equipados'] as List? ?? const []).length;
  final limite = ((d['limite'] as num?) ?? 2).toInt();
  if (n >= limite || !context.mounted) return true;
  final adicionar = await showDialog<bool>(
    context: context,
    barrierColor: const Color(0xE6030A1C),
    builder: (ctx) => AlertDialog(
      backgroundColor: const Color(0xFF14284F),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: Color(0xFFF7C84A), width: 2)),
      title: const Row(children: [
        Text('⚠️', style: TextStyle(fontSize: 26)),
        SizedBox(width: 10),
        Expanded(child: Text('Escolha seus setups', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900))),
      ]),
      content: const Text('Para batalhar você precisa adicionar 2 setups: 1 padrão de candle e 1 estratégia.', style: TextStyle(color: Color(0xFFCFE3FF), height: 1.35)),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Agora não')),
        FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Adicionar setups')),
      ],
    ),
  );
  if (adicionar == true && context.mounted) await escolherSetups(context, api, inicial: d);
  return false;
}


/// Na 1ª Batalha: convida para o tutorial curto da partida (gráfico que sobe, cada comando explicado). Só pergunta uma vez.
/// Devolve true quando abriu o tutorial (aí a busca por adversário não começa).
Future<bool> oferecerTutorial(BuildContext context, Api api) async {
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool('tutorial_trade') == true || !context.mounted) return false;
  await prefs.setBool('tutorial_trade', true);
  final fazer = await showDialog<bool>(
    context: context,
    barrierColor: const Color(0xE6030A1C),
    builder: (ctx) => AlertDialog(
      backgroundColor: const Color(0xFF14284F),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Color(0xFFFFC233), width: 1.5)),
      title: const Text('Sua primeira batalha!', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
      content: const Text('Antes, um treino rápido de 1 minuto: você aprende a comprar, usar stop, alvo e zerar. E o lucro do treino vai para o seu saldo do Trade!', style: TextStyle(color: Color(0xFFCFE3FF), height: 1.35)),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Pular')),
        FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Fazer o treino')),
      ],
    ),
  );
  if (fazer != true || !context.mounted) return false;
  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PartidaTela(api: api, corrida: 'rapida', corpoInicio: const {'corrida': 'rapida', 'tutorial': true})));
  return true;
}
