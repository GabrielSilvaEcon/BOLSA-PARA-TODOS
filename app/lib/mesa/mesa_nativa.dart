import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../grafico/modelo.dart';
import 'indicadores.dart';

/// Mesa do Trade Game feita em Flutter (sem página web). Fala o MESMO protocolo da mesa web:
/// recebe os dados da partida em [desenhar] e devolve as jogadas em [aoEvento] ({seq, evento, dados}).
/// Assim a tela da partida (partida.dart) troca uma pela outra sem mudar nada no servidor.
class MesaNativa {
  MesaNativa({required this.aoEvento, required this.aoPronto}) {
    scheduleMicrotask(aoPronto);
  }

  final void Function(Map<String, dynamic> valor) aoEvento;
  final void Function() aoPronto;
  final dados = ValueNotifier<Map<String, dynamic>?>(null);

  void desenhar(Map<String, dynamic> args) => dados.value = Map<String, dynamic>.from(args);
  Widget widget() => MesaNativaView(host: this);
  void toques(bool ligados) {}
  void fechar() {}
}

const _fundo = Color(0xFF070B22);
const _verde = Color(0xFF26D07C);
const _verm = Color(0xFFFF4D6D);
const _azul = Color(0xFF4B8BFF);
const _ouro = Color(0xFFF2B84B);
const _lilas = Color(0xFFC4B5FF);

String moeda(double v, {bool sinal = false}) {
  final neg = v < 0;
  final a = v.abs();
  final inteiro = a.floor();
  var cent = ((a - inteiro) * 100).round();
  var ip = inteiro;
  if (cent == 100) {
    ip += 1;
    cent = 0;
  }
  final s = ip.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
  return '${neg ? '−' : (sinal ? '+' : '')}T\$ $s,${cent.toString().padLeft(2, '0')}';
}

String preco(double v) => v.toStringAsFixed(2).replaceAll('.', ',');

class MesaNativaView extends StatefulWidget {
  const MesaNativaView({super.key, required this.host});
  final MesaNativa host;

  @override
  State<MesaNativaView> createState() => _MesaNativaViewState();
}

class _MesaNativaViewState extends State<MesaNativaView> {
  Map<String, dynamic>? a;
  List<Vela> velas = const [];
  String _token = '';
  _Calc? calc;

  // gráfico
  double cw = 9; // largura de cada candle em pixels
  double off = 0; // índice (fracionário) do primeiro candle visível
  bool seguir = true; // acompanha os candles novos
  double _cw0 = 9, _off0 = 0;
  Offset _foco0 = Offset.zero;
  final Set<String> ind = {'vol', 'mm20'};

  // jogadas
  int seq = 0;
  int _pendSeq = 0;
  DateTime _pendAte = DateTime(2000);
  String? ferramenta; // 'stop' | 'alvo'
  final valor = TextEditingController();
  String _valorTok = '';
  String? aviso;
  Timer? _avisoT, _proxT;
  int _nSaidas = -1;

  Map<String, dynamic>? get mesa => (a?['mesa'] as Map?)?.cast<String, dynamic>();

  @override
  void initState() {
    super.initState();
    widget.host.dados.addListener(_recebe);
    _recebe();
  }

  @override
  void dispose() {
    widget.host.dados.removeListener(_recebe);
    _avisoT?.cancel();
    _proxT?.cancel();
    valor.dispose();
    super.dispose();
  }

  void _recebe() {
    final d = widget.host.dados.value;
    if (d == null) return;
    final lista = (d['candles'] as List? ?? const []);
    final tok = '${d['token']}';
    final mudouVelas = tok != _token || lista.length != velas.length || (lista.isNotEmpty && Vela.de(lista.last as Map).c != (velas.isEmpty ? null : velas.last.c));
    if (mudouVelas) {
      velas = [for (final x in lista) Vela.de(x as Map)];
      calc = _Calc(velas);
    }
    if (tok != _token) {
      _token = tok;
      seq = max(seq, (d['seq0'] as num?)?.toInt() ?? 0);
      seguir = true;
    }
    // valor inicial da ordem: 10% do capital (tutorial: 50%), nunca menos que o preço de 1 ação
    final m = (d['mesa'] as Map?)?.cast<String, dynamic>();
    if (m != null && _valorTok != tok) {
      _valorTok = tok;
      final cap = (m['capital'] as num?)?.toDouble() ?? 10000;
      final um = _custoPasso(m);
      _poeValor(min(cap, max((cap * (d['tutorial'] == true ? 0.5 : 0.10)).roundToDouble(), um.ceilToDouble())));
    }
    // resposta de erro para a minha última jogada
    if ((d['erro_seq'] as num?)?.toInt() == seq && '${d['erro'] ?? ''}'.isNotEmpty && _pendSeq == seq) {
      _avisa('${d['erro']}');
    }
    if (((d['seq0'] as num?)?.toInt() ?? 0) >= _pendSeq) _pendSeq = 0;
    _avisaSaida(m);
    a = d;
    // pede o próximo candle na hora certa (sem esperar o relógio de 1 s)
    _proxT?.cancel();
    final pm = (d['prox_ms'] as num?)?.toInt();
    if (d['modo'] == 'replay' && pm != null) _proxT = Timer(Duration(milliseconds: pm + 150), () => _envia('prox'));
    if (mounted) setState(() {});
  }

