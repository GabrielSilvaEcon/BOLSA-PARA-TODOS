// Editor do personagem (criação no primeiro acesso e "Editar avatar" no perfil), nas medidas da arte aprovada (largura 1125): o personagem
// no cenário dele, em tempo real, sorteio, categorias, cores e um cartão por opção. Salva só a configuração.
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart' hide Semantics, Text;

import '../aviso.dart';
import '../idioma/pecas.dart';

import '../animacoes.dart' show Pressionavel;
import '../api.dart';
import '../perfil_pecas.dart';
import '../termos.dart' show abrirSite;

import 'cenario.dart';
import 'comprar_peca.dart';
import 'editor_pecas.dart';
import 'personagem.dart';
import '../toque.dart';
import '../corpo_inteiro.dart' show CorpoDanca, alturaDaCabeca, posesDanca;
import '../uniforme.dart' show coresUniforme;

/// Uma categoria do editor: as cores (bolinhas) em cima e as peças (cartões) embaixo. Os nomes dos campos são os do servidor.
typedef _Aba = ({String id, String nome, String? cor, List<String> pecas});
const List<_Aba> _abasTela = [
  (id: 'cabelo', nome: 'CABELO', cor: 'cor_cabelo', pecas: ['cabelo']),
  (id: 'uniforme', nome: 'CORPO', cor: null, pecas: ['corpo', 'jaqueta', 'calca', 'tenis']),
  (id: 'pele', nome: 'PELE', cor: 'pele', pecas: ['detalhe']),
  (id: 'fundo', nome: 'FUNDO', cor: null, pecas: ['fundo']),
  (id: 'olhos', nome: 'OLHOS', cor: null, pecas: ['olhos']),
  (id: 'boca', nome: 'BOCA', cor: null, pecas: ['boca']),
  (id: 'barba', nome: 'BARBA', cor: null, pecas: ['barba']),
  (id: 'oculos', nome: 'ÓCULOS', cor: null, pecas: ['oculos']),
  (id: 'acessorios', nome: 'ACESSÓRIOS', cor: null, pecas: ['chapeu', 'brinco', 'piercing']),
  (id: 'sobrancelhas', nome: 'SOBRANCELHAS', cor: null, pecas: ['sobrancelhas']),
];
const _titulos = {'cor_cabelo': 'COR DO CABELO', 'pele': 'TOM DE PELE', 'detalhe': 'DETALHES DO ROSTO', 'chapeu': 'CABEÇA', 'brinco': 'BRINCOS', 'piercing': 'PIERCING', 'corpo': 'CORPO', 'jaqueta': 'JAQUETA', 'calca': 'CALÇA', 'tenis': 'TÊNIS'};

/// O que dá para mexer no primeiro avatar.
const _noKit = {'corpo', 'cabelo', 'cor_cabelo', 'pele', 'olhos', 'boca', 'oculos', 'sobrancelhas'};

class EditorPersonagem extends StatefulWidget {
  const EditorPersonagem({super.key, required this.api, this.obrigatorio = false, this.aoConcluir, this.kit, this.inicial});
  final Api api;

  /// Primeiro acesso: não dá para sair sem confirmar.
  final bool obrigatorio;
  final VoidCallback? aoConcluir;

  /// Começo de jogo: só as peças que vieram no cofre de boas-vindas ({campo: [ids]}); do resto, só o que é grátis (nada à venda no primeiro avatar).
  final Map<String, dynamic>? kit;

  /// O avatar que a tela anterior já mostra: o editor abre com ele, sem esperar o servidor.
  final Object? inicial;


  @override
  State<EditorPersonagem> createState() => _EditorPersonagemState();
}

