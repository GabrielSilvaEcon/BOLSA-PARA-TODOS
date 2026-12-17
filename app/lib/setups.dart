import 'som.dart';
import 'dart:math';

import 'package:flutter/material.dart';

import 'animacoes.dart';
import 'api.dart';
import 'carta_setup.dart';
import 'cartas.dart' show coresRaridade, rotulosRaridade;

/// Setups colecionáveis. Tudo vem do servidor (`GET /setups`): a tela só mostra o que a pessoa conquistou e deixa equipar um.
/// A arte de cada setup mora em assets/setups/<id>/ (o servidor já manda o caminho só quando o arquivo existe); sem arte, entra o
/// espaço provisório, claramente marcado, e nunca uma arte inventada.

/// Ícone provisório de cada setup (desenhado em código até a arte final).
IconData iconeDoSetup(String id) => _iconeDe(id);

IconData _iconeDe(String id) => switch (id) {
      'larry_williams' => Icons.bolt,
      'turtle_trading' => Icons.waves,
      'mark_minervini' => Icons.rocket_launch,
      'martelo' => Icons.vertical_align_bottom,
      'engolfo_alta' => Icons.stacked_bar_chart,
      'estrela_cadente' => Icons.star_border,
      'martelo_invertido' => Icons.vertical_align_top,
      'enforcado' => Icons.vertical_align_bottom,
      'engolfo_baixa' => Icons.stacked_bar_chart,
      'penetracao' => Icons.trending_up,
      'nuvem_negra' => Icons.cloud,
      'harami_alta' => Icons.child_friendly,
      'estrela_manha' => Icons.wb_sunny,
      'estrela_noite' => Icons.nightlight_round,
      'tres_soldados' => Icons.military_tech,
      'tres_corvos' => Icons.flight,
      'ind_mm_cruzamento' => Icons.compare_arrows,
      'ind_ifr' => Icons.speed,
      'ind_tendencia' => Icons.show_chart,
      'ind_vwap' => Icons.balance,
      'ind_volume' => Icons.equalizer,
      'ind_adx' => Icons.fitness_center,
      'ind_macd' => Icons.call_split,
      'ind_obv' => Icons.water_drop,
      'ind_ichimoku' => Icons.cloud_queue,
      'ind_fibonacci' => Icons.architecture,
      'ind_poc' => Icons.align_horizontal_left,
      'ind_gap' => Icons.unfold_more,
      _ => Icons.ssid_chart,
    };

Color _corDe(Map s) => (coresRaridade[s['raridade']] ?? coresRaridade['comum']!).$1;

/// Carta do setup: a arte enviada, ou o espaço provisório (marcado) quando ela ainda não existe ou não carrega.
class SetupCarta extends StatelessWidget {
  const SetupCarta({super.key, required this.setup, this.largura = 150});
  final Map<String, dynamic> setup;
  final double largura;

  /// A carta (frente) com a arte da raridade, o desenho do padrão e os textos do cadastro. Para virar ao toque, use [CartaGirando].
  @override
  Widget build(BuildContext context) => CartaSetup(setup: setup, largura: largura);
}

/// Aviso de setup novo vindo de um baú.
Future<void> revelarSetup(BuildContext context, Map<String, dynamic> setup, {VoidCallback? abrirMeusSetups, String titulo = 'NOVA CARTA DE SETUP!'}) {
  final cor = _corDe(setup);
  Som.tocar('ativar');
  return showDialog<void>(
    context: context,
    barrierColor: const Color(0xE6030A1C),
    builder: (ctx) => Dialog(
      backgroundColor: const Color(0xFF10274A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: cor, width: 1.5)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(titulo, style: TextStyle(color: Color(0xFFFFD76A), fontWeight: FontWeight.w900, fontSize: 16)),
            const SizedBox(height: 12),
            CartaGirando(setup: setup, largura: 230),
            const SizedBox(height: 10),
            Text('${setup['nome']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
            Text(rotulosRaridade[setup['raridade']] ?? '', style: TextStyle(color: cor, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const Text('Com esta carta você já pode usar o setup. Equipe em Meus Setups (até 2) para usar nas partidas X1 e solo.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 12.5)),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: OutlinedButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK'))),
              if (abrirMeusSetups != null) ...[
                const SizedBox(width: 8),
                Expanded(
                    child: FilledButton(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          abrirMeusSetups();
                        },
                        child: const Text('Meus Setups'))),
              ],
            ]),
          ],
        ),
      ),
    ),
  );
}