  void _avisaSaida(Map<String, dynamic>? m) {
    final n = (m?['n_encerradas'] as num?)?.toInt() ?? 0;
    if (_nSaidas < 0 || n < _nSaidas) {
      _nSaidas = n;
      return;
    }
    if (n > _nSaidas) {
      final ops = (m?['operacoes'] as List?) ?? const [];
      if (ops.isNotEmpty) {
        final o = (ops.last as Map);
        final v = (o['val'] as num?)?.toDouble() ?? 0;
        final por = '${o['motivo'] ?? o['saida'] ?? ''}';
        if (por.contains('alvo') || por.contains('profit')) {
          _avisa('🎯 Alvo executado: ${moeda(v, sinal: true)}');
          HapticFeedback.lightImpact();
        } else if (por.contains('stop') || por.contains('limite')) {
          _avisa('🛑 Stop executado: ${moeda(v, sinal: true)} · perda controlada');
          HapticFeedback.heavyImpact();
        }
      }
    }
    _nSaidas = n;
  }

  void _avisa(String t) {
    _avisoT?.cancel();
    setState(() => aviso = t);
    _avisoT = Timer(const Duration(milliseconds: 2400), () {
      if (mounted) setState(() => aviso = null);
    });
  }

  bool get _livre => _pendSeq == 0 || DateTime.now().isAfter(_pendAte);

  void _envia(String evento, [Map<String, dynamic>? dados]) {
    seq++;
    final v = <String, dynamic>{'seq': seq, 'evento': evento};
    if (dados != null) v['dados'] = dados;
    widget.host.aoEvento(v);
  }

  bool _acao(Map<String, dynamic> d) {
    if (a?['modo'] != 'replay' || a?['pausada'] == true || !_livre) return false;
    final aid = '${DateTime.now().microsecondsSinceEpoch.toRadixString(16)}${Random().nextInt(1 << 20).toRadixString(16)}';
    _envia('acao', {'aid': aid, ...d});
    _pendSeq = seq;
    _pendAte = DateTime.now().add(const Duration(seconds: 5));
    HapticFeedback.selectionClick();
    setState(() {});
    return true;
  }

  // ---------------------------------------------------------------- quantidade
  double _passo(Map<String, dynamic>? m) => (m?['passo'] as num?)?.toDouble() ?? 1;
  double _precoAtual(Map<String, dynamic>? m) => (m?['preco_atual'] as num?)?.toDouble() ?? (a?['ref'] as num?)?.toDouble() ?? 0;
  double _taxa(Map<String, dynamic>? m) => (m?['taxa'] as num?)?.toDouble() ?? 0.0003;
  double _custoPasso(Map<String, dynamic>? m) => _passo(m) * _precoAtual(m) * (1 + _taxa(m));

  double get _valorNum {
    final t = valor.text.trim().replaceAll('.', '').replaceAll(',', '.');
    final v = double.tryParse(t) ?? 0;
    return v > 0 ? v : 0;
  }

  void _poeValor(double v) {
    final s = v <= 0 ? '' : (v * 100).floor() / 100;
    valor.text = s == '' ? '' : _fmtNum(s as double);
  }

  String _fmtNum(double v) {
    final i = v.truncate();
    final c = ((v - i) * 100).round();
    final s = i.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
    return c == 0 ? s : '$s,${c.toString().padLeft(2, '0')}';
  }

  double _qtd() {
    final m = mesa;
    final px = _precoAtual(m);
    if (px <= 0) return 0;
    final ps = _passo(m);
    final q = (_valorNum / (px * (1 + _taxa(m))) / ps + 1e-9).floor() * ps;
    return max(0, ps >= 1 ? q : double.parse(q.toStringAsFixed(8)));
  }

