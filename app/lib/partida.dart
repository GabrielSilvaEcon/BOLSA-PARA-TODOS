import 'personagem/aro_vip.dart';
import 'mesa/mesa_nativa.dart';
import 'recordes.dart';
import 'som.dart';
import 'tempos_vivo.dart';
import 'tempo_real.dart';
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'portal.dart';
import 'perfil.dart' show imagemAvatar;
import 'package:flutter/services.dart';

import 'api.dart';
import 'emotes.dart';
import 'fechamento.dart';
import 'tour.dart';
import 'escudo.dart';
import 'estrategia.dart';
import 'navegacao.dart';
import 'ordem_respostas.dart';
import 'relatorio.dart';
import 'relatorio_completo.dart';
import 'resultado_partida.dart';
import 'estado_partida.dart';

/// Partida solo do Trade Battle. A mesa (gráfico, boleta, placar) é a MESMA do app antigo; aqui o app só faz a ponte com o servidor:
/// cria a partida (`POST /trade/solo`) ou entra na da sala (`/trade/salas/{id}`), consulta o andamento a cada segundo e manda as jogadas
/// (`/estrategia` e `/acao`). No fim, abre o relatório da partida (o mesmo do app antigo).
class PartidaTela extends StatefulWidget {
  const PartidaTela({super.key, required this.api, this.corrida = 'rapida', this.salaId, this.inicio, this.corpoInicio, this.aoFimTreino, this.camada});
  final Api api;
  final String corrida;

  /// Partida X1 (já criada e iniciada). Sem ela, é a partida solo.
  final String? salaId;

  /// Rota que cria a partida solo no lugar de /trade/solo (ex.: '/desafio/jogar', o gráfico do Desafio do dia).
  final String? inicio;

  /// Corpo do pedido que cria a partida (ex.: {'moeda': 'BTC'} no modo Ao vivo). Sem ele vai {'corrida': ...}.
  final Map<String, dynamic>? corpoInicio;

  /// Treino da Escola do Caçador: no fim, em vez do relatório da partida, chama isto (nada de recordes, tour ou resultado real).
  final void Function(Map<String, dynamic> fim)? aoFimTreino;

  /// Camada por cima da partida (a Escola desenha aqui os destaques e os balões).
  final Widget? camada;

  @override
  State<PartidaTela> createState() => _PartidaTelaState();
}

class _PartidaTelaState extends State<PartidaTela> {
  /// Mesa da partida: feita direto no app (Flutter), sem página web.
  /// As duas têm os mesmos métodos (desenhar, widget, toques, fechar) e mandam as mesmas jogadas.
  late final _mesa = MesaNativa(aoEvento: _evento, aoPronto: () {});
  String? _pid;
  String? _erroInicio;
  Map<String, dynamic>? _ultima;
  Timer? _relogio;
  final _emotes = GlobalKey<EmotesPartidaState>();
  final _fechamento = GlobalKey<AvisoFechamentoState>(); // contagem do fechamento, leilão e "mercado fechado" (só visual)
  bool _ocupado = false;
  bool _fim = false;
  bool _relatorioAberto = false;
  Map<String, dynamic>? _fimDados;
  bool _resultadoAberto = false;

  /// Fase da estratégia na partida corrida: o app mostra o gráfico próprio com as ferramentas de desenho (a mesa fica por baixo).
  bool _estrategia = false;

  /// O relógio e as jogadas pedem ao servidor ao mesmo tempo: descarta a resposta que chega atrasada.
  final _ordem = OrdemRespostas();

  // o que a mesa precisa saber das jogadas já tratadas (no Streamlit vinha do "estado" da sessão)
  int _seqTratada = 0;
  int _seqOk = 0;
  String _erro = '';
  int _seqErro = 0;
  void Function()? _desligarAviso;
  bool _deNovo = false;

  @override
  void initState() {
    super.initState();
    Musica.partidaComecou(); // troca para a trilha de batalha
    // tela cheia durante a partida: some o cabeçalho e a barra de baixo do app e, no celular, as barras do sistema
    WidgetsBinding.instance.addPostFrameCallback((_) => modoJogo.value++);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _iniciar();
  }

