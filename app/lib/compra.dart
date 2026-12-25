import 'dart:async';

import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';

import 'api.dart';
import 'ativo_mercado.dart';
import 'navegacao.dart';
import 'pecas_ouro.dart';
import 'velas_ouro.dart';

/// Compra e venda na hora, ao preço atual (servidor: `POST /carteira/ordem`). Mesmas regras do jogo.
class CompraTela extends StatefulWidget {
  const CompraTela({super.key, required this.api, this.ladoInicial = 'C', this.ativoInicial});
  final Api api;
  final String? ativoInicial; // vem preenchido quando a compra é aberta pelo gráfico de um ativo
  final String ladoInicial;

  @override
  State<CompraTela> createState() => _CompraTelaState();
}

class _CompraTelaState extends State<CompraTela> {
  final _ativo = TextEditingController();
  final _qtd = TextEditingController(text: '1');
  List<Vela> _velas = const [];
  late String _lado = widget.ladoInicial;
  Map<String, dynamic>? _preco;
  String? _aviso;
  bool _ocupado = false;
  Timer? _espera;
  List<AtivoMercado> _achados = const []; // sugestões enquanto digita o nome ou o código
  AtivoMercado? _merc; // o ativo da cotação, quando ele tem gráfico

  @override
  void initState() {
    super.initState();
    if (widget.ativoInicial != null) {
      _ativo.text = widget.ativoInicial!;
      WidgetsBinding.instance.addPostFrameCallback((_) => _verPreco());
    }
  }

  @override
  void dispose() {
    _espera?.cancel();
    _ativo.dispose();
    _qtd.dispose();
    super.dispose();
  }

  void _digitou(String t) {
    _espera?.cancel();
    setState(() {
      _preco = null; // a cotação e o gráfico eram do ativo anterior
      _merc = null;
      _velas = const [];
      _achados = const [];
    });
    if (t.trim().length < 2) return;
    _espera = Timer(const Duration(milliseconds: 350), () async {
      try {
        final r = await AtivoMercado.buscar(widget.api, t);
        if (mounted && _ativo.text == t) setState(() => _achados = r.take(5).toList());
      } catch (_) {} // sem sugestões: ainda dá para digitar o código e ver o preço
    });
  }

  /// O código digitado; se a pessoa escreveu o nome e só um ativo combina, o código dele.
  String _codigo() {
    final t = _ativo.text.trim().toUpperCase();
    if (_achados.length == 1 && _achados.first.codigo != t) _ativo.text = _achados.first.codigo;
    return _ativo.text.trim().toUpperCase();
  }

  void _escolher(AtivoMercado a) {
    _ativo.text = a.codigo;
    _verPreco();
  }

  Future<void> _lerGrafico(String tk) async {
    try {
      final a = await AtivoMercado.doCodigo(widget.api, tk);
      bool ainda() => mounted && _ativo.text.trim().toUpperCase() == tk;
      if (!ainda() || a == null) return;
      setState(() => _merc = a);
      final r = await widget.api.get('${a.caminho}/historico?periodo=1m');
      if (ainda()) setState(() => _velas = lerVelas((r['serie'] as List?) ?? const []));
    } catch (_) {} // sem gráfico: a compra continua pelo preço
  }

