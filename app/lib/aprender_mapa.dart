import 'dart:math' show max, min;

import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';

import 'personagem/aro_vip.dart';
import 'animacoes.dart';
import 'aprender_mundos.dart' show TopoAprender, textoAprender;
import 'perfil.dart' show imagemAvatar;
import 'treino/alvos.dart';

/// Mapa das lições de um mundo (montado pelas medidas da arte aprovada, 1125 de largura): cada trilha é um mapa com a estrada até o cofre.
/// As setas da placa (ou deslizar) trocam de trilha; trilha com mais de 7 lições vira dois mapas. Nada fica trancado.
class MapaLicoes extends StatefulWidget {
  const MapaLicoes({
    super.key,
    required this.area,
    required this.mundo,
    required this.trilhas,
    required this.erros,
    required this.aoAbrir,
    required this.aoJogar,
    required this.aoRevisar,
    this.resumo,
    this.avatar,
    this.recomendada,
    this.simulado,
    this.aoSimulado,
    this.aoPraticar,
  });
  final String area, mundo;
  final List<Map> trilhas;
  final int erros; // perguntas erradas esperando revisão
  final void Function(Map licao) aoAbrir; // tocou num botão do mapa: mostra as opções da lição
  final void Function(String id) aoJogar; // JOGAR: começa direto
  final VoidCallback aoRevisar;
  final Map? resumo, simulado;
  final Object? avatar, recomendada;
  final VoidCallback? aoSimulado, aoPraticar;

  @override
  State<MapaLicoes> createState() => _MapaLicoesState();
}

/// Um mapa: a trilha e as lições que cabem nele.
typedef _Folha = ({Map trilha, int parte, int partes, List<Map> licoes});

const _ouro = Color(0xFFE5B95C), _marinho = Color(0xFF16233F);

/// Lugares dos botões na estrada, de baixo para cima: centro, largura do botão e largura máxima do nome (medidas da arte).
const _lugares = [
  (563.0, 1518.0, 142.0, 300.0),
  (849.0, 1362.0, 140.0, 290.0),
  (563.0, 1211.0, 150.0, 310.0),
  (316.0, 1076.0, 126.0, 260.0),
  (717.0, 929.0, 120.0, 300.0),
  (541.0, 840.0, 118.0, 220.0),
  (365.0, 725.0, 108.0, 290.0),
];

class _MapaLicoesState extends State<MapaLicoes> {
  int _p = 0;
  bool _indo = true; // sentido da troca, para a animação

  List<_Folha> get _folhas => [
        for (final t in widget.trilhas)
          for (final (i, ls) in partesDaTrilha(((t['licoes'] as List?) ?? const []).whereType<Map>().toList()).indexed)
            (trilha: t, parte: i, partes: partesDaTrilha(((t['licoes'] as List?) ?? const []).whereType<Map>().toList()).length, licoes: ls)
      ];

