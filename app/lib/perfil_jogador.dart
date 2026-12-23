import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'api.dart';
import 'cla/cla_arte.dart' show BrasaoClan;
import 'cla/cla_casa.dart';
import 'cla/cla_pecas.dart';
import 'cla/cla_tema.dart' show ClaTema, aviso, cargosNome;
import 'cla/cla_troca.dart' show SinalGrande;
import 'escudo.dart';
import 'grafico_carta.dart';
import 'mensagens.dart' show ConversaTela;
import 'perfil_figuras.dart';
import 'perfil_pecas.dart';
import 'personagem/cenario.dart';
import 'personagem/personagem.dart' show personagemDe;
import 'social.dart' show BotaoLiso, CorLisa, desafiarAmigo;

/// O perfil de outro jogador, em janela por cima da tela em que se está. Abre ao tocar no rosto dele, em qualquer lugar.
/// O servidor já filtra pela privacidade da pessoa: o que não vier, a janela não mostra.
Future<void> abrirPerfilJogador(BuildContext context, Api api, String h) => showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Fechar',
      barrierColor: const Color(0xCC060D1C),
      transitionDuration: const Duration(milliseconds: 220),
      transitionBuilder: (_, a, __, filho) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: .92, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)), child: filho)),
      pageBuilder: (_, __, ___) => _Janela(child: PerfilJogador(api: api, h: h)),
    );

/// O rosto de um jogador que abre o perfil dele ao toque. [p] traz `h` e `avatar_img`; sem `h` (perfil escondido) é só o rosto.
class FotoPerfil extends StatelessWidget {
  const FotoPerfil(this.p, {super.key, required this.api, required this.tam, this.online});
  final Api api;
  final Map? p;
  final double tam;
  final bool? online;

  @override
  Widget build(BuildContext context) => TocarPerfil(api: api, h: p?['h'], child: FotoMembro(p?['avatar_img'], tam: tam, online: online));
}

/// Faz de [child] um atalho para o perfil da conta [h].
class TocarPerfil extends StatelessWidget {
  const TocarPerfil({super.key, required this.api, required this.h, required this.child});
  final Api api;
  final Object? h;
  final Widget child;

  @override
  Widget build(BuildContext context) => '${h ?? ''}'.isEmpty
      ? child
      : Semantics(
          button: true,
          label: 'Ver perfil',
          child: GestureDetector(key: Key('perfil_de_$h'), behavior: HitTestBehavior.opaque, onTap: () => abrirPerfilJogador(context, api, '$h'), child: child),
        );
}

/// A moldura dourada. Os avisos (SnackBar) saem dentro dela, por cima do conteúdo.
class _Janela extends StatelessWidget {
  const _Janela({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tela = MediaQuery.sizeOf(context), sobra = MediaQuery.paddingOf(context);
    final w = math.min(tela.width - 28, 520.0), h = math.min(tela.height - sobra.vertical - 36, w * 2);
    return SafeArea(
      child: Center(
        child: Container(
          width: w,
          height: h,
          padding: const EdgeInsets.all(2.4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF1D88C), Color(0xFFA57F42)]),
            boxShadow: const [BoxShadow(color: Color(0x73EDBB5A), blurRadius: 18)],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(21.6),
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              removeBottom: true,
              child: ClaTema(child: ScaffoldMessenger(child: Scaffold(backgroundColor: const Color(0xFF0F1F35), body: child))),
            ),
          ),
        ),
      ),
    );
  }
}

/// O conteúdo da janela, nas medidas da arte aprovada: `u` = largura / 1125. A coluna dos cartões (725 na arte) ocupa a janela quase inteira
/// e cresce junto (`f`), para a letra ficar legível.
class PerfilJogador extends StatefulWidget {
  const PerfilJogador({super.key, required this.api, required this.h});
  final Api api;
  final String h;

  @override
  State<PerfilJogador> createState() => _PerfilJogadorState();
}

