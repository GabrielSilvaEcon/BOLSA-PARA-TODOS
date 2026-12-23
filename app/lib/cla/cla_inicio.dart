import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import 'cla_api.dart';
import 'cla_aviso.dart';
import 'cla_busca.dart';
import 'cla_casa.dart';
import 'cla_editar.dart';
import 'cla_guerra_viva.dart';
import 'cla_membros.dart';
import 'cla_moderacao.dart';
import 'cla_recrutar.dart';
import 'cla_social.dart';
import 'cla_tema.dart';

export 'cla_arte.dart' show BrasaoClan, brasoes;
export 'cla_busca.dart';
export 'cla_membros.dart';

/// "1.234,56" ou "1234.5" → centavos (só para ENVIAR ao servidor; quem valida limites é o servidor).
int? paraCentavos(String t) {
  var s = t.trim().replaceAll('T\$', '').replaceAll(' ', '');
  if (s.isEmpty) return null;
  if (s.contains(',')) {
    s = s.replaceAll('.', '').replaceAll(',', '.');
  }
  final v = double.tryParse(s);
  if (v == null || v <= 0) return null;
  return (v * 100).round();
}

Future<int?> pedirValor(BuildContext context, {required String titulo, String? dica, int? sugestao, String confirmar = 'Confirmar'}) {
  final c = TextEditingController(text: sugestao == null ? '' : (sugestao / 100).toStringAsFixed(2).replaceAll('.', ','));
  return showDialog<int>(
    context: context,
    builder: (ctx) => ClaTema(
      child: AlertDialog(
        backgroundColor: ClaCores.painel,
        title: Text(titulo),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          if (dica != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(dica, style: const TextStyle(color: ClaCores.texto2))),
          TextField(controller: c, autofocus: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(prefixText: 'T\$ ', labelText: 'Valor')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              final v = paraCentavos(c.text);
              if (v == null) return;
              Navigator.pop(ctx, v);
            },
            child: Text(confirmar),
          ),
        ],
      ),
    ),
  );
}

/// 1. Página inicial dos clãs.
class ClaInicio extends StatefulWidget {
  const ClaInicio({super.key, required this.api, ClaApi? cla}) : _cla = cla;
  final Api api;
  final ClaApi? _cla;
  @override
  State<ClaInicio> createState() => _ClaInicioState();
}

class _ClaInicioState extends State<ClaInicio> {
  late final ClaApi _c = widget._cla ?? ClaApi(widget.api);
  Map<String, dynamic>? _d;
  int _aba = 0; // 0 bate-papo, 1 guerra, 2 membros
  bool _aoVivo = false;
  bool _carregando = true;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar({bool forcar = false}) async {
    try {
      final r = await _c.meu(forcar: forcar);
      var aoVivo = false;
      final cla = r['cla'] as Map?;
      if (cla != null) {
        final id = cla['id'] as String;
        try {
          aoVivo = (await _c.guerraViva(id))['guerra']?['estado'] == 'ao_vivo';
        } catch (_) {}      // a etiqueta AO VIVO é enfeite: a aba abre a guerra mesmo assim
      }
      if (mounted) setState(() {
        _d = r;
        _aoVivo = aoVivo;
        if (cla == null) _aba = 0;
        _carregando = false;
        _erro = null;
      });
    } catch (e) {
      if (mounted) setState(() {
        _carregando = false;
        if (_d == null) _erro = e.toString(); // numa recarga que falhou, fica o que já estava na tela
      });
    }
  }

