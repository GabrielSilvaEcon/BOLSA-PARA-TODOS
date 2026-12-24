import 'package:flutter/material.dart';

import 'cena_arte.dart' show LetraRelevo;
import 'cofres.dart' show nomeCofre;
import 'grafico_tela.dart' show rotaTelaCheia;
import 'pecas_ouro.dart' show FecharOuro, barlow;
import 'perfil_figuras.dart' show milhar;

const _verde = Color(0xFF6BE37A), _vermelho = Color(0xFFFF8F8F), _cinza = Color(0xFFA9B4C6);

/// Abre o extrato de TickerCoins com o que a Loja já leu do servidor (`GET /loja`).
Future<void> abrirExtratoTC(BuildContext context, Map dados) => Navigator.of(context, rootNavigator: true)
    .push(MaterialPageRoute<void>(settings: const RouteSettings(name: rotaTelaCheia), builder: (_) => LojaExtratoTela(dados: dados)));

/// O extrato da Loja: quanto entrou e saiu, as compras e cada movimento de TickerCoins.
class LojaExtratoTela extends StatelessWidget {
  const LojaExtratoTela({super.key, required this.dados});
  final Map dados;

  List<Map> _lista(String k) => ((dados[k] as List?) ?? const []).whereType<Map>().toList();

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFF0A1224),
        body: DecoratedBox(
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1B2645), Color(0xFF0C1528), Color(0xFF080E1C)])),
          child: MediaQuery.withNoTextScaling(
            child: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: LayoutBuilder(builder: (context, z) {
                    final u = z.maxWidth / 1189, t = (dados['totais'] as Map?) ?? const {}, compras = _lista('compras'), hist = _lista('historico');
                    return Column(children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(60 * u, 30 * u, 50 * u, 24 * u),
                        child: Row(children: [
                          SizedBox(height: 120 * u, child: Semantics(header: true, child: LetraRelevo('EXTRATO', tam: 104, u: u))),
                          const Spacer(),
                          FecharOuro(key: const Key('extrato_fechar'), u: u, tam: 110),
                        ]),
                      ),
                      Expanded(
                        child: ListView(padding: EdgeInsets.fromLTRB(50 * u, 0, 50 * u, 60 * u), children: [
                          Row(children: [
                            Expanded(child: _total(u, 'Recebido', t['recebido'], _verde)),
                            SizedBox(width: 28 * u),
                            Expanded(child: _total(u, 'Usado', t['usado'], Colors.white)),
                          ]),
                          _secao(u, 'MINHAS COMPRAS'),
                          if (compras.isEmpty) _vazio(u, 'Nenhuma compra ainda.'),
                          for (final c in compras) _linha(u, '${c['nome']}', '${c['quando']} · ${c['estado']}', -((c['preco'] as num?) ?? 0)),
                          _secao(u, 'MOVIMENTOS'),
                          if (hist.isEmpty) _vazio(u, 'Nenhum movimento ainda.'),
                          for (final h in hist) // lançamentos antigos ainda dizem "Baú"
                            _linha(u, nomeCofre(h['descricao']), '${h['quando']}${h['pendente'] == true ? ' · ${h['estado']}' : ''} · saldo ${milhar((h['saldo_apos'] as num?) ?? 0)}', (h['delta'] as num?) ?? 0),
                          Padding(
                            padding: EdgeInsets.only(top: 50 * u),
                            child: Text('Jogo educativo de simulação. T\$ e prêmios são virtuais, sem valor em dinheiro. Nada aqui é recomendação de investimento.',
                                textAlign: TextAlign.center, style: barlow(34 * u, cor: const Color(0xFF7F8BA0))),
                          ),
                        ]),
                      ),
                    ]);
                  }),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _caixa(double u, Widget f) => Container(
        margin: EdgeInsets.only(bottom: 18 * u),
        padding: EdgeInsets.symmetric(horizontal: 36 * u, vertical: 26 * u),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(26 * u), border: Border.all(color: const Color(0xFF3E5A85), width: 3 * u), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1C2F50), Color(0xFF14223C)])),
        child: f,
      );

  Widget _moeda(double t) => Image.asset('assets/moedas/tc.webp', width: t, height: t, filterQuality: FilterQuality.medium);

  Widget _total(double u, String nome, Object? v, Color cor) => _caixa(
        u,
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(nome, style: barlow(42 * u, cor: _cinza)),
          FittedBox(fit: BoxFit.scaleDown, child: Row(children: [_moeda(62 * u), SizedBox(width: 14 * u), Text(milhar(v is num ? v : 0), style: barlow(68 * u, forte: true, cor: cor))])),
        ]),
      );

  Widget _secao(double u, String t) => Padding(padding: EdgeInsets.fromLTRB(6 * u, 34 * u, 0, 18 * u), child: Text(t, style: barlow(46 * u, forte: true, cor: const Color(0xFFF3CB69))));
  Widget _vazio(double u, String t) => _caixa(u, Text(t, style: barlow(42 * u, cor: _cinza)));

  Widget _linha(double u, String nome, String detalhe, num valor) => _caixa(
        u,
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(nome, style: barlow(44 * u, forte: true)),
              Text(detalhe, style: barlow(35 * u, cor: _cinza)),
            ]),
          ),
          SizedBox(width: 20 * u),
          Text('${valor > 0 ? '+' : ''}${milhar(valor)}', style: barlow(50 * u, forte: true, cor: valor > 0 ? _verde : _vermelho)),
          SizedBox(width: 12 * u),
          _moeda(48 * u),
        ]),
      );
}
