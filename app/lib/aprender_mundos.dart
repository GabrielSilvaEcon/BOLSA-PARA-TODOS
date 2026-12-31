import 'dart:math' show max, min;

import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/idioma.dart' show areaNoIdioma;
import 'idioma/pecas.dart';

import 'animacoes.dart';
import 'api.dart';
import 'aprender.dart' show AreaTela;
import 'navegacao.dart' show saldoMudou;
import 'sem_conexao.dart';
import 'treino/alvos.dart';
import 'toque.dart';

/// Aprender: a entrada pergunta o que a pessoa quer estudar (um cartão por assunto) e cada assunto abre os seus mundos ([MundosTela]).
/// Tudo medido pela arte aprovada, 1125 de largura. Nada fica trancado.
class AprenderTela extends StatefulWidget {
  const AprenderTela({super.key, required this.api});
  final Api api;

  @override
  State<AprenderTela> createState() => _AprenderTelaState();
}

const _ouro = Color(0xFFF1BA45), _azulTexto = Color(0xFF8FA9DC), _fundo = Color(0xFF182A60);

/// Ordem da arte: o jogo é de trade, então Trading e o que veio dele abrem a tela. Frase curta e cor de cada mundo.
const mundosAprender = {
  'trading': ('TRADING', 'Bolsa, estilos, ferramentas e impostos', _ouro),
  'tecnica': ('ANÁLISE TÉCNICA', 'Candles, tendência, Wyckoff e Elliott', Color(0xFF5B8CFF)),
  'risco': ('GESTÃO DE RISCO', 'Stop, limites e tamanho da posição', Color(0xFF35B45F)),
  'psicologia': ('PSICOLOGIA DO TRADER', 'Medo, ganância e disciplina', Color(0xFF8A5CD6)),
  'investimentos': ('INVESTIMENTOS', 'Renda fixa, ações, FIIs e fundos', Color(0xFF4D8FE8)),
  'economia': ('ECONOMIA', 'Preços, juros, governo e câmbio', Color(0xFF3FBF97)),
  'cripto': ('CRIPTOMOEDAS', 'Bitcoin, carteiras e segurança', _ouro),
  'financas': ('EDUCAÇÃO FINANCEIRA', 'Orçamento, dívidas e reserva', Color(0xFF2BB5A8)),
  'economizar': ('ECONOMIZAR', 'Pequenas economias no dia a dia', Color(0xFF35B45F)),
  'cartoes': ('CARTÕES E MILHAS', 'Pontos, milhas e cashback', Color(0xFFE8843C)),
  'certificacoes': ('CERTIFICAÇÕES', 'CPA, C-Pro R e C-Pro I', Color(0xFF8A5CD6)),
  'especializacoes': ('ESPECIALIZAÇÕES', 'Empreender, aposentar e evitar golpes', Color(0xFF35B3C6)),
};

/// Os assuntos da entrada: os mundos de cada um, a frase, a arte (com a altura do que importa nela) e a cor.
/// Um mundo novo que ainda não esteja aqui aparece no último assunto.
const gruposAprender = {
  'TRADE': (['trading', 'tecnica', 'risco', 'psicologia'], 'Bolsa, análise técnica, risco e psicologia', 'trading', -0.6, _ouro),
  'INVESTIR': (['investimentos', 'economia', 'cripto'], 'Investimentos, economia e criptomoedas', 'investimentos', -0.45, Color(0xFF4D8FE8)),
  'CUIDANDO\nDO DINHEIRO': (['financas', 'economizar', 'cartoes'], 'Finanças, economizar e cartões', 'financas', -0.1, Color(0xFF2BB5A8)),
  'CARREIRA': (['certificacoes'], 'Certificações do mercado financeiro', 'certificacoes', -0.25, Color(0xFF8A5CD6)),
  'ESPECIALIZAÇÕES': (['especializacoes'], 'Empreender, aposentar e evitar golpes', 'especializacoes', -0.62, Color(0xFF35B3C6)),
};