class _PerfilJogadorState extends State<PerfilJogador> {
  static const _coluna = 725.0, _cinza = Color(0xFF8E9BAA);
  Map<String, dynamic>? _p;
  String? _erro;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    if (_erro != null) setState(() => _erro = null);
    try {
      final r = await widget.api.get('/social/perfil/${widget.h}');
      if (mounted) setState(() => _p = r);
    } catch (e) {
      if (mounted) setState(() => _erro = '$e');
    }
  }

  Future<bool> _post(String rota, Map<String, dynamic> corpo, {String? ok}) async {
    if (_ocupado) return false;
    setState(() => _ocupado = true);
    try {
      final r = await widget.api.post(rota, corpo);
      if (mounted && (ok != null || r['msg'] != null)) aviso(context, '${r['msg'] ?? ok}');
      return true;
    } catch (e) {
      if (mounted) aviso(context, '$e', erro: true);
      return false;
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _mudar(String rota, Map<String, dynamic> corpo, {String? ok}) async {
    if (await _post(rota, corpo, ok: ok) && mounted) await _carregar();
  }

  /// Fecha a janela e segue por cima da tela que estava atrás.
  void _seguir(void Function(NavigatorState nav) f) {
    final nav = Navigator.of(context, rootNavigator: true);
    nav.pop();
    f(nav);
  }

  Map<String, dynamic> get _amigo => {..._p!, 'h': widget.h};
  void _desafiar() => _seguir((nav) => desafiarAmigo(nav.context, widget.api, _amigo, 'trade', euImg: _amigo['eu_img']));
  void _conversar() => _seguir((nav) => nav.push(MaterialPageRoute<void>(builder: (_) => ConversaTela(api: widget.api, com: widget.h, nome: '${_amigo['nome']}', foto: _amigo['avatar_img']))));

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
        child: LayoutBuilder(builder: (_, c) {
          final u = c.maxWidth / 1125, f = u * 1005 / _coluna, p = _p;
          return DecoratedBox(
            decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, .5, 1], colors: [Color(0xFF10233C), Color(0xFF10223A), Color(0xFF0A1527)])),
            child: Column(children: [
              _topo(u),
              Expanded(
                child: p == null
                    ? Center(child: SingleChildScrollView(child: RecadoCla(u: f, texto: _erro, aoTentar: _erro == null ? null : _carregar)))
                    : ListView(padding: EdgeInsets.only(bottom: 34 * f), children: _blocos(p, u, f)),
              ),
              if (p != null && p['dono'] != true) _rodape(p, f),
            ]),
          );
        }),
      );

  // ---- topo com os cantos trabalhados
  Widget _topo(double u) {
    Widget arte(String n, double l) => Image.asset('assets/perfil/pj_$n.webp', width: l * u, filterQuality: FilterQuality.medium);
    Widget redondo(String n, String rotulo, Key k, VoidCallback f) => Semantics(
          button: true,
          label: rotulo,
          child: GestureDetector(key: k, behavior: HitTestBehavior.opaque, onTap: f, child: SizedBox(width: 168 * u, height: 156 * u, child: Center(child: arte(n, 85.4)))),
        );
    return SizedBox(
      height: 177 * u,
      child: Stack(children: [
        const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0E1D30), Color(0xFF122F48)])))),
        Positioned(left: 60 * u, right: 60 * u, top: 159.5 * u, height: 2.6 * u, child: const ColoredBox(color: Color(0xFFC6A65C))),
        Positioned(left: 0, top: 83.2 * u, child: arte('canto', 66.8)),
        Positioned(right: 0, top: 83.2 * u, child: Transform.flip(flipX: true, child: arte('canto', 66.8))),
        Positioned(left: 0, right: 0, bottom: 0, child: LinhaCla(alt: 8.5 * u)),
        Positioned(left: 448.2 * u, top: 48.9 * u, child: Semantics(header: true, label: 'Perfil', child: arte('titulo', 231.4))),
        Positioned(left: 0, top: 6 * u, child: redondo('voltar', 'Fechar', const Key('pj_fechar'), () => Navigator.of(context).maybePop())),
        if (_p != null && _p!['dono'] != true) Positioned(right: 0, top: 6 * u, child: redondo('opcoes', 'Opções', const Key('pj_opcoes'), _opcoes)),
      ]),
    );
  }

  List<Widget> _blocos(Map<String, dynamic> p, double u, double f) {
    final v = (p['vitrine'] as Map?) ?? const {}, liga = (v['divisao'] as Map?)?['trade'] as Map?, cla = p['cla'] as Map?;
    final setups = ((v['setups'] as List?) ?? const []).whereType<Map>().toList(), es = p['estat'] as Map?, h2h = p['h2h'] as Map?;
    final med = ((p['medalhas_batalha'] as List?) ?? const []).whereType<Map>().toList();
    final bio = '${p['bio'] ?? ''}'.trim(), titulo = '${p['titulo'] ?? ''}'.trim();
    Widget lado(Widget w, {double topo = 27}) => Padding(padding: EdgeInsets.only(top: topo * f, left: 60 * u, right: 60 * u), child: w);
    return [
      _cena(p, u),
      if (titulo.isNotEmpty) Padding(padding: EdgeInsets.fromLTRB(60 * u, 9 * u, 60 * u, 0), child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: FaixaTitulo(titulo.toUpperCase(), u: u * 1.12)))),
      if (bio.isNotEmpty) Padding(padding: EdgeInsets.fromLTRB(90 * u, 14 * u, 90 * u, 0), child: Text(bio, textAlign: TextAlign.center, style: rubik(36 * u, cor: _cinza))),
      if (p['restrito'] == true)
        lado(PainelPerfil(
          u: f * .82,
          child: Column(children: [
            Image.asset('assets/perfil/ic_cadeado.webp', height: 52 * f, filterQuality: FilterQuality.medium),
            SizedBox(height: 14 * f),
            Text('Este perfil é só para amigos.\nAdicione para ver a liga, o clã e o desempenho.', textAlign: TextAlign.center, style: rubik(27 * f, cor: const Color(0xFFC3D0DC))),
          ]),
        ))
      else ...[
        if (p['dono'] != true && (h2h != null || p['rel'] == 'amigos')) lado(_nosDois(p, h2h ?? const {}, f)),
        if (liga != null) lado(_faixa(f, Escudo.de(liga, tamanho: 84 * f), 'LIGA ${'${liga['nome']}'.toUpperCase()}', '${milhar((liga['trofeus'] as num?) ?? 0)} troféus', cor: const Color(0xFFCBA85F))),
        if (cla != null)
          lado(_faixa(f, BrasaoClan(brasao: cla['brasao'] as String?, tamanho: 58 * f), '${cla['nome']}'.toUpperCase(), 'Nível ${cla['nivel'] ?? 1} • ${cargosNome['${cla['cargo']}'] ?? 'Membro'}'), topo: liga == null ? 27 : 20),
        if (es != null) lado(_desempenho(es, f)),
        if (setups.isNotEmpty) ...[lado(_titulo('SETUPS NA MESA', f), topo: 25), lado(_setups(setups, f), topo: 11)],
        if (med.isNotEmpty) ..._conquistas(p, med, f, lado),
        if (liga == null && es == null && cla == null && med.isEmpty) Padding(padding: EdgeInsets.all(40 * f), child: Text('Este jogador escolheu não mostrar as estatísticas.', textAlign: TextAlign.center, style: rubik(28 * f, cor: _cinza))),
      ],
    ];
  }

  Widget _titulo(String t, double f, {String? fim}) => Row(children: [
        TextoOuro(t, tam: 27.5 * f, peso: FontWeight.w500),
        const Spacer(),
        if (fim != null) Text(fim, style: rubik(26 * f, cor: _cinza)),
      ]);

  /// O cenário que a pessoa escolheu, o medalhão com o rosto, o selo do nível e o nome (na arte, de y 177 a 722).
  Widget _cena(Map<String, dynamic> p, double u) {
    const y0 = 177.0, raio = 165.0, k = raio / 240;
    final personagem = p['personagem'] ?? _daFoto(p['avatar_img']);
    Widget linha(double y, double h, Widget w) => Positioned(left: 60 * u, right: 60 * u, top: (y - y0 - h / 2) * u, height: h * u, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: w)));
    final cenario = personagemDe(personagem)['cenario']!, desenhado = cenariosDesenhados.contains(cenario);
    return SizedBox(
      height: (724 - y0) * u,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, .6, 1], colors: [Colors.white, Colors.white, Colors.transparent]).createShader(r),
            child: CenarioPerfil(cenario, alinhamento: Alignment.topCenter, desenho: (calmo) => FundoMedalhao(u * 1125 / 924, 463 - (388 - y0) * 924 / 1125, calmo: calmo)),
          ),
        ),
        if (!desenhado) const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [.45, 1], colors: [Color(0x000F1F35), Color(0xB30F1F35)])))),
        if (!desenhado) Positioned.fill(child: CustomPaint(painter: _Raios(Offset(563 * u, (388 - y0) * u), u))),
        Positioned(left: (563 - raio) * u, top: (388 - raio - y0) * u, width: 2 * raio * u, height: 2 * raio * u, child: RostoMedalhao(personagem: personagem, pct: ((p['xp_pct'] as num?) ?? 0).toDouble().clamp(0.0, 1.0), u: u * k)),
        if (p['atividade'] == 'hoje')
          Positioned(
            key: const Key('pj_hoje'),
            left: (680 - 20.5) * u,
            top: (275 - 20.5 - y0) * u,
            child: Semantics(
              label: 'Jogou hoje',
              child: Container(
                width: 41 * u,
                height: 41 * u,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFD5AE5C), width: 4.5 * u), gradient: const RadialGradient(center: Alignment(-.2, -.3), colors: [Color(0xFF49E06C), Color(0xFF22B045)])),
              ),
            ),
          ),
        if (p['nivel'] != null) Positioned(left: (563 - 92.5 * k) * u, top: (533 - 68.5 * k - y0) * u, child: SeloNivel(u: u * k, nivel: p['nivel'])),
        linha(630, 92, TextoContorno('${p['nome']}', tam: 79 * u)),
        linha(693, 52, Text('@${p['usuario']}', style: rubik(42 * u, cor: const Color(0xFF4DB2F5)))),
      ]),
    );
  }

  static Object? _daFoto(Object? img) {
    try {
      return img is String && img.startsWith('pg:') ? jsonDecode(img.substring(3)) : null;
    } catch (_) {
      return null;
    }
  }

  // ---- o placar entre quem vê e quem é visto
  Widget _nosDois(Map p, Map h, double f) {
    int n(String k) => (h[k] as num?)?.toInt() ?? 0;
    final v = n('v'), d = n('d'), e = n('e');
    Widget pessoa(Object? img, String nome) => SizedBox(
          width: 190 * f,
          child: Column(children: [
            FotoMembro(img, tam: 110 * f),
            SizedBox(height: 5 * f),
            Text(nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(27 * f)),
          ]),
        );
    return CustomPaint(
      foregroundPainter: BrilhoBorda(f),
      child: Container(
        key: const Key('pj_nos_dois'),
        height: 228 * f,
        padding: EdgeInsets.all(4.5 * f),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(25 * f),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFD9B868), Color(0xFFA57F42)]),
          boxShadow: [BoxShadow(color: const Color(0x66EDBB5A), blurRadius: 20 * f)],
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(21 * f), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF183956), Color(0xFF13233E)])),
          child: Stack(children: [
            Positioned(left: 36 * f, top: 56 * f, child: pessoa(p['eu_img'], 'Você')),
            Positioned(right: 36 * f, top: 56 * f, child: pessoa(p['avatar_img'], '${p['nome']}')),
            Positioned(left: 0, right: 0, top: 16 * f, child: Center(child: TextoOuro('VOCÊS DOIS', tam: 28 * f, peso: FontWeight.w500))),
            Positioned(
              left: 228 * f,
              right: 228 * f,
              top: 72 * f,
              child: Column(children: [
                FittedBox(fit: BoxFit.scaleDown, child: TextoOuro('$v × $d', tam: 72 * f)),
                FittedBox(fit: BoxFit.scaleDown, child: Text(v + d + e == 0 ? 'ainda não jogaram' : 'partidas entre vocês', style: rubik(27 * f, cor: _cinza))),
                if (e > 0) Text('$e empate${e == 1 ? '' : 's'}', style: rubik(22 * f, cor: _cinza)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _faixa(double f, Widget arte, String titulo, String sub, {Color cor = _cinza}) => MolduraOuro(
        u: f * .82,
        padding: EdgeInsets.symmetric(horizontal: 26 * f),
        child: SizedBox(
          height: 103 * f,
          child: Row(children: [
            SizedBox(width: 86 * f, child: Center(child: arte)),
            SizedBox(width: 12 * f),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(fit: BoxFit.scaleDown, child: TextoOuro(titulo, tam: 29 * f)),
                FittedBox(fit: BoxFit.scaleDown, child: Text(sub, maxLines: 1, style: rubik(26 * f, cor: cor))),
              ]),
            ),
          ]),
        ),
      );

  Widget _desempenho(Map e, double f) {
    final taxa = (e['taxa'] as num?)?.toDouble(), v = (e['vitorias'] as num?)?.toInt() ?? 0, x = (e['derrotas'] as num?)?.toInt() ?? 0;
    return PainelPerfil(
      u: f * .82,
      padding: EdgeInsets.fromLTRB(27 * f, 16 * f, 27 * f, 18 * f),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _titulo('DESEMPENHO', f),
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Text(taxa == null || v + x == 0 ? '—' : '${taxa.round()}%', style: rubik(54 * f, p: FontWeight.w700, cor: perfilVerde)),
          SizedBox(width: 11 * f),
          Text('vitórias', style: rubik(38 * f, cor: perfilVerde)),
        ]),
        SizedBox(height: 5 * f),
        BarraVitorias(v: v, x: x, u: f * .9),
        SizedBox(height: 9 * f),
        v + x == 0
            ? Text('Ainda não jogou nenhuma batalha.', style: rubik(26 * f, cor: _cinza))
            : Row(children: [
                Text('${milhar(v)} ${v == 1 ? 'vitória' : 'vitórias'}', style: rubik(26 * f, cor: perfilVerde)),
                const Spacer(),
                Text('${milhar(x)} ${x == 1 ? 'derrota' : 'derrotas'}', style: rubik(26 * f, cor: perfilVermelho)),
              ]),
      ]),
    );
  }

  Widget _setups(List<Map> itens, double f) => Row(children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) SizedBox(width: 19 * f),
          Expanded(child: i < itens.length ? _setup(itens[i], f) : const SizedBox.shrink()),
        ],
      ]);

  Widget _setup(Map s, double f) {
    final id = '${s['id']}', bloco = SinalGrande.tem(id);
    return Container(
      height: 127 * f,
      padding: EdgeInsets.all(3 * f),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18 * f),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFD2B062), Color(0xFF93733C)]),
        boxShadow: [BoxShadow(color: const Color(0x66050B16), blurRadius: 9 * f, offset: Offset(0, 4 * f))],
      ),
      child: Container(
        padding: EdgeInsets.fromLTRB(8 * f, 9 * f, 8 * f, 0),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(15.5 * f), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF183753), Color(0xFF13223A)])),
        child: Column(children: [
          SizedBox(width: (bloco ? 84 : 116) * f, height: 64 * f, child: CustomPaint(painter: bloco ? SinalGrande(id, margem: .02) : GraficoCarta(id, tela: TelaGrafico.mini))),
          Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text('${s['nome']}', maxLines: 1, style: rubik(25.5 * f))))),
        ]),
      ),
    );
  }

  List<Widget> _conquistas(Map p, List<Map> med, double f, Widget Function(Widget, {double topo}) lado) {
    final (ok, total) = contarConquistas((p['conquistas'] as Map?) ?? const {}, med);
    return [
      lado(_titulo('CONQUISTAS', f, fim: '$ok de $total'), topo: 25),
      lado(Row(children: [for (final m in med) Expanded(child: Center(child: MedalhaBatalha(m, alt: 104 * f)))]), topo: 12),
    ];
  }

  // ---- o que dá para fazer: depende de já serem amigos
  Widget _rodape(Map<String, dynamic> p, double f) {
    final h = widget.h;
    Widget um(String t, String chave, CorLisa cor, VoidCallback aoTocar) => BotaoLiso(t, key: Key(chave), u: f, larg: 520, alt: 78, tam: 34, cor: cor, aoTocar: _ocupado ? null : aoTocar);
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF153149), Color(0xFF0E1F31)])),
      child: Column(children: [
        LinhaCla(alt: 8 * f),
        Padding(
          padding: EdgeInsets.fromLTRB(39 * f, 19 * f, 39 * f, 21 * f),
          child: switch (p['rel']) {
            'amigos' => Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                BotaoLiso(null, key: const Key('pj_falar'), u: f, larg: 79, alt: 78, cor: CorLisa.marinho, arte: 'assets/amigos/balao.webp', altArte: 41, rotulo: 'Conversar', aoTocar: _conversar),
                BotaoLiso('DESAFIAR', key: const Key('pj_desafiar'), u: f, larg: 295, alt: 78, tam: 36.5, cor: CorLisa.ouro, aoTocar: _desafiar),
              ]),
            'enviada' => Center(child: um('CANCELAR PEDIDO', 'pj_cancelar', CorLisa.azul, () => _mudar('/social/remover', {'h': h}, ok: 'Pedido cancelado.'))),
            'recebida' => Center(child: um('ACEITAR AMIZADE', 'pj_aceitar', CorLisa.verde, () => _mudar('/social/responder', {'h': h, 'aceitar': true}, ok: 'Agora vocês são amigos!'))),
            _ => Center(child: um('ADICIONAR AMIGO', 'pj_adicionar', CorLisa.ouro, () => _mudar('/social/pedir', {'usuario': '${p['usuario']}'}))),
          },
        ),
      ]),
    );
  }

  // ---- opções
  void _folha(List<Widget> Function(BuildContext ctx) itens) => showModalBottomSheet<void>(
        context: context,
        backgroundColor: const Color(0xFF17324A),
        isScrollControlled: true,
        builder: (ctx) => SafeArea(child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [const SizedBox(height: 12), ...itens(ctx), const SizedBox(height: 8)]))),
      );

  void _opcoes() {
    final p = _p!, nome = '${p['nome']}';
    _folha((ctx) {
      Widget item(IconData ic, String t, VoidCallback f, {Color? cor}) => ListTile(
            leading: Icon(ic, color: cor ?? claOuroLetra),
            title: Text(t, style: rubik(16, cor: cor ?? Colors.white)),
            onTap: () {
              Navigator.of(ctx).pop();
              f();
            },
          );
      return [
        item(Icons.flag_rounded, 'Denunciar perfil', _denunciar),
        if (p['rel'] == 'amigos')
          item(Icons.person_remove_rounded, 'Desfazer amizade', () async {
            if (await _confirma('DESFAZER AMIZADE?', '$nome sai da sua lista de amigos.', 'DESFAZER')) await _mudar('/social/remover', {'h': widget.h}, ok: 'Amizade desfeita.');
          }),
        item(Icons.block_rounded, 'Bloquear', () async {
          if (!await _confirma('BLOQUEAR ${nome.toUpperCase()}?', 'Vocês deixam de ver um ao outro.', 'BLOQUEAR')) return;
          if (await _post('/social/bloquear', {'h': widget.h}) && mounted) _seguir((nav) => aviso(nav.context, 'Jogador bloqueado.'));
        }, cor: const Color(0xFFF2716A)),
      ];
    });
  }

  Future<bool> _confirma(String titulo, String texto, String sim) => perguntarCla(context, titulo: titulo, corpo: Text(texto, textAlign: TextAlign.center, style: rubik(16)), sim: sim, cor: CorBotao.vermelho);

  void _denunciar() {
    const motivos = {'nome': 'Nome ou foto ofensivos', 'bio': 'Biografia ofensiva', 'golpe': 'Golpe, spam ou divulgação', 'trapaca': 'Trapaça nos jogos', 'outro': 'Outro motivo'};
    _folha((ctx) => [
          Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 6), child: Text('POR QUE DENUNCIAR?', style: rubik(17, p: FontWeight.w600, cor: claOuroLetra))),
          for (final m in motivos.entries)
            ListTile(
              title: Text(m.value, style: rubik(16)),
              onTap: () {
                Navigator.of(ctx).pop();
                _post('/social/denunciar', {'h': widget.h, 'motivo': m.key});
              },
            ),
        ]);
  }
}

