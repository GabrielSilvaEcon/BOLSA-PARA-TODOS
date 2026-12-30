import 'package:flutter/material.dart' hide Semantics, Text;

import 'aviso.dart';
import 'idioma/pecas.dart';

import 'animacoes.dart' show Pressionavel;
import 'api.dart';
import 'colecao.dart' show ColecaoTela;
import 'cla/cla_arte.dart' show BrasaoClan;
import 'cla/cla_tema.dart' show cargosNome;
import 'conquistas_batalha.dart' show ConquistasBatalhaTela;
import 'escudo.dart';
import 'home.dart' show claLiberado, nivelCla;
import 'conta.dart' show ContaTela;
import 'perfil_pecas.dart';
import 'personagem/cenario.dart';
import 'perfil_figuras.dart';
import 'personagem/editor_personagem.dart';
import 'personagem/personagem.dart';
import 'sem_conexao.dart';
import 'toque.dart';

/// O Meu Perfil ocupa a tela toda (sem o cabeçalho geral): tem o próprio topo.
Route<void> rotaPerfil(Api api) =>
    MaterialPageRoute(builder: (_) => PerfilTela(api: api));

/// Meu Perfil, montado nas medidas da arte aprovada (largura 924). Dados de `GET /perfil`; nada de XP, troféus ou conquistas é editável aqui.
class PerfilTela extends StatefulWidget {
  const PerfilTela({super.key, required this.api});
  final Api api;

  @override
  State<PerfilTela> createState() => _PerfilTelaState();
}

class _PerfilTelaState extends State<PerfilTela> {
  Map<String, dynamic>? _d;
  bool _caiu = false, _abrindo = false;
  String? _motivo;
  Map? _cla; // o clã do jogador (de `/clas/meu`)
  bool _claLido = false; // a leitura deu certo: sem `_cla`, é porque não tem clã

  /// O último perfil visto nesta sessão: a tela abre com ele na hora e se atualiza quando o servidor responde. Só vale para a mesma conta.
  static ({String conta, Map<String, dynamic> d, Map? cla, bool claLido, Object? avatar})? _ultimo;

  void _guardar() {
    final conta = widget.api.tokenAtual?.call();
    if (conta != null && conta.isNotEmpty && _d != null) _ultimo = (conta: conta, d: _d!, cla: _cla, claLido: _claLido, avatar: avatarSalvo.value);
  }

  void _lembrar() {
    final g = _ultimo, novo = avatarSalvo.value;
    if (g == null || g.conta != widget.api.tokenAtual?.call()) return;
    _d = identical(novo, g.avatar) || novo == null ? g.d : {...g.d, 'personagem': novo}; // trocou o avatar em outra tela
    _cla = g.cla;
    _claLido = g.claLido;
  }

  @override
  void initState() {
    super.initState();
    _lembrar();
    avatarSalvo.addListener(_trocouAvatar);
    _carregar();
  }

  @override
  void dispose() {
    avatarSalvo.removeListener(_trocouAvatar);
    super.dispose();
  }

  Future<void> _lerCla() async {
    try {
      final r = await widget.api.get('/clas/meu');
      if (!mounted) return;
      setState(() => (_cla = r['cla'] as Map?, _claLido = r.containsKey('cla')));
      _guardar();
    } catch (_) {} // sem resposta, a faixa do clã não aparece
  }

  Future<void> _carregar() async {
    _lerCla();
    try {
      final salvo = avatarSalvo.value, r = await widget.api.get('/perfil');
      // um avatar salvo depois deste pedido vale mais do que a resposta dele
      if (!identical(salvo, avatarSalvo.value)) r['personagem'] = avatarSalvo.value;
      if (!mounted) return;
      setState(() => (_d = r, _caiu = false));
      _guardar();
    } catch (e) {
      if (mounted) setState(() => (_caiu = true, _motivo = motivoDoServidor(e)));
    }
  }

