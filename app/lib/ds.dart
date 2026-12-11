import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'animacoes.dart' show Pressionavel;

/// DESIGN SYSTEM do TickerHunters: as medidas, cores e componentes que todas as telas usam.
/// Uma mudança aqui vale para o app inteiro. Escala de espaço em múltiplos de 4.
class Ds {
  Ds._();

  // ---- espaço (múltiplos de 4)
  static const double e4 = 4, e8 = 8, e12 = 12, e16 = 16, e24 = 24, e32 = 32;

  /// margem lateral padrão de toda tela
  static const double margem = 16;

  // ---- raios de borda
  static const double raioP = 8, raioM = 12, raioCard = 16, raioPainel = 24, raioPilula = 999;

  // ---- contornos
  static const double contorno = 1.5, contornoForte = 2;

  // ---- alturas padrão
  static const double alturaRecurso = 32; // pílulas de XP, T$ e TC
  static const double alturaBotao = 56; // botão principal
  static const double alturaBotaoSec = 44; // botão secundário
  static const double botaoIcone = 44; // botão de ícone com arte (Perfil, Notícias, Mais)
  static const double icone = 24; // ícone dentro de pílula / botão

  // ---- cores da identidade
  static const azulNoite = Color(0xFF07112E);
  static const fundoPilula = Color(0xCC071233);
  static const bordaAzul = Color(0x663F8CFF);
  static const ciano = Color(0xFF2EE6FF);
  static const azul = Color(0xFF2F8BFF);
  static const roxo = Color(0xFF7A5CFF);
  static const dourado = Color(0xFFFFD76A);
  static const verde = Color(0xFF43F0A6);
  static const vermelho = Color(0xFFFF4D63);

  /// contorno escuro do texto sobre arte (estilo jogo)
  static const sombraTexto = [
    Shadow(color: azulNoite, offset: Offset(1.2, 1.2)),
    Shadow(color: azulNoite, offset: Offset(-1.2, 1.2)),
    Shadow(color: azulNoite, offset: Offset(1.2, -1.2)),
    Shadow(color: azulNoite, offset: Offset(-1.2, -1.2)),
    Shadow(color: Color(0x99000000), offset: Offset(0, 2.5), blurRadius: 2),
  ];

  // ---- tipografia (6 tamanhos)
  static const legenda = TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white);
  static const corpo = TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white);
  static const corpoForte = TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white);
  static const subtitulo = TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white);
  static const titulo = TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white);
  static const numero = TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white, shadows: sombraTexto);

  /// caixa padrão das pílulas e barras do topo
  static BoxDecoration caixa({double raio = raioP}) =>
      BoxDecoration(color: fundoPilula, borderRadius: BorderRadius.circular(raio), border: Border.all(color: bordaAzul, width: contorno));
}

/// A grade da tela inicial (e do portal, que usa a mesma posição da arena). Tudo sai da largura e da altura do aparelho,
/// sem pixels soltos: funciona igual em celular pequeno, grande e tablet.
class DsHome {
  DsHome._(this.w, this.h, this.topo);
  final double w, h, topo;

  static DsHome de(double w, double h, double topo) => DsHome._(w, h, topo);

  /// largura útil (o tablet não estica os botões além de 720)
  double get util => math.min(w - 2 * Ds.margem, 720);

  /// fileira de baixo: os três botões com a MESMA altura (Editar Setups, Procurar Adversário, Torneio)
  /// proporções das artes: 1,26 · 1,96 · 1,08 (largura/altura) + 2 espaços de 8
  double get alturaBaixo => ((util - 2 * Ds.e8) / (1.26 + 1.96 + 1.08)).clamp(64.0, 150.0);
  double get baseBaixo => h - Ds.e16; // borda de baixo da fileira (16 acima do menu fixo)
  double get topoBaixo => baseBaixo - alturaBaixo;

  /// atalhos laterais (Cenário, Carteira): todos do mesmo tamanho, numa coluna com 12 entre eles
  double get atalho => (w * 0.17).clamp(64.0, 120.0);

  /// cartão do jogador e botões do canto
  double get larguraCartao => util * 0.62;
  double get botaoCanto => math.min(Ds.botaoIcone, (util - larguraCartao - 2 * Ds.e4) / 3);

  /// altura do bloco do topo: pílulas (32) + 8 + linha do cartão
  double get alturaTopo => Ds.alturaRecurso + Ds.e8 + math.max(larguraCartao / 5.6, botaoCanto + Ds.e8);
  double get fimTopo => topo + Ds.e8 + alturaTopo;

  /// espaço livre para a arena, entre o topo e a fileira de baixo
  double get livreIni => fimTopo + Ds.e16;
  double get livreFim => topoBaixo - Ds.e16;
}

/// Pílula de recurso (XP, T$, TC): mesma altura, mesmo raio e mesma borda em todo o app.
class DsPilula extends StatelessWidget {
  const DsPilula({super.key, required this.child, this.aoTocar, this.padding = const EdgeInsets.symmetric(horizontal: Ds.e8)});
  final Widget child;
  final VoidCallback? aoTocar;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final caixa = Container(height: Ds.alturaRecurso, padding: padding, decoration: Ds.caixa(), child: child);
    return aoTocar == null ? caixa : GestureDetector(onTap: aoTocar, child: caixa);
  }
}

