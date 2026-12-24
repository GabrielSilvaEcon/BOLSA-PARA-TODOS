import 'dart:async';

import 'package:flutter/material.dart';

import 'personagem/aro_vip.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'som.dart';
import 'mesa/mesa_nativa.dart' show confrontoPartida;
import 'mesa_trade.dart' show TrocaPlano;
import 'busca_cena.dart';
import 'efeitos_home.dart' show Efeitos;
import 'pecas_ouro.dart' show barlow;
import 'resultado_paineis.dart' show BotaoResultado, CorResultado;

/// A liga do jogador (a Home atualiza ao carregar). Define o emblema da busca de adversário.
final ligaArena = ValueNotifier<String>('bronze');

/// Dicas da tela de carregamento (trocam a cada 3 s).
const dicasCarregando = [
  'Defina o stop antes de entrar: ele decide quanto você pode perder.',
  'Não persiga o preço. Se perdeu a entrada, espere o próximo sinal.',
  'Alvo pelo menos 2× maior que o stop deixa a conta a seu favor.',
  'Juntou setups repetidos? Toque em EVOLUIR em Minha Mesa: o setup dá mais lucro.',
  'Nos últimos 30 s vem o leilão de fechamento: decida antes do sino!',
  'Candle de pavio longo mostra briga entre compradores e vendedores.',
  'Operar menos e melhor rende mais que operar toda hora.',
  'Tendência de alta: topos e fundos cada vez mais altos.',
  'Mande uma frase rápida para o adversário: "Bom trade!"',
  'Rompeu a resistência? Ela pode virar suporte no reteste.',
];

/// O confronto (você e o adversário) que o portal acabou de mostrar: a tela de carregamento da partida continua com o VS.
Map<String, dynamic>? confrontoAtual;

/// O avatar do jogador (a Home atualiza ao carregar): aparece na busca antes de o servidor mandar o confronto.
Object? meuAvatar;

bool _portalAberto = false;

/// Toca em BATALHAR: a interface some suavemente e a busca começa na hora. A cápsula mostra só uma sombra enquanto o servidor
/// procura; quando ele CONFIRMA o adversário, ela se abre e o rosto dele aparece.
Future<void> abrirPortal(BuildContext context, {required Api api, required String rota, required Future<Map<String, dynamic>> Function() entrar, required String Function(String id) confronto, required Route<void> Function(String id) abrir}) async {
  if (_portalAberto) return;
  _portalAberto = true;
  try {
    await Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 450),
      reverseTransitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (_, __, ___) => PortalBatalhaTela(api: api, rota: rota, entrar: entrar, confronto: confronto, abrir: abrir),
      transitionsBuilder: (_, a, __, filho) => FadeTransition(opacity: CurvedAnimation(parent: a, curve: Curves.easeOut), child: filho),
    ));
  } finally {
    _portalAberto = false;
  }
}

/// Tela da arena durante a busca e a entrada na batalha. Usa a fila do multiplayer que já existe (entrar, consultar a cada 2 s,
/// sair ao cancelar) e os dados reais do confronto (nome e foto dos dois). Nada é inventado: sem confronto, a partida abre direto.
class PortalBatalhaTela extends StatefulWidget {
  const PortalBatalhaTela({super.key, required this.api, required this.rota, required this.entrar, required this.confronto, required this.abrir});
  final Api api;
  final String rota;
  final Future<Map<String, dynamic>> Function() entrar;
  final String Function(String id) confronto;
  final Route<void> Function(String id) abrir;

  @override
  State<PortalBatalhaTela> createState() => _PortalBatalhaTelaState();
}

class _PortalBatalhaTelaState extends State<PortalBatalhaTela> with TickerProviderStateMixin {
  /// Segundos desde que a tela abriu (tudo o que se mexe na cena sai daqui).
  final _relogio = ValueNotifier<double>(0);
  late final _passo = createTicker((d) {
    if (Efeitos.ligados(context)) _relogio.value = d.inMicroseconds / 1e6; // animações desligadas no aparelho: cena parada
  })..start();

