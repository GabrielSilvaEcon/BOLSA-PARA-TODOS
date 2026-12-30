import 'dart:math';

import 'package:flutter/material.dart' hide Text;

import 'aviso.dart';
import 'idioma/pecas.dart';
import 'package:flutter/services.dart';

import 'animacoes.dart';
import 'api.dart';
import 'aprender_pecas.dart';
import 'grafico_didatico.dart';
import 'recordes.dart';
import 'som.dart';

/// A lição: uma pergunta por vez (escolha, completar, verdadeiro/falso, ordenar, ligar pares, várias respostas), com a barra de progresso,
/// o painel de acerto ou erro com a explicação e, no fim, a comemoração com XP e dias seguidos. Quem corrige e paga XP é o servidor.
class LicaoTela extends StatefulWidget {
  const LicaoTela({super.key, required this.api, required this.licao});
  final Api api;
  final String licao;

  @override
  State<LicaoTela> createState() => _LicaoTelaState();
}

class _LicaoTelaState extends State<LicaoTela> with TickerProviderStateMixin {
  Map<String, dynamic>? _s; // sessão (título, progresso) e exercício atual
  Map<String, dynamic>? _ex;
  Map<String, dynamic>? _retorno; // resposta corrigida (faixa de baixo)
  int _seguidos = 0, _maiorSeq = 0; // respostas certas em sequência nesta lição
  bool _recordeFestejado = false; // a faixa de recorde aparece uma vez por lição (depois só atualiza)
  Map<String, dynamic>? _proximo; // o que veio junto com a correção
  Map<String, dynamic>? _fim;
  Map<String, dynamic>? _cartao; // o cartão curto que abre a lição, antes da 1ª pergunta
  String? _erro;
  bool _ocupado = false;
  // resposta em montagem
  int? _escolha;
  final Set<int> _multi = {};
  bool? _vf;
  final List<String> _ordem = [];
  final Map<String, String> _pares = {};
  String? _parEsq;
  late final AnimationController _tremor = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  @override
  void initState() {
    super.initState();
    _comecar();
  }

  @override
  void dispose() {
    _tremor.dispose();
    super.dispose();
  }

  Future<void> _comecar() async {
    try {
      final r = await widget.api.post('/aprender/licao/${widget.licao}');
      if (mounted) {
        setState(() {
          _s = (r['sessao'] as Map?)?.cast<String, dynamic>();
          _ex = (r['exercicio'] as Map?)?.cast<String, dynamic>();
          _cartao = (r['cartao'] as Map?)?.cast<String, dynamic>();
        });
      }
    } catch (e) {
      if (mounted) setState(() => _erro = e.toString());
    }
  }

  void _limpar() {
    _escolha = null;
    _multi.clear();
    _vf = null;
    _ordem.clear();
    _pares.clear();
    _parEsq = null;
  }

  Object? get _resposta {
    final t = _ex?['tipo'];
    if (t == 'escolha' || t == 'completar') return _escolha;
    if (t == 'multipla') return _multi.isEmpty ? null : (_multi.toList()..sort());
    if (t == 'vf') return _vf;
    if (t == 'ordenar') return (_ordem.length == ((_ex?['itens'] as List?)?.length ?? 0)) ? List<String>.from(_ordem) : null;
    if (t == 'pares') return _pares.length == ((_ex?['esquerda'] as List?)?.length ?? 0) ? Map<String, String>.from(_pares) : null;
    return null;
  }

