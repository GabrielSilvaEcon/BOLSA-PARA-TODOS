import 'package:flutter/material.dart';

import '../mensagens.dart' show quandoBr;
import '../perfil_pecas.dart' show TextoOuro, rubik;
import 'cla_api.dart';
import 'cla_casa.dart';
import 'cla_pecas.dart';
import 'cla_tema.dart';

const _apagado = Color(0xFF8CA2B5);

/// Moderação (líder e gestores): as mensagens denunciadas, uma aberta por vez, e o que fazer com cada uma. Quem denunciou nunca aparece.
class ClaModeracao extends StatefulWidget {
  const ClaModeracao({super.key, required this.api, required this.clanId});
  final ClaApi api;
  final String clanId;
  @override
  State<ClaModeracao> createState() => _ClaModeracaoState();
}

class _ClaModeracaoState extends State<ClaModeracao> {
  List<Map<String, dynamic>>? _itens; // nulo = carregando
  String? _erro, _aberta, _decidindo;

  static const _feito = {'arquivar': 'Denúncia arquivada.', 'advertir': 'Advertência enviada.', 'silenciar': 'Jogador silenciado por 24 horas.', 'remover': 'Mensagem removida do bate-papo.'};

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    if (_erro != null) setState(() => _erro = null);
    try {
      final r = await widget.api.moderacao(widget.clanId);
      if (!mounted) return;
      setState(() {
        final l = _itens = (r['itens'] as List).cast<Map<String, dynamic>>();
        if (!l.any((d) => d['id'] == _aberta)) _aberta = l.isEmpty ? null : l.first['id'] as String;
      });
    } catch (e) {
      if (mounted) setState(() => _erro = e.toString());
    }
  }

  Future<void> _decidir(Map<String, dynamic> d, String decisao) async {
    if (_decidindo != null) return;
    setState(() => _decidindo = decisao);
    try {
      await widget.api.decidirDenuncia(widget.clanId, d['id'] as String, decisao, horas: decisao == 'silenciar' ? 24 : 0);
      if (mounted) aviso(context, _feito[decisao]!);
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true); // outro gestor pode ter decidido antes: a lista nova mostra
    }
    await _carregar();
    if (mounted) setState(() => _decidindo = null);
  }

  @override
  Widget build(BuildContext context) {
    final u = escalaCla(MediaQuery.sizeOf(context).width), itens = _itens;
    return ClaTema(
      child: Scaffold(
        backgroundColor: claNoite,
        body: MediaQuery.withNoTextScaling(
          child: Column(children: [
            TopoCla(u: u, titulo: 'MODERAÇÃO'),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _carregar,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.symmetric(vertical: 57 * u),
                  children: [
                    for (final w in [
                      if (_erro != null)
                        RecadoCla(u: u, texto: _erro, aoTentar: _carregar)
                      else if (itens == null)
                        RecadoCla(u: u)
                      else ...[
                        _resumo(u, itens.length),
                        SizedBox(height: (itens.isEmpty ? 0 : 46) * u),
                        for (final (i, d) in itens.indexed) ...[
                          if (i > 0) SizedBox(height: 25 * u),
                          d['id'] == _aberta ? _denunciaAberta(u, d) : _fechada(u, d),
                        ],
                        SizedBox(height: 47 * u),
                        TextoOuro('O QUE CADA AÇÃO FAZ', tam: 42 * u),
                        SizedBox(height: 16 * u),
                        _ajuda(u),
                      ],
                    ])
                      Center(child: SizedBox(width: 1097 * u, child: w)),
                  ],
                ),
              ),
            ),
            RodapeCla(
              u: u,
              padding: const EdgeInsets.fromLTRB(46, 42, 46, 42),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(children: [
                  Image.asset('assets/cla/ic_segredo.webp', height: 47 * u, filterQuality: FilterQuality.medium),
                  SizedBox(width: 25 * u),
                  Text('Quem denunciou fica em segredo', style: rubik(40.2 * u, cor: _apagado)),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _resumo(double u, int n) => PainelGuerra(
        u: u,
        alt: 253 * u,
        padding: EdgeInsets.only(left: 48 * u, right: 40 * u),
        child: Row(children: [
          Image.asset('assets/cla/mod_escudo.webp', width: 137 * u, filterQuality: FilterQuality.medium),
          SizedBox(width: 46 * u),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                TextoOuro(n == 0 ? 'NENHUMA DENÚNCIA' : n == 1 ? '1 DENÚNCIA ABERTA' : '$n DENÚNCIAS ABERTAS', tam: 53.8 * u),
                Text('Só o Líder e os Gestores veem esta tela', style: rubik(40.1 * u, cor: _apagado)),
              ]),
            ),
          ),
        ]),
      );

  String _nome(Map<String, dynamic> d) => '${d['nome'] ?? '${d['alvo_email']}'.split('@').first}';

  Widget _denunciaAberta(double u, Map<String, dynamic> d) {
    final motivos = ((d['motivos'] as List?) ?? [d['motivo']]).map((m) => '${m ?? ''}'.trim()).where((m) => m.isNotEmpty && m != 'Denúncia pelo app').join(', ');
    final n = (d['quantas'] as num?)?.toInt() ?? 1, saiu = d.containsKey('cargo') && d['cargo'] == null, pode = d['pode_punir'] != false;
    Widget botao(String t, String decisao, String arte, CorBotao cor) => Expanded(
          child: BotaoGuerra(t, key: Key('mod_$decisao'), alt: 103 * u, tam: 40.6 * u, cor: cor, arte: arte, altArte: (decisao == 'remover' ? 46 : 41) * u, ocupado: _decidindo == decisao, aoTocar: _decidindo != null || (!pode && decisao != 'arquivar') ? null : () => _decidir(d, decisao)),
        );
    return Aceso(
      u: u,
      aceso: true,
      child: CustomPaint(
        foregroundPainter: _BrilhoBorda(u),
        child: PainelGuerra(
          u: u,
          ouro: true,
          padding: EdgeInsets.fromLTRB(33.5 * u, 34.5 * u, 36 * u, 36 * u),
          cores: const [Color(0xFF173F51), Color(0xFF182B45)],
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              FotoMembro(d['avatar_img'], tam: 123 * u),
              SizedBox(width: 34 * u),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _nomeData(u, d, sobe: 10),
                  SizedBox(height: 1 * u),
                  Text(saiu ? 'Saiu do clã' : cargosNome[d['cargo']] ?? 'Membro', style: rubik(35.4 * u, cor: _apagado)),
                ]),
              ),
            ]),
            SizedBox(height: 4 * u),
            CustomPaint(
              painter: _BalaoBico(u),
              child: Padding(
                padding: EdgeInsets.fromLTRB(32 * u, 45 * u, 32 * u, 23.5 * u),
                child: Text('${d['trecho'] ?? ''}', style: rubik(44.5 * u, p: FontWeight.w500)),
              ),
            ),
            SizedBox(height: 25 * u),
            Row(children: [
              SizedBox(width: 9 * u),
              Image.asset('assets/cla/ic_bandeira.webp', height: 37 * u, filterQuality: FilterQuality.medium),
              SizedBox(width: 18 * u),
              Expanded(child: Text('Motivo: ${motivos.isEmpty ? 'não informado' : motivos}${n > 1 ? ' · $n denúncias' : ''}', style: rubik(35.6 * u, cor: const Color(0xFFB3C1CC)))),
            ]),
            SizedBox(height: 39 * u),
            Row(children: [botao('ARQUIVAR', 'arquivar', 'ic_arquivar', CorBotao.mar), SizedBox(width: 27 * u), botao('ADVERTIR', 'advertir', 'ic_advertir_escuro', CorBotao.ouro)]),
            SizedBox(height: 26 * u),
            Row(children: [botao('SILENCIAR 24H', 'silenciar', 'ic_silenciar', CorBotao.mar), SizedBox(width: 27 * u), botao('REMOVER', 'remover', 'ic_remover', CorBotao.vermelho)]),
            if (!pode) Padding(padding: EdgeInsets.only(top: 26 * u), child: Text(saiu ? 'Já saiu do clã: só dá para arquivar.' : 'Tem cargo igual ou acima do seu: você só pode arquivar.', style: rubik(34 * u, cor: _apagado))),
          ]),
        ),
      ),
    );
  }

  Widget _nomeData(double u, Map<String, dynamic> d, {double sobe = 0}) => Row(children: [
        Expanded(child: Text(_nome(d), maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(44.8 * u, p: FontWeight.w600))),
        SizedBox(width: 20 * u),
        Padding(padding: EdgeInsets.only(bottom: sobe * u), child: Text(quandoBr(d['criado_em']), style: rubik(35.2 * u, cor: _apagado))),
      ]);

  Widget _fechada(double u, Map<String, dynamic> d) => Semantics(
        button: true,
        label: 'Abrir a denúncia',
        child: GestureDetector(
          key: ValueKey('mod_abrir_${d['id']}'),
          behavior: HitTestBehavior.opaque,
          onTap: _decidindo != null ? null : () => setState(() => _aberta = d['id'] as String),
          child: PainelGuerra(
            u: u,
            alt: 192 * u,
            padding: EdgeInsets.only(left: 35 * u, right: 42 * u),
            child: Row(children: [
              FotoMembro(d['avatar_img'], tam: 123 * u),
              SizedBox(width: 34 * u),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _nomeData(u, d),
                  SizedBox(height: 3 * u),
                  Text('${d['trecho'] ?? ''}'.replaceAll('\n', ' '), maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(40 * u, cor: _apagado)),
                ]),
              ),
              SizedBox(width: 33 * u),
              CustomPaint(size: Size(33 * u, 20 * u), painter: SetaCla(false, const Color(0xFFDBB56C))),
            ]),
          ),
        ),
      );

  Widget _ajuda(double u) => PainelGuerra(
        u: u,
        padding: EdgeInsets.fromLTRB(40 * u, 21 * u, 30 * u, 21 * u),
        cores: const [Color(0xFF142A3E), Color(0xFF152941)],
        borda: const [Color(0xFF26425C), Color(0xFF26425C)],
        child: Column(children: [
          for (final (arte, t, r) in const [
            ('ic_arquivar', 'Arquivar:', 'fecha a denúncia sem punir'),
            ('ic_advertir', 'Advertir:', 'o jogador recebe um alerta'),
            ('ic_silenciar', 'Silenciar 24h:', 'fica um dia sem escrever'),
            ('ic_remover', 'Remover:', 'apaga a mensagem do bate-papo'),
          ])
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: 69.3 * u),
              child: Row(children: [
                SizedBox(width: 45 * u, height: 47 * u, child: Image.asset('assets/cla/$arte.webp', filterQuality: FilterQuality.medium)),
                SizedBox(width: 24 * u),
                Expanded(child: Text.rich(TextSpan(children: [TextSpan(text: '$t ', style: rubik(39.8 * u, p: FontWeight.w500)), TextSpan(text: r)]), style: rubik(40 * u, cor: const Color(0xFFCBD5DD)))),
              ]),
            ),
        ]),
      );
}

