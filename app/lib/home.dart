import 'conquistas_batalha.dart' show abrirConquistasBatalha;
import 'inicio_cena.dart';
import 'passe_tela.dart';
import 'pecas_ouro.dart';
import 'perfil_pecas.dart' show rubik;
import 'visual_batalha.dart';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'animacoes.dart';
import 'api.dart';
import 'carteira.dart';
import 'conta.dart' show ContaTela;
import 'efeitos_home.dart';
import 'cla/cla_inicio.dart' show ClaInicio;
import 'mensagens.dart';
import 'cabecalho.dart';
import 'navegacao.dart';
import 'perfil_meu.dart' show rotaPerfil;
import 'social.dart';
import 'portal.dart';
import 'procurar.dart';
import 'liga_tela.dart';
import 'relatorio_trader.dart';
import 'escola/escola.dart';

/// Tela inicial (a "capa" do jogo): carrega `GET /eu`, `GET /home` e a missão do dia e leva cada toque para a tela certa. O desenho é a [CenaInicio].
/// Nível em que o Clã abre (o jogador novo conhece primeiro o treino, a batalha e as lições).
const nivelCla = 5;

/// Clã liberado para este nível? Sem nível conhecido (carregando), libera.
bool claLiberado(int? nivel) => nivel == null || nivel >= nivelCla;

class HomeTela extends StatefulWidget {
  const HomeTela({super.key, required this.api});
  final Api api;

  @override
  State<HomeTela> createState() => _HomeTelaState();
}

class _HomeTelaState extends State<HomeTela> with TickerProviderStateMixin {
  late final AnimationController _pulso = AnimationController(vsync: this, duration: const Duration(seconds: 10))..repeat();

  @override
  void dispose() {
    Efeitos.reduzidos.removeListener(_efeitosMudaram);
    saldoMudou.removeListener(_saldoMudou);
    _pulso.dispose();
    super.dispose();
  }

