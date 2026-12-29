import 'dart:async';

import 'package:flutter/material.dart' hide Text;

import 'aviso.dart';
import 'idioma/pecas.dart';
import 'package:flutter/services.dart';

import 'mensagens.dart';
import 'aprender_mundos.dart';
import 'api.dart';
import 'barra.dart';
import 'grafico_tela.dart' show rotaGrafico;
import 'mesa_trade.dart' show MesaTradeTela;
import 'home.dart';
import 'loja.dart';
import 'perfil_meu.dart' show rotaPerfil;
import 'procurar.dart' show procurarAdversario;
import 'ranking.dart';
import 'recursos.dart';
import 'carteira.dart';
import 'cla/cla_inicio.dart' show ClaInicio;
import 'som.dart';
import 'versao.dart';

/// Itens da barra de baixo, na mesma ordem do app antigo: (nome, ícone 3D da arte da barra, ícone simples para a tela "em breve").
const _itens = <(String, IconData)>[
  ('Início', Icons.home_outlined),
  ('Negociar', Icons.candlestick_chart_outlined),
  ('Aprender', Icons.menu_book_outlined),
  ('Ranking', Icons.emoji_events_outlined),
  ('Loja', Icons.shopping_cart_outlined),
  ('Minha Mesa', Icons.style_outlined),
  carteiraLigada ? ('Carteira', Icons.account_balance_wallet_outlined) : ('Clã', Icons.shield_outlined),
];

/// Pedido de troca de aba vindo de dentro de uma tela (ex.: "Jogar agora" da Home abre a aba Jogos).
final abaPedida = ValueNotifier<int?>(null);

/// Uma tela com cabeçalho próprio (Carteira) pede para abrir o Meu Perfil: some 1.
final perfilPedido = ValueNotifier<int>(0);

/// Abre a aba [i] (0 Início, 2 Aprender, 3 Ranking, 4 Loja, 5 Minha Mesa, 6 Clã). A 1 não existe mais.
void abrirAba(int i) => abaPedida.value = i;

/// Partida aberta: a barra de baixo some para o gráfico usar a tela inteira (a mesa tem o próprio botão de voltar).
/// Conta as partidas abertas (trocar "Jogar de novo" abre uma e fecha a outra), para não piscar a barra no meio.
final modoJogo = ValueNotifier<int>(0);

/// Uma tela mudou moedas ou nível (baú aberto, compra na Loja): a tela inicial relê os números.
final saldoMudou = ValueNotifier<int>(0);

/// Estrutura do app: a tela, que traz o topo dela, e a barra de navegação fixa embaixo.
/// Cada aba tem a sua própria pilha de telas, então a barra continua visível dentro do Passe, da compra etc.
class Principal extends StatefulWidget {
  const Principal({super.key, required this.api});
  final Api api;

  @override
  State<Principal> createState() => _PrincipalState();
}

