import 'package:flutter/material.dart';

import '../efeitos_home.dart';

/// A borda exclusiva de quem tem o Passe Premium da temporada. A marca "vip" vem do servidor junto do personagem.
const arteAroVip = 'assets/molduras/passe.webp';

/// Diâmetro do buraco em relação ao lado da arte.
const _buraco = .5174;

/// [x] = a imagem de avatar que o servidor manda ("pg:{...}") ou a configuração do personagem.
bool temVip(Object? x) => x is Map ? '${x['vip'] ?? ''}'.isNotEmpty : x is String && x.startsWith('pg:') && x.contains('"vip"');

/// Põe a borda em volta de [child], um rosto redondo. O rosto encolhe para [rosto] e a borda passa um pouco do lugar dele;
/// [furo] é quanto do rosto fica à mostra (menos de 1 esconde o aro comum que ele já tem). Sem o Premium, nada muda.
class AroVip extends StatelessWidget {
  const AroVip({super.key, required this.de, required this.child, this.rosto = .8, this.furo = .9});
  final Object? de;
  final Widget child;
  final double rosto, furo;

  @override
  Widget build(BuildContext context) => !temVip(de)
      ? child
      : Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          Transform.scale(scale: rosto, child: child),
          Positioned.fill(
            child: IgnorePointer(
              child: LayoutBuilder(builder: (_, c) {
                final lado = c.maxWidth * rosto * furo / _buraco;
                return OverflowBox(maxWidth: lado, maxHeight: lado, child: ArteVip(lado: lado));
              }),
            ),
          ),
        ]);
}

/// Só a borda, com a luz correndo pelo ouro e pelo cristal. Nas bem pequenas (listas) ela fica parada, para a rolagem não pesar.
class ArteVip extends StatefulWidget {
  const ArteVip({super.key, required this.lado});
  final double lado;

  @override
  State<ArteVip> createState() => _ArteVipState();
}

class _ArteVipState extends State<ArteVip> with SingleTickerProviderStateMixin {
  AnimationController? _c;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c == null && widget.lado >= 90 && Efeitos.ligados(context)) _c = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: widget.lado,
        child: Stack(fit: StackFit.expand, children: [
          Image.asset(arteAroVip, filterQuality: FilterQuality.medium, semanticLabel: 'Passe Premium'),
          if (_c != null) RepaintBoundary(child: LuzNaArte(arteAroVip, t: _c!)),
        ]),
      );
}

/// Tira de uma arte pronta os [pedacos] onde já vem desenhado o aro comum: quem tem o Premium mostra só a borda dele.
class SemAroComum extends StatelessWidget {
  const SemAroComum({super.key, required this.pedacos, required this.child});
  final List<Path> pedacos;
  final Widget child;

  @override
  Widget build(BuildContext context) => pedacos.isEmpty ? child : ClipPath(clipper: _Fora(pedacos), child: child);
}

class _Fora extends CustomClipper<Path> {
  _Fora(this.pedacos);
  final List<Path> pedacos;

  @override
  Path getClip(Size s) => pedacos.fold(Path()..addRect(Offset.zero & s), (p, x) => Path.combine(PathOperation.difference, p, x));

  @override
  bool shouldReclip(_Fora o) => true;
}
