import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'api.dart';
import 'cla/cla_pecas.dart' show RecadoCla;
import 'navegacao.dart' show saldoMudou;
import 'pecas_ouro.dart';
import 'perfil_pecas.dart' show rubik;
import 'revelacao.dart' show Premio, revelarPremios;
import 'som.dart';

/// Conquistas das batalhas: a vitrine (até 3 medalhas que todos veem), as missões do dia (pontos extras do Ticker Pass) e as
/// medalhas em bronze, prata e ouro com prêmio. Quem conta e paga é o servidor.
Future<void> abrirConquistasBatalha(BuildContext context, Api api) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ConquistasBatalhaTela(api: api)));

/// Medalha -> desenho da estrela (um arquivo por metal).
const _desenho = {'vitorias': 'trofeu', 'partidas': 'espadas', 'sequencia': 'chama', 'liga': 'escudo', 'dias': 'calendario'};
const _iconeMissao = {'jogar3': 'espadas', 'vencer2': 'escudo', 'seq2': 'fogo'};
const _nomeNivel = {'bronze': 'Bronze', 'prata': 'Prata', 'ouro': 'Ouro'};
const _luzNivel = {'bronze': Color(0xFFD9713C), 'prata': Color(0xFF9FC4E8), 'ouro': Color(0xFFF2B53C)};

String rotuloPremio(Map p) => switch (p['tipo']) {
      'ts' => 'T\$ ${p['valor']}',
      'fragmentos' => '🃏 ${p['valor']}',
      _ => '🎁',
    };

/// A medalha em estrela. Sem [nivel] ela aparece escura, com o cadeado.
class MedalhaEstrela extends StatelessWidget {
  const MedalhaEstrela(this.id, this.nivel, {super.key, required this.tam});
  final Object? id;
  final String? nivel;
  final double tam;
  @override
  Widget build(BuildContext context) {
    final img = Image.asset('assets/conquistas/${_desenho[id] ?? 'trofeu'}_${nivel ?? 'prata'}.webp', width: tam, height: tam, fit: BoxFit.contain, filterQuality: FilterQuality.medium);
    if (nivel != null) return img;
    return Stack(alignment: Alignment.center, children: [
      ColorFiltered(
          colorFilter: const ColorFilter.matrix([.11, .21, .04, 0, 11, .12, .23, .04, 0, 15, .13, .25, .05, 0, 22, 0, 0, 0, 1, 0]), child: img),
      Image.asset('assets/conquistas/cadeado.webp', height: tam * .43, filterQuality: FilterQuality.medium),
    ]);
  }
}

class ConquistasBatalhaTela extends StatefulWidget {
  const ConquistasBatalhaTela({super.key, required this.api, this.aprender});
  final Api api;

  /// Medalhas do Aprender ({ok, total, medalhas}), que o Meu Perfil manda para mostrar tudo no mesmo lugar.
  final Map? aprender;

  @override
  State<ConquistasBatalhaTela> createState() => _ConquistasBatalhaTelaState();
}

