import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'aprender.dart' show AreaTela;
import 'grafico_tela.dart' show rotaTelaCheia;
import 'pecas_ouro.dart';
import 'treino_grafico.dart' show rotaTreino;

/// Nível de linguagem escolhido pelo jogador (vale para todas as partidas, guardado no aparelho). null = o sugerido pelo servidor.
const mentorNiveis = {'iniciante': 'Iniciante', 'intermediario': 'Intermediário', 'avancado': 'Avançado'};
const _nomesNotas = {'tendencia': 'Tendência', 'momento': 'Entrada', 'risco': 'Risco', 'disciplina': 'Disciplina'};

/// Abre a tela do Mentor por cima do resultado da partida.
Future<void> abrirMentor(BuildContext context, Map dados, {Api? api}) =>
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(settings: const RouteSettings(name: rotaTelaCheia), builder: (_) => MentorTela(dados: dados, api: api)));

/// Mentor: como o jogador se saiu na partida, montado no servidor (mentor.py) só com regras sobre o que ele fez. A tela só desenha: a frase,
/// as notas, o ponto de atenção, a lição do nível e o desafio. AULA COMPLETA abre o Aprender em Trading; TREINAR ISSO, o Treino Gráfico.
class MentorTela extends StatefulWidget {
  const MentorTela({super.key, required this.dados, this.api});
  final Map dados;

  /// Sem ela, os dois botões não aparecem.
  final Api? api;

  @override
  State<MentorTela> createState() => _MentorTelaState();
}

class _MentorTelaState extends State<MentorTela> {
  static const _chave = 'mentor_nivel';
  static String? _escolhido; // lembrado entre telas sem reler o aparelho
  Map get dados => widget.dados;

  @override
  void initState() {
    super.initState();
    if (_escolhido != null) return;
    SharedPreferences.getInstance().then((p) {
      final v = p.getString(_chave);
      if (v != null && mentorNiveis.containsKey(v) && mounted) setState(() => _escolhido = v);
    }).catchError((_) {});
  }

  String get _nivel => _escolhido ?? (mentorNiveis.containsKey('${dados['nivel']}') ? '${dados['nivel']}' : 'iniciante');

  void _escolher(String n) {
    setState(() => _escolhido = n);
    SharedPreferences.getInstance().then((p) => p.setString(_chave, n)).catchError((_) => false);
  }

  void _aula() => Navigator.of(context, rootNavigator: true)
      .push(MaterialPageRoute<void>(settings: const RouteSettings(name: rotaTelaCheia), builder: (_) => AreaTela(api: widget.api!, area: 'trading', titulo: 'Trading')));

  void _treinar() => Navigator.of(context, rootNavigator: true).push(rotaTreino(widget.api!));

