import 'package:flutter/material.dart';

import '../som.dart';
import 'cla_api.dart';
import '../perfil_pecas.dart' show rubik;
import 'cla_casa.dart';
import 'cla_chat_controle.dart';
import 'cla_tema.dart';
import 'cla_troca.dart';

/// Chat do clã (geral ou privado). Consulta a cada 5 s só com a tela à frente e o app aberto; envia com `chave` (toque duplo não duplica); rolar para cima pagina.
class ClaChat extends StatefulWidget {
  const ClaChat({super.key, required this.api, required this.clanId, required this.eu, this.com, this.titulo, this.moderador = false, this.nomes = const {}, this.fotos = const {}, this.cargos = const {}, this.ativo = true, this.embutido = false, this.trocas = false});
  final ClaApi api;
  final String clanId;
  final String eu;
  final String? com; // e-mail do par: conversa privada
  final String? titulo;
  final bool moderador;
  final Map<String, String> nomes; // e-mail → nome (já vem do detalhe do clã)
  final Map<String, Object?> fotos; // e-mail → avatar
  final Map<String, String> cargos; // e-mail → cargo (a etiqueta ao lado do nome)
  final bool ativo; // a aba do bate-papo está à frente? Fora dela não consulta o servidor
  final bool embutido; // dentro de outra tela (a do clã): sem barra de título própria
  final bool trocas; // botão "+" para propor uma troca de setups e as propostas do clã no meio das mensagens

  @override
  State<ClaChat> createState() => _ClaChatState();
}

class _ClaChatState extends State<ClaChat> {
  final _e = ChatEstado();
  final _texto = TextEditingController();
  final _rolagem = ScrollController();
  late final Polling _poll;
  bool _carregando = true;
  bool _enviando = false;
  bool _antigas = false;
  String? _erro;
  String? _erroEnvio; // erro do último envio, em faixa acima do campo (um aviso flutuante cobriria o botão de enviar)
  String? _chaveEnvio;
  List<Map<String, dynamic>> _trocas = const [];
  int _tickTrocas = 0;
  final _ocupadas = <String>{};

  bool get _comTrocas => widget.trocas && widget.com == null;

  Future<void> _lerTrocas() async {
    if (!_comTrocas) return;
    try {
      _aplicarTrocas(await widget.api.api.get('/clas/${widget.clanId}/trocas'));
    } catch (_) {}      // as trocas são um extra do chat: se falharem, as mensagens seguem
  }

  void _aplicarTrocas(Map<String, dynamic> r) {
    if (!mounted) return;
    setState(() => _trocas = ((r['trocas'] as List?) ?? const []).whereType<Map>().map((m) => m.cast<String, dynamic>()).toList());
  }

  /// TROCAR na proposta de outra pessoa, ou CANCELAR na minha.
  Future<void> _responderTroca(Map<String, dynamic> p) async {
    final id = p['id'] as String, meu = p['meu'] == true;
    if (_ocupadas.contains(id)) return;
    setState(() => _ocupadas.add(id));
    try {
      final r = await widget.api.api.post('/clas/${widget.clanId}/trocas/${meu ? 'cancelar' : 'aceitar'}', meu ? null : {'de': p['de'], 'troca': id});
      _aplicarTrocas(r);
      if (!meu && mounted) await revelarTroca(context, r);
    } catch (e) {
      Som.tocar('erro');
      if (mounted) aviso(context, e.toString(), erro: true);
      _lerTrocas(); // a proposta pode já ter sido aceita por outra pessoa
    } finally {
      if (mounted) setState(() => _ocupadas.remove(id));
    }
  }

  Future<void> _proporTroca() async {
    final r = await abrirTroca(context, widget.api.api, widget.clanId);
    if (r != null) _aplicarTrocas(r);
  }

  Future<Map<String, dynamic>> _buscar({String? depois, String? antes}) =>
      widget.com == null ? widget.api.chat(widget.clanId, depois: depois, antes: antes) : widget.api.privada(widget.clanId, widget.com!, depois: depois, antes: antes);

