import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../mensagens.dart' show EscreverTela;
import 'cla_api.dart';
import 'cla_doacoes.dart';
import 'cla_arte.dart';
import 'cla_editar.dart';
import 'cla_guerra.dart';
import 'cla_reserva.dart';
import 'cla_social.dart';
import 'cla_tema.dart';

export 'cla_arte.dart' show BrasaoClan, brasoes;

/// "1.234,56" ou "1234.5" → centavos (só para ENVIAR ao servidor; quem valida limites é o servidor).
int? paraCentavos(String t) {
  var s = t.trim().replaceAll('T\$', '').replaceAll(' ', '');
  if (s.isEmpty) return null;
  if (s.contains(',')) {
    s = s.replaceAll('.', '').replaceAll(',', '.');
  }
  final v = double.tryParse(s);
  if (v == null || v <= 0) return null;
  return (v * 100).round();
}

Future<int?> pedirValor(BuildContext context, {required String titulo, String? dica, int? sugestao, String confirmar = 'Confirmar'}) {
  final c = TextEditingController(text: sugestao == null ? '' : (sugestao / 100).toStringAsFixed(2).replaceAll('.', ','));
  return showDialog<int>(
    context: context,
    builder: (ctx) => ClaTema(
      child: AlertDialog(
        backgroundColor: ClaCores.painel,
        title: Text(titulo),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          if (dica != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(dica, style: const TextStyle(color: ClaCores.texto2))),
          TextField(controller: c, autofocus: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(prefixText: 'T\$ ', labelText: 'Valor')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              final v = paraCentavos(c.text);
              if (v == null) return;
              Navigator.pop(ctx, v);
            },
            child: Text(confirmar),
          ),
        ],
      ),
    ),
  );
}

/// Resumo do estado da guerra para o botão do clã.
String resumoDaGuerra(Map? g) => switch (g?['estado']) {
      null => 'Sem guerra',
      'desafio' => 'Desafio pendente',
      'escalacao' => 'Escalação',
      'sabado' => 'Dia 1: em jogo',
      'domingo' => 'Dia 2: em jogo',
      'apurando' => 'Apurando',
      'finalizada' => 'Resultado',
      'anulada' => 'Anulada',
      _ => 'Ver guerra',
    };

/// 1. Página inicial dos clãs.
class ClaInicio extends StatefulWidget {
  const ClaInicio({super.key, required this.api, ClaApi? cla}) : _cla = cla;
  final Api api;
  final ClaApi? _cla;
  @override
  State<ClaInicio> createState() => _ClaInicioState();
}

