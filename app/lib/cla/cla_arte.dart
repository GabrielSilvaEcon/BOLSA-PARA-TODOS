import 'package:flutter/material.dart';

import 'cla_tema.dart';

/// Brasões de padrões de gráfico: id -> (nome, cor do pano da bandeira). Todos conferidos com a definição do padrão.
const brasoesPadroes = <String, (String, Color)>{
  'martelo': ('Martelo', Color(0xFF1B3346)),
  'engolfo_alta': ('Engolfo de Alta', Color(0xFF23406B)),
  'estrela_manha': ('Estrela da Manhã', Color(0xFF452463)),
  'piao': ('Pião', Color(0xFF6E2039)),
  'tres_soldados': ('Três Soldados', Color(0xFF1C3650)),
  'tres_corvos': ('Três Corvos', Color(0xFF1D2C49)),
  'estrela_cadente': ('Estrela Cadente', Color(0xFF0F6478)),
  'engolfo_baixa': ('Engolfo de Baixa', Color(0xFF44235C)),
  'estrela_noite': ('Estrela da Noite', Color(0xFF1C4290)),
  'harami': ('Harami', Color(0xFF3B3E44)),
  'perfuracao': ('Perfuração', Color(0xFF55301A)),
  'marubozu': ('Marubozu', Color(0xFF1B3146)),
  'oco': ('Ombro-Cabeça-Ombro', Color(0xFF98201F)),
  'oco_invertido': ('Ombro-Cabeça-Ombro Invertido', Color(0xFF1D439A)),
  'fundo_duplo': ('Fundo Duplo', Color(0xFF1D5C34)),
  'topo_duplo': ('Topo Duplo', Color(0xFF9A2022)),
  'triangulo_asc': ('Triângulo Ascendente', Color(0xFF0F6877)),
  'triangulo_sim': ('Triângulo Simétrico', Color(0xFF442560)),
  'bandeira_alta': ('Bandeira de Alta', Color(0xFF1C5230)),
  'canal_alta': ('Canal de Alta', Color(0xFF0F6877)),
  'suporte_resist': ('Suporte e Resistência', Color(0xFF213C6C)),
  'xicara': ('Xícara com Alça', Color(0xFF1C4794)),
  'medias': ('Cruzamento de Médias', Color(0xFF1A2F42)),
  'elliott': ('Ondas de Elliott', Color(0xFF6D223B)),
};

/// Brasões de símbolos, na mesma coleção.
const brasoesSimbolos = <String, (String, Color)>{
  'grafico': ('Gráfico em Alta', Color(0xFF1A6A3A)),
  'raio': ('Raio', Color(0xFF1A4FA6)),
  'diamante': ('Diamante', Color(0xFF1E3767)),
  'foguete': ('Foguete', Color(0xFFB24D13)),
  'espadas': ('Espadas', Color(0xFF9C2122)),
  'torre': ('Torre', Color(0xFF1B3047)),
  'alvo': ('Alvo', Color(0xFF0F6974)),
  'montanha': ('Montanha', Color(0xFF45295F)),
};

/// Os oferecidos na criação e na edição do clã.
final brasoes = [...brasoesPadroes.keys, ...brasoesSimbolos.keys];

/// Primeira coleção com arte: não é mais oferecida, mas o clã que já usa um deles continua com ele até trocar.
const brasoesDaPrimeiraColecao = ['coroa', 'lobo', 'touro', 'aguia', 'leao', 'dragao', 'aguia_azul', 'caveira'];

String nomeBrasao(String id) => (brasoesPadroes[id] ?? brasoesSimbolos[id])?.$1 ?? 'Atual';

/// Brasões de clãs criados antes da arte: continuam válidos, mas aparecem com o desenho de ícone.
const brasoesAntigos = ['escudo', 'espada'];

/// Arquivo da arte do brasão, ou `null` quando o id não tem arte (antigo, vazio ou desconhecido).
String? caminhoBrasao(String? id) => id != null && (brasoes.contains(id) || brasoesDaPrimeiraColecao.contains(id)) ? 'assets/cla/brasao_$id.webp' : null;

IconData _icone(String? b) => switch (b) {
      'espada' => Icons.gavel_rounded,
      'coroa' => Icons.workspace_premium_rounded,
      'lobo' => Icons.pets_rounded,
      'dragao' => Icons.local_fire_department_rounded,
      _ => Icons.shield_rounded,
    };

/// Brasão do clã: a arte quando existe; senão (ou se o arquivo falhar) o círculo roxo com ícone.
class BrasaoClan extends StatelessWidget {
  const BrasaoClan({super.key, required this.brasao, this.tamanho = 48});
  final String? brasao;
  final double tamanho;

  Widget _reserva() => Container(
        width: tamanho,
        height: tamanho,
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: const LinearGradient(colors: [ClaCores.roxo, Color(0xFF3A1F9E)]), border: Border.all(color: ClaCores.ouro, width: 2)),
        child: Icon(_icone(brasao), color: ClaCores.ouroClaro, size: tamanho * .55),
      );

  @override
  Widget build(BuildContext context) {
    final arte = caminhoBrasao(brasao);
    if (arte == null) return _reserva();
    return SizedBox(
      width: tamanho,
      height: tamanho * 1.25,
      child: Image.asset(arte, fit: BoxFit.contain, errorBuilder: (_, __, ___) => Center(child: _reserva())),
    );
  }
}
