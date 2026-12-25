import 'dart:math';

import 'package:flutter/material.dart' hide Text;

import 'idioma/pecas.dart';

import 'api.dart';
import 'aprender_pecas.dart';
import 'grafico_didatico.dart';
import 'idioma/idioma.dart' show limparLicao, traduzirBloco;

/// Um pedaço da aula: com título vira cartão; sem título, parágrafo solto.
class BlocoAula {
  BlocoAula(this.titulo, this.texto);
  final String? titulo;
  String texto;

  /// Verde para o que é bom, vermelho para o que pede cuidado, dourado para a prática; azul no resto.
  Color get cor {
    final t = (titulo ?? '').toLowerCase();
    if (pratica) return ouroTexto;
    if (RegExp('resist|risco|cuidado|aten|alerta|baixa|golpe|limita|erro|perigo|evite|desvantage|contra|perda|n[aã]o ').hasMatch(t)) return vermelhoTexto;
    if (RegExp('suporte|alta|retorno|vantage|ganho|como se proteger|o que fazer|a favor|lucro').hasMatch(t)) return verdeTexto;
    return const Color(0xFF5B8DEF);
  }

  bool get pratica => RegExp('^(na prática|em uma frase|exemplo|um exemplo|dica)', caseSensitive: false).hasMatch(titulo ?? '');
}

/// Separa o texto da aula ("**Título:** texto", "- item", parágrafos) nos cartões da tela.
List<BlocoAula> blocosDaAula(String texto) {
  final out = <BlocoAula>[];
  texto = '${limparLicao(texto)}'; // os títulos em português escolhem as cores; cada pedaço é traduzido na hora de mostrar
  var novo = true; // linha em branco: o próximo texto começa outro bloco
  for (final linha in texto.split('\n')) {
    final l = linha.trim();
    if (l.isEmpty) {
      novo = true;
      continue;
    }
    if (l.startsWith('#')) {
      out.add(BlocoAula(l.replaceFirst(RegExp(r'^#+\s*'), ''), ''));
      novo = false;
      continue;
    }
    for (final parte in l.split(RegExp(r'(?<=[.!?;]) (?=\*\*[^*]{2,60}[:?]\*\*)'))) {
      final m = RegExp(r'^(?:[-*] )?\*\*([^*]{2,60}?)(:|\?)\*\*\s*(.*)$').firstMatch(parte) ?? RegExp(r'^(?:[-*] )?\*\*([^*]{2,60})\*\*(:)\s*(.*)$').firstMatch(parte);
      if (m != null) {
        final corpo = m[3]!;
        out.add(BlocoAula('${m[1]}${m[2] == '?' ? '?' : ''}', corpo.isEmpty ? '' : '${corpo[0].toUpperCase()}${corpo.substring(1)}'));
      } else {
        final item = parte.startsWith('- ') || parte.startsWith('* ');
        final t = item ? '•  ${parte.substring(2)}' : parte;
        final junta = out.isNotEmpty && (!novo || (out.last.titulo != null && out.last.texto.isEmpty));
        junta ? out.last.texto += '${out.last.texto.isEmpty ? '' : '\n'}$t' : out.add(BlocoAula(null, t));
      }
      novo = false;
    }
  }
  return out;
}

/// Texto da aula, em cartões, com o gráfico em cima e o botão que começa a lição.
class AulaTela extends StatefulWidget {
  const AulaTela({super.key, required this.api, required this.aula, this.aoComecar});
  final Api api;
  final String aula;
  final VoidCallback? aoComecar; // sem isto, a aula é só leitura

  @override
  State<AulaTela> createState() => _AulaTelaState();
}

class _AulaTelaState extends State<AulaTela> {
  Map<String, dynamic>? _d;
  String? _erro;

  @override
  void initState() {
    super.initState();
    widget.api.get('/aprender/aula/${widget.aula}').then((r) {
      if (mounted) setState(() => _d = r);
    }).catchError((e) {
      if (mounted) setState(() => _erro = '$e');
    });
  }