/// Os mundos que o servidor mandou, separados por assunto (em outros idiomas, alguns ficam de fora).
Map<String, List<Map>> _porAssunto(Map? d) {
  final ordem = mundosAprender.keys.toList();
  int pos(Map a) => ordem.contains(a['id']) ? ordem.indexOf('${a['id']}') : 99;
  final areas = ((d?['areas'] as List?) ?? const []).whereType<Map>().where((a) => areaNoIdioma(a['id'])).toList()..sort((a, b) => pos(a).compareTo(pos(b)));
  final r = {for (final g in gruposAprender.keys) g: <Map>[]};
  for (final a in areas) {
    r[gruposAprender.entries.where((e) => e.value.$1.contains(a['id'])).firstOrNull?.key ?? gruposAprender.keys.last]!.add(a);
  }
  return r..removeWhere((_, l) => l.isEmpty);
}

/// O que as duas telas têm em comum: buscar os mundos e atualizar quando o saldo muda.
mixin _Busca<T extends StatefulWidget> on State<T> {
  Api get _api;
  Map<String, dynamic>? _d;
  bool _caiu = false;
  String? _motivo;

  @override
  void initState() {
    super.initState();
    saldoMudou.addListener(_carregar);
    _carregar();
  }

  @override
  void dispose() {
    saldoMudou.removeListener(_carregar);
    super.dispose();
  }

  Future<void> _carregar() async {
    try {
      final r = await _api.get('/aprender');
      if (mounted) setState(() => (_d = r, _caiu = false));
    } catch (e) {
      if (mounted) setState(() => (_caiu = true, _motivo = motivoDoServidor(e)));
    }
  }

  Widget _espera() => _caiu ? SemConexao(aoTentar: _carregar, motivo: _motivo) : const Center(child: CircularProgressIndicator(color: _ouro));
}

class _AprenderTelaState extends State<AprenderTela> with _Busca {
  @override
  Api get _api => widget.api;

  /// Assunto com um mundo só vai direto à trilha dele: não há o que escolher.
  Future<void> _abrir(String g, List<Map> l) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => l.length > 1
            ? MundosTela(api: widget.api, assunto: g, dados: _d)
            : AreaTela(api: widget.api, area: '${l.first['id']}', titulo: '${l.first['titulo']}', resumo: _d?['resumo'] as Map?)));
    _carregar();
  }

  @override
  Widget build(BuildContext context) {
    final grupos = _porAssunto(_d);
    return Material(
      color: _fundo,
      child: LayoutBuilder(builder: (_, c) {
        final u = c.maxWidth / 1125;
        return Column(children: [
          TopoAprender(u: u, resumo: _d?['resumo'] as Map?),
          Expanded(
            child: grupos.isEmpty
                ? _espera()
                : LayoutBuilder(builder: (_, a) {
                    // os cartões dividem a altura da tela; em tela baixa ficam no menor tamanho e a lista rola
                    final alt = ((a.maxHeight - 176 * u) / grupos.length - 24 * u).clamp(300 * u, 440 * u);
                    return SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(32 * u, 48 * u, 32 * u, 20 * u),
                      child: Column(children: [
                        SizedBox(
                          height: 72 * u,
                          child: FittedBox(fit: BoxFit.scaleDown, child: Text('O que você quer estudar?', textScaler: TextScaler.noScaling, style: textoAprender(58 * u, Colors.white))),
                        ),
                        SizedBox(height: 36 * u),
                        for (final MapEntry(key: g, value: l) in grupos.entries)
                          Padding(padding: EdgeInsets.only(bottom: 24 * u), child: SizedBox(height: alt, child: _Assunto(nome: g, areas: l, u: u, aoTocar: () => _abrir(g, l)))),
                      ]),
                    );
                  }),
          ),
        ]);
      }),
    );
  }
}