  @override
  Widget build(BuildContext context) {
    final u = escalaArte(MediaQuery.sizeOf(context).width);
    final at = dados['atencao'], notas = [for (final n in (dados['notas'] is List ? dados['notas'] as List : const [])) if (n is Map) n];
    final licao = '${(dados['licoes'] is Map ? (dados['licoes'] as Map)[_nivel] : null) ?? dados['licao'] ?? ''}', desafio = '${dados['desafio'] ?? ''}';
    final niveis = mentorNiveis.keys.toList();
    final vao = SizedBox(height: 44 * u);
    return Scaffold(
      backgroundColor: fundoNoite,
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF091524), Color(0xFF0B1A2B), Color(0xFF091626)])),
        child: Column(children: [
          TopoOuro(u: u, alt: 322, filhos: [
            Positioned(left: 68 * u, top: 86 * u, child: VoltarOuro(u: u, tam: 136)),
            Positioned(left: 482 * u, top: 80 * u, width: 488 * u, height: 124 * u, child: Semantics(label: 'Mentor', header: true, child: Image.asset('assets/mentor/titulo.webp', filterQuality: FilterQuality.medium))),
          ]),
          Expanded(
            child: LayoutBuilder(
              builder: (_, cs) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: cs.maxHeight),
                  child: Center(
                    child: SizedBox(
                      width: 1312 * u,
                      child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                        SizedBox(height: 28 * u),
                        _fala(u),
                        vao,
                        AbasOuro(
                            u: u,
                            nomes: mentorNiveis.values.toList(),
                            atual: niveis.indexOf(_nivel),
                            alt: 109,
                            tam: 48,
                            folga: 7,
                            chave: 'mentor_nivel',
                            aoTocar: (i) => _escolher(niveis[i])),
                        if (notas.isNotEmpty) ...[SizedBox(height: 54 * u), _notas(notas, u)],
                        if (at is Map) ...[vao, _cartao(u, 'alerta', '${at['titulo']}', '${at['como']}', alerta: true)],
                        if (licao.isNotEmpty) ...[vao, _cartao(u, 'lampada', 'LIÇÃO DO MENTOR', licao)],
                        if (desafio.isNotEmpty) ...[vao, _cartao(u, 'bandeira', 'SEU DESAFIO', desafio, luz: true)],
                        if (widget.api != null) ...[
                          SizedBox(height: 60 * u),
                          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                            BotaoOuro('AULA COMPLETA', key: const Key('mentor_aula'), u: u, larg: 634, alt: 144, tam: 58, azul: true, aoTocar: _aula),
                            BotaoOuro('TREINAR ISSO', key: const Key('mentor_treinar'), u: u, larg: 634, alt: 144, tam: 58, aoTocar: _treinar),
                          ]),
                        ],
                        SizedBox(height: 50 * u + MediaQuery.paddingOf(context).bottom),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _fala(double u) => Row(children: [
        Image.asset('assets/mentor/rosto.webp', width: 262 * u, filterQuality: FilterQuality.medium),
        SizedBox(width: 30 * u),
        Expanded(
          child: CustomPaint(
            painter: _Balao(u),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: 208 * u),
              child: Padding(
                padding: EdgeInsets.fromLTRB(92 * u, 30 * u, 44 * u, 30 * u),
                child: Align(alignment: Alignment.centerLeft, widthFactor: 1, heightFactor: 1, child: Text('${dados['diagnostico'] ?? ''}', style: barlow(_tamFala * u))),
              ),
            ),
          ),
        ),
      ]);

  /// Frase curta fica grande, como na arte; as longas diminuem um pouco para caber em poucas linhas.
  double get _tamFala => '${dados['diagnostico'] ?? ''}'.length <= 70 ? 58 : 48;

  Widget _notas(List<Map> notas, double u) {
    return PainelOuro(
      u: u,
      alt: 456 * u,
      child: Stack(children: [
        Positioned(
          left: 48 * u,
          right: 48 * u,
          top: 30 * u,
          height: 76 * u,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Text('SUAS NOTAS', style: barlow(57.5 * u, forte: true, cor: ouroLetra)),
              SizedBox(width: 24 * u),
              Text('decisões, não lucro', style: barlow(43.5 * u, cor: cinzaLetra)),
            ]),
          ),
        ),
        Positioned(
          left: 22 * u,
          right: 22 * u,
          top: 132 * u,
          bottom: 26 * u,
          child: Row(children: [
            for (final n in notas.take(4))
              Expanded(
                child: Column(children: [
                  SizedBox.square(dimension: 217 * u, child: _Anel(valor: n['valor'] is num ? (n['valor'] as num).round() : null, u: u)),
                  SizedBox(height: 12 * u),
                  SizedBox(height: 56 * u, child: FittedBox(fit: BoxFit.scaleDown, child: Text(_nomesNotas['${n['id']}'] ?? '${n['nome']}', style: barlow(43 * u, cor: cinzaLetra)))),
                ]),
              ),
          ]),
        ),
      ]),
    );
  }

  Widget _cartao(double u, String icone, String titulo, String texto, {bool alerta = false, bool luz = false}) => CustomPaint(
        painter: alerta ? _FundoAlerta(u) : null,
        child: _moldura(
          u,
          alerta,
          luz,
          Padding(
            padding: EdgeInsets.fromLTRB(48 * u, 30 * u, 46 * u, 34 * u),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                SizedBox.square(dimension: 70 * u, child: Image.asset('assets/mentor/$icone.webp', filterQuality: FilterQuality.medium)),
                SizedBox(width: 18 * u),
                Expanded(child: Text(titulo, style: barlow((alerta ? 55.5 : 58.5) * u, forte: true, cor: alerta ? const Color(0xFFFF5F57) : ouroLetra))),
              ]),
              SizedBox(height: 4 * u),
              Text(texto, style: barlow(48 * u, cor: alerta ? const Color(0xFFB9B0B8) : Colors.white)),
            ]),
          ),
        ),
      );

  Widget _moldura(double u, bool alerta, bool luz, Widget filho) =>
      alerta ? SizedBox(width: double.infinity, child: filho) : PainelOuro(u: u, luz: luz, cores: luz ? const [Color(0xFF1C2F40), Color(0xFF16263A)] : null, child: filho);
}

