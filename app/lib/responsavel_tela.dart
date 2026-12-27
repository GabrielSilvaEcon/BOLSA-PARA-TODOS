import 'package:flutter/material.dart' hide Semantics, Text;

import 'api.dart';
import 'aviso.dart';
import 'idioma/pecas.dart';
import 'pecas_ouro.dart';
import 'perfil_pecas.dart' show rubik;
import 'protecao.dart';
import 'termos.dart' show abrirPaginaResponsaveis;
import 'toque.dart';

Future<void> abrirResponsavel(BuildContext context, Api api) =>
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => ResponsavelTela(api: api)));

/// Área do Responsável de uma conta de 16 e 17 anos. Sem o PIN, mostra ao jogador o que está ligado e que há supervisão. Com o PIN, o responsável
/// vê o tempo de jogo e as amizades (nunca o que foi escrito) e escolhe o que fica ligado.
class ResponsavelTela extends StatefulWidget {
  const ResponsavelTela({super.key, required this.api});
  final Api api;

  @override
  State<ResponsavelTela> createState() => _ResponsavelTelaState();
}

class _ResponsavelTelaState extends State<ResponsavelTela> {
  Map? _d; // com o PIN certo, o painel inteiro
  String _pin = '';
  bool _ocupado = false, _falhou = false;

  Map get _e => _d ?? Protecao.estado.value;
  Map get _lib => (_e['lib'] as Map?) ?? const {};
  int get _limite => ((_e['limite_min'] as num?) ?? 0).toInt();

  @override
  void initState() {
    super.initState();
    _ler();
  }