  @override
  void initState() {
    super.initState();
    _poll = Polling(consultar: _atualizar, visivel: () => mounted && widget.ativo && (ModalRoute.of(context)?.isCurrent ?? true), aoErro: (_) {});
    _rolagem.addListener(() {
      if (_rolagem.hasClients && _rolagem.position.pixels >= _rolagem.position.maxScrollExtent - 60) _maisAntigas();
    });
    _inicio();
  }

  Future<void> _inicio() async {
    try {
      final r = await _buscar();
      if (!mounted) return;
      setState(() {
        _e.aplicar(r);
        _carregando = false;
        _erro = null;
      });
      _poll.iniciar();
      _lerTrocas();
    } catch (e) {
      if (mounted) setState(() {
        _carregando = false;
        _erro = e.toString();
      });
    }
  }

  Future<Duration?> _atualizar() async {
    final r = await _buscar(depois: _e.cursor);
    if (!mounted) return null;
    if (r['limitado'] != true && _e.aplicar(r) > 0) setState(() {});
    if (_comTrocas && ++_tickTrocas % 6 == 0) _lerTrocas();      // as propostas mudam devagar: 1 consulta a cada ~30 s
    return Duration(milliseconds: _e.proximoMs);
  }

  Future<void> _maisAntigas() async {
    if (_antigas || !_e.temMaisAntigas || _e.maisAntiga == null) return;
    _antigas = true;
    try {
      final r = await _buscar(antes: _e.maisAntiga);
      if (mounted) setState(() => _e.aplicar(r, antigas: true));
    } catch (_) {} finally {
      _antigas = false;
    }
  }

