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

/// O editor tem dois andares: o grupo em cima e, dentro dele, uma aba por tipo de peça. O id da aba é o nome do campo no servidor.
/// Grupos, abas e peças aparecem sempre em ordem alfabética, no idioma do jogo.
const Map<String, (String, Map<String, String>)> _grupos = {
  'acessorios': ('ACESSÓRIOS', {'brinco': 'BRINCOS', 'chapeu': 'CABEÇA', 'oculos': 'ÓCULOS', 'piercing': 'PIERCING'}),
  'cabelo': ('CABELO', {'cor_cabelo': 'COR', 'cabelo': 'CORTE'}),
  'corpo': ('CORPO', {'calca': 'CALÇA', 'jaqueta': 'JAQUETA', 'tenis': 'TÊNIS', 'corpo': 'TIPO'}),
  'fundo': ('FUNDO', {'fundo': 'FUNDO'}),
  'rosto': ('ROSTO', {'barba': 'BARBA', 'boca': 'BOCA', 'detalhe': 'DETALHES', 'olhos': 'OLHOS', 'pele': 'PELE', 'sobrancelhas': 'SOBRANCELHAS'}),
};
String _grupoDe(String aba) => _grupos.keys.firstWhere((g) => _grupos[g]!.$2.containsKey(aba));

/// O bigode simples é um "detalhe" no servidor, mas quem procura olha em Barba.
const _bigode = 'mustache';

/// O que dá para mexer no primeiro avatar.
const _noKit = {'corpo', 'cabelo', 'cor_cabelo', 'pele', 'olhos', 'boca', 'oculos', 'sobrancelhas'};

