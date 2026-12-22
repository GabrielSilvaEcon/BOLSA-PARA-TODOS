import 'dart:math' show max, min;

import 'package:flutter/material.dart';

import 'animacoes.dart';
import 'api.dart';
import 'aprender.dart' show AreaTela;
import 'grafico_tela.dart' show rotaTelaCheia;
import 'navegacao.dart' show saldoMudou;
import 'tour.dart';

/// Aprender: um mundo por vez num cartão gigante que desliza para os lados (tela montada pelas medidas da arte aprovada, 1125 de largura).
/// CONTINUAR abre direto a próxima lição; tocar no resto do cartão abre a trilha do mundo. Nada fica trancado.
class AprenderTela extends StatefulWidget {
  const AprenderTela({super.key, required this.api});
  final Api api;

  @override
  State<AprenderTela> createState() => _AprenderTelaState();
}

const _ouro = Color(0xFFE9BE62), _azulTexto = Color(0xFF8FA9DC), _fundo = Color(0xFF0C1226);

/// Ordem da arte: o jogo é de trade, então Trading abre a tela. Frase curta e cor de cada mundo.
const mundosAprender = {
  'trading': ('TRADING', 'Candles, tendência e gestão de risco', _ouro),
  'investimentos': ('INVESTIMENTOS', 'Renda fixa, ações, FIIs e fundos', Color(0xFF4D8FE8)),
  'cripto': ('CRIPTOMOEDAS', 'Bitcoin, carteiras e segurança', _ouro),
  'financas': ('EDUCAÇÃO FINANCEIRA', 'Orçamento, dívidas e reserva', Color(0xFF2BB5A6)),
  'economizar': ('ECONOMIZAR', 'Pequenas economias no dia a dia', Color(0xFF35B45F)),
  'cartoes': ('CARTÕES E MILHAS', 'Pontos, milhas e cashback', Color(0xFFE8843C)),
  'certificacoes': ('CERTIFICAÇÕES', 'CPA, C-Pro R e C-Pro I', Color(0xFF8A5CD6)),
  'especializacoes': ('ESPECIALIZAÇÕES', 'Empreender, aposentadoria e golpes', Color(0xFF35B4C6)),
};

class _AprenderTelaState extends State<AprenderTela> {
  static const _meio = 8 * 100; // o carrossel dá a volta: começa longe das duas pontas
  final _pag = PageController(initialPage: _meio, viewportFraction: 748 / 1125);
  Map<String, dynamic>? _d;
  String? _erro;
  int _p = _meio;

  @override
  void initState() {
    super.initState();
    saldoMudou.addListener(_carregar);
    Tour.passo.addListener(_tour);
    _carregar();
  }

  @override
  void dispose() {
    saldoMudou.removeListener(_carregar);
    Tour.passo.removeListener(_tour);
    _pag.dispose();
    super.dispose();
  }

