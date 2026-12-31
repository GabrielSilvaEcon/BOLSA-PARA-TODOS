import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Semantics, Text;

import 'aviso.dart';
import 'idioma/pecas.dart';

import 'api.dart';
import 'cla/cla_casa.dart';
import 'cla/cla_pecas.dart';
import 'cla/cla_tema.dart' show ClaTema, aviso;
import 'desafio.dart';
import 'desafio_espera.dart';
import 'mensagens.dart' show ConversaTela;
import 'perfil_jogador.dart';
import 'perfil_pecas.dart' show TextoOuro, rubik;
import 'ranking.dart' show RankingTela;
import 'partida.dart' show PartidaTela;
import 'procurar.dart' show setupsProntos;
import 'procurar_jogador.dart';
import 'toque.dart';

/// Desafio PvP direto a um amigo, de qualquer tela (ex.: Revanche no fim da partida): abre a espera "VS" e, se ele aceitar,
/// a partida.
Future<void> desafiarAmigo(BuildContext context, Api api, Map amigo, {Object? euImg}) async {
  final nav = Navigator.of(context, rootNavigator: true);
  final msg = ScaffoldMessenger.maybeOf(context);
  if (!await setupsProntos(nav.context, api) || !nav.mounted) return;
  final corrida = await escolherModoX1(nav.context);
  if (corrida == null || !nav.mounted) return;
  final r = await nav.push<Map>(MaterialPageRoute(builder: (_) => DesafioEsperaTela(api: api, amigo: amigo, euImg: euImg, corrida: corrida)));
  if (r != null && r['estado'] == 'aceito' && r['id'] != null) {
    await nav.push(MaterialPageRoute(builder: (_) => PartidaTela(api: api, salaId: '${r['id']}')));
  } else if (r != null && r['msg'] != null) {
    avisarEm(msg, '${r['msg']}');
  }
}

/// Abre os Amigos por cima de tudo, na tela inteira.
Future<void> abrirAmigos(BuildContext context, Api api) => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => SocialTela(api: api)));

const _apagado = Color(0xFFA6BBCB);

