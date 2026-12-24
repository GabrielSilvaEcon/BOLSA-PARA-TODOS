import 'package:flutter/material.dart';

import 'anuncio.dart';
import 'animacoes.dart' show Conta, Entrada;
import 'api.dart';
import 'aprender.dart' show AreaTela;
import 'grafico_tela.dart' show rotaTelaCheia;
import 'navegacao.dart' show saldoMudou;
import 'pecas_ouro.dart';
import 'treino_grafico.dart' show rotaTreino;

const _nomesNotas = {'tendencia': 'Tendência', 'momento': 'Entrada', 'risco': 'Risco', 'disciplina': 'Disciplina'};

/// Abre a tela do Mentor por cima do resultado da partida. [gratis]: consultas grátis que sobraram hoje (nulo = não mostra).
Future<void> abrirMentor(BuildContext context, Map dados, {Api? api, int? gratis}) => Navigator.of(context, rootNavigator: true)
    .push(MaterialPageRoute<void>(settings: const RouteSettings(name: rotaTelaCheia), builder: (_) => MentorTela(dados: dados, api: api, gratis: gratis)));

/// Consulta o Mentor sobre a partida [pid]: as primeiras do dia são grátis; depois a pessoa escolhe pagar TC ou assistir a um vídeo.
/// Devolve a análise e quantas grátis sobraram, ou null se a pessoa desistiu ou não tem saldo. Erro do servidor ou do vídeo sobe para quem chamou.
Future<({Map dados, int gratis})?> consultarMentor(BuildContext context, Api api, String pid,
    {Future<bool> Function({required String bloco, required String conta, String? para})? assistir, Duration pausa = const Duration(seconds: 2)}) async {
  var r = await api.post('/mentor/$pid', {'pagar': false});
  if (r['precisa_pagar'] == true) {
    if (!context.mounted) return null;
    final an = r['anuncio'], temVideo = an is Map && an['disponivel'] == true && (assistir != null || anunciosNoAparelho);
    final escolha = await _confirmarConsulta(context, r, temVideo);
    if (escolha == 'tc') {
      r = await api.post('/mentor/$pid', {'pagar': true});
      saldoMudou.value++;
    } else if (escolha == 'video' && context.mounted) {
      final nav = Navigator.of(context, rootNavigator: true);
      final espera = DialogRoute<void>(context: context, barrierDismissible: false, builder: (_) => const PopScope(canPop: false, child: Center(child: CircularProgressIndicator(color: ouroLetra))));
      nav.push(espera);
      try {
        if (!await (assistir ?? assistirAnuncio)(bloco: '${an['bloco']}', conta: '${an['conta']}', para: 'mentor:$pid')) throw ApiErro('Assista até o fim para abrir a análise.');
        // o Google avisa o servidor, que libera esta partida: consulta até chegar
        for (var i = 0; i < 8 && r['mentor'] is! Map; i++) {
          if (i > 0) await Future<void>.delayed(pausa);
          r = await api.post('/mentor/$pid', {'pagar': false});
        }
      } finally {
        if (espera.isActive) nav.removeRoute(espera);
      }
      if (r['mentor'] is! Map) throw ApiErro('Vídeo concluído! A análise abre em instantes: toque de novo daqui a pouco.');
    } else {
      return null;
    }
  }
  final m = r['mentor'];
  return m is Map ? (dados: m, gratis: ((r['gratis'] as num?) ?? 0).toInt()) : null;
}

/// 'tc', 'video' ou null (desistiu).
Future<String?> _confirmarConsulta(BuildContext context, Map r, bool temVideo) {
  final preco = ((r['preco'] as num?) ?? 0).toInt(), saldo = ((r['saldo'] as num?) ?? 0).toInt(), gratis = ((r['gratis_dia'] as num?) ?? 0).toInt();
  final falta = preco - saldo;
  return janelaOuro<String>(
    context,
    (c, u) => [
      Image.asset('assets/mentor/rosto.webp', width: 260 * u, filterQuality: FilterQuality.medium),
      SizedBox(height: 26 * u),
      Text('CONSULTAR O MENTOR', textAlign: TextAlign.center, style: barlow(74 * u, forte: true, cor: ouroLetra)),
      SizedBox(height: 18 * u),
      Text('Você já usou suas $gratis consultas grátis de hoje. Amanhã você ganha mais $gratis.', textAlign: TextAlign.center, style: barlow(50 * u)),
      SizedBox(height: 34 * u),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Image.asset('assets/moedas/tc.webp', width: 96 * u, filterQuality: FilterQuality.medium),
        SizedBox(width: 20 * u),
        Text('$preco TC', key: const Key('mentor_preco'), style: barlow(84 * u, forte: true)),
      ]),
      SizedBox(height: 10 * u),
      Text(falta > 0 ? 'Seu saldo: $saldo TC · faltam $falta' : 'Seu saldo: $saldo TC', style: barlow(46 * u, cor: falta > 0 ? vermelhoNum : cinzaLetra)),
      SizedBox(height: 40 * u),
      if (temVideo) ...[
        BotaoOuro('ASSISTIR VÍDEO GRÁTIS', key: const Key('mentor_video'), u: u, larg: 1100, alt: 150, tam: 58, aoTocar: () => Navigator.of(c).pop('video')),
        SizedBox(height: 30 * u),
      ],
      if (falta > 0)
        BotaoOuro(temVideo ? 'AGORA NÃO' : 'ENTENDI', key: const Key('mentor_nao'), u: u, larg: temVideo ? 1100 : 700, alt: 144, tam: 58, azul: temVideo, aoTocar: () => Navigator.of(c).pop())
      else
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          BotaoOuro('AGORA NÃO', key: const Key('mentor_nao'), u: u, larg: 530, alt: 144, tam: 54, azul: true, aoTocar: () => Navigator.of(c).pop()),
          BotaoOuro('PAGAR $preco TC', key: const Key('mentor_pagar'), u: u, larg: 530, alt: 144, tam: 54, azul: temVideo, aoTocar: () => Navigator.of(c).pop('tc')),
        ]),
    ],
  );
}

