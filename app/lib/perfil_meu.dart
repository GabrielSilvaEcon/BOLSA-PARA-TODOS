import 'package:flutter/material.dart';

import 'animacoes.dart' show Pressionavel;
import 'api.dart';
import 'colecao.dart' show ColecaoTela;
import 'cla/cla_arte.dart' show BrasaoClan;
import 'cla/cla_inicio.dart' show ClaInicio;
import 'cla/cla_tema.dart' show cargosNome;
import 'conquistas_batalha.dart' show ConquistasBatalhaTela;
import 'conta.dart';
import 'escudo.dart';
import 'grafico_tela.dart' show rotaTelaCheia;
import 'home.dart' show claLiberado, nivelCla;
import 'liga_tela.dart' show abrirLiga;
import 'navegacao.dart' show saldoMudou;
import 'perfil.dart' show EditarPerfilTela;
import 'perfil_pecas.dart';
import 'personagem/cenario.dart';
import 'personagem/editor_pecas.dart' show DiscoRosto;
import 'personagem/editor_personagem.dart';
import 'personagem/personagem.dart';
import 'planos.dart' show PlanosTela;
import 'recordes.dart';

/// O Meu Perfil ocupa a tela toda (sem o cabeçalho geral): tem o próprio topo.
Route<void> rotaPerfil(Api api, {Future<void> Function()? aoSair}) =>
    MaterialPageRoute(settings: const RouteSettings(name: rotaTelaCheia), builder: (_) => PerfilTela(api: api, aoSair: aoSair));

