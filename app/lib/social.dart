import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'api.dart';
import 'cla/cla_casa.dart';
import 'cla/cla_pecas.dart';
import 'cla/cla_tema.dart' show ClaTema, aviso;
import 'mensagens.dart' show ConversaTela;
import 'perfil.dart' show imagemAvatar;
import 'perfil_jogador.dart';
import 'perfil_pecas.dart' show TextoOuro, rubik;
import 'ranking.dart' show RankingTela;
import 'sala.dart';
import 'ticker.dart';
import 'ticker_online.dart';

/// Ticker Battle precisa de baralho, e quem nunca abriu o Baú Iniciante não tem carta nenhuma (INICIAL = ()).
/// Só a aba do jogo abria o tutorial, então desafiar daqui morria num "Escolha pelo menos 3 cartas" sem saída:
/// as cartas vêm justamente do baú. Abre o tutorial antes, como a aba do jogo faz.
Future<void> _garantirBaralho(NavigatorState nav, Api api, String jogo) async {
  if (jogo != 'ticker') return;
  try {
    final c = await api.get('/ticker/central');
    if (c['tutorial_pendente'] == true && nav.mounted) {
      await nav.push(MaterialPageRoute(builder: (_) => TutorialBattleTela(api: api)));
    }
  } catch (_) {
    // servidor sem resposta: segue e deixa o desafio falhar com a mensagem dele
  }
}

/// Pergunta o modo do desafio no Trade Battle: Partida rápida (replay de gráfico gravado, como sempre) ou Ao vivo (cripto de agora). Devolve a `corrida` para o servidor
/// (null = o replay de sempre) ou `false` se a pessoa desistiu.
Future<Object?> _escolherModoTrade(BuildContext context) => showModalBottomSheet<Object>(
      context: context,
      backgroundColor: const Color(0xFF10274A),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Desafiar no Trade Battle', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            const Text('Escolha o modo da batalha:', style: TextStyle(color: Color(0xFFD4E2F7))),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop('replay'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), backgroundColor: const Color(0xFF12A83C)),
              child: const Text('PARTIDA RÁPIDA · gráfico gravado, ~6 min', style: TextStyle(fontWeight: FontWeight.w900)),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop('vivo'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), backgroundColor: const Color(0xFFD7305A)),
              child: const Text('🔴 AO VIVO · cripto de agora, 30 min', style: TextStyle(fontWeight: FontWeight.w900)),
            ),
          ]),
        ),
      ),
    );

/// Desafio PvP direto a um amigo, de qualquer tela (ex.: Revanche no fim da partida): abre a espera "VS" e, se ele aceitar,
/// a partida (Trade Battle na sala, Ticker Battle no duelo online).
Future<void> desafiarAmigo(BuildContext context, Api api, Map amigo, String jogo, {Object? euImg}) async {
  final nav = Navigator.of(context, rootNavigator: true);
  final msg = ScaffoldMessenger.maybeOf(context);
  await _garantirBaralho(nav, api, jogo);
  if (!nav.mounted) return;
  String? corrida;
  if (jogo == 'trade') {
    final modo = await _escolherModoTrade(nav.context);
    if (modo == null) return;
    corrida = modo == 'vivo' ? 'vivo' : null;
  }
  if (!nav.mounted) return;
  final r = await nav.push<Map>(MaterialPageRoute(builder: (_) => _Desafiando(api: api, amigo: amigo, jogo: jogo, euImg: euImg, corrida: corrida)));
  if (r != null && r['estado'] == 'aceito' && r['id'] != null) {
    await nav.push(MaterialPageRoute(builder: (_) => r['jogo'] == 'trade' ? SalaTela(api: api, salaId: '${r['id']}') : PartidaOnlineTela(api: api, pid: '${r['id']}')));
  } else if (r != null && r['msg'] != null) {
    msg?.showSnackBar(SnackBar(content: Text('${r['msg']}')));
  }
}

/// Abre os Amigos por cima de tudo, na tela inteira.
Future<void> abrirAmigos(BuildContext context, Api api) => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => SocialTela(api: api)));

