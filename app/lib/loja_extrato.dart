import 'dart:math';

import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';

import 'cena_arte.dart' show LetraRelevo;
import 'cofres.dart' show nomeCofre;
import 'item_palco.dart' show ItemPalco;
import 'pecas_ouro.dart' show FecharOuro, barlow;
import 'perfil_figuras.dart' show milhar;
import 'personagem/personagem.dart' show PecaSozinha;
import 'som.dart';
import 'toque.dart';

const _verde = Color(0xFF52C873), _vermelho = Color(0xFFF07470), _cinza = Color(0xFFABB5C7), _ouro = Color(0xFFDCA84B);
const _meses = ['JANEIRO', 'FEVEREIRO', 'MARÇO', 'ABRIL', 'MAIO', 'JUNHO', 'JULHO', 'AGOSTO', 'SETEMBRO', 'OUTUBRO', 'NOVEMBRO', 'DEZEMBRO'];

/// Abre o extrato de TickerCoins com o que a Loja já leu do servidor (`GET /loja`).
Future<void> abrirExtratoTC(BuildContext context, Map dados) => Navigator.of(context, rootNavigator: true)
    .push(MaterialPageRoute<void>(builder: (_) => LojaExtratoTela(dados: dados)));

/// "HOJE", "ONTEM" ou "22 DE DEZEMBRO", de um "22/12 19:42" (hora de Brasília).
String diaDoExtrato(Object? quando, DateTime agora) {
  final p = '${quando ?? ''}'.split(' ').first.split('/').map(int.tryParse).toList();
  if (p.length < 2 || p[0] == null || p[1] == null || p[1]! < 1 || p[1]! > 12) return 'ANTES';
  final ontem = DateTime.utc(agora.year, agora.month, agora.day - 1);
  if (p[0] == agora.day && p[1] == agora.month) return 'HOJE';
  if (p[0] == ontem.day && p[1] == ontem.month) return 'ONTEM';
  return '${p[0]} DE ${_meses[p[1]! - 1]}';
}

/// O extrato da Loja: o saldo na placa de mármore e um recibo com cada movimento de TickerCoins, separado por dia.
/// Medidas em pixels da arte aprovada (1449 de largura).
class LojaExtratoTela extends StatefulWidget {
  const LojaExtratoTela({super.key, required this.dados, this.agora});
  final Map dados;
  final DateTime? agora; // para os testes; nulo = agora, em Brasília

  @override
  State<LojaExtratoTela> createState() => _LojaExtratoTelaState();
}

class _LojaExtratoTelaState extends State<LojaExtratoTela> {
  int _filtro = 0; // 0 tudo, 1 ganhos, 2 compras
  final _rolo = ScrollController();

  @override
  void dispose() {
    _rolo.dispose();
    super.dispose();
  }

