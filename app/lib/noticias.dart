import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api.dart';

/// Notícias do mercado (últimos 7 dias), agrupadas por acontecimento e filtradas por tema. Tocar abre a matéria no navegador.
class NoticiasTela extends StatefulWidget {
  const NoticiasTela({super.key, required this.api});
  final Api api;

  @override
  State<NoticiasTela> createState() => _NoticiasTelaState();
}

class _NoticiasTelaState extends State<NoticiasTela> {
  String? _tema;
  List<Map> _temas = const [];
  List<Map> _itens = const [];
  bool _carregando = true;
  String? _erro;

  static const _azul = Color(0xFF3FA2FF);

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final r = await widget.api.get(_tema == null ? '/noticias' : '/noticias?tema=$_tema');
      if (!mounted) return;
      setState(() {
        _temas = ((r['temas'] as List?) ?? const []).cast<Map>();
        _itens = ((r['itens'] as List?) ?? const []).cast<Map>();
        _carregando = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _carregando = false;
          _erro = 'Não consegui carregar as notícias agora.';
        });
      }
    }
  }

  static ShapeDecoration _neon({Color borda = _azul, double brilho = .4}) => ShapeDecoration(
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xF0132A5E), Color(0xF00A1838)]),
        shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: borda, width: 1.6)),
        shadows: [BoxShadow(color: borda.withValues(alpha: brilho), blurRadius: 12)],
      );

  String _quando(Object? iso) {
    final d = DateTime.tryParse('${iso ?? ''}');
    if (d == null) return '';
    final m = DateTime.now().difference(d).inMinutes;
    if (m < 60) return 'há ${m < 1 ? 1 : m} min';
    if (m < 1440) return 'há ${m ~/ 60} h';
    return 'há ${m ~/ 1440} d';
  }

  Color _corSent(Object? s) => switch (s) { 'positivo' => const Color(0xFF2BE36A), 'negativo' => const Color(0xFFFF3B55), 'incerto' => const Color(0xFF9FB4E8), _ => const Color(0xFFFFD400) };
  String _rotSent(Object? s) => switch (s) { 'positivo' => 'Positiva', 'negativo' => 'Negativa', 'incerto' => 'Divergente', _ => 'Neutra' };

  Future<void> _abrir(Map n) async {
    final u = Uri.tryParse('${n['url'] ?? ''}');
    if (u == null || !u.hasScheme) return;
    // abre DENTRO do app (aba do navegador por cima do jogo): o "voltar" retorna direto para as notícias
    if (!await launchUrl(u, mode: LaunchMode.inAppBrowserView)) await launchUrl(u, mode: LaunchMode.inAppWebView);
  }

  static const _ouro = Color(0xFFF2B84B);

  Widget _chip(String? id, String rot) {
    final on = _tema == id;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: GestureDetector(
        onTap: () {
          if (on) return;
          setState(() => _tema = id);
          _carregar();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: ShapeDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: on ? const [Color(0xFFFFD45A), Color(0xFFE99A12)] : const [Color(0xFF16306A), Color(0xFF0B1A40)],
            ),
            shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(9), side: BorderSide(color: on ? const Color(0xFFFFE9A0) : _azul, width: 1.5)),
            shadows: [BoxShadow(color: (on ? _ouro : _azul).withValues(alpha: .5), blurRadius: 8)],
          ),
          child: Text(rot, style: TextStyle(fontSize: 13, color: on ? const Color(0xFF2A1600) : Colors.white, fontWeight: on ? FontWeight.w900 : FontWeight.w700)),
        ),
      ),
    );
  }

  /// Ilustração do cartão pelo assunto: tema escolhido, ativos citados e palavras do título.
  static String iconeDaNoticia(Map n, String? tema) {
    final t = '${n['titulo'] ?? ''} ${n['tema'] ?? ''} ${tema ?? ''}'.toLowerCase();
    bool tem(List<String> ps) => ps.any(t.contains);
    if (tem(['bitcoin', 'cripto', 'btc', 'ethereum', 'blockchain', 'exchange'])) return 'bitcoin';
    if (tem(['petróleo', 'petroleo', 'petrobras', 'petr4', 'opep', 'brent', 'combust'])) return 'petroleo';
    if (tem(['fed ', 'fed,', 'eua', 'estados unidos', 'wall street', 'nasdaq', 'trump', 'dólar', 'dolar', 'global'])) return 'eua';
    if (tem(['copom', 'selic', 'juros', 'banco central', ' bc ', 'bacen'])) return 'banco';
    if (tem(['dividend', 'renda fixa', 'tesouro', 'cdb', 'fii', 'proventos'])) return 'moedas';
    if (tem(['inflação', 'inflacao', 'ipca', 'pib', 'meta'])) return 'grafico';
    if (tem(['b3', 'ibovespa', 'ações', 'acoes', 'resultado', 'balanço', 'cotação']) || ((n['ativos'] as List?)?.isNotEmpty ?? false)) return 'b3';
    if (tem(['câmbio', 'cambio', 'real ', 'brasil', 'governo', 'lula', 'haddad'])) return 'brasil';
    return 'grafico';
  }

  Widget _pilula(Object? s) {
    final cor = _corSent(s);
    return Container(
      padding: const EdgeInsets.fromLTRB(5, 2, 9, 2),
      decoration: BoxDecoration(
        color: Color.lerp(cor, Colors.black, .45),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cor, width: 1.2),
        boxShadow: [BoxShadow(color: cor.withValues(alpha: .45), blurRadius: 6)],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: cor, border: Border.all(color: Colors.white70, width: 1))),
        const SizedBox(width: 5),
        Text(_rotSent(s), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Colors.white)),
      ]),
    );
  }

  Widget _cartao(Map n) {
    final urg = n['urgente'] == true;
    return GestureDetector(
      onTap: () => _abrir(n),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(6, 6, 8, 6),
        decoration: ShapeDecoration(
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xF0142A5C), Color(0xF00A1636)]),
          shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: urg ? _ouro : _azul, width: 1.6)),
          shadows: [BoxShadow(color: (urg ? _ouro : _azul).withValues(alpha: .4), blurRadius: 10)],
        ),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              width: 96,
              decoration: ShapeDecoration(
                shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(8), side: const BorderSide(color: Color(0xFF2C6BD8), width: 1.2)),
              ),
              child: ClipPath(
                clipper: const ShapeBorderClipper(shape: BeveledRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(8)))),
                child: Image.asset('assets/noticias/${iconeDaNoticia(n, _tema)}.webp', fit: BoxFit.cover),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                  Row(children: [
                    Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: _pilula(n['sentimento']))),
                    if (urg) ...[
                      const SizedBox(width: 6),
                      const Text('URGENTE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: _ouro)),
                    ],
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            const SizedBox(width: 6),
                            const Icon(Icons.schedule_rounded, size: 15, color: Color(0xFFB9C6F0)),
                            const SizedBox(width: 4),
                            Text(_quando(n['publicada_em']), style: const TextStyle(fontSize: 11.5, color: Color(0xFFB9C6F0))),
                          ]),
                        ),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  Text('${n['titulo'] ?? ''}', maxLines: 3, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Colors.white, height: 1.25)),
                  const SizedBox(height: 4),
                  Text(
                    '${n['fonte'] ?? ''}${(n['n_fontes'] as num? ?? 1) > 1 ? ' · ${n['n_fontes']} fontes' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: Color(0xFF9FB4E8), fontWeight: FontWeight.w600),
                  ),
                ]),
              ),
            ),
            const Center(child: Icon(Icons.chevron_right_rounded, size: 30, color: _ouro)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Color(0xFF050B22),
        image: DecorationImage(image: AssetImage('assets/noticias/fundo.webp'), fit: BoxFit.cover, colorFilter: ColorFilter.mode(Color(0x8C050B22), BlendMode.srcOver)),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          automaticallyImplyLeading: false,
          toolbarHeight: 78,
          titleSpacing: 8,
          title: Row(children: [
            Container(width: 46, height: 42, decoration: _neon(), child: const BackButton(color: Colors.white)),
            const SizedBox(width: 6),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Image.asset('assets/noticias/titulo.webp', height: 70, fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Text('Notícias', style: TextStyle(fontFamily: 'Baloo2', fontWeight: FontWeight.w900, fontSize: 24, color: Colors.white))),
              ),
            ),
          ]),
        ),
        body: SafeArea(
          child: Column(children: [
            SizedBox(
              height: 46,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                children: [_chip(null, 'Todas'), for (final t in _temas) _chip('${t['id']}', '${t['rotulo']}')],
              ),
            ),
            Expanded(
              child: _carregando
                  ? const Center(child: CircularProgressIndicator(color: _azul))
                  : _erro != null
                      ? Center(
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Text(_erro!, style: const TextStyle(color: Colors.white)),
                            TextButton(onPressed: _carregar, child: const Text('Tentar de novo')),
                          ]),
                        )
                      : RefreshIndicator(
                          onRefresh: _carregar,
                          child: _itens.isEmpty
                              ? ListView(children: const [Padding(padding: EdgeInsets.all(30), child: Text('Nenhuma notícia nesse tema nos últimos 7 dias.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white)))])
                              : ListView.builder(
                                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 16),
                                  itemCount: _itens.length + 1,
                                  itemBuilder: (_, i) => i == _itens.length
                                      ? const Padding(
                                          padding: EdgeInsets.only(top: 6),
                                          child: Text('Fonte: Google Notícias. O tom (positiva/negativa) é uma leitura automática aproximada, não recomendação.',
                                              textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: Color(0xFF9FB4E8))),
                                        )
                                      : _cartao(_itens[i]),
                                ),
                        ),
            ),
          ]),
        ),
      ),
    );
  }
}
