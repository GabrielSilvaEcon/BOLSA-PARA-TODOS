import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';

import 'api.dart';
import 'ativo_mercado.dart';
import 'grafico_velas.dart' show periodosGrafico;
import 'navegacao.dart';
import 'pecas_ouro.dart';
import 'velas_ouro.dart';

/// Pop-up de um ativo da Carteira: preço, gráfico, quanto você tem, e compra ou venda na hora.
/// Devolve true se uma ordem foi executada (a Carteira recarrega).
Future<bool?> abrirAtivoCarteira(BuildContext context, Api api, Map<String, dynamic> p) => showDialog<bool>(
      context: context,
      barrierColor: const Color(0xD9071020),
      builder: (_) => AtivoCarteira(api: api, p: p),
    );

class AtivoCarteira extends StatefulWidget {
  const AtivoCarteira({super.key, required this.api, required this.p});
  final Api api;
  final Map<String, dynamic> p;

  @override
  State<AtivoCarteira> createState() => _AtivoCarteiraState();
}

class _AtivoCarteiraState extends State<AtivoCarteira> {
  final _qtd = TextEditingController(text: '1');
  String _lado = 'C', _per = '1m';
  bool _ocupado = false;
  String? _aviso;
  AtivoMercado? _merc; // o ativo no jogo, quando ele tem gráfico
  final Map<String, List<Vela>?> _series = {}; // null = não deu para ler

  Map<String, dynamic> get p => widget.p;
  String get _rot => '${p['nome'] ?? p['id'] ?? ''}';
  String get _codigo => _rot.contains(' · ') ? _rot.split(' · ').last : _rot;
  String get _nome => _rot.contains(' · ') ? _rot.split(' · ').first : '';
  double get _preco => ((p['preco'] as num?) ?? 0).toDouble();
  double get _tem => ((p['qtd'] as num?) ?? 0).toDouble();

  @override
  void initState() {
    super.initState();
    _lerGrafico();
  }

  @override
  void dispose() {
    _qtd.dispose();
    super.dispose();
  }

  Future<void> _lerGrafico() async {
    try {
      final a = await AtivoMercado.doCodigo(widget.api, _codigo);
      if (a == null || !mounted) return;
      setState(() => _merc = a);
      await _periodo(_per);
    } catch (_) {} // sem gráfico: continua com preço, compra e venda
  }

  Future<void> _periodo(String per) async {
    setState(() => _per = per);
    if (_series[per] != null) return;
    setState(() => _series.remove(per));
    List<Vela>? v;
    try {
      final r = await widget.api.get('${_merc!.caminho}/historico?periodo=$per');
      v = lerVelas((r['serie'] as List?) ?? const []);
    } catch (_) {}
    if (mounted) setState(() => _series[per] = v == null || v.length < 2 ? null : v);
  }

  void _mudarLado(String l) => setState(() {
        _lado = l;
        _aviso = null;
        // quem tem menos de uma unidade (cripto) já começa com o que possui
        final q = CampoQuantidade.ler(_qtd) ?? 1;
        if (l == 'V' && _tem > 0 && q > _tem) _qtd.text = quantidade(_tem).replaceAll('.', '');
      });

