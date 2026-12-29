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

const _apagado = Color(0xFFA0B5C7), _alerta = Color(0xFFFF8A80), _bom = Color(0xFF6FE3A1), _meio = Color(0xFFF1BB49);

/// A confirmação simples que o Sentinela pede antes de uma batalha: tocar no número certo. Devolve nulo se a pessoa desistiu.
Future<int?> escolherNumero(BuildContext context, {required String texto, required List<int> opcoes}) => showDialog<int>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF16305F),
        title: const Text('Só para confirmar'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(texto, style: const TextStyle(fontSize: 17, color: Colors.white)),
          const SizedBox(height: 18),
          Wrap(spacing: 12, runSpacing: 12, alignment: WrapAlignment.center, children: [
            for (final n in opcoes)
              SizedBox(width: 104, height: 64, child: FilledButton(key: Key('numero_$n'), onPressed: () => Navigator.of(ctx).pop(n), child: TextoLivre('$n', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)))),
          ]),
        ]),
        actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('VOLTAR'))],
      ),
    );

/// Só para a administração: o que o Sentinela viu, a prova e o que ele fez. Nada aqui é estimado: tudo vem do servidor.
class CentralSegurancaTela extends StatefulWidget {
  const CentralSegurancaTela({super.key, required this.api});
  final Api api;
  @override
  State<CentralSegurancaTela> createState() => _CentralSegurancaTelaState();
}

class _CentralSegurancaTelaState extends State<CentralSegurancaTela> {
  Map<String, dynamic>? _d; // nulo = carregando
  String? _erro, _fazendo;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    if (_erro != null) setState(() => _erro = null);
    try {
      final r = await widget.api.get('/admin/sentinela');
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

  Future<void> _agir(Map c, String acao, String feito, {String? titulo, String? texto, String? sim}) async {
    if (titulo != null && !await perguntar(context, titulo: titulo, texto: texto!, sim: sim!, sinal: SinalConfirma.bloquear)) return;
    if (mounted) await _mandar('${c['h']} $acao', '/admin/sentinela/caso', {'h': c['h'], 'acao': acao}, feito);
  }

  Future<void> _modo(bool proteger) async {
    if (proteger &&
        !await perguntar(context,
            titulo: 'Ligar a proteção?', texto: 'Com risco alto, o jogador confirma que é uma pessoa e a vitória fica guardada até você decidir. Nenhuma conta é suspensa sozinha.', sim: 'LIGAR', sinal: SinalConfirma.bloquear, perigo: false)) {
      return;
    }
    if (mounted) await _mandar('modo', '/admin/sentinela/modo', {'modo': proteger ? 'proteger' : 'observar'}, proteger ? 'Proteção ligada.' : 'O Sentinela só observa.');
  }

  Widget _quadro(double u, List<Widget> l, {bool ouro = false}) => Padding(
        padding: EdgeInsets.only(bottom: 30 * u),
        child: PainelGuerra(u: u, ouro: ouro, padding: EdgeInsets.fromLTRB(34 * u, 32 * u, 34 * u, 34 * u), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: l)),
      );

  Widget _titulo(String t, double u) => Padding(padding: EdgeInsets.only(bottom: 24 * u, top: 10 * u), child: Center(child: TextoOuro(t, tam: 46 * u)));

  Widget _linha(double u, String nome, String valor, {Color cor = Colors.white}) => Padding(
        padding: EdgeInsets.symmetric(vertical: 9 * u),
        child: Row(children: [
          Expanded(child: Text(nome, style: rubik(39 * u, cor: _apagado))),
          SizedBox(width: 20 * u),
          Text(valor, style: rubik(41 * u, p: FontWeight.w600, cor: cor)),
        ]),
      );

  Widget _botao(String t, String marca, CorBotao cor, double u, VoidCallback f, {Key? chave}) =>
      BotaoGuerra(t, key: chave, alt: 103 * u, tam: 37 * u, cor: cor, ocupado: _fazendo == marca, aoTocar: _fazendo == null ? f : null);