  void _ordem(String dir) {
    final m = mesa;
    if (m == null) return;
    var q = _qtd();
    if (q == 0 && _valorNum > 0 && ((m['poder'] as num?)?.toDouble() ?? 0) >= _custoPasso(m)) {
      q = _passo(m); // valor menor que 1 ação: compra a mínima em vez de não fazer nada
      _poeValor(_custoPasso(m).ceilToDouble());
    }
    if (q == 0) return _avisa(_valorNum > 0 ? 'Valor menor que o preço de 1 ação' : 'Informe o valor da ordem (ou use Máx)');
    final p = (m['posicao'] as Map?);
    if (p != null && p['direcao'] != dir) {
      final pq = (p['q'] as num).toDouble();
      if (q >= pq - _passo(m) / 2) {
        q = pq;
        _avisa('Zerando a posição');
      }
    }
    if (!_acao({'tipo': 'mercado', 'direcao': dir, 'q': q})) _avisa('Aguarde a ordem anterior');
  }

  void _maximo() {
    final m = mesa;
    if (m == null) return;
    final poder = (m['poder'] as num?)?.toDouble() ?? 0;
    if (poder <= 0) return _avisa('Sem capital livre para comprar');
    setState(() => _poeValor(poder));
  }

  void _soma(int s) {
    final cap = (mesa?['capital'] as num?)?.toDouble() ?? 10000;
    final passo = max(1.0, ((cap * 0.05) / 10).roundToDouble() * 10);
    setState(() => _poeValor(max(passo, _valorNum + s * passo)));
  }

  void _linha(String k, double pr) {
    final p = (mesa?['posicao'] as Map?);
    if (p == null) return _avisa('Abra uma posição antes de marcar o ${k == 'stop' ? 'stop' : 'alvo'}');
    final ent = (p['preco_entrada'] as num).toDouble();
    final compra = p['direcao'] == 'alta';
    final errado = k == 'stop' ? (compra ? pr >= _precoAtual(mesa) : pr <= _precoAtual(mesa)) : (compra ? pr <= _precoAtual(mesa) : pr >= _precoAtual(mesa));
    if (errado) {
      return _avisa(k == 'stop' ? 'O stop fica ${compra ? 'abaixo' : 'acima'} do preço atual' : 'O alvo fica ${compra ? 'acima' : 'abaixo'} do preço atual');
    }
    final r = double.parse(pr.toStringAsFixed(2));
    if (_acao({'tipo': '${p[k] != null ? 'mover' : 'definir'}_$k', 'preco': r})) {
      setState(() => ferramenta = null);
    }
    ent; // a entrada só entra no texto do valor da linha (desenho)
  }

  // ---------------------------------------------------------------- tela
  @override
  Widget build(BuildContext context) {
    final d = a;
    if (d == null || velas.isEmpty) return const ColoredBox(color: _fundo, child: Center(child: CircularProgressIndicator()));
    final m = mesa ?? const {};
    return ColoredBox(
      color: _fundo,
      child: Column(children: [
        _topo(d, m),
        Expanded(child: _grafico(d, m)),
        _painelPosicao(m),
        _boleta(d, m),
      ]),
    );
  }