  // movimentos sem TC (o cofre que deu T$, por exemplo) não são do extrato
  List<Map> get _linhas => ((widget.dados['historico'] as List?) ?? const [])
      .whereType<Map>()
      .where((h) => switch ((h['delta'] as num?) ?? 0) { final d => d != 0 && (_filtro == 0 || (_filtro == 1 ? d > 0 : d < 0)) })
      .toList();

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFF1F3164),
        body: MediaQuery.withNoTextScaling(
          child: LayoutBuilder(builder: (context, z) {
            final m = MediaQuery.paddingOf(context), w = z.maxWidth, h = z.maxHeight;
            final u = min(min(w, 620) / 1449, (h - m.top - m.bottom) / 1950), x0 = (w - 1449 * u) / 2, topo = max(0.0, m.top - 30 * u);
            final f = max(w / 1449, u) * 1.34; // a sala da Loja, um pouco mais de perto
            final largoBalcao = max(w, 1449 * u), kb = largoBalcao / 1449, altoBalcao = 318 * u;
            return Stack(clipBehavior: Clip.hardEdge, children: [
              Positioned(left: (w - 1189 * f) / 2, top: 0, width: 1189 * f, height: 1488 * f + topo, child: Image.asset('assets/loja/salao.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, .4, .62, .8], colors: [Color(0x400B1226), Color(0x660B1226), Color(0xA60E152A), Color(0xFF1F3164)])),
                ),
              ),
              Positioned(left: 0, right: 0, bottom: 0, height: altoBalcao + m.bottom, child: const ColoredBox(color: Color(0xFF452A20))),
              Positioned(left: (w - 1449 * kb) / 2, bottom: m.bottom, width: 1449 * kb, height: altoBalcao, child: Image.asset('assets/loja/extrato_balcao.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
              Positioned(
                left: x0 + 110 * u,
                right: x0 + 110 * u,
                bottom: m.bottom + 22 * u,
                height: 80 * u,
                child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text('TC é uma moeda do jogo, sem valor em dinheiro.', style: barlow(46 * u, cor: const Color(0xFFC39F74))))),
              ),
              Positioned(left: x0 + 68 * u, width: 1315 * u, top: topo + 1055 * u, bottom: m.bottom + 241 * u, child: _recibo(u)),
              Positioned(left: x0, width: 1449 * u, top: topo, height: 1055 * u, child: Stack(children: _cabeca(u))),
            ]);
          }),
        ),
      );

  List<Widget> _cabeca(double u) {
    final t = (widget.dados['totais'] as Map?) ?? const {};
    Widget em(double x, double y, double l, double a, Widget f) => Positioned(left: x * u, top: y * u, width: l * u, height: a * u, child: f);
    num n(Object? v) => v is num ? v : 0;
    return [
      em(66, 66, 560, 140, Align(alignment: Alignment.centerLeft, child: Semantics(header: true, child: LetraRelevo('EXTRATO', tam: 134, u: u)))),
      em(1250, 62, 134, 134, FecharOuro(key: const Key('extrato_fechar'), u: u, tam: 134)),
      em(58, 303, 1334, 565, Image.asset('assets/loja/extrato_placa.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
      em(140, 378, 200, 200, _moeda(200 * u)),
      em(377, 376, 600, 62, Align(alignment: Alignment.centerLeft, child: Text('SEU SALDO', style: barlow(55 * u, forte: true, cor: const Color(0xFFE6B24F))))),
      em(377, 436, 900, 152, Align(alignment: Alignment.centerLeft, child: LetraRelevo(key: const Key('extrato_saldo'), milhar(n(widget.dados['saldo'])), tam: 152, u: u, altura: 1))),
      em(165, 642, 510, 140, _total(u, 'RECEBIDO', n(t['recebido']), Icons.arrow_downward_rounded, _verde, _verde)),
      em(772, 642, 510, 140, _total(u, 'USADO', n(t['usado']), Icons.arrow_upward_rounded, const Color(0xFFB6C0D0), Colors.white)),
      for (final (i, x, nome) in const [(0, 66.0, 'TUDO'), (1, 514.0, 'GANHOS'), (2, 961.0, 'COMPRAS')])
        em(
          x,
          896,
          422,
          120,
          Semantics(
            button: true,
            selected: _filtro == i,
            child: Toque(
              key: Key('extrato_filtro_$i'),
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (_filtro == i) return;
                Som.tocar('tique');
                if (_rolo.hasClients) _rolo.jumpTo(0);
                setState(() => _filtro = i);
              },
              child: Stack(fit: StackFit.expand, children: [
                Image.asset('assets/loja/extrato_aba${_filtro == i ? '_on' : ''}.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium),
                Center(child: Text(nome, style: barlow(55 * u, forte: true, cor: _filtro == i ? const Color(0xFFFCEFC9) : const Color(0xFFE2AE4C)).copyWith(shadows: [Shadow(color: const Color(0x66000000), blurRadius: 4 * u, offset: Offset(0, 3 * u))]))),
              ]),
            ),
          ),
        ),
    ];
  }

  Widget _moeda(double t) => Image.asset('assets/moedas/tc.webp', width: t, height: t, filterQuality: FilterQuality.medium);

  Widget _total(double u, String nome, num v, IconData seta, Color cor, Color corValor) => Row(children: [
        Icon(seta, size: 96 * u, color: cor),
        SizedBox(width: 22 * u),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(nome, style: barlow(44 * u, cor: cor).copyWith(height: 1.1)),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(children: [
                if (corValor == _verde) ...[
                  Container(
                    width: 50 * u,
                    height: 50 * u,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF237A45), border: Border.all(color: const Color(0xFF6FD892), width: 4 * u)),
                    child: ExcludeSemantics(child: Text('TC', style: barlow(25 * u, forte: true, cor: const Color(0xFFD9FFE6)).copyWith(height: 1))),
                  ),
                  SizedBox(width: 16 * u),
                ],
                Text(milhar(v), style: barlow(76 * u, forte: true, cor: corValor).copyWith(height: 1.1)),
              ]),
            ),
          ]),
        ),
      ]);

  Widget _recibo(double u) {
    final agora = widget.agora ?? DateTime.now().toUtc().subtract(const Duration(hours: 3)), itens = <Widget>[];
    String? dia;
    for (final h in _linhas) {
      final d = diaDoExtrato(h['quando'], agora);
      if (d != dia) {
        itens.add(Padding(
          padding: EdgeInsets.only(top: (dia == null ? 0 : 44) * u, bottom: 28 * u),
          child: Row(children: [
            Text(d, style: barlow(50 * u, forte: true, cor: _ouro)),
            SizedBox(width: 34 * u),
            Expanded(child: Container(height: max(1, 4 * u), color: const Color(0xFF9C7C43))),
          ]),
        ));
      } else {
        itens.add(Container(height: max(1, 4 * u), margin: EdgeInsets.symmetric(vertical: 22 * u), color: const Color(0xFF3F558B)));
      }
      dia = d;
      itens.add(_linha(u, h));
    }
    return CustomPaint(
      painter: _Recibo(u),
      child: Padding(
        padding: EdgeInsets.fromLTRB(66 * u, 32 * u, 66 * u, 84 * u),
        child: itens.isEmpty
            ? Center(
                child: Text(switch (_filtro) { 1 => 'Nenhum ganho ainda.', 2 => 'Nenhuma compra ainda.', _ => 'Nenhum movimento ainda.' }, key: const Key('extrato_vazio'), textAlign: TextAlign.center, style: barlow(50 * u, cor: _cinza)),
              )
            : ListView(key: const Key('extrato_lista'), controller: _rolo, padding: EdgeInsets.only(top: 22 * u, bottom: 30 * u), children: itens),
      ),
    );
  }

  Widget _linha(double u, Map h) {
    final v = (h['delta'] as num?) ?? 0, p = '${h['quando'] ?? ''}'.split(' '), estado = h['pendente'] == true ? '${h['estado']}' : '';
    return SizedBox(
      height: 132 * u,
      child: Row(children: [
        _figura(u, h),
        SizedBox(width: 34 * u),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(fit: BoxFit.scaleDown, child: Text(_nome(h), maxLines: 1, style: barlow(54 * u, forte: true))),
            FittedBox(fit: BoxFit.scaleDown, child: Text([if (p.length > 1) p[1], if (estado.isNotEmpty) estado].join(' · '), style: barlow(44 * u, cor: _cinza))),
          ]),
        ),
        SizedBox(width: 20 * u),
        Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
          Row(children: [
            Text('${v > 0 ? '+' : ''}${milhar(v)}', style: barlow(58 * u, forte: true, cor: v > 0 ? _verde : _vermelho)),
            SizedBox(width: 17 * u),
            _moeda(57 * u),
          ]),
          Text('saldo ${milhar((h['saldo_apos'] as num?) ?? 0)}', style: barlow(44 * u, cor: _cinza)),
        ]),
      ]),
    );
  }

  /// O nome do que aconteceu, sem o "Compra:" (o valor vermelho já diz). Lançamentos antigos ainda dizem "Baú".
  static String _nome(Map h) {
    final n = nomeCofre(h['descricao']);
    return n.startsWith('Compra: ') ? n.substring(8) : (n == 'Vídeo premiado' ? 'Vídeo assistido' : n);
  }

  Widget _figura(double u, Map h) {
    final t = 128 * u, item = h['item'], pv = item is Map ? item['previa'] : null, n = nomeCofre(h['descricao']).toLowerCase();
    final arte = switch (n) {
      _ when n.startsWith('vídeo') => 'loja/tv',
      _ when n.startsWith('cofre') => 'loja/cofre',
      _ when n.contains('pass') => 'loja/passe',
      _ when n.contains('mentor') => 'mentor/rosto',
      _ when n.contains('combo') => 'loja/i_combos',
      _ => 'moedas/tc',
    };
    return Container(
      width: t,
      height: t,
      padding: EdgeInsets.all(5 * u),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22 * u),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFE4B65D), Color(0xFFBC8536)]),
        boxShadow: [BoxShadow(color: const Color(0x66050B16), blurRadius: 8 * u, offset: Offset(0, 4 * u))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18 * u),
        child: ColoredBox(
          color: const Color(0xFF28417D),
          child: pv is Map && pv['tipo'] == 'avatar' && pv['campo'] != 'cenario'
              ? Padding(padding: EdgeInsets.all(6 * u), child: PecaSozinha('${pv['campo']}', '${pv['peca']}', disco: true))
              : item is Map
              ? ItemPalco(item: item)
              : Padding(padding: EdgeInsets.all(11 * u), child: Image.asset('assets/$arte.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium, errorBuilder: (_, __, ___) => _moeda(90 * u))),
        ),
      ),
    );
  }
}