  Widget _estado(Map<String, dynamic> d, double u) {
    final (nome, cor) = switch (d['status']) { 'critico' => ('PRECISA DE VOCÊ', _alerta), 'atencao' => ('ATENÇÃO', _meio), _ => ('TUDO NORMAL', _bom) };
    final n = d['numeros'] as Map? ?? const {}, protege = d['modo'] == 'proteger';
    return _quadro(u, ouro: d['status'] == 'critico', [
      Center(child: Text(nome, key: const Key('central_status'), style: rubik(66 * u, p: FontWeight.w700, cor: cor))),
      SizedBox(height: 18 * u),
      _linha(u, 'Ocorrências em 7 dias', '${n['ameacas'] ?? 0}'),
      _linha(u, 'Esperando sua decisão', '${n['revisao'] ?? 0}', cor: (n['revisao'] ?? 0) == 0 ? Colors.white : _alerta),
      _linha(u, 'Prêmios guardados', '${n['retidos'] ?? 0}'),
      SizedBox(height: 18 * u),
      Text(protege ? 'Proteção ligada: com risco alto, o prêmio espera a sua decisão.' : 'Só observando: o Sentinela registra e avisa, sem mexer com o jogador.', style: rubik(37 * u, cor: _apagado)),
      SizedBox(height: 22 * u),
      _botao(protege ? 'SÓ OBSERVAR' : 'LIGAR PROTEÇÃO', 'modo', protege ? CorBotao.mar : CorBotao.ouro, u, () => _modo(!protege), chave: const Key('central_modo')),
    ]);
  }

  Widget _incidente(Map i, double u) {
    final cor = switch (i['nivel']) { 'CRITICAL' || 'HIGH' => _alerta, 'MEDIUM' => _meio, _ => _apagado };
    return _quadro(u, ouro: i['nivel'] == 'CRITICAL', [
      Row(children: [
        Expanded(child: Text('${i['nome']}', style: rubik(42 * u, p: FontWeight.w600))),
        SizedBox(width: 20 * u),
        Text('${i['nivel_nome']}', key: Key('inc_${i['evento']}'), style: rubik(40 * u, p: FontWeight.w700, cor: cor)),
      ]),
      SizedBox(height: 8 * u),
      Text('${i['explica']}', style: rubik(36 * u, cor: _apagado)),
      SizedBox(height: 8 * u),
      Text('${i['fazer']}', style: rubik(36 * u)),
      Text(i['n'] == 1 ? '1 vez · ${quandoBr(i['em'])}' : '${i['n']} vezes · ${quandoBr(i['em'])}', style: rubik(33 * u, cor: _apagado)),
    ]);
  }