/// Amigos: desafios e pedidos em cima, quem jogou hoje e os outros; em cada um, conversar e desafiar. Tocar no amigo abre o perfil dele.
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
    _d = widget.api.lembrar('/social');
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
    if (!await setupsProntos(context, widget.api) || !mounted) return;
    final r = await _post('/social/convite/entrar', {'h': c['h']});
    if (r == null || r['id'] == null || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PartidaTela(api: widget.api, salaId: '${r['id']}')));
    if (mounted) _carregar();
  }

  Future<void> _desafiar(Map a) async {
    await desafiarAmigo(context, widget.api, a, euImg: (_d?['eu'] as Map?)?['avatar_img']);
    if (mounted) _carregar();
  }

  Future<void> _perfil(Map a) async {
    await abrirPerfilJogador(context, widget.api, '${a['h']}');
    if (mounted) _carregar(); // lá dá para desfazer a amizade, aceitar o pedido ou bloquear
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
          Expanded(child: _aba == 1 ? RankingTela(api: widget.api, amigos: true, aoDesafiar: _desafiar, aoPerfil: _perfil, aoConvidar: _adicionar) : MediaQuery.withNoTextScaling(child: RefreshIndicator(onRefresh: _carregar, child: _amigos(u)))),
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
          child: Toque(key: k, behavior: HitTestBehavior.opaque, onTap: f, child: arte(n, 132)),
        );
    return Container(
      height: folga + 257 * u,
      width: double.infinity,
      decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF173A7C), Color(0xFF154596)])),
      child: Stack(alignment: Alignment.topCenter, children: [
        Positioned(left: 0, right: 0, bottom: 16.5 * u, height: 4 * u, child: const ColoredBox(color: Color(0xFF2655A1))),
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
          child: Toque(
            key: Key('social_aba_$i'),
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _aba = i),
            child: Container(
              padding: EdgeInsets.all(3 * u),
              decoration: BoxDecoration(borderRadius: BorderRadius.horizontal(left: i == 0 ? r : Radius.zero, right: i == 1 ? r : Radius.zero), color: sim ? const Color(0xFFB07622) : const Color(0xFF193E7F), boxShadow: sim ? [BoxShadow(color: const Color(0x99FFCE52), blurRadius: 26 * u, spreadRadius: -14 * u, offset: Offset(0, 22 * u))] : null),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(17 * u),
                  border: Border.all(color: sim ? const Color(0xFFF8D66D) : const Color(0xFF4D93BF), width: 3.5 * u),
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: sim ? const [Color(0xFFEFC248), Color(0xFFD3932C)] : const [Color(0xFF3068A4), Color(0xFF1F4791)]),
                ),
                child: Container(
                  margin: EdgeInsets.all(6 * u),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(11 * u),
                    border: Border.all(color: sim ? const Color(0x99C68523) : const Color(0x803B7DB0), width: 2.5 * u),
                    gradient: sim ? const RadialGradient(center: Alignment(0, 1.1), radius: 2.2, colors: [Color(0xCCFFE591), Color(0x00FFE591)]) : null,
                  ),
                  child: Text(t, style: rubik(49 * u, p: FontWeight.w600, cor: sim ? const Color(0xFF8A5712) : const Color(0xFFABD8F6), sombra: [sim ? Shadow(color: const Color(0xFFFFEFB0), blurRadius: 10 * u) : Shadow(color: const Color(0xFF10377D), blurRadius: 5 * u, offset: Offset(0, 2 * u))])),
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
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFEFCF72), Color(0xFFB07A33)]),
        boxShadow: [BoxShadow(color: const Color(0x59F3B63F), blurRadius: 26 * u)],
      ),
      child: Row(children: [aba(0, 'AMIGOS'), SizedBox(width: 7 * u), aba(1, 'RANKING')]),
    );
  }

  // ---- lista
  Widget _amigos(double u) {
    final amigos = _lista('amigos'), convites = _lista('convites').where((c) => c['jogo'] == 'trade').toList(), recebidos = _lista('recebidos'), enviados = _lista('enviados');
    final hoje = amigos.where((a) => a['atividade'] == 'hoje').toList(), outros = amigos.where((a) => a['atividade'] != 'hoje').toList();
    final soAqui = convites.isEmpty && recebidos.isEmpty; // sem nada em cima, a primeira seção encosta nas abas
    final itens = <Widget>[
      if (!soAqui) SizedBox(height: 66 * u),
      if (_d == null && _erro != null) RecadoCla(u: u, texto: _erro, aoTentar: _carregar) else if (_d == null) RecadoCla(u: u),
      for (final c in convites) _cartao(u, c, '${c['nome']} te desafiou!', 'Trade Battle X1', aceso: true, fim: _simNao(u, c, () => _post('/social/convite/recusar', {'h': c['h']}), () => _aceitarDesafio(c))),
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
          Text('$n', style: rubik(41 * u, cor: const Color(0xFF869DAF))),
        ]),
      );

  Widget _amigo(double u, Map a, bool hoje) => _cartao(
        u,
        a,
        '${a['coroa'] == true ? '👑 ' : ''}${a['nome']}',
        ['@${a['usuario']}', if (a['nivel'] != null) 'Nível ${a['nivel']}'].join(' · '),
        hoje: hoje,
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

  Widget _cartao(double u, Map x, String titulo, String sub, {bool aceso = false, bool hoje = false, required List<Widget> fim}) =>
      CartaoAmigo(u: u, x: x, titulo: titulo, sub: sub, aceso: aceso, hoje: hoje, fim: fim, aoTocar: () => _perfil(x));

  Widget _rodape(double u) => Container(
        width: double.infinity,
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF184899), Color(0xFF16397A)])),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          LinhaCla(alt: 13 * u),
          Container(height: 5 * u, margin: EdgeInsets.only(top: 3 * u), color: const Color(0xFF2051A0)),
          SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.only(top: 34 * u, bottom: 42 * u),
              child: BotaoLiso('PROCURAR JOGADOR', key: const Key('am_procurar'), u: u, larg: 641.5, alt: 108, tam: 47, cor: CorLisa.ouro, arte: 'assets/amigos/lupa.webp', altArte: 53, aoTocar: _adicionar),
            ),
          ),
        ]),
      );

  // ---- procurar jogador: busca por nome ou @usuario
  Future<void> _adicionar() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ProcurarJogadorTela(api: widget.api)));
    if (mounted) unawaited(_carregar());
  }
}

