import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../perfil_pecas.dart' show TextoOuro, rubik;
import '../revelacao.dart' show milhar;
import 'cla_api.dart';
import 'cla_arte.dart';
import 'cla_casa.dart';
import 'cla_criar.dart';
import 'cla_pecas.dart';
import 'cla_tema.dart';

/// O que dá para fazer em cada clã. O servidor responde em `entrada`; sem ela (servidor antigo), vale o que está à vista.
String entradaCla(Map c) {
  final e = c['entrada'];
  if (e is String) return e;
  if (((c['membros'] as num?) ?? 0) >= ((c['max_membros'] as num?) ?? 20)) return 'lotado';
  return c['publico'] == 1 || c['publico'] == true ? 'livre' : 'pedir';
}

/// Tela de quem ainda não tem clã: convites, busca, os clãs e o botão de criar o seu.
class ClaBusca extends StatefulWidget {
  const ClaBusca({super.key, required this.api, required this.cla, this.convites = const [], this.taxa, required this.aoMudar});
  final Api api;
  final ClaApi cla;
  final List<Map<String, dynamic>> convites;
  final int? taxa; // de criação, em centavos de T$

  /// Entrou em um clã, criou o seu ou recusou um convite.
  final Future<void> Function() aoMudar;
  @override
  State<ClaBusca> createState() => _ClaBuscaState();
}

