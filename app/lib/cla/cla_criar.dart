import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../perfil_pecas.dart' show TextoOuro, rubik;
import 'cla_api.dart';
import 'cla_arte.dart';
import 'cla_casa.dart';
import 'cla_pecas.dart';
import 'cla_tema.dart';

const _apagado = Color(0xFF8193A2);

/// Criação e edição do clã, na mesma tela. O servidor valida tudo (nome, sigla, limites, permissão); o app só envia.
/// Na criação vai sempre a mesma `chave` de operação. Na edição ([atual]) o nome e a sigla ficam como estão.
class ClaCriar extends StatefulWidget {
  const ClaCriar({super.key, required this.cla, this.atual});
  final ClaApi cla;
  final Map<String, dynamic>? atual; // o clã que está sendo editado; nulo = criar
  @override
  State<ClaCriar> createState() => _ClaCriarState();
}

class _ClaCriarState extends State<ClaCriar> {
  final _nome = TextEditingController(), _sigla = TextEditingController(), _lema = TextEditingController(), _desc = TextEditingController();
  String _brasao = brasoes.first;
  bool _simbolos = false, _aberto = true, _enviando = false;
  final String _chave = chaveOp();
  String? _erro, _antigo; // [_antigo]: brasão da primeira coleção, que só quem já usa ainda pode escolher
  ScrollController? _rola;
  bool get _edita => widget.atual != null;
  List<String> get _ids => [if (_antigo != null && _simbolos) _antigo!, ...(_simbolos ? brasoesSimbolos : brasoesPadroes).keys];

  @override
  void initState() {
    super.initState();
    final a = widget.atual;
    if (a == null) return;
    _nome.text = '${a['nome'] ?? ''}';
    _sigla.text = '${a['sigla'] ?? ''}';
    _lema.text = '${a['lema'] ?? ''}';
    _desc.text = '${a['descricao'] ?? ''}';
    _brasao = '${a['brasao'] ?? ''}';
    if (brasoesDaPrimeiraColecao.contains(_brasao)) _antigo = _brasao;
    _simbolos = _antigo != null || brasoesSimbolos.containsKey(_brasao);
    // a entrada só é livre com o clã público e sem aprovação; no resto, o líder aceita os pedidos
    _aberto = (a['publico'] == 1 || a['publico'] == true) && (a['regras'] as Map?)?['aprovacao_manual'] != true;
  }

  /// A fila de brasões já abre com o escolhido à vista.
  ScrollController _fila(double u) => _rola ??= ScrollController(initialScrollOffset: ((_ids.indexOf(_brasao) - 1.5) * 244 * u).clamp(0, (_ids.length * 244 + 84 - 1189) * u));