/// A luz dourada que sai de trás do medalhão, por cima do cenário.
class _Raios extends CustomPainter {
  const _Raios(this.o, this.u);
  final Offset o;
  final double u;

  @override
  void paint(Canvas c, Size s) {
    c.clipRect(Offset.zero & s);
    final area = Rect.fromCircle(center: o, radius: 330 * u);
    c.drawCircle(o, 330 * u, Paint()..shader = const RadialGradient(colors: [Color(0x80E8C468), Color(0x59E8C468), Color(0x14E8C468), Color(0x00E8C468)], stops: [0, .5, .72, 1]).createShader(area));
    final luz = Paint()..shader = const RadialGradient(colors: [Color(0x66F0CE78), Color(0x4DF0CE78), Color(0x00F0CE78)], stops: [0, .5, 1]).createShader(area);
    for (var i = 0; i < 14; i++) {
      final a = -math.pi / 2 + i * math.pi / 7, l = i.isEven ? .085 : .05;
      c.drawPath(Path()..moveTo(o.dx, o.dy)..lineTo(o.dx + math.cos(a - l) * 330 * u, o.dy + math.sin(a - l) * 330 * u)..lineTo(o.dx + math.cos(a + l) * 330 * u, o.dy + math.sin(a + l) * 330 * u)..close(), luz);
    }
  }

  @override
  bool shouldRepaint(_Raios v) => v.o != o || v.u != u;
}
