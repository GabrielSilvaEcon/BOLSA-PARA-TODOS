import 'dart:async';

import 'package:flutter/material.dart';

import '../desafio.dart';
import '../navegacao.dart' show modoJogo;
import '../opcoes_jogador.dart' show motivoDaDenuncia;
import '../partida.dart' show PartidaTela;
import '../perfil_jogador.dart' show FotoPerfil;
import '../procurar.dart' show setupsProntos;
import '../som.dart';
import 'cla_api.dart';
import '../perfil_pecas.dart' show rubik;
import 'cla_casa.dart';
import 'cla_chat_controle.dart';
import 'cla_pecas.dart';
import 'cla_tema.dart';
import 'cla_troca.dart';

/// Chat do clã (geral ou privado). Consulta a cada 5 s só com a tela à frente e o app aberto; envia com `chave` (toque duplo não duplica); rolar para cima pagina.
class ClaChat extends StatefulWidget {
  const ClaChat({super.key, required this.api, required this.clanId, required this.eu, this.com, this.titulo, this.moderador = false, this.nomes = const {}, this.pessoas = const {}, this.cargos = const {}, this.ativo = true, this.embutido = false, this.trocas = false});
  final ClaApi api;
  final String clanId;
  final String eu;
  final String? com; // e-mail do par: conversa privada
  final String? titulo;
  final bool moderador;
  final Map<String, String> nomes; // e-mail → nome (já vem do detalhe do clã)
  final Map<String, Map> pessoas; // e-mail → membro (rosto e conta)
  final Map<String, String> cargos; // e-mail → cargo (a etiqueta ao lado do nome)
  final bool ativo; // a aba do bate-papo está à frente? Fora dela não consulta o servidor
  final bool embutido; // dentro de outra tela (a do clã): sem barra de título própria
  final bool trocas; // botão "+" (trocar setup e desafiar X1), com as propostas e os desafios do clã no meio das mensagens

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

  // ---- desafio X1: aparece na conversa e o primeiro que aceitar joga
  List<Map<String, dynamic>> _desafios = const [];
  Timer? _esperando; // com um desafio meu aberto, confere a cada 2 s se alguém aceitou
  static String? _abri; // a última partida que o desafio já abriu, para nunca abrir a mesma duas vezes
  String get _urlDesafios => '/clas/${widget.clanId}/desafios';

  Future<void> _lerDesafios() async {
    if (!_comTrocas) return;
    try {
      _aplicarDesafios(await widget.api.api.get(_urlDesafios));
    } catch (_) {} // como nas trocas: se falhar, as mensagens seguem
  }

  void _aplicarDesafios(Map<String, dynamic> r) {
    if (!mounted) return;
    final agora = DateTime.now();
    setState(() => _desafios = [
          for (final m in ((r['desafios'] as List?) ?? const []).whereType<Map>()) {...m.cast<String, dynamic>(), 'ate': agora.add(Duration(seconds: (m['resta'] as num?)?.toInt() ?? 0))},
        ]);
    final pid = r['comecou'] as String?;
    if (_desafios.any((d) => d['meu'] == true)) {
      _esperando ??= Timer.periodic(const Duration(seconds: 2), (_) => _conferirMeu());
    } else {
      _esperando?.cancel();
      _esperando = null;
    }
    if (pid != null && pid != _abri) _jogar(pid);
  }

  void _conferirMeu() {
    final vida = WidgetsBinding.instance.lifecycleState;
    if (vida != null && vida != AppLifecycleState.resumed) return; // com o jogo fechado o desafio some da conversa sozinho
    if (modoJogo.value > 0) {
      _desistirDoMeu(); // entrou em outra partida: não dá para esperar por esta
      return;
    }
    _lerDesafios();
  }

  void _desistirDoMeu() {
    if (_esperando == null) return;
    _esperando?.cancel();
    _esperando = null;
    widget.api.api.post('$_urlDesafios/cancelar').then((_) {}, onError: (_) {});
  }

