import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Semantics, Text;

import 'aviso.dart';
import 'idioma/pecas.dart';

import 'animacoes.dart' show Pressionavel;
import 'api.dart';
import 'colecao.dart' show ColecaoTela;
import 'cla/cla_arte.dart' show BrasaoClan;
import 'cla/cla_tema.dart' show cargosNome;
import 'conquistas_batalha.dart' show ConquistasBatalhaTela;
import 'escudo.dart';
import 'home.dart' show claLiberado, nivelCla;
import 'cabecalho.dart' show FaixaCenario;
import 'conta.dart' show ContaTela;
import 'corpo_inteiro.dart' show CorpoDanca, posesDanca;
import 'pecas_ouro.dart' show PainelOuro, TopoOuro, VoltarOuro;
import 'perfil_pecas.dart';
import 'personagem/cenario.dart';
import 'perfil_figuras.dart';
import 'personagem/aro_vip.dart' show ArteVip, temVip;
import 'personagem/editor_pecas.dart' show FundoPalco;
import 'personagem/editor_personagem.dart';
import 'personagem/personagem.dart';
import 'sem_conexao.dart';
import 'toque.dart';

/// O Meu Perfil ocupa a tela toda (sem o cabeçalho geral): tem o próprio topo.
Route<void> rotaPerfil(Api api) =>
    MaterialPageRoute(builder: (_) => PerfilTela(api: api));

/// Meu Perfil, montado nas medidas da arte aprovada (largura 1125). Dados de `GET /perfil`; nada de XP, troféus ou conquistas é editável aqui.
class PerfilTela extends StatefulWidget {
  const PerfilTela({super.key, required this.api});
  final Api api;

  @override
  State<PerfilTela> createState() => _PerfilTelaState();
}

class _PerfilTelaState extends State<PerfilTela> {
  Map<String, dynamic>? _d;
  bool _caiu = false, _abrindo = false;
  String? _motivo;
  Map? _cla; // o clã do jogador (de `/clas/meu`)
  bool _claLido = false; // a leitura deu certo: sem `_cla`, é porque não tem clã

  /// O último perfil visto nesta sessão: a tela abre com ele na hora e se atualiza quando o servidor responde. Só vale para a mesma conta.
  static ({String conta, Map<String, dynamic> d, Map? cla, bool claLido, Object? avatar})? _ultimo;

  void _guardar() {
    final conta = widget.api.tokenAtual?.call();
    if (conta != null && conta.isNotEmpty && _d != null) _ultimo = (conta: conta, d: _d!, cla: _cla, claLido: _claLido, avatar: avatarSalvo.value);
  }

  void _lembrar() {
    final g = _ultimo, novo = avatarSalvo.value;
    if (g == null || g.conta != widget.api.tokenAtual?.call()) return;
    _d = identical(novo, g.avatar) || novo == null ? g.d : {...g.d, 'personagem': novo}; // trocou o avatar em outra tela
    _cla = g.cla;
    _claLido = g.claLido;
  }

  @override
  void initState() {
    super.initState();
    _lembrar();
    avatarSalvo.addListener(_trocouAvatar);
    _carregar();
  }

  @override
  void dispose() {
    avatarSalvo.removeListener(_trocouAvatar);
    super.dispose();
  }

  Future<void> _lerCla() async {
    try {
      final r = await widget.api.get('/clas/meu');
      if (!mounted) return;
      setState(() => (_cla = r['cla'] as Map?, _claLido = r.containsKey('cla')));
      _guardar();
    } catch (_) {} // sem resposta, o cartão do clã fica só com o nome da área
  }

  Future<void> _carregar() async {
    _lerCla();
    try {
      final salvo = avatarSalvo.value, r = await widget.api.get('/perfil');
      // um avatar salvo depois deste pedido vale mais do que a resposta dele
      if (!identical(salvo, avatarSalvo.value)) r['personagem'] = avatarSalvo.value;
      if (!mounted) return;
      setState(() => (_d = r, _caiu = false));
      _guardar();
    } catch (e) {
      if (mounted) setState(() => (_caiu = true, _motivo = motivoDoServidor(e)));
    }
  }

