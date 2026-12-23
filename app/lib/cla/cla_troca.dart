import 'dart:math';

import 'package:flutter/material.dart';

import '../animacoes.dart' show Pressionavel;
import '../api.dart';
import '../carta_setup.dart' show IlustracaoSetup;
import '../grafico_carta.dart';
import '../perfil_pecas.dart' show TextoOuro, rubik;
import '../revelacao.dart' show Premio, TipoPremio, revelarPremios;
import '../som.dart';

/// Um setup na moldura azul: o gráfico do sinal em cima e o nome na faixa de baixo (290 x 405 na arte aprovada).
class SetupMoldura extends StatelessWidget {
  const SetupMoldura({super.key, required this.s, required this.larg, this.acesa = false, this.apagada = false});
  final Map<String, dynamic> s;
  final double larg;
  final bool acesa, apagada;

  static const proporcao = 405 / 290;

  @override
  Widget build(BuildContext context) {
    final v = larg / 290;
    return Opacity(
      opacity: apagada ? .45 : 1,
      child: Container(
        width: larg,
        height: larg * proporcao,
        padding: EdgeInsets.all(12 * v),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20 * v),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF9CC4E2), Color(0xFF5F8DB5), Color(0xFF7FA9CB)]),
          border: Border.all(color: acesa ? const Color(0xFFF1CC67) : const Color(0xFF2B527C), width: (acesa ? 4 : 2) * v),
          boxShadow: [acesa ? BoxShadow(color: const Color(0xB3F1C75A), blurRadius: 26 * v, spreadRadius: 3 * v) : BoxShadow(color: const Color(0x99060C1A), blurRadius: 12 * v, offset: Offset(0, 7 * v))],
        ),
        child: Container(
          padding: EdgeInsets.fromLTRB(9 * v, 9 * v, 9 * v, 0),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(10 * v), color: const Color(0xFF14294B)),
          child: Column(children: [
            Expanded(
              child: Container(
                width: double.infinity,
                clipBehavior: Clip.hardEdge,
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFF6E9CC6), width: 2.5 * v),
                  gradient: const RadialGradient(radius: .75, colors: [Color(0xFF2B6596), Color(0xFF1A3C68), Color(0xFF162E55)]),
                ),
                child: SinalGrande.tem('${s['id']}') ? CustomPaint(size: Size.infinite, painter: SinalGrande('${s['id']}')) : LayoutBuilder(builder: (_, c) {
                  final w = c.maxWidth * 1.3;
                  return OverflowBox(
                    minWidth: w,
                    maxWidth: w,
                    minHeight: w * 102 / 168,
                    maxHeight: w * 102 / 168,
                    alignment: const Alignment(.75, 0),
                    child: CustomPaint(painter: GraficoCarta('${s['id']}', tela: TelaGrafico.mini)),
                  );
                }),
              ),
            ),
            Container(
              height: 64 * v,
              width: double.infinity,
              alignment: Alignment.center,
              padding: EdgeInsets.symmetric(horizontal: 8 * v),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF1E416E), Color(0xFF2D628F), Color(0xFF1E416E)]),
                border: Border.symmetric(horizontal: BorderSide(color: const Color(0xFF4F83B4), width: 2.5 * v)),
              ),
              child: FittedBox(fit: BoxFit.scaleDown, child: Text('${s['nome'] ?? ''}', maxLines: 1, textScaler: TextScaler.noScaling, style: rubik(37 * v, p: FontWeight.w500, sombra: [Shadow(color: const Color(0xCC081226), blurRadius: 3 * v, offset: Offset(0, 2 * v))]))),
            ),
            SizedBox(height: 11 * v),
          ]),
        ),
      ),
    );
  }
}

/// Os blocos do padrão, grandes: os do sinal em destaque e os vizinhos mais apagados.
class SinalGrande extends CustomPainter {
  const SinalGrande(this.id, {this.margem = .13});
  final String id;
  final double margem; // sobra em cima e embaixo

  static bool tem(String id) => IlustracaoSetup.padraoDe(id) != null || const {'martelo', 'estrela_cadente', 'engolfo_alta'}.contains(id);