/// Barra de fragmentos de um setup (anima de `de` até `frag`).
class BarraFragmentos extends StatelessWidget {
  const BarraFragmentos({super.key, required this.frag, required this.custo, this.de, this.cor = const Color(0xFFFFC93C), this.altura = 14});
  final int frag, custo;
  final int? de;
  final Color cor;
  final double altura;

  @override
  Widget build(BuildContext context) {
    final fim = custo <= 0 ? 1.0 : (frag / custo).clamp(0.0, 1.0);
    final ini = custo <= 0 ? fim : ((de ?? frag) / custo).clamp(0.0, 1.0);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: ini, end: fim),
      duration: const Duration(milliseconds: 1100),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => Stack(alignment: Alignment.center, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(altura),
          child: Stack(children: [
            Container(height: altura, color: const Color(0xFF1B2B55)),
            FractionallySizedBox(
              widthFactor: v,
              child: Container(height: altura, decoration: BoxDecoration(gradient: LinearGradient(colors: [cor.withValues(alpha: .75), cor]))),
            ),
          ]),
        ),
        Text('${(v * custo).round().clamp(0, custo)} / $custo', style: TextStyle(fontSize: altura * .72, fontWeight: FontWeight.w900, color: Colors.white, shadows: const [Shadow(blurRadius: 3)])),
      ]),
    );
  }
}

/// Estrelas do nível do setup (só visual) e a barra para o próximo nível.
class NivelSetup extends StatelessWidget {
  const NivelSetup({super.key, required this.s});
  final Map s;
  @override
  Widget build(BuildContext context) {
    final nv = ((s['nivel'] as num?) ?? 1).toInt(), mx = ((s['nivel_max'] as num?) ?? 5).toInt();
    final frag = ((s['frag'] as num?) ?? 0).toInt(), custo = ((s['custo'] as num?) ?? 0).toInt();
    return SizedBox(
      width: 168,
      child: Column(children: [
        Text('${'★' * nv}${'☆' * (mx - nv)}', key: Key('nivel_${s['id']}'), style: const TextStyle(color: Color(0xFFFFC93C), fontSize: 16, letterSpacing: 2)),
        if (nv < mx && custo > 0) BarraFragmentos(frag: frag, custo: custo, de: frag, altura: 12),
      ]),
    );
  }
}

/// O tipo da carta: 'candle' (padrão de candle), 'indicador' ou 'estrategia'.
String tipoCarta(Map s) => s['tipo'] == 'candle' || s['tipo'] == 'indicador' ? '${s['tipo']}' : 'estrategia';