class _ClaInicioState extends State<ClaInicio> {
  late final ClaApi _c = widget._cla ?? ClaApi(widget.api);
  Map<String, dynamic>? _d;
  String _resumoGuerra = 'Ver guerra', _resumoReserva = 'Ver reserva';
  List<Map<String, dynamic>> _top = const [];
  int? _nPedidos;
  bool _carregando = true;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar({bool forcar = false}) async {
    try {
      final r = await _c.meu(forcar: forcar);
      var resumoGuerra = 'Ver guerra', resumoReserva = 'Ver reserva';
      var top = <Map<String, dynamic>>[];
      int? nPedidos;
      final cla = r['cla'] as Map?;
      if (cla != null) {
        final id = cla['id'] as String;
        try {
          resumoGuerra = resumoDaGuerra((await _c.guerraAtual(id))['guerra'] as Map?);
        } catch (_) {}      // resumo é enfeite: o botão abre a guerra mesmo assim
        try {
          final m = (await _c.reserva(id))['minha'] as Map?;
          resumoReserva = m?['aberta'] == true ? tcentavos(m!['capital'] as num?) : 'Sem aplicação';
        } catch (_) {}
        try {
          final pd = (await widget.api.get('/clas/$id/pedidos'))['pedidos'] as List?;
          nPedidos = pd?.whereType<Map>().where((p) => p['meu'] != true && ((p['rec'] as num?) ?? 0) < ((p['max'] as num?) ?? 1)).length;
        } catch (_) {}
      } else {
        try {
          final rk = await _c.buscar(ordem: 'nivel');      // "Mais fortes": tem dados mesmo antes de algum clã pontuar na temporada
          top = ((rk['itens'] as List?) ?? const []).whereType<Map>().take(5).map((e) => Map<String, dynamic>.from(e)).toList();
        } catch (_) {}      // a prévia é enfeite: se falhar, a tela segue sem ela
      }
      if (mounted) setState(() {
        _d = r;
        _resumoGuerra = resumoGuerra;
        _resumoReserva = resumoReserva;
        _top = top;
        _nPedidos = nPedidos;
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

  Future<void> _abrir(Widget t) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => t));
    if (mounted) _carregar(forcar: true);
  }

  @override
  Widget build(BuildContext context) {
    final cla = _d?['cla'] as Map<String, dynamic>?;
    final cargo = cla?['meu_cargo'] as String?;
    final gerencia = cargo == 'lider' || cargo == 'oficial';
    return ClaTela(
      titulo: 'Clãs',
      acoes: [if (cla != null && gerencia) _menuGestao(cla['id'] as String, cargo!)],
      child: cla != null && !_carregando && _erro == null ? _hub(cla) : ClaEstado(
        carregando: _carregando,
        erro: _erro,
        aoTentar: () {
          setState(() {
            _carregando = true;
            _erro = null;
          });
          _carregar(forcar: true);
        },
        child: RefreshIndicator(
          onRefresh: () => _carregar(forcar: true),
          child: ListView(padding: const EdgeInsets.all(14), children: _semCla()),
        ),
      ),
    );
  }

  List<Widget> _semCla() {
    final convites = ((_d?['convites'] as List?) ?? const []).cast<Map<String, dynamic>>();
    return [
      ClaBanner(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Entre para um clã', style: TextStyle(fontFamily: 'Baloo2', fontSize: 22, fontWeight: FontWeight.w900, color: ClaCores.ouroClaro)),
          const SizedBox(height: 6),
          const Text('Jogue em equipe, participe das guerras de fim de semana e use a Reserva do Clã para aprender renda fixa com T\$ virtuais.', style: TextStyle(color: ClaCores.texto, height: 1.35)),
          const SizedBox(height: 14),
          ClaBotao('Buscar clãs', aoPressionar: () => _abrir(ClaBusca(api: widget.api, cla: _c))),
          const SizedBox(height: 8),
          ClaBotao('Criar meu clã', secundario: true, aoPressionar: () => _abrir(ClaCriar(api: widget.api, cla: _c))),
        ]),
      ),
      const ClaTitulo('Ranking de clãs'),
      for (final x in _top) CartaoClaLista(clan: x, aoAbrir: () => _abrir(ClaPerfil(api: widget.api, clanId: x['id'] as String, cla: _c))),
      ClaPainel(aoTocar: () => _abrir(ClaRanking(api: widget.api, cla: _c)), child: const Row(children: [Icon(Icons.emoji_events_outlined, color: ClaCores.ouro), SizedBox(width: 10), Expanded(child: Text('Ver ranking completo')), Icon(Icons.chevron_right, color: ClaCores.texto2)])),
      if (convites.isNotEmpty) ...[
        const ClaTitulo('Convites recebidos'),
        for (final cv in convites)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ClaPainel(
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${cv['nome']} [${cv['sigla']}]', style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text('Depósito mínimo ${tcentavos(cv['deposito_minimo'] as num?)} · expira ${dataBr(cv['expira_em'] as String?)}', style: const TextStyle(color: ClaCores.texto2, fontSize: 12)),
                  ]),
                ),
                TextButton(
                  onPressed: () async {
                    await _c.recusarConvite(cv['clan_id'] as String);
                    _carregar(forcar: true);
                  },
                  child: const Text('Recusar'),
                ),
                FilledButton(onPressed: () => _abrir(ClaPerfil(api: widget.api, clanId: cv['clan_id'] as String, cla: _c)), child: const Text('Ver')),
              ]),
            ),
          ),
      ],
    ];
  }

  Widget _menuGestao(String id, String cargo) => PopupMenuButton<String>(
        tooltip: 'Gestão do clã',
        icon: const Icon(Icons.settings_rounded, color: ClaCores.ouro),
        color: ClaCores.painel2,
        onSelected: (v) => switch (v) {
          'recrutamento' => _abrir(ClaRecrutamento(api: _c, clanId: id, cargo: cargo)),
          'moderacao' => _abrir(ClaModeracao(api: _c, clanId: id)),
          'editar' => _abrir(ClaEditar(api: _c, clanId: id)),
          _ => _abrir(EscreverTela(api: widget.api, paraCla: id)),   // aviso: só o líder (chega nas Mensagens de cada membro)
        },
        itemBuilder: (_) => [
          const PopupMenuItem(value: 'recrutamento', child: ListTile(leading: Icon(Icons.person_add_alt_1_outlined), title: Text('Recrutamento'))),
          const PopupMenuItem(value: 'moderacao', child: ListTile(leading: Icon(Icons.shield_outlined), title: Text('Moderação'))),
          if (cargo == 'lider') const PopupMenuItem(value: 'editar', child: ListTile(leading: Icon(Icons.edit_outlined), title: Text('Editar clã'))),
          if (cargo == 'lider') const PopupMenuItem(value: 'aviso', child: ListTile(leading: Icon(Icons.campaign_outlined), title: Text('Aviso para o clã'))),
        ],
      );

  Widget _botaoHub(Key k, String icone, String titulo, String resumo, VoidCallback aoTocar, {IconData? simbolo}) {
    final forma = BeveledRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: ClaCores.ouro, width: 2.5));
    return Material(
      key: k,
      color: ClaCores.painel,
      shape: forma,
      elevation: 2,
      shadowColor: ClaCores.ouro.withValues(alpha: .5),
      child: InkWell(
        customBorder: forma,
        onTap: aoTocar,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
          child: Stack(children: [
            Column(mainAxisSize: MainAxisSize.min, children: [
              if (simbolo != null)
                SizedBox(height: 58, child: Icon(simbolo, size: 46, color: ClaCores.ouroClaro, shadows: const [Shadow(color: ClaCores.ouro, blurRadius: 12)]))
              else
                Image.asset('assets/cla/$icone.webp', height: 58, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.shield_rounded, color: ClaCores.ouro, size: 34)),
              const SizedBox(height: 6),
              FittedBox(fit: BoxFit.scaleDown, child: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 19))),
              const SizedBox(height: 2),
              Text(resumo, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: const TextStyle(color: ClaCores.neon, fontSize: 12.5, fontWeight: FontWeight.w700)),
            ]),
            const Positioned(right: 0, bottom: 0, child: Icon(Icons.chevron_right_rounded, color: ClaCores.roxoSuave, size: 20)),
          ]),
        ),
      ),
    );
  }

  Widget _hub(Map<String, dynamic> cla) {
    final id = cla['id'] as String;
    final cargo = cla['meu_cargo'] as String?;
    final gerencia = cargo == 'lider' || cargo == 'oficial';
    final nomes = {for (final m in (cla['membros_lista'] as List? ?? const [])) (m as Map)['email'] as String: m['nome'] as String};
    final eu = _d?['eu'] as String? ?? '';
    final cabecalho = ClaPainel(
        destaque: true,
        arte: 'kit_castelo',
        larguraArte: 190,
        aoTocar: () => _abrir(ClaPerfil(api: widget.api, clanId: id, cla: _c)),
        child: Row(children: [
          BrasaoClan(brasao: cla['brasao'] as String?, tamanho: 56),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(cla['nome'] as String, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
              const SizedBox(height: 2),
              Wrap(spacing: 6, runSpacing: 4, children: [
                ClaChip('[${cla['sigla']}]', cor: ClaCores.ouro),
                ClaChip('Nível ${cla['nivel']}', cor: const Color(0xFF9B7BFF)),
                ClaChip('${cla['membros']}/20', cor: const Color(0xFF5C9AFF)),
                ClaChip(cargosNome[cargo] ?? '—', cor: ClaCores.verde),
              ]),
            ]),
          ),
          const SizedBox(width: 8),
        ]),
      );
    final online = ((cla['membros_lista'] as List?) ?? const []).whereType<Map>().where((m) => m['online'] == true).length;
    Widget dado(Key k, IconData ic, Color cor, String valor, String rotulo) => Expanded(
          child: Container(
            key: k,
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            decoration: BoxDecoration(color: const Color(0x55071433), borderRadius: BorderRadius.circular(10), border: Border.all(color: cor.withValues(alpha: .5))),
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(ic, color: cor, size: 18),
                const SizedBox(width: 4),
                Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(valor, style: TextStyle(color: cor, fontWeight: FontWeight.w900, fontSize: 17)))),
              ]),
              FittedBox(fit: BoxFit.scaleDown, child: Text(rotulo, style: const TextStyle(color: ClaCores.texto2, fontSize: 11, fontWeight: FontWeight.w700))),
            ]),
          ),
        );
    final topo = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      cabecalho,
      const SizedBox(height: 6),
      Row(children: [
        dado(const Key('cla_pontos'), Icons.emoji_events_rounded, ClaCores.ouro, '${cla['pontos_guerra'] ?? 0}', 'Pontos de guerra'),
        const SizedBox(width: 6),
        dado(const Key('cla_online'), Icons.circle, ClaCores.verde, '$online/${cla['membros']}', 'Online agora'),
        const SizedBox(width: 6),
        dado(const Key('cla_pedidos'), Icons.volunteer_activism_rounded, const Color(0xFFFF8AE2), _nPedidos == null ? '—' : '$_nPedidos', 'Pedidos p/ doar'),
      ]),
    ]);
    final botoes = [
      _botaoHub(const ValueKey('hub_cla'), 'kit_icone_escudo', 'Clã', '${cla['membros']}/20 membros', () => _abrir(ClaPerfil(api: widget.api, clanId: id, cla: _c, eu: eu))),
      _botaoHub(const ValueKey('hub_guerra'), 'kit_icone_espadas', 'Guerra', _resumoGuerra, () => _abrir(ClaGuerraHub(api: widget.api, cla: _c, clanId: id, cargo: cargo ?? 'membro', eu: eu))),
      _botaoHub(const ValueKey('hub_reserva'), 'kit_icone_bau', 'Reserva', _resumoReserva, () => _abrir(ClaReserva(api: _c, clanId: id))),
      _botaoHub(const ValueKey('hub_cartas'), '', 'Cartas', 'Doe e peça', () => _abrir(ClaDoacoes(api: widget.api, clanId: id, nomes: nomes)),
          simbolo: Icons.style_rounded),
    ];
    final chat = ClaChat(api: _c, clanId: id, eu: eu, nomes: nomes, moderador: gerencia, embutido: true, pedidos: true);
    final moldura = BeveledRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: ClaCores.neon, width: 2));
    final caixaChat = Material(
      color: ClaCores.painel,
      shape: moldura,
      clipBehavior: Clip.antiAlias,
      child: Stack(children: [
        // o salão de tochas e estandartes no fundo, escurecido para as mensagens continuarem legíveis
        Positioned.fill(child: Image.asset('assets/cla/kit_salao.webp', fit: BoxFit.cover, color: const Color(0xCC071433), colorBlendMode: BlendMode.darken, errorBuilder: (_, __, ___) => const SizedBox.shrink())),
        chat,
      ]),
    );
    return LayoutBuilder(builder: (context, caixa) {
      if (caixa.maxWidth >= 900) {
        // tablet: cabeçalho e botões à esquerda, bate-papo ocupando a direita
        return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            width: 380,
            child: ListView(padding: const EdgeInsets.all(14), children: [
              topo,
              const SizedBox(height: 12),
              for (final b in botoes) Padding(padding: const EdgeInsets.only(bottom: 10), child: b),
            ]),
          ),
          Expanded(child: Padding(padding: const EdgeInsets.fromLTRB(0, 14, 14, 14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [const ClaTitulo('Bate-papo'), Expanded(child: caixaChat)]))),
        ]);
      }
      final linha = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < botoes.length; i++) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: botoes[i])],
      ]);
      if (caixa.maxHeight < 620) {
        // tela baixa (ou fonte grande): a página rola e o bate-papo ganha altura fixa, para nada ficar espremido
        return ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 10), children: [topo, const SizedBox(height: 10), linha, const ClaTitulo('Bate-papo'), SizedBox(height: 380, child: caixaChat)]);
      }
      return Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [topo, const SizedBox(height: 10), linha, const ClaTitulo('Bate-papo'), Expanded(child: caixaChat)]),
      );
    });
  }
}