class _EditorPersonagemState extends State<EditorPersonagem> {
  late Map<String, String> _cfg = personagemDe(widget.inicial);
  final List<Map<String, String>> _historico = [];
  Map<String, List<Map<String, dynamic>>> _itens = const {};
  String _aba = 'cabelo', _ultimo = '';
  int _sorteios = 0;
  final _rolagem = ScrollController(), _rolagemCor = ScrollController();
  bool _carregando = true, _salvando = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _rolagem.dispose();
    _rolagemCor.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.api.get('/perfil/personagem');
      if (!mounted) return;
      setState(() {
        _itens = {
          for (final a in ((r['catalogo'] as Map?)?['abas'] as List?) ?? const []) '${a['id']}': ((a['itens'] as List?) ?? const []).cast<Map<String, dynamic>>(),
        };
        _itens = _itens.map((c, l) => MapEntry(c, seusPrimeiro(l, _livre)));
        final kit = widget.kit;
        if (kit != null) {
          _itens = {
            for (final MapEntry(:key, :value) in _itens.entries)
              if (_noKit.contains(key)) key: kit[key] is List ? [for (final it in value) if ((kit[key] as List).contains(it['id'])) it] : [for (final it in value) if (_livre(it)) it],
          };
          _cfg = {..._cfg, 'cabelo': '${(kit['cabelo'] as List?)?.firstOrNull ?? _cfg['cabelo']}'};
        }
        if (r['personagem'] != null) _cfg = personagemDe(r['personagem']);
        _carregando = false;
        _erro = null;
      });
      _mostrarEscolhido();
    } catch (e) {
      if (mounted) setState(() {
        _carregando = false;
        _erro = '$e';
      });
    }
  }

  void _escolher(String campo, String id) {
    if (_cfg[campo] == id) return;
    // sair de um item que só estava em teste não vira um passo: desfazer volta para antes do teste
    final testava = (_itens[campo] ?? const <Map<String, dynamic>>[]).any((it) => '${it['id']}' == _cfg[campo] && !_livre(it));
    setState(() {
      if (!testava) _historico.add({..._cfg});
      _cfg = {..._cfg, campo: id};
      if (_historico.isNotEmpty && mapEquals(_historico.last, _cfg)) _historico.removeLast();
      _ultimo = campo;
    });
  }

  void _desfazer() {
    if (_historico.isEmpty) return;
    setState(() => _cfg = _historico.removeLast());
  }

  Future<void> _confirmar() async {
    setState(() => _salvando = true);
    try {
      await salvarPersonagem(widget.api, _cfg);
      if (!mounted) return;
      if (widget.aoConcluir != null) {
        _avisar('Avatar salvo!', tom: TomAviso.bom);
      } else {
        avisar(context, 'Avatar salvo!', tom: TomAviso.bom);
      }
      if (widget.aoConcluir != null) {
        widget.aoConcluir!();
      } else {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) _avisar('$e');
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  bool _livre(Map<String, dynamic> it) => it['liberado'] != false && it['disponivel'] != false;

  void _abrirAba(String id) {
    if (id == _aba) return;
    setState(() => _aba = id);
    _mostrarEscolhido();
  }

  /// Ao abrir uma categoria, a tela já vai até a opção em uso (são 46 cabelos: ela pode estar lá embaixo).
  void _mostrarEscolhido() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final a = _abasTela.firstWhere((x) => x.id == _aba), u = _u;
        int pos(String c) => (_itens[c] ?? const []).indexWhere((i) => i['id'] == _cfg[c]);
        void ir(ScrollController c, double v) {
          if (c.hasClients) c.jumpTo(v.clamp(0.0, c.position.maxScrollExtent));
        }

        ir(_rolagem, a.pecas.length > 1 ? 0 : (pos(a.pecas.first) ~/ 4 - 1) * 326 * u);
        if (a.cor != null) ir(_rolagemCor, (pos(a.cor!) - 5) * 132.3 * u);
      });

  /// Monta um rosto ao acaso, só com o que a pessoa já pode usar. Óculos e enfeites ficam de fora na maioria das vezes.
  void _sortear() {
    final r = Random(), novo = {..._cfg};
    _itens.forEach((campo, itens) {
      if (campo == 'fundo' || campo == 'cenario' || campo == 'corpo' || coresUniforme.containsKey(campo)) return; // sorteia só o rosto
      final livres = [for (final i in itens) if (_livre(i)) '${i['id']}'];
      if (livres.isEmpty || !novo.containsKey(campo)) return;
      novo[campo] = livres.contains('nenhum') && r.nextDouble() < .6 ? 'nenhum' : livres[r.nextInt(livres.length)];
    });
    setState(() {
      _historico.add({..._cfg});
      _cfg = novo;
      _sorteios++;
    });
    _mostrarEscolhido();
  }

  void _cenario() => escolherCenario(context, widget.api,
      itens: _itens['cenario']!, cfg: _cfg, atual: () => _cfg['cenario']!, livre: _livre, aoEscolher: (id) => _escolher('cenario', id),
      aoErro: (e) => mounted ? _avisar(e) : null);

  /// O que está no avatar só para testar: ainda não é da pessoa e não dá para salvar. Vale o último que ela tocou.
  ({String campo, Map<String, dynamic> it})? get _teste {
    final l = [
      for (final MapEntry(key: campo, value: itens) in _itens.entries)
        for (final it in itens) if (it['id'] == _cfg[campo] && !_livre(it)) (campo: campo, it: it),
    ];
    return l.where((x) => x.campo == _ultimo).firstOrNull ?? l.firstOrNull;
  }

  /// Devolve ao avatar a última peça da pessoa naquele lugar.
  void _tirar(String campo) {
    final meus = {for (final it in _itens[campo] ?? const <Map<String, dynamic>>[]) if (_livre(it)) '${it['id']}'};
    _escolher(campo, _historico.reversed.map((c) => c[campo]!).where(meus.contains).firstOrNull ?? (meus.contains(personagemPadrao[campo]) ? personagemPadrao[campo]! : meus.first));
  }

  Future<void> _comprar(String campo, Map<String, dynamic> it) async {
    try {
      if (await comprarPeca(context, widget.api, campo, it, cfg: _cfg) && mounted) setState(() => _itens = {..._itens, campo: seusPrimeiro(_itens[campo]!, _livre)});
    } catch (e) {
      if (mounted) _avisar('$e');
    }
  }

  /// O aviso fica acima do Salvar, para não cobrir o botão.
  void _avisar(String t, {TomAviso tom = TomAviso.erro}) => avisar(context, t, tom: tom, embaixo: _altoRodape);
  double get _altoRodape => 200 * _u + MediaQuery.paddingOf(context).bottom;

  double _u = 1;

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !widget.obrigatorio,
        child: Scaffold(
          backgroundColor: const Color(0xFF1A3668),
          body: MediaQuery.withNoTextScaling(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: SafeArea(
                  bottom: false,
                  child: LayoutBuilder(builder: (_, c) {
                    final u = _u = c.maxWidth / 1125;
                    final a = _abasTela.firstWhere((x) => x.id == _aba);
                    // em tela baixa o palco encolhe, para sobrarem duas fileiras de opções
                    final palco = (c.maxHeight - 1325 * u).clamp(430 * u, 675 * u);
                    return ColoredBox(
                      color: const Color(0xFF152E60),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        _topo(u),
                        LinhaOuro(u: u),
                        SizedBox(height: palco, child: _palco(palco / 675)),
                        LinhaOuro(u: u),
                        _categorias(u),
                        LinhaOuro(u: u),
                        Expanded(child: _opcoes(a, u)),
                        _rodape(u),
                      ]),
                    );
                  }),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _topo(double u) => Container(
        height: 192 * u,
        padding: EdgeInsets.fromLTRB(42 * u, 10 * u, 42 * u, 0),
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A3668), Color(0xFF1D386F)])),
        child: Row(children: [
          if (widget.obrigatorio)
            SizedBox(width: 106 * u)
          else
            BotaoRedondo(key: const Key('editor_voltar'), u: u * 106 / 98, icone: Icons.chevron_left_rounded, rotulo: 'Voltar', aoTocar: () => Navigator.of(context).maybePop()),
          Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: TituloEditor(widget.obrigatorio ? 'CRIE SEU AVATAR' : 'EDITAR AVATAR', u: u)))),
          AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: _historico.isEmpty ? .45 : 1,
            child: BotaoRedondo(key: const Key('editor_desfazer'), u: u * 106 / 98, icone: Icons.undo_rounded, rotulo: 'Desfazer', aoTocar: _desfazer, desenho: SetaDesfazer(48 * u)),
          ),
        ]),
      );

  // ---- o palco: o personagem no cenário dele e o botão Sortear (`v` = unidade da arte, menor quando o palco encolhe)
  static const _corpoPalco = 610 / 922;

  /// O personagem do peito para cima, no meio do cenário, com o rosto que está sendo montado.
  Widget _dePerto(double v) {
    const meio = 290.0;
    final p = posesDanca[3], k = min(1.15, (meio - 18) / alturaDaCabeca(_cfg));
    return Stack(clipBehavior: Clip.none, children: [
      Positioned(
        left: (1125 / 2 - p.rosto.dx * k) * v,
        top: (meio - p.rosto.dy * k) * v,
        width: p.larg * k * v,
        height: p.alt * k * v,
        child: CorpoDanca(3, key: const Key('editor_rosto'), caraDele: true, avatar: 'pg:${jsonEncode(_cfg)}'),
      ),
    ]);
  }

  Widget _palco(double v) => ClipRect(
        child: Stack(alignment: Alignment.topCenter, children: [
            Positioned.fill(
              // o fundo é a cor atrás do rosto nas listas: só na aba dele ela aparece, no lugar do cenário
              child: _aba == 'fundo'
                  ? DecoratedBox(key: const Key('editor_fundo'), decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: fundoDe(_cfg) ?? const [Color(0xFFF5C951), Color(0xFFD18A25)])))
                  : CenarioPerfil(_cfg['cenario']!, desenho: (calmo) => FundoPalco(v, calmo: calmo)),
            ),
            if (_aba == 'uniforme')
              // de corpo inteiro, para ver a roupa
              Positioned(
                bottom: 22 * v,
                width: posesDanca[1].larg * _corpoPalco * v,
                height: posesDanca[1].alt * _corpoPalco * v,
                child: CorpoDanca(1, key: const Key('editor_corpo'), avatar: 'pg:${jsonEncode(_cfg)}'),
              )
            else
              Positioned.fill(
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(_sorteios),
                  tween: Tween(begin: _sorteios == 0 ? 1 : .55, end: 1),
                  duration: const Duration(milliseconds: 550),
                  curve: Curves.elasticOut,
                  builder: (_, e, f) => Transform.scale(scale: e, alignment: Alignment.bottomCenter, child: f),
                  child: _dePerto(v),
                ),
              ),
            if (_aba != 'uniforme') Positioned(right: 38 * v, top: (684 - 197) * v, child: BotaoSortear(key: const Key('editor_sortear'), u: v, giros: _sorteios, aoTocar: _itens.isEmpty ? null : _sortear)),
            if (_aba != 'fundo' && (_itens['cenario'] ?? const []).isNotEmpty)
              Positioned(
                right: 60 * v,
                top: (684 - 197 - 120) * v,
                child: BotaoRedondo(key: const Key('editor_cenario'), u: v * 100 / 98, icone: Icons.edit_rounded, rotulo: 'Trocar o cenário do perfil', aoTocar: _cenario),
              ),
        ]),
      );

  Widget _categorias(double u) => Container(
        height: 112 * u,
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF203B6F), Color(0xFF1C3872)])),
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: 43 * u, vertical: 23 * u),
          children: [
            for (final a in _abasTela)
              if (_itens.isEmpty || a.pecas.any((c) => (_itens[c] ?? const []).isNotEmpty) || _itens[a.cor] != null) // servidor antigo pode não ter a categoria
              Padding(
                padding: EdgeInsets.only(right: 19 * u),
                child: Builder(builder: (cx) => BotaoCategoria(key: ValueKey('aba_${a.id}'), id: a.id, nome: a.nome, u: u, escolhida: a.id == _aba, pele: Color(int.parse('FF${coresPele[_cfg['pele']] ?? coresPele['pele3']}', radix: 16)), aoTocar: () {
                  _abrirAba(a.id);
                  Scrollable.ensureVisible(cx, alignment: .5, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
                })),
              ),
          ],
        ),
      );

  Widget _opcoes(_Aba a, double u) {
    if (_carregando) return const Center(child: CircularProgressIndicator(color: ouroMedio));
    if (_erro != null) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(40 * u),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_erro!, textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: rubik(32 * u)),
            TextButton(onPressed: _carregar, child: const Text('Tentar de novo')),
          ]),
        ),
      );
    }
    final cores = a.cor == null ? const <Map<String, dynamic>>[] : _itens[a.cor] ?? const <Map<String, dynamic>>[];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (cores.isNotEmpty) ...[
        Padding(padding: EdgeInsets.fromLTRB(43 * u, 30 * u, 43 * u, 0), child: SizedBox(height: 36 * u, child: Align(alignment: Alignment.centerLeft, child: TextoOuro(_titulos[a.cor] ?? '', tam: 30 * u, peso: FontWeight.w500)))),
        SizedBox(
          height: 158 * u,
          child: ListView(
            key: ValueKey('cores_${a.cor}'),
            controller: _rolagemCor,
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.fromLTRB(28 * u, 0, 28 * u, 12 * u),
            children: [
              for (final it in cores)
                BolinhaCor(
                  key: ValueKey('opcao_${a.cor}_${it['id']}'),
                  u: u,
                  cor: Color(int.parse('FF${'${it['cor']}'.replaceFirst('#', '')}', radix: 16)),
                  nome: '${it['nome']}',
                  escolhida: _cfg[a.cor] == it['id'],
                  livre: _livre(it),
                  aoTocar: () => _escolher(a.cor!, '${it['id']}'),
                ),
            ],
          ),
        ),
      ] else
        SizedBox(height: 28 * u),
      Expanded(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 40 * u),
          child: PainelOpcoes(
            u: u,
            child: CustomScrollView(
              key: ValueKey('pecas_${a.id}'),
              controller: _rolagem,
              slivers: [
                for (final campo in a.pecas) ...[
                  if (_titulos[campo] != null && (_itens[campo] ?? const []).isNotEmpty)
                    SliverToBoxAdapter(child: Padding(padding: EdgeInsets.fromLTRB(31 * u, 28 * u, 31 * u, 0), child: Align(alignment: Alignment.centerLeft, child: TextoOuro(_titulos[campo]!, tam: 28 * u, peso: FontWeight.w500)))),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(31 * u, (_titulos[campo] == null ? 31 : 18) * u, 31 * u, 0),
                    sliver: SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, mainAxisSpacing: 26 * u, crossAxisSpacing: 26 * u, mainAxisExtent: 300 * u),
                      delegate: SliverChildListDelegate([for (final it in _itens[campo] ?? const <Map<String, dynamic>>[]) _cartao(campo, it, u)]),
                    ),
                  ),
                ],
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(31 * u, 34 * u, 31 * u, 34 * u),
                    child: Semantics(
                      button: true,
                      child: Toque(
                        key: const Key('credito_personagem'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () async {
                          if (!await abrirSite(licencaPersonagem) && context.mounted) avisar(context, 'Não consegui abrir o navegador.', tom: TomAviso.erro);
                        },
                        child: Text(creditoPersonagem, textAlign: TextAlign.center, style: rubik(27 * u, cor: const Color(0xB3FFFFFF))),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ]);
  }

  Widget _cartao(String campo, Map<String, dynamic> it, double u) {
    final id = '${it['id']}';
    return CartaoOpcao(
      key: ValueKey('opcao_${campo}_$id'),
      u: u,
      nome: '${it['nome']}',
      preco: _livre(it) ? null : it['so_em'] is Map ? '${(it['so_em'] as Map)['texto']}' : it['so_liga'] != null ? 'Liga ${it['so_liga']}' : '${it['preco_tc']} TC',
      escolhido: _cfg[campo] == id,
      aoTocar: () => _escolher(campo, id),
      child: PecaSozinha(campo, id, cfg: _cfg, disco: true),
    );
  }

  Widget _rodape(double u) => Container(
        padding: EdgeInsets.fromLTRB(38 * u, 29 * u, 38 * u, max(28 * u, MediaQuery.paddingOf(context).bottom + 10 * u)),
        decoration: BoxDecoration(
          color: const Color(0xFF1D386F),
          border: Border(top: BorderSide(color: const Color(0xFF355798), width: 4 * u)),
        ),
        child: _teste != null
            ? BarraTeste(u: u, item: _teste!.it, aoTirar: () => _tirar(_teste!.campo), aoComprar: () => _comprar(_teste!.campo, _teste!.it))
            : Pressionavel(
                key: const Key('editor_salvar'),
                aoTocar: _carregando || _salvando || _erro != null ? null : _confirmar,
                child: BotaoVerde('SALVAR AVATAR', u: u, ocupado: _salvando),
              ),
      );
}

/// Porta do primeiro acesso: conta nova sem personagem vai para o editor antes de jogar; as demais seguem direto.
class PortaoPersonagem extends StatefulWidget {
  const PortaoPersonagem({super.key, required this.api, required this.child});
  final Api api;
  final Widget child;
  @override
  State<PortaoPersonagem> createState() => _PortaoPersonagemState();
}

class _PortaoPersonagemState extends State<PortaoPersonagem> {
  bool? _obrigatorio;

  @override
  void initState() {
    super.initState();
    _checar();
  }

  Future<void> _checar() async {
    try {
      final r = await widget.api.get('/perfil/personagem');
      if (mounted) setState(() => _obrigatorio = r['obrigatorio'] == true);
    } catch (_) {
      if (mounted) setState(() => _obrigatorio = false);       // falha de rede não trava o jogo de quem já tem conta
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_obrigatorio == null) return const Scaffold(backgroundColor: Color(0xFF0C276C), body: Center(child: CircularProgressIndicator()));
    if (_obrigatorio!) return EditorPersonagem(api: widget.api, obrigatorio: true, aoConcluir: () => setState(() => _obrigatorio = false));
    return widget.child;
  }
}
