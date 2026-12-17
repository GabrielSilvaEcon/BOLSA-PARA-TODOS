import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../partida.dart';
import 'cla_api.dart';
import 'cla_arte.dart';
import 'cla_chat_controle.dart' show Polling;
import 'cla_inicio.dart' show BrasaoClan;
import 'cla_tema.dart';
import 'guerra_neon.dart';
import 'guerra_pregao.dart';

String _nomeCla(Map<String, dynamic> g, String id) => ((g['clas'] as Map?)?[id] as Map?)?['nome'] as String? ?? 'Clã';

/// Hub da guerra: mostra a tela certa para o ESTADO que o servidor informa (nada de calendário no app).
class ClaGuerraHub extends StatefulWidget {
  const ClaGuerraHub({super.key, required this.api, required this.cla, required this.clanId, required this.cargo, required this.eu});
  final Api api;
  final ClaApi cla;
  final String clanId;
  final String cargo;
  final String eu;
  @override
  State<ClaGuerraHub> createState() => _ClaGuerraHubState();
}

class _ClaGuerraHubState extends State<ClaGuerraHub> {
  Map<String, dynamic>? _g;
  bool _carregando = true;
  String? _erro;
  late final Polling _poll;

  @override
  void initState() {
    super.initState();
    _carregar();
    // Atualização periódica SÓ com a tela à frente e o app em primeiro plano (a mesma regra do chat). Segundo plano, outra tela por cima ou app fechado: nenhuma consulta.
    _poll = Polling(consultar: _atualizar, visivel: () => mounted && (ModalRoute.of(context)?.isCurrent ?? false), inicial: const Duration(seconds: 30))..iniciar();
  }

  @override
  void dispose() {
    _poll.parar();
    super.dispose();
  }

  Future<Duration?> _atualizar() async {
    await _carregar(silencioso: true);
    return _intervalo();
  }

  /// Ritmo conforme a fase: partidas rolando (sábado, domingo, apuração) a cada 30 s; escalação/desafio a cada 2 min; sem guerra a cada 5 min.
  Duration _intervalo() {
    final e = _g?['estado'];
    if (e == null) return const Duration(minutes: 5);
    return (e == 'sabado' || e == 'domingo' || e == 'apurando') ? const Duration(seconds: 30) : const Duration(minutes: 2);
  }

  Future<void> _carregar({bool silencioso = false}) async {
    try {
      final r = await widget.cla.guerraAtual(widget.clanId);
      if (mounted) setState(() {
        _g = r['guerra'] as Map<String, dynamic>?;
        _carregando = false;
        _erro = null;
      });
      _talvezSino();
    } catch (e) {
      if (mounted && !silencioso) setState(() {
        _carregando = false;
        _erro = e.toString();
      });
    }
  }

