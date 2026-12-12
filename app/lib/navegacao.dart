import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'mensagens.dart';
import 'aprender.dart';
import 'api.dart';
import 'ds.dart';
import 'cabecalho.dart';
import 'home.dart';
import 'tour.dart';
import 'loja.dart';
import 'perfil.dart';
import 'mercado.dart';
import 'ranking.dart';
import 'carteira.dart';
import 'som.dart';
import 'versao.dart';

/// Itens da barra de baixo, na mesma ordem do app antigo: (nome, ícone 3D da arte da barra, ícone simples para a tela "em breve").
const _itens = <(String, String, IconData)>[
  ('Início', 'assets/nav/inicio.webp', Icons.home_outlined),
  ('Negociar', 'assets/home/ic_grafico.webp', Icons.candlestick_chart_outlined),
  ('Aprender', 'assets/nav/aprender.webp', Icons.menu_book_outlined),
  ('Ranking', 'assets/nav/ranking.webp', Icons.emoji_events_outlined),
  ('Loja', 'assets/nav/loja.webp', Icons.shopping_cart_outlined),
  ('Liga', 'assets/home2/liga.webp', Icons.shield_outlined),
  ('Carteira', 'assets/home2/carteira.webp', Icons.account_balance_wallet_outlined),
];

/// Pedido de troca de aba vindo de dentro de uma tela (ex.: "Jogar agora" da Home abre a aba Jogos).
final abaPedida = ValueNotifier<int?>(null);

/// Abre a aba [i] (0 Início, 1 Negociar, 2 Aprender, 3 Ranking, 4 Loja, 5 Liga).
void abrirAba(int i) => abaPedida.value = i;

/// Partida aberta: o cabeçalho e a barra de baixo somem para o gráfico usar a tela inteira (a mesa tem o próprio botão de voltar).
/// Conta as partidas abertas (trocar "Jogar de novo" abre uma e fecha a outra), para não piscar o cabeçalho no meio.
final modoJogo = ValueNotifier<int>(0);

/// Uma tela mudou moedas ou nível (baú aberto, compra na Loja): o cabeçalho relê `/eu`.
final saldoMudou = ValueNotifier<int>(0);

/// Estrutura do app, igual à do app antigo: cabeçalho fixo no topo, a tela no meio e a barra de navegação fixa embaixo.
/// Cada aba tem a sua própria pilha de telas, então o cabeçalho e a barra continuam visíveis dentro da Carteira, da compra etc.
class Principal extends StatefulWidget {
  const Principal({super.key, required this.api});
  final Api api;

  @override
  State<Principal> createState() => _PrincipalState();
}

class _PrincipalState extends State<Principal> with SingleTickerProviderStateMixin {
  int _aba = 0;
  final _chaves = List.generate(_itens.length, (_) => GlobalKey<NavigatorState>());

  /// Quantas telas estão empilhadas na aba Início: na tela inicial (só 1), o cabeçalho some e a arte vai de ponta a ponta.
  late final _pilhaInicio = _Pilha(_redesenhar);
  bool get _semCabecalho => _aba == 0 && _pilhaInicio.n <= 1;

  @override
  void initState() {
    super.initState();
    abaPedida.addListener(_trocarPedida);
    modoJogo.addListener(_redesenhar);
    conferirVersaoSempre(); // aviso de APK novo (só no app instalado)
    Tour.iniciar(widget.api); // tour guiado do primeiro acesso (só se ainda não foi feito nem pulado)
    Musica.iniciar(); // trilha ambiente: começa ao entrar no jogo
  }

  // ---- deslizar para trocar de seção (segunda forma de navegar; os botões continuam valendo)
  late final AnimationController _entrada = AnimationController(vsync: this, duration: const Duration(milliseconds: 260), value: 1);
  double _arrasto = 0, _sentido = 0; // deslocamento do dedo e de onde a seção nova entra (-1 esquerda, 1 direita)

  /// Troca de seção (botão, swipe ou pedido de dentro de uma tela): toca o som da seção só quando muda de verdade.
  void _irPara(int i, {double sentido = 0}) {
    if (i == _aba) return;
    Tour.evento('aba_$i');
    somDaSecao(i);
    setState(() {
      _aba = i;
      _sentido = sentido;
      _arrasto = 0;
    });
    if (sentido != 0) _entrada.forward(from: 0);
  }