  Future<void> _verPreco() async {
    _espera?.cancel();
    FocusScope.of(context).unfocus();
    final tk = _codigo();
    if (tk.isEmpty) {
      setState(() => _aviso = 'Digite o nome ou o código, por exemplo Petrobras ou PETR4.');
      return;
    }
    setState(() {
      _ocupado = true;
      _aviso = null;
      _preco = null;
      _merc = null;
      _velas = const [];
      _achados = const [];
    });
    _lerGrafico(tk);
    try {
      final r = await widget.api.get('/carteira/preco?ativo=${Uri.encodeQueryComponent(tk)}');
      if (mounted) setState(() => _preco = r);
    } catch (e) {
      if (mounted) setState(() => _aviso = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _enviar() async {
    final tk = _codigo();
    final qtd = CampoQuantidade.ler(_qtd);
    if (tk.isEmpty) {
      setState(() => _aviso = 'Digite o nome ou o código, por exemplo Petrobras ou PETR4.');
      return;
    }
    if (qtd == null || qtd <= 0) {
      setState(() => _aviso = 'Digite a quantidade.');
      return;
    }
    setState(() {
      _ocupado = true;
      _aviso = null;
    });
    try {
      final r = await widget.api.post('/carteira/ordem', {'ativo': tk, 'qtd': qtd, 'lado': _lado});
      saldoMudou.value++; // patrimônio da Carteira novo na Home e no topo
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(r['msg']?.toString() ?? 'Ordem executada.')));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _aviso = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  void _somar(double d) => setState(() => CampoQuantidade.somar(_qtd, d));

  double get _px => ((_preco?['px'] as num?) ?? 0).toDouble();

  @override
  Widget build(BuildContext context) {
    final u = escalaArte(MediaQuery.sizeOf(context).width), compra = _lado == 'C';
    final vao = SizedBox(height: 64 * u);
    return Scaffold(
      backgroundColor: fundoNoite,
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF091524), Color(0xFF0D1F39), Color(0xFF091626)])),
        child: Column(children: [
          TopoMoldura(u: u, titulo: compra ? 'Comprar' : 'Vender', asset: 'assets/ordem/${compra ? 'comprar' : 'vender'}.webp', larg: compra ? 508 : 432),
          Expanded(
            child: LayoutBuilder(
              builder: (_, cs) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: cs.maxHeight),
                  child: Center(
                    child: SizedBox(
                      width: 1287 * u,
                      child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                        SizedBox(height: 40 * u),
                        LadoOuro(
                            u: u,
                            lado: _lado,
                            alt: 153,
                            tam: 62.5,
                            aoTocar: (l) => setState(() {
                                  _lado = l;
                                  _aviso = null;
                                })),
                        vao,
                        _ativoPainel(u),
                        vao,
                        _quantidadePainel(u),
                        vao,
                        _resumoPainel(u),
                        if (_aviso != null) Padding(padding: EdgeInsets.only(top: 30 * u), child: Text(_aviso!, textAlign: TextAlign.center, style: barlow(48 * u, cor: const Color(0xFFFF7A74)))),
                        SizedBox(height: (_aviso == null ? 78 : 34) * u),
                        BotaoOuro(compra ? 'CONFIRMAR COMPRA' : 'CONFIRMAR VENDA', key: const Key('ordem_confirmar'), u: u, larg: 1287, alt: 175, tam: 69, aoTocar: _ocupado ? null : _enviar),
                        SizedBox(height: 26 * u),
                        Text('Simulação com T\$ do jogo. Não é dinheiro real.', style: barlow(45.7 * u, cor: cinzaLetra)),
                        SizedBox(height: 40 * u + MediaQuery.paddingOf(context).bottom),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _ativoPainel(double u) {
    final rot = '${_preco?['rotulo'] ?? _preco?['ativo'] ?? ''}', nome = rot.contains(' · ') ? rot.split(' · ').first : (_merc?.nome ?? ''), codigo = rot.contains(' · ') ? rot.split(' · ').last : rot;
    final Widget corpo;
    if (_achados.isNotEmpty) {
      corpo = Column(children: [for (final a in _achados) _sugestao(a, u)]);
    } else if (_preco != null) {
      corpo = Stack(children: [
        Positioned(left: 60 * u, top: 27 * u, child: DiscoAtivo(logo: _merc?.logo, codigo: codigo, tam: 142 * u)),
        textoArte(u, codigo, 58.5, cy: 71, l: 237, larg: 420, forte: true),
        textoArte(u, nome, 44.5, cy: 134, l: 237, larg: 560, cor: cinzaLetra),
        textoArte(u, reais(_px), 84, cy: 74, l: 640, r: 60, al: Alignment.centerRight, forte: true, key: const Key('ordem_preco')),
        textoArte(u, 'cotação agora', 45, cy: 146, l: 800, r: 60, al: Alignment.centerRight, cor: cinzaLetra),
        if (_merc != null)
          Positioned(
            left: 60 * u,
            right: 60 * u,
            top: 214 * u,
            height: 196 * u,
            child: Semantics(
              button: true,
              label: 'Ver gráfico completo',
              child: GestureDetector(
                key: const Key('ver_grafico'),
                behavior: HitTestBehavior.opaque,
                onTap: () => _merc!.abrirGrafico(context, widget.api),
                child: DecoratedBox(
                  decoration: BoxDecoration(color: const Color(0xFF122743), borderRadius: BorderRadius.circular(20 * u), border: Border.all(color: const Color(0xFF284B72), width: 4 * u)),
                  child: _velas.length < 2
                      ? Center(child: Text('Ver gráfico completo', style: barlow(44 * u, cor: cinzaLetra)))
                      : ClipRRect(borderRadius: BorderRadius.circular(20 * u), child: CustomPaint(size: Size.infinite, painter: PintorVelasOuro(_velas, u, colunas: 12, folga: .1))),
                ),
              ),
            ),
          ),
      ]);
    } else {
      corpo = Center(
          child: _ocupado
              ? const CircularProgressIndicator(color: ouroLetra)
              : Padding(
                  padding: EdgeInsets.symmetric(horizontal: 90 * u),
                  child: Text('Procure pelo nome ou pelo código:\nPetrobras, PETR4, Bitcoin, MXRF11...', textAlign: TextAlign.center, style: barlow(47 * u, cor: cinzaLetra)),
                ));
    }
    return PainelOuro(
      u: u,
      alt: 755 * u,
      child: Stack(children: [
        textoArte(u, 'O ATIVO', 55, cy: 72, l: 60, r: 60, forte: true, cor: ouroLetra),
        Positioned(
          left: 60 * u,
          right: 60 * u,
          top: 133 * u,
          height: 129 * u,
          child: Container(
            decoration: BoxDecoration(color: const Color(0xFF12223B), borderRadius: BorderRadius.circular(28 * u), border: Border.all(color: const Color(0xFF284B72), width: 5 * u)),
            padding: EdgeInsets.only(left: 28 * u, right: 12 * u),
            child: Row(children: [
              GestureDetector(key: const Key('compra_lupa'), behavior: HitTestBehavior.opaque, onTap: _ocupado ? null : _verPreco, child: Icon(Icons.search_rounded, size: 80 * u, color: const Color(0xFFC9A259))),
              SizedBox(width: 16 * u),
              Expanded(
                child: TextField(
                  key: const Key('compra_ativo'),
                  controller: _ativo,
                  onChanged: _digitou,
                  onSubmitted: (_) => _verPreco(),
                  textCapitalization: TextCapitalization.characters,
                  textInputAction: TextInputAction.search,
                  cursorColor: ouroLetra,
                  style: barlow(58 * u, forte: true),
                  decoration: InputDecoration(isDense: true, contentPadding: EdgeInsets.zero, border: InputBorder.none, hintText: tr('Nome ou código'), hintStyle: barlow(54 * u, cor: const Color(0xFF6C7F99))),
                ),
              ),
            ]),
          ),
        ),
        Positioned(left: 0, right: 0, top: 283 * u, bottom: 0, child: corpo),
      ]),
    );
  }

  Widget _sugestao(AtivoMercado a, double u) => GestureDetector(
        key: Key('sugestao_${a.codigo}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _escolher(a),
        child: SizedBox(
          height: 90 * u,
          child: Row(children: [
            SizedBox(width: 60 * u),
            DiscoAtivo(logo: a.logo, codigo: a.codigo, tam: 78 * u),
            SizedBox(width: 24 * u),
            SizedBox(width: 230 * u, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(a.codigo, style: barlow(50 * u, forte: true)))),
            SizedBox(width: 16 * u),
            Expanded(child: Text(a.nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: barlow(44 * u, cor: cinzaLetra))),
            Text(a.rotuloTipo, style: barlow(40 * u, cor: ouroLetra)),
            Icon(Icons.chevron_right_rounded, size: 62 * u, color: const Color(0xFFD9B565)),
            SizedBox(width: 44 * u),
          ]),
        ),
      );

  Widget _quantidadePainel(double u) => PainelOuro(
        u: u,
        alt: 319 * u,
        child: Stack(children: [
          textoArte(u, 'QUANTIDADE', 55, cy: 72, l: 60, r: 60, forte: true, cor: ouroLetra),
          Positioned(left: 366 * u, top: 133 * u, child: PassoOuro(u: u, tam: 127, mais: false, dourado: true, aoTocar: () => _somar(-1))),
          Positioned(left: 493 * u, right: 493 * u, top: 112 * u, height: 170 * u, child: Center(child: CampoQuantidade(key: const Key('ordem_qtd'), controle: _qtd, tam: 140 * u * (_qtd.text.length > 3 ? .8 : 1), aoMudar: () => setState(() {})))),
          Positioned(right: 366 * u, top: 133 * u, child: PassoOuro(u: u, tam: 127, mais: true, dourado: true, aoTocar: () => _somar(1))),
        ]),
      );

  Widget _resumoPainel(double u) => PainelOuro(
        u: u,
        alt: 318 * u,
        child: Stack(children: [
          textoArte(u, 'RESUMO', 55, cy: 72, l: 60, r: 60, forte: true, cor: ouroLetra),
          Positioned(left: 60 * u, right: 60 * u, top: 132 * u, height: 4 * u, child: const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF8F6E38), Color(0xFFB08A4A), Color(0xFF8F6E38)])))),
          textoArte(u, 'Total', 58, cy: 220, l: 60, larg: 260),
          textoArte(u, _preco == null ? '—' : reais(_px * (CampoQuantidade.ler(_qtd) ?? 0), moeda: 'T\$'), 86, cy: 220, l: 330, r: 60, al: Alignment.centerRight, forte: true, cor: const Color(0xFFEBCB75), sombra: [Shadow(color: const Color(0x66D9A33C), blurRadius: 24 * u)], key: const Key('ordem_total')),
        ]),
      );
}
