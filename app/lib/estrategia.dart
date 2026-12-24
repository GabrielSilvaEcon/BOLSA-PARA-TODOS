import 'dart:async';

import 'package:flutter/material.dart';

import 'api.dart';
import 'grafico/grafico.dart';
import 'visual_batalha.dart';
import 'grafico/modelo.dart';
import 'pecas_ouro.dart';
import 'treino/alvos.dart';
import 'treino/primeira_escolha.dart';

/// Fase da estratégia do Trade Battle, feita no próprio app: o gráfico real (sem nome nem data), as ferramentas de desenho
/// e a leitura Subir · Cair. Os desenhos vão junto com a estratégia e, no fim, o servidor confere cada um
/// contra o que o preço fez: as confirmadas viram bônus (até 30%) sobre o lucro. Desenhar é opcional.
class EstrategiaView extends StatefulWidget {
  const EstrategiaView({super.key, required this.api, required this.base, required this.args, required this.aoResponder, required this.aoVoltar});
  final Api api;

  /// Endereço da partida no servidor (solo ou sala).
  final String base;

  /// Estado da partida que o servidor mandou (o mesmo da mesa).
  final Map<String, dynamic> args;
  final void Function(Map<String, dynamic>) aoResponder;
  final VoidCallback aoVoltar;

  @override
  State<EstrategiaView> createState() => _EstrategiaViewState();
}

class _EstrategiaViewState extends State<EstrategiaView> {
  List<Vela> _velas = const [];
  final List<Desenho> _desenhos = [];
  Ferramenta? _ferramenta;
  final Set<String> _ind = {}; // o gráfico abre limpo; o jogador liga o que quiser em Indicadores
  String? _leitura; // alta · aguardar · baixa

  /// Primeira partida de treino: só Subir ou Cair, e o toque já confirma. No treino não há relógio.
  bool get _simples => widget.args['simples'] == true;
  bool get _treino => widget.args['treino'] == true;
  bool _enviando = false, _enviada = false;
  String _erro = '';
  String _aviso = '';
  Timer? _avisoT, _relogio;
  DateTime _fim = DateTime.now();

  @override
  void initState() {
    super.initState();
    _ler(primeira: true);
    _relogio = Timer.periodic(const Duration(milliseconds: 250), (_) => _tique());
  }

  @override
  void didUpdateWidget(EstrategiaView old) {
    super.didUpdateWidget(old);
    _ler();
  }

  @override
  void dispose() {
    _relogio?.cancel();
    _avisoT?.cancel();
    super.dispose();
  }

  void _ler({bool primeira = false}) {
    final cs = (widget.args['candles'] as List?) ?? const [];
    // no modo Ao vivo o último candle se forma a cada segundo (mesmo tamanho da lista, preço novo): refaz sempre que o fechamento do último mudou
    final ultimoFecha = cs.isNotEmpty && cs.last is Map ? (cs.last as Map)['c'] : null;
    if (primeira || cs.length != _velas.length || (_velas.isNotEmpty && ultimoFecha != null && ultimoFecha != _velas.last.c)) {
      _velas = [for (final c in cs) if (c is Map) Vela.de(c)];
    }
    final seg = (widget.args['seg'] as num?)?.toDouble() ?? 0;
    final novo = DateTime.now().add(Duration(milliseconds: (seg * 1000).round()));
    if (seg > _total) _total = seg;
    if (primeira || (novo.difference(_fim).inMilliseconds).abs() > 1500) _fim = novo;
    if ((widget.args['confirmados'] as Map?)?['eu'] == true) _enviada = true;
  }

  int get _restante => _fim.difference(DateTime.now()).inSeconds.clamp(0, 9999);

  void _tique() {
    if (!mounted) return;
    // tempo acabando sem confirmar: manda o que já tem (a leitura escolhida ou Aguardar, com os desenhos), para não perder a estratégia
    if (!_enviada && !_enviando && _restante <= 2 && (_leitura != null || _desenhos.isNotEmpty)) _confirmar(auto: true);
    setState(() {});
  }