  /// O avatar que acabou de ser salvo aparece na hora, sem o antigo no meio.
  void _trocouAvatar() {
    if (mounted && _d != null && avatarSalvo.value != null) setState(() => _d = {..._d!, 'personagem': avatarSalvo.value});
  }

  /// O lápis do banner: escolhe o cenário de trás do avatar. Aparece na hora e é salvo ao fechar a folha.
  Future<void> _cenario() async {
    if (_abrindo || _d == null) return;
    _abrindo = true;
    try {
      final r = await widget.api.get('/perfil/personagem');
      final abas = (((r['catalogo'] as Map?)?['abas'] as List?) ?? const []).whereType<Map>();
      final itens = ((abas.where((a) => a['id'] == 'cenario').firstOrNull?['itens'] as List?) ?? const []).cast<Map<String, dynamic>>();
      if (!mounted) return;
      if (itens.isEmpty) return avisar(context, 'Os cenários não estão disponíveis agora. Tente de novo.', tom: TomAviso.erro);
      final antes = _d!['personagem'], cfg = personagemDe(r['personagem'] ?? antes);
      var id = cfg['cenario']!;
      await escolherCenario(context, widget.api, itens: itens, cfg: cfg, atual: () => id, livre: (it) => it['liberado'] != false && it['disponivel'] != false, aoErro: (e) => mounted ? avisar(context, e, tom: TomAviso.erro) : null, aoEscolher: (novo) {
        id = novo;
        if (mounted) setState(() => _d = {..._d!, 'personagem': {...cfg, 'cenario': novo}});
      });
      if (id == cfg['cenario']) return;
      try {
        await salvarPersonagem(widget.api, {...cfg, 'cenario': id});
      } catch (_) {
        if (mounted) setState(() => _d = {..._d!, 'personagem': antes});
        rethrow;
      }
    } catch (e) {
      if (mounted) avisar(context, '$e', tom: TomAviso.erro);
    } finally {
      _abrindo = false;
    }
  }