const _lilas = Color(0xFFD4E2F7);
const _verde = Color(0xFF26D07C);
const _apagado = Color(0xFF94AABB);

/// Amigos: desafios e pedidos em cima, quem jogou hoje e os outros; em cada um, conversar e desafiar. Tocar no amigo abre o perfil e as opções.
/// A aba Ranking mostra só você e seus amigos. As regras (pedido, aceite, bloqueio e denúncia) passam todas pelo servidor.
class SocialTela extends StatefulWidget {
  const SocialTela({super.key, required this.api});
  final Api api;

  @override
  State<SocialTela> createState() => _SocialTelaState();
}

class _SocialTelaState extends State<SocialTela> {
  Map<String, dynamic>? _d; // nulo = carregando
  String? _erro;
  int _aba = 0; // 0 amigos, 1 ranking entre amigos
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    if (_erro != null) setState(() => _erro = null);
    try {
      final r = await widget.api.get('/social');
      if (mounted) setState(() => _d = r);
    } catch (e) {
      if (mounted) setState(() => _erro = e.toString());
    }
  }

  Future<Map<String, dynamic>?> _post(String caminho, Map<String, dynamic> corpo, {String? ok}) async {
    if (_ocupado) return null;
    setState(() => _ocupado = true);
    try {
      final r = await widget.api.post(caminho, corpo);
      if (mounted && (ok != null || r['msg'] != null)) aviso(context, '${r['msg'] ?? ok}');
      await _carregar();
      return r;
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
      return null;
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _aceitarDesafio(Map c) async {
    final r = await _post('/social/convite/entrar', {'h': c['h']});
    if (r == null || r['id'] == null || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => r['jogo'] == 'trade' ? SalaTela(api: widget.api, salaId: '${r['id']}') : PartidaOnlineTela(api: widget.api, pid: '${r['id']}')));
    if (mounted) _carregar();
  }

  Future<void> _desafiar(Map a) async {
    await desafiarAmigo(context, widget.api, a, 'trade', euImg: (_d?['eu'] as Map?)?['avatar_img']);
    if (mounted) _carregar();
  }

  void _conversar(Map a) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ConversaTela(api: widget.api, com: '${a['h']}', nome: '${a['nome']}', foto: a['avatar_img'])));

  List<Map> _lista(String k) => ((_d?[k] as List?) ?? const []).cast<Map>();

  @override
  Widget build(BuildContext context) {
    final u = escalaCla(MediaQuery.sizeOf(context).width);
    return ClaTema(
      child: Scaffold(
        backgroundColor: claNoite,
        body: Column(children: [
          MediaQuery.withNoTextScaling(child: _topo(u)),
          Padding(padding: EdgeInsets.only(top: 56 * u), child: MediaQuery.withNoTextScaling(child: _abas(u))),
          Expanded(child: _aba == 1 ? RankingTela(api: widget.api, amigos: true) : MediaQuery.withNoTextScaling(child: RefreshIndicator(onRefresh: _carregar, child: _amigos(u)))),
          if (_aba == 0) MediaQuery.withNoTextScaling(child: _rodape(u)),
        ]),
      ),
    );
  }

  // ---- topo com os cantos trabalhados
  Widget _topo(double u) {
    final folga = math.max(0.0, MediaQuery.paddingOf(context).top - 44 * u);
    Widget arte(String n, double l) => Image.asset('assets/amigos/$n.webp', width: l * u, filterQuality: FilterQuality.medium);
    Widget redondo(String n, String rotulo, Key k, VoidCallback f) => Semantics(
          button: true,
          label: rotulo,
          child: GestureDetector(key: k, behavior: HitTestBehavior.opaque, onTap: f, child: arte(n, 132)),
        );
    return Container(
      height: folga + 257 * u,
      width: double.infinity,
      decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF122B46), Color(0xFF15466E)])),
      child: Stack(alignment: Alignment.topCenter, children: [
        Positioned(left: 0, right: 0, bottom: 16.5 * u, height: 4 * u, child: const ColoredBox(color: Color(0xFF2A608C))),
        Positioned(left: 0, bottom: 11.5 * u, child: arte('canto', 104.2)),
        Positioned(right: 0, bottom: 11.5 * u, child: Transform.flip(flipX: true, child: arte('canto', 104.2))),
        Positioned(left: 0, right: 0, bottom: 0, child: LinhaCla(alt: 16 * u)),
        Positioned(
          top: folga,
          width: 1189 * u,
          height: 257 * u,
          child: Stack(children: [
            Positioned(left: 56 * u, top: 56.7 * u, child: redondo('voltar', 'Voltar', const Key('cla_voltar'), () => Navigator.of(context).maybePop())),
            Positioned(left: 372 * u, top: 68.8 * u, child: Semantics(header: true, label: 'Amigos', child: arte('titulo', 448))),
            Positioned(right: 56 * u, top: 56.7 * u, child: redondo('mais', 'Adicionar amigos', const Key('am_mais'), _adicionar)),
          ]),
        ),
      ]),
    );
  }

  Widget _abas(double u) {
    Widget aba(int i, String t) {
      final sim = _aba == i, r = Radius.circular(20 * u);
      return Expanded(
        child: Semantics(
          button: true,
          selected: sim,
          child: GestureDetector(
            key: Key('social_aba_$i'),
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _aba = i),
            child: Container(
              padding: EdgeInsets.all(3 * u),
              decoration: BoxDecoration(borderRadius: BorderRadius.horizontal(left: i == 0 ? r : Radius.zero, right: i == 1 ? r : Radius.zero), color: sim ? const Color(0xFF8C6226) : const Color(0xFF14304A), boxShadow: sim ? [BoxShadow(color: const Color(0x99FFD978), blurRadius: 26 * u, spreadRadius: -14 * u, offset: Offset(0, 22 * u))] : null),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(17 * u),
                  border: Border.all(color: sim ? const Color(0xFFF6DC8C) : const Color(0xFF4E95BF), width: 3.5 * u),
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: sim ? const [Color(0xFFE6C466), Color(0xFFBC8A39)] : const [Color(0xFF35779F), Color(0xFF1D4166)]),
                ),
                child: Container(
                  margin: EdgeInsets.all(6 * u),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(11 * u),
                    border: Border.all(color: sim ? const Color(0x99A8762B) : const Color(0x803E86B0), width: 2.5 * u),
                    gradient: sim ? const RadialGradient(center: Alignment(0, 1.1), radius: 2.2, colors: [Color(0xCCFFE9A0), Color(0x00FFE9A0)]) : null,
                  ),
                  child: Text(t, style: rubik(49 * u, p: FontWeight.w600, cor: sim ? const Color(0xFF744A12) : const Color(0xFFABD8F6), sombra: [sim ? Shadow(color: const Color(0xFFFFEFB0), blurRadius: 10 * u) : Shadow(color: const Color(0xFF0C2A47), blurRadius: 5 * u, offset: Offset(0, 2 * u))])),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      width: 1077 * u,
      height: 122.6 * u,
      padding: EdgeInsets.all(7.5 * u),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(27 * u),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFEBD28A), Color(0xFF916B39)]),
        boxShadow: [BoxShadow(color: const Color(0x59EDBB5A), blurRadius: 26 * u)],
      ),
      child: Row(children: [aba(0, 'AMIGOS'), SizedBox(width: 7 * u), aba(1, 'RANKING')]),
    );
  }

  // ---- lista
  Widget _amigos(double u) {
    final amigos = _lista('amigos'), convites = _lista('convites'), recebidos = _lista('recebidos'), enviados = _lista('enviados');
    final hoje = amigos.where((a) => a['atividade'] == 'hoje').toList(), outros = amigos.where((a) => a['atividade'] != 'hoje').toList();
    final soAqui = convites.isEmpty && recebidos.isEmpty; // sem nada em cima, a primeira seção encosta nas abas
    final itens = <Widget>[
      if (!soAqui) SizedBox(height: 66 * u),
      if (_d == null && _erro != null) RecadoCla(u: u, texto: _erro, aoTentar: _carregar) else if (_d == null) RecadoCla(u: u),
      for (final c in convites) _cartao(u, c, '${c['nome']} te desafiou!', '${c['jogo_nome'] ?? 'Trade Battle'}', aceso: true, fim: _simNao(u, c, () => _post('/social/convite/recusar', {'h': c['h']}), () => _aceitarDesafio(c))),
      for (final r in recebidos)
        _cartao(u, r, '${r['nome']}', 'quer ser seu amigo',
            fim: _simNao(u, r, () => _post('/social/responder', {'h': r['h'], 'aceitar': false}), () => _post('/social/responder', {'h': r['h'], 'aceitar': true}, ok: 'Agora vocês são amigos!'))),
      if (_d != null && amigos.isEmpty) RecadoCla(u: u, texto: 'Você ainda não tem amigos aqui.\nProcure pelo nome e desafie quem você conhece.'),
      if (hoje.isNotEmpty) ...[_secao(u, 'JOGARAM HOJE', hoje.length, soAqui), for (final a in hoje) _amigo(u, a, true)],
      if (outros.isNotEmpty) ...[_secao(u, hoje.isEmpty ? 'SEUS AMIGOS' : 'OUTROS AMIGOS', outros.length, soAqui && hoje.isEmpty), for (final a in outros) _amigo(u, a, false)],
      if (enviados.isNotEmpty) ...[
        _secao(u, 'PEDIDOS ENVIADOS', enviados.length, false),
        for (final e in enviados)
          _cartao(u, e, '${e['nome']}', '@${e['usuario']}', fim: [BotaoLiso('CANCELAR', u: u, larg: 219, cor: CorLisa.azul, aoTocar: _ocupado ? null : () => _post('/social/remover', {'h': e['h']}, ok: 'Pedido cancelado.'))]),
      ],
      SizedBox(height: 24 * u),
    ];
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: itens.length,
      itemBuilder: (_, i) => Center(child: SizedBox(width: 1077 * u, child: itens[i])),
    );
  }

  Widget _secao(double u, String t, int n, bool primeira) => Padding(
        padding: EdgeInsets.only(top: (primeira ? 58 : 26) * u, bottom: 16 * u),
        child: Row(children: [
          TextoOuro(t, tam: 41 * u),
          SizedBox(width: 25 * u),
          Text('$n', style: rubik(41 * u, cor: const Color(0xFF6B8192))),
        ]),
      );

  Widget _amigo(double u, Map a, bool hoje) => _cartao(
        u,
        a,
        '${a['coroa'] == true ? '👑 ' : ''}${a['nome']}',
        ['@${a['usuario']}', if (a['nivel'] != null) 'Nível ${a['nivel']}'].join(' · '),
        hoje: hoje,
        aoTocar: () => _opcoes(a),
        fim: [
          BotaoLiso(null, key: Key('am_falar_${a['h']}'), u: u, larg: 83.5, cor: CorLisa.azul, arte: 'assets/amigos/balao.webp', altArte: 40, rotulo: 'Conversar com ${a['nome']}', aoTocar: () => _conversar(a)),
          SizedBox(width: 28.5 * u),
          BotaoLiso('DESAFIAR', key: Key('am_desafiar_${a['h']}'), u: u, larg: 219, cor: CorLisa.ouro, aoTocar: () => _desafiar(a)),
        ],
      );

  List<Widget> _simNao(double u, Map x, VoidCallback nao, VoidCallback sim) => [
        BotaoLiso('RECUSAR', key: Key('am_nao_${x['h']}'), u: u, larg: 202, cor: CorLisa.vermelho, aoTocar: _ocupado ? null : nao),
        SizedBox(width: 23 * u),
        BotaoLiso('ACEITAR', key: Key('am_sim_${x['h']}'), u: u, larg: 202, cor: CorLisa.verde, aoTocar: _ocupado ? null : sim),
      ];

  Widget _cartao(double u, Map x, String titulo, String sub, {bool aceso = false, bool hoje = false, VoidCallback? aoTocar, required List<Widget> fim}) {
    final cartao = Container(
      height: 185 * u,
      padding: EdgeInsets.all((aceso ? 5 : 4.5) * u),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30 * u),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: aceso ? const [Color(0xFFD9B868), Color(0xFFA57F42)] : const [Color(0xFF3E879E), Color(0xFF2B587B)]),
        boxShadow: [BoxShadow(color: aceso ? const Color(0x66EDBB5A) : const Color(0x66050B16), blurRadius: (aceso ? 24 : 14) * u, offset: Offset(0, (aceso ? 0 : 6) * u))],
      ),
      child: Container(
        padding: EdgeInsets.all(5 * u),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(25.5 * u), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF134656), Color(0xFF17324E)])),
        child: Container(
          padding: EdgeInsets.only(left: 21 * u, right: 21 * u),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(21 * u),
            border: Border.all(color: const Color(0x8C2A6E82), width: 3 * u),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF154C5B), Color(0xFF18324E)]),
          ),
          child: Row(children: [
            SizedBox.square(
              dimension: 134 * u,
              child: Stack(clipBehavior: Clip.none, children: [
                FotoMembro(x['avatar_img'], tam: 134 * u),
                if (hoje)
                  Positioned(
                    left: 100 * u,
                    top: 4 * u,
                    child: Container(width: 34 * u, height: 34 * u, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF3FD43F), border: Border.all(color: const Color(0xFF154252), width: 3 * u))),
                  ),
              ]),
            ),
            SizedBox(width: 27 * u),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(titulo, maxLines: 1, style: rubik(46 * u, p: FontWeight.w600))),
                SizedBox(height: 3 * u),
                FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(sub, maxLines: 1, style: rubik(36.5 * u, cor: _apagado))),
              ]),
            ),
            SizedBox(width: 20 * u),
            ...fim,
          ]),
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: 24.8 * u),
      child: Semantics(
        button: aoTocar != null,
        child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: aoTocar, child: aceso ? CustomPaint(foregroundPainter: BrilhoBorda(u), child: cartao) : cartao),
      ),
    );
  }

  Widget _rodape(double u) => Container(
        width: double.infinity,
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF194B74), Color(0xFF112A44)])),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          LinhaCla(alt: 13 * u),
          Container(height: 5 * u, margin: EdgeInsets.only(top: 3 * u), color: const Color(0xFF245C86)),
          SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.only(top: 34 * u, bottom: 42 * u),
              child: BotaoLiso('PROCURAR JOGADOR', key: const Key('am_procurar'), u: u, larg: 641.5, alt: 108, tam: 47, cor: CorLisa.ouro, arte: 'assets/amigos/lupa.webp', altArte: 53, aoTocar: _adicionar),
            ),
          ),
        ]),
      );

  // ---- opções do amigo
  void _opcoes(Map a) {
    Widget item(BuildContext ctx, IconData ic, String t, VoidCallback f, {Color cor = Colors.white}) => ListTile(
          leading: Icon(ic, color: cor == Colors.white ? claOuroLetra : cor),
          title: Text(t, style: rubik(16, cor: cor)),
          onTap: () {
            Navigator.of(ctx).pop();
            f();
          },
        );
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF17324A),
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(padding: const EdgeInsets.fromLTRB(16, 20, 16, 6), child: FotoMembro(a['avatar_img'], tam: 76)),
            Text('${a['nome']}', style: rubik(18, p: FontWeight.w600)),
            Text('@${a['usuario']}', style: rubik(14, cor: _apagado)),
            const SizedBox(height: 8),
            item(ctx, Icons.person_rounded, 'Ver perfil', () => abrirPerfilJogador(context, widget.api, '${a['h']}')),
            item(ctx, Icons.flag_rounded, 'Denunciar perfil', () => _denunciar(a)),
            item(ctx, Icons.person_remove_rounded, 'Desfazer amizade', () => _confirmar(a, 'DESFAZER AMIZADE?', '${a['nome']} sai da sua lista de amigos.', 'DESFAZER', '/social/remover', 'Amizade desfeita.')),
            item(ctx, Icons.block_rounded, 'Bloquear', () => _confirmar(a, 'BLOQUEAR ${'${a['nome']}'.toUpperCase()}?', 'Vocês deixam de ver um ao outro.', 'BLOQUEAR', '/social/bloquear', 'Jogador bloqueado.'), cor: const Color(0xFFF2716A)),
          ]),
        ),
      ),
    );
  }

  Future<void> _confirmar(Map a, String titulo, String texto, String sim, String rota, String ok) async {
    if (await perguntarCla(context, titulo: titulo, corpo: Text(texto, textAlign: TextAlign.center, style: rubik(16)), sim: sim, cor: CorBotao.vermelho)) await _post(rota, {'h': a['h']}, ok: ok);
  }

  void _denunciar(Map a) {
    const motivos = {'nome': 'Nome ou foto ofensivos', 'bio': 'Biografia ofensiva', 'golpe': 'Golpe, spam ou divulgação', 'trapaca': 'Trapaça nos jogos', 'outro': 'Outro motivo'};
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF17324A),
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(padding: const EdgeInsets.fromLTRB(16, 18, 16, 6), child: Text('POR QUE DENUNCIAR?', style: rubik(17, p: FontWeight.w600, cor: claOuroLetra))),
            for (final m in motivos.entries)
              ListTile(
                title: Text(m.value, style: rubik(16)),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _post('/social/denunciar', {'h': a['h'], 'motivo': m.key});
                },
              ),
          ]),
        ),
      ),
    );
  }

  // ---- procurar jogador: busca por nome ou @usuario
  void _adicionar() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF17324A),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => _Busca(api: widget.api, aoPedir: (u) async => await _post('/social/pedir', {'usuario': u}) != null),
    );
  }
}

