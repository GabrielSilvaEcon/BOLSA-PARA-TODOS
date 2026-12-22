import 'dart:math';

import 'package:flutter/material.dart';

import 'animacoes.dart';
import 'api.dart';
import 'aprender_aula.dart';
import 'aprender_licao.dart';
import 'aprender_mapa.dart';
import 'aprender_pecas.dart';
import 'grafico_tela.dart' show rotaTelaCheia;
import 'navegacao.dart';
import 'tour.dart';
import 'procurar.dart';

export 'aprender_aula.dart' show AulaTela;
export 'aprender_licao.dart' show LicaoTela;

/// Aprender (a Jornada do app antigo: jornada.py e jornada_player.py): trilha de unidades com lições curtas no estilo Duolingo. A tela de
/// entrada (o carrossel de mundos) fica em aprender_mundos.dart; aqui estão a trilha de cada mundo, a aula e a lição.
/// Nada fica trancado; o erro volta ao fim da fila (sem vidas) e vai para a revisão. XP só por estudar.
/// Estudar dá só XP (nada de TickerCoins); quem corrige e paga é sempre o servidor.
/// Tela de uma área (um "mundo" do Aprender): as trilhas daquela área, com voltar para o Aprender.
/// Em Certificações, primeiro a lista de certificações; cada certificação abre as suas trilhas e o seu simulado.
class AreaTela extends StatefulWidget {
  const AreaTela({super.key, required this.api, required this.area, required this.titulo, this.cert, this.comecar = false, this.resumo});
  final Api api;
  final String area, titulo;
  final bool comecar; // veio do botão CONTINUAR: já abre a próxima lição (ou a revisão que estiver esperando)
  final String? cert;
  final Map? resumo; // dias seguidos e XP do dia, para o topo já abrir preenchido

  @override
  State<AreaTela> createState() => _AreaTelaState();
}

class _AreaTelaState extends State<AreaTela> {
  Map<String, dynamic>? _d;
  String? _erro;
  Object? _avatar; // o rosto que o jogador escolheu, para o marcador do mapa

