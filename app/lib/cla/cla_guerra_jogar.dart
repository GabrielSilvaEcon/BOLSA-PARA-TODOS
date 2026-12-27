import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Semantics, Text;

import '../idioma/pecas.dart';

import '../mesa/mesa_nativa.dart' show MesaNativa;
import '../perfil_pecas.dart' show TextoOuro, rubik;
import 'cla_api.dart';
import 'cla_arte.dart';
import 'cla_casa.dart';
import 'cla_guerra_dados.dart';
import 'cla_guerra_placar.dart';
import 'cla_tema.dart';
import '../toque.dart';

/// Operar na guerra, em tela cheia: a MESMA mesa da batalha (gráfico com zoom e indicadores, stop e alvo na linha, ZERAR), com o topo e as cores da
/// guerra. O app só pede; preço, lucro, stop e alvo são do servidor. Quando a guerra acaba, a tela fecha sozinha.
class ClaGuerraJogar extends StatefulWidget {
  const ClaGuerraJogar({super.key, required this.api, required this.clanId, this.eu = '', this.pessoas = const {}, this.inicial});
  final ClaApi api;
  final String clanId, eu;
  final Map<String, Map> pessoas;
  final DadosGuerra? inicial;
  @override
  State<ClaGuerraJogar> createState() => _ClaGuerraJogarState();
}

class _ClaGuerraJogarState extends State<ClaGuerraJogar> {
  late final _d = DadosGuerra(widget.api, widget.clanId, comGrafico: true)..e = widget.inicial?.e;
  late final _mesa = MesaNativa(aoEvento: _evento, aoPronto: () {}, guerra: (topo: _topo, faixa: _faixa));
  int _seq = 0, _erroSeq = 0; // a última jogada respondida e a última que deu erro
  String _erro = '';
  bool _saindo = false, _apertado = false;

  @override
  void initState() {
    super.initState();
    _d.addListener(_mudou);
    _d.ligar();
  }

  void _mudou() {
    if (_saindo || !mounted || _d.e == null) return;
    if (_d.aoVivo) return setState(_desenhar);
    _saindo = true;
    final rota = ModalRoute.of(context), nav = Navigator.of(context);
    if (rota == null) return;
    nav.popUntil((r) => r == rota); // fecha antes o que estiver por cima (o placar)
    nav.pop();
  }

