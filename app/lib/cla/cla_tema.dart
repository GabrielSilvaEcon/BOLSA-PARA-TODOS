import 'package:flutter/material.dart';

/// Identidade visual dos Clãs: azul neon com detalhes dourados (referências 6450–6455). O mascote (urso) aparece com moderação (só em estados vazios e na vitória).
class ClaCores {
  static const fundo = Color(0xFF071433);
  static const painel = Color(0xFF0D1E4A);
  static const painel2 = Color(0xFF12285E);
  static const borda = Color(0xFF2E7CF0);
  static const neon = Color(0xFF3FA2FF);
  static const roxo = Color(0xFF7C4DFF);
  static const roxoSuave = Color(0xFFB39DFF);
  static const ouro = Color(0xFFD9B04A);
  static const ouroClaro = Color(0xFFF1D98B);
  static const texto = Color(0xFFEDE9FF);
  static const texto2 = Color(0xFFA9C4EE);
  static const verde = Color(0xFF3DDC97);
  static const vermelho = Color(0xFFFF6B7A);
}

/// Dinheiro do servidor vem em CENTAVOS de T$; só aqui vira texto (a conta é sempre do servidor).
String tcentavos(num? c, {bool sinal = false}) {
  final v = (c ?? 0) / 100;
  final neg = v < 0;
  final partes = v.abs().toStringAsFixed(2).split('.');
  final inteiro = partes[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '.');
  final s = 'T\$ $inteiro,${partes[1]}';
  return neg ? '−$s' : (sinal && v > 0 ? '+$s' : s);
}

String tpontos(num? v) => (v ?? 0).toStringAsFixed((v ?? 0) % 1 == 0 ? 0 : 1);

/// "2026-03-14T03:00:00.000Z" → "14/03 00:00" (horário de Brasília).
String dataBr(String? iso) {
  if (iso == null || iso.length < 16) return '—';
  final d = DateTime.tryParse(iso);
  if (d == null) return '—';
  final b = d.toUtc().subtract(const Duration(hours: 3));
  String dois(int n) => n.toString().padLeft(2, '0');
  return '${dois(b.day)}/${dois(b.month)} ${dois(b.hour)}:${dois(b.minute)}';
}

/// Capas do clã (identificadas por id no servidor; o app só sabe desenhar o gradiente).
const capasCla = {
  'roxo': [Color(0xFF3A1F9E), Color(0xFF7C4DFF)],
  'noite': [Color(0xFF0D0A1A), Color(0xFF2A2060)],
  'ouro': [Color(0xFF6B4E00), Color(0xFFD9B04A)],
  'floresta': [Color(0xFF0E3B2E), Color(0xFF2E8B6B)],
  'oceano': [Color(0xFF0B2A55), Color(0xFF3B7BFF)],
};

BoxDecoration capaDecoracao(String? id) => BoxDecoration(
      borderRadius: BorderRadius.circular(14),
      gradient: LinearGradient(colors: capasCla[id] ?? capasCla['noite']!, begin: Alignment.topLeft, end: Alignment.bottomRight),
    );

const cargosNome = {'lider': 'Líder', 'oficial': 'Oficial', 'veterano': 'Veterano', 'membro': 'Membro'};

/// Envolve a tela com o tema roxo e dourado (só nos Clãs: o resto do app mantém o seu).
class ClaTema extends StatelessWidget {
  const ClaTema({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    return Theme(
      data: base.copyWith(
        scaffoldBackgroundColor: ClaCores.fundo,
        colorScheme: base.colorScheme.copyWith(primary: ClaCores.roxo, secondary: ClaCores.ouro, surface: ClaCores.painel, onSurface: ClaCores.texto),
        appBarTheme: const AppBarTheme(backgroundColor: ClaCores.fundo, foregroundColor: ClaCores.texto, elevation: 0, centerTitle: false),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: ClaCores.painel,
          labelStyle: const TextStyle(color: ClaCores.texto2),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: ClaCores.borda)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: ClaCores.ouro)),
        ),
        dividerColor: ClaCores.borda,
      ),
      child: child,
    );
  }
}

/// Tela-base dos Clãs: tema, título e corpo com rolagem opcional.
class ClaTela extends StatelessWidget {
  const ClaTela({super.key, required this.titulo, required this.child, this.acoes, this.arteTopo});
  final String titulo;
  final Widget child;
  final List<Widget>? acoes;

