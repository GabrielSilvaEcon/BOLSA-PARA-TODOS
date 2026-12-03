import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../partida.dart';
import 'cla_api.dart';
import 'cla_arte.dart';
import 'cla_chat_controle.dart' show Polling;
import 'cla_inicio.dart' show BrasaoClan;
import 'cla_tema.dart';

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

  bool get _lider => widget.cargo == 'lider';
  bool get _gerencia => widget.cargo == 'lider' || widget.cargo == 'oficial';

  @override
  Widget build(BuildContext context) {
    final g = _g;
    return ClaTela(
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
            if (g == null) ..._semGuerra() else ..._comGuerra(g),
            const ClaTitulo('Mais'),
            _atalho(Icons.history_rounded, 'Histórico de guerras', () => _abrir(ClaGuerraHistorico(api: widget.api, cla: widget.cla, clanId: widget.clanId))),
            const SizedBox(height: 8),
            _atalho(Icons.emoji_events_outlined, 'Ranking e temporada', () => _abrir(ClaRanking(api: widget.api, cla: widget.cla, meuClan: widget.clanId))),
          ]),
        ),
      ),
    );
  }

  Widget _atalho(IconData i, String t, VoidCallback f) => ClaPainel(aoTocar: f, child: Row(children: [Icon(i, color: ClaCores.ouro), const SizedBox(width: 10), Expanded(child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700))), const Icon(Icons.chevron_right, color: ClaCores.texto2)]));

  List<Widget> _semGuerra() => [
        const ClaEstado(vazio: 'Seu clã não está em guerra. Guerras acontecem no fim de semana: o líder desafia outro clã até sexta, 20h.'),
        if (_lider) ClaBotao('Desafiar outro clã', aoPressionar: () => _abrir(ClaGuerraDesafio(api: widget.api, cla: widget.cla, clanId: widget.clanId))) else const Text('Só o líder pode desafiar.', textAlign: TextAlign.center, style: TextStyle(color: ClaCores.texto2)),
      ];

  List<Widget> _comGuerra(Map<String, dynamic> g) {
    final estado = g['estado'] as String;
    final meu = g['meu_cla'] as String;
    final a = g['a'] as String, b = g['b'] as String;
    final adv = meu == a ? b : a;
    final cab = ClaPainel(
      destaque: true,
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        _lado(g, meu),
        const Text('VS', style: TextStyle(color: ClaCores.ouro, fontWeight: FontWeight.w900, fontSize: 18)),
        _lado(g, adv),
      ]),
    );
    final id = g['id'] as String;
    switch (estado) {
      case 'desafio':
        final recebi = b == meu;
        return [
          cab,
          const SizedBox(height: 10),
          ClaPainel(child: Text(recebi ? '${_nomeCla(g, a)} desafiou o seu clã para uma guerra ${g['formato']}×${g['formato']}.' : 'Desafio ${g['formato']}×${g['formato']} enviado. Aguardando a resposta de ${_nomeCla(g, b)}.')),
          const SizedBox(height: 10),
          if (recebi && _lider) ...[
            ClaBotao('Aceitar desafio', aoPressionar: () => _responder(id, true)),
            const SizedBox(height: 8),
            ClaBotao('Recusar', perigo: true, aoPressionar: () => _responder(id, false)),
          ] else if (!recebi && _lider)
            ClaBotao('Cancelar desafio', secundario: true, aoPressionar: () async {
              try {
                await widget.cla.cancelarDesafio(widget.clanId, id);
                _carregar();
              } catch (e) {
                if (mounted) aviso(context, e.toString(), erro: true);
              }
            })
          else
            const Text('O líder responde ao desafio.', style: TextStyle(color: ClaCores.texto2)),
        ];
      case 'escalacao':
        return [
          cab,
          const SizedBox(height: 10),
          ClaPainel(child: Text('Guerra ${g['formato']}×${g['formato']} aceita. A escalação fecha na sexta às 20h (Brasília); depois disso o servidor completa as vagas pelos membros mais antigos. Início: ${dataBr(g['inicio'] as String?)}.')),
          const SizedBox(height: 10),
          if (_gerencia) ClaBotao('Montar escalação', aoPressionar: () => _abrir(ClaGuerraEscalacao(api: widget.api, cla: widget.cla, clanId: widget.clanId, guerra: g))),
          const ClaTitulo('Escalados'),
          ..._escalados(g),
        ];
      case 'sabado':
      case 'domingo':
        return [cab, const SizedBox(height: 10), ..._andamento(g, estado == 'domingo')];
      default:
        return [cab, const SizedBox(height: 10), _resultado(g)];
    }
  }

  Widget _lado(Map<String, dynamic> g, String id) => Column(children: [
        const BrasaoClan(brasao: 'escudo', tamanho: 44),
        const SizedBox(height: 4),
        SizedBox(width: 110, child: Text(_nomeCla(g, id), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800))),
        if ((g['placar'] as Map?)?[id] != null) Text(tpontos(((g['placar'] as Map)[id] as Map)['total'] as num?), style: const TextStyle(color: ClaCores.ouroClaro, fontWeight: FontWeight.w900, fontSize: 20)),
      ]);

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
    return [for (final e in es) ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: CircleAvatar(radius: 12, backgroundColor: ClaCores.roxo, child: Text('${e['posicao']}', style: const TextStyle(fontSize: 11))), title: Text((e['email'] as String).split('@').first), trailing: e['origem'] == 'automatico' ? const ClaChip('AUTO') : null)];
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
      ClaPainel(child: Row(children: [
        Expanded(child: Text(domingo ? 'DOMINGO · só os classificados do sábado' : 'SÁBADO · todos os escalados jogam $por gráficos', style: const TextStyle(fontWeight: FontWeight.w800))),
        ClaChip('até ${dataBr(g['fim'] as String?)}', cor: ClaCores.ouro),
      ])),
      const SizedBox(height: 10),
      if (escalado && (!domingo || class_.contains(widget.eu)))
        ClaBotao('Jogar próximo gráfico ($minhaJogadas jogados)', aoPressionar: () => _jogar(g['id'] as String))
      else
        Text(escalado ? 'Você não está entre os classificados para o domingo.' : 'Você não está na escalação desta guerra.', style: const TextStyle(color: ClaCores.texto2)),
      const Padding(padding: EdgeInsets.only(top: 6), child: Text('Todos jogam os mesmos gráficos, com o mesmo capital virtual. O resultado é calculado pelo servidor e não mexe na sua Carteira.', style: TextStyle(color: ClaCores.texto2, fontSize: 11))),
      ClaTitulo(domingo ? 'Classificação do clã' : 'Classificação de sábado do clã'),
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
        const ClaTitulo('Classificados para o domingo'),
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
    return Column(children: [
      ClaPainel(
        destaque: ganhei,
        child: Column(children: [
          if (ganhei) Image.asset('assets/ranking/urso_vitoria.webp', height: 90, errorBuilder: (_, __, ___) => const Icon(Icons.emoji_events, color: ClaCores.ouro, size: 60)),
          Text(titulo, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: ganhei ? ClaCores.ouroClaro : ClaCores.texto)),
          Text('Critério: ${r['criterio'] ?? g['motivo'] ?? '—'}', style: const TextStyle(color: ClaCores.texto2)),
          if (anulada) const Padding(padding: EdgeInsets.only(top: 6), child: Text('Um dos clãs não atingiu a participação mínima: não há vencedor, pontos nem T\$.', textAlign: TextAlign.center, style: TextStyle(color: ClaCores.texto2))),
        ]),
      ),
      const SizedBox(height: 10),
      ClaPainel(child: Column(children: [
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
      ClaPainel(child: Text(switch (g['liberacao_financeira']) {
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
  final _q = TextEditingController();
  List<Map<String, dynamic>> _itens = [];
  Timer? _deb;
  int _formato = 5;
  bool _carregando = true, _enviando = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _buscar();
  }

  @override
  void dispose() {
    _deb?.cancel();
    _q.dispose();
    super.dispose();
  }

  Future<void> _buscar() async {
    try {
      final r = await widget.cla.buscar(busca: _q.text.trim());
      if (mounted) setState(() {
        _itens = (r['itens'] as List).cast<Map<String, dynamic>>().where((x) => x['id'] != widget.clanId).toList();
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

  Future<void> _desafiar(Map<String, dynamic> x) async {
    setState(() => _enviando = true);
    try {
      await widget.cla.desafiar(widget.clanId, x['id'] as String, _formato);
      if (mounted) {
        aviso(context, 'Desafio enviado a ${x['nome']}.');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) => ClaTela(
        titulo: 'Desafiar clã',
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
            child: Column(children: [
              const Text('Formato (cada clã escala o mesmo número de jogadores)', style: TextStyle(color: ClaCores.texto2, fontSize: 12)),
              const SizedBox(height: 6),
              SegmentedButton<int>(
                segments: const [ButtonSegment(value: 5, label: Text('5×5')), ButtonSegment(value: 10, label: Text('10×10')), ButtonSegment(value: 20, label: Text('20×20'))],
                selected: {_formato},
                onSelectionChanged: (s) => setState(() => _formato = s.first),
              ),
              const SizedBox(height: 8),
              TextField(controller: _q, decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Buscar clã adversário', isDense: true), onChanged: (_) {
                _deb?.cancel();
                _deb = Timer(const Duration(milliseconds: 450), _buscar);
              }),
            ]),
          ),
          Expanded(
            child: ClaEstado(
              carregando: _carregando,
              erro: _erro,
              aoTentar: _buscar,
              vazio: _itens.isEmpty && !_carregando && _erro == null ? 'Nenhum clã encontrado.' : null,
              child: ListView.builder(
                padding: const EdgeInsets.all(14),
                itemCount: _itens.length,
                itemBuilder: (c, i) {
                  final x = _itens[i];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ClaPainel(
                      child: Row(children: [
                        BrasaoClan(brasao: x['brasao'] as String?, tamanho: 40),
                        const SizedBox(width: 10),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${x['nome']} [${x['sigla']}]', style: const TextStyle(fontWeight: FontWeight.w800)), Text('Nível ${x['nivel']} · ${x['membros']} membros', style: const TextStyle(color: ClaCores.texto2, fontSize: 12))])),
                        FilledButton(onPressed: _enviando ? null : () => _desafiar(x), child: const Text('Desafiar')),
                      ]),
                    ),
                  );
                },
              ),
            ),
          ),
        ]),
      );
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

  @override
  Widget build(BuildContext context) => ClaTela(
        titulo: 'Escalação',
        child: ClaEstado(
          carregando: _carregando,
          erro: _erro,
          aoTentar: _carregar,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                Expanded(child: Text('Escolha $_n jogadores (${_sel.length}/$_n). Só quem tem 7+ dias no clã é aceito pelo servidor.', style: const TextStyle(color: ClaCores.texto2))),
                TextButton(onPressed: () => setState(() => _sel..clear()..addAll(_sugestao.take(_n))), child: const Text('Sugestão')),
              ]),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: [
                  for (final e in {..._sugestao, ..._sel})
                    CheckboxListTile(
                      value: _sel.contains(e),
                      activeColor: ClaCores.ouro,
                      checkColor: Colors.black,
                      title: Text(_nomes[e] ?? e.split('@').first),
                      secondary: _sel.contains(e) ? CircleAvatar(radius: 12, backgroundColor: ClaCores.roxo, child: Text('${_sel.indexOf(e) + 1}', style: const TextStyle(fontSize: 11))) : null,
                      onChanged: (v) => setState(() {
                        if (v == true && _sel.length < _n) {
                          _sel.add(e);
                        } else if (v != true) {
                          _sel.remove(e);
                        }
                      }),
                    ),
                ],
              ),
            ),
            Padding(padding: const EdgeInsets.all(14), child: ClaBotao('Salvar escalação', ocupado: _enviando, aoPressionar: _sel.length == _n ? _salvar : null)),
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

  static const _res = {'vitoria': ('Vitória', ClaCores.verde), 'derrota': ('Derrota', ClaCores.vermelho), 'empate': ('Empate', ClaCores.roxoSuave), 'anulada': ('Anulada', ClaCores.texto2), 'cancelada': ('Cancelada', ClaCores.texto2)};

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
            for (final x in _itens)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ClaPainel(
                  child: Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('contra ${x['adversario'] ?? '—'}', style: const TextStyle(fontWeight: FontWeight.w800)), Text('${x['formato']}×${x['formato']} · ${x['semana']} · ${x['motivo'] ?? ''}', style: const TextStyle(color: ClaCores.texto2, fontSize: 12))])),
                    ClaChip((_res[x['resultado']]?.$1) ?? '${x['resultado']}', cor: (_res[x['resultado']]?.$2) ?? ClaCores.roxoSuave),
                  ]),
                ),
              ),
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
          itens.add({'posicao': itens.length + 1, 'clan_id': c['id'], 'nome': c['nome'], 'sigla': c['sigla'], 'nivel': c['nivel'], 'pontos': 0, 'vitorias': 0, 'empates': 0, 'derrotas': 0, 'divisao': null});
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

  @override
  Widget build(BuildContext context) {
    final itens = ((_d?['itens'] as List?) ?? const []).cast<Map<String, dynamic>>();
    return ClaTela(
      titulo: 'Ranking dos clãs',
      child: ClaEstado(
        carregando: _carregando,
        erro: _erro,
        aoTentar: _carregar,
        vazio: itens.isEmpty && !_carregando && _erro == null ? 'Nenhum clã pontuou nesta temporada ainda.' : null,
        child: RefreshIndicator(
          onRefresh: _carregar,
          child: ListView.builder(
            padding: const EdgeInsets.all(14),
            itemCount: itens.length + 1,
            itemBuilder: (c, i) {
              if (i == 0) return Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('Temporada ${_d?['temporada'] ?? ''} · vitória 3 pts, empate 1', style: const TextStyle(color: ClaCores.texto2)));
              final x = itens[i - 1];
              final meu = x['clan_id'] == widget.meuClan;
              final cor = _cores[x['divisao']] ?? ClaCores.texto2;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ClaPainel(
                  destaque: meu,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(children: [
                    MedalhaRank(posicao: (x['posicao'] as num?)?.toInt() ?? 0, tamanho: 40),
                    const SizedBox(width: 8),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${x['nome']} [${x['sigla']}]', style: const TextStyle(fontWeight: FontWeight.w800)), Text('${x['vitorias']}V ${x['empates']}E ${x['derrotas']}D · Nv ${x['nivel']}', style: const TextStyle(color: ClaCores.texto2, fontSize: 12))])),
                    x['divisao'] == null ? const ClaChip('Sem pontos', cor: ClaCores.texto2) : ClaChip('${x['divisao']}', cor: cor),
                    const SizedBox(width: 8),
                    Text('${x['pontos']}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                  ]),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