  Future<void> _abrir(Widget t) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => t));
    if (mounted) _carregar(forcar: true);
  }

  @override
  Widget build(BuildContext context) {
    final cla = _d?['cla'] as Map<String, dynamic>?;
    if (!_carregando && _erro == null) {
      if (cla != null) return _casa(cla);
      return ClaBusca(api: widget.api, cla: _c, convites: ((_d?['convites'] as List?) ?? const []).cast<Map<String, dynamic>>(), aoMudar: () => _carregar(forcar: true));
    }
    return ClaTema(
      child: Scaffold(
        backgroundColor: claNoite,
        body: Column(children: [
          TopoCla(u: escalaCla(MediaQuery.sizeOf(context).width), titulo: 'CLÃS'),
          Expanded(
            child: ClaEstado(
              carregando: _carregando,
              erro: _erro,
              aoTentar: () {
                setState(() {
                  _carregando = true;
                  _erro = null;
                });
                _carregar(forcar: true);
              },
            ),
          ),
        ]),
      ),
    );
  }

  void _irPara(int i) {
    if (i == 2 && _aba != 2) _carregar(forcar: true); // quem está online e os cargos, como estão agora
    setState(() => _aba = i);
  }

  Widget _menu(Map<String, dynamic> cla, double u) {
    final id = cla['id'] as String, cargo = cla['meu_cargo'] as String?;
    final gerencia = cargo == 'lider' || cargo == 'oficial';
    PopupMenuItem<String> item(String v, IconData ic, String t) => PopupMenuItem(value: v, child: ListTile(leading: Icon(ic, color: ClaCores.ouro), title: Text(t)));
    return PopupMenuButton<String>(
      tooltip: 'Gestão do clã',
      color: const Color(0xFF1B3A5A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFB08B4E), width: 1.5)),
      padding: EdgeInsets.zero,
      onSelected: (v) => switch (v) {
        'cargos' => showDialog<void>(context: context, builder: (_) => const CargosCla()),
        'recrutar' => _abrir(ClaRecrutar(api: _c, cla: cla)),
        'moderacao' => _abrir(ClaModeracao(api: _c, clanId: id)),
        'editar' => _abrir(ClaEditar(api: _c, clanId: id)),
        _ => _abrir(ClaAviso(api: widget.api, cla: cla)),   // aviso: só o líder (chega nas Mensagens de cada membro)
      },
      itemBuilder: (_) => [
        item('cargos', Icons.military_tech_outlined, 'Cargos do clã'),
        if (podeConvidar(cargo)) item('recrutar', Icons.person_add_alt_1_outlined, 'Recrutar'),
        if (gerencia) item('moderacao', Icons.shield_outlined, 'Moderação'),
        if (cargo == 'lider') item('editar', Icons.edit_outlined, 'Editar clã'),
        if (cargo == 'lider') item('aviso', Icons.campaign_outlined, 'Aviso para o clã'),
      ],
      child: RedondoCla(u: u, icone: Icons.settings_rounded, tam: 72),
    );
  }

  Map<String, Map> _pessoas(Map cla) => {for (final m in ((cla['membros_lista'] as List?) ?? const []).whereType<Map>()) '${m['email']}': m};
  Map<String, String> _porEmail(Map cla, String campo) => {for (final m in ((cla['membros_lista'] as List?) ?? const []).whereType<Map>()) '${m['email']}': '${m[campo] ?? ''}'};

  /// MEU CLÃ: o salão com o brasão em cima, as três abas e, quase na tela toda, o bate-papo (ou a guerra, ou os membros).
  Widget _casa(Map<String, dynamic> cla) {
    final id = cla['id'] as String, cargo = cla['meu_cargo'] as String?, eu = _d?['eu'] as String? ?? '';
    final tela = MediaQuery.sizeOf(context), u = escalaCla(tela.width);
    final baixo = MediaQuery.viewInsetsOf(context).bottom > 0 || tela.height < 540;
    return ClaTema(
      child: Scaffold(
        backgroundColor: claNoite,
        body: Column(children: [
          TopoCla(u: u, titulo: 'MEU CLÃ', direita: _menu(cla, u)),
          SalaoCla(
            u: u,
            cla: cla,
            baixo: baixo,
            faixa: _aba != 0,
            abas: AbasCla(u: u, atual: _aba, membros: ((cla['membros'] as num?) ?? 0).toInt(), aoVivo: _aoVivo, aoTocar: _irPara),
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: Stack(children: [
                // o bate-papo continua montado nas outras abas: o texto que estava sendo escrito não se perde
                Offstage(
                  offstage: _aba != 0,
                  child: TickerMode(
                    enabled: _aba == 0,
                    child: ClaChat(
                      key: ValueKey('chat_$id'),
                      api: _c,
                      clanId: id,
                      eu: eu,
                      nomes: _porEmail(cla, 'nome'),
                      pessoas: _pessoas(cla),
                      cargos: _porEmail(cla, 'cargo'),
                      moderador: cargo == 'lider' || cargo == 'oficial',
                      ativo: _aba == 0,
                      embutido: true,
                      trocas: true,
                    ),
                  ),
                ),
                if (_aba == 1) ClaGuerraViva(api: _c, clanId: id, eu: eu, pessoas: _pessoas(cla), aoMudar: (v) => v == _aoVivo || !mounted ? null : setState(() => _aoVivo = v)),
                if (_aba == 2) ClaMembros(api: _c, cla: cla, eu: eu, aoMudar: () => _carregar(forcar: true)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Mensagens privadas: escolhe um membro e abre a conversa (o chat privado é o mesmo componente, com o par).
class ClaPrivadas extends StatelessWidget {
  const ClaPrivadas({super.key, required this.api, required this.clanId, required this.eu, required this.membros});
  final ClaApi api;
  final String clanId;
  final String eu;
  final List<Map<String, dynamic>> membros;

  @override
  Widget build(BuildContext context) {
    final outros = membros.where((m) => m['email'] != eu).toList();
    return ClaTela(
      titulo: 'Mensagens privadas',
      child: outros.isEmpty
          ? const ClaEstado(vazio: 'Você é o único membro por enquanto.')
          : ListView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: outros.length,
              itemBuilder: (c, i) {
                final m = outros[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ClaPainel(
                    aoTocar: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ClaChat(api: api, clanId: clanId, eu: eu, com: m['email'] as String, titulo: m['nome'] as String))),
                    child: Row(children: [
                      Container(width: 10, height: 10, decoration: BoxDecoration(shape: BoxShape.circle, color: m['online'] == true ? ClaCores.verde : ClaCores.borda)),
                      const SizedBox(width: 10),
                      Expanded(child: Text(m['nome'] as String, style: const TextStyle(fontWeight: FontWeight.w700))),
                      const Icon(Icons.chevron_right, color: ClaCores.texto2),
                    ]),
                  ),
                );
              },
            ),
    );
  }
}
