import 'package:flutter/material.dart' hide Semantics, Text;

import 'aviso.dart';
import 'animacoes.dart' show Entrada;
import 'api.dart';
import 'cla/cla_replay.dart';
import 'idioma/pecas.dart';
import 'monitor_setup.dart';
import 'pecas_ouro.dart';
import 'perfil.dart' show imagemAvatar;
import 'perfil_pecas.dart' show rubik;
import 'replay.dart';
import 'replay_video.dart';
import 'resultado_partida.dart' show ResultadoPartida;
import 'sem_conexao.dart';

const _verde = Color(0xFF45D37C), _vermelho = Color(0xFFFF6B70), _azul = Color(0xFF5DB4EC), _laranja = Color(0xFFFCA35D);

/// Abre o Histórico de batalhas (dentro do Relatório do Trader).
Future<void> abrirBatalhas(BuildContext context, Api api) =>
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => BatalhasTela(api: api)));

/// Há quanto tempo foi, contado de [agora]. Partidas antigas só têm a data ("2026-12-25 20:13", no horário do servidor).
String haQuanto(Map h, DateTime agora) {
  final ts = (h['ts'] as num?)?.toInt(), d = ts != null ? DateTime.fromMillisecondsSinceEpoch(ts * 1000) : DateTime.tryParse('${'${h['em']}'.replaceFirst(' ', 'T')}:00Z');
  if (d == null) return '';
  final m = agora.difference(d).inMinutes;
  if (m < 1) return 'agora';
  if (m < 60) return 'há $m min';
  if (m < 60 * 24) return 'há ${m ~/ 60} h';
  final dias = m ~/ (60 * 24);
  return dias == 1 ? 'há 1 dia' : 'há $dias dias';
}

/// Histórico de batalhas (GET /trade/batalhas): os últimos duelos, com o placar, os setups dos dois lados, os troféus, o replay e o vídeo para compartilhar.
class BatalhasTela extends StatefulWidget {
  const BatalhasTela({super.key, required this.api});
  final Api api;

  @override
  State<BatalhasTela> createState() => _BatalhasTelaState();
}

class _BatalhasTelaState extends State<BatalhasTela> {
  Map? _d;
  bool _caiu = false;
  String? _motivo;
  String? _abrindo; // a batalha cujo replay está sendo buscado

