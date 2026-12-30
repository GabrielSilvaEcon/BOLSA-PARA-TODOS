import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';

import 'anuncio.dart';
import 'animacoes.dart' show Conta, Entrada;
import 'api.dart';
import 'aprender.dart' show AreaTela;
import 'mentor_operacoes.dart';
import 'pecas_ouro.dart';
import 'treino_grafico.dart' show rotaTreino;

const _nomesNotas = {'tendencia': 'Leitura', 'momento': 'Entrada', 'risco': 'Risco', 'disciplina': 'Execução'};

/// Abre a tela do Mentor por cima do resultado da partida. [gratis]: consultas grátis que sobraram hoje (nulo = não mostra).
Future<void> abrirMentor(BuildContext context, Map dados, {Api? api, int? gratis}) => Navigator.of(context, rootNavigator: true)
    .push(MaterialPageRoute<void>(builder: (_) => MentorTela(dados: dados, api: api, gratis: gratis)));

/// Consulta o Mentor sobre a partida [pid]: as primeiras do dia são grátis; depois, um vídeo libera cada uma (não se paga com TC).
/// Devolve a análise e quantas grátis sobraram, ou null se a pessoa desistiu. Erro do servidor ou do vídeo sobe para quem chamou.
Future<({Map dados, int gratis})?> consultarMentor(BuildContext context, Api api, String pid,
    {Future<bool> Function({required String bloco, required String conta, String? para})? assistir, Duration pausa = const Duration(seconds: 2)}) async {
  var r = await api.post('/mentor/$pid', {});
  if (r['acabou'] == true) {
    if (!context.mounted) return null;
    final an = r['anuncio'], temVideo = an is Map && an['disponivel'] == true && (assistir != null || anunciosNoAparelho);
    if (!await _acabaramGratis(context, r, temVideo) || !context.mounted) return null;
    final nav = Navigator.of(context, rootNavigator: true);
    final espera = DialogRoute<void>(context: context, barrierDismissible: false, builder: (_) => const PopScope(canPop: false, child: Center(child: CircularProgressIndicator(color: ouroLetra))));
    nav.push(espera);
    try {
      if (!await (assistir ?? assistirAnuncio)(bloco: '${an['bloco']}', conta: '${an['conta']}', para: 'mentor:$pid')) throw ApiErro('Assista até o fim para abrir a análise.');
      // o Google avisa o servidor, que libera esta partida: consulta até chegar
      for (var i = 0; i < 8 && r['mentor'] is! Map; i++) {
        if (i > 0) await Future<void>.delayed(pausa);
        r = await api.post('/mentor/$pid', {});
      }
    } finally {
      if (espera.isActive) nav.removeRoute(espera);
    }
    if (r['mentor'] is! Map) throw ApiErro('Vídeo concluído! A análise abre em instantes: toque de novo daqui a pouco.');
  }
  final m = r['mentor'];
  return m is Map ? (dados: m, gratis: ((r['gratis'] as num?) ?? 0).toInt()) : null;
}

/// As consultas grátis do dia acabaram. true: a pessoa quer assistir ao vídeo.
Future<bool> _acabaramGratis(BuildContext context, Map r, bool temVideo) async {
  final gratis = ((r['gratis_dia'] as num?) ?? 0).toInt();
  return await janelaOuro<bool>(
        context,
        (c, u) => [
          Image.asset('assets/mentor/rosto.webp', width: 260 * u, filterQuality: FilterQuality.medium),
          SizedBox(height: 26 * u),
          Text('CONSULTAR O MENTOR', textAlign: TextAlign.center, style: barlow(74 * u, forte: true, cor: ouroLetra)),
          SizedBox(height: 18 * u),
          Text('Você já usou suas $gratis consultas grátis de hoje. Amanhã você ganha mais $gratis.', textAlign: TextAlign.center, style: barlow(50 * u)),
          SizedBox(height: 44 * u),
          if (temVideo) ...[
            BotaoOuro('ASSISTIR VÍDEO GRÁTIS', key: const Key('mentor_video'), u: u, larg: 1100, alt: 150, tam: 58, aoTocar: () => Navigator.of(c).pop(true)),
            SizedBox(height: 30 * u),
          ],
          BotaoOuro(temVideo ? 'AGORA NÃO' : 'ENTENDI', key: const Key('mentor_nao'), u: u, larg: temVideo ? 1100 : 700, alt: 144, tam: 58, azul: temVideo, aoTocar: () => Navigator.of(c).pop()),
        ],
      ) ??
      false;
}