/// 2. Busca de clãs (com paginação e ordenação).
class ClaBusca extends StatefulWidget {
  const ClaBusca({super.key, required this.api, required this.cla});
  final Api api;
  final ClaApi cla;
  @override
  State<ClaBusca> createState() => _ClaBuscaState();
}

class _ClaBuscaState extends State<ClaBusca> {
  final _q = TextEditingController();
  final List<Map<String, dynamic>> _itens = [];
  Timer? _deb;
  int _pagina = 0;
  bool _mais = false, _carregando = true, _buscando = false;
  String _ordem = 'nivel';
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar(zerar: true);
  }

  @override
  void dispose() {
    _deb?.cancel();
    _q.dispose();
    super.dispose();
  }

  Future<void> _carregar({bool zerar = false}) async {
    if (_buscando) return;
    _buscando = true;
    if (zerar) _pagina = 0;
    try {
      final r = await widget.cla.buscar(busca: _q.text.trim(), pagina: _pagina, ordem: _ordem);
      if (!mounted) return;
      setState(() {
        if (zerar) _itens.clear();
        _itens.addAll((r['itens'] as List).cast<Map<String, dynamic>>());
        _mais = r['tem_mais'] == true;
        _carregando = false;
        _erro = null;
      });
    } catch (e) {
      if (mounted) setState(() {
        _carregando = false;
        _erro = e.toString();
      });
    } finally {
      _buscando = false;
    }
  }

  Widget _filtro(IconData icone, String texto, String chave) {
    final sel = _ordem == chave;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: sel,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            setState(() => _ordem = chave);
            _carregar(zerar: true);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: sel ? ClaCores.painel2 : ClaCores.painel,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: sel ? ClaCores.ouro : ClaCores.borda, width: sel ? 1.5 : 1),
              boxShadow: sel ? [BoxShadow(color: ClaCores.ouro.withValues(alpha: .25), blurRadius: 10)] : null,
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icone, size: 20, color: sel ? ClaCores.ouroClaro : ClaCores.roxoSuave),
              const SizedBox(width: 8),
              Text(texto, style: TextStyle(fontWeight: FontWeight.w800, color: sel ? ClaCores.ouroClaro : ClaCores.texto)),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ClaTela(
        titulo: 'Buscar clãs',
        child: Column(children: [
          const _CabecalhoBusca(),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: TextField(
              controller: _q,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'Nome do clã',
                isDense: true,
                filled: true,
                fillColor: ClaCores.painel,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: ClaCores.borda)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: ClaCores.ouro, width: 1.5)),
              ),
              onChanged: (_) {
                _deb?.cancel();
                _deb = Timer(const Duration(milliseconds: 450), () => _carregar(zerar: true)); // espera parar de digitar: menos consultas
              },
            ),
          ),
          SizedBox(
            height: 50,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 14), children: [
              _filtro(Icons.workspace_premium_rounded, 'Mais fortes', 'nivel'),
              _filtro(Icons.groups_rounded, 'Mais cheios', 'membros'),
              _filtro(Icons.sort_by_alpha_rounded, 'A–Z', 'nome'),
            ]),
          ),
          Expanded(
            child: ClaEstado(
              carregando: _carregando,
              erro: _erro,
              aoTentar: () => _carregar(zerar: true),
              vazio: _itens.isEmpty && !_carregando && _erro == null ? 'Nenhum clã encontrado.' : null,
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 8, 14, 14),
                itemCount: _itens.length + (_mais ? 1 : 0),
                itemBuilder: (c, i) {
                  if (i >= _itens.length) {
                    return Padding(padding: const EdgeInsets.all(8), child: ClaBotao('Carregar mais', secundario: true, aoPressionar: () {
                      _pagina++;
                      _carregar();
                    }));
                  }
                  final x = _itens[i];
                  return CartaoClaLista(clan: x, aoAbrir: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ClaPerfil(api: widget.api, clanId: x['id'] as String, cla: widget.cla))));
                },
              ),
            ),
          ),
        ]),
      );
}