  Future<void> _abrir(Widget t) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => t));
    if (mounted) _carregar();
  }

  /// Toca o sino do pregão na primeira vez que a pessoa abre a guerra em cada dia (Dia 1 no sábado, Dia 2 no domingo).
  void _talvezSino() {
    final g = _g;
    final estado = g?['estado'];
    if (g == null || (estado != 'sabado' && estado != 'domingo') || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
    final meu = g['meu_cla'] as String, adv = meu == g['a'] ? g['b'] as String : g['a'] as String;
    num pts(String id) => (((g['placar'] as Map?)?[id] as Map?)?['total'] as num?) ?? 0;
    sinoSeNovo(context, guerraId: g['id'] as String, dia: estado as String, meu: _sigla(g, meu), adv: _sigla(g, adv), placarMeu: pts(meu), placarAdv: pts(adv));
  }

  String _sigla(Map<String, dynamic> g, String id) => ((g['clas'] as Map?)?[id] as Map?)?['sigla'] as String? ?? _nomeCla(g, id);

  Widget _grafico(Map<String, dynamic> g, String meu, String adv) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: GraficoGuerra(serie: (g['serie'] as Map?) ?? const {}, meu: meu, adv: adv, siglaMeu: _sigla(g, meu), siglaAdv: _sigla(g, adv), inicio: g['inicio'] as String?),
      );

  bool get _lider => widget.cargo == 'lider';
  bool get _gerencia => widget.cargo == 'lider' || widget.cargo == 'oficial';

  @override
  Widget build(BuildContext context) {
    final g = _g;
    return GuerraTela(
      titulo: 'Guerra de clãs',
      child: ClaEstado(
        carregando: _carregando,
        erro: _erro,
        aoTentar: () {
          setState(() {
            _carregando = true;
            _erro = null;
          });
          _carregar();
        },
        child: RefreshIndicator(
          onRefresh: _carregar,
          child: ListView(padding: const EdgeInsets.all(14), children: [
            if (g == null) ...[..._semGuerra(), const SizedBox(height: 10), ..._mais()] else ..._comGuerra(g),
          ]),
        ),
      ),
    );
  }

  List<Widget> _mais() => [
        GuerraBotao('Histórico de guerras', icone: Icons.history_rounded, cor: GCor.roxo, aoPressionar: () => _abrir(ClaGuerraHistorico(api: widget.api, cla: widget.cla, clanId: widget.clanId))),
        const SizedBox(height: 10),
        GuerraBotao('Ranking e temporada', icone: Icons.emoji_events_rounded, aoPressionar: () => _abrir(ClaRanking(api: widget.api, cla: widget.cla, meuClan: widget.clanId))),
        const SizedBox(height: 10),
      ];

  String? _brasao(Map<String, dynamic> g, String id) => ((g['clas'] as Map?)?[id] as Map?)?['brasao'] as String?;

  String _faltam(String? iso) {
    final d = DateTime.tryParse(iso ?? '');
    if (d == null) return '—';
    final r = d.difference(DateTime.now());
    if (r.isNegative) return '0h 00m';
    if (r.inDays >= 1) return '${r.inDays}d ${r.inHours % 24}h';
    return '${r.inHours}h ${(r.inMinutes % 60).toString().padLeft(2, '0')}m';
  }

  Widget _cabecalho(Map<String, dynamic> g, String meu, String adv) {
    final estado = g['estado'] as String;
    final placar = g['placar'] as Map?;
    final (rotTempo, alvo) = switch (estado) { 'desafio' || 'escalacao' => ('Começa em:', g['inicio'] as String?), 'sabado' => ('Próximo dia em:', g['fim'] as String?), 'domingo' => ('Termina em:', g['fim'] as String?), _ => ('', null) };
    final rotEstado = switch (estado) { 'desafio' => 'Desafio', 'escalacao' => 'Escalação', 'sabado' => 'Em andamento - Dia 1', 'domingo' => 'Em andamento - Dia 2', 'apurando' => 'Apurando resultado', 'anulada' => 'Anulada', _ => 'Finalizada' };
    Widget nome(String id, Color c) => Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: gNeon(borda: c, cores: [Color.lerp(c, Colors.black, .55)!, Color.lerp(c, Colors.black, .8)!]),
          child: Text(_nomeCla(g, id), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
        );
    return Column(children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Column(children: [GuerraEstandarte(cor: const Color(0xFF1F5BFF), brasao: _brasao(g, meu)), nome(meu, GCor.azul)])),
        const Padding(padding: EdgeInsets.only(top: 40), child: GuerraVs(tamanho: 40)),
        Expanded(child: Column(children: [GuerraEstandarte(cor: const Color(0xFFD62334), brasao: _brasao(g, adv)), nome(adv, GCor.vermelho)])),
      ]),
      if (alvo != null) ...[
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          decoration: gNeon(),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.hourglass_bottom_rounded, color: GCor.ouro, size: 30),
            const SizedBox(width: 10),
            Column(children: [Text(rotTempo, style: const TextStyle(color: Colors.white, fontSize: 12)), Text(_faltam(alvo), style: const TextStyle(fontFamily: 'Baloo2', color: GCor.ouro, fontWeight: FontWeight.w900, fontSize: 24))]),
          ]),
        ),
      ],
      const SizedBox(height: 10),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: gNeon(brilho: .25),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.calendar_month_rounded, color: GCor.azul, size: 20), const SizedBox(width: 8), Text(rotEstado, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))]),
      ),
      if (placar != null && estado != 'desafio' && estado != 'escalacao') ...[
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: GuerraPlacar(valor: tpontos((placar[meu] as Map?)?['total'] as num?), cor: GCor.azul)),
          const SizedBox(width: 10),
          Expanded(child: GuerraPlacar(valor: tpontos((placar[adv] as Map?)?['total'] as num?), cor: GCor.vermelho)),
        ]),
      ],
      const SizedBox(height: 12),
    ]);
  }

  List<Widget> _semGuerra() => [
        const ClaEstado(vazio: 'Seu clã não está em guerra. O líder procura guerra e o jogo sorteia o adversário: 24 h para escalar e depois 2 dias de guerra.'),
        if (_lider) GuerraBotao('Procurar guerra', icone: Icons.search_rounded, aoPressionar: () => _abrir(ClaGuerraDesafio(api: widget.api, cla: widget.cla, clanId: widget.clanId))) else const Text('Só o líder pode procurar guerra.', textAlign: TextAlign.center, style: TextStyle(color: ClaCores.texto2)),
      ];

  List<Widget> _comGuerra(Map<String, dynamic> g) {
    final estado = g['estado'] as String;
    final meu = g['meu_cla'] as String;
    final a = g['a'] as String, b = g['b'] as String;
    final adv = meu == a ? b : a;
    final cab = _cabecalho(g, meu, adv);
    final id = g['id'] as String;
    switch (estado) {
      case 'desafio' when g['procurando'] == true:
        return [
          const SizedBox(height: 20),
          const Center(child: SizedBox(width: 56, height: 56, child: CircularProgressIndicator(color: GCor.ouro, strokeWidth: 5))),
          const SizedBox(height: 16),
          GuerraPainel(child: Text('Procurando adversário para ${g['formato']}×${g['formato']}... A busca dura até 24 h. Quando outro clã procurar, a guerra começa sozinha.', textAlign: TextAlign.center)),
          const SizedBox(height: 10),
          if (_lider)
            GuerraBotao('Cancelar busca', icone: Icons.close_rounded, cor: GCor.vermelho, aoPressionar: () async {
              try {
                await widget.cla.cancelarDesafio(widget.clanId, id);
                _carregar();
              } catch (e) {
                if (mounted) aviso(context, e.toString(), erro: true);
              }
            }),
          const SizedBox(height: 10),
          ..._mais(),
        ];
      case 'desafio':
        final recebi = b == meu;
        return [
          cab,
          const SizedBox(height: 10),
          GuerraPainel(child: Text(recebi ? '${_nomeCla(g, a)} desafiou o seu clã para uma guerra ${g['formato']}×${g['formato']}.' : 'Desafio ${g['formato']}×${g['formato']} enviado. Aguardando a resposta de ${_nomeCla(g, b)}.')),
          const SizedBox(height: 10),
          if (recebi && _lider) ...[
            GuerraBotao('Aceitar desafio', icone: Icons.check_rounded, cor: GCor.verde, aoPressionar: () => _responder(id, true)),
            const SizedBox(height: 8),
            GuerraBotao('Recusar', icone: Icons.close_rounded, cor: GCor.vermelho, aoPressionar: () => _responder(id, false)),
          ] else if (!recebi && _lider)
            GuerraBotao('Cancelar desafio', icone: Icons.close_rounded, cor: GCor.vermelho, aoPressionar: () async {
              try {
                await widget.cla.cancelarDesafio(widget.clanId, id);
                _carregar();
              } catch (e) {
                if (mounted) aviso(context, e.toString(), erro: true);
              }
            })
          else
            const Text('O líder responde ao desafio.', style: TextStyle(color: ClaCores.texto2)),
          const SizedBox(height: 10),
          ..._mais(),
        ];
      case 'escalacao':
        return [
          cab,
          const SizedBox(height: 10),
          GuerraPainel(child: Text('Guerra ${g['formato']}×${g['formato']} aceita. Adversário encontrado! A escalação fecha em 24 h; depois disso o servidor completa as vagas pelos membros mais antigos. Início: ${dataBr(g['inicio'] as String?)}.')),
          const SizedBox(height: 10),
          if (_gerencia) GuerraBotao('Montar escalação', icone: Icons.groups_rounded, cor: GCor.azul, aoPressionar: () => _abrir(ClaGuerraEscalacao(api: widget.api, cla: widget.cla, clanId: widget.clanId, guerra: g))),
          const SizedBox(height: 10),
          ..._mais(),
          const _PlacaTitulo('ESCALADOS'),
          const SizedBox(height: 8),
          ..._escalados(g),
        ];
      case 'sabado':
      case 'domingo':
        return [cab, _grafico(g, meu, adv), ..._andamento(g, estado == 'domingo')];
      default:
        return [cab, if (g['serie'] != null) _grafico(g, meu, adv), _resultado(g), const SizedBox(height: 12), ..._mais()];
    }
  }

  Future<void> _responder(String id, bool aceitar) async {
    try {
      await widget.cla.responderDesafio(widget.clanId, id, aceitar);
      _carregar();
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
    }
  }

  List<Widget> _escalados(Map<String, dynamic> g) {
    final es = ((g['escalacao'] as List?) ?? const []).cast<Map<String, dynamic>>();
    if (es.isEmpty) return const [Text('Ainda sem escalação.', style: TextStyle(color: ClaCores.texto2))];
    return [for (final e in es) _LinhaEscalado(posicao: (e['posicao'] as num?)?.toInt() ?? 0, nome: (e['email'] as String).split('@').first, auto: e['origem'] == 'automatico')];
  }


  /// Sábado / domingo: placar, meu progresso, botão de jogar o próximo gráfico, classificação do clã e classificados para domingo.
  List<Widget> _andamento(Map<String, dynamic> g, bool domingo) {
    final jog = ((g['jogadores'] as List?) ?? const []).cast<Map<String, dynamic>>();
    jog.sort((x, y) => ((y['pontos'] as num?) ?? 0).compareTo((x['pontos'] as num?) ?? 0));
    final eu = jog.where((j) => j['email'] == widget.eu).toList();
    final minhaJogadas = eu.isEmpty ? 0 : (eu.first['jogadas'] as num).toInt();
    final por = (g['graficos_por_dia'] as num?)?.toInt() ?? 5;
    final class_ = ((g['classificados_domingo'] as List?) ?? const []).cast<String>();
    final escalado = ((g['escalacao'] as List?) ?? const []).any((e) => (e as Map)['email'] == widget.eu);
    final nomes = <String, int>{for (final (i, j) in jog.indexed) j['email'] as String: i + 1};
    return [
      if (escalado && (!domingo || class_.contains(widget.eu)))
        GuerraBotao('Jogar próximo gráfico ($minhaJogadas jogados)', icone: Icons.trending_up_rounded, cor: GCor.verde, aoPressionar: () => _jogar(g['id'] as String))
      else
        Text(escalado ? 'Você não está entre os classificados para o Dia 2.' : 'Você não está na escalação desta guerra.', style: const TextStyle(color: ClaCores.texto2)),
      const SizedBox(height: 10),
      ..._mais(),
      GuerraPainel(child: Row(children: [
        Expanded(child: Text(domingo ? 'DIA 2 · só os classificados do Dia 1' : 'DIA 1 · todos os escalados jogam $por gráficos', style: const TextStyle(fontWeight: FontWeight.w800))),
        ClaChip('até ${dataBr(g['fim'] as String?)}', cor: ClaCores.ouro),
      ])),
      const SizedBox(height: 10),
      const Padding(padding: EdgeInsets.only(top: 6), child: Text('Cada membro do clã joga gráficos diferentes; você e o adversário da mesma posição jogam os mesmos, com o mesmo capital virtual. O resultado é calculado pelo servidor e não mexe na sua Carteira.', style: TextStyle(color: ClaCores.texto2, fontSize: 11))),
      ClaTitulo(domingo ? 'Classificação do clã' : 'Classificação do Dia 1 do clã'),
      if (jog.isEmpty) const Text('Ninguém pontuou ainda.', style: TextStyle(color: ClaCores.texto2)),
      for (final j in jog)
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: Text('${nomes[j['email']]}º', style: const TextStyle(color: ClaCores.ouro, fontWeight: FontWeight.w900)),
          title: Text((j['email'] as String).split('@').first),
          subtitle: Text('${j['jogadas']} gráficos', style: const TextStyle(color: ClaCores.texto2, fontSize: 11)),
          trailing: Text(tpontos(j['pontos'] as num?), style: const TextStyle(fontWeight: FontWeight.w900)),
        ),
      if (class_.isNotEmpty) ...[
        const ClaTitulo('Classificados para o Dia 2'),
        Wrap(spacing: 6, runSpacing: 6, children: [for (final e in class_) ClaChip(e.split('@').first, cor: ClaCores.ouro)]),
      ],
    ];
  }

  Future<void> _jogar(String gid) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PartidaTela(api: widget.api, inicio: '/clas/${widget.clanId}/guerras/$gid/jogar', corpoInicio: const {})));
    if (mounted) _carregar();
  }

  Widget _resultado(Map<String, dynamic> g) {
    final r = (g['resultado'] as Map?) ?? const {};
    final meu = g['meu_cla'] as String;
    final venc = g['vencedor'] as String?;
    final anulada = g['estado'] == 'anulada';
    final ganhei = venc == meu;
    final titulo = anulada ? 'Guerra anulada' : (venc == null ? 'Empate' : (ganhei ? 'Vitória!' : 'Derrota'));
    final corT = anulada ? const Color(0xFF8A94B0) : (venc == null ? GCor.azul : (ganhei ? GCor.ouro : GCor.vermelho));
    final jog = ((g['jogadores'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final mvp = jog.isEmpty ? null : jog.reduce((x, y) => ((y['pontos'] as num?) ?? 0) > ((x['pontos'] as num?) ?? 0) ? y : x);
    final empate = venc == null && !anulada;
    final arte = anulada ? 'anulada' : (empate ? 'empate' : (ganhei ? 'vitoria' : 'derrota'));
    final adv = g['a'] == meu ? g['b'] as String : g['a'] as String;
    num pts(String id) => (((g['placar'] as Map?)?[id] as Map?)?['total'] as num?) ?? 0;
    Widget placa(String id, Color cor) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(cor, Colors.black, .35)!, Color.lerp(cor, Colors.black, .7)!]),
              border: Border.all(color: cor, width: 2.4),
              boxShadow: [BoxShadow(color: cor.withValues(alpha: .55), blurRadius: 14)],
            ),
            child: Column(children: [
              FittedBox(fit: BoxFit.scaleDown, child: Text(_nomeCla(g, id), style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white))),
              FittedBox(fit: BoxFit.scaleDown, child: Row(children: [
                const Text('👑', style: TextStyle(fontSize: 20)),
                const SizedBox(width: 6),
                Text(tpontos(pts(id)), style: const TextStyle(fontFamily: 'Baloo2', fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white)),
              ])),
            ]),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // arte do resultado (troféu, urso, balança ou escudo) com a faixa VITÓRIA / DERROTA / EMPATE / ANULADA
      ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (r) => const LinearGradient(colors: [Colors.transparent, Colors.black, Colors.black, Colors.transparent], stops: [0, .14, .86, 1]).createShader(r),
        child: Image.asset('assets/cla/guerra_$arte.webp', height: 230, fit: BoxFit.contain, semanticLabel: titulo,
          errorBuilder: (_, __, ___) => Center(child: Text(titulo, style: TextStyle(fontFamily: 'Baloo2', fontSize: 34, fontWeight: FontWeight.w900, color: corT))))),
      const SizedBox(height: 8),
      if (anulada) ...[
        GuerraPainel(child: Text.rich(TextSpan(style: const TextStyle(fontSize: 15, color: Colors.white, height: 1.35), children: [
          const TextSpan(text: 'A guerra entre '),
          TextSpan(text: _nomeCla(g, meu), style: const TextStyle(color: GCor.ouro, fontWeight: FontWeight.w800)),
          const TextSpan(text: ' e '),
          TextSpan(text: _nomeCla(g, adv), style: const TextStyle(color: GCor.ouro, fontWeight: FontWeight.w800)),
          const TextSpan(text: ' foi anulada.'),
        ]), textAlign: TextAlign.center)),
        const SizedBox(height: 10),
        GuerraPainel(child: Row(children: [
          const Icon(Icons.info_outline_rounded, color: Color(0xFF5BC8FF), size: 34),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Motivo', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            Text('${g['motivo'] ?? 'Um dos clãs não atingiu a participação mínima: não há vencedor, pontos nem T\$.'}', style: const TextStyle(color: Color(0xFFCFE3FF))),
          ])),
        ])),
      ] else ...[
        Row(children: [placa(meu, const Color(0xFF2E7CF0)), const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: Text('X', style: TextStyle(fontFamily: 'Baloo2', fontSize: 26, fontWeight: FontWeight.w900, color: Color(0xFF8FD0FF)))), placa(adv, const Color(0xFFE0303F))]),
        const SizedBox(height: 4),
        Text('Critério: ${r['criterio'] ?? g['motivo'] ?? '—'}', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFB8C8E8), fontSize: 12)),
      ],
      if (mvp != null && !anulada) ...[
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(colors: [Color(0xFF3A2A08), Color(0xFF14102A)]),
            border: Border.all(color: GCor.ouro, width: 2.4),
            boxShadow: [BoxShadow(color: GCor.ouro.withValues(alpha: .45), blurRadius: 14)],
          ),
          child: Row(children: [
            const Icon(Icons.military_tech_rounded, color: GCor.ouro, size: 56),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('MVP do Clã', style: TextStyle(color: GCor.ouro, fontWeight: FontWeight.w900, fontSize: 16)),
              Text((mvp['email'] as String).split('@').first, style: const TextStyle(fontFamily: 'Baloo2', fontWeight: FontWeight.w900, fontSize: 22)),
              Text('+${tpontos(mvp['pontos'] as num?)} pontos', style: const TextStyle(color: Color(0xFFB8C8E8), fontSize: 15)),
            ])),
          ]),
        ),
      ],
      const SizedBox(height: 10),
      GuerraPainel(child: Column(children: [
        for (final id in [g['a'] as String, g['b'] as String]) ...[
          Row(children: [
            Expanded(child: Text(_nomeCla(g, id), style: TextStyle(fontWeight: id == meu ? FontWeight.w900 : FontWeight.w600))),
            Text('${tpontos(((g['placar'] as Map?)?[id] as Map?)?['total'] as num?)} pts', style: const TextStyle(fontWeight: FontWeight.w900, color: ClaCores.ouroClaro)),
          ]),
          Text('Participação ${tpontos(((g['placar'] as Map?)?[id] as Map?)?['participacao'] as num?)}% · lucro líquido ${tpontos(((g['placar'] as Map?)?[id] as Map?)?['liquido'] as num?)}', style: const TextStyle(color: ClaCores.texto2, fontSize: 12)),
          if (id != g['b']) const Divider(),
        ],
      ])),
      const SizedBox(height: 10),
      GuerraPainel(child: Text(switch (g['liberacao_financeira']) {
        'retida_investigacao' => 'Pontos e recompensas retidos enquanto a guerra é analisada pela administração. O resultado esportivo está mantido.',
        'negada' => 'Pontos e recompensas não foram liberados após a análise. O resultado esportivo foi mantido.',
        _ => g['orcamento_ativo'] == true ? 'Pontos de clã e recompensas calculados pelo servidor.' : 'Pontos de clã, nível e temporada contam. Recompensas em T\$ estão desativadas por enquanto.',
      }, style: const TextStyle(color: ClaCores.texto2, height: 1.35))),
    ]);
  }
}