  Future<void> _ler() async {
    setState(() => _falhou = false);
    try {
      Protecao.estado.value = await widget.api.get('/responsavel');
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => _falhou = Protecao.estado.value.isEmpty);
    }
  }

  Future<bool> _post(String rota, Map<String, dynamic> corpo) async {
    if (_ocupado) return false;
    setState(() => _ocupado = true);
    try {
      final r = await widget.api.post('/responsavel/$rota', corpo);
      if (!mounted) return false;
      if (r['contatos'] is List) {
        Protecao.estado.value = {for (final k in const ['protegido', 'supervisao', 'lib', 'limite_min', 'hoje_min', 'acabou']) k: r[k]};
        setState(() => _d = r);
      }
      return true;
    } catch (e) {
      if (mounted) avisar(context, e is ApiErro ? e.mensagem : 'Confira a sua internet e tente de novo.', tom: TomAviso.erro);
      return false;
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _salvar({Map? lib, int? limite}) => _post('salvar', {'pin': _pin, 'lib': {..._lib, ...?lib}, 'limite_min': limite ?? _limite});

  Future<void> _entrar() async {
    final p = await _pedirPin('PIN DO RESPONSÁVEL', 'Digite o PIN de 4 a 6 números.');
    if (p == null || !mounted) return;
    if (await _post('entrar', {'pin': p})) _pin = p;
  }

  Future<void> _criar() async {
    final p = await _pedirPin('CRIAR O PIN', 'Só para mães, pais ou responsáveis. Com este PIN você escolhe o que fica ligado nesta conta. Não conte o PIN ao jogador.', dobrado: true);
    if (p == null || !mounted) return;
    if (await _post('criar', {'pin': p})) _pin = p;
  }

  Future<void> _trocar() async {
    final p = await _pedirPin('NOVO PIN', 'Escolha um PIN de 4 a 6 números.', dobrado: true);
    if (p == null || !mounted) return;
    if (await _post('pin', {'pin': _pin, 'novo': p}) && mounted) {
      _pin = p;
      avisar(context, 'PIN trocado.', tom: TomAviso.bom);
    }
  }

  /// O PIN digitado, ou nulo se a pessoa desistiu. [dobrado] pede duas vezes.
  Future<String?> _pedirPin(String titulo, String texto, {bool dobrado = false}) => janelaOuro<String>(context, (c, u) => [_PedePin(u: u, titulo: titulo, texto: texto, dobrado: dobrado)]);

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: fundoNoite,
        body: MediaQuery.withNoTextScaling(
          child: LayoutBuilder(builder: (context, z) {
            final u = escalaArte(z.maxWidth);
            return Column(children: [
              TopoOuro(u: u, alt: 300, filhos: [
                Positioned(left: 68 * u, top: 76 * u, child: VoltarOuro(u: u, tam: 136)),
                Positioned(
                  left: 230 * u,
                  right: 90 * u,
                  top: 76 * u,
                  height: 136 * u,
                  child: Semantics(header: true, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text('ÁREA DO RESPONSÁVEL', style: rubik(78 * u, p: FontWeight.w600, cor: ouroLetra))))),
                ),
              ]),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(68 * u, 50 * u, 68 * u, 60 * u + MediaQuery.paddingOf(context).bottom),
                  child: Center(child: SizedBox(width: 1312 * u, child: Column(children: _corpo(u)))),
                ),
              ),
            ]);
          }),
        ),
      );

  Widget _cartao(double u, String titulo, List<Widget> filhos) => Padding(
        padding: EdgeInsets.only(bottom: 44 * u),
        child: PainelOuro(
          u: u,
          child: Padding(
            padding: EdgeInsets.fromLTRB(56 * u, 40 * u, 56 * u, 40 * u),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text(titulo, style: rubik(50 * u, p: FontWeight.w500, cor: ouroLetra)), SizedBox(height: 18 * u), ...filhos]),
          ),
        ),
      );

  List<Widget> _corpo(double u) {
    if (_falhou) {
      return [
        SizedBox(height: 200 * u),
        Text('Confira a sua internet e tente de novo.', textAlign: TextAlign.center, style: rubik(50 * u)),
        SizedBox(height: 40 * u),
        BotaoOuro('TENTAR DE NOVO', u: u, larg: 900, alt: 136, tam: 54, aoTocar: _ler),
      ];
    }
    if (_e.isEmpty) return [Padding(padding: EdgeInsets.only(top: 260 * u), child: const CircularProgressIndicator(color: ouroLetra))];
    final d = _d, hoje = ((_e['hoje_min'] as num?) ?? 0).toInt();
    return [
      if (d == null)
        _cartao(u, Protecao.supervisao ? 'SUPERVISÃO ATIVA' : 'CONTA PROTEGIDA', [
          Text(
            Protecao.supervisao
                ? 'Um responsável cuida desta conta. Ele vê o tempo de jogo e as amizades, mas não lê as mensagens.'
                : 'Esta conta é de alguém com menos de 18 anos. O contato com outras pessoas e as compras começam desligados, e só um responsável pode ligar.',
            style: rubik(46 * u, cor: cinzaLetra),
          ),
          SizedBox(height: 34 * u),
          Center(
            child: BotaoOuro(_ocupado ? 'AGUARDE…' : Protecao.supervisao ? 'ENTRAR COM O PIN' : 'SOU RESPONSÁVEL: CRIAR O PIN',
                key: const Key('resp_entrar'), u: u, larg: 1160, alt: 140, tam: 54, aoTocar: _ocupado ? null : (Protecao.supervisao ? _entrar : _criar)),
          ),
        ]),
      _cartao(u, 'O QUE ESTA CONTA PODE FAZER', [
        for (final MapEntry(key: k, value: (nome, texto)) in liberacoes.entries)
          Padding(
            padding: EdgeInsets.symmetric(vertical: 12 * u),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(nome, style: rubik(50 * u, p: FontWeight.w500)), Text(texto, style: rubik(42 * u, cor: cinzaLetra))]),
              ),
              SizedBox(width: 24 * u),
              if (d == null)
                Text(_lib[k] == true ? 'Ligado' : 'Desligado', style: rubik(46 * u, cor: _lib[k] == true ? const Color(0xFF62CB8C) : cinzaLetra))
              else
                ChaveOuro(key: Key('resp_$k'), u: u, rotulo: nome, ligada: _lib[k] == true, aoMudar: (v) => _salvar(lib: {k: v})),
            ]),
          ),
      ]),
      _cartao(u, 'TEMPO DE JOGO', [
        Text(_limite == 0 ? 'Hoje: ${Protecao.tempo(hoje)}. Sem limite por dia.' : 'Hoje: ${Protecao.tempo(hoje)} de ${Protecao.tempo(_limite)}.', key: const Key('resp_hoje'), style: rubik(48 * u)),
        if (d != null) ...[
          SizedBox(height: 28 * u),
          _Semana(u: u, uso: ((d['uso'] as List?) ?? const []).whereType<Map>().toList()),
          SizedBox(height: 34 * u),
          Text('Limite por dia', style: rubik(46 * u, p: FontWeight.w500, cor: ouroLetra)),
          SizedBox(height: 18 * u),
          Wrap(spacing: 20 * u, runSpacing: 20 * u, children: [
            for (final n in ((d['limites'] as List?) ?? const []).whereType<num>()) _opcao(u, n.toInt()),
          ]),
          SizedBox(height: 18 * u),
          Text('No limite, a partida em andamento termina e o jogo só abre de novo no dia seguinte.', style: rubik(42 * u, cor: cinzaLetra)),
        ],
      ]),
      if (d != null) ...[
        _cartao(u, 'AMIGOS NO JOGO', [
          if ((d['contatos'] as List).isEmpty) Text('Nenhum amigo por enquanto.', style: rubik(46 * u, cor: cinzaLetra)),
          for (final c in (d['contatos'] as List).whereType<Map>())
            Padding(
              padding: EdgeInsets.symmetric(vertical: 14 * u),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    TextoLivre('${c['nome']}', style: rubik(50 * u, p: FontWeight.w500)),
                    Text('${c['ultima']}'.isEmpty ? 'Nunca conversaram' : 'Última conversa: ${'${c['ultima']}'.split('-').reversed.join('/')}', style: rubik(42 * u, cor: cinzaLetra)),
                  ]),
                ),
                Text(c['adulto'] == true ? '18 anos ou mais' : 'Menos de 18', style: rubik(44 * u, cor: c['adulto'] == true ? const Color(0xFFF5C248) : cinzaLetra)),
              ]),
            ),
          SizedBox(height: 12 * u),
          Text('A idade é a que cada jogador informou. O texto das mensagens não aparece aqui.', style: rubik(42 * u, cor: cinzaLetra)),
        ]),
        BotaoOuro('TROCAR O PIN', key: const Key('resp_trocar'), u: u, larg: 1000, alt: 130, tam: 52, azul: true, aoTocar: _ocupado ? null : _trocar),
        SizedBox(height: 30 * u),
      ],
      TextButton(
        onPressed: () async {
          if (!await abrirPaginaResponsaveis() && mounted) avisar(context, 'Não consegui abrir o navegador.', tom: TomAviso.erro);
        },
        child: Text('Guia para mães, pais e responsáveis', style: rubik(46 * u, p: FontWeight.w500, cor: ouroLetra)),
      ),
      if (d == null && Protecao.supervisao) Text('Esqueceu o PIN? Escreva para TickerHunters@gmail.com.', textAlign: TextAlign.center, style: rubik(42 * u, cor: cinzaLetra)),
    ];
  }

  Widget _opcao(double u, int n) {
    final on = n == _limite;
    return Semantics(
      button: true,
      selected: on,
      child: Toque(
        key: Key('resp_lim_$n'),
        behavior: HitTestBehavior.opaque,
        onTap: on || _ocupado ? null : () => _salvar(limite: n),
        child: Container(
          width: 380 * u,
          height: 124 * u,
          padding: EdgeInsets.symmetric(horizontal: 20 * u),
          alignment: Alignment.center,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(30 * u), color: on ? const Color(0xFFE3B24A) : const Color(0xFF16326B), border: Border.all(color: on ? const Color(0xFFFBE69D) : const Color(0xFF395C9B), width: 4 * u)),
          child: FittedBox(fit: BoxFit.scaleDown, child: Text(n == 0 ? 'Sem limite' : Protecao.tempo(n), style: rubik(48 * u, p: FontWeight.w500, cor: on ? const Color(0xFF14264F) : Colors.white))),
        ),
      ),
    );
  }
}

