import 'dart:async';

import 'package:flutter/material.dart';

import '../perfil_pecas.dart' show TextoOuro, rubik;
import 'cla_api.dart';
import 'cla_arte.dart';
import 'cla_casa.dart';
import 'cla_pecas.dart';
import 'cla_tema.dart';

const _apagado = Color(0xFF8CA2B5);

/// Recrutar: convidar amigos sem clã (ou qualquer jogador, pela busca) e responder aos pedidos. O olheiro só convida.
class ClaRecrutar extends StatefulWidget {
  const ClaRecrutar({super.key, required this.api, required this.cla});
  final ClaApi api;
  final Map<String, dynamic> cla;
  @override
  State<ClaRecrutar> createState() => _ClaRecrutarState();
}

class _ClaRecrutarState extends State<ClaRecrutar> {
  final _q = TextEditingController();
  Timer? _deb;
  int _pedido = 0;
  bool _pedidos = false; // a aba aberta
  bool _busca = false; // o que está na lista veio da busca
  List<Map<String, dynamic>>? _jogadores, _sol; // nulo = carregando
  String? _erroJog, _erroSol;
  final _ocupados = <String>{};

  String get _id => widget.cla['id'] as String;
  bool get _decide => const ['lider', 'oficial'].contains(widget.cla['meu_cargo']);

  @override
  void initState() {
    super.initState();
    _carregar();
    if (_decide) _carregarPedidos();
  }

  @override
  void dispose() {
    _deb?.cancel();
    _q.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    final pedido = ++_pedido, t = _q.text.trim(), texto = t.replaceAll('@', '').length < 2 ? '' : t; // só a última consulta vale
    setState(() {
      _jogadores = null;
      _erroJog = null;
      _busca = texto.isNotEmpty;
    });
    try {
      final r = await widget.api.recrutar(_id, texto: texto);
      if (mounted && pedido == _pedido) setState(() => _jogadores = (r['itens'] as List).cast<Map<String, dynamic>>());
    } catch (e) {
      if (mounted && pedido == _pedido) setState(() => _erroJog = e.toString());
    }
  }

  Future<void> _carregarPedidos() async {
    try {
      final r = await widget.api.solicitacoes(_id);
      if (mounted) setState(() {
        _sol = (r['itens'] as List).cast<Map<String, dynamic>>();
        _erroSol = null;
      });
    } catch (e) {
      if (mounted) setState(() => _erroSol = e.toString());
    }
  }

  /// Uma ação por linha de cada vez: tocar duas vezes não envia duas vezes.
  Future<void> _fazer(String chave, Future<void> Function() acao) async {
    if (!_ocupados.add(chave)) return;
    setState(() {});
    try {
      await acao();
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
    }
    if (mounted) setState(() => _ocupados.remove(chave));
  }

  Future<void> _convidar(Map<String, dynamic> j) => _fazer(j['h'] as String, () async {
        await widget.api.convidar(_id, j['h'] as String);
        if (mounted) setState(() => j['estado'] = 'convidado');
      });

  Future<void> _decidir(Map<String, dynamic> s, bool aceitar) => _fazer(s['id'] as String, () async {
        await widget.api.decidirSolicitacao(_id, s['id'] as String, aceitar);
        if (!mounted) return;
        setState(() => _sol!.remove(s));
        if (aceitar) aviso(context, '${s['nome']} já pode entrar no clã.');
      });