/// Faixa do topo da busca: a arte do urso rei à direita e a frase à esquerda.
class _CabecalhoBusca extends StatelessWidget {
  const _CabecalhoBusca();

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, caixa) {
        final h = (caixa.maxWidth / 3.4).clamp(110.0, 200.0).toDouble();
        return SizedBox(
          height: h,
          child: Stack(fit: StackFit.expand, children: [
            const ColoredBox(color: ClaCores.painel),
            // a arte inteira, urso à direita; o resto é o fundo escuro, com a borda esquerda da imagem esmaecendo para não aparecer emenda
            Align(
              alignment: Alignment.centerRight,
              child: SizedBox(
                width: (h * 981 / 416).clamp(0.0, caixa.maxWidth).toDouble(),
                height: h,
                child: Stack(fit: StackFit.expand, children: [
                  Image.asset('assets/cla/urso_muralha.webp', fit: BoxFit.fitHeight, alignment: Alignment.centerRight, errorBuilder: (_, __, ___) => const ColoredBox(color: ClaCores.painel2)),
                  const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [ClaCores.painel, Color(0x00171230)], stops: [0, .3], begin: Alignment.centerLeft, end: Alignment.centerRight))),
                ]),
              ),
            ),
            const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xF2071433), Color(0xB3071433), Color(0x00071433)], stops: [0, .5, .85], begin: Alignment.centerLeft, end: Alignment.centerRight))),
            Padding(
              padding: EdgeInsets.fromLTRB(16, 8, caixa.maxWidth * .42, 8),
              child: const Align(alignment: Alignment.centerLeft, child: Text('Encontre o clã ideal para fazer parte de grandes conquistas. Junte-se a outros jogadores e mostre sua força no mercado!', style: TextStyle(color: ClaCores.texto2, fontSize: 13, height: 1.3))),
            ),
            const Align(alignment: Alignment.bottomCenter, child: Divider(height: 1, color: ClaCores.ouro)),
          ]),
        );
      });
}

/// Cartão de um clã nas listas (busca e tela inicial): medalha da posição, brasão, nome, lema, membros, pontos de guerra e botão Entrar.
class CartaoClaLista extends StatelessWidget {
  const CartaoClaLista({super.key, required this.clan, required this.aoAbrir});
  final Map<String, dynamic> clan;
  final VoidCallback aoAbrir;

  @override
  Widget build(BuildContext context) {
    final x = clan;
    final pos = (x['posicao'] as num?)?.toInt() ?? 0;
    final primeiro = pos == 1;
    final abrir = aoAbrir;
    final nome = Row(children: [
      Flexible(child: Text('${x['nome']}'.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, letterSpacing: .3))),
      if (primeiro) const Padding(padding: EdgeInsets.only(left: 6), child: Icon(Icons.workspace_premium_rounded, size: 18, color: ClaCores.ouro)),
    ]);
    final lema = Text((x['lema'] as String?)?.isNotEmpty == true ? x['lema'] as String : 'Sem lema', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: ClaCores.texto2, fontSize: 12));
    final privado = x['publico'] != 1 && x['publico'] != true;
    Widget estat(IconData i, String t) => Row(mainAxisSize: MainAxisSize.min, children: [Icon(i, size: 18, color: ClaCores.roxoSuave), const SizedBox(width: 6), Text(t, style: const TextStyle(fontWeight: FontWeight.w700))]);
    final membros = estat(Icons.groups_rounded, '${x['membros']}/20');
    final pontos = estat(Icons.sports_kabaddi_outlined, tpontos(x['pontos_guerra'] as num?));
    final entrar = ClaBotao('Entrar', compacto: true, secundario: !primeiro, aoPressionar: abrir);
    return LayoutBuilder(builder: (context, caixa) {
      final largo = caixa.maxWidth >= 520;
      final info = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [nome, const SizedBox(height: 2), lema, if (privado) const Padding(padding: EdgeInsets.only(top: 4), child: ClaChip('PRIVADO', cor: ClaCores.texto2))]);
      final miolo = largo
          ? Row(children: [
              BrasaoClan(brasao: x['brasao'] as String?, tamanho: 60),
              const SizedBox(width: 14),
              Expanded(child: info),
              const SizedBox(width: 12),
              Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [membros, const SizedBox(height: 6), pontos]),
              const SizedBox(width: 20),
              entrar,
            ])
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [BrasaoClan(brasao: x['brasao'] as String?, tamanho: 48), const SizedBox(width: 12), Expanded(child: info)]),
              const SizedBox(height: 10),
              Row(children: [Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Row(mainAxisSize: MainAxisSize.min, children: [membros, const SizedBox(width: 14), pontos]))), const SizedBox(width: 8), entrar]),
            ]);
      return Padding(
        padding: const EdgeInsets.only(bottom: 10, top: 4),
        child: Stack(clipBehavior: Clip.none, children: [
          ClaPainel(destaque: primeiro, padding: const EdgeInsets.fromLTRB(20, 12, 12, 12), aoTocar: abrir, child: miolo),
          if (pos > 0) Positioned(left: -4, top: -6, child: MedalhaRank(posicao: pos, tamanho: 36)),
        ]),
      );
    });
  }
}

/// 3. Criação de clã. O servidor valida tudo (nome, sigla, limites, taxa, saldo); o app só envia com uma `chave` de operação.
class ClaCriar extends StatefulWidget {
  const ClaCriar({super.key, required this.api, required this.cla});
  final Api api;
  final ClaApi cla;
  @override
  State<ClaCriar> createState() => _ClaCriarState();
}