/// No lugar do bate-papo do clã, quando a conta protegida está com ele desligado.
class ConversaDesligada extends StatelessWidget {
  const ConversaDesligada({super.key, required this.api});
  final Api api;

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
        child: LayoutBuilder(builder: (context, z) {
          final u = escalaArte(z.maxWidth);
          return Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: 120 * u, vertical: 40 * u),
              child: Column(key: const Key('conversa_desligada'), children: [
                Icon(Icons.lock_rounded, size: 170 * u, color: ouroLetra),
                SizedBox(height: 26 * u),
                Text('A conversa do clã está desligada nesta conta. Só um responsável pode ligar.', textAlign: TextAlign.center, style: rubik(50 * u)),
                SizedBox(height: 40 * u),
                BotaoOuro('ÁREA DO RESPONSÁVEL', key: const Key('conversa_responsavel'), u: u, larg: 1000, alt: 136, tam: 54, aoTocar: () => abrirResponsavel(context, api)),
              ]),
            ),
          );
        }),
      );
}

/// Os últimos 7 dias em barras.
class _Semana extends StatelessWidget {
  const _Semana({required this.u, required this.uso});
  final double u;
  final List<Map> uso;

  @override
  Widget build(BuildContext context) {
    final maior = [for (final d in uso) ((d['min'] as num?) ?? 0).toDouble(), 30.0].reduce((a, b) => a > b ? a : b);
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      for (final d in uso)
        Expanded(
          child: Column(children: [
            FittedBox(child: Text(Protecao.tempo(((d['min'] as num?) ?? 0).toInt()), style: rubik(36 * u, cor: cinzaLetra))),
            SizedBox(height: 8 * u),
            Container(width: 84 * u, height: (8 + 190 * ((d['min'] as num?) ?? 0) / maior) * u, decoration: BoxDecoration(borderRadius: BorderRadius.circular(14 * u), color: const Color(0xFFE3B24A))),
            SizedBox(height: 10 * u),
            TextoLivre('${d['dia']}'.split('-').skip(1).toList().reversed.join('/'), style: rubik(36 * u, cor: cinzaLetra)),
          ]),
        ),
    ]);
  }
}