  Widget _topo(Map<String, dynamic> d, Map<String, dynamic> m) {
    final seg = (d['seg'] as num?)?.toInt() ?? 0;
    final acum = (m['total_val'] as num?)?.toDouble() ?? 0;
    final cor = acum > 0 ? _verde : (acum < 0 ? _verm : Colors.white70);
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 6, 10, 6),
      decoration: const BoxDecoration(color: Color(0xFF0E1438), border: Border(bottom: BorderSide(color: Color(0x334B8BFF)))),
      child: Row(children: [
        IconButton(
          tooltip: 'Voltar',
          onPressed: () => _envia('voltar'),
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${d['ticker'] ?? ''}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15), overflow: TextOverflow.ellipsis),
            Text('${d['tf_nome'] ?? ''}', style: const TextStyle(color: Colors.white60, fontSize: 11.5)),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(moeda(acum, sinal: true), style: TextStyle(color: cor, fontWeight: FontWeight.w900, fontSize: 15)),
          Text('⏱ ${(seg ~/ 60).toString().padLeft(2, '0')}:${(seg % 60).toString().padLeft(2, '0')}', style: const TextStyle(color: _ouro, fontWeight: FontWeight.w800, fontSize: 12)),
        ]),
      ]),
    );
  }

  Widget _grafico(Map<String, dynamic> d, Map<String, dynamic> m) {
    return LayoutBuilder(builder: (ctx, bc) {
      final pw = bc.maxWidth - _Pintor.eixo;
      final visiveis = pw / cw;
      final maxOff = max(0.0, velas.length - visiveis + 2);
      if (seguir) off = maxOff;
      off = off.clamp(0.0, maxOff);
      final pintor = _Pintor(velas: velas, calc: calc!, cw: cw, off: off, ind: ind, mesa: m, sr: d['sr'] as Map?, ferramenta: ferramenta);
      return Stack(children: [
        Positioned.fill(
          child: GestureDetector(
            onScaleStart: (s) {
              _cw0 = cw;
              _off0 = off;
              _foco0 = s.localFocalPoint;
            },
            onScaleUpdate: (s) => setState(() {
              if (s.pointerCount >= 2) {
                cw = (_cw0 * s.scale).clamp(2.0, 40.0);
                final idx = _off0 + _foco0.dx / _cw0;
                off = idx - s.localFocalPoint.dx / cw;
              } else {
                off = _off0 - (s.localFocalPoint.dx - _foco0.dx) / cw;
              }
              seguir = off >= maxOff - 0.5;
            }),
            onTapUp: (t) {
              final f = ferramenta;
              if (f == null) return;
              final pr = pintor.precoEm(t.localPosition.dy, Size(bc.maxWidth, bc.maxHeight));
              if (pr != null) _linha(f, pr);
            },
            child: Listener(
              onPointerSignal: (e) {
                if (e is PointerScrollEvent) {
                  setState(() {
                    final idx = off + e.localPosition.dx / cw;
                    cw = (cw * (e.scrollDelta.dy < 0 ? 1.12 : 1 / 1.12)).clamp(2.0, 40.0);
                    off = idx - e.localPosition.dx / cw;
                    seguir = false;
                  });
                }
              },
              child: CustomPaint(key: const ValueKey('mesa-grafico'), painter: pintor, size: Size.infinite),
            ),
          ),
        ),
        Positioned(left: 6, top: 6, child: _botaoIndicadores()),
        if (!seguir)
          Positioned(
            right: _Pintor.eixo + 6,
            top: 6,
            child: _chip('▶ Ao vivo', () => setState(() => seguir = true)),
          ),
        if (ferramenta != null)
          Positioned(
            left: 0,
            right: _Pintor.eixo,
            bottom: 8,
            child: Center(
              child: _chip(
                ferramenta == 'stop' ? 'Toque no gráfico onde fica o STOP  ✕' : 'Toque no gráfico onde fica o ALVO  ✕',
                () => setState(() => ferramenta = null),
                cor: ferramenta == 'stop' ? _verm : _verde,
              ),
            ),
          ),
        if (aviso != null)
          Positioned(
            left: 12,
            right: _Pintor.eixo + 12,
            top: 44,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(color: const Color(0xEE141A44), borderRadius: BorderRadius.circular(14), border: Border.all(color: _ouro)),
                  child: Text(aviso!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                ),
              ),
            ),
          ),
        if (d['pausada'] == true)
          const Positioned(left: 8, bottom: 8, child: Text('⏸ Pausa técnica', style: TextStyle(color: _ouro, fontWeight: FontWeight.w800))),
      ]);
    });
  }

  Widget _chip(String t, VoidCallback f, {Color cor = _azul}) => Material(
        color: const Color(0xDD0E1438),
        shape: StadiumBorder(side: BorderSide(color: cor)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: f,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Text(t, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
          ),
        ),
      );

  Widget _botaoIndicadores() {
    const nomes = {
      'vol': 'Volume',
      'mm20': 'Média simples (20)',
      'mme9': 'Média exponencial (9)',
      'bb': 'Bandas de Bollinger',
      'sr': 'Suporte/Resistência',
      'rsi': 'RSI (14)',
      'macd': 'MACD',
      'atr': 'ATR (tamanho do stop)',
    };
    return PopupMenuButton<String>(
      tooltip: 'Indicadores',
      color: const Color(0xFF141A44),
      onSelected: (k) => setState(() => ind.contains(k) ? ind.remove(k) : ind.add(k)),
      itemBuilder: (_) => [
        for (final e in nomes.entries)
          CheckedPopupMenuItem(value: e.key, checked: ind.contains(e.key), child: Text(e.value, style: const TextStyle(color: Colors.white))),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: const Color(0xCC0E1438), borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white24)),
        child: const Text('ƒx Indicadores', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
      ),
    );
  }

  Widget _painelPosicao(Map<String, dynamic> m) {
    final p = m['posicao'] as Map?;
    final aberto = (m['aberto_val'] as num?)?.toDouble() ?? 0;
    String t;
    Color c = Colors.white70;
    if (!_livre) {
      t = '⏳ Enviando ordem…';
    } else if ((m['fila'] as List?)?.isNotEmpty == true) {
      t = '⏳ Ordem enviada · executa na abertura do próximo candle';
    } else if (p != null) {
      t = '${p['direcao'] == 'alta' ? 'Comprado' : 'Vendido'} ${_fmtNum((p['q'] as num).toDouble())} · PM ${preco((p['preco_entrada'] as num).toDouble())} · ${moeda(aberto, sinal: true)}';
      c = aberto > 0 ? _verde : (aberto < 0 ? _verm : Colors.white);
    } else if ((m['limite'] as Map?)?['bloqueado'] == true) {
      t = '🛑 A perda chegou ao capital da partida: sem novas entradas';
      c = _verm;
    } else {
      t = 'Sem posição · pronto para operar · poder ${moeda((m['poder'] as num?)?.toDouble() ?? 0)}';
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      color: const Color(0xFF0B1030),
      child: Text(t, style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 12.5), overflow: TextOverflow.ellipsis),
    );
  }

  Widget _boleta(Map<String, dynamic> d, Map<String, dynamic> m) {
    final at = d['modo'] == 'replay' && d['pausada'] != true;
    final livre = _livre;
    final p = m['posicao'] as Map?;
    final abre = at && m['pode_abrir'] == true && livre;
    final red = at && m['pode_reduzir'] == true && livre;
    final podeComprar = abre && (p == null || p['direcao'] == 'alta') || red && p?['direcao'] == 'baixa';
    final podeVender = abre && (p == null || p['direcao'] == 'baixa') || red && p?['direcao'] == 'alta';
    final ger = at && m['pode_gerir'] == true && livre;
    final enc = at && m['pode_encerrar'] == true && livre;
    final q = _qtd();
    Widget grande(String t, String sub, Color cor, bool ok, VoidCallback f, IconData ic) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: cor,
                disabledBackgroundColor: cor.withValues(alpha: 0.3),
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: ok ? f : null,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(ic, color: Colors.white),
                const SizedBox(width: 6),
                Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(t, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
                  Text(sub, style: const TextStyle(color: Colors.white70, fontSize: 11)),
                ]),
              ]),
              ),
            ),
          ),
        );
    Widget peq(String t, Color cor, bool ok, VoidCallback f, {bool on = false}) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: on ? cor.withValues(alpha: 0.25) : null,
                side: BorderSide(color: ok ? cor : Colors.white12, width: on ? 2 : 1),
                padding: const EdgeInsets.symmetric(vertical: 9),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: ok ? f : null,
              child: FittedBox(fit: BoxFit.scaleDown, child: Text(t, style: const TextStyle(fontWeight: FontWeight.w800))),
            ),
          ),
        );
    final vendeZera = p != null && p['direcao'] == 'alta' && q >= (p['q'] as num) - _passo(m) / 2;
    final compraZera = p != null && p['direcao'] == 'baixa' && q >= (p['q'] as num) - _passo(m) / 2;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
      color: const Color(0xFF0E1438),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          const Padding(padding: EdgeInsets.only(left: 4, right: 6), child: Text('Valor', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w800))),
          IconButton.filledTonal(onPressed: () => _soma(-1), icon: const Icon(Icons.remove_rounded)),
          Expanded(
            child: TextField(
              controller: valor,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textAlign: TextAlign.center,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18),
              decoration: InputDecoration(
                isDense: true,
                prefixText: 'T\$ ',
                prefixStyle: const TextStyle(color: Colors.white54),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          IconButton.filledTonal(onPressed: () => _soma(1), icon: const Icon(Icons.add_rounded)),
          TextButton(onPressed: _maximo, child: const Text('Máx', style: TextStyle(fontWeight: FontWeight.w900))),
        ]),
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 6),
          child: Text('≈ ${_fmtNum(q)} ${q == 1 ? 'ação' : 'ações'}', style: const TextStyle(color: Colors.white54, fontSize: 11.5)),
        ),
        Row(children: [
          grande(compraZera ? 'ZERAR' : 'COMPRAR', p?['direcao'] == 'alta' ? 'aumenta a posição' : (compraZera ? 'fecha tudo' : 'opere na alta'), _verde, podeComprar,
              () => _ordem('alta'), Icons.trending_up_rounded),
          grande(vendeZera ? 'ZERAR' : 'VENDER', p?['direcao'] == 'baixa' ? 'aumenta a posição' : (vendeZera ? 'fecha tudo' : 'opere na queda'), _verm, podeVender,
              () => _ordem('baixa'), Icons.trending_down_rounded),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          peq('🛑 Stop', _verm, ger, () => setState(() => ferramenta = ferramenta == 'stop' ? null : 'stop'), on: ferramenta == 'stop'),
          peq('🎯 Alvo', _verde, ger, () => setState(() => ferramenta = ferramenta == 'alvo' ? null : 'alvo'), on: ferramenta == 'alvo'),
          peq('🏁 Zerar', _ouro, enc, () => _acao({'tipo': 'encerrar'})),
        ]),
      ]),
    );
  }
}

