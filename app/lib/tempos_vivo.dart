import 'dart:async';

import 'package:flutter/material.dart' hide Text;

import 'idioma/pecas.dart';

import 'api.dart';
import 'grafico/grafico.dart';
import 'grafico/modelo.dart';

/// Gráfico de CONTEXTO do modo Ao vivo: a mesma moeda, na mesma escala de preço, em outro tempo gráfico (1m, 5m, 15m ou 1h), com o candle se formando.
/// Só para olhar (arrastar e dar zoom): não desenha, não opera e não mexe na partida; os desenhos, as ordens e os setups seguem nos candles de 30 s.
Future<void> abrirTemposVivo(BuildContext context, Api api, String base) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xFF081A3C),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => TemposVivo(api: api, base: base),
    );

class TemposVivo extends StatefulWidget {
  const TemposVivo({super.key, required this.api, required this.base});
  final Api api;

  /// Endereço da partida: `/trade/solo/<id>` ou `/trade/salas/<id>`.
  final String base;

  @override
  State<TemposVivo> createState() => _TemposVivoState();
}

class _TemposVivoState extends State<TemposVivo> {
  static const tempos = ['1m', '5m', '15m', '1h'];
  String _tf = '5m';
  List<Vela> _velas = const [];
  String _moeda = '';
  String _erro = '';
  bool _carregando = true;
  Timer? _relogio;

  @override
  void initState() {
    super.initState();
    _carregar();
    _relogio = Timer.periodic(const Duration(seconds: 5), (_) => _carregar(silencioso: true));
  }

  @override
  void dispose() {
    _relogio?.cancel();
    super.dispose();
  }

  Future<void> _carregar({bool silencioso = false}) async {
    final tf = _tf;
    try {
      final r = await widget.api.get('${widget.base}/contexto?tf=$tf');
      if (!mounted || tf != _tf) return; // trocou de tempo no meio: descarta a resposta velha
      setState(() {
        _velas = [for (final c in (r['candles'] as List? ?? const [])) if (c is Map) Vela.de(c)];
        _moeda = '${r['moeda'] ?? ''}';
        _erro = '';
        _carregando = false;
      });
    } catch (e) {
      if (mounted && !silencioso) setState(() {
        _erro = e.toString();
        _carregando = false;
      });
    }
  }

  void _trocar(String tf) {
    if (tf == _tf) return;
    setState(() {
      _tf = tf;
      _velas = const [];
      _carregando = true;
      _erro = '';
    });
    _carregar();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(children: [
        Row(children: [
          Expanded(
            child: Text('Contexto${_moeda.isEmpty ? '' : ' · $_moeda'}', style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)),
          ),
          IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close_rounded, color: Colors.white)),
        ]),
        const Text('Só para olhar: seus desenhos, ordens e setups seguem nos candles de 30 segundos da partida.', style: TextStyle(color: Color(0xFFB5C8E6), fontSize: 12)),
        const SizedBox(height: 10),
        Row(children: [
          for (final t in tempos)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(t, style: TextStyle(fontWeight: FontWeight.w900, color: _tf == t ? Colors.white : const Color(0xFFB9D0F5))),
                selected: _tf == t,
                selectedColor: const Color(0xFF1F6FEB),
                backgroundColor: const Color(0x990A2250),
                onSelected: (_) => _trocar(t),
              ),
            ),
        ]),
        const SizedBox(height: 10),
        Expanded(
          child: _velas.isEmpty
              ? Center(child: _carregando ? const CircularProgressIndicator() : Text(_erro.isEmpty ? 'Sem dados agora.' : _erro, style: const TextStyle(color: Color(0xFFFF8A8A)), textAlign: TextAlign.center))
              : ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: ColoredBox(
                    color: const Color(0xFF021026),
                    child: GraficoNativo(
                      key: ValueKey(_tf),
                      velas: _velas,
                      desenhos: const [],
                      ferramenta: null,
                      somenteLeitura: true,
                      tfNome: _tf,
                      pedirTexto: () async => null,
                      aoMudar: ({bool usouFerramenta = false}) {},
                    ),
                  ),
                ),
        ),
      ]),
    );
  }
}