class _ConquistasBatalhaTelaState extends State<ConquistasBatalhaTela> {
  Map<String, dynamic>? _d;
  String? _erro;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    _ler();
  }

  Future<void> _ler() async {
    try {
      final r = await widget.api.get('/batalha/conquistas');
      if (mounted) setState(() => (_d = r, _erro = null));
    } catch (e) {
      if (mounted) setState(() => _erro = '$e');
    }
  }

  void _aviso(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _pedir(String rota, Map<String, dynamic> corpo, String Function(Map) texto) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    try {
      final r = await widget.api.post(rota, corpo);
      if (mounted) {
        setState(() => _d = (r['conquistas'] as Map?)?.cast<String, dynamic>() ?? _d);
        saldoMudou.value++;
        final ganhos = Premio.da(r);
        if (ganhos.isEmpty) Som.tocar('moeda');
        await revelarPremios(context, ganhos, api: widget.api);
        if (mounted) _aviso(texto(r));
      }
    } catch (e) {
      if (mounted) _aviso('$e');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  void _pegarMissao(Map m) => _pedir('/batalha/missoes/resgatar', {'id': m['id']}, (r) => '+${r['pts']} pontos no Ticker Pass!');

  void _pegarNivel(Map m, Map n) => _pedir('/batalha/conquistas/resgatar', {'id': m['id'], 'nivel': n['nivel']},
      (r) => 'Medalha ${_nomeNivel[n['nivel']]}! ${rotuloPremio(r)}${r['nome'] != null ? ' de ${r['nome']}' : ''}');

  List<Map> get _medalhas => ((_d?['medalhas'] as List?) ?? const []).whereType<Map>().toList();
  List<String> get _naVitrine => ((_d?['vitrine'] as List?) ?? const []).map((e) => '$e').toList();

  Future<void> _trocarVitrine(String id) async {
    final atual = _naVitrine;
    final novo = atual.contains(id) ? (atual..remove(id)) : [...atual, id];
    if (novo.length > 3) {
      _aviso('A vitrine mostra até 3 medalhas. Tire uma antes.');
      return;
    }
    try {
      final r = await widget.api.post('/batalha/vitrine', {'ids': novo});
      if (mounted) setState(() => _d = {...?_d, 'vitrine': r['vitrine']});
    } catch (e) {
      if (mounted) _aviso('$e');
    }
  }

  /// O "+" da vitrine: escolher uma medalha já ganha.
  Future<void> _escolher() async {
    final livres = _medalhas.where((m) => _alcancado(m) > 0 && !_naVitrine.contains('${m['id']}')).toList();
    if (livres.isEmpty) {
      _aviso(_naVitrine.isEmpty ? 'Ganhe a primeira medalha para colocar aqui.' : 'Todas as suas medalhas já estão na vitrine.');
      return;
    }
    final id = await _janela<String>((c, u) => [
          _titulo('ESCOLHA UMA MEDALHA', u),
          SizedBox(height: 40 * u),
          Wrap(alignment: WrapAlignment.center, spacing: 40 * u, runSpacing: 34 * u, children: [
            for (final m in livres)
              GestureDetector(
                key: Key('escolher_${m['id']}'),
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.pop(c, '${m['id']}'),
                child: SizedBox(
                  width: 290 * u,
                  child: Column(children: [MedalhaEstrela(m['id'], _nivel(m), tam: 220 * u), SizedBox(height: 10 * u), Text('${m['nome']}', style: rubik(44 * u, p: FontWeight.w500))]),
                ),
              ),
          ]),
        ]);
    if (id != null) await _trocarVitrine(id);
  }

  /// Tocar numa medalha: os 3 níveis, os prêmios e a vitrine.
  Future<void> _abrirMedalha(Map m) async {
    final ganha = _alcancado(m) > 0, naVitrine = _naVitrine.contains('${m['id']}');
    final ir = await _janela<bool>((c, u) => [
          MedalhaEstrela(m['id'], ganha ? _nivel(m) : null, tam: 300 * u),
          SizedBox(height: 14 * u),
          Text('${m['nome']}', style: rubik(62 * u, p: FontWeight.w600)),
          SizedBox(height: 30 * u),
          for (final n in _niveis(m))
            Padding(
              padding: EdgeInsets.symmetric(vertical: 16 * u),
              child: Row(children: [
                _Bola('${n['nivel']}', acesa: n['ok'] == true, u: u),
                SizedBox(width: 28 * u),
                Expanded(child: Text('${n['desc']}', style: rubik(43 * u, cor: n['ok'] == true ? Colors.white : cinzaLetra))),
                SizedBox(width: 20 * u),
                Text(n['pego'] == true ? 'Recebido' : rotuloPremio((n['premio'] as Map?) ?? const {}), style: rubik(43 * u, p: FontWeight.w500, cor: n['pego'] == true ? const Color(0xFF52C9A4) : ouroLetra)),
              ]),
            ),
          SizedBox(height: 40 * u),
          if (ganha)
            BotaoOuro(naVitrine ? 'TIRAR DA VITRINE' : 'COLOCAR NA VITRINE', key: Key('vitrine_${m['id']}'), u: u, larg: 720, alt: 116, tam: 46, azul: naVitrine, aoTocar: () => Navigator.pop(c, true))
          else
            Text('Ganhe o bronze para colocar na vitrine.', textAlign: TextAlign.center, style: rubik(41 * u, cor: cinzaLetra)),
        ]);
    if (ir == true) await _trocarVitrine('${m['id']}');
  }

  Future<T?> _janela<T>(List<Widget> Function(BuildContext, double) corpo) => showDialog<T>(
        context: context,
        barrierColor: const Color(0xCC060C18),
        builder: (c) => MediaQuery.withNoTextScaling(
          child: LayoutBuilder(builder: (c, z) {
            final u = escalaArte(z.maxWidth);
            return Center(
              child: SizedBox(
                width: 1240 * u,
                child: Material(
                  type: MaterialType.transparency,
                  child: PainelOuro(
                    u: u,
                    fio: true,
                    child: SingleChildScrollView(padding: EdgeInsets.fromLTRB(64 * u, 58 * u, 64 * u, 62 * u), child: Column(mainAxisSize: MainAxisSize.min, children: corpo(c, u))),
                  ),
                ),
              ),
            );
          }),
        ),
      );

  // ------------------------------------------------------------------ dados

  static List<Map> _niveis(Map m) => ((m['niveis'] as List?) ?? const []).whereType<Map>().toList();
  static int _alcancado(Map m) => ((m['alcancado'] as num?) ?? 0).toInt();
  static String _nivel(Map m) => '${_niveis(m)[_alcancado(m) - 1]['nivel']}';

  // ------------------------------------------------------------------ tela

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: fundoNoite,
        body: MediaQuery.withNoTextScaling(
          child: LayoutBuilder(builder: (context, z) {
            final u = escalaArte(z.maxWidth), d = _d;
            return DecoratedBox(
              decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, .16, .5, 1], colors: [Color(0xFF0C1829), Color(0xFF0D1A2C), Color(0xFF112439), Color(0xFF0C1829)])),
              child: CustomPaint(
                painter: _LuzFundo(),
                child: Column(children: [
                  _topo(u),
                  Expanded(
                    child: d == null
                        ? SingleChildScrollView(child: RecadoCla(u: u * 1.2, texto: _erro, aoTentar: _erro == null ? null : _ler))
                        : RefreshIndicator(
                            onRefresh: _ler,
                            child: ListView(
                              padding: EdgeInsets.symmetric(horizontal: math.max(0, (z.maxWidth - 1449 * u) / 2)) + EdgeInsets.fromLTRB(78 * u, 74 * u, 78 * u, 80 * u + MediaQuery.paddingOf(context).bottom),
                              children: _corpo(d, u),
                            ),
                          ),
                  ),
                ]),
              ),
            );
          }),
        ),
      );

  Widget _topo(double u) => DecoratedBox(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0C1D2F), Color(0xFF162C47)])),
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: 276 * u,
            child: Stack(children: [
              Positioned.fill(child: CustomPaint(painter: _PintorTopo(u))),
              Center(
                child: SizedBox(
                  width: 1449 * u,
                  child: Stack(children: [
                    Positioned(left: 78 * u, top: 56 * u, child: VoltarOuro(u: u, tam: 154)),
                    Positioned(left: 395 * u, top: 80 * u, child: Semantics(label: 'Conquistas', header: true, child: Image.asset('assets/conquistas/titulo.webp', width: 660 * u, filterQuality: FilterQuality.medium))),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      );

  Widget _titulo(String t, double u) => Text(t, style: rubik(57 * u, p: FontWeight.w600, cor: ouroLetra, sombra: [Shadow(color: const Color(0x99050B16), blurRadius: 5 * u, offset: Offset(0, 3 * u))]));

  List<Widget> _corpo(Map<String, dynamic> d, double u) {
    final missoes = ((d['missoes'] as List?) ?? const []).whereType<Map>().toList(), med = _medalhas, a = widget.aprender;
    final feitos = med.fold(0, (s, m) => s + _alcancado(m)), total = med.fold(0, (s, m) => s + _niveis(m).length);
    Widget cabeca(String t, [String? conta]) => SizedBox(
          height: 150 * u,
          child: Padding(
            padding: EdgeInsets.only(top: 60 * u, left: 1 * u),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [_titulo(t, u), const Spacer(), if (conta != null) Text(conta, style: rubik(50 * u, cor: cinzaLetra))]),
          ),
        );
    return [
      _vitrine(med, u),
      if (missoes.isNotEmpty) ...[
        cabeca('MISSÕES DO DIA'),
        PainelOuro(
          u: u,
          fio: true,
          child: Padding(
            padding: EdgeInsets.fromLTRB(50 * u, 7 * u, 50 * u, 5 * u),
            child: Column(children: [
              for (final (i, m) in missoes.indexed) ...[
                if (i > 0) Container(height: 3 * u, color: const Color(0xFF274564)),
                _missao(m, u),
              ],
            ]),
          ),
        ),
      ],
      cabeca('MEDALHAS', '$feitos de $total'),
      for (final (i, m) in med.indexed) ...[if (i > 0) SizedBox(height: 31 * u), _medalha(m, u)],
      if (a != null) ...[cabeca('DO APRENDER', '${a['ok'] ?? 0} de ${a['total'] ?? 0}'), _doAprender(a, u)],
    ];
  }

  Widget _vitrine(List<Map> med, double u) {
    final itens = [for (final id in _naVitrine) ...med.where((m) => '${m['id']}' == id && _alcancado(m) > 0)].take(3).toList();
    return PainelOuro(
      u: u,
      alt: 686 * u,
      borda: 8,
      raio: 46,
      luz: true,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: CustomPaint(painter: _PintorPrateleira(u))),
        Positioned(left: 57 * u, top: 47 * u, child: _titulo('SUA VITRINE', u)),
        Positioned(left: 57 * u, top: 116 * u, child: Text('As 3 medalhas que todos veem antes da batalha', style: rubik(47.5 * u, cor: const Color(0xFF96A9BB)))),
        for (var i = 0; i < 3; i++)
          if (i < itens.length)
            Positioned(left: (279 + 367.5 * i - 146) * u, top: 210 * u, child: _naPrateleira(itens[i], u))
          else
            Positioned(
              left: (279 + 367.5 * i - 137) * u,
              top: (438 - 137) * u,
              child: Semantics(
                button: true,
                label: 'Colocar medalha na vitrine',
                child: GestureDetector(key: Key('vitrine_mais_$i'), behavior: HitTestBehavior.opaque, onTap: _escolher, child: CustomPaint(size: Size.square(274 * u), painter: _PintorVaga(u))),
              ),
            ),
      ]),
    );
  }

  Widget _naPrateleira(Map m, double u) {
    final n = _nivel(m);
    return Semantics(
      button: true,
      label: '${m['nome']}, ${_nomeNivel[n]}',
      child: GestureDetector(
        key: Key('na_vitrine_${m['id']}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _abrirMedalha(m),
        child: SizedBox(
          width: 293 * u,
          height: 375 * u,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(
              left: 14 * u,
              top: 96 * u,
              child: Container(width: 264 * u, height: 264 * u, decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: _luzNivel[n]!.withValues(alpha: .5), blurRadius: 44 * u, spreadRadius: 6 * u)])),
            ),
            Positioned(left: 44 * u, top: 0, child: Image.asset('assets/conquistas/fita_$n.webp', width: 210 * u, filterQuality: FilterQuality.medium)),
            Positioned(left: 0, top: 83 * u, child: MedalhaEstrela(m['id'], n, tam: 292 * u)),
          ]),
        ),
      ),
    );
  }

  Widget _conta(num v, num meta, double u, {bool apagado = false}) => Text.rich(
        TextSpan(children: [TextSpan(text: '$v', style: rubik(39.5 * u, p: FontWeight.w600, cor: apagado ? cinzaLetra : Colors.white)), TextSpan(text: ' / $meta', style: rubik(39.5 * u, cor: cinzaLetra))]),
        maxLines: 1,
      );

  Widget _missao(Map m, double u) {
    final p = (m['progresso'] as num).toInt(), meta = (m['meta'] as num).toInt();
    final pego = m['pego'] == true, pronto = p >= meta && !pego;
    return SizedBox(
      key: Key('missao_${m['id']}'),
      height: 164 * u,
      child: Stack(children: [
        Positioned(left: 0, top: 30 * u, width: 94 * u, height: 104 * u, child: Center(child: Image.asset('assets/conquistas/ic_${_iconeMissao[m['id']] ?? 'escudo'}.webp', width: 106 * u, height: 104 * u, filterQuality: FilterQuality.medium))),
        Positioned(left: 126 * u, top: 30 * u, width: 820 * u, child: Text('${m['nome']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(48.5 * u, p: FontWeight.w500))),
        Positioned(left: 126 * u, top: 97 * u, child: BarraConquista(u: u, larg: 654, pct: meta == 0 ? 0 : p / meta)),
        Positioned(left: 805 * u, top: 91 * u, child: _conta(p, meta, u)),
        Positioned(
          right: 0,
          top: 0,
          bottom: 0,
          child: Center(
            child: pronto
                ? BotaoOuro('PEGAR', key: Key('missao_pegar_${m['id']}'), u: u, larg: 224, alt: 92, tam: 45, aoTocar: _ocupado ? null : () => _pegarMissao(m))
                : pego
                    ? Icon(Icons.check_circle_rounded, key: Key('missao_ok_${m['id']}'), size: 84 * u, color: const Color(0xFF52C9A4), semanticLabel: 'Recebida')
                    : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text('+${m['pts']} pts', style: rubik(48.5 * u, p: FontWeight.w500, cor: ouroLetra)),
                        Text('do Passe', style: rubik(41.5 * u, cor: const Color(0xFF4FC0A5))),
                      ]),
          ),
        ),
      ]),
    );
  }

  Widget _medalha(Map m, double u) {
    final alc = _alcancado(m), niveis = _niveis(m), apagada = alc == 0;
    final alvo = niveis[math.min(alc, niveis.length - 1)], pegar = niveis.where((n) => n['ok'] == true && n['pego'] != true).firstOrNull;
    final meta = (alvo['meta'] as num?) ?? 0, v = math.min((m['valor'] as num?) ?? 0, meta);
    return Semantics(
      button: true,
      child: GestureDetector(
        key: Key('medalha_${m['id']}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _abrirMedalha(m),
        child: PainelOuro(
          u: u,
          alt: 237 * u,
          fio: true,
          apagado: apagada,
          child: Stack(children: [
            Positioned(left: 44 * u, top: 31 * u, child: MedalhaEstrela(m['id'], apagada ? null : _nivel(m), tam: 175 * u)),
            Positioned.fill(
              child: Opacity(
                opacity: apagada ? .62 : 1,
                child: Stack(children: [
                  Positioned(left: 258 * u, top: 36 * u, child: Text('${m['nome']}', style: rubik(52 * u, p: FontWeight.w500))),
                  Positioned(left: 258 * u, top: 98 * u, width: 740 * u, child: Text('${alvo['desc']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(42 * u, cor: const Color(0xFF96A9BB)))),
                  Positioned(left: 258 * u, top: 163 * u, child: BarraConquista(u: u, larg: 500, pct: meta == 0 ? 0 : v / meta)),
                  Positioned(left: 784 * u, top: 157 * u, child: _conta(v, meta, u, apagado: apagada)),
                  Positioned(
                    right: 48 * u,
                    top: (pegar == null ? 92 : 38) * u,
                    child: Row(children: [for (final (i, n) in niveis.indexed) ...[if (i > 0) SizedBox(width: 20.5 * u), _Bola('${n['nivel']}', acesa: n['ok'] == true, u: u, cinza: apagada)]]),
                  ),
                ]),
              ),
            ),
            if (pegar != null)
              Positioned(right: 48 * u, top: 117 * u, child: BotaoOuro('PEGAR', key: Key('medalha_pegar_${m['id']}_${pegar['nivel']}'), u: u, larg: 224, alt: 90, tam: 45, aoTocar: _ocupado ? null : () => _pegarNivel(m, pegar))),
          ]),
        ),
      ),
    );
  }

  Widget _doAprender(Map a, double u) {
    final med = ((a['medalhas'] as List?) ?? const []).whereType<Map>().toList();
    return PainelOuro(
      u: u,
      fio: true,
      child: Padding(
        padding: EdgeInsets.all(48 * u),
        child: med.isEmpty
            ? Text('Conclua lições no Aprender para ganhar as primeiras.', style: rubik(43 * u, cor: const Color(0xFF96A9BB)))
            : Wrap(spacing: 24 * u, runSpacing: 24 * u, children: [
                for (final m in med)
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 30 * u, vertical: 16 * u),
                    decoration: BoxDecoration(color: const Color(0xFF0F2036), borderRadius: BorderRadius.circular(44 * u), border: Border.all(color: const Color(0xFF9C7D45), width: 3 * u)),
                    child: Text('${m['emblema'] ?? '🏅'} ${m['nome']}', style: rubik(43 * u, p: FontWeight.w500)),
                  ),
              ]),
      ),
    );
  }
}

