
import 'personagem/aro_vip.dart';
import 'ds.dart';
import 'package:flutter/material.dart';
import 'dart:math' show sin, pi;
import 'package:flutter/services.dart';

import 'personagem/personagem.dart';
import 'carteira.dart';
import 'api.dart';
import 'navegacao.dart';
import 'tour.dart';
import 'efeitos_home.dart';
import 'moedas_voando.dart';
import 'som.dart';

/// Cabeçalho fixo do app, no visual da arte do jogo: barra roxa com moldura dourada e cantos recortados.
///   · avatar no aro dourado com a coroa + "Nível N" + barra de XP
///   · pilha de moedas + saldo de TC + botão "+" (abre a Loja)
///   · touro + posição no ranking + botão "+" (abre o Ranking)
///   · sino com o número de alertas não lidos
/// Fica no topo de todas as telas. Dados do servidor (`GET /eu`).
class Cabecalho extends StatefulWidget {
  const Cabecalho({super.key, required this.api, this.abrirAlertas, this.abrirPerfil});
  final Api api;

  /// Abre o Meu Perfil (toque no avatar/nível).
  final Future<void> Function()? abrirPerfil;

  /// Abre a tela de alertas na aba aberta (quem monta o app passa isto; sem ele, o sino abre por cima).
  final Future<void> Function()? abrirAlertas;

  @override
  State<Cabecalho> createState() => CabecalhoState();
}

/// Nível, moedas e ranking já trazidos pela tela de abertura: o cabeçalho abre preenchido (depois se atualiza sozinho).
Map<String, dynamic>? euInicial;

/// Último saldo T\$ conhecido (a Batalha e o topo das abas dividem): o topo nunca volta a mostrar "—" por uma leitura lenta.
Object? patrimonioConhecido;


class CabecalhoState extends State<Cabecalho> {
  Map<String, dynamic>? _eu = euInicial;
  Object? _patrimonio = patrimonioConhecido;
  bool _falhou = false;

  @override
  void initState() {
    super.initState();
    atualizar();
    saldoMudou.addListener(atualizar);
  }

  @override
  void dispose() {
    saldoMudou.removeListener(atualizar);
    super.dispose();
  }

  /// Relê nível, moedas, ranking e alertas (ao abrir o app, ao voltar dos alertas e quando outra tela pede).
  Future<void> atualizar() async {
    // o número de mensagens vem de uma rota à parte (o /eu fica leve); as duas saem juntas
    final cart = widget.api.get('/trade/saldo').then<Object?>((r) => r['saldo']).catchError((_) => null);
    try {
      final r = await widget.api.get('/eu');
      final p = await cart;
      if (mounted) {
        setState(() {
          _eu = r;
          if (p != null) _patrimonio = patrimonioConhecido = p;
          _falhou = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _falhou = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(Ds.margem, 14, Ds.margem, 16),
      child: HudRecursos(
        nivel: _eu?['nivel'] as Map?,
        patrimonio: _patrimonio,
        moedas: _eu?['moedas'],
        personagem: (_eu?['perfil'] as Map?)?['personagem'],
        aoNivel: _falhou ? atualizar : widget.abrirPerfil,
        aoCarteira: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CarteiraTela(api: widget.api))),
      ),
    );
  }
}

const contornoHud = [
  Shadow(color: Color(0xFF07112E), offset: Offset(1.2, 1.2)),
  Shadow(color: Color(0xFF07112E), offset: Offset(-1.2, 1.2)),
  Shadow(color: Color(0xFF07112E), offset: Offset(1.2, -1.2)),
  Shadow(color: Color(0xFF07112E), offset: Offset(-1.2, -1.2)),
  Shadow(color: Color(0x99000000), offset: Offset(0, 2.5), blurRadius: 2),
];

/// 1234 vira "1.234".
String inteiroHud(num v) {
  final s = v.round().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return buf.toString();
}

/// A fileira de recursos do topo (nível + XP, saldo T\$ da Carteira, moedas): a mesma na Batalha e nas outras abas.
class HudRecursos extends StatelessWidget {
  const HudRecursos({super.key, this.nivel, this.patrimonio, this.moedas, this.aoCarteira, this.aoNivel, this.personagem});
  final Map? nivel;

  /// Configuração do avatar (perfil.personagem do /eu). Sem avatar criado, mostra o padrão.
  final Object? personagem;
  final Object? patrimonio, moedas;
  final VoidCallback? aoCarteira, aoNivel;