/// Fragmentos que vieram num baú ou numa partida: "+4 fragmentos" e a barra enchendo. Se completou, avisa que liberou.
Future<void> revelarFragmentos(BuildContext context, Map f) {
  final n = ((f['n'] as num?) ?? 0).toInt(), frag = ((f['frag'] as num?) ?? 0).toInt(), custo = ((f['custo'] as num?) ?? 1).toInt();
  final liberou = f['liberou'] == true, subiu = f['subiu_nivel'] == true, dono = f['dono'] == true;
  final nv = ((f['nivel'] as num?) ?? 1).toInt();
  final id = '${f['id']}';
  Som.tocar(liberou ? 'ativar' : 'moeda');
  return showDialog<void>(
    context: context,
    barrierColor: const Color(0xE6030A1C),
    builder: (ctx) => Dialog(
      backgroundColor: const Color(0xFF10274A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Color(0xFFFFC93C), width: 1.5)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(liberou ? '🔓 SETUP LIBERADO!' : subiu ? '⭐ SUBIU PARA O NÍVEL $nv!' : '+$n FRAGMENTO${n == 1 ? '' : 'S'}!', key: const Key('frag_titulo'), style: const TextStyle(color: Color(0xFFFFD76A), fontWeight: FontWeight.w900, fontSize: 20)),
          const SizedBox(height: 12),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: .3, end: 1),
            duration: const Duration(milliseconds: 600),
            curve: Curves.elasticOut,
            builder: (_, v, ch) => Transform.scale(scale: v, child: ch),
            child: Container(
              width: 74,
              height: 74,
              decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF1B2B55), border: Border.all(color: const Color(0xFFFFC93C), width: 2), boxShadow: const [BoxShadow(color: Color(0x88FFC93C), blurRadius: 18)]),
              child: Icon(_iconeDe(id), color: Colors.white, size: 38),
            ),
          ),
          const SizedBox(height: 10),
          Text('${f['nome'] ?? id}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
          const SizedBox(height: 10),
          if (liberou)
            const Text('Você juntou todos os fragmentos! Equipe em Meus Setups e use nas partidas X1.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70))
          else ...[
            if (dono) Text('${'★' * nv}', style: const TextStyle(color: Color(0xFFFFC93C), fontSize: 22, letterSpacing: 3)),
            if (custo > 0) BarraFragmentos(frag: frag, custo: custo, de: subiu ? 0 : (frag - n).clamp(0, custo), altura: 18),
            const SizedBox(height: 6),
            Text(custo - frag <= 0 ? (dono ? 'Nível máximo! Moldura de lenda.' : '') : dono ? 'Faltam ${custo - frag} para o nível ${nv + 1}!' : 'Faltam ${custo - frag} para liberar!', style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700)),
          ],
          const SizedBox(height: 14),
          SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Continuar'))),
        ]),
      ),
    ),
  );
}

/// "Meus Setups": as cartas de setup que a pessoa tem, as características de cada uma e quais estão equipadas (até 2; valem sozinhas nas partidas X1 e solo).
class SetupsTela extends StatefulWidget {
  const SetupsTela({super.key, required this.api});
  final Api api;

  @override
  State<SetupsTela> createState() => _SetupsTelaState();
}

