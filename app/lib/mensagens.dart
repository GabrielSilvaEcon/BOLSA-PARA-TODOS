import 'navegacao.dart';
import 'dart:async';

import 'ds.dart';
import 'package:flutter/material.dart';

import 'api.dart';
import 'cla/cla_api.dart' show chaveOp;
import 'cla/cla_tema.dart';
import 'grafico_tela.dart' show rotaGrafico;
import 'notif_icones.dart';

/// Mensagens (o sino): conversas com amigos, avisos do clã e os alertas do sistema numa caixa só, com "Escrever".
/// O servidor decide tudo (quem é amigo, bloqueios, limite de envio, quem pode avisar o clã); o app só mostra e pede.
class MensagensTela extends StatefulWidget {
  const MensagensTela({super.key, required this.api});
  final Api api;

  @override
  State<MensagensTela> createState() => _MensagensTelaState();
}

String quandoBr(Object? v) {
  final d = DateTime.tryParse(v?.toString() ?? '');
  if (d == null) return '';
  final l = d.toLocal();
  String dois(int n) => n.toString().padLeft(2, '0');
  return '${dois(l.day)}/${dois(l.month)} ${dois(l.hour)}:${dois(l.minute)}';
}

class _MensagensTelaState extends State<MensagensTela> {
  List<Map<String, dynamic>> _conversas = [], _avisos = [], _sistema = [];
  bool _carregando = true, _semMensagens = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  List<Map<String, dynamic>> _lista(Object? v) => ((v as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();

  Future<void> _carregar() async {
    try {
      final r = await widget.api.get('/mensagens');
      if (!mounted) return;
      setState(() {
        _conversas = _lista(r['conversas']);
        _avisos = _lista(r['avisos']);
        _sistema = _lista(r['sistema']);
        _semMensagens = false;
        _carregando = false;
        _erro = null;
      });
    } catch (_) {
      // servidor ainda sem Mensagens: mostra só os alertas, como o sino antigo
      try {
        final a = await widget.api.get('/alertas');
        if (!mounted) return;
        setState(() {
          _sistema = _lista(a['itens']);
          _semMensagens = true;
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
  }

  Future<void> _lerAlerta(Map<String, dynamic> n) async {
    final g = n['grafico'];
    if (g is Map) Navigator.of(context).push(rotaGrafico(widget.api, caminho: '${g['caminho']}', codigo: '${g['codigo']}', moeda: '${g['moeda']}'));
    if (n['lida'] == true || n['id'] == null) return;
    try {
      await widget.api.post('/alertas/lidas', {'ids': ['${n['id']}']});
      setState(() => n['lida'] = true);
    } catch (_) {}
  }

  Future<void> _abrirAviso(Map<String, dynamic> a) async {
    if (_avisos.any((x) => x['novo'] == true)) {
      try {
        await widget.api.post('/mensagens/avisos/vistos');
        setState(() {
          for (final x in _avisos) {
            x['novo'] = false;
          }
        });
      } catch (_) {}
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: ClaCores.painel2,
        title: Text('${a['titulo']} · ${a['clan']}'),
        content: SingleChildScrollView(child: Text('${a['texto']}')),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Fechar'))],
      ),
    );
  }

  Future<void> _abrirConversa(Map<String, dynamic> c) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ConversaTela(api: widget.api, com: '${c['com_h']}', nome: '${c['nome'] ?? 'Jogador'}')));
    if (mounted) _carregar();
  }

  Future<void> _escrever() async {
    if (_semMensagens) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Mensagens ainda não estão disponíveis. Tente mais tarde.')));
      return;
    }
    await abrirJanela(context, EscreverTela(api: widget.api), telaInteira: true);
    if (mounted) _carregar();
  }

  Widget _item({required String tipo, required String titulo, required String texto, required String em, bool destaque = false, int selo = 0, required VoidCallback aoTocar}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: ClaPainel(
          destaque: destaque,
          aoTocar: aoTocar,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(children: [
            IconeNotif(tipo, tamanho: 46),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800))),
                  const SizedBox(width: 6),
                  Text(em, style: const TextStyle(color: ClaCores.texto2, fontSize: 11)),
                ]),
                const SizedBox(height: 2),
                Text(texto, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: ClaCores.texto2, fontSize: 13)),
              ]),
            ),
            if (selo > 0) ...[const SizedBox(width: 8), Badge(label: Text('$selo'))],
          ]),
        ),
      );

  Widget _conversa(Map<String, dynamic> c) {
    final n = (c['nao_lidas'] as num?)?.toInt() ?? 0;
    return _arrastavel('conversa', '${c['com_h']}', c, _conversas,
        _item(tipo: 'mensagem', titulo: '${c['nome'] ?? 'Jogador'}', texto: '${c['ultima'] ?? ''}', em: quandoBr(c['em']), destaque: n > 0, selo: n, aoTocar: () => _abrirConversa(c)));
  }

  /// Arrastar para o lado: marca como lida e tira da caixa (o servidor guarda; não volta, a não ser conversa com mensagem nova).
  Widget _arrastavel(String tipo, String id, Map<String, dynamic> m, List<Map<String, dynamic>> lista, Widget filho) {
    if (_semMensagens && tipo != 'sistema') return filho;
    return Dismissible(
      key: ValueKey('$tipo:$id'),
      background: _fundoArrastar(Alignment.centerLeft),
      secondaryBackground: _fundoArrastar(Alignment.centerRight),
      onDismissed: (_) {
        setState(() => lista.remove(m));
        widget.api.post('/mensagens/dispensar', {'tipo': tipo, 'id': id}).then((_) {
          saldoMudou.value++; // o número do sino do topo cai
        }).catchError((_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Não consegui apagar agora. Tente de novo.')));
            _carregar(); // volta a mensagem que não saiu no servidor
          }
        });
      },
      child: filho,
    );
  }

  Widget _fundoArrastar(Alignment a) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        alignment: a,
        decoration: BoxDecoration(color: const Color(0x3326D07C), borderRadius: BorderRadius.circular(18)),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.done_all_rounded, color: Color(0xFF26D07C)),
          SizedBox(width: 6),
          Text('Lida', style: TextStyle(color: Color(0xFF26D07C), fontWeight: FontWeight.w900)),
        ]),
      );

  Widget _aviso(Map<String, dynamic> a) => _arrastavel('aviso', '${a['id']}', a, _avisos, _item(
      tipo: 'cla', titulo: '${a['titulo']} · ${a['clan']}', texto: '${a['texto']}', em: quandoBr(a['em']), destaque: a['novo'] == true, aoTocar: () => _abrirAviso(a)));

  Widget _alerta(Map<String, dynamic> n) => _arrastavel('sistema', '${n['id']}', n, _sistema, _item(
      tipo: tipoDeNotificacao(titulo: '${n['titulo'] ?? ''}', importancia: '${n['importancia'] ?? ''}'), titulo: '${n['titulo'] ?? ''}', texto: '${n['texto'] ?? ''}', em: quandoBr(n['quando']), destaque: n['lida'] != true, aoTocar: () => _lerAlerta(n)));

  Widget _aba(List<Widget> itens, String vazio) => RefreshIndicator(
        onRefresh: _carregar,
        child: ListView(padding: const EdgeInsets.all(14), children: [
          if (_semMensagens)
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: Text('Conversas e avisos ainda não estão disponíveis. Por enquanto aparecem só os alertas.', style: TextStyle(color: ClaCores.texto2)),
            ),
          if (itens.isEmpty) Padding(padding: const EdgeInsets.all(30), child: Text(vazio, textAlign: TextAlign.center, style: const TextStyle(color: ClaCores.texto2))) else ...itens,
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final tudo = <(String, Widget)>[
      for (final c in _conversas) ('${c['em']}', _conversa(c)),
      for (final a in _avisos) ('${a['em']}', _aviso(a)),
      for (final n in _sistema) ('${n['quando']}', _alerta(n)),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    return ClaTema(
      child: DefaultTabController(
        length: 4,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Mensagens', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            actions: [IconButton(tooltip: 'Escrever', icon: const Icon(Icons.edit_square, color: ClaCores.ouro), onPressed: _escrever)],
            bottom: const TabBar(isScrollable: true, tabAlignment: TabAlignment.start, labelColor: ClaCores.ouro, indicatorColor: ClaCores.ouro, unselectedLabelColor: ClaCores.texto2, tabs: [
              Tab(text: 'Tudo'),
              Tab(text: 'Conversas'),
              Tab(text: 'Avisos'),
              Tab(text: 'Sistema'),
            ]),
          ),
          body: SafeArea(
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
              child: TabBarView(children: [
                _aba([for (final x in tudo) x.$2], 'Nada por aqui ainda.'),
                _aba([for (final c in _conversas) _conversa(c)], 'Nenhuma conversa. Toque em ✎ para escrever a um amigo.'),
                _aba([for (final a in _avisos) _aviso(a)], 'Nenhum aviso do clã.'),
                _aba([for (final n in _sistema) _alerta(n)], 'Nenhum alerta por enquanto.'),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Conversa com um amigo: balões, consulta a cada 10 s só com a tela aberta e campo de resposta.
class ConversaTela extends StatefulWidget {
  const ConversaTela({super.key, required this.api, required this.com, required this.nome});
  final Api api;
  final String com;
  final String nome;

  @override
  State<ConversaTela> createState() => _ConversaTelaState();
}

class _ConversaTelaState extends State<ConversaTela> {
  final _texto = TextEditingController();
  List<Map<String, dynamic>> _itens = [];
  bool _carregando = true, _enviando = false;
  String? _erro, _erroEnvio, _chave;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _carregar();
    _timer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) _carregar();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _texto.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.api.get('/mensagens/conversa/${widget.com}');
      if (!mounted) return;
      setState(() {
        _itens = ((r['itens'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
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

  Future<void> _enviar() async {
    final t = _texto.text.trim();
    if (t.isEmpty || _enviando) return;
    _chave ??= chaveOp();       // a mesma intenção reenviada (erro, toque duplo) usa a mesma chave: o servidor não duplica
    setState(() {
      _enviando = true;
      _erroEnvio = null;
    });
    try {
      await widget.api.post('/mensagens/enviar', {'para': widget.com, 'texto': t, 'chave': _chave});
      _texto.clear();
      _chave = null;
      await _carregar();
    } catch (e) {
      if (mounted) setState(() => _erroEnvio = e.toString());
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _denunciar(Map<String, dynamic> m) async {
    final motivo = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: ClaCores.painel2,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const ListTile(title: Text('Denunciar mensagem', style: TextStyle(fontWeight: FontWeight.w800))),
          for (final (k, t) in const [('golpe', 'Golpe, spam ou divulgação'), ('nome', 'Ofensa'), ('outro', 'Outro motivo')]) ListTile(title: Text(t), onTap: () => Navigator.pop(c, k)),
        ]),
      ),
    );
    if (motivo == null || !mounted) return;
    try {
      final r = await widget.api.post('/mensagens/${m['id']}/denunciar', {'motivo': motivo, 'texto': motivo == 'outro' ? 'Mensagem imprópria' : ''});
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${r['msg'] ?? 'Denúncia enviada.'}')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ClaTela(
        titulo: widget.nome,
        child: Column(children: [
          Expanded(
            child: ClaEstado(
              carregando: _carregando,
              erro: _erro,
              aoTentar: _carregar,
              vazio: _itens.isEmpty && !_carregando && _erro == null ? 'Nenhuma mensagem ainda. Diga olá!' : null,
              child: ListView.builder(
                reverse: true,
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                itemCount: _itens.length,
                itemBuilder: (c, i) {
                  final m = _itens[_itens.length - 1 - i];
                  final meu = m['meu'] == true;
                  return Align(
                    alignment: meu ? Alignment.centerRight : Alignment.centerLeft,
                    child: GestureDetector(
                      onLongPress: meu ? null : () => _denunciar(m),
                      child: Container(
                        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .75),
                        margin: const EdgeInsets.symmetric(vertical: 3),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(color: meu ? const Color(0xFF3A2A7A) : ClaCores.painel2, borderRadius: BorderRadius.circular(14), border: Border.all(color: meu ? ClaCores.roxo : ClaCores.borda)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text('${m['texto']}'),
                          const SizedBox(height: 2),
                          Text(quandoBr(m['em']), style: const TextStyle(color: ClaCores.texto2, fontSize: 10)),
                        ]),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          if (_erroEnvio != null)
            Container(width: double.infinity, color: const Color(0xFF3A1620), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), child: Text(_erroEnvio!, style: const TextStyle(color: ClaCores.vermelho))),
          Container(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
            decoration: const BoxDecoration(color: ClaCores.painel, border: Border(top: BorderSide(color: ClaCores.borda))),
            child: Row(children: [
              Expanded(child: TextField(controller: _texto, maxLength: 1000, minLines: 1, maxLines: 3, decoration: const InputDecoration(hintText: 'Mensagem', counterText: '', isDense: true))),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Enviar',
                onPressed: _enviando ? null : _enviar,
                style: IconButton.styleFrom(backgroundColor: ClaCores.ouro, foregroundColor: const Color(0xFF241A00)),
                icon: const Icon(Icons.send_rounded),
              ),
            ]),
          ),
        ]),
      );
}

/// Escrever: para um amigo; o líder também pode mandar aviso para "Todo o clã". Com `paraCla`, o destino já vem fixo no clã.
class EscreverTela extends StatefulWidget {
  const EscreverTela({super.key, required this.api, this.paraCla});
  final Api api;
  final String? paraCla;

  @override
  State<EscreverTela> createState() => _EscreverTelaState();
}

class _EscreverTelaState extends State<EscreverTela> {
  static const _cla = '__cla__';
  final _texto = TextEditingController();
  List<Map<String, dynamic>> _amigos = [];
  String? _clanLider, _para, _erro, _chave;
  bool _carregando = true, _enviando = false;

  @override
  void initState() {
    super.initState();
    if (widget.paraCla != null) {
      _clanLider = widget.paraCla;
      _para = _cla;
      _carregando = false;
    } else {
      _carregar();
    }
  }

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    List<Map<String, dynamic>> amigos = [];
    String? clan;
    try {
      final s = await widget.api.get('/social');
      amigos = ((s['amigos'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (_) {}
    try {
      final m = await widget.api.get('/clas/meu');
      final c = m['cla'] as Map?;
      if (c != null && c['meu_cargo'] == 'lider') clan = '${c['id']}';
    } catch (_) {}
    if (mounted) setState(() {
      _amigos = amigos;
      _clanLider = clan;
      _carregando = false;
    });
  }

  Future<void> _enviar() async {
    final t = _texto.text.trim();
    if (_para == null) {
      setState(() => _erro = 'Escolha para quem mandar.');
      return;
    }
    if (t.isEmpty || _enviando) return;
    _chave ??= chaveOp();
    setState(() {
      _enviando = true;
      _erro = null;
    });
    try {
      if (_para == _cla) {
        await widget.api.post('/clas/$_clanLider/aviso', {'texto': t, 'chave': _chave});
      } else {
        await widget.api.post('/mensagens/enviar', {'para': _para, 'texto': t, 'chave': _chave});
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_para == _cla ? 'Aviso enviado para o clã.' : 'Mensagem enviada.')));
      Navigator.of(context).maybePop();
    } catch (e) {
      if (mounted) setState(() => _erro = e.toString());
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Widget _opcao(String id, String rotulo, IconData icone) => ChoiceChip(
        label: Text(rotulo),
        avatar: Icon(icone, size: 18),
        selected: _para == id,
        selectedColor: ClaCores.roxo,
        onSelected: (_) => setState(() {
          _para = id;
          _chave = null;     // destino novo = intenção nova
        }),
      );

  @override
  Widget build(BuildContext context) => ClaTela(
        titulo: widget.paraCla != null ? 'Aviso para o clã' : 'Escrever',
        child: ClaEstado(
          carregando: _carregando,
          child: ListView(padding: const EdgeInsets.all(14), children: [
            if (widget.paraCla != null)
              const Text('Para: Todo o clã', style: TextStyle(fontWeight: FontWeight.w800, color: ClaCores.ouroClaro))
            else ...[
              const ClaTitulo('Para'),
              if (_amigos.isEmpty && _clanLider == null)
                const Text('Você ainda não tem amigos para conversar. Adicione amigos no Social.', style: TextStyle(color: ClaCores.texto2)),
              Wrap(spacing: 8, runSpacing: 8, children: [
                if (_clanLider != null) _opcao(_cla, 'Todo o clã', Icons.shield_rounded),
                for (final a in _amigos) _opcao('${a['h']}', '${a['nome'] ?? a['usuario'] ?? 'Amigo'}', Icons.person_rounded),
              ]),
            ],
            const SizedBox(height: 14),
            TextField(controller: _texto, maxLength: 1000, minLines: 3, maxLines: 8, decoration: const InputDecoration(hintText: 'Escreva a mensagem', border: OutlineInputBorder())),
            if (_erro != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_erro!, style: const TextStyle(color: ClaCores.vermelho))),
            const SizedBox(height: 10),
            ClaBotao('Enviar', ocupado: _enviando, aoPressionar: _enviar),
          ]),
        ),
      );
}