  /// Foto do avatar no lugar do selo do nível: círculo com borda azul e o nível num selinho embaixo.
  static Widget _foto(Object? personagem, String n) => SizedBox(
        width: 58,
        height: 58,
        child: Stack(clipBehavior: Clip.none, children: [
          AroVip(
              de: personagem,
              child: Container(
            width: 58,
            height: 58,
            padding: const EdgeInsets.all(3),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF8FD0FF), Color(0xFF2C6FE0)]),
              boxShadow: [BoxShadow(color: Color(0x992E8BFF), blurRadius: 8)],
            ),
            child: ClipOval(
              child: Container(
                color: const Color(0xFF13306E),
                child: PersonagemFigura(cfg: personagemDe(personagem), tamanho: 52, busto: true),
              ),
            ),
          )),
          Positioned(
            right: -4,
            bottom: -3,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0.5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF8FD0FF), Color(0xFF2C6FE0)]),
                border: Border.all(color: const Color(0xFF0B2A6B), width: 1.2),
              ),
              child: Text(n, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: Colors.white, shadows: contornoHud)),
            ),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final nivel = this.nivel, moedas = this.moedas, patrimonio = this.patrimonio;
    final pct = ((nivel?['pct'] as num?) ?? 0).toDouble().clamp(0.0, 1.0);
    final noNivel = nivel?['xp_no_nivel'], faixa = nivel?['xp_faixa'];
    return SizedBox(
        height: Ds.alturaRecurso,
        child: Row(children: [
          // nível + XP (sem foto)
          Expanded(
            flex: 10,
            child: GestureDetector(onTap: aoNivel, child: Stack(clipBehavior: Clip.none, alignment: Alignment.centerLeft, children: [
              Padding(
                padding: const EdgeInsets.only(left: 30),
                child: DsBarra(
                  valor: pct,
                  child: Padding(
                      padding: const EdgeInsets.only(left: 32, right: 6),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                          child: Text(noNivel is num && faixa is num ? '${inteiroHud(noNivel)}/${inteiroHud(faixa)}' : '',
                            style: Ds.numero.copyWith(fontSize: 14)),
                      ),
                    ),
                  ),
                ),
              ),
              OverflowBox(maxWidth: 58, maxHeight: 58, alignment: Alignment.centerLeft, child: _foto(personagem, '${nivel?['nivel'] ?? '—'}')),
            ])),
          ),
          const SizedBox(width: Ds.e8),
          // saldo do Trade Game (T\$): sobe animado quando há lucro nas partidas
          Expanded(
            flex: 8,
            child: DsPilula(
                aoTocar: aoCarteira,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SaldoAnimado(valor: patrimonio is num ? patrimonio : null),
                ),
            ),
          ),
          const SizedBox(width: Ds.e8),
          // moedas: valor, moeda e "+"
          Expanded(
            flex: 7,
            child: TourAlvo(
              id: 'cab_moedas',
              child: DsPilula(
                  aoTocar: () => abrirAba(4),
                  padding: const EdgeInsets.only(left: Ds.e4, right: Ds.e4),
                  child: Row(children: [
                    Image.asset('assets/cabecalho/mais.webp', width: 26, height: 26),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(moedas is num ? inteiroHud(moedas) : '—', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white, shadows: contornoHud)),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Image.asset('assets/home/ic_moeda.webp', width: 28, height: 28),
                  ]),
              ),
            ),
          ),
        ]),
      );
  }
}


/// Valor em T\$ do cabeçalho. Quando sobe (lucro de partida), conta do valor antigo até o novo, brilha em verde e mostra "+T\$ X" subindo.
/// O último valor visto fica guardado entre as telas: voltar da partida para a Home já anima a diferença.
num? _ultimoSaldoHud;

class SaldoAnimado extends StatefulWidget {
  const SaldoAnimado({super.key, required this.valor, this.estilo});
  final num? valor;

  /// Letra do número na tela inicial, onde a nota já faz as vezes do "T\$"; sem ela, a do cabeçalho, com o símbolo escrito.
  final TextStyle? estilo;
  @override
  State<SaldoAnimado> createState() => _SaldoAnimadoState();
}