  bool get _podeDeslizar => modoJogo.value == 0 && !(_chaves[_aba].currentState?.canPop() ?? false);

  void _deslizou(DragEndDetails d, double largura) {
    final v = d.primaryVelocity ?? 0, dx = _arrasto;
    setState(() => _arrasto = 0);
    if (!_podeDeslizar) return;
    final double passo = (v.abs() > 450 ? v : (dx.abs() > largura * 0.22 ? dx : 0.0)).sign; // velocidade ou distância
    if (passo == 0) return;
    final pos = _ordem.indexOf(_aba) - passo.toInt(); // dedo para a esquerda → próxima seção
    if (pos < 0 || pos >= _ordem.length) return; // limites: primeira e última seção
    if (_ordem[pos] == 5) {
      _abrirLiga();
      return;
    }
    _irPara(_ordem[pos], sentido: -passo);
  }

  @override
  void dispose() {
    abaPedida.removeListener(_trocarPedida);
    modoJogo.removeListener(_redesenhar);
    _entrada.dispose();
    super.dispose();
  }

  void _redesenhar() {
    if (mounted) setState(() {});
  }

  void _trocarPedida() {
    final i = abaPedida.value;
    if (i == null) return;
    abaPedida.value = null;
    if (mounted) _irPara(i);
  }

  Widget _raiz(int i) {
    if (i == 0) return HomeTela(api: widget.api);
    if (i == 1) return MercadoTela(api: widget.api);
    if (i == 2) return AprenderTela(api: widget.api);
    if (i == 3) return RankingTela(api: widget.api);
    if (i == 4) return LojaTela(api: widget.api);
    if (i == 5) return LigaTela(api: widget.api);
    if (i == 6) return CarteiraTela(api: widget.api);
    return EmBreveTela(titulo: _itens[i].$1, icone: _itens[i].$3);
  }