class _PrincipalState extends State<Principal> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  int _aba = 0;
  final _chaves = List.generate(_itens.length, (_) => GlobalKey<NavigatorState>());

  /// Quantas telas estão empilhadas na aba Início: na tela inicial (só 1), a arte passa por trás do menu.
  late final _pilhaInicio = _Pilha(_redesenhar);
  bool get _homeInicial => _aba == 0 && _pilhaInicio.n <= 1;

  @override
  void initState() {
    super.initState();
    abaPedida.addListener(_trocarPedida);
    modoJogo.addListener(_redesenhar);
    perfilPedido.addListener(_abrirPerfil);
    conferirVersaoSempre(); // aviso de APK novo (só no app instalado)
    WidgetsBinding.instance.addObserver(this);
    if (carteiraLigada) {
      _relogioLinhas = Timer.periodic(const Duration(minutes: 5), (_) => _conferirLinhas());
      _conferirLinhas();
    }
    Musica.iniciar(); // trilha ambiente: começa ao entrar no jogo
  }

  // ---- aviso das linhas desenhadas no Gráfico: o servidor confere ao abrir o app, ao voltar para ele e a cada 5 minutos
  Timer? _relogioLinhas;
  DateTime? _linhasEm;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (carteiraLigada && state == AppLifecycleState.resumed) _conferirLinhas();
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
      avisar(
        context,
        novos.length == 1 ? '${novos.first['titulo']}' : 'O preço chegou em ${novos.length} linhas suas',
        duracao: const Duration(seconds: 6),
        acao: ('VER', () {
          if (!mounted) return;
          if (novos.length > 1 || g is! Map) {
            _abrirAlertas();
            return;
          }
          _irPara(6);
          _chaves[6].currentState?.push(rotaGrafico(widget.api, caminho: '${g['caminho']}', codigo: '${g['codigo']}', moeda: '${g['moeda']}'));
        }),
      );
    } catch (_) {} // sem internet ou servidor antigo: confere na próxima
  }

  // ---- deslizar para trocar de seção (segunda forma de navegar; os botões continuam valendo)
  late final AnimationController _entrada = AnimationController(vsync: this, duration: const Duration(milliseconds: 260), value: 1);
  final _arrasto = ValueNotifier<double>(0); // só a posição da tela muda: nada é redesenhado enquanto o dedo anda
  double _sentido = 0; // deslocamento do dedo e de onde a seção nova entra (-1 esquerda, 1 direita)

  /// Troca de seção (botão, swipe ou pedido de dentro de uma tela): toca o som da seção só quando muda de verdade.
  void _irPara(int i, {double sentido = 0}) {
    if (i == _aba) return;
    somDaSecao(i);
    setState(() {
      _aba = i;
      _sentido = sentido;
      _arrasto.value = 0;
    });
    if (sentido != 0) _entrada.forward(from: 0);
  }

  bool get _podeDeslizar => modoJogo.value == 0 && !(_chaves[_aba].currentState?.canPop() ?? false);

  void _deslizou(DragEndDetails d, double largura) {
    final v = d.primaryVelocity ?? 0, dx = _arrasto.value;
    _arrasto.value = 0;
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
    perfilPedido.removeListener(_abrirPerfil);
    _entrada.dispose();
    _arrasto.dispose();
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
    if (i == 2) return AprenderTela(api: widget.api);
    if (i == 3) return RankingTela(api: widget.api);
    if (i == 4) return LojaTela(api: widget.api);
    if (i == 5) return MesaTradeTela(api: widget.api);
    if (i == 6 && !carteiraLigada) return _AbaCla(api: widget.api);
    if (i == 6) return ColoredBox(color: const Color(0xFF102869), child: SafeArea(bottom: false, child: CarteiraTela(api: widget.api)));
    return EmBreveTela(titulo: _itens[i].$1, icone: _itens[i].$2);
  }


  void _tocar(int i) {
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
    await _chaves[_aba].currentState?.push(rotaPerfil(widget.api));
  }

  Future<void> _abrirAlertas() async {
    await abrirMensagens(context, widget.api);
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
            if (modoJogo.value == 0) const AvisoVersao(),
            Expanded(
              // o teclado já encolhe esta tela: as telas de dentro não descontam o teclado de novo (senão sobra metade da tela vazia)
              child: ValueListenableBuilder(
                valueListenable: versaoNova,
                // com a faixa de versão nova no alto, é ela que desconta a barra do celular
                builder: (context, nova, tela) => MediaQuery.removeViewInsets(
                  context: context,
                  removeBottom: true,
                  child: Builder(builder: (c) => MediaQuery.removePadding(context: c, removeTop: nova != null && modoJogo.value == 0, child: tela!)),
                ),
                child: LayoutBuilder(builder: (ctx, c) => GestureDetector(
                  // arrasto horizontal: só reconhece se o dedo andar mais na horizontal que na vertical (a rolagem continua);
                  // listas, gráficos e campos com gesto horizontal próprio vencem, porque estão por cima
                  onHorizontalDragUpdate: (d) {
                    if (_podeDeslizar) _arrasto.value += d.delta.dx;
                  },
                  onHorizontalDragEnd: (d) => _deslizou(d, c.maxWidth),
                  onHorizontalDragCancel: () => _arrasto.value = 0,
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_entrada, _arrasto]),
                    builder: (_, filho) {
                      final e = Curves.easeOutCubic.transform(_entrada.value);
                      // o dedo puxa a tela um pouco (com resistência); a seção nova entra deslizando pelo lado certo
                      final dx = _arrasto.value * 0.35 + (1 - e) * _sentido * c.maxWidth * 0.3;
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
          ],
        ),
        bottomNavigationBar: modoJogo.value > 0 ? null : _barra(),
      ),
    );
  }

  /// A ordem das seções no menu de baixo (também a do deslizar com o dedo).
  static const _ordem = [4, 2, 0, 6, 3];

  Widget _barra() => BarraPrincipal(aba: _aba, naHome: _homeInicial, aoTocar: _tocar, aoBatalhar: () => procurarAdversario(_chaves[0].currentContext ?? context, widget.api));
}

/// O clã só existe enquanto a aba dele está aberta: escondido, o bate-papo não fica consultando o servidor.
class _AbaCla extends StatelessWidget {
  const _AbaCla({required this.api});
  final Api api;

  @override
  Widget build(BuildContext context) => TickerMode.of(context) ? ClaInicio(api: api) : const ColoredBox(color: Color(0xFF0B1E49));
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