/// O cartão de um assunto na entrada: nome, o que tem dentro, progresso e a arte do lado direito.
class _Assunto extends StatelessWidget {
  const _Assunto({required this.nome, required this.areas, required this.u, required this.aoTocar});
  final String nome;
  final List<Map> areas;
  final double u;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final (_, frase, arte, altura, cor) = gruposAprender[nome]!;
    int soma(String k) => areas.fold(0, (t, a) => t + ((a[k] as num?)?.toInt() ?? 0));
    final feitas = soma('feitas'), total = soma('total'), erros = soma('erros');
    final raio = BorderRadius.circular(44 * u);
    return Semantics(
      button: true,
      child: Pressionavel(
        key: Key('assunto_$nome'),
        aoTocar: aoTocar,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: raio, color: const Color(0xFF12204D), boxShadow: [BoxShadow(color: cor.withValues(alpha: 0.28), blurRadius: 26 * u)]),
          foregroundDecoration: BoxDecoration(borderRadius: raio, border: Border.all(color: Color.lerp(cor, Colors.white, 0.1)!, width: 6 * u)),
          child: LayoutBuilder(builder: (_, c) {
            final z = min(c.maxHeight / 306, 1.14 * u); // tudo dentro do cartão acompanha a altura dele
            return Stack(children: [
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: c.maxWidth * 0.6,
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: const BoxDecoration(gradient: LinearGradient(stops: [0, 0.55], colors: [Color(0xFF12204D), Color(0x0012204D)])),
                  child: Image.asset('assets/aprender/mundos/$arte.webp', fit: BoxFit.cover, alignment: Alignment(0, altura), errorBuilder: (_, __, ___) => const SizedBox()),
                ),
              ),
              Positioned(
                left: 48 * z,
                top: 0,
                bottom: 0,
                width: c.maxWidth * 0.5 - 48 * z,
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(nome, textScaler: TextScaler.noScaling, style: textoAprender((nome.contains('\n') ? 50 : 66) * z, Colors.white).copyWith(height: 1.05, shadows: const [Shadow(color: Color(0xCC000814), blurRadius: 6, offset: Offset(0, 1))])),
                  ),
                  SizedBox(height: 8 * z),
                  Text(frase,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textScaler: TextScaler.noScaling,
                      style: textoAprender(34 * z, Color.lerp(cor, Colors.white, 0.45)!, FontWeight.w400).copyWith(shadows: const [Shadow(color: Color(0xCC000814), blurRadius: 6)])),
                  SizedBox(height: 16 * z),
                  Row(children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(value: total == 0 ? 0 : (feitas / total).clamp(0.0, 1.0), minHeight: 20 * z, color: cor, backgroundColor: Color.lerp(cor, _fundo, 0.76)),
                      ),
                    ),
                    SizedBox(width: 20 * z),
                    Text('$feitas/$total', textScaler: TextScaler.noScaling, style: textoAprender(34 * z, Color.lerp(cor, Colors.white, 0.35)!)),
                  ]),
                ]),
              ),
              if (erros > 0)
                Positioned(
                  right: 26 * z,
                  top: 26 * z,
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 22 * z, vertical: 9 * z),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), color: const Color(0xFFE8843C)),
                    child: Text('$erros para revisar', textScaler: TextScaler.noScaling, style: textoAprender(32 * z, Colors.white)),
                  ),
                ),
            ]);
          }),
        ),
      ),
    );
  }
}

/// Os mundos de um assunto, um por vez num cartão gigante que desliza para os lados.
/// CONTINUAR abre direto a próxima lição; tocar no resto do cartão abre a trilha do mundo.
class MundosTela extends StatefulWidget {
  const MundosTela({super.key, required this.api, required this.assunto, this.dados});
  final Api api;
  final String assunto;
  final Map<String, dynamic>? dados; // o que a entrada já buscou: a tela abre pronta e atualiza em seguida

  @override
  State<MundosTela> createState() => _MundosTelaState();
}

class _MundosTelaState extends State<MundosTela> with _Busca {
  static const _meio = 12 * 60; // o carrossel dá a volta: começa longe das duas pontas (com 2, 3 ou 4 mundos, sempre no primeiro)
  final _pag = PageController(initialPage: _meio, viewportFraction: 748 / 1125);
  int _p = _meio;

  @override
  Api get _api => widget.api;

  @override
  void initState() {
    _d = widget.dados;
    super.initState();
  }

  @override
  void dispose() {
    _pag.dispose();
    super.dispose();
  }

