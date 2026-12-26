import 'package:flutter/material.dart' hide Text;

import '../idioma/pecas.dart';

import '../perfil_jogador.dart' show FotoPerfil;
import '../perfil_pecas.dart' show TextoOuro, rubik;
import '../animacoes.dart' show Flutua, Reflexo, Salta;
import '../confete.dart';
import 'cla_api.dart';
import 'cla_arte.dart';
import 'cla_casa.dart';
import 'cla_guerra_dados.dart';
import 'cla_guerra_jogar.dart';
import 'cla_guerra_placar.dart';
import 'cla_pecas.dart';
import 'cla_tema.dart';

/// A aba GUERRA da tela do clã. Com a guerra no ar: relógio, prêmio, ativo sorteado, placar e ENTRAR NA GUERRA (operar é em tela cheia).
/// Encerrada: o pódio, o que o clã e eu ganhamos, os destaques e quando começa a próxima.
class ClaGuerraViva extends StatefulWidget {
  const ClaGuerraViva({super.key, required this.api, required this.clanId, this.eu = '', this.pessoas = const {}, this.aoMudar});
  final ClaApi api;
  final String clanId, eu;
  final Map<String, Map> pessoas; // e-mail → membro (rosto e conta)
  final ValueChanged<bool>? aoMudar; // a guerra começou (true) ou acabou (false) com a aba aberta
  @override
  State<ClaGuerraViva> createState() => _ClaGuerraVivaState();
}

class _ClaGuerraVivaState extends State<ClaGuerraViva> {
  late final _d = DadosGuerra(widget.api, widget.clanId);

  @override
  void initState() {
    super.initState();
    _d.addListener(_estado);
    _d.ligar();
  }

  bool? _noArAntes;
  void _estado() {
    if (_d.e == null || _d.aoVivo == _noArAntes) return;
    _noArAntes = _d.aoVivo;
    widget.aoMudar?.call(_d.aoVivo);
  }

  @override
  void dispose() {
    _d.dispose();
    super.dispose();
  }