/// Indicadores calculados uma vez por mudança de candles (não a cada quadro).
class _Calc {
  _Calc(List<Vela> v)
      : mm20 = mediaSimples(v, 20),
        mme9 = mediaExp(v, 9),
        rsi14 = rsi(v, 14),
        bb = bollinger(v),
        md = macd(v),
        at = atr(v);
  final List<double?> mm20, mme9, rsi14, at;
  final Bandas bb;
  final Macd md;
}

class _Pintor extends CustomPainter {
  _Pintor({required this.velas, required this.calc, required this.cw, required this.off, required this.ind, required this.mesa, required this.sr, required this.ferramenta});

  static const double eixo = 52;
  final List<Vela> velas;
  final _Calc calc;
  final double cw, off;
  final Set<String> ind;
  final Map<String, dynamic> mesa;
  final Map? sr;
  final String? ferramenta;

  // layout guardado na última pintura (para converter toque em preço)
  late double _mTop, _mH, _lo, _hi;

  List<String> get _paineis => [for (final k in const ['rsi', 'macd', 'atr']) if (ind.contains(k)) k];

  void _layout(Size s) {
    final n = _paineis.length;
    final ph = n == 0 ? 0.0 : (s.height - 16) * (n > 1 ? 0.15 : 0.22);
    _mTop = 4;
    _mH = s.height - 16 - n * (ph + 4) - 8;
    final i0 = max(0, off.floor()), i1 = min(velas.length - 1, (off + (s.width - eixo) / cw).ceil());
    var lo = double.infinity, hi = -double.infinity;
    for (var i = i0; i <= i1; i++) {
      lo = min(lo, velas[i].l);
      hi = max(hi, velas[i].h);
      if (ind.contains('bb')) {
        final u = calc.bb.sup[i], d = calc.bb.inf[i];
        if (u != null) hi = max(hi, u);
        if (d != null) lo = min(lo, d);
      }
    }
    final p = mesa['posicao'] as Map?;
    for (final k in const ['preco_entrada', 'stop', 'alvo']) {
      final v = (p?[k] as num?)?.toDouble();
      if (v != null) {
        lo = min(lo, v);
        hi = max(hi, v);
      }
    }
    if (!lo.isFinite) {
      lo = 0;
      hi = 1;
    }
    final pad = max((hi - lo) * 0.08, hi * 0.001);
    _lo = lo - pad;
    _hi = hi + pad;
  }