  @override
  void initState() {
    super.initState();
    _d = widget.api.lembrar('/trade/batalhas');
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      final d = await widget.api.get('/trade/batalhas');
      if (mounted) setState(() => (_d = d, _caiu = false));
    } catch (e) {
      if (mounted) setState(() => (_caiu = true, _motivo = motivoDoServidor(e)));
    }
  }

  Future<void> _replay(Map h, {required bool video}) async {
    if (_abrindo != null) return;
    setState(() => _abrindo = '${h['id']}');
    try {
      final tela = (await widget.api.get('/trade/batalhas/${h['id']}'))['tela'] as Map, adv = h['adv'] as Map?, eu = _d?['avatar_img'];
      tela['finais'] = [{'voce': true, 'pct_total': (h['eu'] as Map?)?['pct']}, {'voce': false, 'pct_total': adv?['pct']}];
      if (!mounted) return;
      final pessoas = [if (adv != null) adv], ativo = '${h['ativo'] ?? ''}', estado = '${h['resultado'] ?? ''}', noCla = adv == null ? null : mandarReplayNoCla(widget.api, '${h['id']}');
      video
          ? abrirVideoReplay(context, DadosReplay(tela, eu: eu, pessoas: pessoas), titulo: ativo, estado: estado, noCla: noCla)
          : abrirReplay(context, tela, titulo: ativo, estado: estado, eu: eu, pessoas: pessoas, noCla: noCla);
    } catch (e) {
      if (mounted) avisar(context, motivoDoServidor(e) ?? 'Não consegui abrir o replay agora. Tente de novo.', tom: TomAviso.erro);
    } finally {
      if (mounted) setState(() => _abrindo = null);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: fundoNoite,
        body: MediaQuery.withNoTextScaling(
          child: LayoutBuilder(builder: (context, z) {
            final u = escalaArte(z.maxWidth), itens = ((_d?['itens'] as List?) ?? const []).whereType<Map>().toList(), r = (_d?['resumo'] as Map?) ?? const {};
            return Column(children: [
              Container(
                decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF193876), Color(0xFF214A8B)])),
                padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
                child: Center(
                  child: SizedBox(
                    width: 1449 * u,
                    height: 220 * u,
                    child: Stack(children: [
                      Positioned(left: 65 * u, top: 42 * u, child: VoltarOuro(u: u, tam: 136)),
                      Positioned(
                        left: 230 * u,
                        right: 60 * u,
                        top: 0,
                        bottom: 0,
                        child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Semantics(header: true, child: Text('Histórico de batalhas', style: rubik(84 * u, p: FontWeight.w700, cor: ouroLetra))))),
                      ),
                    ]),
                  ),
                ),
              ),
              LinhaLuz(u: u, alt: 16),
              Expanded(
                child: _d == null
                    ? (_caiu ? SemConexao(aoTentar: _carregar, motivo: _motivo) : const Center(child: CircularProgressIndicator(color: ouroLetra)))
                    : itens.isEmpty
                        ? Center(child: Padding(padding: EdgeInsets.all(90 * u), child: Text('Nenhuma batalha ainda.\nJogue uma e ela aparece aqui.', textAlign: TextAlign.center, style: rubik(56 * u, cor: cinzaLetra))))
                        : ListView.builder(
                            padding: EdgeInsets.only(top: 40 * u, bottom: 40 * u + MediaQuery.paddingOf(context).bottom),
                            itemCount: itens.length + 1,
                            itemBuilder: (_, i) => Center(
                              child: Padding(
                                padding: EdgeInsets.only(bottom: 40 * u),
                                child: SizedBox(width: 1336 * u, child: i == 0 ? _resumo(r, u) : Entrada(ordem: i.clamp(0, 4), child: _cartao(itens[i - 1], u))),
                              ),
                            ),
                          ),
              ),
            ]);
          }),
        ),
      );

  Widget _resumo(Map r, double u) => Row(children: [
        for (final (i, (k, um, mais, cor)) in const [('vitoria', 'vitória', 'vitórias', _verde), ('empate', 'empate', 'empates', Colors.white), ('derrota', 'derrota', 'derrotas', _vermelho)].indexed) ...[
          if (i > 0) SizedBox(width: 30 * u),
          Expanded(
            child: PainelOuro(
              u: u,
              alt: 170 * u,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('${r[k] ?? 0}', key: Key('bat_$k'), style: rubik(74 * u, p: FontWeight.w700, cor: cor)),
                    Text(r[k] == 1 ? um : mais, style: rubik(42 * u, cor: cinzaLetra)),
                  ]),
                ),
              ),
            ),
          ),
        ],
      ]);

  Widget _cartao(Map h, double u) {
    final res = '${h['resultado']}', eu = h['eu'] as Map?, adv = h['adv'] as Map?, tr = (h['trofeus'] as num?)?.toInt();
    final (nome, cor) = switch (res) { 'vitoria' => ('VITÓRIA', _verde), 'empate' => ('EMPATE', Colors.white), _ => ('DERROTA', _vermelho) };
    final esperando = _abrindo == '${h['id']}', ativo = '${h['ativo'] ?? ''}', quando = haQuanto(h, DateTime.now());
    return PainelOuro(
      key: Key('bat_${h['id']}'),
      u: u,
      child: Padding(
        padding: EdgeInsets.all(14 * u),
        child: Column(children: [
          // faixa do resultado
          Container(
            height: 104 * u,
            padding: EdgeInsets.symmetric(horizontal: 34 * u),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(28 * u), color: cor.withValues(alpha: .16)),
            child: Row(children: [
              Text(nome, style: rubik(62 * u, p: FontWeight.w700, cor: cor)),
              if (tr != null) ...[
                SizedBox(width: 34 * u),
                Text('${tr > 0 ? '+' : (tr < 0 ? '−' : '')}${tr.abs()}', style: rubik(56 * u, p: FontWeight.w600)),
                SizedBox(width: 10 * u),
                Image.asset('assets/ranking/icone_trofeu.webp', width: 54 * u, height: 54 * u),
              ],
              SizedBox(width: 24 * u),
              Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: Text([if (ativo.isNotEmpty) ativo, if (quando.isNotEmpty) quando].join(' · '), style: rubik(44 * u, cor: cinzaLetra)))),
            ]),
          ),
          if (eu != null && adv != null)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 30 * u),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: _lado('Você', _d?['avatar_img'], eu, _azul, u)),
                Padding(padding: EdgeInsets.only(top: 34 * u), child: Image.asset('assets/replay/xis.webp', width: 84 * u, filterQuality: FilterQuality.medium)),
                Expanded(child: _lado('${adv['nome'] ?? 'Adversário'}', adv['avatar_img'], adv, _laranja, u)),
              ]),
            )
          else
            SizedBox(height: 30 * u),
          SizedBox(
            height: 128 * u,
            child: esperando
                ? Center(child: SizedBox.square(dimension: 70 * u, child: const CircularProgressIndicator(color: ouroLetra)))
                : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    BotaoOuro('COMPARTILHAR', key: Key('bat_video_${h['id']}'), u: u, larg: 600, alt: 118, tam: 50, azul: true, aoTocar: () => _replay(h, video: true)),
                    SizedBox(width: 40 * u),
                    BotaoOuro('ASSISTIR', key: Key('bat_replay_${h['id']}'), u: u, larg: 600, alt: 118, tam: 50, aoTocar: () => _replay(h, video: false)),
                  ]),
          ),
          SizedBox(height: 14 * u),
        ]),
      ),
    );
  }

  /// Um dos lados: rosto, nome, placar e os setups que levou para a partida.
  Widget _lado(String nome, Object? avatar, Map l, Color cor, double u) {
    final v = (l['placar'] as num?)?.toDouble() ?? 0, st = ((l['setups'] as List?) ?? const []).whereType<Map>().take(3).toList();
    return Column(children: [
      Container(
        width: 156 * u,
        height: 156 * u,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: cor, width: 8 * u), color: Color.lerp(cor, const Color(0xFF112D6C), .62)),
        child: ClipOval(child: imagemAvatar(avatar)),
      ),
      SizedBox(height: 14 * u),
      SizedBox(height: 62 * u, child: FittedBox(fit: BoxFit.scaleDown, child: Text(nome, maxLines: 1, style: rubik(50 * u, p: FontWeight.w600)))),
      SizedBox(height: 72 * u, child: FittedBox(fit: BoxFit.scaleDown, child: Text([ResultadoPartida.moeda(v), if (l['pct'] is num) ResultadoPartida.porCento(l['pct'] as num)].join('  '), style: rubik(58 * u, p: FontWeight.w700, cor: v > 0 ? _verde : (v < 0 ? _vermelho : Colors.white))))),
      if (st.isNotEmpty) ...[
        SizedBox(height: 18 * u),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final (i, s) in st.indexed) ...[
            if (i > 0) SizedBox(width: 12 * u),
            Semantics(
              label: '${s['nome']}',
              child: Column(children: [
                MonitorSetup(s: s.cast<String, dynamic>(), larg: 178 * u),
                Text('Nv.${s['nivel']}', style: rubik(36 * u, p: FontWeight.w600, cor: ouroLetra)),
              ]),
            ),
          ],
        ]),
      ],
    ]);
  }
}
