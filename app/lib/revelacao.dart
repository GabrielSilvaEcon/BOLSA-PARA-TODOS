import 'dart:math';

import 'package:flutter/material.dart' hide Text;

import 'idioma/pecas.dart';
import 'package:flutter/services.dart';

import 'api.dart' show Api;
import 'cofres.dart' show coresCofre, nomesCofre;
import 'colecao.dart' show ColecaoTela, usarItemColecao;
import 'efeitos_home.dart' show Efeitos;
import 'previa_item.dart';
import 'mesa_pecas.dart' show BarraCopiasMesa, BotaoOuroMesa, TituloMesa, brancoMesa, cinzaAzul, letraMesa, ouroMesa;
import 'monitor_setup.dart';
import 'som.dart';

/// O que a pessoa ganhou. Cada tipo tem a sua animação: cartas chegam viradas e a da frente vira; T$ é uma pilha que cresce e jorra moedas;
/// Ticker Coins são cristais que se juntam; o visual do avatar sai da sombra sob um holofote; o visual da batalha liga como uma tela.
enum TipoPremio { ts, tc, cartas, avatar, item }

class Premio {
  const Premio(this.tipo, {this.valor = 0, this.nome = '', this.raridade, this.previa, this.itemId, this.dados = const {}});
  final TipoPremio tipo;
  final int valor;
  final String nome;
  final String? raridade; // só dos itens de visual
  final Map<String, dynamic>? previa; // o desenho do item, como na Loja
  final String? itemId; // o item na coleção (avatar e item)
  final Map dados; // cartas: {id, nome, n, frag, custo, nivel, liberou, dono, carta}

  bool get nova => dados['liberou'] == true;
  int get _tem => ((dados['frag'] as num?) ?? 0).toInt();
  int get _custo => ((dados['custo'] as num?) ?? 0).toInt();
  int get _nivel => ((dados['nivel'] as num?) ?? 1).toInt();
  Map<String, dynamic> get _setup => {'id': dados['id'], 'nome': nome, ...?(dados['carta'] as Map?)?.cast<String, dynamic>(), 'frag': null, 'custo': null}; // a barra já aparece embaixo
  bool get pronta => tipo == TipoPremio.cartas && !nova && dados['dono'] == true && _custo > 0 && _tem >= _custo;

  Color get cor => switch (tipo) {
        TipoPremio.ts => const Color(0xFF4FD98A),
        TipoPremio.tc => const Color(0xFFC46BFF),
        TipoPremio.cartas => nova ? const Color(0xFFFFC83D) : const Color(0xFF4DA3FF), // as cartas não têm raridade: azul da moldura; dourado quando é nova
        _ => coresCofre[raridade] ?? const Color(0xFF7FB6F5),
      };

  static Premio _visual(TipoPremio t, Map m) => Premio(t, nome: '${m['nome'] ?? 'Visual novo'}', raridade: m['raridade'] as String?, previa: (m['previa'] as Map?)?.cast<String, dynamic>(), itemId: m['item_id'] as String?);

  /// Uma carta nova dada de presente.
  static Premio cartaNova(Map s) => Premio(TipoPremio.cartas, valor: 1, nome: '${s['nome'] ?? 'Setup'}', dados: {'id': s['id'], 'liberou': true, 'carta': s});

  /// Lê a resposta do servidor (cofre, caminho da liga, Passe ou medalha). O mais especial fica por último.
  static List<Premio> da(Map r) {
    int n(Object? v) => (v as num?)?.toInt() ?? 0;
    final tipo = r['tipo'], valor = n(r['valor']), frag = r['fragmentos'];
    final cartas = frag is Map
        ? Premio(TipoPremio.cartas, valor: n(frag['n']), nome: '${frag['nome'] ?? 'Setup'}', dados: frag)
        : tipo == 'fragmentos'
            ? Premio(TipoPremio.cartas, valor: valor, nome: '${r['nome'] ?? 'Setup'}')
            : null;
    final ts = n(r['ts']) > 0 ? n(r['ts']) : (tipo == 'ts' ? valor : 0);
    final tc = tipo == 'tc' || (tipo == null && ts == 0) ? valor : 0;
    return [
      if (ts > 0) Premio(TipoPremio.ts, valor: ts),
      if (tc > 0) Premio(TipoPremio.tc, valor: tc),
      if (cartas != null && !cartas.nova) cartas,
      if (r['avatar'] is Map) _visual(TipoPremio.avatar, r['avatar'] as Map),
      if (tipo == 'avatar') _visual(TipoPremio.avatar, r),
      if (r['golpe'] is Map) _visual(TipoPremio.item, r['golpe'] as Map),
      if (tipo == 'item') _visual(TipoPremio.item, r),
      if (cartas != null && cartas.nova) cartas,
    ];
  }
}