  @override
  void paint(Canvas c, Size s) {
    final (a, b, _) = GraficoCarta.sinalDe(id);
    final todos = IlustracaoSetup.velasDe(id)!;
    final de = max(0, a - 1), v = todos.sublist(de, min(todos.length, b + 2));
    final alto = v.map((e) => e[1]).reduce(max), baixo = v.map((e) => e[2]).reduce(min);
    final passo = s.width * .92 / v.length, corpo = min(passo * .62, s.width * .2), h = s.height * (1 - 2 * margem);
    double y(double p) => s.height * margem + (alto - p) / (alto - baixo) * h;
    for (var i = 0; i < v.length; i++) {
      final x = s.width * .04 + passo * (i + .5), alta = v[i][3] >= v[i][0], sinal = de + i >= a && de + i <= b, op = sinal ? 1.0 : .38;
      final cor = alta ? const Color(0xFF3FBF63) : const Color(0xFFE5484A), borda = alta ? const Color(0xFF145C31) : const Color(0xFF7C1A24);
      final pavio = corpo * .17, y0 = y(max(v[i][0], v[i][3])), y1 = max(y(min(v[i][0], v[i][3])), y0 + corpo * .28);
      final linha = RRect.fromLTRBR(x - pavio / 2, y(v[i][1]), x + pavio / 2, y(v[i][2]), Radius.circular(pavio / 2));
      final bloco = RRect.fromLTRBR(x - corpo / 2, y0, x + corpo / 2, y1, Radius.circular(corpo * .1));
      final contorno = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = corpo * .1
        ..color = borda.withValues(alpha: op);
      if (sinal) {
        c.drawRRect(bloco.inflate(corpo * .12), Paint()
          ..color = cor.withValues(alpha: .55)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, corpo * .28));
      }
      c.drawRRect(linha, contorno);
      c.drawRRect(linha, Paint()..color = cor.withValues(alpha: op));
      c.drawRRect(bloco, contorno);
      c.drawRRect(bloco, Paint()..shader = LinearGradient(colors: [Color.lerp(cor, Colors.white, .22)!.withValues(alpha: op), cor.withValues(alpha: op), Color.lerp(cor, Colors.black, .18)!.withValues(alpha: op)]).createShader(bloco.outerRect));
    }
  }

  @override
  bool shouldRepaint(SinalGrande o) => o.id != id;
}

/// O pop-up "TROCAR SETUP". Devolve a resposta do servidor (a lista de propostas nova) se a pessoa propôs ou cancelou.
Future<Map<String, dynamic>?> abrirTroca(BuildContext context, Api api, String clanId) =>
    showDialog<Map<String, dynamic>>(context: context, barrierColor: const Color(0xCC060D1C), builder: (_) => TrocaSetup(api: api, clanId: clanId));

class TrocaSetup extends StatefulWidget {
  const TrocaSetup({super.key, required this.api, required this.clanId});
  final Api api;
  final String clanId;

  @override
  State<TrocaSetup> createState() => _TrocaSetupState();
}

class _TrocaSetupState extends State<TrocaSetup> {
  Map<String, dynamic>? _d;
  String? _erro, _da, _quer;
  bool? _escolhendo; // true = o que dou, false = o que quero, nulo = o resumo da troca
  bool _ocupado = false;