  Future<void> _enviar() async {
    final t = _texto.text.trim();
    if (t.isEmpty || _enviando) return;
    setState(() {
      _enviando = true;
      _erroEnvio = null;
    });
    _chaveEnvio ??= chaveOp(); // o mesmo toque repetido (rede) reaproveita a chave: o servidor não duplica
    try {
      if (widget.com == null) {
        await widget.api.enviarChat(widget.clanId, t, _chaveEnvio!);
      } else {
        await widget.api.enviarPrivada(widget.clanId, widget.com!, t, _chaveEnvio!);
      }
      _texto.clear();
      _chaveEnvio = null;
      await _atualizar();
    } catch (e) {
      if (mounted) setState(() => _erroEnvio = e.toString());
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _acoes(Map<String, dynamic> m) async {
    final meu = m['de'] == widget.eu;
    final escolha = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: ClaCores.painel,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 4), child: Text('Enviada em ${dataBr(m['em'] as String?)}', style: const TextStyle(color: ClaCores.texto2, fontSize: 12.5))),
          if (!meu) ListTile(leading: const Icon(Icons.flag_outlined, color: ClaCores.ouro), title: const Text('Denunciar'), onTap: () => Navigator.pop(c, 'denunciar')),
          if (widget.com == null && (meu || widget.moderador)) ListTile(leading: const Icon(Icons.delete_outline, color: ClaCores.vermelho), title: const Text('Remover mensagem'), onTap: () => Navigator.pop(c, 'remover')),
          if (widget.com == null && widget.moderador && !meu) ListTile(leading: const Icon(Icons.volume_off_outlined, color: ClaCores.roxoSuave), title: const Text('Silenciar autor por 24 h'), onTap: () => Navigator.pop(c, 'silenciar')),
        ]),
      ),
    );
    if (escolha == null || !mounted) return;
    try {
      if (escolha == 'denunciar') {
        await widget.api.denunciar(widget.clanId, m['id'] as String, 'Denúncia pelo app');
        if (mounted) aviso(context, 'Denúncia enviada à moderação.');
      } else if (escolha == 'remover') {
        await widget.api.removerMensagem(widget.clanId, m['id'] as String);
        setState(() {
          final i = _e.itens.indexWhere((x) => x['id'] == m['id']);
          if (i >= 0) _e.itens[i] = {...m, 'removida': true, 'texto': ''};
        });
      } else if (escolha == 'silenciar') {
        await widget.api.silenciar(widget.clanId, m['de'] as String, 24, 'Silenciado pela moderação');
        if (mounted) aviso(context, 'Autor silenciado por 24 h.');
      }
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
    }
  }

  @override
  void dispose() {
    _poll.parar();
    _texto.dispose();
    _rolagem.dispose();
    super.dispose();
  }

  String _nome(String e) => widget.nomes[e] ?? e.split('@').first;

  @override
  Widget build(BuildContext context) {
    // lista invertida: a mais nova fica embaixo e a rolagem começa nela. As propostas de troca entram no meio, pela hora em que foram feitas.
    final msgs = [..._e.itens, for (final p in _trocas) {...p, '_troca': true, 'em': p['desde']}];
    if (_trocas.isNotEmpty) msgs.sort((a, b) => '${a['em'] ?? ''}'.compareTo('${b['em'] ?? ''}'));
    final lista = msgs.reversed.toList();
    final corpo = ColoredBox(
      color: claNoite,
      child: LayoutBuilder(builder: (context, z) {
        final u = escalaCla(z.maxWidth);
        final lado = (z.maxWidth - 1189 * u) / 2; // em tela larga a conversa fica centralizada
        return Column(children: [
          Expanded(
            child: ClaEstado(
              carregando: _carregando,
              erro: _erro,
              aoTentar: () {
                setState(() {
                  _carregando = true;
                  _erro = null;
                });
                _inicio();
              },
              vazio: lista.isEmpty && !_carregando && _erro == null ? 'Nenhuma mensagem ainda. Diga olá!' : null,
              child: ListView.builder(
                controller: _rolagem,
                reverse: true,
                padding: EdgeInsets.fromLTRB(lado + 57 * u, 40 * u, lado + 57 * u, 34 * u),
                itemCount: lista.length + (_e.temMaisAntigas ? 1 : 0),
                itemBuilder: (c, i) {
                  if (i >= lista.length) return const Padding(padding: EdgeInsets.all(12), child: Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: ClaCores.ouro))));
                  final m = lista[i], de = m['de'] as String, troca = m['_troca'] == true;
                  return _Fala(
                    key: ValueKey(troca ? 'chat_troca_${m['id']}' : m['id']),
                    u: u,
                    meu: de == widget.eu || m['meu'] == true,
                    nome: _nome(de),
                    foto: widget.fotos[de],
                    cargo: widget.cargos[de],
                    child: troca
                        ? CartaoTroca(t: m, nome: _nome(de), u: u, ocupado: _ocupadas.contains(m['id']), aoTocar: () => _responderTroca(m))
                        : _Balao(m: m, meu: de == widget.eu, u: u, aoSegurar: () => _acoes(m)),
                  );
                },
              ),
            ),
          ),
          if (_erroEnvio != null)
            Container(width: double.infinity, color: const Color(0xFF3A1620), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), child: Text(_erroEnvio!, style: const TextStyle(color: ClaCores.vermelho, fontSize: 12))),
          LinhaCla(alt: 11 * u),
          _barraEscrever(u),
        ]);
      }),
    );
    if (widget.embutido) return corpo;
    return ClaTela(titulo: widget.titulo ?? (widget.com == null ? 'Chat do clã' : _nome(widget.com!)), child: corpo);
  }

  Widget _barraEscrever(double u) {
    final borda = OutlineInputBorder(borderRadius: BorderRadius.circular(55 * u), borderSide: BorderSide(color: const Color(0xFF2F5270), width: 5 * u));
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1D4460), Color(0xFF192D47)])),
      foregroundDecoration: BoxDecoration(border: Border(top: BorderSide(color: const Color(0xFF365873), width: 3 * u))),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: SizedBox(
            width: 1189 * u,
            child: Padding(
              padding: EdgeInsets.fromLTRB(56 * u, 34 * u, 56 * u, 36 * u),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                if (_comTrocas) ...[
                  PopupMenuButton<int>(
                    key: const Key('chat_mais'),
                    tooltip: 'Mais opções',
                    color: const Color(0xFF1B3A5A),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFB08B4E), width: 1.5)),
                    position: PopupMenuPosition.over,
                    offset: const Offset(0, -64),
                    padding: EdgeInsets.zero,
                    onSelected: (_) => _proporTroca(),
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        key: const Key('chat_trocar_setup'),
                        value: 0,
                        child: Row(children: [Image.asset('assets/cla/troca_moeda.webp', width: 30), const SizedBox(width: 10), const Text('Trocar setup', style: TextStyle(fontFamily: 'Rubik', color: Colors.white, fontWeight: FontWeight.w500, fontSize: 15))]),
                      ),
                    ],
                    child: RedondoCla(u: u, icone: Icons.add_rounded, tam: 72),
                  ),
                  SizedBox(width: 24 * u),
                ],
                Expanded(
                  child: TextField(
                    controller: _texto,
                    maxLength: 500,
                    minLines: 1,
                    maxLines: 3,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _enviar(),
                    cursorColor: ClaCores.ouro,
                    style: rubik(43 * u, cor: const Color(0xFFF2F5F8)),
                    decoration: InputDecoration(
                      hintText: 'Escreva uma mensagem',
                      hintStyle: rubik(42.5 * u, cor: const Color(0xFF7990A3)),
                      counterText: '',
                      isDense: true,
                      filled: true,
                      fillColor: const Color(0xFF12273B),
                      contentPadding: EdgeInsets.symmetric(horizontal: 31 * u, vertical: 30 * u),
                      enabledBorder: borda,
                      focusedBorder: borda.copyWith(borderSide: BorderSide(color: const Color(0xFFB08B4E), width: 5 * u)),
                    ),
                  ),
                ),
                SizedBox(width: 25 * u),
                BotaoEnviarCla(key: const Key('chat_enviar'), u: u, ocupado: _enviando, aoTocar: _enviar),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Uma fala: rosto, nome e cargo à esquerda de quem escreveu; as minhas vão à direita, só o balão.
