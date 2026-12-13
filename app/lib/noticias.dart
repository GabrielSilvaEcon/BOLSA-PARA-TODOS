import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api.dart';
import 'main.dart' show FundoApp;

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

  Color _corSent(Object? s) => switch (s) { 'positivo' => const Color(0xFF2BE36A), 'negativo' => const Color(0xFFFF3B55), _ => const Color(0xFF9FB4E8) };
  String _rotSent(Object? s) => switch (s) { 'positivo' => 'Positiva', 'negativo' => 'Negativa', 'incerto' => 'Divergente', _ => 'Neutra' };

  Future<void> _abrir(Map n) async {
    final u = Uri.tryParse('${n['url'] ?? ''}');
    if (u == null || !u.hasScheme) return;
    await launchUrl(u, mode: LaunchMode.externalApplication);
  }

  Widget _chip(String? id, String rot) {
    final on = _tema == id;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () {
          if (on) return;
          setState(() => _tema = id);
          _carregar();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: on
              ? ShapeDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF4FB2FF), Color(0xFF1F5BFF)]),
                  shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(10), side: const BorderSide(color: Color(0xFF9FD0FF), width: 1.4)),
                  shadows: const [BoxShadow(color: Color(0x993FA2FF), blurRadius: 12)],
                )
              : _neon(brilho: .15),
          child: Text(rot, style: TextStyle(color: Colors.white, fontWeight: on ? FontWeight.w900 : FontWeight.w600)),
        ),
      ),
    );
  }

  Widget _cartao(Map n, {bool destaque = false}) {
    final cor = _corSent(n['sentimento']);
    final img = '${n['imagem'] ?? ''}';
    return GestureDetector(
      onTap: () => _abrir(n),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: _neon(borda: n['urgente'] == true ? const Color(0xFFFFC83D) : _azul, brilho: destaque ? .55 : .3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (img.startsWith('https://'))
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(img, width: 84, height: 84, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox(width: 0)),
              ),
            ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: cor, boxShadow: [BoxShadow(color: cor, blurRadius: 6)])),
                const SizedBox(width: 6),
                Text(_rotSent(n['sentimento']), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: cor)),
                if (n['urgente'] == true) ...[
                  const SizedBox(width: 8),
                  const Text('URGENTE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFFFFC83D))),
                ],
                const Spacer(),
                Text(_quando(n['publicada_em']), style: const TextStyle(fontSize: 11, color: Color(0xFF9FB4E8))),
              ]),
              const SizedBox(height: 6),
              Text('${n['titulo'] ?? ''}', maxLines: destaque ? 4 : 3, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: destaque ? 16 : 14, fontWeight: FontWeight.w800, color: Colors.white, height: 1.25)),
              const SizedBox(height: 6),
              Row(children: [
                Flexible(child: Text('${n['fonte'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Color(0xFFB9C6F0), fontWeight: FontWeight.w700))),
                if ((n['n_fontes'] as num? ?? 1) > 1) Text(' · ${n['n_fontes']} fontes', style: const TextStyle(fontSize: 12, color: Color(0xFF9FB4E8))),
                if ((n['ativos'] as List?)?.isNotEmpty ?? false) Text(' · ${(n['ativos'] as List).take(3).join(', ')}', style: const TextStyle(fontSize: 12, color: _azul, fontWeight: FontWeight.w800)),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FundoApp(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          automaticallyImplyLeading: false,
          toolbarHeight: 62,
          titleSpacing: 10,
          title: Row(children: [
            Container(width: 52, height: 44, decoration: _neon(), child: const BackButton(color: Colors.white)),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: _neon(),
                child: Row(children: [
                  Image.asset('assets/home2/noticias.webp', width: 28, height: 28, errorBuilder: (_, __, ___) => const Icon(Icons.newspaper_rounded, color: Colors.white)),
                  const SizedBox(width: 8),
                  const Text('Notícias', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19, color: Colors.white)),
                ]),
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
                                      : _cartao(_itens[i], destaque: i == 0),
                                ),
                        ),
            ),
          ]),
        ),
      ),
    );
  }
}