  String get _url => '/clas/${widget.clanId}/trocas';
  List<Map<String, dynamic>> _lista(String k) => ((_d?[k] as List?) ?? const []).cast<Map>().map((m) => m.cast<String, dynamic>()).toList();
  Map<String, dynamic>? _acha(String k, String? id) => _lista(k).where((s) => s['id'] == id).firstOrNull;
  static int _tenho(Map s) => ((s['tenho'] as num?) ?? 0).toInt();

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.api.get('$_url/opcoes');
      if (!mounted) return;
      setState(() {
        _d = r;
        _erro = null;
        final dar = _lista('dar')..sort((a, b) => _tenho(b).compareTo(_tenho(a)));
        _da = dar.firstOrNull?['id'] as String?;
      });
    } catch (e) {
      if (mounted) setState(() => _erro = _limpo(e));
    }
  }

  static String _limpo(Object e) => '$e'.replaceFirst('Exception: ', '');

  Future<void> _enviar(String rota, [Map<String, dynamic>? corpo]) async {
    if (_ocupado) return;
    setState(() {
      _ocupado = true;
      _erro = null;
    });
    try {
      final r = await widget.api.post(rota, corpo);
      Som.tocar('ativar');
      if (mounted) Navigator.of(context).pop(r);
    } catch (e) {
      Som.tocar('erro');
      if (mounted) {
        setState(() {
          _ocupado = false;
          _erro = _limpo(e);
        });
      }
    }
  }

  void _marca(String id) => setState(() {
        if (_escolhendo == true) {
          _da = id;
          if (_quer == id) _quer = null;
        } else {
          _quer = id;
        }
        _escolhendo = null;
        _erro = null;
        Som.tocar('tique');
      });

  @override
  Widget build(BuildContext context) => Material(
        type: MaterialType.transparency,
        child: SafeArea(
          child: LayoutBuilder(builder: (_, z) {
            final u = min(min(z.maxWidth, 520.0) / 1125, z.maxHeight / 1130);
            return Center(
              child: MediaQuery.withNoTextScaling(
                child: SizedBox(
                  key: const Key('troca_popup'),
                  width: 1125 * u,
                  height: 1080 * u, // a arte vai de y 525 (topo da fita) a 1605 (base do painel)
                  child: Stack(clipBehavior: Clip.none, children: [
                    _em(u, 72, 603, 983, 998, GestureDetector(onTap: () {}, child: CustomPaint(painter: _Painel(u, dividido: _escolhendo == null && _d != null)))),
                    ..._conteudo(u),
                    _em(u, 180, 522, 765, 156, Image.asset('assets/cla/troca_fita.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
                    _em(u, 300, 545, 526, 82, Center(child: FittedBox(fit: BoxFit.scaleDown, child: _TituloFita('TROCAR SETUP', u: u)))),
                    _em(u, 990, 570, 98, 98, _Fechar(u: u, aoTocar: () => Navigator.of(context).pop())),
                  ]),
                ),
              ),
            );
          }),
        ),
      );

  /// Posição na arte (x, y, largura, altura).
  Widget _em(double u, double x, double y, double w, double h, Widget f) => Positioned(left: x * u, top: (y - 525) * u, width: w * u, height: h * u, child: f);

  List<Widget> _conteudo(double u) {
    if (_d == null) {
      return [_em(u, 120, 760, 887, 700, Center(child: _erro == null ? const CircularProgressIndicator(color: Color(0xFFE4C069)) : _recado(u, _erro!, 'TENTAR DE NOVO', _carregar)))];
    }
    if (_d!['aberta'] != null) {
      return [_em(u, 120, 760, 887, 700, Center(child: _recado(u, 'Você já tem uma proposta esperando no bate-papo. Se cancelar, seu setup volta na hora.', 'CANCELAR PROPOSTA', () => _enviar('$_url/cancelar'), chave: 'troca_cancelar')))];
    }
    if (_lista('dar').isEmpty) {
      return [_em(u, 120, 760, 887, 700, Center(child: _recado(u, 'Para trocar, você precisa de um setup repetido. Eles vêm nos cofres, na liga e no Passe.', 'ENTENDI', () => Navigator.of(context).pop())))];
    }
    return _escolhendo == null ? _resumo(u) : _escolha(u);
  }

  Widget _recado(double u, String t, String botao, VoidCallback aoTocar, {String? chave}) => Column(mainAxisSize: MainAxisSize.min, children: [
        Text(t, textAlign: TextAlign.center, style: rubik(42 * u)),
        SizedBox(height: 60 * u),
        SizedBox(width: 560 * u, height: 110 * u, child: BotaoTroca(botao, key: chave == null ? null : Key(chave), u: u, aoTocar: _ocupado ? null : aoTocar)),
        if (_d != null && _erro != null) Padding(padding: EdgeInsets.only(top: 30 * u), child: Text(_erro!, textAlign: TextAlign.center, style: rubik(33 * u, cor: const Color(0xFFFF9A93)))),
      ]);

  List<Widget> _resumo(double u) {
    final da = _acha('dar', _da), quer = _acha('querer', _quer);
    Widget rotulo(String t) => Center(child: Text(t, style: rubik(40 * u, p: FontWeight.w500, sombra: [Shadow(color: const Color(0x99060C1A), blurRadius: 4 * u, offset: Offset(0, 2 * u))])));
    Widget carta(Map<String, dynamic>? s, bool dar) => Semantics(
          button: true,
          label: '${dar ? 'Você dá' : 'Você quer'}: ${s?['nome'] ?? 'escolher'}',
          excludeSemantics: true,
          child: Pressionavel(
            aoTocar: () => setState(() => _escolhendo = dar),
            child: Transform.rotate(angle: (dar ? -2.2 : 2.2) * pi / 180, child: s == null ? _Vaga(u: u) : SetupMoldura(s: s, larg: 290 * u, acesa: !dar)),
          ),
        );
    return [
      _em(u, 130, 725, 330, 54, rotulo('VOCÊ DÁ')),
      _em(u, 665, 725, 330, 54, rotulo('VOCÊ QUER')),
      _em(u, 151, 805, 290, 405, KeyedSubtree(key: const Key('troca_da'), child: carta(da, true))),
      _em(u, 684, 805, 290, 405, KeyedSubtree(key: const Key('troca_quer'), child: carta(quer, false))),
      if (da != null) _em(u, 373, 780, 82, 82, _Quantos('x${_tenho(da)}', u: u)),
      if (quer != null) _em(u, 918, 786, 82, 82, _Quantos(quer['dono'] == true ? 'x${_tenho(quer)}' : 'novo', u: u)),
      _em(u, 440, 885, 245, 245, IgnorePointer(child: CustomPaint(painter: _Faiscas()))),
      _em(u, 474, 918, 176, 176, IgnorePointer(child: Image.asset('assets/cla/troca_moeda.webp', filterQuality: FilterQuality.medium))),
      _em(u, 195, 1244, 211, 80, BotaoTroca('MUDAR', key: const Key('troca_mudar_da'), u: u, azul: true, aoTocar: () => setState(() => _escolhendo = true))),
      _em(u, 719, 1244, 211, 80, BotaoTroca(quer == null ? 'ESCOLHER' : 'MUDAR', key: const Key('troca_mudar_quer'), u: u, azul: true, aoTocar: () => setState(() => _escolhendo = false))),
      _em(u, 337, 1383, 451, 112, BotaoTroca('PROPOR TROCA', key: const Key('troca_propor'), u: u, aoTocar: da == null || quer == null || _ocupado ? null : () => _enviar(_url, {'da': _da, 'quer': _quer}))),
      _em(
        u,
        110,
        1506,
        907,
        70,
        Center(
          child: _erro != null
              ? Text(_erro!, key: const Key('troca_erro'), textAlign: TextAlign.center, maxLines: 2, style: rubik(28 * u, cor: const Color(0xFFFF9A93)))
              : Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.schedule_rounded, size: 40 * u, color: const Color(0xFFD9BE85)),
                  SizedBox(width: 10 * u),
                  Text('Vale por ${_d!['horas'] ?? 24} horas', style: rubik(34 * u, cor: const Color(0xFFD9BE85))),
                ]),
        ),
      ),
    ];
  }

  List<Widget> _escolha(double u) {
    final dar = _escolhendo!, itens = _lista(dar ? 'dar' : 'querer').where((s) => dar || s['id'] != _da).toList();
    return [
      _em(
        u,
        110,
        700,
        907,
        80,
        Stack(alignment: Alignment.center, children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(key: const Key('troca_voltar'), padding: EdgeInsets.zero, tooltip: 'Voltar', onPressed: () => setState(() => _escolhendo = null), icon: Icon(Icons.chevron_left_rounded, size: 76 * u, color: const Color(0xFFE4C069))),
          ),
          TextoOuro(dar ? 'O QUE VOCÊ DÁ?' : 'O QUE VOCÊ QUER?', tam: 42 * u),
        ]),
      ),
      _em(
        u,
        100,
        790,
        927,
        780,
        GridView.builder(
          key: ValueKey('troca_lista_$dar'),
          padding: EdgeInsets.fromLTRB(16 * u, 22 * u, 16 * u, 16 * u),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 26 * u, crossAxisSpacing: 24 * u, childAspectRatio: 1 / SetupMoldura.proporcao),
          itemCount: itens.length,
          itemBuilder: (_, i) {
            final s = itens[i], marcada = s['id'] == (dar ? _da : _quer);
            return Semantics(
              button: true,
              selected: marcada,
              child: Pressionavel(
                key: Key('troca_opcao_${s['id']}'),
                aoTocar: () => _marca('${s['id']}'),
                child: LayoutBuilder(
                  builder: (_, c) => Stack(clipBehavior: Clip.none, children: [
                    SetupMoldura(s: s, larg: c.maxWidth, acesa: marcada),
                    Positioned(right: -8 * u, top: -14 * u, width: 68 * u, height: 68 * u, child: _Quantos(s['dono'] == true ? 'x${_tenho(s)}' : 'novo', u: u * .83)),
                  ]),
                ),
              ),
            );
          },
        ),
      ),
    ];
  }
}