  Future<void> _abrir(Widget t) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => t));
    if (mounted) _carregar();
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      backgroundColor: const Color(0xFF0C2250),
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, .5, 1], colors: [Color(0xFF163062), Color(0xFF12306A), Color(0xFF0B1F4A)])),
        child: MediaQuery.withNoTextScaling(
          child: LayoutBuilder(builder: (context, c) {
            final u = math.min(c.maxWidth, 520.0) / 1125;
            return Column(children: [
              TopoOuro(u: u * 1125 / 1449, alt: 190, filhos: [
                Positioned(left: 64 * u * 1125 / 1449, top: 30 * u * 1125 / 1449, child: VoltarOuro(key: const Key('perfil_voltar'), u: u * 1125 / 1449, tam: 112)),
                Positioned.fill(child: Center(child: Semantics(header: true, child: TextoOuro('MEU PERFIL', tam: 60 * u, peso: FontWeight.w700)))),
              ]),
              Expanded(
                child: d == null
                    ? (_caiu ? SemConexao(aoTentar: _carregar, motivo: _motivo) : const Center(child: CircularProgressIndicator(color: ouroMedio)))
                    : LayoutBuilder(builder: (_, z) => RefreshIndicator(onRefresh: _carregar, child: SingleChildScrollView(physics: const AlwaysScrollableScrollPhysics(), child: Center(child: SizedBox(width: 1125 * u, child: _tela(d, u, z.maxHeight)))))),
              ),
            ]);
          }),
        ),
      ),
    );
  }

  /// Tudo em uma tela só: o cenário com o personagem cresce no que sobra da altura; em tela baixa demais, rola um pouco.
  Widget _tela(Map d, double u, double alto) {
    const resto = 850.0;
    final livre = alto / u - resto, cena = livre.clamp(760.0, 1060.0), folga = ((livre - cena) / 5).clamp(0.0, 60.0);
    Widget vao(double h) => SizedBox(height: (h + folga) * u);
    Widget lado(Widget w) => Padding(padding: EdgeInsets.symmetric(horizontal: 50 * u), child: w);
    return Column(children: [
      SizedBox(height: cena * u, child: _cena(d, u, cena)),
      vao(28),
      lado(Row(children: [
        if (d['liga'] is Map) ...[Expanded(child: _cartaoLiga(d['liga'] as Map, u)), SizedBox(width: 32 * u)],
        Expanded(child: _cartaoCla(d, u)),
      ])),
      vao(28),
      lado(_desempenho(d, u)),
      vao(32),
      lado(Row(children: [
        Expanded(child: _botao('perfil_colecao', Icons.style_rounded, 'MINHA COLEÇÃO', u, () => _abrir(ColecaoTela(api: widget.api)))),
        SizedBox(width: 32 * u),
        Expanded(child: _botao('perfil_conquistas', Icons.workspace_premium_rounded, 'CONQUISTAS', u, () => _abrir(ConquistasBatalhaTela(api: widget.api)))),
      ])),
      vao(34),
    ]);
  }

  /// Quanto do nível já foi feito (0 a 1).
  double _xp(Map d) {
    final nv = (d['nivel'] as Map?) ?? const {};
    return nv['maximo'] == true ? 1.0 : ((nv['pct'] as num?) ?? 0).toDouble().clamp(0.0, 1.0);
  }

  // ---- o personagem de corpo inteiro no cenário dele, com o nome ao lado
  Widget _cena(Map d, double u, double alt) {
    final cfg = personagemDe(d['personagem']), nv = (d['nivel'] as Map?) ?? const {}, pct = _xp(d), usuario = '${d['usuario'] ?? ''}';
    const pose = 1;
    final p = posesDanca[pose], corpo = math.min(alt * .8, 780.0), k = corpo / p.alt, chao = alt - 70; // k: pontos da tela por ponto da pose
    final esq = 305 - p.pes.dx * k, topo = chao - p.pes.dy * k;
    void editar() => _abrir(EditorPersonagem(api: widget.api, xp: pct, inicial: d['personagem']));
    Widget linha(double h, Widget w) => SizedBox(height: h * u, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: w)));
    return FaixaCenario(
      v: u,
      curva: 56,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: CenarioPerfil(cfg['cenario']!, key: const Key('perfil_banner'), alinhamento: Alignment.bottomCenter, desenho: (calmo) => FundoPalco(u, calmo: calmo))),
        // escurece atrás do nome, para ler em qualquer cenário
        const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(center: Alignment(.5, -.55), radius: .75, colors: [Color(0xC0071A45), Color(0x8C071A45), Color(0x00071A45)], stops: [0, .5, 1])))),
        if (temVip(cfg))
          Positioned(left: (esq + p.rosto.dx * k - 290) * u, top: (topo + p.rosto.dy * k - 290) * u, child: IgnorePointer(child: ArteVip(lado: 580 * u))),
        // a sombra no chão
        Positioned(
          left: (305 - 170) * u,
          top: (chao - 22) * u,
          width: 340 * u,
          height: 30 * u,
          child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.all(Radius.elliptical(170 * u, 15 * u)), color: const Color(0x80030A1C), boxShadow: [BoxShadow(color: const Color(0x99030A1C), blurRadius: 22 * u, spreadRadius: 6 * u)])),
        ),
        Positioned(
          left: esq * u,
          top: topo * u,
          width: p.larg * k * u,
          height: p.alt * k * u,
          child: Toque(key: const Key('perfil_avatar'), behavior: HitTestBehavior.opaque, onTap: editar, child: Semantics(button: true, label: 'Editar avatar', child: CorpoDanca(pose, avatar: 'pg:${jsonEncode(cfg)}'))),
        ),
        Positioned(
          left: 590 * u,
          right: 50 * u,
          top: 46 * u,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            linha(58, _Placa(u: u, larg: 210, alt: 56, child: Text('NÍVEL ${nv['nivel'] ?? '—'}', key: const Key('perfil_nivel'), style: rubik(31 * u, p: FontWeight.w600, cor: const Color(0xFFF6DC93))))),
            SizedBox(height: 14 * u),
            linha(84, TextoContorno('${d['nome'] ?? 'Jogador'}', tam: 68 * u)),
            linha(
                48,
                usuario.isEmpty
                    ? Toque(key: const Key('perfil_usuario'), onTap: () => _abrir(ContaTela(api: widget.api)), child: Text('Escolha seu nome de usuário', style: rubik(32 * u, cor: const Color(0xFF7CC8FF))))
                    : Text('@$usuario', style: rubik(34 * u, cor: const Color(0xFF7CC8FF)))),
            SizedBox(height: 12 * u),
            if ('${d['titulo'] ?? ''}'.isNotEmpty) ...[linha(55, FaixaTitulo('${d['titulo']}'.toUpperCase(), u: u)), SizedBox(height: 14 * u)],
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 30 * u),
              child: SizedBox(
                height: 40 * u,
                child: Stack(alignment: Alignment.center, children: [
                  _barra(pct, u, alt: 40),
                  FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(nv['maximo'] == true ? '${milhar((d['xp'] as num?) ?? 0)} XP · nível máximo' : '${milhar((d['xp'] as num?) ?? 0)} / ${milhar((nv['xp_proximo'] as num?) ?? 0)} XP',
                          style: rubik(28 * u, p: FontWeight.w600, sombra: [Shadow(color: const Color(0xE6301C00), blurRadius: 6 * u), Shadow(color: const Color(0xB3301C00), offset: Offset(0, 2 * u), blurRadius: 3 * u)]))),
                ]),
              ),
            ),
          ]),
        ),
        // o pincel troca o avatar; o lápis, o cenário
        Positioned(right: 50 * u, top: (alt - 280) * u, child: BotaoRedondo(key: const Key('perfil_pincel'), u: u * 82 / 98, icone: Icons.brush_rounded, rotulo: 'Editar avatar', aoTocar: editar)),
        Positioned(right: 50 * u, top: (alt - 180) * u, child: BotaoRedondo(key: const Key('perfil_cenario'), u: u * 82 / 98, icone: Icons.edit_rounded, rotulo: 'Trocar o cenário do perfil', aoTocar: _cenario)),
      ]),
    );
  }

  // ---- liga e clã: só informação, cada um tem a própria tela no menu e na tela inicial
  /// O brasão sai para fora, por cima da borda do cartão.
  Widget _cartao(double u, {Key? key, required Widget brasao, required List<Widget> filhos}) => SizedBox(
        key: key,
        height: 286 * u,
        child: Stack(alignment: Alignment.topCenter, children: [
          Positioned.fill(
            top: 60 * u,
            child: PainelOuro(
              u: u,
              borda: 4,
              raio: 26,
              fio: true,
              child: Padding(padding: EdgeInsets.fromLTRB(30 * u, 74 * u, 30 * u, 18 * u), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: filhos)),
            ),
          ),
          SizedBox(height: 130 * u, child: Center(child: brasao)),
        ]),
      );

  Widget _cabe(Widget w) => FittedBox(fit: BoxFit.scaleDown, child: w);

  Widget _cartaoLiga(Map l, double u) => _cartao(u, key: const Key('perfil_liga'), brasao: Escudo.de(l, tamanho: 134 * u), filhos: [
        _cabe(Text(tr('${l['nome'] ?? ''}').toUpperCase(), maxLines: 1, style: rubik(36 * u, p: FontWeight.w600))),
        SizedBox(height: 2 * u),
        _cabe(Text('${milhar((l['trofeus'] as num?) ?? 0)} troféus', maxLines: 1, style: rubik(29 * u, cor: perfilCinza))),
        SizedBox(height: 12 * u),
        _barra(((l['pct'] as num?) ?? 0).toDouble(), u, alt: 18),
      ]);

  /// Quebra o nome comprido no espaço mais perto do meio, para as duas linhas ficarem parecidas.
  static String _duasLinhas(String t) {
    int? meio;
    for (var i = 0; i < t.length; i++) {
      if (t[i] == ' ' && (meio == null || (i - t.length / 2).abs() < (meio - t.length / 2).abs())) meio = i;
    }
    return meio == null ? t : t.replaceRange(meio, meio + 1, '\n');
  }

  /// Antes do nível mínimo diz quando abre; enquanto o servidor não responde, só o nome da área.
  Widget _cartaoCla(Map d, double u) {
    final c = _cla, livre = c != null || claLiberado(((d['nivel'] as Map?)?['nivel'] as num?)?.toInt());
    final (nome, sub) = c != null
        ? ('${c['nome'] ?? ''}'.toUpperCase(), cargosNome['${c['meu_cargo']}'] ?? '')
        : !livre
            ? ('CLÃ', 'Abre no nível $nivelCla')
            : _claLido
                ? ('SEM CLÃ', 'Entre em um pelo menu Clã')
                : ('CLÃ', '');
    final brasao = BrasaoClan(brasao: c == null ? 'espadas' : c['brasao'] as String?, tamanho: 108 * u);
    return _cartao(u, key: const Key('perfil_cla'), brasao: c == null ? Opacity(opacity: .6, child: brasao) : brasao, filhos: [
      Flexible(child: Text(nome.length > 16 ? _duasLinhas(nome) : nome, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: rubik((nome.length > 16 ? 31 : 36) * u, p: FontWeight.w600))),
      if (sub.isNotEmpty) ...[SizedBox(height: 4 * u), _cabe(Text(sub, maxLines: 1, style: rubik(29 * u, cor: const Color(0xFFE6BE6A))))],
    ]);
  }

  Widget _barra(double v, double u, {required double alt}) => Container(
        width: double.infinity,
        height: alt * u,
        padding: EdgeInsets.all(2 * u),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(alt / 2 * u), color: const Color(0xFF10275A), border: Border.all(color: const Color(0xFFB18432), width: 2 * u)),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: v.clamp(0.0, 1.0)),
          duration: const Duration(milliseconds: 1200),
          curve: Curves.easeOutCubic,
          builder: (_, x, __) => FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: x,
            child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(alt / 2 * u), gradient: const LinearGradient(colors: [Color(0xFFDB9E36), Color(0xFFF8DC73), Color(0xFFE6AF3F)]))),
          ),
        ),
      );

  // ---- os números das batalhas
  Widget _desempenho(Map d, double u) {
    final e = (d['estat'] as Map?) ?? const {}, t = (d['desempenho'] as Map?) ?? const {};
    final taxa = (e['taxa'] as num?)?.toDouble();
    final v = (e['vitorias'] as num?)?.toInt() ?? 0, x = (e['derrotas'] as num?)?.toInt() ?? 0;
    String pct(num v) => '${v > 0 ? '+' : v < 0 ? '-' : ''}${v.abs().toStringAsFixed(1).replaceAll('.', ',')}%';
    Widget quadro(String nome, num? v, String Function(num) f) => Expanded(
          child: Container(
            height: 98 * u,
            padding: EdgeInsets.symmetric(horizontal: 10 * u),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16 * u), color: const Color(0xFF1A3569), border: Border.all(color: const Color(0xFF385893), width: 2.5 * u)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              _cabe(Text(nome, maxLines: 1, style: rubik(27 * u, cor: perfilCinza))),
              _cabe(Text(v == null ? '—' : f(v), maxLines: 1, style: rubik(34 * u, p: FontWeight.w600, cor: v == null ? Colors.white : v < 0 ? perfilVermelho : perfilVerde))),
            ]),
          ),
        );
    final vao = SizedBox(width: 18 * u);
    return Stack(alignment: Alignment.topCenter, children: [
      Padding(
        padding: EdgeInsets.only(top: 30 * u),
        child: PainelOuro(
          u: u,
          borda: 4,
          raio: 26,
          fio: true,
          child: Padding(
            padding: EdgeInsets.fromLTRB(32 * u, 42 * u, 32 * u, 28 * u),
            child: Column(children: [
              TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: taxa ?? 0),
                  duration: const Duration(milliseconds: 1100),
                  curve: Curves.easeOutCubic,
                  builder: (_, t, __) => Text(taxa == null ? '— vitórias' : '${t.round()}% vitórias', style: rubik(38 * u, p: FontWeight.w600, cor: perfilVerde))),
              SizedBox(height: 8 * u),
              BarraVitorias(v: v, x: x, u: u),
              SizedBox(height: 6 * u),
              v + x == 0
                  ? _cabe(Text('Jogue sua primeira batalha para ver seus números.', style: rubik(28 * u, cor: perfilCinza)))
                  : Row(children: [
                      Text('${milhar(v)} ${v == 1 ? 'vitória' : 'vitórias'}', style: rubik(28 * u, cor: perfilCinza)),
                      const Spacer(),
                      Text('${milhar(x)} ${x == 1 ? 'derrota' : 'derrotas'}', style: rubik(28 * u, cor: perfilCinza)),
                    ]),
              SizedBox(height: 14 * u),
              Row(children: [
                quadro('Lucro', t['lucro'] as num?, (v) => '${v > 0 ? '+' : v < 0 ? '-' : ''}T\$ ${milhar(v.abs())}'),
                vao,
                quadro('Média', t['ret_medio'] as num?, pct),
                vao,
                quadro('Melhor', (t['melhor'] as Map?)?['ret'] as num?, pct),
                vao,
                quadro('Pior', (t['pior'] as Map?)?['ret'] as num?, pct),
              ]),
            ]),
          ),
        ),
      ),
      _Placa(u: u, larg: 340, alt: 62, child: TextoOuro('DESEMPENHO', tam: 34 * u)),
    ]);
  }

  Widget _botao(String chave, IconData icone, String nome, double u, VoidCallback aoTocar) => Semantics(
        button: true,
        label: nome,
        child: Pressionavel(
          key: Key(chave),
          aoTocar: aoTocar,
          child: Container(
            height: 92 * u,
            padding: EdgeInsets.symmetric(horizontal: 22 * u),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18 * u),
              border: Border.all(color: const Color(0xFFFBE9AE), width: 2.5 * u),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, .5, .52, 1], colors: [Color(0xFFF9DA7B), Color(0xFFEDBC48), Color(0xFFE6B141), Color(0xFFD39630)]),
              boxShadow: [BoxShadow(color: const Color(0xFF9D6D21), offset: Offset(0, 5 * u))],
            ),
            child: _cabe(Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icone, size: 50 * u, color: const Color(0xFF3B270A)),
              SizedBox(width: 14 * u),
              Text(nome, maxLines: 1, style: rubik(36 * u, p: FontWeight.w600, cor: const Color(0xFF3B270A))),
            ])),
          ),
        ),
      );
}