  /// Vai ao mundo [i] pelo caminho mais curto.
  void _ir(int i, int n) {
    var d = (i - _p % n) % n;
    if (d > n / 2) d -= n;
    if (d != 0) _pag.animateToPage(_p + d, duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
  }

  Future<void> _entrar(Map a, {bool comecar = false}) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => AreaTela(api: widget.api, area: '${a['id']}', titulo: '${a['titulo']}', comecar: comecar, resumo: _d?['resumo'] as Map?)));
    _carregar();
  }

  @override
  Widget build(BuildContext context) {
    final areas = _porAssunto(_d)[widget.assunto] ?? const <Map>[], n = areas.length;
    return Material(
      color: _fundo,
      child: LayoutBuilder(builder: (_, c) {
        final u = c.maxWidth / 1125;
        return Column(children: [
          TopoAprender(u: u, resumo: _d?['resumo'] as Map?, voltar: () => Navigator.of(context).maybePop()),
          Expanded(
            child: n == 0
                ? _espera()
                : LayoutBuilder(builder: (_, a) {
                    // em telas baixas o respiro diminui antes do cartão
                    final f = (a.maxHeight / (1681 * u)).clamp(0.5, 1.12);
                    return Column(children: [
                      SizedBox(height: 40 * u * f),
                      SizedBox(
                        height: 84 * u,
                        child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(tr(widget.assunto).replaceAll('\n', ' '), key: const Key('nome_assunto'), textScaler: TextScaler.noScaling, style: textoAprender(62 * u, Colors.white))),
                      ),
                      SizedBox(height: 28 * u * f),
                      Expanded(child: _carrossel(areas, u)),
                      SizedBox(height: 20 * u * f),
                      if (n > 1) _seletor(areas, u),
                      SizedBox(height: 30 * u * f),
                    ]);
                  }),
          ),
        ]);
      }),
    );
  }

  // ---------------------------------------------------------------- carrossel
  Widget _carrossel(List<Map> areas, double u) => PageView.builder(
        controller: _pag,
        clipBehavior: Clip.none,
        physics: areas.length < 2 ? const NeverScrollableScrollPhysics() : null,
        onPageChanged: (p) => setState(() => _p = p),
        itemBuilder: (_, p) => areas.length < 2 && p != _p ? const SizedBox() : AnimatedBuilder(
          animation: _pag,
          builder: (_, __) {
            final pos = _pag.position.hasContentDimensions ? _pag.page ?? _p.toDouble() : _p.toDouble();
            final longe = (pos - p).abs().clamp(0.0, 1.0);
            final a = areas[p % areas.length];
            // o vizinho encolhe para 89% e encosta na borda do cartão do meio, como na arte
            return Transform.scale(
              scale: 1 - 0.107 * longe,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 9.5 * u, vertical: 20 * u),
                child: Alvo(
                  id: longe < 0.5 ? 'area_${a['id']}' : 'area_vizinha_$p',
                  child: _Mundo(
                    key: ValueKey('mundo_$p'),
                    a: a,
                    u: u,
                    longe: longe,
                    aoTocar: () => p == _p ? _entrar(a) : _ir(p % areas.length, areas.length),
                    aoContinuar: () => p == _p ? _entrar(a, comecar: true) : _ir(p % areas.length, areas.length),
                  ),
                ),
              ),
            );
          },
        ),
      );

  // ---------------------------------------------------------------- seletor
  Widget _seletor(List<Map> areas, double u) => SizedBox(
        height: 218 * u,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final (i, a) in areas.indexed)
            SizedBox(
              width: min(270, 1100 / areas.length) * u,
              child: Semantics(
                button: true,
                selected: i == _p % areas.length,
                label: '${a['titulo']}',
                child: Toque(
                  key: Key('mundo_ic_${a['id']}'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _ir(i, areas.length),
                  child: Column(children: [
                    SizedBox(height: 134 * u, child: Center(child: _icone(a, u * 1.2, i == _p % areas.length))),
                    SizedBox(
                      height: 80 * u,
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8 * u),
                        child: ExcludeSemantics(
                          child: Text('${a['titulo']}',
                              maxLines: 2,
                              textAlign: TextAlign.center,
                              textScaler: TextScaler.noScaling,
                              overflow: TextOverflow.ellipsis,
                              style: textoAprender(32 * u, i == _p % areas.length ? _ouro : _azulTexto, i == _p % areas.length ? FontWeight.w700 : FontWeight.w500)),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
        ]),
      );

  Widget _icone(Map a, double u, bool sel) {
    final feitas = (a['feitas'] as num?) ?? 0, total = (a['total'] as num?) ?? 0, erros = (a['erros'] as num?)?.toInt() ?? 0;
    final completo = total > 0 && feitas >= total;
    return Stack(clipBehavior: Clip.none, children: [
      AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: (sel ? 106 : 93) * u,
        height: (sel ? 106 : 93) * u,
        padding: EdgeInsets.all(1 * u),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF293E6F),
          border: Border.all(color: sel ? _ouro : const Color(0xFF37508E), width: (sel ? 5.5 : 4) * u),
          boxShadow: sel ? [BoxShadow(color: const Color(0x99F1BA45), blurRadius: 22 * u)] : null,
        ),
        child: Image.asset('assets/aprender/mundos/ic_${a['id']}.webp', errorBuilder: (_, __, ___) => Center(child: Text('${a['icone'] ?? '📘'}', style: TextStyle(fontSize: 40 * u)))),
      ),
      if (completo || erros > 0)
        Positioned(
          right: -4 * u,
          top: -4 * u,
          child: Container(
            constraints: BoxConstraints(minWidth: 34 * u),
            height: 34 * u,
            padding: EdgeInsets.symmetric(horizontal: 4 * u),
            alignment: Alignment.center,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), color: erros > 0 ? const Color(0xFFE8843C) : const Color(0xFF2FAE5B)),
            child: erros > 0 ? Text('$erros', style: textoAprender(24 * u, Colors.white)) : Icon(Icons.check_rounded, size: 27 * u, color: const Color(0xFF0C2A1A)),
          ),
        ),
    ]);
  }
}

