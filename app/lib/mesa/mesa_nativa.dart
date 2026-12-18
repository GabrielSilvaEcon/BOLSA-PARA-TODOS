import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../perfil.dart' show imagemAvatar;
import '../recordes.dart';
import '../tour.dart' show TourAlvo;

import '../grafico/modelo.dart';
import '../som.dart';
import 'indicadores.dart';
import '../visual_batalha.dart';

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
// cores do gráfico: as da Loja (cor dos candles) quando equipadas, senão as padrão
Color get _vAlta => visualBatalha.value.alta ?? _verde;
Color get _vBaixa => visualBatalha.value.baixa ?? _verm;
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

/// Som de cada desfecho na mesa, todos diferentes: lucro, prejuízo, alvo, stop, stop no lucro, limite de perda e ordem de entrada executada.
String somDaSaida(String motivo, double v) {
  if (motivo == 'alvo') return 'ordem_alvo';
  if (motivo == 'limite') return 'ordem_limite';
  if (motivo == 'stop' || motivo == 'stop_movel') return v > 0 ? 'ordem_stop_lucro' : 'ordem_stop';
  return v > 0 ? 'op_lucro' : 'op_prejuizo'; // você encerrou ou fim da rodada
}


/// O confronto da partida online (nome e foto dos dois), guardado pelo portal: o topo da mesa mostra os avatares.
Map<String, dynamic>? confrontoPartida;

/// Som de fechar a operação (qualquer saída): positivo no ganho, negativo na perda.
String somDoFechamento(double v) => v > 0 ? 'saida_ganho' : 'saida_perda';