/// O balão da mensagem denunciada, com o bico apontado para o rosto.
class _BalaoBico extends CustomPainter {
  _BalaoBico(this.u);
  final double u;
  @override
  void paint(Canvas c, Size s) {
    final corpo = Path()..addRRect(RRect.fromLTRBR(1.7 * u, 21.5 * u, s.width - 1.7 * u, s.height - 1.7 * u, Radius.circular(35 * u)));
    final bico = Path()..addPolygon([Offset(58 * u, 23 * u), Offset(79 * u, 1.5 * u), Offset(100 * u, 23 * u)], true);
    final p = Path.combine(PathOperation.union, corpo, bico);
    c.drawPath(p, Paint()..shader = const LinearGradient(colors: [Color(0xFF26496A), Color(0xFF20435F)]).createShader(Offset.zero & s));
    c.drawPath(p, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.4 * u
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFF305B7A));
  }

  @override
  bool shouldRepaint(_BalaoBico o) => o.u != u;
}

/// A luz que corre na borda dourada: mais clara no meio de cada lado.
class _BrilhoBorda extends CustomPainter {
  _BrilhoBorda(this.u);
  final double u;
  @override
  void paint(Canvas c, Size s) {
    const luz = Color(0xFFFBE39C), nada = Color(0x00FBE39C);
    final r = RRect.fromRectAndRadius((Offset.zero & s).deflate(2.6 * u), Radius.circular(25.5 * u));
    void faixa(Rect area, Gradient g) {
      c.save();
      c.clipRect(area.inflate(16 * u));
      final tinta = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.6 * u
        ..shader = g.createShader(area);
      c.drawRRect(r, tinta);
      c.drawRRect(r, tinta..maskFilter = MaskFilter.blur(BlurStyle.normal, 7 * u));
      c.restore();
    }

    const deitada = LinearGradient(stops: [.1, .5, .9], colors: [nada, luz, nada]);
    const empe = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [.1, .5, .9], colors: [nada, luz, nada]);
    faixa(Rect.fromLTWH(0, 0, s.width, 8 * u), deitada);
    faixa(Rect.fromLTWH(0, s.height - 8 * u, s.width, 8 * u), deitada);
    faixa(Rect.fromLTWH(0, 0, 8 * u, s.height), empe);
    faixa(Rect.fromLTWH(s.width - 8 * u, 0, 8 * u, s.height), empe);
  }

  @override
  bool shouldRepaint(_BrilhoBorda o) => o.u != u;
}