class _PedePin extends StatefulWidget {
  const _PedePin({required this.u, required this.titulo, required this.texto, required this.dobrado});
  final double u;
  final String titulo, texto;
  final bool dobrado;

  @override
  State<_PedePin> createState() => _PedePinState();
}

class _PedePinState extends State<_PedePin> {
  final _a = TextEditingController(), _b = TextEditingController();
  String? _erro;

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  void _ok() {
    if (!RegExp(r'^\d{4,6}$').hasMatch(_a.text)) return setState(() => _erro = 'O PIN precisa ter de 4 a 6 números.');
    if (widget.dobrado && _a.text != _b.text) return setState(() => _erro = 'Os dois PINs estão diferentes.');
    Navigator.of(context).pop(_a.text);
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.u;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text(widget.titulo, textAlign: TextAlign.center, style: rubik(64 * u, p: FontWeight.w600, cor: ouroLetra)),
      SizedBox(height: 18 * u),
      Text(widget.texto, textAlign: TextAlign.center, style: rubik(46 * u, cor: cinzaLetra)),
      CampoOuro('PIN', key: const Key('pin_1'), u: u, controle: _a, senha: true, tipo: TextInputType.number, max: 6, acao: widget.dobrado ? TextInputAction.next : TextInputAction.done, aoEnviar: widget.dobrado ? null : (_) => _ok()),
      if (widget.dobrado) CampoOuro('Repita o PIN', key: const Key('pin_2'), u: u, controle: _b, senha: true, tipo: TextInputType.number, max: 6, acao: TextInputAction.done, aoEnviar: (_) => _ok()),
      if (_erro != null) Padding(padding: EdgeInsets.only(top: 24 * u), child: Text(_erro!, textAlign: TextAlign.center, style: rubik(44 * u, cor: const Color(0xFFFFC9A8)))),
      SizedBox(height: 40 * u),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        BotaoOuro('CANCELAR', u: u, larg: 530, alt: 136, tam: 50, azul: true, aoTocar: () => Navigator.of(context).pop()),
        BotaoOuro('CONTINUAR', key: const Key('pin_ok'), u: u, larg: 530, alt: 136, tam: 50, aoTocar: _ok),
      ]),
    ]);
  }
}
