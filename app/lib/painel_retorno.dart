import 'package:flutter/material.dart' hide Semantics, Text;

import 'api.dart';
import 'cla/cla_casa.dart';
import 'cla/cla_pecas.dart';
import 'cla/cla_tema.dart';
import 'idioma/pecas.dart';
import 'perfil_pecas.dart' show TextoOuro, rubik;

const _apagado = Color(0xFFA0B5C7), _azul = Color(0xFF4FA3E8), _trilho = Color(0xFF16305F);

/// Só para a administração: quantas pessoas voltam a jogar e em que ponto param. O servidor manda só somas, sem nomes.
class PainelRetornoTela extends StatefulWidget {
  const PainelRetornoTela({super.key, required this.api});
  final Api api;
  @override
  State<PainelRetornoTela> createState() => _PainelRetornoTelaState();
}

class _PainelRetornoTelaState extends State<PainelRetornoTela> {
  Map<String, dynamic>? _d; // nulo = carregando
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    if (_erro != null) setState(() => _erro = null);
    try {
      final r = await widget.api.get('/admin/retorno');
      if (mounted) setState(() => _d = r);
    } catch (e) {
      if (mounted) setState(() => _erro = '$e');
    }
  }

  static int _n(Object? v) => (v as num?)?.toInt() ?? 0;
  static List<Map> _lista(Object? v) => [...(v as List? ?? const []).whereType<Map>()];
  static String _dia(Object? iso) => '$iso'.length < 10 ? '' : '${'$iso'.substring(8, 10)}/${'$iso'.substring(5, 7)}';

  Widget _quadro(double u, List<Widget> l) => Padding(
        padding: EdgeInsets.only(bottom: 30 * u),
        child: PainelGuerra(u: u, padding: EdgeInsets.fromLTRB(34 * u, 32 * u, 34 * u, 34 * u), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: l)),
      );

  Widget _titulo(String t, double u) => Padding(padding: EdgeInsets.only(bottom: 24 * u, top: 10 * u), child: Center(child: TextoOuro(t, tam: 46 * u)));
  Widget _nota(String t, double u) => Padding(padding: EdgeInsets.only(top: 14 * u), child: Text(t, style: rubik(35 * u, cor: _apagado)));

  Widget _numero(String nome, int v, double u) => Expanded(
        child: Column(children: [
          TextoLivre('$v', style: rubik(84 * u, p: FontWeight.w700)),
          Text(nome, textAlign: TextAlign.center, style: rubik(35 * u, cor: _apagado)),
        ]),
      );

  /// Nome, valor e a barra do tamanho da porcentagem.
  Widget _barra(double u, String nome, String valor, double parte, {Key? chave}) => Padding(
        padding: EdgeInsets.symmetric(vertical: 14 * u),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(nome, style: rubik(39 * u))),
            SizedBox(width: 20 * u),
            Text(valor, key: chave, style: rubik(39 * u, p: FontWeight.w600)),
          ]),
          SizedBox(height: 10 * u),
          ClipRRect(
            borderRadius: BorderRadius.circular(9 * u),
            child: SizedBox(height: 18 * u, child: ColoredBox(color: _trilho, child: FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: parte.clamp(0, 1), child: const ColoredBox(color: _azul)))),
          ),
        ]),
      );

  Widget _volta(Map v, double u) {
    final n = _n(v['dias']), de = _n(v['de']), pct = v['pct'] as num?;
    return _barra(u, n == 1 ? 'No dia seguinte' : 'Depois de $n dias', pct == null ? 'Ainda não dá para saber' : '$pct% (${_n(v['voltaram'])} de $de)', (pct ?? 0) / 100, chave: Key('volta_$n'));
  }

  /// Uma coluna por dia, com o número em cima.
  Widget _dias(List<Map> ds, double u) {
    final maior = ds.fold(1, (m, d) => _n(d['jogadores']) > m ? _n(d['jogadores']) : m);
    return SizedBox(
      height: 330 * u,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final (i, d) in ds.indexed)
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              FittedBox(fit: BoxFit.scaleDown, child: TextoLivre('${_n(d['jogadores'])}', style: rubik(32 * u, p: FontWeight.w600))),
              SizedBox(height: 6 * u),
              Container(
                height: 210 * u * _n(d['jogadores']) / maior,
                margin: EdgeInsets.symmetric(horizontal: 6 * u),
                decoration: BoxDecoration(color: _azul, borderRadius: BorderRadius.vertical(top: Radius.circular(8 * u))),
              ),
              Container(height: 3 * u, color: const Color(0xFF3A5C9C)),
              // de dois em dois a partir de hoje: cabem todos sem encostar
              SizedBox(height: 48 * u, child: Center(child: (ds.length - 1 - i).isEven ? OverflowBox(maxWidth: 140 * u, child: TextoLivre(_dia(d['dia']), maxLines: 1, textAlign: TextAlign.center, style: rubik(29 * u, cor: _apagado))) : null)),
            ]),
          ),
      ]),
    );
  }

  List<Widget> _tudo(Map<String, dynamic> d, double u) {
    final at = d['ativos'] as Map? ?? const {}, cam = _lista(d['caminho']), par = _lista(d['paradas']), dias = _lista(d['por_dia']), voltas = _lista(d['voltas']);
    final novos = cam.isEmpty ? 0 : _n(cam.first['n']), parados = par.fold(0, (s, p) => s + _n(p['n']));
    return [
      _titulo('JOGADORES', u),
      _quadro(u, [
        Row(children: [_numero('hoje', _n(at['hoje']), u), _numero('em 7 dias', _n(at['semana']), u), _numero('em 30 dias', _n(at['mes']), u)]),
        _nota('Contas criadas: ${_n(d['contas'])}', u),
        _nota('Medindo desde ${_dia(d['desde'])}. A sua conta e as de teste não entram.', u),
      ]),
      _titulo('VOLTARAM A JOGAR', u),
      _quadro(u, [
        for (final v in voltas) _volta(v, u),
        _nota('De quem criou a conta, quantos entraram de novo exatamente nesse dia.', u),
        if (voltas.any((v) => v['pct'] != null && _n(v['de']) < 30)) _nota('Com menos de 30 pessoas, a porcentagem muda muito de um dia para o outro.', u),
      ]),
      _titulo('ATÉ ONDE CHEGARAM', u),
      _quadro(u, [
        if (novos == 0)
          Text('Nenhuma conta nova em 30 dias.', style: rubik(39 * u, cor: _apagado))
        else ...[
          for (final c in cam) _barra(u, '${c['nome']}', '${_n(c['n'])} (${_n(c['pct'])}%)', _n(c['pct']) / 100, chave: Key('caminho_${c['id']}')),
          _nota('Contas criadas nos últimos 30 dias.', u),
        ],
      ]),
      if (parados > 0) ...[
        _titulo('PARARAM NO COMEÇO', u),
        _quadro(u, [
          for (final p in par)
            if (_n(p['n']) > 0) _barra(u, '${p['nome']}', '${_n(p['n'])}', _n(p['n']) / parados, chave: Key('parada_${p['id']}')),
        ]),
      ],
      _titulo('JOGADORES POR DIA', u),
      _quadro(u, [_dias(dias, u)]),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final u = escalaCla(MediaQuery.sizeOf(context).width), d = _d;
    return ClaTema(
      child: Scaffold(
        backgroundColor: claNoite,
        body: MediaQuery.withNoTextScaling(
          child: Column(children: [
            TopoCla(u: u, titulo: 'RETORNO'),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _carregar,
                child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: EdgeInsets.symmetric(vertical: 50 * u), children: [
                  for (final w in _erro != null ? [RecadoCla(u: u, texto: _erro, aoTentar: _carregar)] : d == null ? [RecadoCla(u: u)] : _tudo(d, u))
                    Center(child: SizedBox(width: 1097 * u, child: w)),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