  Widget _caso(Map c, double u) {
    final alto = c['nivel'] == 'alto' && c['estado'] != 'liberado', fechado = c['estado'] == 'liberado' || c['estado'] == 'confirmado', guardados = (c['retidos'] as num?)?.toInt() ?? 0;
    Widget b(String t, String acao, CorBotao cor, String feito, {String? titulo, String? texto, String? sim}) =>
        Expanded(child: _botao(t, '${c['h']} $acao', cor, u, () => _agir(c, acao, feito, titulo: titulo, texto: texto, sim: sim), chave: Key('sen_${acao}_${c['h']}')));
    return _quadro(u, ouro: c['estado'] == 'revisao', [
      Row(children: [
        FotoPerfil(c, api: widget.api, tam: 123 * u),
        SizedBox(width: 30 * u),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextoLivre('${c['nome']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(44.8 * u, p: FontWeight.w600)),
            Text('${c['estado_nome']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(35 * u, cor: _apagado)),
          ]),
        ),
        Text('Risco ${c['risco']}', style: rubik(42 * u, p: FontWeight.w700, cor: alto ? _alerta : c['nivel'] == 'medio' ? _meio : _apagado)),
      ]),
      for (final s in (c['sinais'] as List? ?? const []).whereType<Map>())
        Container(
          margin: EdgeInsets.only(top: 20 * u),
          padding: EdgeInsets.all(28 * u),
          decoration: BoxDecoration(color: const Color(0xFF16305F), borderRadius: BorderRadius.circular(26 * u), border: Border.all(color: const Color(0xFF3A5C9C), width: 2.5 * u)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${s['nome']}', style: rubik(42 * u, p: FontWeight.w600)),
            Text('${s['explica']}', style: rubik(36 * u, cor: _apagado)),
            for (final f in (s['fatos'] as List? ?? const [])) TextoLivre('• $f', style: rubik(36 * u)),
            Text(quandoBr(s['em']), style: rubik(33 * u, cor: _apagado)),
          ]),
        ),
      if (guardados > 0) Padding(padding: EdgeInsets.only(top: 18 * u), child: Text(guardados == 1 ? '1 vitória guardada' : '$guardados vitórias guardadas', style: rubik(38 * u, cor: _meio))),
      SizedBox(height: 24 * u),
      Row(children: [
        b(c['estado'] == 'confirmado' ? 'DESFAZER' : 'FOI ENGANO', 'liberar', CorBotao.ouro, 'Jogador liberado e prêmios pagos.'),
        if (!fechado) ...[
          SizedBox(width: 24 * u),
          b('É FRAUDE', 'confirmar', CorBotao.vermelho, 'Fraude confirmada.', titulo: 'Confirmar a fraude?', texto: 'As vitórias deste jogador deixam de valer prêmio. A conta continua aberta e você pode desfazer.', sim: 'CONFIRMAR'),
        ],
      ]),
      SizedBox(height: 24 * u),
      Row(children: [
        c['retendo'] == true ? b('PAGAR PRÊMIOS', 'soltar', CorBotao.mar, 'Os prêmios voltaram a ser pagos.') : b('SEGURAR PRÊMIOS', 'reter', CorBotao.mar, 'As próximas vitórias ficam guardadas.'),
        SizedBox(width: 24 * u),
        c['desconectada'] == true
            ? b('REABRIR ACESSO', 'reconectar', CorBotao.mar, 'Os aparelhos podem entrar de novo.')
            : b('DESCONECTAR', 'desconectar', CorBotao.mar, 'Aparelhos desconectados.', titulo: 'Desconectar os aparelhos?', texto: 'O jogador precisa entrar de novo na conta. Use se a conta parecer invadida.', sim: 'DESCONECTAR'),
      ]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final u = escalaCla(MediaQuery.sizeOf(context).width), d = _d;
    final casos = (d?['casos'] as List? ?? const []).whereType<Map>(), hist = (d?['historico'] as List? ?? const []).whereType<Map>();
    final inc = (d?['incidentes'] as List? ?? const []).whereType<Map>(), bloq = (d?['bloqueios'] as List? ?? const []).whereType<Map>();
    final rk = d?['ranking'] as Map? ?? const {}, lv = d?['livro'] as Map? ?? const {}, sv = d?['servidor'] as Map? ?? const {};
    Color zero(Object? n) => (n as num? ?? 0) == 0 ? _bom : _alerta;
    return ClaTema(
      child: Scaffold(
        backgroundColor: claNoite,
        body: MediaQuery.withNoTextScaling(
          child: Column(children: [
            TopoCla(u: u, titulo: 'SEGURANÇA'),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _carregar,
                child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: EdgeInsets.symmetric(vertical: 50 * u), children: [
                  for (final w in [
                    if (_erro != null)
                      RecadoCla(u: u, texto: _erro, aoTentar: _carregar)
                    else if (d == null)
                      RecadoCla(u: u)
                    else ...[
                      _estado(d, u),
                      _titulo('JOGADORES EM ANÁLISE', u),
                      if (casos.isEmpty) RecadoCla(u: u, texto: 'Nenhum jogador em análise.'),
                      for (final c in casos) _caso(c, u),
                      _titulo('INCIDENTES EM 7 DIAS', u),
                      if (inc.isEmpty) RecadoCla(u: u, texto: 'Nenhum incidente registrado.'),
                      for (final i in inc) _incidente(i, u),
                      if (bloq.isNotEmpty) _titulo('ENDEREÇOS BLOQUEADOS', u),
                      for (final b in bloq)
                        _quadro(u, [
                          _linha(u, 'Livre em', '${b['minutos']} min', cor: _alerta),
                          Text('${b['motivo']}', style: rubik(36 * u, cor: _apagado)),
                          SizedBox(height: 22 * u),
                          _botao('DESBLOQUEAR', 'cg ${b['cod']}', CorBotao.mar, u, () => _mandar('cg ${b['cod']}', '/admin/cyberguard/desbloquear', {'cod': b['cod']}, 'Endereço liberado.'), chave: Key('cg_${b['cod']}')),
                        ]),
                      _titulo('RANKING E MOEDAS', u),
                      _quadro(u, [
                        _linha(u, 'Contas conferidas no ranking', '${rk['conferidos'] ?? 0}'),
                        _linha(u, 'Troféus sem explicação', '${rk['incoerentes'] ?? 0}', cor: zero(rk['incoerentes'])),
                        for (final c in (rk['quais_incoerentes'] as List? ?? const []))
                          TextoLivre('• ${c['usuario']}: ${c['trofeus']} troféus, ${c['partidas']} partidas, recorde ${c['recorde']}', style: rubik(34 * u, cor: _alerta)),
                        _linha(u, 'Suspeitos entre os 100 primeiros', '${rk['suspeitos_top100'] ?? 0}', cor: zero(rk['suspeitos_top100'])),
                        _linha(u, 'Extratos de TC conferidos', '${lv['conferidas'] ?? 0}'),
                        _linha(u, 'Extratos de TC com erro', '${lv['erradas'] ?? 0}', cor: zero(lv['erradas'])),
                      ]),
                      _titulo('SERVIDOR', u),
                      _quadro(u, [
                        _linha(u, 'Resposta do banco de dados', '${sv['banco_ms'] ?? '—'} ms'),
                        _linha(u, 'Falhas técnicas em 24 horas', '${sv['tecnicos_24h'] ?? 0}'),
                        _linha(u, 'Outros erros em 24 horas', '${((sv['erros_24h'] as num?) ?? 0) - ((sv['tecnicos_24h'] as num?) ?? 0)}'),
                        _linha(u, 'Última cópia de segurança', '${sv['copia'] ?? ''}'.isEmpty ? 'Ainda não feita' : quandoBr(sv['copia']), cor: '${sv['copia'] ?? ''}'.isEmpty ? _meio : _bom),
                        _linha(u, 'Tabelas abertas para estranhos', sv['tabelas'] is num ? '${sv['tabelas']}' : 'Ainda não conferidas', cor: sv['tabelas'] is num ? zero(sv['tabelas']) : _meio),
                        for (final t in (sv['tabelas_quais'] as List? ?? const [])) TextoLivre('• $t', style: rubik(34 * u, cor: _alerta)),
                      ]),
                      _titulo('O QUE FOI FEITO', u),
                      if (hist.isEmpty) RecadoCla(u: u, texto: 'Nada registrado ainda.'),
                      if (hist.isNotEmpty)
                        _quadro(u, [
                          for (final x in hist)
                            Padding(
                              padding: EdgeInsets.symmetric(vertical: 10 * u),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('${x['acao']}', style: rubik(39 * u, p: FontWeight.w500)),
                                Row(children: [
                                  Text('${x['quem']}', style: rubik(34 * u, cor: _apagado)),
                                  if ('${x['jogador']}'.isNotEmpty) Flexible(child: TextoLivre(' · ${x['jogador']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(34 * u, cor: _apagado))),
                                  Text(' · ${quandoBr(x['em'])}', style: rubik(34 * u, cor: _apagado)),
                                ]),
                              ]),
                            ),
                        ]),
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
