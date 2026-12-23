import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../partida.dart';
import '../pecas_ouro.dart';
import '../som.dart';
import '../tour.dart' show Tour;
import '../treino_grafico.dart';
import 'camada.dart';
import 'controle.dart';
import 'grafico_escola.dart';
import 'mercado_treino.dart';
import 'passos.dart';
import 'resultado_treino.dart';

/// TREINO: o tutorial para quem nunca operou, em etapas, e o Treino Gráfico.
///
///  · Etapa 1 · Lendo o gráfico (itens 1 a 7): o gráfico de ensino com uma camada por lição e uma tarefa de toque em cada.
///  · Etapa 2 · Decidir e jogar (itens 8 a 14): a partida de verdade (mesma tela e mesmos botões), ligada ao mercado de
///    treino do aparelho, com a camada guiada por cima. No fim, o resultado explicado passo a passo.
///
/// Nada aqui toca no saldo, no ranking, no XP ou nas estatísticas: o treino roda no aparelho e o servidor só guarda o progresso.
Future<void> abrirEscola(BuildContext context, Api api) =>
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => EscolaTela(api: api)));

class EscolaTela extends StatefulWidget {
  const EscolaTela({super.key, required this.api});
  final Api api;

  @override
  State<EscolaTela> createState() => _EscolaTelaState();
}

class _EscolaTelaState extends State<EscolaTela> {
  late final ProgressoEscola _prog = ProgressoEscola(widget.api);
  bool _pronto = false;

  @override
  void initState() {
    super.initState();
    _prog.carregar().then((_) {
      if (mounted) setState(() => _pronto = true);
    });
  }