/// Mostra cada prêmio com a animação dele; com mais de um, termina com o resumo. [abrirMesa] aparece quando há carta nova ou pronta para evoluir.
/// Com [api], um visual ganho traz "Usar agora" e "Ver na coleção".
Future<void> revelarPremios(BuildContext context, List<Premio> premios, {VoidCallback? abrirMesa, Api? api}) async {
  if (premios.isEmpty) return;
  final visual = api == null ? null : premios.where((p) => p.itemId != null).lastOrNull;
  final saida = await showGeneralDialog<String>(
    context: context,
    barrierColor: const Color(0xF5050A1C),
    transitionDuration: const Duration(milliseconds: 220),
    transitionBuilder: (_, a, __, f) => FadeTransition(opacity: a, child: f),
    pageBuilder: (_, __, ___) => RevelacaoTela(premios: premios, temMesa: abrirMesa != null, visual: visual),
  );
  if (saida == 'mesa') abrirMesa?.call();
  if (visual == null || !context.mounted) return;
  if (saida == 'usar') {
    String aviso;
    try {
      await usarItemColecao(api!, visual.itemId!);
      Som.tocar('ativar');
      aviso = '${visual.nome} em uso.';
    } catch (e) {
      aviso = '$e'.replaceFirst('Exception: ', '');
    }
    if (context.mounted) ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(aviso)));
  } else if (saida == 'colecao') {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ColecaoTela(api: api!, aba: abaDaColecao(visual.previa))));
  }
}

/// Em que aba da coleção mora o item desta prévia.
String abaDaColecao(Map<String, dynamic>? previa) => switch (previa?['tipo']) { 'velas' => 'velas', 'fundo' => 'fundo_batalha', 'golpe' => 'golpe', 'comemoracao' => 'fundo_batalha', _ => previa?['campo'] == 'cenario' ? 'cenario' : 'avatar' };

class RevelacaoTela extends StatefulWidget {
  const RevelacaoTela({super.key, required this.premios, this.temMesa = false, this.visual});
  final List<Premio> premios;
  final bool temMesa;

  /// O visual que dá para usar na hora.
  final Premio? visual;

  @override
  State<RevelacaoTela> createState() => _RevelacaoTelaState();
}