/// Desafio: escolhe o clã adversário (busca) e o formato. O servidor valida elenco, prazo e disponibilidade.
class ClaGuerraDesafio extends StatefulWidget {
  const ClaGuerraDesafio({super.key, required this.api, required this.cla, required this.clanId});
  final Api api;
  final ClaApi cla;
  final String clanId;
  @override
  State<ClaGuerraDesafio> createState() => _ClaGuerraDesafioState();
}

class _ClaGuerraDesafioState extends State<ClaGuerraDesafio> {
  int _formato = 5;
  bool _enviando = false;

  Future<void> _procurar() async {
    setState(() => _enviando = true);
    try {
      final r = await widget.cla.procurarGuerra(widget.clanId, _formato);
      if (mounted) {
        aviso(context, r['estado'] == 'escalacao' ? 'Adversário encontrado! A escalação começou.' : 'Procurando adversário para $_formato×$_formato...');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Widget _formatoBtn(int f) {
    final sel = _formato == f;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _formato = f),
        child: Container(
          height: 46,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          alignment: Alignment.center,
          decoration: gNeon(cores: sel ? const [Color(0xFF4FB2FF), Color(0xFF1F5BFF)] : null, brilho: sel ? .6 : .2),
          child: Text('$f×$f', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GuerraTela(
      titulo: 'Procurar guerra',
      child: ListView(padding: const EdgeInsets.all(14), children: [
        const GuerraPainel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Icon(Icons.shuffle_rounded, color: GCor.ouro, size: 26), SizedBox(width: 10), Expanded(child: Text('Adversário aleatório', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)))]),
            SizedBox(height: 8),
            Text('O jogo sorteia um clã que também está procurando guerra no mesmo formato, de preferência com nível parecido. Achou adversário: 24 h para escalar, depois Dia 1 e Dia 2.', style: TextStyle(color: Color(0xFFB8C8E8))),
          ]),
        ),
        const SizedBox(height: 14),
        GuerraPainel(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(padding: EdgeInsets.only(left: 6, bottom: 8), child: Row(children: [Icon(Icons.sports_kabaddi_rounded, color: GCor.ouro, size: 20), SizedBox(width: 8), Text('Formato da guerra:', style: TextStyle(fontWeight: FontWeight.w800))])),
            Row(children: [_formatoBtn(5), _formatoBtn(10), _formatoBtn(20)]),
          ]),
        ),
        const SizedBox(height: 14),
        GuerraBotao('Procurar adversário', icone: Icons.search_rounded, ocupado: _enviando, aoPressionar: _procurar),
      ]),
    );
  }
}