class _SaldoAnimadoState extends State<SaldoAnimado> with SingleTickerProviderStateMixin {
  // primeiro as moedas voam até aqui (35% do tempo), depois o número conta
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..addListener(_chegou);
  num _de = 0, _para = 0, _ganho = 0;
  bool _voar = false, _tocou = true;
  static const _chegada = 0.35;

  // cada moeda que chega faz "plim" (3 toques em sequência), não só um no começo
  int _toques = 0;
  static const _marcas = [_chegada, 0.43, 0.51, 0.60];
  void _chegou() {
    if (_tocou) return;
    while (_toques < _marcas.length && _c.value >= _marcas[_toques]) {
      _toques++;
      Som.tocar('moeda');
      if (_toques == 1) HapticFeedback.lightImpact();
    }
    if (_toques >= _marcas.length) _tocou = true;
  }

  @override
  void initState() {
    super.initState();
    _receber(widget.valor);
  }

  @override
  void didUpdateWidget(SaldoAnimado old) {
    super.didUpdateWidget(old);
    if (widget.valor != old.valor) _receber(widget.valor);
  }

  void _receber(num? v) {
    if (v == null) return;
    final antes = _ultimoSaldoHud;
    _ultimoSaldoHud = v;
    if (antes != null && v > antes + 0.5) {
      _de = antes;
      _para = v;
      _ganho = v - antes;
      _voar = !Efeitos.reduzidos.value;
      _tocou = false;
      _toques = 0;
      _c.forward(from: 0);
    } else {
      _de = _para = v;
      _ganho = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.estilo;
    if (widget.valor == null) {
      if (e != null) return Text('—', style: e);
      return const Text.rich(TextSpan(children: [
        TextSpan(text: 'T\$ ', style: TextStyle(fontSize: 13, color: Color(0xFF7CFFB0))),
        TextSpan(text: '—', style: TextStyle(fontSize: 17, color: Colors.white)),
      ]), style: TextStyle(fontWeight: FontWeight.w900, shadows: contornoHud));
    }
    // moedas voando: só quando esta tela está à vista (coberta pela partida, o relógio dela fica parado e as moedas esperam)
    if (_voar && TickerMode.of(context)) {
      _voar = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) moedasVoando(context);
      });
    }
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        final t = Curves.easeOutCubic.transform(const Interval(_chegada, 1).transform(_c.value));
        final anim = _c.isAnimating;
        final v = _de + (_para - _de) * t;
        final brilho = anim ? (1 - (2 * _c.value - 1).abs()) : 0.0;
        // "pulo" do número quando as moedas chegam
        final pulo = anim && _c.value >= _chegada ? sin(((_c.value - _chegada) / 0.3).clamp(0.0, 1.0) * pi) : 0.0;
        final ganhoTxt = _ganho.toStringAsFixed(2).replaceAll('.', ',');
        return Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          Transform.scale(
            scale: 1 + 0.28 * pulo,
            child: Text.rich(
              TextSpan(children: [
                if (e == null) const TextSpan(text: 'T\$ ', style: TextStyle(fontSize: 13, color: Color(0xFF7CFFB0))),
                TextSpan(text: inteiroHud(v), style: (e ?? const TextStyle(fontSize: 17)).copyWith(color: Color.lerp(e?.color ?? Colors.white, const Color(0xFF7CFFB0), brilho))),
              ]),
              style: TextStyle(fontWeight: FontWeight.w900, shadows: [...contornoHud, if (brilho > 0) Shadow(color: const Color(0xFF3DFFA0).withValues(alpha: brilho), blurRadius: 14)]),
            ),
          ),
          // "+T$ 8,80" aparece embaixo do saldo (por cima ficava fora da tela) e sobe até ele
          if (anim && _ganho > 0 && _c.value >= _chegada * 0.8)
            Positioned(
              top: 30 - 14 * ((_c.value - _chegada * 0.8) / (1 - _chegada * 0.8)),
              child: Opacity(
                opacity: (_c.value < 0.85 ? 1.0 : (1 - _c.value) / 0.15).clamp(0.0, 1.0),
                child: Container(
                  key: const Key('saldo_ganho'),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xE60B3A24),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: const Color(0xFF3DFFA0), width: 1.4),
                    boxShadow: const [BoxShadow(color: Color(0x993DFFA0), blurRadius: 12)],
                  ),
                  child: Text('+T\$ $ganhoTxt', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: Color(0xFF7CFFB0))),
                ),
              ),
            ),
        ]);
      },
    );
  }
}