  void _avisar(String t) {
    _avisoT?.cancel();
    setState(() => _aviso = t);
    _avisoT = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => _aviso = '');
    });
  }

  Future<String?> _pedirTexto() async {
    final campo = TextEditingController();
    final t = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF10274A),
        title: const Text('Anotação', style: TextStyle(fontWeight: FontWeight.w900)),
        content: TextField(
          controller: campo,
          autofocus: true,
          maxLength: 40,
          decoration: const InputDecoration(hintText: 'Ex.: fundo duplo, pivô de alta…'),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(campo.text), child: const Text('Anotar')),
        ],
      ),
    );
    campo.dispose();
    return t;
  }

  Future<void> _confirmar({bool auto = false}) async {
    if (_enviando || _enviada) return;
    final l = _leitura ?? 'aguardar';
    setState(() {
      _enviando = true;
      _erro = '';
    });
    try {
      final r = await widget.api.post('${widget.base}/estrategia', {
        'direcao': l == 'aguardar' ? null : l,
        'tipo': l == 'aguardar' ? 'aguardar' : 'continuacao',
        'marcas': marcasDe(_desenhos),
        'n_candles': _velas.length, // o modo Ao vivo usa: quantos candles o jogador via (o último é o preço de referência)
      });
      _enviada = true;
      widget.aoResponder(r);
    } catch (e) {
      if (mounted && !auto) {
        setState(() {
          _erro = e.toString();
          if (_simples) _leitura = null; // pode escolher de novo
        });
      }
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  /// Tempo cheio do anel do relógio: 30 segundos, ou o que o servidor mandar a mais.
  double _total = 30;

  @override
  Widget build(BuildContext context) {
    final a = widget.args;
    if (_simples) {
      return PrimeiraEscolha(
        velas: _velas,
        escolha: _leitura,
        erro: _erro,
        aoEscolher: (l) {
          setState(() => _leitura = l);
          unawaited(_confirmar());
        },
      );
    }
    return ColoredBox(
      color: const Color(0xFF0C1929),
      child: MediaQuery.withNoTextScaling(
        child: DefaultTextStyle(
          style: barlow(16),
          child: LayoutBuilder(builder: (context, z) {
            final m = MediaQuery.paddingOf(context), deitado = z.maxWidth > z.maxHeight;
            final u = deitado ? z.maxHeight / 1449 : escalaArte(z.maxWidth);
            if (deitado) {
              // celular deitado: o gráfico de um lado, as escolhas do outro
              return Padding(
                padding: EdgeInsets.fromLTRB(m.left + 30 * u, 0, m.right + 30 * u, m.bottom),
                child: Row(children: [
                  Expanded(child: Padding(padding: EdgeInsets.symmetric(vertical: 30 * u), child: Alvo(id: 'est_grafico', child: _painelGrafico(a, u, ferramentas: false)))),
                  SizedBox(width: 30 * u),
                  SizedBox(
                    width: 1340 * u,
                    child: SingleChildScrollView(child: Column(children: [_topo(a, u, 0, 1340 * u, deitado: true), SizedBox(height: 30 * u), _paleta(u), _dica(u), _baixo(u)])),
                  ),
                ]),
              );
            }
            return Column(children: [
              _topo(a, u, m.top, z.maxWidth),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(56 * u, 62 * u, 56 * u, 0),
                  child: ConstrainedBox(constraints: BoxConstraints(maxWidth: 1700 * u), child: _painelGrafico(a, u, ferramentas: true)),
                ),
              ),
              SizedBox(width: 1449 * u, child: _baixo(u)),
              SizedBox(height: m.bottom > 40 * u ? m.bottom + 20 * u : 60 * u),
            ]);
          }),
        ),
      ),
    );
  }

  Widget _topo(Map a, double u, double status, double larg, {bool deitado = false}) {
    final acima = deitado ? 0.0 : (status + 15 * u > 120 * u ? status + 15 * u : 120 * u);
    final urgente = _restante <= 10, cor = urgente ? const Color(0xFFFF6A66) : const Color(0xFF62D98C);
    final falta = _fim.difference(DateTime.now()).inMilliseconds / 1000;
    return SizedBox(
      height: acima + 342 * u,
      width: larg,
      child: Stack(children: [
        Positioned.fill(
          bottom: 14 * u,
          child: const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF11253E), Color(0xFF153551), Color(0xFF1A3E5C)]))),
        ),
        Positioned(left: 0, right: 0, bottom: 21 * u, height: 4 * u, child: const ColoredBox(color: Color(0xFF3A5F84))),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 15 * u,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF9A7236), Color(0xFFC79A4E), Color(0xFFFFF5C2), Color(0xFFC79A4E), Color(0xFF9A7236)], stops: [0, .3, .5, .7, 1]),
              boxShadow: [BoxShadow(color: const Color(0x80E0A63C), blurRadius: 18 * u)],
            ),
          ),
        ),
        if (!_treino) Positioned(left: 68 * u, top: acima + 74 * u, child: VoltarOuro(u: u, tam: 136, aoTocar: widget.aoVoltar)),
        Positioned(
          left: (_treino ? 130 : 230) * u,
          right: (_treino ? 230 : 330) * u,
          top: acima + 50 * u,
          child: Transform.translate(
            offset: Offset(50 * u, 0),
            child: Column(children: [
              Semantics(label: 'Estratégia', header: true, child: Image.asset('assets/estrategia/titulo.webp', width: 670 * u, filterQuality: FilterQuality.medium)),
              FittedBox(fit: BoxFit.scaleDown, child: Text('${a['ticker'] ?? 'Ativo oculto'} · ${a['tf_nome'] ?? ''}', maxLines: 1, style: barlow(55.4 * u, cor: const Color(0xFF9DB0C6)))),
            ]),
          ),
        ),
        if (!_treino) Positioned(
          right: 68 * u,
          top: acima + 15 * u,
          child: Pulso2(
            ativo: urgente && !_enviada,
            child: CustomPaint(
              painter: _Anel(u, (falta / _total).clamp(0, 1), cor),
              child: SizedBox(
                width: 253 * u,
                height: 253 * u,
                child: Center(child: Text('${_restante ~/ 60}:${(_restante % 60).toString().padLeft(2, '0')}', style: TextStyle(fontFamily: 'Inter', fontSize: 61 * u, height: 1.2, letterSpacing: 0, fontWeight: FontWeight.w700, color: cor))),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _painelGrafico(Map a, double u, {bool ferramentas = true}) {
    final vis = visualBatalha.value;
    final fundo = vis.fundoDe != null && vis.fundoPara != null;
    return PainelOuro(
      u: u,
      borda: 6,
      cores: const [Color(0xFF133E58), Color(0xFF152E47), Color(0xFF11233B)],
      child: Column(children: [
        Expanded(
          child: _alvoGrafico(ferramentas, Container(
            clipBehavior: Clip.antiAlias,
            // o fundo que o jogador escolheu na Loja (o mesmo da batalha)
            decoration: BoxDecoration(
              borderRadius: BorderRadius.vertical(top: Radius.circular(32 * u)),
              gradient: fundo ? LinearGradient(colors: [vis.fundoDe!, vis.fundoPara!], begin: Alignment.topCenter, end: Alignment.bottomCenter) : null,
              image: !fundo || vis.imagem == null ? null : DecorationImage(image: AssetImage(vis.imagem!), fit: BoxFit.cover, colorFilter: const ColorFilter.mode(Color(0x8C000000), BlendMode.darken)),
            ),
            padding: EdgeInsets.fromLTRB(46 * u, 70 * u, 0, 30 * u),
            child: _velas.isEmpty
                ? const Center(child: CircularProgressIndicator(color: ouroLetra))
                : GraficoNativo(
                    arte: u,
                    corAlta: vis.alta,
                    corBaixa: vis.baixa,
                    velas: _velas,
                    desenhos: _desenhos,
                    ferramenta: _enviada ? null : _ferramenta,
                    indicadores: _ind,
                    tfNome: '${a['tf_nome'] ?? ''}',
                    pedirTexto: _pedirTexto,
                    aoAviso: _avisar,
                    aoMudar: ({bool usouFerramenta = false}) {
                      setState(() {
                        if (usouFerramenta && _ferramenta != Ferramenta.apagar) _ferramenta = null; // desenhou: volta a poder arrastar o gráfico
                      });
                      if (usouFerramenta) Alvos.avisar('desenhou');
                    },
                  ),
          )),
        ),
        if (ferramentas) ...[
          Container(height: 3 * u, margin: EdgeInsets.fromLTRB(46 * u, 22 * u, 42 * u, 44 * u), color: const Color(0xFF27435F)),
          _paleta(u),
          _dica(u),
        ],
      ]),
    );
  }

  static const _corFerramenta = {
    'suporte': (Color(0xFF54D68C), Color(0xFF26644E), Color(0xFF19483E), Color(0xFF7FE3A6)),
    'resistencia': (Color(0xFFAF3740), Color(0xFF692C34), Color(0xFF501D22), Color(0xFFF08A88)),
    'rompimento': (Color(0xFFAE8942), Color(0xFF70592F), Color(0xFF5A4621), Color(0xFFF2D28A)),
    'apagar': (Color(0xFF5A6B7B), Color(0xFF354350), Color(0xFF27303B), Color(0xFFAEB9C6)),
    'indicadores': (Color(0xFF2D5C88), Color(0xFF173857), Color(0xFF142C48), Color(0xFF74A6DC)),
  };

  Widget _alvoGrafico(bool usa, Widget w) => usa ? Alvo(id: 'est_grafico', child: w) : w;

  Widget _paleta(double u) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (final f in Ferramenta.paleta) ...[
          Alvo(
            id: 'est_${f.name}',
            child: _ferramentaBotao(f.name, f.rotulo, _ferramenta == f, u, _enviada ? null : () {
              setState(() => _ferramenta = _ferramenta == f ? null : f);
              if (_ferramenta != null) Alvos.avisar('ferramenta');
            }),
          ),
          SizedBox(width: 30 * u),
        ],
        _ferramentaBotao('indicadores', 'Indicadores', _ind.isNotEmpty, u, _indicadores),
      ]);

  Widget _ferramentaBotao(String id, String rotulo, bool on, double u, VoidCallback? f) {
    final (borda, cima, baixo, letra) = _corFerramenta[id]!;
    final forte = on ? Color.lerp(borda, letra, .6)! : (id == 'suporte' ? const Color(0xFF2F8A5E) : borda);
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        key: Key('ferr_$id'),
        behavior: HitTestBehavior.opaque,
        onTap: f,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 224 * u,
          height: 187 * u,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(34 * u),
            border: Border.all(color: forte, width: 5 * u),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: on ? [Color.lerp(cima, borda, .18)!, baixo] : [cima, baixo]),
            boxShadow: [if (on) BoxShadow(color: borda.withValues(alpha: .7), blurRadius: 22 * u) else BoxShadow(color: const Color(0x66050B14), blurRadius: 9 * u, offset: Offset(0, 5 * u))],
          ),
          child: Column(children: [
            SizedBox(height: 20 * u),
            SizedBox(width: 126 * u, height: 96 * u, child: Opacity(opacity: on || id != 'suporte' ? 1 : .8, child: Image.asset('assets/estrategia/$id.webp', filterQuality: FilterQuality.medium))),
            Expanded(child: Center(child: Padding(padding: EdgeInsets.fromLTRB(4 * u, 0, 4 * u, 14 * u), child: FittedBox(fit: BoxFit.scaleDown, child: Text(rotulo, maxLines: 1, style: barlow(34.6 * u, cor: letra)))))),
          ]),
        ),
      ),
    );
  }

  Future<void> _indicadores() => janelaOuro<void>(context, (c, u) => [
        Text('INDICADORES', style: barlow(66 * u, forte: true, cor: ouroLetra)),
        SizedBox(height: 14 * u),
        StatefulBuilder(
          builder: (c, set) => Column(children: [
            for (final (k, t) in const [('vol', 'Volume'), ('mm20', 'Média 20'), ('mm50', 'Média 50'), ('mm200', 'Média 200')])
              Row(children: [
                Expanded(child: Text(t, style: barlow(54 * u))),
                ChaveOuro(
                  key: Key('ind_$k'),
                  u: u,
                  rotulo: t,
                  ligada: _ind.contains(k),
                  aoMudar: (v) {
                    set(() => v ? _ind.add(k) : _ind.remove(k));
                    if (mounted) setState(() {});
                  },
                ),
              ]),
          ]),
        ),
      ]);

  Widget _dica(double u) {
    final t = _aviso.isNotEmpty
        ? _aviso
        : _ferramenta?.dica ??
            (_desenhos.isEmpty
                ? 'Marque suportes, resistências e rompimentos: as linhas confirmadas aumentam seu lucro e diminuem seu prejuízo.'
                : '${_desenhos.length} desenho${_desenhos.length > 1 ? 's' : ''} · arraste para ajustar, segure para apagar.');
    return SizedBox(
      height: 128 * u,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: Padding(
          key: ValueKey(t),
          padding: EdgeInsets.symmetric(horizontal: 46 * u),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Image.asset('assets/estrategia/lampada.webp', width: 66 * u, filterQuality: FilterQuality.medium),
            SizedBox(width: 8 * u),
            Flexible(child: Text(t, maxLines: 3, overflow: TextOverflow.ellipsis, style: barlow((t.length > 62 ? 34 : 41.9) * u, cor: _aviso.isNotEmpty ? const Color(0xFFFFD980) : const Color(0xFFA5B2C4)))),
          ]),
        ),
      ),
    );
  }

  /// A pergunta, Subir ou Cair e o botão de confirmar; depois de enviar, a espera pelos outros.
  Widget _baixo(double u) => SizedBox(
        height: 624 * u,
        child: AnimatedSwitcher(duration: const Duration(milliseconds: 350), child: _enviada ? _esperando((widget.args['confirmados'] as Map?) ?? const {}, u) : _escolha(u)),
      );

  Widget _escolha(double u) {
    Widget lado(String id, String t, String arte, CorMoldura aceso, CorMoldura apagado, Color letra) {
      final on = _leitura == id;
      return Expanded(
        child: BotaoMoldura(
          key: Key('leitura_$id'),
          u: u,
          cor: on ? aceso : apagado,
          aceso: on,
          aoTocar: () {
            setState(() => _leitura = id);
          },
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Image.asset('assets/estrategia/$arte.webp', width: 78 * u, filterQuality: FilterQuality.medium),
            SizedBox(width: 14 * u),
            Text(t, style: barlow(65.4 * u, forte: true, cor: on ? Colors.white : letra)),
          ]),
        ),
      );
    }

    return Column(key: const ValueKey('painel'), children: [
      SizedBox(height: 52 * u),
      SizedBox(height: 84 * u, child: Center(child: Text('Para onde o preço vai?', style: barlow(59.8 * u, forte: true)))),
      SizedBox(height: 26 * u),
      Alvo(
        id: 'esc_direcao',
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 96 * u),
          child: Row(children: [
            lado('alta', 'SUBIR', 'sobe', CorMoldura.verde, CorMoldura.verdeApagado, const Color(0xFF7FE3A6)),
            SizedBox(width: 50 * u),
            lado('baixa', 'CAIR', 'desce', CorMoldura.vermelho, CorMoldura.vermelhoApagado, const Color(0xFFF07A76)),
          ]),
        ),
      ),
      SizedBox(
        height: 137 * u,
        child: Center(
          child: Padding(
            padding: EdgeInsets.only(left: 70 * u, right: 70 * u, bottom: 20 * u),
            child: _erro.isEmpty
                ? FittedBox(fit: BoxFit.scaleDown, child: Text('Acertou a direção? +5% de bônus no lucro.', style: barlow(42.1 * u, cor: const Color(0xFFD9B45F))))
                : Text(_erro, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: barlow(40 * u, cor: const Color(0xFFFF9A94))),
          ),
        ),
      ),
      Alvo(
        id: 'esc_confirmar',
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 70 * u),
          child: BotaoMoldura(
            key: const Key('confirmar_estrategia'),
            u: u,
            cor: CorMoldura.ouro,
            aoTocar: _leitura == null || _enviando ? null : () => _confirmar(),
            child: Text(_enviando ? 'ENVIANDO...' : (_leitura == null ? 'ESCOLHA SUBIR OU CAIR' : 'CONFIRMAR ESTRATÉGIA'), style: barlow(65.4 * u, forte: true, cor: const Color(0xFF55350F))),
          ),
        ),
      ),
    ]);
  }

  Widget _esperando(Map cf, double u) {
    final n = (cf['n'] as num?)?.toInt(), total = (cf['total'] as num?)?.toInt();
    final t = total != null && total > 1 && (n ?? 0) < total ? 'Aguardando os outros jogadores (${n ?? 0}/$total)…' : 'A partida vai começar!';
    return Padding(
      key: const ValueKey('esperando'),
      padding: EdgeInsets.fromLTRB(70 * u, 96 * u, 70 * u, 60 * u),
      child: PainelOuro(
        u: u,
        fio: true,
        child: SizedBox.expand(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.check_circle_rounded, color: const Color(0xFF62D98C), size: 130 * u),
            SizedBox(height: 14 * u),
            Text('Estratégia enviada!', style: barlow(66 * u, forte: true)),
            SizedBox(height: 6 * u),
            FittedBox(fit: BoxFit.scaleDown, child: Text(t, style: barlow(46 * u, cor: const Color(0xFFA5B2C4)))),
          ]),
        ),
      ),
    );
  }
}