/// Uma proposta no meio do bate-papo: o que a pessoa oferece, o que quer e o botão TROCAR (ou CANCELAR, na própria).
class CartaoTroca extends StatelessWidget {
  const CartaoTroca({super.key, required this.t, required this.nome, required this.u, required this.aoTocar, this.ocupado = false});
  final Map<String, dynamic> t;
  final String nome;
  final double u;
  final bool ocupado;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final meu = t['meu'] == true, posso = t['posso'] == true;
    Widget lado(String rot, Object? s) {
      final id = '${(s as Map?)?['id']}';
      return Container(
        width: 337 * u,
        height: 256 * u,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26 * u),
          border: Border.all(color: const Color(0xFF2D6285), width: 4 * u),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF234661), Color(0xFF1F3D5A)]),
        ),
        child: Column(children: [
          SizedBox(height: 14 * u),
          Text(rot, style: rubik(31 * u, p: FontWeight.w500, cor: const Color(0xFF7F9FB9))),
          SizedBox(height: 7 * u),
          SizedBox(
            width: SinalGrande.tem(id) ? 170 * u : 210 * u,
            height: 124 * u,
            child: SinalGrande.tem(id) ? CustomPaint(painter: SinalGrande(id, margem: .03)) : CustomPaint(painter: GraficoCarta(id, tela: TelaGrafico.mini)),
          ),
          Expanded(child: Center(child: Padding(padding: EdgeInsets.symmetric(horizontal: 14 * u), child: FittedBox(fit: BoxFit.scaleDown, child: Text('${s?['nome'] ?? ''}', maxLines: 1, style: rubik(35 * u, p: FontWeight.w500)))))),
          SizedBox(height: 6 * u),
        ]),
      );
    }

    return Container(
      key: Key('troca_${t['id']}'),
      width: 783 * u,
      padding: EdgeInsets.fromLTRB(28 * u, 24 * u, 28 * u, 24 * u),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30 * u),
        border: Border.all(color: const Color(0xFFA88B57), width: 5 * u),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF173248), Color(0xFF192D49)]),
        boxShadow: [BoxShadow(color: const Color(0x80060E1A), blurRadius: 12 * u, offset: Offset(0, 6 * u))],
      ),
      child: MediaQuery.withNoTextScaling(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(meu ? 'Sua proposta' : '$nome quer trocar', maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(39.5 * u, p: FontWeight.w500, cor: const Color(0xFFDDBC6B))),
          SizedBox(height: 18 * u),
          Stack(alignment: Alignment.center, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [lado(meu ? 'VOCÊ DÁ' : 'OFERECE', t['da']), lado(meu ? 'VOCÊ QUER' : 'QUER', t['quer'])]),
            Image.asset('assets/cla/troca_moeda.webp', width: 100 * u, filterQuality: FilterQuality.medium),
          ]),
          SizedBox(height: 25 * u),
          SizedBox(width: 256 * u, height: 85 * u, child: BotaoTroca(meu ? 'CANCELAR' : 'TROCAR', key: Key('trocar_${t['id']}'), u: u, azul: meu, ocupado: ocupado, aoTocar: ocupado || (!meu && !posso) ? null : aoTocar)),
          if (!meu && !posso && t['motivo'] != null) Padding(padding: EdgeInsets.only(top: 16 * u), child: Text('${t['motivo']}', textAlign: TextAlign.center, style: rubik(33 * u, cor: const Color(0xFF9DB4C8)))),
        ]),
      ),
    );
  }
}