  /// Liga: abre a torre de degraus da liga em tela cheia (a mesma da arena), por toque ou arrasto.
  Future<void> _abrirLiga() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LigaTela(api: widget.api)));

  void _tocar(int i) {
    Tour.evento('aba_$i');
    if (i == 5) {
      _abrirLiga();
      return;
    }
    if (i == _aba) {
      _chaves[i].currentState?.popUntil((r) => r.isFirst); // tocar na aba aberta volta para o começo dela
      return;
    }
    _irPara(i);
  }

  /// Botão "voltar" do celular: volta dentro da aba; no começo de uma aba, vai para o Início; no Início, sai do app.
  void _voltar() {
    final nav = _chaves[_aba].currentState;
    if (nav != null && nav.canPop()) {
      nav.pop();
    } else if (_aba != 0) {
      _irPara(0);
    } else {
      SystemNavigator.pop();
    }
  }

  Future<void> _abrirPerfil() async {
    await _chaves[_aba].currentState?.push(MaterialPageRoute(
          builder: (_) => PerfilTela(
              api: widget.api,
              aoSair: () async {
                try {
                  await Supabase.instance.client.auth.signOut();
                } catch (_) {}
              }),
        ));
  }

  Future<void> _abrirAlertas() async {
    await abrirJanela<void>(context, MensagensTela(api: widget.api), telaInteira: true);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _voltar();
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: _semCabecalho, // na tela da arena, o céu continua por trás do menu de baixo
        body: Column(
          children: [
            if (modoJogo.value == 0 && !_semCabecalho) SafeArea(bottom: false, child: Cabecalho(api: widget.api, abrirAlertas: _abrirAlertas, abrirPerfil: _abrirPerfil)),
            if (modoJogo.value == 0) const AvisoVersao(),
            Expanded(
              // o teclado já encolhe esta tela: as telas de dentro não descontam o teclado de novo (senão sobra metade da tela vazia)
              child: MediaQuery.removeViewInsets(
                context: context,
                removeBottom: true,
                child: MediaQuery.removePadding(
                context: context,
                removeTop: modoJogo.value == 0 && !_semCabecalho,
                child: LayoutBuilder(builder: (ctx, c) => GestureDetector(
                  // arrasto horizontal: só reconhece se o dedo andar mais na horizontal que na vertical (a rolagem continua);
                  // listas, gráficos e campos com gesto horizontal próprio vencem, porque estão por cima
                  onHorizontalDragUpdate: (d) {
                    if (_podeDeslizar) setState(() => _arrasto += d.delta.dx);
                  },
                  onHorizontalDragEnd: (d) => _deslizou(d, c.maxWidth),
                  onHorizontalDragCancel: () => setState(() => _arrasto = 0),
                  child: AnimatedBuilder(
                    animation: _entrada,
                    builder: (_, filho) {
                      final e = Curves.easeOutCubic.transform(_entrada.value);
                      // o dedo puxa a tela um pouco (com resistência); a seção nova entra deslizando pelo lado certo
                      final dx = _arrasto * 0.35 + (1 - e) * _sentido * c.maxWidth * 0.3;
                      return Transform.translate(offset: Offset(dx, 0), child: Opacity(opacity: (0.4 + 0.6 * e).clamp(0.0, 1.0), child: filho));
                    },
                    child: IndexedStack(
                  index: _aba,
                  children: [
                    for (var i = 0; i < _itens.length; i++)
                      // só a aba aberta fica "ativa" (animações e os alvos do tour guiado)
                      TickerMode(
                        enabled: i == _aba,
                        child: Navigator(
                          key: _chaves[i],
                          observers: [if (i == 0) _pilhaInicio],
                          // a tela raiz da aba não desenha fundo próprio: o fundo da tela inteira aparece contínuo até atrás do menu
                          onGenerateRoute: (_) => PageRouteBuilder(pageBuilder: (c1, a1, a2) => _raiz(i)),
                        ),
                      ),
                  ],
                ),
                  ),
                )),
              ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: modoJogo.value > 0 ? null : _barra(),
      ),
    );
  }

  /// Menu de baixo: Negociar, Loja, Ranking e Liga numa barra neon (Início, Aprender e Batalha ficam na tela inicial).
  static const _ordem = [6, 4, 0, 3, 5];
  static const _iconeNav = {0: 'assets/home2/espadas.webp', 6: 'assets/home2/carteira.webp', 1: 'assets/home2/negociar.webp', 4: 'assets/home2/loja.webp', 3: 'assets/home2/ranking.webp', 5: 'assets/home2/liga.webp'};

  Widget _barra() {
    return SafeArea(
      top: false,
      child: LayoutBuilder(builder: (ctx, c) {
        final w = c.maxWidth;
        final hBase = dsAlturaBase(w);
        return SizedBox(
          height: hBase * 1.3 + 6,
          child: Stack(clipBehavior: Clip.none, alignment: Alignment.bottomCenter, children: [
            Container(
              height: hBase * 1.05,
              margin: const EdgeInsets.fromLTRB(8, 0, 8, 6),
              padding: const EdgeInsets.all(5),
              decoration: ShapeDecoration(
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xF0102660), Color(0xF0071436)]),
                shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0xFF3FA2FF), width: 2)),
                shadows: const [BoxShadow(color: Color(0x993FA2FF), blurRadius: 18)],
              ),
              child: Row(children: [
                for (final (k, i) in _ordem.indexed) ...[
                  if (k > 0) const SizedBox(width: 4),
                  i == 0 ? Expanded(flex: 13, child: const SizedBox()) : Expanded(flex: 10, child: _botao(i)),
                ],
              ]),
            ),
            // Batalha (Início): maior, dourado, no meio, saindo por cima da barra
            Positioned(
              bottom: 2,
              width: (w - 16 - 10 - 16) / 53 * 13 + 14,
              height: hBase * 1.3,
              child: _batalha(),
            ),
          ]),
        );
      }),
    );
  }

  Widget _batalha() {
    final ativo = _aba == 0;
    return TourAlvo(
      id: 'nav_0',
      child: Semantics(
        button: true,
        selected: ativo,
        label: 'Batalha',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _tocar(0),
          child: AnimatedScale(
            duration: const Duration(milliseconds: 180),
            scale: ativo ? 1.0 : 0.94,
            alignment: Alignment.bottomCenter,
            child: Container(
              decoration: ShapeDecoration(
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFB8641A), Color(0xFF6E2E08)]),
                shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFFFFC94D), width: 3.5)),
                shadows: [BoxShadow(color: const Color(0xFFFFB020).withValues(alpha: ativo ? 0.9 : 0.55), blurRadius: ativo ? 22 : 12)],
              ),
              padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
              child: Column(children: [
                Expanded(child: Image.asset('assets/home2/espadas.webp', fit: BoxFit.contain)),
                const FittedBox(fit: BoxFit.scaleDown, child: Text('Batalha', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(color: Colors.black, blurRadius: 4)]))),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _botao(int i) {
    final ativo = i == _aba;
    final (rotulo, _, _) = _itens[i];
    return TourAlvo(
      id: i == 6 ? 'home_carteira' : 'nav_$i',
      child: Semantics(
        button: true,
        selected: ativo,
        label: rotulo,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _tocar(i),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            decoration: ShapeDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: ativo ? const [Color(0xFF2F7BFF), Color(0xFF123C9E)] : const [Color(0xFF0E2458), Color(0xFF081738)]),
              shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: ativo ? const Color(0xFF9FDBFF) : const Color(0xFF24508F), width: ativo ? 1.8 : 1.2)),
              shadows: ativo ? const [BoxShadow(color: Color(0xAA3FA2FF), blurRadius: 14)] : const [],
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Expanded(child: Padding(padding: const EdgeInsets.only(top: 4), child: AnimatedScale(duration: const Duration(milliseconds: 180), scale: ativo ? 1.1 : 0.95, child: Image.asset(_iconeNav[i]!, fit: BoxFit.contain)))),
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 1, 2, 4),
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(rotulo, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(color: Colors.black, blurRadius: 3)]))),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Conta as telas da pilha de uma aba (avisa quando muda).
class _Pilha extends NavigatorObserver {
  _Pilha(this.mudou);
  final VoidCallback mudou;
  int n = 0;
  void _troca(int d) {
    n += d;
    WidgetsBinding.instance.addPostFrameCallback((_) => mudou());
  }