  @override
  void dispose() {
    Musica.partidaTerminou();
    _relogio?.cancel();
    _desligarAviso?.call();
    _mesa.fechar();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (modoJogo.value > 0) modoJogo.value--;
      if (modoJogo.value == 0) SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    });
    super.dispose();
  }

  Future<void> _iniciar() async {
    try {
      final sala = widget.salaId;
      final r = sala == null
          ? await widget.api.post(widget.inicio ?? '/trade/solo', widget.corpoInicio ?? {'corrida': widget.corrida})
          : await widget.api.get('/trade/salas/$sala');
      if (mounted) setState(() => _pid = sala ?? r['id']?.toString());
      _aplicar(r);
      _relogio = Timer.periodic(const Duration(seconds: 1), (_) => _consultar());
      if (sala != null) _desligarAviso = ouvirSala(sala, _consultar); // duelo: a jogada do adversário chega na hora
    } catch (e) {
      if (mounted) setState(() => _erroInicio = e.toString());
    }
  }

  /// Endereço da partida no servidor: solo ou sala.
  String get _base => widget.salaId == null ? '/trade/solo/$_pid' : '/trade/salas/$_pid';

  Future<void> _consultar() async {
    if (_pid == null || _fim) return;
    if (_ocupado) {
      _deNovo = true; // aviso chegou no meio de uma consulta: busca de novo assim que ela acabar
      return;
    }
    _ocupado = true;
    final id = _ordem.novo();
    try {
      final r = await widget.api.get(_inc.consulta(_base));
      if (_ordem.aceitar(id)) _aplicar(r); // chegou depois de uma jogada mais nova: o retrato já está velho
    } catch (_) {
      // falha de rede passageira: tenta de novo no próximo segundo
    } finally {
      _ocupado = false;
      if (_deNovo) {
        _deNovo = false;
        _consultar();
      }
    }
  }

  /// Manda o estado do servidor para a mesa desenhar, com o retorno das jogadas já tratadas.
  void _aplicar(Map<String, dynamic> bruta) {
    final em = bruta['emotes'];
    if (em is List) _emotes.currentState?.receber(em); // emotes do adversário (só nas partidas online)
    final r = _inc.aplicar(bruta); // resposta completa (junta a cauda dos candles / reaproveita o estado sem mudança)
    if (r == null) return; // não encaixou: descarta; a próxima consulta pede o estado completo
    if (r['estado'] == 'cancelada') {
      _relogio?.cancel();
      if (mounted) setState(() => _erroInicio = 'A partida foi cancelada.');
      return;
    }
    final tela = r['tela'];
    if (tela is Map) {
      final args = Map<String, dynamic>.from(tela);
      args['seq0'] = _seqTratada;
      args['ok_seq'] = _seqOk;
      args['erro'] = _erro;
      args['erro_seq'] = _seqErro;
      args['som'] = Som.ligado.value; // o botão de som de Configurações vale também dentro da mesa
      _ultima = args;
      _mesa.desenhar(args);
      _fechamento.currentState?.atualizar(args);
      final est = r['fase'] == 'analise' && args['corrida'] == true; // pela fase da partida: no fim a tela também vem como "analise"
      if (est != _estrategia) _mesa.toques(!est);
      if (mounted && (est || est != _estrategia)) setState(() => _estrategia = est);
    }
    if (r['fim'] != null && !_fim) {
      _fim = true;
      _fimDados = (r['fim'] as Map).cast<String, dynamic>();
      _relogio?.cancel();
      if (widget.aoFimTreino != null) {
        if (mounted) setState(() {});
        widget.aoFimTreino!(_fimDados!);
        return;
      }
      Tour.evento('partida'); // tour guiado: partida terminada
      saldoMudou.value++; // T\$ do resultado já no topo e na Home, sem precisar atualizar a tela
      if (mounted) setState(() {});
      final tr = _fimDados?['trofeus'];
      if (tr is Map && mounted && !ResultadoPartida.temAdversario(_fimDados!)) {
        // partida online: primeiro a tela de troféus (vitória/derrota e a barra da divisão), depois o relatório
        ResultadoTrofeusTela.abrir(context, tr, api: widget.api).then((_) {
          if (mounted) _abrirResultado();
        });
        return;
      }
      _abrirResultado();
    }
  }

  void _redesenhar() {
    final a = _ultima;
    if (a == null) return;
    a['seq0'] = _seqTratada;
    a['ok_seq'] = _seqOk;
    a['erro'] = _erro;
    a['erro_seq'] = _seqErro;
    _mesa.desenhar(a);
  }

  /// Jogadas que a mesa manda (mesmos eventos que ela mandava ao Streamlit).
  Future<void> _evento(Map<String, dynamic> v) async {
    final seq = (v['seq'] as num?)?.toInt() ?? 0;
    final ev = v['evento'];
    if (_pid == null) return;
    if (ev == 'tempos') {
      if (mounted && _ultima?['vivo'] == true) abrirTemposVivo(context, widget.api, _base); // Ao vivo: gráfico de contexto em outros tempos, só para olhar
      return;
    }
    if (ev == 'motivo') {
      // "Por que entrou?": só para o Mentor; falhar não atrapalha a partida
      widget.api.post('$_base/motivo', {'motivo': (v['dados'] as Map?)?['motivo']}).catchError((_) => <String, dynamic>{});
      return;
    }
    if (ev == 'emotes') {
      _emotes.currentState?.alternar(); // o botão fica no meio da barra da mesa; a lista abre no lugar da boleta
      return;
    }
    if (ev == 'voltar' || ev == 'ranking') {
      if (mounted) Navigator.of(context).maybePop();
      return;
    }
    if (ev != 'confirmar' && ev != 'acao' && ev != 'setup') {
      await _consultar(); // tempo, próxima etc.: o servidor anda sozinho pelo relógio
      return;
    }
    _ocupado = true;
    final id = _ordem.novo();
    try {
      final Map<String, dynamic> r;
      if (ev == 'confirmar') {
        final plano = (v['plano'] as Map?) ?? {'direcao': v['direcao'], 'tipo': v['tipo']};
        r = await widget.api.post('$_base/estrategia', {'direcao': plano['direcao'], 'tipo': plano['tipo']});
        _seqOk = seq;
      } else if (ev == 'setup') {
        // decisão da janela do setup (entrar/recusar): quem vale é o servidor, com o prazo dele
        r = await widget.api.post('$_base/setup', {'acao': (v['dados'] as Map?)?['acao'], 'q': (v['dados'] as Map?)?['q']});
      } else {
        r = await widget.api.post('$_base/acao', {'dados': v['dados'] ?? {}});
      }
      _erro = '';
      _seqTratada = seq;
      if (_ordem.aceitar(id)) _aplicar(r);
    } catch (e) {
      _erro = mensagemErroMesa(e);
      _seqErro = seq;
      _seqTratada = seq;
      _redesenhar();
    } finally {
      _ocupado = false;
    }
  }

  /// Resultado da partida no app (ativo revelado, pontos, gráfico real com os desenhos ✔/✖). O relatório completo fica a um toque.
  /// Maior lucro numa partida: a faixa "Novo recorde!" aparece por cima da tela de resultado.
  void _verRecordeLucro(Map<String, dynamic> f) {
    final pnl = ((((f['resultado'] as Map?)?['fin'] as Map?)?['pnl']) as num?)?.toDouble() ?? 0;
    if (pnl <= 0) return;
    Recordes.bater(Recordes.lucroPartida, pnl).then((bateu) {
      if (!bateu) return;
      Future.delayed(const Duration(milliseconds: 1800), () {
        if (mounted) mostrarRecorde(context, 'Maior lucro numa partida', ResultadoPartida.moeda(pnl, sinal: true));
      });
    });
  }

  Future<void> _abrirResultado() async {
    final f = _fimDados, tela = _ultima;
    if (f == null || tela == null || _resultadoAberto || !mounted) return;
    _resultadoAberto = true;
    _verRecordeLucro(f);
    final solo = widget.salaId == null;
    if (ResultadoPartida.temAdversario(f)) {
      // duelo: VITÓRIA / EMPATE / DERROTA com lucro, pontos, troféus, adversário e operações; a análise completa fica a um toque
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (ctx) => ResultadoPartidaTela(
          r: ResultadoPartida.de(f, tela),
          continuar: () => Navigator.of(ctx).pop(),
          fim: f,
          tela: tela,
          api: widget.api,
          voltarAoMenu: () {
            Navigator.of(ctx).pop();
            Navigator.of(context).maybePop();
          },
          jogarNovamente: () {
            Navigator.of(ctx).pop();
            _jogarNovamente(solo);
          },
        ),
      ));
      _resultadoAberto = false;
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (ctx) => RelatorioTela(
        fim: f,
        tela: tela,
        aoCompleto: _abrirRelatorio,
        rotuloAcao: solo ? 'Jogar de novo' : 'Voltar ao Trade Battle',
        acao: () {
          Navigator.of(ctx).pop();
          if (solo) {
            Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => _novaSolo()));
          } else {
            Navigator.of(context).maybePop();
          }
        },
      ),
    ));
    _resultadoAberto = false;
  }

  /// Outra partida solo igual a esta: no modo Ao vivo repete a mesma moeda; no Desafio do dia e no treino comum, o mesmo de sempre.
  PartidaTela _novaSolo() => widget.inicio == '/trade/vivo'
      ? PartidaTela(api: widget.api, inicio: widget.inicio, corpoInicio: widget.corpoInicio)
      : PartidaTela(api: widget.api, corrida: widget.corrida);

  final _inc = EstadoIncremental(); // consulta incremental: só o que mudou vem do servidor

  /// Solo: outra partida de treino. Online: volta a procurar adversário (a busca abre na hora, como no BATALHAR).
  void _jogarNovamente(bool solo) {
    if (!mounted) return;
    final corrida = solo ? widget.corrida : (_ultima?['vivo'] == true ? 'vivo' : 'rapida'); // online: Replay de 15 minutos ou Ao vivo, o mesmo modo que acabou
    if (solo) {
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => _novaSolo()));
      return;
    }
    Route<void> partida(String id) => MaterialPageRoute<void>(builder: (_) => PartidaTela(api: widget.api, salaId: id));
    // a mesma busca do BATALHAR (arena com portal), não a tela antiga de fila
    Navigator.of(context).pushReplacement(PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (_, __, ___) => PortalBatalhaTela(
            api: widget.api,
            rota: '/trade/fila',
            confronto: (id) => '/trade/salas/$id/confronto',
            abrir: partida,
            entrar: () => widget.api.post('/trade/fila', {'corrida': corrida})),
        transitionsBuilder: (_, a, __, filho) => FadeTransition(opacity: a, child: filho)));
  }

  Future<void> _abrirRelatorio() async {
    if (_pid == null || _relatorioAberto) return;
    Map<String, dynamic>? dados;
    try {
      dados = ((await widget.api.get('$_base/relatorio'))['dados'] as Map?)?.cast<String, dynamic>();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      return;
    }
    if (!mounted || dados == null) return;
    final d = dados;
    _relatorioAberto = true;
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(10),
        child: Stack(
          children: [
            Container(
              height: MediaQuery.of(ctx).size.height * 0.86,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: const Color(0xFF5C9AFF), width: 2),
                gradient: const RadialGradient(
                  center: Alignment.topCenter,
                  radius: 1.2,
                  colors: [Color(0xFF2A579E), Color(0xFF122E58), Color(0xFF0D0A33)],
                  stops: [0, 0.45, 1],
                ),
                boxShadow: const [BoxShadow(color: Color(0x8C5C9AFF), blurRadius: 30)],
              ),
              child: ClipRRect(borderRadius: BorderRadius.circular(20), child: RelatorioCompleto(dados: d)),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: Material(
                color: const Color(0xFF2F6FD6),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Color(0xFF9CBFFF), width: 2)),
                child: IconButton(
                  tooltip: 'Fechar',
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    _relatorioAberto = false;
  }

  @override
  Widget build(BuildContext context) {
    if (_erroInicio != null) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.info_outline, size: 48, color: Color(0xFFFFC93C)),
                const SizedBox(height: 12),
                Text(_erroInicio!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, color: Colors.white)),
                const SizedBox(height: 16),
                FilledButton(onPressed: () => Navigator.of(context).maybePop(), child: const Text('Voltar')),
              ],
            ),
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          Positioned.fill(child: SafeArea(child: _mesa.widget())),
          if (widget.salaId != null && _pid != null && !_fim)
            Positioned.fill(child: SafeArea(child: EmotesPartida(key: _emotes, api: widget.api, base: _base, lugar: _mesa.sobreBoleta))),
          if (widget.aoFimTreino == null) Positioned.fill(child: SafeArea(child: AvisoFechamento(key: _fechamento))),
          if (_estrategia && _ultima != null && _pid != null)
            Positioned.fill(
              child: EstrategiaView(
                api: widget.api,
                base: _base,
                args: _ultima!,
                // a resposta da estratégia é a mais nova: qualquer consulta que estava no ar (e voltaria com a fase velha, "análise") é descartada
                aoResponder: (r) {
                  _ordem.novo();
                  _aplicar(r);
                },
                aoVoltar: () => Navigator.of(context).maybePop(),
              ),
            ),
          if (_pid == null) const Positioned.fill(child: _Carregando()),
          if (widget.camada != null) Positioned.fill(child: widget.camada!),
        ],
      ),
    );
  }
}

