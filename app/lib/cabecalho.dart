
import 'ds.dart';
import 'package:flutter/material.dart';

import 'personagem/personagem.dart';
import 'carteira.dart';
import 'api.dart';
import 'navegacao.dart';
import 'tour.dart';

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


class CabecalhoState extends State<Cabecalho> {
  Map<String, dynamic>? _eu = euInicial;
  Object? _patrimonio;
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
    final cart = widget.api.get('/carteira').then<Object?>((r) => r['patrimonio']).catchError((_) => null);
    try {
      final r = await widget.api.get('/eu');
      final p = await cart;
      if (mounted) {
        setState(() {
          _eu = r;
          _patrimonio = p;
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
      padding: const EdgeInsets.fromLTRB(Ds.margem, 12, Ds.margem, 8),
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0A1A45), Color(0xFF0E2560)]),
        border: Border(bottom: BorderSide(color: Color(0x553A6FD8))),
      ),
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
          Container(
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
          ),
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
          // saldo total da Carteira (T\$)
          Expanded(
            flex: 8,
            child: DsPilula(
                aoTocar: aoCarteira,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text.rich(
                    TextSpan(children: [
                      const TextSpan(text: 'T\$ ', style: TextStyle(fontSize: 13, color: Color(0xFF7CFFB0))),
                      TextSpan(text: patrimonio is num ? inteiroHud(patrimonio) : '—', style: const TextStyle(fontSize: 17, color: Colors.white)),
                    ]),
                    style: const TextStyle(fontWeight: FontWeight.w900, shadows: contornoHud),
                  ),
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