/// Mostra o setup que chegou na troca, com a mesma animação das recompensas.
Future<void> revelarTroca(BuildContext context, Map<String, dynamic> r) async {
  final s = ((r['troca'] as Map?)?['recebi'] as Map?)?.cast<String, dynamic>();
  if (s == null) return;
  await revelarPremios(context, [
    Premio(TipoPremio.cartas, valor: 1, nome: '${s['nome']}', dados: {'id': s['id'], 'n': 1, 'frag': s['tenho'], 'custo': s['custo'], 'nivel': s['nivel'], 'dono': s['dono'], 'liberou': (r['troca'] as Map)['liberou'], 'carta': s}),
  ]);
}

/// Botão com borda dourada: verde (a ação) ou azul (mudar, cancelar).
class BotaoTroca extends StatelessWidget {
  const BotaoTroca(this.t, {super.key, required this.u, required this.aoTocar, this.azul = false, this.ocupado = false});
  final String t;
  final double u;
  final bool azul, ocupado;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: aoTocar != null,
        child: Pressionavel(
          aoTocar: aoTocar,
          child: Opacity(
            opacity: aoTocar == null && !ocupado ? .45 : 1,
            child: LayoutBuilder(builder: (_, c) {
              final h = c.maxHeight;
              return Container(
                padding: EdgeInsets.all(h * .055),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(h * .23),
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF2D683), Color(0xFFAE8443)]),
                  boxShadow: [BoxShadow(color: const Color(0x80060C1A), blurRadius: h * .1, offset: Offset(0, h * .06))],
                ),
                child: Container(
                  alignment: Alignment.center,
                  padding: EdgeInsets.symmetric(horizontal: h * .16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(h * .18),
                    border: Border.all(color: azul ? const Color(0xFF3F6E9C) : const Color(0xFF7ED98C), width: h * .025),
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: azul ? const [Color(0xFF28527F), Color(0xFF16305A)] : const [Color(0xFF46AE57), Color(0xFF2C8740), Color(0xFF1F6A33)]),
                  ),
                  child: ocupado
                      ? SizedBox.square(dimension: h * .4, child: const CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                      : FittedBox(fit: BoxFit.scaleDown, child: Text(t, maxLines: 1, style: rubik(h * (azul ? .475 : .43), p: FontWeight.w600, sombra: [Shadow(color: const Color(0x99071226), blurRadius: h * .04, offset: Offset(0, h * .03))]))),
                ),
              );
            }),
          ),
        ),
      );
}