  @override
  Widget build(BuildContext context) {
    final tela = MediaQuery.sizeOf(context), u = escalaCla(tela.width);
    final insets = MediaQuery.viewInsetsOf(context).bottom, teclado = insets > 0, baixo = teclado || tela.height < 540;
    final itens = _pedidos ? _sol : _jogadores, erro = _pedidos ? _erroSol : _erroJog;
    return ClaTema(
      child: Scaffold(
        backgroundColor: claNoite,
        body: MediaQuery.withNoTextScaling(
          child: Column(children: [
            if (!teclado || tela.height - insets > 300) TopoCla(u: u, titulo: 'RECRUTAR') else SizedBox(height: MediaQuery.paddingOf(context).top), // deitado, com o teclado aberto, o espaço é todo da busca
            if (!baixo) Padding(padding: EdgeInsets.only(top: 60 * u), child: SizedBox(width: 1097 * u, child: _resumo(u))),
            if (_decide && !teclado) Padding(padding: EdgeInsets.only(top: (baixo ? 24 : 48) * u, bottom: _pedidos ? 0 : (baixo ? 24 : 48) * u), child: SizedBox(width: 1097 * u, child: _abas(u))) else if (!baixo) SizedBox(height: 48 * u),
            if (!_pedidos) KeyedSubtree(key: const ValueKey('busca'), child: _campo(u, baixo ? 20 : 46)),
            Expanded(
              key: const ValueKey('lista'),
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: ListaCla(
                  key: ValueKey(_pedidos),
                  u: u,
                  margem: 46,
                  vao: 23,
                  altCabeca: 122,
                  cabeca: Padding(
                    padding: EdgeInsets.only(top: 60 * u, bottom: 12 * u),
                    child: Align(alignment: Alignment.centerLeft, child: TextoOuro(_pedidos ? 'QUEREM ENTRAR' : _busca ? 'JOGADORES' : 'SEUS AMIGOS SEM CLÃ', tam: 42 * u)),
                  ),
                  aoPuxar: _pedidos ? _carregarPedidos : _carregar,
                  quantos: erro != null || itens == null || itens.isEmpty ? 1 : itens.length,
                  item: (_, i) {
                    if (erro != null) return RecadoCla(u: u, texto: erro, aoTentar: _pedidos ? _carregarPedidos : _carregar);
                    if (itens == null) return RecadoCla(u: u);
                    if (itens.isEmpty) return RecadoCla(u: u, texto: _pedidos ? 'Nenhum pedido para entrar.' : _busca ? 'Nenhum jogador encontrado.' : 'Nenhum amigo sem clã agora.\nProcure um jogador pelo nome.');
                    return _pedidos ? _linhaPedido(u, itens[i]) : _linhaJogador(u, itens[i]);
                  },
                ),
              ),
            ),
            if (!baixo)
              RodapeCla(
                u: u,
                padding: const EdgeInsets.fromLTRB(46, 60, 46, 72),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(children: [
                    Image.asset('assets/cla/ic_carta.webp', height: 47 * u, filterQuality: FilterQuality.medium),
                    SizedBox(width: 27 * u),
                    Text(_pedidos ? 'Quem você aceita entra pela tela Clãs' : 'O convite vale por 7 dias', style: rubik(40.5 * u, cor: _apagado)),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _resumo(double u) {
    final c = widget.cla, n = ((c['membros'] as num?) ?? 0).toInt(), max = ((c['max_membros'] as num?) ?? 20).toInt(), vagas = max - n;
    return PainelGuerra(
      u: u,
      alt: 254 * u,
      padding: EdgeInsets.only(left: 46 * u, right: 46 * u),
      child: Row(children: [
        BrasaoClan(brasao: c['brasao'] as String?, tamanho: 141 * u),
        SizedBox(width: 42 * u),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: TextoOuro('${c['nome']}'.toUpperCase(), tam: 54 * u)),
            SizedBox(height: 4 * u),
            Text(vagas <= 0 ? 'Clã cheio' : vagas == 1 ? '1 vaga livre' : '$vagas vagas livres', style: rubik(41 * u, cor: vagas <= 0 ? const Color(0xFFE77B74) : const Color(0xFF45C46B))),
          ]),
        ),
        SizedBox(width: 24 * u),
        Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
          TextoOuro('$n/$max', tam: 59 * u),
          Text('membros', style: rubik(36 * u, cor: _apagado)),
        ]),
      ]),
    );
  }

  Widget _abas(double u) {
    final n = _sol?.length ?? 0;
    return Row(children: [
      for (final (i, (p, t, k)) in [(false, 'CONVIDAR', 'rc_convidar'), (true, 'PEDIDOS', 'rc_pedidos')].indexed) ...[
        if (i > 0) SizedBox(width: 36 * u),
        Expanded(
          child: Stack(clipBehavior: Clip.none, children: [
            BotaoGuerra(t, key: Key(k), alt: 111 * u, tam: 42 * u, aceso: _pedidos == p, cor: _pedidos == p ? CorBotao.ouro : CorBotao.azul, aoTocar: () => setState(() => _pedidos = p)),
            if (p && n > 0)
              Positioned(
                right: -13 * u,
                top: -17 * u,
                child: IgnorePointer(
                  child: Container(
                    key: const Key('rc_quantos'),
                    height: 59 * u,
                    constraints: BoxConstraints(minWidth: 59 * u),
                    padding: EdgeInsets.symmetric(horizontal: 14 * u),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: const Color(0xFFE03E3E), borderRadius: BorderRadius.circular(30 * u)),
                    child: Text(n > 99 ? '99+' : '$n', style: rubik(36 * u, p: FontWeight.w600)),
                  ),
                ),
              ),
          ]),
        ),
      ],
    ]);
  }

  Widget _campo(double u, double folga) {
    OutlineInputBorder borda(Color c) => OutlineInputBorder(borderRadius: BorderRadius.circular(26 * u), borderSide: BorderSide(color: c, width: 4 * u));
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(vertical: folga * u),
      decoration: BoxDecoration(color: const Color(0xFF172A42), border: Border.symmetric(horizontal: BorderSide(color: const Color(0xFF22405C), width: 4 * u))),
      child: Center(
        heightFactor: 1,
        child: SizedBox(
          width: 1097 * u,
          child: TextField(
            key: const Key('rc_campo'),
            controller: _q,
            textInputAction: TextInputAction.search,
            style: rubik(46 * u),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: const Color(0xFF13212F),
              hintText: 'Nome ou @usuário',
              hintStyle: rubik(46 * u, cor: const Color(0xFF6F8494)),
              contentPadding: EdgeInsets.fromLTRB(0, 40 * u, 40 * u, 40 * u),
              prefixIconConstraints: BoxConstraints(minWidth: 118 * u),
              prefixIcon: Icon(Icons.search_rounded, size: 68 * u, color: const Color(0xFFCDA658)),
              enabledBorder: borda(const Color(0xFF22405C)),
              focusedBorder: borda(claOuroLetra),
            ),
            onChanged: (_) {
              _deb?.cancel();
              _deb = Timer(const Duration(milliseconds: 450), _carregar); // espera parar de digitar: menos consultas
            },
          ),
        ),
      ),
    );
  }

  Widget _pessoa(double u, Map<String, dynamic> j, {double sub = 36}) {
    final linha = [if (j['usuario'] != null) '@${j['usuario']}', if (j['nivel'] != null) 'Nível ${j['nivel']}'].join(' · ');
    return Expanded(
      child: Row(children: [
        FotoMembro(j['avatar_img'], tam: 124 * u),
        SizedBox(width: 34 * u),
        Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${j['nome']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(45 * u, p: FontWeight.w600)),
            if (linha.isNotEmpty) Text(linha, maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(sub * u, cor: _apagado)),
          ]),
        ),
      ]),
    );
  }

  Widget _linhaJogador(double u, Map<String, dynamic> j) {
    final livre = j['estado'] == 'livre';
    return PainelGuerra(
      u: u,
      alt: 201 * u,
      padding: EdgeInsets.only(left: 34 * u, right: 33 * u),
      child: Row(children: [
        _pessoa(u, j),
        SizedBox(width: 20 * u),
        SizedBox(
          width: 301 * u,
          child: BotaoGuerra(livre ? 'CONVIDAR' : j['estado'] == 'convidado' ? 'CONVIDADO' : 'TEM CLÃ', key: ValueKey('rc_c_${j['h']}'), alt: (livre ? 110 : 102) * u, tam: 41.5 * u, cor: livre ? CorBotao.verde : CorBotao.cinza, ocupado: _ocupados.contains(j['h']), aoTocar: livre && !_ocupados.contains(j['h']) ? () => _convidar(j) : null),
        ),
      ]),
    );
  }

  Widget _linhaPedido(double u, Map<String, dynamic> s) {
    final ocupado = _ocupados.contains(s['id']), msg = '${s['mensagem'] ?? ''}'.trim();
    return PainelGuerra(
      u: u,
      padding: EdgeInsets.fromLTRB(34 * u, 35 * u, 33 * u, 35 * u),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _pessoa(u, s, sub: 33),
          SizedBox(width: 16 * u),
          SizedBox(width: 218 * u, child: BotaoGuerra('RECUSAR', key: ValueKey('rc_nao_${s['id']}'), alt: 96 * u, tam: 34 * u, cor: CorBotao.vermelho, aoTocar: ocupado ? null : () => _decidir(s, false))),
          SizedBox(width: 18 * u),
          SizedBox(width: 218 * u, child: BotaoGuerra('ACEITAR', key: ValueKey('rc_sim_${s['id']}'), alt: 96 * u, tam: 34 * u, cor: CorBotao.verde, ocupado: ocupado, aoTocar: ocupado ? null : () => _decidir(s, true))),
        ]),
        if (msg.isNotEmpty) Padding(padding: EdgeInsets.only(top: 22 * u), child: Text(msg, style: rubik(35 * u, cor: const Color(0xFFC3D0DA)))),
      ]),
    );
  }
}