class _RevelacaoTelaState extends State<RevelacaoTela> with TickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 3000))..addListener(_marcos);
  late final _giro = AnimationController(vsync: this, duration: const Duration(seconds: 14));
  int _i = 0, _marco = 0;
  bool _comecou = false, _pulou = false;

  bool get _resumo => _i >= widget.premios.length;
  Premio get _p => widget.premios[_i];
  bool get _ultimo => _resumo || (widget.premios.length == 1);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_comecou) return;
    _comecou = true;
    if (Efeitos.ligados(context)) _giro.repeat();
    _tocar();
  }

  void _tocar() {
    _marco = 0;
    _pulou = false;
    if (Efeitos.ligados(context)) {
      _a.duration = Duration(milliseconds: _resumo ? 1100 : 3000);
      _a.forward(from: 0);
    } else {
      _a.value = 1;
    }
  }

  /// Os sons de cada animação, na hora certa: (momento, som). O golpe da revelação também vibra.
  List<(double, String)> get _trilha => _resumo
      ? const [(0.05, 'recorde')]
      : switch (_p.tipo) {
          TipoPremio.cartas => [for (var k = 0; k < min(_p.valor, 5); k++) (0.03 + k * 0.05, 'tique'), (0.36, _p.nova ? 'recorde' : 'ativar'), if (_p.pronta) (0.8, 'sino')],
          TipoPremio.ts => const [(0.05, 'moeda'), (0.15, 'moeda'), (0.25, 'moeda'), (0.33, 'recorde'), (0.6, 'moeda')],
          TipoPremio.tc => const [(0.04, 'seq_2'), (0.16, 'seq_3'), (0.33, 'recorde')],
          TipoPremio.avatar => const [(0.04, 'sino'), (0.36, 'ativar'), (0.6, 'recorde')],
          TipoPremio.item => const [(0.04, 'tique'), (0.22, 'ativar'), (0.45, 'recorde')],
        };

  void _marcos() {
    final t = _trilha;
    if (_pulou) return;
    while (_marco < t.length && _a.value >= t[_marco].$1) {
      if (_a.isAnimating) Som.tocar(t[_marco].$2);
      if (const {'recorde', 'ativar'}.contains(t[_marco].$2)) HapticFeedback.mediumImpact();
      _marco++;
    }
  }

  /// Toque: no meio da animação, vai direto para o fim dela; no fim, mostra o próximo prêmio.
  void _toque() {
    if (_a.value < 1) {
      _pulou = true;
      _a.value = 1;
    } else if (!_ultimo) {
      setState(() => _i++);
      _tocar();
    }
  }

  void _sair([String? para]) => Navigator.of(context).pop(para);

  @override
  void dispose() {
    _a.dispose();
    _giro.dispose();
    super.dispose();
  }

  double _f(double a, double b, [Curve c = Curves.easeOutCubic]) => c.transform(((_a.value - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) => Material(
        type: MaterialType.transparency,
        child: GestureDetector(
          key: const Key('revelacao'),
          behavior: HitTestBehavior.opaque,
          onTap: _toque,
          child: LayoutBuilder(builder: (_, z) {
            final u = min(min(z.maxWidth, 520.0) / 1125, z.maxHeight / 1950);
            return AnimatedBuilder(
              animation: Listenable.merge([_a, _giro]),
              builder: (_, __) => Stack(fit: StackFit.expand, children: [
                Center(
                  child: SizedBox(
                    width: 1125 * u,
                    height: z.maxHeight,
                    child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: _resumo ? _cenaResumo(u) : _cena(u, z.maxHeight)),
                  ),
                ),
                if (_clarao > 0) IgnorePointer(child: ColoredBox(color: Colors.white.withValues(alpha: _clarao))),
              ]),
            );
          }),
        ),
      );

  // ------------------------------------------------------------------ peças comuns

  /// O momento da revelação de cada tipo (0..1 da animação).
  double get _golpe => switch (_p.tipo) { TipoPremio.cartas => 0.40, TipoPremio.avatar => 0.60, TipoPremio.item => 0.45, _ => 0.33 };

  /// O clarão toma a tela inteira.
  double get _clarao => _resumo || _a.value < _golpe ? 0 : pow(1 - _f(_golpe, _golpe + 0.22), 2) * 0.75;

  /// Raios girando e o anel de choque no momento da revelação ([golpe]).
  List<Widget> _luz(double u, double golpe, Color cor, {double forca = 1}) {
    final acesa = _f(golpe, golpe + 0.12);
    return [
      Positioned.fill(child: CustomPaint(painter: RaiosLuz(cor: cor, giro: _giro.value * 2 * pi, forca: acesa * forca))),
      Positioned.fill(child: CustomPaint(painter: OndaLuz(cor: cor, t: _f(golpe, golpe + 0.3)))),
    ];
  }

  Widget _selo(double u, Color cor, String t) => Container(
        padding: EdgeInsets.symmetric(horizontal: 34 * u, vertical: 8 * u),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(60 * u), color: cor.withValues(alpha: 0.18), border: Border.all(color: cor, width: 3.5 * u)),
        child: Text(t.toUpperCase(), textScaler: TextScaler.noScaling, style: letraMesa(34 * u, Color.lerp(cor, Colors.white, 0.35)!)),
      );

  Widget _linha(String t, double u, double tam, Color cor, {FontWeight peso = FontWeight.w700, Key? key}) => SizedBox(
        width: 1000 * u,
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(t, key: key, maxLines: 1, textScaler: TextScaler.noScaling, style: letraMesa(tam * u, cor, peso).copyWith(shadows: const [Shadow(color: Colors.black, blurRadius: 10)]))),
      );

  List<Widget> _cena(double u, double alt) {
    final p = _p, meio = alt * 0.40;
    final golpe = _golpe;
    final titulo = switch (p.tipo) {
      TipoPremio.ts => 'T\$ NA CARTEIRA',
      TipoPremio.tc => 'TICKER COINS',
      TipoPremio.cartas => p.nova ? 'SETUP NOVO!' : (p.pronta ? 'PRONTO PARA EVOLUIR!' : 'SETUPS'),
      TipoPremio.avatar => 'VISUAL DE AVATAR',
      TipoPremio.item => switch (p.previa?['tipo']) { 'golpe' => 'SETUP ESPECIAL', 'comemoracao' => 'COMEMORAÇÃO', _ => 'VISUAL DE BATALHA' },
    };
    final fim = _f(golpe + 0.08, golpe + 0.22, Curves.easeOutBack);
    return [
      Positioned(left: 0, right: 0, top: meio - 1000 * u, height: 2000 * u, child: Stack(children: _luz(u, golpe, p.cor))),
      Positioned(
        top: meio - 700 * u,
        child: Opacity(opacity: fim.clamp(0.0, 1.0), child: Transform.scale(scale: 0.6 + 0.4 * fim, child: TituloMesa(titulo, key: const Key('revelacao_titulo'), u: u, tam: p.pronta ? 74 : 92))),
      ),
      Positioned(
        top: meio - 560 * u,
        height: 1000 * u,
        width: 1125 * u,
        child: switch (p.tipo) {
          TipoPremio.cartas => _cartas(u, p),
          TipoPremio.ts => _moedas(u, p),
          TipoPremio.tc => _cristais(u, p),
          TipoPremio.avatar => _avatar(u, p),
          TipoPremio.item => _tela(u, p),
        },
      ),
      Positioned(top: meio + 470 * u, child: Opacity(opacity: fim.clamp(0.0, 1.0), child: _texto(u, p, golpe))),
      ..._rodape(u),
    ];
  }

  List<Widget> _rodape(double u) {
    final n = widget.premios.length, acabou = _a.value >= 1;
    final mesa = widget.temMesa && widget.premios.any((p) => p.nova || p.pronta);
    return [
      if (_ultimo)
        Positioned(
          bottom: 130 * u,
          child: IgnorePointer(
            ignoring: !acabou,
            child: Opacity(
              opacity: _f(0.82, 1),
              child: Column(children: [
                BotaoOuroMesa('COLETAR', key: const Key('revelacao_ok'), u: u, aoTocar: _sair),
                if (widget.visual != null)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    TextButton(key: const Key('revelacao_usar'), onPressed: () => _sair('usar'), child: Text('USAR AGORA', textScaler: TextScaler.noScaling, style: letraMesa(38 * u, const Color(0xFF6FE08A)))),
                    SizedBox(width: 30 * u),
                    TextButton(key: const Key('revelacao_colecao'), onPressed: () => _sair('colecao'), child: Text('VER NA COLEÇÃO', textScaler: TextScaler.noScaling, style: letraMesa(38 * u, ouroMesa))),
                  ]),
                if (mesa) TextButton(key: const Key('revelacao_mesa'), onPressed: () => _sair('mesa'), child: Text('ABRIR MINHA MESA', textScaler: TextScaler.noScaling, style: letraMesa(38 * u, ouroMesa))),
              ]),
            ),
          ),
        )
      else
        Positioned(
          bottom: 170 * u,
          child: Column(children: [
            Row(children: [
              for (var k = 0; k < n; k++)
                Container(width: 22 * u, height: 22 * u, margin: EdgeInsets.symmetric(horizontal: 9 * u), decoration: BoxDecoration(shape: BoxShape.circle, color: k <= _i ? ouroMesa : const Color(0xFF2A3A5E))),
            ]),
            SizedBox(height: 26 * u),
            Opacity(opacity: acabou ? 1 : 0, child: Text('TOQUE PARA CONTINUAR', textScaler: TextScaler.noScaling, style: letraMesa(38 * u, brancoMesa, FontWeight.w500))),
          ]),
        ),
    ];
  }

  Widget _texto(double u, Premio p, double golpe) {
    final conta = (p.valor * _f(golpe, golpe + 0.4)).round();
    return Column(children: [
      ...switch (p.tipo) {
        TipoPremio.ts => [
            _linha('+${milhar(conta)} T\$', u, 150, const Color(0xFFFFD97A), key: const Key('revelacao_valor')),
            _linha('somados ao seu patrimônio', u, 42, brancoMesa, peso: FontWeight.w400),
          ],
        TipoPremio.tc => [
            _linha('+${milhar(conta)}', u, 150, const Color(0xFFE3B5FF), key: const Key('revelacao_valor')),
            _linha('Ticker Coins na sua conta', u, 42, brancoMesa, peso: FontWeight.w400),
          ],
        TipoPremio.cartas => [
            _linha(p.nome.toUpperCase(), u, 66, brancoMesa),
            SizedBox(height: 16 * u),
            if (p.nova)
              _linha('Agora ele é seu. Coloque na mesa e use nas partidas.', u, 38, cinzaAzul, peso: FontWeight.w400)
            else if (p._custo > 0) ...[
              Stack(alignment: Alignment.center, children: [
                BarraCopiasMesa(u: u, frac: (_a.value > 0.64 ? p._tem : max(0, p._tem - p.valor)) / p._custo, larg: 700, altura: 60, cheia: p.pronta && _a.value > 0.85),
                Text('${p._tem}/${p._custo} SETUPS', key: const Key('revelacao_cartas'), textScaler: TextScaler.noScaling, style: letraMesa(34 * u, p.pronta && _a.value > 0.85 ? const Color(0xFF5E3C0C) : brancoMesa)),
              ]),
              SizedBox(height: 14 * u),
              _linha(p.pronta ? 'Evolua em Minha Mesa para o nível ${p._nivel + 1}' : 'Faltam ${p._custo - p._tem} para o nível ${p._nivel + 1}', u, 40, p.pronta ? const Color(0xFFFFD97A) : cinzaAzul, peso: FontWeight.w400),
            ] else if (p.dados['dono'] == true)
              _linha('Nível máximo', u, 40, cinzaAzul, peso: FontWeight.w400),
          ],
        TipoPremio.avatar || TipoPremio.item => [
            _linha(p.nome.toUpperCase(), u, 72, brancoMesa),
            SizedBox(height: 18 * u),
            if (nomesCofre[p.raridade] != null) _selo(u, p.cor, nomesCofre[p.raridade]!),
          ],
      },
    ]);
  }

  // ------------------------------------------------------------------ uma animação por tipo (área de 1125 x 1000, centro em 562 x 560)

  /// Os setups chegam voando, de costas, formam a pilha; o da frente vira com um clarão e os outros abrem em leque atrás.
  Widget _cartas(double u, Premio p) {
    final n = p.valor.clamp(1, 5), larg = 800 * u, alt = larg * MonitorSetup.proporcao;
    final vira = _f(0.30, 0.46, Curves.easeInOutCubic), abre = _f(0.48, 0.66, Curves.easeOutBack);
    final treme = vira > 0 || _a.value < 0.24 ? 0.0 : sin(_a.value * 260) * 9 * u;
    final carta = p._setup;
    return Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
      for (var k = 0; k < n; k++)
        () {
          final frente = k == n - 1, chega = _f(0.01 + k * 0.045, 0.13 + k * 0.045), lado = k - (n - 1) / 2;
          final ang = (1 - chega) * (k.isEven ? 2.4 : -2.4) + (frente ? 0 : lado * 0.05 + (k - (n - 2) / 2) * 0.24 * abre);
          Widget face = MonitorVerso(larg: larg);
          if (frente && vira > 0) {
            final g = vira * pi;
            face = Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0011)
                ..rotateY(g),
              child: g > pi / 2 ? Transform(alignment: Alignment.center, transform: Matrix4.rotationY(pi), child: MonitorSetup(s: carta, larg: larg, nivel: max(1, p._nivel), escrito: true)) : MonitorVerso(larg: larg),
            );
          }
          return Transform.translate(
            offset: Offset((frente ? treme : (k - (n - 2) / 2) * 120 * u * abre) + (1 - chega) * lado * 420 * u, (1 - chega) * 1500 * u - (frente ? 0 : 26 * u * abre)),
            child: Transform.rotate(
              angle: ang,
              child: Transform.scale(
                scale: frente ? 1 + 0.16 * sin(vira * pi) + 0.06 * abre : 0.94,
                child: SizedBox(
                  width: larg,
                  height: alt,
                  child: Stack(clipBehavior: Clip.none, children: [
                    // a luz (ou a sombra) sai do corpo do monitor, não do vão em cima dele
                    Positioned(
                      left: larg * .03,
                      right: larg * .03,
                      top: alt * .12,
                      bottom: alt * .09,
                      child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(34 * u), boxShadow: [BoxShadow(color: (frente ? p.cor : Colors.black).withValues(alpha: frente ? 0.85 * vira : 0.4), blurRadius: (frente ? 90 : 20) * u)])),
                    ),
                    Positioned.fill(child: face),
                  ]),
                ),
              ),
            ),
          );
        }(),
      Positioned.fill(child: CustomPaint(painter: Fagulhas(t: _f(0.40, 1, Curves.linear), cor: p.cor, n: p.nova ? 46 : 26, forma: FormaFagulha.estrela))),
      if (p.valor > 1)
        Positioned(
          left: 790 * u,
          top: 120 * u,
          child: Transform.scale(
            scale: _f(0.62, 0.74, Curves.elasticOut),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 26 * u, vertical: 6 * u),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(30 * u), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF8DC8A), Color(0xFFDDA345)]), boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 8)]),
              child: Text('+${p.valor}', key: const Key('revelacao_n'), textScaler: TextScaler.noScaling, style: letraMesa(84 * u, const Color(0xFF4A2F08))),
            ),
          ),
        ),
    ]);
  }

  /// O monte cresce a cada nota que cai e, no golpe, jorra dinheiro para todo lado.
  Widget _moedas(double u, Premio p) {
    final cresce = [0.06, 0.16, 0.26].fold<double>(0.45, (s, m) => s + 0.12 * _f(m, m + 0.05, Curves.easeOutBack));
    final golpe = _f(0.33, 0.55, Curves.elasticOut), escala = _a.value < 0.33 ? cresce : 0.81 + 0.29 * golpe;
    return Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
      for (final (k, m) in const [0.0, 0.1, 0.2].indexed)
        if (_a.value > m && _a.value < m + 0.07) Transform.translate(offset: Offset((k - 1) * 60 * u, (-900 + 860 * _f(m, m + 0.07, Curves.easeInQuad)) * u), child: Transform.rotate(angle: (k - 1) * .3, child: Image.asset('assets/moedas/ts.webp', width: 230 * u, filterQuality: FilterQuality.medium))),
      Positioned.fill(child: CustomPaint(painter: Fagulhas(t: _f(0.33, 1, Curves.linear), cor: p.cor, n: 44, forma: FormaFagulha.nota))),
      Transform.scale(scale: escala, child: Image.asset('assets/moedas/ts_monte.webp', key: const Key('revelacao_ts'), width: 720 * u, height: 510 * u, fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
    ]);
  }

  /// Lascas roxas vêm girando de fora, se juntam num ponto e as moedas de TC nascem do clarão.
  Widget _cristais(double u, Premio p) {
    final junta = _f(0, 0.31, Curves.easeInCubic), nasce = _f(0.33, 0.6, Curves.elasticOut);
    return Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
      if (_a.value < 0.34) ...[
        Positioned.fill(child: CustomPaint(painter: _Lascas(junta))),
        Container(width: 260 * u * junta, height: 260 * u * junta, decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [Colors.white, p.cor, p.cor.withValues(alpha: 0)]))),
      ],
      Positioned.fill(child: CustomPaint(painter: Fagulhas(t: _f(0.33, 1, Curves.linear), cor: p.cor, n: 34, forma: FormaFagulha.moeda))),
      if (nasce > 0)
        Transform.translate(
          offset: Offset(0, sin(_giro.value * 2 * pi * 4) * 14 * u),
          child: Transform.scale(scale: nasce, child: Image.asset('assets/moedas/tc_monte.webp', key: const Key('revelacao_tc'), width: 700 * u, height: 590 * u, fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
        ),
    ]);
  }

  Widget _desenho(Premio p, double lado) => p.previa == null
      ? Image.asset(p.tipo == TipoPremio.avatar ? 'assets/passe/av_raro.webp' : 'assets/passe/ic_fundo.webp', width: lado, height: lado, fit: BoxFit.contain, filterQuality: FilterQuality.medium)
      : PreviaItem(p.previa!, tamanho: lado);

  /// O holofote acende sobre uma sombra; uma linha de luz sobe e, por onde passa, o visual aparece.
  Widget _avatar(double u, Premio p) {
    final holofote = _f(0.02, 0.14), sobe = _f(0.34, 0.60, Curves.easeInOutSine), lado = 620 * u;
    final des = _desenho(p, lado);
    return Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
      Positioned.fill(child: CustomPaint(painter: _Holofote(holofote * (1 - 0.5 * _f(0.6, 0.75)), p.cor))),
      SizedBox.square(
        dimension: lado,
        child: Stack(clipBehavior: Clip.none, children: [
          if (sobe < 1)
            Opacity(
              opacity: holofote,
              child: ColorFiltered(
                // o cenário não tem recorte: fica a paisagem de noite, em vez de um retângulo preto
                colorFilter: p.previa?['campo'] == 'cenario' ? const ColorFilter.matrix([.22, 0, 0, 0, 5, 0, .22, 0, 0, 8, 0, 0, .28, 0, 20, 0, 0, 0, 1, 0]) : const ColorFilter.mode(Color(0xFF070B1A), BlendMode.srcIn),
                child: des,
              ),
            ),
          if (sobe > 0) Transform.scale(scale: 1 + 0.08 * sin(pi * _f(0.6, 0.74)), child: ClipRect(clipper: _DeBaixo(sobe), child: des)),
          if (sobe > 0 && sobe < 1)
            Positioned(
              left: -90 * u,
              right: -90 * u,
              top: lado * (1 - sobe) - 8 * u,
              height: 16 * u,
              child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(9 * u), color: Colors.white, boxShadow: [BoxShadow(color: p.cor, blurRadius: 60 * u, spreadRadius: 14 * u)])),
            ),
        ]),
      ),
      Positioned.fill(child: CustomPaint(painter: Fagulhas(t: _f(0.60, 1, Curves.linear), cor: p.cor, n: 34, forma: FormaFagulha.estrela))),
    ]);
  }

  /// Liga como uma tela: um risco de luz abre para os lados, depois para cima e para baixo, com chuvisco que some.
  Widget _tela(double u, Premio p) {
    final risco = _f(0.03, 0.18), abre = _f(0.22, 0.40, Curves.easeOutBack), chuvisco = 1 - _f(0.36, 0.52);
    final larg = 760 * u, alt = 520 * u;
    return Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
      Container(
        width: max(larg * risco, 1),
        height: max(alt * abre, 12 * u),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(36 * u * abre.clamp(0.0, 1.0)),
          color: Color.lerp(Colors.white, const Color(0xFF0B1430), abre.clamp(0.0, 1.0)),
          border: Border.all(color: p.cor, width: 7 * u * abre.clamp(0.0, 1.0)),
          boxShadow: [BoxShadow(color: p.cor.withValues(alpha: 0.8), blurRadius: 80 * u)],
        ),
        child: abre <= 0
            ? null
            : OverflowBox(
                minWidth: larg,
                maxWidth: larg,
                minHeight: alt,
                maxHeight: alt,
                child: Stack(fit: StackFit.expand, children: [
                  p.previa == null ? Center(child: _desenho(p, 460 * u)) : Padding(padding: EdgeInsets.all(14 * u), child: PreviaItem(p.previa!, tamanho: null)),
                  if (chuvisco > 0) Opacity(opacity: chuvisco, child: CustomPaint(painter: _Chuvisco((_a.value * 90).floor()))),
                ]),
              ),
      ),
      Positioned.fill(child: CustomPaint(painter: Fagulhas(t: _f(0.45, 1, Curves.linear), cor: p.cor, n: 28, forma: FormaFagulha.estrela))),
    ]);
  }

  // ------------------------------------------------------------------ o resumo do que veio

  List<Widget> _cenaResumo(double u) {
    String nome(Premio p) => switch (p.tipo) { TipoPremio.ts => '+${milhar(p.valor)} T\$', TipoPremio.tc => '+${milhar(p.valor)} TC', TipoPremio.cartas => p.valor > 1 ? '${p.nome} +${p.valor}' : p.nome, _ => p.nome };
    Widget arte(Premio p) => switch (p.tipo) {
          TipoPremio.ts => Image.asset('assets/moedas/ts_monte.webp', width: 190 * u, fit: BoxFit.contain),
          TipoPremio.tc => Image.asset('assets/moedas/tc_monte.webp', width: 180 * u, fit: BoxFit.contain),
          TipoPremio.cartas => MonitorSetup(s: p._setup, larg: 210 * u, nivel: max(1, p._nivel)),
          _ => _desenho(p, 190 * u),
        };
    return [
      Positioned.fill(child: CustomPaint(painter: RaiosLuz(cor: ouroMesa, giro: _giro.value * 2 * pi, forca: 0.6 * _f(0, 0.4)))),
      Column(mainAxisSize: MainAxisSize.min, children: [
        Opacity(opacity: _f(0, 0.3), child: TituloMesa('VOCÊ GANHOU', key: const Key('revelacao_resumo'), u: u, tam: 92)),
        SizedBox(height: 60 * u),
        for (final (k, p) in widget.premios.indexed)
          Transform.translate(
            offset: Offset((1 - _f(0.12 + k * 0.16, 0.5 + k * 0.16, Curves.easeOutBack)) * 1200 * u, 0),
            child: Container(
              width: 940 * u,
              height: 250 * u,
              margin: EdgeInsets.only(bottom: 30 * u),
              padding: EdgeInsets.symmetric(horizontal: 34 * u),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(34 * u),
                gradient: LinearGradient(colors: [Color.lerp(const Color(0xFF14203B), p.cor, 0.28)!, const Color(0xFF14203B)]),
                border: Border.all(color: p.cor, width: 4 * u),
              ),
              child: Row(children: [
                SizedBox(width: 210 * u, height: 220 * u, child: Center(child: arte(p))),
                SizedBox(width: 34 * u),
                Expanded(child: Align(alignment: Alignment.centerLeft, child: FittedBox(fit: BoxFit.scaleDown, child: Text(nome(p), textScaler: TextScaler.noScaling, style: letraMesa(56 * u, brancoMesa))))),
              ]),
            ),
          ),
        SizedBox(height: 220 * u),
      ]),
      ..._rodape(u),
    ];
  }
}

