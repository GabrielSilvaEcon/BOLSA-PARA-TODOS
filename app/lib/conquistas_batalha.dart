import 'package:flutter/material.dart';

import 'api.dart';
import 'navegacao.dart' show saldoMudou;
import 'revelacao.dart' show Premio, revelarPremios;
import 'som.dart';

/// Conquistas das batalhas: missões do dia (pontos extras do Ticker Pass), medalhas em bronze/prata/ouro com prêmio
/// e a vitrine (até 3 medalhas que os adversários veem). Quem conta e paga é o servidor.
Future<void> abrirConquistasBatalha(BuildContext context, Api api) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ConquistasBatalhaTela(api: api)));

const _corNivel = {'bronze': Color(0xFFE0803A), 'prata': Color(0xFFC0C7D4), 'ouro': Color(0xFFF2B84B)};
/// Arte de cada medalha (prateada; o app pinta de bronze ou ouro). Sem arte ainda: o emoji.
const _arteMedalha = {
  'vitorias': 'assets/conquistas/medalha_vencedor.webp',
  'liga': 'assets/conquistas/medalha_escalador.webp',
  'dias': 'assets/conquistas/medalha_assiduo.webp',
  'partidas': 'assets/conquistas/medalha_veterano.webp',
};
const _tinta = {'bronze': Color(0xFFE6A46A), 'prata': Color(0xFFFFFFFF), 'ouro': Color(0xFFFFD24A)};

/// A medalha desenhada (com a cor do nível) ou o emoji, se ela ainda não tem arte.
Widget desenhoMedalha(Map m, String? nivel, double tam) {
  final arte = _arteMedalha[m['id']];
  if (arte == null) return Text('${m['emblema']}', style: TextStyle(fontSize: tam * 0.8));
  final img = Image.asset(arte, width: tam, height: tam, fit: BoxFit.contain);
  return nivel == null ? img : ColorFiltered(colorFilter: ColorFilter.mode(_tinta[nivel]!, BlendMode.modulate), child: img);
}

const _nomeNivel = {'bronze': 'Bronze', 'prata': 'Prata', 'ouro': 'Ouro'};

String rotuloPremio(Map p) => switch (p['tipo']) {
      'ts' => 'T\$ ${p['valor']}',
      'fragmentos' => '🃏 ${p['valor']}',
      _ => '🎁',
    };

class ConquistasBatalhaTela extends StatefulWidget {
  const ConquistasBatalhaTela({super.key, required this.api, this.aprender});
  final Api api;

  /// Medalhas do Aprender ({ok, total, medalhas}), que o Meu Perfil manda para mostrar tudo no mesmo lugar.
  final Map? aprender;

  @override
  State<ConquistasBatalhaTela> createState() => _ConquistasBatalhaTelaState();
}