class _Fechar extends StatelessWidget {
  const _Fechar({required this.u, required this.aoTocar});
  final double u;
  final VoidCallback aoTocar;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Fechar',
        child: GestureDetector(
          key: const Key('troca_fechar'),
          onTap: aoTocar,
          child: Container(
            padding: EdgeInsets.all(4.5 * u),
            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF6DF92), Color(0xFFB4863A)])),
            child: DecoratedBox(
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFF13233F), width: 3 * u), gradient: const RadialGradient(colors: [Color(0xFF24507E), Color(0xFF15305A)])),
              child: CustomPaint(painter: _Xis()),
            ),
          ),
        ),
      );
}

class _Xis extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final m = s.center(Offset.zero), r = s.width * .19;
    final p = Paint()
      ..color = const Color(0xFFEFD27F)
      ..strokeWidth = s.width * .1
      ..strokeCap = StrokeCap.round;
    c.drawLine(m.translate(-r, -r), m.translate(r, r), p);
    c.drawLine(m.translate(r, -r), m.translate(-r, r), p);
  }

  @override
  bool shouldRepaint(_Xis o) => false;
}

class _TituloFita extends StatelessWidget {
  const _TituloFita(this.t, {required this.u});
  final String t;
  final double u;
  @override
  Widget build(BuildContext context) {
    TextStyle e(Paint? p) => TextStyle(fontFamily: 'Rubik', fontSize: 70 * u, fontWeight: FontWeight.w700, height: 1.18, letterSpacing: 0, foreground: p, color: p == null ? Colors.white : null);
    return Stack(children: [
      ExcludeSemantics(
        child: Text(t, maxLines: 1, style: e(Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8 * u
          ..strokeJoin = StrokeJoin.round
          ..color = const Color(0xFF8A5F22))),
      ),
      ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [.2, .8], colors: [Color(0xFFFBE9A6), Color(0xFFDDB45A)]).createShader(r),
        child: Text(t, maxLines: 1, style: e(null)),
      ),
    ]);
  }
}

/// A bolinha azul com a quantidade ("x8") ou "novo".
class _Quantos extends StatelessWidget {
  const _Quantos(this.t, {required this.u});
  final String t;
  final double u;
  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Container(
          alignment: Alignment.center,
          padding: EdgeInsets.all(7 * u),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFF6CA0D3), width: 4 * u),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2F5F96), Color(0xFF1B3B69)]),
            boxShadow: [BoxShadow(color: const Color(0x80060C1A), blurRadius: 6 * u, offset: Offset(0, 3 * u))],
          ),
          child: FittedBox(fit: BoxFit.scaleDown, child: Text(t, maxLines: 1, style: rubik(36 * u, p: FontWeight.w600))),
        ),
      );
}