  List<Map> get _areas {
    final l = ((_d?['areas'] as List?) ?? const []).whereType<Map>().toList();
    final ordem = mundosAprender.keys.toList();
    int pos(Map a) => ordem.contains(a['id']) ? ordem.indexOf('${a['id']}') : 99;
    return l..sort((a, b) => pos(a).compareTo(pos(b)));
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.api.get('/aprender');
      if (!mounted) return;
      setState(() {
        _d = r;
        _erro = null;
      });
      _tour();
    } catch (e) {
      if (mounted) setState(() => _erro = e.toString());
    }
  }

  /// O tour aponta para um mundo: traz o cartão dele para o meio.
  void _tour() {
    final alvo = switch (Tour.passo.value) { final i? when i < passosTour.length => passosTour[i].alvo ?? '', _ => '' };
    final areas = _areas;
    final i = areas.indexWhere((a) => alvo == 'area_${a['id']}');
    if (i < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _pag.hasClients) _ir(i, areas.length);
    });
  }

  /// Vai ao mundo [i] pelo caminho mais curto.
  void _ir(int i, int n) {
    var d = (i - _p % n) % n;
    if (d > n / 2) d -= n;
    if (d != 0) _pag.animateToPage(_p + d, duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
  }

  Future<void> _entrar(Map a, {bool comecar = false}) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
        settings: const RouteSettings(name: rotaTelaCheia),
        builder: (_) => AreaTela(api: widget.api, area: '${a['id']}', titulo: '${a['titulo']}', comecar: comecar, resumo: _d?['resumo'] as Map?)));
    _carregar();
  }

  @override
  Widget build(BuildContext context) {
    final areas = _areas, n = areas.length;
    return Material(
      color: _fundo,
      child: LayoutBuilder(builder: (_, c) {
        final u = c.maxWidth / 1125;
        return Column(children: [
          TopoAprender(u: u, resumo: _d?['resumo'] as Map?),
          Expanded(
            child: n == 0
                ? Center(
                    child: _erro == null
                        ? const CircularProgressIndicator(color: _ouro)
                        : Padding(
                            padding: const EdgeInsets.all(28),
                            child: Column(mainAxisSize: MainAxisSize.min, children: [
                              Text(_erro!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 15)),
                              TextButton(onPressed: _carregar, child: const Text('Tentar de novo', style: TextStyle(color: _ouro))),
                            ]),
                          ),
                  )
                : LayoutBuilder(builder: (_, a) {
                    // em telas baixas o respiro diminui antes do cartão
                    final f = (a.maxHeight / (1681 * u)).clamp(0.5, 1.12);
                    return Column(children: [
                      SizedBox(height: 74 * u * f),
                      Text('ESCOLHA O SEU MUNDO', style: textoAprender(44 * u, _azulTexto)),
                      SizedBox(height: 28 * u * f),
                      Expanded(child: _carrossel(areas, u)),
                      SizedBox(height: 28 * u * f),
                      _seletor(areas, u),
                      SizedBox(height: 54 * u * f),
                    ]);
                  }),
          ),
        ]);
      }),
    );
  }


  // ---------------------------------------------------------------- carrossel
  Widget _carrossel(List<Map> areas, double u) => PageView.builder(
        controller: _pag,
        clipBehavior: Clip.none,
        onPageChanged: (p) => setState(() => _p = p),
        itemBuilder: (_, p) => AnimatedBuilder(
          animation: _pag,
          builder: (_, __) {
            final pos = _pag.position.hasContentDimensions ? _pag.page ?? _p.toDouble() : _p.toDouble();
            final longe = (pos - p).abs().clamp(0.0, 1.0);
            final a = areas[p % areas.length];
            // o vizinho encolhe para 89% e encosta na borda do cartão do meio, como na arte
            return Transform.scale(
              scale: 1 - 0.107 * longe,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 9.5 * u, vertical: 20 * u),
                child: TourAlvo(
                  id: longe < 0.5 ? 'area_${a['id']}' : 'area_vizinha_$p',
                  child: _Mundo(
                    key: ValueKey('mundo_$p'),
                    a: a,
                    u: u,
                    longe: longe,
                    aoTocar: () => p == _p ? _entrar(a) : _ir(p % areas.length, areas.length),
                    aoContinuar: () => p == _p ? _entrar(a, comecar: true) : _ir(p % areas.length, areas.length),
                  ),
                ),
              ),
            );
          },
        ),
      );

  // ---------------------------------------------------------------- seletor
  Widget _seletor(List<Map> areas, double u) => SizedBox(
        height: 116 * u,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final (i, a) in areas.indexed)
            SizedBox(
              width: 119.5 * u,
              child: Semantics(
                button: true,
                selected: i == _p % areas.length,
                label: '${a['titulo']}',
                child: GestureDetector(
                  key: Key('mundo_ic_${a['id']}'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _ir(i, areas.length),
                  child: Center(child: _icone(a, u, i == _p % areas.length)),
                ),
              ),
            ),
        ]),
      );

  Widget _icone(Map a, double u, bool sel) {
    final feitas = (a['feitas'] as num?) ?? 0, total = (a['total'] as num?) ?? 0, erros = (a['erros'] as num?)?.toInt() ?? 0;
    final completo = total > 0 && feitas >= total;
    return Stack(clipBehavior: Clip.none, children: [
      AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: (sel ? 106 : 93) * u,
        height: (sel ? 106 : 93) * u,
        padding: EdgeInsets.all(1 * u),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF172236),
          border: Border.all(color: sel ? _ouro : const Color(0xFF2B3C61), width: (sel ? 5.5 : 4) * u),
          boxShadow: sel ? [BoxShadow(color: const Color(0x99E9BE62), blurRadius: 22 * u)] : null,
        ),
        child: Image.asset('assets/aprender/mundos/ic_${a['id']}.webp', errorBuilder: (_, __, ___) => Center(child: Text('${a['icone'] ?? '📘'}', style: TextStyle(fontSize: 40 * u)))),
      ),
      if (completo || erros > 0)
        Positioned(
          right: -4 * u,
          top: -4 * u,
          child: Container(
            constraints: BoxConstraints(minWidth: 34 * u),
            height: 34 * u,
            padding: EdgeInsets.symmetric(horizontal: 4 * u),
            alignment: Alignment.center,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), color: erros > 0 ? const Color(0xFFE8843C) : const Color(0xFF2FAE5B)),
            child: erros > 0 ? Text('$erros', style: textoAprender(24 * u, Colors.white)) : Icon(Icons.check_rounded, size: 27 * u, color: const Color(0xFF0C2A1A)),
          ),
        ),
    ]);
  }
}

