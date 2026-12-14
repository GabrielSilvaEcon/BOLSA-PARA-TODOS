// Editor do personagem (criação no primeiro acesso e "Editar avatar" no perfil). Mostra o personagem no centro, em tempo real,
// com giro em três ângulos (botões ou arrastar), abas de categorias, desfazer e "Confirmar meu avatar". Salva só a configuração.
import 'package:flutter/material.dart';

import '../api.dart';
import '../cla/guerra_neon.dart';
import 'personagem.dart';

class EditorPersonagem extends StatefulWidget {
  const EditorPersonagem({super.key, required this.api, this.obrigatorio = false, this.aoConcluir});
  final Api api;

  /// Primeiro acesso: não dá para sair sem confirmar.
  final bool obrigatorio;
  final VoidCallback? aoConcluir;

  @override
  State<EditorPersonagem> createState() => _EditorPersonagemState();
}

class _EditorPersonagemState extends State<EditorPersonagem> {
  Map<String, String> _cfg = {...personagemPadrao};
  final List<Map<String, String>> _historico = [];
  List<Map<String, dynamic>> _abas = const [];
  String _aba = 'pele';
  Angulo _angulo = Angulo.frente;
  bool _carregando = true, _salvando = false;
  String? _erro;
  double _arrasto = 0;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.api.get('/perfil/personagem');
      if (!mounted) return;
      setState(() {
        _abas = (((r['catalogo'] as Map?)?['abas'] as List?) ?? const []).cast<Map<String, dynamic>>();
        if (r['personagem'] != null) _cfg = personagemDe(r['personagem']);
        _carregando = false;
        _erro = null;
      });
    } catch (e) {
      if (mounted) setState(() {
        _carregando = false;
        _erro = '$e';
      });
    }
  }

  void _escolher(String campo, String id) {
    if (_cfg[campo] == id) return;
    setState(() {
      _historico.add({..._cfg});
      _cfg = {..._cfg, campo: id};
    });
  }

  void _desfazer() {
    if (_historico.isEmpty) return;
    setState(() => _cfg = _historico.removeLast());
  }

  void _girar(int passo) => setState(() => _angulo = Angulo.values[(_angulo.index + passo).clamp(0, Angulo.values.length - 1)]);

  Future<void> _confirmar() async {
    setState(() => _salvando = true);
    try {
      await widget.api.post('/perfil/personagem', {'personagem': _cfg});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Avatar salvo!')));
      if (widget.aoConcluir != null) {
        widget.aoConcluir!();
      } else {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  Color? _corItem(Map<String, dynamic> it) {
    final h = it['cor'] as String?;
    if (h == null || h.length != 7) return null;
    return Color(int.parse('FF${h.substring(1)}', radix: 16));
  }

  @override
  Widget build(BuildContext context) {
    final aba = _abas.where((a) => a['id'] == _aba).firstOrNull;
    return PopScope(
      canPop: !widget.obrigatorio,
      child: Scaffold(
        backgroundColor: const Color(0xFF071433),
        body: SafeArea(
          child: Column(children: [
            // topo: voltar (se puder), título, desfazer
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Row(children: [
                if (!widget.obrigatorio)
                  _botaoIcone(Icons.arrow_back_rounded, 'Voltar', () => Navigator.of(context).maybePop())
                else
                  const SizedBox(width: 48),
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: gNeon(brilho: .6),
                    child: Text(widget.obrigatorio ? 'Crie seu personagem' : 'Editar avatar', textAlign: TextAlign.center, style: const TextStyle(color: GCor.ouro, fontWeight: FontWeight.w900, fontSize: 20)),
                  ),
                ),
                _botaoIcone(Icons.undo_rounded, 'Desfazer', _historico.isEmpty ? null : _desfazer),
              ]),
            ),
            // palco: personagem em destaque, giro por arrasto ou pelos botões de ângulo
            Expanded(
              flex: 5,
              child: GestureDetector(
                onHorizontalDragUpdate: (d) => _arrasto += d.delta.dx,
                onHorizontalDragEnd: (_) {
                  if (_arrasto.abs() > 30) _girar(_arrasto < 0 ? 1 : -1);
                  _arrasto = 0;
                },
                child: Stack(alignment: Alignment.center, children: [
                  Positioned(
                    bottom: 18,
                    child: Container(width: 220, height: 34, decoration: BoxDecoration(borderRadius: BorderRadius.circular(120), gradient: const RadialGradient(colors: [Color(0xAA2E8BFF), Color(0x002E8BFF)]))),
                  ),
                  LayoutBuilder(builder: (c, b) {
                    final t = (b.maxHeight * .92).clamp(120.0, 420.0);
                    return AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: PersonagemFigura(key: ValueKey('${_angulo.id}${_cfg.hashCode}'), cfg: _cfg, angulo: _angulo, tamanho: t),
                    );
                  }),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Row(children: [
                for (final a in Angulo.values)
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _angulo = a),
                      child: Container(
                        height: 36,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        alignment: Alignment.center,
                        decoration: gNeon(borda: _angulo == a ? GCor.ouro : GCor.azul, brilho: _angulo == a ? .6 : .2),
                        child: Text(a.rotulo, style: TextStyle(color: _angulo == a ? GCor.ouro : Colors.white, fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 10),
            // abas de categorias
            SizedBox(
              height: 44,
              child: _carregando
                  ? const SizedBox.shrink()
                  : ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [
                      for (final a in _abas)
                        GestureDetector(
                          onTap: () => setState(() => _aba = a['id'] as String),
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            alignment: Alignment.center,
                            decoration: gNeon(borda: _aba == a['id'] ? GCor.ouro : GCor.azul, brilho: _aba == a['id'] ? .6 : .2,
                                cores: _aba == a['id'] ? const [Color(0xFF2B5FD9), Color(0xFF173B8F)] : null),
                            child: Text('${a['nome']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                          ),
                        ),
                    ]),
            ),
            const SizedBox(height: 8),
            // opções da aba
            Expanded(
              flex: 3,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 12),
                padding: const EdgeInsets.all(10),
                decoration: gNeon(),
                child: _carregando
                    ? const Center(child: CircularProgressIndicator())
                    : _erro != null
                        ? Center(child: TextButton(onPressed: _carregar, child: Text('Não carregou. Tocar para tentar de novo.\n$_erro', textAlign: TextAlign.center)))
                        : GridView.count(
                            crossAxisCount: aba?['tipo'] == 'cor' ? 5 : 3,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            childAspectRatio: aba?['tipo'] == 'cor' ? 1 : 1.6,
                            children: [for (final it in ((aba?['itens'] as List?) ?? const []).cast<Map<String, dynamic>>()) _opcao(aba!, it)],
                          ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: GuerraBotao('Confirmar meu avatar', icone: Icons.check_rounded, cor: GCor.verde, ocupado: _salvando, aoPressionar: _carregando ? null : _confirmar),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _opcao(Map<String, dynamic> aba, Map<String, dynamic> it) {
    final campo = aba['id'] as String;
    final sel = _cfg[campo] == it['id'];
    final liberado = it['liberado'] != false && it['disponivel'] != false;
    final cor = _corItem(it);
    return GestureDetector(
      onTap: liberado ? () => _escolher(campo, it['id'] as String) : () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${it['nome']}: em breve na Loja.'))),
      child: Opacity(
        opacity: liberado ? 1 : .45,
        child: Container(
          alignment: Alignment.center,
          decoration: cor != null
              ? BoxDecoration(color: cor, shape: BoxShape.circle, border: Border.all(color: sel ? GCor.ouro : Colors.white24, width: sel ? 4 : 2))
              : gNeon(borda: sel ? GCor.ouro : GCor.azul, brilho: sel ? .7 : .15, cores: sel ? const [Color(0xFF2B5FD9), Color(0xFF173B8F)] : null),
          child: cor != null
              ? (sel ? const Icon(Icons.check_rounded, color: Colors.white, shadows: [Shadow(blurRadius: 4)]) : null)
              : Padding(
                  padding: const EdgeInsets.all(4),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text('${it['nome']}', textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                    if (!liberado) Text('🔒 ${it['preco_tc']} TC', style: const TextStyle(color: GCor.ouro, fontSize: 11)),
                  ]),
                ),
        ),
      ),
    );
  }

  Widget _botaoIcone(IconData i, String dica, VoidCallback? f) => SizedBox(
        width: 48,
        height: 48,
        child: Tooltip(
          message: dica,
          child: GestureDetector(
            onTap: f,
            child: Opacity(opacity: f == null ? .4 : 1, child: Container(decoration: gNeon(), child: Icon(i, color: Colors.white))),
          ),
        ),
      );
}

/// Porta do primeiro acesso: conta nova sem personagem vai para o editor antes de jogar; as demais seguem direto.
class PortaoPersonagem extends StatefulWidget {
  const PortaoPersonagem({super.key, required this.api, required this.child});
  final Api api;
  final Widget child;
  @override
  State<PortaoPersonagem> createState() => _PortaoPersonagemState();
}

class _PortaoPersonagemState extends State<PortaoPersonagem> {
  bool? _obrigatorio;

  @override
  void initState() {
    super.initState();
    _checar();
  }

  Future<void> _checar() async {
    try {
      final r = await widget.api.get('/perfil/personagem');
      if (mounted) setState(() => _obrigatorio = r['obrigatorio'] == true);
    } catch (_) {
      if (mounted) setState(() => _obrigatorio = false);       // falha de rede não trava o jogo de quem já tem conta
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_obrigatorio == null) return const Scaffold(backgroundColor: Color(0xFF071433), body: Center(child: CircularProgressIndicator()));
    if (_obrigatorio!) return EditorPersonagem(api: widget.api, obrigatorio: true, aoConcluir: () => setState(() => _obrigatorio = false));
    return widget.child;
  }
}