  Future<void> _modulo1({String? comecaEm}) async {
    final feito = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => ModuloGraficoTela(progresso: _prog, comecaEm: comecaEm)));
    if (feito == true && mounted) {
      await _prog.salvar(concluiu: 'grafico');
      setState(() {});
      await _modulo2();
    }
  }

  Future<void> _modulo2() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PartidaGuiadaTela(api: widget.api, progresso: _prog)));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final u = escalaArte(MediaQuery.sizeOf(context).width);
    final g = _prog.concluido.contains('grafico'), p = _prog.concluido.contains('partida');
    // a etapa acesa é a primeira que falta; quem já jogou não precisa voltar para a leitura
    final atual = !g && !_prog.jaJogou && !p ? 0 : (!p ? 1 : (!g ? 0 : 2));
    return Scaffold(
      backgroundColor: fundoNoite,
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF091524), Color(0xFF0E2140), Color(0xFF091626)], stops: [.1, .42, .8])),
        child: Column(children: [
          TopoMoldura(u: u, titulo: 'Treino', asset: 'assets/treino/titulo_treino.webp', larg: 378),
          Expanded(
            child: !_pronto
                ? const Center(child: CircularProgressIndicator(color: ouroLetra))
                : LayoutBuilder(
                    builder: (_, cs) => SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: cs.maxHeight),
                        child: Center(
                          child: SizedBox(
                            width: 1449 * u,
                            child: Column(mainAxisSize: MainAxisSize.min, children: [
                              SizedBox(height: 52 * u),
                              _chamada(u),
                              Container(
                                  height: 4 * u,
                                  margin: EdgeInsets.fromLTRB(78 * u, 84 * u, 78 * u, 92 * u),
                                  decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0x00B08A4A), Color(0xFFB08A4A), Color(0x00B08A4A)]))),
                              Column(children: [
                                _etapa(u, 0, atual, feito: g, asset: 'lupa', titulo: 'Lendo o gráfico', texto: 'Preço, tendência, suporte\ne resistência', aoTocar: () => _modulo1(comecaEm: _prog.modulo == 'grafico' && !g ? _prog.passo : null)),
                                _etapa(u, 1, atual, feito: p, asset: 'setas', titulo: 'Decidir e jogar', texto: 'Compra, venda e uma\npartida guiada', aoTocar: _modulo2),
                                _etapa(u, 2, atual, asset: 'alvo', titulo: 'Treino Gráfico', texto: 'Marque linhas em gráficos\nreais e veja a correção', aoTocar: () => Navigator.of(context).push(rotaTreino(widget.api))),
                              ]),
                              SizedBox(height: 166 * u),
                            ]),
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
          Container(height: 6 * u, decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF9A7338), Color(0xFFCBA35A), Color(0xFF9A7338)]))),
          Container(
            width: double.infinity,
            color: const Color(0xFF13233D),
            padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
            child: Center(
              heightFactor: 1,
              child: SizedBox(
                width: 1449 * u,
                height: 198 * u,
                child: Row(children: [
                  SizedBox(width: 84 * u),
                  Image.asset('assets/treino/cadeado_grande.webp', width: 98 * u, filterQuality: FilterQuality.medium),
                  SizedBox(width: 34 * u),
                  Expanded(child: Text('Treino com T\$ 10.000 fictícios. Nada muda no seu saldo nem no ranking.', style: barlow(45.7 * u, cor: cinzaLetra))),
                  SizedBox(width: 90 * u),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _chamada(double u) => SizedBox(
          height: 440 * u,
          child: Stack(children: [
            Positioned(left: 112 * u, top: 0, width: 432 * u, height: 440 * u, child: Image.asset('assets/treino/monitor.webp', filterQuality: FilterQuality.medium)),
            textoArte(u, 'Nunca operou?', 80.5, cy: 88, l: 581, r: 60, forte: true),
            textoArte(u, 'Sem problema!', 80.5, cy: 177, l: 581, r: 60, forte: true),
            Positioned(left: 581 * u, right: 100 * u, top: 242 * u, child: Text('Aprenda a ler o gráfico e jogue sua primeira partida com dinheiro de mentira.', style: barlow(49 * u, cor: cinzaLetra))),
          ]),
        );

  Widget _etapa(double u, int i, int atual, {bool feito = false, required String asset, required String titulo, required String texto, required VoidCallback aoTocar}) {
    final acesa = i == atual, repete = i == 2;
    final conteudo = SizedBox(
      height: 315 * u,
      child: Stack(children: [
        Positioned(left: 47 * u, top: 57 * u, width: 200 * u, height: 200 * u, child: Image.asset('assets/treino/$asset.webp', filterQuality: FilterQuality.medium)),
        textoArte(u, titulo, 58, cy: 98, l: 274, r: repete ? 460 : 60, forte: true),
        Positioned(
          left: 274 * u,
          top: 143 * u,
          width: (repete ? 700 : 520) * u,
          height: 116 * u,
          child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.topLeft, child: Text(texto, style: barlow(47 * u, cor: const Color(0xFFA3B2C4)))),
        ),
        if (repete) ...[
          Positioned(
            right: 47 * u,
            top: 59 * u,
            width: 401 * u,
            height: 66 * u,
            child: DecoratedBox(
              decoration: BoxDecoration(color: const Color(0xFF1B3F6B), borderRadius: BorderRadius.circular(17 * u), border: Border.all(color: const Color(0xFF3A74B0), width: 4 * u)),
              child: Center(child: Padding(padding: EdgeInsets.symmetric(horizontal: 14 * u), child: FittedBox(fit: BoxFit.scaleDown, child: Text('Repita quanto quiser', style: barlow(40 * u, cor: const Color(0xFF8FC1F2)))))),
            ),
          ),
          Positioned(right: 38 * u, top: 116 * u, child: Icon(Icons.chevron_right_rounded, size: 92 * u, color: const Color(0xFFD9B565))),
        ] else if (feito)
          Positioned(
            right: 53 * u,
            top: 121 * u,
            width: 232 * u,
            height: 73 * u,
            child: DecoratedBox(
              decoration: BoxDecoration(color: const Color(0xFF1C4A45), borderRadius: BorderRadius.circular(17 * u), border: Border.all(color: const Color(0xFF3BA266), width: 4 * u)),
              child: Center(child: Text('Concluído', style: barlow(41.5 * u, cor: const Color(0xFF6BDD92)))),
            ),
          )
        else if (acesa)
          Positioned(right: 53 * u, top: 102 * u, child: BotaoOuro(i == 0 && _prog.passo != null && _prog.modulo == 'grafico' ? 'CONTINUAR' : 'COMEÇAR', key: const Key('etapa_comecar'), u: u, larg: 304, alt: 110, tam: 49, aoTocar: aoTocar))
        else
          Positioned(right: 38 * u, top: 111 * u, child: Icon(Icons.chevron_right_rounded, size: 92 * u, color: const Color(0xFFD9B565))),
      ]),
    );
    const claro = Color(0xFFDDB765), escuro = Color(0xFF9A7338);
    return Semantics(
      button: true,
      child: GestureDetector(
        key: Key('etapa_$i'),
        behavior: HitTestBehavior.opaque,
        onTap: aoTocar,
        child: SizedBox(
          height: (i == 2 ? 315 : 382) * u,
          child: Stack(clipBehavior: Clip.none, children: [
            if (i < 2) Positioned(left: 132 * u, top: 157 * u, width: 15 * u, height: 382 * u, child: ColoredBox(color: i < atual || feito ? claro : escuro)),
            Positioned(left: 190 * u, top: 153 * u, width: 60 * u, height: 9 * u, child: ColoredBox(color: acesa ? claro : escuro)),
            Positioned(left: 242 * u, top: 0, width: 1126 * u, child: PainelOuro(u: u, luz: acesa, cores: acesa ? const [Color(0xFF26568A), Color(0xFF16305A)] : null, child: conteudo)),
            Positioned(
              left: 79 * u,
              top: 97 * u,
              child: Container(
                width: 120 * u,
                height: 120 * u,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: feito ? const Color(0xFFCFAE62) : (acesa ? const Color(0xFFF3D98E) : const Color(0xFFC49E5A)), width: 6 * u),
                  gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: feito ? const [Color(0xFF3AA35F), Color(0xFF25784A)] : (acesa ? const [Color(0xFFF3D27E), Color(0xFFC08F3C)] : const [Color(0xFF17304F), Color(0xFF12223C)])),
                  boxShadow: acesa ? [BoxShadow(color: const Color(0x99E0A93F), blurRadius: 30 * u)] : null,
                ),
                child: feito ? Icon(Icons.check_rounded, size: 86 * u, color: Colors.white) : Text('${i + 1}', textScaler: TextScaler.noScaling, style: barlow(67 * u, forte: true, cor: acesa ? const Color(0xFF5A3A12) : const Color(0xFFE0BC6C))),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// MÓDULO 1: o gráfico de ensino em cima e o balão embaixo. Toque certo = avança com festa; errado = treme e, na 2ª vez,
/// a resposta acende e a mão aponta.
class ModuloGraficoTela extends StatefulWidget {
  const ModuloGraficoTela({super.key, required this.progresso, this.comecaEm});
  final ProgressoEscola progresso;
  final String? comecaEm;

  @override
  State<ModuloGraficoTela> createState() => _ModuloGraficoTelaState();
}

class _ModuloGraficoTelaState extends State<ModuloGraficoTela> with TickerProviderStateMixin {
  late final AnimationController _pulso = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat(reverse: true);
  late final AnimationController _tremor = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  final _velas = MercadoTreino.gerarVelas();
  int _i = 0, _repeticao = 0;
  final Map<String, int> _erros = {};
  String? _retorno; // "Isso!" / "Quase!"
  bool _acertou = false;

  @override
  void initState() {
    super.initState();
    final k = moduloGrafico.indexWhere((e) => e.$1.id == widget.comecaEm);
    if (k > 0) _i = k;
    _salvar();
  }

  @override
  void dispose() {
    _pulso.dispose();
    _tremor.dispose();
    super.dispose();
  }

  (PassoEscola, VisaoGrafico) get _atual => moduloGrafico[_i];
  bool get _dificuldade => (_erros[_atual.$1.id] ?? 0) >= 2;

  void _salvar() => widget.progresso.salvar(modulo: 'grafico', passo: _atual.$1.id);

  List<Map<String, dynamic>> get _velasDaVez {
    final v = _atual.$2;
    // as lições do rompimento mostram também as primeiras velas depois do canal
    return v.rompimento ? _velas.sublist(20, MercadoTreino.nHistorico + 8) : _velas.sublist(14, MercadoTreino.nHistorico);
  }

  int get _iRompimento => _atual.$2.rompimento ? MercadoTreino.nHistorico + 3 - 20 : -1;

  void _ir(int k) {
    if (k >= moduloGrafico.length) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _i = k.clamp(0, moduloGrafico.length - 1);
      _retorno = null;
      _acertou = false;
    });
    _salvar();
  }

  void _toque(Offset p, Size s) {
    final (passo, visao) = _atual;
    final t = passo.tarefa;
    if (t == null || _acertou) return;
    final g = GraficoEscola(velas: _velasDaVez, visao: visao, iRompimento: _iRompimento);
    if (g.acertou(t, p, s)) {
      HapticFeedback.lightImpact();
      Som.tocar('resp_certa');
      setState(() {
        _acertou = true;
        _retorno = const ['Isso aí! 🎯', 'Mandou bem!', 'Perfeito!', 'Exato!'][_i % 4];
      });
      Future.delayed(const Duration(milliseconds: 1100), () {
        if (mounted) _ir(_i + 1);
      });
    } else {
      HapticFeedback.heavyImpact();
      Som.tocar('resp_errada');
      _tremor.forward(from: 0);
      _erros[passo.id] = (_erros[passo.id] ?? 0) + 1;
      widget.progresso.salvar(errosMais: 1);
      setState(() => _retorno = _dificuldade ? 'Quase! Olhe onde está brilhando 👇' : 'Quase! Tente de novo.');
    }
  }

  Future<void> _pular() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF10274A),
        title: const Text('Pular esta parte?', style: TextStyle(fontWeight: FontWeight.w900)),
        content: const Text('Você pode voltar à Escola do Caçador quando quiser, pelo botão Treino.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Continuar aprendendo')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Pular')),
        ],
      ),
    );
    if (ok == true && mounted) {
      widget.progresso.salvar(pulou: true);
      Navigator.of(context).pop(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (passo, visao) = _atual;
    final tarefa = passo.tarefa;
    final texto = _dificuldade && passo.dica != null ? '${passo.texto}\n\n💡 ${passo.dica}' : passo.texto;
    return Scaffold(
      backgroundColor: const Color(0xFF070B22),
      body: SafeArea(
        child: LayoutBuilder(builder: (ctx, c) {
          final largo = c.maxWidth > 700 && c.maxWidth > c.maxHeight; // só com a tela DEITADA: gráfico e balão lado a lado
          final grafico = AnimatedBuilder(
            animation: Listenable.merge([_pulso, _tremor]),
            builder: (_, __) => Transform.translate(
              offset: Offset(8 * (1 - _tremor.value) * (_tremor.isAnimating ? (_tremor.value * 20).round().isEven ? 1 : -1 : 0), 0),
              child: Stack(children: [
                Positioned.fill(
                  child: GraficoEscola(
                    velas: _velasDaVez,
                    visao: visao,
                    iRompimento: _iRompimento,
                    realce: tarefa != null && (_dificuldade || _acertou) ? tarefa : null,
                    pulso: _pulso.value,
                    aoTocar: tarefa == null ? null : _toque,
                  ),
                ),
                const Positioned(
                  top: 6,
                  left: 8,
                  child: Text('GRÁFICO DE TREINO', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, letterSpacing: 0.5, color: Color(0xFFFFD66B))),
                ),
                if (_retorno != null)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 18,
                    child: Center(
                      child: TweenAnimationBuilder<double>(
                        key: ValueKey(_retorno),
                        tween: Tween(begin: 0.5, end: 1),
                        duration: const Duration(milliseconds: 380),
                        curve: Curves.elasticOut,
                        builder: (_, k, ch) => Transform.scale(scale: k, child: ch),
                        child: Text(_retorno!,
                            style: TextStyle(fontFamily: 'Baloo2', fontSize: 22, fontWeight: FontWeight.w900, color: _acertou ? const Color(0xFF7DFFAE) : const Color(0xFFFFB86B), shadows: const [Shadow(color: Colors.black, blurRadius: 6)])),
                      ),
                    ),
                  ),
              ]),
            ),
          );
          final balao = BalaoEscola(
            titulo: passo.titulo,
            texto: texto,
            atual: _i + 1,
            total: moduloGrafico.length,
            destaqueDica: _dificuldade,
            repeticao: _repeticao,
            aoVoltar: _i > 0 ? () => _ir(_i - 1) : null,
            aoRepetir: () => setState(() => _repeticao++),
            aoPular: _pular,
            aoProximo: tarefa == null ? () => _ir(_i + 1) : null,
            rotuloProximo: _i == moduloGrafico.length - 1 ? 'Concluir' : 'Próximo',
          );
          if (largo) {
            return Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                Expanded(flex: 3, child: grafico),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: Center(child: SingleChildScrollView(child: balao))),
              ]),
            );
          }
          return Padding(
            padding: const EdgeInsets.all(10),
            child: Column(children: [
              Expanded(child: grafico),
              const SizedBox(height: 10),
              ConstrainedBox(constraints: BoxConstraints(maxHeight: c.maxHeight * 0.48), child: SingleChildScrollView(child: balao)),
            ]),
          );
        }),
      ),
    );
  }
}