  /// Arte (assets/cla/<nome>.webp) atrás do título, à direita, esmaecendo para o fundo (castelo da Reserva).
  final String? arteTopo;

  @override
  Widget build(BuildContext context) => ClaTema(
        child: Scaffold(
          appBar: AppBar(
            title: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            actions: acoes,
            flexibleSpace: arteTopo == null
                ? null
                : Align(
                    alignment: Alignment.centerRight,
                    child: SizedBox(
                      width: 300,
                      child: Stack(fit: StackFit.expand, children: [
                        Image.asset('assets/cla/$arteTopo.webp', fit: BoxFit.cover, alignment: Alignment.centerRight, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                        const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [ClaCores.fundo, Color(0x00071433)], stops: [0, .7], begin: Alignment.centerLeft, end: Alignment.centerRight))),
                      ]),
                    ),
                  ),
          ),
          body: DecoratedBox(
            decoration: const BoxDecoration(
              color: ClaCores.fundo,
              image: DecorationImage(image: AssetImage('assets/home2/fundo_touro_urso.webp'), fit: BoxFit.cover, colorFilter: ColorFilter.mode(Color(0x99061030), BlendMode.srcOver)),
            ),
            child: Material(type: MaterialType.transparency, child: SafeArea(child: child)),
          ),
        ),
      );
}

class ClaPainel extends StatelessWidget {
  const ClaPainel({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.destaque = false, this.aoTocar, this.arte, this.arteEsq, this.larguraArte = 150});
  final Widget child;
  final EdgeInsets padding;
  final bool destaque;
  final VoidCallback? aoTocar;

  /// Arte (assets/cla/<nome>.webp) no lado direito / esquerdo do painel, esmaecendo para a cor do painel. Se o arquivo faltar, o painel segue sem ela.
  final String? arte, arteEsq;
  final double larguraArte;

  Widget _lado(String nome, bool esquerda, Color fundo) => Positioned(
        top: 0,
        bottom: 0,
        left: esquerda ? 0 : null,
        right: esquerda ? null : 0,
        width: larguraArte,
        child: Stack(fit: StackFit.expand, children: [
          Image.asset('assets/cla/$nome.webp', fit: BoxFit.cover, alignment: esquerda ? Alignment.centerLeft : Alignment.centerRight, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
          DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [fundo, fundo.withValues(alpha: 0)], stops: const [0, .75], begin: esquerda ? Alignment.centerRight : Alignment.centerLeft, end: esquerda ? Alignment.centerLeft : Alignment.centerRight))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final fundo = destaque ? ClaCores.painel2 : ClaCores.painel;
    final miolo = Padding(padding: padding, child: child);
    final caixa = Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(fundo, Colors.white, .04)!, Color.lerp(fundo, Colors.black, .25)!]),
        border: Border.all(color: destaque ? ClaCores.ouro : ClaCores.neon, width: 2),
        boxShadow: [BoxShadow(color: (destaque ? ClaCores.ouro : ClaCores.neon).withValues(alpha: .35), blurRadius: 14, spreadRadius: 1)],
      ),
      child: arte == null && arteEsq == null
          ? miolo
          : Stack(children: [
              if (arteEsq != null) _lado(arteEsq!, true, fundo),
              if (arte != null) _lado(arte!, false, fundo),
              miolo,
            ]),
    );
    return aoTocar == null ? caixa : InkWell(onTap: aoTocar, borderRadius: BorderRadius.circular(16), child: caixa);
  }
}

class ClaTitulo extends StatelessWidget {
  const ClaTitulo(this.texto, {super.key});
  final String texto;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 14, 2, 6),
        child: Text(texto.toUpperCase(), style: const TextStyle(color: ClaCores.ouro, fontWeight: FontWeight.w900, letterSpacing: 1.1, fontSize: 12)),
      );
}

/// Botão dourado principal; `aoPressionar == null` deixa desabilitado (e é o que impede clique duplo enquanto envia).
class ClaBotao extends StatelessWidget {
  const ClaBotao(this.texto, {super.key, required this.aoPressionar, this.secundario = false, this.ocupado = false, this.perigo = false, this.compacto = false, this.icone, this.seta = false});
  final String texto;
  final VoidCallback? aoPressionar;
  final bool secundario;
  final bool ocupado;
  final bool perigo;