  Future<void> _jogar(String pid) async {
    _abri = pid;
    Som.tocar('achou');
    await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => PartidaTela(api: widget.api.api, salaId: pid)));
    _lerDesafios();
  }

  Future<void> _desafiar() async {
    final api = widget.api.api;
    if (!await setupsProntos(context, api) || !mounted) return;
    final modo = await escolherModoX1(context);
    if (modo == null || !mounted) return;
    try {
      _aplicarDesafios(await api.post(_urlDesafios, {'corrida': modo}));
      if (_rolagem.hasClients) _rolagem.jumpTo(0); // o desafio é a fala mais nova
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
    }
  }

  /// ACEITAR no desafio de outra pessoa, ou CANCELAR no meu.
  Future<void> _responderDesafio(Map<String, dynamic> d) async {
    final id = d['id'] as String, meu = d['meu'] == true, api = widget.api.api;
    if (_ocupadas.contains(id)) return;
    setState(() => _ocupadas.add(id));
    try {
      if (meu) {
        _aplicarDesafios(await api.post('$_urlDesafios/cancelar'));
      } else if (await setupsProntos(context, api)) {
        final r = await api.post('$_urlDesafios/aceitar', {'de': d['de'], 'desafio': id});
        if (mounted) {
          _desistirDoMeu();
          await _jogar('${r['id']}');
        }
      }
    } catch (e) {
      Som.tocar('erro');
      if (mounted) aviso(context, e.toString(), erro: true);
      _lerDesafios(); // outra pessoa pode ter aceitado primeiro
    } finally {
      if (mounted) setState(() => _ocupadas.remove(id));
    }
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
      _lerDesafios();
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
    if (_esperando == null) _lerDesafios();      // o desafio vale só 3 minutos: confere junto com as mensagens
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
        final motivo = const {'nome': 'ofensa', 'golpe': 'golpe, spam ou divulgação', 'outro': 'outro motivo'}[await motivoDaDenuncia(context, {...?widget.pessoas[m['de']], 'nome': _nome('${m['de']}'), 'linha': 'mensagem no bate-papo'})];
        if (motivo == null) return;
        await widget.api.denunciar(widget.clanId, m['id'] as String, motivo);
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
    _desistirDoMeu(); // saiu do clã com o desafio aberto: ninguém vai aceitar no vazio
    _texto.dispose();
    _rolagem.dispose();
    super.dispose();
  }

  String _nome(String e) => widget.nomes[e] ?? e.split('@').first;

  @override
  Widget build(BuildContext context) {
    // lista invertida: a mais nova fica embaixo e a rolagem começa nela. As trocas e os desafios entram no meio, pela hora em que foram feitos.
    final msgs = [..._e.itens, for (final p in _trocas) {...p, '_troca': true, 'em': p['desde']}, for (final d in _desafios) {...d, '_desafio': true, 'em': d['desde']}];
    if (_trocas.isNotEmpty || _desafios.isNotEmpty) msgs.sort((a, b) => '${a['em'] ?? ''}'.compareTo('${b['em'] ?? ''}'));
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
                  final m = lista[i], de = m['de'] as String, troca = m['_troca'] == true, desafio = m['_desafio'] == true;
                  return _Fala(
                    key: ValueKey(troca ? 'chat_troca_${m['id']}' : (desafio ? 'chat_desafio_${m['id']}' : m['id'])),
                    u: u,
                    meu: de == widget.eu || m['meu'] == true,
                    nome: _nome(de),
                    foto: FotoPerfil(widget.pessoas[de], api: widget.api.api, tam: 122 * u),
                    cargo: widget.cargos[de],
                    child: desafio
                        ? CartaoDesafio(d: m, nome: _nome(de), foto: (tam) => FotoPerfil(widget.pessoas[de], api: widget.api.api, tam: tam), u: u, ocupado: _ocupadas.contains(m['id']), aoTocar: () => _responderDesafio(m))
                        : troca
                        ? CartaoTroca(t: m, nome: _nome(de), u: u, ocupado: _ocupadas.contains(m['id']), aoTocar: () => _responderTroca(m))
                        : BalaoCla(m['removida'] == true ? 'Mensagem removida' : '${m['texto'] ?? ''}', meu: de == widget.eu, u: u, apagado: m['removida'] == true, aoSegurar: m['removida'] == true ? null : () => _acoes(m)),
                  );
                },
              ),
            ),
          ),
          BarraEscreverCla(u: u, texto: _texto, ocupado: _enviando, aoEnviar: _enviar, max: 500, erro: _erroEnvio, antes: _comTrocas ? _mais(u) : null),
        ]);
      }),
    );
    if (widget.embutido) return corpo;
    return ClaTela(titulo: widget.titulo ?? (widget.com == null ? 'Chat do clã' : _nome(widget.com!)), child: corpo);
  }

  Widget _mais(double u) => PopupMenuButton<int>(
      key: const Key('chat_mais'),
      tooltip: 'Mais opções',
      color: const Color(0xFF1B3A5A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFB08B4E), width: 1.5)),
      position: PopupMenuPosition.over,
      offset: const Offset(0, -64),
      padding: EdgeInsets.zero,
      onSelected: (i) => i == 0 ? _proporTroca() : _desafiar(),
      itemBuilder: (_) => [
        PopupMenuItem(
          key: const Key('chat_trocar_setup'),
          value: 0,
          child: Row(children: [Image.asset('assets/cla/troca_moeda.webp', width: 30), const SizedBox(width: 10), const Text('Trocar setup', style: TextStyle(fontFamily: 'Rubik', color: Colors.white, fontWeight: FontWeight.w500, fontSize: 15))]),
        ),
        PopupMenuItem(
          key: const Key('chat_desafiar'),
          value: 1,
          enabled: !_desafios.any((d) => d['meu'] == true), // um desafio aberto por vez
          child: Row(children: [Image.asset('assets/conquistas/ic_espadas.webp', width: 30), const SizedBox(width: 10), const Text('Desafiar X1', style: TextStyle(fontFamily: 'Rubik', color: Colors.white, fontWeight: FontWeight.w500, fontSize: 15))]),
        ),
      ],
      child: RedondoCla(u: u, icone: Icons.add_rounded, tam: 72),
    );
}

/// Uma fala: rosto, nome e cargo à esquerda de quem escreveu; as minhas vão à direita, só o balão.
class _Fala extends StatelessWidget {
  const _Fala({super.key, required this.u, required this.meu, required this.nome, required this.foto, required this.cargo, required this.child});
  final double u;
  final bool meu;
  final String nome;
  final Widget foto;
  final String? cargo;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (meu) return Padding(padding: EdgeInsets.symmetric(vertical: 18.5 * u), child: Align(alignment: Alignment.centerRight, child: child));
    final etiqueta = cargo == 'membro' ? null : cargosNome[cargo]?.toUpperCase();
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 18.5 * u),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        foto,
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

/// Mural: fixadas primeiro e depois as mais recentes (paginado). Líder e gestores publicam, fixam e removem.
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