/// MÓDULOS 2 e 3: a tela da partida do jogo, ligada ao mercado de treino, com a camada guiada.
class PartidaGuiadaTela extends StatefulWidget {
  const PartidaGuiadaTela({super.key, required this.api, required this.progresso, this.segPorVela = 1.4, this.foco});
  final Api api;
  final String? foco;
  final ProgressoEscola progresso;
  final double segPorVela;

  @override
  State<PartidaGuiadaTela> createState() => _PartidaGuiadaTelaState();
}

class _PartidaGuiadaTelaState extends State<PartidaGuiadaTela> {
  late final MercadoTreino _mercado = MercadoTreino(segPorVela: widget.segPorVela);
  late final ControleEscola _controle = ControleEscola(_mercado, progresso: widget.progresso, foco: widget.foco);
  late final ApiTreino _api = ApiTreino(_mercado, aoErro: (_) => _controle.erro());

  @override
  void dispose() {
    _controle.dispose();
    super.dispose();
  }

  void _fim(Map<String, dynamic> fim) {
    widget.progresso.salvar(concluiu: 'partida');
    Tour.evento('partida'); // o tour da tela inicial esperava a partida de treino
    unawaited(Future.delayed(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => ResultadoTreinoTela(fim: fim, api: widget.api)));
    }));
  }

  void _pular() {
    widget.progresso.salvar(pulou: true);
    Tour.evento('partida');
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) => PartidaTela(
        api: _api,
        inicio: ApiTreino.base,
        corpoInicio: const {},
        aoFimTreino: _fim,
        camada: CamadaEscola(controle: _controle, aoPular: _pular),
      );
}
