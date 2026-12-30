import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart' hide Text, TextPainter;

import '../idioma/pecas.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../avisos_batalha.dart';
import '../personagem/aro_vip.dart';
import 'boleta_dobravel.dart';
import 'pulso_avatar.dart';
import '../perfil.dart' show imagemAvatar;
import '../recordes.dart';
import '../treino/alvos.dart';

import '../grafico/modelo.dart';
import '../som.dart';
import 'indicadores.dart';
import 'golpe_arte.dart' show golpeDe;
import 'golpe_especial.dart';
import 'janela_setup.dart';
import '../visual_batalha.dart';
import '../toque.dart';

/// Mesa do Trade Game feita em Flutter (sem página web). Fala o MESMO protocolo da mesa web:
/// recebe os dados da partida em [desenhar] e devolve as jogadas em [aoEvento] ({seq, evento, dados}).
/// Assim a tela da partida (partida.dart) troca uma pela outra sem mudar nada no servidor.
class MesaNativa {
  MesaNativa({required this.aoEvento, required this.aoPronto, this.guerra}) {
    scheduleMicrotask(aoPronto);
  }

  final void Function(Map<String, dynamic> valor) aoEvento;
  final void Function() aoPronto;

  /// A mesma mesa na Guerra de Clãs: o topo é o da guerra e há uma faixa com o ativo e os tempos do gráfico. Nulo: batalha.
  final ({Widget Function(double largura) topo, Widget Function() faixa})? guerra;
  final dados = ValueNotifier<Map<String, dynamic>?>(null);

  void desenhar(Map<String, dynamic> args) => dados.value = Map<String, dynamic>.from(args);
  Widget widget() => MesaNativaView(host: this);

  /// O que abre NO LUGAR da boleta, do mesmo tamanho dela (a lista de emotes). Nulo: a boleta aparece.
  final sobreBoleta = ValueNotifier<Widget?>(null);
  void toques(bool ligados) {}
  void fechar() {}
}

const _fundo = Color(0xFF0B153F);

/// O azul do alto da batalha: sobe também por trás do relógio e da bateria do celular.
const corTopo = Color(0xFF1F3C82);
const _verde = Color(0xFF45C07C);
const _verm = Color(0xFFEF5350);
// cores do gráfico: as da Loja (cor dos candles) quando equipadas, senão as padrão
Color get _vAlta => visualBatalha.value.alta ?? _verde;
Color get _vBaixa => visualBatalha.value.baixa ?? _verm;
const _azul = Color(0xFF4B8BFF);
const _ouro = Color(0xFFF7B334);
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

String preco(double v, [int casas = 2]) => v.toStringAsFixed(casas).replaceAll('.', ',');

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


/// Onde fica o avatar de cada um no topo da mesa de largura [w]: o centro do rosto e o ponto mais baixo do aro (de onde sai o balão do emote).
({double x, double base}) avatarNaMesa(double w, {required bool meu}) {
  final u = (w / 412).clamp(.7, 1.35);
  return (x: meu ? 43 * u : w - 43 * u, base: 80 * u);
}

/// A % do placar: +0,26% · −1,53% (até 10%, duas casas; acima, uma).
String fmtPlacar(double v) => '${v > 0 ? '+' : (v < 0 ? '−' : '')}${v.abs().toStringAsFixed(v.abs() < 10 ? 2 : 1).replaceAll('.', ',')}%';

/// O confronto da partida online (nome e foto dos dois), guardado pelo portal: o topo da mesa mostra os avatares.
Map<String, dynamic>? confrontoPartida;

/// Som de fechar a operação (qualquer saída): positivo no ganho, negativo na perda.
String somDoFechamento(double v) => v > 0 ? 'saida_ganho' : 'saida_perda';

/// Quantidade: até 6 casas (cripto anda em frações pequenas), sem zeros sobrando; ações inteiras ficam "5".
String fmtQtd(double q) {
  final t = q.toStringAsFixed(6).replaceFirst(RegExp(r'\.?0+$'), '');
  final p = t.split('.');
  final i = p[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
  return p.length > 1 ? '$i,${p[1]}' : i;
}

/// O que a linha de entrada diz no gráfico: "▲ Comprado 21".
String rotuloDaEntrada(Map p) => '${p['direcao'] == 'alta' ? '▲ Comprado' : '▼ Vendido'}${p['q'] is num ? ' ${fmtQtd((p['q'] as num).toDouble())}' : ''}';

/// Cor da linha de entrada conforme o resultado da operação aberta: lucro verde, prejuízo vermelho, zerado azul.
Color corDaEntrada(double resultado) => resultado > 0 ? _verde : (resultado < 0 ? _verm : _azul);

/// As cores da boleta: a azul da batalha e a de pedra e ouro da guerra.
typedef _Cores = ({Color fundo, Color borda, Color campo, Color risco, Color maximo, Color aceso});
const _Cores _coresBatalha = (fundo: Color(0xFF193876), borda: Color(0xFF34579B), campo: Color(0xFF112D6C), risco: Color(0xFF34579B), maximo: Color(0xFF214A8B), aceso: Color(0xFFF5BF46));
const _Cores _coresGuerra = (fundo: Color(0xFF2C2A3A), borda: Color(0xFFC79A45), campo: Color(0xFF1B1A26), risco: Color(0xFF5A4C3C), maximo: Color(0xFF463C38), aceso: Color(0xFFF0B84A));

const _corBotao = {'btn_verde': _verde, 'btn_verm': _verm, 'btn_cinza': Color(0xFF41639F)};

/// O fundo de quem não equipou nenhum: azul-noite liso.
const _fundoBatalha = BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0A1A45), Color(0xFF0F2660), Color(0xFF0A1A45)]));