enum CorLisa {
  ouro([Color(0xFFF0D67B), Color(0xFFD59C42)], Color(0xFFF2DB92), Color(0xFF8A5C24), Color(0xFF5A3A0E)),
  azul([Color(0xFF4690B6), Color(0xFF2B5A83)], Color(0xFF63B0D2), Color(0xFF1A3E5C), Color(0xFFF4F7F9)),
  verde([Color(0xFF52B957), Color(0xFF3B9246)], Color(0xFF74D377), Color(0xFF1E5A2C), Color(0xFFF7FAF7)),
  vermelho([Color(0xFFD8524A), Color(0xFFB63432)], Color(0xFFEE7A70), Color(0xFF6E1D1E), Color(0xFFFBF5F4));

  const CorLisa(this.fundo, this.fio, this.fora, this.letra);
  final List<Color> fundo;
  final Color fio, fora, letra;
}

/// Botão sem moldura dourada: cor chapada com a quina clara e a borda escura. Sem texto é só o desenho.
class BotaoLiso extends StatelessWidget {
  const BotaoLiso(this.t, {super.key, required this.u, required this.larg, this.alt = 83, this.tam = 35.2, required this.cor, this.arte, this.altArte = 40, this.rotulo, required this.aoTocar});
  final String? t, arte, rotulo;
  final double u, larg, alt, tam, altArte;
  final CorLisa cor;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: aoTocar != null,
        label: rotulo,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: aoTocar ?? () {}, // ocupado: não deixa o toque cair no cartão
          child: Container(
            width: larg * u,
            height: alt * u,
            padding: EdgeInsets.fromLTRB(2.5 * u, 2.5 * u, 2.5 * u, 5 * u),
            decoration: BoxDecoration(color: cor.fora, borderRadius: BorderRadius.circular(18 * u), boxShadow: [BoxShadow(color: const Color(0x80050B16), blurRadius: 9 * u, offset: Offset(0, 5 * u))]),
            child: Container(
              alignment: Alignment.center,
              padding: EdgeInsets.symmetric(horizontal: 8 * u),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(16 * u), border: Border.all(color: cor.fio, width: 3 * u), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cor.fundo)),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (arte != null) Image.asset(arte!, height: altArte * u, filterQuality: FilterQuality.medium),
                  if (arte != null && t != null) SizedBox(width: 20 * u),
                  if (t != null) Text(t!, maxLines: 1, style: rubik(tam * u, p: FontWeight.w600, cor: cor.letra, sombra: cor == CorLisa.ouro ? null : [Shadow(color: const Color(0x66000000), blurRadius: 3 * u, offset: Offset(0, 2 * u))])),
                ]),
              ),
            ),
          ),
        ),
      );
}

