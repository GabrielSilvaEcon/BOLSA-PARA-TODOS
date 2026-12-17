import 'navegacao.dart';
import 'package:flutter/material.dart';

import 'api.dart';
import 'resultado_partida.dart';
import 'som.dart';

/// Janela "Trazer da Carteira": resgate (saldo do Trade baixo, 1x por semana) e dividendos da semana passada.
/// Devolve true se algum dinheiro foi transferido (a tela de trás relê o saldo).
Future<bool> abrirPonteTrade(BuildContext context, Api api) async {
  final r = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: const Color(0xFF0E1B3D),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (_) => PonteTrade(api: api),
  );
  return r ?? false;
}

class PonteTrade extends StatefulWidget {
  const PonteTrade({super.key, required this.api});
  final Api api;
  @override
  State<PonteTrade> createState() => _PonteTradeState();
}

class _PonteTradeState extends State<PonteTrade> {
  Map<String, dynamic>? _d;
  String? _erro;
  String? _ok;
  bool _enviando = false;
  bool _mudou = false;

  @override
  void initState() {
    super.initState();
    _ler();
  }

  Future<void> _ler() async {
    try {
      final d = await widget.api.get('/trade/ponte');
      if (mounted) setState(() => _d = d);
    } catch (e) {
      if (mounted) setState(() => _erro = e is ApiErro ? e.mensagem : 'Não consegui carregar agora.');
    }
  }

  Future<void> _fazer(String rota) async {
    setState(() {
      _enviando = true;
      _erro = null;
    });
    try {
      final r = await widget.api.post(rota);
      _mudou = true;
      saldoMudou.value++; // topo e Home com o T$ novo na hora
      Som.tocar('moeda');
      if (mounted) setState(() => _ok = '+${_m(r['transferido'])} no Trade!');
      await _ler();
    } catch (e) {
      Som.tocar('erro');
      if (mounted) setState(() => _erro = e is ApiErro ? e.mensagem : 'Não deu certo agora. Tente de novo.');
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  static String _m(Object? v) => ResultadoPartida.moeda((v as num?) ?? 0, sinal: false);

  Widget _cartao({required String titulo, required String texto, required String botao, required bool pode, required VoidCallback acao, required Color cor}) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: const Color(0xFF152A5C), borderRadius: BorderRadius.circular(16), border: Border.all(color: cor.withValues(alpha: 0.6))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(titulo, style: TextStyle(color: cor, fontSize: 16, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text(texto, style: const TextStyle(color: Colors.white70, fontSize: 13)),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: cor, foregroundColor: const Color(0xFF0A1838)),
            onPressed: pode && !_enviando ? acao : null,
            child: Text(botao, style: const TextStyle(fontWeight: FontWeight.w900)),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (pop, _) {
        if (!pop) Navigator.of(context).pop(_mudou);
      },
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: d == null
              ? SizedBox(height: 160, child: Center(child: _erro != null ? Text(_erro!, style: const TextStyle(color: Colors.white)) : const CircularProgressIndicator()))
              : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Text('Trazer da Carteira', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 4),
                  Text('Saldo Trade ${_m(d['saldo_trade'])} · Caixa livre na Carteira ${_m(d['caixa_livre'])}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  _cartao(
                    titulo: 'Resgate da Carteira',
                    texto: d['resgate']['usado'] == true
                        ? 'Você já usou o resgate desta semana. Volta na segunda!'
                        : (d['saldo_trade'] as num) >= (d['resgate']['limite'] as num)
                            ? 'Libera quando o saldo do Trade ficar abaixo de ${_m(d['resgate']['limite'])}. Completa até ${_m(d['resgate']['alvo'])}, 1 vez por semana.'
                            : 'Traga ${_m(d['resgate']['valor'])} do caixa da Carteira e volte para a mesa!',
                    botao: 'RESGATAR ${_m(d['resgate']['valor'])}',
                    pode: d['resgate']['pode'] == true,
                    acao: () => _fazer('/trade/resgate'),
                    cor: const Color(0xFFFFC233),
                  ),
                  _cartao(
                    titulo: 'Dividendos para o Trade',
                    texto: d['dividendos']['usado'] == true
                        ? 'Os dividendos desta semana já foram para o Trade.'
                        : (d['dividendos']['valor'] as num) > 0
                            ? 'Sua Carteira rendeu ${_m(d['dividendos']['valor'])} em dividendos na semana passada.'
                            : 'Sem dividendos na semana passada. Ações que pagam dividendos na Carteira viram munição aqui!',
                    botao: 'MANDAR ${_m(d['dividendos']['valor'])}',
                    pode: d['dividendos']['pode'] == true,
                    acao: () => _fazer('/trade/dividendos'),
                    cor: const Color(0xFF2BD26E),
                  ),
                  if (_ok != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_ok!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF2BD26E), fontSize: 18, fontWeight: FontWeight.w900))),
                  if (_erro != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_erro!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFF6B6B)))),
                  const SizedBox(height: 8),
                  const Text('O dinheiro sai da sua Carteira e entra no Trade. Nada é criado.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 11)),
                ]),
        ),
      ),
    );
  }
}