  Future<void> _verificar() async {
    final r = _resposta;
    if (r == null || _ocupado) return;
    setState(() => _ocupado = true);
    try {
      final res = await widget.api.post('/aprender/responder', {'id': _ex!['id'], 'resposta': r});
      if (!mounted) return;
      final ok = res['ok'] == true;
      ok ? HapticFeedback.lightImpact() : HapticFeedback.heavyImpact();
      Som.tocar(ok ? 'resp_certa' : 'resp_errada');
      _seguidos = ok ? _seguidos + 1 : 0;
      if (_seguidos > _maiorSeq) _maiorSeq = _seguidos;
      final sq = avisoSequencia(_seguidos);
      if (_seguidos >= 3) {
        final n = _seguidos;
        Recordes.bater(Recordes.seqAprender, n.toDouble()).then((bateu) {
          if (!bateu || _recordeFestejado) return;
          _recordeFestejado = true;
          Future.delayed(const Duration(milliseconds: 1500), () {
            if (mounted) mostrarRecorde(context, 'Maior sequência de acertos', '$n seguidas');
          });
        });
      }
      if (sq != null) {
        Future.delayed(const Duration(milliseconds: 650), () {
          if (!mounted) return;
          Som.tocar(sq.$2);
          HapticFeedback.mediumImpact();
        });
      }
      if (!ok) _tremor.forward(from: 0);
      setState(() {
        _retorno = res;
        _proximo = res;
      });
    } catch (e) {
      if (mounted) avisar(context, e.toString(), tom: TomAviso.erro);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  void _continuar() {
    final p = _proximo;
    if (p == null) return;
    setState(() {
      _retorno = null;
      _limpar();
      if (p['fim'] != null) {
        _fim = (p['fim'] as Map).cast<String, dynamic>();
      } else {
        _s = (p['sessao'] as Map?)?.cast<String, dynamic>();
        _ex = (p['exercicio'] as Map?)?.cast<String, dynamic>();
      }
    });
  }

  static const _rotulos = {'escolha': 'ESCOLHA A RESPOSTA', 'completar': 'COMPLETE A FRASE', 'vf': 'VERDADEIRO OU FALSO?', 'ordenar': 'COLOQUE NA ORDEM', 'pares': 'LIGUE OS PARES', 'multipla': 'VÁRIAS RESPOSTAS'};

  static String? _rotulo(Map ex) => ex['banco'] == true ? 'MONTE A FRASE' : (ex['tocar'] == true ? 'TOQUE NO GRÁFICO' : _rotulos[ex['tipo']]);

  @override
  Widget build(BuildContext context) {
    final r = _retorno;
    final z = MediaQuery.sizeOf(context), borda = MediaQuery.paddingOf(context);
    final u = min(z.width / 1125, z.height / 2000);
    if (_fim != null) return Scaffold(backgroundColor: const Color(0xFF152860), body: FimLicao(fim: _fim!, titulo: '${_s?['titulo'] ?? ''}', aoFechar: () => Navigator.of(context).maybePop()));
    return Scaffold(
      backgroundColor: const Color(0xFF152860),
      body: Stack(fit: StackFit.expand, children: [
        FundoLicao(tinta: r == null ? null : (r['ok'] == true ? const Color(0xFF12C46A) : const Color(0xFFC4122E))),
        if (_erro != null)
          Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(padding: EdgeInsets.all(70 * u), child: Text(_erro!, textAlign: TextAlign.center, style: textoAprender(48 * u, Colors.white))),
              BotaoLicao(u: u, texto: 'VOLTAR', aoTocar: () => Navigator.of(context).maybePop()),
            ]),
          )
        else if (_ex == null)
          const Center(child: CircularProgressIndicator())
        else
          Center(
            child: SizedBox(
              width: 1125 * u,
              child: Column(children: [
                SizedBox(height: max(81 * u, borda.top + 14 * u)),
                TopoLicao(u: u, pct: ((_s?['pct'] as num?) ?? 0).toDouble(), feitos: _s?['feitos'] ?? 0, total: _s?['total'] ?? 0, aoFechar: () => Navigator.of(context).maybePop()),
                if (_cartao != null) ...[
                  Expanded(child: _abertura(u, _cartao!)),
                  BotaoLicao(u: u, texto: 'COMEÇAR', aoTocar: () => setState(() => _cartao = null)),
                  SizedBox(height: max(105 * u, borda.bottom + 30 * u)),
                ] else ...[
                Expanded(
                  child: AnimatedBuilder(
                    animation: _tremor,
                    builder: (ctx, f) => Transform.translate(offset: Offset(sin(_tremor.value * pi * 6) * 10 * (1 - _tremor.value), 0), child: f),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      transitionBuilder: (c, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: 0.97, end: 1.0).animate(a), child: c)),
                      child: KeyedSubtree(key: ValueKey('${_ex!['id']}-${r == null ? 'p' : 'r'}'), child: _corpo(u, _ex!, r)),
                    ),
                  ),
                ),
                if (r == null) ...[
                  BotaoLicao(u: u, texto: 'VERIFICAR', ocupado: _ocupado, aoTocar: _resposta != null && !_ocupado ? _verificar : null),
                  SizedBox(height: max(105 * u, borda.bottom + 30 * u)),
                ] else ...[
                  _painel(u, r, z.height),
                  SizedBox(height: max(54 * u, borda.bottom + 14 * u)),
                ],
                ],
              ]),
            ),
          ),
      ]),
    );
  }

  /// Cartão curto que abre a lição: a cena do dia a dia que a pergunta vai explorar.
  Widget _abertura(double u, Map c) => Center(
        child: SingleChildScrollView(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutBack,
            builder: (_, v, f) => Transform.scale(scale: 0.9 + 0.1 * v, child: Opacity(opacity: v.clamp(0.0, 1.0), child: f)),
            child: CustomPaint(
              painter: PintorCaixa(placa: true, raio: 56 * u, larg: 10 * u, borda: bordaOuro, fundo: const [Color(0xFF1E3571), Color(0xFF223A76)], linha: const Color(0xFF30519E), recuo: 24 * u, linhaLarg: 4 * u, brilho: const Color(0x99040814), brilhoTam: 12 * u),
              child: Container(
                width: 919 * u,
                padding: EdgeInsets.fromLTRB(84 * u, 84 * u, 84 * u, 96 * u),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('${c['icone'] ?? '💡'}', style: TextStyle(fontSize: 190 * u, height: 1.2)),
                  SizedBox(height: 26 * u),
                  Text('${c['titulo'] ?? ''}', textAlign: TextAlign.center, style: textoAprender(64 * u, ouroTexto)),
                  SizedBox(height: 34 * u),
                  Text('${c['texto'] ?? ''}', textAlign: TextAlign.center, style: textoAprender(54 * u, Colors.white, FontWeight.w500).copyWith(height: 1.32)),
                ]),
              ),
            ),
          ),
        ),
      );

  /// A pergunta e as opções. Com a correção [r], a placa e as opções ficam mais baixas para o painel caber embaixo.
  Widget _corpo(double u, Map ex, Map? r) {
    final rolagem = ScrollController();
    if (r != null) {
      // tela baixa ou pergunta comprida: rola até as opções pintadas
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (rolagem.hasClients && rolagem.position.maxScrollExtent > 0) {
          rolagem.animateTo(rolagem.position.maxScrollExtent, duration: const Duration(milliseconds: 450), curve: Curves.easeOut);
        }
      });
    }
    final marcar = ex['tipo'] == 'multipla' || ex['tipo'] == 'ordenar';
    final banco = ex['banco'] == true, tocar = ex['tocar'] == true;
    final aviso = r != null ? null : banco ? 'Toque nas palavras na ordem certa' : tocar ? 'Toque no ponto certo' : !marcar ? null : (ex['tipo'] == 'ordenar' ? 'Toque nos itens na ordem certa' : '${ex['instrucao'] ?? ''}'.isEmpty ? 'Marque todas as certas' : '${ex['instrucao']}');
    final pares = ex['tipo'] == 'pares';
    return LayoutBuilder(
      builder: (ctx, c) => SingleChildScrollView(
        controller: rolagem,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: c.maxHeight, minWidth: c.maxWidth),
          child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            SizedBox(height: (r == null ? 70 : 50) * u),
            Column(children: [
              PlacaPergunta(u: u, texto: '${ex['pergunta']}', etiqueta: r == null ? _rotulo(ex) : null, aviso: aviso, compacta: ex['grafico'] is Map && r == null),
              if (ex['grafico'] is Map)
                Padding(padding: EdgeInsets.only(top: 30 * u), child: SizedBox(width: 905 * u, child: GraficoDidatico(
                            u: u,
                            spec: (ex['grafico'] as Map).cast<String, dynamic>(),
                            altura: (tocar ? 560 : (r == null ? 380 : 320)) * u,
                            tocar: tocar,
                            escolhido: _escolha,
                            certo: tocar && r != null ? ((ex['opcoes'] as List?) ?? const []).indexOf(r['certa']) : null,
                            aoTocar: r != null ? null : (i) => setState(() => _escolha = i)))),
              SizedBox(height: (r != null ? 46 : (ex['grafico'] is Map ? 30 : (pares ? 134 : 80))) * u),
              SizedBox(width: 906 * u, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _opcoesDe(u, ex, r))),
            ]),
            SizedBox(height: (r == null ? 40 : (r['ok'] == true ? 104 : 26)) * u),
          ]),
        ),
      ),
    );
  }

  List<Widget> _espacadas(double u, bool baixa, List<Widget> l) => [
        for (final (i, w) in l.indexed) ...[if (i > 0) SizedBox(height: (baixa ? 23 : 39) * u), w],
      ];

  /// As opções da pergunta. Com a correção (`r`), pinta a certa de verde e a escolhida errada de vermelho, e trava tudo.
  List<Widget> _opcoesDe(double u, Map ex, Map? r) {
    final t = ex['tipo'];
    final travado = r != null, acertou = r?['ok'] == true;
    final baixa = travado || ex['grafico'] is Map;
    final certa = '${r?['certa'] ?? ''}';
    final certas = ((r?['certas'] as List?) ?? const []).map((e) => '$e').toSet();
    EstadoOpcao estado(String texto, bool escolhida) {
      if (!travado) return escolhida ? EstadoOpcao.escolhida : EstadoOpcao.livre;
      if (texto == certa || certas.contains(texto)) return EstadoOpcao.certa;
      if (escolhida) return EstadoOpcao.errada;
      return acertou ? EstadoOpcao.livre : EstadoOpcao.apagada;
    }

    if (ex['tocar'] == true) return const []; // a resposta é o ponto tocado no gráfico
    if (ex['banco'] == true) return [_montar(u, ex, travado, certa)];
    if (t == 'escolha' || t == 'completar' || t == 'multipla') {
      final varias = t == 'multipla';
      return _espacadas(u, baixa, [
        for (final (i, o) in ((ex['opcoes'] as List?) ?? const []).indexed)
          OpcaoLicao(
            u: u,
            texto: varias ? tr('$o').replaceFirst(RegExp(r'^[A-E]\) '), '') : '$o', // a letra já aparece ao lado
            marca: String.fromCharCode(65 + i),
            baixa: baixa,
            brilhos: acertou && (varias ? _multi.contains(i) : _escolha == i),
            quadrada: varias,
            estado: estado('$o', varias ? _multi.contains(i) : _escolha == i),
            aoTocar: travado ? null : () => setState(() => varias ? (_multi.contains(i) ? _multi.remove(i) : _multi.add(i)) : _escolha = i),
          ),
      ]);
    }
    if (t == 'vf') {
      return _espacadas(u, baixa, [
        for (final (s, v) in const [('Verdadeiro', true), ('Falso', false)]) OpcaoLicao(u: u, texto: s, marca: tr(s)[0], baixa: baixa, brilhos: acertou && _vf == v, estado: estado(s, _vf == v), aoTocar: travado ? null : () => setState(() => _vf = v)),
      ]);
    }
    if (t == 'ordenar') return _ordenar(u, ex, travado, certa);
    if (t == 'pares') return [_paresW(u, ex, travado, acertou, certa)];
    return const [];
  }

  /// Montar a frase: as palavras tocadas sobem para a linha de cima; tocar nelas devolve ao banco.
  Widget _montar(double u, Map ex, bool travado, String certa) {
    final itens = ((ex['itens'] as List?) ?? const []).cast<String>(), gabarito = certa.split(' → ');
    Widget peca(String t, {required bool usada, required bool naFrase}) {
      final estado = !naFrase ? EstadoOpcao.livre : (!travado ? EstadoOpcao.escolhida : (gabarito.indexOf(t) == _ordem.indexOf(t) ? EstadoOpcao.certa : EstadoOpcao.errada));
      return Opacity(
        opacity: usada ? 0.22 : 1,
        child: Pressionavel(
          key: Key('${naFrase ? 'frase' : 'banco'}_$t'),
          aoTocar: travado || usada ? null : () => setState(() => naFrase ? _ordem.remove(t) : _ordem.add(t)),
          child: CustomPaint(
            painter: molduraOpcao(estado, u, raio: 30, suave: true),
            child: Container(
              constraints: BoxConstraints(minHeight: 118 * u, maxWidth: 860 * u),
              padding: EdgeInsets.symmetric(horizontal: 38 * u, vertical: 28 * u),
              child: Text(t, style: textoAprender(46 * u, Colors.white, FontWeight.w600)),
            ),
          ),
        ),
      );
    }

    return Column(children: [
      Container(
        width: double.infinity,
        constraints: BoxConstraints(minHeight: (travado ? 0 : 320) * u),
        padding: EdgeInsets.only(bottom: 26 * u),
        alignment: Alignment.center,
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: const Color(0xFF4A6BBB), width: 5 * u))),
        child: Wrap(alignment: WrapAlignment.center, spacing: 18 * u, runSpacing: 20 * u, children: [for (final t in _ordem) peca(t, usada: false, naFrase: true)]),
      ),
      if (!travado) ...[
        SizedBox(height: 48 * u),
        Wrap(alignment: WrapAlignment.center, spacing: 18 * u, runSpacing: 20 * u, children: [for (final t in itens) peca(t, usada: _ordem.contains(t), naFrase: false)]),
      ],
    ]);
  }

  /// Colocar na ordem: cada toque dá o próximo número ao item; tocar de novo tira.
  List<Widget> _ordenar(double u, Map ex, bool travado, String certa) {
    final itens = ((ex['itens'] as List?) ?? const []).cast<String>();
    final gabarito = certa.split(' → ');
    return _espacadas(u, travado, [
      for (final i in travado ? _ordem : itens)
        OpcaoLicao(
          u: u,
          texto: i,
          marca: _ordem.contains(i) ? '${_ordem.indexOf(i) + 1}' : '',
          baixa: travado,
          estado: travado
              ? (gabarito.indexOf(i) == _ordem.indexOf(i) ? EstadoOpcao.certa : EstadoOpcao.errada)
              : (_ordem.contains(i) ? EstadoOpcao.escolhida : EstadoOpcao.livre),
          aoTocar: travado ? null : () => setState(() => _ordem.contains(i) ? _ordem.remove(i) : _ordem.add(i)),
        ),
    ]);
  }

  /// Ligar os pares: toca num da esquerda (fica dourado) e depois no par dele; os ligados ficam verdes, unidos por um fio de luz.
  Widget _paresW(double u, Map ex, bool travado, bool acertou, String certa) {
    final esq = ((ex['esquerda'] as List?) ?? const []).cast<String>();
    final dir = ((ex['direita'] as List?) ?? const []).cast<String>();
    final alt = (travado ? 168.0 : (esq.length > 3 ? 190.0 : 232.0)), vao = travado || esq.length > 3 ? 26.0 : 39.0;
    final boas = certa.split('; ').toSet();
    bool bom(String e) => !travado || acertou || boas.contains('$e = ${_pares[e]}');
    EstadoOpcao est(String? e) => e == null ? EstadoOpcao.livre : (bom(e) ? EstadoOpcao.certa : EstadoOpcao.errada);
    Widget bloco(String t, EstadoOpcao e, VoidCallback? f, bool direita) {
      final n = t.length;
      final tam = n > 54 ? 34 : (n > 41 ? 38 : (n > 14 || direita ? 43 : 54));
      return Pressionavel(
        aoTocar: f,
        child: CustomPaint(
          painter: molduraOpcao(e, u, raio: 34, suave: true),
          child: Container(
            width: 383 * u,
            height: alt * u,
            padding: EdgeInsets.all(26 * u),
            alignment: Alignment.center,
            child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: 331 * u, child: Text(t, textAlign: TextAlign.center, style: textoAprender(tam * u, Colors.white, FontWeight.w600).copyWith(height: 1.2)))),
          ),
        ),
      );
    }

    Widget coluna(List<Widget> l) => Column(children: [for (final (i, w) in l.indexed) ...[if (i > 0) SizedBox(height: vao * u), w]]);
    double meio(int i) => (alt / 2 + i * (alt + vao)) * u;
    return Stack(children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.start, children: [
        coluna([
          for (final e in esq)
            bloco(
                e,
                _pares.containsKey(e) ? est(e) : (_parEsq == e ? EstadoOpcao.escolhida : EstadoOpcao.livre),
                travado
                    ? null
                    : () => setState(() {
                          _pares.remove(e);
                          _parEsq = e;
                        }),
                false),
        ]),
        coluna([
          for (final d in dir)
            bloco(
                d,
                est(_pares.entries.where((x) => x.value == d).map((x) => x.key).firstOrNull),
                travado || _parEsq == null
                    ? null
                    : () => setState(() {
                          _pares.removeWhere((k, v) => v == d);
                          _pares[_parEsq!] = d;
                          _parEsq = null;
                        }),
                true),
        ]),
      ]),
      Positioned.fill(
        child: IgnorePointer(
          child: CustomPaint(
            painter: _PintorFios(u, [
              for (final p in _pares.entries) (Offset(380 * u, meio(esq.indexOf(p.key))), Offset(526 * u, meio(dir.indexOf(p.value))), bom(p.key)),
            ]),
          ),
        ),
      ),
    ]);
  }

  /// Painel de baixo depois da resposta: verde com o selo (acertou) ou vinho com a resposta certa (errou).
  Widget _painel(double u, Map r, double altura) {
    final ok = r['ok'] == true;
    final sq = ok ? avisoSequencia(_seguidos) : null;
    final tipo = _ex?['tipo'], certa = '${r['certa'] ?? ''}';
    final resposta = _ex?['tocar'] == true ? 'O ponto certo está em verde.' : _ex?['banco'] == true ? certa.split(' → ').map(tr).join(' ') : switch (tipo) {
      'multipla' => 'As respostas certas estão em verde.',
      'pares' => certa.split('; ').join('\n'),
      'ordenar' => [for (final (i, s) in certa.split(' → ').indexed) '${i + 1}. $s'].join('\n'),
      _ => 'Resposta certa: $certa',
    };
    final longa = tipo == 'pares' || tipo == 'ordenar' || resposta.length > 90;
    final texto = '${r['explicacao'] ?? ''}';
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutBack,
      builder: (_, v, f) => Transform.translate(offset: Offset(0, (1 - v) * 220 * u), child: Opacity(opacity: v.clamp(0.0, 1.0), child: f)),
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
        CustomPaint(
          painter: PintorCaixa(
            raio: 40 * u,
            larg: 7 * u,
            borda: ok ? const [Color(0xFF3CC47F), Color(0xFF2A9B66)] : const [Color(0xFFE0484E), Color(0xFFC23A40)],
            fundo: ok ? const [Color(0xFF0F3A26), Color(0xFF10362A)] : const [Color(0xFF3D0D18), Color(0xFF3C0E18)],
            brilho: ok ? const Color(0x5532D583) : const Color(0x55D0303C),
            brilhoTam: 14 * u,
          ),
          child: SizedBox(
            width: 1021 * u,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(height: (ok ? 104 : 40) * u),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: altura * 0.36),
                child: SingleChildScrollView(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 104 * u),
                    child: Column(children: [
                      Text(ok ? 'MANDOU BEM!' : 'QUASE!', style: textoAprender(70 * u, Colors.white)),
                      if (sq != null)
                        TweenAnimationBuilder<double>(
                          key: ValueKey(_seguidos),
                          tween: Tween(begin: 0, end: 1),
                          duration: const Duration(milliseconds: 650),
                          curve: Curves.elasticOut,
                          builder: (_, v, f) => Transform.scale(scale: v, child: f),
                          child: Text(sq.$1, textAlign: TextAlign.center, style: textoAprender(44 * u, const Color(0xFFFFBC3D))),
                        ),
                      if (!ok) ...[
                        SizedBox(height: 6 * u),
                        Text(resposta, textAlign: TextAlign.center, style: textoAprender((longa ? 38 : 46) * u, const Color(0xFF3CB97C), FontWeight.w600).copyWith(height: 1.25)),
                      ],
                      if (texto.isNotEmpty) ...[
                        SizedBox(height: 10 * u),
                        Text(texto, textAlign: TextAlign.center, style: textoAprender((texto.length > 110 ? 42 : 47) * u, const Color(0xFFF1F5F3), FontWeight.w400).copyWith(height: 1.22)),
                      ],
                      if (!ok) ...[SizedBox(height: 12 * u), Text('Essa pergunta volta no fim da lição.', textAlign: TextAlign.center, style: textoAprender(37 * u, azulClaro, FontWeight.w400))],
                    ]),
                  ),
                ),
              ),
              SizedBox(height: 28 * u),
              BotaoLicao(u: u, texto: 'CONTINUAR', cor: ok ? CorBotao.verde : CorBotao.ouro, aoTocar: _continuar),
              SizedBox(height: 48 * u),
            ]),
          ),
        ),
        if (ok)
          Positioned(
            top: -90 * u,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 700),
              curve: Curves.elasticOut,
              builder: (_, v, f) => Transform.scale(scale: v, child: f),
              child: CustomPaint(
                painter: _PintorClarao(u),
                child: Image.asset('${pecas}selo_certo.webp', width: 186 * u, height: 188 * u),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Os fios de luz que unem os pares.
class _PintorFios extends CustomPainter {
  const _PintorFios(this.u, this.fios);
  final double u;
  final List<(Offset, Offset, bool)> fios;

  @override
  void paint(Canvas c, Size z) {
    for (final (a, b, bom) in fios) {
      final cor = bom ? const Color(0xFF3FE07F) : const Color(0xFFE2484A);
      c.drawLine(a, b, Paint()..color = cor.withValues(alpha: 0.55)..strokeWidth = 16 * u..strokeCap = StrokeCap.round..maskFilter = MaskFilter.blur(BlurStyle.normal, 8 * u));
      c.drawLine(a, b, Paint()..color = cor..strokeWidth = 8 * u..strokeCap = StrokeCap.round);
      c.drawLine(a, b, Paint()..color = Colors.white.withValues(alpha: 0.65)..strokeWidth = 2.5 * u..strokeCap = StrokeCap.round);
    }
  }

  @override
  bool shouldRepaint(_PintorFios o) => true;
}

/// Clarão verde e brilhos atrás do selo.
class _PintorClarao extends CustomPainter {
  const _PintorClarao(this.u);
  final double u;

  @override
  void paint(Canvas c, Size z) {
    final m = z.center(Offset.zero);
    c.drawCircle(m, 84 * u, Paint()..color = const Color(0x8832D583)..maskFilter = MaskFilter.blur(BlurStyle.normal, 26 * u));
    for (final (x, y, r, v) in const [(-112.0, -48.0, 17.0, true), (-124.0, 46.0, 7.0, true), (-98.0, 24.0, 8.0, false), (104.0, -62.0, 8.0, true), (124.0, 34.0, 16.0, true), (90.0, 62.0, 7.0, false)]) {
      PintorEstrelas.estrela(c, m + Offset(x * u, y * u), r * u * 1.2, v ? const Color(0xFF8DF5B4) : const Color(0xFFFFD663));
    }
  }

  @override
  bool shouldRepaint(_PintorClarao o) => false;
}

/// Fim da lição, da revisão e do simulado: medalha, faixa, resultado e os avisos (meta do dia, nível, conquistas).
class FimLicao extends StatefulWidget {
  const FimLicao({super.key, required this.fim, required this.titulo, required this.aoFechar});
  final Map<String, dynamic> fim;
  final String titulo;
  final VoidCallback aoFechar;

  @override
  State<FimLicao> createState() => _FimLicaoState();
}

class _FimLicaoState extends State<FimLicao> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900))..forward();

  @override
  void initState() {
    super.initState();
    Som.tocar(widget.fim['perfeita'] == true ? 'licao_perfeita' : 'licao_fim');
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _fase(double a, double b, [Curve c = Curves.easeOutBack]) => c.transform(((_c.value - a) / (b - a)).clamp(0.0, 1.0));

  /// O fundo e a parte de cima (medalha e faixa) crescem com a altura da tela; o resto acompanha a largura.
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (ctx, k) {
        final w = k.maxWidth, h = k.maxHeight;
        final u = min(w / 1125, h / 2000), s = h / 2000;
        return AnimatedBuilder(animation: _c, builder: (_, __) => widget.fim['simulado'] == true ? _simulado(w, u, s) : _licao(w, u, s));
      });

  /// Fundo na escala da altura (a arte tem 1125 x 2000), para a medalha cair sempre no centro do clarão.
  List<Widget> _fundo(double w, double s, String arte) => [
        const FundoLicao(escuro: 0.7),
        Positioned(left: (w - 1125 * s) / 2, top: 0, width: 1125 * s, height: 2000 * s, child: w > 1127 * s
              // tela larga: as laterais da arte somem aos poucos no fundo
              ? ShaderMask(blendMode: BlendMode.dstIn, shaderCallback: const LinearGradient(colors: [Color(0x00000000), Colors.black, Colors.black, Color(0x00000000)], stops: [0, 0.12, 0.88, 1]).createShader, child: Image.asset('$pecas$arte.webp', fit: BoxFit.fill))
              : Image.asset('$pecas$arte.webp', fit: BoxFit.fill)),
      ];

  Widget _medalha(double w, double s, String arte, double y, double r) => Positioned(
        left: w / 2 - r * s,
        top: (y - r) * s,
        width: 2 * r * s,
        height: 2 * r * s,
        child: Transform.scale(scale: _fase(0, 0.35, Curves.elasticOut), child: Image.asset('$pecas$arte.webp')),
      );

  /// [y] é o meio do texto na arte; [topo] e [alt], a caixa da faixa.
  Widget _faixa(double w, double s, String arte, String texto, Color cor, double larg, double topo, double alt, double tam, double espaco) {
    final f = min(s, w / (larg + 30));
    return Positioned(
      left: w / 2 - larg * f / 2,
      top: (topo + alt / 2) * s - alt * f / 2,
      width: larg * f,
      height: alt * f,
      child: Transform.scale(
        scaleX: _fase(0.18, 0.5),
        child: Stack(alignment: Alignment.topCenter, children: [
          Positioned.fill(child: Image.asset('$pecas$arte.webp', fit: BoxFit.fill)),
          Positioned(top: (alt == 228 ? 76 : 86) * f - tam * 0.7 * f, child: TextoCurvo(texto, raio: 1850 * f, largura: espaco * f, estilo: textoAprender(tam * f, cor))),
        ]),
      ),
    );
  }

  Widget _estrela(double w, double s, double dx, double y, double r, double giro, bool cheia, double inicio) {
    final img = Image.asset('${pecas}ic_xp_g.webp', width: 2 * r * s);
    return Positioned(
      left: w / 2 + dx * s - r * s,
      top: (y - r) * s,
      child: Transform.rotate(
        angle: giro,
        child: Transform.scale(
          scale: _fase(inicio, inicio + 0.25),
          child: cheia ? img : ColorFiltered(colorFilter: const ColorFilter.matrix([0.09, 0.09, 0.03, 0, 14, 0.09, 0.12, 0.04, 0, 22, 0.12, 0.16, 0.06, 0, 42, 0, 0, 0, 1, 0]), child: img),
        ),
      ),
    );
  }

  Widget _licao(double w, double u, double s) {
    final f = widget.fim;
    final revisao = f['revisao'] == true, perfeita = f['perfeita'] == true;
    final certas = (f['acertos_primeira'] as num?)?.toInt() ?? 0, total = (f['total'] as num?)?.toInt() ?? 0;
    final parte = total == 0 ? 1.0 : certas / total;
    final estrelas = perfeita || parte >= 1 ? 3 : (parte >= 0.6 ? 2 : 1);
    final xp = (f['xp'] as num?)?.toInt() ?? 0, dias = (f['ofensiva'] as num?)?.toInt() ?? 0;
    final subiu = (f['nivel_depois'] as num? ?? 0) > (f['nivel_antes'] as num? ?? 0);
    final titulo = revisao ? 'Erros revisados' : widget.titulo;
    final avisos = [
      if (f['meta_nova'] == true) (Image.asset('${pecas}ic_meta.webp'), 'Meta do dia batida!'),
      if (subiu) (Icon(Icons.keyboard_double_arrow_up_rounded, color: const Color(0xFFF7C148)), 'Você subiu para o nível ${f['nivel_depois']}!'),
      for (final c in ((f['conquistas_novas'] as List?) ?? const [])) (Icon(Icons.emoji_events_rounded, color: const Color(0xFFF7C148)), 'Conquista: $c'),
    ];
    final fator = switch (avisos.length) { <= 1 => 1.0, 2 => 0.8, _ => 0.62 }; // vários avisos: faixas menores, para caberem
    Widget quadro(String ic, double larg, String t, double tam) => CartaoOuro(
          u: u,
          raio: 34,
          linha: false,
          child: SizedBox(
            width: 434 * u,
            height: 210 * u,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 30 * u),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(children: [Image.asset('$pecas$ic.webp', width: larg * u), SizedBox(width: 30 * u), Text(t, style: textoAprender(tam * u, Colors.white).copyWith(height: 1.12))]),
              ),
            ),
          ),
        );
    return Stack(children: [
      ..._fundo(w, s, 'fundo_fim'),
      // sombra atrás do nome da lição, onde a estrada passa clara
      Positioned(
        left: 0,
        right: 0,
        top: 960 * s,
        height: 330 * s,
        child: const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00081022), Color(0xA6081022), Color(0xA6081022), Color(0x00081022)], stops: [0, 0.3, 0.68, 1]))),
      ),
      _medalha(w, s, 'medalha_certo', 632, 222),
      _estrela(w, s, -155, 350, 69, -0.17, true, 0.3),
      _estrela(w, s, 0, 300, 85, 0, estrelas > 1, 0.38),
      _estrela(w, s, 155, 350, 69, 0.17, estrelas > 2, 0.46),
      _faixa(w, s, 'faixa_ouro', revisao ? 'REVISÃO CONCLUÍDA!' : (perfeita ? 'LIÇÃO PERFEITA!' : 'LIÇÃO CONCLUÍDA!'), azulEscuro, 845, 769, 233, 76, 590),
      Positioned(
        left: 0,
        right: 0,
        top: 1002 * s,
        bottom: 0,
        child: Column(children: [
          Expanded(
            child: LayoutBuilder(
              builder: (_, c) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: c.maxHeight),
                  child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                    Column(children: [
                      SizedBox(
                        width: 1000 * u,
                        child: Text(titulo, textAlign: TextAlign.center, style: textoAprender((titulo.length > 26 ? 60 : 82) * u, Colors.white).copyWith(shadows: [Shadow(color: const Color(0xCC050A1C), blurRadius: 14 * u)])),
                      ),
                      SizedBox(height: 10 * u),
                      Text('$certas de $total de primeira', style: textoAprender(52 * u, const Color(0xFF9DB6E2), FontWeight.w500).copyWith(shadows: [Shadow(color: const Color(0xCC050A1C), blurRadius: 10 * u)])),
                    ]),
                    Transform.scale(
                      scale: _fase(0.4, 0.65),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        quadro('ic_xp_g', 112, '+${(xp * _fase(0.45, 0.8, Curves.easeOut)).round()} XP', 58),
                        SizedBox(width: 37 * u),
                        quadro('ic_dias_g', 92, '$dias ${dias == 1 ? 'dia' : 'dias'}\n${dias == 1 ? 'seguido' : 'seguidos'}', 52),
                      ]),
                    ),
                    for (final (ic, t) in avisos) Padding(padding: EdgeInsets.symmetric(vertical: 8 * u), child: Transform.scale(scale: _fase(0.6, 0.9), child: FaixaAviso(u: u * fator, icone: ic, texto: t))),
                  ]),
                ),
              ),
            ),
          ),
          SizedBox(height: 20 * u),
          BotaoLicao(u: u, texto: 'CONTINUAR', aoTocar: widget.aoFechar),
          SizedBox(height: max(101 * u, MediaQuery.paddingOf(context).bottom + 30 * u)),
        ]),
      ),
    ]);
  }

  /// Resultado do simulado: acima ou abaixo da nota de corte de referência.
  Widget _simulado(double w, double u, double s) {
    final f = widget.fim;
    final pct = ((f['pct'] as num?) ?? 0).toDouble(), ok = f['aprovado'] == true;
    final v = pct * _fase(0.3, 0.85, Curves.easeOutCubic);
    return Stack(children: [
      ..._fundo(w, s, 'fundo_simulado'),
      Positioned(left: 0, right: 0, top: max(94 * s, MediaQuery.paddingOf(context).top + 10 * u), child: Text(tr('SIMULADO ${f['cert'] ?? ''}'.trim().toUpperCase()).toUpperCase(), textAlign: TextAlign.center, style: textoAprender(56 * u, azulClaro))),
      _medalha(w, s, ok ? 'medalha_simulado' : 'medalha_prata', 535, 226),
      ok
          ? _faixa(w, s, 'faixa_verde', 'ACIMA DA NOTA DE CORTE!', Colors.white, 883, 679, 228, 57, 620)
          : _faixa(w, s, 'faixa_ouro', 'QUASE LÁ!', azulEscuro, 845, 679, 233, 76, 590),
      Positioned(
        left: 0,
        right: 0,
        top: 878 * s,
        bottom: 0,
        child: Column(children: [
          Expanded(
            child: LayoutBuilder(
              builder: (_, c) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: c.maxHeight),
                  child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                    CustomPaint(
                      painter: _PintorAnel(v, u, ok),
                      child: SizedBox(width: 410 * u, height: 410 * u, child: Center(child: Text('${(v * 100).round()}%', style: textoAprender(126 * u, Colors.white)))),
                    ),
                    Column(children: [
                      Text('${f['acertos_primeira']} de ${f['total']} de primeira', style: textoAprender(62 * u, Colors.white)),
                      SizedBox(height: 8 * u),
                      Text('Nota de corte de referência: ${(((f['corte'] as num?) ?? 0.7) * 100).round()}%', style: textoAprender(47 * u, azulClaro, FontWeight.w400)),
                    ]),
                    CartaoOuro(
                      u: u,
                      raio: 34,
                      linha: false,
                      child: SizedBox(
                        width: 905 * u,
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 60 * u, vertical: 32 * u),
                          child: Text(ok ? 'Mandou bem! Continue revisando as trilhas para chegar à prova confiante.' : 'O que você errou foi para a revisão desta prova. Revise e tente de novo amanhã.',
                              textAlign: TextAlign.center, style: textoAprender(47 * u, Colors.white, FontWeight.w400).copyWith(height: 1.2)),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
          SizedBox(height: 14 * u),
          BotaoLicao(u: u, texto: 'CONTINUAR', altura: 134, aoTocar: widget.aoFechar),
          SizedBox(height: 38 * u),
          Text('Conteúdo de estudo, sem vínculo com a ANBIMA.', textAlign: TextAlign.center, style: textoAprender(36 * u, const Color(0xFF94A3C7), FontWeight.w400)),
          SizedBox(height: max(48 * u, MediaQuery.paddingOf(context).bottom + 14 * u)),
        ]),
      ),
    ]);
  }
}

class _PintorAnel extends CustomPainter {
  const _PintorAnel(this.v, this.u, this.ok);
  final double v, u;
  final bool ok;

  @override
  void paint(Canvas c, Size z) {
    final m = z.center(Offset.zero), g = 44 * u, r = z.width / 2 - g / 2;
    final q = Rect.fromCircle(center: m, radius: r);
    Paint t(double l) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = l;
    c.drawCircle(m, z.width / 2, Paint()..color = const Color(0xCC10152B));
    c.drawCircle(m, r, t(g)..color = const Color(0xFF1F3774));
    c.drawCircle(m, r - g / 2, t(5 * u)..color = const Color(0xFF345293));
    c.drawCircle(m, r + g / 2, t(5 * u)..color = const Color(0xFF345293));
    if (v <= 0) return;
    final (a, b, luz) = ok ? (const Color(0xFF55D08B), const Color(0xFF1F8259), const Color(0x6632D583)) : (const Color(0xFFF6C756), const Color(0xFFD18B29), const Color(0x66F0B541));
    c.drawArc(q, -pi / 2, 2 * pi * v, false, t(g)..color = luz..maskFilter = MaskFilter.blur(BlurStyle.normal, 16 * u));
    c.drawArc(q, -pi / 2, 2 * pi * v, false, t(g)..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [a, b]).createShader(Offset.zero & z));
    c.drawArc(q.deflate(g / 2 - 4 * u), -pi / 2, 2 * pi * v, false, t(5 * u)..color = Colors.white.withValues(alpha: 0.35));
  }

  @override
  bool shouldRepaint(_PintorAnel o) => o.v != v || o.ok != ok || o.u != u;
}