  double _y(double p) => _mTop + (_hi - p) / (_hi - _lo) * _mH;
  double _x(int i) => (i - off) * cw + cw / 2;

  double? precoEm(double y, Size s) {
    _layout(s);
    if (y < _mTop || y > _mTop + _mH) return null;
    return _hi - (y - _mTop) / _mH * (_hi - _lo);
  }

  @override
  void paint(Canvas c, Size s) {
    _layout(s);
    final pw = s.width - eixo;
    final i0 = max(0, off.floor()), i1 = min(velas.length - 1, (off + pw / cw).ceil());
    final bw = max(1.0, min(cw * 0.7, 14.0));
    final tp = TextPainter(textDirection: TextDirection.ltr);
    void texto(String t, Offset o, Color cor, {double tam = 10, FontWeight w = FontWeight.w600, bool dir = false}) {
      tp.text = TextSpan(text: t, style: TextStyle(color: cor, fontSize: tam, fontWeight: w));
      tp.layout();
      tp.paint(c, dir ? o - Offset(tp.width, tp.height / 2) : o - Offset(0, tp.height / 2));
    }

    // grade e eixo de preço
    final grade = Paint()..color = const Color(0x10FFFFFF);
    final passo = _passoBonito((_hi - _lo) / 5);
    for (var p = (_lo / passo).ceil() * passo; p < _hi; p += passo) {
      final y = _y(p);
      c.drawLine(Offset(0, y), Offset(pw, y), grade);
      texto(preco(p), Offset(pw + 4, y), const Color(0xFFCFC8EE));
    }

    c.save();
    c.clipRect(Rect.fromLTWH(0, 0, pw, _mTop + _mH));
    // volume
    if (ind.contains('vol')) {
      var mv = 0.0;
      for (var i = i0; i <= i1; i++) {
        mv = max(mv, velas[i].v);
      }
      for (var i = i0; i <= i1 && mv > 0; i++) {
        final h = velas[i].v / mv * _mH * 0.16;
        c.drawRect(Rect.fromLTWH(_x(i) - bw / 2, _mTop + _mH - h, bw, h), Paint()..color = (velas[i].alta ? _verde : _verm).withValues(alpha: 0.3));
      }
    }
    // suportes e resistências
    if (ind.contains('sr') && sr != null) {
      for (final (lista, cor) in [(sr!['suportes'], _verde), (sr!['resistencias'], _verm)]) {
        for (final v in (lista as List? ?? const [])) {
          _tracejada(c, _y((v as num).toDouble()), pw, Paint()..color = cor.withValues(alpha: 0.7));
        }
      }
    }
    // bollinger
    void serie(List<double?> v, Color cor, {double w = 1.5}) {
      final path = Path();
      var m = false;
      for (var i = max(0, i0 - 1); i <= i1; i++) {
        final x = v[i];
        if (x == null) {
          m = false;
          continue;
        }
        if (!m) {
          path.moveTo(_x(i), _y(x));
          m = true;
        } else {
          path.lineTo(_x(i), _y(x));
        }
      }
      c.drawPath(path, Paint()
        ..color = cor
        ..style = PaintingStyle.stroke
        ..strokeWidth = w);
    }

    if (ind.contains('bb')) {
      final b = calc.bb;
      final area = Path();
      var ini = false;
      for (var i = max(0, i0 - 1); i <= i1; i++) {
        if (b.sup[i] == null) continue;
        ini ? area.lineTo(_x(i), _y(b.sup[i]!)) : area.moveTo(_x(i), _y(b.sup[i]!));
        ini = true;
      }
      for (var i = i1; i >= max(0, i0 - 1) && ini; i--) {
        if (b.inf[i] == null) continue;
        area.lineTo(_x(i), _y(b.inf[i]!));
      }
      if (ini) c.drawPath(area, Paint()..color = const Color(0x127AA8FF));
      serie(b.sup, const Color(0xD97FA8FF));
      serie(b.inf, const Color(0xD97FA8FF));
      serie(b.media, const Color(0x997FA8FF), w: 1);
    }
    // candles
    for (var i = i0; i <= i1; i++) {
      final v = velas[i];
      final cor = v.alta ? _verde : _verm;
      final x = _x(i);
      c.drawLine(Offset(x, _y(v.h)), Offset(x, _y(v.l)), Paint()..color = cor);
      final y1 = _y(max(v.o, v.c)), y2 = _y(min(v.o, v.c));
      c.drawRect(Rect.fromLTWH(x - bw / 2, y1, bw, max(1, y2 - y1)), Paint()..color = cor);
    }
    if (ind.contains('mm20')) serie(calc.mm20, _ouro);
    if (ind.contains('mme9')) serie(calc.mme9, const Color(0xFF4DD0E1));
    c.restore();

    // preço atual
    final px = (mesa['preco_atual'] as num?)?.toDouble() ?? velas.last.c;
    _tracejada(c, _y(px), pw, Paint()..color = Colors.white38);
    _etiqueta(c, tp, pw, _y(px), preco(px), const Color(0xFF3A3F6E));

    // posição: entrada, stop e alvo (com o valor em T$ que cada uma dá)
    final p = mesa['posicao'] as Map?;
    if (p != null) {
      final ent = (p['preco_entrada'] as num).toDouble();
      final q = (p['q'] as num).toDouble();
      final sinal = p['direcao'] == 'alta' ? 1 : -1;
      void linha(double pr, Color cor, String rot) {
        final y = _y(pr);
        c.drawLine(Offset(0, y), Offset(pw, y), Paint()
          ..color = cor
          ..strokeWidth = 1.6);
        _etiqueta(c, tp, pw, y, preco(pr), cor);
        texto(rot, Offset(6, y - 9), cor, tam: 11, w: FontWeight.w900);
      }

      linha(ent, _azul, '${p['direcao'] == 'alta' ? '▲' : '▼'} ${_qtdTxt(q)}');
      for (final (k, cor) in [('stop', _verm), ('alvo', _verde)]) {
        final v = (p[k] as num?)?.toDouble();
        if (v != null) linha(v, cor, moeda((v - ent) * q * sinal, sinal: true));
      }
    }

    // painéis de baixo
    var top = _mTop + _mH + 8;
    final ph = _paineis.isEmpty ? 0.0 : (s.height - 16) * (_paineis.length > 1 ? 0.15 : 0.22);
    for (final k in _paineis) {
      final r = Rect.fromLTWH(0, top, pw, ph);
      c.drawRect(r, Paint()..color = const Color(0x08FFFFFF));
      _painel(c, r, k, i0, i1, bw, texto);
      top += ph + 4;
    }

    // eixo de tempo
    final gap = max(1, (70 / cw).round());
    for (var i = (i0 ~/ gap) * gap; i <= i1; i += gap) {
      if (i < i0) continue;
      tp.text = TextSpan(text: velas[i].t, style: const TextStyle(color: Color(0xFF9E96CE), fontSize: 9));
      tp.layout();
      tp.paint(c, Offset(_x(i) - tp.width / 2, s.height - 12));
    }
  }

