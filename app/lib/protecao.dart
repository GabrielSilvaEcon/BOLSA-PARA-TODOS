import 'dart:async';

import 'package:flutter/material.dart' hide Semantics, Text;
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'avisos_celular.dart' show AvisosCelular;
import 'confirmacao.dart';
import 'idioma/pecas.dart';
import 'navegacao.dart' show modoJogo;
import 'pecas_ouro.dart';
import 'perfil_pecas.dart' show rubik;
import 'responsavel_tela.dart';

/// O que o responsável pode ligar numa conta de 16 e 17 anos (as mesmas chaves do servidor, protecao.py).
const liberacoes = {
  'amigos': ('Pedidos de amizade', 'Pedir, receber e aceitar amizades.'),
  'conversas': ('Conversas com amigos', 'Trocar mensagens com quem já é amigo.'),
  'cla': ('Conversas do clã', 'Ler e escrever no bate-papo do clã.'),
  'compras': ('Compras com dinheiro', 'Comprar pacotes de TC e o Passe Premium na Google Play.'),
};

/// A situação da conta, como o servidor mandou por último. Quem decide é sempre o servidor: aqui é só para a tela não oferecer o que está desligado.
class Protecao {
  Protecao._();
  static final estado = ValueNotifier<Map>(const {});
  static bool get ativa => estado.value['protegido'] == true;
  static bool get supervisao => estado.value['supervisao'] == true;
  static bool pode(String o) => !ativa || (estado.value['lib'] as Map?)?[o] == true;

  static String tempo(int min) => min < 60 ? '$min min' : (min % 60 == 0 ? '${min ~/ 60} h' : '${min ~/ 60} h ${min % 60} min');
}

/// Fica por trás do jogo inteiro. Em conta de 16 e 17 anos: conta o tempo de uso (o servidor soma), avisa quando a supervisão muda, sugere uma pausa a cada
/// hora e, no limite do dia, fecha o jogo com uma tela. Nunca no meio de uma partida. Em conta de adulto não faz nada.
class VigiaProtecao extends StatefulWidget {
  const VigiaProtecao({super.key, required this.api, required this.child});
  final Api api;
  final Widget child;

  @override
  State<VigiaProtecao> createState() => _VigiaProtecaoState();
}

class _VigiaProtecaoState extends State<VigiaProtecao> with WidgetsBindingObserver {
  static const _cada = Duration(minutes: 5);
  Timer? _relogio;
  int? _horas; // horas cheias já jogadas hoje, para o aviso de pausa
  bool _falando = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    modoJogo.addListener(_depois);
    _bater();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    modoJogo.removeListener(_depois);
    _relogio?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      _bater();
    } else if (s == AppLifecycleState.paused) {
      _relogio?.cancel();
      if (Protecao.ativa) unawaited(widget.api.post('/uso', {}).then((_) {}, onError: (_) {})); // fecha a conta do tempo até aqui
    }
  }

  Future<void> _bater() async {
    _relogio?.cancel();
    try {
      Protecao.estado.value = await widget.api.post('/uso', {});
    } catch (_) {} // sem internet ou servidor antigo: tenta de novo no próximo
    if (!mounted) return;
    if (Protecao.ativa) unawaited(AvisosCelular.comecarDesligado());
    if (Protecao.ativa || Protecao.estado.value.isEmpty) _relogio = Timer(_cada, _bater);
    unawaited(_avisar());
  }

  void _depois() => WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _avisar() : null);

  /// A assinatura do que está ligado: mudou desde a última vez neste aparelho, a pessoa é avisada.
  Future<void> _avisar() async {
    final e = Protecao.estado.value;
    if (!Protecao.ativa || _falando || modoJogo.value > 0) return;
    _falando = true;
    try {
      final sp = await SharedPreferences.getInstance();
      final ass = '${Protecao.supervisao} ${[for (final k in liberacoes.keys) Protecao.pode(k)]} ${e['limite_min']}';
      if (!mounted) return;
      if (sp.getString('protecao_vista') != ass) {
        await mostrarRecado(context,
            titulo: Protecao.supervisao ? 'SUPERVISÃO ATIVA' : 'CONTA PROTEGIDA',
            texto: Protecao.supervisao
                ? 'Seu responsável acompanha o tempo de jogo e com quem você tem amizade, e escolhe o que fica ligado. Ele não lê as suas mensagens. Veja tudo em Configurações.'
                : 'Você tem menos de 18 anos: conversas, pedidos de amizade e compras começam desligados. Seu responsável pode ligar em Configurações.');
        await sp.setString('protecao_vista', ass);
      }
      final h = ((e['hoje_min'] as num?) ?? 0) ~/ 60;
      if (_horas != null && h > _horas! && e['acabou'] != true && mounted) {
        await mostrarRecado(context, titulo: 'HORA DE UMA PAUSA', texto: 'Você já jogou ${Protecao.tempo(h * 60)} hoje. Que tal descansar os olhos e beber uma água?');
      }
      _horas = h;
    } catch (_) {
    } finally {
      _falando = false;
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Protecao.estado, modoJogo]),
        child: widget.child,
        builder: (_, filho) => Stack(children: [
          filho!,
          if (Protecao.ativa && Protecao.estado.value['acabou'] == true && modoJogo.value == 0) Positioned.fill(child: _TempoAcabou(api: widget.api, aoMudar: _bater)),
        ]),
      );
}

/// O tempo do dia acabou. O responsável pode aumentar aqui mesmo, com o PIN.
class _TempoAcabou extends StatelessWidget {
  const _TempoAcabou({required this.api, required this.aoMudar});
  final Api api;
  final VoidCallback aoMudar;

  @override
  Widget build(BuildContext context) => Material(
        key: const Key('tempo_acabou'),
        color: fundoNoite,
        child: MediaQuery.withNoTextScaling(
          child: LayoutBuilder(builder: (context, z) {
            final u = escalaArte(z.maxWidth);
            return Stack(fit: StackFit.expand, children: [
              Image.asset('assets/entrar/cena.webp', fit: BoxFit.cover, alignment: Alignment.topCenter),
              const ColoredBox(color: Color(0xCC060C18)),
              Center(
                child: SizedBox(
                  width: 1240 * u,
                  child: PainelOuro(
                    u: u,
                    fio: true,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(64 * u, 60 * u, 64 * u, 44 * u),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        FittedBox(fit: BoxFit.scaleDown, child: Text('POR HOJE É SÓ!', style: rubik(68 * u, p: FontWeight.w600, cor: ouroLetra))),
                        SizedBox(height: 24 * u),
                        Text('Você usou o tempo de jogo que o seu responsável escolheu para hoje. Amanhã tem mais.', textAlign: TextAlign.center, style: rubik(48 * u)),
                        SizedBox(height: 44 * u),
                        BotaoOuro('ÁREA DO RESPONSÁVEL', key: const Key('tempo_responsavel'), u: u, larg: 1000, alt: 136, tam: 54, aoTocar: () async {
                          await abrirResponsavel(context, api);
                          aoMudar();
                        }),
                      ]),
                    ),
                  ),
                ),
              ),
            ]);
          }),
        ),
      );
}