  /// O avatar que acabou de ser salvo aparece na hora, sem o antigo no meio.
  void _trocouAvatar() {
    if (mounted && _d != null && avatarSalvo.value != null) setState(() => _d = {..._d!, 'personagem': avatarSalvo.value});
  }

  /// O lápis do banner: escolhe o cenário de trás do avatar. Aparece na hora e é salvo ao fechar a folha.
  Future<void> _cenario() async {
    if (_abrindo || _d == null) return;
    _abrindo = true;
    try {
      final r = await widget.api.get('/perfil/personagem');
      final abas = (((r['catalogo'] as Map?)?['abas'] as List?) ?? const []).whereType<Map>();
      final itens = ((abas.where((a) => a['id'] == 'cenario').firstOrNull?['itens'] as List?) ?? const []).cast<Map<String, dynamic>>();
      if (!mounted) return;
      if (itens.isEmpty) return avisar(context, 'Os cenários não estão disponíveis agora. Tente de novo.', tom: TomAviso.erro);
      final antes = _d!['personagem'], cfg = personagemDe(r['personagem'] ?? antes);
      var id = cfg['cenario']!;
      await escolherCenario(context, widget.api, itens: itens, cfg: cfg, atual: () => id, livre: (it) => it['liberado'] != false && it['disponivel'] != false, aoErro: (e) => mounted ? avisar(context, e, tom: TomAviso.erro) : null, aoEscolher: (novo) {
        id = novo;
        if (mounted) setState(() => _d = {..._d!, 'personagem': {...cfg, 'cenario': novo}});
      });
      if (id == cfg['cenario']) return;
      try {
        await salvarPersonagem(widget.api, {...cfg, 'cenario': id});
      } catch (_) {
        if (mounted) setState(() => _d = {..._d!, 'personagem': antes});
        rethrow;
      }
    } catch (e) {
      if (mounted) avisar(context, '$e', tom: TomAviso.erro);
    } finally {
      _abrindo = false;
    }
  }