/// A bolinha de cada nível: acesa quando já foi alcançado.
class _Bola extends StatelessWidget {
  const _Bola(this.nivel, {required this.acesa, required this.u, this.cinza = false});
  final String nivel;
  final bool acesa, cinza;
  final double u;
  @override
  Widget build(BuildContext context) {
    final cor = _luzNivel[nivel] ?? Colors.white;
    return Semantics(
      label: '${_nomeNivel[nivel]}: ${acesa ? 'conquistado' : 'falta'}',
      child: acesa
          ? Container(
              width: 52 * u,
              height: 52 * u,
              decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: cor.withValues(alpha: .42), blurRadius: 16 * u, spreadRadius: 1 * u)]),
              child: OverflowBox(maxWidth: 60 * u, maxHeight: 60 * u, child: Image.asset('assets/conquistas/bola_$nivel.webp', width: 60 * u, filterQuality: FilterQuality.medium)),
            )
          : Container(
              width: 52 * u,
              height: 52 * u,
              decoration: BoxDecoration(shape: BoxShape.circle, color: Color.lerp(const Color(0xFF13233A), cor, cinza ? .1 : .3), border: Border.all(color: Color.lerp(const Color(0xFF2A3B4E), cor, cinza ? .15 : .5)!, width: 5 * u)),
            ),
    );
  }
}