  @override
  void initState() {
    super.initState();
    widget.api.get('/eu').then((r) {
      if (mounted) setState(() => _avatar = r['avatar_img']);
    }).catchError((_) {});
    Tour.evento('tela_area_${widget.area}');
    _carregar().then((_) => _comecarProxima());
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.api.get('/aprender/area/${widget.area}${widget.cert == null ? '' : '?cert=${widget.cert}'}');
      if (mounted) {
        setState(() {
          _d = r;
          _erro = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _erro = e.toString());
    }
  }

  void _comecarProxima() {
    if (!widget.comecar || !mounted || _d == null || Tour.passo.value != null) return; // no tour, a pessoa toca na lição
    if (_revisaoPendente) {
      _abrir(_idRevisao);
      return;
    }
    for (final u in ((_d?['mapa'] as List?) ?? const []).cast<Map>()) {
      for (final l in ((u['licoes'] as List?) ?? const []).cast<Map>()) {
        if (l['estado'] == 'proxima') {
          _abrir('${l['id']}');
          return;
        }
      }
    }
  }

  /// Há perguntas erradas esperando revisão: o jogador revisa (e acerta) antes de abrir uma lição nova.
  bool get _revisaoPendente => ((_d?['erros'] as num?)?.toInt() ?? 0) > 0;

  String get _idRevisao => widget.cert == null ? 'revisao:${widget.area}' : 'revisao:${widget.area}:${widget.cert}';

  Future<void> _abrir(String lid) async {
    // a lição abre em tela cheia (por cima do cabeçalho e da barra de baixo), para nenhum toque sair dela sem querer
    await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => LicaoTela(api: widget.api, licao: lid)));
    await _carregar();
    saldoMudou.value++; // XP e moedas novos no cabeçalho
    // tour guiado: a lição voltou concluída
    var concluiu = false;
    for (final u in ((_d?['mapa'] as List?) ?? const []).cast<Map>()) {
      for (final l in ((u['licoes'] as List?) ?? const []).cast<Map>()) {
        if ('${l['id']}' == lid && l['estado'] == 'concluida') {
          Tour.evento('licao');
          concluiu = true;
        }
      }
    }
    // terminou a lição com erros: a revisão vem na hora e é obrigatória (só avança acertando)
    if (concluiu && _revisaoPendente && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: Duration(seconds: 2), content: Text('Você errou algumas perguntas: revise e acerte para avançar.')));
      await _abrir(_idRevisao);
    }
  }

  Future<void> _aula(String aid, String lid) => Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute(
          builder: (ctx) => AulaTela(
            api: widget.api,
            aula: aid,
            aoComecar: () {
              Navigator.of(ctx).pop();
              _abrir(lid);
            },
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final mapa = ((d?['mapa'] as List?) ?? const []).cast<Map>();
    final certs = ((d?['certificacoes'] as List?) ?? const []).cast<Map>();
    if (mapa.isNotEmpty) {
      return MapaLicoes(
        area: widget.area,
        mundo: widget.titulo,
        trilhas: mapa,
        erros: (d?['erros'] as num?)?.toInt() ?? 0,
        resumo: (d?['resumo'] as Map?) ?? widget.resumo,
        avatar: _avatar,
        recomendada: d?['recomendada'],
        simulado: d?['simulado'] is Map ? d!['simulado'] as Map : null,
        aoAbrir: _opcoes,
        aoJogar: _abrir,
        aoRevisar: () => _abrir(_idRevisao),
        aoSimulado: () => _abrir('simulado:${widget.cert}'),
        aoPraticar: widget.area == 'trading' ? () => procurarAdversario(context, widget.api) : null,
      );
    }
    // sem mapa: a escolha da certificação (ou carregando, sem internet, em breve)
    final z = MediaQuery.sizeOf(context);
    final u = min(z.width / 1125, 0.6);
    final provas = widget.area == 'certificacoes' && widget.cert == null;
    return Scaffold(
      backgroundColor: const Color(0xFF14102A),
      body: Stack(fit: StackFit.expand, children: [
        provas ? Image.asset('${pecas}fundo_cert.webp', fit: BoxFit.cover) : FundoArea(area: widget.area),
        Column(children: [
          TopoLeitura(u: u, titulo: widget.titulo.toUpperCase(), fundo: provas ? const Color(0xFF180D2D) : const Color(0xFF0C1124)),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _carregar,
              child: ListView(padding: EdgeInsets.fromLTRB((z.width - 974 * u) / 2, 80 * u, (z.width - 974 * u) / 2, 50 * u), children: [
                if (d == null && _erro == null) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
                if (d == null && _erro != null) Text(_erro!, textAlign: TextAlign.center, style: textoAprender(46 * u, Colors.white)),
                if (certs.isNotEmpty) ...[
                  Text('ESCOLHA A SUA PROVA', textAlign: TextAlign.center, style: textoAprender(48 * u, azulClaro)),
                  SizedBox(height: 77 * u),
                  for (final (i, c) in certs.indexed) Entrada(ordem: 1 + i, child: _cardCert(u, i, c)),
                  SizedBox(height: 26 * u),
                  Text('Conteúdo de estudo, sem vínculo com a ANBIMA.', textAlign: TextAlign.center, style: textoAprender(36 * u, const Color(0xFF7F8FB4), FontWeight.w400)),
                ],
                if (d != null && certs.isEmpty) _emBreve(),
              ]),
            ),
          ),
        ]),
      ]),
    );
  }

  /// Cartão da prova: medalha (bronze, prata, ouro), para quem é e quantas lições já foram.
  Widget _cardCert(double u, int i, Map c) {
    final feitas = (c['feitas'] as num?)?.toInt() ?? 0, total = (c['total'] as num?)?.toInt() ?? 0;
    return Padding(
      padding: EdgeInsets.only(bottom: 53 * u),
      child: Pressionavel(
        aoTocar: () async {
          await Navigator.of(context).push(MaterialPageRoute(
              settings: const RouteSettings(name: rotaTelaCheia), builder: (_) => AreaTela(api: widget.api, area: widget.area, titulo: '${c['titulo']}', cert: '${c['id']}', resumo: (_d?['resumo'] as Map?) ?? widget.resumo)));
          _carregar();
        },
        child: CartaoOuro(
          u: u,
          padding: EdgeInsets.fromLTRB(45 * u, 54 * u, 34 * u, 48 * u),
          child: Row(children: [
            Image.asset('${pecas}medalha_${const ['bronze', 'prata', 'ouro'][i % 3]}.webp', width: 280 * u, height: 280 * u),
            SizedBox(width: 42 * u),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${c['titulo']}', style: textoAprender(66 * u, Colors.white)),
                SizedBox(height: 4 * u),
                Text('${c['descricao']}', style: textoAprender(42.5 * u, const Color(0xFFA3B4D6), FontWeight.w400)),
                SizedBox(height: 26 * u),
                Padding(padding: EdgeInsets.only(right: 46 * u), child: _barraCert(u, total == 0 ? 0 : feitas / total)),
                SizedBox(height: 12 * u),
                Text(c['em_breve'] == true ? 'Em breve' : '$feitas/$total lições', style: textoAprender(37 * u, const Color(0xFFA3B4D6), FontWeight.w400)),
              ]),
            ),
            SizedBox(width: 6 * u),
            Icon(Icons.arrow_forward_ios_rounded, color: ouroTexto, size: 58 * u),
          ]),
        ),
      ),
    );
  }

  Widget _barraCert(double u, double v) => Container(
        height: 38 * u,
        padding: EdgeInsets.all(5 * u),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(20 * u), color: const Color(0xFF0E1831), border: Border.all(color: const Color(0xFF2B4270), width: 4 * u)),
        child: Align(
          alignment: Alignment.centerLeft,
          child: v <= 0
              ? null
              : FractionallySizedBox(
                  widthFactor: v.clamp(0.06, 1.0),
                  child: Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(12 * u), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF0CD79), Color(0xFFCB9A48)]))),
                ),
        ),
      );

  Widget _emBreve() => Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), color: const Color(0xE60B2C5E), border: Border.all(color: const Color(0xFF4F88E6), width: 1.6)),
        child: Column(children: [
          Image.asset('assets/home/urso_joinha.webp', height: 110),
          const SizedBox(height: 8),
          const Text('Trilhas a caminho!', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Color(0xFFF2B84B))),
          const SizedBox(height: 4),
          const Text('Estamos preparando as lições desta área. Enquanto isso, que tal começar por Educação financeira?',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, color: Colors.white)),
        ]),
      );

  void _opcoes(Map l) {
    final feita = l['estado'] == 'concluida';
    if (!feita && _revisaoPendente) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: Duration(seconds: 2), content: Text('Antes de avançar, revise e acerte o que você errou.')));
      _abrir(_idRevisao);
      return;
    }
    // o nome da trilha desta lição, para a linha dourada da janela
    var nome = '';
    for (final u in ((_d?['mapa'] as List?) ?? const []).cast<Map>()) {
      if (((u['licoes'] as List?) ?? const []).any((x) => (x as Map)['id'] == l['id'])) nome = '${u['titulo']}';
    }
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x73050A1C),
      elevation: 0,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (ctx) => JanelaLicao(
        licao: l,
        onde: nome.isEmpty || nome == widget.titulo ? widget.titulo : '${widget.titulo} · $nome',
        aoComecar: () {
          Navigator.of(ctx).pop();
          _abrir('${l['id']}');
        },
        aoLer: l['aula'] == null
            ? null
            : () {
                Navigator.of(ctx).pop();
                _aula('${l['aula']}', '${l['id']}');
              },
      ),
    );
  }
}