class _ClaBuscaState extends State<ClaBusca> {
  final _q = TextEditingController();
  final List<Map<String, dynamic>> _itens = [];
  Timer? _deb;
  int _pagina = 0, _pedido = 0;
  bool _mais = false, _carregando = true;
  String _ordem = 'nivel';
  bool _posicoes = true; // a medalha só faz sentido na lista dos mais fortes, sem busca
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _deb?.cancel();
    _q.dispose();
    super.dispose();
  }

  Future<void> _carregar({int pagina = 0, bool forcar = false}) async {
    final pedido = ++_pedido, busca = _q.text.trim(), ordem = _ordem; // só a última consulta vale: a resposta de uma antiga é ignorada
    if (forcar) widget.cla.cache.invalidar('/clas?');
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final r = await widget.cla.buscar(busca: busca, pagina: pagina, ordem: ordem);
      if (!mounted || pedido != _pedido) return;
      setState(() {
        if (pagina == 0) _itens.clear();
        _itens.addAll(((r['itens'] as List?) ?? const []).cast<Map<String, dynamic>>());
        _pagina = pagina;
        _mais = r['tem_mais'] == true;
        _posicoes = ordem == 'nivel' && busca.isEmpty;
        _carregando = false;
      });
    } catch (e) {
      if (!mounted || pedido != _pedido) return;
      setState(() {
        if (pagina == 0) _itens.clear();
        _carregando = false;
        _erro = e.toString();
      });
    }
  }

  Future<void> _ver(Map<String, dynamic> c) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final r = await showDialog<String>(context: context, builder: (_) => FichaCla(api: widget.cla, clan: c));
    if (!mounted || r == null) return;
    if (r == 'pedido') {
      widget.cla.cache.invalidar('/clas?');
      return setState(() => c['entrada'] = 'pendente');
    }
    aviso(context, r == 'entrou' ? 'Você entrou no clã!' : 'Convite recusado.');
    await widget.aoMudar();
  }

  Future<void> _criar() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ClaCriar(api: widget.api, cla: widget.cla, taxa: widget.taxa)));
    if (mounted) await widget.aoMudar();
  }

  @override
  Widget build(BuildContext context) {
    final tela = MediaQuery.sizeOf(context), u = escalaCla(tela.width);
    final teclado = MediaQuery.viewInsetsOf(context).bottom > 0, baixo = teclado || tela.height < 540;
    return ClaTema(
      child: Scaffold(
        backgroundColor: claNoite,
        body: Column(children: [
          TopoCla(u: u, titulo: 'CLÃS'),
          if (!baixo) _Salao(u: u),
          Expanded(
            key: const ValueKey('lista'), // o salão some com o teclado aberto: sem a chave o campo perderia o foco
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: ListaCla(
                u: u,
                margem: 54,
                vao: 15,
                corBarra: const Color(0xFF4F6271),
                altCabeca: 250 + 156.0 * widget.convites.length,
                cabeca: Column(children: [
                  for (final cv in widget.convites) _convite(u, cv),
                  SizedBox(height: 28 * u),
                  _campo(u),
                  SizedBox(height: 28 * u),
                  Row(children: [
                    for (final (i, (k, t)) in [('nivel', 'MAIS FORTES'), ('membros', 'MAIS CHEIOS'), ('nome', 'A–Z')].indexed) ...[
                      if (i > 0) SizedBox(width: 25 * u),
                      Expanded(
                        child: BotaoGuerra(t, key: Key('bc_$k'), alt: 84 * u, tam: 35 * u, aceso: _ordem == k, cor: _ordem == k ? CorBotao.ouro : CorBotao.azul, aoTocar: () {
                          if (_ordem == k) return;
                          _ordem = k;
                          _carregar();
                        }),
                      ),
                    ],
                  ]),
                  SizedBox(height: 14 * u),
                ]),
                aoPuxar: () => _carregar(forcar: true),
                quantos: _itens.length + 1,
                item: (_, i) => i < _itens.length ? CartaoClaLista(u: u, clan: _itens[i], posicao: _posicoes, aoAbrir: () => _ver(_itens[i])) : _fimDaLista(u),
              ),
            ),
          ),
          if (!teclado) RodapeCla(u: u, padding: const EdgeInsets.fromLTRB(45, 30, 45, 28), child: BotaoGuerra('CRIAR MEU CLÃ', key: const Key('bc_criar'), alt: 112 * u, tam: 44 * u, aceso: true, cor: CorBotao.ouro, arte: 'ic_criar', aoTocar: _criar)),
        ]),
      ),
    );
  }

  Widget _fimDaLista(double u) {
    if (_erro != null) return RecadoCla(u: u, texto: _erro, aoTentar: () => _carregar(pagina: _itens.isEmpty ? 0 : _pagina + 1));
    if (_carregando) return RecadoCla(u: u);
    if (_itens.isEmpty) return RecadoCla(u: u, texto: 'Nenhum clã encontrado.');
    return _mais ? Center(child: SizedBox(width: 420 * u, child: BotaoGuerra('VER MAIS', alt: 96 * u, cor: CorBotao.azul, tam: 37 * u, aoTocar: () => _carregar(pagina: _pagina + 1)))) : const SizedBox.shrink();
  }

  Widget _convite(double u, Map<String, dynamic> cv) => Padding(
        padding: EdgeInsets.only(top: 32 * u),
        child: PainelGuerra(
          u: u,
          ouro: true,
          padding: EdgeInsets.fromLTRB(31 * u, 18 * u, 25 * u, 18 * u),
          child: Row(children: [
            Image.asset('assets/cla/ic_convite.webp', width: 58 * u, filterQuality: FilterQuality.medium),
            SizedBox(width: 21 * u),
            Expanded(child: Text('Convite de ${'${cv['nome']}'.toUpperCase()}', maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(37.5 * u, p: FontWeight.w500))),
            SizedBox(width: 20 * u),
            SizedBox(width: 162 * u, child: BotaoGuerra('VER', key: ValueKey('bc_convite_${cv['clan_id']}'), alt: 79 * u, tam: 34 * u, cor: CorBotao.verde, aoTocar: () => _ver({'id': cv['clan_id'], 'nome': cv['nome'], 'sigla': cv['sigla'], 'entrada': 'convite'}))),
          ]),
        ),
      );

  Widget _campo(double u) {
    OutlineInputBorder borda(Color c) => OutlineInputBorder(borderRadius: BorderRadius.circular(60 * u), borderSide: BorderSide(color: c, width: 3.5 * u));
    return TextField(
      key: const Key('bc_campo'),
      controller: _q,
      textInputAction: TextInputAction.search,
      style: rubik(35.5 * u),
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: const Color(0xFF172A3B),
        hintText: 'Nome do clã',
        hintStyle: rubik(35.5 * u, cor: const Color(0xFF6F8393)),
        contentPadding: EdgeInsets.fromLTRB(0, 21 * u, 40 * u, 21 * u),
        prefixIconConstraints: BoxConstraints(minWidth: 84 * u),
        prefixIcon: Icon(Icons.search_rounded, size: 54 * u, color: claOuroLetra),
        enabledBorder: borda(const Color(0xFF294258)),
        focusedBorder: borda(claOuroLetra),
      ),
      onChanged: (_) {
        _deb?.cancel();
        _deb = Timer(const Duration(milliseconds: 450), _carregar); // espera parar de digitar: menos consultas
      },
    );
  }
}