  @override
  void dispose() {
    for (final c in [_nome, _sigla, _lema, _desc]) {
      c.dispose();
    }
    _rola?.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    setState(() {
      _enviando = true;
      _erro = null;
    });
    try {
      final campos = {'lema': _lema.text, 'descricao': _desc.text, 'brasao': _brasao, 'publico': _aberto, 'aprovacao_manual': !_aberto};
      if (_edita) {
        await widget.cla.editar('${widget.atual!['id']}', campos);
      } else {
        await widget.cla.criar({'chave': _chave, 'nome': _nome.text, 'sigla': _sigla.text, ...campos});
      }
      if (!mounted) return;
      if (_edita) aviso(context, 'Clã atualizado.');
      Navigator.of(context).maybePop(); // a tela dos clãs recarrega e já abre o clã novo
    } catch (e) {
      if (mounted) setState(() {
        _enviando = false;
        _erro = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tela = MediaQuery.sizeOf(context), u = escalaCla(tela.width);
    final insets = MediaQuery.viewInsetsOf(context).bottom, teclado = insets > 0, baixo = teclado || tela.height < 540;
    return ClaTema(
      child: Scaffold(
        backgroundColor: claNoite,
        body: Column(children: [
          if (!teclado || tela.height - insets > 300) TopoCla(u: u, titulo: _edita ? 'EDITAR CLÃ' : 'CRIAR CLÃ') else SizedBox(height: MediaQuery.paddingOf(context).top),
          if (!baixo) ListenableBuilder(listenable: Listenable.merge([_nome, _sigla, _lema]), builder: (_, __) => _Previa(u: u, brasao: _brasao, nome: _nome.text.trim(), sigla: _sigla.text.trim(), lema: _lema.text.trim())),
          Expanded(
            key: const ValueKey('campos'), // a prévia some com o teclado aberto: sem a chave o campo perderia o foco
            child: MediaQuery.withNoTextScaling(
              child: SingleChildScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                child: Center(child: SizedBox(width: 1189 * u, child: _corpo(u))),
              ),
            ),
          ),
          if (!teclado)
            MediaQuery.withNoTextScaling(
              child: RodapeCla(
                u: u,
                padding: const EdgeInsets.fromLTRB(45, 30, 45, 28),
                child: Column(children: [
                  if (_erro != null) Padding(padding: EdgeInsets.only(bottom: 20 * u), child: Text(_erro!, textAlign: TextAlign.center, style: rubik(33 * u, p: FontWeight.w500, cor: const Color(0xFFFF7A72)))),
                  BotaoGuerra(_edita ? 'SALVAR ALTERAÇÕES' : 'CRIAR CLÃ', key: const Key('cr_criar'), alt: 112 * u, tam: 44 * u, cor: CorBotao.ouro, arte: _edita ? null : 'ic_criar', ocupado: _enviando, aoTocar: _enviando ? null : _enviar),
                ]),
              ),
            ),
        ]),
      ),
    );
  }

  void _trocarAba(bool simbolos) => setState(() {
        _simbolos = simbolos;
        final antes = _rola; // a outra fila começa do escolhido, se ele estiver nela, ou do início
        _rola = null;
        if (antes != null) WidgetsBinding.instance.addPostFrameCallback((_) => antes.dispose());
      });

  Widget _corpo(double u) {
    final margem = EdgeInsets.symmetric(horizontal: 53 * u);
    final ids = _ids;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: EdgeInsets.fromLTRB(53 * u, 36 * u, 53 * u, 14 * u),
        child: Row(children: [
          TextoOuro('BRASÃO', tam: 38 * u),
          SizedBox(width: 30 * u),
          Expanded(child: Text(nomeBrasao(_brasao), key: const Key('cr_brasao_nome'), textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(36 * u, cor: _apagado))),
        ]),
      ),
      Padding(padding: margem, child: _DuasAbas(u: u, direita: _simbolos, aoTrocar: _trocarAba)),
      SizedBox(height: 32 * u),
      SizedBox(
        height: 237 * u,
        child: ListView.separated(
          key: ValueKey('cr_brasoes_$_simbolos'),
          controller: _edita ? _fila(u) : null,
          clipBehavior: Clip.none,
          scrollDirection: Axis.horizontal,
          padding: margem,
          itemCount: ids.length,
          separatorBuilder: (_, __) => SizedBox(width: 22 * u),
          itemBuilder: (_, i) => _brasaoCartao(u, ids[i]),
        ),
      ),
      SizedBox(height: 31 * u),
      Padding(
        padding: margem,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (!_edita) ...[Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 774, child: _Campo(u: u, chave: 'cr_nome', titulo: 'NOME', c: _nome, max: 24, maiusculas: TextCapitalization.words)),
            SizedBox(width: 21 * u),
            Expanded(flex: 288, child: _Campo(u: u, chave: 'cr_sigla', titulo: 'SIGLA', c: _sigla, max: 4, contar: false, maiusculas: TextCapitalization.characters)),
          ]),
          SizedBox(height: 21 * u)],
          _Campo(u: u, chave: 'cr_lema', titulo: 'LEMA', c: _lema, max: 60, maiusculas: TextCapitalization.sentences),
          SizedBox(height: 21 * u),
          _Campo(u: u, chave: 'cr_desc', titulo: 'DESCRIÇÃO', c: _desc, max: 300, alt: 168, linhas: 4, maiusculas: TextCapitalization.sentences),
          SizedBox(height: 34 * u),
          TextoOuro('QUEM PODE ENTRAR', tam: 38 * u),
          SizedBox(height: 14 * u),
          Row(children: [
            Expanded(child: _entrada(u, 'cr_aberto', 'ic_porta', 'ABERTO', 'Qualquer um entra', _aberto, () => setState(() => _aberto = true))),
            SizedBox(width: 29 * u),
            Expanded(child: _entrada(u, 'cr_aprovacao', 'ic_cadeado', 'COM APROVAÇÃO', 'Você aceita os pedidos', !_aberto, () => setState(() => _aberto = false))),
          ]),
          SizedBox(height: 30 * u),
        ]),
      ),
    ]);
  }

  Widget _brasaoCartao(double u, String b) {
    final sel = _brasao == b;
    return Semantics(
      label: 'Brasão $b, ${nomeBrasao(b)}',
      button: true,
      selected: sel,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('brasao_$b'),
        onTap: () => setState(() => _brasao = b),
        child: SizedBox(
          width: 222 * u,
          child: _Aceso(
            u: u,
            aceso: sel,
            child: PainelGuerra(
              u: u,
              ouro: sel,
              borda: sel ? const [Color(0xFFEFCB77), Color(0xFFB98F47)] : null,
              cores: sel ? const [Color(0xFF16405A), Color(0xFF3B4B4C)] : null,
              child: Stack(alignment: Alignment.center, children: [
                BrasaoClan(brasao: b, tamanho: 154 * u),
                if (sel)
                  Positioned(
                    right: 13 * u,
                    top: 13 * u,
                    child: Container(width: 45 * u, height: 45 * u, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF2F9E55), boxShadow: [BoxShadow(color: const Color(0x80061420), blurRadius: 6 * u)]), child: Icon(Icons.check_rounded, size: 36 * u, color: Colors.white)),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _entrada(double u, String chave, String icone, String t, String sub, bool sel, VoidCallback aoTocar) => Semantics(
        button: true,
        selected: sel,
        child: GestureDetector(
          key: Key(chave),
          behavior: HitTestBehavior.opaque,
          onTap: aoTocar,
          child: _Aceso(
            u: u,
            aceso: sel,
            child: PainelGuerra(
              u: u,
              alt: 128 * u,
              ouro: sel,
              borda: sel ? const [Color(0xFFEFCB77), Color(0xFFB98F47)] : null,
              cores: sel ? const [Color(0xFF6F5A34), Color(0xFF4F4430)] : null,
              padding: EdgeInsets.only(left: 34 * u, right: 16 * u),
              child: Row(children: [
                SizedBox(width: 54 * u, child: Image.asset('assets/cla/$icone.webp', height: 67 * u, filterQuality: FilterQuality.medium)),
                SizedBox(width: 26 * u),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(t, style: rubik(37 * u, p: FontWeight.w600)),
                      Text(sub, style: rubik(32 * u, cor: sel ? const Color(0xFFE3C588) : const Color(0xFF8FA3B4))),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
      );
}

/// Brilho dourado em volta do que está escolhido.
class _Aceso extends StatelessWidget {
  const _Aceso({required this.u, required this.aceso, required this.child});
  final double u;
  final bool aceso;
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(28 * u), boxShadow: [if (aceso) BoxShadow(color: const Color(0x73EDBB5A), blurRadius: 24 * u, spreadRadius: 2 * u)]),
        child: child,
      );
}

/// PADRÕES | SÍMBOLOS: uma moldura só, com a metade escolhida em dourado.
class _DuasAbas extends StatelessWidget {
  const _DuasAbas({required this.u, required this.direita, required this.aoTrocar});
  final double u;
  final bool direita;
  final ValueChanged<bool> aoTrocar;

  Widget _metade(bool d, String t, String chave) => direita == d
      ? BotaoGuerra(t, key: Key(chave), alt: 86 * u, tam: 38 * u, aceso: true, cor: CorBotao.ouro, aoTocar: () {})
      : Semantics(
          button: true,
          child: GestureDetector(key: Key(chave), behavior: HitTestBehavior.opaque, onTap: () => aoTrocar(d), child: SizedBox(height: 86 * u, child: Center(child: Text(t, style: rubik(38 * u, p: FontWeight.w600))))),
        );

  @override
  Widget build(BuildContext context) => Stack(children: [
        ExcludeSemantics(child: IgnorePointer(child: BotaoGuerra('', alt: 86 * u, tam: 38 * u, cor: CorBotao.azul, aoTocar: () {}))),
        Row(children: [Expanded(child: _metade(false, 'PADRÕES', 'cr_padroes')), Expanded(child: _metade(true, 'SÍMBOLOS', 'cr_simbolos'))]),
      ]);
}

/// Campo em painel azul, com o título dourado dentro e a contagem de letras no canto.
class _Campo extends StatefulWidget {
  const _Campo({required this.u, required this.chave, required this.titulo, required this.c, required this.max, required this.maiusculas, this.contar = true, this.alt = 122, this.linhas = 1});
  final double u, alt;
  final String chave, titulo;
  final TextEditingController c;
  final int max, linhas;
  final bool contar;
  final TextCapitalization maiusculas;
  @override
  State<_Campo> createState() => _CampoState();
}

class _CampoState extends State<_Campo> {
  final _foco = FocusNode();

  @override
  void dispose() {
    _foco.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget, u = w.u;
    final conta = ListenableBuilder(listenable: w.c, builder: (_, __) => Text('${w.c.text.characters.length}/${w.max}', style: rubik(32 * u, cor: _apagado)));
    final campo = Semantics(
      label: w.titulo,
      child: TextField(
        key: Key(w.chave),
        controller: w.c,
        focusNode: _foco,
        minLines: 1,
        maxLines: w.linhas,
        textCapitalization: w.maiusculas,
        textInputAction: w.linhas == 1 ? TextInputAction.next : TextInputAction.done,
        inputFormatters: [LengthLimitingTextInputFormatter(w.max)],
        style: rubik(37.5 * u),
        cursorColor: claOuroLetra,
        decoration: const InputDecoration(isCollapsed: true, filled: false, border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none),
      ),
    );
    return GestureDetector(
      onTap: _foco.requestFocus,
      child: ListenableBuilder(
        listenable: _foco,
        builder: (_, filho) => PainelGuerra(u: u, borda: _foco.hasFocus ? const [Color(0xFFC9A766), Color(0xFF8F713F)] : null, child: filho!),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: (w.alt - 7) * u),
          child: Padding(
            padding: EdgeInsets.fromLTRB(27 * u, 14 * u, 26 * u, 12 * u),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              ExcludeSemantics(child: Text(w.titulo, style: rubik(32 * u, cor: const Color(0xFFD9B566)))),
              SizedBox(height: 2 * u),
              if (w.linhas == 1)
                Row(children: [Expanded(child: campo), if (w.contar) ...[SizedBox(width: 20 * u), conta]])
              else ...[
                campo,
                SizedBox(height: 6 * u),
                Align(alignment: Alignment.centerRight, child: conta),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// O salão com o clã do jeito que ele vai ficar.
class _Previa extends StatelessWidget {
  const _Previa({required this.u, required this.brasao, required this.nome, required this.sigla, required this.lema});
  final double u;
  final String brasao, nome, sigla, lema;

  @override
  Widget build(BuildContext context) {
    final arte = Image.asset('assets/cla/criar_salao.webp', width: 1189 * u, height: 477 * u, fit: BoxFit.fill, filterQuality: FilterQuality.medium);
    final n = nome.isEmpty ? 'NOME DO CLÃ' : nome.toUpperCase();
    return MediaQuery.withNoTextScaling(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          height: 477 * u,
          child: Stack(alignment: Alignment.topCenter, children: [
            // em tela larga as pontas da arte somem no fundo
            if (MediaQuery.sizeOf(context).width > 1190 * u) ShaderMask(blendMode: BlendMode.dstIn, shaderCallback: (r) => const LinearGradient(stops: [0, .12, .88, 1], colors: [Color(0x00000000), Colors.black, Colors.black, Color(0x00000000)]).createShader(r), child: arte) else arte,
            Positioned(top: 47 * u, child: BrasaoClan(brasao: brasao, tamanho: 211 * u)),
            Positioned(
              top: 331 * u,
              child: Opacity(
                opacity: nome.isEmpty ? .5 : 1,
                child: SizedBox(
                  width: 1090 * u,
                  height: 80 * u,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(children: [
                      Stack(children: [
                        ExcludeSemantics(
                          child: Text(n, style: rubik(64 * u, p: FontWeight.w600).copyWith(color: null, foreground: Paint()
                            ..style = PaintingStyle.stroke
                            ..strokeWidth = 9 * u
                            ..strokeJoin = StrokeJoin.round
                            ..color = const Color(0xFF12233A))),
                        ),
                        Text(n, key: const Key('cr_previa_nome'), style: rubik(64 * u, p: FontWeight.w600)),
                      ]),
                      if (sigla.isNotEmpty) ...[SizedBox(width: 22 * u), EtiquetaOuro(sigla.toUpperCase(), u: u, alt: 54, tam: 37, borda: 24)],
                    ]),
                  ),
                ),
              ),
            ),
            Positioned(top: 411 * u, child: SizedBox(width: 1090 * u, child: Text(lema, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(36 * u, cor: const Color(0xFFDDBB74))))),
          ]),
        ),
        LinhaCla(alt: 10 * u),
      ]),
    );
  }
}
