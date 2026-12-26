import 'package:flutter/material.dart' hide Text;

import 'idioma/pecas.dart';

import 'api.dart';

const _cartao = Color(0xFF16368D);
const _lilas = Color(0xFFD4E2F7);
const _verde = Color(0xFF26D07C);
const _vermelho = Color(0xFFFF5A7A);
const _ouro = Color(0xFFF7B334);

/// Ajuste de UMA pergunta do Aprender (só administradores): texto, explicação, fontes e data de conferência.
/// Alternativas e resposta certa aparecem só para leitura: nunca mudam por aqui. Salvar vale na hora para quem estuda.
class EditarPerguntaTela extends StatefulWidget {
  const EditarPerguntaTela({super.key, required this.api, required this.perguntaId});
  final Api api;
  final String perguntaId;

  @override
  State<EditarPerguntaTela> createState() => _EditarPerguntaTelaState();
}

class _EditarPerguntaTelaState extends State<EditarPerguntaTela> {
  final _pergunta = TextEditingController();
  final _explicacao = TextEditingController();
  final _data = TextEditingController();
  Map<String, dynamic>? _d;
  List<Map<String, dynamic>> _catalogo = [];
  List<String> _fontes = [];
  String? _erro;
  String? _aviso;
  bool _salvando = false;
  bool _mudou = false;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _pergunta.dispose();
    _explicacao.dispose();
    _data.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    try {
      final d = await widget.api.get('/admin/aprender/pergunta/${widget.perguntaId}');
      final c = await widget.api.get('/admin/aprender/fontes');
      if (!mounted) return;
      _preencher(d);
      setState(() {
        _catalogo = (c['fontes'] as List).whereType<Map>().map((f) => f.cast<String, dynamic>()).toList();
        _erro = null;
      });
    } catch (e) {
      if (mounted) setState(() => _erro = '$e');
    }
  }

  void _preencher(Map<String, dynamic> d) {
    final a = (d['atual'] as Map).cast<String, dynamic>();
    _d = d;
    _pergunta.text = '${a['pergunta'] ?? ''}';
    _explicacao.text = '${a['explicacao'] ?? ''}';
    _data.text = '${a['validado'] ?? ''}';
    _fontes = (a['fonte'] as List? ?? const []).map((x) => '$x').toList();
  }

  String _tituloFonte(String chave) {
    final f = _catalogo.where((x) => x['chave'] == chave);
    return f.isEmpty ? chave : '${f.first['titulo']}';
  }

  Future<void> _salvar() async {
    setState(() {
      _salvando = true;
      _aviso = null;
    });
    try {
      final r = await widget.api.put('/admin/aprender/pergunta/${widget.perguntaId}', {
        'pergunta': _pergunta.text,
        'explicacao': _explicacao.text,
        'fonte': _fontes,
        'validado': _data.text.trim(),
      });
      if (!mounted) return;
      _mudou = true;
      setState(() {
        _preencher(r);
        _aviso = 'Salvo. Já vale para quem estuda.';
      });
    } catch (e) {
      if (mounted) setState(() => _aviso = '$e');
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  Future<void> _voltarAoOriginal() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Voltar ao original?'),
        content: const Text('Os ajustes desta pergunta serão descartados e ela volta ao conteúdo original.'),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Voltar ao original'))],
      ),
    );
    if (ok != true) return;
    try {
      final r = await widget.api.delete('/admin/aprender/pergunta/${widget.perguntaId}');
      if (!mounted) return;
      _mudou = true;
      setState(() {
        _preencher(r);
        _aviso = 'Pergunta de volta ao original.';
      });
    } catch (e) {
      if (mounted) setState(() => _aviso = '$e');
    }
  }

  Future<void> _escolherFonte() async {
    final nova = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cartao,
      builder: (c) => _SeletorFonte(api: widget.api, catalogo: _catalogo, jaTem: _fontes),
    );
    if (nova == null || !mounted) return;
    if (!_catalogo.any((f) => f['chave'] == nova)) {
      try {
        final c = await widget.api.get('/admin/aprender/fontes');
        _catalogo = (c['fontes'] as List).whereType<Map>().map((f) => f.cast<String, dynamic>()).toList();
      } catch (_) {}
    }
    setState(() {
      if (!_fontes.contains(nova)) _fontes.add(nova);
    });
  }

  void _hoje() {
    final n = DateTime.now();
    _data.text = '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _mudou);
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Ajustar pergunta', style: TextStyle(fontWeight: FontWeight.w900)), backgroundColor: Colors.transparent, foregroundColor: Colors.white),
        body: d == null
            ? Center(
                child: _erro != null
                    ? Column(mainAxisSize: MainAxisSize.min, children: [
                        Padding(padding: const EdgeInsets.all(16), child: Text(_erro!, style: const TextStyle(color: Colors.white), textAlign: TextAlign.center)),
                        OutlinedButton(onPressed: _carregar, child: const Text('Tentar de novo')),
                      ])
                    : const CircularProgressIndicator())
            : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
                if (d['editada'] == true)
                  const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('Esta pergunta já foi ajustada pela administração.', style: TextStyle(color: _ouro, fontWeight: FontWeight.w800))),
                _campo('Pergunta', _pergunta, linhas: 3),
                _campo('Explicação (aparece depois de responder)', _explicacao, linhas: 4),
                const SizedBox(height: 4),
                const Text('Fontes', style: TextStyle(color: _lilas, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final f in _fontes) InputChip(label: Text(_tituloFonte(f), overflow: TextOverflow.ellipsis), onDeleted: () => setState(() => _fontes.remove(f))),
                  ActionChip(avatar: const Icon(Icons.add_rounded, size: 18), label: const Text('Adicionar fonte'), onPressed: _escolherFonte),
                ]),
                const SizedBox(height: 12),
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Expanded(child: _campo('Conferida em (AAAA-MM-DD)', _data)),
                  Padding(padding: const EdgeInsets.only(left: 8, bottom: 12), child: OutlinedButton(onPressed: _hoje, child: const Text('Hoje'))),
                ]),
                const Text('Alternativas e resposta certa não mudam por aqui (só leitura):', style: TextStyle(color: _lilas, fontSize: 12.5)),
                const SizedBox(height: 4),
                for (final a in (d['alternativas'] as List).map((x) => '$x'))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text('${a == '${d['certa']}' ? '✔ ' : '• '}$a', style: TextStyle(color: a == '${d['certa']}' ? _verde : Colors.white70, fontSize: 13)),
                  ),
                const SizedBox(height: 14),
                if (_aviso != null)
                  Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_aviso!, style: TextStyle(color: _aviso!.startsWith('Salvo') || _aviso!.startsWith('Pergunta de volta') ? _verde : _vermelho, fontWeight: FontWeight.w800))),
                Row(children: [
                  Expanded(child: FilledButton(onPressed: _salvando ? null : _salvar, child: Text(_salvando ? 'Salvando…' : 'Salvar'))),
                  if (d['editada'] == true) ...[const SizedBox(width: 8), OutlinedButton(onPressed: _voltarAoOriginal, child: const Text('Voltar ao original'))],
                ]),
                if ((d['historico'] as List).isNotEmpty) ...[
                  const SizedBox(height: 18),
                  const Text('Versões anteriores', style: TextStyle(color: _lilas, fontWeight: FontWeight.w800)),
                  for (final h in (d['historico'] as List).whereType<Map>())
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text('${h['em']}\n${(h['antes'] as Map)['pergunta']}', style: const TextStyle(color: Colors.white54, fontSize: 12)),
                    ),
                ],
              ]),
      ),
    );
  }

  Widget _campo(String rotulo, TextEditingController c, {int linhas = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          minLines: linhas,
          maxLines: linhas + 2,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(labelText: rotulo, labelStyle: const TextStyle(color: _lilas), filled: true, fillColor: Colors.white.withValues(alpha: 0.06), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
        ),
      );
}