/// Cor da linha de entrada conforme o resultado da operação aberta: lucro verde, prejuízo vermelho, zerado azul.
Color corDaEntrada(double resultado) => resultado > 0 ? _verde : (resultado < 0 ? _verm : _azul);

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
  String? _arrasto; // linha de stop/alvo sendo arrastada com o dedo
  double? _arrastoPreco;
  Offset? _dedo0; // onde o dedo encostou (o início do gesto só chega depois de o dedo andar um pouco)
  final valor = TextEditingController();
  String _valorTok = '';
  String? aviso;

  /// "+T\$ 9,66" subindo no meio do gráfico quando uma operação fecha no lucro (o número muda de chave a cada saída).
  (String, int)? lucroFlutua;
  bool _perguntaMotivo = false; // "Por que entrou?" aparece logo depois de abrir uma operação, sem travar nada
  Timer? _motivoT;
  Timer? _avisoT, _proxT;
  int _nSaidas = -1;
  Set<String> _pendAntes = {};
  int _seguidos = 0; // saídas no lucro em sequência nesta partida
  bool _recordeFestejado = false; // a faixa de recorde de sequência aparece uma vez por partida (depois só atualiza)

  // setups ao vivo (quem decide e o prazo são do servidor; aqui só se mostra e se manda a escolha)
  String? _stpEnviado; // sinal cuja decisão já foi mandada
  double stpPct = 50; // quanto do capital livre entra na operação do setup
  DateTime _stpRecebido = DateTime.now();
  final Set<String> _avisosVistos = {};
  Timer? _tique;

  // tutorial da partida (só com tutorial: true)
  bool tutOff = false, tutTeve = false, tutFim = false;
  String? tutPasso;
  String? boa;
  Timer? _boaT;

  /// "EMA Nv.3" saltando na tela quando uma carta ativa (só visual).
  String? cartaPop;
  int _cartaPopId = 0;
  Timer? _cartaPopT;

  Map<String, dynamic>? get mesa => (a?['mesa'] as Map?)?.cast<String, dynamic>();

  @override
  void initState() {
    super.initState();
    widget.host.dados.addListener(_recebe);
    _recebe();
    Som.preparar(const ['saida_ganho', 'saida_perda']);
  }

  /// A escala de preço que desliza (ver _EscalaSuave).
  final _escala = _EscalaSuave();

  @override
  void dispose() {
    _escala.dispose();
    widget.host.dados.removeListener(_recebe);
    _avisoT?.cancel();
    _motivoT?.cancel();
    _proxT?.cancel();
    _tique?.cancel();
    _boaT?.cancel();
    _cartaPopT?.cancel();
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
    if (_pendSeq != 0 && (d['erro_seq'] as num?)?.toInt() == _pendSeq && '${d['erro'] ?? ''}'.isNotEmpty) { // erro da MINHA última ação (o prox do candle também sobe o seq)
      _avisa('${d['erro']}');
      Som.tocar('erro');
    }
    if (((d['seq0'] as num?)?.toInt() ?? 0) >= _pendSeq) _pendSeq = 0;
    _avisaSaida(m);
    a = d;
    _recebeSetup(d);
    _passoTutorial(d, m);
    // pede o próximo candle na hora certa (sem esperar o relógio de 1 s)
    _proxT?.cancel();
    final pm = (d['prox_ms'] as num?)?.toInt();
    if (d['modo'] == 'replay' && pm != null) _proxT = Timer(Duration(milliseconds: pm + 150), () => _envia('prox'));
    if (mounted) setState(() {});
  }

  Map<String, dynamic>? get evSetup => ((a?['setup'] as Map?)?['evento'] as Map?)?.cast<String, dynamic>();

  void _recebeSetup(Map<String, dynamic> d) {
    final st = (d['setup'] as Map?);
    for (final av in (st?['avisos'] as List? ?? const [])) {
      final id = '${(av as Map)['id']}';
      if (_avisosVistos.add(id)) _avisa('${av['texto']}');
    }
    final ev = evSetup;
    if (ev != null) {
      if (_tique == null) {
        final combo = ev['combo'] is List && (ev['combo'] as List).isNotEmpty;
        Som.tocar(combo ? 'recorde' : 'ativar'); // setup acabou de ativar (COMBO tem som de festa)
        final nome = '${(ev['setup'] as Map?)?['nome'] ?? ''}';
        final nv = (ev['nivel'] as num?)?.toInt();
        if (nome.isNotEmpty && nv != null) {
          cartaPop = '${ev['voce_e_dono'] == true ? '' : 'Adversário: '}$nome Nv.$nv';
          _cartaPopId++;
          _cartaPopT?.cancel();
          _cartaPopT = Timer(const Duration(milliseconds: 1800), () {
            if (mounted) setState(() => cartaPop = null);
          });
        }
        combo ? HapticFeedback.heavyImpact() : HapticFeedback.mediumImpact();
      }
      _stpRecebido = DateTime.now();
      _tique ??= Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (mounted) setState(() {});
      });
    } else {
      _tique?.cancel();
      _tique = null;
      _stpEnviado = null;
    }
  }

  /// Ações da entrada do setup: % do que o capital livre permite (mínimo 1 passo).
  double _qSetup() {
    final m = mesa;
    final mx = (m?['max_q'] as num?)?.toDouble() ?? 0;
    if (mx <= 0 || stpPct <= 0) return 0;
    final ps = _passo(m);
    return max(ps, (mx * stpPct / 100 / ps + 1e-9).floor() * ps);
  }

  void _decideSetup(String acao) {
    final ev = evSetup;
    if (ev == null || ev['pode_decidir'] != true || _stpEnviado == '${ev['sinal']}') return;
    final d = <String, dynamic>{'acao': acao};
    if (acao == 'aceitar') {
      if (stpPct <= 0) return _avisa('Escolha quanto entrar (mais de 0%)');
      final q = _qSetup() > 0 ? _qSetup() : _qtd();
      if (q > 0) d['q'] = q;
      HapticFeedback.mediumImpact();
    }
    _stpEnviado = '${ev['sinal']}';
    _envia('setup', d);
    setState(() {});
  }

  void _passoTutorial(Map<String, dynamic> d, Map<String, dynamic>? m) {
    if (d['tutorial'] != true || tutOff) {
      tutPasso = null;
      return;
    }
    final pos = m?['posicao'] as Map?;
    final ops = (m?['operacoes'] as List?) ?? const [];
    String p;
    if (pos != null) {
      tutTeve = true;
      p = pos['stop'] == null ? 'stop' : (pos['alvo'] == null ? 'alvo' : 'zerar');
    } else if (tutTeve && ops.isNotEmpty) {
      p = 'fim';
    } else {
      p = 'comprar';
    }
    if (tutPasso != null && tutPasso != p) {
      Som.tocar(p == 'fim' ? 'vitoria' : 'moeda');
      _comemora(p == 'fim' ? 'Lucro!' : const ['Boa!', 'Mandou bem!', 'Isso aí!', 'Perfeito!'][Random().nextInt(4)]);
      if (p == 'fim') HapticFeedback.heavyImpact();
    }
    tutPasso = p;
  }

  void _comemora(String t) {
    _boaT?.cancel();
    boa = t;
    HapticFeedback.lightImpact();
    _boaT = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => boa = null);
    });
  }

  void _avisaSaida(Map<String, dynamic>? m) {
    // ordem de entrada pendente (limite / stop de entrada) que sumiu e virou posição: foi executada
    final pend = m == null ? <String>{} : {for (final o in _pendentes(m)) '${o['id']}'};
    if (m != null && m['posicao'] != null && _pendAntes.difference(pend).isNotEmpty) {
      _avisa('⚡ Ordem de entrada executada');
      Som.tocar('ordem_entrada');
      HapticFeedback.mediumImpact();
    }
    _pendAntes = pend;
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
        final som = somDaSaida(por, v);
        // o som de fechar a operação: um positivo no ganho e um negativo na perda, alto o bastante para aparecer por cima da música
        Som.tocar(somDoFechamento(v), volume: 1.0);
        _seguidos = v > 0 ? _seguidos + 1 : 0;
        final sq = avisoSequencia(_seguidos);
        if (_seguidos >= 2) {
          final n = _seguidos;
          Recordes.bater(Recordes.seqMesa, n.toDouble()).then((bateu) {
            if (!bateu || _recordeFestejado) return;
            _recordeFestejado = true;
            Future.delayed(const Duration(milliseconds: 2700), () {
              if (mounted) mostrarRecorde(context, 'Maior sequência de acertos', '$n seguidas', som: Som.ligado.value);
            });
          });
        }
        if (sq != null) {
          // depois do som da saída: o aviso da sequência e o arpejo que sobe a cada acerto
          Future.delayed(const Duration(milliseconds: 1300), () {
            if (!mounted) return;
            _avisa(sq.$1);
            Som.tocar(sq.$2);
            HapticFeedback.mediumImpact();
          });
        }
        if (v != 0) setState(() => lucroFlutua = (moeda(v, sinal: true), n));   // lucro sobe em verde, prejuízo sobe em vermelho, com o mesmo efeito
        switch (som) {
          case 'ordem_alvo':
            _avisa('🎯 Alvo executado: ${moeda(v, sinal: true)}');
            HapticFeedback.lightImpact();
          case 'ordem_stop_lucro':
            _avisa('🛡️ Stop protegeu o lucro: ${moeda(v, sinal: true)}');
            HapticFeedback.lightImpact();
          case 'ordem_stop':
            _avisa('🛑 Stop executado: ${moeda(v, sinal: true)} · perda controlada');
            HapticFeedback.heavyImpact();
          case 'ordem_limite':
            _avisa('🚨 Limite de perda atingido: ${moeda(v, sinal: true)}');
            HapticFeedback.heavyImpact();
          case 'op_lucro':
            _avisa('✅ Saída no lucro: ${moeda(v, sinal: true)}');
            HapticFeedback.lightImpact();
          default:
            _avisa('Saída no prejuízo: ${moeda(v, sinal: true)}');
            HapticFeedback.selectionClick();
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
    Som.tocar('toque');
    HapticFeedback.selectionClick();
    setState(() {});
    return true;
  }

  void _perguntarMotivo() {
    _motivoT?.cancel();
    setState(() => _perguntaMotivo = true);
    _motivoT = Timer(const Duration(seconds: 8), () {
      if (mounted) setState(() => _perguntaMotivo = false);
    });
  }

  void _responderMotivo(String m) {
    _motivoT?.cancel();
    _envia('motivo', {'motivo': m});
    Som.tocar('toque');
    HapticFeedback.selectionClick();
    setState(() => _perguntaMotivo = false);
  }

  Widget _caixaMotivo() => Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
        decoration: BoxDecoration(
          color: const Color(0xF0141A44),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _azul, width: 1.4),
          boxShadow: [BoxShadow(color: _azul.withValues(alpha: 0.4), blurRadius: 12)],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Expanded(child: Text('Por que entrou?', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13))),
            GestureDetector(
              onTap: () => setState(() => _perguntaMotivo = false),
              child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.close_rounded, size: 16, color: _lilas)),
            ),
          ]),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
            for (final (k, t) in const [('tendencia', '📈 Tendência'), ('rompimento', '💥 Rompimento'), ('suporte', '🧱 Suporte'), ('intuicao', '🎲 Intuição')])
              GestureDetector(
                key: ValueKey('motivo_$k'),
                onTap: () => _responderMotivo(k),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(color: const Color(0xFF1E2A66), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0x884F8FFF))),
                  child: Text(t, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12.5)),
                ),
              ),
          ]),
        ]),
      );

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

  /// Quantidade: até 6 casas (cripto anda em frações pequenas), sem zeros sobrando; ações inteiras ficam "5".
  String _fmtQtd(double q) {
    var t = q.toStringAsFixed(6).replaceFirst(RegExp(r'\.?0+$'), '');
    final p = t.split('.');
    final i = p[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
    return p.length > 1 ? '$i,${p[1]}' : i;
  }

  String _un(double q) => (_passo(a?['mesa'] as Map<String, dynamic>?) < 1) ? 'un.' : (q == 1 ? 'ação' : 'ações');

  String _fmtNum(double v) {
    var i = v.truncate();
    var c = ((v - i) * 100).round();
    if (c >= 100) {
      i += 1;
      c -= 100;
    }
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
    if (!_acao({'tipo': 'mercado', 'direcao': dir, 'q': q})) return _avisa('Aguarde a ordem anterior');
    if (p == null && a?['treino'] != true) _perguntarMotivo();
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
    final ev = evSetup;
    final vis = visualBatalha.value;
    return DecoratedBox(
      decoration: vis.fundoDe != null && vis.fundoPara != null
          ? BoxDecoration(
              gradient: LinearGradient(colors: [vis.fundoDe!, vis.fundoPara!], begin: Alignment.topCenter, end: Alignment.bottomCenter),
              // a arte fica escurecida para os candles continuarem fáceis de ler
              image: vis.imagem == null ? null : DecorationImage(image: AssetImage(vis.imagem!), fit: BoxFit.cover, colorFilter: const ColorFilter.mode(Color(0x8C000000), BlendMode.darken)),
            )
          : const BoxDecoration(color: _fundo),
      child: Stack(children: [
        Column(children: [
          _topo(d, m),
          _placar(d),
          Expanded(child: _alvo('esc_grafico', _grafico(d, m))),
          _painelPosicao(d, m),
          _boleta(d, m),
        ]),
        if (lucroFlutua != null)
          Positioned.fill(
            child: IgnorePointer(
              child: TweenAnimationBuilder<double>(
                key: ValueKey(lucroFlutua!.$2),
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 1800),
                onEnd: () {
                  if (mounted) setState(() => lucroFlutua = null);
                },
                builder: (_, t, __) => Align(
                  alignment: Alignment(0, 0.1 - 0.5 * Curves.easeOut.transform(t)),
                  child: Opacity(
                    opacity: t < 0.75 ? 1 : (1 - (t - 0.75) / 0.25),
                    child: Transform.scale(
                      scale: 0.6 + 0.5 * Curves.elasticOut.transform((t * 2.2).clamp(0.0, 1.0)),
                      child: Text(lucroFlutua!.$1,
                          key: const Key('mesa_lucro_flutua'),
                          style: lucroFlutua!.$1.startsWith('−')
                              ? const TextStyle(
                                  fontSize: 42,
                                  fontWeight: FontWeight.w900,
                                  color: _verm,
                                  shadows: [Shadow(color: Color(0xFF6B0A1E), blurRadius: 2, offset: Offset(0, 3)), Shadow(color: Color(0xAAFF4D6D), blurRadius: 22)])
                              : const TextStyle(
                                  fontSize: 42,
                                  fontWeight: FontWeight.w900,
                                  color: _verde,
                                  shadows: [Shadow(color: Color(0xFF0B5C34), blurRadius: 2, offset: Offset(0, 3)), Shadow(color: Color(0xAA2BE38B), blurRadius: 22)])),
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (tutPasso != null) Positioned(left: 10, right: 10, top: 64, child: _balaoTutorial(m)),
        if (ev != null) Positioned(left: 8, right: 8, bottom: 8, child: _janelaSetup(ev, m)),
        if (cartaPop != null)
          Positioned(
            left: 12,
            right: 12,
            top: 110,
            child: IgnorePointer(
              child: Center(
                child: TweenAnimationBuilder<double>(
                  key: ValueKey('cartaPop$_cartaPopId'),
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 1700),
                  builder: (_, t, c) {
                    final entra = Curves.elasticOut.transform((t / 0.3).clamp(0.0, 1.0));
                    final op = t < 0.8 ? 1.0 : 1 - (t - 0.8) / 0.2;
                    return Opacity(opacity: op.clamp(0.0, 1.0), child: Transform.translate(offset: Offset(0, -18 * t), child: Transform.scale(scale: 0.3 + 0.7 * entra, child: c)));
                  },
                  child: Container(
                    key: const Key('carta_pop'),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xE6120E40),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: _corSetup(ev ?? const {}), width: 2),
                      boxShadow: [BoxShadow(color: _corSetup(ev ?? const {}).withValues(alpha: 0.7), blurRadius: 16)],
                    ),
                    child: Text(cartaPop!, style: const TextStyle(fontFamily: 'Baloo2', fontWeight: FontWeight.w800, fontSize: 20, color: Colors.white, shadows: [Shadow(color: Color(0xAA000000), offset: Offset(0, 2))])),
                  ),
                ),
              ),
            ),
          ),
        if (boa != null)
          Positioned.fill(
            child: IgnorePointer(
              child: Center(
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(boa),
                  tween: Tween(begin: 0.4, end: 1),
                  duration: const Duration(milliseconds: 380),
                  curve: Curves.elasticOut,
                  builder: (_, k, c) => Transform.scale(scale: k, child: c),
                  child: Text(boa!,
                      style: const TextStyle(color: Color(0xFFFFD76A), fontSize: 44, fontWeight: FontWeight.w900, shadows: [Shadow(color: Color(0xE6FFC83C), blurRadius: 18), Shadow(color: Color(0xFF7A4B00), offset: Offset(0, 3))])),
                ),
              ),
            ),
          ),
      ]),
    );
  }

  /// Topo da partida: você (avatar) à esquerda, o tempo no centro e o adversário (avatar) à direita. O ativo fica oculto (não aparece).
  Widget _topo(Map<String, dynamic> d, Map<String, dynamic> m) {
    final js = (((d['placar'] as Map?)?['jogadores'] as List?) ?? const []).whereType<Map>().toList();
    final eu = js.where((j) => j['voce'] == true).firstOrNull;
    final adv = js.where((j) => j['voce'] != true).firstOrNull;
    final c = confrontoPartida;
    final cVoce = (c?['voce'] as Map?) ?? const {};
    final cAdvs = ((c?['adversarios'] as List?) ?? const []).whereType<Map>().toList();
    final cAdv = cAdvs.where((x) => adv != null && '${x['nome']}' == '${adv['rotulo']}').firstOrNull ?? cAdvs.firstOrNull;
    final multi = d['multi'] == true;
    final acum = (m['total_val'] as num?)?.toDouble() ?? 0;
    return Container(
      key: const Key('mesa_topo'),
      height: 112,
      decoration: const BoxDecoration(
        // azul do seu lado, vermelho do adversário, escuro no meio
        gradient: LinearGradient(colors: [Color(0xFF0C2A6E), Color(0xFF070B22), Color(0xFF070B22), Color(0xFF5A0D22)], stops: [0, 0.38, 0.62, 1]),
        border: Border(bottom: BorderSide(color: Color(0x554B8BFF))),
      ),
      child: Stack(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
          child: Row(children: [
            Expanded(
              child: _jogadorTopo(
                key: const Key('mesa_topo_voce'),
                nome: '${cVoce['nome'] ?? 'Você'}',
                img: cVoce['avatar_img'],
                txt: eu != null && multi ? '${eu['txt'] ?? ''}' : moeda(acum, sinal: true),
                cor: eu != null && multi ? _corPlacar('${eu['cor']}') : (acum > 0 ? _verde : (acum < 0 ? _verm : Colors.white70)),
                azul: true,
              ),
            ),
            const SizedBox(width: 4),
            _alvo('esc_relogio', _relogio(d)),
            const SizedBox(width: 4),
            Expanded(
              child: adv == null
                  ? const SizedBox.shrink()
                  : _jogadorTopo(
                      key: const Key('mesa_topo_adv'),
                      nome: '${cAdv?['nome'] ?? adv['rotulo'] ?? ''}',
                      img: cAdv?['avatar_img'],
                      txt: '${adv['txt'] ?? ''}',
                      cor: _corPlacar('${adv['cor']}'),
                      azul: false,
                    ),
            ),
          ]),
        ),
        // voltar: pequeno, no canto, para não roubar espaço dos jogadores
        Positioned(
          left: 0,
          top: 0,
          child: SizedBox(
            width: 30,
            height: 30,
            child: IconButton(
              tooltip: 'Voltar',
              padding: EdgeInsets.zero,
              iconSize: 18,
              onPressed: () => _envia('voltar'),
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white70),
            ),
          ),
        ),
      ]),
    );
  }

  /// Um lado do topo: o avatar grande num aro brilhante (azul você, vermelho o adversário) com a coroa embaixo,
  /// o nome e o resultado numa plaquinha com a seta de alta ou de queda.
  Widget _jogadorTopo({Key? key, required String nome, Object? img, required String txt, required Color cor, required bool azul}) {
    final borda = azul ? const Color(0xFF2F8BFF) : const Color(0xFFFF3B5C);
    final foto = SizedBox(
      width: 82,
      height: 90,
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF141A44),
            border: Border.all(color: borda, width: 3),
            boxShadow: [BoxShadow(color: borda.withValues(alpha: 0.75), blurRadius: 16, spreadRadius: 1)],
          ),
          child: ClipOval(child: imagemAvatar(img)),
        ),
        Positioned(
          bottom: 0,
          child: Container(
            width: 22,
            height: 18,
            decoration: ShapeDecoration(
              color: const Color(0xFF0B1030),
              shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(6), side: BorderSide(color: borda, width: 1.5)),
            ),
            child: const Icon(Icons.workspace_premium_rounded, size: 12, color: Colors.white),
          ),
        ),
      ]),
    );
    final positivo = txt.startsWith('+') || (!txt.startsWith('−') && !txt.startsWith('-') && cor == _verde);
    final negativo = txt.startsWith('−') || txt.startsWith('-');
    final placa = txt.isEmpty
        ? const SizedBox.shrink()
        : Container(
            margin: const EdgeInsets.only(top: 4),
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: ShapeDecoration(
              color: const Color(0xCC070B22),
              shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: cor.withValues(alpha: 0.7), width: 1.2)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (positivo || negativo) Icon(positivo ? Icons.trending_up_rounded : Icons.trending_down_rounded, color: cor, size: 15),
              if (positivo || negativo) const SizedBox(width: 3),
              Flexible(child: Text(txt, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: cor, fontWeight: FontWeight.w900, fontSize: 13.5))),
            ]),
          );
    final textos = Flexible(
      child: Column(crossAxisAlignment: azul ? CrossAxisAlignment.start : CrossAxisAlignment.end, mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
        Text(nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15, shadows: [Shadow(color: Colors.black, blurRadius: 4)])),
        placa,
      ]),
    );
    return Row(key: key, mainAxisAlignment: azul ? MainAxisAlignment.start : MainAxisAlignment.end, children: azul ? [foto, const SizedBox(width: 5), textos] : [textos, const SizedBox(width: 5), foto]);
  }

  /// Relógio no centro do topo: placa dourada octogonal. Fica vermelho nos últimos 30 s do replay.
  Widget _relogio(Map<String, dynamic> d) {
    final seg = (d['seg'] as num?)?.toInt() ?? 0;
    final rep = d['modo'] == 'replay';
    final fim = rep && seg <= 30;
    final cor = fim ? _verm : const Color(0xFFFFC83C);
    final rot = d['modo'] == 'analise' ? 'ANÁLISE' : (fim ? 'ÚLTIMOS SEGUNDOS' : 'PARTIDA EM ANDAMENTO');
    return Container(
      key: const Key('mesa_relogio'),
      width: 112,
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
      decoration: ShapeDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [fim ? const Color(0xFF3A0A18) : const Color(0xFF141A44), const Color(0xFF070B22)]),
        shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: cor, width: 2.2)),
        shadows: [BoxShadow(color: cor.withValues(alpha: 0.45), blurRadius: 14)],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        FittedBox(child: Text(rot, style: TextStyle(color: cor, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 0.3, height: 1.1))),
        Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 3), color: cor.withValues(alpha: 0.4)),
        FittedBox(
          child: Text('${(seg ~/ 60).toString().padLeft(2, '0')}:${(seg % 60).toString().padLeft(2, '0')}',
              style: TextStyle(
                  color: fim ? Colors.white : cor,
                  fontWeight: FontWeight.w900,
                  fontSize: 32,
                  height: 1.0,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  shadows: [Shadow(color: cor.withValues(alpha: 0.6), blurRadius: 10), const Shadow(color: Color(0xFF7A4B00), offset: Offset(0, 2))])),
        ),
      ]),
    );
  }

  static Color _corPlacar(String c) => c == 'pos' || c == 'up' ? _verde : (c == 'neg' || c == 'down' ? _verm : Colors.white70);

  /// Adversários no alto da mesa (você fica embaixo, junto da boleta).
  Widget _placar(Map<String, dynamic> d) {
    final js = ((d['placar'] as Map?)?['jogadores'] as List?) ?? const [];
    final outros = [for (final j in js.cast<Map>()) if (j['voce'] != true) j];
    if (outros.length < 2) return const SizedBox.shrink(); // um adversário só: ele já está no topo, com o avatar
    return Container(
      key: const Key('mesa_adversarios'),
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      color: const Color(0xFF0B1030),
      child: ListView(scrollDirection: Axis.horizontal, children: [
        for (final j in outros)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
            padding: const EdgeInsets.fromLTRB(4, 0, 12, 0),
            decoration: BoxDecoration(color: const Color(0x22FF4D6D), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0x66FF4D6D))),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const CircleAvatar(radius: 11, backgroundColor: Color(0xFF3A1430), child: Icon(Icons.person_rounded, size: 15, color: Color(0xFFFF9FB2))),
              const SizedBox(width: 6),
              Text.rich(TextSpan(children: [
                TextSpan(text: '${j['pos'] ?? ''}º ', style: const TextStyle(color: _ouro, fontWeight: FontWeight.w900, fontSize: 12)),
                TextSpan(text: '${j['rotulo']}  ', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
                TextSpan(text: '${j['txt'] ?? ''}', style: TextStyle(color: _corPlacar('${j['cor']}'), fontWeight: FontWeight.w900, fontSize: 12)),
              ])),
            ]),
          ),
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
      // arrastando stop/alvo: desenha a linha onde o dedo está (a ordem só vai ao soltar)
      var mDes = m;
      final posA = m['posicao'] as Map?;
      if (_arrasto != null && _arrastoPreco != null && posA != null) {
        mDes = {...m, 'posicao': {...posA, _arrasto!: _arrastoPreco}};
      }
      final tam = Size(bc.maxWidth, bc.maxHeight);
      final pintor = _Pintor(velas: velas, calc: calc!, cw: cw, off: off, ind: ind, mesa: mDes, sr: d['sr'] as Map?, ferramenta: ferramenta, setup: (d['setup'] as Map?)?.cast<String, dynamic>(), adversarios: (d['adversarios'] as List?) ?? const [], fonte: DefaultTextStyle.of(context).style.fontFamily, fonteReserva: DefaultTextStyle.of(context).style.fontFamilyFallback, escala: _escala);
      return Stack(children: [
        Positioned.fill(
          child: GestureDetector(
            onScaleStart: (s) {
              _arrasto = null;
              final pos = m['posicao'] as Map?;
              if (s.pointerCount == 1 && pos != null && a?['modo'] == 'replay') {
                // dedo em cima da linha do stop ou do alvo? (folga de 22 px) -> arrasta a linha em vez do gráfico
                double? melhor;
                for (final k in const ['stop', 'alvo']) {
                  final v = (pos[k] as num?)?.toDouble();
                  if (v == null) continue;
                  final dist = (pintor.yDe(v, tam) - (_dedo0 ?? s.localFocalPoint).dy).abs();
                  if (dist <= 22 && (melhor == null || dist < melhor)) {
                    melhor = dist;
                    _arrasto = k;
                    _arrastoPreco = v;
                  }
                }
                if (_arrasto != null) {
                  HapticFeedback.selectionClick();
                  setState(() {});
                  return;
                }
              }
              _cw0 = cw;
              _off0 = off;
              _foco0 = s.localFocalPoint;
            },
            onScaleEnd: (_) {
              final k = _arrasto, pr = _arrastoPreco;
              if (k == null) return;
              final antes = ((m['posicao'] as Map?)?[k] as num?)?.toDouble();
              setState(() {
                _arrasto = null;
                _arrastoPreco = null;
              });
              if (pr != null && antes != null && (pr - antes).abs() >= 0.005) _linha(k, pr);
            },
            onScaleUpdate: (s) => setState(() {
              if (_arrasto != null) {
                _arrastoPreco = pintor.precoEmLimitado(s.localFocalPoint.dy, tam); // passou da borda: fica na borda
                return;
              }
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
              onPointerDown: (e) => _dedo0 = e.localPosition,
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
        // escolhendo ou arrastando stop/alvo: o lado certo do preço fica verde, o errado vermelho
        if ((ferramenta ?? _arrasto) != null && posA != null && a?['modo'] == 'replay')
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                key: const Key('mesa_zonas'),
                painter: _Zonas(
                  y: pintor.yDe(_precoAtual(m), tam),
                  certoEmBaixo: ((ferramenta ?? _arrasto) == 'stop') == (posA['direcao'] == 'alta'),
                  direita: _Pintor.eixo,
                  nome: (ferramenta ?? _arrasto) == 'stop' ? 'STOP' : 'ALVO',
                ),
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
        if (_perguntaMotivo)
          Positioned(left: 12, right: _Pintor.eixo + 12, top: max(8, bc.maxHeight * 0.32), child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 360), child: _caixaMotivo()))),
        if (aviso != null)
          Positioned(
            left: 12,
            right: _Pintor.eixo + 12,
            bottom: 10,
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

  /// Faixa de baixo: emotes (online), o seu placar, a posição e as suas 3 cartas.
  Widget _painelPosicao(Map<String, dynamic> d, Map<String, dynamic> m) {
    final p = m['posicao'] as Map?;
    final aberto = (m['aberto_val'] as num?)?.toDouble() ?? 0;
    String t;
    Color c = Colors.white70;
    if (!_livre) {
      t = '⚡ Ordem enviada…';
      c = _ouro;
    } else if ((m['fila'] as List?)?.isNotEmpty == true) {
      t = '⏳ Ordem enviada · executa na abertura do próximo candle';
    } else if (p == null && _pendentes(m).isNotEmpty) {
      final o = _pendentes(m).first;
      t = '⏳ Ordem ${o['tipo'] == 'limite' ? 'limite' : 'stop'} ${o['direcao'] == 'alta' ? 'compra' : 'venda'} em ${preco((o['preco'] as num).toDouble())}';
      c = _azul;
    } else if (p != null) {
      t = '${p['trail'] != null ? '🔁 ' : ''}${p['direcao'] == 'alta' ? 'Comprado' : 'Vendido'} ${_fmtQtd((p['q'] as num).toDouble())} · PM ${preco((p['preco_entrada'] as num).toDouble())} · ${moeda(aberto, sinal: true)}';
      c = aberto > 0 ? _verde : (aberto < 0 ? _verm : Colors.white);
    } else if ((m['limite'] as Map?)?['bloqueado'] == true) {
      t = '🛑 A perda chegou ao capital da partida: sem novas entradas';
      c = _verm;
    } else {
      t = 'Sem posição\nPoder ${moeda((m['poder'] as num?)?.toDouble() ?? 0)}';
    }
    final eu = [for (final j in (((d['placar'] as Map?)?['jogadores'] as List?) ?? const []).cast<Map>()) if (j['voce'] == true) j].firstOrNull;
    final acum = (m['total_val'] as num?)?.toDouble() ?? 0;
    final multi = d['multi'] == true;
    final meuTxt = eu != null && multi ? '${eu['txt'] ?? ''}' : moeda(acum, sinal: true);
    final meuCor = eu != null && multi ? _corPlacar('${eu['cor']}') : (acum > 0 ? _verde : (acum < 0 ? _verm : Colors.white70));
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(6, 4, 8, 4),
      color: const Color(0xFF0B1030),
      child: Row(children: [
        if (multi)
          SizedBox(
            width: 34,
            height: 34,
            child: IconButton(
              key: const Key('mesa_emotes'),
              padding: EdgeInsets.zero,
              tooltip: 'Emotes e frases',
              onPressed: () => _envia('emotes'),
              icon: const Icon(Icons.chat_bubble_rounded, color: _ouro, size: 22),
            ),
          ),
        _alvo('esc_saldo', Container(
          key: const Key('mesa_eu'),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(color: const Color(0x334B8BFF), borderRadius: BorderRadius.circular(12), border: Border.all(color: _azul)),
          child: Text.rich(TextSpan(children: [
            TextSpan(text: eu != null && multi ? '${eu['pos'] ?? ''}º Você  ' : 'Você  ', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
            TextSpan(text: meuTxt, style: TextStyle(color: meuCor, fontWeight: FontWeight.w900, fontSize: 13)),
          ])),
        )),
        const SizedBox(width: 8),
        Expanded(child: Text(t, style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 12), maxLines: 2, overflow: TextOverflow.ellipsis)),
      ]),
    );
  }

  /// Marca um elemento que a Escola do Caçador pode acender (sem id: o próprio elemento).
  Widget _alvo(String id, Widget w) => id.isEmpty ? w : TourAlvo(id: id, child: w);

  /// Botão da vez no tutorial: borda dourada pulsando.
  Widget _brilho(String passo, Widget w) {
    if (tutPasso != passo) return w;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 900),
      builder: (_, k, c) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFFFD76A), width: 3),
          boxShadow: [BoxShadow(color: const Color(0xFFFFD76A).withValues(alpha: 0.5 + 0.4 * k), blurRadius: 18 + 10 * k)],
        ),
        child: c,
      ),
      child: w,
    );
  }

  /// [_brilho] para botões que já vêm dentro de um Expanded.
  Widget _brilhoExp(String passo, Widget w) {
    if (tutPasso != passo || w is! Expanded) return w;
    return Expanded(flex: w.flex, child: _brilho(passo, w.child));
  }

  Widget _balaoTutorial(Map<String, dynamic> m) {
    final (tit, txt) = switch (tutPasso) {
      'comprar' => ('1 · Entre na operação', 'Sua estratégia aqui é Subir (nas batalhas você escolhe; acertar a direção vale +5% de bônus). Quem acha que vai subir compra. Toque em COMPRAR.'),
      'stop' => ('2 · Proteja-se com o Stop', ferramenta == 'stop' ? 'Agora toque no gráfico um pouco ABAIXO do preço. Se o preço cair até ali, você sai com uma perda pequena.' : 'O Stop limita a sua perda. Toque em Stop.'),
      'alvo' => ('3 · Marque o Alvo', ferramenta == 'alvo' ? 'Toque no gráfico ACIMA do preço: é onde você quer realizar o lucro.' : 'O Alvo é onde você embolsa o lucro sozinho. Toque em Alvo.'),
      'zerar' => ('4 · Agora é com o mercado', 'Stop e alvo prontos: a operação se cuida sozinha. Se quiser sair antes, toque em Zerar.'),
      _ => () {
          final ops = (m['operacoes'] as List?) ?? const [];
          final v = ops.fold<double>(0, (s, o) => s + ((o as Map)['val'] as num? ?? 0).toDouble());
          return (
            v >= 0 ? '🎉 Você lucrou ${moeda(v)}!' : 'Operação encerrada',
            '${v >= 0 ? 'Esse lucro vai para o seu saldo do Trade. ' : ''}Você já sabe o essencial: estratégia, comprar, stop, alvo e zerar. Agora é batalhar contra outros jogadores!'
          );
        }(),
    };
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF1B2C6E), Color(0xFF0C1640)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFFFD76A), width: 2),
          boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 24, offset: Offset(0, 8))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(child: Text(tit, style: const TextStyle(color: Color(0xFFFFD76A), fontWeight: FontWeight.w900, fontSize: 15))),
            TextButton(
              onPressed: () => setState(() {
                tutOff = true;
                tutPasso = null;
              }),
              child: const Text('Pular ✕', style: TextStyle(color: Color(0xFF9FB4E8))),
            ),
          ]),
          Text(txt, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, height: 1.35)),
          if (tutPasso == 'fim')
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF12B85C), padding: const EdgeInsets.symmetric(vertical: 12)),
                onPressed: () {
                  setState(() {
                    tutOff = true;
                    tutPasso = null;
                  });
                  _envia('voltar');
                },
                child: const Text('Concluir', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
              ),
            ),
        ]),
      ),
    );
  }

  Color _corSetup(Map<String, dynamic> ev) {
    final h = '${((ev['setup'] as Map?)?['cores'] as Map?)?['principal'] ?? '#8FB4F0'}'.replaceAll('#', '');
    return Color(int.tryParse('FF$h', radix: 16) ?? 0xFF8FB4F0);
  }

  Widget _janelaSetup(Map<String, dynamic> ev, Map<String, dynamic> m) {
    final st = (ev['setup'] as Map?) ?? const {};
    // COMBO: outra carta do deck confirmou o mesmo sentido. Moldura dourada pulsando e alvo 3:1 (vem pronto do servidor).
    final combo = [for (final c in (ev['combo'] as List? ?? const [])) if (c is Map) '${c['nome'] ?? c['id']}'];
    final cor = combo.isEmpty ? _corSetup(ev) : _ouro;
    final dono = ev['voce_e_dono'] == true;
    final pode = ev['pode_decidir'] == true && _stpEnviado != '${ev['sinal']}';
    final janela = ((ev['janela_ms'] as num?) ?? 5000).toDouble();
    final passou = DateTime.now().difference(_stpRecebido).inMilliseconds;
    final resta = max(0.0, ((ev['restante_ms'] as num?) ?? 0).toDouble() - passou);
    final compra = ev['direcao'] == 'alta';
    final stop = (ev['stop'] as num?)?.toDouble(), alvo = (ev['alvo'] as num?)?.toDouble(), entrada = (ev['preco'] as num?)?.toDouble();
    final q = _qSetup();
    final licao = ((ev['padrao'] as Map?)?['licao'] as Map?)?['ideia'];
    String? rr;
    if (stop != null && alvo != null && entrada != null) {
      final risco = (entrada - stop).abs() * q, ret = (alvo - entrada).abs() * q;
      rr = 'Risco ${moeda(risco)}  ·  Retorno ${moeda(ret)}';
    }
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xF7120E40), Color(0xF7060422)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: cor, width: 1.5),
          boxShadow: [BoxShadow(color: cor.withValues(alpha: 0.6), blurRadius: 22)],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (combo.isNotEmpty) ...[
            Transform.scale(
              key: const Key('combo'),
              scale: 1 + 0.08 * sin(passou / 1000 * 2 * pi * 1.5).abs(),
              child: Text(dono ? '⚡⚡ COMBO! ⚡⚡' : '⚡⚡ COMBO de ${ev['dono']}! ⚡⚡', textAlign: TextAlign.center,
                  style: const TextStyle(color: _ouro, fontWeight: FontWeight.w900, fontSize: 22, letterSpacing: 1.5, shadows: [Shadow(color: Color(0xFFFF9F43), blurRadius: 14)])),
            ),
            Text('${st['nome'] ?? 'Setup'} + ${combo.join(' + ')} no mesmo sentido${dono ? ' · Alvo 3:1' : ''}',
                textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
          ] else
            Text(dono ? '⚡ SETUP ATIVADO' : '⚡ ${ev['dono']} ativou um setup', textAlign: TextAlign.center, style: TextStyle(color: cor, fontWeight: FontWeight.w900, letterSpacing: 1)),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${st['nome'] ?? 'Setup'}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17)),
                if ('${st['resumo'] ?? ''}'.isNotEmpty) Text('${st['resumo']}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ]),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: (compra ? _verde : _verm).withValues(alpha: 0.2), borderRadius: BorderRadius.circular(10), border: Border.all(color: compra ? _verde : _verm)),
              child: Text(compra ? '▲ COMPRA' : '▼ VENDA', style: TextStyle(color: compra ? _verde : _verm, fontWeight: FontWeight.w900)),
            ),
          ]),
          if (licao != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('$licao', style: const TextStyle(color: _lilas, fontSize: 12, height: 1.3))),
          if (dono && stop != null && alvo != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Stop ${preco(stop)}  ·  Alvo ${preco(alvo)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
            ),
          if (dono) ...[
            const SizedBox(height: 6),
            Row(children: [
              Text('Quanto entrar? ${stpPct.round()}%', style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12)),
              Expanded(
                child: Slider(
                  value: stpPct,
                  max: 100,
                  divisions: 20,
                  activeColor: cor,
                  onChanged: pode ? (v) => setState(() => stpPct = v) : null,
                ),
              ),
            ]),
            Text('≈ ${_fmtQtd(q)} ${_un(q)}${rr == null ? '' : '  ·  $rr'}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60, fontSize: 11.5)),
          ] else
            const Padding(padding: EdgeInsets.only(top: 6), child: Text('Aguardando a decisão do jogador. A partida está pausada para todos.', style: TextStyle(color: Colors.white70))),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: janela <= 0 ? 0 : (resta / janela).clamp(0.0, 1.0), minHeight: 5, color: cor, backgroundColor: Colors.white10),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('${(resta / 1000).ceil()} s', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white54, fontSize: 11)),
          ),
          if (dono)
            Row(children: [
              Expanded(
                flex: 3,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: _verde, padding: const EdgeInsets.symmetric(vertical: 12)),
                  onPressed: pode ? () => _decideSetup('aceitar') : null,
                  child: const FittedBox(child: Text('↗ ENTRAR NA OPERAÇÃO', style: TextStyle(fontWeight: FontWeight.w900))),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: _verm), padding: const EdgeInsets.symmetric(vertical: 12)),
                  onPressed: pode ? () => _decideSetup('recusar') : null,
                  child: const FittedBox(child: Text('⊘ RECUSAR', style: TextStyle(fontWeight: FontWeight.w900))),
                ),
              ),
            ]),
        ]),
      ),
    );
  }

  /// Ordens de entrada pendentes (limite / stop de entrada); stop e alvo da posição não entram aqui.
  List<Map> _pendentes(Map<String, dynamic> m) => [for (final o in (m['ordens'] as List? ?? const [])) if ((o as Map)['id'] != 'stop' && o['id'] != 'alvo') o];

  double? _num(String t) {
    final x = t.trim().replaceAll(',', '.');
    return x.isEmpty ? null : double.tryParse(x);
  }

  Future<void> _maisOrdens() async {
    var tipo = 'limite';
    final cPreco = TextEditingController(), cStop = TextEditingController(), cAlvo = TextEditingController();
    final at = calc?.at.isNotEmpty == true ? calc!.at.last : null;
    final cTrail = TextEditingController(text: at == null ? '' : (at * 1.5).toStringAsFixed(2).replaceAll('.', ','));
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0E1438),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
        final m = mesa ?? const {};
        final p = m['posicao'] as Map?;
        final pend = _pendentes(m);
        InputDecoration dec(String t) => InputDecoration(labelText: t, isDense: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)));
        void envia(String dir) {
          final pr = _num(cPreco.text), st = _num(cStop.text), al = _num(cAlvo.text);
          if (pr == null) return _avisa('Informe o preço de entrada');
          final q = _qtd();
          if (q <= 0) return _avisa('Informe o valor da ordem na boleta');
          final d = <String, dynamic>{'tipo': tipo, 'direcao': dir, 'preco': pr, 'q': q};
          if (st != null) d['stop'] = st;
          if (al != null) d['alvo'] = al;
          if (_acao(d)) Navigator.of(ctx).pop();
        }

        return Padding(
          padding: EdgeInsets.fromLTRB(16, 14, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('NOVA ORDEM PROGRAMADA', style: TextStyle(color: _ouro, fontWeight: FontWeight.w900, letterSpacing: 1)),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [ButtonSegment(value: 'limite', label: Text('Limite')), ButtonSegment(value: 'stop_entrada', label: Text('Stop de entrada'))],
                selected: {tipo},
                onSelectionChanged: (v) => set(() => tipo = v.first),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  tipo == 'limite' ? 'Executa se o preço chegar ao valor (compra mais barato / vende mais caro).' : 'Executa quando o preço romper o valor (entra a favor do movimento).',
                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                ),
              ),
              TextField(controller: cPreco, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('Preço de entrada')),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: TextField(controller: cStop, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('Stop (opcional)'))),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: cAlvo, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('Alvo (opcional)'))),
              ]),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text('Quantidade: ≈ ${_fmtQtd(_qtd())} ${_un(_qtd())} (valor da boleta)', style: const TextStyle(color: Colors.white54, fontSize: 12)),
              ),
              Row(children: [
                Expanded(child: FilledButton(style: FilledButton.styleFrom(backgroundColor: _verde), onPressed: m['pode_abrir'] == true ? () => envia('alta') : null, child: const Text('Programar compra'))),
                const SizedBox(width: 8),
                Expanded(child: FilledButton(style: FilledButton.styleFrom(backgroundColor: _verm), onPressed: m['pode_abrir'] == true ? () => envia('baixa') : null, child: const Text('Programar venda'))),
              ]),
              if (p != null) ...[
                const Divider(height: 28, color: Colors.white12),
                const Text('STOP MÓVEL', style: TextStyle(color: _ouro, fontWeight: FontWeight.w900, letterSpacing: 1)),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 6),
                  child: Text('O stop acompanha o preço a favor da posição, sempre à mesma distância, e nunca volta atrás. Sugestão: 1,5 × ATR.', style: TextStyle(color: Colors.white60, fontSize: 12)),
                ),
                if (p['trail'] != null) Text('Ligado: distância ${preco((p['trail'] as num).toDouble())}', style: const TextStyle(color: _verde, fontWeight: FontWeight.w800)),
                Row(children: [
                  Expanded(child: TextField(controller: cTrail, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('Distância (R\$)'))),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: m['pode_gerir'] == true
                        ? () {
                            final v = _num(cTrail.text);
                            if (v == null || v <= 0) return _avisa('Informe a distância do stop móvel');
                            if (_acao({'tipo': 'stop_movel', 'dist': v})) Navigator.of(ctx).pop();
                          }
                        : null,
                    child: const Text('Ligar'),
                  ),
                ]),
              ],
              if (pend.isNotEmpty) ...[
                const Divider(height: 28, color: Colors.white12),
                const Text('ORDENS PENDENTES', style: TextStyle(color: _ouro, fontWeight: FontWeight.w900, letterSpacing: 1)),
                for (final o in pend)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '${o['tipo'] == 'limite' ? 'Limite' : 'Stop'} ${o['direcao'] == 'alta' ? 'compra' : 'venda'} ${o['q'] ?? ''} em ${preco((o['preco'] as num).toDouble())}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                    ),
                    trailing: TextButton(
                      onPressed: m['pode_cancelar'] == true
                          ? () {
                              if (_acao({'tipo': 'cancelar', 'qual': '${o['id']}'})) Navigator.of(ctx).pop();
                            }
                          : null,
                      child: const Text('Cancelar', style: TextStyle(color: _verm)),
                    ),
                  ),
              ],
            ]),
          ),
        );
      }),
    );
    // o painel ainda anima ao fechar: libera os campos depois que ele sumiu
    Future.delayed(const Duration(seconds: 1), () {
      for (final c in [cPreco, cStop, cAlvo, cTrail]) {
        c.dispose();
      }
    });
  }

  Widget _boleta(Map<String, dynamic> d, Map<String, dynamic> m) {
    final at = d['modo'] == 'replay' && d['pausada'] != true;
    final p = m['posicao'] as Map?;
    // enquanto a ordem vai ao servidor os botões NÃO escurecem (parecia travado): o toque repetido só é ignorado (_acao)
    final abre = at && m['pode_abrir'] == true;
    final red = at && m['pode_reduzir'] == true;
    final podeComprar = abre && (p == null || p['direcao'] == 'alta') || red && p?['direcao'] == 'baixa';
    final podeVender = abre && (p == null || p['direcao'] == 'baixa') || red && p?['direcao'] == 'alta';
    final ger = at && m['pode_gerir'] == true;
    final enc = at && m['pode_encerrar'] == true;
    final q = _qtd();
    Widget grande(String t, String sub, Color cor, bool ok, VoidCallback f, IconData ic, {String alvo = ''}) => Expanded(
          child: _alvo(alvo, Padding(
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
          )),
        );
    Widget peq(String t, Color cor, bool ok, VoidCallback f, {bool on = false, String alvo = ''}) => Expanded(
          child: _alvo(alvo, Padding(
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
          )),
        );
    final vendeZera = p != null && p['direcao'] == 'alta' && q >= (p['q'] as num) - _passo(m) / 2;
    final compraZera = p != null && p['direcao'] == 'baixa' && q >= (p['q'] as num) - _passo(m) / 2;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
      color: const Color(0xFF0E1438),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        _alvo('esc_valor', Row(children: [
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
                // quantas ações o valor compra, dentro do próprio campo (um andar a menos na boleta)
                suffixText: '≈ ${_fmtQtd(q)} ${_un(q)}',
                suffixStyle: const TextStyle(color: Colors.white54, fontSize: 11),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          IconButton.filledTonal(onPressed: () => _soma(1), icon: const Icon(Icons.add_rounded)),
          _alvo('esc_max', TextButton(style: TextButton.styleFrom(minimumSize: const Size(40, 40), padding: const EdgeInsets.symmetric(horizontal: 6)), onPressed: _maximo, child: const Text('Máx', style: TextStyle(fontWeight: FontWeight.w900)))),
          SizedBox(
            width: 40,
            child: IconButton(
              tooltip: 'Mais ordens',
              onPressed: at ? () => _maisOrdens() : null,
              icon: Badge(
                isLabelVisible: _pendentes(m).isNotEmpty,
                label: Text('${_pendentes(m).length}'),
                child: const Icon(Icons.tune_rounded, color: Colors.white),
              ),
            ),
          ),
        ])),
        const SizedBox(height: 8),
        Row(children: [
          // só o botão que dá para usar aparece (se os dois estão parados, os dois ficam, apagados)
          if (podeComprar || !podeVender)
            _brilhoExp('comprar', grande(compraZera ? 'ZERAR' : 'COMPRAR', p?['direcao'] == 'alta' ? 'aumenta a posição' : (compraZera ? 'fecha tudo' : 'opere na alta'), _verde, podeComprar,
                () => _ordem('alta'), Icons.trending_up_rounded, alvo: 'esc_comprar')),
          if (podeVender || !podeComprar)
            grande(vendeZera ? 'ZERAR' : 'VENDER', p?['direcao'] == 'baixa' ? 'aumenta a posição' : (vendeZera ? 'fecha tudo' : 'opere na queda'), _verm, podeVender,
                () => _ordem('baixa'), Icons.trending_down_rounded, alvo: 'esc_vender'),
        ]),
        // Stop / Alvo / Zerar: só com posição (ou ordem) para cuidar — sem posição, nada de botões apagados
        if (ger || enc || ferramenta != null) ...[
        const SizedBox(height: 8),
        Row(children: [
          _brilhoExp('stop', peq('🛑 Stop', _verm, ger, () => setState(() => ferramenta = ferramenta == 'stop' ? null : 'stop'), on: ferramenta == 'stop', alvo: 'esc_stop')),
          _brilhoExp('alvo', peq('🎯 Alvo', _verde, ger, () => setState(() => ferramenta = ferramenta == 'alvo' ? null : 'alvo'), on: ferramenta == 'alvo', alvo: 'esc_alvo')),
          _brilhoExp('zerar', peq('🏁 Zerar', _ouro, enc, () => _acao({'tipo': 'encerrar'}), alvo: 'esc_zerar')),
        ]),
        ],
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

/// Posições finais das etiquetas de preço do eixo (separadas por pelo menos [altEtq]); a de índice [fixa] não se mexe (-1: nenhuma).
const altEtq = 17.0;
List<double> afastarEtiquetas(List<double> ys, int fixa) {
  final out = [...ys];
  final ordem = [for (var i = 0; i < ys.length; i++) i]..sort((a, b) => ys[a].compareTo(ys[b]));
  final f = fixa < 0 ? 0 : ordem.indexOf(fixa);
  for (var k = f + 1; k < ordem.length; k++) {
    out[ordem[k]] = max(out[ordem[k]], out[ordem[k - 1]] + altEtq);
  }
  for (var k = f - 1; k >= 0; k--) {
    out[ordem[k]] = min(out[ordem[k]], out[ordem[k + 1]] - altEtq);
  }
  return out;
}

/// Escala de preço do gráfico que DESLIZA até a nova (em vez de pular quando aparece um setup, um stop distante ou o zoom muda).
/// Fica no State da mesa (o pintor é recriado a cada quadro) e pede quadros só enquanto está andando.
class _EscalaSuave extends ChangeNotifier {
  double? lo, hi;
  double _aLo = 0, _aHi = 1;
  Duration? _ultimo;
  bool _agendado = false, _morto = false;

  (double, double) seguir(double alvoLo, double alvoHi) {
    _aLo = alvoLo;
    _aHi = alvoHi;
    if (lo == null || hi == null || hi! <= lo!) {
      lo = alvoLo;
      hi = alvoHi;
    } else if (!_perto) {
      _agenda();
    }
    return (lo!, hi!);
  }

  bool get _perto {
    final tol = (_aHi - _aLo).abs() * 0.002;
    return (lo! - _aLo).abs() <= tol && (hi! - _aHi).abs() <= tol;
  }

  void _agenda() {
    if (_agendado || _morto) return;
    _agendado = true;
    SchedulerBinding.instance.scheduleFrameCallback(_passo);
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  void _passo(Duration ts) {
    _agendado = false;
    if (_morto || lo == null) return;
    final dt = _ultimo == null ? 16.0 : (ts - _ultimo!).inMicroseconds / 1000;
    _ultimo = ts;
    final k = 1 - exp(-dt.clamp(0.0, 100.0) / 110);
    lo = lo! + (_aLo - lo!) * k;
    hi = hi! + (_aHi - hi!) * k;
    if (_perto) {
      lo = _aLo;
      hi = _aHi;
      _ultimo = null;
    } else {
      _agenda();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _morto = true;
    super.dispose();
  }
}

class _Pintor extends CustomPainter {
  _Pintor({required this.velas, required this.calc, required this.cw, required this.off, required this.ind, required this.mesa, required this.sr, required this.ferramenta, this.setup, this.adversarios = const [], this.fonte, this.fonteReserva, this.escala})
      : super(repaint: escala);
  final _EscalaSuave? escala;
  final Map<String, dynamic>? setup;
  final String? fonte; // mesma fonte do app nos textos do gráfico
  final List<String>? fonteReserva;
  final List adversarios;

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

  /// Etiquetas de preço do eixo: juntadas e desenhadas no fim, afastadas umas das outras para nunca se cobrirem.
  /// A do preço atual (fixa) fica no lugar; as outras andam para cima ou para baixo e ganham um risquinho até o preço de verdade.
  final _etqs = <({double y, String t, Color cor, bool fixa})>[];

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
    final ev = setup?['evento'] as Map?;
    for (final k in const ['stop', 'alvo']) {
      final v = (ev?[k] as num?)?.toDouble();
      if (v != null) {
        lo = min(lo, v);
        hi = max(hi, v);
      }
    }
    // linhas e níveis do indicador em curso (no preço) entram na escala, para não sumirem fora do gráfico
    final indic = ev?['indicador'] as Map?, ci = (ev?['candle'] as num?)?.toInt();
    if (indic != null && ci != null) {
      for (final l in (indic['linhas'] as List? ?? const [])) {
        for (final pt in ((l as Map)['pts'] as List? ?? const [])) {
          final i = ci + ((pt as List)[0] as num).toInt(), v = (pt[1] as num).toDouble();
          if (i >= i0 && i <= i1) {
            lo = min(lo, v);
            hi = max(hi, v);
          }
        }
      }
      for (final n in (indic['niveis'] as List? ?? const [])) {
        final v = ((n as Map)['preco'] as num?)?.toDouble();
        if (v != null) {
          lo = min(lo, v);
          hi = max(hi, v);
        }
      }
    }
    if (!lo.isFinite) {
      lo = 0;
      hi = 1;
    }
    final pad = max((hi - lo) * 0.08, hi * 0.001);
    final e = escala;
    if (e == null) {
      _lo = lo - pad;
      _hi = hi + pad;
    } else {
      final (l, h) = e.seguir(lo - pad, hi + pad);
      _lo = l;
      _hi = h;
    }
  }

  double _y(double p) => _mTop + (_hi - p) / (_hi - _lo) * _mH;
  double _x(int i) => (i - off) * cw + cw / 2;

  static Color _corHex(Object? h, Color padrao) {
    final s = '${h ?? ''}'.replaceFirst('#', '');
    final v = int.tryParse(s, radix: 16);
    return v == null || s.length != 6 ? padrao : Color(0xFF000000 | v);
  }

  /// Linhas da carta de indicador que ativou. Pontos em [deslocamento, valor], deslocamento 0 = candle do sinal.
  /// No preço: linhas (com faixa preenchida entre duas, na nuvem de Ichimoku) e níveis horizontais (Fibonacci, POC).
  /// Osciladores (IFR, MACD, ADX, OBV, volume): um painel por cima do pé do gráfico, com escala própria.
  void _desenharIndicador(Canvas c, Map d, int ci, int i0, int i1, double pw,
      void Function(String, Offset, Color, {double tam, FontWeight w, bool dir}) texto) {
    List<(int, double)> pts(Map l) => [
          for (final p in (l['pts'] as List? ?? const []))
            if (p is List && p.length >= 2 && p[0] is num && p[1] is num) (ci + (p[0] as num).toInt(), (p[1] as num).toDouble())
        ];
    Path caminho(List<(int, double)> ps, double Function(double) y) {
      final path = Path();
      var m = false;
      for (final (i, v) in ps) {
        if (i < i0 - 1 || i > i1 + 1) continue;
        m ? path.lineTo(_x(i), y(v)) : path.moveTo(_x(i), y(v));
        m = true;
      }
      return path;
    }

    Paint traco(Color cor, [double w = 2]) => Paint()
      ..color = cor
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final linhas = [for (final l in (d['linhas'] as List? ?? const [])) if (l is Map) l];
    final faixa = d['faixa'] as List?;
    if (faixa != null && faixa.length == 2 && linhas.length > 1) {
      final a = pts(linhas[0]), b = pts(linhas[1]);
      final area = Path();
      var ok = false;
      for (final (i, v) in a) {
        if (i < i0 - 1 || i > i1 + 1) continue;
        ok ? area.lineTo(_x(i), _y(v)) : area.moveTo(_x(i), _y(v));
        ok = true;
      }
      for (final (i, v) in b.reversed) {
        if (i < i0 - 1 || i > i1 + 1) continue;
        area.lineTo(_x(i), _y(v));
      }
      if (ok) c.drawPath(area, Paint()..color = _corHex(linhas[0]['cor'], _azul).withValues(alpha: 0.16));
    }
    for (final l in linhas) {
      final cor = _corHex(l['cor'], _ouro);
      c.drawPath(caminho(pts(l), _y), traco(Colors.black.withValues(alpha: 0.45), 4));
      c.drawPath(caminho(pts(l), _y), traco(cor, 2.2));
    }
    for (final n in (d['niveis'] as List? ?? const [])) {
      final v = ((n as Map)['preco'] as num?)?.toDouble();
      if (v == null) continue;
      final cor = _corHex(n['cor'], _ouro), y = _y(v);
      _tracejada(c, y, pw, Paint()
        ..color = cor.withValues(alpha: 0.85)
        ..strokeWidth = 1.4);
      texto('${n['nome'] ?? ''}', Offset(6, y - 8), cor, tam: 10, w: FontWeight.w800);
    }
    // painel do oscilador no pé do gráfico
    final pn = d['painel'] as Map?;
    if (pn != null) {
      final r = Rect.fromLTWH(0, _mTop + _mH * 0.70, pw, _mH * 0.30);
      c.drawRect(r, Paint()..color = const Color(0xE6120C2C));
      c.drawLine(r.topLeft, r.topRight, Paint()..color = const Color(0x55B388FF));
      final pl = [for (final l in (pn['linhas'] as List? ?? const [])) if (l is Map) l];
      final barras = [for (final b in (pn['barras'] as List? ?? const [])) if (b is List && b.length >= 2 && b[0] is num && b[1] is num) b];
      var lo = (pn['min'] as num?)?.toDouble() ?? double.infinity, hi = (pn['max'] as num?)?.toDouble() ?? -double.infinity;
      final fixoLo = pn['min'] != null, fixoHi = pn['max'] != null;
      void inclui(double v) {
        if (!fixoLo) lo = min(lo, v);
        if (!fixoHi) hi = max(hi, v);
      }

      for (final l in pl) {
        for (final (i, v) in pts(l)) {
          if (i >= i0 && i <= i1) inclui(v);
        }
      }
      for (final b in barras) {
        final i = ci + (b[0] as num).toInt();
        if (i >= i0 && i <= i1) inclui((b[1] as num).toDouble());
      }
      for (final n in (pn['niveis'] as List? ?? const [])) {
        if (n is num) inclui(n.toDouble());
      }
      if (!lo.isFinite || !hi.isFinite || hi <= lo) {
        lo = lo.isFinite ? lo : 0;
        hi = lo + 1;
      }
      final pad = (hi - lo) * 0.08;
      final a = r.top + 16, h = r.height - 20, l0 = lo - (fixoLo ? 0 : pad), h0 = hi + (fixoHi ? 0 : pad);
      double y(double v) => a + (h0 - v) / (h0 - l0) * h;
      c.save();
      c.clipRect(r);
      final bw = max(1.0, min(cw * 0.7, 14.0));
      for (final b in barras) {
        final i = ci + (b[0] as num).toInt();
        if (i < i0 || i > i1) continue;
        final v = (b[1] as num).toDouble();
        final cor = (b.length > 2 && b[2] == true ? _verde : _verm).withValues(alpha: i == ci ? 0.95 : 0.5);
        c.drawRect(Rect.fromLTRB(_x(i) - bw / 2, y(v), _x(i) + bw / 2, y(l0)), Paint()..color = cor);
      }
      for (final n in (pn['niveis'] as List? ?? const [])) {
        if (n is! num) continue;
        _tracejada(c, y(n.toDouble()), pw, Paint()
          ..color = const Color(0x88FFFFFF)
          ..strokeWidth = 1);
        texto(n % 1 == 0 ? '${n.toInt()}' : '$n', Offset(pw - 4, y(n.toDouble()) - 7), const Color(0xAAFFFFFF), tam: 9, dir: true);
      }
      for (final l in pl) {
        c.drawPath(caminho(pts(l), y), traco(_corHex(l['cor'], _ouro), 2));
      }
      if (ci >= i0 && ci <= i1) {
        c.drawLine(Offset(_x(ci), r.top), Offset(_x(ci), r.bottom), Paint()
          ..color = const Color(0x66FFD76A)
          ..strokeWidth = 1);
      }
      c.restore();
      var x = 6.0;
      for (final l in pl) {
        final cor = _corHex(l['cor'], _ouro), nome = '${l['nome'] ?? ''}';
        texto(nome, Offset(x, r.top + 9), cor, tam: 10, w: FontWeight.w800);
        x += nome.length * 6.5 + 12;
      }
    }
    // nome do indicador no alto do gráfico
    final titulo = '${d['titulo'] ?? ''}';
    if (titulo.isNotEmpty) {
      final tp = TextPainter(
          text: TextSpan(text: '📈 $titulo', style: TextStyle(color: const Color(0xFF1A1036), fontSize: 11, fontWeight: FontWeight.w900, fontFamily: fonte, fontFamilyFallback: fonteReserva)),
          textDirection: TextDirection.ltr)
        ..layout();
      final x0 = pw - tp.width - 20; // canto de cima à direita: à esquerda fica o botão de indicadores
      final rr = RRect.fromRectAndRadius(Rect.fromLTWH(x0, _mTop + 4, tp.width + 14, tp.height + 6), const Radius.circular(10));
      c.drawRRect(rr, Paint()..color = _ouro);
      tp.paint(c, Offset(x0 + 7, _mTop + 7));
    }
  }

  double yDe(double p, Size s) {
    _layout(s);
    return _y(p);
  }

  double precoEmLimitado(double y, Size s) {
    _layout(s);
    return precoEm(y.clamp(_mTop, _mTop + _mH), s)!;
  }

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
      tp.text = TextSpan(text: t, style: TextStyle(color: cor, fontSize: tam, fontWeight: w, fontFamily: fonte, fontFamilyFallback: fonteReserva));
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
        c.drawRect(Rect.fromLTWH(_x(i) - bw / 2, _mTop + _mH - h, bw, h), Paint()..color = (velas[i].alta ? _vAlta : _vBaixa).withValues(alpha: 0.3));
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
    // padrão do setup em curso: faixa dourada atrás dos candles que formaram o sinal
    final ev = (setup?['evento'] as Map?);
    final pc = ((ev?['padrao'] as Map?)?['candles'] as List?)?.whereType<num>().map((e) => e.toInt()).where((i) => i >= 0 && i < velas.length).toList();
    if (pc != null && pc.isNotEmpty) {
      final a0 = pc.reduce(min), a1 = pc.reduce(max);
      var lo = double.infinity, hi = -double.infinity;
      for (var i = a0; i <= a1; i++) {
        lo = min(lo, velas[i].l);
        hi = max(hi, velas[i].h);
      }
      final r = Rect.fromLTRB(_x(a0) - cw * 0.6, _y(hi) - 6, _x(a1) + cw * 0.6, _y(lo) + 6);
      c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(6)), Paint()..color = const Color(0x33FFD76A));
      c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(6)), Paint()
        ..color = const Color(0xE6FFD76A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6);
    }
    // candles
    for (var i = i0; i <= i1; i++) {
      final v = velas[i];
      final cor = v.alta ? _vAlta : _vBaixa;
      final x = _x(i);
      c.drawLine(Offset(x, _y(v.h)), Offset(x, _y(v.l)), Paint()..color = cor);
      final y1 = _y(max(v.o, v.c)), y2 = _y(min(v.o, v.c));
      c.drawRect(Rect.fromLTWH(x - bw / 2, y1, bw, max(1, y2 - y1)), Paint()..color = cor);
    }
    if (ind.contains('mm20')) serie(calc.mm20, _ouro);
    if (ind.contains('mme9')) serie(calc.mme9, const Color(0xFF4DD0E1));
    // carta de indicador em curso: as linhas dele (vêm do servidor, calculadas até o candle do sinal)
    final indic = ev?['indicador'] as Map?;
    final ci0 = (ev?['candle'] as num?)?.toInt();
    if (indic != null && ci0 != null) _desenharIndicador(c, indic, ci0, i0, i1, pw, texto);
    // sinais de setup já ativados: triângulo no candle (cheio = meu, vazado = do adversário)
    for (final mk in (setup?['marcas'] as List? ?? const [])) {
      final ci = ((mk as Map)['candle'] as num?)?.toInt();
      final pr = (mk['preco'] as num?)?.toDouble();
      if (ci == null || pr == null || ci < i0 || ci > i1) continue;
      final alta = mk['direcao'] == 'alta';
      final x = _x(ci), y = alta ? _y(velas[ci].l) + 10 : _y(velas[ci].h) - 10;
      final tri = Path()
        ..moveTo(x, alta ? y - 6 : y + 6)
        ..lineTo(x - 6, alta ? y + 5 : y - 5)
        ..lineTo(x + 6, alta ? y + 5 : y - 5)
        ..close();
      c.drawPath(tri, Paint()
        ..color = alta ? _verde : _verm
        ..style = mk['meu'] == true ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = 1.5);
      if (mk['combo'] == true) texto('★', Offset(x - 5, alta ? y + 16 : y - 16), _ouro, tam: 12, w: FontWeight.w900); // sinal de COMBO
    }
    // operações: minhas (azul) e dos adversários (dourado) — seta na entrada, bolinha na saída
    void seta(int? i, double? pr, bool alta, Color cor) {
      if (i == null || pr == null || i < i0 - 1 || i > i1 + 1) return;
      final x = _x(i), y = _y(pr);
      final t = Path()
        ..moveTo(x, alta ? y + 2 : y - 2)
        ..lineTo(x - 6, alta ? y + 11 : y - 11)
        ..lineTo(x + 6, alta ? y + 11 : y - 11)
        ..close();
      c.drawPath(t, Paint()..color = cor);
    }

    void bola(int? i, double? pr, Color cor) {
      if (i == null || pr == null || i < i0 - 1 || i > i1 + 1) return;
      c.drawCircle(Offset(_x(i), _y(pr)), 4.5, Paint()..color = cor);
      c.drawCircle(Offset(_x(i), _y(pr)), 4.5, Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4);
    }

    int? ii(Object? v) => (v as num?)?.toInt();
    double? dd(Object? v) => (v as num?)?.toDouble();
    for (final o in (mesa['operacoes'] as List? ?? const [])) {
      final q = o as Map;
      seta(ii(q['indice_entrada']), dd(q['preco_entrada']), q['direcao'] == 'alta', _azul);
      final pct = dd(q['pct']) ?? dd(q['val']) ?? 0;
      bola(ii(q['indice_saida']), dd(q['preco_saida']), pct > 0 ? _verde : (pct < 0 ? _verm : _ouro));
    }
    final pos = mesa['posicao'] as Map?;
    if (pos != null) seta(ii(pos['indice_entrada']), dd(pos['preco_entrada']), pos['direcao'] == 'alta', _azul);
    for (final adv in adversarios) {
      for (final o in ((adv as Map)['ops'] as List? ?? const [])) {
        final q = o as Map;
        seta(ii(q['indice_entrada']), dd(q['preco_entrada']), q['direcao'] == 'alta', _ouro);
        if (q['aberta'] != true) bola(ii(q['indice_saida']), dd(q['preco_saida']), _ouro);
      }
    }
    c.restore();
    // stop e alvo propostos pelo setup (só o dono vê), tracejados até ele decidir
    final eS = (ev?['stop'] as num?)?.toDouble(), eA = (ev?['alvo'] as num?)?.toDouble();
    if (eS != null) _tracejada(c, _y(eS), pw, Paint()..color = _verm..strokeWidth = 1.4);
    if (eA != null) _tracejada(c, _y(eA), pw, Paint()..color = _verde..strokeWidth = 1.4);

    // preço atual
    final px = (mesa['preco_atual'] as num?)?.toDouble() ?? velas.last.c;
    _tracejada(c, _y(px), pw, Paint()..color = Colors.white38);
    _etiqueta(c, tp, pw, _y(px), preco(px), const Color(0xFF3A3F6E), fixa: true);

    // ordem de entrada pendente: linha azul tracejada
    for (final o in (mesa['ordens'] as List? ?? const [])) {
      if ((o as Map)['id'] != 'entrada') continue;
      final y = _y((o['preco'] as num).toDouble());
      _tracejada(c, y, pw, Paint()
        ..color = _azul
        ..strokeWidth = 1.6);
      _etiqueta(c, tp, pw, y, preco((o['preco'] as num).toDouble()), _azul);
      texto('⏳ ${o['direcao'] == 'alta' ? 'compra' : 'venda'} ${o['tipo'] == 'limite' ? 'limite' : 'stop'}', Offset(6, y - 9), _azul, tam: 11, w: FontWeight.w900);
    }
    // posição: entrada, stop e alvo (com o valor em T$ que cada uma dá)
    final p = mesa['posicao'] as Map?;
    if (p != null) {
      final ent = (p['preco_entrada'] as num).toDouble();
      final q = (p['q'] as num).toDouble();
      final sinal = p['direcao'] == 'alta' ? 1 : -1;
      void linha(double pr, Color cor, String rot, {double opacidade = 1}) {
        final y = _y(pr);
        c.drawLine(Offset(0, y), Offset(pw, y), Paint()
          ..color = cor.withValues(alpha: opacidade)
          ..strokeWidth = 1.6);
        _etiqueta(c, tp, pw, y, preco(pr), cor);
        texto(rot, Offset(6, y - 9), cor, tam: 11, w: FontWeight.w900);
      }

      // entrada: diz se está comprado ou vendido e muda de cor com o resultado da operação (verde no lucro, vermelho no prejuízo);
      // a linha fica mais apagada para não competir com o preço, o stop e o alvo
      final pxAgora = (mesa['preco_atual'] as num?)?.toDouble() ?? (velas.isEmpty ? ent : velas.last.c);
      final res = (pxAgora - ent) * sinal;
      linha(ent, corDaEntrada(res), p['direcao'] == 'alta' ? '▲ Comprado' : '▼ Vendido', opacidade: 0.45);
      for (final (k, cor) in [('stop', _verm), ('alvo', _verde)]) {
        final v = (p[k] as num?)?.toDouble();
        if (v != null) linha(v, cor, moeda((v - ent) * q * sinal, sinal: true));
      }
    }

    _soltarEtiquetas(c, tp, pw);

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
      tp.text = TextSpan(text: velas[i].t, style: TextStyle(color: const Color(0xFF9E96CE), fontSize: 9, fontFamily: fonte, fontFamilyFallback: fonteReserva));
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


  void _tracejada(Canvas c, double y, double w, Paint p) {
    for (var x = 0.0; x < w; x += 9) {
      c.drawLine(Offset(x, y), Offset(min(w, x + 5), y), p);
    }
  }

  void _etiqueta(Canvas c, TextPainter tp, double pw, double y, String t, Color cor, {bool fixa = false}) => _etqs.add((y: y, t: t, cor: cor, fixa: fixa));

  void _soltarEtiquetas(Canvas c, TextPainter tp, double pw) {
    if (_etqs.isEmpty) return;
    final ys = afastarEtiquetas([for (final e in _etqs) e.y], _etqs.indexWhere((e) => e.fixa));
    for (var i = 0; i < _etqs.length; i++) {
      final e = _etqs[i], y = ys[i];
      if ((y - e.y).abs() > 1) c.drawLine(Offset(pw - 4, e.y), Offset(pw + 1, y), Paint()..color = e.cor..strokeWidth = 1.2);
      tp.text = TextSpan(text: e.t, style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800, fontFamily: fonte, fontFamilyFallback: fonteReserva));
      tp.layout();
      final r = RRect.fromRectAndRadius(Rect.fromLTWH(pw + 1, y - 8, eixo - 2, 16), const Radius.circular(4));
      c.drawRRect(r, Paint()..color = e.cor);
      tp.paint(c, Offset(pw + 4, y - tp.height / 2));
    }
    _etqs.clear();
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