/// O papel do recibo: cantos de cima recortados, borda dourada e a barra de baixo picotada.
class _Recibo extends CustomPainter {
  const _Recibo(this.u);
  final double u;

  Path _forma(Size z, double r, double dentro) {
    final e = dentro * u, w = z.width - e, h = z.height, n = 15, dente = 44 * u, passo = (w - e) / n, base = h - 9 * u - e * .9;
    final p = Path()
      ..moveTo(e, e + r * u)
      ..arcToPoint(Offset(e + r * u, e), radius: Radius.circular(r * u), clockwise: false)
      ..lineTo(w - r * u, e)
      ..arcToPoint(Offset(w, e + r * u), radius: Radius.circular(r * u), clockwise: false)
      ..lineTo(w, base);
    for (var i = 0; i < n; i++) {
      p
        ..lineTo(w - passo * (i + .5), base - dente)
        ..lineTo(w - passo * (i + 1), base);
    }
    return p..close();
  }

  @override
  void paint(Canvas c, Size z) {
    if (z.width <= 0 || z.height <= 160 * u) return;
    final fora = _forma(z, 46, 4), q = Offset.zero & z;
    c.drawShadow(fora, const Color(0xFF000000), 9 * u, true);
    c.drawPath(fora, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF294380), Color(0xFF283D76), Color(0xFF263668)]).createShader(q));
    c.drawPath(
        _forma(z, 46, 25),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4 * u
          ..color = const Color(0xFF3F5994));
    c.drawPath(
        fora,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9 * u
          ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFEAB855), Color(0xFFC68C3A), Color(0xFFD59A41)]).createShader(q));
  }

  @override
  bool shouldRepaint(_Recibo o) => o.u != u;
}