String milhar(int n) => '$n'.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}.');

// -------------------------------------------------------------------- pintores

class _DeBaixo extends CustomClipper<Rect> {
  const _DeBaixo(this.f);
  final double f;
  @override
  Rect getClip(Size z) => Rect.fromLTRB(0, z.height * (1 - f), z.width, z.height);
  @override
  bool shouldReclip(_DeBaixo o) => o.f != f;
}

/// Raios de luz saindo do meio, somindo antes da borda.
class RaiosLuz extends CustomPainter {
  const RaiosLuz({required this.cor, required this.giro, required this.forca});
  final Color cor;
  final double giro, forca;

  @override
  void paint(Canvas c, Size z) {
    if (forca <= 0) return;
    final o = z.center(Offset.zero), r = z.shortestSide * 0.85, area = Rect.fromCircle(center: o, radius: r);
    c.drawCircle(o, r, Paint()..shader = RadialGradient(colors: [cor.withValues(alpha: 0.5 * forca), cor.withValues(alpha: 0)], stops: const [0, 0.75]).createShader(area));
    final p = Path();
    for (var i = 0; i < 14; i++) {
      final a = giro + i * pi / 7, l = i.isEven ? 0.13 : 0.07;
      p
        ..moveTo(o.dx, o.dy)
        ..lineTo(o.dx + cos(a - l) * r, o.dy + sin(a - l) * r)
        ..lineTo(o.dx + cos(a + l) * r, o.dy + sin(a + l) * r)
        ..close();
    }
    c.drawPath(p, Paint()..shader = RadialGradient(colors: [Color.lerp(cor, Colors.white, 0.4)!.withValues(alpha: 0.42 * forca), cor.withValues(alpha: 0)], stops: const [0.05, 0.95]).createShader(area));
  }