/// Fundo da cidade roxa (Aprender e Perfil), parado atrás da rolagem e escurecido para não brigar com os cartões.
class FundoCidade extends StatelessWidget {
  const FundoCidade({super.key});

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Color(0xFF0A1430)),
          Image.asset('assets/home2/fundo_touro_urso.webp', fit: BoxFit.cover),
          // camada azul-marinho por cima da cidade: as telas de conteúdo ficam legíveis (a tela inicial usa a cidade mais aberta)
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x99061030), Color(0x80061030), Color(0xA6061030), Color(0xD9061030)],
                stops: [0, 0.35, 0.7, 1],
              ),
            ),
          ),
        ],
      );
}

/// Fundo da tela sem mapa: a arte do mundo, escurecida para o texto ficar legível.
class FundoArea extends StatelessWidget {
  const FundoArea({super.key, required this.area});
  final String area;

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        const ColoredBox(color: Color(0xFF0B1024)),
        Image.asset('assets/aprender/mundos/$area.webp', fit: BoxFit.cover, alignment: Alignment.topCenter, errorBuilder: (_, __, ___) => const SizedBox()),
        const ColoredBox(color: Color(0x990B1024)),
      ]);
}

/// Velas e seta subindo, apagadas, no canto direito dos cartões de destaque (Jornada e Perfil).
class GraficoEnfeite extends StatelessWidget {
  const GraficoEnfeite({super.key});

  @override
  Widget build(BuildContext context) => IgnorePointer(child: CustomPaint(painter: _Enfeite()));
}

