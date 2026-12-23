import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../mensagens.dart' show quandoBr;
import '../perfil_pecas.dart' show TextoOuro, rubik;
import 'cla_api.dart';
import 'cla_arte.dart';
import 'cla_casa.dart';
import 'cla_pecas.dart';
import 'cla_tema.dart';

const _apagado = Color(0xFF8193A2), _limite = 1000; // o mesmo TEXTO_MAX de mensagens.py

/// Aviso para o clã: o líder escreve e chega nas Mensagens de cada membro. Quem confere tudo é o servidor.
class ClaAviso extends StatefulWidget {
  const ClaAviso({super.key, required this.api, required this.cla});
  final Api api;
  final Map<String, dynamic> cla;
  @override
  State<ClaAviso> createState() => _ClaAvisoState();
}

class _ClaAvisoState extends State<ClaAviso> {
  final _texto = TextEditingController(), _foco = FocusNode();
  List<Map<String, dynamic>> _ultimos = const [];
  String? _erro, _chave, _tentado;
  bool _enviando = false;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _texto.dispose();
    _foco.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.api.get('/mensagens');
      if (mounted) setState(() => _ultimos = [for (final a in (r['avisos'] as List?) ?? const []) Map<String, dynamic>.from(a as Map)]);
    } catch (_) {} // sem a lista dá para enviar do mesmo jeito
  }

  Future<void> _enviar() async {
    final t = _texto.text.trim();
    if (t.isEmpty || _enviando) return;
    if (t != _tentado) _chave = chaveOp(); // repetir o mesmo texto não duplica; texto mudado é outro aviso
    _tentado = t;
    setState(() {
      _enviando = true;
      _erro = null;
    });
    try {
      await widget.api.post('/clas/${widget.cla['id']}/aviso', {'texto': t, 'chave': _chave});
      if (!mounted) return;
      aviso(context, 'Aviso enviado para o clã.');
      Navigator.of(context).maybePop();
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
          if (!teclado || tela.height - insets > 300) TopoCla(u: u, titulo: 'AVISO PARA O CLÃ') else SizedBox(height: MediaQuery.paddingOf(context).top),
          if (!baixo) _cena(u),
          Expanded(
            key: const ValueKey('campos'), // a cena some com o teclado aberto: sem a chave o campo perderia o foco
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
                padding: const EdgeInsets.fromLTRB(45, 29, 45, 28),
                child: Column(children: [
                  if (_erro != null) Padding(padding: EdgeInsets.only(bottom: 20 * u), child: Text(_erro!, textAlign: TextAlign.center, style: rubik(33 * u, p: FontWeight.w500, cor: const Color(0xFFFF7A72)))),
                  ListenableBuilder(
                    listenable: _texto,
                    builder: (_, __) => BotaoGuerra('ENVIAR AVISO', key: const Key('av_enviar'), alt: 112 * u, tam: 44 * u, cor: CorBotao.ouro, arte: 'ic_aviso', ocupado: _enviando, aoTocar: _enviando || _texto.text.trim().isEmpty ? null : _enviar),
                  ),
                ]),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _cena(double u) {
    final n = (widget.cla['membros'] as num?)?.toInt() ?? 1;
    return MediaQuery.withNoTextScaling(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          height: 655 * u,
          child: Stack(alignment: Alignment.topCenter, children: [
            FundoSalao('aviso_salao', u: u, alt: 655),
            Positioned(top: 50 * u, child: BrasaoClan(brasao: widget.cla['brasao'] as String?, tamanho: 300 * u)),
            Positioned(top: 249 * u, child: Transform.translate(offset: Offset(14.4 * u, 0), child: Image.asset('assets/cla/aviso_megafone.webp', width: 261 * u, filterQuality: FilterQuality.medium))),
            Positioned(top: 510 * u, child: NomeSiglaCla('${widget.cla['nome'] ?? ''}', '${widget.cla['sigla'] ?? ''}', u: u)),
            Positioned(top: 591 * u, child: Text(n > 1 ? 'Chega para todos os $n membros' : 'Só você está no clã por enquanto', style: rubik(36 * u, cor: const Color(0xFFDDBB74)))),
          ]),
        ),
        LinhaCla(alt: 10 * u),
      ]),
    );
  }

  Widget _titulo(double u, String t, double topo) => Padding(padding: EdgeInsets.fromLTRB(0, topo * u, 0, 17 * u), child: TextoOuro(t, tam: 38 * u));

  Widget _corpo(double u) => Padding(
        padding: EdgeInsets.fromLTRB(53.5 * u, 0, 53.5 * u, 30 * u),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _titulo(u, 'MENSAGEM', 43),
          _campo(u),
          _titulo(u, 'COMO VAI CHEGAR', 45),
          ListenableBuilder(listenable: _texto, builder: (_, __) => _previa(u)),
          if (_ultimos.isNotEmpty) ...[
            _titulo(u, 'ÚLTIMOS AVISOS', 45),
            for (final (i, a) in _ultimos.indexed) ...[if (i > 0) SizedBox(height: 21 * u), _antigo(u, a)],
          ],
        ]),
      );

  Widget _campo(double u) => GestureDetector(
        onTap: _foco.requestFocus,
        child: Aceso(
          u: u,
          aceso: true,
          child: PainelGuerra(
            u: u,
            ouro: true,
            borda: const [Color(0xFFEFCB77), Color(0xFFB98F47)],
            cores: const [Color(0xFF152C46), Color(0xFF162B43)],
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: 267 * u),
              child: Padding(
                padding: EdgeInsets.fromLTRB(31 * u, 26 * u, 33 * u, 16 * u),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                  Semantics(
                    label: 'Mensagem',
                    child: TextField(
                      key: const Key('av_texto'),
                      controller: _texto,
                      focusNode: _foco,
                      minLines: 3,
                      maxLines: 7,
                      textCapitalization: TextCapitalization.sentences,
                      inputFormatters: [LengthLimitingTextInputFormatter(_limite)],
                      style: rubik(42 * u).copyWith(height: 50.7 / 42),
                      cursorColor: claOuroLetra,
                      decoration: InputDecoration(isCollapsed: true, filled: false, border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, hintText: 'Escreva o aviso', hintStyle: rubik(42 * u, cor: _apagado).copyWith(height: 50.7 / 42)),
                    ),
                  ),
                  SizedBox(height: 28 * u),
                  ListenableBuilder(listenable: _texto, builder: (_, __) => Text('${_texto.text.characters.length}/$_limite', textAlign: TextAlign.right, style: rubik(35 * u, cor: _apagado))),
                ]),
              ),
            ),
          ),
        ),
      );

  /// O aviso do jeito que cada membro vai ver nas Mensagens.
  Widget _previa(double u) {
    final t = _emLinha(_texto.text);
    return PainelGuerra(
      u: u,
      alt: 155 * u,
      padding: EdgeInsets.symmetric(horizontal: 32 * u),
      child: Row(children: [
        Container(
          width: 95 * u,
          height: 95 * u,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFDDB368), width: 4.5 * u)),
          child: _megafone(58 * u, const Color(0xFFE9C272)),
        ),
        SizedBox(width: 27 * u),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
            Row(children: [
              Expanded(child: Text('Aviso do líder · ${widget.cla['nome'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(37.4 * u, p: FontWeight.w600))),
              SizedBox(width: 18 * u),
              Text('agora', style: rubik(34 * u, cor: _apagado)),
              SizedBox(width: 20 * u),
              Container(width: 26 * u, height: 26 * u, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFE6B95F))),
            ]),
            SizedBox(height: 7 * u),
            Text(t.isEmpty ? 'O seu texto aparece aqui' : t, key: const Key('av_previa'), maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(36.5 * u, cor: const Color(0xFF93A3B0))),
          ]),
        ),
      ]),
    );
  }

  Widget _antigo(double u, Map<String, dynamic> a) => Semantics(
        button: true,
        child: GestureDetector(
          key: ValueKey('av_${a['id']}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => _abrir(a),
          child: PainelGuerra(
            u: u,
            alt: 111 * u,
            padding: EdgeInsets.symmetric(horizontal: 33 * u),
            child: Row(children: [
              _megafone(59 * u, const Color(0xFF7F92A2)),
              SizedBox(width: 24 * u),
              Expanded(child: Text(_emLinha('${a['texto']}'), maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(37.6 * u))),
              SizedBox(width: 20 * u),
              Text(quandoBr(a['em']), style: rubik(34 * u, cor: _apagado)),
            ]),
          ),
        ),
      );

  Future<void> _abrir(Map<String, dynamic> a) => showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: const Color(0xFF17324A),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0xFFB08B4E), width: 1.6)),
          title: Text(quandoBr(a['em']), style: rubik(16, cor: claOuroLetra)),
          content: SingleChildScrollView(child: Text('${a['texto']}', style: rubik(16))),
          actions: [BotaoGuerra('FECHAR', alt: 44, cor: CorBotao.ouro, tam: 15, aoTocar: () => Navigator.pop(c))],
        ),
      );

  Widget _megafone(double larg, Color cor) => Image.asset('assets/cla/ic_megafone.webp', width: larg, color: cor, filterQuality: FilterQuality.medium, excludeFromSemantics: true);

  String _emLinha(String t) => t.trim().replaceAll(RegExp(r'\s+'), ' ');
}