  @override
  bool shouldRepaint(RaiosLuz o) => o.giro != giro || o.forca != forca || o.cor != cor;
}

/// O anel de choque da revelação.
class OndaLuz extends CustomPainter {
  const OndaLuz({required this.cor, required this.t});
  final Color cor;
  final double t;

  @override
  void paint(Canvas c, Size z) {
    if (t <= 0 || t >= 1) return;
    for (final (atraso, larg) in const [(0.0, 0.05), (0.18, 0.02)]) {
      final f = ((t - atraso) / (1 - atraso)).clamp(0.0, 1.0);
      if (f > 0) c.drawCircle(z.center(Offset.zero), z.shortestSide * 0.75 * f, Paint()..style = PaintingStyle.stroke..strokeWidth = z.shortestSide * larg * (1 - f) + 1..color = Color.lerp(cor, Colors.white, 0.5)!.withValues(alpha: 1 - f));
    }
  }

  @override
  bool shouldRepaint(OndaLuz o) => o.t != t;
}

enum FormaFagulha { moeda, nota, estrela }

/// O que voa na hora da revelação: moedas ou notas que giram e caem, ou estrelas.
class Fagulhas extends CustomPainter {
  const Fagulhas({required this.t, required this.cor, required this.n, required this.forma});
  final double t;
  final Color cor;
  final int n;
  final FormaFagulha forma;
  static final _ps = () {
    final r = Random(23);
    return [for (var i = 0; i < 60; i++) (r.nextDouble() * 2 * pi, 0.35 + r.nextDouble() * 0.75, 0.6 + r.nextDouble() * 0.9, r.nextDouble())];
  }();