/// Placa azul-noite de pontas chanfradas e borda dourada (o nível e o nome do quadro).
class _Placa extends StatelessWidget {
  const _Placa({required this.u, required this.larg, required this.alt, required this.child});
  final double u, larg, alt;
  final Widget child;
  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _PintorPlaca(u),
        child: SizedBox(width: larg * u, height: alt * u, child: Padding(padding: EdgeInsets.symmetric(horizontal: alt * .5 * u), child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: child)))),
      );
}

class _PintorPlaca extends CustomPainter {
  const _PintorPlaca(this.u);
  final double u;
  @override
  void paint(Canvas c, Size s) {
    final k = s.height * .42, a = Offset.zero & s;
    final p = Path()
      ..moveTo(k, 0)
      ..lineTo(s.width - k, 0)
      ..lineTo(s.width, s.height / 2)
      ..lineTo(s.width - k, s.height)
      ..lineTo(k, s.height)
      ..lineTo(0, s.height / 2)
      ..close();
    Paint deg(List<Color> l) => Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: l).createShader(a);
    c.drawPath(p, deg(const [Color(0xFF1D4386), Color(0xFF12295A)]));
    c.drawPath(p, deg(const [Color(0xFFF0CF7F), Color(0xFFB58634)])..style = PaintingStyle.stroke..strokeWidth = 4 * u..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_PintorPlaca o) => o.u != u;
}