class _ClaCriarState extends State<ClaCriar> {
  final _nome = TextEditingController(), _sigla = TextEditingController(), _lema = TextEditingController(), _desc = TextEditingController();
  final _depMin = TextEditingController(text: '200,00'), _depFund = TextEditingController(text: '500,00');
  String _brasao = 'coroa';
  bool _publico = true, _aprov = false, _enviando = false;
  final String _chave = chaveOp();
  String? _erro;

  Future<void> _criar() async {
    final dm = paraCentavos(_depMin.text), df = paraCentavos(_depFund.text);
    if (dm == null || df == null) {
      setState(() => _erro = 'Informe os valores de depósito.');
      return;
    }
    setState(() {
      _enviando = true;
      _erro = null;
    });
    try {
      final r = await widget.cla.criar({
        'chave': _chave,
        'deposito': df,
        'nome': _nome.text,
        'sigla': _sigla.text,
        'lema': _lema.text,
        'descricao': _desc.text,
        'brasao': _brasao,
        'publico': _publico,
        'deposito_minimo': dm,
        'aprovacao_manual': _aprov,
      });
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => ClaPerfil(api: widget.api, clanId: r['clan_id'] as String, cla: widget.cla)));
    } catch (e) {
      if (mounted) setState(() {
        _enviando = false;
        _erro = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) => ClaTela(
        titulo: 'Criar clã',
        child: ListView(padding: const EdgeInsets.all(14), children: [
          TextField(controller: _nome, maxLength: 24, decoration: const InputDecoration(labelText: 'Nome do clã')),
          TextField(controller: _sigla, maxLength: 4, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'Sigla (2 a 4 letras)')),
          TextField(controller: _lema, maxLength: 60, decoration: const InputDecoration(labelText: 'Lema')),
          TextField(controller: _desc, maxLength: 300, maxLines: 3, decoration: const InputDecoration(labelText: 'Descrição')),
          const ClaTitulo('Brasão'),
          Wrap(spacing: 10, children: [
            for (final b in brasoes)
              GestureDetector(
                key: ValueKey('brasao_$b'),
                onTap: () => setState(() => _brasao = b),
                child: Semantics(
                  label: 'Brasão $b${_brasao == b ? ', selecionado' : ''}',
                  button: true,
                  child: Opacity(opacity: _brasao == b ? 1 : .5, child: Container(padding: const EdgeInsets.all(4), decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: _brasao == b ? ClaCores.ouro : Colors.transparent, width: 2)), child: BrasaoClan(brasao: b, tamanho: 52))),
                ),
              ),
          ]),
          const ClaTitulo('Recrutamento'),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: _publico, onChanged: (v) => setState(() => _publico = v), title: const Text('Clã público'), subtitle: const Text('Privado: só entra por convite ou solicitação aprovada'), activeColor: ClaCores.ouro),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: _aprov, onChanged: (v) => setState(() => _aprov = v), title: const Text('Aprovar solicitações'), subtitle: const Text('Mesmo sendo público, quem quer entrar precisa ser aprovado'), activeColor: ClaCores.ouro),
          TextField(controller: _depMin, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Depósito mínimo para entrar', prefixText: 'T\$ ')),
          const SizedBox(height: 10),
          TextField(controller: _depFund, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Seu depósito inicial na Reserva', prefixText: 'T\$ ')),
          const SizedBox(height: 8),
          const Text('Criar um clã tem uma taxa em T\$ definida pelo servidor (não volta) e o depósito inicial fica na SUA Reserva: só você o movimenta. A Reserva é educacional, com T\$ virtuais.', style: TextStyle(color: ClaCores.texto2, fontSize: 12, height: 1.35)),
          if (_erro != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_erro!, style: const TextStyle(color: ClaCores.vermelho))),
          const SizedBox(height: 14),
          ClaBotao('Criar clã', aoPressionar: _criar, ocupado: _enviando),
        ]),
      );
}

/// 4. Perfil do clã (visão pública ou de membro) com Entrar / Solicitar / membros / sair.
class ClaPerfil extends StatefulWidget {
  const ClaPerfil({super.key, required this.api, required this.clanId, required this.cla, this.eu});
  final Api api;
  final String clanId;
  final ClaApi cla;
  final String? eu;   // quem está vendo: com ele (e sendo membro) aparece o atalho de Votações
  @override
  State<ClaPerfil> createState() => _ClaPerfilState();
}