/// Barra de progresso azul -> verde; a moldura fica dourada até onde já encheu.
class BarraConquista extends StatelessWidget {
  const BarraConquista({super.key, required this.u, required this.larg, required this.pct});
  final double u, larg, pct;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: pct.clamp(0, 1).toDouble()),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => CustomPaint(size: Size(larg * u, 34 * u), painter: _PintorBarra(u, v)),
      );
}

class _PintorBarra extends CustomPainter {
  _PintorBarra(this.u, this.v);
  final double u, v;
  @override
  void paint(Canvas c, Size s) {
    final a = Offset.zero & s;
    RRect r(double d, [double? larg]) => RRect.fromRectAndRadius(Rect.fromLTRB(d * u, d * u, larg ?? s.width - d * u, s.height - d * u), Radius.circular(s.height / 2));
    c.drawRRect(r(0), Paint()..color = const Color(0xFF112237));
    final fio = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.6 * u;
    c.drawRRect(r(1.8), fio..color = const Color(0xFF2C4A6B));
    if (v <= 0) return;
    final fim = math.max(s.height, 7 * u + (s.width - 14 * u) * v);
    c.save();
    c.clipRect(Rect.fromLTRB(0, 0, v >= 1 ? s.width : fim - 4 * u, s.height));
    c.drawRRect(r(1.8), fio..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFC6B374), Color(0xFF9A8A5C)]).createShader(a));
    c.restore();
    final cheio = r(7, fim), area = cheio.outerRect;
    c.drawRRect(cheio, Paint()..shader = const LinearGradient(colors: [Color(0xFF1F7DAE), Color(0xFF239DA3), Color(0xFF3AC29F), Color(0xFF58E39C)], stops: [0, .42, .74, 1]).createShader(area));
    c.save();
    c.clipRRect(cheio);
    c.drawRect(Rect.fromLTRB(area.left, area.top, area.right, area.top + area.height * .45), Paint()..color = const Color(0x38FFFFFF));
    c.restore();
  }

  @override
  bool shouldRepaint(_PintorBarra o) => o.v != v || o.u != u;
}