  Future<void> _confirmar() async {
    final q = CampoQuantidade.ler(_qtd);
    if (q == null || q <= 0) {
      setState(() => _aviso = 'Digite a quantidade.');
      return;
    }
    setState(() {
      _ocupado = true;
      _aviso = null;
    });
    try {
      final r = await widget.api.post('/carteira/ordem', {'ativo': _codigo.toUpperCase(), 'qtd': q, 'lado': _lado});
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

  @override
  Widget build(BuildContext context) {
    final u = escalaArte(MediaQuery.sizeOf(context).width);
    final res = p['pct'] is num ? (p['pct'] as num) * 100.0 : null;
    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        child: Center(
          child: SizedBox(
            width: 1449 * u,
            child: Padding(
              padding: EdgeInsets.fromLTRB(70 * u, 60 * u, 69 * u, 40 * u),
              child: Stack(clipBehavior: Clip.none, children: [
                PainelOuro(
                  u: u,
                  borda: 7,
                  raio: 52,
                  cores: const [Color(0xFF0F1F33), Color(0xFF0E1D33)],
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(horizontal: 70 * u),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      _cabeca(u, res?.toDouble()),
                      if (_merc != null) ...[_grafico(u), SizedBox(height: 42 * u)],
                      _posicao(u),
                      SizedBox(height: 42 * u),
                      _operar(u),
                      if (_aviso != null) Padding(padding: EdgeInsets.only(top: 26 * u), child: Text(_aviso!, textAlign: TextAlign.center, style: barlow(46 * u, cor: const Color(0xFFFF7A74)))),
                      SizedBox(height: (_aviso == null ? 50 : 26) * u),
                      BotaoOuro(_lado == 'C' ? 'CONFIRMAR COMPRA' : 'CONFIRMAR VENDA', key: const Key('ordem_confirmar'), u: u, larg: 1170, alt: 143, tam: 60, aoTocar: _ocupado ? null : _confirmar),
                      SizedBox(height: 22 * u),
                      Text('Simulação do jogo. Não é dinheiro real.', style: barlow(40.3 * u, cor: cinzaLetra)),
                      SizedBox(height: 34 * u),
                    ]),
                  ),
                ),
                Positioned(left: 0, right: 0, top: 0, child: IgnorePointer(child: LinhaLuz(u: u, alt: 7, soLuz: true))),
                Positioned(
                  right: -34 * u,
                  top: -52 * u,
                  child: Semantics(
                    button: true,
                    label: 'Fechar',
                    child: GestureDetector(
                      key: const Key('ativo_fechar'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => Navigator.of(context).pop(),
                      child: DiscoOuro(u: u, tam: 121, child: Icon(Icons.close_rounded, size: 80 * u, color: const Color(0xFFE6C578))),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  // As medidas são da arte: x a partir do painel de dentro (140) e y a partir do topo de cada bloco.
  Widget _cabeca(double u, double? res) => SizedBox(
        height: 390 * u,
        child: Stack(children: [
          textoArte(u, 'O ATIVO', 58.5, cy: 99, forte: true, cor: ouroLetra),
          Positioned(top: 166 * u, child: DiscoAtivo(logo: p['logo'], codigo: _codigo, tam: 167 * u)),
          textoArte(u, _codigo, 89, cy: 219, l: 208, larg: 440, forte: true),
          textoArte(u, _nome, 46.5, cy: 300, l: 206, larg: 560, cor: cinzaLetra),
          textoArte(u, reais(_preco), 89, cy: 219, l: 670, r: 0, al: Alignment.centerRight, forte: true),
          if (res != null) ...[
            textoArte(u, '${res > 0 ? '+' : (res < 0 ? '-' : '')}${res.abs().toStringAsFixed(2).replaceAll('.', ',')}%', 53.5, cy: 300, l: 760, r: res == 0 ? 0 : 54, al: Alignment.centerRight, forte: true, cor: res == 0 ? cinzaLetra : (res > 0 ? verdeNum : vermelhoNum)),
            if (res != 0) Positioned(right: 2 * u, top: 285 * u, child: CustomPaint(size: Size(38 * u, 28 * u), painter: PontaValor(sobe: res > 0))),
          ],
        ]),
      );

  Widget _grafico(double u) {
    final lido = _series.containsKey(_per), v = _series[_per];
    return PainelOuro(
      u: u,
      alt: 733 * u,
      child: Stack(children: [
        textoArte(u, 'GRÁFICO', 58, cy: 68, l: 48, r: 200, forte: true, cor: ouroLetra),
        Positioned(
          right: 20 * u,
          top: 14 * u,
          child: Semantics(
            button: true,
            label: 'Ver gráfico completo',
            child: GestureDetector(
              key: const Key('ver_grafico'),
              behavior: HitTestBehavior.opaque,
              onTap: () => _merc!.abrirGrafico(context, widget.api),
              child: Padding(padding: EdgeInsets.all(18 * u), child: Icon(Icons.open_in_full_rounded, size: 70 * u, color: const Color(0xFFE0BC6C))),
            ),
          ),
        ),
        Positioned(
          left: 48 * u,
          right: 48 * u,
          top: 137 * u,
          height: 431 * u,
          child: v == null
              ? Center(
                  child: !lido
                      ? const CircularProgressIndicator(color: ouroLetra)
                      : GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _periodo(_per),
                          child: Text(_per == '1d' ? 'Sem negócios hoje ainda.\nToque para tentar de novo.' : 'Gráfico indisponível agora.\nToque para tentar de novo.', textAlign: TextAlign.center, style: barlow(44 * u, cor: cinzaLetra)),
                        ),
                )
              : TweenAnimationBuilder<double>(
                  key: ValueKey(_per),
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 600),
                  builder: (_, t, __) => CustomPaint(size: Size.infinite, painter: PintorVelasOuro(v, u, t: t)),
                ),
        ),
        Positioned(
          left: 48 * u,
          right: 48 * u,
          top: 607 * u,
          height: 86 * u,
          child: Row(children: [
            for (final (i, (id, rot)) in periodosGrafico.indexed) ...[
              if (i > 0) SizedBox(width: 25 * u),
              Expanded(
                child: Semantics(
                  button: true,
                  selected: id == _per,
                  child: GestureDetector(
                    key: Key('per_$id'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _periodo(id),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20 * u),
                        border: Border.all(color: id == _per ? const Color(0xFFF6DE92) : const Color(0xFF274C74), width: 4.5 * u),
                        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: id == _per ? const [Color(0xFFEBCB75), Color(0xFFC4943F)] : const [Color(0xFF152C49), Color(0xFF14263F)]),
                        boxShadow: id == _per ? [BoxShadow(color: const Color(0x80D9A33C), blurRadius: 22 * u)] : null,
                      ),
                      child: Center(child: Text(rot, textScaler: TextScaler.noScaling, style: barlow(51 * u, forte: true, cor: id == _per ? const Color(0xFF5A3A12) : const Color(0xFF7F93AB)))),
                    ),
                  ),
                ),
              ),
            ],
          ]),
        ),
      ]),
    );
  }

  Widget _posicao(double u) => PainelOuro(
        u: u,
        alt: 318 * u,
        child: Stack(children: [
          textoArte(u, 'SUA POSIÇÃO', 58, cy: 68, l: 48, r: 48, forte: true, cor: ouroLetra),
          textoArte(u, 'Você possui', 48, cy: 155, l: 48, larg: 496, al: Alignment.center, cor: cinzaLetra),
          textoArte(u, '${quantidade(_tem)} ${p['classe'] == 'acao' || p['classe'] == null ? (_tem == 1 ? 'ação' : 'ações') : 'un.'}', 75.5, cy: 234, l: 48, larg: 496, al: Alignment.center, forte: true),
          fioArte(u, l: 583, t: 130, larg: 4, alt: 139),
          textoArte(u, 'Valor atual', 48, cy: 155, l: 626, larg: 496, al: Alignment.center, cor: cinzaLetra),
          textoArte(u, reais((p['valor'] as num?) ?? 0), 75, cy: 234, l: 626, larg: 496, al: Alignment.center, forte: true, cor: ouroLetra),
        ]),
      );

  Widget _operar(double u) {
    final campo = _qtd.text.length <= 2 ? 113.0 : (_qtd.text.length <= 4 ? 190.0 : 270.0); // números compridos abrem espaço
    return PainelOuro(
        u: u,
        alt: 557 * u,
        child: Stack(children: [
          textoArte(u, 'OPERAR', 58, cy: 69, l: 48, r: 48, forte: true, cor: ouroLetra),
          Positioned(left: 48 * u, right: 48 * u, top: 127 * u, child: LadoOuro(u: u, lado: _lado, alt: 109, tam: 54.5, aoTocar: _mudarLado)),
          textoArte(u, 'Quantidade', 56, cy: 319, l: 48, larg: 480),
          Positioned(right: (campo + 142) * u, top: 273 * u, child: PassoOuro(u: u, tam: 93, mais: false, aoTocar: () => setState(() => CampoQuantidade.somar(_qtd, -1)))),
          Positioned(right: 141 * u, top: 273 * u, width: campo * u, height: 93 * u, child: Center(child: CampoQuantidade(key: const Key('ordem_qtd'), controle: _qtd, tam: 74 * u, aoMudar: () => setState(() {})))),
          Positioned(right: 48 * u, top: 273 * u, child: PassoOuro(u: u, tam: 93, mais: true, aoTocar: () => setState(() => CampoQuantidade.somar(_qtd, 1)))),
          fioArte(u, l: 48, r: 48, t: 401),
          textoArte(u, 'Total', 56, cy: 477, l: 48, larg: 300),
          textoArte(u, reais(_preco * (CampoQuantidade.ler(_qtd) ?? 0)), 75, cy: 477, l: 360, r: 48, al: Alignment.centerRight, forte: true, cor: ouroLetra, key: const Key('ordem_total')),
        ]),
      );
  }
}