class _Fala extends StatelessWidget {
  const _Fala({super.key, required this.u, required this.meu, required this.nome, required this.foto, required this.cargo, required this.child});
  final double u;
  final bool meu;
  final String nome;
  final Object? foto;
  final String? cargo;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (meu) return Padding(padding: EdgeInsets.symmetric(vertical: 18.5 * u), child: Align(alignment: Alignment.centerRight, child: child));
    final etiqueta = cargo == 'lider' || cargo == 'oficial' ? cargosNome[cargo]!.toUpperCase() : null;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 18.5 * u),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        FotoMembro(foto, tam: 122 * u),
        SizedBox(width: 24 * u),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text(nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(35 * u, p: FontWeight.w500, cor: claApagado))),
              if (etiqueta != null) ...[SizedBox(width: 16 * u), EtiquetaOuro(etiqueta, u: u, alt: 41, tam: 25.5)],
            ]),
            SizedBox(height: 12 * u),
            child,
          ]),
        ),
      ]),
    );
  }
}

class _Balao extends StatelessWidget {
  const _Balao({required this.m, required this.meu, required this.u, required this.aoSegurar});
  final Map<String, dynamic> m;
  final bool meu;
  final double u;
  final VoidCallback aoSegurar;

  @override
  Widget build(BuildContext context) {
    final removida = m['removida'] == true;
    return GestureDetector(
      onLongPress: removida ? null : aoSegurar,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 31 * u, vertical: 22.5 * u),
        constraints: BoxConstraints(maxWidth: 880 * u),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28 * u),
          gradient: LinearGradient(colors: meu ? const [Color(0xFF3C7B97), Color(0xFF3F819D)] : const [Color(0xFF214659), Color(0xFF254F5F)]),
        ),
        child: Text(removida ? 'Mensagem removida' : (m['texto'] as String? ?? ''), style: rubik(42 * u, cor: removida ? claApagado : const Color(0xFFF4F7F9), italico: removida)),
      ),
    );
  }
}

/// Mural: fixadas primeiro e depois as mais recentes (paginado). Líder e oficiais publicam, fixam e removem.
class ClaMural extends StatefulWidget {
  const ClaMural({super.key, required this.api, required this.clanId, required this.pode});
  final ClaApi api;
  final String clanId;
  final bool pode;