  Map<String, dynamic>? _eu, _home;
  Map? _conq; // /batalha/conquistas: a missão do dia
  int _nMensagens = 0;
  Map _cart = const {}; // /carteira: patrimônio em T\$
  String? _erro;
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    _carregar();
    Efeitos.reduzidos.addListener(_efeitosMudaram);
    saldoMudou.addListener(_saldoMudou);
  }

  /// Saldo mudou em outra tela (fim de partida, loja, lição): relê o patrimônio sem a tela de carregando.
  void _saldoMudou() {
    if (!mounted) return;
    widget.api.get('/trade/saldo').then((r) {
      if (r['saldo'] != null) patrimonioConhecido = r['saldo'];
      if (mounted) setState(() => _cart = {'patrimonio': r['saldo']});
    }).catchError((_) {});
    carregarVisualBatalha(widget.api);
    widget.api.get('/home').then((r) {
      if (mounted) setState(() => _home = r);
    }).catchError((_) {});
  }

  void _efeitosMudaram() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    Efeitos.iniciar(context); // decide sozinho se o celular aguenta os efeitos
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      widget.api.get('/mensagens/contagem').then((r) {
        if (mounted) setState(() => _nMensagens = (r['n'] as num?)?.toInt() ?? 0);
      }).catchError((_) {});
      widget.api.get('/trade/saldo').then((r) {
        if (r['saldo'] != null) patrimonioConhecido = r['saldo'];
        if (mounted) setState(() => _cart = {'patrimonio': r['saldo']});
      }).catchError((_) {});
      widget.api.get('/home').then((r) {
        if (mounted) setState(() => _home = r);
      }).catchError((_) {});
      widget.api.get('/batalha/conquistas').then((r) {
        if (mounted) setState(() => _conq = r);
      }).catchError((_) {});
      final r = await widget.api.get('/eu');
      if (mounted) setState(() => _eu = r);
    } catch (e) {
      if (mounted) setState(() => _erro = 'Não consegui carregar a sua Home agora.');
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  /// Abre uma tela e, na volta, relê a Home (missões, troféus e o desafio podem ter mudado).
  Future<void> _abrir(Widget t) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => t));
    if (mounted) _carregar();
  }

  /// Abre o Meu Perfil (o cartão com nome e liga).
  Future<void> _perfil() async {
    await Navigator.of(context).push(rotaPerfil(widget.api));
    if (mounted) _carregar();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: _carregando && _eu == null
          ? SafeArea(child: Padding(padding: const EdgeInsets.all(10), child: _esqueleto()))
          : _erro != null && _eu == null
              ? SafeArea(child: _erroTela())
              : RefreshIndicator(onRefresh: _carregar, child: _cena()),
    );
  }

  Widget _cena() {
    ligaArena.value = '${_div['id'] ?? 'bronze'}'; // o portal da batalha usa a liga daqui
    final patr = _cart['patrimonio'] ?? patrimonioConhecido;
    return CenaInicio(
      api: widget.api,
      eu: _eu ?? const {},
      home: _home ?? const {},
      saldo: patr is num ? patr : null,
      missao: _missao,
      mensagens: _nMensagens,
      claAberto: claLiberado(_nivelAtual),
      modo: _modos[modoBatalha.value] ?? _modos['rapida']!,
      pulso: _pulso,
      aoTocar: _tocar,
    );
  }

  static const _modos = {'rapida': 'Rápida · 2 minutos', 'intermediaria': 'Média · 1 hora por barra', 'longa': 'Longa · 1 dia por barra'};

  /// A missão do dia que aparece no cartão: a que já pode ser resgatada ou, sem nenhuma pronta, a primeira ainda aberta.
  Map? get _missao {
    final m = ((_conq?['missoes'] as List?) ?? const []).cast<Map>().where((m) => m['pego'] != true).toList();
    return m.where((m) => (m['progresso'] as num? ?? 0) >= (m['meta'] as num? ?? 1)).firstOrNull ?? m.firstOrNull;
  }

  Future<void> _tocar(String id) async {
    switch (id) {
      case 'perfil':
        await _perfil();
      case 'carteira':
        await _abrir(CarteiraTela(api: widget.api));
      case 'loja':
        abrirAba(4);
      case 'amigos':
        await abrirAmigos(context, widget.api);
        if (mounted) _carregar();
      case 'mensagens':
        await abrirMensagens(context, widget.api);
        if (mounted) _carregar();
      case 'menu':
        await _menu();
      case 'passe':
        await _abrir(PasseTela(api: widget.api));
      case 'treino':
        await abrirEscola(context, widget.api);
      case 'cla':
        _tocarCla();
      case 'conquistas' || 'missao':
        await abrirConquistasBatalha(context, widget.api);
        if (mounted) _carregar();
      case 'liga':
        await abrirLiga(context, widget.api, (_eu?['perfil'] as Map?)?['personagem']);
        if (mounted) _carregar(); // prêmios resgatados: a bolinha da liga e o patrimônio mudam
      case 'mesa':
        abrirAba(5);
      case 'batalhar':
        await procurarAdversario(context, widget.api);
      case 'modo':
        await _escolherModo();
    }
  }

  /// Janela de escolha: uma linha por opção. Devolve o id da que foi tocada.
  Future<String?> _escolher(String titulo, List<(String, IconData, String, String)> opcoes, {String? atual}) => janelaOuro<String>(context, (c, u) => [
        Text(titulo, style: rubik(68 * u, p: FontWeight.w700, cor: ouroLetra)),
        SizedBox(height: 40 * u),
        for (final (id, icone, nome, texto) in opcoes)
          Padding(
            padding: EdgeInsets.only(bottom: 26 * u),
            child: Semantics(
              button: true,
              selected: id == atual,
              child: GestureDetector(
                key: Key('home_op_$id'),
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(c).pop(id),
                child: PainelOuro(
                  u: u,
                  raio: 34,
                  luz: id == atual,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 40 * u, vertical: 30 * u),
                    child: Row(children: [
                      Icon(icone, size: 92 * u, color: ouroLetra),
                      SizedBox(width: 34 * u),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(nome, style: rubik(54 * u, p: FontWeight.w600)),
                          SizedBox(height: 6 * u),
                          Text(texto, style: rubik(40 * u, cor: cinzaLetra)),
                        ]),
                      ),
                      if (id == atual) Icon(Icons.check_circle_rounded, size: 64 * u, color: ouroLetra),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        SizedBox(height: 10 * u),
        BotaoOuro('FECHAR', u: u, larg: 520, alt: 124, tam: 50, azul: true, aoTocar: () => Navigator.of(c).pop()),
      ]);

  /// Duração da batalha (vale para o próximo BATALHAR).
  Future<void> _escolherModo() async {
    final m = await _escolher('MODO DA BATALHA', const [
      ('rapida', Icons.bolt_rounded, 'Rápida', 'Barras de 15 minutos, cerca de 2 minutos'),
      ('intermediaria', Icons.timelapse_rounded, 'Média', 'Barras de 1 hora'),
      ('longa', Icons.calendar_month_rounded, 'Longa', 'Barras de 1 dia'),
    ], atual: modoBatalha.value);
    if (m != null && mounted) setState(() => modoBatalha.value = m);
  }

  /// Botão de três riscos: o que não tem lugar próprio na tela.
  Future<void> _menu() async {
    final m = await _escolher('MENU', const [
      ('relatorio', Icons.insights_rounded, 'Relatório do Trader', 'Seus lucros, acertos e melhores trades'),
      ('config', Icons.settings_rounded, 'Configurações', 'Conta, sons, avisos e privacidade'),
    ]);
    if (!mounted) return;
    if (m == 'relatorio') await abrirRelatorioTrader(context, widget.api);
    if (m == 'config') await _abrir(ContaTela(api: widget.api));
  }

  /// Nível da conta (do `/eu`); sem leitura ainda, null (não bloqueia nada enquanto carrega).
  int? get _nivelAtual => ((_eu?['nivel'] as Map?)?['nivel'] as num?)?.toInt();

  void _tocarCla() {
    final n = _nivelAtual;
    if (claLiberado(n)) {
      _abrir(ClaInicio(api: widget.api));
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      key: const Key('cla_bloqueado'),
      content: Text('🔒 O Clã abre no nível $nivelCla. Faltam ${nivelCla - (n ?? 0)}: jogue batalhas e faça lições para subir!'),
    ));
  }

  Map get _div => ((_home?['competicao'] as Map?)?['divisao'] as Map?) ?? const {};

  /// Home ainda chegando: os mesmos blocos em cinza, no lugar de um giro no vazio.
  Widget _esqueleto() => const Column(children: [
        Esqueleto(altura: 58, raio: 18),
        SizedBox(height: 8),
        Expanded(child: Esqueleto(raio: 18)),
        SizedBox(height: 8),
        Row(children: [
          Expanded(child: Esqueleto(altura: 74, raio: 18)),
          SizedBox(width: 8),
          Expanded(child: Esqueleto(altura: 74, raio: 18)),
        ]),
        SizedBox(height: 8),
        Esqueleto(altura: 96, raio: 18),
        SizedBox(height: 8),
        Esqueleto(altura: 40, raio: 18),
      ]);

  Widget _erroTela() => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_erro!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _carregar, child: const Text('Tentar de novo')),
          TextButton(onPressed: () => Supabase.instance.client.auth.signOut(), child: const Text('Sair')),
        ]),
      );
}


/// Pontinha do balão do menu "Mais".
