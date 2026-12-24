import 'efeitos_home.dart';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Pequenas animações reaproveitáveis do app. Todas respeitam "reduzir movimento" do sistema (mostram direto o estado final).

bool _parado(BuildContext c) => (MediaQuery.maybeOf(c)?.disableAnimations ?? false) || Efeitos.reduzidos.value;

/// Entra na tela subindo e aparecendo, com atraso pela [ordem] (cartões em sequência).
class Entrada extends StatelessWidget {
  const Entrada({super.key, required this.ordem, required this.child});
  final int ordem;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (_parado(context)) return child;
    final atraso = 0.12 * min(ordem, 6);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 520 + (atraso * 1000).round()),
      builder: (ctx, v, f) {
        final t = Curves.easeOutCubic.transform(((v * (1 + atraso) - atraso)).clamp(0.0, 1.0));
        return Opacity(opacity: t, child: Transform.translate(offset: Offset(0, 28 * (1 - t)), child: f));
      },
      child: child,
    );
  }
}

/// Vai de zero até [valor] quando aparece, e do valor antigo ao novo quando ele muda: números contando, barras enchendo, linhas se desenhando.
class Conta extends StatelessWidget {
  const Conta(this.valor, {super.key, required this.builder, this.tempo = const Duration(milliseconds: 900), this.doZero = true});

  /// false = já aparece com o valor certo e só se mexe quando ele muda.
  final bool doZero;
  final num valor;
  final Duration tempo;
  final Widget Function(double v) builder;

  @override
  Widget build(BuildContext context) => _parado(context)
      ? builder(valor.toDouble())
      : TweenAnimationBuilder<double>(tween: Tween(begin: doZero ? 0 : valor.toDouble(), end: valor.toDouble()), duration: tempo, curve: Curves.easeOutCubic, builder: (_, v, __) => builder(v));
}

/// Aparece crescendo com um quique (medalhas, escudos, avisos), depois de [atraso] ms.
class Salta extends StatelessWidget {
  const Salta({super.key, this.atraso = 0, required this.child});
  final int atraso;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (_parado(context)) return child;
    final total = 620 + atraso;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      child: child,
      builder: (_, v, f) {
        final k = ((v * total - atraso) / 620).clamp(0.0, 1.0);
        return Opacity(opacity: min(1, k * 4), child: Transform.scale(scale: .4 + .6 * Curves.easeOutBack.transform(k), child: f));
      },
    );
  }
}

/// Cresce e volta devagar, sem parar: o botão que está esperando o jogador.
class Respira extends StatefulWidget {
  const Respira({super.key, required this.child, this.ate = 1.06});
  final Widget child;
  final double ate;
  @override
  State<Respira> createState() => _RespiraState();
}

class _RespiraState extends State<Respira> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_parado(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(scale: Tween(begin: 1.0, end: widget.ate).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)), child: widget.child);
}

/// Afunda um pouco quando o dedo encosta e volta com mola ao soltar.
/// Responde no encostar (afunda e vibra), não na soltura: o retorno imediato é o que faz o toque parecer rápido.
class Pressionavel extends StatefulWidget {
  const Pressionavel({super.key, required this.child, required this.aoTocar, this.vibrar = true, this.brilho});
  final Widget child;

  /// Cor do brilho da borda enquanto o dedo está no botão (chanfrado, como os botões neon).
  final Color? brilho;
  final VoidCallback? aoTocar;
  final bool vibrar;

  @override
  State<Pressionavel> createState() => _PressionavelState();
}

class _PressionavelState extends State<Pressionavel> {
  bool _baixo = false;

  void _descer() {
    setState(() => _baixo = true);
    if (widget.vibrar && widget.aoTocar != null) {
      HapticFeedback.selectionClick(); // o som do toque vem do ToqueComSom (vale para todos os botões do app)
    }
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _descer(),
        onTapCancel: () => setState(() => _baixo = false),
        onTapUp: (_) => setState(() => _baixo = false),
        onTap: widget.aoTocar,
        child: AnimatedScale(
          scale: _baixo ? 0.95 : 1,
          duration: Duration(milliseconds: _baixo ? 90 : 260),
          curve: _baixo ? Curves.easeOut : Curves.elasticOut,
          child: widget.brilho == null
              ? widget.child
              : Stack(fit: StackFit.passthrough, children: [
                  widget.child,
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedOpacity(
                        opacity: _baixo ? 1 : 0,
                        duration: Duration(milliseconds: _baixo ? 60 : 320),
                        child: DecoratedBox(
                          decoration: ShapeDecoration(
                            shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: widget.brilho!, width: 2.5)),
                            shadows: [BoxShadow(color: widget.brilho!.withValues(alpha: 0.8), blurRadius: 16)],
                          ),
                        ),
                      ),
                    ),
                  ),
                ]),
        ),
      );
}