/// O salão com os três escudos e a chamada.
class _Salao extends StatelessWidget {
  const _Salao({required this.u});
  final double u;

  @override
  Widget build(BuildContext context) {
    const t = 'ENCONTRE SEU CLÃ';
    final arte = Image.asset('assets/cla/busca_salao.webp', width: 1189 * u, height: 477 * u, fit: BoxFit.fill, filterQuality: FilterQuality.medium);
    return MediaQuery.withNoTextScaling(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          height: 477 * u,
          child: Stack(alignment: Alignment.topCenter, children: [
            // em tela larga as pontas da arte somem no fundo
            if (MediaQuery.sizeOf(context).width > 1190 * u) ShaderMask(blendMode: BlendMode.dstIn, shaderCallback: (r) => const LinearGradient(stops: [0, .12, .88, 1], colors: [Color(0x00000000), Colors.black, Colors.black, Color(0x00000000)]).createShader(r), child: arte) else arte,
            Positioned(
              top: 332 * u,
              child: Stack(children: [
                ExcludeSemantics(
                  child: Text(t, style: rubik(62 * u, p: FontWeight.w600).copyWith(color: null, foreground: Paint()
                    ..style = PaintingStyle.stroke
                    ..strokeWidth = 9 * u
                    ..strokeJoin = StrokeJoin.round
                    ..color = const Color(0xFF12233A))),
                ),
                Text(t, style: rubik(62 * u, p: FontWeight.w600)),
              ]),
            ),
            Positioned(top: 411 * u, child: Text('Opere junto e dispute a guerra do fim de semana', style: rubik(34.7 * u, cor: const Color(0xFFA6B4BF)))),
          ]),
        ),
        LinhaCla(alt: 10 * u),
      ]),
    );
  }
}

/// Um clã na lista: posição, brasão, nome, lema, números e o botão do que dá para fazer.
class CartaoClaLista extends StatelessWidget {
  const CartaoClaLista({super.key, required this.u, required this.clan, required this.aoAbrir, this.posicao = true});
  final double u;
  final Map<String, dynamic> clan;
  final bool posicao;
  final VoidCallback aoAbrir;

  @override
  Widget build(BuildContext context) {
    final c = clan, pos = posicao ? ((c['posicao'] as num?)?.toInt() ?? 0) : 0, lema = '${c['lema'] ?? ''}'.trim();
    final (rotulo, cor) = switch (entradaCla(c)) {
      'lotado' => ('LOTADO', CorBotao.cinza),
      'pendente' => ('PEDIDO', CorBotao.cinza),
      'pedir' => ('PEDIR', CorBotao.vivo),
      _ => ('ENTRAR', CorBotao.verde),
    };
    return GestureDetector(
      key: ValueKey('bc_cla_${c['id']}'),
      behavior: HitTestBehavior.opaque,
      onTap: aoAbrir,
      child: DecoratedBox(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(28 * u), boxShadow: [if (pos == 1) BoxShadow(color: const Color(0x59EDBB5A), blurRadius: 16 * u)]),
        child: PainelGuerra(
          u: u,
          ouro: pos == 1,
          cores: pos == 1 ? const [Color(0xFF1C4A5C), Color(0xFF1A3D54)] : const [Color(0xFF18394E), Color(0xFF162D45)],
          padding: EdgeInsets.symmetric(vertical: 11 * u),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: 118 * u),
            child: Row(children: [
              if (pos > 0)
                SizedBox(
                  width: 122 * u,
                  child: Semantics(
                    label: '$posº lugar',
                    excludeSemantics: true,
                    child: Center(child: pos <= 3 ? Image.asset('assets/cla/roseta_$pos.webp', height: 86 * u, filterQuality: FilterQuality.medium) : FittedBox(fit: BoxFit.scaleDown, child: Text('$pos', style: rubik(42 * u, p: FontWeight.w600)))),
                  ),
                )
              else
                SizedBox(width: 32 * u),
              BrasaoClan(brasao: c['brasao'] as String?, tamanho: 97 * u),
              SizedBox(width: 29 * u),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(child: Text('${c['nome']}'.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(34.7 * u, p: FontWeight.w600))),
                    if (c['publico'] != 1 && c['publico'] != true) Padding(padding: EdgeInsets.only(left: 12 * u), child: Icon(Icons.lock_rounded, size: 35 * u, color: claOuroLetra, semanticLabel: 'Privado')),
                  ]),
                  if (lema.isNotEmpty) Text(lema, maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(28 * u, cor: claApagado)),
                  SizedBox(height: 3 * u),
                  FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: NumerosCla(clan: c, tam: 28 * u)),
                ]),
              ),
              SizedBox(width: 14 * u),
              SizedBox(width: 201 * u, child: BotaoGuerra(rotulo, alt: 81 * u, tam: 34 * u, cor: cor, aoTocar: aoAbrir)),
              SizedBox(width: 25 * u),
            ]),
          ),
        ),
      ),
    );
  }
}