  void _painel(Canvas c, Rect r, String k, int i0, int i1, double bw, void Function(String, Offset, Color, {double tam, FontWeight w, bool dir}) texto) {
    void linha(List<double?> v, double Function(double) y, Color cor, {double w = 1.4}) {
      final path = Path();
      var m = false;
      for (var i = max(0, i0 - 1); i <= i1; i++) {
        final x = v[i];
        if (x == null) {
          m = false;
          continue;
        }
        m ? path.lineTo(_x(i), y(x)) : path.moveTo(_x(i), y(x));
        m = true;
      }
      c.drawPath(path, Paint()
        ..color = cor
        ..style = PaintingStyle.stroke
        ..strokeWidth = w);
    }

    (double, double)? faixa(List<List<double?>> ls) {
      var lo = double.infinity, hi = -double.infinity;
      for (final l in ls) {
        for (var i = i0; i <= i1; i++) {
          final x = l[i];
          if (x == null) continue;
          lo = min(lo, x);
          hi = max(hi, x);
        }
      }
      if (!lo.isFinite) return null;
      return hi == lo ? (lo - 1, hi + 1) : (lo, hi);
    }

    c.save();
    c.clipRect(r);
    if (k == 'rsi') {
      double y(double v) => r.top + (100 - v) / 100 * r.height;
      for (final v in const [30.0, 70.0]) {
        _tracejada(c, y(v), r.width, Paint()..color = Colors.white24);
      }
      linha(calc.rsi14, y, _lilas);
      texto('RSI', Offset(4, r.top + 8), _lilas);
    } else if (k == 'macd') {
      final f = faixa([calc.md.linha, calc.md.sinal, calc.md.hist]);
      if (f != null) {
        final ab = max(f.$1.abs(), f.$2.abs());
        double y(double v) => r.top + r.height / 2 - v / ab * (r.height / 2 - 3);
        c.drawLine(Offset(0, y(0)), Offset(r.width, y(0)), Paint()..color = Colors.white24);
        for (var i = i0; i <= i1; i++) {
          final h = calc.md.hist[i];
          if (h == null) continue;
          final y0 = y(0), yh = y(h);
          c.drawRect(Rect.fromLTWH(_x(i) - bw / 2, min(y0, yh), bw, max(1, (yh - y0).abs())), Paint()..color = (h >= 0 ? _verde : _verm).withValues(alpha: 0.55));
        }
        linha(calc.md.linha, y, const Color(0xFFFFB86B));
        linha(calc.md.sinal, y, const Color(0xFF4DD0E1), w: 1.1);
      }
      texto('MACD', Offset(4, r.top + 8), const Color(0xFFFFB86B));
    } else if (k == 'atr') {
      final f = faixa([calc.at]);
      if (f != null) {
        double y(double v) => r.bottom - 3 - (v - f.$1) / (f.$2 - f.$1) * (r.height - 14);
        linha(calc.at, y, _ouro);
      }
      final ul = calc.at[min(i1, calc.at.length - 1)];
      texto(ul == null ? 'ATR' : 'ATR ${preco(ul)} · stop a ~${preco(ul * 1.5)} do preço', Offset(4, r.top + 8), _ouro);
    }
    c.restore();
  }