/// O lugar do setup que ainda não foi escolhido.
class _Vaga extends StatelessWidget {
  const _Vaga({required this.u});
  final double u;
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _Tracejado(u), child: Center(child: Icon(Icons.add_rounded, size: 130 * u, color: const Color(0xFFF1D27E))));
}

class _Tracejado extends CustomPainter {
  _Tracejado(this.u);
  final double u;
  @override
  void paint(Canvas c, Size s) {
    final r = RRect.fromRectAndRadius((Offset.zero & s).deflate(3 * u), Radius.circular(20 * u));
    c.drawRRect(r, Paint()..color = const Color(0x402C7FA0));
    c.drawRRect(r, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10 * u
      ..color = const Color(0x40F1C75A)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 8 * u));
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5 * u
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFF1CC67);
    for (final m in (Path()..addRRect(r)).computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 34 * u) {
        c.drawPath(m.extractPath(d, d + 20 * u), p);
      }
    }
  }

  @override
  bool shouldRepaint(_Tracejado o) => o.u != u;
}

/// O painel: azul de um lado, verde do outro e o risco de luz no meio, com a borda dourada (983 x 998 na arte).
class _Painel extends CustomPainter {
  _Painel(this.u, {required this.dividido});
  final double u;
  final bool dividido;
  @override
  void paint(Canvas c, Size s) {
    final r = Radius.circular(40 * u), z = Offset.zero & s;
    c.drawRRect(RRect.fromRectAndRadius(z.translate(0, 8 * u), r), Paint()
      ..color = const Color(0x99040916)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 16 * u));
    c.drawRRect(RRect.fromRectAndRadius(z, r), Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFE6C573), Color(0xFFD0A858), Color(0xFFB08D4D)]).createShader(z));
    final d = z.deflate(6 * u);
    c.save();
    c.clipRRect(RRect.fromRectAndRadius(d, Radius.circular(34 * u)));
    c.drawRect(d, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A3552), Color(0xFF162B46), Color(0xFF141C36)]).createShader(d));
    if (dividido) {
      final a = Offset((641 - 72) * u, 0), b = Offset((447 - 72) * u, s.height);
      c.drawPath(Path()..addPolygon([a, Offset(s.width, 0), Offset(s.width, s.height), b], true),
          Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1C5C65), Color(0xFF174B58), Color(0xFF14394A)]).createShader(d));
      Offset em(double t, double dx) => Offset.lerp(a, b, t)!.translate(dx * u, 0);
      final risco = Path()..addPolygon([em(.02, -1), em(.30, -5), em(.55, -5), em(.80, 0), em(.55, 5), em(.30, 5)], true);
      c.drawPath(risco, Paint()
        ..color = const Color(0xCCF1C75A)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 16 * u));
      c.drawPath(risco, Paint()..color = const Color(0xFFEFCB6C));
    }
    c.restore();
    c.drawRRect(RRect.fromRectAndRadius(z.deflate(12 * u), Radius.circular(29 * u)), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5 * u
      ..color = const Color(0xFF356A9A));
  }

  @override
  bool shouldRepaint(_Painel o) => o.u != u || o.dividido != dividido;
}

/// As faíscas em volta da medalha (245 x 245, medalha no centro).
class _Faiscas extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final k = s.width / 245, p = Paint()..color = const Color(0xFFF6DE97);
    for (final (x, y, r) in const [(63.0, 31.0, 15.0), (201.0, 52.0, 10.0), (46.0, 194.0, 10.0), (171.0, 222.0, 12.0)]) {
      final o = Offset(x * k, y * k), q = r * k, i = q * .2;
      c.drawPath(Path()..addPolygon([o.translate(0, -q), o.translate(i, -i), o.translate(q, 0), o.translate(i, i), o.translate(0, q), o.translate(-i, i), o.translate(-q, 0), o.translate(-i, -i)], true), p);
    }
    for (final (x, y) in const [(33.0, 68.0), (95.0, 12.0), (176.0, 24.0), (217.0, 86.0), (202.0, 194.0), (60.0, 227.0), (145.0, 247.0)]) {
      c.drawCircle(Offset(x * k, y * k), 2.6 * k, p);
    }
  }

  @override
  bool shouldRepaint(_Faiscas o) => false;
}