  // traduz o parágrafo inteiro e só depois separa o que vai em negrito
  Widget _rico(String t, double tam, [Color cor = const Color(0xFFE8EEF9)]) => TextoLivre.rich(
        TextSpan(children: [for (final (i, p) in traduzirBloco(t).split('**').indexed) TextSpan(text: p, style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w700, color: Colors.white) : null)]),
        style: textoAprender(tam, cor, FontWeight.w400).copyWith(height: 1.2),
      );

  Widget _bloco(double u, BlocoAula b) {
    if (b.titulo == null) return Padding(padding: EdgeInsets.symmetric(horizontal: 8 * u), child: _rico(b.texto, 45 * u, const Color(0xFFD5E0F4)));
    final titulo = TextoLivre(traduzirBloco(b.titulo!), style: textoAprender(50 * u, b.cor));
    if (b.pratica) {
      return CartaoOuro(
        u: u,
        linha: false,
        brilho: true,
        child: Padding(
          padding: EdgeInsets.fromLTRB(42 * u, 30 * u, 40 * u, 34 * u),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Image.asset('${pecas}ic_lampada.webp', height: 64 * u), SizedBox(width: 20 * u), Expanded(child: titulo)]),
            if (b.texto.isNotEmpty) ...[SizedBox(height: 6 * u), _rico(b.texto, 42.5 * u)],
          ]),
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(28 * u), color: const Color(0xFF15223D), border: Border.all(color: const Color(0xFF273F6E), width: 5 * u)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26 * u),
        child: DecoratedBox(
          decoration: BoxDecoration(border: Border(left: BorderSide(color: b.cor, width: 17 * u))),
          child: Padding(
            padding: EdgeInsets.fromLTRB(47 * u, 28 * u, 26 * u, 32 * u),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [titulo, if (b.texto.isNotEmpty) ...[SizedBox(height: 8 * u), _rico(b.texto, 42.5 * u)]]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final z = MediaQuery.sizeOf(context);
    final u = min(z.width / 1125, 0.6);
    final titulo = '${d?['titulo'] ?? ''}';
    return Scaffold(
      backgroundColor: const Color(0xFF0C1124),
      body: Column(children: [
        TopoLeitura(
          u: u,
          titulo: 'AULA',
          direita: d?['min'] == null
              ? null
              : Container(
                  height: 74 * u,
                  padding: EdgeInsets.symmetric(horizontal: 24 * u),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(40 * u), color: const Color(0xFF13203A), border: Border.all(color: const Color(0xFF2B4270), width: 4 * u)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.schedule_rounded, color: ouroTexto, size: 46 * u),
                    SizedBox(width: 12 * u),
                    Text('${d!['min']} min', style: textoAprender(36 * u, Colors.white, FontWeight.w500)),
                  ]),
                ),
        ),
        Expanded(
          child: d == null
              ? Center(child: _erro == null ? const CircularProgressIndicator() : Padding(padding: EdgeInsets.all(70 * u), child: Text(_erro!, textAlign: TextAlign.center, style: textoAprender(46 * u, Colors.white))))
              : CustomPaint(
                  painter: _Ceu(u),
                  child: ListView(
                    padding: EdgeInsets.symmetric(vertical: 66 * u, horizontal: (z.width - 905 * u) / 2),
                    children: [
                      Text(titulo, textAlign: TextAlign.center, style: textoAprender((titulo.length > 24 ? 64 : 84) * u, Colors.white)),
                      SizedBox(height: 46 * u),
                      for (final g in ((d['graficos'] as List?) ?? const []).whereType<Map>()) Padding(padding: EdgeInsets.only(bottom: 46 * u), child: GraficoDidatico(u: u, spec: g.cast<String, dynamic>(), altura: 400 * u)),
                      for (final b in blocosDaAula('${d['texto'] ?? ''}')) Padding(padding: EdgeInsets.only(bottom: 38 * u), child: _bloco(u, b)),
                    ],
                  ),
                ),
        ),
        if (d != null && widget.aoComecar != null) ...[
          SizedBox(height: 16 * u),
          BotaoLicao(u: u, texto: 'COMEÇAR LIÇÃO', aoTocar: widget.aoComecar),
          SizedBox(height: max(100 * u, MediaQuery.paddingOf(context).bottom + 26 * u)),
        ],
      ]),
    );
  }
}

/// Estrelas discretas atrás da aula.
class _Ceu extends CustomPainter {
  const _Ceu(this.u);
  final double u;

  @override
  void paint(Canvas c, Size z) {
    for (final (x, y, r) in const [(0.255, 50.0, 11.0), (0.918, 97.0, 23.0), (0.068, 170.0, 16.0), (0.938, 284.0, 13.0), (0.066, 522.0, 12.0), (0.955, 900.0, 11.0), (0.05, 1180.0, 14.0)]) {
      PintorEstrelas.estrela(c, Offset(x * z.width, y * u), r * u, const Color(0xFF33496F));
    }
  }

  @override
  bool shouldRepaint(_Ceu o) => o.u != u;
}