class _ClaPerfilState extends State<ClaPerfil> {
  Map<String, dynamic>? _d;
  bool _carregando = true, _ocupado = false;
  String? _erro;
  String _chaveEntrada = chaveOp();

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar({bool forcar = false}) async {
    try {
      final r = await widget.cla.detalhe(widget.clanId, forcar: forcar);
      if (mounted) setState(() {
        _d = r;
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

  Future<void> _entrar() async {
    final d = _d!;
    final v = await pedirValor(context,
        titulo: 'Entrar no clã', dica: 'Depósito inicial único na Reserva do Clã (mínimo ${tcentavos(d['deposito_minimo'] as num?)}). Fica no SEU nome e você pode resgatar. Sem novos aportes depois.', sugestao: (d['deposito_minimo'] as num?)?.toInt(), confirmar: 'Depositar e entrar');
    if (v == null || !mounted) return;
    setState(() => _ocupado = true);
    try {
      await widget.cla.entrar(widget.clanId, v, _chaveEntrada); // a mesma chave se tocar de novo: o servidor não cobra duas vezes
      if (!mounted) return;
      aviso(context, 'Você entrou no clã!');
      _chaveEntrada = chaveOp();
      await _carregar(forcar: true);
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _solicitar() async {
    try {
      await widget.cla.solicitar(widget.clanId, '');
      if (mounted) aviso(context, 'Solicitação enviada. Se for aprovada, volte aqui para depositar e entrar.');
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
    }
  }

  Future<void> _sair() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => ClaTema(
        child: AlertDialog(
          backgroundColor: ClaCores.painel,
          title: const Text('Sair do clã?'),
          content: const Text('Você receberá todo o seu saldo da Reserva (capital + rendimentos + dividendos) na Carteira. O líder precisa transferir a liderança antes de sair.'),
          actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Ficar')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sair e resgatar'))],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await widget.cla.sair(widget.clanId);
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final cargo = d?['meu_cargo'] as String?;
    return ClaTela(
      titulo: d == null ? 'Clã' : '${d['nome']}',
      acoes: [
        if (cargo != null && widget.eu != null)
          IconButton(
            tooltip: 'Votações',
            icon: const Icon(Icons.how_to_vote_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ClaVotacoes(api: widget.cla, clanId: widget.clanId, eu: widget.eu!, nomes: {for (final m in (d?['membros_lista'] as List? ?? const [])) (m as Map)['email'] as String: m['nome'] as String}))),
          ),
        if (cargo == 'lider')
          IconButton(
            tooltip: 'Editar clã',
            icon: const Icon(Icons.edit_outlined, color: ClaCores.ouro),
            onPressed: () async {
              final salvou = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => ClaEditar(api: widget.cla, clanId: widget.clanId)));
              if (salvou == true && mounted) _carregar(forcar: true);
            },
          ),
      ],
      child: ClaEstado(
        carregando: _carregando,
        erro: _erro,
        aoTentar: () {
          setState(() {
            _carregando = true;
            _erro = null;
          });
          _carregar(forcar: true);
        },
        child: d == null
            ? const SizedBox.shrink()
            : ListView(padding: const EdgeInsets.all(14), children: [
                ClaPainel(
                  destaque: true,
                  arteEsq: 'ref_lateral_esq',
                  arte: 'ref_lateral_dir',
                  larguraArte: 120,
                  child: Column(children: [
                    Container(height: 6, width: 90, decoration: capaDecoracao(d['capa'] as String?).copyWith(borderRadius: BorderRadius.circular(6))),   // a cor da capa escolhida, como um filete
                    const SizedBox(height: 10),
                    Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [BandeiraClan(brasao: d['brasao'] as String?, altura: 110), const SizedBox(width: 16), BrasaoClan(brasao: d['brasao'] as String?, tamanho: 72)]),
                    const SizedBox(height: 8),
                    Text('${d['nome']} [${d['sigla']}]', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                    if ((d['lema'] as String? ?? '').isNotEmpty) Text('"${d['lema']}"', style: const TextStyle(color: ClaCores.ouroClaro, fontStyle: FontStyle.italic)),
                    const SizedBox(height: 8),
                    Wrap(alignment: WrapAlignment.center, spacing: 6, children: [
                      ClaChip('Nível ${d['nivel']}', cor: const Color(0xFF9B7BFF)),
                      ClaChip('${tpontos(d['pontos_guerra'] as num?)} pts de guerra', cor: ClaCores.ouro),
                      ClaChip('${d['membros']}/20 membros', cor: const Color(0xFF5C9AFF)),
                      ClaChip(d['publico'] == 1 || d['publico'] == true ? 'Público' : 'Privado', cor: d['publico'] == 1 || d['publico'] == true ? ClaCores.verde : ClaCores.texto2),
                    ]),
                    if ((d['descricao'] as String? ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(d['descricao'] as String, textAlign: TextAlign.center, style: const TextStyle(color: ClaCores.texto2, height: 1.35))),
                    const SizedBox(height: 10),
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.savings_rounded, color: ClaCores.ouro, size: 18),
                      const SizedBox(width: 6),
                      Flexible(child: Text('Depósito mínimo para entrar: ${tcentavos(d['deposito_minimo'] as num?)}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700))),
                    ]),
                  ]),
                ),
                const SizedBox(height: 12),
                if (cargo == null) ...[
                  ClaBotao('Entrar no clã', aoPressionar: _entrar, ocupado: _ocupado),
                  const SizedBox(height: 8),
                  ClaBotao('Pedir para entrar', secundario: true, aoPressionar: _solicitar),
                  const Padding(padding: EdgeInsets.only(top: 8), child: Text('Clãs privados ou com aprovação só aceitam quem tem convite ou solicitação aprovada. O servidor confere.', style: TextStyle(color: ClaCores.texto2, fontSize: 12))),
                ] else ...[
                  _TituloComIcone(Icons.groups_rounded, 'Membros (${(d['membros_lista'] as List?)?.length ?? 0})'),
                  for (final m in (d['membros_lista'] as List).cast<Map<String, dynamic>>()) _linhaMembro(m, cargo),
                  const SizedBox(height: 14),
                  ClaBotao('Sair do clã', perigo: true, icone: const Icon(Icons.logout_rounded, size: 22), aoPressionar: _sair),
                ],
                const _TituloComIcone(Icons.forum_rounded, 'Histórico do clã'),
                if (cargo != null) _Historico(cla: widget.cla, clanId: widget.clanId) else const Text('O histórico é visível só para membros.', style: TextStyle(color: ClaCores.texto2)),
              ]),
      ),
    );
  }

  Widget _linhaMembro(Map<String, dynamic> m, String meuCargo) {
    final cg = m['cargo'] as String;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: ClaPainel(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(shape: BoxShape.circle, color: m['online'] == true ? ClaCores.verde : ClaCores.borda)),
          const SizedBox(width: 10),
          Expanded(child: Text(m['nome'] as String, style: const TextStyle(fontWeight: FontWeight.w700))),
          ClaChip(cargosNome[cg] ?? cg, cor: cg == 'lider' ? ClaCores.ouro : (cg == 'oficial' ? ClaCores.roxoSuave : ClaCores.texto2)),
          if (meuCargo == 'lider' && cg != 'lider')
            PopupMenuButton<String>(
              color: ClaCores.painel2,
              onSelected: (v) async {
                try {
                  if (v == 'lideranca') {
                    await widget.cla.lideranca(widget.clanId, m['email'] as String);
                  } else {
                    await widget.cla.cargo(widget.clanId, m['email'] as String, v);
                  }
                  await _carregar(forcar: true);
                } catch (e) {
                  if (mounted) aviso(context, e.toString(), erro: true);
                }
              },
              itemBuilder: (_) => [
                if (cg != 'oficial') const PopupMenuItem(value: 'oficial', child: Text('Nomear oficial')),
                if (cg != 'veterano') const PopupMenuItem(value: 'veterano', child: Text('Nomear veterano')),
                if (cg != 'membro') const PopupMenuItem(value: 'membro', child: Text('Voltar a membro')),
                const PopupMenuItem(value: 'lideranca', child: Text('Transferir liderança')),
              ],
            ),
          if ((meuCargo == 'lider' || meuCargo == 'oficial') && cg != 'lider')
            IconButton(
              tooltip: 'Abrir votação de expulsão',
              icon: const Icon(Icons.gavel_rounded, size: 20, color: ClaCores.texto2),
              onPressed: () async {
                final motivo = TextEditingController();
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (c) => ClaTema(
                    child: AlertDialog(
                      backgroundColor: ClaCores.painel,
                      title: Text('Votação contra ${m['nome']}'),
                      content: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Text('Expulsão só por votação dos membros (7+ dias de clã), com 24 h de defesa. O membro recebe tudo da Reserva de volta.', style: TextStyle(color: ClaCores.texto2, fontSize: 12)),
                        TextField(controller: motivo, maxLines: 3, decoration: const InputDecoration(labelText: 'Motivo (obrigatório)')),
                      ]),
                      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Abrir votação'))],
                    ),
                  ),
                );
                if (ok != true || !mounted) return;
                try {
                  await widget.cla.abrirExpulsao(widget.clanId, m['email'] as String, motivo.text);
                  if (mounted) aviso(context, 'Votação aberta. Veja em Votações e liderança.');
                } catch (e) {
                  if (mounted) aviso(context, e.toString(), erro: true);
                }
              },
            ),
        ]),
      ),
    );
  }
}

