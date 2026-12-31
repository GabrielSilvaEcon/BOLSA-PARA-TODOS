import 'dart:math' as math;

import 'package:flutter/material.dart' hide Semantics, Text;

import 'aviso.dart';
import 'idioma/pecas.dart';

import 'animacoes.dart' show Entrada, Respira, Salta;
import 'api.dart';
import 'cla/cla_pecas.dart' show RecadoCla;
import 'navegacao.dart' show saldoMudou;
import 'passe_tela.dart' show PasseTela;
import 'pecas_ouro.dart';
import 'perfil_pecas.dart' show TextoOuro, rubik;
import 'revelacao.dart' show Premio, revelarPremios;
import 'som.dart';
import 'toque.dart';

/// Uma tela com duas abas. MISSÕES: as três tarefas do dia, que rendem pontos do Ticker Pass e voltam à meia-noite de Brasília.
/// CONQUISTAS: a vitrine (até 3 medalhas que todos veem) e as medalhas em bronze, prata e ouro com prêmio.
/// Quem conta e paga é o servidor.
Future<void> abrirMissoes(BuildContext context, Api api) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ConquistasBatalhaTela(api: api, missoes: true)));

/// Quanto falta para as missões voltarem (meia-noite de Brasília).
String faltaParaVirarODia([DateTime? agora]) {
  final a = (agora ?? DateTime.now()).toUtc().subtract(const Duration(hours: 3)), m = 1440 - a.hour * 60 - a.minute;
  return m >= 60 ? '${m ~/ 60}h ${m % 60}min' : '${m}min';
}

/// Medalha -> desenho da estrela (um arquivo por metal).
const _desenho = {'vitorias': 'trofeu', 'partidas': 'espadas', 'sequencia': 'chama', 'liga': 'escudo', 'dias': 'calendario'};
const _iconeMissao = {'jogar3': 'espadas', 'vencer2': 'escudo', 'seq2': 'fogo'};
const _nomeNivel = {'bronze': 'Bronze', 'prata': 'Prata', 'ouro': 'Ouro'};
const _luzNivel = {'bronze': Color(0xFFD9713C), 'prata': Color(0xFF9FC4E8), 'ouro': Color(0xFFF7B22A)};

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
  const ConquistasBatalhaTela({super.key, required this.api, this.missoes = false});
  final Api api;

  /// Abre na aba MISSÕES (sem isso, na de CONQUISTAS).
  final bool missoes;

  @override
  State<ConquistasBatalhaTela> createState() => _ConquistasBatalhaTelaState();
}

class _ConquistasBatalhaTelaState extends State<ConquistasBatalhaTela> {
  Map<String, dynamic>? _d;
  String? _erro;
  bool _ocupado = false;
  late bool _missoes = widget.missoes;