/// Escalação: escolhe exatamente N escalados (sugestão do servidor: mais tempo de clã). Trocas ficam registradas pelo servidor.
class ClaGuerraEscalacao extends StatefulWidget {
  const ClaGuerraEscalacao({super.key, required this.api, required this.cla, required this.clanId, required this.guerra});
  final Api api;
  final ClaApi cla;
  final String clanId;
  final Map<String, dynamic> guerra;
  @override
  State<ClaGuerraEscalacao> createState() => _ClaGuerraEscalacaoState();
}

class _ClaGuerraEscalacaoState extends State<ClaGuerraEscalacao> {
  final List<String> _sel = [];
  List<String> _sugestao = [];
  Map<String, String> _nomes = {};
  bool _carregando = true, _enviando = false;
  String? _erro;

  int get _n => (widget.guerra['formato'] as num).toInt();

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.cla.escalacao(widget.clanId, widget.guerra['id'] as String);
      final d = await widget.cla.detalhe(widget.clanId);
      if (!mounted) return;
      setState(() {
        _sel
          ..clear()
          ..addAll(((r['escalacao'] as List).cast<Map<String, dynamic>>()).map((e) => e['email'] as String));
        _sugestao = (r['sugestao'] as List).cast<String>();
        _nomes = {for (final m in (d['membros_lista'] as List)) (m as Map)['email'] as String: m['nome'] as String};
        _carregando = false;
        _erro = null;
      });
    } catch (e) {
      if (mounted) setState(() {
        _carregando = false;
        _erro = e.toString();
      });
    }
  }

  Future<void> _salvar() async {
    setState(() => _enviando = true);
    try {
      await widget.cla.escalar(widget.clanId, widget.guerra['id'] as String, _sel);
      if (mounted) {
        aviso(context, 'Escalação salva.');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Widget _linha(String e) {
    final sel = _sel.contains(e);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GuerraPainel(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        aoTocar: () => setState(() {
          if (!sel && _sel.length < _n) {
            _sel.add(e);
          } else if (sel) {
            _sel.remove(e);
          }
        }),
        child: Row(children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: GCor.ouro, width: 2), color: const Color(0xFF1B3B7A)),
            alignment: Alignment.center,
            child: Text((_nomes[e] ?? e)[0].toUpperCase(), style: const TextStyle(fontFamily: 'Baloo2', color: Colors.white, fontWeight: FontWeight.w900, fontSize: 22)),
          ),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_nomes[e] ?? e.split('@').first, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
            if (sel) Text('Posição ${_sel.indexOf(e) + 1}', style: const TextStyle(color: Color(0xFFB8C8E8), fontSize: 13)),
          ])),
          Container(
            width: 40,
            height: 40,
            decoration: sel ? gNeon(borda: const Color(0xFF7CFF9E), cores: const [Color(0xFF4BE37A), Color(0xFF119A3C)], raio: 8) : gNeon(raio: 8, brilho: .2),
            child: sel ? const Icon(Icons.check_rounded, color: Colors.white, size: 30) : null,
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => GuerraTela(
        titulo: 'Escalação',
        child: ClaEstado(
          carregando: _carregando,
          erro: _erro,
          aoTentar: _carregar,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
              child: Column(children: [
                GuerraPainel(
                  child: Row(children: [
                    const SizedBox(width: 48),
                    Expanded(child: Column(children: [
                      const Text('Escalados', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      Text('${_sel.length}/$_n', style: const TextStyle(fontFamily: 'Baloo2', color: GCor.ouro, fontWeight: FontWeight.w900, fontSize: 38, height: 1.1)),
                    ])),
                    TextButton(onPressed: () => setState(() => _sel..clear()..addAll(_sugestao.take(_n))), child: const Text('Sugestão', style: TextStyle(color: GCor.azul, fontWeight: FontWeight.w800))),
                  ]),
                ),
                const SizedBox(height: 8),
                const GuerraPainel(
                  padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(children: [Icon(Icons.error_outline_rounded, color: Color(0xFF3FE0FF), size: 28), SizedBox(width: 12), Expanded(child: Text('Apenas membros com 7+ dias no clã podem participar.', style: TextStyle(fontSize: 14)))]),
                ),
              ]),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                children: [for (final e in {..._sugestao, ..._sel}) _linha(e)],
              ),
            ),
            Padding(padding: const EdgeInsets.all(14), child: GuerraBotao('Salvar escalação', icone: Icons.check_rounded, ocupado: _enviando, aoPressionar: _sel.length == _n ? _salvar : null)),
          ]),
        ),
      );
}