  static String _qtdTxt(double q) => q == q.roundToDouble() ? q.toInt().toString() : q.toString();

  void _tracejada(Canvas c, double y, double w, Paint p) {
    for (var x = 0.0; x < w; x += 9) {
      c.drawLine(Offset(x, y), Offset(min(w, x + 5), y), p);
    }
  }

  void _etiqueta(Canvas c, TextPainter tp, double pw, double y, String t, Color cor) {
    tp.text = TextSpan(text: t, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800));
    tp.layout();
    final r = RRect.fromRectAndRadius(Rect.fromLTWH(pw + 1, y - 8, eixo - 2, 16), const Radius.circular(4));
    c.drawRRect(r, Paint()..color = cor);
    tp.paint(c, Offset(pw + 4, y - tp.height / 2));
  }

  static double _passoBonito(double r) {
    if (r <= 0) return 1;
    final e = pow(10, (log(r) / ln10).floor()).toDouble();
    final f = r / e;
    return (f < 1.5 ? 1 : f < 3.5 ? 2 : f < 7.5 ? 5 : 10) * e;
  }

  @override
  bool shouldRepaint(covariant _Pintor o) => true;
}

/// Chave "Mesa nova (beta)" em Minha conta: escolhe a mesa nativa em vez da página web. Fica salva no aparelho.
class MesaPreferencia {
  MesaPreferencia._();
  static final nativa = ValueNotifier<bool>(false);
  static bool _carregado = false;

  static Future<void> iniciar() async {
    if (_carregado) return;
    _carregado = true;
    try {
      final sp = await SharedPreferences.getInstance();
      nativa.value = sp.getBool('mesa_nativa') ?? false;
    } catch (_) {}
  }

  static Future<void> definir(bool v) async {
    nativa.value = v;
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setBool('mesa_nativa', v);
    } catch (_) {}
  }
}
