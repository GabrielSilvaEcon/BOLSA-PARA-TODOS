import 'package:flutter/material.dart' hide Semantics, Text;

import 'api.dart';
import 'conta.dart';
import 'idioma/pecas.dart';
import 'pecas_ouro.dart';
import 'perfil_pecas.dart' show rubik;

/// Advertências, bloqueios de conversa e suspensão da própria conta: o motivo de cada um e o campo para contestar (uma vez por decisão).
/// Com a conta suspensa ela toma o lugar do jogo, sem voltar; fora disso, abre pelas Configurações.
class SituacaoConta extends StatefulWidget {
  const SituacaoConta({super.key, required this.api, required this.dados, this.seguranca = const SegurancaConta()});
  final Api api;

  /// A resposta de GET /conta/situacao.
  final Map<String, dynamic> dados;
  final SegurancaConta seguranca;

  @override
  State<SituacaoConta> createState() => _SituacaoContaState();
}

class _SituacaoContaState extends State<SituacaoConta> {
  late Map<String, dynamic> _d = widget.dados;
  final _texto = TextEditingController();
  String? _escrevendo, _aviso; // a punição que está sendo contestada
  bool _ocupado = false;

  bool get _suspensa => _d['suspensa'] == true;

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  Future<void> _enviar(String id) async {
    if (_texto.text.trim().length < 10) return setState(() => _aviso = 'Conte o que aconteceu, com pelo menos 10 letras.');
    FocusScope.of(context).unfocus();
    setState(() => (_ocupado = true, _aviso = null));
    try {
      final r = await widget.api.post('/conta/contestar', {'id': id, 'texto': _texto.text.trim()});
      if (!mounted) return;
      _texto.clear();
      setState(() => (_d = r, _escrevendo = null));
    } catch (e) {
      if (mounted) setState(() => _aviso = motivoDoServidor(e) ?? 'Confira a sua internet e tente de novo.');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  static String _data(Object? iso) => '$iso'.length >= 10 ? '${'$iso'.substring(8, 10)}/${'$iso'.substring(5, 7)}/${'$iso'.substring(0, 4)}' : '';

  Widget _item(Map d, double u) {
    final id = '${d['id']}', ativa = d['ativa'] == true, contesta = '${d['contestacao']}', ate = _data(d['ate']);
    final estado = switch (contesta) {
      'aberta' => 'Contestação enviada. Vamos analisar e avisar você.',
      'aceita' => 'Contestação aceita: a punição foi retirada.',
      'negada' => 'Contestação analisada: a decisão foi mantida.',
      _ => d['anulada'] == true ? 'A punição foi retirada.' : null,
    };
    return Padding(
      padding: EdgeInsets.only(top: 34 * u),
      child: PainelOuro(
        u: u,
        apagado: !ativa,
        child: Padding(
          padding: EdgeInsets.fromLTRB(46 * u, 38 * u, 46 * u, 40 * u),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${d['punicao']}', style: rubik(52 * u, p: FontWeight.w600, cor: ouroLetra)),
            SizedBox(height: 10 * u),
            Text('Motivo: ${d['motivo']}', style: rubik(45 * u)),
            SizedBox(height: 6 * u),
            Text(d['tipo'] == 'silencio' ? 'De ${_data(d['em'])} até $ate' : 'Em ${_data(d['em'])}', style: rubik(41 * u, cor: cinzaLetra)),
            if (estado != null) Padding(padding: EdgeInsets.only(top: 20 * u), child: Text(estado, style: rubik(43 * u, cor: contesta == 'negada' ? const Color(0xFFFFC9A8) : const Color(0xFF63CE90)))),
            if ('${d['resposta'] ?? ''}'.isNotEmpty) Padding(padding: EdgeInsets.only(top: 10 * u), child: TextoLivre('${d['resposta']}', style: rubik(43 * u, cor: cinzaLetra))),
            if (contesta.isEmpty && d['anulada'] != true)
              if (_escrevendo == id) ...[
                SizedBox(height: 26 * u),
                TextField(
                  key: const Key('contestar_texto'),
                  controller: _texto,
                  minLines: 3,
                  maxLines: 6,
                  maxLength: 500,
                  style: rubik(44 * u),
                  decoration: InputDecoration(
                    hintText: tr('Por que a decisão está errada?'),
                    hintStyle: rubik(44 * u, cor: cinzaLetra),
                    counterStyle: rubik(34 * u, cor: cinzaLetra),
                    filled: true,
                    fillColor: const Color(0xFF102A5A),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(28 * u), borderSide: BorderSide(color: const Color(0xFF3A5C9C), width: 4 * u)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(28 * u), borderSide: BorderSide(color: ouroLetra, width: 5 * u)),
                  ),
                ),
                if (_aviso != null) Padding(padding: EdgeInsets.only(bottom: 20 * u), child: Text(_aviso!, style: rubik(42 * u, cor: const Color(0xFFFFC9A8)))),
                Center(child: BotaoOuro(_ocupado ? 'AGUARDE…' : 'ENVIAR', key: const Key('contestar_enviar'), u: u, larg: 760, alt: 124, tam: 50, aoTocar: _ocupado ? null : () => _enviar(id))),
              ] else
                Padding(
                  padding: EdgeInsets.only(top: 28 * u),
                  child: Center(child: BotaoOuro('CONTESTAR', key: Key('contestar_$id'), u: u, larg: 760, alt: 124, tam: 50, azul: true, aoTocar: () => setState(() {
                        _escrevendo = id;
                        _aviso = null;
                        _texto.clear();
                      }))),
                ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final itens = (_d['itens'] as List).whereType<Map>().where((d) => !_suspensa || (d['tipo'] == 'suspensao' && d['ativa'] == true)).toList();
    return Scaffold(
      key: const Key('situacao_conta'),
      backgroundColor: fundoNoite,
      body: MediaQuery.withNoTextScaling(
        child: LayoutBuilder(builder: (context, z) {
          final u = escalaArte(z.maxWidth);
          return Stack(fit: StackFit.expand, children: [
            Image.asset('assets/entrar/cena.webp', fit: BoxFit.cover, alignment: Alignment.topCenter),
            const ColoredBox(color: Color(0xCC060C18)),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(vertical: 30 * u),
                  child: SizedBox(
                    width: 1240 * u,
                    child: Column(children: [
                      if (!_suspensa) Align(alignment: Alignment.centerLeft, child: VoltarOuro(u: u, tam: 140)),
                      SizedBox(height: 20 * u),
                      FittedBox(fit: BoxFit.scaleDown, child: Text(_suspensa ? 'SUA CONTA ESTÁ SUSPENSA' : 'ADVERTÊNCIAS E BLOQUEIOS', style: rubik(64 * u, p: FontWeight.w600, cor: ouroLetra))),
                      SizedBox(height: 18 * u),
                      Text(_suspensa ? 'Você não pode jogar enquanto ela estiver suspensa. Se achar que foi engano, conteste.' : 'Se achar que uma decisão foi engano, você pode contestar uma vez.',
                          textAlign: TextAlign.center, style: rubik(46 * u)),
                      for (final d in itens) _item(d, u),
                      if (_suspensa) ...[
                        SizedBox(height: 44 * u),
                        BotaoOuro('SAIR DA CONTA', key: const Key('situacao_sair'), u: u, larg: 1000, alt: 136, tam: 56, aoTocar: () => widget.seguranca.sairTudo()),
                        SizedBox(height: 14 * u),
                        TextButton(
                          key: const Key('situacao_conta_tela'),
                          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ContaTela(api: widget.api, seguranca: widget.seguranca))),
                          child: Text('Baixar meus dados ou excluir a conta', style: rubik(46 * u, p: FontWeight.w500, cor: ouroLetra)),
                        ),
                      ],
                    ]),
                  ),
                ),
              ),
            ),
          ]);
        }),
      ),
    );
  }
}
