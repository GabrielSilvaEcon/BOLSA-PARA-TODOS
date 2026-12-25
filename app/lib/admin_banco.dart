import 'package:flutter/material.dart' hide Text;

import 'idioma/pecas.dart';
import 'package:flutter/services.dart';

import 'admin_pergunta.dart';
import 'api.dart';

const _cartao = Color(0xFF14295E);
const _lilas = Color(0xFFD4E2F7);
const _verde = Color(0xFF26D07C);
const _vermelho = Color(0xFFFF5A7A);
const _ouro = Color(0xFFF2B84B);
const _azul = Color(0xFF4F9BFF);

/// Situação de cada pergunta (mesmos nomes do servidor, aprender_banco_admin.py).
const _estados = <String, ({String rotulo, Color cor, IconData icone})>{
  'ok': (rotulo: 'Conferida', cor: _verde, icone: Icons.verified_rounded),
  'vencida': (rotulo: 'Vencida', cor: _ouro, icone: Icons.schedule_rounded),
  'sem_data': (rotulo: 'Sem data', cor: _ouro, icone: Icons.event_busy_rounded),
  'sem_fonte': (rotulo: 'Sem fonte', cor: _vermelho, icone: Icons.help_outline_rounded),
  'fonte_quebrada': (rotulo: 'Fonte quebrada', cor: _vermelho, icone: Icons.link_off_rounded),
};

/// Painel do banco de perguntas do Aprender (só leitura, só para administradores): o que está conferido, o que não tem fonte e o que venceu.
class BancoPerguntasTela extends StatefulWidget {
  const BancoPerguntasTela({super.key, required this.api});
  final Api api;

  @override
  State<BancoPerguntasTela> createState() => _BancoPerguntasTelaState();
}

class _BancoPerguntasTelaState extends State<BancoPerguntasTela> {
  Map<String, dynamic>? _d;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.api.get('/admin/aprender/banco');
      if (mounted) {
        setState(() {
          _d = r;
          _erro = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _erro = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Banco de perguntas', style: TextStyle(fontWeight: FontWeight.w900)), backgroundColor: Colors.transparent, foregroundColor: Colors.white),
      body: d == null
          ? Center(
              child: _erro != null
                  ? Column(mainAxisSize: MainAxisSize.min, children: [
                      Padding(padding: const EdgeInsets.all(16), child: Text(_erro!, style: const TextStyle(color: Colors.white), textAlign: TextAlign.center)),
                      OutlinedButton(onPressed: _carregar, child: const Text('Tentar de novo')),
                    ])
                  : const CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
              _Geral(geral: (d['geral'] as Map).cast<String, dynamic>(), validade: (d['validade_dias'] as num?)?.toInt() ?? 180),
              const SizedBox(height: 14),
              const Text('Áreas', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17)),
              const SizedBox(height: 8),
              for (final a in (d['areas'] as List).whereType<Map>()) _LinhaArea(area: a.cast<String, dynamic>(), api: widget.api),
            ]),
    );
  }
}

class _Geral extends StatelessWidget {
  const _Geral({required this.geral, required this.validade});
  final Map<String, dynamic> geral;
  final int validade;

  @override
  Widget build(BuildContext context) {
    final total = (geral['total'] as num?)?.toInt() ?? 0;
    final ok = (geral['ok'] as num?)?.toInt() ?? 0;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: _cartao, borderRadius: BorderRadius.circular(18), border: Border.all(color: _azul.withValues(alpha: 0.5), width: 1.4)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('$total perguntas', style: const TextStyle(fontFamily: 'Baloo2', color: Colors.white, fontWeight: FontWeight.w900, fontSize: 22)),
        const SizedBox(height: 2),
        Text('$ok com fonte conferida nos últimos $validade dias', style: const TextStyle(color: _lilas)),
        const SizedBox(height: 10),
        ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: total == 0 ? 0 : ok / total, minHeight: 10, backgroundColor: Colors.white12, color: _verde)),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in _estados.entries) _Contagem(rotulo: e.value.rotulo, valor: (geral[e.key] as num?)?.toInt() ?? 0, cor: e.value.cor),
        ]),
      ]),
    );
  }
}

class _Contagem extends StatelessWidget {
  const _Contagem({required this.rotulo, required this.valor, required this.cor});
  final String rotulo;
  final int valor;
  final Color cor;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: cor.withValues(alpha: valor == 0 ? 0.08 : 0.2), borderRadius: BorderRadius.circular(10)),
        child: Text('$rotulo · $valor', style: TextStyle(color: valor == 0 ? _lilas : Colors.white, fontWeight: FontWeight.w800, fontSize: 12.5)),
      );
}

class _LinhaArea extends StatelessWidget {
  const _LinhaArea({required this.area, required this.api});
  final Map<String, dynamic> area;
  final Api api;

  @override
  Widget build(BuildContext context) {
    final c = (area['contagem'] as Map).cast<String, dynamic>();
    final total = (c['total'] as num?)?.toInt() ?? 0;
    final ok = (c['ok'] as num?)?.toInt() ?? 0;
    final pendentes = total - ok;
    return Card(
      color: _cartao,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AreaBancoTela(api: api, areaId: '${area['id']}', titulo: '${area['titulo']}'))),
        leading: Text('${area['icone'] ?? ''}', style: const TextStyle(fontFamily: 'Baloo2', fontSize: 26)),
        title: Text('${area['titulo']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
        subtitle: Text('$total perguntas · $ok conferidas${pendentes > 0 ? ' · $pendentes a rever' : ''}', style: TextStyle(color: pendentes > 0 ? _ouro : _verde, fontWeight: FontWeight.w700)),
        trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white70),
      ),
    );
  }
}