/// Claridade azul no meio da tela, como na arte.
class _LuzFundo extends CustomPainter {
  @override
  void paint(Canvas c, Size s) => c.drawRect(Offset.zero & s, Paint()..shader = const RadialGradient(center: Alignment(0, -.12), radius: .8, colors: [Color(0x5C1F4A6C), Color(0x001F4A6C)]).createShader(Offset.zero & s));
  @override
  bool shouldRepaint(_LuzFundo o) => false;
}

/// A linha do topo com os dois degraus nas pontas.
class _PintorTopo extends CustomPainter {
  _PintorTopo(this.u);
  final double u;
  @override
  void paint(Canvas c, Size s) {
    final y = 260 * u, m = s.width / 2;
    final fio = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4 * u
      ..color = const Color(0xFF8B7A54);
    for (final l in const [-1.0, 1.0]) {
      c.drawPath(
          Path()
            ..moveTo(m + l * (m + 4), 249 * u)
            ..lineTo(m + l * 341 * u, 249 * u)
            ..lineTo(m + l * 327 * u, 262 * u),
          fio);
    }
    final a = Rect.fromLTWH(0, y, s.width, 15 * u);
    c.drawRect(a, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFB08E50), Color(0xFF8D6A3A), Color(0xFF6C5230)]).createShader(a));
    brilho(c, a.center, 340 * u, 15 * u, u);
  }

  @override
  bool shouldRepaint(_PintorTopo o) => o.u != u;
}