/// Histórico (entradas, saídas, cargos, guerras...) paginado.
class _Historico extends StatefulWidget {
  const _Historico({required this.cla, required this.clanId});
  final ClaApi cla;
  final String clanId;
  @override
  State<_Historico> createState() => _HistoricoState();
}

class _HistoricoState extends State<_Historico> {
  final List<Map<String, dynamic>> _itens = [];
  bool _carregando = true, _fim = false;
  String? _erro;

  static const _rot = {
    'criou': 'Clã criado', 'entrou': 'Entrou no clã', 'saiu': 'Saiu do clã', 'expulso': 'Expulso por votação', 'promovido': 'Promovido', 'rebaixado': 'Cargo alterado', 'lider_alterado': 'Nova liderança',
    'guerra_finalizada': 'Guerra encerrada', 'guerra_anulada': 'Guerra anulada', 'silenciado': 'Silenciado', 'sucessao_aberta': 'Votação de liderança aberta', 'escalacao_trocada': 'Escalação alterada',
  };

  @override
  void initState() {
    super.initState();
    _mais();
  }

  Future<void> _mais() async {
    try {
      final r = await widget.cla.historico(widget.clanId, antes: _itens.isEmpty ? null : _itens.last['criado_em'] as String);
      final novos = (r['itens'] as List).cast<Map<String, dynamic>>();
      if (mounted) setState(() {
        _itens.addAll(novos);
        _fim = novos.length < 30;
        _carregando = false;
      });
    } catch (e) {
      if (mounted) setState(() {
        _erro = e.toString();
        _carregando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_carregando) return const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator(color: ClaCores.ouro)));
    if (_erro != null) return Text(_erro!, style: const TextStyle(color: ClaCores.vermelho));
    if (_itens.isEmpty) return const Text('Sem registros ainda.', style: TextStyle(color: ClaCores.texto2));
    if (_itens.length == 1) {
      final h = _itens.first;
      return ClaPainel(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(children: [
          SizedBox(height: 150, child: Image.asset('assets/cla/ref_urso_cla.webp', fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox.shrink())),
          const SizedBox(height: 6),
          Text(_rot[h['tipo']] ?? '${h['tipo']}', style: const TextStyle(fontWeight: FontWeight.w700)),
          Text('${(h['email'] as String).split('@').first} · ${dataBr(h['criado_em'] as String?)}', style: const TextStyle(color: ClaCores.texto2, fontSize: 12)),
        ]),
      );
    }
    return Column(children: [
      for (final h in _itens)
        ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: const Icon(Icons.history_rounded, size: 18, color: ClaCores.roxoSuave), title: Text(_rot[h['tipo']] ?? '${h['tipo']}'), subtitle: Text('${(h['email'] as String).split('@').first} · ${dataBr(h['criado_em'] as String?)}', style: const TextStyle(color: ClaCores.texto2, fontSize: 11))),
      if (!_fim) TextButton(onPressed: _mais, child: const Text('Ver mais')),
    ]);
  }
}

/// 5. Recrutamento: solicitações pendentes, convites e regras de entrada (líder e oficiais).
class ClaRecrutamento extends StatefulWidget {
  const ClaRecrutamento({super.key, required this.api, required this.clanId, required this.cargo});
  final ClaApi api;
  final String clanId;
  final String cargo;
  @override
  State<ClaRecrutamento> createState() => _ClaRecrutamentoState();
}

class _ClaRecrutamentoState extends State<ClaRecrutamento> {
  List<Map<String, dynamic>> _sol = [];
  bool _carregando = true;
  String? _erro;
  final _email = TextEditingController();

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.api.solicitacoes(widget.clanId);
      if (mounted) setState(() {
        _sol = (r['itens'] as List).cast<Map<String, dynamic>>();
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

  Future<void> _decidir(Map<String, dynamic> s, bool ok) async {
    try {
      await widget.api.decidirSolicitacao(widget.clanId, s['id'] as String, ok);
      await _carregar();
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
    }
  }

  Future<void> _convidar() async {
    try {
      await widget.api.convidar(widget.clanId, _email.text.trim());
      _email.clear();
      if (mounted) aviso(context, 'Convite enviado.');
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
    }
  }

  Future<void> _regras() async {
    final min = await pedirValor(context, titulo: 'Depósito mínimo do clã', dica: 'Vale para novos membros. O servidor confere os limites globais.');
    if (min == null || !mounted) return;
    try {
      await widget.api.editar(widget.clanId, {'deposito_minimo': min});
      if (mounted) aviso(context, 'Depósito mínimo atualizado.');
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
    }
  }

  @override
  Widget build(BuildContext context) => ClaTela(
        titulo: 'Recrutamento',
        child: ListView(padding: const EdgeInsets.all(14), children: [
          const ClaTitulo('Convidar jogador'),
          Row(children: [
            Expanded(child: TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(hintText: 'E-mail do jogador', isDense: true))),
            const SizedBox(width: 8),
            FilledButton(onPressed: _convidar, child: const Text('Convidar')),
          ]),
          if (widget.cargo == 'lider') ...[const SizedBox(height: 12), ClaBotao('Alterar depósito mínimo', secundario: true, aoPressionar: _regras)],
          const ClaTitulo('Solicitações para entrar'),
          if (_carregando)
            const Center(child: CircularProgressIndicator(color: ClaCores.ouro))
          else if (_erro != null)
            ClaEstado(erro: _erro, aoTentar: _carregar)
          else if (_sol.isEmpty)
            const Text('Nenhuma solicitação pendente.', style: TextStyle(color: ClaCores.texto2))
          else
            for (final s in _sol)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ClaPainel(
                  child: Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text((s['email'] as String).split('@').first, style: const TextStyle(fontWeight: FontWeight.w800)), if ((s['mensagem'] as String).isNotEmpty) Text(s['mensagem'] as String, style: const TextStyle(color: ClaCores.texto2, fontSize: 12))])),
                    TextButton(onPressed: () => _decidir(s, false), child: const Text('Recusar')),
                    FilledButton(onPressed: () => _decidir(s, true), child: const Text('Aceitar')),
                  ]),
                ),
              ),
          const Padding(padding: EdgeInsets.only(top: 8), child: Text('Quem é aceito ainda precisa fazer o depósito inicial na Reserva para concluir a entrada.', style: TextStyle(color: ClaCores.texto2, fontSize: 12))),
        ]),
      );
}