  static Map? _proxima(List<Map> trilhas) {
    for (final t in trilhas) {
      for (final l in ((t['licoes'] as List?) ?? const []).whereType<Map>()) {
        if (l['estado'] == 'proxima') return l;
      }
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _p = _folhaDaProxima();
  }

  @override
  void didUpdateWidget(MapaLicoes o) {
    super.didUpdateWidget(o);
    // terminou uma lição: o mapa acompanha a próxima
    if (_proxima(o.trilhas)?['id'] != _proxima(widget.trilhas)?['id']) _p = _folhaDaProxima();
    _p = _p.clamp(0, max(0, _folhas.length - 1));
  }

  int _folhaDaProxima() => max(0, _folhas.indexWhere((f) => f.licoes.any((l) => l['estado'] == 'proxima')));

  void _ir(int d) {
    final n = _folhas.length;
    if (n < 2) return;
    setState(() {
      _indo = d > 0;
      _p = (_p + d) % n;
    });
  }

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFF0B1024),
        child: LayoutBuilder(builder: (_, tela) {
          final u0 = tela.maxWidth / 1125;
          final u = min(u0, tela.maxHeight / 1700); // tablet e celular baixo: as peças acompanham a altura
          return Column(children: [
            TopoAprender(u: u, resumo: widget.resumo, voltar: () => Navigator.of(context).maybePop()),
            Expanded(
              child: LayoutBuilder(builder: (_, c) {
                // a arte vai de y=205 (fim do topo) a y=1866 (a barra de baixo); em tela alta ela cresce até 20% e o resto é céu
                final w = c.maxWidth, h = c.maxHeight;
                final sy = min(h / 1661, u0 * 1.2), sx = max(sy, u0);
                Offset no(double x, double y) => Offset(w / 2 + (x - 562.5) * sx, h - (1866 - y) * sy);
                final folhas = _folhas;
                if (folhas.isEmpty) return const SizedBox();
                final f = folhas[_p];
                return GestureDetector(
                  onHorizontalDragEnd: (d) {
                    final v = d.primaryVelocity ?? 0;
                    if (v.abs() > 200) _ir(v < 0 ? 1 : -1);
                  },
                  child: ClipRect(
                    child: Stack(children: [
                      Positioned(
                        left: w / 2 - 562.5 * sx,
                        top: h - 1866 * sy,
                        width: 1125 * sx,
                        height: 2000 * sy,
                        child: Image.asset('assets/aprender/mundos/mapa.webp', fit: BoxFit.fill, errorBuilder: (_, __, ___) => const SizedBox()),
                      ),
                      // cofre: diz o que falta para completar a trilha
                      Positioned.fromRect(
                        rect: Rect.fromPoints(no(480, 470), no(655, 650)),
                        child: Semantics(button: true, label: 'Cofre da trilha', child: GestureDetector(key: const Key('mapa_cofre'), behavior: HitTestBehavior.opaque, onTap: () => _cofre(f.trilha))),
                      ),
                      Positioned.fill(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 260),
                          transitionBuilder: (filho, a) => FadeTransition(
                              opacity: a, child: SlideTransition(position: Tween(begin: Offset(_indo ? 0.08 : -0.08, 0), end: Offset.zero).animate(a), child: filho)),
                          child: KeyedSubtree(key: ValueKey('mapa_$_p'), child: _estrada(f, u, w, no)),
                        ),
                      ),
                      Positioned(top: 40 * u, left: (w - 711 * u) / 2, width: 711 * u, height: 166 * u, child: _placa(f, folhas.length, u)),
                      if (widget.simulado != null) Positioned(top: 214 * u, left: 0, right: 0, child: Center(child: _simulado(u))),
                      Positioned(left: (w - 1022 * u) / 2, width: 1022 * u, height: 164 * u, bottom: 43 * u, child: _painel(u)),
                    ]),
                  ),
                );
              }),
            ),
          ]);
        }),
      );

  // ---------------------------------------------------------------- estrada
  Widget _estrada(_Folha f, double u, double w, Offset Function(double, double) no) {
    final n = f.licoes.length;
    final lugares = [for (final i in lugaresNoMapa(n)) _lugares[i]];
    final temAvatar = '${widget.avatar ?? ''}'.isNotEmpty;
    return Stack(children: [
      // de cima para baixo, para o botão da frente cobrir o de trás; os nomes ficam por cima de todos
      for (var i = n - 1; i >= 0; i--) _botao(f.licoes[i], lugares[i], u, no),
      for (var i = n - 1; i >= 0; i--) _nome(f.licoes[i], lugares[i], u, w, no),
      for (var i = 0; i < n; i++)
        if (temAvatar && f.licoes[i]['estado'] == 'proxima') _marcador(lugares[i], u, no),
    ]);
  }

  Widget _botao(Map l, (double, double, double, double) lugar, double u, Offset Function(double, double) no) {
    final (x, y, larg, _) = lugar;
    final feita = l['estado'] == 'concluida', prox = l['estado'] == 'proxima';
    final c = no(x, y), lw = larg * u, lh = lw * 0.74;
    final img = Image.asset('assets/aprender/mundos/bt_${feita ? 'feita' : prox ? 'atual' : 'livre'}.webp', width: lw, height: lh, fit: BoxFit.fill);
    final peca = Pressionavel(
      key: Key('licao_${l['id']}'),
      aoTocar: () => widget.aoAbrir(l),
      child: Semantics(
        button: true,
        label: '${l['titulo']}, ${feita ? 'concluída' : prox ? 'próxima lição' : 'disponível'}',
        child: Stack(clipBehavior: Clip.none, children: [
          if (prox)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              bottom: 0,
              child: const _Halo(),
            ),
          img,
          if (feita)
            Positioned(
              right: -4 * u,
              top: -12 * u,
              child: Container(
                width: 44 * u,
                height: 44 * u,
                decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF2FAE5B), border: Border.all(color: const Color(0xFF14532D), width: 3 * u)),
                child: Icon(Icons.check_rounded, size: 32 * u, color: Colors.white),
              ),
            ),
        ]),
      ),
    );
    return Positioned(left: c.dx - lw / 2, top: c.dy - lh / 2, width: lw, height: lh, child: prox ? Alvo(id: 'aprender_proxima', child: peca) : peca);
  }

  Widget _nome(Map l, (double, double, double, double) lugar, double u, double w, Offset Function(double, double) no) {
    final (x, y, larg, cabe) = lugar;
    final feita = l['estado'] == 'concluida', prox = l['estado'] == 'proxima';
    final c = no(x, y), lw = cabe * u;
    return Positioned(
      left: (c.dx - lw / 2).clamp(6 * u, w - lw - 6 * u),
      width: lw,
      top: c.dy + (larg * 0.37 + 8) * u,
      child: IgnorePointer(
        child: Center(
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 14 * u, vertical: 6 * u),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10 * u),
              color: feita ? const Color(0xE62B2A2C) : prox ? const Color(0xE6173A33) : const Color(0xE616233F),
              border: Border.all(color: feita ? const Color(0xFF6B5F45) : prox ? const Color(0xFF2E7D55) : const Color(0xFF2F4D80), width: 3 * u),
            ),
            child: Text('${l['titulo']}', maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, textWidthBasis: TextWidthBasis.longestLine, style: textoAprender(28 * u, Colors.white, FontWeight.w600)),
          ),
        ),
      ),
    );
  }

  /// Quem está jogando: o rosto do avatar escolhido, num marcador em cima da lição atual.
  Widget _marcador((double, double, double, double) lugar, double u, Offset Function(double, double) no) {
    final c = no(lugar.$1, lugar.$2), d = 100 * u;
    return Positioned(
      left: c.dx - d / 2,
      top: c.dy - lugar.$3 * 0.30 * u - 122 * u,
      width: d,
      height: 122 * u,
      child: IgnorePointer(
        child: _Sobe(
          child: Stack(alignment: Alignment.topCenter, children: [
            Positioned(bottom: 0, child: CustomPaint(size: Size(34 * u, 32 * u), painter: _Ponta())),
            AroVip(
                de: widget.avatar,
                child: Container(
              key: const Key('mapa_avatar'),
              width: d,
              height: d,
              padding: EdgeInsets.all(6 * u),
              decoration: BoxDecoration(shape: BoxShape.circle, color: _ouro, boxShadow: [BoxShadow(color: const Color(0x99000814), blurRadius: 12 * u, offset: Offset(0, 4 * u))]),
              child: ClipOval(child: ColoredBox(color: const Color(0xFF1B2F57), child: imagemAvatar(widget.avatar))),
            )),
          ]),
        ),
      ),
    );
  }

  void _cofre(Map t) {
    final faltam = ((t['total'] as num?)?.toInt() ?? 0) - ((t['feitas'] as num?)?.toInt() ?? 0);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          duration: const Duration(seconds: 2),
          content: Text(faltam <= 0 ? 'Trilha completa! 🏅 Você concluiu todas as lições.' : 'Conclua mais $faltam ${faltam == 1 ? 'lição' : 'lições'} para completar a trilha.')));
  }

  // ---------------------------------------------------------------- placa
  Widget _placa(_Folha f, int n, double u) {
    final t = f.trilha;
    final titulo = '${t['titulo'] ?? ''}'.replaceFirst('Comece por aqui: ', '');
    final feitas = (t['feitas'] as num?)?.toInt() ?? 0, total = (t['total'] as num?)?.toInt() ?? 0;
    final indicada = widget.recomendada != null && t['id'] == widget.recomendada;
    Widget seta(IconData ic, int d, String fala) => SizedBox(
          width: 112 * u,
          height: double.infinity,
          child: n < 2 ? null : IconButton(key: Key(d > 0 ? 'mapa_depois' : 'mapa_antes'), tooltip: tr(fala), padding: EdgeInsets.zero, onPressed: () => _ir(d), icon: Icon(ic, size: 74 * u, color: _ouro)),
        );
    return DecoratedBox(
      decoration: const BoxDecoration(image: DecorationImage(image: AssetImage('assets/aprender/mundos/placa.webp'), fit: BoxFit.fill)),
      child: Row(children: [
        seta(Icons.chevron_left_rounded, -1, 'Trilha anterior'),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Image.asset('assets/aprender/mundos/ic_${widget.area}.webp', height: 88 * u, errorBuilder: (_, __, ___) => const SizedBox()),
              SizedBox(width: 18 * u),
              Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: 480 * u),
                  child: Text(titulo.toUpperCase(), maxLines: 2, overflow: TextOverflow.ellipsis, style: textoAprender((titulo.length > 16 ? 35 : 44) * u, Colors.white)),
                ),
                Text('${indicada ? '⭐ ' : ''}$feitas de $total ${total == 1 ? 'lição' : 'lições'}${f.partes > 1 ? ' · mapa ${f.parte + 1} de ${f.partes}' : ''}',
                    style: textoAprender(31 * u, const Color(0xFFDDB468), FontWeight.w400)),
              ]),
            ]),
          ),
        ),
        seta(Icons.chevron_right_rounded, 1, 'Próxima trilha'),
      ]),
    );
  }

  Widget _simulado(double u) => Pressionavel(
        key: const Key('mapa_simulado'),
        aoTocar: widget.aoSimulado ?? () {},
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 26 * u, vertical: 12 * u),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), color: _marinho, border: Border.all(color: _ouro, width: 3.5 * u)),
          child: Text('📝 Simulado · ${widget.simulado!['questoes']} perguntas · passa com ${(((widget.simulado!['corte'] as num?) ?? 0.7) * 100).round()}%', style: textoAprender(29 * u, Colors.white, FontWeight.w600)),
        ),
      );

  // ---------------------------------------------------------------- painel de baixo
  Widget _painel(double u) {
    final prox = _proxima(widget.trilhas);
    final (String topo, String nome, String? botao, VoidCallback? acao) = widget.erros > 0
        ? ('REVISÃO PENDENTE', '${widget.erros} ${widget.erros == 1 ? 'pergunta' : 'perguntas'} para acertar', 'REVISAR', widget.aoRevisar)
        : prox != null
            ? ('PRÓXIMA LIÇÃO', '${prox['titulo']}', 'JOGAR', () => widget.aoJogar('${prox['id']}'))
            : widget.aoPraticar != null
                ? ('MUNDO COMPLETO', 'Pratique no Trade Battle', 'JOGAR', widget.aoPraticar)
                : ('MUNDO COMPLETO', 'Toque numa lição para refazer', null, null);
    return Container(
      padding: EdgeInsets.only(left: 36 * u, right: 36 * u),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30 * u),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A2A50), Color(0xFF14213F)]),
        border: Border.all(color: _ouro, width: 4 * u),
        boxShadow: [BoxShadow(color: const Color(0x80000814), blurRadius: 20 * u, offset: Offset(0, 6 * u))],
      ),
      child: Row(children: [
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(topo, style: textoAprender(30 * u, _ouro, FontWeight.w600)),
            SizedBox(height: 4 * u),
            Text(nome, maxLines: nome.length > 28 ? 2 : 1, overflow: TextOverflow.ellipsis, style: textoAprender((nome.length > 28 ? 34 : 43) * u, Colors.white)),
          ]),
        ),
        if (botao != null) ...[
          SizedBox(width: 20 * u),
          Pressionavel(
            key: const Key('mapa_jogar'),
            aoTocar: acao!,
            child: Container(
              width: 241 * u,
              height: 94 * u,
              alignment: Alignment.center,
              padding: EdgeInsets.only(bottom: 8 * u),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20 * u),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, 0.89, 0.9, 1], colors: [Color(0xFFF0C665), Color(0xFFE3B04F), Color(0xFFB07F2C), Color(0xFFB07F2C)]),
              ),
              child: Text(botao, style: textoAprender(38 * u, const Color(0xFF1C2946))),
            ),
          ),
        ],
      ]),
    );
  }
}