/// Histórico de guerras do clã.
class ClaGuerraHistorico extends StatefulWidget {
  const ClaGuerraHistorico({super.key, required this.api, required this.cla, required this.clanId});
  final Api api;
  final ClaApi cla;
  final String clanId;
  @override
  State<ClaGuerraHistorico> createState() => _ClaGuerraHistoricoState();
}

class _ClaGuerraHistoricoState extends State<ClaGuerraHistorico> {
  List<Map<String, dynamic>> _itens = [];
  List<Map<String, dynamic>> _conq = [];
  bool _carregando = true;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.cla.guerraHistorico(widget.clanId);
      final c = await widget.cla.conquistas(widget.clanId);
      if (mounted) setState(() {
        _itens = (r['itens'] as List).cast<Map<String, dynamic>>();
        _conq = (c['itens'] as List).cast<Map<String, dynamic>>();
        _carregando = false;
        _erro = null;
      });
    } catch (e) {
      if (mounted) setState(() {
        _carregando = false;
        _erro = e.toString();
      });
    }
  }

  /// Uma guerra do histórico (referência 6450): data e número, meu clã à esquerda, selo do resultado no meio e o adversário à direita.
  Widget _cartaoGuerra(Map<String, dynamic> x, int numero) {
    final (rot, cor) = _res[x['resultado']] ?? ('${x['resultado']}', ClaCores.roxoSuave);
    Widget lado(String? nome, String? brasao, bool direita, num? placar) => Expanded(
          child: Row(mainAxisAlignment: direita ? MainAxisAlignment.end : MainAxisAlignment.start, children: [
            if (!direita) BrasaoClan(brasao: brasao, tamanho: 40),
            const SizedBox(width: 6),
            Flexible(
              child: Column(crossAxisAlignment: direita ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
                Text(nome ?? '—', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                if (placar != null) FittedBox(fit: BoxFit.scaleDown, child: Text(tpontos(placar), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: Colors.white))),
              ]),
            ),
            const SizedBox(width: 6),
            if (direita) BrasaoClan(brasao: brasao, tamanho: 40),
          ]),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ClaPainel(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        child: Column(children: [
          Row(children: [
            const Icon(Icons.calendar_month_rounded, size: 18, color: ClaCores.texto2),
            const SizedBox(width: 6),
            Expanded(child: Text(dataBr(x['inicio'] as String?).split(' ').first, style: const TextStyle(color: ClaCores.texto2))),
            Text('Guerra #$numero', style: const TextStyle(color: ClaCores.neon, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            lado(x['meu_nome'] as String?, x['meu_brasao'] as String?, false, x['meu_placar'] as num?),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 6),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(cor, Colors.white, .1)!, Color.lerp(cor, Colors.black, .45)!]),
                border: Border.all(color: Color.lerp(cor, Colors.white, .35)!, width: 1.6),
                boxShadow: [BoxShadow(color: cor.withValues(alpha: .55), blurRadius: 10)],
              ),
              child: Text(rot.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: Colors.white)),
            ),
            lado(x['adversario'] as String?, x['adv_brasao'] as String?, true, x['adv_placar'] as num?),
          ]),
        ]),
      ),
    );
  }

  static const _res = {'vitoria': ('Vitória', ClaCores.verde), 'derrota': ('Derrota', ClaCores.vermelho), 'empate': ('Empate', Color(0xFF7D8BA8)), 'anulada': ('Anulada', Color(0xFF5C6A86)), 'cancelada': ('Cancelada', Color(0xFF5C6A86))};

  @override
  Widget build(BuildContext context) => ClaTela(
        titulo: 'Histórico de guerras',
        child: ClaEstado(
          carregando: _carregando,
          erro: _erro,
          aoTentar: _carregar,
          child: ListView(padding: const EdgeInsets.all(14), children: [
            if (_conq.isNotEmpty) ...[
              const ClaTitulo('Conquistas'),
              Wrap(spacing: 6, runSpacing: 6, children: [for (final c in _conq) ClaChip('🏅 ${c['nome']}', cor: ClaCores.ouro)]),
            ],
            const ClaTitulo('Guerras'),
            if (_itens.isEmpty) const ClaEstado(vazio: 'Nenhuma guerra ainda.'),
            for (final (n, x) in _itens.indexed) _cartaoGuerra(x, _itens.length - n),
          ]),
        ),
      );
}