/// Nota de 0 a 100 num anel: verde a partir de 70, amarelo a partir de 40, vermelho abaixo. Sem nota, um traço.
class _Anel extends StatelessWidget {
  const _Anel({required this.valor, required this.u});
  final int? valor;
  final double u;
  @override
  Widget build(BuildContext context) {
    final v = valor, cor = v == null ? cinzaLetra : (v >= 70 ? verdeNum : (v >= 40 ? amareloNum : vermelhoNum));
    return Stack(fit: StackFit.expand, children: [
      Padding(
        padding: EdgeInsets.all(11.5 * u),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: (v ?? 0) / 100),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (_, k, __) => CircularProgressIndicator(value: k, strokeWidth: 23 * u, strokeAlign: 0, strokeCap: StrokeCap.round, color: v == 0 ? Colors.transparent : cor, backgroundColor: const Color(0xFF2B455F)),
        ),
      ),
      Center(child: Text(v == null ? '—' : '$v', textScaler: TextScaler.noScaling, style: barlow(88 * u, forte: true, cor: cor))),
    ]);
  }
}

/// Balão de fala azul, com a ponta virada para o rosto do mentor.
class _Balao extends CustomPainter {
  _Balao(this.u);
  final double u;
  @override
  void paint(Canvas c, Size s) {
    Path forma(double d) {
      final r = Rect.fromLTRB((38 + d) * u, d * u, s.width - d * u, s.height - d * u), m = s.height / 2;
      return Path.combine(
          PathOperation.union,
          Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular((40 - d) * u))),
          Path()
            ..moveTo(r.left + 4 * u, m - (36 - d) * u)
            ..lineTo(d * 1.6 * u, m)
            ..lineTo(r.left + 4 * u, m + (36 - d) * u)
            ..close());
    }

    final a = Offset.zero & s;
    Paint deg(List<Color> l) => Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: l).createShader(a);
    c.drawPath(forma(0).shift(Offset(0, 8 * u)), Paint()..color = const Color(0x80050B16)..maskFilter = MaskFilter.blur(BlurStyle.normal, 11 * u));
    c.drawPath(forma(0), deg(const [Color(0xFFD6B570), Color(0xFFA17F45)]));
    c.drawPath(forma(6), deg(const [Color(0xFF26598A), Color(0xFF1F4C78)]));
  }

  @override
  bool shouldRepaint(_Balao o) => o.u != u;
}

class _FundoAlerta extends CustomPainter {
  _FundoAlerta(this.u);
  final double u;
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s;
    RRect r(double d) => RRect.fromRectAndRadius(a.deflate(d * u), Radius.circular((40 - d) * u));
    c.drawRRect(r(0).shift(Offset(0, 8 * u)), Paint()..color = const Color(0x80050B16)..maskFilter = MaskFilter.blur(BlurStyle.normal, 11 * u));
    c.drawRRect(r(0), Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF9A3538), Color(0xFF7A2A30)]).createShader(a));
    c.drawRRect(r(6), Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF38212E), Color(0xFF2D1E2C)]).createShader(a));
  }

  @override
  bool shouldRepaint(_FundoAlerta o) => o.u != u;
}