/// Letra das telas do Aprender (a da arte aprovada).
TextStyle textoAprender(double tam, Color cor, [FontWeight peso = FontWeight.w700]) =>
    TextStyle(fontFamily: 'Roboto', fontSize: tam, height: 1.15, letterSpacing: 0, fontWeight: peso, color: cor);

/// Topo próprio do Aprender: título, dias seguidos e a meta de XP do dia. [u] é o tamanho de 1 ponto da arte (1125 de largura).
class TopoAprender extends StatelessWidget {
  const TopoAprender({super.key, required this.u, this.resumo, this.voltar});
  final double u;
  final Map? resumo;
  final VoidCallback? voltar;

  @override
  Widget build(BuildContext context) {
    final r = resumo ?? const {};
    final of = (r['ofensiva'] as num?)?.toInt() ?? 0;
    final hoje = (r['xp_hoje'] as num?)?.round() ?? 0, meta = (r['meta_dia'] as num?)?.round() ?? 20;
    Widget pilula(String ic, String t, String fala) => Semantics(
          label: fala,
          excludeSemantics: true,
          child: Container(
            height: 76 * u,
            padding: EdgeInsets.only(left: 24 * u, right: 26 * u),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), color: const Color(0xFF17233F), border: Border.all(color: const Color(0xFF2B4069), width: 3.5 * u)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Image.asset('assets/aprender/mundos/$ic.webp', height: 47 * u),
              SizedBox(width: 11 * u),
              Text(t, style: textoAprender(37 * u, const Color(0xFFF0CE8A), FontWeight.w600)),
            ]),
          ),
        );
    const ouro = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF6D98C), Color(0xFFD9A94E)]);
    return Column(children: [
      Container(
        padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
        child: SizedBox(
          height: 156 * u,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 52 * u).copyWith(left: (voltar == null ? 52 : 14) * u),
            child: Row(children: [
              if (voltar != null)
                SizedBox(
                  width: 84 * u,
                  height: double.infinity,
                  child: IconButton(tooltip: 'Voltar', padding: EdgeInsets.zero, onPressed: voltar, icon: Icon(Icons.arrow_back_ios_new_rounded, size: 54 * u, color: _ouro)),
                ),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(children: [
                    Image.asset('assets/aprender/mundos/livro.webp', width: 77 * u),
                    SizedBox(width: 22 * u),
                    ShaderMask(blendMode: BlendMode.srcIn, shaderCallback: ouro.createShader, child: Text('APRENDER', style: textoAprender(68 * u, Colors.white))),
                  ]),
                ),
              ),
              SizedBox(width: 20 * u),
              if (resumo != null) ...[
              pilula('fogo', '$of ${of == 1 ? 'dia' : 'dias'}',
                  '$of dias seguidos estudando'),
              SizedBox(width: 24 * u),
              pilula('estrela', '$hoje/$meta XP', 'Meta do dia: $hoje de $meta XP'),
              ],
            ]),
          ),
        ),
      ),
      Container(height: 6 * u, decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFA87D33), Color(0xFFF0CE7E), Color(0xFFA87D33)]))),
    ]);
  }
}