class _Enfeite extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    const altas = [0.55, 0.42, 0.5, 0.3, 0.38, 0.22, 0.28, 0.12];
    for (var i = 0; i < altas.length; i++) {
      final x = w * (0.6 + i * 0.05), y = h * altas[i];
      final sobe = i.isEven;
      final p = Paint()..color = (sobe ? const Color(0xFF26D07C) : const Color(0xFFFF5A7A)).withValues(alpha: 0.22);
      c.drawLine(Offset(x, y - 8), Offset(x, y + 26), p..strokeWidth = 1.5);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 3.5, y, 7, 18), const Radius.circular(1.5)), p);
    }
    final seta = Path()
      ..moveTo(w * 0.62, h * 0.95)
      ..lineTo(w * 0.74, h * 0.72)
      ..lineTo(w * 0.8, h * 0.82)
      ..lineTo(w * 0.95, h * 0.18);
    c.drawPath(
      seta,
      Paint()
        ..shader = const LinearGradient(colors: [Color(0x00FF9A3C), Color(0x88FFB84D)]).createShader(Rect.fromLTWH(w * 0.6, 0, w * 0.4, h))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    final ponta = Path()
      ..moveTo(w * 0.95 + 4, h * 0.18 - 14)
      ..lineTo(w * 0.95 + 8, h * 0.18 + 12)
      ..lineTo(w * 0.95 - 16, h * 0.18 + 2)
      ..close();
    c.drawPath(ponta, Paint()..color = const Color(0x88FFB84D));
  }

  @override
  bool shouldRepaint(_Enfeite o) => false;
}

/// Janela que abre ao tocar numa lição do mapa: quantas perguntas, o XP e os botões de começar e de ler a aula.
class JanelaLicao extends StatelessWidget {
  const JanelaLicao({super.key, required this.licao, required this.onde, required this.aoComecar, this.aoLer});
  final Map licao;
  final String onde;
  final VoidCallback aoComecar;
  final VoidCallback? aoLer;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (ctx, k) {
        final u = min(k.maxWidth / 1125, 0.57);
        final feita = licao['estado'] == 'concluida';
        final titulo = '${licao['titulo']}', n = (licao['exercicios'] as num?)?.toInt() ?? 0;
        final nivel = switch (licao['nivel']) { 'avancado' => ' · Avançado', 'intermediario' => ' · Intermediário', _ => '' };
        Widget caixa(String ic, String t) => Container(
              width: 285 * u,
              height: 152 * u,
              padding: EdgeInsets.symmetric(horizontal: 14 * u),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(28 * u), color: const Color(0xFF121A30), border: Border.all(color: const Color(0xFF26396A), width: 4 * u)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Image.asset('$pecas$ic.webp', height: 60 * u),
                SizedBox(height: 8 * u),
                FittedBox(fit: BoxFit.scaleDown, child: Text(t, style: textoAprender(36 * u, Colors.white, FontWeight.w400))),
              ]),
            );
        return Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1,
          child: SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.fromLTRB(52 * u, 74 * u, 52 * u, max(42 * u, MediaQuery.paddingOf(context).bottom + 16 * u)),
              child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
                CartaoOuro(
                  u: u,
                  child: SizedBox(
                    width: 1021 * u,
                    child: Column(children: [
                      SizedBox(height: 118 * u),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 60 * u),
                        child: Text(titulo, textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Baloo2', fontSize: (titulo.length > 24 ? 60 : 76) * u, height: 1.1, fontWeight: FontWeight.w800, color: Colors.white)),
                      ),
                      SizedBox(height: 6 * u),
                      Padding(padding: EdgeInsets.symmetric(horizontal: 60 * u), child: Text('$onde$nivel', textAlign: TextAlign.center, style: textoAprender(43 * u, ouroTexto, FontWeight.w600))),
                      SizedBox(height: 40 * u),
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        caixa('ic_perguntas', '$n perguntas'),
                        SizedBox(width: 25 * u),
                        caixa('ic_xp', '+10 XP'),
                        SizedBox(width: 25 * u),
                        caixa('ic_perfeito', feita ? 'Melhor: ${(((licao['melhor'] as num?) ?? 0) * 100).round()}%' : '+5 XP sem errar'),
                      ]),
                      SizedBox(height: 43 * u),
                      BotaoLicao(u: u, altura: 126, tam: 51, texto: feita ? 'REFAZER LIÇÃO' : 'COMEÇAR LIÇÃO', aoTocar: aoComecar),
                      if (aoLer != null) ...[SizedBox(height: 33 * u), BotaoLicao(u: u, altura: 100, largura: 486, tam: 41, cor: CorBotao.azul, icone: 'ic_aula', texto: 'LER A AULA ANTES', aoTocar: aoLer)],
                      SizedBox(height: 60 * u),
                    ]),
                  ),
                ),
                Positioned(top: -73 * u, child: Image.asset('assets/aprender/mundos/bt_${feita ? 'feita' : 'atual'}.webp', width: 240 * u, height: 178 * u)),
              ]),
            ),
          ),
        );
      });
}