/// Mentor: como o jogador se saiu na partida, montado no servidor (mentor.py) só com regras sobre o que ele fez. A tela só desenha: a frase,
/// as notas, o principal acerto, o principal erro, o que treinar, a recomendação, cada operação em detalhe e a evolução. AULA COMPLETA abre o Aprender no assunto do erro (Gestão de risco ou Análise técnica); TREINAR ISSO, o Treino Gráfico.
class MentorTela extends StatelessWidget {
  const MentorTela({super.key, required this.dados, this.api, this.gratis});
  final Map dados;
  final int? gratis;

  /// Sem ela, os dois botões não aparecem.
  final Api? api;

  void _aula(BuildContext context) => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(
      builder: (_) => dados['area'] == 'risco' ? AreaTela(api: api!, area: 'risco', titulo: 'Gestão de risco') : AreaTela(api: api!, area: 'tecnica', titulo: 'Análise técnica')));

  void _treinar(BuildContext context) => Navigator.of(context, rootNavigator: true).push(rotaTreino(api!));

  @override
  Widget build(BuildContext context) {
    final u = escalaArte(MediaQuery.sizeOf(context).width);
    final at = dados['atencao'], notas = [for (final n in (dados['notas'] is List ? dados['notas'] as List : const [])) if (n is Map) n];
    final acerto = dados['acerto'], evo = dados['evolucao'], fora = dados['fora'], ops = [for (final o in (dados['ops'] is List ? dados['ops'] as List : const [])) if (o is Map) o];
    final historico = _historico();
    final licao = '${dados['licao'] ?? ''}', desafio = '${dados['desafio'] ?? ''}';
    final vao = SizedBox(height: 58 * u);
    return Scaffold(
      backgroundColor: fundoNoite,
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF112B5E), Color(0xFF132F64), Color(0xFF102B60)])),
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
                        if (acerto is Map) ...[
                          vao,
                          Entrada(ordem: 2, child: _cartao(u, null, 'PRINCIPAL ACERTO', '${acerto['texto']}', sub: '${acerto['titulo']}', icone2: (Icons.check_circle, verdeNum), op: ops.length > 1 ? acerto['op'] : null)),
                        ],
                        if (at is Map) ...[vao, Entrada(ordem: 2, child: _erro(u, at, ops.length > 1 && dados['erro'] is Map ? dados['erro']['op'] : null))],
                        if (evo is Map) ...[vao, Entrada(ordem: 3, child: _cartao(u, null, 'PONTO DE EVOLUÇÃO', '${evo['texto']}', sub: '${evo['titulo']}', icone2: (Icons.trending_up, ouroLetra)))],
                        if (desafio.isNotEmpty) ...[vao, Entrada(ordem: 3, child: _cartao(u, 'bandeira', 'RECOMENDAÇÃO', desafio, luz: true))],
                        if (ops.isNotEmpty) ...[
                          vao,
                          Text('ANÁLISE DA OPERAÇÃO', style: barlow(57.5 * u, forte: true, cor: ouroLetra)),
                          Text('Toque para ver o gráfico, os números e as provas', textAlign: TextAlign.center, style: barlow(43.5 * u, cor: cinzaLetra)),
                          for (final o in ops) ...[SizedBox(height: 28 * u), OperacaoMentor(key: ValueKey('op${o['n']}'), u: u, op: o, aberta: ops.length == 1)],
                        ],
                        if (fora is Map) ...[vao, _cartao(u, null, 'O QUE VOCÊ PODERIA OBSERVAR', '${fora['texto']}', icone2: (Icons.visibility, cinzaLetra))],
                        if (historico.isNotEmpty) ...[vao, _cartao(u, null, 'SEU HISTÓRICO', historico.join('\n'), icone2: (Icons.insights, ouroLetra))],
                        if (licao.isNotEmpty) ...[vao, Entrada(ordem: 4, child: _cartao(u, 'lampada', 'LIÇÃO DO MENTOR', licao))],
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
                child: Align(alignment: Alignment.centerLeft, widthFactor: 1, heightFactor: 1, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final (i, l) in '${dados['diagnostico'] ?? ''}'.split('\n').indexed) Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : 16 * u), child: Text(l, style: barlow(_tamFala * u))),
                ])),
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

  /// O que se repete em várias partidas: hábitos, evolução e ponto forte. Com poucas partidas, diz quantas faltam em vez de concluir.
  List<String> _historico() {
    final p = dados['padroes'];
    if (p is! Map || p['faltam'] is! num) return const [];
    final falta = (p['faltam'] as num).toInt();
    if (falta > 0) return [falta == 1 ? 'Falta 1 partida analisada para o Mentor apontar os seus hábitos.' : 'Faltam $falta partidas analisadas para o Mentor apontar os seus hábitos.'];
    final nums = p['numeros'], foco = p['foco'];
    final linhas = [
      for (final l in [p['habitos'], p['evolucao'], if (nums is Map) nums['notas']])
        for (final x in (l is List ? l.take(2) : const [])) '${x['texto']}',
      if (p['perfil'] is Map) '${p['perfil']['texto']}',
      if (foco is Map && foco['texto'] != dados['desafio']) '${foco['texto']}',
    ];
    return linhas.isEmpty ? const ['Nenhum hábito ruim se repetiu nas suas últimas partidas.'] : linhas;
  }

  /// O erro com a prova, o porquê e o que fazer. As análises antigas só têm o que fazer.
  Widget _erro(double u, Map at, Object? op) => _cartao(u, 'alerta', dados['erro'] is Map ? 'PRINCIPAL ERRO' : '${at['titulo']}', [for (final k in const ['o_que', 'porque', 'como']) if (at[k] != null && (k == 'como' || dados['erro'] is Map)) '${at[k]}'].join('\n'),
      sub: dados['erro'] is Map ? '${at['titulo']}' : null, alerta: true, op: op);

  Widget _cartao(double u, String? icone, String titulo, String texto, {String? sub, (IconData, Color)? icone2, Object? op, bool alerta = false, bool luz = false}) => CustomPaint(
        painter: alerta ? _FundoAlerta(u) : null,
        child: _moldura(
          u,
          alerta,
          luz,
          Padding(
            padding: EdgeInsets.fromLTRB(48 * u, 30 * u, 46 * u, 34 * u),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                SizedBox.square(dimension: 70 * u, child: icone == null ? Icon(icone2!.$1, size: 70 * u, color: icone2.$2) : Image.asset('assets/mentor/$icone.webp', filterQuality: FilterQuality.medium)),
                SizedBox(width: 18 * u),
                Expanded(child: Text(titulo, style: barlow((alerta ? 55.5 : 58.5) * u, forte: true, cor: alerta ? const Color(0xFFFF5F57) : ouroLetra))),
              ]),
              SizedBox(height: 4 * u),
              if (sub != null) Text(sub, style: barlow(52 * u, forte: true)),
              if (op != null) Text('OPERAÇÃO $op', style: barlow(42 * u, forte: true, cor: cinzaLetra)),
              for (final (i, linha) in texto.split('\n').indexed)
                Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : 14 * u), child: Text(linha, style: barlow(48 * u, cor: alerta && (sub == null || i < 2) ? const Color(0xFFB9B0B8) : Colors.white))),
            ]),
          ),
        ),
      );

  Widget _moldura(double u, bool alerta, bool luz, Widget filho) =>
      alerta ? SizedBox(width: double.infinity, child: filho) : PainelOuro(u: u, luz: luz, cores: luz ? const [Color(0xFF2D4877), Color(0xFF243E72)] : null, child: filho);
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
          builder: (k) => CircularProgressIndicator(value: k, strokeWidth: 23 * u, strokeAlign: 0, strokeCap: StrokeCap.round, color: v == 0 ? Colors.transparent : cor, backgroundColor: const Color(0xFF38568D)),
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
    c.drawPath(forma(0), deg(const [Color(0xFFE4B553), Color(0xFFC28F39)]));
    c.drawPath(forma(6), deg(const [Color(0xFF2150A0), Color(0xFF1D4A9B)]));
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