  @override
  State<ClaMural> createState() => _ClaMuralState();
}

class _ClaMuralState extends State<ClaMural> {
  final List<Map<String, dynamic>> _fixadas = [];
  final List<Map<String, dynamic>> _itens = [];
  bool _carregando = true, _mais = false, _buscando = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar({bool mais = false}) async {
    if (_buscando) return;
    _buscando = true;
    try {
      final r = await widget.api.mural(widget.clanId, antes: mais && _itens.isNotEmpty ? _itens.last['criado_em'] as String : null);
      if (!mounted) return;
      setState(() {
        if (!mais) {
          _fixadas
            ..clear()
            ..addAll((r['fixadas'] as List).cast<Map<String, dynamic>>());
          _itens.clear();
        }
        _itens.addAll((r['itens'] as List).cast<Map<String, dynamic>>());
        _mais = r['tem_mais'] == true;
        _carregando = false;
        _erro = null;
      });
    } catch (e) {
      if (mounted) setState(() {
        _carregando = false;
        _erro = e.toString();
      });
    } finally {
      _buscando = false;
    }
  }

  Future<void> _publicar() async {
    final texto = TextEditingController();
    final titulo = TextEditingController();
    var tipo = 'comunicado';
    var fixar = false;
    final chave = chaveOp();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => ClaTema(
          child: AlertDialog(
            backgroundColor: ClaCores.painel,
            title: const Text('Nova publicação'),
            content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(controller: titulo, maxLength: 80, decoration: const InputDecoration(labelText: 'Título (opcional)')),
                TextField(controller: texto, maxLines: 4, maxLength: 2000, decoration: const InputDecoration(labelText: 'Texto')),
                DropdownButtonFormField<String>(
                  value: tipo,
                  dropdownColor: ClaCores.painel2,
                  items: const [DropdownMenuItem(value: 'comunicado', child: Text('Comunicado')), DropdownMenuItem(value: 'aviso', child: Text('Aviso')), DropdownMenuItem(value: 'publicacao', child: Text('Publicação'))],
                  onChanged: (v) => set(() => tipo = v ?? 'comunicado'),
                ),
                SwitchListTile(contentPadding: EdgeInsets.zero, value: fixar, onChanged: (v) => set(() => fixar = v), title: const Text('Fixar no topo'), activeColor: ClaCores.ouro),
              ]),
            ),
            actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Publicar'))],
          ),
        ),
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await widget.api.publicar(widget.clanId, {'texto': texto.text, 'titulo': titulo.text, 'tipo': tipo, 'fixar': fixar, 'chave': chave});
      await _carregar();
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
    }
  }

  Widget _cartao(Map<String, dynamic> p, {required bool fixa}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: ClaPainel(
          destaque: fixa,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              if (fixa) const Padding(padding: EdgeInsets.only(right: 6), child: Icon(Icons.push_pin, size: 16, color: ClaCores.ouro)),
              ClaChip(p['tipo'] == 'aviso' ? 'AVISO' : (p['tipo'] == 'publicacao' ? 'PUBLICAÇÃO' : 'COMUNICADO'), cor: p['tipo'] == 'aviso' ? ClaCores.vermelho : ClaCores.roxoSuave),
              const Spacer(),
              Text(dataBr(p['criado_em'] as String?), style: const TextStyle(color: ClaCores.texto2, fontSize: 11)),
              if (widget.pode)
                PopupMenuButton<String>(
                  color: ClaCores.painel2,
                  iconSize: 18,
                  onSelected: (v) async {
                    try {
                      if (v == 'fixar') await widget.api.fixar(widget.clanId, p['id'] as String, !fixa);
                      if (v == 'remover') await widget.api.removerPublicacao(widget.clanId, p['id'] as String);
                      await _carregar();
                    } catch (e) {
                      if (mounted) aviso(context, e.toString(), erro: true);
                    }
                  },
                  itemBuilder: (_) => [PopupMenuItem(value: 'fixar', child: Text(fixa ? 'Desafixar' : 'Fixar')), const PopupMenuItem(value: 'remover', child: Text('Remover'))],
                ),
            ]),
            if ((p['titulo'] as String? ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(p['titulo'] as String, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
            Padding(padding: const EdgeInsets.only(top: 4), child: Text(p['texto'] as String? ?? '', style: const TextStyle(color: ClaCores.texto, height: 1.35))),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final vazio = _fixadas.isEmpty && _itens.isEmpty;
    return ClaTela(
      titulo: 'Mural',
      acoes: [if (widget.pode) IconButton(onPressed: _publicar, icon: const Icon(Icons.add_circle_outline, color: ClaCores.ouro))],
      child: ClaEstado(
        carregando: _carregando,
        erro: _erro,
        aoTentar: () {
          setState(() {
            _carregando = true;
            _erro = null;
          });
          _carregar();
        },
        vazio: vazio && !_carregando && _erro == null ? 'O mural está vazio.${widget.pode ? ' Publique o primeiro aviso.' : ''}' : null,
        child: RefreshIndicator(
          onRefresh: _carregar,
          child: ListView.builder(
            padding: const EdgeInsets.all(14),
            itemCount: _fixadas.length + _itens.length + (_mais ? 1 : 0),
            itemBuilder: (c, i) {
              if (i < _fixadas.length) return _cartao(_fixadas[i], fixa: true);
              final j = i - _fixadas.length;
              if (j >= _itens.length) {
                _carregar(mais: true);
                return const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator(color: ClaCores.ouro)));
              }
              return _cartao(_itens[j], fixa: false);
            },
          ),
        ),
      ),
    );
  }
}

