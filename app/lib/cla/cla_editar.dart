import 'package:flutter/material.dart' hide Text;

import '../idioma/pecas.dart';

import '../perfil_pecas.dart' show rubik;
import 'cla_api.dart';
import 'cla_casa.dart';
import 'cla_criar.dart';
import 'cla_tema.dart';

/// Edição do clã (só o líder): busca o clã como ele está e abre a tela de criar já preenchida.
class ClaEditar extends StatefulWidget {
  const ClaEditar({super.key, required this.api, required this.clanId});
  final ClaApi api;
  final String clanId;
  @override
  State<ClaEditar> createState() => _ClaEditarState();
}

class _ClaEditarState extends State<ClaEditar> {
  Map<String, dynamic>? _cla;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    if (_erro != null) setState(() => _erro = null);
    try {
      final d = await widget.api.detalhe(widget.clanId, forcar: true);
      if (mounted) setState(() => _cla = d);
    } catch (e) {
      if (mounted) setState(() => _erro = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _cla;
    if (c != null && c['meu_cargo'] == 'lider') return ClaCriar(cla: widget.api, atual: {...c, 'id': widget.clanId});
    return ClaTema(
      child: Scaffold(
        backgroundColor: claNoite,
        body: Column(children: [
          TopoCla(u: escalaCla(MediaQuery.sizeOf(context).width), titulo: 'EDITAR CLÃ'),
          Expanded(
            child: c == null
                ? ClaEstado(carregando: _erro == null, erro: _erro, aoTentar: _carregar)
                : Center(child: Text('Só o líder pode editar o clã.', style: rubik(16, cor: const Color(0xFF9AACBB)))),
          ),
        ]),
      ),
    );
  }
}