  Future<void> _abrir(Widget t) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => t));
    if (mounted) _carregar();
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      backgroundColor: const Color(0xFF163062),
      body: DecoratedBox(
        decoration: const BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, .3, .56, .8, 1], colors: [Color(0xFF163062), Color(0xFF183875), Color(0xFF1B4083), Color(0xFF19346F), Color(0xFF162F62)])),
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
                          ? (_caiu ? SemConexao(aoTentar: _carregar, motivo: _motivo) : const Center(child: CircularProgressIndicator(color: ouroMedio)))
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
          SizedBox(width: 98 * u), // o título fica no meio
        ]),
      );

  List<Widget> _blocos(Map d, double u) {
    Widget lado(Widget w) => Padding(padding: EdgeInsets.symmetric(horizontal: 50 * u), child: w);
    final liga = d['liga'];
    return [
      _emblema(d, u),
      if (liga is Map) ...[lado(_faixaLiga(liga, u)), SizedBox(height: 20 * u)],
      if (_claLido || !claLiberado(((d['nivel'] as Map?)?['nivel'] as num?)?.toInt())) ...[lado(_faixaCla(d, u)), SizedBox(height: 27 * u)],
      lado(_faixaColecao(d, u)),
      SizedBox(height: 40 * u),
      lado(_desempenho(d, u)),
      SizedBox(height: 28 * u),
      lado(_noTrade((d['desempenho'] as Map?) ?? const {}, u)),
      SizedBox(height: 27 * u),
      lado(_conquistas(d, u)),
      SizedBox(height: 27 * u),
      lado(_sobre(d, u)),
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
    return SizedBox(
      height: (972 - y0) * u,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: CenarioPerfil(personagemDe(p)['cenario']!, key: const Key('perfil_banner'), alinhamento: Alignment.topCenter, esmaecer: true, desenho: (calmo) => FundoMedalhao(u, y0, calmo: calmo))),
        Positioned(
          left: (461 - raio) * u,
          top: (463 - raio - y0) * u,
          width: 2 * raio * u,
          height: 2 * raio * u,
          child: Toque(
            key: const Key('perfil_avatar'),
            onTap: () => _abrir(EditorPersonagem(api: widget.api, xp: pct, inicial: p)),
            child: Semantics(button: true, label: 'Editar avatar', child: RostoSolto(personagem: p, u: u * k)),
          ),
        ),
        // o lápis do banner: troca o cenário de trás do avatar
        Positioned(right: 50 * u, top: (272 - y0) * u, child: BotaoRedondo(key: const Key('perfil_cenario'), u: u * 84 / 98, icone: Icons.edit_rounded, rotulo: 'Trocar o cenário do perfil', aoTocar: _cenario)),
        // o pincel avisa que a foto se edita ao toque (o toque passa para o medalhão)
        Positioned(
          left: (461 + 178 - 31) * u,
          top: (463 + 62 - 31 - y0) * u,
          child: IgnorePointer(
            child: Container(
              width: 62 * u,
              height: 62 * u,
              decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF1A408A), border: Border.all(color: ouroMedio, width: 4 * u)),
              child: Icon(Icons.brush_rounded, size: 34 * u, color: const Color(0xFFF4D471)),
            ),
          ),
        ),
        Positioned(left: (461 - 92.5 * k) * u, top: (610 - 68.5 * k - y0) * u, child: SeloNivel(u: u * k, nivel: nv['nivel'] ?? '—')),
        linha(713, 96, TextoContorno('${d['nome'] ?? 'Jogador'}', tam: 81 * u)),
        linha(
            782,
            54,
            usuario.isEmpty
                ? Toque(key: const Key('perfil_usuario'), onTap: () => _abrir(ContaTela(api: widget.api)), child: Text('Escolha seu nome de usuário', style: rubik(34 * u, cor: const Color(0xFF4DB2F5))))
                : Text('@$usuario', style: rubik(42 * u, cor: const Color(0xFF4DB2F5)))),
        if ('${d['titulo'] ?? ''}'.isNotEmpty) linha(849, 55, FaixaTitulo('${d['titulo']}'.toUpperCase(), u: u)),
        Positioned(left: 361 * u, width: 200 * u, top: (930 - y0) * u, child: _barra(pct, u)), // o XP do nível, que antes era o aro em volta do rosto
        linha(902, 40, Text(nv['maximo'] == true ? '${milhar((d['xp'] as num?) ?? 0)} XP · nível máximo' : '${milhar((d['xp'] as num?) ?? 0)} / ${milhar((nv['xp_proximo'] as num?) ?? 0)} XP', style: rubik(30 * u, cor: perfilCinza))),
      ]),
    );
  }

  /// A liga e o clã são só informação: cada um tem a própria tela no menu e na tela inicial.
  Widget _faixaLiga(Map l, double u) => MolduraOuro(
        key: const Key('perfil_liga'),
        u: u,
        padding: EdgeInsets.fromLTRB(32 * u, 0, 40 * u, 0),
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
          ]),
        ),
      );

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
                    child: SizedBox(width: 148 * u, height: 89 * u, child: MiniCenario(personagemDe(d['personagem'])['cenario']!, rosto: PersonagemFigura(cfg: personagemDe(d['personagem']), tamanho: 74 * u, cabe: true))),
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

  /// O clã, par da faixa da liga. Antes do nível mínimo diz quando abre.
  Widget _faixaCla(Map d, double u) {
    final c = _cla, nivel = ((d['nivel'] as Map?)?['nivel'] as num?)?.toInt();
    final livre = c != null || claLiberado(nivel);
    final cargo = c == null ? null : cargosNome['${c['meu_cargo']}'];
    final (nome, sub) = c != null
        ? ('${c['nome'] ?? ''}'.toUpperCase(), 'Nível ${c['nivel'] ?? 1} · ${c['membros'] ?? 1} de 20 membros')
        : !livre
            ? ('CLÃ', 'Abre no nível $nivelCla')
            : ('SEM CLÃ', 'Entre em um pelo menu Clã');
    return MolduraOuro(
        key: const Key('perfil_cla'),
        u: u,
        padding: EdgeInsets.fromLTRB(32 * u, 0, 40 * u, 0),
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
                    border: Border.all(color: const Color(0xFFF4D471), width: 1.5 * u),
                    gradient: const LinearGradient(colors: [Color(0xFFDBA038), Color(0xFFF4CC61), Color(0xFFDBA038)])),
                child: Text(cargo.toUpperCase(), style: rubik(25 * u, p: FontWeight.w500, cor: const Color(0xFF57390F))),
              ),
            ],
            if (!livre) Icon(Icons.lock_rounded, size: 44 * u, color: ouroMedio),
          ]),
        ),
    );
  }

  Widget _barra(double v, double u) => Container(
        width: double.infinity,
        height: 16 * u,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(8 * u), color: const Color(0xFF18336C), border: Border.all(color: const Color(0xFFB18432), width: 1.6 * u)),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: v.clamp(0.0, 1.0)),
          duration: const Duration(milliseconds: 1200),
          curve: Curves.easeOutCubic,
          builder: (_, x, __) => FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: x,
            child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(8 * u), gradient: const LinearGradient(colors: [Color(0xFFDB9E36), Color(0xFFF8DC73), Color(0xFFE6AF3F)]))),
          ),
        ),
      );

  Widget _titulo(String t, double u) => Text(t, style: rubik(33 * u, p: FontWeight.w500, cor: perfilTitulo));
  Widget _traco(double u) => Container(height: 2 * u, color: const Color(0xFF365590));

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
        BarraVitorias(v: v, x: x, u: u),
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
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(18 * u), color: const Color(0xFF233E77), border: Border.all(color: const Color(0xFF385893), width: 2.5 * u)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(nome, maxLines: 1, style: rubik(29 * u, cor: const Color(0xFFDDB054))),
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

  Widget _conquistas(Map d, double u) {
    final med = ((d['medalhas_batalha'] as List?) ?? const []).whereType<Map>().toList();
    final (ok, total) = contarConquistas(med);

    void ver() => _abrir(ConquistasBatalhaTela(api: widget.api));
    return MolduraOuro(
      u: u,
      padding: EdgeInsets.fromLTRB(36 * u, 28 * u, 36 * u, 31 * u),
      child: Column(children: [
        Row(children: [
          TextoOuro('CONQUISTAS', tam: 33 * u, peso: FontWeight.w500),
          const Spacer(),
          Text('$ok de $total', style: rubik(31 * u, cor: const Color(0xFFD8B164))),
        ]),
        if (med.isNotEmpty) ...[
          SizedBox(height: 15 * u),
          Toque(
              onTap: ver,
              child: Row(children: [
                for (final m in med) Expanded(child: Center(child: MedalhaBatalha(m, alt: 142 * u))),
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
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, .5, .52, 1], colors: [Color(0xFFF9DA7B), Color(0xFFEDBC48), Color(0xFFE6B141), Color(0xFFD39630)]),
              boxShadow: [BoxShadow(color: const Color(0xFF9D6D21), offset: Offset(0, 4 * u))],
            ),
            child: Text('VER TODAS', style: rubik(35 * u, p: FontWeight.w600, cor: const Color(0xFF4A310D))),
          ),
        ),
      ]),
    );
  }

  Widget _sobre(Map d, double u) {
    final bio = '${d['bio'] ?? ''}'.trim(), desde = '${d['desde'] ?? ''}';
    return Toque(
      onTap: bio.isEmpty ? () => _abrir(ContaTela(api: widget.api)) : null,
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
              Text('No jogo desde ${desde.substring(8, 10)}/${desde.substring(5, 7)}/${desde.substring(0, 4)}', style: rubik(28 * u, italico: true, cor: const Color(0xFFD8B164))),
            ],
          ]),
        ),
      ),
    );
  }
}