/// Votações de expulsão e de liderança (sucessão).
class ClaVotacoes extends StatefulWidget {
  const ClaVotacoes({super.key, required this.api, required this.clanId, required this.eu, required this.nomes});
  final ClaApi api;
  final String clanId;
  final String eu;
  final Map<String, String> nomes;
  @override
  State<ClaVotacoes> createState() => _ClaVotacoesState();
}

class _ClaVotacoesState extends State<ClaVotacoes> {
  List<Map<String, dynamic>> _v = [];
  Map<String, dynamic>? _suc;
  bool _carregando = true;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      final v = await widget.api.votacoes(widget.clanId);
      final s = await widget.api.sucessao(widget.clanId);
      if (mounted) setState(() {
        _v = (v['itens'] as List).cast<Map<String, dynamic>>();
        _suc = s['aberta'] as Map<String, dynamic>?;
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

  Future<void> _fazer(Future<Map<String, dynamic>> Function() f) async {
    try {
      await f();
      await _carregar();
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
    }
  }

  String _n(String e) => widget.nomes[e] ?? e.split('@').first;

  @override
  Widget build(BuildContext context) => ClaTela(
        titulo: 'Votações e liderança',
        child: ClaEstado(
          carregando: _carregando,
          erro: _erro,
          aoTentar: _carregar,
          child: ListView(padding: const EdgeInsets.all(14), children: [
            if (_suc != null) ...[
              const ClaTitulo('Liderança em votação'),
              ClaPainel(
                destaque: true,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('O líder está inativo há ${_suc!['inativo_dias']} dias. Escolha o próximo líder até ${dataBr(_suc!['encerra_em'] as String?)}.'),
                  const SizedBox(height: 8),
                  for (final c in (_suc!['candidatos'] as List).cast<String>()) ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text(_n(c)), trailing: FilledButton(onPressed: () => _fazer(() => widget.api.votarSucessao(widget.clanId, _suc!['id'] as String, c)), child: const Text('Votar'))),
                ]),
              ),
            ],
            const ClaTitulo('Votações de expulsão'),
            if (_v.isEmpty) const Text('Nenhuma votação.', style: TextStyle(color: ClaCores.texto2)),
            for (final v in _v)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ClaPainel(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [Expanded(child: Text(_n(v['alvo_email'] as String), style: const TextStyle(fontWeight: FontWeight.w800))), ClaChip(_estadoVoto(v['estado'] as String))]),
                    const SizedBox(height: 4),
                    Text(v['motivo'] as String, style: const TextStyle(color: ClaCores.texto2)),
                    Text('Defesa até ${dataBr(v['defesa_ate'] as String?)} · encerra ${dataBr(v['encerra_em'] as String?)}', style: const TextStyle(color: ClaCores.texto2, fontSize: 11)),
                    if ((v['defesa_texto'] as String? ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('Defesa: ${v['defesa_texto']}', style: const TextStyle(fontStyle: FontStyle.italic))),
                    if (v['estado'] == 'votando' || v['estado'] == 'defesa')
                      Wrap(alignment: WrapAlignment.end, spacing: 8, children: [
                        if (v['alvo_email'] != widget.eu) ...[
                          TextButton(onPressed: () => _fazer(() => widget.api.votarExpulsao(widget.clanId, v['id'] as String, 'nao')), child: const Text('Não expulsar')),
                          FilledButton(onPressed: () => _fazer(() => widget.api.votarExpulsao(widget.clanId, v['id'] as String, 'sim')), child: const Text('Expulsar')),
                        ] else
                          TextButton(
                            onPressed: () async {
                              final t = TextEditingController();
                              final ok = await showDialog<bool>(context: context, builder: (c) => ClaTema(child: AlertDialog(backgroundColor: ClaCores.painel, title: const Text('Sua defesa'), content: TextField(controller: t, maxLines: 4, maxLength: 500), actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Enviar'))])));
                              if (ok == true) _fazer(() => widget.api.defesa(widget.clanId, v['id'] as String, t.text));
                            },
                            child: const Text('Enviar defesa'),
                          ),
                      ]),
                  ]),
                ),
              ),
          ]),
        ),
      );

  String _estadoVoto(String e) => {'defesa': 'EM DEFESA', 'votando': 'VOTANDO', 'aprovada': 'APROVADA', 'rejeitada': 'REJEITADA', 'sem_quorum': 'SEM QUÓRUM', 'cancelada': 'CANCELADA'}[e] ?? e;
}

/// Mensagens privadas: escolhe um membro e abre a conversa (o chat privado é o mesmo componente, com o par).
class ClaPrivadas extends StatelessWidget {
  const ClaPrivadas({super.key, required this.api, required this.clanId, required this.eu, required this.membros});
  final ClaApi api;
  final String clanId;
  final String eu;
  final List<Map<String, dynamic>> membros;

  @override
  Widget build(BuildContext context) {
    final outros = membros.where((m) => m['email'] != eu).toList();
    return ClaTela(
      titulo: 'Mensagens privadas',
      child: outros.isEmpty
          ? const ClaEstado(vazio: 'Você é o único membro por enquanto.')
          : ListView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: outros.length,
              itemBuilder: (c, i) {
                final m = outros[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ClaPainel(
                    aoTocar: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ClaChat(api: api, clanId: clanId, eu: eu, com: m['email'] as String, titulo: m['nome'] as String))),
                    child: Row(children: [
                      Container(width: 10, height: 10, decoration: BoxDecoration(shape: BoxShape.circle, color: m['online'] == true ? ClaCores.verde : ClaCores.borda)),
                      const SizedBox(width: 10),
                      Expanded(child: Text(m['nome'] as String, style: const TextStyle(fontWeight: FontWeight.w700))),
                      const Icon(Icons.chevron_right, color: ClaCores.texto2),
                    ]),
                  ),
                );
              },
            ),
    );
  }
}


/// Título de seção com ícone dourado.
class _TituloComIcone extends StatelessWidget {
  const _TituloComIcone(this.icone, this.texto);
  final IconData icone;
  final String texto;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 14, 2, 6),
        child: Row(children: [
          Icon(icone, color: ClaCores.ouro, size: 20),
          const SizedBox(width: 6),
          Text(texto.toUpperCase(), style: const TextStyle(color: ClaCores.ouro, fontWeight: FontWeight.w900, letterSpacing: 1.1, fontSize: 13)),
        ]),
      );
}
