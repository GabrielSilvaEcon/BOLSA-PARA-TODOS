import 'package:flutter/material.dart';

import 'api.dart';
import 'ativo_mercado.dart' show quantidade, reais;
import 'pecas_ouro.dart';

/// Extrato da carteira (GET /carteira/historico): o resumo e, mês a mês, compras, vendas (com o resultado), proventos, desdobramentos e
/// ordens recusadas.
class HistoricoCarteiraTela extends StatefulWidget {
  const HistoricoCarteiraTela({super.key, required this.api});
  final Api api;

  @override
  State<HistoricoCarteiraTela> createState() => _HistoricoCarteiraTelaState();
}

const _meses = ['JANEIRO', 'FEVEREIRO', 'MARÇO', 'ABRIL', 'MAIO', 'JUNHO', 'JULHO', 'AGOSTO', 'SETEMBRO', 'OUTUBRO', 'NOVEMBRO', 'DEZEMBRO'];
const _nomes = {'compra': 'Compra', 'aporte': 'Aporte', 'venda': 'Venda', 'provento': 'Provento', 'desdobramento': 'Desdobramento', 'recusada': 'Ordem recusada', 'bonus': 'Bônus', 'ponte': 'Trade Battle', 'reserva': 'Clã'};

class _HistoricoCarteiraTelaState extends State<HistoricoCarteiraTela> {
  Map<String, dynamic>? _d;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    if (_erro != null) setState(() => _erro = null);
    try {
      final r = await widget.api.get('/carteira/historico');
      if (mounted) setState(() => _d = r);
    } catch (_) {
      if (mounted && _d == null) setState(() => _erro = 'Não deu para abrir o histórico agora.');
    }
  }

  static String _mes(Map x) {
    final t = '${x['d'] ?? ''}', m = t.length >= 7 ? int.tryParse(t.substring(5, 7)) : null;
    if (m == null || m < 1 || m > 12) return 'ANTES';
    return t.startsWith('${DateTime.now().year}') ? _meses[m - 1] : '${_meses[m - 1]} DE ${t.substring(0, 4)}';
  }

  @override
  Widget build(BuildContext context) {
    final u = escalaArte(MediaQuery.sizeOf(context).width);
    return Scaffold(
      backgroundColor: fundoNoite,
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF091524), Color(0xFF0D1F39), Color(0xFF091626)])),
        child: Column(children: [
          TopoMoldura(u: u, titulo: 'Histórico', asset: 'assets/ordem/historico.webp', larg: 542, topo: 92, alt: 122),
          Expanded(
            child: _d == null
                ? Center(
                    child: _erro == null
                        ? const CircularProgressIndicator(color: ouroLetra)
                        : Column(mainAxisSize: MainAxisSize.min, children: [
                            Text(_erro!, textAlign: TextAlign.center, style: barlow(50 * u)),
                            SizedBox(height: 40 * u),
                            BotaoOuro('TENTAR DE NOVO', u: u, larg: 560, alt: 120, tam: 48, aoTocar: _carregar),
                          ]),
                  )
                : RefreshIndicator(
                    onRefresh: _carregar,
                    color: ouroLetra,
                    child: ListView(
                      padding: EdgeInsets.only(top: 55 * u, bottom: 80 * u + MediaQuery.paddingOf(context).bottom),
                      children: [
                        Center(child: SizedBox(width: 1287 * u, child: _resumo(u))),
                        SizedBox(height: 64 * u),
                        Center(child: SizedBox(width: 1287 * u, child: _lista(u))),
                      ],
                    ),
                  ),
          ),
        ]),
      ),
    );
  }

  Widget _resumo(double u) {
    final r = (_d?['resumo'] as Map?) ?? const {}, rv = (r['resultado_vendas'] as num?) ?? 0, pr = (r['proventos'] as num?) ?? 0;
    Color cor(num v) => v > 0 ? verdeNum : (v < 0 ? vermelhoNum : Colors.white);
    Widget dado(double l, double cy, String v, double tam, String n, {Color c = Colors.white}) => Stack(children: [
          textoArte(u, v, tam, cy: cy, l: l, larg: 540, al: Alignment.center, forte: true, cor: c),
          textoArte(u, n, 46, cy: cy + 79, l: l, larg: 540, al: Alignment.center, cor: cinzaLetra),
        ]);
    return PainelOuro(
      u: u,
      alt: 616 * u,
      child: Stack(children: [
        textoArte(u, 'RESUMO', 54, cy: 71, l: 60, r: 60, forte: true, cor: ouroLetra),
        dado(53, 200, '${r['compras'] ?? 0}', 98, 'Compras'),
        dado(693, 200, '${r['vendas'] ?? 0}', 98, 'Vendas'),
        dado(53, 453, _comSinal(rv), 88, 'Resultado das vendas', c: cor(rv)),
        dado(693, 453, reais(pr, moeda: r'T$'), 88, 'Proventos', c: cor(pr)),
        fioArte(u, l: 60, r: 60, t: 351),
        fioArte(u, l: 641, t: 154, larg: 4, alt: 403),
      ]),
    );
  }

  static String _comSinal(num v) => '${v > 0 ? '+' : (v < 0 ? '-' : '')}${reais(v.abs(), moeda: r'T$')}';

  Widget _lista(double u) {
    final itens = ((_d?['itens'] as List?) ?? const []).whereType<Map>().toList();
    if (itens.isEmpty) {
      return PainelOuro(
          u: u, alt: 420 * u, child: Center(child: Padding(padding: EdgeInsets.symmetric(horizontal: 90 * u), child: Text('Nenhuma operação ainda.\nCompre seu primeiro ativo na Carteira!', textAlign: TextAlign.center, style: barlow(50 * u, cor: cinzaLetra)))));
    }
    final filhos = <Widget>[];
    String? mes;
    for (final x in itens) {
      final m = _mes(x), primeiro = mes == null;
      if (!primeiro) filhos.add(Container(height: 4 * u, margin: EdgeInsets.symmetric(horizontal: 60 * u), color: const Color(0xFF284B72)));
      if (m != mes) {
        filhos.add(SizedBox(height: (primeiro ? 128 : 126) * u, child: Stack(children: [textoArte(u, m, 54, cy: primeiro ? 71 : 78, l: 60, r: 60, forte: true, cor: ouroLetra)])));
        if (primeiro) {
          filhos.add(Container(height: 4 * u, margin: EdgeInsets.symmetric(horizontal: 60 * u), decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF8F6E38), Color(0xFFB08A4A), Color(0xFF8F6E38)]))));
        }
        mes = m;
      }
      filhos.add(_linha(x, u));
    }
    return PainelOuro(u: u, child: Padding(padding: EdgeInsets.only(bottom: 20 * u), child: Column(children: filhos)));
  }

  Widget _linha(Map x, double u) {
    final tipo = '${x['tipo']}', d = '${x['d'] ?? ''}', q = x['q'], v = x['v'], res = x['r'];
    final recusada = tipo == 'recusada', temRes = res is num && res != 0;
    final detalhe = [
      if (d.length >= 10) '${d.substring(8, 10)}/${d.substring(5, 7)}',
      if (q is num && q != 0) '${quantidade(q)} un.${x['p'] is num ? ' a ${reais(x['p'] as num, moeda: r'T$')}' : ''}',
      if ('${x['m'] ?? ''}'.isNotEmpty) '${x['m']}',
    ].join(' · ');
    final arte = switch (tipo) { 'aporte' => 'compra', 'compra' || 'venda' || 'provento' || 'recusada' => tipo, 'bonus' || 'ponte' || 'reserva' => 'provento', _ => null };
    final rot = '${x['rotulo'] ?? x['t'] ?? ''}'.split(' · ').last, entrou = arte == 'provento';
    final valor = v is num && !recusada;
    return SizedBox(
      height: 219 * u,
      child: Stack(children: [
        Positioned(
          left: 58 * u,
          top: 35 * u,
          width: 148 * u,
          height: 148 * u,
          child: arte != null ? Image.asset('assets/ordem/$arte.webp', filterQuality: FilterQuality.medium) : DiscoOuro(u: u, tam: 148, child: Icon(Icons.call_split_rounded, size: 80 * u, color: const Color(0xFFD9B565))),
        ),
        textoArte(u, [_nomes[tipo] ?? 'Movimento', if (rot.isNotEmpty) rot].join(' · '), 59, cy: 78, l: 236, r: valor ? 370 : 60, forte: true),
        textoArte(u, detalhe, 48, cy: 147, l: 236, r: temRes ? 330 : (valor ? 340 : 60), cor: cinzaLetra),
        if (valor) textoArte(u, reais(v, moeda: r'T$'), 58, cy: temRes ? 78 : 109, l: 930, r: 60, al: Alignment.centerRight, forte: true, cor: entrou ? (v < 0 ? vermelhoNum : verdeNum) : Colors.white),
        if (temRes) textoArte(u, _comSinal(res), 46, cy: 147, l: 960, r: 60, al: Alignment.centerRight, cor: res > 0 ? verdeNum : vermelhoNum),
      ]),
    );
  }
}