/// Letra das telas do Aprender (a da arte aprovada).
TextStyle textoAprender(double tam, Color cor, [FontWeight peso = FontWeight.w700]) =>
    TextStyle(fontFamily: 'Roboto', fontSize: tam, height: 1.15, letterSpacing: 0, fontWeight: peso, color: cor);

/// Topo próprio do Aprender: título, dias seguidos e a meta de XP do dia. [u] é o tamanho de 1 ponto da arte (1125 de largura).
class TopoAprender extends StatelessWidget {
  const TopoAprender({super.key, required this.u, this.resumo, this.voltar});
  final double u;
  final Map? resumo;
  final VoidCallback? voltar;

  @override
  Widget build(BuildContext context) {
    final r = resumo ?? const {};
    final of = (r['ofensiva'] as num?)?.toInt() ?? 0;
    final hoje = (r['xp_hoje'] as num?)?.round() ?? 0, meta = (r['meta_dia'] as num?)?.round() ?? 20;
    Widget pilula(String ic, String t, String fala) => Semantics(
          label: fala,
          excludeSemantics: true,
          child: Container(
            height: 76 * u,
            padding: EdgeInsets.only(left: 24 * u, right: 26 * u),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), color: const Color(0xFF243B76), border: Border.all(color: const Color(0xFF345093), width: 3.5 * u)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Image.asset('assets/aprender/mundos/$ic.webp', height: 47 * u),
              SizedBox(width: 11 * u),
              Text(t, style: textoAprender(37 * u, const Color(0xFFF4C76D), FontWeight.w600)),
            ]),
          ),
        );
    const ouro = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF8D26D), Color(0xFFE6AA38)]);
    return Column(children: [
      Container(
        padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
        child: SizedBox(
          height: 156 * u,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 52 * u).copyWith(left: (voltar == null ? 52 : 14) * u),
            child: Row(children: [
              if (voltar != null)
                SizedBox(
                  width: 84 * u,
                  height: double.infinity,
                  child: IconButton(tooltip: tr('Voltar'), padding: EdgeInsets.zero, onPressed: voltar, icon: Icon(Icons.arrow_back_ios_new_rounded, size: 54 * u, color: _ouro)),
                ),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(children: [
                    Image.asset('assets/aprender/mundos/livro.webp', width: 77 * u),
                    SizedBox(width: 22 * u),
                    ShaderMask(blendMode: BlendMode.srcIn, shaderCallback: ouro.createShader, child: Text('APRENDER', style: textoAprender(68 * u, Colors.white))),
                  ]),
                ),
              ),
              SizedBox(width: 20 * u),
              if (resumo != null) ...[
              pilula('fogo', '$of ${of == 1 ? 'dia' : 'dias'}',
                  '$of dias seguidos estudando'),
              SizedBox(width: 24 * u),
              pilula('estrela', '$hoje/$meta XP', 'Meta do dia: $hoje de $meta XP'),
              ],
            ]),
          ),
        ),
      ),
      Container(height: 6 * u, decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFC68D29), Color(0xFFF5C759), Color(0xFFC68D29)]))),
    ]);
  }
}

