import 'dart:async';

import 'package:flutter/material.dart';

import 'cla_api.dart';
import 'cla_inicio.dart' show paraCentavos;
import 'cla_tema.dart';

/// Guerra de Clãs AO VIVO: 48 horas, todos os clãs contra todos, nos gráficos reais de cripto. Banca igual para todos (a do servidor).
/// NENHUMA regra aqui: preço, lucro, placar e prêmio vêm prontos do servidor; o app só pede a ordem e mostra a resposta.
class ClaGuerraViva extends StatefulWidget {
  const ClaGuerraViva({super.key, required this.api, required this.clanId});
  final ClaApi api;
  final String clanId;
  @override
  State<ClaGuerraViva> createState() => _ClaGuerraVivaState();
}

class _ClaGuerraVivaState extends State<ClaGuerraViva> {
  Map<String, dynamic>? _e;
  String? _erro;
  bool _enviando = false;
  String _moeda = 'BTC';
  List<double> _velas = const [];
  final _valor = TextEditingController();
  String _chave = chaveOp();
  Timer? _placar, _relogio;
  final _desdeCarga = Stopwatch();
  DateTime? _agoraServidor;

  @override
  void initState() {
    super.initState();
    _carregar();
    _placar = Timer.periodic(const Duration(seconds: 6), (_) => _carregar(silencioso: true));
    _relogio = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _e?['guerra']?['estado'] == 'ao_vivo') setState(() {});
    });
  }

  @override
  void dispose() {
    _placar?.cancel();
    _relogio?.cancel();
    _valor.dispose();
    super.dispose();
  }

  Future<void> _carregar({bool silencioso = false}) async {
    try {
      final r = await widget.api.guerraViva(widget.clanId);
      if (!mounted) return;
      _agoraServidor = DateTime.tryParse('${r['guerra']?['agora']}');
      _desdeCarga
        ..reset()
        ..start();
      setState(() {
        _e = r;
        _erro = null;
      });
      _grafico();
    } catch (e) {
      if (mounted && !silencioso) setState(() => _erro = e.toString());
    }
  }

  Future<void> _grafico() async {
    if (_e?['guerra']?['estado'] != 'ao_vivo') return;
    try {
      final r = await widget.api.graficoViva(widget.clanId, _moeda);
      final v = ((r['velas'] as List?) ?? const []).whereType<Map>().map((x) => (x['f'] as num).toDouble()).toList();
      if (mounted) setState(() => _velas = v);
    } catch (_) {}      // o gráfico é enfeite: sem ele a ordem continua valendo
  }

  Future<void> _ordem(String lado) async {
    final v = paraCentavos(_valor.text);
    if (v == null || v <= 0) {
      aviso(context, 'Informe quanto da banca usar.', erro: true);
      return;
    }
    setState(() => _enviando = true);
    try {
      await widget.api.abrirOrdem(widget.clanId, _moeda, lado, v, _chave);
      _chave = chaveOp();
      _valor.clear();
      await _carregar();
      if (mounted) aviso(context, lado == 'compra' ? 'Compra aberta.' : 'Venda aberta.');
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _fechar(String id) async {
    setState(() => _enviando = true);
    try {
      final r = await widget.api.fecharPosicao(widget.clanId, id);
      await _carregar();
      if (mounted && r['pnl'] != null) aviso(context, 'Posição fechada: ${tcentavos(r['pnl'] as num, sinal: true)}');
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  String _contagem() {
    final g = _e?['guerra'] as Map?;
    final fim = DateTime.tryParse('${g?['fim']}');
    if (fim == null || _agoraServidor == null) return '--:--:--';
    final falta = fim.difference(_agoraServidor!.add(_desdeCarga.elapsed));
    if (falta.isNegative) return '00:00:00';
    String d(int n) => n.toString().padLeft(2, '0');
    return '${d(falta.inHours)}:${d(falta.inMinutes % 60)}:${d(falta.inSeconds % 60)}';
  }

  @override
  Widget build(BuildContext context) {
    final e = _e;
    return ClaTela(
      titulo: 'Guerra de Clãs',
      child: e == null
          ? ClaEstado(carregando: _erro == null, erro: _erro, aoTentar: _carregar)
          : RefreshIndicator(
              onRefresh: _carregar,
              child: ListView(padding: const EdgeInsets.all(14), children: [
                _cabeca(e),
                const SizedBox(height: 12),
                if (e['guerra']['estado'] == 'ao_vivo') ...[
                  _minhaConta(e),
                  const SizedBox(height: 12),
                  _mercado(e),
                  const SizedBox(height: 12),
                  _posicoes(e),
                  const SizedBox(height: 12),
                ],
                _placarClas(e),
                const SizedBox(height: 12),
                _meuCla(e),
                const SizedBox(height: 12),
                _regras(e),
              ]),
            ),
    );
  }

  Widget _cabeca(Map<String, dynamic> e) {
    final g = e['guerra'] as Map;
    final regras = e['regras'] as Map;
    final ao = g['estado'] == 'ao_vivo';
    final res = e['resultado'] as Map?;
    final vencedor = res?['vencedor'] as String?;
    final euGanhei = vencedor != null && vencedor == widget.clanId;
    return ClaPainel(
      destaque: true,
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(ao ? Icons.circle : Icons.flag_rounded, size: 12, color: ao ? ClaCores.vermelho : ClaCores.ouro),
          const SizedBox(width: 6),
          Text(ao ? 'AO VIVO · 48 HORAS' : 'GUERRA ENCERRADA', style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
        ]),
        const SizedBox(height: 6),
        if (ao)
          Text(_contagem(), key: const Key('gv_contagem'), style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: ClaCores.ouroClaro))
        else
          Text(
            res == null
                ? 'Apurando…'
                : vencedor == null
                    ? 'Sem vencedor: nenhum clã reuniu jogadores suficientes.'
                    : euGanhei
                        ? 'SEU CLÃ VENCEU!'
                        : 'Vencedor: ${_nomeDe(res, vencedor)}',
            key: const Key('gv_resultado'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: euGanhei ? ClaCores.verde : ClaCores.texto),
          ),
        const SizedBox(height: 8),
        Text('Prêmio do clã vencedor: ${tcentavos(regras['premio'] as num?)}', key: const Key('gv_premio'), style: const TextStyle(fontWeight: FontWeight.w800, color: ClaCores.ouro)),
        const SizedBox(height: 2),
        Text('Todos jogam com a mesma banca de ${tcentavos(regras['banca'] as num?)}', style: const TextStyle(color: ClaCores.texto2, fontSize: 12)),
        if (!ao) const Padding(padding: EdgeInsets.only(top: 6), child: Text('A próxima guerra começa no sábado, às 00h.', style: TextStyle(color: ClaCores.texto2, fontSize: 12))),
      ]),
    );
  }

  String _nomeDe(Map res, String id) {
    final c = ((res['clas'] as List?) ?? const []).whereType<Map>().where((x) => x['clan_id'] == id);
    return c.isEmpty ? '—' : '${c.first['nome']}';
  }

  Widget _minhaConta(Map<String, dynamic> e) {
    final eu = e['eu'] as Map;
    final regras = e['regras'] as Map;
    final ret = (eu['retorno_pct'] as num?)?.toDouble() ?? 0;
    return ClaPainel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const ClaTitulo('Minha banca'),
        Row(children: [
          Expanded(child: _dado('Patrimônio', tcentavos(eu['patrimonio'] as num?), key: const Key('gv_patrimonio'))),
          Expanded(child: _dado('Retorno', '${ret >= 0 ? '+' : ''}${ret.toStringAsFixed(2)}%', cor: ret >= 0 ? ClaCores.verde : ClaCores.vermelho, key: const Key('gv_retorno'))),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: _dado('Livre', tcentavos(eu['caixa'] as num?))),
          Expanded(child: _dado('Operações', '${eu['ops']}/${regras['max_operacoes']}')),
        ]),
      ]),
    );
  }

  Widget _dado(String t, String v, {Color? cor, Key? key}) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t, style: const TextStyle(color: ClaCores.texto2, fontSize: 12)),
        Text(v, key: key, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: cor ?? ClaCores.texto)),
      ]);

  Widget _mercado(Map<String, dynamic> e) {
    final moedas = ((e['regras'] as Map)['moedas'] as List).whereType<Map>().toList();
    final precos = (e['precos'] as Map?) ?? const {};
    final eu = e['eu'] as Map;
    final caixa = (eu['caixa'] as num?)?.toInt() ?? 0;
    return ClaPainel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const ClaTitulo('Mercado ao vivo'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final m in moedas)
            ChoiceChip(
              key: ValueKey('gv_moeda_${m['simbolo']}'),
              label: Text('${m['simbolo']}'),
              selected: _moeda == m['simbolo'],
              onSelected: (_) {
                setState(() {
                  _moeda = '${m['simbolo']}';
                  _velas = const [];
                });
                _grafico();
              },
            ),
        ]),
        const SizedBox(height: 10),
        Text(precos[_moeda] == null ? 'Preço indisponível' : 'US\$ ${_preco(precos[_moeda] as num)}', key: const Key('gv_preco'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
        const SizedBox(height: 6),
        SizedBox(height: 120, width: double.infinity, child: CustomPaint(key: const Key('gv_grafico'), painter: _Linha(_velas))),
        const SizedBox(height: 10),
        TextField(
          key: const Key('gv_valor'),
          controller: _valor,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Quanto da banca usar', prefixText: 'T\$ ', isDense: true),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          for (final p in const [25, 50, 100])
            ActionChip(
              key: ValueKey('gv_pct_$p'),
              label: Text('$p%'),
              onPressed: () => setState(() => _valor.text = (caixa * p / 100 / 100 * (p == 100 ? .998 : 1)).toStringAsFixed(2).replaceAll('.', ',')),
            ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: ClaBotao('COMPRAR', key: const Key('gv_comprar'), ocupado: _enviando, aoPressionar: _enviando ? null : () => _ordem('compra'))),
          const SizedBox(width: 10),
          Expanded(child: ClaBotao('VENDER', key: const Key('gv_vender'), perigo: true, ocupado: _enviando, aoPressionar: _enviando ? null : () => _ordem('venda'))),
        ]),
        const SizedBox(height: 6),
        Text('Comprar ganha se subir; vender ganha se cair. Custo de ${((e['regras'] as Map)['custo_pct'] as num?) ?? 0}% por abertura e fechamento.', style: const TextStyle(color: ClaCores.texto2, fontSize: 11)),
      ]),
    );
  }

  String _preco(num p) => p >= 100 ? p.toStringAsFixed(2) : p.toStringAsFixed(p >= 1 ? 3 : 5);

  Widget _posicoes(Map<String, dynamic> e) {
    final pos = ((e['eu'] as Map)['posicoes'] as List).whereType<Map>().toList();
    return ClaPainel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const ClaTitulo('Minhas posições'),
        if (pos.isEmpty) const Text('Nenhuma posição aberta. No fim da guerra elas fecham sozinhas.', key: Key('gv_sem_posicoes'), style: TextStyle(color: ClaCores.texto2)),
        for (final p in pos)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${p['lado'] == 'compra' ? 'Compra' : 'Venda'} ${p['moeda']} · ${tcentavos(p['valor'] as num?)}', style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text('${tcentavos(p['pnl'] as num?, sinal: true)} (${((p['pnl_pct'] as num?) ?? 0) >= 0 ? '+' : ''}${p['pnl_pct']}%)',
                      style: TextStyle(color: ((p['pnl'] as num?) ?? 0) >= 0 ? ClaCores.verde : ClaCores.vermelho, fontWeight: FontWeight.w800)),
                ]),
              ),
              FilledButton(key: ValueKey('gv_fechar_${p['id']}'), onPressed: _enviando ? null : () => _fechar('${p['id']}'), child: const Text('Fechar')),
            ]),
          ),
      ]),
    );
  }

  Widget _placarClas(Map<String, dynamic> e) {
    final rk = ((e['ranking'] as List?) ?? const []).whereType<Map>().toList();
    final minimo = (e['regras'] as Map)['min_jogadores'];
    return ClaPainel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const ClaTitulo('Placar dos clãs'),
        if (rk.isEmpty) const Text('Ninguém operou ainda. Seja o primeiro!', key: Key('gv_ranking_vazio'), style: TextStyle(color: ClaCores.texto2)),
        for (final c in rk)
          Container(
            key: ValueKey('gv_rank_${c['clan_id']}'),
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(color: c['clan_id'] == widget.clanId ? ClaCores.painel2 : Colors.transparent, borderRadius: BorderRadius.circular(10)),
            child: Row(children: [
              SizedBox(width: 28, child: Text('${c['posicao']}º', style: const TextStyle(fontWeight: FontWeight.w900, color: ClaCores.ouro))),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${c['nome']} [${c['sigla']}]', style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text(c['qualificado'] == true ? '${c['jogadores']} jogadores' : '${c['jogadores']} jogadores · precisa de $minimo para valer', style: const TextStyle(color: ClaCores.texto2, fontSize: 12)),
                ]),
              ),
              Text('${((c['pontuacao'] as num?) ?? 0) >= 0 ? '+' : ''}${((c['pontuacao'] as num?) ?? 0).toStringAsFixed(2)}%',
                  style: TextStyle(fontWeight: FontWeight.w900, color: ((c['pontuacao'] as num?) ?? 0) >= 0 ? ClaCores.verde : ClaCores.vermelho)),
            ]),
          ),
      ]),
    );
  }

  Widget _meuCla(Map<String, dynamic> e) {
    final m = ((e['meu_cla'] as Map?)?['membros'] as List?)?.whereType<Map>().toList() ?? const [];
    if (m.isEmpty) return const SizedBox.shrink();
    return ClaPainel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const ClaTitulo('Meu clã na guerra'),
        for (final x in m)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              Expanded(child: Text('${x['nome']}')),
              Text('${x['ops']} op.', style: const TextStyle(color: ClaCores.texto2, fontSize: 12)),
              const SizedBox(width: 10),
              Text('${((x['retorno_pct'] as num?) ?? 0) >= 0 ? '+' : ''}${x['retorno_pct']}%', style: TextStyle(fontWeight: FontWeight.w900, color: ((x['retorno_pct'] as num?) ?? 0) >= 0 ? ClaCores.verde : ClaCores.vermelho)),
            ]),
          ),
      ]),
    );
  }

  Widget _regras(Map<String, dynamic> e) {
    final r = e['regras'] as Map;
    return ClaPainel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const ClaTitulo('Como funciona'),
        for (final t in [
          'Todos os clãs disputam juntos, por 48 horas, nos preços reais de cripto.',
          'Cada jogador recebe a mesma banca de ${tcentavos(r['banca'] as num?)}, só para a guerra. Seu saldo da Carteira não é usado.',
          'A nota do clã é a média do retorno dos ${r['melhores']} melhores jogadores. Vale a partir de ${r['min_jogadores']} jogadores.',
          'No fim, as posições abertas fecham sozinhas. O clã de maior nota leva ${tcentavos(r['premio'] as num?)}, dividido entre quem jogou.',
          'No máximo ${r['max_operacoes']} operações por jogador.',
        ])
          Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('• $t', style: const TextStyle(color: ClaCores.texto2, height: 1.3))),
      ]),
    );
  }
}

class _Linha extends CustomPainter {
  _Linha(this.v);
  final List<double> v;

  @override
  void paint(Canvas canvas, Size s) {
    if (v.length < 2) return;
    var mn = v.reduce((a, b) => a < b ? a : b), mx = v.reduce((a, b) => a > b ? a : b);
    if (mx - mn < 1e-12) mx = mn + 1;
    final subiu = v.last >= v.first;
    final cor = subiu ? ClaCores.verde : ClaCores.vermelho;
    final p = Path();
    for (var i = 0; i < v.length; i++) {
      final x = s.width * i / (v.length - 1), y = s.height - (v[i] - mn) / (mx - mn) * s.height;
      i == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
    }
    canvas.drawPath(p, Paint()..color = cor..style = PaintingStyle.stroke..strokeWidth = 2);
    final area = Path.from(p)..lineTo(s.width, s.height)..lineTo(0, s.height)..close();
    canvas.drawPath(area, Paint()..color = cor.withValues(alpha: .12));
  }

  @override
  bool shouldRepaint(_Linha o) => o.v != v;
}
