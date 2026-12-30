import 'package:flutter/material.dart';

/// Os 24 tipos de notificação, na ordem da cartela de ícones (assets/notif/<tipo>.webp).
const tiposDeIcone = [
  'variacao_preco', 'lucro', 'queda', 'alvo', 'stop', 'relatorio',
  'amizade', 'mensagem', 'amigo_online', 'convite_cla', 'cla', 'batalha_cla',
  'ranking', 'conquista', 'partida_encontrada', 'partida_iniciada', 'partida_finalizada', 'temporada',
  'aprender', 'dica', 'sistema', 'alerta', 'recompensa', 'missao',
];

String caminhoIconeNotif(String tipo) => 'assets/notif/${tiposDeIcone.contains(tipo) ? tipo : 'sistema'}.webp';

/// O texto em minúsculas e sem acento, para comparar e ordenar.
String semAcento(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[áàâãä]'), 'a')
    .replaceAll(RegExp('[éèêë]'), 'e')
    .replaceAll(RegExp('[íìîï]'), 'i')
    .replaceAll(RegExp('[óòôõö]'), 'o')
    .replaceAll(RegExp('[úùûü]'), 'u')
    .replaceAll('ç', 'c')
    .replaceAll('ñ', 'n');

/// Tipo (ícone) de uma notificação, pelo título: o servidor ainda não manda o tipo. Sem pista, importância alta vira alerta e o resto, sistema.
/// A ordem importa: o que é mais específico vem antes ("partida finalizada" antes de "partida", "guerra de clas" antes de "cla").
String tipoDeNotificacao({String? titulo, String? importancia}) {
  final t = ' ${semAcento(titulo ?? '').replaceAll(RegExp('[^a-z0-9]+'), ' ')} ';    // palavras separadas por espaço: " cla " não casa dentro de "esclarecimento"
  const regras = <(String, List<String>)>[
    ('batalha_cla', [' guerra ', ' guerra de clas ', ' batalha de cla ', ' batalha de clas ']),
    ('convite_cla', [' convite para um cla ', ' convite para cla ', ' convidou voce para ']),
    ('cla', [' aviso do lider ', ' cla ', ' clas ']),
    ('amigo_online', ['amigo online', 'entrou no jogo']),
    ('amizade', ['amizade', 'amigo']),
    ('mensagem', ['mensagem']),
    ('partida_encontrada', ['partida encontrada', 'oponente', ' desafiou voce ']),
    ('partida_iniciada', ['partida iniciada', 'partida comecou']),
    ('partida_finalizada', ['partida finalizada', 'resultado da partida']),
    ('ranking', ['ranking']),
    ('conquista', ['conquista']),
    ('missao', ['missao', 'objetivo']),
    ('recompensa', ['recompensa', 'premio', 'bonus']),
    ('temporada', ['temporada']),
    ('aprender', ['aula', 'aprender']),
    ('dica', ['dica']),
    ('alvo', [' alvo ', ' na sua resistencia ', ' no seu suporte ']),
    ('stop', [' stop ']),
    ('relatorio', ['relatorio']),
    ('lucro', ['lucro', 'retorno']),
    ('queda', ['queda']),
    ('variacao_preco', ['variacao', 'em alta', 'em baixa']),
    ('alerta', ['volatilidade', 'concentracao', 'atencao']),
    ('sistema', ['manutencao', 'atualizacao', 'sistema']),
  ];
  for (final (tipo, chaves) in regras) {
    if (chaves.any(t.contains)) return tipo;
  }
  return importancia == 'alta' ? 'alerta' : 'sistema';
}

/// Ícone hexagonal do tipo da notificação; se o arquivo faltar, cai num ícone simples.
class IconeNotif extends StatelessWidget {
  const IconeNotif(this.tipo, {super.key, this.tamanho = 44});
  final String tipo;
  final double tamanho;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: tamanho,
        height: tamanho,
        child: Image.asset(caminhoIconeNotif(tipo), width: tamanho, height: tamanho, fit: BoxFit.contain, errorBuilder: (_, __, ___) => Icon(Icons.notifications_rounded, size: tamanho * .7)),
      );
}