/// A prateleira de vidro. Medidas a partir do canto do cartão (78, 350) da arte.
class _PintorPrateleira extends CustomPainter {
  _PintorPrateleira(this.u);
  final double u;
  @override
  void paint(Canvas c, Size s) {
    Offset p(double x, double y) => Offset((x - 78) * u, (y - 350) * u);
    Path poli(List<Offset> l) => Path()..addPolygon(l, true);
    final tampo = poli([p(205, 886), p(1245, 886), p(1315, 951), p(135, 951)]), frente = Rect.fromPoints(p(135, 951), p(1315, 974));
    c.drawRect(Rect.fromPoints(p(200, 974), p(1250, 1024)), Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x59060F1E), Color(0x00060F1E)]).createShader(Rect.fromPoints(p(200, 974), p(1250, 1024))));
    final at = tampo.getBounds();
    c.drawPath(tampo, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xE62F5A72), Color(0xE63E7488)]).createShader(at));
    c.drawPath(tampo, Paint()..shader = const RadialGradient(center: Alignment(-.1, 1), radius: 1.1, colors: [Color(0x4DBFF2F5), Color(0x00BFF2F5)]).createShader(at));
    c.drawPath(tampo, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 * u
      ..color = const Color(0xFF5A93A8));
    for (final l in const [1.0, -1.0]) {
      double x(double d) => l > 0 ? 135 + d : 1315 - d;
      c.drawPath(poli([p(x(26), 951), p(x(68), 928), p(x(68), 951)]), Paint()..color = const Color(0x4DB5E4EE));
    }
    c.drawRect(frente, Paint()..shader = const LinearGradient(colors: [Color(0xFF3E7185), Color(0xFF356272), Color(0xFF6FB0BD), Color(0xFF356272), Color(0xFF3E7185)], stops: [0, .2, .48, .78, 1]).createShader(frente));
    c.drawRect(frente, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6 * u
      ..color = const Color(0xFF6FA5B8));
    final luz = Rect.fromCenter(center: p(690, 952), width: 900 * u, height: 7 * u);
    c.drawRect(luz, Paint()
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2 * u)
      ..shader = const LinearGradient(colors: [Color(0x00D8FBFA), Color(0xFFD8FBFA), Color(0x00D8FBFA)]).createShader(luz));
  }

  @override
  bool shouldRepaint(_PintorPrateleira o) => o.u != u;
}