  @override
  void paint(Canvas c, Size z) {
    if (t <= 0 || t >= 1) return;
    final o = z.center(Offset.zero), e = z.width, some = 1.0 - max(0.0, (t - 0.6) / 0.4);
    final f = 1 - pow(1 - t, 2.4).toDouble();
    for (final (a, v, tam, fase) in _ps.take(n)) {
      if (forma != FormaFagulha.estrela) {
        // chafariz: sobe em leque e cai
        final x = cos(a) * v * e * 0.62 * t * 1.5, y = -(0.55 + v * 0.75) * e * 1.5 * t + 2.3 * e * t * t;
        final p = o + Offset(x, y), l = e * 0.026 * tam, gira = cos(t * 16 + fase * 6).abs() * 0.85 + 0.15;
        final m = Rect.fromCenter(center: p, width: l * 2 * gira, height: l * 2);
        if (forma == FormaFagulha.nota) {
          c.save();
          c.translate(p.dx, p.dy);
          c.rotate(a + t * 5);
          final n = Rect.fromCenter(center: Offset.zero, width: l * 3, height: l * 1.8 * gira);
          c.drawRect(n.inflate(e * 0.003), Paint()..color = const Color(0xFF1E6B45).withValues(alpha: some));
          c.drawRect(n, Paint()..color = const Color(0xFF8FDCA6).withValues(alpha: some));
          c.drawOval(n.deflate(l * 0.4 * gira), Paint()..color = const Color(0xFF3E9A66).withValues(alpha: some));
          c.restore();
          continue;
        }
        c.drawOval(m.inflate(e * 0.003), Paint()..color = const Color(0xFF8A5A0C).withValues(alpha: some));
        c.drawOval(m, Paint()..color = const Color(0xFFF2B93B).withValues(alpha: some));
        c.drawOval(m.deflate(l * 0.28 * gira), Paint()..color = const Color(0xFFFFE595).withValues(alpha: some));
        continue;
      }
      final p = o + Offset(cos(a), sin(a)) * (v * e * 0.68 * f) + Offset(0, e * 0.12 * t * t);
      final l = e * 0.022 * tam * (0.5 + 0.5 * sin((t * 5 + fase) * pi).abs());
      final q = Path()
        ..moveTo(p.dx, p.dy - l * 1.7)
        ..quadraticBezierTo(p.dx, p.dy, p.dx + l * 1.1, p.dy)
        ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy + l * 1.7)
        ..quadraticBezierTo(p.dx, p.dy, p.dx - l * 1.1, p.dy)
        ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy - l * 1.7);
      c.drawPath(q, Paint()..color = Color.lerp(cor, Colors.white, fase * 0.8)!.withValues(alpha: some));
    }
  }

  static void _lasca(Path q, Offset p, double l, double ang) {
    Offset v(double x, double y) => p + Offset(x * cos(ang) - y * sin(ang), x * sin(ang) + y * cos(ang)) * l;
    q.addPolygon([v(0, -1.5), v(0.6, -0.2), v(0.2, 1.2), v(-0.6, 0.1)], true);
  }

  @override
  bool shouldRepaint(Fagulhas o) => o.t != t;
}