/// Divide a trilha em mapas de até 7 lições, do mesmo tamanho (8 vira 4 e 4; 11 vira 6 e 5).
List<List<Map>> partesDaTrilha(List<Map> ls) {
  if (ls.isEmpty) return const [];
  final n = (ls.length / _lugares.length).ceil(), tam = (ls.length / n).ceil();
  return [for (var i = 0; i < ls.length; i += tam) ls.sublist(i, min(i + tam, ls.length))];
}

/// Quais lugares da estrada usar quando há menos de 7 lições: espalhados do começo até perto do cofre.
List<int> lugaresNoMapa(int n) => n <= 1 ? [if (n == 1) 2] : [for (var i = 0; i < n; i++) (i * (_lugares.length - 1) / (n - 1)).round()];

/// Brilho verde da lição atual, pulsando.
class _Halo extends StatefulWidget {
  const _Halo();
  @override
  State<_Halo> createState() => _HaloState();
}

class _HaloState extends State<_Halo> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween(begin: 0.6, end: 1.0).animate(_c),
        child: LayoutBuilder(
          builder: (_, c) => DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.all(Radius.elliptical(c.maxWidth / 2, c.maxHeight / 2)),
              boxShadow: [
                BoxShadow(color: const Color(0xFF7BFFA8), blurRadius: c.maxWidth * 0.06, spreadRadius: c.maxWidth * 0.02),
                BoxShadow(color: const Color(0xB34BEB83), blurRadius: c.maxWidth * 0.2, spreadRadius: c.maxWidth * 0.06),
              ],
            ),
          ),
        ),
      );
}

/// O marcador do jogador flutua de leve.
class _Sobe extends StatefulWidget {
  const _Sobe({required this.child});
  final Widget child;
  @override
  State<_Sobe> createState() => _SobeState();
}

class _SobeState extends State<_Sobe> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      SlideTransition(position: Tween(begin: Offset.zero, end: const Offset(0, -0.06)).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)), child: widget.child);
}

class _Ponta extends CustomPainter {
  @override
  void paint(Canvas c, Size s) => c.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(s.width, 0)
        ..lineTo(s.width / 2, s.height)
        ..close(),
      Paint()..color = _ouro);
  @override
  bool shouldRepaint(_Ponta o) => false;
}