class _SetupsTelaState extends State<SetupsTela> {
  Map<String, dynamic>? _d;
  String? _erro;
  String? _salvando;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.api.get('/setups');
      if (mounted) setState(() => _d = r);
    } catch (e) {
      if (mounted) setState(() => _erro = 'Não foi possível carregar seus setups agora.');
    }
  }

  bool get _liberados => _d?['todos_liberados'] == true;
  int get _limite => ((_d?['limite'] as num?) ?? 3).toInt();
  int get _nEquipados => (_d?['equipados'] as List? ?? []).length;

  bool _segurou = false; // depois de segurar 2 s a carta abre o verso; o toque que vem ao soltar não pode também equipar

  /// Toque na carta: ela entra (ou sai) dos setups em uso. No limite, avisa em vez de falhar calado.
  Future<void> _alternar(Map<String, dynamic> s) async {
    if (_segurou) {
      _segurou = false;
      return;
    }
    final equipado = s['equipado'] == true;
    await _equipar('${s['id']}', tirar: equipado);
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 2), content: Text(equipado ? '${s['nome']} saiu dos setups em uso.' : '${s['nome']} agora é um setup em uso.')));
  }

  Future<void> _equipar(String id, {bool tirar = false}) async {
    if (_salvando != null) return;
    setState(() => _salvando = id);
    try {
      await widget.api.post(tirar ? '/setups/desequipar' : '/setups/equipar', {'id': id});
      await _carregar();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().contains('Desequipe') ? 'Você já está usando $_limite setups. Desequipe um para equipar outro.' : 'Não foi possível salvar agora. Tente de novo.')));
      }
    } finally {
      if (mounted) setState(() => _salvando = null);
    }
  }

  void _detalhe(Map<String, dynamic> s, {bool verso = false}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF10274A),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          final atual = (_d?['itens'] as List? ?? []).cast<Map>().firstWhere((x) => x['id'] == s['id'], orElse: () => s);
          final equipado = atual['equipado'] == true;
          final cheio = !equipado && _nEquipados >= _limite;
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: .9,
            maxChildSize: .95,
            builder: (_, rolagem) => ListView(
              controller: rolagem,
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
              children: [
                Center(child: CartaGirando(setup: {...s, 'equipado': equipado}, largura: min(340.0, MediaQuery.of(context).size.width - 56), inicialVerso: verso)),
                const SizedBox(height: 12),
                Text('${s['nome']}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 20)),
                Text(rotulosRaridade[s['raridade']] ?? '', textAlign: TextAlign.center, style: TextStyle(color: _corDe(s), fontWeight: FontWeight.w800)),
                if ('${s['resumo']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text('${s['resumo']}', style: const TextStyle(color: Colors.white70, height: 1.35))),
                if ('${s['fonte_regra'] ?? ''}'.isNotEmpty)
                  Padding(padding: const EdgeInsets.only(top: 8), child: Text('${s['fonte_regra']}', style: const TextStyle(color: Colors.white54, fontStyle: FontStyle.italic, fontSize: 11.5, height: 1.3))),
                _bloco('Como entra', [if ('${(s['regra'] as Map)['compra']}'.isNotEmpty) 'Compra: ${(s['regra'] as Map)['compra']}', if ('${(s['regra'] as Map)['venda']}'.isNotEmpty) 'Venda: ${(s['regra'] as Map)['venda']}']),
                _bloco('Características', (s['caracteristicas'] as List).map((e) => '$e').toList()),
                _bloco('Indicadores', (s['indicadores'] as List).map((e) => '$e').toList()),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _salvando != null || cheio
                      ? null
                      : () async {
                          await _equipar('${s['id']}', tirar: equipado);
                          set(() {});
                        },
                  child: Text(equipado ? 'DESEQUIPAR' : (cheio ? 'DESEQUIPE UM SETUP PRIMEIRO' : 'USAR ESTE SETUP')),
                ),
                const SizedBox(height: 6),
                Text(_liberados
                    ? 'Você pode usar até $_limite setups ao mesmo tempo. Eles são usados automaticamente nas partidas X1 e solo, sem escolher antes de cada partida.'
                    : 'Você pode usar até $_limite setups ao mesmo tempo, só os das cartas que você tem. Eles são usados automaticamente nas partidas X1 e solo, sem escolher antes de cada partida.',
                    textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 11.5)),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _bloqueado(Map b) {
    final aberto = b['aberto'] == true;
    final cor = _corDe(b);
    final frag = ((b['frag'] as num?) ?? 0).toInt(), custo = ((b['custo'] as num?) ?? 1).toInt();
    return Opacity(
      opacity: aberto ? 1 : .6,
      child: Container(
        key: Key('bloq_${b['id']}'),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0xFF10274A), borderRadius: BorderRadius.circular(14), border: Border.all(color: cor.withValues(alpha: .7))),
        child: Row(children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF1B2B55), border: Border.all(color: cor, width: 1.5)),
            child: Icon(aberto ? _iconeDe('${b['id']}') : Icons.lock_rounded, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text('${b['nome']}', overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15))),
                const SizedBox(width: 6),
                Text(rotulosRaridade[b['raridade']] ?? '', style: TextStyle(color: cor, fontWeight: FontWeight.w800, fontSize: 12)),
              ]),
              const SizedBox(height: 6),
              if (aberto)
                BarraFragmentos(frag: frag, custo: custo, cor: cor)
              else
                Text('🔒 Chegue à liga ${b['liga_nome']} para os fragmentos começarem a cair', style: const TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w700)),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _bloco(String titulo, List<String> linhas) {
    if (linhas.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(titulo.toUpperCase(), style: const TextStyle(color: Color(0xFFFFD76A), fontWeight: FontWeight.w900, fontSize: 12, letterSpacing: .8)),
        const SizedBox(height: 4),
        for (final l in linhas) Padding(padding: const EdgeInsets.only(top: 3), child: Text('• $l', style: const TextStyle(color: Colors.white, height: 1.3))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final itens = (d?['itens'] as List? ?? []).cast<Map>().map((m) => m.cast<String, dynamic>()).toList();
    final total = ((d?['total'] as num?) ?? 0).toInt();
    final bloq = (d?['bloqueados'] as List? ?? []).cast<Map>();
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(backgroundColor: const Color(0xFF0C192E), title: const Text('Meus Setups')),
      body: _erro != null
          ? Center(child: Text(_erro!, style: const TextStyle(color: Colors.white70)))
          : d == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(_liberados ? '${itens.length} setups disponíveis · $_nEquipados/$_limite equipados' : '${itens.length} de $total setups liberados · $_nEquipados/$_limite equipados', style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(
                        _liberados
                            ? 'Por enquanto todos os setups estão liberados: escolha até 2 para serem monitorados em tempo real nas suas partidas X1 e solo.'
                            : 'Junte fragmentos nos baús e vencendo partidas online para liberar setups novos. Cada liga abre setups mais fortes. Equipe até 2 para serem monitorados nas suas partidas X1 e solo.',
                        style: const TextStyle(color: Colors.white54, fontSize: 12.5)),
                    const SizedBox(height: 6),
                    const Text('Toque numa carta para usar (ou tirar) o setup. Segure por 2 segundos para virar a carta e ver o verso e os detalhes.', style: TextStyle(color: Color(0xFFFFD76A), fontSize: 12.5, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 14),
                    if (itens.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(color: const Color(0xFF10274A), borderRadius: BorderRadius.circular(14)),
                        child: const Text('Você ainda não tem nenhuma carta de setup. Abra baús na Loja para tentar.', style: TextStyle(color: Colors.white70)),
                      )
                    else
                      Wrap(
                        spacing: 14,
                        runSpacing: 18,
                        alignment: WrapAlignment.center,
                        children: [
                          for (final (i, s) in itens.indexed)
                            Entrada(
                              ordem: i,
                              child: Pressionavel(
                              aoTocar: () => _alternar(s),
                              child: SegurarPara(
                              aoSegurar: () {
                                _segurou = true;
                                _detalhe(s, verso: true);
                              },
                              child: Column(children: [
                                Stack(children: [
                                  SetupCarta(setup: s, largura: 168),
                                  if (s['equipado'] == true)
                                    Positioned(
                                        top: 6,
                                        left: 6,
                                        child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(color: const Color(0xFF2EE59D), borderRadius: BorderRadius.circular(8)),
                                            child: const Text('EM USO', style: TextStyle(color: Color(0xFF04281a), fontWeight: FontWeight.w900, fontSize: 10)))),
                                ]),
                                const SizedBox(height: 6),
                                Text('${s['nome']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                                if (s['nivel'] != null) NivelSetup(s: s),
                              ]),
                              ),
                              ),
                            ),
                        ],
                      ),
                    if (!_liberados && bloq.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      const Text('PARA LIBERAR', style: TextStyle(color: Color(0xFFFFD76A), fontWeight: FontWeight.w900, letterSpacing: .8)),
                      const SizedBox(height: 8),
                      for (final b in bloq) _bloqueado(b),
                    ],
                  ],
                ),
    );
  }
}