  @override
  void dispose() {
    _d.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------ o que a mesa lê
  Map? get _pos => _d.lista(_d.eu['posicoes']).firstOrNull;

  /// O candle em que [quando] aconteceu (nulo se for antes do gráfico).
  int? _indice(Object? quando) {
    final ms = DateTime.tryParse('$quando')?.millisecondsSinceEpoch;
    final i = ms == null ? -1 : _d.velas.lastIndexWhere((v) => (v['ms'] as int) <= ms);
    return i < 0 ? null : i;
  }

  void _desenhar() {
    final px = _d.preco?.toDouble();
    if (_d.velas.isEmpty || px == null) return;
    final custo = ((_d.regras['custo_pct'] as num?) ?? 0) / 100, caixa = ((_d.eu['caixa'] as num?) ?? 0) / 100, banca = ((_d.regras['banca'] as num?) ?? 0) / 100;
    final p = _pos, ent = (p?['preco'] as num?)?.toDouble() ?? 0, q = ent <= 0 ? 0.0 : (p!['valor'] as num) / 100 / ent, compra = p?['lado'] == 'compra';
    final fechadas = _d.lista(_d.eu['fechadas']);
    _mesa.desenhar({
      'token': '${_d.moeda}|${_d.intervalo}',
      'partida': '${(_d.e!['guerra'] as Map?)?['id']}',
      'modo': 'replay',
      'candles': _d.velas,
      'sr': _d.sr,
      'seq0': _seq,
      'erro_seq': _erroSeq,
      'erro': _erro,
      'mesa': <String, dynamic>{
        'capital': banca,
        'poder': (caixa / (1 + custo) * 100).floor() / 100,
        'taxa': custo,
        'passo': px >= 100 ? 1e-6 : (px >= 1 ? 1e-3 : .1),
        'casas': px >= 1000 ? 1 : (px >= 100 ? 2 : (px >= 1 ? 3 : 5)),
        'preco_atual': px,
        'pode_abrir': caixa >= ((_d.regras['min_ordem'] as num?) ?? 0) / 100,
        'pode_reduzir': p != null,
        'n_encerradas': _d.eu['n_fechadas'] ?? fechadas.length,
        'operacoes': [
          for (final f in fechadas)
            {
              'indice_entrada': _indice(f['ini']),
              'preco_entrada': f['preco'],
              'direcao': f['lado'] == 'compra' ? 'alta' : 'baixa',
              'indice_saida': _indice(f['em']),
              'preco_saida': f['saida'],
              'val': ((f['pnl'] as num?) ?? 0) / 100,
              'motivo': f['motivo'] ?? '',
            },
        ],
        if (p != null)
          'posicao': <String, dynamic>{'direcao': compra ? 'alta' : 'baixa', 'q': q, 'preco_entrada': ent, 'stop': p['stop'], 'alvo': p['alvo'], 'indice_entrada': _indice(p['em'])},
      },
    });
  }

  // ------------------------------------------------------------------ o que a mesa pede
  Future<void> _evento(Map<String, dynamic> v) async {
    final a = v['dados'] as Map?;
    if (v['evento'] != 'acao' || a == null) return;
    final seq = v['seq'] as int, tipo = '${a['tipo']}', id = widget.clanId;
    try {
      if (tipo == 'mercado') {
        await widget.api.abrirOrdem(id, _d.moeda, a['direcao'] == 'alta' ? 'compra' : 'venda', ((a['valor'] as num) * 100).round(), '${a['aid']}');
      } else if (tipo == 'encerrar') {
        await widget.api.fecharPosicao(id, 'tudo');
      } else if (tipo.endsWith('_stop')) {
        await widget.api.protegerPosicao(id, stop: (a['preco'] as num).toDouble());
      } else if (tipo.endsWith('_alvo')) {
        await widget.api.protegerPosicao(id, alvo: (a['preco'] as num).toDouble());
      }
    } catch (e) {
      _erro = e.toString();
      _erroSeq = seq;
    }
    if (!mounted) return;
    await _d.carregar(silencioso: true, ja: true);
    if (!mounted || _saindo) return;
    _seq = math.max(_seq, seq);
    setState(_desenhar);
  }

  void _placar() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ClaGuerraPlacar(api: widget.api, clanId: widget.clanId, eu: widget.eu, pessoas: widget.pessoas, inicial: _d)));

  // ------------------------------------------------------------------ tela
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFF14131D),
        body: MediaQuery.withNoTextScaling(
          child: SafeArea(
            child: LayoutBuilder(builder: (context, z) {
              _apertado = z.maxHeight < 420; // teclado aberto ou celular deitado: o topo sai para caber a ordem
              if (_d.e == null) return ClaEstado(carregando: _d.erro == null, erro: _d.erro, aoTentar: _d.carregar);
              return _mesa.widget();
            }),
          ),
        ),
      );

  /// O topo da guerra: o seu clã, o tempo que falta e o clã a ser batido, no salão das tochas. Embaixo, o seu resultado.
  Widget _topo(double w) {
    if (_apertado) return const SizedBox.shrink();
    final u = w / 1080, meu = _d.meuCla['clan_id'], clas = _d.lista(_d.e?['ranking']);
    final eu = clas.where((c) => c['clan_id'] == meu).firstOrNull;
    final rival = clas.where((c) => c['clan_id'] != meu).firstOrNull; // o primeiro colocado, ou o segundo quando o primeiro é o seu
    Widget lado(Map c, Object? lugar, num? lucro, bool esq) {
      final textos = Expanded(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: esq ? CrossAxisAlignment.start : CrossAxisAlignment.end, children: [
          FittedBox(fit: BoxFit.scaleDown, child: TextoLivre('${c['sigla'] ?? c['nome'] ?? ''}', maxLines: 1, style: rubik(38 * u, p: FontWeight.w600, cor: claroGuerra))),
          FittedBox(fit: BoxFit.scaleDown, child: Text(lugar == null ? 'fora do placar' : '$lugarº lugar', key: esq ? const Key('gv_lugar') : null, maxLines: 1, style: rubik(29 * u, cor: const Color(0xFFF0CE86)))),
          FittedBox(fit: BoxFit.scaleDown, child: Text(lucroGuerra(lucro), key: Key(esq ? 'gv_lucro_meu' : 'gv_lucro_rival'), maxLines: 1, style: rubik(39 * u, p: FontWeight.w600, cor: corGuerra(lucro)))),
        ]),
      );
      final brasao = SizedBox(width: 116 * u, height: 145 * u, child: FittedBox(child: BrasaoClan(brasao: c['brasao'] as String?, tamanho: 116 * u)));
      return Expanded(child: Row(children: esq ? [brasao, SizedBox(width: 18 * u), textos] : [textos, SizedBox(width: 18 * u), brasao]));
    }

    // a operação aberta anda com o preço do gráfico, sem esperar a próxima consulta da conta
    final p = _pos, ent = (p?['preco'] as num?) ?? 0, px = _d.preco ?? ent;
    final aberto = ent <= 0 ? 0 : (p!['valor'] as num) * (px / ent - 1) * (p['lado'] == 'compra' ? 1 : -1);
    final meuLucro = ((_d.eu['patrimonio'] as num?) ?? 0) - ((_d.regras['banca'] as num?) ?? 0) + aberto - ((p?['pnl'] as num?) ?? 0);
    return Container(
      key: const Key('gv_topo'),
      decoration: const BoxDecoration(
        color: Color(0xFF211F2D),
        image: DecorationImage(image: AssetImage('assets/cla/guerra_salao.webp'), fit: BoxFit.cover, alignment: Alignment.topCenter, colorFilter: ColorFilter.mode(Color(0x73100E18), BlendMode.srcATop)),
      ),
      child: Column(children: [
        SizedBox(
          height: 186 * u,
          child: Padding(
            padding: EdgeInsets.fromLTRB(26 * u, 14 * u, 26 * u, 0),
            child: Row(children: [
              lado({..._d.meuCla, ...?eu}, _d.meuCla['posicao'], eu?['lucro'] as num? ?? 0, true),
              Container(
                width: 270 * u,
                height: 128 * u,
                margin: EdgeInsets.symmetric(horizontal: 14 * u),
                padding: EdgeInsets.symmetric(horizontal: 16 * u, vertical: 8 * u),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(26 * u),
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3B2A17), Color(0xFF241809)]),
                  border: Border.all(color: const Color(0xFFD9A441), width: 6 * u),
                  boxShadow: [BoxShadow(color: const Color(0x99000000), blurRadius: 14 * u, offset: Offset(0, 5 * u))],
                ),
                child: FittedBox(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('GUERRA AO VIVO', style: rubik(22 * u, p: FontWeight.w600, cor: const Color(0xFFFF8A5C))),
                    TextoOuro(_d.contagem(), key: const Key('gv_contagem'), tam: 50 * u),
                  ]),
                ),
              ),
              if (rival != null) lado(rival, rival['posicao'], rival['lucro'] as num?, false) else Expanded(child: Center(child: Text('Nenhum rival ainda', textAlign: TextAlign.center, style: rubik(28 * u, cor: apagadoGuerra)))),
            ]),
          ),
        ),
        SizedBox(
          height: 92 * u,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 10 * u),
            child: Row(children: [
              IconButton(key: const Key('cla_voltar'), tooltip: tr('Voltar'), padding: EdgeInsets.zero, iconSize: 56 * u, onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white)),
              Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(key: const Key('gv_eu'), mainAxisSize: MainAxisSize.min, children: [
                      Text('Você', style: rubik(33 * u, cor: apagadoGuerra)),
                      SizedBox(width: 14 * u),
                      Text(tcentavos(meuLucro, sinal: true), key: const Key('gv_meu_lucro'), style: rubik(38 * u, p: FontWeight.w600, cor: corGuerra(meuLucro))),
                      SizedBox(width: 30 * u),
                      if (p == null)
                        Text('Livre ${tcentavos(_d.eu['caixa'] as num?)}', key: const Key('gv_livre'), style: rubik(33 * u, cor: apagadoGuerra))
                      else ...[
                        Text('Operação', style: rubik(33 * u, cor: apagadoGuerra)),
                        SizedBox(width: 14 * u),
                        Text(tcentavos(aberto, sinal: true), key: const Key('gv_operacao'), style: rubik(38 * u, p: FontWeight.w600, cor: corGuerra(aberto))),
                      ],
                    ]),
                  ),
                ),
              ),
              IconButton(key: const Key('gv_trofeu'), tooltip: tr('Placar'), padding: EdgeInsets.zero, iconSize: 58 * u, onPressed: _placar, icon: const Icon(Icons.emoji_events_rounded, color: Color(0xFFF0B84A))),
            ]),
          ),
        ),
        LinhaCla(alt: 7 * u),
      ]),
    );
  }

  /// O ativo sorteado e os tempos do gráfico.
  Widget _faixa() {
    if (_apertado) return const SizedBox.shrink();
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      color: const Color(0xFF1B1A26),
      child: Row(children: [
        MoedaGuerra(_d.moeda, key: const Key('gv_ativo'), tam: 28),
        const SizedBox(width: 8),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_d.nomeAtivo, key: const Key('gv_ativo_nome'), maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(14, p: FontWeight.w600, cor: claroGuerra)),
            Text('Ativo simulado', maxLines: 1, style: rubik(10.5, cor: apagadoGuerra)),
          ]),
        ),
        for (final t in const ['1m', '5m', '15m', '1h'])
          Semantics(
            button: true,
            selected: _d.intervalo == t,
            child: Toque(
              key: Key('gv_tempo_$t'),
              behavior: HitTestBehavior.opaque,
              onTap: () => _d.trocarIntervalo(t),
              child: Container(
                width: 46,
                height: 30,
                margin: const EdgeInsets.only(left: 6),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9),
                  color: _d.intervalo == t ? const Color(0xFFE0A63C) : const Color(0xFF2C2A3A),
                  border: Border.all(color: _d.intervalo == t ? const Color(0xFFF7D586) : const Color(0xFF5A4C3C)),
                ),
                child: Text(t, style: rubik(13.5, p: FontWeight.w600, cor: _d.intervalo == t ? const Color(0xFF2B1C06) : claroGuerra)),
              ),
            ),
          ),
      ]),
    );
  }
}