/// "Nível 4 · 14/20 · 1.180".
class NumerosCla extends StatelessWidget {
  const NumerosCla({super.key, required this.clan, required this.tam});
  final Map<String, dynamic> clan;
  final double tam;
  @override
  Widget build(BuildContext context) {
    const cinza = Color(0xFFAFBDC8);
    final ponto = Padding(padding: EdgeInsets.symmetric(horizontal: tam * .5), child: Text('·', style: rubik(tam, cor: cinza)));
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Text('Nível ${clan['nivel'] ?? 1}', style: rubik(tam, cor: cinza)),
      ponto,
      Image.asset('assets/cla/aba_membros.webp', width: tam * 1.1, color: cinza, filterQuality: FilterQuality.medium),
      SizedBox(width: tam * .3),
      Text('${clan['membros'] ?? '–'}/${clan['max_membros'] ?? 20}', style: rubik(tam, cor: cinza)),
      ponto,
      Image.asset('assets/ranking/icone_trofeu.webp', width: tam * 1.05, height: tam * 1.05, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
      SizedBox(width: tam * .3),
      Text(milhar(((clan['pontos_guerra'] as num?) ?? 0).toInt()), style: rubik(tam, p: FontWeight.w500, cor: claOuroLetra)),
    ]);
  }
}

/// A ficha do clã numa janela: quem é, os números e o botão de entrar ou pedir. Devolve 'entrou', 'pedido', 'recusou' ou nada.
class FichaCla extends StatefulWidget {
  const FichaCla({super.key, required this.api, required this.clan, this.membro = false});
  final ClaApi api;
  final Map<String, dynamic> clan;
  final bool membro; // já é do clã: só mostra
  @override
  State<FichaCla> createState() => _FichaClaState();
}