/// Escolha dos setups da partida (pop-up "Escolher setup"): as cartas com filtros, o detalhe da carta (direção, região, condições, stop e alvo)
/// e o botão de confirmar. Vale até o limite de espaços (2); o que for confirmado entra sozinho nas partidas X1 e solo, sem escolher a cada partida.
/// `aoMudar` recebe a lista nova do servidor.
Future<void> escolherSetups(BuildContext context, Api api, {Map<String, dynamic>? inicial, void Function(Map<String, dynamic> novo)? aoMudar}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _EscolhaSetups(api: api, inicial: inicial, aoMudar: aoMudar),
  );
}

class _EscolhaSetups extends StatefulWidget {
  const _EscolhaSetups({required this.api, this.inicial, this.aoMudar});
  final Api api;
  final Map<String, dynamic>? inicial;
  final void Function(Map<String, dynamic> novo)? aoMudar;

  @override
  State<_EscolhaSetups> createState() => _EscolhaSetupsState();
}

class _EscolhaSetupsState extends State<_EscolhaSetups> {
  Map<String, dynamic>? _d;
  Set<String> _sel = {}; // o que o jogador marcou (só vale ao confirmar)
  String? _foco; // a carta aberta no detalhe
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    _aplicar(widget.inicial);
    _recarregar();
  }

  void _aplicar(Map<String, dynamic>? d) {
    _d = d;
    if (d != null && _sel.isEmpty) {
      _sel = {for (final x in (d['itens'] as List? ?? const []).cast<Map>()) if (x['equipado'] == true) '${x['id']}'};
    }
  }

  Future<void> _recarregar() async {
    try {
      final r = await widget.api.get('/setups');
      if (mounted) setState(() => _aplicar(r));
    } catch (_) {}
  }

  int get _limite => ((_d?['limite'] as num?) ?? 3).toInt();
  List<Map<String, dynamic>> get _itens => ((_d?['itens'] as List?) ?? const []).cast<Map>().map((m) => m.cast<String, dynamic>()).toList();

  /// Obrigatório: 1 padrão de candle + 1 estratégia + 1 indicador.
  bool get _completo {
    final tipos = {for (final i in _itens) '${i['id']}': tipoCarta(i)};
    return ['candle', 'estrategia', 'indicador'].every((t) => _sel.where((x) => tipos[x] == t).length == 1);
  }

  bool _segurou = false; // depois de segurar 2 s abre o verso; o toque que vem ao soltar não pode também marcar a carta

  /// Segurar a carta por 2 segundos: abre a carta virada no verso (nome, como funciona e SEU DESEMPENHO). Tocar nela volta para a frente.
  Future<void> _verVerso(Map<String, dynamic> s) async {
    _segurou = true;
    await showDialog<void>(
      context: context,
      barrierColor: const Color(0xE6030A1C),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          CartaGirando(setup: s, largura: min(340.0, MediaQuery.of(ctx).size.width - 64), inicialVerso: true),
          const SizedBox(height: 10),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Fechar')),
        ]),
      ),
    );
  }

  void _tocar(Map<String, dynamic> s) {
    if (_segurou) {
      _segurou = false;
      return;
    }
    final id = '${s['id']}';
    setState(() {
      _foco = id;
      if (_sel.contains(id)) {
        _sel.remove(id);
      } else {
        final tipo = tipoCarta(s);
        _sel.removeWhere((x) => _itens.any((i) => '${i['id']}' == x && tipoCarta(i) == tipo));   // 1 de cada tipo: escolher outro do mesmo tipo troca o anterior
        _sel.add(id);
      }
    });
  }

  Future<void> _confirmar() async {
    if (_salvando) return;
    setState(() => _salvando = true);
    try {
      var r = _d ?? const <String, dynamic>{};
      final atuais = {for (final x in _itens) if (x['equipado'] == true) '${x['id']}'};
      for (final id in atuais.difference(_sel)) {
        r = await widget.api.post('/setups/desequipar', {'id': id}); // primeiro tira, para sempre haver espaço
      }
      for (final id in _sel.difference(atuais)) {
        r = await widget.api.post('/setups/equipar', {'id': id});
      }
      widget.aoMudar?.call(r);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() => _salvando = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Não foi possível salvar agora. Tente de novo.')));
      }
    }
  }

  final _pag = PageController(viewportFraction: 0.56);
  double _pagina = 0;

  @override
  void dispose() {
    _pag.dispose();
    super.dispose();
  }

  // Pop-up "Meus Setups" (referência 6440): cabeçalho, contador de equipados, carrossel das cartas, dica e botão.
  @override
  Widget build(BuildContext context) {
    final lista = _itens;
    return Container(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF14284F), Color(0xFF0A1530)]),
        border: Border.all(color: const Color(0xFF3B6FD0), width: 2),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(padding: const EdgeInsets.fromLTRB(18, 16, 12, 0), child: _cabecalho()),
          Padding(padding: const EdgeInsets.fromLTRB(14, 12, 14, 0), child: _contador()),
          const SizedBox(height: 14),
          SizedBox(
            height: min(400.0, MediaQuery.of(context).size.height * 0.46),
            child: _d == null
                ? const Center(child: CircularProgressIndicator())
                : lista.isEmpty
                    ? const Center(child: Text('Você ainda não tem cartas de setup.', style: TextStyle(color: Color(0xFFB9D0F5))))
                    : NotificationListener<ScrollNotification>(
                        onNotification: (_) {
                          if (_pag.hasClients && _pag.page != null) setState(() => _pagina = _pag.page!);
                          return false;
                        },
                        child: PageView.builder(
                          controller: _pag,
                          itemCount: lista.length,
                          itemBuilder: (ctx, i) {
                            final d = (i - _pagina).abs().clamp(0.0, 1.0);
                            final st = lista[i];
                            return Transform.scale(
                              scale: 1 - d * 0.12,
                              child: Opacity(
                                opacity: 1 - d * 0.35,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 6),
                                  child: _CartaEscolha(setup: st, marcado: _sel.contains('${st['id']}'), foco: _foco == '${st['id']}', aoTocar: () => _tocar(st), aoSegurar: () => _verVerso(st)),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
          if (lista.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < lista.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: _pagina.round() == i ? 18 : 7,
                    height: 7,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(9), color: _pagina.round() == i ? const Color(0xFF4FC3FF) : const Color(0x554FC3FF)),
                  ),
              ]),
            ),
          Padding(padding: const EdgeInsets.fromLTRB(14, 12, 14, 0), child: _dica()),
          Padding(padding: const EdgeInsets.fromLTRB(24, 14, 24, 14), child: _botao()),
        ])),
      ),
    );
  }

  Widget _cabecalho() => Row(children: [
        const Icon(Icons.style_rounded, size: 40, color: Color(0xFF4FC3FF)),
        const SizedBox(width: 12),
        const Expanded(child: Text('Meus Setups', style: TextStyle(fontFamily: 'Baloo2', fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white))),
        GestureDetector(
          onTap: () => Navigator.of(context).pop(),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF1A2E58), border: Border.all(color: const Color(0xFF3B6FD0), width: 2)),
            child: const Icon(Icons.close_rounded, color: Colors.white, size: 26),
          ),
        ),
      ]);

  Widget _contador() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), color: const Color(0x660A1632), border: Border.all(color: const Color(0x333FA8FF))),
        child: Row(children: [
          const Icon(Icons.style_outlined, color: Color(0xFFB9D0F5), size: 26),
          const SizedBox(width: 8),
          Text('${_sel.length} / $_limite', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF3DDC84))),
          const SizedBox(width: 6),
          const Text('equipados', style: TextStyle(fontSize: 15, color: Color(0xFFCFE3FF))),
          Container(width: 1.5, height: 30, margin: const EdgeInsets.symmetric(horizontal: 10), color: const Color(0x55B9D0F5)),
          const Icon(Icons.info_outline_rounded, color: Color(0xFFCFE3FF), size: 22),
          const SizedBox(width: 6),
          const Expanded(
            child: Text('1 candle + 1 estratégia + 1 indicador por partida.', style: TextStyle(fontSize: 12, height: 1.25, color: Color(0xFFCFE3FF))),
          ),
        ]),
      );

  Widget _dica() => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), color: const Color(0x660A1632), border: Border.all(color: const Color(0x333FA8FF))),
        child: const Row(children: [
          Icon(Icons.lightbulb_outline_rounded, size: 32, color: Color(0xFFF7C84A)),
          SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Dica', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Color(0xFFF7C84A))),
              Text('Arraste para o lado e toque numa carta para usar. Segure por 2 segundos para ver o verso.', style: TextStyle(fontSize: 12.5, height: 1.3, color: Color(0xFFCFE3FF))),
            ]),
          ),
        ]),
      );

  Widget _botao() {
    final ativo = !_salvando && _d != null && _completo;
    return GestureDetector(
      onTap: ativo ? _confirmar : null,
      child: Opacity(
        opacity: ativo ? 1 : 0.55,
        child: Container(
          height: 56,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2F6FD8), Color(0xFF173E8A)]),
            border: Border.all(color: const Color(0xFF5BA8FF), width: 2),
            boxShadow: const [BoxShadow(color: Color(0x553FA8FF), blurRadius: 14)],
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _salvando ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.settings_rounded, color: Colors.white, size: 28),
            const SizedBox(width: 10),
            Flexible(child: Text(_completo ? 'Confirmar Setups' : 'Escolha 1 de cada tipo', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white))),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right_rounded, color: Colors.white),
          ]),
        ),
      ),
    );
  }
}