  /// A entrada: começa só quando o adversário é confirmado.
  late final AnimationController _entrada = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200));

  Timer? _consulta;
  Timer? _cronometro;
  int _seg = 0;
  int _falhas = 0;
  bool _saiu = false; // já saiu da fila (partida achada ou cancelada): o dispose não precisa avisar o servidor
  bool _achou = false;
  String _msg = 'PROCURANDO\nADVERSÁRIO';
  String? _erro;
  Map<String, dynamic>? _dados; // confronto real (você e o adversário)
  String? _salaId;

  @override
  void initState() {
    super.initState();
    _cronometro = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_achou) setState(() => _seg++);
    });
    _entrada.addStatusListener((st) {
      if (st == AnimationStatus.completed) _irParaPartida();
    });
    _entrada.addListener(() {
      if (!_bateu && _dados != null && _entrada.value >= .53) {
        _bateu = true;
        HapticFeedback.heavyImpact();
        Som.tocar('golpe_solta');
      }
    });
    _passo; // liga o relógio
    _entrarNaFila();
  }

  bool _bateu = false; // as letras do VS já bateram

  @override
  void dispose() {
    _passo.dispose();
    _consulta?.cancel();
    _cronometro?.cancel();
    _entrada.dispose();
    _relogio.dispose();
    if (!_saiu) widget.api.post('${widget.rota}/sair').catchError((_) => <String, dynamic>{});
    super.dispose();
  }

  Future<void> _entrarNaFila() async {
    try {
      final r = await widget.entrar();
      if (!mounted) return;
      if (r['estado'] == 'partida') {
        _achouPartida('${r['id']}');
      } else {
        _consulta = Timer.periodic(const Duration(seconds: 2), (_) => _consultar());
      }
    } catch (e) {
      if (mounted) setState(() => _erro = '$e');
    }
  }

  Future<void> _consultar() async {
    try {
      final r = await widget.api.get(widget.rota);
      if (!mounted || _achou) return;
      switch (r['estado']) {
        case 'partida':
          _achouPartida('${r['id']}');
        case 'sem_graficos':
          _consulta?.cancel();
          setState(() => _erro = '${r['mensagem'] ?? 'Os gráficos desta partida ainda estão sendo preparados. Tente de novo mais tarde.'}');
        case 'expirou':
        case 'fora':
          _consulta?.cancel();
          setState(() => _erro = 'Ninguém apareceu agora. Tente de novo em instantes.');
        default:
          setState(() => _msg = r['reservado'] == true ? 'ADVERSÁRIO\nENCONTRADO' : 'PROCURANDO\nADVERSÁRIO');
      }
      _falhas = 0;
    } catch (e) {
      if (++_falhas >= 3 && mounted) setState(() => _erro = 'Sem conexão com o servidor. Verifique a internet e tente de novo.');
    }
  }

  /// O servidor confirmou a partida: busca o confronto (nome e foto reais) e abre a porta.
  Future<void> _achouPartida(String id) async {
    if (_achou) return;
    _achou = true;
    _saiu = true;
    _salaId = id;
    _consulta?.cancel();
    HapticFeedback.heavyImpact();
    Som.tocar('achou');
    Map<String, dynamic>? c;
    try {
      c = await widget.api.get(widget.confronto(id)).timeout(const Duration(milliseconds: 2500)); // se demorar, a porta abre sem os retratos
    } catch (_) {}
    if (!mounted) return;
    final temAdv = ((c?['adversarios'] as List?) ?? const []).isNotEmpty;
    confrontoAtual = temAdv ? c : null;
    confrontoPartida = confrontoAtual; // o topo da mesa mostra os avatares dos dois
    setState(() {
      _dados = temAdv ? c : null;
      _msg = 'ADVERSÁRIO\nENCONTRADO';
    });
    if (MediaQuery.of(context).disableAnimations) {
      _entrada.value = 1; // animações desligadas no aparelho: segue direto
      return;
    }
    _entrada.forward();
  }

  bool _foi = false;

  void _irParaPartida() {
    if (_foi || !mounted || _salaId == null) return;
    _foi = true;
    final destino = widget.abrir(_salaId!);
    Navigator.of(context).pushReplacement(destino);
  }

  @override
  Widget build(BuildContext context) {
    final procurando = !_achou && _erro == null;
    return Scaffold(
      backgroundColor: const Color(0xFF0B1224),
      body: Stack(fit: StackFit.expand, children: [
        CenaBusca(
          liga: ligaArena.value,
          titulo: _erro != null ? 'BUSCA\nENCERRADA' : _msg,
          tempo: _erro != null ? '' : '${_seg ~/ 60}:${(_seg % 60).toString().padLeft(2, '0')}',
          relogio: _relogio,
          entrada: _entrada,
          avatarVoce: meuAvatar,
          voce: _dados?['voce'] as Map?,
          adv: (_dados?['adversarios'] as List?)?.whereType<Map>().firstOrNull,
          parada: _erro != null,
          rodape: (u) => AnimatedOpacity(
            opacity: _achou ? 0 : 1,
            duration: const Duration(milliseconds: 250),
            child: IgnorePointer(
              ignoring: _achou,
              child: Stack(children: [
                Positioned(
                  left: 64 * u,
                  right: 64 * u,
                  top: 1965 * u,
                  // dica trocando a cada 4 s enquanto procura
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 350),
                    child: FaixaDica(key: ValueKey(procurando ? _seg ~/ 4 : _erro), u: u, texto: _erro ?? dicasCarregando[(_seg ~/ 4) % dicasCarregando.length], erro: _erro != null),
                  ),
                ),
                if (procurando && widget.rota == '/trade/fila') Positioned(left: 64 * u, right: 64 * u, top: 2181 * u, child: TrocaPlano(api: widget.api, u: u)), // só o duelo rápido usa os setups da mesa
                Positioned(
                  left: 343 * u,
                  right: 343 * u,
                  top: 2355 * u,
                  child: BotaoResultado(
                    u: u,
                    alt: 130,
                    cor: CorResultado.noite,
                    aoTocar: _achou ? null : () => Navigator.of(context).maybePop(),
                    child: Text(_erro != null ? 'VOLTAR' : 'CANCELAR', textScaler: TextScaler.noScaling, style: barlow(56 * u, forte: true, cor: const Color(0xFFE9C068))),
                  ),
                ),
              ]),
            ),
          ),
        ),
        // escurece para a partida
        AnimatedBuilder(
          animation: _entrada,
          builder: (_, __) {
            final fim = Curves.easeIn.transform(((_entrada.value - .9) / .1).clamp(0.0, 1.0));
            return fim == 0 ? const SizedBox.shrink() : IgnorePointer(child: ColoredBox(color: const Color(0xFF02081E).withValues(alpha: fim)));
          },
        ),
      ]),
    );
  }
}

