import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../partida.dart';
import '../som.dart';
import '../tour.dart' show Tour;
import '../treino_grafico.dart';
import 'camada.dart';
import 'controle.dart';
import 'grafico_escola.dart';
import 'mercado_treino.dart';
import 'passos.dart';
import 'resultado_treino.dart';

/// ESCOLA DO CAÇADOR: o tutorial para quem nunca operou.
///
///  · Módulo 1 · Lendo o gráfico (itens 1 a 7): o gráfico de ensino com uma camada por lição e uma tarefa de toque em cada.
///  · Módulos 2 e 3 · Decidir e jogar (itens 8 a 14): a partida de verdade (mesma tela e mesmos botões), ligada ao mercado de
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
    final g = _prog.concluido.contains('grafico'), p = _prog.concluido.contains('partida');
    return Scaffold(
      backgroundColor: const Color(0xFF070B22),
      appBar: AppBar(backgroundColor: Colors.transparent, title: const Text('Escola do Caçador', style: TextStyle(fontWeight: FontWeight.w900))),
      body: !_pronto
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              Row(children: [
                Image.asset('assets/home/urso_joinha.webp', height: 90),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text('Nunca operou? Sem problema! Em poucos minutos você aprende a ler o gráfico e faz a sua primeira partida de treino, com dinheiro de mentira.',
                      style: TextStyle(fontSize: 15, height: 1.3, color: Colors.white)),
                ),
              ]),
              const SizedBox(height: 18),
              _cartao('📈', tituloModulo('grafico'), 'Velas, corpo e pavio, média móvel, indicadores, suporte, resistência e rompimento.', g,
                  () => _modulo1(comecaEm: _prog.modulo == 'grafico' && !g ? _prog.passo : null)),
              const SizedBox(height: 12),
              _cartao('🎮', tituloModulo('partida'), 'Subir ou cair, comprar ou vender, valor, saldo virtual, lucro e prejuízo, cronômetro e encerramento. Com uma partida guiada!', p,
                  _modulo2,
                  aviso: !g && _prog.jaJogou ? null : (!g ? 'Recomendado depois do Módulo 1' : null)),
              const SizedBox(height: 12),
              _cartao('🎯', 'Treino Gráfico', 'Marque o suporte e a resistência em gráficos reais antigos, diga o que vem depois e veja a correção na hora. Pode repetir quanto quiser.', false,
                  () => Navigator.of(context).push(rotaTreino(widget.api))),
              if (_prog.jaJogou && !g)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text('Você já jogou partidas: pode ir direto para o Módulo 2 se quiser.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF7DFFAE), fontWeight: FontWeight.w700)),
                ),
              const SizedBox(height: 18),
              const Text('🔒 O treino usa um saldo fictício de T\$ 10.000. Nada muda no seu saldo, no ranking ou nas suas estatísticas.',
                  textAlign: TextAlign.center, style: TextStyle(color: Colors.white60, fontSize: 12.5)),
            ]),
    );
  }

  Widget _cartao(String ic, String t, String sub, bool feito, VoidCallback f, {String? aviso}) => InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: f,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: decoracaoBalaoEscola(feito),
          child: Row(children: [
            Text(ic, style: const TextStyle(fontFamily: 'Baloo2', fontSize: 34)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFFF7C84A))),
                const SizedBox(height: 3),
                Text(sub, style: const TextStyle(fontSize: 12.5, color: Colors.white70)),
                if (aviso != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(aviso, style: const TextStyle(fontSize: 11.5, color: Color(0xFFBFD3FF)))),
              ]),
            ),
            Icon(feito ? Icons.check_circle_rounded : Icons.play_circle_fill_rounded, color: feito ? const Color(0xFF7DFFAE) : const Color(0xFFF5A623), size: 34),
          ]),
        ),
      );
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
