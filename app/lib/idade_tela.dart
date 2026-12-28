import 'package:flutter/material.dart' hide Semantics, Text;

import 'api.dart';
import 'confirmacao.dart';
import 'conta.dart';
import 'idioma/pecas.dart';
import 'pecas_ouro.dart';
import 'perfil_pecas.dart' show rubik;

/// A pergunta de idade, uma vez por conta, antes de jogar. Não diz qual é o mínimo antes da resposta, para não induzir.
/// O servidor decide e não guarda a data. Com [volta] ("AAAA-MM-DD"), a pessoa ainda não tem a idade mínima e a tela só explica (vazia: quem informou foi a Google Play).
class IdadeTela extends StatefulWidget {
  const IdadeTela({super.key, required this.api, required this.aoResponder, this.volta, this.seguranca = const SegurancaConta()});
  final Api api;
  final ValueChanged<Map<String, dynamic>> aoResponder;
  final String? volta;
  final SegurancaConta seguranca;

  @override
  State<IdadeTela> createState() => _IdadeTelaState();
}

class _IdadeTelaState extends State<IdadeTela> {
  final _dia = TextEditingController(), _mes = TextEditingController(), _ano = TextEditingController();
  bool _ocupado = false;
  String? _aviso;

  @override
  void dispose() {
    _dia.dispose();
    _mes.dispose();
    _ano.dispose();
    super.dispose();
  }

  /// Quantos anos a pessoa tem, ou nulo se a data não existe.
  int? _anos() {
    final d = int.tryParse(_dia.text), m = int.tryParse(_mes.text), a = int.tryParse(_ano.text), h = DateTime.now();
    if (d == null || m == null || a == null) return null;
    final n = DateTime(a, m, d);
    if (n.day != d || n.month != m || n.year != a || n.isAfter(h) || h.year - a > 120) return null;
    return h.year - a - (h.month < m || (h.month == m && h.day < d) ? 1 : 0);
  }

  Future<void> _responder() async {
    FocusScope.of(context).unfocus();
    final anos = _anos();
    setState(() => _aviso = anos == null ? 'Confira a data de nascimento.' : null);
    if (anos == null) return;
    if (!await perguntar(context, titulo: 'CONFIRME SUA IDADE', texto: 'Você tem $anos anos? Depois não dá para mudar.', sim: 'SIM', nao: 'CORRIGIR', sinal: SinalConfirma.recado, perigo: false) || !mounted) return;
    setState(() => _ocupado = true);
    try {
      final r = await widget.api.post('/idade', {'dia': int.parse(_dia.text), 'mes': int.parse(_mes.text), 'ano': int.parse(_ano.text)});
      if (mounted) widget.aoResponder(r);
    } catch (e) {
      if (mounted) setState(() => _aviso = e is ApiErro ? e.mensagem : 'Confira a sua internet e tente de novo.');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Widget _campo(String rotulo, String chave, TextEditingController c, int max, double u, {bool fim = false}) => Expanded(
        flex: max == 4 ? 4 : 3,
        child: CampoOuro(rotulo, key: Key(chave), u: u, controle: c, tipo: TextInputType.number, max: max, acao: fim ? TextInputAction.done : TextInputAction.next, aoMudar: (t) {
          final so = t.replaceAll(RegExp(r'\D'), '');
          if (so != t) c.value = TextEditingValue(text: so, selection: TextSelection.collapsed(offset: so.length));
          if (so.length == max && !fim) FocusScope.of(context).nextFocus();
        }),
      );

  List<Widget> _pergunta(double u) => [
        FittedBox(fit: BoxFit.scaleDown, child: Text('QUANDO VOCÊ NASCEU?', style: rubik(64 * u, p: FontWeight.w600, cor: ouroLetra))),
        SizedBox(height: 22 * u),
        Text('Perguntamos só uma vez, e a data não fica guardada.', textAlign: TextAlign.center, style: rubik(46 * u, cor: cinzaLetra)),
        SizedBox(height: 14 * u),
        Row(children: [
          _campo('Dia', 'idade_dia', _dia, 2, u),
          SizedBox(width: 24 * u),
          _campo('Mês', 'idade_mes', _mes, 2, u),
          SizedBox(width: 24 * u),
          _campo('Ano', 'idade_ano', _ano, 4, u, fim: true),
        ]),
        if (_aviso != null) Padding(padding: EdgeInsets.only(top: 32 * u), child: Text(_aviso!, textAlign: TextAlign.center, style: rubik(46 * u, cor: const Color(0xFFFFC9A8)))),
        SizedBox(height: 44 * u),
        BotaoOuro(_ocupado ? 'AGUARDE…' : 'CONTINUAR', key: const Key('idade_ok'), u: u, larg: 1000, alt: 136, tam: 56, aoTocar: _ocupado ? null : _responder),
      ];

  List<Widget> _menor(double u, String volta) => [
        FittedBox(fit: BoxFit.scaleDown, child: Text('AINDA NÃO DÁ PARA JOGAR', style: rubik(64 * u, p: FontWeight.w600, cor: ouroLetra))),
        SizedBox(height: 26 * u),
        Text('O TickerHunters é para quem tem 16 anos ou mais.', textAlign: TextAlign.center, style: rubik(50 * u)),
        SizedBox(height: 18 * u),
        Text(volta.isEmpty ? 'A Google Play informou uma idade menor nesta Conta Google. Se estiver errada, corrija na sua Conta Google e abra o jogo de novo.' : 'Sua conta poderá ser usada a partir de ${volta.substring(5, 7)}/${volta.substring(0, 4)}.', textAlign: TextAlign.center, style: rubik(46 * u, cor: cinzaLetra)),
        SizedBox(height: 44 * u),
        BotaoOuro('SAIR DA CONTA', key: const Key('idade_sair'), u: u, larg: 1000, alt: 136, tam: 56, aoTocar: () => widget.seguranca.sairTudo()),
        SizedBox(height: 14 * u),
        TextButton(
          key: const Key('idade_conta'),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ContaTela(api: widget.api, seguranca: widget.seguranca))),
          child: Text('Baixar meus dados ou excluir a conta', style: rubik(46 * u, p: FontWeight.w500, cor: ouroLetra)),
        ),
      ];

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: fundoNoite,
        body: MediaQuery.withNoTextScaling(
          child: LayoutBuilder(builder: (context, z) {
            final u = escalaArte(z.maxWidth), volta = widget.volta;
            return Stack(fit: StackFit.expand, children: [
              Image.asset('assets/entrar/cena.webp', fit: BoxFit.cover, alignment: Alignment.topCenter),
              const ColoredBox(color: Color(0xCC060C18)),
              SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(vertical: 30 * u),
                    child: SizedBox(
                      width: 1240 * u,
                      child: PainelOuro(
                        u: u,
                        fio: true,
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(64 * u, 60 * u, 64 * u, 44 * u),
                          child: Column(mainAxisSize: MainAxisSize.min, children: volta == null ? _pergunta(u) : _menor(u, volta)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ]);
          }),
        ),
      );
}