/// O medalhão do competidor: a foto recortada em círculo atrás da moldura de bronze e ouro da arena, com a bandeira
/// pendurada embaixo. Azul para quem está à esquerda (você), vermelho para o adversário.
class Medalhao extends StatelessWidget {
  const Medalhao({super.key, required this.largura, required this.azul, required this.foto, this.vip = false});
  final double largura;
  final bool azul, vip; // vip = tem a borda do Passe Premium
  final Widget foto;

  // a moldura nova é quadrada; o furo fica em (50%, 51%) e tem ~53% da largura
  static const _furoY = 0.51, _furo = 0.535;

  @override
  Widget build(BuildContext context) {
    final w = largura;
    final cor = azul ? const Color(0xFF3F8CFF) : const Color(0xFFFF3B4E);
    final ft = w * (vip ? 0.68 : _furo + 0.02); // a foto passa um pouco por baixo da borda, sem fresta
    return SizedBox(
      width: w,
      height: w,
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
        Positioned(
          top: w * _furoY - ft / 2,
          width: ft,
          height: ft,
          child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: !vip ? const Color(0xFF0B1A47) : azul ? const Color(0xFF1B56B8) : const Color(0xFFB3202F), boxShadow: [BoxShadow(color: cor.withValues(alpha: vip ? 0.9 : 0.55), blurRadius: w * 0.12, spreadRadius: vip ? w * 0.06 : 0)])),
        ),
        Positioned(top: w * _furoY - ft / 2, width: ft, height: ft, child: ClipOval(child: SizedBox.expand(child: FittedBox(fit: BoxFit.cover, clipBehavior: Clip.hardEdge, child: SizedBox(width: ft, height: ft, child: foto))))),
        if (vip)
          Positioned(top: w * _furoY - w * .463, width: w * .926, height: w * .926, child: ArteVip(lado: w * .926))
        else
          Positioned(top: 0, width: w, height: w, child: Image.asset('assets/portal/mold_${azul ? 'azul' : 'verm'}.webp', fit: BoxFit.fill)),
      ]),
    );
  }
}
