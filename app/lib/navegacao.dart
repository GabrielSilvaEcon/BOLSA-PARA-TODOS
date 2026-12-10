import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'mensagens.dart';
import 'aprender.dart';
import 'api.dart';
import 'cabecalho.dart';
import 'home.dart';
import 'tour.dart';
import 'loja.dart';
import 'perfil.dart';
import 'mercado.dart';
import 'ranking.dart';
import 'versao.dart';

/// Itens da barra de baixo, na mesma ordem do app antigo: (nome, ícone 3D da arte da barra, ícone simples para a tela "em breve").
const _itens = <(String, String, IconData)>[
  ('Início', 'assets/nav/inicio.webp', Icons.home_outlined),
  ('Negociar', 'assets/home/ic_grafico.webp', Icons.candlestick_chart_outlined),
  ('Aprender', 'assets/nav/aprender.webp', Icons.menu_book_outlined),
  ('Ranking', 'assets/nav/ranking.webp', Icons.emoji_events_outlined),
  ('Loja', 'assets/nav/loja.webp', Icons.shopping_cart_outlined),
];

/// Pedido de troca de aba vindo de dentro de uma tela (ex.: "Jogar agora" da Home abre a aba Jogos).
final abaPedida = ValueNotifier<int?>(null);

/// Abre a aba [i] da barra de baixo (0 Início, 1 Negociar, 2 Aprender, 3 Ranking, 4 Loja).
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

class _PrincipalState extends State<Principal> {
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
  }

  @override
  void dispose() {
    abaPedida.removeListener(_trocarPedida);
    modoJogo.removeListener(_redesenhar);
    super.dispose();
  }

  void _redesenhar() {
    if (mounted) setState(() {});
  }

  void _trocarPedida() {
    final i = abaPedida.value;
    if (i == null) return;
    abaPedida.value = null;
    if (mounted && i != _aba) setState(() => _aba = i);
  }

  Widget _raiz(int i) {
    if (i == 0) return HomeTela(api: widget.api);
    if (i == 1) return MercadoTela(api: widget.api);
    if (i == 2) return AprenderTela(api: widget.api);
    if (i == 3) return RankingTela(api: widget.api);
    if (i == 4) return LojaTela(api: widget.api);
    return EmBreveTela(titulo: _itens[i].$1, icone: _itens[i].$3);
  }

  void _tocar(int i) {
    Tour.evento('aba_$i');
    if (i == _aba) {
      _chaves[i].currentState?.popUntil((r) => r.isFirst); // tocar na aba aberta volta para o começo dela
      return;
    }
    setState(() => _aba = i);
  }

  /// Botão "voltar" do celular: volta dentro da aba; no começo de uma aba, vai para o Início; no Início, sai do app.
  void _voltar() {
    final nav = _chaves[_aba].currentState;
    if (nav != null && nav.canPop()) {
      nav.pop();
    } else if (_aba != 0) {
      setState(() => _aba = 0);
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
    await _chaves[_aba].currentState?.push(MaterialPageRoute(builder: (_) => MensagensTela(api: widget.api)));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _voltar();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0A1A45),
        body: Column(
          children: [
            if (modoJogo.value == 0 && !_semCabecalho) SafeArea(bottom: false, child: Cabecalho(api: widget.api, abrirAlertas: _abrirAlertas, abrirPerfil: _abrirPerfil)),
            if (modoJogo.value == 0) const AvisoVersao(),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: modoJogo.value == 0 && !_semCabecalho,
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
                          onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => _raiz(i)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: modoJogo.value > 0 ? null : _barra(),
      ),
    );
  }

  /// Barra de baixo no estilo da arte do jogo: moldura dourada, casas roxas com os ícones 3D, a aba aberta com moldura dourada
  /// e brilho, e o mascote espiando por cima do canto esquerdo.
  Widget _barra() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF3E6FD0), Color(0xFF1C3C8A)],
                ),
                boxShadow: const [
                  BoxShadow(color: Color(0xCC000000), blurRadius: 18, offset: Offset(0, 8)),
                ],
              ),
              child: Container(
                padding: const EdgeInsets.fromLTRB(5, 6, 5, 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(23.5),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF12285F), Color(0xFF0A1A45)],
                  ),
                ),
                child: Row(
                  children: [
                    for (var i = 0; i < _itens.length; i++) ...[
                      if (i > 0) const SizedBox(width: 4),
                      Expanded(child: _botao(i)),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _botao(int i) {
    final ativo = i == _aba;
    final (rotulo, arte, _) = _itens[i];
    return TourAlvo(
      id: 'nav_$i',
      child: Semantics(
      button: true,
      selected: ativo,
      label: rotulo,
      child: GestureDetector(
        onTap: () => _tocar(i),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 62,
          padding: const EdgeInsets.fromLTRB(2, 4, 2, 3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: ativo ? const [Color(0xFF1E3F8F), Color(0xFF102A66)] : const [Color(0xFF162E6A), Color(0xFF0D2052)],
            ),
            border: Border.all(color: ativo ? const Color(0xFFFFC93C) : const Color(0x553A6FD8), width: ativo ? 2.5 : 1),
            boxShadow: ativo ? const [BoxShadow(color: Color(0xCCFFB020), blurRadius: 14, spreadRadius: -1)] : null,
          ),
          child: Column(
            children: [
              Expanded(
                child: AnimatedScale(
                  duration: const Duration(milliseconds: 150),
                  scale: ativo ? 1.12 : 1,
                  child: Image.asset(arte, fit: BoxFit.contain),
                ),
              ),
              const SizedBox(height: 1),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  rotulo,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    shadows: [Shadow(color: Color(0xCC000000), blurRadius: 3, offset: Offset(0, 1))],
                  ),
                ),
              ),
              // tracinho dourado embaixo do item ativo
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                margin: const EdgeInsets.only(top: 2),
                width: ativo ? 34 : 0,
                height: 3,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(2), color: const Color(0xFFFFC93C)),
              ),
            ],
          ),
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