class _FichaClaState extends State<FichaCla> {
  late Map<String, dynamic> _c = widget.clan;
  final _chave = chaveOp(); // a mesma se tocar de novo: o servidor não entra duas vezes
  bool _ocupado = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    if (!widget.membro) _carregar();
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.api.detalhe(widget.clan['id'] as String, forcar: true);
      if (mounted) setState(() => _c = {..._c, ...r});
    } catch (_) {} // fica o que a lista já mostrava; entrar ou pedir ainda é conferido no servidor
  }

  Future<void> _fazer(Future<Object?> Function() acao, String resultado) async {
    setState(() {
      _ocupado = true;
      _erro = null;
    });
    try {
      await acao();
      if (!mounted) return;
      if (resultado != 'pedido') return Navigator.pop(context, resultado);
      setState(() => _c = {..._c, 'entrada': 'pendente'});
    } catch (e) {
      if (mounted) setState(() => _erro = e.toString());
    }
    if (mounted) setState(() => _ocupado = false);
  }

  @override
  Widget build(BuildContext context) {
    final u = escalaCla(MediaQuery.sizeOf(context).width), id = _c['id'] as String, entrada = widget.membro ? 'membro' : entradaCla(_c);
    final lema = '${_c['lema'] ?? ''}'.trim(), desc = '${_c['descricao'] ?? ''}'.trim();
    final (recado, botao) = switch (entrada) {
      'membro' => (null, null),
      'lotado' => ('Este clã está cheio. Tente de novo quando alguém sair.', BotaoGuerra('CLÃ LOTADO', alt: 116 * u, tam: 42 * u, cor: CorBotao.cinza, aoTocar: null)),
      'pendente' => ('Pedido enviado. Quando for aprovado, volte aqui para entrar.', BotaoGuerra('AGUARDANDO', alt: 116 * u, tam: 42 * u, cor: CorBotao.cinza, aoTocar: null)),
      'pedir' => ('Este clã escolhe quem entra: o líder ou um gestor aprova o pedido.', BotaoGuerra('PEDIR PARA ENTRAR', key: const Key('fc_pedir'), alt: 116 * u, tam: 42 * u, cor: CorBotao.vivo, ocupado: _ocupado, aoTocar: _ocupado ? null : () => _fazer(() => widget.api.solicitar(id, ''), 'pedido'))),
      _ => (entrada == 'aprovado' ? 'Seu pedido foi aprovado!' : (entrada == 'convite' ? 'Você foi convidado para este clã.' : null), BotaoGuerra('ENTRAR NO CLÃ', key: const Key('fc_entrar'), alt: 116 * u, tam: 42 * u, cor: CorBotao.verde, ocupado: _ocupado, aoTocar: _ocupado ? null : () => _fazer(() => widget.api.entrar(id, _chave), 'entrou'))),
    };
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 1000 * u),
        child: PainelGuerra(
          u: u,
          ouro: true,
          child: Stack(children: [
            SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(60 * u, 60 * u, 60 * u, 56 * u),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(child: BrasaoClan(brasao: _c['brasao'] as String?, tamanho: 210 * u)),
                SizedBox(height: 30 * u),
                Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('${_c['nome']}'.toUpperCase(), maxLines: 1, style: rubik(54 * u, p: FontWeight.w600)),
                      SizedBox(width: 20 * u),
                      EtiquetaOuro('${_c['sigla']}', u: u, alt: 52, tam: 33.5, borda: 26),
                    ]),
                  ),
                ),
                if (lema.isNotEmpty) Padding(padding: EdgeInsets.only(top: 14 * u), child: Center(child: TextoOuro(lema, tam: 40 * u, peso: FontWeight.w500, linhas: 2))),
                if (desc.isNotEmpty) Padding(padding: EdgeInsets.only(top: 14 * u), child: Text(desc, textAlign: TextAlign.center, style: rubik(36 * u, cor: const Color(0xFFB9C8D3)))),
                SizedBox(height: 26 * u),
                Center(child: FittedBox(fit: BoxFit.scaleDown, child: NumerosCla(clan: _c, tam: 36 * u))),
                if (recado != null) Padding(padding: EdgeInsets.only(top: 30 * u), child: Text(recado, textAlign: TextAlign.center, style: rubik(34 * u, cor: claApagado))),
                if (_erro != null) Padding(padding: EdgeInsets.only(top: 26 * u), child: Text(_erro!, key: const Key('fc_erro'), textAlign: TextAlign.center, style: rubik(35 * u, cor: const Color(0xFFFF8C84)))),
                if (botao != null) ...[SizedBox(height: 36 * u), botao],
                if (entrada == 'convite') ...[SizedBox(height: 22 * u), BotaoGuerra('RECUSAR CONVITE', key: const Key('fc_recusar'), alt: 100 * u, tam: 37 * u, cor: CorBotao.azul, aoTocar: _ocupado ? null : () => _fazer(() => widget.api.recusarConvite(id), 'recusou'))],
              ]),
            ),
            Positioned(right: 4 * u, top: 4 * u, child: IconButton(tooltip: 'Fechar', onPressed: () => Navigator.pop(context, !widget.membro && entrada == 'pendente' && widget.clan['entrada'] != 'pendente' ? 'pedido' : null), icon: const Icon(Icons.close_rounded, color: claOuroLetra))),
          ]),
        ),
      ),
    );
  }
}
