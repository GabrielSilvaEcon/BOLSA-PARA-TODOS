import 'dart:async';

import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';

import 'cla/cla_troca.dart' show BotaoTroca;
import 'pecas_ouro.dart';
import 'perfil_pecas.dart' show rubik;
import 'vs.dart';
import 'toque.dart';

/// Nome dos dois modos do X1, como o servidor os chama.
const modosX1 = {'rapida': 'Partida Rápida', 'vivo': 'Ao Vivo'};

/// Escolhe o modo do desafio X1. Devolve 'rapida', 'vivo' ou nulo (desistiu).
Future<String?> escolherModoX1(BuildContext context) => janelaOuro<String>(context, (c, u) {
      Widget modo(String id, IconData icone, Color cor, String texto) => Semantics(
            button: true,
            child: Toque(
              key: Key('x1_$id'),
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(c).pop(id),
              child: PainelOuro(
                u: u,
                raio: 34,
                luz: true,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 40 * u, vertical: 34 * u),
                  child: Row(children: [
                    Icon(icone, size: 104 * u, color: cor),
                    SizedBox(width: 34 * u),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(modosX1[id]!, style: rubik(58 * u, p: FontWeight.w600)),
                        SizedBox(height: 6 * u),
                        Text(texto, style: rubik(42 * u, cor: cinzaLetra)),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
          );
      return [
        Text('DESAFIO X1', style: rubik(72 * u, p: FontWeight.w700, cor: ouroLetra)),
        SizedBox(height: 8 * u),
        Text('Escolha como vai ser a batalha', style: rubik(44 * u, cor: cinzaLetra)),
        SizedBox(height: 40 * u),
        modo('rapida', Icons.bolt_rounded, const Color(0xFFFFC949), 'Gráfico gravado, cerca de 2 minutos'),
        SizedBox(height: 28 * u),
        modo('vivo', Icons.sensors_rounded, const Color(0xFFFF6A66), 'Cripto de agora, 30 minutos'),
        SizedBox(height: 40 * u),
        BotaoOuro('CANCELAR', u: u, larg: 520, alt: 124, tam: 50, azul: true, aoTocar: () => Navigator.of(c).pop()),
      ];
    });

/// O desafio X1 no meio do bate-papo do clã, no mesmo cartão da troca de setups. No meu, dá para cancelar; no dos outros, para aceitar.
class CartaoDesafio extends StatelessWidget {
  const CartaoDesafio({super.key, required this.d, required this.nome, required this.foto, required this.u, required this.ocupado, required this.aoTocar});
  final Map<String, dynamic> d;
  final String nome;

  /// O rosto de quem desafiou, no tamanho pedido.
  final Widget Function(double tam) foto;
  final double u;
  final bool ocupado;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final meu = d['meu'] == true, vivo = d['corrida'] == 'vivo';
    return Container(
      key: Key('desafio_${d['id']}'),
      width: 783 * u,
      padding: EdgeInsets.all(28 * u),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30 * u),
        border: Border.all(color: const Color(0xFFC69846), width: 5 * u),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF20437D), Color(0xFF23407E)]),
        boxShadow: [BoxShadow(color: const Color(0x80060E1A), blurRadius: 12 * u, offset: Offset(0, 6 * u))],
      ),
      child: MediaQuery.withNoTextScaling(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(meu ? 'Seu desafio X1' : '$nome quer um X1', maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(39.5 * u, p: FontWeight.w500, cor: const Color(0xFFE9BC4D))),
          SizedBox(height: 18 * u),
          Container(
            height: 236 * u,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26 * u),
              border: Border.all(color: const Color(0xFF2C5A9F), width: 4 * u),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2A508E), Color(0xFF274A8A)]),
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              foto(156 * u),
              SizedBox(width: 24 * u),
              SimboloVs(largura: 236 * u),
              SizedBox(width: 24 * u),
              Container(
                width: 156 * u,
                height: 156 * u,
                alignment: Alignment.center,
                decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF1C3C7D), border: Border.all(color: const Color(0xFF72A1C7), width: 5 * u)),
                child: Text('?', style: rubik(96 * u, p: FontWeight.w600, cor: const Color(0xFF8DB9DC))),
              ),
            ]),
          ),
          SizedBox(height: 18 * u),
          FittedBox(fit: BoxFit.scaleDown, child: Row(children: [
            Icon(vivo ? Icons.sensors_rounded : Icons.bolt_rounded, size: 44 * u, color: vivo ? const Color(0xFFFF6A66) : const Color(0xFFFFC949)),
            SizedBox(width: 10 * u),
            Text('${modosX1[d['corrida']] ?? ''} · ', style: rubik(35 * u, p: FontWeight.w500)),
            _Resta(ate: d['ate'] as DateTime?, u: u),
          ])),
          SizedBox(height: 22 * u),
          SizedBox(width: 256 * u, height: 85 * u, child: BotaoTroca(meu ? 'CANCELAR' : 'ACEITAR', key: Key('desafiar_${d['id']}'), u: u, azul: meu, ocupado: ocupado, aoTocar: ocupado ? null : aoTocar)),
          if (meu)
            Padding(
              padding: EdgeInsets.only(top: 16 * u),
              child: Text('Fique com o jogo aberto: a batalha começa quando alguém aceitar.', textAlign: TextAlign.center, style: rubik(33 * u, cor: const Color(0xFFABBFD1))),
            ),
        ]),
      ),
    );
  }
}

/// Quanto falta para o desafio vencer, contando sozinho.
class _Resta extends StatefulWidget {
  const _Resta({required this.ate, required this.u});
  final DateTime? ate;
  final double u;
  @override
  State<_Resta> createState() => _RestaState();
}

class _RestaState extends State<_Resta> {
  late final Timer _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = (widget.ate?.difference(DateTime.now()).inSeconds ?? 0).clamp(0, 5999);
    return Text('${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}', style: rubik(35 * widget.u, cor: const Color(0xFFABBFD1)));
  }
}