/// As lascas roxas girando para dentro até se juntarem ([t] 0 → 1).
class _Lascas extends CustomPainter {
  const _Lascas(this.t);
  final double t;

  @override
  void paint(Canvas c, Size z) {
    final o = z.center(Offset.zero);
    for (var i = 0; i < 22; i++) {
      final (a0, v, tam, fase) = Fagulhas._ps[i];
      final a = a0 + t * 3.2, r = z.width * (0.35 + 0.35 * v) * (1 - t);
      Offset em(double x) => o + Offset(cos(a - x * 0.35), sin(a - x * 0.35)) * (r * (1 + x * 0.25));
      c.drawLine(em(1), em(0), Paint()..strokeWidth = z.width * 0.006..strokeCap = StrokeCap.round..color = const Color(0xFFB45CFF).withValues(alpha: 0.5));
      final q = Path();
      Fagulhas._lasca(q, em(0), z.width * 0.036 * tam, a * 2);
      c.drawPath(q, Paint()..color = Color.lerp(const Color(0xFF8E3BE8), const Color(0xFFF0D2FF), fase)!);
    }
  }

  @override
  bool shouldRepaint(_Lascas o) => o.t != t;
}

/// O facho que desce do alto e a poça de luz no chão.
class _Holofote extends CustomPainter {
  const _Holofote(this.f, this.cor);
  final double f;
  final Color cor;