class _Busca extends StatefulWidget {
  const _Busca({required this.api, required this.aoPedir});
  final Api api;
  final Future<bool> Function(String usuario) aoPedir;

  @override
  State<_Busca> createState() => _BuscaState();
}

class _BuscaState extends State<_Busca> {
  List<Map> _itens = const [];
  bool _buscando = false;
  String _ultimo = '';
  final Set<String> _pedidos = {};

  Future<void> _buscar(String t) async {
    _ultimo = t;
    if (t.trim().length < 2) {
      setState(() => _itens = const []);
      return;
    }
    setState(() => _buscando = true);
    try {
      final r = await widget.api.get('/social/buscar?texto=${Uri.encodeQueryComponent(t.trim())}');
      if (mounted && t == _ultimo) setState(() => _itens = ((r['itens'] as List?) ?? const []).cast<Map>());
    } catch (_) {
    } finally {
      if (mounted) setState(() => _buscando = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(16, 18, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('PROCURAR JOGADOR', textAlign: TextAlign.center, style: rubik(18, p: FontWeight.w600, cor: claOuroLetra)),
          const SizedBox(height: 10),
          TextField(
            autofocus: true,
            onChanged: _buscar,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              filled: true,
              fillColor: const Color(0xFF12273B),
              prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF9BBFFF)),
              hintText: 'Nome ou @usuario',
              hintStyle: const TextStyle(color: Color(0xFF93ADD6)),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 8),
          if (_buscando) const LinearProgressIndicator(minHeight: 2),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.45),
            child: ListView(shrinkWrap: true, children: [
              for (final x in _itens)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(backgroundColor: const Color(0xFF152845), child: ClipOval(child: imagemAvatar(x['avatar_img']))),
                  title: Text('${x['nome']}', style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
                  subtitle: Text('@${x['usuario']}', style: const TextStyle(color: _lilas)),
                  trailing: switch (_pedidos.contains('${x['usuario']}') ? 'enviada' : x['estado']) {
                    'amigos' => const Text('Amigo', style: TextStyle(color: _verde, fontWeight: FontWeight.w900)),
                    'enviada' => const Text('Pedido enviado', style: TextStyle(color: _lilas)),
                    _ => FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: const Color(0xFF12A83C)),
                        onPressed: () async {
                          if (await widget.aoPedir('${x['usuario']}') && mounted) setState(() => _pedidos.add('${x['usuario']}'));
                        },
                        child: Text(x['estado'] == 'recebida' ? 'Aceitar' : 'Adicionar'),
                      ),
                  },
                ),
              if (!_buscando && _ultimo.trim().length >= 2 && _itens.isEmpty)
                const Padding(padding: EdgeInsets.all(12), child: Text('Ninguém encontrado com esse nome.', style: TextStyle(color: _lilas))),
            ]),
          ),
        ]),
      );
}

