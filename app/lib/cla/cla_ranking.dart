import 'package:flutter/material.dart';

import '../api.dart';
import 'cla_api.dart';
import 'cla_arte.dart';
import 'cla_inicio.dart' show BrasaoClan;
import 'cla_tema.dart';

class ClaRanking extends StatefulWidget {
  const ClaRanking({super.key, required this.api, required this.cla, this.meuClan});
  final Api api;
  final ClaApi cla;
  final String? meuClan;
  @override
  State<ClaRanking> createState() => _ClaRankingState();
}

class _ClaRankingState extends State<ClaRanking> {
  Map<String, dynamic>? _d;
  bool _carregando = true;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.cla.rankingTemporada();
      final itens = ((r['itens'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      // Clãs que ainda não pontuaram na temporada também aparecem, depois dos que pontuaram (a busca "Mais fortes" lista todos).
      try {
        final b = await widget.cla.buscar(ordem: 'nivel');
        final ja = {for (final x in itens) x['clan_id']};
        for (final c in ((b['itens'] as List?) ?? const []).whereType<Map>()) {
          if (ja.contains(c['id'])) continue;
          itens.add({'posicao': itens.length + 1, 'clan_id': c['id'], 'nome': c['nome'], 'sigla': c['sigla'], 'nivel': c['nivel'], 'brasao': c['brasao'], 'pontos': 0, 'vitorias': 0, 'empates': 0, 'derrotas': 0, 'divisao': null});
        }
      } catch (_) {}      // sem a busca, fica só o ranking da temporada
      if (mounted) setState(() {
        _d = {...r, 'itens': itens};
        _carregando = false;
        _erro = null;
      });
    } catch (e) {
      if (mounted) setState(() {
        _carregando = false;
        _erro = e.toString();
      });
    }
  }

  static const _cores = {'Bronze': Color(0xFFB87333), 'Prata': Color(0xFFC0C6D4), 'Ouro': ClaCores.ouro, 'Platina': Color(0xFF8FE3E0), 'Diamante': Color(0xFF8AB4FF)};

  String _aba = 'Geral';
  static const _abas = [('Geral', '🏆'), ('Bronze', '🥉'), ('Prata', '🥈'), ('Ouro', '🥇'), ('Platina', '💠'), ('Diamante', '💎')];

  // Ranking de Clãs (referência 6451): abas por divisão, pódio dos 3 primeiros, lista e "Minha Posição" fixa embaixo.
  @override
  Widget build(BuildContext context) {
    final todos = ((_d?['itens'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final itens = _aba == 'Geral' ? todos : todos.where((x) => x['divisao'] == _aba).toList();
    final meu = todos.where((x) => x['clan_id'] == widget.meuClan).firstOrNull;
    return ClaTela(
      titulo: 'Ranking de Clãs',
      child: ClaEstado(
        carregando: _carregando,
        erro: _erro,
        aoTentar: _carregar,
        vazio: todos.isEmpty && !_carregando && _erro == null ? 'Nenhum clã pontuou nesta temporada ainda.' : null,
        child: Column(children: [
          SizedBox(
            height: 72,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(12, 10, 12, 8), children: [
              for (final (nome, ic) in _abas) _abaBtn(nome, ic),
            ]),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _carregar,
              child: ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 14), children: [
                if (itens.isEmpty)
                  const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('Nenhum clã nesta divisão ainda.', style: TextStyle(color: ClaCores.texto2)))),
                if (itens.isNotEmpty) _podio(itens.take(3).toList()),
                const SizedBox(height: 10),
                if (itens.isNotEmpty)
                  ClaPainel(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                    child: Column(children: [
                      const Padding(
                        padding: EdgeInsets.fromLTRB(8, 0, 8, 6),
                        child: Row(children: [
                          SizedBox(width: 56, child: Text('Posição', style: TextStyle(color: ClaCores.texto2, fontSize: 12))),
                          Expanded(child: Text('Clã', textAlign: TextAlign.center, style: TextStyle(color: ClaCores.texto2, fontSize: 12))),
                          Text('Pontos', style: TextStyle(color: ClaCores.texto2, fontSize: 12)),
                        ]),
                      ),
                      for (final (i, x) in itens.indexed) _linha(x, i + 1),
                    ]),
                  ),
                Padding(padding: const EdgeInsets.only(top: 10), child: Text('Temporada ${_d?['temporada'] ?? ''} · vitória 3 pts, empate 1', textAlign: TextAlign.center, style: const TextStyle(color: ClaCores.texto2, fontSize: 12))),
              ]),
            ),
          ),
          if (meu != null) Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 10), child: _minha(meu)),
        ]),
      ),
    );
  }

  Widget _abaBtn(String nome, String ic) {
    final on = _aba == nome;
    final cor = nome == 'Geral' ? ClaCores.ouro : (_cores[nome] ?? ClaCores.neon);
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: GestureDetector(
        onTap: () => setState(() => _aba = nome),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: on ? LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(cor, Colors.white, .2)!, Color.lerp(cor, Colors.black, .35)!]) : null,
            color: on ? null : ClaCores.painel,
            border: Border.all(color: on ? cor : ClaCores.neon.withValues(alpha: .6), width: 1.6),
          ),
          child: Row(children: [
            Text(ic, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 4),
            Text(nome, style: TextStyle(fontWeight: FontWeight.w800, color: on && nome == 'Geral' ? const Color(0xFF3A2400) : Colors.white)),
          ]),
        ),
      ),
    );
  }

  /// Pódio: 2º à esquerda, 1º no meio (mais alto, dourado) e 3º à direita.
  Widget _podio(List<Map<String, dynamic>> top) {
    Widget coluna(int pos) {
      if (top.length < pos) return const Expanded(child: SizedBox());
      final x = top[pos - 1];
      final cor = switch (pos) { 1 => ClaCores.ouro, 2 => const Color(0xFFC0C6D4), _ => const Color(0xFFCD7F32) };
      final altura = switch (pos) { 1 => 96.0, 2 => 70.0, _ => 56.0 };
      return Expanded(
        child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
          BrasaoClan(brasao: x['brasao'] as String?, tamanho: pos == 1 ? 84 : 64),
          const SizedBox(height: 4),
          Container(
            height: altura,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(cor, Colors.white, .1)!, Color.lerp(cor, Colors.black, .6)!]),
              border: Border.all(color: cor, width: 2),
              boxShadow: [BoxShadow(color: cor.withValues(alpha: .45), blurRadius: 12)],
            ),
            child: FittedBox(fit: BoxFit.scaleDown, child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('$pos', style: const TextStyle(fontFamily: 'Baloo2', fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(blurRadius: 4)])),
              FittedBox(fit: BoxFit.scaleDown, child: Text('${x['nome']}', style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white))),
              FittedBox(fit: BoxFit.scaleDown, child: Text('👑 ${x['pontos']} pts', style: const TextStyle(fontSize: 12, color: Colors.white))),
            ])),
          ),
        ]),
      );
    }

    return SizedBox(height: 215, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [coluna(2), coluna(1), coluna(3)]));
  }

  Widget _linha(Map<String, dynamic> x, int pos) {
    final meu = x['clan_id'] == widget.meuClan;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: meu ? const LinearGradient(colors: [Color(0xFF8A6410), Color(0xFF3A2A08)]) : null,
        color: meu ? null : const Color(0x55000000),
        border: Border.all(color: meu ? ClaCores.ouro : ClaCores.neon.withValues(alpha: .35), width: meu ? 2 : 1),
      ),
      child: Row(children: [
        SizedBox(width: 40, child: MedalhaRank(posicao: pos, tamanho: 34)),
        BrasaoClan(brasao: x['brasao'] as String?, tamanho: 30),
        const SizedBox(width: 6),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${x['nome']} [${x['sigla']}]', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            Text('${x['vitorias']}V ${x['empates']}E ${x['derrotas']}D · Nv ${x['nivel']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: ClaCores.texto2, fontSize: 11.5)),
          ]),
        ),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              x['divisao'] == null ? const ClaChip('Sem pontos', cor: ClaCores.texto2) : ClaChip('${x['divisao']}', cor: _cores[x['divisao']] ?? ClaCores.texto2),
              const SizedBox(width: 6),
              Text('👑 ${x['pontos']}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: meu ? ClaCores.ouroClaro : Colors.white)),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _minha(Map<String, dynamic> x) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: const LinearGradient(colors: [Color(0xFF3A2A08), Color(0xFF0D1E4A)]),
          border: Border.all(color: ClaCores.ouro, width: 2.4),
          boxShadow: [BoxShadow(color: ClaCores.ouro.withValues(alpha: .45), blurRadius: 14)],
        ),
        child: Row(children: [
          BrasaoClan(brasao: x['brasao'] as String?, tamanho: 40),
          const SizedBox(width: 8),
          Expanded(child: Text('${x['nome']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
          Column(children: [
            const Text('Minha Posição', style: TextStyle(color: ClaCores.texto2, fontSize: 11)),
            Text('#${x['posicao']}', style: const TextStyle(fontFamily: 'Baloo2', fontSize: 22, fontWeight: FontWeight.w900, color: ClaCores.ouroClaro)),
          ]),
        ]),
      );
}


/// Placa de título com asas douradas (ex.: ESCALADOS).