/// O lugar vazio da vitrine: círculo tracejado com o "+".
class _PintorVaga extends CustomPainter {
  _PintorVaga(this.u);
  final double u;
  @override
  void paint(Canvas c, Size s) {
    final o = s.center(Offset.zero), r = s.width / 2 - 3 * u;
    c.drawCircle(o, r, Paint()..color = const Color(0x4D0C1B30));
    final ouro = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFDFC07A), Color(0xFFAE8A48)]).createShader(Offset.zero & s);
    final t = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.6 * u
      ..strokeCap = StrokeCap.round
      ..shader = ouro;
    const n = 24;
    for (var i = 0; i < n; i++) {
      c.drawArc(Rect.fromCircle(center: o, radius: r), 2 * math.pi / n * (i - .22) - math.pi / 2, 2 * math.pi / n * .44, false, t);
    }
    void mais(Paint p) {
      for (final (w, h) in const [(94.0, 17.0), (17.0, 94.0)]) {
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o, width: w * u, height: h * u), Radius.circular(8.5 * u)), p);
      }
    }

    mais(Paint()..color = const Color(0x80D99A35)..maskFilter = MaskFilter.blur(BlurStyle.normal, 14 * u));
    mais(Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF3DA91), Color(0xFFC9983F)]).createShader(Rect.fromCenter(center: o, width: 94 * u, height: 94 * u)));
  }

  @override
  bool shouldRepaint(_PintorVaga o) => o.u != u;
}

/// As medalhas da vitrine (até 3), em linha: para a tela de confronto.
class VitrineMedalhas extends StatelessWidget {
  const VitrineMedalhas({super.key, required this.itens, this.tamanho = 22});
  final List itens;
  final double tamanho;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (final v in itens.whereType<Map>())
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Semantics(label: '${v['nome']}, ${_nomeNivel[v['nivel']]}', child: MedalhaEstrela(v['id'], '${v['nivel']}', tam: tamanho * 1.5)),
          ),
      ]);
}