  @override
  void didPush(Route route, Route? previousRoute) => _troca(1);
  @override
  void didPop(Route route, Route? previousRoute) => _troca(-1);
  @override
  void didRemove(Route route, Route? previousRoute) => _troca(-1);
}

/// Aba que ainda não foi feita no app novo: avisa que está a caminho.
class EmBreveTela extends StatelessWidget {
  const EmBreveTela({super.key, required this.titulo, required this.icone});
  final String titulo;
  final IconData icone;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SizedBox(height: 48),
          Icon(icone, size: 64, color: const Color(0xFFB59BFF)),
          const SizedBox(height: 16),
          Text(
            '$titulo chega em breve no app novo.',
            textAlign: TextAlign.center,
            style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text('Por enquanto, use o app antigo para esta parte.', textAlign: TextAlign.center, style: tema.textTheme.bodyMedium),
        ],
      ),
    );
  }
}


/// Aba Liga: a torre de degraus da liga do jogador (a mesma tela que abre ao tocar na arena).
class LigaTela extends StatefulWidget {
  const LigaTela({super.key, required this.api});
  final Api api;

  @override
  State<LigaTela> createState() => _LigaTelaState();
}

class _LigaTelaState extends State<LigaTela> {
  Map<String, dynamic>? _t;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() => _erro = null);
    try {
      final t = await widget.api.get('/trofeus');
      if (mounted) setState(() => _t = t);
    } catch (_) {
      if (mounted) setState(() => _erro = 'Não foi possível abrir a liga.');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_t != null) return DivisoesTela(t: _t!, jogo: 'trade');
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Center(
        child: _erro == null
            ? const CircularProgressIndicator()
            : Column(mainAxisSize: MainAxisSize.min, children: [
                Text(_erro!, style: const TextStyle(color: Colors.white)),
                const SizedBox(height: 8),
                OutlinedButton(onPressed: _carregar, child: const Text('Tentar de novo')),
              ]),
      ),
    );
  }
}