/// Mentor: como o jogador se saiu na partida, montado no servidor (mentor.py) só com regras sobre o que ele fez. A tela só desenha: a frase,
/// as notas, o ponto de atenção, a lição e o desafio. AULA COMPLETA abre o Aprender em Trading; TREINAR ISSO, o Treino Gráfico.
class MentorTela extends StatelessWidget {
  const MentorTela({super.key, required this.dados, this.api, this.gratis});
  final Map dados;
  final int? gratis;

  /// Sem ela, os dois botões não aparecem.
  final Api? api;

  void _aula(BuildContext context) => Navigator.of(context, rootNavigator: true)
      .push(MaterialPageRoute<void>(settings: const RouteSettings(name: rotaTelaCheia), builder: (_) => AreaTela(api: api!, area: 'trading', titulo: 'Trading')));

  void _treinar(BuildContext context) => Navigator.of(context, rootNavigator: true).push(rotaTreino(api!));

  @override
  Widget build(BuildContext context) {
    final u = escalaArte(MediaQuery.sizeOf(context).width);
    final at = dados['atencao'], notas = [for (final n in (dados['notas'] is List ? dados['notas'] as List : const [])) if (n is Map) n];
    final licao = '${dados['licao'] ?? ''}', desafio = '${dados['desafio'] ?? ''}';
    final vao = SizedBox(height: 58 * u);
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
                        Entrada(ordem: 0, child: _fala(u)),
                        if (notas.isNotEmpty) ...[SizedBox(height: 54 * u), Entrada(ordem: 1, child: _notas(notas, u))],
                        if (at is Map) ...[vao, Entrada(ordem: 2, child: _cartao(u, 'alerta', '${at['titulo']}', '${at['como']}', alerta: true))],
                        if (licao.isNotEmpty) ...[vao, Entrada(ordem: 3, child: _cartao(u, 'lampada', 'LIÇÃO DO MENTOR', licao))],
                        if (desafio.isNotEmpty) ...[vao, Entrada(ordem: 4, child: _cartao(u, 'bandeira', 'SEU DESAFIO', desafio, luz: true))],
                        if (api != null) ...[
                          SizedBox(height: 60 * u),
                          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                            BotaoOuro('AULA COMPLETA', key: const Key('mentor_aula'), u: u, larg: 634, alt: 144, tam: 58, azul: true, aoTocar: () => _aula(context)),
                            BotaoOuro('TREINAR ISSO', key: const Key('mentor_treinar'), u: u, larg: 634, alt: 144, tam: 58, aoTocar: () => _treinar(context)),
                          ]),
                        ],
                        if (gratis != null) ...[
                          SizedBox(height: 40 * u),
                          Text(gratis == 0 ? 'Suas consultas grátis de hoje acabaram' : gratis == 1 ? 'Você ainda tem 1 consulta grátis hoje' : 'Você ainda tem $gratis consultas grátis hoje',
                              key: const Key('mentor_gratis'), textAlign: TextAlign.center, style: barlow(46 * u, cor: cinzaLetra)),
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
  static const _tempo = Duration(milliseconds: 1300);
  final int? valor;
  final double u;
  @override
  Widget build(BuildContext context) {
    final v = valor, cor = v == null ? cinzaLetra : (v >= 70 ? verdeNum : (v >= 40 ? amareloNum : vermelhoNum));
    return Stack(fit: StackFit.expand, children: [
      Padding(
        padding: EdgeInsets.all(11.5 * u),
        child: Conta(
          (v ?? 0) / 100,
          tempo: _tempo,
          builder: (k) => CircularProgressIndicator(value: k, strokeWidth: 23 * u, strokeAlign: 0, strokeCap: StrokeCap.round, color: v == 0 ? Colors.transparent : cor, backgroundColor: const Color(0xFF2B455F)),
        ),
      ),
      Center(child: Conta(v ?? 0, tempo: _tempo, builder: (k) => Text(v == null ? '—' : '${k.round()}', textScaler: TextScaler.noScaling, style: barlow(88 * u, forte: true, cor: cor)))),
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