/// O cartão de um mundo: arte de ponta a ponta, nome, frase, progresso, próxima lição e o botão.
class _Mundo extends StatelessWidget {
  const _Mundo({super.key, required this.a, required this.u, required this.longe, required this.aoTocar, required this.aoContinuar});
  final Map a;
  final double u, longe; // longe: 0 no meio, 1 nos vizinhos
  final VoidCallback aoTocar, aoContinuar;

  static TextStyle _t(double tam, Color cor, [FontWeight peso = FontWeight.w700]) => textoAprender(tam, cor, peso);

  @override
  Widget build(BuildContext context) {
    final id = '${a['id']}';
    final (nome, frase, cor) = mundosAprender[id] ?? ('${a['titulo']}'.toUpperCase(), '${a['descricao'] ?? ''}', _ouro);
    final feitas = (a['feitas'] as num?)?.toInt() ?? 0, total = (a['total'] as num?)?.toInt() ?? 0, erros = (a['erros'] as num?)?.toInt() ?? 0;
    final breve = a['em_breve'] == true, completo = total > 0 && feitas >= total;
    final prox = a['proxima'];
    final linha = breve
        ? 'Lições a caminho'
        : erros > 0
            ? 'Primeiro: revisar $erros ${erros == 1 ? 'pergunta' : 'perguntas'}'
            : completo
                ? 'Mundo completo!'
                : id == 'certificacoes'
                    ? 'Escolha a sua certificação'
                    : prox == null
                        ? ''
                        : 'Próxima: $prox';
    final rotulo = breve ? 'EM BREVE' : erros > 0 ? 'REVISAR' : completo ? 'VER TRILHA' : feitas == 0 ? 'COMEÇAR' : 'CONTINUAR';
    final escolhe = completo && erros == 0 || breve || id == 'certificacoes'; // aqui o botão abre a trilha, não uma lição
    final azul = cor == _ouro ? _ouro : cor;
    final borda = Color.lerp(_ouro, Color.lerp(cor, const Color(0xFF26407F), 0.72), longe)!;
    Widget uma(Widget w) => FittedBox(fit: BoxFit.scaleDown, child: w);

    return Toque(
      onTap: aoTocar,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(54 * u),
          boxShadow: [BoxShadow(color: const Color(0xFFF1BA45).withValues(alpha: 0.55 * (1 - longe)), blurRadius: 34 * u)],
        ),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(54 * u), color: _fundo),
          foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(54 * u), border: Border.all(color: borda.withValues(alpha: longe), width: (12 - 5 * longe) * u)),
          child: LayoutBuilder(builder: (_, c) {
            final base = min(1.0, c.maxHeight / (1000 * u)); // celular muito baixo: os textos encolhem juntos
            final z = u * base;
            return Stack(children: [
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                // as artes são 4:5, com o assunto no alto e o pé escuro por baixo do texto; a do Trading (sem o pé) acaba antes dele
                height: id == 'trading' ? max(c.maxHeight - 440 * z, c.maxHeight * 0.4) : min(c.maxWidth * 1.25, c.maxHeight * 0.86),
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  // o pé da arte se desfaz no fundo do cartão, sem corte reto
                  decoration: BoxDecoration(gradient: id == 'trading' ? null : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0.7, 0.98], colors: [Color(0x00182A60), _fundo])),
                  child: Image.asset('assets/aprender/mundos/$id.webp',
                      fit: BoxFit.cover, alignment: id == 'trading' ? Alignment.bottomCenter : Alignment.topCenter, errorBuilder: (_, __, ___) => const SizedBox()),
                ),
              ),
              // a arte some no azul-noite antes do texto
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 660 * z,
                child: const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, 0.34, 0.5], colors: [Color(0x000C1226), Color(0xE6182A60), _fundo]))),
              ),
              Positioned(
                left: 62 * z,
                right: 62 * z,
                bottom: 62 * z,
                child: Column(children: [
                  uma(Text(nome, style: _t(84 * z, Colors.white).copyWith(shadows: const [Shadow(color: Color(0xCC000814), blurRadius: 6, offset: Offset(0, 1))]))),
                                    uma(Text(frase, style: _t(36.5 * z, cor == _ouro ? const Color(0xFFE9B14B) : Color.lerp(cor, Colors.white, 0.4)!, FontWeight.w400))),
                  SizedBox(height: 24 * z),
                  Row(children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: Container(
                          height: 28 * z,
                          color: Color.lerp(azul, _fundo, 0.76),
                          alignment: Alignment.centerLeft,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(end: total == 0 ? 0 : (feitas / total).clamp(0.0, 1.0)),
                            duration: const Duration(milliseconds: 900),
                            curve: Curves.easeOutCubic,
                            builder: (_, v, __) => FractionallySizedBox(
                              widthFactor: v,
                              heightFactor: 1,
                              child: DecoratedBox(
                                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(azul, Colors.white, 0.18)!, azul]))),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 25 * z),
                    Text('$feitas/$total', style: _t(37 * z, Color.lerp(azul, Colors.white, 0.25)!)),
                  ]),
                  SizedBox(height: 10 * z),
                  SizedBox(height: 38 * z, child: uma(Text(linha, style: _t(32 * z, _azulTexto, FontWeight.w400)))),
                  SizedBox(height: 50 * z),
                  Pressionavel(
                    key: Key('mundo_botao_$id'),
                    aoTocar: escolhe ? aoTocar : aoContinuar,
                    child: Container(
                      height: 132 * z,
                      alignment: Alignment.center,
                      padding: EdgeInsets.only(bottom: 4 * z),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28 * z),
                        gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0, 0.5, 0.92, 0.93, 1],
                            colors: [Color.lerp(azul, Colors.white, 0.32)!, azul, Color.lerp(azul, const Color(0xFFCC8919), cor == _ouro ? 0.4 : 0.1)!, Color.lerp(azul, Colors.black, 0.36)!, Color.lerp(azul, Colors.black, 0.4)!]),
                        border: Border.all(color: Color.lerp(azul, Colors.white, 0.3)!, width: 4 * z),
                        boxShadow: [BoxShadow(color: azul.withValues(alpha: 0.5 * (1 - longe)), blurRadius: 30 * z)],
                      ),
                      child: uma(Text(rotulo, style: _t(50 * z, cor == _ouro ? const Color(0xFF643F10) : Colors.white))),
                    ),
                  ),
                ]),
              ),
              if (longe < 1)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Opacity(opacity: 1 - longe, child: CustomPaint(painter: _Moldura(54 * u, 12 * u))),
                  ),
                ),
              // vizinhos mais apagados
              if (longe > 0) Positioned.fill(child: IgnorePointer(child: ColoredBox(color: _fundo.withValues(alpha: 0.35 * longe)))),
            ]);
          }),
        ),
      ),
    );
  }
}

/// Borda dourada em degradê (clara no meio do topo e da base) com um filete escuro por dentro.
class _Moldura extends CustomPainter {
  const _Moldura(this.raio, this.larg);
  final double raio, larg;

  @override
  void paint(Canvas c, Size z) {
    final r = RRect.fromRectAndRadius(Offset.zero & z, Radius.circular(raio)).deflate(larg / 2);
    c.drawRRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = larg
          ..shader = const LinearGradient(colors: [Color(0xFFD6972F), Color(0xFFFFEAA4), Color(0xFFD6972F)]).createShader(Offset.zero & z));
    c.drawRRect(r.inflate(larg * 0.32), Paint()..style = PaintingStyle.stroke..strokeWidth = larg * 0.3..color = const Color(0x88FFDE91));
    c.drawRRect(r.deflate(larg * 0.42), Paint()..style = PaintingStyle.stroke..strokeWidth = larg * 0.22..color = const Color(0x996E4C18));
  }

  @override
  bool shouldRepaint(_Moldura o) => o.raio != raio || o.larg != larg;
}
