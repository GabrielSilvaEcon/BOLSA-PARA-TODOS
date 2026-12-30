import 'dart:convert';
import 'conquistas_batalha.dart' show abrirMissoes;
import 'inicio_cena.dart';
import 'passe_tela.dart';
import 'sem_conexao.dart';
import 'visual_batalha.dart';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'animacoes.dart';
import 'api.dart';
import 'avisos_celular.dart';
import 'cla/cla_inicio.dart' show ClaInicio;
import 'conta.dart' show ContaTela;
import 'compras.dart';
import 'confirmacao.dart' show mostrarRecado;
import 'convite_avisos.dart';
import 'efeitos_home.dart';
import 'fim_temporada.dart' show mostrarFimTemporada;
import 'cofres.dart' show abrirMeusCofres;
import 'mensagens.dart';
import 'cabecalho.dart';
import 'personagem/cenario.dart' show avatarSalvo;
import 'navegacao.dart';
import 'perfil_meu.dart' show rotaPerfil;
import 'social.dart';
import 'portal.dart';
import 'liga_tela.dart';
import 'relatorio_trader.dart';
import 'treino/treino_tela.dart';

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
    avatarSalvo.removeListener(_trocouAvatar);
    AvisosCelular.tocou.removeListener(_doAviso);
    _pulso.dispose();
    super.dispose();
  }

  Map<String, dynamic>? _eu, _home;
  Map? _conq; // /batalha/conquistas: a missão do dia
  int _nMensagens = 0;
  Map _cart = const {}; // /carteira: patrimônio em T\$
  bool _caiu = false;
  String? _motivo;
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    _carregar();
    Efeitos.reduzidos.addListener(_efeitosMudaram);
    saldoMudou.addListener(_saldoMudou);
    avatarSalvo.addListener(_trocouAvatar);
    AvisosCelular.tocou.addListener(_doAviso);
    retomarCompras(widget.api, aoEntregar: _compraEntregue);
  }

  /// O avatar que acabou de ser salvo entra no topo na hora, sem o antigo aparecer enquanto o servidor responde.
  void _trocouAvatar() {
    if (mounted && _eu != null) setState(() => _eu = _comAvatar(_eu!));
  }

  static Map<String, dynamic> _comAvatar(Map<String, dynamic> eu) => {...eu, 'avatar_img': 'pg:${jsonEncode(avatarSalvo.value)}', 'perfil': {...?(eu['perfil'] as Map?), 'personagem': avatarSalvo.value}};

  /// Saldo mudou em outra tela (fim de partida, loja, lição): relê o patrimônio sem a tela de carregando.
  void _saldoMudou() {
    if (!mounted) return;
    widget.api.get('/trade/saldo').then((r) {
      if (r['saldo'] != null) patrimonioConhecido = r['saldo'];
      if (mounted) setState(() => _cart = {'patrimonio': r['saldo']});
    }).catchError((_) {});
    carregarVisualBatalha(widget.api);
    widget.api.get('/home').then(_receber).catchError((_) {});
  }

  void _receber(Map<String, dynamic> r) {
    if (!mounted) return;
    setState(() => _home = r);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) mostrarFimTemporada(context, widget.api, (r['competicao'] as Map?)?['fim_temporada']);
    });
    AvisosCelular.atualizar(home: r, api: widget.api).then((_) => _doAviso(convidar: true));
  }

  /// Uma compra paga que tinha ficado no caminho acabou de ser entregue.
  void _compraEntregue(Map<String, dynamic> r) {
    if (!mounted) return;
    saldoMudou.value++;
    mostrarRecado(context, titulo: 'COMPRA CONFIRMADA', texto: r['tc'] is num && r['tc'] > 0 ? 'Você recebeu ${r['tc']} TC!' : 'Passe Premium liberado!');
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
    });
    try {
      widget.api.get('/mensagens/contagem').then((r) {
        if (mounted) setState(() => _nMensagens = (r['n'] as num?)?.toInt() ?? 0);
      }).catchError((_) {});
      widget.api.get('/trade/saldo').then((r) {
        if (r['saldo'] != null) patrimonioConhecido = r['saldo'];
        if (mounted) setState(() => _cart = {'patrimonio': r['saldo']});
      }).catchError((_) {});
      widget.api.get('/home').then(_receber).catchError((_) {});
      widget.api.get('/batalha/conquistas').then((r) {
        if (mounted) setState(() => _conq = r);
      }).catchError((_) {});
      final salvo = avatarSalvo.value, r = await widget.api.get('/eu');
      // um avatar salvo depois deste pedido vale mais do que a resposta dele
      if (mounted) setState(() => (_eu = identical(salvo, avatarSalvo.value) ? r : _comAvatar(r), _caiu = false));
    } catch (e) {
      if (mounted) setState(() => (_caiu = true, _motivo = motivoDoServidor(e)));
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  /// Leva para a tela do aviso que o jogador tocou. Com outra tela aberta (uma partida, por exemplo) não tira ninguém do lugar.
  Future<void> _doAviso({bool convidar = false}) async {
    final a = await AvisosCelular.aberto();
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (a != null) return _tocar(a);
    if (!convidar || !await AvisosCelular.convidar() || !mounted) return;
    await convidarAvisos(context);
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
      body: _caiu && _eu == null
          ? SemConexao(aoTentar: _carregar, motivo: _motivo, aoSair: () => Supabase.instance.client.auth.signOut())
          : _carregando && _eu == null
              ? SafeArea(child: Padding(padding: const EdgeInsets.all(10), child: _esqueleto()))
              : RefreshIndicator(onRefresh: _carregar, child: _cena()),
    );
  }

  Widget _cena() {
    meuAvatar = _eu?['avatar_img']; // a busca de adversário usa o avatar, o nome e o clã daqui
    final pf = _eu?['perfil'] as Map?;
    meuNome = [pf?['nome'], pf?['usuario']].whereType<String>().where((n) => n.isNotEmpty).firstOrNull;
    meuCla = (_home?['cla'] as Map?)?['nome'] as String?;
    final patr = _cart['patrimonio'] ?? patrimonioConhecido;
    return CenaInicio(
      api: widget.api,
      eu: _eu ?? const {},
      home: _home ?? const {},
      saldo: patr is num ? patr : null,
      missao: _missao,
      missoesFeitas: ((_conq?['missoes'] as List?) ?? const []).isNotEmpty && _missao == null,
      mensagens: _nMensagens,
      pulso: _pulso,
      aoTocar: _tocar,
    );
  }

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
        await abrirRelatorioTrader(context, widget.api); // o T\$: de onde veio o lucro e o prejuízo
      case 'loja':
        abrirAba(4);
      case 'amigos':
        await abrirAmigos(context, widget.api);
        if (mounted) _carregar();
      case 'mensagens':
        await abrirMensagens(context, widget.api);
        if (mounted) _carregar();
      case 'config':
        await _abrir(ContaTela(api: widget.api));
      case 'relatorio':
        await abrirRelatorioTrader(context, widget.api);
      case 'cofres':
        await abrirMeusCofres(context, widget.api);
        if (mounted) _carregar();
      case 'passe':
        await _abrir(PasseTela(api: widget.api));
      case 'treino':
        await abrirTreino(context, widget.api, _eu?['avatar_img']);
      case 'missao':
        await abrirMissoes(context, widget.api);
        if (mounted) _carregar();
      case 'liga':
        await abrirLiga(context, widget.api, (_eu?['perfil'] as Map?)?['personagem']);
        if (mounted) _carregar(); // prêmios resgatados: a bolinha da liga e o patrimônio mudam
      case 'guerra':
        await _abrir(ClaInicio(api: widget.api, aba: 1));
      case 'mesa':
        abrirAba(5);
    }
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
}


/// Pontinha do balão do menu "Mais".