/// Quem desafia espera aqui: os dois avatares frente a frente, o relógio de 3 minutos e o botão Cancelar. Quando o amigo aceita, a tela
/// fecha e a partida abre direto; se ele recusar ou o tempo acabar, volta com o aviso.
class _Desafiando extends StatefulWidget {
  const _Desafiando({required this.api, required this.amigo, required this.jogo, this.euImg, this.corrida});
  final Api api;

  /// Só no Trade Battle: 'vivo' para o modo Ao vivo (null = o replay de sempre).
  final String? corrida;
  final Object? euImg;
  final Map amigo;
  final String jogo;

  @override
  State<_Desafiando> createState() => _DesafiandoState();
}

class _DesafiandoState extends State<_Desafiando> with SingleTickerProviderStateMixin {
  late final AnimationController _pulso = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat(reverse: true);
  bool _ativo = true;
  int _resta = 180;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _comecar();
  }

  @override
  void dispose() {
    _ativo = false;
    _pulso.dispose();
    super.dispose();
  }

  Future<void> _comecar() async {
    try {
      await widget.api.post('/social/desafiar', {'h': widget.amigo['h'], 'jogo': widget.jogo, if (widget.corrida != null) 'corrida': widget.corrida});
    } catch (e) {
      if (mounted) setState(() => _erro = e.toString());
      return;
    }
    while (_ativo && mounted) {
      await Future<void>.delayed(const Duration(seconds: 2));
      if (!_ativo || !mounted) return;
      try {
        final r = await widget.api.get('/social/desafio?h=${widget.amigo['h']}');
        final e = '${r['estado']}';
        if (e == 'aceito') {
          _ativo = false;
          if (mounted) Navigator.of(context).pop(r);
          return;
        }
        if (e == 'recusado' || e == 'expirado') {
          _ativo = false;
          await _cancelar(msg: e == 'recusado' ? '${widget.amigo['nome']} recusou o desafio.' : 'O desafio expirou: ${widget.amigo['nome']} não respondeu a tempo.');
          return;
        }
        if (mounted && r['resta'] is num) setState(() => _resta = (r['resta'] as num).toInt());
      } catch (_) {}
    }
  }

  Future<void> _cancelar({String? msg}) async {
    _ativo = false;
    try {
      await widget.api.post('/social/desafio/cancelar', {'h': widget.amigo['h']});
    } catch (_) {}
    if (mounted) Navigator.of(context).pop({'estado': 'cancelado', 'msg': msg ?? 'Desafio cancelado.'});
  }

  @override
  Widget build(BuildContext context) {
    final nomeJogo = widget.jogo == 'trade' ? 'Trade Battle' : 'Ticker Battle';
    final cor = widget.jogo == 'trade' ? _verde : const Color(0xFF4B7DFF);
    Widget lado(Object? img, String nome) => Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 104,
            height: 104,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [BoxShadow(color: cor.withValues(alpha: 0.7), blurRadius: 22)],
              color: const Color(0xFF152845),
            ),
            child: ClipOval(child: imagemAvatar(img)),
          ),
          const SizedBox(height: 8),
          SizedBox(
              width: 120,
              child: Text(nome, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white))),
        ]);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (feito, _) {
        if (!feito) _cancelar();
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(fit: StackFit.expand, children: [
          Image.asset('assets/fundo_app.webp', fit: BoxFit.cover),
          Container(color: const Color(0xAA0B0930)),
          SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: _erro != null
                    ? Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(_erro!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, color: Colors.white)),
                        const SizedBox(height: 14),
                        FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Voltar')),
                      ])
                    : Column(mainAxisSize: MainAxisSize.min, children: [
                        Text('DESAFIO · ${nomeJogo.toUpperCase()}', style: TextStyle(fontSize: 15, letterSpacing: 2, fontWeight: FontWeight.w900, color: cor)),
                        const SizedBox(height: 26),
                        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          lado(widget.euImg, 'Você'),
                          AnimatedBuilder(
                            animation: _pulso,
                            builder: (ctx, _) => Transform.scale(
                              scale: 1 + 0.15 * _pulso.value,
                              child: const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 10),
                                child: Text('VS', style: TextStyle(fontFamily: 'Baloo2', fontSize: 38, fontWeight: FontWeight.w900, color: claOuroLetra, shadows: [Shadow(color: Color(0xAAF2B84B), blurRadius: 16)])),
                              ),
                            ),
                          ),
                          lado(widget.amigo['avatar_img'], '${widget.amigo['nome']}'),
                        ]),
                        const SizedBox(height: 30),
                        Text('Aguardando ${widget.amigo['nome']} aceitar…', textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white)),
                        const SizedBox(height: 6),
                        Text('A partida começa assim que o desafio for aceito · ${_resta ~/ 60}:${(_resta % 60).toString().padLeft(2, '0')}',
                            textAlign: TextAlign.center, style: const TextStyle(color: _lilas)),
                        const SizedBox(height: 18),
                        SizedBox(width: 220, child: LinearProgressIndicator(value: _resta / 180, minHeight: 6, color: cor, backgroundColor: const Color(0x55082450))),
                        const SizedBox(height: 26),
                        OutlinedButton.icon(
                          onPressed: () => _cancelar(),
                          style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white70), minimumSize: const Size(200, 48)),
                          icon: const Icon(Icons.close_rounded),
                          label: const Text('Cancelar desafio'),
                        ),
                      ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
