import 'package:flutter/material.dart' hide Text;

import 'idioma/pecas.dart';

/// Relatório completo da partida, feito no próprio app (antes era uma página web): abas Resumo, Operações e Raio-X.
/// Recebe os `dados` de GET .../relatorio (trader_relatorio.dados no servidor).
class RelatorioCompleto extends StatelessWidget {
  const RelatorioCompleto({super.key, required this.dados});
  final Map<String, dynamic> dados;

  static const _verde = Color(0xFF3DDC97), _verm = Color(0xFFFF5B6E), _ouro = Color(0xFFFFC429), _lila = Color(0xFFB7CCFF);

  static String _br(num v, [int casas = 2]) {
    final s = v.abs().toStringAsFixed(casas).split('.');
    final i = s[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
    return s.length > 1 ? '$i,${s[1]}' : i;
  }

  static String _t(num? v) => v == null ? '—' : '${v > 0 ? '+' : v < 0 ? '−' : ''}T\$ ${_br(v)}';
  static String _p(num? v) => v == null ? '—' : '${v > 0 ? '+' : v < 0 ? '−' : ''}${_br(v)}%';
  static Color _cor(num? v) => v == null || v == 0 ? Colors.white : (v > 0 ? _verde : _verm);

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Column(children: [
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Image.asset('assets/mascote.webp', height: 44, errorBuilder: (_, __, ___) => const SizedBox()),
          const SizedBox(width: 8),
          const Flexible(child: FittedBox(child: Text('Relatório da partida', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)))),
        ]),
        const SizedBox(height: 8),
        TabBar(
          indicatorColor: _ouro,
          labelColor: Colors.white,
          unselectedLabelColor: _lila,
          labelStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
          tabs: const [Tab(text: 'Resumo'), Tab(text: 'Operações'), Tab(text: 'Raio-X')],
        ),
        Expanded(child: TabBarView(children: [_resumo(), _operacoes(), _raiox()])),
      ]),
    );
  }

  Widget _cartao(String rot, String val, Color cor, IconData ic) => Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(14), border: Border.all(color: cor.withValues(alpha: 0.5))),
        child: Column(children: [
          Icon(ic, color: cor, size: 22),
          Text(rot, style: const TextStyle(color: _lila, fontSize: 12)),
          FittedBox(child: Text(val, style: TextStyle(color: cor, fontSize: 20, fontWeight: FontWeight.w900))),
        ]),
      );

  Widget _resumo() {
    final rv = (dados['revelado'] as Map?);
    final st = (dados['stats'] as Map?) ?? const {};
    final n = (st['n_ops'] as num?)?.toInt() ?? 0;
    final pts = dados['pontos'] as num?;
    final ql = dados['qualidade'] as num?;
    final linhas = <(String, String, Color)>[
      ('Operações', '$n', Colors.white),
      ('Taxa de acerto', st['taxa_acerto'] == null ? '—' : '${_br(st['taxa_acerto'] as num, 0)}%', Colors.white),
      ('Ganho médio', _t(st['ganho_medio'] as num?), _cor(st['ganho_medio'] as num?)),
      ('Perda média', _t(st['perda_media'] as num?), _cor(st['perda_media'] as num?)),
      ('Ganho ÷ perda', st['payoff'] == null ? '—' : _br(st['payoff'] as num), Colors.white),
      ('Maior queda', st['maior_queda'] == null ? '—' : '${_t(-(st['maior_queda'] as num))} (${_br((st['maior_queda_pct'] as num?) ?? 0)}%)', Colors.white),
      ('Com stop', st['com_stop'] == null ? '—' : '${st['com_stop']} de $n', dados['sem_stop'] == true ? _ouro : Colors.white),
      ('Taxas pagas', st['taxas'] == null ? '—' : 'T\$ ${_br(st['taxas'] as num)}', Colors.white),
    ];
    return ListView(padding: const EdgeInsets.all(14), children: [
      if (rv != null)
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0x22FFFFFF), borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            const Text('O ativo era', style: TextStyle(color: _lila, fontSize: 12)),
            Text('${rv['ticker'] ?? ''}', style: const TextStyle(fontFamily: 'Baloo2', color: _ouro, fontSize: 26, fontWeight: FontWeight.w900)),
            Text('📅 ${rv['periodo'] ?? ''}${rv['demo'] == true ? ' · simulado' : ''}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ]),
        ),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.9,
        children: [
          _cartao('Lucro', _t(dados['lucro'] as num?), _cor(dados['lucro'] as num?), Icons.trending_up_rounded),
          _cartao('Retorno', _p(dados['retorno'] as num?), _cor(dados['retorno'] as num?), Icons.percent_rounded),
          _cartao('Pontos', pts == null ? '—' : '${pts > 0 ? '+' : pts < 0 ? '−' : ''}${_br(pts, 1)}', pts != null && pts > 0 ? _ouro : _cor(pts), Icons.stars_rounded),
          _cartao('Qualidade', ql == null ? '—' : '${ql.round()}/100', ql == null ? Colors.white : (ql >= 60 ? _verde : ql < 40 ? _verm : _ouro), Icons.military_tech_rounded),
        ],
      ),
      const SizedBox(height: 10),
      for (final (k, v, c) in linhas)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Expanded(child: Text(k, style: const TextStyle(color: _lila, fontSize: 14))),
            Flexible(child: Text(v, textAlign: TextAlign.right, style: TextStyle(color: c, fontSize: 14, fontWeight: FontWeight.w800))),
          ]),
        ),
      if (dados['sem_stop'] == true)
        Container(
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: const Color(0x33FFC429), borderRadius: BorderRadius.circular(12)),
          child: const Text('⚠ Você operou sem stop: na vida real, uma queda forte levaria muito mais do que o planejado.', style: TextStyle(color: _ouro, fontSize: 13)),
        ),
      if (dados['xp'] != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text('⭐ +${dados['xp']} XP nesta partida', textAlign: TextAlign.center, style: const TextStyle(color: _ouro, fontSize: 16, fontWeight: FontWeight.w900)),
        ),
    ]);
  }

  Widget _operacoes() {
    final ops = (dados['operacoes'] as List?) ?? const [];
    if (ops.isEmpty) return const Center(child: Text('Você não operou nesta partida.', style: TextStyle(color: _lila)));
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: ops.length,
      separatorBuilder: (_, __) => const Divider(color: Color(0x22FFFFFF), height: 14),
      itemBuilder: (_, i) {
        final t = (ops[i] as Map);
        return Row(children: [
          CircleAvatar(radius: 14, backgroundColor: const Color(0x33FFFFFF), child: Text('${t['n']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12))),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${t['lado']} ${t['q'] ?? ''}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
              Text('${_br(t['entrada'] as num)} → ${_br(t['saida'] as num)} · ${t['motivo']}', style: const TextStyle(color: _lila, fontSize: 12)),
            ]),
          ),
          Text(_t(t['pnl'] as num?), style: TextStyle(color: _cor(t['pnl'] as num?), fontWeight: FontWeight.w900, fontSize: 15)),
        ]);
      },
    );
  }

  Widget _raiox() {
    final rx = (dados['raiox'] as List?) ?? const [];
    return ListView(padding: const EdgeInsets.all(14), children: [
      for (final x in rx)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${x['t']}', style: const TextStyle(color: _ouro, fontWeight: FontWeight.w900, fontSize: 14)),
            Text('${x['v']}', style: const TextStyle(color: Colors.white, fontSize: 14)),
          ]),
        ),
    ]);
  }
}