  Future<void> _abrir(Widget tela) async {
    _d.pausar(); // a tela de cima faz as próprias consultas
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => tela));
    if (mounted) _d.ligar();
  }

  void _jogar() => _abrir(ClaGuerraJogar(api: widget.api, clanId: widget.clanId, eu: widget.eu, pessoas: widget.pessoas, inicial: _d));
  void _placar() => _abrir(ClaGuerraPlacar(api: widget.api, clanId: widget.clanId, eu: widget.eu, pessoas: widget.pessoas, inicial: _d));

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
        child: LayoutBuilder(
          builder: (context, z) => ListenableBuilder(
            listenable: _d,
            builder: (context, _) {
              if (_d.e == null) return ClaEstado(carregando: _d.erro == null, erro: _d.erro, aoTentar: _d.carregar);
              final u = escalaCla(z.maxWidth), lado = (z.maxWidth - 1189 * u) / 2 + 46 * u;
              return Column(children: [
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _d.carregar,
                    child: ListView(padding: EdgeInsets.only(bottom: 34 * u), children: _d.aoVivo ? _noAr(u, lado) : _encerrada(u, lado)),
                  ),
                ),
                _d.aoVivo ? _rodapeNoAr(u) : _rodapeEncerrada(u),
              ]);
            },
          ),
        ),
      );

  // ------------------------------------------------------------------ no ar
  List<Widget> _noAr(double u, double lado) => [
        Padding(
          padding: EdgeInsets.fromLTRB(lado, 45 * u, lado, 0),
          child: Column(children: [_relogio(u), SizedBox(height: 36 * u), _ativo(u), PlacarGuerra(api: widget.api.api, d: _d, u: u, eu: widget.eu, pessoas: widget.pessoas)]),
        ),
      ];

  Widget _rodapeNoAr(double u) => RodapeCla(
        u: u,
        child: Reflexo(raio: 28 * u, child: BotaoGuerra('ENTRAR NA GUERRA', key: const Key('gv_entrar'), alt: 118 * u, cor: CorBotao.ouro, tam: 46 * u, aceso: true, aoTocar: _jogar)),
      );

  Widget _relogio(double u) {
    Widget rotulo(String t) => Text(t, maxLines: 1, style: rubik(33.5 * u, cor: apagadoGuerra));
    Widget cabe(Widget w) => Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: w));
    return PainelGuerra(
      u: u,
      ouro: true,
      alt: 192 * u,
      padding: EdgeInsets.symmetric(horizontal: 43 * u),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        cabe(Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [rotulo('TERMINA EM'), SizedBox(height: 4 * u), TextoOuro(_d.contagem(), key: const Key('gv_contagem'), tam: 59 * u)])),
        SizedBox(width: 30 * u),
        cabe(Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [Image.asset('assets/ranking/icone_trofeu.webp', width: 40 * u, height: 40 * u, filterQuality: FilterQuality.medium), SizedBox(width: 14 * u), rotulo('PRÊMIO DO CLÃ')]),
          SizedBox(height: 4 * u),
          TextoOuro(tcentavos(_d.regras['premio'] as num?), key: const Key('gv_premio'), tam: 59 * u),
        ])),
      ]),
    );
  }

  /// O ativo sorteado, o preço agora e, para quem já joga, o próprio retorno.
  Widget _ativo(double u) {
    final preco = _d.preco, ret = _d.eu['retorno_pct'] as num?, jogando = ((_d.eu['ops'] as num?) ?? 0) > 0;
    return PainelGuerra(
      u: u,
      alt: 178 * u,
      padding: EdgeInsets.symmetric(horizontal: 32 * u),
      child: Row(children: [
        Flutua(altura: 7 * u, child: MoedaGuerra(_d.moeda, key: const Key('gv_ativo'), tam: 116 * u)),
        SizedBox(width: 26 * u),
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                EtiquetaOuro('ATIVO SORTEADO', u: u, alt: 42, tam: 25, borda: 18),
                SizedBox(height: 7 * u),
                Text(_d.nomeAtivo, key: const Key('gv_ativo_nome'), style: rubik(48 * u, p: FontWeight.w500, cor: claroGuerra)),
              ]),
            ),
          ),
        ),
        SizedBox(width: 20 * u),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(preco == null ? 'Preço indisponível' : 'US\$ ${precoGuerra(preco)}', key: const Key('gv_preco'), style: rubik(44 * u, p: FontWeight.w500, cor: claroGuerra)),
              if (jogando) ...[
                SizedBox(height: 6 * u),
                Text.rich(TextSpan(style: rubik(34 * u, cor: apagadoGuerra), children: [const TextSpan(text: 'Você  '), TextSpan(text: pctGuerra(ret), style: rubik(38 * u, p: FontWeight.w500, cor: corGuerra(ret)))]), key: const Key('gv_retorno')),
              ],
            ]),
          ),
        ),
      ]),
    );
  }

  // ------------------------------------------------------------------ encerrada
  List<Widget> _encerrada(double u, double lado) {
    final meus = _d.lista(_d.meuCla['membros']);
    return [
      Stack(alignment: Alignment.topCenter, children: [
        SizedBox(width: 1189 * u, height: 619 * u, child: _podio(u)),
        Padding(padding: EdgeInsets.fromLTRB(lado, 618 * u, lado, 0), child: _faixa(u)),
        if (_d.resultado?['vencedor'] == widget.clanId) const Positioned.fill(child: ConfeteLeve()),
      ]),
      Padding(
        padding: EdgeInsets.fromLTRB(lado, 27 * u, lado, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _meuResultado(u, meus),
          if (meus.isNotEmpty) ...[
            SizedBox(height: 29 * u),
            TextoOuro('DESTAQUES DO CLÃ', tam: 40.5 * u),
            SizedBox(height: 14 * u),
            for (final (i, x) in meus.take(3).indexed) Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : 14 * u), child: _destaque(i, x, u)),
          ],
        ]),
      ),
    ];
  }

  /// O pódio de pedra com os três primeiros. Lugar sem clã fica vazio.
  Widget _podio(double u) {
    final clas = _d.lista(_d.resultado?['clas']).where((c) => c['qualificado'] != false).take(3).toList();
    // centro, topo e largura do escudo; altura do número; topo do nome
    const lugares = [(594.5, 194.0, 199.0, 392.0, 501.0, 270.0), (297.5, 246.0, 180.0, 427.0, 522.0, 276.0), (893.0, 256.0, 180.0, 434.0, 522.0, 276.0)];
    const tintas = [[Color(0xFFFFE7AD), Color(0xFFECB241)], [Color(0xFFD3DCE6), Color(0xFFA7B6C7)], [Color(0xFFE0A47C), Color(0xFFB27650)]];
    const tracos = [Color(0xFF54300E), Color(0xFF3A5180), Color(0xFF4A2716)];
    Widget numero(int i) {
      final t = '${i + 1}º', e = rubik(68 * u, p: FontWeight.w700);
      return Stack(children: [
        ExcludeSemantics(child: Text(t, style: TextStyle(fontFamily: e.fontFamily, fontSize: e.fontSize, fontWeight: e.fontWeight, height: e.height, foreground: Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 11 * u
          ..strokeJoin = StrokeJoin.round
          ..color = tracos[i]))),
        ShaderMask(blendMode: BlendMode.srcIn, shaderCallback: (r) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [.2, .85], colors: tintas[i]).createShader(r), child: Text(t, style: e.copyWith(color: Colors.white))),
      ]);
    }

    Widget centro(double x, double y, double larg, Widget w) => Positioned(left: (x - larg / 2) * u, top: y * u, width: larg * u, child: Center(child: w));
    return Stack(clipBehavior: Clip.none, children: [
      Positioned.fill(child: Image.asset('assets/cla/guerra_podio.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
      centro(594.5, 29, 1000, TextoOuro('GUERRA ENCERRADA', key: const Key('gv_encerrada'), tam: 71 * u)),
      centro(
        594.5,
        122,
        900,
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            MoedaGuerra(_d.moeda, tam: 46 * u, brilho: false),
            SizedBox(width: 14 * u),
            Text('Ativo sorteado: ${_d.nomeAtivo}', style: rubik(34.5 * u, cor: const Color(0xFF9FBDCF))),
          ]),
        ),
      ),
      for (final (i, c) in clas.indexed)
        if (lugares[i] case (final x, final y, final larg, final yNum, final yNome, final larguraNome)) ...[
          Positioned(
            left: (x - larg / 2) * u,
            top: y * u,
            width: larg * u,
            height: larg * 1.25 * u,
            // o terceiro lugar entra primeiro; o campeão, por último
            child: Salta(atraso: 300 + 420 * (clas.length - 1 - i), child: DecoratedBox(
              decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [if (i == 0) BoxShadow(color: const Color(0x66F5B033), blurRadius: 70 * u)]),
              child: FittedBox(child: BrasaoClan(brasao: c['brasao'] as String?, tamanho: larg * u)),
            )),
          ),
          centro(x, yNum, 200, numero(i)),
          centro(
            x,
            yNome,
            larguraNome,
            Column(key: ValueKey('gv_podio_${i + 1}'), mainAxisSize: MainAxisSize.min, children: [
              FittedBox(fit: BoxFit.scaleDown, child: Text('${c['nome']}'.toUpperCase(), maxLines: 1, style: rubik(30 * u, p: FontWeight.w500, cor: claroGuerra))),
              SizedBox(height: 1 * u),
              Text(pctGuerra(c['pontuacao'] as num?), style: rubik(33 * u, p: FontWeight.w500, cor: corGuerra(c['pontuacao'] as num?))),
            ]),
          ),
        ],
    ]);
  }

  /// O que a guerra deu ao meu clã e a mim.
  Widget _faixa(double u) {
    final r = _d.resultado, lugar = _d.meuCla['posicao'] as num?, premio = (_d.eu['premio'] as num?) ?? 0, pontos = (_d.meuCla['pontos'] as num?) ?? 0;
    final t = r == null ? 'APURANDO…' : (r['vencedor'] == widget.clanId ? 'SEU CLÃ VENCEU!' : (lugar == null ? 'SEU CLÃ NÃO JOGOU' : 'SEU CLÃ: $lugarº LUGAR'));
    Widget ganho(double max, Widget v, String t) => ConstrainedBox(
          constraints: BoxConstraints(maxWidth: max * u),
          child: FittedBox(fit: BoxFit.scaleDown, child: Column(mainAxisSize: MainAxisSize.min, children: [v, SizedBox(height: 1 * u), Text(t, style: rubik(28 * u, cor: apagadoGuerra))])),
        );
    return PainelGuerra(
      u: u,
      ouro: true,
      alt: 133 * u,
      cores: const [Color(0xFF1B4E8B), Color(0xFF1D417E)],
      padding: EdgeInsets.only(left: 28 * u, right: 30 * u),
      child: Row(children: [
        Container(
          width: 82 * u,
          height: 82 * u,
          decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: const Color(0x55F5B033), blurRadius: 30 * u)]),
          child: Image.asset('assets/ranking/icone_trofeu.webp', filterQuality: FilterQuality.medium),
        ),
        SizedBox(width: 20 * u),
        Expanded(child: Align(alignment: Alignment.centerLeft, child: FittedBox(fit: BoxFit.scaleDown, child: TextoOuro(t, key: const Key('gv_resultado'), tam: 47 * u)))),
        if (premio > 0) ...[SizedBox(width: 26 * u), ganho(270, Text(tcentavos(premio, sinal: true), key: const Key('gv_minha_parte'), style: rubik(42 * u, p: FontWeight.w500, cor: verdeGuerra)), 'sua parte do prêmio')],
        if (pontos > 0) ...[SizedBox(width: 45 * u), ganho(235, TextoOuro('+$pontos pontos', key: const Key('gv_pontos'), tam: 42 * u, peso: FontWeight.w500), 'para o clã')],
      ]),
    );
  }

  Widget _meuResultado(double u, List<Map> meus) {
    final ops = (_d.eu['ops'] as num?)?.toInt() ?? 0, i = meus.indexWhere((x) => x['email'] == widget.eu), ret = i < 0 ? null : meus[i]['retorno_pct'] as num?;
    Widget dado(String t, Widget v) => Expanded(child: FittedBox(fit: BoxFit.scaleDown, child: Column(mainAxisSize: MainAxisSize.min, children: [Text(t, style: rubik(31.5 * u, cor: apagadoGuerra)), SizedBox(height: 5 * u), v])));
    final risco = Container(width: 3 * u, height: 88 * u, color: const Color(0xFF345B97));
    return PainelGuerra(
      u: u,
      alt: 144 * u,
      cores: const [Color(0xFF1C3F7D), Color(0xFF203F7A)],
      child: Row(children: [
        dado('SEU RETORNO', Text(ret == null ? '—' : pctGuerra(ret), key: const Key('gv_retorno'), style: rubik(50 * u, p: FontWeight.w500, cor: corGuerra(ret)))),
        risco,
        dado('OPERAÇÕES', Text('$ops', style: rubik(50 * u, p: FontWeight.w500, cor: claroGuerra))),
        risco,
        dado('NO CLÃ', TextoOuro(i < 0 ? '—' : '${i + 1}º de ${meus.length}', key: const Key('gv_no_cla'), tam: 50 * u, peso: FontWeight.w500)),
      ]),
    );
  }

  Widget _destaque(int i, Map x, double u) {
    final souEu = widget.eu.isNotEmpty && x['email'] == widget.eu, ret = x['retorno_pct'] as num?;
    return PainelGuerra(
      key: ValueKey('gv_destaque_$i'),
      u: u,
      ouro: souEu,
      alt: 100 * u,
      cores: souEu ? const [Color(0xFF245398), Color(0xFF1F498E)] : const [Color(0xFF1B417E), Color(0xFF203F7A)],
      padding: EdgeInsets.only(left: 24 * u, right: 30 * u),
      child: Row(children: [
        SizedBox(width: 40 * u, child: Center(child: Text('${i + 1}', style: rubik(40 * u, p: FontWeight.w500, cor: const [Color(0xFFEDB743), Color(0xFFB4C2CE), Color(0xFFB9825C)][i])))),
        SizedBox(width: 20 * u),
        FotoPerfil(widget.pessoas[x['email']], api: widget.api.api, tam: 76 * u),
        SizedBox(width: 18 * u),
        Expanded(child: Text(souEu ? 'Você' : '${x['nome']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(38 * u, p: FontWeight.w500, cor: claroGuerra))),
        SizedBox(width: 16 * u),
        Text(pctGuerra(ret), style: rubik(38 * u, p: FontWeight.w500, cor: corGuerra(ret))),
      ]),
    );
  }

  Widget _rodapeEncerrada(double u) => RodapeCla(
        u: u,
        padding: const EdgeInsets.fromLTRB(46, 22, 46, 46),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('PRÓXIMA GUERRA EM', style: rubik(33 * u, cor: const Color(0xFFAEC1CF))),
          SizedBox(height: 6 * u),
          TextoOuro(_d.contagem(dias: true), key: const Key('gv_proxima'), tam: 57 * u),
          SizedBox(height: 19 * u),
          SizedBox(width: double.infinity, child: BotaoGuerra('VER PLACAR COMPLETO', key: const Key('gv_ver_placar'), alt: 103 * u, cor: CorBotao.azul, tam: 40 * u, aoTocar: _placar)),
        ]),
      );
}