typedef _Opcao = ({String campo, Map<String, dynamic> it});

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
  final _rolagem = ScrollController();

  /// A última aba aberta em cada grupo.
  final Map<String, String> _abaDoGrupo = {'cabelo': 'cabelo'};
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
    super.dispose();
  }

  Future<void> _carregar() async {
    try {
      final antes = widget.api.lembrar('/perfil/personagem');
      if (antes != null) {
        _receber(antes);
        _mostrarEscolhido();
      }
      final r = await widget.api.get('/perfil/personagem');
      if (!mounted) return;
      _receber(r);
      if (antes == null) _mostrarEscolhido(); // a lista não pula com a pessoa já escolhendo
    } catch (e) {
      if (mounted) setState(() {
        _carregando = false;
        _erro = '$e';
      });
    }
  }

  void _receber(Map<String, dynamic> r) {
    setState(() {
      _itens = {
        for (final a in ((r['catalogo'] as Map?)?['abas'] as List?) ?? const []) '${a['id']}': ((a['itens'] as List?) ?? const []).cast<Map<String, dynamic>>(),
      };
      final kit = widget.kit;
      if (kit != null) {
        _itens = {
          for (final MapEntry(:key, :value) in _itens.entries)
            if (_noKit.contains(key)) key: kit[key] is List ? [for (final it in value) if ((kit[key] as List).contains(it['id'])) it] : [for (final it in value) if (_livre(it)) it],
        };
        if (_historico.isEmpty) _cfg = {..._cfg, 'cabelo': '${(kit['cabelo'] as List?)?.firstOrNull ?? _cfg['cabelo']}'};
      }
      if (r['personagem'] != null && _historico.isEmpty) _cfg = personagemDe(r['personagem']); // quem já começou a mudar não perde o que escolheu
      _carregando = false;
      _erro = null;
    });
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
    setState(() {
      _aba = id;
      _abaDoGrupo[_grupoDe(id)] = id;
    });
    _mostrarEscolhido();
  }

  /// As abas de um grupo que têm o que mostrar (servidor antigo e primeiro avatar podem não ter todas).
  List<MapEntry<String, String>> _abasDe(String g) =>
      emOrdem([for (final a in _grupos[g]!.$2.entries) if (_itens.isEmpty || (_itens[a.key] ?? const []).isNotEmpty) a], (a) => a.value);

  /// As opções de uma aba, com o campo que cada uma muda.
  List<_Opcao> _opcoesDe(String aba) => [
        for (final it in _itens[aba] ?? const <Map<String, dynamic>>[]) if (aba != 'detalhe' || it['id'] != _bigode) (campo: aba, it: it),
        if (aba == 'barba') for (final it in _itens['detalhe'] ?? const <Map<String, dynamic>>[]) if (it['id'] == _bigode) (campo: 'detalhe', it: it),
      ];

  /// As opções na ordem da tela: as da pessoa e, depois, as que ela ainda não tem. Cada parte em ordem alfabética.
  (List<_Opcao>, List<_Opcao>) _partes(String aba) {
    final l = emOrdem(_opcoesDe(aba), (o) => '${o.it['nome']}', primeiro: (o) => semPeca(o.it));
    return ([for (final o in l) if (_livre(o.it)) o], [for (final o in l) if (!_livre(o.it)) o]);
  }

  bool _emUso(_Opcao o) => _cfg[o.campo] == o.it['id'] && !(o.campo == 'barba' && o.it['id'] == 'nenhum' && _cfg['detalhe'] == _bigode);

  void _tocar(_Opcao o) {
    final id = '${o.it['id']}';
    // o bigode divide a aba com a barba: tocar de novo tira, e "Sem barba" tira os dois
    if (o.campo == 'detalhe' && id == _bigode && _emUso(o)) return _escolher('detalhe', 'nenhum');
    if (o.campo == 'barba' && id == 'nenhum' && _cfg['detalhe'] == _bigode) _escolher('detalhe', 'nenhum');
    _escolher(o.campo, id);
  }

  /// Ao abrir uma aba, a tela já vai até a opção em uso (são 46 cabelos: ela pode estar lá embaixo).
  void _mostrarEscolhido() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_rolagem.hasClients) return;
        final i = _partes(_aba).$1.indexWhere(_emUso);
        _rolagem.jumpTo(((i ~/ 4 - 1) * 326 * _u).clamp(0.0, _rolagem.position.maxScrollExtent));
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
      if (await comprarPeca(context, widget.api, campo, it, cfg: _cfg) && mounted) setState(() {}); // a peça mudou de parte: agora é da pessoa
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
                    // em tela baixa o palco encolhe, para sobrarem duas fileiras de opções
                    final palco = (c.maxHeight - 1490 * u).clamp(430 * u, 675 * u);
                    return ColoredBox(
                      color: const Color(0xFF152E60),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        _topo(u),
                        LinhaOuro(u: u),
                        SizedBox(height: palco, child: _palco(palco / 675)),
                        LinhaOuro(u: u),
                        _categorias(u),
                        LinhaOuro(u: u),
                        Expanded(child: _opcoes(u)),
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

  bool get _noCorpo => _grupoDe(_aba) == 'corpo';

  Widget _palco(double v) => ClipRect(
        child: Stack(alignment: Alignment.topCenter, children: [
            Positioned.fill(
              // o fundo é a cor atrás do rosto nas listas: só na aba dele ela aparece, no lugar do cenário
              child: _aba == 'fundo'
                  ? DecoratedBox(key: const Key('editor_fundo'), decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: fundoDe(_cfg) ?? const [Color(0xFFF5C951), Color(0xFFD18A25)])))
                  : CenarioPerfil(_cfg['cenario']!, desenho: (calmo) => FundoPalco(v, calmo: calmo)),
            ),
            if (_noCorpo)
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
            if (!_noCorpo) Positioned(right: 38 * v, top: (684 - 197) * v, child: BotaoSortear(key: const Key('editor_sortear'), u: v, giros: _sorteios, aoTocar: _itens.isEmpty ? null : _sortear)),
            if (_aba != 'fundo' && (_itens['cenario'] ?? const []).isNotEmpty)
              Positioned(
                right: 60 * v,
                top: (684 - 197 - 120) * v,
                child: BotaoRedondo(key: const Key('editor_cenario'), u: v * 100 / 98, icone: Icons.edit_rounded, rotulo: 'Trocar o cenário do perfil', aoTocar: _cenario),
              ),
        ]),
      );

  /// Os grupos que têm o que mostrar, na ordem da tela.
  List<String> get _gruposVisiveis => emOrdem([for (final g in _grupos.keys) if (_abasDe(g).isNotEmpty) g], (g) => _grupos[g]!.$1);

  /// O tipo de peça que vem depois do aberto, passando por todos os grupos.
  MapEntry<String, String>? get _seguinte {
    final todas = [for (final g in _gruposVisiveis) ..._abasDe(g)];
    return todas.length < 2 ? null : todas[(todas.indexWhere((a) => a.key == _aba) + 1) % todas.length];
  }

  /// A figura de um tipo de peça: a que está no avatar ou, se não houver, a primeira da lista.
  Widget _figura(String aba) {
    final (seus, outros) = _partes(aba);
    final l = [...seus, ...outros];
    final o = l.where((o) => _emUso(o) && !semPeca(o.it)).firstOrNull ?? l.where((o) => !semPeca(o.it)).firstOrNull;
    return o == null ? const SizedBox.shrink() : PecaSozinha(o.campo, '${o.it['id']}', cfg: _cfg, disco: true);
  }

  Widget _categorias(double u) {
    final grupo = _grupoDe(_aba), abas = _abasDe(grupo);
    return Container(
      padding: EdgeInsets.fromLTRB(28 * u, 16 * u, 28 * u, 16 * u),
      decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF203B6F), Color(0xFF152E60)])),
      child: Column(children: [
        Row(children: [
          for (final (i, g) in _gruposVisiveis.indexed) ...[
            if (i > 0) SizedBox(width: 12 * u),
            Expanded(child: BotaoCategoria(key: ValueKey('grupo_$g'), id: g, nome: _grupos[g]!.$1, u: u, escolhida: g == grupo, aoTocar: () => _abrirAba(g == grupo ? _aba : _abaDoGrupo[g] ?? _abasDe(g).first.key))),
          ],
        ]),
        if (abas.length > 1) ...[
          SizedBox(height: 14 * u),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (final (i, a) in abas.indexed) ...[
              if (i > 0) SizedBox(width: 10 * u),
              SizedBox(
                width: min(259 * u, (1069 * u - 10 * u * (abas.length - 1)) / abas.length),
                child: AbaPeca(key: ValueKey('aba_${a.key}'), nome: a.value, quantas: _opcoesDe(a.key).where((o) => !semPeca(o.it)).length, u: u, escolhida: a.key == _aba, aoTocar: () => _abrirAba(a.key), child: _figura(a.key)),
              ),
            ],
          ]),
        ],
      ]),
    );
  }

  Widget _opcoes(double u) {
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
    final (seus, outros) = _partes(_aba);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(height: 20 * u),
      Expanded(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 40 * u),
          child: PainelOpcoes(
            u: u,
            child: CustomScrollView(
              key: ValueKey('pecas_$_aba'),
              controller: _rolagem,
              slivers: [
                for (final (titulo, l) in [('SEUS', seus), ('PARA DESBLOQUEAR', outros)])
                  if (l.isNotEmpty) ...[
                    if (outros.isNotEmpty)
                      SliverToBoxAdapter(child: Padding(padding: EdgeInsets.fromLTRB(31 * u, 28 * u, 31 * u, 0), child: Row(children: [TextoOuro(titulo, tam: 30 * u, peso: FontWeight.w600), SizedBox(width: 12 * u), Text('${l.length}', style: rubik(28 * u, cor: const Color(0xFFC6CCD2)))]))),
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(31 * u, (outros.isEmpty ? 31 : 18) * u, 31 * u, 0),
                      sliver: SliverGrid(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, mainAxisSpacing: 26 * u, crossAxisSpacing: 26 * u, mainAxisExtent: 300 * u),
                        delegate: SliverChildListDelegate([for (final o in l) _cartao(o, u)]),
                      ),
                    ),
                  ],
                if (_seguinte case final s?)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(31 * u, 34 * u, 31 * u, 0),
                      child: BotaoProximaPeca(key: const Key('editor_seguinte'), nome: s.value, u: u, aoTocar: () => _abrirAba(s.key)),
                    ),
                  ),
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

  Widget _cartao(_Opcao o, double u) {
    final (:campo, :it) = o;
    final id = '${it['id']}';
    return CartaoOpcao(
      key: ValueKey('opcao_${campo}_$id'),
      u: u,
      nome: '${it['nome']}',
      preco: _livre(it) ? null : it['so_em'] is Map ? '${(it['so_em'] as Map)['texto']}' : it['so_liga'] != null ? 'Liga ${it['so_liga']}' : '${it['preco_tc']} TC',
      escolhido: _emUso(o),
      aoTocar: () => _tocar(o),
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