/// Moderação (líder e oficiais): fila de denúncias com só o trecho denunciado.
class ClaModeracao extends StatefulWidget {
  const ClaModeracao({super.key, required this.api, required this.clanId});
  final ClaApi api;
  final String clanId;
  @override
  State<ClaModeracao> createState() => _ClaModeracaoState();
}

class _ClaModeracaoState extends State<ClaModeracao> {
  List<Map<String, dynamic>> _itens = [];
  bool _carregando = true;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.api.moderacao(widget.clanId);
      if (mounted) setState(() {
        _itens = (r['itens'] as List).cast<Map<String, dynamic>>();
        _carregando = false;
        _erro = null;
      });
    } catch (e) {
      if (mounted) setState(() {
        _carregando = false;
        _erro = e.toString();
      });
    }
  }

  Future<void> _decidir(Map<String, dynamic> d, String decisao) async {
    try {
      await widget.api.decidirDenuncia(widget.clanId, d['id'] as String, decisao, horas: decisao == 'silenciar' ? 24 : 0);
      await _carregar();
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
    }
  }

  @override
  Widget build(BuildContext context) => ClaTela(
        titulo: 'Moderação',
        child: ClaEstado(
          carregando: _carregando,
          erro: _erro,
          aoTentar: _carregar,
          vazio: _itens.isEmpty && !_carregando && _erro == null ? 'Nenhuma denúncia aberta.' : null,
          child: ListView.builder(
            padding: const EdgeInsets.all(14),
            itemCount: _itens.length,
            itemBuilder: (c, i) {
              final d = _itens[i];
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ClaPainel(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('"${d['trecho']}"', style: const TextStyle(fontStyle: FontStyle.italic)),
                    const SizedBox(height: 4),
                    Text('Autor: ${(d['alvo_email'] as String).split('@').first} · ${dataBr(d['criado_em'] as String?)}', style: const TextStyle(color: ClaCores.texto2, fontSize: 12)),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, children: [
                      OutlinedButton(onPressed: () => _decidir(d, 'arquivar'), child: const Text('Arquivar')),
                      OutlinedButton(onPressed: () => _decidir(d, 'remover'), child: const Text('Remover')),
                      OutlinedButton(onPressed: () => _decidir(d, 'advertir'), child: const Text('Advertir')),
                      OutlinedButton(onPressed: () => _decidir(d, 'silenciar'), child: const Text('Silenciar 24 h')),
                    ]),
                  ]),
                ),
              );
            },
          ),
        ),
      );
}