/// Espera da partida: candles que sobem e descem em onda enquanto o servidor sorteia o gráfico.
/// Se passar de 6 s, explica que o servidor está acordando (o grátis dorme quando ninguém usa).
class _Carregando extends StatefulWidget {
  const _Carregando();

  @override
  State<_Carregando> createState() => _CarregandoState();
}

class _CarregandoState extends State<_Carregando> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  Timer? _t, _dicaT;
  bool _demorando = false;
  late int _dica = Random().nextInt(dicasCarregando.length);
  final _inicio = DateTime.now();

  /// O confronto que o portal acabou de mostrar (você x adversário): o VS continua aqui enquanto o gráfico carrega.
  final Map<String, dynamic>? _vs = confrontoAtual;

  @override
  void initState() {
    super.initState();
    confrontoAtual = null; // vale só para esta partida
    _t = Timer(const Duration(seconds: 6), () {
      if (mounted) setState(() => _demorando = true);
    });
    _dicaT = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted) setState(() => _dica = (_dica + 1) % dicasCarregando.length);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    _t?.cancel();
    _dicaT?.cancel();
    super.dispose();
  }

  /// Porcentagem do carregamento: anda rápido no começo e vai devagar até 95% (o servidor não diz quanto falta; some quando chega).
  int _pct() {
    final s = DateTime.now().difference(_inicio).inMilliseconds / 1000;
    return (95 * (1 - exp(-s / (_demorando ? 12 : 2.5)))).round().clamp(1, 95);
  }

  @override
  Widget build(BuildContext context) {
    const verde = Color(0xFF26D07C);
    return Stack(fit: StackFit.expand, children: [
      // fundo: a arena escurecida, azul de um lado e vermelho do outro
      const ColoredBox(color: Color(0xFF070B22)),
      Opacity(opacity: 0.45, child: Image.asset('assets/batalha/fbat_arena.webp', fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox())),
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [Color(0x660C2A6E), Color(0x00070B22), Color(0x665A0D22)]),
        ),
      ),
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x55070B22), Color(0xCC070B22), Color(0xF2070B22)], stops: [0, 0.5, 1]),
        ),
      ),
      Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_vs != null) ...[_confronto(_vs), const SizedBox(height: 18)],
              // gráfico ao vivo: candles nascem à direita, o último se forma tremendo e o gráfico anda para a esquerda
              AnimatedBuilder(
                animation: _c,
                builder: (_, __) => CustomPaint(key: const Key('carregando_candles'), size: const Size(230, 96), painter: _CandlesVivos(DateTime.now().difference(_inicio).inMilliseconds / 1000)),
              ),
              const SizedBox(height: 16),
              Text.rich(
                const TextSpan(children: [
                  TextSpan(text: 'Preparando o '),
                  TextSpan(text: 'gráfico', style: TextStyle(color: verde)),
                  TextSpan(text: '…'),
                ]),
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white),
                semanticsLabel: 'Preparando o gráfico…',
              ),
              const SizedBox(height: 12),
              AnimatedBuilder(
                animation: _c,
                builder: (_, __) {
                  final p = _pct();
                  return SizedBox(
                    width: 250,
                    child: Column(children: [
                      Container(
                        height: 14,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), color: const Color(0xFF0B1433), border: Border.all(color: const Color(0xFF2A4BA8))),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: p / 100,
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                gradient: const LinearGradient(colors: [Color(0xFF14B86A), Color(0xFF3CF29A)]),
                                boxShadow: [BoxShadow(color: verde.withValues(alpha: 0.7), blurRadius: 10)],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text('$p%', key: const Key('carregando_pct'), style: const TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w900, fontSize: 15, color: Colors.white)),
                    ]),
                  );
                },
              ),
              const SizedBox(height: 10),
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 34, height: 1, color: const Color(0xFF2A4BA8)),
                const SizedBox(width: 10),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 400),
                  child: Text(
                    _demorando ? 'O servidor está acordando. Na primeira partida do dia\npode levar até 1 minuto.' : 'Sorteando um gráfico real da B3.',
                    key: ValueKey(_demorando),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13.5, height: 1.35, color: Color(0xFFC8D6EE)),
                  ),
                ),
                const SizedBox(width: 10),
                Container(width: 34, height: 1, color: const Color(0xFF2A4BA8)),
              ]),
              const SizedBox(height: 22),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 24),
                padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
                decoration: ShapeDecoration(
                  gradient: const LinearGradient(colors: [Color(0xE6102A6A), Color(0xE60A1640)]),
                  shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Color(0xFF3D6CF0), width: 1.5)),
                ),
                child: Row(children: [
                  const Icon(Icons.lightbulb_rounded, color: Color(0xFFFFD76A), size: 26),
                  Container(width: 1, height: 34, margin: const EdgeInsets.symmetric(horizontal: 12), color: const Color(0xFF3D6CF0)),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 350),
                      child: Text.rich(
                        TextSpan(children: [
                          const TextSpan(text: 'Dica: ', style: TextStyle(color: Color(0xFFFFD76A), fontWeight: FontWeight.w900)),
                          TextSpan(text: dicasCarregando[_dica]),
                        ]),
                        key: ValueKey('dica$_dica'),
                        semanticsLabel: 'Dica: ${dicasCarregando[_dica]}',
                        style: const TextStyle(fontSize: 13, height: 1.3, color: Color(0xFFE3EEFF), fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ]),
              ),
            ],
          ),
        ),
      ),
    ]);
  }

  /// Você x adversário, com o VS no meio balançando (a mesma cena do portal, sem o corte para uma tela vazia).
  Widget _confronto(Map<String, dynamic> c) {
    final voce = (c['voce'] as Map?) ?? const {};
    final adv = ((c['adversarios'] as List?)?.whereType<Map>().firstOrNull) ?? const {};
    final larg = min(MediaQuery.sizeOf(context).width * 0.3, 130.0);
    Widget lado(Map j, bool azul) => SizedBox(
          width: larg + 10,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Medalhao(largura: larg, azul: azul, foto: imagemAvatar(j['avatar_img']), vip: temVip(j['avatar_img'])),
            Text('${j['nome'] ?? ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(color: azul ? const Color(0xFF3FB6FF) : const Color(0xFFFF4D63), blurRadius: 10)])),
            const SizedBox(height: 3),
            const Row(mainAxisSize: MainAxisSize.min, children: [
              DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: Color(0xFF26D07C)), child: SizedBox(width: 7, height: 7)),
              SizedBox(width: 5),
              Text('ONLINE', style: TextStyle(fontSize: 10.5, letterSpacing: 0.8, fontWeight: FontWeight.w800, color: Color(0xFF9FB4DA))),
            ]),
          ]),
        );
    return Row(key: const Key('carregando_vs'), mainAxisSize: MainAxisSize.min, children: [
      lado(voce, true),
      AnimatedBuilder(
        animation: _c,
        builder: (_, ch) => Transform.scale(scale: 1 + 0.08 * sin(_c.value * 2 * pi), child: ch),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 6),
          child: Text('VS',
              style: TextStyle(fontSize: 40, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: Color(0xFFFFD34D), shadows: [Shadow(color: Color(0xFF3FB6FF), blurRadius: 14, offset: Offset(-3, 0)), Shadow(color: Color(0xFFFF4D63), blurRadius: 14, offset: Offset(3, 0))])),
        ),
      ),
      lado(adv, false),
    ]);
  }
}