/// Ranking competitivo dos clãs na temporada (divisões Bronze → Diamante).
class ClaRanking extends StatefulWidget {
  const ClaRanking({super.key, required this.api, required this.cla, this.meuClan});
  final Api api;
  final ClaApi cla;
  final String? meuClan;
  @override
  State<ClaRanking> createState() => _ClaRankingState();
}

class _ClaRankingState extends State<ClaRanking> {
  Map<String, dynamic>? _d;
  bool _carregando = true;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.cla.rankingTemporada();
      final itens = ((r['itens'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      // Clãs que ainda não pontuaram na temporada também aparecem, depois dos que pontuaram (a busca "Mais fortes" lista todos).
      try {
        final b = await widget.cla.buscar(ordem: 'nivel');
        final ja = {for (final x in itens) x['clan_id']};
        for (final c in ((b['itens'] as List?) ?? const []).whereType<Map>()) {
          if (ja.contains(c['id'])) continue;
          itens.add({'posicao': itens.length + 1, 'clan_id': c['id'], 'nome': c['nome'], 'sigla': c['sigla'], 'nivel': c['nivel'], 'brasao': c['brasao'], 'pontos': 0, 'vitorias': 0, 'empates': 0, 'derrotas': 0, 'divisao': null});
        }
      } catch (_) {}      // sem a busca, fica só o ranking da temporada
      if (mounted) setState(() {
        _d = {...r, 'itens': itens};
        _carregando = false;
        _erro = null;
      });
    } catch (e) {
      if (mounted) setState(() {
        _carregando = false;
        _erro = e.toString();
      });
    }
  }

  static const _cores = {'Bronze': Color(0xFFB87333), 'Prata': Color(0xFFC0C6D4), 'Ouro': ClaCores.ouro, 'Platina': Color(0xFF8FE3E0), 'Diamante': Color(0xFF8AB4FF)};

  String _aba = 'Geral';
  static const _abas = [('Geral', '🏆'), ('Bronze', '🥉'), ('Prata', '🥈'), ('Ouro', '🥇'), ('Platina', '💠'), ('Diamante', '💎')];

  // Ranking de Clãs (referência 6451): abas por divisão, pódio dos 3 primeiros, lista e "Minha Posição" fixa embaixo.
  @override
  Widget build(BuildContext context) {
    final todos = ((_d?['itens'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final itens = _aba == 'Geral' ? todos : todos.where((x) => x['divisao'] == _aba).toList();
    final meu = todos.where((x) => x['clan_id'] == widget.meuClan).firstOrNull;
    return ClaTela(
      titulo: 'Ranking de Clãs',
      child: ClaEstado(
        carregando: _carregando,
        erro: _erro,
        aoTentar: _carregar,
        vazio: todos.isEmpty && !_carregando && _erro == null ? 'Nenhum clã pontuou nesta temporada ainda.' : null,
        child: Column(children: [
          SizedBox(
            height: 72,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(12, 10, 12, 8), children: [
              for (final (nome, ic) in _abas) _abaBtn(nome, ic),
            ]),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _carregar,
              child: ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 14), children: [
                if (itens.isEmpty)
                  const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('Nenhum clã nesta divisão ainda.', style: TextStyle(color: ClaCores.texto2)))),
                if (itens.isNotEmpty) _podio(itens.take(3).toList()),
                const SizedBox(height: 10),
                if (itens.isNotEmpty)
                  ClaPainel(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                    child: Column(children: [
                      const Padding(
                        padding: EdgeInsets.fromLTRB(8, 0, 8, 6),
                        child: Row(children: [
                          SizedBox(width: 56, child: Text('Posição', style: TextStyle(color: ClaCores.texto2, fontSize: 12))),
                          Expanded(child: Text('Clã', textAlign: TextAlign.center, style: TextStyle(color: ClaCores.texto2, fontSize: 12))),
                          Text('Pontos', style: TextStyle(color: ClaCores.texto2, fontSize: 12)),
                        ]),
                      ),
                      for (final (i, x) in itens.indexed) _linha(x, i + 1),
                    ]),
                  ),
                Padding(padding: const EdgeInsets.only(top: 10), child: Text('Temporada ${_d?['temporada'] ?? ''} · vitória 3 pts, empate 1', textAlign: TextAlign.center, style: const TextStyle(color: ClaCores.texto2, fontSize: 12))),
              ]),
            ),
          ),
          if (meu != null) Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 10), child: _minha(meu)),
        ]),
      ),
    );
  }

  Widget _abaBtn(String nome, String ic) {
    final on = _aba == nome;
    final cor = nome == 'Geral' ? ClaCores.ouro : (_cores[nome] ?? ClaCores.neon);
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: GestureDetector(
        onTap: () => setState(() => _aba = nome),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: on ? LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(cor, Colors.white, .2)!, Color.lerp(cor, Colors.black, .35)!]) : null,
            color: on ? null : ClaCores.painel,
            border: Border.all(color: on ? cor : ClaCores.neon.withValues(alpha: .6), width: 1.6),
          ),
          child: Row(children: [
            Text(ic, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 4),
            Text(nome, style: TextStyle(fontWeight: FontWeight.w800, color: on && nome == 'Geral' ? const Color(0xFF3A2400) : Colors.white)),
          ]),
        ),
      ),
    );
  }

  /// Pódio: 2º à esquerda, 1º no meio (mais alto, dourado) e 3º à direita.
  Widget _podio(List<Map<String, dynamic>> top) {
    Widget coluna(int pos) {
      if (top.length < pos) return const Expanded(child: SizedBox());
      final x = top[pos - 1];
      final cor = switch (pos) { 1 => ClaCores.ouro, 2 => const Color(0xFFC0C6D4), _ => const Color(0xFFCD7F32) };
      final altura = switch (pos) { 1 => 96.0, 2 => 70.0, _ => 56.0 };
      return Expanded(
        child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
          BrasaoClan(brasao: x['brasao'] as String?, tamanho: pos == 1 ? 84 : 64),
          const SizedBox(height: 4),
          Container(
            height: altura,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(cor, Colors.white, .1)!, Color.lerp(cor, Colors.black, .6)!]),
              border: Border.all(color: cor, width: 2),
              boxShadow: [BoxShadow(color: cor.withValues(alpha: .45), blurRadius: 12)],
            ),
            child: FittedBox(fit: BoxFit.scaleDown, child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('$pos', style: const TextStyle(fontFamily: 'Baloo2', fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(blurRadius: 4)])),
              FittedBox(fit: BoxFit.scaleDown, child: Text('${x['nome']}', style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white))),
              FittedBox(fit: BoxFit.scaleDown, child: Text('👑 ${x['pontos']} pts', style: const TextStyle(fontSize: 12, color: Colors.white))),
            ])),
          ),
        ]),
      );
    }

    return SizedBox(height: 215, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [coluna(2), coluna(1), coluna(3)]));
  }

  Widget _linha(Map<String, dynamic> x, int pos) {
    final meu = x['clan_id'] == widget.meuClan;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: meu ? const LinearGradient(colors: [Color(0xFF8A6410), Color(0xFF3A2A08)]) : null,
        color: meu ? null : const Color(0x55000000),
        border: Border.all(color: meu ? ClaCores.ouro : ClaCores.neon.withValues(alpha: .35), width: meu ? 2 : 1),
      ),
      child: Row(children: [
        SizedBox(width: 40, child: MedalhaRank(posicao: pos, tamanho: 34)),
        BrasaoClan(brasao: x['brasao'] as String?, tamanho: 30),
        const SizedBox(width: 6),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${x['nome']} [${x['sigla']}]', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            Text('${x['vitorias']}V ${x['empates']}E ${x['derrotas']}D · Nv ${x['nivel']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: ClaCores.texto2, fontSize: 11.5)),
          ]),
        ),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              x['divisao'] == null ? const ClaChip('Sem pontos', cor: ClaCores.texto2) : ClaChip('${x['divisao']}', cor: _cores[x['divisao']] ?? ClaCores.texto2),
              const SizedBox(width: 6),
              Text('👑 ${x['pontos']}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: meu ? ClaCores.ouroClaro : Colors.white)),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _minha(Map<String, dynamic> x) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: const LinearGradient(colors: [Color(0xFF3A2A08), Color(0xFF0D1E4A)]),
          border: Border.all(color: ClaCores.ouro, width: 2.4),
          boxShadow: [BoxShadow(color: ClaCores.ouro.withValues(alpha: .45), blurRadius: 14)],
        ),
        child: Row(children: [
          BrasaoClan(brasao: x['brasao'] as String?, tamanho: 40),
          const SizedBox(width: 8),
          Expanded(child: Text('${x['nome']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
          Column(children: [
            const Text('Minha Posição', style: TextStyle(color: ClaCores.texto2, fontSize: 11)),
            Text('#${x['posicao']}', style: const TextStyle(fontFamily: 'Baloo2', fontSize: 22, fontWeight: FontWeight.w900, color: ClaCores.ouroClaro)),
          ]),
        ]),
      );
}