/// Faixas de ajuda ao marcar stop/alvo: o lado onde a linha pode ficar (verde, "STOP aqui") e o outro (vermelho, bloqueado).
class _Zonas extends CustomPainter {
  _Zonas({required this.y, required this.certoEmBaixo, required this.direita, required this.nome});
  final double y, direita;
  final bool certoEmBaixo;
  final String nome;

  @override
  void paint(Canvas c, Size s) {
    final w = s.width - direita;
    final yy = y.clamp(0.0, s.height);
    final cima = Rect.fromLTWH(0, 0, w, yy), baixo = Rect.fromLTWH(0, yy, w, s.height - yy);
    final certo = certoEmBaixo ? baixo : cima, errado = certoEmBaixo ? cima : baixo;
    c.drawRect(certo, Paint()..color = const Color(0x1F2BE38B));
    c.drawRect(errado, Paint()..color = const Color(0x1AFF3B6B));
    c.drawLine(Offset(0, yy), Offset(w, yy), Paint()
      ..color = Colors.white54
      ..strokeWidth = 1);
    void rotulo(String t, Rect r, Color cor) {
      if (r.height < 26) return;
      final tp = TextPainter(text: TextSpan(text: t, style: TextStyle(color: cor, fontWeight: FontWeight.w900, fontSize: 13)), textDirection: TextDirection.ltr)..layout();
      tp.paint(c, Offset(r.center.dx - tp.width / 2, r.center.dy - tp.height / 2));
    }
    rotulo('✓ $nome aqui', certo, const Color(0xCC2BE38B));
    rotulo('✕ não pode', errado, const Color(0x99FF6B8B));
  }

  @override
  bool shouldRepaint(_Zonas o) => o.y != y || o.certoEmBaixo != certoEmBaixo || o.nome != nome;
}