/// Erro do servidor numa jogada, em palavras de jogador (o servidor fala a língua das regras; aqui vira aviso de mesa).
String mensagemErroMesa(Object e) {
  final m = '$e'.replaceFirst('Exception: ', '').trim();
  if (m.contains('durante o replay')) return 'Mercado fechado: as ordens só valem com o gráfico andando.';
  if (m.contains('pausa técnica')) return 'Partida em pausa: espere o gráfico voltar a andar.';
  return m;
}


/// Candles "ao vivo" do carregamento: um candle novo nasce a cada 0,45 s à direita, o último se forma (o preço oscila
/// dentro dele) e o gráfico desliza para a esquerda. Tudo sai de uma semente fixa por índice, então não pisca.
class _CandlesVivos extends CustomPainter {
  _CandlesVivos(this.t);
  final double t;
  static const _passo = 0.45, _n = 9;

  static double _r(int i) => (sin(i * 12.9898) * 43758.5453) % 1.0;
  static double _preco(int i) {
    var p = 0.0;
    for (var k = 0; k <= i % 40; k++) {
      p += (_r(k + (i ~/ 40) * 40) - 0.5) * 1.6;
    }
    return p + sin(i / 4) * 1.5;
  }

  @override
  void paint(Canvas c, Size s) {
    final atual = (t / _passo).floor();
    final frac = (t / _passo) - atual;
    final w = s.width / _n;
    final idx = [for (var k = atual - _n + 1; k <= atual; k++) k];
    double abre(int i) => _preco(i - 1);
    double fecha(int i) => _preco(i);
    final forma = abre(atual) + (fecha(atual) - abre(atual)) * frac + sin(t * 18) * 0.35 * (1 - frac);
    var lo = double.infinity, hi = -double.infinity;
    for (final i in idx) {
      final f = i == atual ? forma : fecha(i);
      lo = min(lo, min(abre(i), f) - 0.6);
      hi = max(hi, max(abre(i), f) + 0.6);
    }
    final esc = (s.height - 6) / max(hi - lo, 0.5);
    double y(double v) => s.height - 3 - (v - lo) * esc;
    for (var j = 0; j < idx.length; j++) {
      final i = idx[j];
      final o = abre(i), f = i == atual ? forma : fecha(i);
      final alta = f >= o;
      final cor = alta ? const Color(0xFF26D07C) : const Color(0xFFFF4D6D);
      final x = (j + 0.5) * w;
      final pavio = 0.25 + _r(i + 7) * 0.5;
      final paint = Paint()..color = cor;
      c.drawLine(Offset(x, y(max(o, f) + pavio)), Offset(x, y(min(o, f) - pavio)), paint..strokeWidth = 2);
      final top = y(max(o, f)), bot = max(y(min(o, f)), top + 3);
      final r = RRect.fromRectAndRadius(Rect.fromLTRB(x - w * 0.3, top, x + w * 0.3, bot), const Radius.circular(2));
      c.drawRRect(r, Paint()..color = cor.withValues(alpha: 0.55)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
      c.drawRRect(r, Paint()..color = cor);
    }
  }

  @override
  bool shouldRepaint(_CandlesVivos old) => old.t != t;
}