/// Placa de título com asas douradas (ex.: ESCALADOS).
class _PlacaTitulo extends StatelessWidget {
  const _PlacaTitulo(this.texto);
  final String texto;
  @override
  Widget build(BuildContext context) {
    Widget asa(bool esq) => Expanded(child: Container(height: 5, margin: EdgeInsets.only(left: esq ? 24 : 0, right: esq ? 0 : 24), decoration: BoxDecoration(gradient: LinearGradient(colors: esq ? const [Color(0x00FFC93C), GCor.ouro] : const [GCor.ouro, Color(0x00FFC93C)]), borderRadius: BorderRadius.circular(3))));
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(children: [
        asa(true),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 8),
          decoration: gNeon(brilho: .6),
          child: Text(texto, style: const TextStyle(color: GCor.ouro, fontWeight: FontWeight.w900, fontSize: 20, letterSpacing: 1)),
        ),
        asa(false),
      ]),
    );
  }
}

/// Linha de escalado: losango com a posição (ouro, prata, bronze, depois azul), avatar, nome; o 1º ganha moldura dourada e coroa.
class _LinhaEscalado extends StatelessWidget {
  const _LinhaEscalado({required this.posicao, required this.nome, this.auto = false});
  final int posicao;
  final String nome;
  final bool auto;
  @override
  Widget build(BuildContext context) {
    final cor = switch (posicao) { 1 => GCor.ouro, 2 => const Color(0xFFC9D6E8), 3 => const Color(0xFFE0803A), _ => const Color(0xFF2E8BFF) };
    final primeiro = posicao == 1;
    return Container(
      height: 62,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: gNeon(borda: primeiro ? GCor.ouro : GCor.azul, brilho: primeiro ? .7 : .45, cores: primeiro ? const [Color(0xF0182A4E), Color(0xF00B1530)] : null),
      child: Row(children: [
        SizedBox(
          width: 36,
          height: 36,
          child: Transform.rotate(
            angle: .785398,
            child: Container(
              decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(cor, Colors.white, .35)!, cor, Color.lerp(cor, Colors.black, .35)!]), borderRadius: BorderRadius.circular(5), border: Border.all(color: Colors.white70, width: 1.5)),
              child: Transform.rotate(angle: -.785398, child: Center(child: Text('$posicao', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17, shadows: [Shadow(color: Colors.black87, blurRadius: 3)])))),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(shape: BoxShape.circle, gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF16305F), Color(0xFF0A1838)]), border: Border.all(color: primeiro ? GCor.ouro : const Color(0xFFB8C8E8), width: 2)),
          child: const Icon(Icons.person_rounded, color: Color(0xFF2E8BFF), size: 30),
        ),
        const SizedBox(width: 14),
        Expanded(child: Text(nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16))),
        if (auto) const Padding(padding: EdgeInsets.only(left: 6), child: ClaChip('AUTO')),
        if (primeiro) const Padding(padding: EdgeInsets.only(left: 6), child: Text('👑', style: TextStyle(fontFamily: 'Baloo2', fontSize: 26))),
      ]),
    );
  }
}