/// Uma carta da grade do "Escolher setup": a carta nova (arte da raridade e desenho do padrão) com a direção e a região embaixo.
/// Borda e brilho na cor do setup quando marcada ou aberta no detalhe; ✓ quando marcada.
class _CartaEscolha extends StatelessWidget {
  const _CartaEscolha({required this.setup, required this.marcado, required this.foco, required this.aoTocar, required this.aoSegurar});
  final Map<String, dynamic> setup;
  final bool marcado, foco;
  final VoidCallback aoTocar, aoSegurar;

  @override
  Widget build(BuildContext context) {
    final roxo = setup['raridade'] == 'epica' || setup['raridade'] == 'lendaria';
    final cor = marcado ? const Color(0xFF2EE59D) : (roxo ? const Color(0xFF9B6BFF) : _hex((setup['cores'] as Map?)?['principal']));
    return GestureDetector(
      onTap: aoTocar,
      behavior: HitTestBehavior.opaque,
      child: SegurarPara(
        aoSegurar: aoSegurar,
        child: LayoutBuilder(builder: (ctx, c) {
          final w = c.maxWidth;
          return Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(cor, const Color(0xFF0A1530), 0.75)!, const Color(0xFF0A1530)]),
              border: Border.all(color: cor, width: 3),
              boxShadow: [BoxShadow(color: cor.withValues(alpha: marcado || foco ? .6 : .25), blurRadius: 16)],
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
              width: w - 22,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
              Stack(children: [
                SetupCarta(setup: setup, largura: w - 22),
                if (marcado)
                  Positioned(
                    top: 4,
                    left: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), color: const Color(0xFF2EE59D)),
                      child: const Text('EM USO', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Color(0xFF04281A))),
                    ),
                  ),
              ]),
              const SizedBox(height: 8),
              Text('${setup['nome']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white)),
              const SizedBox(height: 4),
              Text('${setup['resumo'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, height: 1.25, color: Color(0xFFCFE3FF))),
            ]),
            ),
            ),
          );
        }),
      ),
    );
  }
}

Color _hex(Object? v) {
  final m = RegExp(r'^#([0-9a-fA-F]{6})$').firstMatch('$v');
  return m == null ? const Color(0xFF8FB4F0) : Color(0xFF000000 | int.parse(m.group(1)!, radix: 16));
}