  /// Botão do tamanho do texto, com seta (cartões de lista); o padrão ocupa a largura toda.
  final bool compacto;

  /// Ícone à esquerda do texto e seta à direita (botões grandes, como "Resgate parcial").
  final Widget? icone;
  final bool seta;

  @override
  Widget build(BuildContext context) {
    final cor = perigo ? ClaCores.vermelho : (secundario ? ClaCores.roxo : ClaCores.ouro);
    final topo = perigo ? ClaCores.vermelho : (secundario ? const Color(0xFF9B7BFF) : ClaCores.ouroClaro);
    final desligado = ocupado || aoPressionar == null;
    return SizedBox(
      width: compacto ? null : double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: LinearGradient(colors: desligado ? [cor.withValues(alpha: .35), cor.withValues(alpha: .35)] : [topo, cor], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          boxShadow: desligado ? null : [BoxShadow(color: cor.withValues(alpha: .35), blurRadius: 10, offset: const Offset(0, 3))],
        ),
        child: FilledButton(
          onPressed: ocupado ? null : aoPressionar,
          style: FilledButton.styleFrom(
            minimumSize: compacto ? const Size(0, 42) : const Size.fromHeight(48),
            padding: compacto ? const EdgeInsets.symmetric(horizontal: 16) : null,
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            foregroundColor: secundario || perigo ? Colors.white : const Color(0xFF241A00),
            disabledBackgroundColor: Colors.transparent,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: ocupado
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
              : (compacto
                  ? Row(mainAxisSize: MainAxisSize.min, children: [Text(texto, style: const TextStyle(fontWeight: FontWeight.w900)), const SizedBox(width: 2), const Icon(Icons.chevron_right_rounded, size: 22)])
                  : (icone != null || seta)
                      ? Row(children: [
                          icone ?? const SizedBox(width: 24),
                          const SizedBox(width: 8),
                          Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text(texto, style: const TextStyle(fontWeight: FontWeight.w900))))),
                          if (seta) const Icon(Icons.chevron_right_rounded, size: 24) else const SizedBox(width: 24),
                        ])
                      : Text(texto, style: const TextStyle(fontWeight: FontWeight.w900))),
        ),
      ),
    );
  }
}

class ClaChip extends StatelessWidget {
  const ClaChip(this.texto, {super.key, this.cor = ClaCores.roxoSuave});
  final String texto;
  final Color cor;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: cor.withValues(alpha: .16), borderRadius: BorderRadius.circular(20), border: Border.all(color: cor.withValues(alpha: .5))),
        child: Text(texto, style: TextStyle(color: cor, fontSize: 11, fontWeight: FontWeight.w800)),
      );
}

/// Carregando / erro (com "Tentar de novo") / vazio (com o urso, só aqui) / conteúdo.
class ClaEstado extends StatelessWidget {
  const ClaEstado({super.key, this.carregando = false, this.erro, this.vazio, this.aoTentar, this.child});
  final bool carregando;
  final String? erro;
  final String? vazio;
  final VoidCallback? aoTentar;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    if (carregando) return const Center(child: CircularProgressIndicator(color: ClaCores.ouro));
    if (erro != null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off_rounded, color: ClaCores.texto2, size: 40),
            const SizedBox(height: 10),
            Text(erro!, textAlign: TextAlign.center, style: const TextStyle(color: ClaCores.texto)),
            if (aoTentar != null) ...[const SizedBox(height: 14), SizedBox(width: 200, child: ClaBotao('Tentar de novo', aoPressionar: aoTentar, secundario: true))],
          ]),
        ),
      );
    }
    if (vazio != null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Opacity(opacity: .9, child: Image.asset('assets/ranking/urso_aponta.webp', height: 96, errorBuilder: (_, __, ___) => const Icon(Icons.shield_outlined, size: 56, color: ClaCores.roxoSuave))),
            const SizedBox(height: 10),
            Text(vazio!, textAlign: TextAlign.center, style: const TextStyle(color: ClaCores.texto2, height: 1.35)),
          ]),
        ),
      );
    }
    return child ?? const SizedBox.shrink();
  }
}

void aviso(BuildContext context, String texto, {bool erro = false}) {
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texto), backgroundColor: erro ? const Color(0xFF5A1F2A) : ClaCores.painel2, behavior: SnackBarBehavior.floating));
}