String milhar(num v) {
  final s = v.abs().round().toString();
  final b = StringBuffer(v < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return b.toString();
}

/// Medalha de batalha -> desenho prateado (o app pinta de bronze ou ouro).
const _arteMedalha = {'vitorias': 'trofeu', 'partidas': 'espadas', 'sequencia': 'chama', 'liga': 'escudo', 'dias': 'calendario'};

/// Quanto de vermelho, verde e azul o desenho prateado ganha em cada nível (medido nas medalhas da arte).
const _cor = {'bronze': (1.16, .74, .54), 'prata': (.93, 1.0, 1.1), 'ouro': (1.3, .99, .47)};

/// Meu Perfil, montado nas medidas da arte aprovada (largura 924). Dados de `GET /perfil`; nada de XP, troféus ou conquistas é editável aqui.
class PerfilTela extends StatefulWidget {
  const PerfilTela({super.key, required this.api, this.aoSair});
  final Api api;
  final Future<void> Function()? aoSair;

  @override
  State<PerfilTela> createState() => _PerfilTelaState();
}

class _PerfilTelaState extends State<PerfilTela> {
  Map<String, dynamic>? _d;
  String? _erro;
  Map? _cla; // o clã do jogador (de `/clas/meu`)
  bool _claLido = false; // a leitura deu certo: sem `_cla`, é porque não tem clã
  late final Future<Map<String, double>> _recordesF = Recordes.todos();

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _lerCla() async {
    try {
      final r = await widget.api.get('/clas/meu');
      if (mounted) setState(() => (_cla = r['cla'] as Map?, _claLido = r.containsKey('cla')));
    } catch (_) {} // sem resposta, a faixa continua levando ao clã
  }

  Future<void> _carregar() async {
    _lerCla();
    try {
      final r = await widget.api.get('/perfil');
      if (mounted) setState(() => (_d = r, _erro = null));
    } catch (e) {
      if (mounted) setState(() => _erro = '$e');
    }
  }

  Future<void> _editar({bool privacidade = false}) async {
    final d = _d;
    if (d == null) return;
    final mudou = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => EditarPerfilTela(api: widget.api, perfil: d, abrirPrivacidade: privacidade)));
    if (mudou == true) {
      _carregar();
      saldoMudou.value++; // o cabeçalho relê o avatar
    }
  }

  Future<void> _abrir(Widget t) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => t));
    if (mounted) _carregar();
  }

  Future<void> _liga() async {
    await abrirLiga(context, widget.api, _d?['personagem']);
    if (mounted) _carregar();
  }

  Future<void> _sair() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF10274A),
        title: const Text('Sair da sua conta neste aparelho?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Sim, sair')),
        ],
      ),
    );
    if (ok == true) await widget.aoSair?.call();
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      backgroundColor: const Color(0xFF0C1929),
      body: DecoratedBox(
        decoration: const BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, .3, .56, .8, 1], colors: [Color(0xFF0C1929), Color(0xFF11263D), Color(0xFF16324F), Color(0xFF102037), Color(0xFF0C1828)])),
        child: SafeArea(
          bottom: false,
          child: MediaQuery.withNoTextScaling(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: LayoutBuilder(builder: (_, c) {
                  final u = c.maxWidth / 924;
                  return Column(children: [
                    _topo(u),
                    Expanded(
                      child: d == null
                          ? Center(
                              child: _erro == null
                                  ? const CircularProgressIndicator(color: ouroMedio)
                                  : Padding(
                                      padding: const EdgeInsets.all(24),
                                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                                        Text(_erro!, textAlign: TextAlign.center, style: rubik(32 * u)),
                                        const SizedBox(height: 14),
                                        FilledButton(onPressed: _carregar, child: const Text('Tentar de novo')),
                                      ])))
                          : RefreshIndicator(onRefresh: _carregar, child: ListView(padding: EdgeInsets.only(bottom: 40 * u), children: _blocos(d, u))),
                    ),
                  ]);
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _topo(double u) => Padding(
        padding: EdgeInsets.fromLTRB(50 * u, 22 * u, 50 * u, 6 * u),
        child: Row(children: [
          BotaoRedondo(key: const Key('perfil_voltar'), u: u, icone: Icons.chevron_left_rounded, rotulo: 'Voltar', aoTocar: () => Navigator.of(context).maybePop()),
          Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: TextoContorno('MEU PERFIL', tam: 63 * u)))),
          BotaoRedondo(key: const Key('perfil_editar'), u: u, icone: Icons.edit_rounded, rotulo: 'Editar perfil', aoTocar: _editar),
        ]),
      );

  List<Widget> _blocos(Map d, double u) {
    Widget lado(Widget w) => Padding(padding: EdgeInsets.symmetric(horizontal: 50 * u), child: w);
    final liga = d['liga'];
    return [
      _emblema(d, u),
      if (liga is Map) ...[lado(_faixaLiga(liga, u)), SizedBox(height: 20 * u)],
      lado(_faixaCla(d, u)),
      SizedBox(height: 27 * u),
      lado(_faixaColecao(d, u)),
      SizedBox(height: 40 * u),
      lado(_numeros(d, u)),
      SizedBox(height: 40 * u),
      lado(_desempenho(d, u)),
      SizedBox(height: 28 * u),
      lado(_noTrade((d['desempenho'] as Map?) ?? const {}, u)),
      SizedBox(height: 27 * u),
      FutureBuilder<Map<String, double>>(
        future: _recordesF,
        builder: (_, s) => (s.data ?? const {}).keys.any((k) => k != Recordes.patrimonio) ? Padding(padding: EdgeInsets.fromLTRB(50 * u, 0, 50 * u, 27 * u), child: _recordes(s.data!, u)) : const SizedBox.shrink(),
      ),
      lado(_conquistas(d, u)),
      SizedBox(height: 27 * u),
      lado(_sobre(d, u)),
      SizedBox(height: 27 * u),
      lado(_conta(u)),
    ];
  }

  /// Quanto do nível já foi feito (0 a 1).
  double _xp(Map d) {
    final nv = (d['nivel'] as Map?) ?? const {};
    return nv['maximo'] == true ? 1.0 : ((nv['pct'] as num?) ?? 0).toDouble().clamp(0.0, 1.0);
  }

  // ---- medalhão com o rosto, nome e título: posições da arte (y de 250 a 948)
  Widget _emblema(Map d, double u) {
    const y0 = 250.0, raio = 172.0, k = raio / 240; // o medalhão foi desenhado com raio 240 e aparece com 172
    final nv = (d['nivel'] as Map?) ?? const {};
    final pct = _xp(d);
    final usuario = '${d['usuario'] ?? ''}';
    Widget linha(double y, double h, Widget w) => Positioned(left: 50 * u, right: 50 * u, top: (y - y0 - h / 2) * u, height: h * u, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: w)));
    final p = d['personagem'];
    final fundo = fundoDe(personagemDe(p));
    return SizedBox(
      height: (948 - y0) * u,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: CenarioPerfil(personagemDe(p)['cenario']!, alinhamento: Alignment.topCenter, esmaecer: true, desenho: (calmo) => FundoMedalhao(u, y0, calmo: calmo))),
        Positioned(
          left: (461 - raio) * u,
          top: (463 - raio - y0) * u,
          width: 2 * raio * u,
          height: 2 * raio * u,
          child: GestureDetector(
            key: const Key('perfil_avatar'),
            onTap: () => _abrir(EditorPersonagem(api: widget.api, xp: pct)),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: pct),
              duration: const Duration(milliseconds: 1200),
              curve: Curves.easeOutCubic,
              builder: (_, v, rosto) => CustomPaint(painter: Medalhao(u * k, v), child: fundo == null ? rosto : CustomPaint(painter: DiscoRosto(u * k * 171 / 194, fundo), child: rosto)),
              child: Center(
                child: ClipOval(child: SizedBox.square(dimension: 344 * u * k, child: OverflowBox(maxWidth: 366 * u * k, maxHeight: 366 * u * k, child: PersonagemFigura(cfg: personagemDe(p), tamanho: 366 * u * k)))),
              ),
            ),
          ),
        ),
        Positioned(left: (461 - 92.5 * k) * u, top: (610 - 68.5 * k - y0) * u, child: SeloNivel(u: u * k, nivel: nv['nivel'] ?? '—')),
        linha(713, 96, TextoContorno('${d['nome'] ?? 'Jogador'}', tam: 81 * u)),
        linha(
            782,
            54,
            usuario.isEmpty
                ? GestureDetector(onTap: _editar, child: Text('Escolha seu nome de usuário', style: rubik(34 * u, cor: const Color(0xFF4DB2F5))))
                : Text('@$usuario', style: rubik(42 * u, cor: const Color(0xFF4DB2F5)))),
        if ('${d['titulo'] ?? ''}'.isNotEmpty) linha(849, 55, FaixaTitulo('${d['titulo']}'.toUpperCase(), u: u)),
        linha(906, 40, Text(nv['maximo'] == true ? '${milhar((d['xp'] as num?) ?? 0)} XP · nível máximo' : '${milhar((d['xp'] as num?) ?? 0)} / ${milhar((nv['xp_proximo'] as num?) ?? 0)} XP', style: rubik(30 * u, cor: perfilCinza))),
      ]),
    );
  }

  Widget _faixaLiga(Map l, double u) => Pressionavel(
        key: const Key('perfil_liga'),
        aoTocar: _liga,
        child: MolduraOuro(
          u: u,
          padding: EdgeInsets.fromLTRB(32 * u, 0, 17 * u, 0),
          child: SizedBox(
            height: 182 * u,
            child: Row(children: [
              Escudo.de(l, tamanho: 152 * u),
              SizedBox(width: 27 * u),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  TextoOuro('LIGA ${'${l['nome'] ?? ''}'.toUpperCase()}', tam: 42 * u),
                  Text('${milhar((l['trofeus'] as num?) ?? 0)} troféus', style: rubik(30 * u, cor: perfilCinza)),
                  SizedBox(height: 14 * u),
                  _barra(((l['pct'] as num?) ?? 0).toDouble(), u),
                ]),
              ),
              SizedBox(width: 6 * u),
              Icon(Icons.chevron_right_rounded, size: 78 * u, color: ouroMedio),
            ]),
          ),
        ),
      );

  /// A faixa do clã, par da faixa da liga: com clã abre o clã; sem clã, a busca; antes do nível mínimo, diz quando abre.
  Widget _faixaColecao(Map d, double u) => Pressionavel(
        key: const Key('perfil_colecao'),
        aoTocar: () => _abrir(ColecaoTela(api: widget.api)),
        child: MolduraOuro(
          u: u,
          padding: EdgeInsets.fromLTRB(32 * u, 0, 17 * u, 0),
          child: SizedBox(
            height: 150 * u,
            child: Row(children: [
              SizedBox(
                width: 148 * u,
                child: Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14 * u),
                    child: SizedBox(width: 148 * u, height: 89 * u, child: MiniCenario(personagemDe(d['personagem'])['cenario']!, cfg: personagemDe(d['personagem']))),
                  ),
                ),
              ),
              SizedBox(width: 19 * u),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: TextoOuro('MINHA COLEÇÃO', tam: 42 * u)),
                  FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('Avatar, cenários e visual da batalha', maxLines: 1, style: rubik(30 * u, cor: perfilCinza))),
                ]),
              ),
              Icon(Icons.chevron_right_rounded, size: 78 * u, color: ouroMedio),
            ]),
          ),
        ),
      );

  Widget _faixaCla(Map d, double u) {
    final c = _cla, nivel = ((d['nivel'] as Map?)?['nivel'] as num?)?.toInt();
    final livre = c != null || claLiberado(nivel);
    final cargo = c == null ? null : cargosNome['${c['meu_cargo']}'];
    final (nome, sub) = c != null
        ? ('${c['nome'] ?? ''}'.toUpperCase(), 'Nível ${c['nivel'] ?? 1} · ${c['membros'] ?? 1} de 20 membros')
        : !livre
            ? ('CLÃ', 'Abre no nível $nivelCla')
            : _claLido
                ? ('ENTRAR EM UM CLÃ', 'Jogue as guerras em equipe')
                : ('CLÃ', 'Ver meu clã');
    return Pressionavel(
      key: const Key('perfil_cla'),
      aoTocar: livre
          ? () => _abrir(ClaInicio(api: widget.api))
          : () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('🔒 O Clã abre no nível $nivelCla. Jogue batalhas e faça lições para subir!'))),
      child: MolduraOuro(
        u: u,
        padding: EdgeInsets.fromLTRB(32 * u, 0, 17 * u, 0),
        child: SizedBox(
          height: 182 * u,
          child: Row(children: [
            SizedBox(
              width: 148 * u,
              child: Center(child: c != null ? BrasaoClan(brasao: c['brasao'] as String?, tamanho: 99 * u) : Opacity(opacity: .55, child: BrasaoClan(brasao: 'espadas', tamanho: 99 * u))),
            ),
            SizedBox(width: 19 * u),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (c != null) Text('MEU CLÃ', style: rubik(32 * u, p: FontWeight.w500, cor: perfilTitulo)),
                FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: TextoOuro(nome, tam: 42 * u)),
                FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(sub, maxLines: 1, style: rubik(30 * u, cor: perfilCinza))),
              ]),
            ),
            if (cargo != null) ...[
              SizedBox(width: 18 * u),
              Container(
                height: 39 * u,
                padding: EdgeInsets.symmetric(horizontal: 13 * u),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8 * u),
                    border: Border.all(color: const Color(0xFFF1D88C), width: 1.5 * u),
                    gradient: const LinearGradient(colors: [Color(0xFFC79A4B), Color(0xFFEFD283), Color(0xFFC79A4B)])),
                child: Text(cargo.toUpperCase(), style: rubik(25 * u, p: FontWeight.w500, cor: const Color(0xFF55380F))),
              ),
            ],
            Icon(livre ? Icons.chevron_right_rounded : Icons.lock_rounded, size: (livre ? 78 : 44) * u, color: ouroMedio),
            if (!livre) SizedBox(width: 17 * u),
          ]),
        ),
      ),
    );
  }

  Widget _barra(double v, double u) => Container(
        width: double.infinity,
        height: 16 * u,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(8 * u), color: const Color(0xFF0F1E33), border: Border.all(color: const Color(0xFF8C6E38), width: 1.6 * u)),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: v.clamp(0.0, 1.0)),
          duration: const Duration(milliseconds: 1200),
          curve: Curves.easeOutCubic,
          builder: (_, x, __) => FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: x,
            child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(8 * u), gradient: const LinearGradient(colors: [Color(0xFFC79848), Color(0xFFF6E08F), Color(0xFFD8AE57)]))),
          ),
        ),
      );

  Widget _numeros(Map d, double u) {
    final of = (d['ofensiva'] as num?)?.toInt() ?? 0, rk = ((d['ranking'] as Map?) ?? const {})['pos'], pat = d['patrimonio'] as num?;
    Widget cartao(String arte, String v, String t) => Expanded(
          child: PainelPerfil(
            u: u,
            padding: EdgeInsets.fromLTRB(12 * u, 25 * u, 12 * u, 25 * u),
            child: Column(children: [
              Image.asset(arte, height: 90 * u, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
              SizedBox(height: 16 * u),
              SizedBox(height: 44 * u, child: FittedBox(fit: BoxFit.scaleDown, child: Text(v, maxLines: 1, style: rubik(38 * u, p: FontWeight.w600)))),
              SizedBox(height: 1 * u),
              FittedBox(fit: BoxFit.scaleDown, child: Text(t, maxLines: 1, style: rubik(29 * u, cor: const Color(0xFFD0AE68)))),
            ]),
          ),
        );
    return Row(children: [
      cartao('assets/perfil/chama.webp', '$of ${of == 1 ? 'dia' : 'dias'}', 'Sequência'),
      SizedBox(width: 30 * u),
      cartao('assets/perfil/trofeu_azul.webp', rk == null ? '—' : '#$rk', 'Ranking'),
      SizedBox(width: 30 * u),
      pat == null ? cartao('assets/perfil/livro.webp', '${d['licoes'] ?? 0}', 'Lições') : cartao('assets/ranking/moeda_ts.webp', 'T\$ ${milhar(pat)}', 'Patrimônio'),
    ]);
  }

  Widget _titulo(String t, double u) => Text(t, style: rubik(33 * u, p: FontWeight.w500, cor: perfilTitulo));
  Widget _traco(double u) => Container(height: 2 * u, color: const Color(0xFF2B4664));

  Widget _desempenho(Map d, double u) {
    final e = (d['estat'] as Map?) ?? const {};
    final taxa = (e['taxa'] as num?)?.toDouble();
    final v = (e['vitorias'] as num?)?.toInt() ?? 0, x = (e['derrotas'] as num?)?.toInt() ?? 0;
    final ult = ((d['ultimas'] as List?) ?? const []).map((r) => r == true).toList();
    return PainelPerfil(
      u: u,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _titulo('DESEMPENHO', u),
        SizedBox(height: 12 * u),
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: taxa ?? 0),
              duration: const Duration(milliseconds: 1100),
              curve: Curves.easeOutCubic,
              builder: (_, t, __) => Text(taxa == null ? '—' : '${t.round()}%', style: rubik(83 * u, p: FontWeight.w700, cor: perfilVerde))),
          SizedBox(width: 16 * u),
          Text('vitórias', style: rubik(42 * u, cor: perfilVerde)),
        ]),
        SizedBox(height: 10 * u),
        ClipRRect(
          borderRadius: BorderRadius.circular(10 * u),
          child: SizedBox(
            height: 20 * u,
            child: v + x == 0
                ? const ColoredBox(color: Color(0xFF2B4664), child: SizedBox.expand())
                : Row(children: [
                    if (v > 0) Expanded(flex: v, child: DecoratedBox(decoration: BoxDecoration(color: perfilVerde, borderRadius: BorderRadius.circular(10 * u)), child: const SizedBox.expand())),
                    if (v > 0 && x > 0) SizedBox(width: 5 * u),
                    if (x > 0) Expanded(flex: x, child: DecoratedBox(decoration: BoxDecoration(color: perfilVermelho, borderRadius: BorderRadius.circular(10 * u)), child: const SizedBox.expand())),
                  ]),
          ),
        ),
        SizedBox(height: 12 * u),
        v + x == 0
            ? Text('Jogue sua primeira batalha para ver seus números.', style: rubik(28 * u, cor: perfilCinza))
            : Row(children: [
                Text('${milhar(v)} ${v == 1 ? 'vitória' : 'vitórias'}', style: rubik(30 * u, cor: perfilVerde)),
                const Spacer(),
                Text('${milhar(x)} ${x == 1 ? 'derrota' : 'derrotas'}', style: rubik(30 * u, cor: perfilVermelho)),
              ]),
        if (ult.isNotEmpty) ...[
          SizedBox(height: 18 * u),
          _traco(u),
          SizedBox(height: 18 * u),
          Row(children: [
            Text(ult.length < 5 ? 'Últimas partidas' : 'Últimas ${ult.length}', style: rubik(30 * u, cor: perfilCinza)),
            const Spacer(),
            for (final ok in ult)
              Semantics(
                label: ok ? 'vitória' : 'derrota',
                child: Container(
                    width: 31 * u,
                    height: 31 * u,
                    margin: EdgeInsets.only(left: 12 * u),
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: ok ? const [Color(0xFF55D07D), Color(0xFF2F9E57)] : const [Color(0xFFF26A66), Color(0xFFD0403C)]))),
              ),
          ]),
        ],
      ]),
    );
  }

  Widget _noTrade(Map t, double u) {
    String pct(num v) => '${v > 0 ? '+' : v < 0 ? '-' : ''}${v.abs().toStringAsFixed(1).replaceAll('.', ',')}%';
    Color cor(num v) => v < 0 ? perfilVermelho : perfilVerde;
    Widget quadro(String nome, num? v, String Function(num) f, {String? sub, double h = 107}) => Expanded(
          child: Container(
            height: h * u,
            padding: EdgeInsets.symmetric(horizontal: 10 * u),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(18 * u), color: const Color(0xFF172840), border: Border.all(color: const Color(0xFF2E4B69), width: 2.5 * u)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(nome, maxLines: 1, style: rubik(29 * u, cor: const Color(0xFFCDAE6E))),
              FittedBox(fit: BoxFit.scaleDown, child: Text(v == null ? '—' : f(v), maxLines: 1, style: rubik(42 * u, p: FontWeight.w600, cor: v == null ? Colors.white : cor(v)))),
              if (sub != null) FittedBox(fit: BoxFit.scaleDown, child: Text(sub, maxLines: 1, style: rubik(28 * u, cor: perfilCinza))),
            ]),
          ),
        );
    final mel = t['melhor'] as Map?, pio = t['pior'] as Map?;
    return PainelPerfil(
      u: u,
      padding: EdgeInsets.fromLTRB(32 * u, 22 * u, 32 * u, 22 * u),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: EdgeInsets.only(left: 2 * u), child: _titulo('NO TRADE', u)),
        SizedBox(height: 14 * u),
        Row(children: [
          quadro('Lucro total', t['lucro'] as num?, (v) => '${v > 0 ? '+' : v < 0 ? '-' : ''}T\$ ${milhar(v.abs())}'),
          SizedBox(width: 24 * u),
          quadro('Retorno médio', t['ret_medio'] as num?, pct),
        ]),
        SizedBox(height: 18 * u),
        Row(children: [
          quadro('Melhor partida', mel?['ret'] as num?, pct, sub: '${mel?['ativo'] ?? ''}', h: 139),
          SizedBox(width: 24 * u),
          quadro('Pior partida', pio?['ret'] as num?, pct, sub: '${pio?['ativo'] ?? ''}', h: 139),
        ]),
      ]),
    );
  }

  Widget _recordes(Map<String, double> r, double u) {
    final linhas = [
      if (r[Recordes.lucroPartida] != null) ('saco', 'Maior lucro numa partida', 'T\$ ${milhar(r[Recordes.lucroPartida]!)}'),
      if (r[Recordes.seqMesa] != null) ('chama', 'Maior sequência na mesa', '${r[Recordes.seqMesa]!.round()} seguidas'),
      if (r[Recordes.seqAprender] != null) ('livro', 'Maior sequência no Aprender', '${r[Recordes.seqAprender]!.round()} seguidas'),
    ];
    return PainelPerfil(
      u: u,
      padding: EdgeInsets.fromLTRB(34 * u, 22 * u, 34 * u, 4 * u),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _titulo('MEUS RECORDES', u),
        SizedBox(height: 2 * u),
        for (final (i, (arte, t, v)) in linhas.indexed) ...[
          if (i > 0) _traco(u),
          SizedBox(
            height: 71 * u,
            child: Row(children: [
              SizedBox(width: 45 * u, child: Image.asset('assets/perfil/$arte.webp', height: 45 * u, fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
              SizedBox(width: 17 * u),
              Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(t, style: rubik(31 * u)))),
              SizedBox(width: 12 * u),
              Text(v, style: rubik(31 * u, p: FontWeight.w500, cor: const Color(0xFFE6C16C))),
            ]),
          ),
        ],
      ]),
    );
  }

  Widget _conquistas(Map d, double u) {
    final c = (d['conquistas'] as Map?) ?? const {};
    final med = ((d['medalhas_batalha'] as List?) ?? const []).whereType<Map>().toList();
    var ok = (c['ok'] as num?)?.toInt() ?? 0, total = (c['total'] as num?)?.toInt() ?? 0;
    for (final m in med) {
      ok += (m['feitos'] as num?)?.toInt() ?? 0;
      total += (m['total'] as num?)?.toInt() ?? 0;
    }
    Widget medalha(Map m) {
      final n = m['nivel'];
      final arte = n == null ? 'trancada' : _arteMedalha[m['id']] ?? 'trofeu', colorida = arte == 'chama' && n == 'ouro'; // a chama de ouro tem arte própria
      final (r, g, b) = _cor[n] ?? (1.0, 1.0, 1.0);
      final img = Image.asset('assets/perfil/medalha_$arte${colorida ? '_ouro' : ''}.webp', height: 142 * u, fit: BoxFit.contain, filterQuality: FilterQuality.medium);
      return Semantics(
        label: '${m['nome']}: ${n ?? 'ainda não conquistada'}',
        child: Stack(alignment: Alignment.topCenter, children: [
          if (n == 'ouro') Container(width: 116 * u, height: 116 * u, decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: const Color(0x66F2B84B), blurRadius: 20 * u)])),
          n == null || colorida ? img : ColorFiltered(colorFilter: ColorFilter.matrix([r, 0, 0, 0, 0, 0, g, 0, 0, 0, 0, 0, b, 0, 0, 0, 0, 0, 1, 0]), child: img),
        ]),
      );
    }

    void ver() => _abrir(ConquistasBatalhaTela(api: widget.api, aprender: c));
    return MolduraOuro(
      u: u,
      padding: EdgeInsets.fromLTRB(36 * u, 28 * u, 36 * u, 31 * u),
      child: Column(children: [
        Row(children: [
          TextoOuro('CONQUISTAS', tam: 33 * u, peso: FontWeight.w500),
          const Spacer(),
          Text('$ok de $total', style: rubik(31 * u, cor: const Color(0xFFCDB077))),
        ]),
        if (med.isNotEmpty) ...[
          SizedBox(height: 15 * u),
          GestureDetector(
              onTap: ver,
              child: Row(children: [
                for (final m in med) Expanded(child: Center(child: medalha(m))),
              ])),
        ],
        SizedBox(height: 19 * u),
        Pressionavel(
          key: const Key('perfil_conquistas'),
          aoTocar: ver,
          child: Container(
            height: 70 * u,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14 * u),
              border: Border.all(color: const Color(0xFFFBE9AE), width: 2.5 * u),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, .5, .52, 1], colors: [Color(0xFFF7DF93), Color(0xFFE3BE66), Color(0xFFD9B05A), Color(0xFFBC8D3F)]),
              boxShadow: [BoxShadow(color: const Color(0xFF7D5A22), offset: Offset(0, 4 * u))],
            ),
            child: Text('VER TODAS', style: rubik(35 * u, p: FontWeight.w600, cor: const Color(0xFF4A310D))),
          ),
        ),
      ]),
    );
  }

  Widget _sobre(Map d, double u) {
    final bio = '${d['bio'] ?? ''}'.trim(), desde = '${d['desde'] ?? ''}';
    return GestureDetector(
      onTap: bio.isEmpty ? _editar : null,
      child: PainelPerfil(
        u: u,
        padding: EdgeInsets.fromLTRB(34 * u, 24 * u, 34 * u, 24 * u),
        child: SizedBox(
          width: double.infinity,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _titulo('SOBRE MIM', u),
            SizedBox(height: 13 * u),
            Text(bio.isEmpty ? 'Toque para contar um pouco sobre você.' : bio, style: rubik(31 * u, cor: bio.isEmpty ? perfilCinza : Colors.white)),
            if (desde.length >= 10) ...[
              SizedBox(height: 12 * u),
              Text('No jogo desde ${desde.substring(8, 10)}/${desde.substring(5, 7)}/${desde.substring(0, 4)}', style: rubik(28 * u, italico: true, cor: const Color(0xFFCDB077))),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _conta(double u) {
    final linhas = <(String, String, VoidCallback)>[
      ('rosto', 'Editar avatar', () => _abrir(EditorPersonagem(api: widget.api, xp: _xp(_d ?? const {})))),
      ('coroa', 'Meu plano', () => _abrir(PlanosTela(api: widget.api))),
      ('cadeado', 'Privacidade', () => _editar(privacidade: true)),
      ('engrenagem', 'Minha conta', () => _abrir(ContaTela(api: widget.api))),
      if (widget.aoSair != null) ('sair', 'Sair da conta', _sair),
    ];
    return PainelPerfil(
      u: u,
      padding: EdgeInsets.fromLTRB(34 * u, 24 * u, 34 * u, 8 * u),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _titulo('CONTA', u),
        for (final (i, (arte, t, f)) in linhas.indexed) ...[
          if (i > 0) _traco(u),
          Semantics(
            button: true,
            child: InkWell(
              key: Key('perfil_op_$arte'),
              onTap: f,
              child: SizedBox(
                height: 71 * u,
                child: Row(children: [
                  SizedBox(width: 45 * u, child: Image.asset('assets/perfil/ic_$arte.webp', height: 43 * u, fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
                  SizedBox(width: 17 * u),
                  Expanded(child: Text(t, style: rubik(31 * u, cor: arte == 'sair' ? perfilVermelho : Colors.white))),
                  Transform.translate(offset: Offset(15 * u, 0), child: Icon(Icons.chevron_right_rounded, size: 58 * u, color: arte == 'sair' ? perfilVermelho : ouroMedio)),
                ]),
              ),
            ),
          ),
        ],
      ]),
    );
  }
}