/// Reflexo de luz que atravessa o cartão de tempos em tempos (como um brilho passando no vidro).
class Reflexo extends StatefulWidget {
  const Reflexo({super.key, required this.child, this.raio = 18, this.intervalo = const Duration(milliseconds: 3800), this.atraso = Duration.zero});
  final Widget child;
  final double raio;
  final Duration intervalo;
  final Duration atraso;

  @override
  State<Reflexo> createState() => _ReflexoState();
}

class _ReflexoState extends State<Reflexo> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.intervalo);

  @override
  void initState() {
    super.initState();
    Future.delayed(widget.atraso, () {
      if (mounted) _c.repeat();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_parado(context)) return widget.child;
    return Stack(
      fit: StackFit.passthrough,                     // o filho recebe o mesmo tamanho que o Reflexo recebeu (não encolhe até o conteúdo)
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(widget.raio),
              child: AnimatedBuilder(
                animation: _c,
                builder: (ctx, _) {
                  // a faixa passa nos primeiros 30% do ciclo; no resto, descansa fora do cartão
                  final p = (_c.value / 0.3).clamp(0.0, 1.0);
                  final x = -1.6 + 3.2 * Curves.easeInOut.transform(p);
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment(x - 0.5, -1),
                        end: Alignment(x + 0.5, 1),
                        colors: const [Color(0x00FFFFFF), Color(0x40FFFFFF), Color(0x00FFFFFF)],
                        stops: const [0.35, 0.5, 0.65],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Moldura que pulsa (brilho que cresce e diminui) em volta do item escolhido.
class Pulso extends StatefulWidget {
  const Pulso({super.key, required this.cor, this.raio = 18, this.largura = 3});
  final Color cor;
  final double raio;
  final double largura;

  @override
  State<Pulso> createState() => _PulsoState();
}

class _PulsoState extends State<Pulso> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (ctx, _) {
          final t = _parado(context) ? 0.6 : Curves.easeInOut.transform(_c.value);
          return DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.raio),
              border: Border.all(color: widget.cor, width: widget.largura),
              boxShadow: [
                BoxShadow(color: widget.cor.withValues(alpha: 0.35 + 0.4 * t), blurRadius: 10 + 16 * t, spreadRadius: 1 + 2 * t),
              ],
            ),
          );
        },
      );
}

/// Bloco que pulsa no lugar do conteúdo enquanto ele chega.
/// Esperar vendo a forma do que vem parece mais rápido do que esperar vendo um giro no vazio.
class Esqueleto extends StatefulWidget {
  const Esqueleto({super.key, this.largura, this.altura = 14, this.raio = 8});
  final double? largura;
  final double altura;
  final double raio;

  @override
  State<Esqueleto> createState() => _EsqueletoState();
}

class _EsqueletoState extends State<Esqueleto> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (ctx, _) => Container(
          width: widget.largura,
          height: widget.altura,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.raio),
            color: Color.lerp(const Color(0x1F4B82D6), const Color(0x4D4B82D6), _parado(context) ? 0.5 : Curves.easeInOut.transform(_c.value)),
          ),
        ),
      );
}

/// Algumas fileiras de esqueleto no lugar de uma lista que ainda está chegando.
class EsqueletoLista extends StatelessWidget {
  const EsqueletoLista({super.key, this.linhas = 4, this.altura = 64, this.raio = 14, this.espaco = 10});
  final int linhas;
  final double altura;
  final double raio;
  final double espaco;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          for (var i = 0; i < linhas; i++) ...[
            if (i > 0) SizedBox(height: espaco),
            Esqueleto(altura: altura, raio: raio),
          ],
        ],
      );
}

/// Sobe e desce devagar (flutuando), para dar vida a artes paradas.
class Flutua extends StatefulWidget {
  const Flutua({super.key, required this.child, this.altura = 4, this.periodo = const Duration(milliseconds: 2600)});
  final Widget child;
  final double altura;
  final Duration periodo;

  @override
  State<Flutua> createState() => _FlutuaState();
}

class _FlutuaState extends State<Flutua> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.periodo)..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_parado(context)) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      builder: (ctx, f) => Transform.translate(offset: Offset(0, -widget.altura * Curves.easeInOut.transform(_c.value)), child: f),
      child: widget.child,
    );
  }
}