const _fundoGuerra = BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF211F2D), Color(0xFF14131D)]));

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
  (TipoAviso, String)? aviso;

  /// "+T\$ 9,66" subindo no meio do gráfico quando uma operação fecha no lucro (o número muda de chave a cada saída).
  (String, int)? lucroFlutua;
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


  /// SETUP ATIVADO ou COMBO! batendo na tela, com o nome do setup e o bônus dele na plaquinha (só visual).
  (AvisoGrande, String)? setupPop;
  int _setupPopId = 0;

  /// O golpe especial do adversário: a ativação dele (só com a partida pausada) e, por um instante, o que ele decidiu.
  Map<String, dynamic>? golpe;
  bool? _golpeFim;
  Timer? _golpeT;
  Timer? _setupPopT;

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
    _proxT?.cancel();
    _tique?.cancel();
    _setupPopT?.cancel();
    _golpeT?.cancel();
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
    // valor inicial da ordem: 10% do capital (treino: 50%), nunca menos que o preço de 1 ação
    final m = (d['mesa'] as Map?)?.cast<String, dynamic>();
    final partida = '${d['partida'] ?? tok}'; // na guerra o token muda com o tempo do gráfico, mas o valor digitado fica
    if (m != null && _valorTok != partida) {
      _valorTok = partida;
      final cap = (m['capital'] as num?)?.toDouble() ?? 10000;
      final um = _custoPasso(m);
      _poeValor(min(cap, max((cap * (d['treino'] == true ? 0.5 : 0.10)).roundToDouble(), um.ceilToDouble())));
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
      if (_avisosVistos.add(id)) _avisa('${av['texto']}', TipoAviso.raio);
    }
    final ev = evSetup;
    if (ev != null && ev['voce_e_dono'] != true && d['pausada'] == true) {
      _golpeT?.cancel();
      golpe = ev;
      _golpeFim = null;
    } else if (golpe != null && _golpeFim == null) {
      final m = (st?['marcas'] as List? ?? const []).whereType<Map>().where((x) => '${x['id']}' == '${golpe!['sinal']}').firstOrNull;
      _golpeFim = m?['estado'] == 'aceito';
      _golpeT = Timer(duracaoFimGolpe, () {
        if (mounted) setState(() => golpe = null);
      });
    }
    if (ev != null) {
      if (_tique == null) {
        final combo = ev['combo'] is List && (ev['combo'] as List).isNotEmpty;
        if (golpe == null) Som.tocar(combo ? 'recorde' : 'ativar'); // setup acabou de ativar (COMBO tem som de festa); o golpe do adversário tem o som dele
        final nome = '${(ev['setup'] as Map?)?['nome'] ?? ''}';
        final nv = (ev['nivel'] as num?)?.toInt();
        if (nome.isNotEmpty && nv != null && golpe == null) {
          final outros = [for (final c in (ev['combo'] as List? ?? const [])) if (c is Map) '${c['nome'] ?? c['id']}'];
          setupPop = combo
              ? (AvisoGrande.combo, [nome, ...outros].join(' + '))
              : (AvisoGrande.setup, '${ev['voce_e_dono'] == true ? '' : 'Adversário: '}$nome  +${_bonusSetup(ev).round()}%');
          _setupPopId++;
          _setupPopT?.cancel();
          _setupPopT = Timer(const Duration(milliseconds: 2150), () {
            if (mounted) setState(() => setupPop = null);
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

  void _avisaSaida(Map<String, dynamic>? m) {
    // ordem de entrada pendente (limite / stop de entrada) que sumiu e virou posição: foi executada
    final pend = m == null ? <String>{} : {for (final o in _pendentes(m)) '${o['id']}'};
    if (m != null && m['posicao'] != null && _pendAntes.difference(pend).isNotEmpty) {
      _avisa('Ordem de entrada executada', TipoAviso.raio);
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
        if (_seguidos >= 2 && widget.host.guerra == null) {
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
            _avisa(sq.$1, _seguidos >= 5 ? TipoAviso.coroa : TipoAviso.fogo);
            Som.tocar(sq.$2);
            HapticFeedback.mediumImpact();
          });
        }
        if (v != 0) setState(() => lucroFlutua = (moeda(v, sinal: true), n));   // lucro sobe em verde, prejuízo sobe em vermelho, com o mesmo efeito
        switch (som) {
          case 'ordem_alvo':
            _avisa('Alvo executado: ${moeda(v, sinal: true)}', TipoAviso.alvo);
            HapticFeedback.lightImpact();
          case 'ordem_stop_lucro':
            _avisa('Stop protegeu o lucro: ${moeda(v, sinal: true)}', TipoAviso.escudo);
            HapticFeedback.lightImpact();
          case 'ordem_stop':
            _avisa('Stop executado: ${moeda(v, sinal: true)}\nPerda controlada', TipoAviso.pare);
            HapticFeedback.heavyImpact();
          case 'ordem_limite':
            _avisa('Limite de perda atingido: ${moeda(v, sinal: true)}', TipoAviso.sirene);
            HapticFeedback.heavyImpact();
          case 'op_lucro':
            _avisa('Saída no lucro: ${moeda(v, sinal: true)}', TipoAviso.sobe);
            HapticFeedback.lightImpact();
          default:
            _avisa('Saída no prejuízo: ${moeda(v, sinal: true)}', TipoAviso.desce);
            HapticFeedback.selectionClick();
        }
      }
    }
    _nSaidas = n;
  }

  void _avisa(String t, [TipoAviso tipo = TipoAviso.aviso]) {
    _avisoT?.cancel();
    setState(() => aviso = (tipo, semEmoji(t)));
    _avisoT = Timer(const Duration(milliseconds: 2400), () {
      if (mounted) setState(() => aviso = null);
    });
  }

  String? _ladoPend; // o botão que mandou a última ordem a mercado: mostra que ela está indo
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
    _envia('acao', {'aid': aid, ...d, if (widget.host.guerra == null) 'ind': [...ind]}); // o Mentor só cobra a leitura de indicador que estava ligado
    _pendSeq = seq;
    _pendAte = DateTime.now().add(const Duration(seconds: 5));
    _ladoPend = null;
    Som.tocar('toque');
    HapticFeedback.selectionClick();
    setState(() {});
    return true;
  }

  // ---------------------------------------------------------------- quantidade
  double _passo(Map<String, dynamic>? m) => (m?['passo'] as num?)?.toDouble() ?? 1;
  int _casas(Map<String, dynamic>? m) => (m?['casas'] as num?)?.toInt() ?? 2;
  double _meioPasso(Map<String, dynamic>? m) => .5 / pow(10, _casas(m));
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
    if (!_acao({'tipo': 'mercado', 'direcao': dir, 'q': q, if (widget.host.guerra != null) 'valor': _valorNum})) return _avisa('Aguarde a ordem anterior');
    _ladoPend = dir;
  }

  void _maximo() {
    final m = mesa;
    if (m == null) return;
    final poder = (m['poder'] as num?)?.toDouble() ?? 0;
    if (poder <= 0) return _avisa('Sem capital livre para comprar');
    setState(() => _poeValor(poder));
  }

  /// No treino, a linha que o Mentor pediu agora: 'stop' ou 'alvo'.
  String? get _pedida => a?['linha_pedida'] as String?;

  /// Qual linha o dedo está criando/movendo. Saindo da entrada: do lado do lucro é alvo, do lado da perda é stop
  /// (comparado ao preço atual, a mesma regra que a mesa confere). Parado em cima da entrada: nenhuma ainda.
  String? _kArrasto(Map<String, dynamic>? m) {
    if (_arrasto != 'entrada') return _arrasto;
    if (_pedida != null) return _pedida;
    final p = m?['posicao'] as Map?, pr = _arrastoPreco;
    if (p == null || pr == null) return null;
    final ent = (p['preco_entrada'] as num).toDouble();
    if ((pr - ent).abs() < _meioPasso(m)) return null;
    final atual = _precoAtual(m);
    final compra = p['direcao'] == 'alta';
    return (compra ? pr > atual : pr < atual) ? 'alvo' : 'stop';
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
    final r = double.parse(pr.toStringAsFixed(_casas(mesa)));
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
    return DecoratedBox(
      decoration: widget.host.guerra != null ? _fundoGuerra : visualBatalha.value.fundo ?? _fundoBatalha,
      child: Stack(children: [
        Column(children: [
          if (widget.host.guerra case final g?) ...[
            LayoutBuilder(builder: (_, z) => g.topo(z.maxWidth)),
            g.faixa(),
          ] else ...[
            _topo(d, m),
            _placar(d),
          ],
          Expanded(child: _alvo('esc_grafico', _grafico(d, m))),
          // setup ativado: a janela entra debaixo do gráfico, que encolhe e continua à vista. A do dono toma o lugar da boleta.
          if (ev != null && golpe == null) TweenAnimationBuilder<double>(key: ValueKey('jan_${ev['sinal']}'), tween: Tween(begin: 0, end: 1), duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic, builder: (_, t, c) => ClipRect(child: Align(alignment: Alignment.topCenter, heightFactor: t, child: c)), child: _alvo('esc_setup', _janelaSetup(ev))),
          if (ev == null || ev['voce_e_dono'] != true)
            ValueListenableBuilder<Widget?>(
              valueListenable: widget.host.sobreBoleta,
              child: _boleta(d, m),
              builder: (_, painel, boleta) => Stack(children: [boleta!, if (painel != null) Positioned.fill(child: painel)]),
            ),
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
        if (setupPop != null)
          Positioned(
            left: 10,
            right: 10,
            top: 118,
            child: IgnorePointer(
              child: Center(
                child: FaixaQueBate(key: ValueKey('setupPop$_setupPopId'), child: FaixaGrande(setupPop!.$1, key: const Key('setup_pop'), texto: setupPop!.$2)),
              ),
            ),
          ),
        if (golpe != null) Positioned.fill(child: _golpe(golpe!)),
      ]),
    );
  }

  Widget _golpe(Map<String, dynamic> ev) {
    final adv = ((confrontoPartida?['adversarios'] as List?) ?? const []).whereType<Map>().firstOrNull;
    final outros = [for (final c in (ev['combo'] as List? ?? const [])) if (c is Map) '${c['nome'] ?? c['id']}'];
    return GolpeEspecial(
      key: ValueKey('golpe_${ev['sinal']}'),
      nome: ['${(ev['setup'] as Map?)?['nome'] ?? 'Setup'}', ...outros].join(' + '),
      combo: outros.isNotEmpty,
      compra: ev['direcao'] == 'alta',
      nivel: ((ev['nivel'] as num?) ?? 1).toInt(),
      bonus: _bonusSetup(ev),
      avatar: adv?['avatar_img'],
      golpe: golpeDe(adv?['golpe']),
      jogador: '${adv?['nome'] ?? ev['dono'] ?? 'Adversário'}',
      decorridoMs: ((ev['decorrido_ms'] as num?) ?? 0).toInt(),
      restanteMs: ((ev['restante_ms'] as num?) ?? 0).toInt(),
      fim: _golpeFim,
    );
  }

  /// Topo da partida, uma peça só: você (avatar) à esquerda, o tempo no centro e o adversário (avatar) à direita. O ativo fica oculto (não aparece).
  Widget _topo(Map<String, dynamic> d, Map<String, dynamic> m) {
    final js = (((d['placar'] as Map?)?['jogadores'] as List?) ?? const []).whereType<Map>().toList();
    final eu = js.where((j) => j['voce'] == true).firstOrNull;
    final adv = js.where((j) => j['voce'] != true).firstOrNull;
    final c = confrontoPartida;
    final cVoce = (c?['voce'] as Map?) ?? const {};
    final cAdvs = ((c?['adversarios'] as List?) ?? const []).whereType<Map>().toList();
    final cAdv = cAdvs.where((x) => adv != null && '${x['nome']}' == '${adv['rotulo']}').firstOrNull ?? cAdvs.firstOrNull;
    // o resultado da posição aberta do adversário que está no topo (o servidor só manda enquanto ela existe)
    final mAdv = adv == null ? null : ((d['adversarios'] as List?) ?? const []).whereType<Map>().where((x) => x['rotulo'] == adv['rotulo']).firstOrNull;
    final opAdv = ((mAdv?['ops'] as List?) ?? const []).whereType<Map>().where((o) => o['aberta'] == true).firstOrNull;
    final abertoAdv = opAdv == null ? null : (mAdv?['aberto_val'] as num?)?.toDouble();
    final multi = d['multi'] == true;
    final acum = (m['total_val'] as num?)?.toDouble() ?? 0;
    final extra = _linhaPosicao(m);
    // na batalha quem decide é a %, então é ela que aparece; no treino, o T$
    String pct(Map j) => j['pct'] is num ? fmtPlacar((j['pct'] as num).toDouble()) : '${j['txt'] ?? ''}';
    final naFrente = eu == null || adv == null || eu['pct'] is! num || adv['pct'] is! num ? 0 : (eu['pct'] as num).compareTo(adv['pct'] as num);
    return LayoutBuilder(builder: (ctx, cs) {
      final u = (cs.maxWidth / 412).clamp(.7, 1.35);
      Widget rosto(Object? img, double? aberto, Color aro) => SizedBox.square(
            dimension: 74 * u,
            child: PulsoAvatar(
              resultado: aberto,
              child: AroVip(
                de: img,
                rosto: .84,
                furo: .97,
                // só um fio de cor, para dizer de quem é o lado; quem tem o Premium mostra a borda dele
                child: temVip(img)
                    ? ClipOval(child: imagemAvatar(img))
                    : DecoratedBox(position: DecorationPosition.foreground, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: aro, width: 1.5)), child: ClipOval(child: imagemAvatar(img))),
              ),
            ),
          );
      Widget linha(String t, double alt, TextStyle e, {Key? key}) => SizedBox(height: alt * u, child: FittedBox(fit: BoxFit.scaleDown, child: Text(t, key: key, maxLines: 1, style: e.copyWith(fontSize: e.fontSize! * u, fontFeatures: const [FontFeature.tabularFigures()]))));
      // um quadro por jogador: o rosto na altura toda e, ao lado, o nome, o resultado da partida e a operação aberta
      Widget quadro(bool meu, Object? img, String nome, String total, Color corTotal, double? aberto, (String, Color)? op) {
        final aro = meu ? const Color(0xFF3FA2FF) : const Color(0xFFFF5A63), frente = meu ? naFrente > 0 : naFrente < 0;
        final rostoW = rosto(img, aberto, aro);
        final textos = Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            linha(nome, 16, const TextStyle(color: Color(0xFFD5DEF2), fontWeight: FontWeight.w700, fontSize: 12.5)),
            linha(total, 25, TextStyle(color: corTotal, fontWeight: FontWeight.w900, fontSize: 20)),
            SizedBox(height: 2 * u),
            Container(
              height: 31 * u,
              padding: EdgeInsets.symmetric(horizontal: 3 * u),
              decoration: BoxDecoration(color: op == null ? const Color(0x14FFFFFF) : op.$2.withValues(alpha: .16), borderRadius: BorderRadius.circular(8 * u)),
              child: op == null
                  ? Center(child: linha('Sem operação', 14, const TextStyle(color: Colors.white54, fontWeight: FontWeight.w700, fontSize: 10)))
                  : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      linha('Em aberto', 11, const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 9)),
                      linha(op.$1, 17, TextStyle(color: op.$2, fontWeight: FontWeight.w900, fontSize: 13), key: Key(meu ? 'mesa_posicao_topo' : 'mesa_posicao_adv')),
                    ]),
            ),
          ]),
        );
        final vao = SizedBox(width: 5 * u);
        return Container(
          key: Key(meu ? 'mesa_topo_voce' : 'mesa_topo_adv'),
          height: 88 * u,
          padding: EdgeInsets.all(5 * u),
          decoration: BoxDecoration(
            color: const Color(0x8C0C1C4C),
            borderRadius: BorderRadius.circular(14 * u),
            border: Border.all(color: frente ? const Color(0xFFF5BF46) : const Color(0x3DFFFFFF), width: frente ? 1.4 : 1), // o fio dourado diz quem está na frente
          ),
          child: Row(children: meu ? [rostoW, vao, textos] : [textos, vao, rostoW]),
        );
      }

      final vao = SizedBox(width: 5 * u);
      return Container(
        key: const Key('mesa_topo'),
        padding: EdgeInsets.all(5 * u),
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [corTopo, Color(0xFF13265F)]),
          border: Border(bottom: BorderSide(color: Color(0xFFC69C52), width: 1.2)),
        ),
        child: Row(children: [
          Expanded(
            child: _alvo('esc_saldo', quadro(
              true,
              cVoce['avatar_img'],
              '${cVoce['nome'] ?? 'Você'}',
              eu != null && multi ? pct(eu) : moeda(acum, sinal: true),
              eu != null && multi ? _corPlacar('${eu['cor']}') : _corAberto(acum),
              m['posicao'] == null ? null : (m['aberto_val'] as num?)?.toDouble(),
              extra,
            )),
          ),
          vao,
          SizedBox(
            width: 82 * u,
            height: 88 * u,
            child: Column(children: [
              Expanded(child: _alvo('esc_relogio', SizedBox(width: double.infinity, child: _relogio(d)))),
              SizedBox(height: 5 * u),
              SizedBox(width: double.infinity, height: 30 * u, child: _botaoIndicadores(topo: true)),
            ]),
          ),
          vao,
          Expanded(
            child: adv == null
                ? const SizedBox.shrink()
                : quadro(
                    false,
                    cAdv?['avatar_img'],
                    '${cAdv?['nome'] ?? adv['rotulo'] ?? ''}',
                    pct(adv),
                    _corPlacar('${adv['cor']}'),
                    abertoAdv,
                    abertoAdv == null ? null : ('${opAdv?['direcao'] == 'alta' ? '▲' : '▼'} ${moeda(abertoAdv, sinal: true)}', _corAberto(abertoAdv)),
                  ),
          ),
        ]),
      );
    });
  }

  /// A posição aberta em uma linha curta para o topo: "▲ −T$ 1,82" (ou a ordem a caminho / a pendente).
  (String, Color)? _linhaPosicao(Map<String, dynamic> m) {
    final p = m['posicao'] as Map?;
    if (!_livre) return ('⚡ enviando…', _ouro);
    if ((m['fila'] as List?)?.isNotEmpty == true) return ('⏳ no próximo candle', _ouro);
    if (p != null) {
      final aberto = (m['aberto_val'] as num?)?.toDouble() ?? 0;
      return ('${p['direcao'] == 'alta' ? '▲' : '▼'} ${moeda(aberto, sinal: true)}', _corAberto(aberto));
    }
    if (_pendentes(m).isNotEmpty) return ('⏳ ordem programada', _azul);
    if ((m['limite'] as Map?)?['bloqueado'] == true) return ('🛑 sem novas entradas', _verm);
    return null;
  }

  /// Relógio no centro do topo, num quadro escuro de fio dourado. Fica vermelho nos últimos 30 s do replay.
  Widget _relogio(Map<String, dynamic> d) {
    final seg = (d['seg'] as num?)?.toInt() ?? 0;
    final rep = d['modo'] == 'replay';
    final fim = rep && seg <= 30;
    final cor = fim ? _verm : const Color(0xFFFFC329);
    final rot = d['modo'] == 'analise' ? 'LARGADA' : (fim ? 'FINAL' : 'AO VIVO');
    return Container(
      key: const Key('mesa_relogio'),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(color: const Color(0xFF0C1840), borderRadius: BorderRadius.circular(10), border: Border.all(color: cor.withValues(alpha: .75), width: 1.2)),
      child: FittedBox(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(rot, style: TextStyle(color: cor, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 0.3, height: 1.1)),
          Text('${(seg ~/ 60).toString().padLeft(2, '0')}:${(seg % 60).toString().padLeft(2, '0')}',
              style: TextStyle(color: fim ? Colors.white : const Color(0xFFFFE8A2), fontWeight: FontWeight.w900, fontSize: 22, height: 1.0, fontFeatures: const [FontFeature.tabularFigures()])),
        ]),
      ),
    );
  }

  static Color _corAberto(double v) => v > 0 ? _verde : (v < 0 ? _verm : Colors.white70);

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
      color: const Color(0xFF0F1A4D),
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
      final kArr = _kArrasto(m);
      if (kArr != null && _arrastoPreco != null && posA != null) {
        mDes = {...m, 'posicao': {...posA, kArr: _arrastoPreco}};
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
                for (final k in [if (_pedida == null) ...const ['stop', 'alvo']]) {
                  final v = (pos[k] as num?)?.toDouble();
                  if (v == null) continue;
                  final dist = (pintor.yDe(v, tam) - (_dedo0 ?? s.localFocalPoint).dy).abs();
                  if (dist <= 22 && (melhor == null || dist < melhor)) {
                    melhor = dist;
                    _arrasto = k;
                    _arrastoPreco = v;
                  }
                }
                // dedo na linha da ENTRADA: puxar para o lado do lucro cria o alvo, para o lado da perda cria o stop
                final ent = (pos['preco_entrada'] as num?)?.toDouble();
                if (_arrasto == null && ent != null && (pintor.yDe(ent, tam) - (_dedo0 ?? s.localFocalPoint).dy).abs() <= (_pedida == null ? 22 : 44)) {
                  _arrasto = 'entrada';
                  _arrastoPreco = ent;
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
              final k = _kArrasto(m), pr = _arrastoPreco, daEntrada = _arrasto == 'entrada';
              if (_arrasto == null) return;
              if (k == null) {
                setState(() {
                  _arrasto = null;
                  _arrastoPreco = null;
                });
                return;
              }
              final antes = daEntrada ? ((m['posicao'] as Map?)?['preco_entrada'] as num?)?.toDouble() : ((m['posicao'] as Map?)?[k] as num?)?.toDouble();
              setState(() {
                _arrasto = null;
                _arrastoPreco = null;
              });
              if (pr != null && antes != null && (pr - antes).abs() >= _meioPasso(m)) _linha(k, pr);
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
        if ((ferramenta ?? kArr) != null && posA != null && a?['modo'] == 'replay')
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                key: const Key('mesa_zonas'),
                painter: _Zonas(
                  y: pintor.yDe(_precoAtual(m), tam),
                  certoEmBaixo: ((ferramenta ?? kArr) == 'stop') == (posA['direcao'] == 'alta'),
                  direita: _Pintor.eixo,
                  nome: (ferramenta ?? kArr) == 'stop' ? 'STOP' : 'ALVO',
                ),
              ),
            ),
          ),
        if (_pedida != null && _arrasto == null && posA != null)
          Positioned.fill(
            child: IgnorePointer(
              child: MaozinhaLinha(
                key: Key('mesa_maozinha_$_pedida'),
                de: pintor.yDe((posA['preco_entrada'] as num).toDouble(), tam),
                // o alvo precisa passar do preço de agora; o stop fica do outro lado da entrada
                ate: _pedida == 'alvo' ? pintor.yDe(_precoAtual(m), tam) + (posA['direcao'] == 'alta' ? -48 : 48) : pintor.yDe((posA['preco_entrada'] as num).toDouble(), tam) + (posA['direcao'] == 'alta' ? 64 : -64),
                direita: _Pintor.eixo,
                cor: _pedida == 'stop' ? _verm : _verde,
                nome: _pedida == 'stop' ? 'STOP' : 'ALVO',
              ),
            ),
          ),
        if (widget.host.guerra != null) Positioned(left: 6, top: 6, child: _botaoIndicadores()), // na batalha ele fica no topo, embaixo do relógio
        if (widget.host.guerra == null)
          Positioned(
            left: 6,
            top: 6,
            child: Material(
              color: const Color(0xCC0E1C4A),
              shape: const CircleBorder(side: BorderSide(color: Color(0x55FFFFFF))),
              clipBehavior: Clip.antiAlias,
              child: Tooltip(message: tr('Voltar'), child: InkWell(onTap: () => _envia('voltar'), child: const SizedBox.square(dimension: 38, child: Icon(Icons.arrow_back_rounded, size: 20, color: Colors.white)))),
            ),
          ),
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
            bottom: 10,
            child: IgnorePointer(
              child: Center(
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(aviso),
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutBack,
                  builder: (_, t, c) => Opacity(opacity: t.clamp(0.0, 1.0), child: Transform.translate(offset: Offset(-60 * (1 - t), 0), child: c)),
                  child: BarraAviso(aviso!.$1, aviso!.$2, key: const Key('mesa_aviso')),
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

  Widget _botaoIndicadores({bool topo = false}) {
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
      tooltip: tr('Indicadores'),
      color: const Color(0xFF19255F),
      onSelected: (k) => setState(() => ind.contains(k) ? ind.remove(k) : ind.add(k)),
      itemBuilder: (_) => [
        for (final e in nomes.entries)
          CheckedPopupMenuItem(value: e.key, checked: ind.contains(e.key), child: Text(e.value, style: const TextStyle(color: Colors.white))),
      ],
      child: Container(
        alignment: topo ? Alignment.center : null,
        padding: topo ? const EdgeInsets.symmetric(horizontal: 6) : const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: const Color(0xCC0E1438), borderRadius: BorderRadius.circular(9), border: Border.all(color: topo ? const Color(0x99FFCD49) : Colors.white24)),
        child: const FittedBox(fit: BoxFit.scaleDown, child: Text('ƒx Indicadores', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12))),
      ),
    );
  }

  /// Marca um elemento que o Mentor pode acender (sem id: o próprio elemento).
  Widget _alvo(String id, Widget w) => id.isEmpty ? w : Alvo(id: id, child: w);

  Widget _janelaSetup(Map<String, dynamic> ev) {
    final st = (ev['setup'] as Map?) ?? const {};
    final dono = ev['voce_e_dono'] == true;
    final pode = ev['pode_decidir'] == true && _stpEnviado != '${ev['sinal']}';
    final janela = ((ev['janela_ms'] as num?) ?? 5000).toDouble();
    final passou = DateTime.now().difference(_stpRecebido).inMilliseconds;
    final resta = max(0.0, ((ev['restante_ms'] as num?) ?? 0).toDouble() - passou);
    final stop = (ev['stop'] as num?)?.toDouble(), alvo = (ev['alvo'] as num?)?.toDouble(), entrada = (ev['preco'] as num?)?.toDouble();
    final q = _qSetup();
    String? conta(double? ate) => ate == null || entrada == null ? null : moeda((ate - entrada).abs() * q);
    return JanelaSetup(
      key: const Key('janela_setup'),
      id: '${st['id'] ?? ''}',
      nome: '${st['nome'] ?? 'Setup'}',
      resumo: '${st['resumo'] ?? ''}',
      licao: '${((ev['padrao'] as Map?)?['licao'] as Map?)?['ideia'] ?? ''}',
      compra: ev['direcao'] == 'alta',
      bonus: _bonusSetup(ev),
      combo: [for (final c in (ev['combo'] as List? ?? const [])) if (c is Map) '${c['nome'] ?? c['id']}'],
      dono: dono,
      nomeDono: '${ev['dono'] ?? 'Adversário'}',
      segundos: (resta / 1000).ceil(),
      fracao: janela <= 0 ? 0 : resta / janela,
      risco: conta(stop),
      retorno: conta(alvo),
      quantidade: '${fmtQtd(q)} ${_un(q)}',
      pct: stpPct,
      aoEscolher: pode ? (v) => setState(() => stpPct = v) : null,
      aoEntrar: pode ? () => _decideSetup('aceitar') : null,
      aoRecusar: pode ? () => _decideSetup('recusar') : null,
    );
  }

  /// O bônus do setup no lucro: 1% por nível (a mesma conta do servidor, setups_vivo.BONUS_NIVEL_PCT).
  static double _bonusSetup(Map ev) => ((ev['nivel'] as num?) ?? 1).toDouble();

  /// Ordens de entrada pendentes (limite / stop de entrada); stop e alvo da posição não entram aqui.
  List<Map> _pendentes(Map<String, dynamic> m) => [for (final o in (m['ordens'] as List? ?? const [])) if ((o as Map)['id'] != 'stop' && o['id'] != 'alvo') o];

  bool _boletaAberta = true; // continua como a pessoa deixou quando a janela de um setup toma o lugar da boleta e devolve

  Widget _boleta(Map<String, dynamic> d, Map<String, dynamic> m) {
    final guerra = widget.host.guerra != null, cores = guerra ? _coresGuerra : _coresBatalha;
    final at = d['modo'] == 'replay' && d['pausada'] != true;
    final p = m['posicao'] as Map?;
    // enquanto a ordem vai ao servidor os botões NÃO escurecem (parecia travado): o toque repetido só é ignorado (_acao)
    final abre = at && m['pode_abrir'] == true;
    final red = at && m['pode_reduzir'] == true;
    final podeComprar = abre && (p == null || p['direcao'] == 'alta') || red && p?['direcao'] == 'baixa';
    final podeVender = abre && (p == null || p['direcao'] == 'baixa') || red && p?['direcao'] == 'alta';
    final q = _qtd();
    final poder = (mesa?['poder'] as num?)?.toDouble() ?? 0;
    Widget imgBtn(String arq, Widget filho, bool ok, VoidCallback? f, {Key? key, String alvo = '', bool indo = false}) => _alvo(alvo, Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Opacity(
            opacity: ok ? 1 : 0.4,
            child: Toque(
              key: key,
              behavior: HitTestBehavior.opaque,
              onTap: ok ? f : null,
              child: Container(
                height: 54,
                alignment: Alignment.center,
                decoration: guerra
                    ? BoxDecoration(image: DecorationImage(image: AssetImage('assets/batalha/$arq.webp'), fit: BoxFit.fill))
                    : BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(_corBotao[arq], Colors.white, .12)!, _corBotao[arq]!]),
                        boxShadow: [BoxShadow(color: Color.lerp(_corBotao[arq], Colors.black, .38)!, offset: const Offset(0, 4))],
                      ),
                child: indo ? Stack(alignment: Alignment.center, children: [filho, const Positioned(right: 12, child: _Indo())]) : filho,
              ),
            ),
          ),
        ));
    Widget grande(String t, Color cor, bool ok, VoidCallback f, {String alvo = ''}) => Expanded(
          flex: 3,
          child: imgBtn(cor == _verde ? 'btn_verde' : 'btn_verm', FittedBox(fit: BoxFit.scaleDown, child: Text(t, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 19, shadows: [Shadow(color: Colors.black54, blurRadius: 3, offset: Offset(0, 2))]))), ok, f, alvo: alvo, indo: !_livre && _ladoPend == (cor == _verde ? 'alta' : 'baixa')),
        );
    Widget chip(int pct) {
      final sel = poder > 0 && (_valorNum - poder * pct / 100).abs() < 0.01;
      return Expanded(
        child: Toque(
          key: Key('mesa_pct_$pct'),
          onTap: () {
            if (poder <= 0) return _avisa('Sem capital livre para comprar');
            setState(() => _poeValor((poder * pct / 100).floorToDouble()));
          },
          child: Container(
            height: 38,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: cores.campo,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: sel ? cores.aceso : cores.risco, width: sel ? 2 : 1),
              boxShadow: sel ? [BoxShadow(color: cores.aceso.withValues(alpha: .53), blurRadius: 8)] : null,
            ),
            child: Text('$pct%', style: TextStyle(color: sel ? Colors.white : Colors.white70, fontWeight: FontWeight.w800, fontSize: 14)),
          ),
        ),
      );
    }
    return BoletaDobravel(
      key: const Key('mesa_boleta'),
      aberta: _boletaAberta,
      presa: d['tutorial'] != null,
      aoMudar: (x) => _boletaAberta = x,
      fundo: BoxDecoration(
        color: cores.fundo,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        border: Border(top: BorderSide(color: cores.borda, width: guerra ? 2.5 : 1.5)),
      ),
      child: Padding(padding: EdgeInsets.fromLTRB(10, d['tutorial'] != null ? 8 : 2, 10, 14), child: Column(mainAxisSize: MainAxisSize.min, children: [
        _alvo('esc_valor', Row(children: [
          Expanded(
            child: Container(
              height: 46,
              padding: const EdgeInsets.only(left: 12, right: 4),
              decoration: BoxDecoration(color: cores.campo, borderRadius: BorderRadius.circular(14), border: Border.all(color: cores.risco, width: 1.5)),
              child: Row(children: [
                const Text('T\$ ', style: TextStyle(color: Colors.white54, fontWeight: FontWeight.w900, fontSize: 20)),
                Expanded(
                  child: TextField(
                    key: const Key('mesa_valor'),
                    controller: valor,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 20),
                    decoration: const InputDecoration(isDense: true, border: InputBorder.none, contentPadding: EdgeInsets.zero),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(width: 8),
            // quantas ações o valor compra
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .24),
              child: FittedBox(fit: BoxFit.scaleDown, child: Text('≈ ${fmtQtd(q)} ${_un(q)}', style: const TextStyle(color: Colors.white54, fontSize: 12))),
            ),
                const SizedBox(width: 8),
                _alvo('esc_max', Toque(
                  onTap: _maximo,
                  child: Container(
                    height: 46,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(color: cores.maximo, borderRadius: BorderRadius.circular(14), border: Border.all(color: cores.risco)),
                    child: const Text('Máx', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                  ),
                )),
          if (d['multi'] == true)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Tooltip(
                message: 'Emotes e frases',
                child: Toque(
                  key: const Key('mesa_emotes'),
                  onTap: () => _envia('emotes'),
                  child: Container(width: 46, height: 46, decoration: const BoxDecoration(image: DecorationImage(image: AssetImage('assets/batalha/btn_emote.webp'), fit: BoxFit.contain))),
                ),
              ),
            ),
        ])),
        const SizedBox(height: 8),
        Row(children: [
          chip(25),
          chip(50),
          chip(75),
          chip(100),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          // só o botão que dá para usar aparece (se os dois estão parados, os dois ficam, apagados)
          if (podeComprar || !podeVender)
            grande('COMPRAR', _verde, podeComprar, () => _ordem('alta'), alvo: 'esc_comprar'),
          if (podeVender || !podeComprar) grande('VENDER', _verm, podeVender, () => _ordem('baixa'), alvo: 'esc_vender'),
          // com posição aberta: sair de tudo num toque, sem precisar acertar a quantidade
          if (p != null && at)
            Expanded(
              flex: 2,
              child: imgBtn('btn_cinza', const Padding(padding: EdgeInsets.symmetric(horizontal: 10), child: FittedBox(fit: BoxFit.scaleDown, child: Text('ZERAR', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)))), true, () => _acao({'tipo': 'encerrar'}), key: const Key('mesa_zerar'), alvo: 'esc_zerar'),
            ),
        ]),
      ])),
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

  /// Os preços da grade: desenhados no fim, menos os que ficariam atrás de uma etiqueta.
  final _precos = <(double, String)>[];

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

  String _pr(double v) => preco(v, (mesa['casas'] as num?)?.toInt() ?? 2);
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
      c.drawRect(r, Paint()..color = const Color(0xE6141148));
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
          ..color = const Color(0x66FFCE48)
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
          text: TextSpan(text: '📈 $titulo', style: TextStyle(color: const Color(0xFF1C154D), fontSize: 11, fontWeight: FontWeight.w900, fontFamily: fonte, fontFamilyFallback: fonteReserva)),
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
      _precos.add((y, _pr(p)));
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
      c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(6)), Paint()..color = const Color(0x33FFCE48));
      c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(6)), Paint()
        ..color = const Color(0xE6FFCE48)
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
    _etiqueta(c, tp, pw, _y(px), _pr(px), const Color(0xFF414B82), fixa: true);

    // ordem de entrada pendente: linha azul tracejada
    for (final o in (mesa['ordens'] as List? ?? const [])) {
      if ((o as Map)['id'] != 'entrada') continue;
      final y = _y((o['preco'] as num).toDouble());
      _tracejada(c, y, pw, Paint()
        ..color = _azul
        ..strokeWidth = 1.6);
      _etiqueta(c, tp, pw, y, _pr((o['preco'] as num).toDouble()), _azul);
      texto('⏳ ${o['direcao'] == 'alta' ? 'compra' : 'venda'} ${o['tipo'] == 'limite' ? 'limite' : 'stop'}', Offset(6, y - 9), _azul, tam: 11, w: FontWeight.w900);
    }
    // posição: entrada, stop e alvo (com o valor em T$ que cada uma dá)
    final p = mesa['posicao'] as Map?;
    if (p != null) {
      final ent = (p['preco_entrada'] as num).toDouble();
      final q = (p['q'] as num).toDouble();
      final sinal = p['direcao'] == 'alta' ? 1 : -1;
      final rotulos = <({double y, String t, Color cor})>[];
      void linha(double pr, Color cor, String rot, {double opacidade = 1}) {
        final y = _y(pr);
        _tracejada(c, y, pw, Paint()
          ..color = cor.withValues(alpha: opacidade)
          ..strokeWidth = 1.5);
        _etiqueta(c, tp, pw, y, _pr(pr), cor);
        rotulos.add((y: y, t: rot, cor: cor));
      }

      // entrada: diz se está comprado ou vendido e muda de cor com o resultado da operação (verde no lucro, vermelho no prejuízo);
      // a linha fica mais apagada para não competir com o preço, o stop e o alvo
      final pxAgora = (mesa['preco_atual'] as num?)?.toDouble() ?? (velas.isEmpty ? ent : velas.last.c);
      final res = (pxAgora - ent) * sinal;
      linha(ent, corDaEntrada(res), rotuloDaEntrada(p), opacidade: 0.45);
      for (final (k, cor) in [('stop', _verm), ('alvo', _verde)]) {
        final v = (p[k] as num?)?.toDouble();
        if (v != null) linha(v, cor, '${k == 'stop' ? 'Stop' : tr('Alvo')}: ${moeda((v - ent) * q * sinal, sinal: true)}');
      }
      // à esquerda, longe dos candles de agora, e nunca um em cima do outro
      final ys = afastarEtiquetas([for (final e in rotulos) e.y], 0);
      for (final (i, e) in rotulos.indexed) {
        tp.text = TextSpan(text: e.t, style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800, fontFamily: fonte, fontFamilyFallback: fonteReserva));
        tp.layout();
        final cx = Rect.fromLTWH(ys[i] < 54 ? 48 : 6, ys[i] - 8.5, tp.width + 14, 17), rr = RRect.fromRectAndRadius(cx, const Radius.circular(6)); // no alto, ao lado do botão de voltar
        c.drawRRect(rr, Paint()..color = Color.alphaBlend(e.cor.withValues(alpha: .28), const Color(0xF00C1C4C)));
        c.drawRRect(rr, Paint()
          ..color = e.cor
          ..style = PaintingStyle.stroke);
        tp.paint(c, Offset(cx.left + 7, ys[i] - tp.height / 2));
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
      tp.text = TextSpan(text: velas[i].t, style: TextStyle(color: const Color(0xFFAAA3D4), fontSize: 9, fontFamily: fonte, fontFamilyFallback: fonteReserva));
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
        linha(calc.md.linha, y, const Color(0xFFFFB463));
        linha(calc.md.sinal, y, const Color(0xFF4DD0E1), w: 1.1);
      }
      texto('MACD', Offset(4, r.top + 8), const Color(0xFFFFB463));
    } else if (k == 'atr') {
      final f = faixa([calc.at]);
      if (f != null) {
        double y(double v) => r.bottom - 3 - (v - f.$1) / (f.$2 - f.$1) * (r.height - 14);
        linha(calc.at, y, _ouro);
      }
      final ul = calc.at[min(i1, calc.at.length - 1)];
      texto(ul == null ? 'ATR' : 'ATR ${_pr(ul)} · stop a ~${_pr(ul * 1.5)} do preço', Offset(4, r.top + 8), _ouro);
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
    final ys = afastarEtiquetas([for (final e in _etqs) e.y], _etqs.indexWhere((e) => e.fixa));
    for (final (y, t) in _precos) {
      if (ys.any((e) => (e - y).abs() < 14)) continue;
      tp.text = TextSpan(text: t, style: TextStyle(color: const Color(0xFFCFC8EE), fontSize: 10, fontWeight: FontWeight.w600, fontFamily: fonte, fontFamilyFallback: fonteReserva));
      tp.layout();
      tp.paint(c, Offset(pw + 4, y - tp.height / 2));
    }
    _precos.clear();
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

/// No treino: a mãozinha segura a linha de entrada e a puxa até onde fica o stop ou o alvo, em repetição.
class MaozinhaLinha extends StatefulWidget {
  const MaozinhaLinha({super.key, required this.de, required this.ate, required this.direita, required this.cor, required this.nome});
  final double de, ate, direita;
  final Color cor;
  final String nome;

  @override
  State<MaozinhaLinha> createState() => _MaozinhaLinhaState();
}

class _MaozinhaLinhaState extends State<MaozinhaLinha> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900))..repeat();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (_, z) => AnimatedBuilder(
          animation: _a,
          builder: (_, __) {
            final w = widget, anda = Curves.easeInOut.transform(((_a.value - .2) / .5).clamp(0.0, 1.0)), some = 1 - ((_a.value - .88) / .12).clamp(0.0, 1.0);
            final y = w.de + (w.ate.clamp(16.0, max(16.0, z.maxHeight - 40)) - w.de) * anda, x = (z.maxWidth - w.direita) * .5;
            return Opacity(
              opacity: some,
              child: Stack(clipBehavior: Clip.none, children: [
                if (anda > 0) Positioned(left: 0, right: w.direita, top: y - 1.5, height: 3, child: ColoredBox(color: w.cor)),
                if (anda > 0)
                  Positioned(
                    left: x - 84,
                    top: y - 13,
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: w.cor, borderRadius: BorderRadius.circular(13)),
                      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), child: Text(w.nome, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13))),
                    ),
                  ),
                Positioned(
                  left: x - 18,
                  top: y - 8,
                  child: Transform.scale(
                    scale: _a.value < .2 ? 1.18 - .9 * _a.value : 1,
                    child: const Icon(Icons.touch_app_rounded, size: 54, color: Colors.white, shadows: [Shadow(color: Color(0xE6000000), blurRadius: 10, offset: Offset(0, 3))]),
                  ),
                ),
              ]),
            );
          },
        ),
      );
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

/// A ordem está a caminho do servidor. Só aparece se passar de um terço de segundo: resposta rápida não pisca.
class _Indo extends StatelessWidget {
  const _Indo();

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        key: const Key('mesa_ordem_indo'),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 500),
        curve: const Interval(.6, 1),
        builder: (_, v, f) => Opacity(opacity: v, child: v == 0 ? null : f),
        child: const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)),
      );
}