class _ConquistasBatalhaTelaState extends State<ConquistasBatalhaTela> {
  Map<String, dynamic>? _d;
  String? _erro;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    _ler();
  }

  Future<void> _ler() async {
    try {
      final r = await widget.api.get('/batalha/conquistas');
      if (mounted) setState(() => (_d = r, _erro = null));
    } catch (e) {
      if (mounted) setState(() => _erro = '$e');
    }
  }

  void _aviso(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _pedir(String rota, Map<String, dynamic> corpo, String Function(Map) texto) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    try {
      final r = await widget.api.post(rota, corpo);
      if (mounted) {
        setState(() => _d = (r['conquistas'] as Map?)?.cast<String, dynamic>() ?? _d);
        saldoMudou.value++;
        final ganhos = Premio.da(r);
        if (ganhos.isEmpty) Som.tocar('moeda');
        await revelarPremios(context, ganhos, api: widget.api);
        if (mounted) _aviso(texto(r));
      }
    } catch (e) {
      if (mounted) _aviso('$e');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _vitrine(String id) async {
    final atual = ((_d?['vitrine'] as List?) ?? const []).map((e) => '$e').toList();
    final novo = atual.contains(id) ? (atual..remove(id)) : [...atual, id];
    if (novo.length > 3) {
      _aviso('A vitrine mostra até 3 medalhas. Tire uma antes.');
      return;
    }
    try {
      final r = await widget.api.post('/batalha/vitrine', {'ids': novo});
      if (mounted) setState(() => _d = {...?_d, 'vitrine': r['vitrine']});
    } catch (e) {
      if (mounted) _aviso('$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      backgroundColor: const Color(0xFF0A1430),
      appBar: AppBar(backgroundColor: const Color(0xFF0F1E46), foregroundColor: Colors.white, title: const Text('Conquistas')),
      body: d == null
          ? Center(child: _erro == null ? const CircularProgressIndicator() : TextButton(onPressed: _ler, child: Text('Tentar de novo\n$_erro', textAlign: TextAlign.center)))
          : RefreshIndicator(
              onRefresh: _ler,
              child: ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 30), children: [
                Row(children: [
                  Image.asset('assets/conquistas/missoes_dia.webp', width: 52, height: 52),
                  const SizedBox(width: 8),
                  Expanded(child: _titulo('Missões do dia', 'Cumpra e ganhe pontos extras do Ticker Pass')),
                ]),
                for (final m in ((d['missoes'] as List?) ?? const []).cast<Map>()) _missao(m),
                const SizedBox(height: 18),
                _recordes((d['recordes'] as Map?) ?? const {}),
                const SizedBox(height: 18),
                _titulo('🏅 Medalhas', 'Toque na ⭐ para mostrar até 3 na sua vitrine'),
                for (final m in ((d['medalhas'] as List?) ?? const []).cast<Map>()) _medalha(m, ((d['vitrine'] as List?) ?? const []).contains(m['id'])),
                if (widget.aprender != null) _doAprender(widget.aprender!),
              ]),
            ),
    );
  }

  Widget _titulo(String t, String sub) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white)),
          Text(sub, style: const TextStyle(fontSize: 12.5, color: Color(0xFFA9B8DA))),
        ]),
      );

  BoxDecoration _caixa(Color borda) => BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF16295A), Color(0xFF0E1B40)]),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borda, width: 1.4),
      );

  Widget _doAprender(Map a) {
    final med = ((a['medalhas'] as List?) ?? const []).whereType<Map>().toList();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _titulo('🎓 Medalhas do Aprender', '${a['ok'] ?? 0} de ${a['total'] ?? 0} conquistadas'),
        if (med.isEmpty) const Text('Conclua lições no Aprender para ganhar as primeiras.', style: TextStyle(color: Colors.white)),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final m in med)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: _caixa(const Color(0x99F2B84B)),
              child: Text('${m['emblema'] ?? '🏅'} ${m['nome']}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Colors.white)),
            ),
        ]),
      ]),
    );
  }

  Widget _missao(Map m) {
    final p = (m['progresso'] as num).toInt(), meta = (m['meta'] as num).toInt();
    final pego = m['pego'] == true, pronto = p >= meta && !pego;
    return Container(
      key: Key('missao_${m['id']}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: _caixa(pronto ? const Color(0xFF3DDC84) : const Color(0x553F78D8)),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${m['nome']}', style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white, fontSize: 15)),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(value: meta == 0 ? 0 : p / meta, minHeight: 8, backgroundColor: const Color(0x33FFFFFF), color: const Color(0xFF3DDC84)),
            ),
            const SizedBox(height: 4),
            Text('$p / $meta · +${m['pts']} pts do Pass', style: const TextStyle(fontSize: 12, color: Color(0xFFA9B8DA))),
          ]),
        ),
        const SizedBox(width: 10),
        pego
            ? const Text('✅', style: TextStyle(fontSize: 24))
            : FilledButton(
                key: Key('missao_pegar_${m['id']}'),
                onPressed: pronto ? () => _pedir('/batalha/missoes/resgatar', {'id': m['id']}, (r) => '🎯 +${r['pts']} pontos no Ticker Pass!') : null,
                child: const Text('Pegar'),
              ),
      ]),
    );
  }

  Widget _recordes(Map r) => Container(
        padding: const EdgeInsets.all(12),
        decoration: _caixa(const Color(0xFFF2B84B)),
        child: Row(children: [
          Expanded(child: _numero('🔥 Maior sequência', '${r['melhor_seq'] ?? 0} vitórias')),
          Expanded(child: _numero('🏆 Vitórias', '${r['vitorias'] ?? 0}')),
        ]),
      );

  Widget _numero(String t, String v) => Column(children: [
        Text(t, style: const TextStyle(fontSize: 12.5, color: Color(0xFFFFC93C), fontWeight: FontWeight.w800)),
        Text(v, style: const TextStyle(fontSize: 20, color: Colors.white, fontWeight: FontWeight.w900)),
      ]);

  Widget _medalha(Map m, bool naVitrine) {
    final alc = (m['alcancado'] as num).toInt();
    final niveis = ((m['niveis'] as List?) ?? const []).cast<Map>();
    final cor = alc == 0 ? const Color(0x553F78D8) : _corNivel[niveis[alc - 1]['nivel']]!;
    return Container(
      key: Key('medalha_${m['id']}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: _caixa(cor),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Opacity(opacity: alc == 0 ? 0.4 : 1, child: desenhoMedalha(m, alc == 0 ? null : '${niveis[alc - 1]['nivel']}', 44)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${m['nome']}', style: TextStyle(fontWeight: FontWeight.w900, color: cor == const Color(0x553F78D8) ? Colors.white : cor, fontSize: 17)),
              Text(alc == 0 ? 'Ainda sem nível' : 'Nível ${_nomeNivel[niveis[alc - 1]['nivel']]}', style: const TextStyle(fontSize: 12, color: Color(0xFFA9B8DA))),
            ]),
          ),
          IconButton(
            key: Key('vitrine_${m['id']}'),
            tooltip: 'Vitrine',
            onPressed: alc == 0 ? null : () => _vitrine('${m['id']}'),
            icon: Icon(naVitrine ? Icons.star_rounded : Icons.star_border_rounded, color: naVitrine ? const Color(0xFFFFC93C) : const Color(0xFFA9B8DA), size: 30),
          ),
        ]),
        const SizedBox(height: 6),
        for (final n in niveis) _nivel(m, n),
      ]),
    );
  }

  Widget _nivel(Map m, Map n) {
    final ok = n['ok'] == true, pego = n['pego'] == true;
    final cor = _corNivel[n['nivel']]!;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(children: [
        Icon(ok ? Icons.military_tech_rounded : Icons.lock_outline_rounded, color: ok ? cor : const Color(0x66FFFFFF), size: 22),
        const SizedBox(width: 6),
        Expanded(child: Text('${n['desc']}', style: TextStyle(fontSize: 13, color: ok ? Colors.white : const Color(0xFFA9B8DA)))),
        pego
            ? const Text('✅', style: TextStyle(fontSize: 18))
            : TextButton(
                key: Key('medalha_pegar_${m['id']}_${n['nivel']}'),
                onPressed: ok
                    ? () => _pedir('/batalha/conquistas/resgatar', {'id': m['id'], 'nivel': n['nivel']},
                        (r) => '🏅 Medalha ${_nomeNivel[n['nivel']]}! ${rotuloPremio(r)}${r['nome'] != null ? ' de ${r['nome']}' : ''}')
                    : null,
                child: Text(rotuloPremio((n['premio'] as Map?) ?? const {}), style: TextStyle(fontWeight: FontWeight.w900, color: ok ? cor : const Color(0x66FFFFFF))),
              ),
      ]),
    );
  }
}

/// As medalhas da vitrine (até 3), em linha: para o perfil e a tela de confronto.
class VitrineMedalhas extends StatelessWidget {
  const VitrineMedalhas({super.key, required this.itens, this.tamanho = 22});
  final List itens;
  final double tamanho;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (final v in itens.cast<Map>())
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xAA0A1430), border: Border.all(color: _corNivel[v['nivel']] ?? Colors.white, width: 2)),
            child: desenhoMedalha(v, '${v['nivel']}', tamanho * 1.2),
          ),
      ]);
}