/// Uma área: trilhas → lições → perguntas, com fonte, data da conferência e situação. Filtro por situação.
class AreaBancoTela extends StatefulWidget {
  const AreaBancoTela({super.key, required this.api, required this.areaId, required this.titulo});
  final Api api;
  final String areaId, titulo;

  @override
  State<AreaBancoTela> createState() => _AreaBancoTelaState();
}

class _AreaBancoTelaState extends State<AreaBancoTela> {
  Map<String, dynamic>? _d;
  String? _erro;
  String _filtro = 'todas';

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.api.get('/admin/aprender/banco/${widget.areaId}');
      if (mounted) {
        setState(() {
          _d = r;
          _erro = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _erro = '$e');
    }
  }

  List<Map<String, dynamic>> _perguntas(Map<String, dynamic> licao) {
    final todas = (licao['perguntas'] as List).whereType<Map>().map((p) => p.cast<String, dynamic>()).toList();
    return _filtro == 'todas' ? todas : todas.where((p) => p['estado'] == _filtro).toList();
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(widget.titulo, style: const TextStyle(fontWeight: FontWeight.w900)), backgroundColor: Colors.transparent, foregroundColor: Colors.white),
      body: d == null
          ? Center(
              child: _erro != null
                  ? Column(mainAxisSize: MainAxisSize.min, children: [
                      Padding(padding: const EdgeInsets.all(16), child: Text(_erro!, style: const TextStyle(color: Colors.white), textAlign: TextAlign.center)),
                      OutlinedButton(onPressed: _carregar, child: const Text('Tentar de novo')),
                    ])
                  : const CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final f in const ['todas', 'sem_fonte', 'vencida', 'sem_data', 'fonte_quebrada', 'ok'])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(f == 'todas' ? 'Todas' : _estados[f]!.rotulo),
                        selected: _filtro == f,
                        onSelected: (_) => setState(() => _filtro = f),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 10),
              for (final t in (d['trilhas'] as List).whereType<Map>()) _bloco(t.cast<String, dynamic>()),
            ]),
    );
  }

  Widget _bloco(Map<String, dynamic> trilha) {
    final licoes = (trilha['licoes'] as List).whereType<Map>().map((l) => l.cast<String, dynamic>()).where((l) => _perguntas(l).isNotEmpty).toList();
    if (licoes.isEmpty) return const SizedBox.shrink();
    final c = (trilha['contagem'] as Map).cast<String, dynamic>();
    return Card(
      color: _cartao,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: _filtro != 'todas',
          iconColor: Colors.white,
          collapsedIconColor: Colors.white70,
          title: Text('${trilha['titulo']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
          subtitle: Text('${c['total']} perguntas · ${c['ok']} conferidas', style: const TextStyle(color: _lilas, fontSize: 12.5)),
          children: [for (final l in licoes) _licao(l)],
        ),
      ),
    );
  }

  Widget _licao(Map<String, dynamic> licao) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${licao['titulo']}', style: const TextStyle(color: _ouro, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          for (final p in _perguntas(licao)) _Pergunta(p: p, api: widget.api, aoMudar: _carregar),
        ]),
      );
}

class _Pergunta extends StatelessWidget {
  const _Pergunta({required this.p, required this.api, required this.aoMudar});
  final Map<String, dynamic> p;
  final Api api;
  final Future<void> Function() aoMudar;

  @override
  Widget build(BuildContext context) {
    final e = _estados['${p['estado']}'] ?? _estados['sem_fonte']!;
    final fontes = (p['fontes'] as List).whereType<Map>().toList();
    final validado = '${p['validado'] ?? ''}';
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final mudou = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => EditarPerguntaTela(api: api, perguntaId: '${p['id']}')));
        if (mudou == true) await aoMudar();
      },
      child: Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(12), border: Border(left: BorderSide(color: e.cor, width: 4))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${p['pergunta']}', style: const TextStyle(color: Colors.white, height: 1.25)),
        const SizedBox(height: 6),
        Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 4, children: [
          Icon(e.icone, color: e.cor, size: 16),
          Text(e.rotulo, style: TextStyle(color: e.cor, fontWeight: FontWeight.w800, fontSize: 12.5)),
          if (validado.isNotEmpty) Text('· conferida em ${_data(validado)}', style: const TextStyle(color: _lilas, fontSize: 12.5)),
          if (p['editada'] == true) const Text('· ajustada', style: TextStyle(color: _ouro, fontWeight: FontWeight.w800, fontSize: 12.5)),
        ]),
        for (final f in fontes)
          InkWell(
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: '${f['url']}'));
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Link da fonte copiado.')));
            },
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('${f['titulo']}${f['existe'] == false ? ' (fonte não cadastrada)' : ''}', style: TextStyle(color: f['existe'] == false ? _vermelho : _azul, fontSize: 12.5, decoration: TextDecoration.underline)),
            ),
          ),
      ]),
    ));
  }

  static String _data(String iso) {
    final p = iso.split('-');
    return p.length == 3 ? '${p[2]}/${p[1]}/${p[0]}' : iso;
  }
}
