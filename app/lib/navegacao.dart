import 'dart:async';

import 'procurar.dart' show procurarAdversario;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'mensagens.dart';
import 'aprender_mundos.dart';
import 'api.dart';
import 'ds.dart';
import 'cabecalho.dart';
import 'grafico_tela.dart' show rotaGrafico, rotaTelaCheia;
import 'mesa_trade.dart' show MesaTradeTela;
import 'home.dart';
import 'tour.dart';
import 'loja.dart';
import 'perfil.dart';
import 'mercado.dart';
import 'ranking.dart';
import 'mercado_area.dart';
import 'som.dart';
import 'versao.dart';

/// Itens da barra de baixo, na mesma ordem do app antigo: (nome, ícone 3D da arte da barra, ícone simples para a tela "em breve").
const _itens = <(String, String, IconData)>[
  ('Início', 'assets/nav/inicio.webp', Icons.home_outlined),
  ('Negociar', 'assets/home/ic_grafico.webp', Icons.candlestick_chart_outlined),
  ('Aprender', 'assets/nav/aprender.webp', Icons.menu_book_outlined),
  ('Ranking', 'assets/nav/ranking.webp', Icons.emoji_events_outlined),
  ('Loja', 'assets/nav/loja.webp', Icons.shopping_cart_outlined),
  ('Minha Mesa', 'assets/home2/liga.webp', Icons.style_outlined),
  ('Mercado', 'assets/home2/carteira.webp', Icons.account_balance_wallet_outlined),
];

/// Pedido de troca de aba vindo de dentro de uma tela (ex.: "Jogar agora" da Home abre a aba Jogos).
final abaPedida = ValueNotifier<int?>(null);

/// Uma tela com cabeçalho próprio (Carteira) pede para abrir o Meu Perfil: some 1.
final perfilPedido = ValueNotifier<int>(0);

/// Abre a aba [i] (0 Início, 1 Análise antiga (use abrirMercado), 6 Mercado (Carteira + Análise), 2 Aprender, 3 Ranking, 4 Loja, 5 Minha Mesa).
void abrirAba(int i) => abaPedida.value = i;

/// Abre a área Mercado na sub-aba [sub] (0 Carteira, 1 Análise).
void abrirMercado(int sub) {
  mercadoSubAba.value = sub;
  abaPedida.value = 6;
}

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

