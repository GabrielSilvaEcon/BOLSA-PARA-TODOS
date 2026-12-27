import 'package:flutter/material.dart' hide Semantics, Text;

import 'api.dart';
import 'cla/cla_casa.dart';
import 'cla/cla_pecas.dart';
import 'cla/cla_tema.dart';
import 'confirmacao.dart';
import 'idioma/pecas.dart';
import 'mensagens.dart' show quandoBr;
import 'perfil_jogador.dart' show FotoPerfil;
import 'perfil_pecas.dart' show TextoOuro, rubik;

const _apagado = Color(0xFFA0B5C7), _alerta = Color(0xFFFF8A80);

/// Só para a administração: as contestações e as denúncias do jogo inteiro numa fila só. Quem denunciou nunca aparece.
class ModeracaoTela extends StatefulWidget {
  const ModeracaoTela({super.key, required this.api});
  final Api api;
  @override
  State<ModeracaoTela> createState() => _ModeracaoTelaState();
}

class _ModeracaoTelaState extends State<ModeracaoTela> {
  Map<String, dynamic>? _d; // nulo = carregando
  String? _erro, _fazendo;

  static const _origem = {'perfil': 'Perfil', 'conversa': 'Conversa entre amigos', 'cla': 'Bate-papo do clã'};

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    if (_erro != null) setState(() => _erro = null);
    try {
      final r = await widget.api.get('/admin/moderacao');
      if (mounted) setState(() => _d = r);
    } catch (e) {
      if (mounted) setState(() => _erro = '$e');
    }
  }

  Future<void> _mandar(String marca, String rota, Map<String, dynamic> corpo, String feito) async {
    if (_fazendo != null) return;
    setState(() => _fazendo = marca);
    try {
      final r = await widget.api.post(rota, corpo);
      if (!mounted) return;
      setState(() => _d = r);
      aviso(context, feito);
    } catch (e) {
      if (mounted) aviso(context, '$e', erro: true);
    } finally {
      if (mounted) setState(() => _fazendo = null);
    }
  }

  Future<void> _decidir(Map d, String decisao, String feito) async {
    if (decisao == 'suspender' && !await perguntar(context, titulo: 'Suspender ${d['nome']}?', texto: 'O jogador sai do jogo e só volta se você aceitar a contestação dele.', sim: 'SUSPENDER', sinal: SinalConfirma.bloquear)) return;
    if (mounted) await _mandar('${d['id']} $decisao', '/admin/moderacao/denuncia', {'id': d['id'], 'decisao': decisao}, feito);
  }

  Widget _cartao(double u, Map d, {required String linha, required List<Widget> corpo, required List<List<Widget>> botoes, bool grave = false}) => Padding(
        padding: EdgeInsets.only(bottom: 30 * u),
        child: PainelGuerra(
          u: u,
          ouro: grave,
          padding: EdgeInsets.fromLTRB(34 * u, 32 * u, 34 * u, 34 * u),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              FotoPerfil(d, api: widget.api, tam: 123 * u),
              SizedBox(width: 30 * u),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  TextoLivre('${d['nome']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(44.8 * u, p: FontWeight.w600)),
                  Text(linha, maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(35 * u, cor: _apagado)),
                ]),
              ),
              if (grave) Text('GRAVE', style: rubik(40 * u, p: FontWeight.w700, cor: _alerta)),
            ]),
            SizedBox(height: 20 * u),
            ...corpo,
            for (final l in botoes) Padding(padding: EdgeInsets.only(top: 24 * u), child: Row(children: [for (final (i, b) in l.indexed) ...[if (i > 0) SizedBox(width: 24 * u), Expanded(child: b)]])),
          ]),
        ),
      );

  Widget _fala(String t, double u) => Container(
        margin: EdgeInsets.only(top: 14 * u),
        padding: EdgeInsets.all(28 * u),
        decoration: BoxDecoration(color: const Color(0xFF16305F), borderRadius: BorderRadius.circular(26 * u), border: Border.all(color: const Color(0xFF3A5C9C), width: 2.5 * u)),
        child: TextoLivre(t, style: rubik(43 * u, p: FontWeight.w500)),
      );

  Widget _botao(String t, String marca, CorBotao cor, double u, VoidCallback f, {Key? chave}) =>
      BotaoGuerra(t, key: chave, alt: 103 * u, tam: 39 * u, cor: cor, ocupado: _fazendo == marca, aoTocar: _fazendo == null ? f : null);

  Widget _denuncia(Map d, double u) {
    final pessoas = (d['pessoas'] as num?)?.toInt() ?? 1, antes = (d['punicoes'] as num?)?.toInt() ?? 0, trecho = '${d['trecho'] ?? ''}', extra = '${d['texto'] ?? ''}';
    Widget b(String t, String dec, CorBotao cor, String feito) => _botao(t, '${d['id']} $dec', cor, u, () => _decidir(d, dec, feito), chave: Key('mod_${dec}_${d['id']}'));
    return _cartao(
      u,
      d,
      grave: d['grave'] == true,
      linha: '@${d['usuario']} · ${quandoBr(d['em'])}',
      corpo: [
        Text('Motivo: ${d['motivo']}', style: rubik(41 * u, p: FontWeight.w500)),
        Text(_origem[d['origem']] ?? 'Perfil', style: rubik(36 * u, cor: _apagado)),
        if (pessoas > 1) Text('$pessoas pessoas denunciaram este jogador', style: rubik(36 * u, cor: _alerta)),
        if (antes > 0) Text(antes == 1 ? 'Já foi punido 1 vez' : 'Já foi punido $antes vezes', style: rubik(36 * u, cor: _alerta)),
        if (extra.isNotEmpty) Text(extra, style: rubik(36 * u, cor: _apagado)),
        if (trecho.isNotEmpty) _fala(trecho, u),
      ],
      botoes: [
        [b('SEM PROBLEMA', 'ok', CorBotao.mar, 'Denúncia arquivada.'), b('ADVERTIR', 'advertir', CorBotao.ouro, 'Advertência enviada.')],
        [b('CALAR 7 DIAS', 'silenciar', CorBotao.mar, 'Conversas bloqueadas por 7 dias.'), b('SUSPENDER', 'suspender', CorBotao.vermelho, 'Conta suspensa.')],
      ],
    );
  }

  Widget _contestacao(Map d, double u) {
    Widget b(String t, bool ok, CorBotao cor, String feito) =>
        _botao(t, '${d['id']} $ok', cor, u, () => _mandar('${d['id']} $ok', '/admin/moderacao/contestacao', {'id': d['id'], 'aceitar': ok}, feito), chave: Key('rec_${ok}_${d['id']}'));
    return _cartao(
      u,
      d,
      linha: '@${d['usuario']} · ${quandoBr(d['em'])}',
      corpo: [
        Text('${d['punicao']}', style: rubik(41 * u, p: FontWeight.w500)),
        Text('Motivo: ${d['motivo']}', style: rubik(36 * u, cor: _apagado)),
        _fala('${d['texto']}', u),
      ],
      botoes: [
        [b('MANTER', false, CorBotao.mar, 'Decisão mantida.'), b('RETIRAR PUNIÇÃO', true, CorBotao.ouro, 'Punição retirada.')],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final u = escalaCla(MediaQuery.sizeOf(context).width);
    final recs = (_d?['contestacoes'] as List? ?? const []).whereType<Map>(), dens = (_d?['denuncias'] as List? ?? const []).whereType<Map>();
    return ClaTema(
      child: Scaffold(
        backgroundColor: claNoite,
        body: MediaQuery.withNoTextScaling(
          child: Column(children: [
            TopoCla(u: u, titulo: 'DENÚNCIAS'),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _carregar,
                child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: EdgeInsets.symmetric(vertical: 50 * u), children: [
                  for (final w in [
                    if (_erro != null)
                      RecadoCla(u: u, texto: _erro, aoTentar: _carregar)
                    else if (_d == null)
                      RecadoCla(u: u)
                    else ...[
                      if (recs.isEmpty && dens.isEmpty) RecadoCla(u: u, texto: 'Nenhuma denúncia aberta.'),
                      if (recs.isNotEmpty) Padding(padding: EdgeInsets.only(bottom: 24 * u), child: TextoOuro('CONTESTAÇÕES', tam: 46 * u)),
                      for (final d in recs) _contestacao(d, u),
                      if (dens.isNotEmpty) Padding(padding: EdgeInsets.only(bottom: 24 * u), child: TextoOuro('DENÚNCIAS ABERTAS', tam: 46 * u)),
                      for (final d in dens) _denuncia(d, u),
                    ],
                  ])
                    Center(child: SizedBox(width: 1097 * u, child: w)),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