/// O cartão de uma pessoa (Amigos e Procurar jogador): rosto, nome, uma ou duas linhas embaixo e os botões em [fim]. Tocar nele = [aoTocar].
class CartaoAmigo extends StatelessWidget {
  const CartaoAmigo({super.key, required this.u, required this.x, required this.titulo, required this.sub, this.extra, this.alt = 185, this.foto = 134, this.folga = 24.8, this.antes, this.iconeSub, this.aceso = false, this.hoje = false, required this.fim, required this.aoTocar});
  final double u, alt, foto, folga; // folga = o espaço até o próximo cartão
  final Widget? antes, iconeSub; // à esquerda do rosto (a colocação) e antes da segunda linha (o emblema da liga)
  final Map x;
  final String titulo, sub;
  final String? extra;
  final bool aceso, hoje;
  final List<Widget> fim;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final cartao = Container(
      height: alt * u,
      padding: EdgeInsets.all((aceso ? 5 : 4.5) * u),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30 * u),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: aceso ? const [Color(0xFFE6B94B), Color(0xFFC58E35)] : const [Color(0xFF3A75A4), Color(0xFF2C579C)]),
        boxShadow: [BoxShadow(color: aceso ? const Color(0x66F3B63F) : const Color(0x66050B16), blurRadius: (aceso ? 24 : 14) * u, offset: Offset(0, (aceso ? 0 : 6) * u))],
      ),
      child: Container(
        padding: EdgeInsets.all(5 * u),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(25.5 * u), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF164A87), Color(0xFF1D4182)])),
        child: Container(
          padding: EdgeInsets.only(left: 21 * u, right: 21 * u),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(21 * u),
            border: Border.all(color: const Color(0x8C295F9F), width: 3 * u),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF174D8B), Color(0xFF1F4182)]),
          ),
          child: Row(children: [
            if (antes != null) ...[antes!, SizedBox(width: 8 * u)],
            SizedBox.square(
              dimension: foto * u,
              child: Stack(clipBehavior: Clip.none, children: [
                FotoMembro(x['avatar_img'], tam: foto * u),
                if (hoje)
                  Positioned(
                    left: 100 * u,
                    top: 4 * u,
                    child: Container(width: 34 * u, height: 34 * u, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF3FD43F), border: Border.all(color: const Color(0xFF194985), width: 3 * u))),
                  ),
              ]),
            ),
            SizedBox(width: (foto < 120 ? 20 : 27) * u),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(titulo, maxLines: 1, style: rubik(46 * u, p: FontWeight.w600))),
                SizedBox(height: 3 * u),
                if (iconeSub != null)
                  FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Row(mainAxisSize: MainAxisSize.min, children: [iconeSub!, SizedBox(width: 10 * u), Text(sub, maxLines: 1, style: rubik(34 * u, cor: _apagado))]))
                else if (sub.isNotEmpty)
                  FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(sub, maxLines: 1, style: rubik(36.5 * u, cor: _apagado))),
                if (extra != null) ...[SizedBox(height: 4 * u), FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(extra!, maxLines: 1, style: rubik(36.5 * u, cor: const Color(0xFFE9B644))))],
              ]),
            ),
            SizedBox(width: 20 * u),
            ...fim,
          ]),
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: folga * u),
      child: Semantics(
        button: true,
        label: 'Ver perfil',
        child: Toque(key: Key('am_perfil_${x['h']}'), behavior: HitTestBehavior.opaque, onTap: aoTocar, child: aceso ? CustomPaint(foregroundPainter: BrilhoBorda(u), child: cartao) : cartao),
      ),
    );
  }
}

enum CorLisa {
  ouro([Color(0xFFF5D256), Color(0xFFE49E30)], Color(0xFFF4D87D), Color(0xFFA06723), Color(0xFF5E3D0E)),
  azul([Color(0xFF448AB6), Color(0xFF2A559F)], Color(0xFF63B0D2), Color(0xFF1E468B), Color(0xFFF4F7F9)),
  marinho([Color(0xFF214C93), Color(0xFF284380)], Color(0xFF3161A2), Color(0xFF173772), Color(0xFFF4F7F9)),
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
        child: Toque(
          behavior: HitTestBehavior.opaque,
          ativo: aoTocar != null,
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