class _PrincipalState extends State<Principal> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  int _aba = 0;
  final _chaves = List.generate(_itens.length, (_) => GlobalKey<NavigatorState>());

  /// Quantas telas estão empilhadas na aba Início: na tela inicial (só 1), o cabeçalho some e a arte vai de ponta a ponta.
  late final _pilhaInicio = _Pilha(_redesenhar);
  late final _pilhaMercado = _Pilha(_redesenhar);
  late final _pilhaRanking = _Pilha(_redesenhar);
  late final _pilhaAprender = _Pilha(_redesenhar);
  late final _pilhaMesa = _Pilha(_redesenhar);
  bool get _homeInicial => _aba == 0 && _pilhaInicio.n <= 1;

  /// Telas com cabeçalho próprio: a Home, o Ranking, o Aprender, a Minha Mesa, a Carteira (aba Mercado, na sub-aba Carteira) e as telas Gráfico e Treino.
  bool get _semCabecalho => _homeInicial || (_aba == 5 && (_pilhaMesa.n <= 1 || _pilhaMesa.frente == rotaTelaCheia)) || (_aba == 3 && _pilhaRanking.n <= 1) || (_aba == 2 && (_pilhaAprender.n <= 1 || _pilhaAprender.frente == rotaTelaCheia)) || (_aba == 6 && (_pilhaMercado.n <= 1 ? mercadoNaCarteira.value : _pilhaMercado.frente == rotaTelaCheia));

  @override
  void initState() {
    super.initState();
    abaPedida.addListener(_trocarPedida);
    modoJogo.addListener(_redesenhar);
    mercadoNaCarteira.addListener(_redesenhar);
    perfilPedido.addListener(_abrirPerfil);
    conferirVersaoSempre(); // aviso de APK novo (só no app instalado)
    Tour.iniciar(widget.api); // tour guiado do primeiro acesso (só se ainda não foi feito nem pulado)
    WidgetsBinding.instance.addObserver(this);
    _relogioLinhas = Timer.periodic(const Duration(minutes: 5), (_) => _conferirLinhas());
    _conferirLinhas();
    Musica.iniciar(); // trilha ambiente: começa ao entrar no jogo
  }

  // ---- aviso das linhas desenhadas no Gráfico: o servidor confere ao abrir o app, ao voltar para ele e a cada 5 minutos
  Timer? _relogioLinhas;
  DateTime? _linhasEm;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _conferirLinhas();
  }

  Future<void> _conferirLinhas() async {
    final agora = DateTime.now();
    if (modoJogo.value > 0 || (_linhasEm != null && agora.difference(_linhasEm!).inSeconds < 60)) return; // nunca no meio de uma partida
    _linhasEm = agora;
    try {
      final r = await widget.api.post('/mercado/linhas/conferir', {});
      final novos = ((r['novos'] as List?) ?? const []).whereType<Map>().toList();
      if (novos.isEmpty || !mounted) return;
      saldoMudou.value++; // o número do sino sobe
      if (modoJogo.value > 0) return; // entrou numa partida enquanto conferia: fica só no sino
      final g = novos.first['grafico'];
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        duration: const Duration(seconds: 6),
        content: Text(novos.length == 1 ? '🔔 ${novos.first['titulo']}' : '🔔 O preço chegou em ${novos.length} linhas suas'),
        action: SnackBarAction(
          label: 'VER',
          onPressed: () {
            if (!mounted) return;
            if (novos.length > 1 || g is! Map) {
              _abrirAlertas();
              return;
            }
            _irPara(6);
            _chaves[6].currentState?.push(rotaGrafico(widget.api, caminho: '${g['caminho']}', codigo: '${g['codigo']}', moeda: '${g['moeda']}'));
          },
        ),
      ));
    } catch (_) {} // sem internet ou servidor antigo: confere na próxima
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
    _irPara(_ordem[pos], sentido: -passo);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _relogioLinhas?.cancel();
    abaPedida.removeListener(_trocarPedida);
    modoJogo.removeListener(_redesenhar);
    mercadoNaCarteira.removeListener(_redesenhar);
    perfilPedido.removeListener(_abrirPerfil);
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
    if (i == 5) return MesaTradeTela(api: widget.api);
    if (i == 6) return MercadoArea(api: widget.api);
    return EmBreveTela(titulo: _itens[i].$1, icone: _itens[i].$3);
  }


  void _tocar(int i) {
    Tour.evento('aba_$i');
    if (i == 6 && _aba != 6) mercadoSubAba.value = 0; // botão Mercado do menu abre na Carteira (a Análise abre pelo botão da Home)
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
        extendBody: _homeInicial, // na tela da arena, o céu continua por trás do menu de baixo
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
                          observers: [if (i == 0) _pilhaInicio, if (i == 6) _pilhaMercado, if (i == 3) _pilhaRanking, if (i == 2) _pilhaAprender, if (i == 5) _pilhaMesa],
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

  /// Menu de baixo: Loja, Mercado (Carteira + Análise), Início, Ranking e Aprender numa barra arredondada; o item aberto fica dourado.
  static const _ordem = [4, 6, 0, 3, 2];
  static const _iconeNav = {0: 'assets/home3/nav_inicio.webp', 6: 'assets/home3/nav_mercado.webp', 4: 'assets/home3/nav_loja.webp', 3: 'assets/home3/nav_ranking.webp', 2: 'assets/home3/nav_aprender.webp'};

  Widget _barra() {
    return SafeArea(
      top: false,
      child: LayoutBuilder(builder: (ctx, c) {
        final w = c.maxWidth;
        final hBase = dsAlturaBase(w);
        return SizedBox(
          height: hBase * 1.3 + 6,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              height: hBase * 1.12,
              decoration: const BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A2F5E), Color(0xFF0B1636)]),
                border: Border(top: BorderSide(color: Color(0xFF3A5A9E), width: 1.6)),
                boxShadow: [BoxShadow(color: Color(0x88000000), blurRadius: 14, offset: Offset(0, -2))],
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final (k, i) in _ordem.indexed) ...[
                  if (k > 0) Container(width: 1.2, color: const Color(0x553FA2FF)),
                  Expanded(child: _botao(i)),
                ],
              ]),
            ),
          ),
        );
      }),
    );
  }

  static const _iconeSimples = {6: Icons.account_balance_wallet_rounded, 4: Icons.shopping_cart_rounded, 3: Icons.emoji_events_rounded, 5: Icons.style_rounded};

  Widget _botao(int i) {
    final ativo = i == _aba;
    final rotulo = _itens[i].$1;
    const ouro = Color(0xFFFFC233);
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
           padding: const EdgeInsets.fromLTRB(4, 6, 4, 4),
           decoration: ativo
               ? const BoxDecoration(
                   gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFD866), Color(0xFFD98E0A)]),
                   border: Border(top: BorderSide(color: Color(0xFFFFF1B8), width: 2)),
                 )
               : const BoxDecoration(),
           child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Expanded(
              child: AnimatedScale(
                duration: const Duration(milliseconds: 180),
                scale: ativo ? 1.12 : 0.92,
                child: _iconeNav[i] != null
                    ? Image.asset(_iconeNav[i]!, fit: BoxFit.contain)
                    : FittedBox(child: Icon(_iconeSimples[i], color: ativo ? ouro : const Color(0xFF8FC4FF))),
              ),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(rotulo, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: ativo ? const Color(0xFF4A2A00) : Colors.white)),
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
  String? frente; // nome da tela que está por cima
  void _troca(int d, Route? topo) {
    n += d;
    if (topo is! PopupRoute) frente = topo?.settings.name;
    WidgetsBinding.instance.addPostFrameCallback((_) => mudou());
  }

  @override
  void didPush(Route route, Route? previousRoute) => _troca(1, route);
  @override
  void didPop(Route route, Route? previousRoute) => _troca(-1, previousRoute);
  @override
  void didRemove(Route route, Route? previousRoute) => _troca(-1, previousRoute);
  @override
  void didReplace({Route? newRoute, Route? oldRoute}) => _troca(0, newRoute);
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


/// Aba Liga: os troféus e a liga do jogador (a mesma tela que abre ao tocar na arena).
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
    if (_t != null) {
      return DivisoesTela(t: _t!, jogo: 'trade', aoJogar: () async {
        await procurarAdversario(context, widget.api);
        if (mounted) _carregar(); // voltou da partida: troféus e últimos resultados atualizados
      });
    }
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