/// O anel do relógio: dois círculos finos e o arco que esvazia com o tempo.
class _Anel extends CustomPainter {
  _Anel(this.u, this.f, this.cor);
  final double u, f;
  final Color cor;
  @override
  void paint(Canvas c, Size s) {
    final o = s.center(Offset.zero);
    Paint p(Color k, double l) => Paint()
      ..color = k
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = l * u;
    c.drawCircle(o, 122 * u, p(cor.withValues(alpha: .55), 14)..maskFilter = MaskFilter.blur(BlurStyle.normal, 14 * u));
    c.drawCircle(o, 122 * u, Paint()..color = Color.lerp(const Color(0xFF14344C), cor, .16)!);
    c.drawCircle(o, 122.5 * u, p(cor.withValues(alpha: .72), 7));
    c.drawCircle(o, 103 * u, p(cor.withValues(alpha: .28), 14));
    c.drawArc(Rect.fromCircle(center: o, radius: 103 * u), -1.5708, 6.28318 * f, false, p(cor, 15));
  }

  @override
  bool shouldRepaint(_Anel o) => o.f != f || o.u != u || o.cor != cor;
}

/// Pulsa (cresce e diminui) enquanto [ativo]; usado no relógio quando o tempo está acabando.
class Pulso2 extends StatefulWidget {
  const Pulso2({super.key, required this.ativo, required this.child});
  final bool ativo;
  final Widget child;

  @override
  State<Pulso2> createState() => _Pulso2State();
}

class _Pulso2State extends State<Pulso2> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));

  @override
  void didUpdateWidget(Pulso2 old) {
    super.didUpdateWidget(old);
    if (widget.ativo && !_c.isAnimating) _c.repeat(reverse: true);
    if (!widget.ativo && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (ctx, f) => Transform.scale(scale: widget.ativo ? 1 + 0.07 * _c.value : 1, child: f),
        child: widget.child,
      );
}