  @override
  void paint(Canvas c, Size z) {
    if (f <= 0) return;
    final x = z.width / 2, base = z.height * 0.83, claro = Color.lerp(cor, Colors.white, 0.6)!;
    final facho = Path()..addPolygon([Offset(x - z.width * 0.05, -z.height * 0.5), Offset(x + z.width * 0.05, -z.height * 0.5), Offset(x + z.width * 0.36, base), Offset(x - z.width * 0.36, base)], true);
    c.drawPath(facho, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [claro.withValues(alpha: 0.55 * f), claro.withValues(alpha: 0.12 * f)]).createShader(facho.getBounds()));
    final chao = Rect.fromCenter(center: Offset(x, base), width: z.width * 0.74, height: z.height * 0.13);
    c.drawOval(chao, Paint()..color = claro.withValues(alpha: 0.42 * f)..maskFilter = MaskFilter.blur(BlurStyle.normal, z.width * 0.02));
  }

  @override
  bool shouldRepaint(_Holofote o) => o.f != f;
}

class _Chuvisco extends CustomPainter {
  const _Chuvisco(this.quadro);
  final int quadro;

  @override
  void paint(Canvas c, Size z) {
    final r = Random(quadro);
    c.drawRect(Offset.zero & z, Paint()..color = const Color(0x9922304F));
    for (var i = 0; i < 90; i++) {
      c.drawRect(Rect.fromLTWH(r.nextDouble() * z.width, r.nextDouble() * z.height, z.width * 0.05 * r.nextDouble(), z.height * 0.008), Paint()..color = Colors.white.withValues(alpha: 0.25 + 0.5 * r.nextDouble()));
    }
  }

  @override
  bool shouldRepaint(_Chuvisco o) => o.quadro != quadro;
}