/// Escolhe uma fonte do catálogo (com busca) ou cadastra uma nova (título + link https). Devolve a chave escolhida.
class _SeletorFonte extends StatefulWidget {
  const _SeletorFonte({required this.api, required this.catalogo, required this.jaTem});
  final Api api;
  final List<Map<String, dynamic>> catalogo;
  final List<String> jaTem;

  @override
  State<_SeletorFonte> createState() => _SeletorFonteState();
}

class _SeletorFonteState extends State<_SeletorFonte> {
  String _busca = '';
  bool _nova = false;
  final _chave = TextEditingController();
  final _titulo = TextEditingController();
  final _url = TextEditingController();
  String? _erro;

  @override
  void dispose() {
    _chave.dispose();
    _titulo.dispose();
    _url.dispose();
    super.dispose();
  }

  Future<void> _cadastrar() async {
    try {
      final r = await widget.api.post('/admin/aprender/fonte', {'chave': _chave.text.trim(), 'titulo': _titulo.text.trim(), 'url': _url.text.trim()});
      if (mounted) Navigator.pop(context, '${r['chave']}');
    } catch (e) {
      if (mounted) setState(() => _erro = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = _busca.toLowerCase();
    final lista = widget.catalogo.where((f) => !widget.jaTem.contains(f['chave']) && ('${f['titulo']}'.toLowerCase().contains(b) || '${f['chave']}'.contains(b))).take(60).toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.75,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: _nova
              ? ListView(children: [
                  const Text('Cadastrar fonte nova', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
                  const SizedBox(height: 10),
                  _t('Chave (letras minúsculas, números e _)', _chave),
                  _t('Título', _titulo),
                  _t('Link (https://…)', _url),
                  if (_erro != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_erro!, style: const TextStyle(color: _vermelho))),
                  Row(children: [
                    TextButton(onPressed: () => setState(() => _nova = false), child: const Text('Voltar')),
                    const Spacer(),
                    FilledButton(onPressed: _cadastrar, child: const Text('Cadastrar e usar')),
                  ]),
                ])
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  TextField(
                    autofocus: false,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(hintText: 'Buscar fonte', hintStyle: TextStyle(color: Colors.white54), prefixIcon: Icon(Icons.search_rounded, color: Colors.white54)),
                    onChanged: (v) => setState(() => _busca = v),
                  ),
                  TextButton.icon(onPressed: () => setState(() => _nova = true), icon: const Icon(Icons.add_link_rounded), label: const Text('Cadastrar fonte nova')),
                  Expanded(
                    child: ListView(children: [
                      for (final f in lista)
                        ListTile(
                          dense: true,
                          title: Text('${f['titulo']}', style: const TextStyle(color: Colors.white, fontSize: 13.5)),
                          subtitle: Text('${f['chave']}', style: const TextStyle(color: Colors.white38, fontSize: 11.5)),
                          onTap: () => Navigator.pop(context, '${f['chave']}'),
                        ),
                    ]),
                  ),
                ]),
        ),
      ),
    );
  }

  Widget _t(String rotulo, TextEditingController c) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(controller: c, style: const TextStyle(color: Colors.white), decoration: InputDecoration(labelText: rotulo, labelStyle: const TextStyle(color: _lilas), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))),
      );
}