  @override
  void initState() {
    super.initState();
    _d = widget.api.lembrar('/batalha/conquistas');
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

  void _aviso(String t, {TomAviso tom = TomAviso.recado}) => avisar(context, t, tom: tom);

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
        if (mounted) _aviso(texto(r), tom: TomAviso.bom);
      }
    } catch (e) {
      if (mounted) _aviso('$e', tom: TomAviso.erro);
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
      if (mounted) _aviso('$e', tom: TomAviso.erro);
    }
  }

  /// O "+" da vitrine: escolher uma medalha já ganha.
  Future<void> _escolher() async {
    final livres = _medalhas.where((m) => _alcancado(m) > 0 && !_naVitrine.contains('${m['id']}')).toList();
    if (livres.isEmpty) {
      _aviso(_naVitrine.isEmpty ? 'Ganhe a primeira medalha para colocar aqui.' : 'Todas as suas medalhas já estão na vitrine.');
      return;
    }
    final id = await janelaOuro<String>(context, (c, u) => [
          _titulo('ESCOLHA UMA MEDALHA', u),
          SizedBox(height: 40 * u),
          Wrap(alignment: WrapAlignment.center, spacing: 40 * u, runSpacing: 34 * u, children: [
            for (final m in livres)
              Toque(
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
    final ir = await janelaOuro<bool>(context, (c, u) => [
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
              decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, .16, .5, 1], colors: [Color(0xFF162F62), Color(0xFF173065), Color(0xFF1A3871), Color(0xFF162F62)])),
              child: CustomPaint(
                painter: _LuzFundo(),
                child: Column(children: [
                  _topo(u),
                  Padding(
                    padding: EdgeInsets.fromLTRB(78 * u, 40 * u, 78 * u, 0),
                    child: Center(
                      child: SizedBox(
                        width: 1293 * u,
                        child: AbasOuro(u: u, nomes: const ['MISSÕES', 'CONQUISTAS'], atual: _missoes ? 0 : 1, alt: 124, tam: 54, chave: 'mc_aba', aoTocar: (i) => setState(() => _missoes = i == 0)),
                      ),
                    ),
                  ),
                  Expanded(
                    child: d == null
                        ? SingleChildScrollView(child: RecadoCla(u: u * 1.2, texto: _erro, aoTentar: _erro == null ? null : _ler))
                        : RefreshIndicator(
                            onRefresh: _ler,
                            child: ListView(
                              key: ValueKey(_missoes),
                              padding: EdgeInsets.symmetric(horizontal: math.max(0, (z.maxWidth - 1449 * u) / 2)) + EdgeInsets.fromLTRB(78 * u, 44 * u, 78 * u, 80 * u + MediaQuery.paddingOf(context).bottom),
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
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF133168), Color(0xFF1E3E7D)])),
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
                    if (_missoes)
                      Positioned(left: 250 * u, right: 250 * u, top: 62 * u, height: 142 * u, child: Center(child: Semantics(header: true, child: TextoOuro('MISSÕES', tam: 112 * u))))
                    else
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
    final missoes = ((d['missoes'] as List?) ?? const []).whereType<Map>().toList(), med = _medalhas;
    final feitos = med.fold(0, (s, m) => s + _alcancado(m)), total = med.fold(0, (s, m) => s + _niveis(m).length);
    Widget cabeca(String t, [String? conta]) => SizedBox(
          height: 150 * u,
          child: Padding(
            padding: EdgeInsets.only(top: 60 * u, left: 1 * u),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [_titulo(t, u), const Spacer(), if (conta != null) Text(conta, style: rubik(50 * u, cor: cinzaLetra))]),
          ),
        );
    if (_missoes) return _corpoMissoes(missoes, u);
    return [
      _vitrine(med, u),
      cabeca('MEDALHAS', '$feitos de $total'),
      for (final (i, m) in med.indexed) ...[if (i > 0) SizedBox(height: 31 * u), Entrada(ordem: i < 4 ? i : 0, child: _medalha(m, u))],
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
        Positioned(left: 57 * u, top: 116 * u, child: Text('As 3 medalhas que todos veem antes da batalha', style: rubik(47.5 * u, cor: const Color(0xFFA8BACB)))),
        for (var i = 0; i < 3; i++)
          if (i < itens.length)
            Positioned(left: (279 + 367.5 * i - 146) * u, top: 210 * u, child: Salta(atraso: 200 + 180 * i, child: _naPrateleira(itens[i], u)))
          else
            Positioned(
              left: (279 + 367.5 * i - 137) * u,
              top: (438 - 137) * u,
              child: Semantics(
                button: true,
                label: 'Colocar medalha na vitrine',
                child: Toque(key: Key('vitrine_mais_$i'), behavior: HitTestBehavior.opaque, onTap: _escolher, child: CustomPaint(size: Size.square(274 * u), painter: _PintorVaga(u))),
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
      child: Toque(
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

  /// O resumo do dia, um cartão por missão e o caminho para o Ticker Pass, que é para onde vão os pontos.
  List<Widget> _corpoMissoes(List<Map> missoes, double u) {
    final feitas = missoes.where((m) => (m['progresso'] as num) >= (m['meta'] as num)).length;
    return [
      PainelOuro(
        u: u,
        borda: 8,
        raio: 46,
        luz: true,
        child: Padding(
          padding: EdgeInsets.fromLTRB(57 * u, 44 * u, 57 * u, 54 * u),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [_titulo('MISSÕES DO DIA', u), const Spacer(), Text('$feitas de ${missoes.length}', key: const Key('missoes_feitas'), style: rubik(57 * u, p: FontWeight.w600))]),
            SizedBox(height: 26 * u),
            BarraConquista(u: u, larg: 1179, pct: missoes.isEmpty ? 0 : feitas / missoes.length),
            SizedBox(height: 28 * u),
            Row(children: [
              Icon(Icons.schedule_rounded, size: 52 * u, color: const Color(0xFFA8BACB)),
              SizedBox(width: 16 * u),
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text('Novas missões em ${faltaParaVirarODia()}', style: rubik(46 * u, cor: const Color(0xFFA8BACB))))),
            ]),
          ]),
        ),
      ),
      for (final (i, m) in missoes.indexed) Padding(padding: EdgeInsets.only(top: (i == 0 ? 60 : 36) * u), child: Entrada(ordem: i, child: _missao(m, u))),
      SizedBox(height: 70 * u),
      Text('As missões rendem pontos do Ticker Pass, que liberam prêmios.', textAlign: TextAlign.center, style: rubik(46 * u, cor: const Color(0xFFA8BACB))),
      SizedBox(height: 36 * u),
      Center(
        child: BotaoOuro('VER TICKER PASS', key: const Key('missoes_passe'), u: u, larg: 720, alt: 124, tam: 48, azul: true, aoTocar: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PasseTela(api: widget.api)))),
      ),
    ];
  }

  Widget _missao(Map m, double u) {
    final p = math.min((m['progresso'] as num).toInt(), (m['meta'] as num).toInt()), meta = (m['meta'] as num).toInt();
    final pego = m['pego'] == true, pronto = p >= meta && !pego;
    return PainelOuro(
      key: Key('missao_${m['id']}'),
      u: u,
      alt: 262 * u,
      fio: true,
      luz: pronto,
      child: Stack(children: [
        Positioned(left: 44 * u, top: 46 * u, width: 170 * u, height: 170 * u, child: Image.asset('assets/conquistas/ic_${_iconeMissao[m['id']] ?? 'escudo'}.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
        Positioned(left: 256 * u, top: 44 * u, width: 700 * u, child: Text('${m['nome']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(56 * u, p: FontWeight.w500))),
        Positioned(left: 256 * u, top: 122 * u, child: Text('+${m['pts']} pts do Passe', style: rubik(46 * u, p: FontWeight.w500, cor: ouroLetra))),
        Positioned(left: 256 * u, top: 193 * u, child: BarraConquista(u: u, larg: 560, pct: meta == 0 ? 0 : p / meta)),
        Positioned(left: 842 * u, top: 187 * u, child: _conta(p, meta, u)),
        Positioned(
          right: 48 * u,
          top: 0,
          bottom: 0,
          child: Center(
            child: pronto
                ? Respira(child: BotaoOuro('PEGAR', key: Key('missao_pegar_${m['id']}'), u: u, larg: 250, alt: 108, tam: 50, aoTocar: _ocupado ? null : () => _pegarMissao(m)))
                : pego
                    ? Icon(Icons.check_circle_rounded, key: Key('missao_ok_${m['id']}'), size: 110 * u, color: const Color(0xFF52C9A4), semanticLabel: 'Recebida')
                    : null,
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
      child: Toque(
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
                  Positioned(left: 258 * u, top: 98 * u, width: 740 * u, child: Text('${alvo['desc']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(42 * u, cor: const Color(0xFFA8BACB)))),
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
              Positioned(right: 48 * u, top: 117 * u, child: Respira(child: BotaoOuro('PEGAR', key: Key('medalha_pegar_${m['id']}_${pegar['nivel']}'), u: u, larg: 224, alt: 90, tam: 45, aoTocar: _ocupado ? null : () => _pegarNivel(m, pegar)))),
          ]),
        ),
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
              decoration: BoxDecoration(shape: BoxShape.circle, color: Color.lerp(const Color(0xFF1E3972), cor, cinza ? .1 : .3), border: Border.all(color: Color.lerp(const Color(0xFF405782), cor, cinza ? .15 : .5)!, width: 5 * u)),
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
    c.drawRRect(r(0), Paint()..color = const Color(0xFF1B376F));
    final fio = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.6 * u;
    c.drawRRect(r(1.8), fio..color = const Color(0xFF345594));
    if (v <= 0) return;
    final fim = math.max(s.height, 7 * u + (s.width - 14 * u) * v);
    c.save();
    c.clipRect(Rect.fromLTRB(0, 0, v >= 1 ? s.width : fim - 4 * u, s.height));
    c.drawRRect(r(1.8), fio..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFD2B863), Color(0xFFAC9656)]).createShader(a));
    c.restore();
    final cheio = r(7, fim), area = cheio.outerRect;
    c.drawRRect(cheio, Paint()..shader = const LinearGradient(colors: [Color(0xFF1C70AE), Color(0xFF2089A5), Color(0xFF3AC29F), Color(0xFF58E39C)], stops: [0, .42, .74, 1]).createShader(area));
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
  void paint(Canvas c, Size s) => c.drawRect(Offset.zero & s, Paint()..shader = const RadialGradient(center: Alignment(0, -.12), radius: .8, colors: [Color(0x5C204C95), Color(0x00204C95)]).createShader(Offset.zero & s));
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
      ..color = const Color(0xFF9C8552);
    for (final l in const [-1.0, 1.0]) {
      c.drawPath(
          Path()
            ..moveTo(m + l * (m + 4), 249 * u)
            ..lineTo(m + l * 341 * u, 249 * u)
            ..lineTo(m + l * 327 * u, 262 * u),
          fio);
    }
    final a = Rect.fromLTWH(0, y, s.width, 15 * u);
    c.drawRect(a, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFCC9A3F), Color(0xFFAF7B34), Color(0xFF7B5B32)]).createShader(a));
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
    c.drawPath(tampo, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xE6365E98), Color(0xE6416CA0)]).createShader(at));
    c.drawPath(tampo, Paint()..shader = const RadialGradient(center: Alignment(-.1, 1), radius: 1.1, colors: [Color(0x4DBFF2F5), Color(0x00BFF2F5)]).createShader(at));
    c.drawPath(tampo, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 * u
      ..color = const Color(0xFF71A9BF));
    for (final l in const [1.0, -1.0]) {
      double x(double d) => l > 0 ? 135 + d : 1315 - d;
      c.drawPath(poli([p(x(26), 951), p(x(68), 928), p(x(68), 951)]), Paint()..color = const Color(0x4DB5E4EE));
    }
    c.drawRect(frente, Paint()..shader = const LinearGradient(colors: [Color(0xFF426B9F), Color(0xFF3E6698), Color(0xFF83C0CC), Color(0xFF3E6698), Color(0xFF426B9F)], stops: [0, .2, .48, .78, 1]).createShader(frente));
    c.drawRect(frente, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6 * u
      ..color = const Color(0xFF84B7C9));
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
    final ouro = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFE9BE5C), Color(0xFFCA9739)]).createShader(Offset.zero & s);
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

    mais(Paint()..color = const Color(0x80E69D26)..maskFilter = MaskFilter.blur(BlurStyle.normal, 14 * u));
    mais(Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF5D67A), Color(0xFFDC9E2F)]).createShader(Rect.fromCenter(center: o, width: 94 * u, height: 94 * u)));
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
