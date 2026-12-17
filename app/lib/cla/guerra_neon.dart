import 'package:flutter/material.dart';

import '../main.dart' show FundoApp;
import 'cla_inicio.dart' show BrasaoClan;
import 'cla_tema.dart';

/// Visual neon azul das telas da Guerra de Clãs.
class GCor {
  static const azul = Color(0xFF3FA2FF);
  static const ouro = Color(0xFFFFC83D);
  static const verde = Color(0xFF2ED36B);
  static const vermelho = Color(0xFFFF4D5E);
  static const roxo = Color(0xFFB04DFF);
}

ShapeDecoration gNeon({Color borda = GCor.azul, List<Color>? cores, double brilho = .45, double raio = 12}) => ShapeDecoration(
      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cores ?? const [Color(0xF0132A5E), Color(0xF00A1838)]),
      shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(raio), side: BorderSide(color: borda, width: 1.6)),
      shadows: [BoxShadow(color: borda.withValues(alpha: brilho), blurRadius: 12)],
    );

/// Tela-base: fundo do app, botão voltar chanfrado e placa do título.
class GuerraTela extends StatelessWidget {
  const GuerraTela({super.key, required this.titulo, required this.child});
  final String titulo;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClaTema(
        child: FundoApp(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              automaticallyImplyLeading: false,
              toolbarHeight: 62,
              titleSpacing: 10,
              title: Row(children: [
                Container(width: 52, height: 44, decoration: gNeon(), child: const BackButton(color: Colors.white)),
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    alignment: Alignment.centerLeft,
                    decoration: gNeon(),
                    child: FittedBox(fit: BoxFit.scaleDown, child: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 19, color: Colors.white))),
                  ),
                ),
              ]),
            ),
            body: SafeArea(child: child),
          ),
        ),
      );
}

class GuerraPainel extends StatelessWidget {
  const GuerraPainel({super.key, required this.child, this.destaque = false, this.borda, this.padding = const EdgeInsets.all(14), this.aoTocar});
  final Widget child;
  final bool destaque;
  final Color? borda;
  final EdgeInsets padding;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) {
    final c = Container(width: double.infinity, padding: padding, decoration: gNeon(borda: borda ?? (destaque ? GCor.ouro : GCor.azul)), child: DefaultTextStyle.merge(style: const TextStyle(color: Colors.white), child: child));
    return aoTocar == null ? c : GestureDetector(onTap: aoTocar, child: c);
  }
}

/// Botão grande chanfrado com ícone, texto central e ».
class GuerraBotao extends StatelessWidget {
  const GuerraBotao(this.texto, {super.key, required this.aoPressionar, this.icone, this.cor = GCor.ouro, this.ocupado = false});
  final String texto;
  final VoidCallback? aoPressionar;
  final IconData? icone;
  final Color cor;
  final bool ocupado;

  @override
  Widget build(BuildContext context) {
    final off = aoPressionar == null || ocupado;
    final escuro = cor == GCor.ouro;
    final fg = escuro ? const Color(0xFF2A1C00) : Colors.white;
    final topo = Color.lerp(cor, Colors.white, .35)!;
    final fundo = Color.lerp(cor, Colors.black, .3)!;
    return Opacity(
      opacity: off && !ocupado ? .5 : 1,
      child: GestureDetector(
        onTap: off ? null : aoPressionar,
        child: Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: gNeon(borda: topo, cores: [topo, cor, fundo], brilho: .55),
          child: ocupado
              ? Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: fg)))
              : Row(children: [
                  if (icone != null) Icon(icone, color: fg, size: 28) else const SizedBox(width: 28),
                  const SizedBox(width: 8),
                  Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text(texto, style: TextStyle(color: fg, fontWeight: FontWeight.w900, fontSize: 18))))),
                  Text('»', style: TextStyle(fontFamily: 'Baloo2', color: fg, fontWeight: FontWeight.w900, fontSize: 28, height: 1)),
                ]),
        ),
      ),
    );
  }
}

/// Estandarte do clã (azul = meu, vermelho = adversário).
class GuerraEstandarte extends StatelessWidget {
  const GuerraEstandarte({super.key, required this.cor, this.brasao, this.tamanho = 96});
  final Color cor;
  final String? brasao;
  final double tamanho;

  @override
  Widget build(BuildContext context) => Container(
        width: tamanho,
        height: tamanho * 1.15,
        decoration: ShapeDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(cor, Colors.white, .15)!, Color.lerp(cor, Colors.black, .45)!]),
          shape: BeveledRectangleBorder(borderRadius: BorderRadius.only(bottomLeft: Radius.circular(tamanho / 2), bottomRight: Radius.circular(tamanho / 2)), side: const BorderSide(color: GCor.ouro, width: 2)),
          shadows: [BoxShadow(color: cor.withValues(alpha: .6), blurRadius: 18)],
        ),
        alignment: const Alignment(0, -.25),
        child: BrasaoClan(brasao: brasao ?? 'escudo', tamanho: tamanho * .55),
      );
}

class GuerraVs extends StatelessWidget {
  const GuerraVs({super.key, this.tamanho = 34});
  final double tamanho;
  @override
  Widget build(BuildContext context) => ShaderMask(
        shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF1A8), GCor.ouro, Color(0xFFE07B00)]).createShader(r),
        child: Text('VS', style: TextStyle(color: Colors.white, fontSize: tamanho, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, shadows: const [Shadow(color: Color(0xFFFF8A00), blurRadius: 14)])),
      );
}

/// Caixa de placar com coroa.
class GuerraPlacar extends StatelessWidget {
  const GuerraPlacar({super.key, required this.valor, required this.cor});
  final String valor;
  final Color cor;
  @override
  Widget build(BuildContext context) => Container(
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: gNeon(borda: cor, cores: [Color.lerp(cor, Colors.black, .45)!, Color.lerp(cor, Colors.black, .75)!]),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.workspace_premium_rounded, color: GCor.ouro, size: 24),
          const SizedBox(width: 6),
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(valor, style: const TextStyle(fontFamily: 'Baloo2', color: Colors.white, fontWeight: FontWeight.w900, fontSize: 24)))),
        ]),
      );
}