/// Barra de progresso padrão (XP, metas, missões).
class DsBarra extends StatelessWidget {
  const DsBarra({super.key, required this.valor, this.altura = 24, this.cores = const [Color(0xFF7FD3FF), Ds.azul], this.child});
  final double valor, altura;
  final List<Color> cores;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Container(
        height: altura,
        decoration: Ds.caixa(),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(Ds.raioP - 1),
          child: Stack(fit: StackFit.expand, children: [
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: valor.clamp(0.0, 1.0),
              child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cores))),
            ),
            if (child != null) child!,
          ]),
        ),
      );
}

/// Botão com arte (ícone quadrado ou atalho redondo): mesmo tamanho para a mesma função, efeito de apertar e selo de aviso.
class DsBotaoArte extends StatelessWidget {
  const DsBotaoArte({super.key, required this.arte, required this.rotulo, required this.aoTocar, required this.tamanho, this.aviso = 0, this.largura});
  final String arte, rotulo;
  final VoidCallback aoTocar;
  final double tamanho;
  final double? largura;
  final int aviso;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: rotulo,
        child: Pressionavel(
          aoTocar: aoTocar,
          child: Stack(clipBehavior: Clip.none, children: [
            Image.asset(arte, width: largura ?? tamanho, height: tamanho, fit: BoxFit.contain),
            if (aviso > 0) Positioned(top: -Ds.e4, right: -Ds.e4, child: DsEtiqueta.aviso(aviso)),
          ]),
        ),
      );
}

/// Etiqueta / identificador (contador de avisos, rótulos curtos).
class DsEtiqueta extends StatelessWidget {
  const DsEtiqueta({super.key, required this.texto, this.cor = Ds.vermelho});
  final String texto;
  final Color cor;

  factory DsEtiqueta.aviso(int n) => DsEtiqueta(texto: n > 9 ? '9+' : '$n');

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 18),
        height: 18,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: Ds.e4),
        decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(Ds.raioPilula), border: Border.all(color: Colors.white, width: Ds.contorno)),
        child: Text(texto, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white)),
      );
}

/// Card padrão: raio 16, borda luminosa, espaço interno 16.
class DsCard extends StatelessWidget {
  const DsCard({super.key, required this.child, this.cor = Ds.bordaAzul, this.padding = const EdgeInsets.all(Ds.e16), this.aoTocar});
  final Widget child;
  final Color cor;
  final EdgeInsets padding;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) {
    final c = Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF16245E), Color(0xFF0B1440)]),
        borderRadius: BorderRadius.circular(Ds.raioCard),
        border: Border.all(color: cor, width: Ds.contorno),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 8, offset: Offset(0, 4))],
      ),
      child: child,
    );
    return aoTocar == null ? c : Pressionavel(aoTocar: aoTocar!, child: c);
  }
}

/// Painel (bloco maior, como diálogos e folhas): raio 24, espaço interno 24.
class DsPainel extends StatelessWidget {
  const DsPainel({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(Ds.e24),
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A2A6C), Color(0xFF0A1238)]),
          borderRadius: BorderRadius.circular(Ds.raioPainel),
          border: Border.all(color: const Color(0x995FA8FF), width: Ds.contornoForte),
        ),
        child: child,
      );
}

/// Botão principal (3D, dourado) e secundário (azul, discreto): mesma construção em todo o app.
class DsBotao extends StatelessWidget {
  const DsBotao({super.key, required this.texto, required this.aoTocar, this.principal = true, this.icone});
  const DsBotao.secundario({super.key, required this.texto, required this.aoTocar, this.icone}) : principal = false;
  final String texto;
  final VoidCallback? aoTocar;
  final bool principal;
  final IconData? icone;

  @override
  Widget build(BuildContext context) {
    final cores = principal ? const [Color(0xFFFFE27A), Color(0xFFFFB627)] : const [Color(0xFF3E7BFF), Color(0xFF1F4FC8)];
    final base = principal ? const Color(0xFFB46A00) : const Color(0xFF12307E);
    final ativo = aoTocar != null;
    final corpo = Opacity(
      opacity: ativo ? 1 : 0.5,
      child: Container(
        height: principal ? Ds.alturaBotao : Ds.alturaBotaoSec,
        padding: const EdgeInsets.symmetric(horizontal: Ds.e16),
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cores),
          borderRadius: BorderRadius.circular(Ds.raioM),
          border: Border(bottom: BorderSide(color: base, width: 4)),
          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 6, offset: Offset(0, 3))],
        ),
        alignment: Alignment.center,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icone != null) ...[Icon(icone, size: Ds.icone, color: Colors.white), const SizedBox(width: Ds.e8)],
          Flexible(child: Text(texto, maxLines: 1, overflow: TextOverflow.ellipsis, style: (principal ? Ds.subtitulo : Ds.corpoForte).copyWith(shadows: Ds.sombraTexto))),
        ]),
      ),
    );
    return ativo ? Pressionavel(aoTocar: aoTocar!, child: corpo) : corpo;
  }
}