/// O cartão de um mundo: arte de ponta a ponta, nome, frase, progresso, próxima lição e o botão.
class _Mundo extends StatelessWidget {
  const _Mundo({super.key, required this.a, required this.u, required this.longe, required this.aoTocar, required this.aoContinuar});
  final Map a;
  final double u, longe; // longe: 0 no meio, 1 nos vizinhos
  final VoidCallback aoTocar, aoContinuar;

  static TextStyle _t(double tam, Color cor, [FontWeight peso = FontWeight.w700]) => textoAprender(tam, cor, peso);

  @override
  Widget build(BuildContext context) {
    final id = '${a['id']}';
    final (nome, frase, cor) = mundosAprender[id] ?? ('${a['titulo']}'.toUpperCase(), '${a['descricao'] ?? ''}', _ouro);
    final feitas = (a['feitas'] as num?)?.toInt() ?? 0, total = (a['total'] as num?)?.toInt() ?? 0, erros = (a['erros'] as num?)?.toInt() ?? 0;
    final breve = a['em_breve'] == true, completo = total > 0 && feitas >= total;
    final prox = a['proxima'];
    final linha = breve
        ? 'Lições a caminho'
        : erros > 0
            ? 'Primeiro: revisar $erros ${erros == 1 ? 'pergunta' : 'perguntas'}'
            : completo
                ? 'Mundo completo!'
                : id == 'certificacoes'
                    ? 'Escolha a sua certificação'
                    : prox == null
                        ? ''
                        : 'Próxima: $prox';
    final rotulo = breve ? 'EM BREVE' : erros > 0 ? 'REVISAR' : completo ? 'VER TRILHA' : feitas == 0 ? 'COMEÇAR' : 'CONTINUAR';
    final escolhe = completo && erros == 0 || breve || id == 'certificacoes'; // aqui o botão abre a trilha, não uma lição
    final azul = cor == _ouro ? _ouro : cor;
    final borda = Color.lerp(_ouro, Color.lerp(cor, const Color(0xFF1B2A4A), 0.72), longe)!;
    Widget uma(Widget w) => FittedBox(fit: BoxFit.scaleDown, child: w);

    return GestureDetector(
      onTap: aoTocar,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(54 * u),
          boxShadow: [BoxShadow(color: const Color(0xFFE9BE62).withValues(alpha: 0.55 * (1 - longe)), blurRadius: 34 * u)],
        ),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(54 * u), color: _fundo),
          foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(54 * u), border: Border.all(color: borda.withValues(alpha: longe), width: (12 - 5 * longe) * u)),
          child: LayoutBuilder(builder: (_, c) {
            final base = min(1.0, c.maxHeight / (1000 * u)); // celular muito baixo: os textos encolhem juntos
            final z = u * base;
            return Stack(children: [
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                // as artes são 4:5, com o assunto no alto e o pé escuro por baixo do texto; a do Trading (sem o pé) acaba antes dele
                height: id == 'trading' ? max(c.maxHeight - 440 * z, c.maxHeight * 0.4) : min(c.maxWidth * 1.25, c.maxHeight * 0.86),
                child: Image.asset('assets/aprender/mundos/$id.webp',
                    fit: BoxFit.cover, alignment: id == 'trading' ? Alignment.bottomCenter : Alignment.topCenter, errorBuilder: (_, __, ___) => const SizedBox()),
              ),
              // a arte some no azul-noite antes do texto
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 660 * z,
                child: const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, 0.34, 0.5], colors: [Color(0x000C1226), Color(0xE60C1226), _fundo]))),
              ),
              Positioned(
                left: 62 * z,
                right: 62 * z,
                bottom: 62 * z,
                child: Column(children: [
                  uma(Text(nome, style: _t(84 * z, Colors.white).copyWith(shadows: const [Shadow(color: Color(0xCC000814), blurRadius: 6, offset: Offset(0, 1))]))),
                                    uma(Text(frase, style: _t(36.5 * z, cor == _ouro ? const Color(0xFFDDB468) : Color.lerp(cor, Colors.white, 0.4)!, FontWeight.w400))),
                  SizedBox(height: 24 * z),
                  Row(children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: Container(
                          height: 28 * z,
                          color: Color.lerp(azul, _fundo, 0.76),
                          alignment: Alignment.centerLeft,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(end: total == 0 ? 0 : (feitas / total).clamp(0.0, 1.0)),
                            duration: const Duration(milliseconds: 900),
                            curve: Curves.easeOutCubic,
                            builder: (_, v, __) => FractionallySizedBox(
                              widthFactor: v,
                              heightFactor: 1,
                              child: DecoratedBox(
                                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(azul, Colors.white, 0.18)!, azul]))),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 25 * z),
                    Text('$feitas/$total', style: _t(37 * z, Color.lerp(azul, Colors.white, 0.25)!)),
                  ]),
                  SizedBox(height: 10 * z),
                  SizedBox(height: 38 * z, child: uma(Text(linha, style: _t(32 * z, _azulTexto, FontWeight.w400)))),
                  SizedBox(height: 50 * z),
                  Pressionavel(
                    key: Key('mundo_botao_$id'),
                    aoTocar: escolhe ? aoTocar : aoContinuar,
                    child: Container(
                      height: 132 * z,
                      alignment: Alignment.center,
                      padding: EdgeInsets.only(bottom: 4 * z),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28 * z),
                        gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0, 0.5, 0.92, 0.93, 1],
                            colors: [Color.lerp(azul, Colors.white, 0.32)!, azul, Color.lerp(azul, const Color(0xFFB07A20), cor == _ouro ? 0.4 : 0.1)!, Color.lerp(azul, Colors.black, 0.36)!, Color.lerp(azul, Colors.black, 0.4)!]),
                        border: Border.all(color: Color.lerp(azul, Colors.white, 0.3)!, width: 4 * z),
                        boxShadow: [BoxShadow(color: azul.withValues(alpha: 0.5 * (1 - longe)), blurRadius: 30 * z)],
                      ),
                      child: uma(Text(rotulo, style: _t(50 * z, cor == _ouro ? const Color(0xFF5E3C10) : Colors.white))),
                    ),
                  ),
                ]),
              ),
              if (longe < 1)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Opacity(opacity: 1 - longe, child: CustomPaint(painter: _Moldura(54 * u, 12 * u))),
                  ),
                ),
              // vizinhos mais apagados
              if (longe > 0) Positioned.fill(child: IgnorePointer(child: ColoredBox(color: _fundo.withValues(alpha: 0.35 * longe)))),
            ]);
          }),
        ),
      ),
    );
  }
}

/// Borda dourada em degradê (clara no meio do topo e da base) com um filete escuro por dentro.
class _Moldura extends CustomPainter {
  const _Moldura(this.raio, this.larg);
  final double raio, larg;

  @override
  void paint(Canvas c, Size z) {
    final r = RRect.fromRectAndRadius(Offset.zero & z, Radius.circular(raio)).deflate(larg / 2);
    c.drawRRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = larg
          ..shader = const LinearGradient(colors: [Color(0xFFC08F3E), Color(0xFFFFEBA9), Color(0xFFC08F3E)]).createShader(Offset.zero & z));
    c.drawRRect(r.inflate(larg * 0.32), Paint()..style = PaintingStyle.stroke..strokeWidth = larg * 0.3..color = const Color(0x88FFE3A0));
    c.drawRRect(r.deflate(larg * 0.42), Paint()..style = PaintingStyle.stroke..strokeWidth = larg * 0.22..color = const Color(0x99634517));
  }

  @override
  bool shouldRepaint(_Moldura o) => o.raio != raio || o.larg != larg;
}
