import 'package:flutter/material.dart';

import 'cla_api.dart';
import 'cla_inicio.dart' show BrasaoClan, brasoes;
import 'cla_tema.dart';

/// Edição do clã (só o líder). O app envia o que a pessoa mudou; o servidor valida permissão, textos, limites do depósito mínimo e unicidade — e a mensagem dele é mostrada como veio.
class ClaEditar extends StatefulWidget {
  const ClaEditar({super.key, required this.api, required this.clanId});
  final ClaApi api;
  final String clanId;
  @override
  State<ClaEditar> createState() => _ClaEditarState();
}

class _ClaEditarState extends State<ClaEditar> {
  final _lema = TextEditingController(), _desc = TextEditingController();
  String _brasao = 'escudo', _capa = 'noite';
  bool _publico = true, _aprov = false;
  bool _carregando = true, _salvando = false, _lider = false;
  String? _erro, _erroSalvar;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _lema.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    try {
      final d = await widget.api.detalhe(widget.clanId, forcar: true);
      if (!mounted) return;
      setState(() {
        _lider = d['meu_cargo'] == 'lider';
        _lema.text = d['lema'] as String? ?? '';
        _desc.text = d['descricao'] as String? ?? '';
        _brasao = (d['brasao'] as String?)?.isNotEmpty == true ? d['brasao'] as String : 'escudo';
        _capa = capasCla.containsKey(d['capa']) ? d['capa'] as String : 'noite';
        _publico = d['publico'] == 1 || d['publico'] == true;
        _aprov = ((d['regras'] as Map?)?['aprovacao_manual']) == true;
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

  Future<void> _salvar() async {
    setState(() {
      _salvando = true;
      _erroSalvar = null;
    });
    try {
      await widget.api.editar(widget.clanId, {
        'lema': _lema.text,
        'descricao': _desc.text,
        'brasao': _brasao,
        'capa': _capa,
        'publico': _publico,
        'aprovacao_manual': _aprov,
      });
      if (!mounted) return;
      aviso(context, 'Clã atualizado.');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() {
        _salvando = false;
        _erroSalvar = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) => ClaTela(
        titulo: 'Editar clã',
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
          child: !_lider
              ? const ClaEstado(vazio: 'Só o líder pode editar o clã.')
              : ListView(padding: const EdgeInsets.all(14), children: [
                  Container(height: 84, decoration: capaDecoracao(_capa), alignment: Alignment.center, child: BrasaoClan(brasao: _brasao, tamanho: 52)),
                  const ClaTitulo('Capa'),
                  Wrap(spacing: 10, children: [
                    for (final c in capasCla.keys)
                      GestureDetector(
                        key: ValueKey('capa_$c'),
                        onTap: () => setState(() => _capa = c),
                        child: Semantics(
                          label: 'Capa $c${_capa == c ? ', selecionada' : ''}',
                          button: true,
                          child: Container(width: 52, height: 34, decoration: capaDecoracao(c).copyWith(border: Border.all(color: _capa == c ? ClaCores.ouro : Colors.transparent, width: 2))),
                        ),
                      ),
                  ]),
                  const ClaTitulo('Brasão'),
                  Wrap(spacing: 10, children: [
                    for (final b in brasoes)
                      GestureDetector(
                        key: ValueKey('brasao_$b'),
                        onTap: () => setState(() => _brasao = b),
                        child: Semantics(label: 'Brasão $b${_brasao == b ? ', selecionado' : ''}', button: true, child: Opacity(opacity: _brasao == b ? 1 : .5, child: Container(padding: const EdgeInsets.all(4), decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: _brasao == b ? ClaCores.ouro : Colors.transparent, width: 2)), child: BrasaoClan(brasao: b, tamanho: 52)))),
                      ),
                  ]),
                  const SizedBox(height: 8),
                  TextField(controller: _lema, maxLength: 60, decoration: const InputDecoration(labelText: 'Lema')),
                  TextField(controller: _desc, maxLength: 300, maxLines: 3, decoration: const InputDecoration(labelText: 'Descrição')),
                  const ClaTitulo('Recrutamento'),
                  SwitchListTile(contentPadding: EdgeInsets.zero, value: _publico, onChanged: (v) => setState(() => _publico = v), title: const Text('Clã público'), subtitle: const Text('Privado: só entra por convite ou solicitação aprovada'), activeColor: ClaCores.ouro),
                  SwitchListTile(contentPadding: EdgeInsets.zero, value: _aprov, onChanged: (v) => setState(() => _aprov = v), title: const Text('Aprovar solicitações'), subtitle: const Text('Mesmo sendo público, quem quer entrar precisa ser aprovado'), activeColor: ClaCores.ouro),
                  if (_erroSalvar != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_erroSalvar!, style: const TextStyle(color: ClaCores.vermelho))),
                  const SizedBox(height: 14),
                  ClaBotao('Salvar alterações', ocupado: _salvando, aoPressionar: _salvar),
                ]),
        ),
      );
}
