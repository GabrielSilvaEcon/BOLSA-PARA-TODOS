import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../api.dart';
import '../confirmacao.dart';
import '../idade_tela.dart';
import '../situacao_conta.dart';
import '../main.dart' show FundoApp;
import '../mesa_trade.dart' show MesaTradeTela;
import '../navegacao.dart' show saldoMudou;
import '../personagem/editor_personagem.dart';
import '../protecao.dart' show Protecao;
import '../sinal_idade.dart';
import 'alvos.dart';
import 'cofre_boas_vindas.dart';
import 'foco.dart';
import 'partida_treino.dart';
import 'passos.dart';
import 'primeira_escolha.dart';

/// Começo de jogo da conta nova: a pessoa joga antes de tudo. Partida 1 (Subir ou Cair) → cofre de boas-vindas → avatar com as peças do cofre →
/// setups na mesa → partida 2 (estratégia e setup) → tela inicial com o BATALHAR aceso. Antes de tudo, a pergunta de idade (uma vez por conta). O servidor guarda a etapa: fechou o app, volta de onde parou.
class PortaoComeco extends StatefulWidget {
  const PortaoComeco({super.key, required this.api, required this.child, this.segPorVela = 1.4});
  final Api api;
  final Widget child;
  final double segPorVela;

  @override
  State<PortaoComeco> createState() => _PortaoComecoState();
}

class _PortaoComecoState extends State<PortaoComeco> {
  Map<String, dynamic>? _d, _suspensa;
  bool _semServidor = false, _convida = false;
  Object? _avatar;

  String get _etapa => '${_d?['etapa'] ?? ''}';

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_d != null || _semServidor) return;
    for (final a in PrimeiraEscolha.artes) {
      precacheImage(AssetImage(a), context); // prontas antes da primeira tela
    }
  }

  Future<void> _carregar() async {
    try {
      final d = await widget.api.get('/comeco');
      if ('${d['etapa']}' == 'mesa' || '${d['etapa']}' == 'partida2') await _lerAvatar();
      if (mounted) setState(() => _d = d);
      if (d['idade'] == 'ok') unawaited(_sinalDaLoja());
    } catch (e) {
      if (motivoDoServidor(e) != null && await _estaSuspensa()) return;
      if (mounted) setState(() => _semServidor = true); // sem rede, ou servidor antigo: só o portão do avatar, como sempre
    }
  }

  /// A loja sabe a faixa de idade: se for menor do que a informada, a proteção entra na hora.
  Future<void> _sinalDaLoja() async {
    final r = await mandarSinalDeIdade(widget.api);
    if (r == null || !mounted) return;
    if (r['idade'] == 'menor') return setState(() => _d = {..._d!, ...r});
    if (r['protegido'] == true && !Protecao.ativa) Protecao.estado.value = await widget.api.post('/uso', {}).catchError((_) => <String, dynamic>{});
  }

  /// O servidor recusou: se for conta suspensa, mostra o motivo e onde contestar.
  Future<bool> _estaSuspensa() async {
    try {
      final s = await widget.api.get('/conta/situacao');
      if (s['suspensa'] != true) return false;
      if (mounted) setState(() => _suspensa = s);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _lerAvatar() async {
    try {
      final p = (await widget.api.get('/perfil/personagem'))['personagem'];
      if (p is Map) _avatar = 'pg:${jsonEncode(p)}';
    } catch (_) {}
  }

  /// Conclui a etapa no servidor. Sem internet, pergunta e tenta de novo: a pessoa não perde o que fez.
  Future<Map<String, dynamic>?> _concluir(String etapa) async {
    while (mounted) {
      try {
        return await widget.api.post('/comeco', {'feito': etapa});
      } catch (e) {
        if (!mounted) return null;
        await mostrarRecado(context, preso: true, sinal: SinalConfirma.nuvem, titulo: 'Não consegui salvar', texto: e is ApiErro ? e.mensagem : 'Confira a sua internet. O que você já fez não se perde.', botao: 'TENTAR DE NOVO');
      }
    }
    return null;
  }

  Future<void>? _salvando;
  Map<String, dynamic>? _proxima;

  /// A partida acabou: guarda já (se fechar o app na tela de vitória, não joga de novo) e só troca de tela no botão.
  Future<void> _guardar(String etapa) => _salvando = _concluir(etapa).then((d) => _proxima = d);

  Future<void> _seguir() async {
    await _salvando;
    final d = _proxima;
    if (d == null || !mounted) return;
    _proxima = null;
    _ir(d);
  }

  void _ir(Map<String, dynamic> d) {
    final fim = d['etapa'] == 'fim';
    if (fim) saldoMudou.value++;
    setState(() {
      _d = d;
      _convida = fim;
    });
  }

  Future<void> _direto(String etapa) async {
    if (etapa == 'avatar') await _lerAvatar();
    final d = await _concluir(etapa);
    if (d != null && mounted) _ir(d);
  }

  @override
  Widget build(BuildContext context) {
    if (_suspensa case final s?) return SituacaoConta(api: widget.api, dados: s);
    if (_semServidor) return PortaoPersonagem(api: widget.api, child: widget.child);
    if (_d == null) return const Scaffold(backgroundColor: Color(0xFF0C276C), body: Center(child: CircularProgressIndicator()));
    final idade = _d!['idade'];
    if (idade == 'falta' || idade == 'menor') {
      return IdadeTela(api: widget.api, volta: idade == 'menor' ? '${_d!['volta'] ?? ''}' : null, aoResponder: (r) {
        setState(() => _d = {..._d!, ...r});
        if (r['idade'] == 'ok') unawaited(_sinalDaLoja());
      });
    }
    final tela = switch (_etapa) {
      'partida1' => PartidaTreinoTela(treino: Treino.primeira, avatar: 'sombra', botao: 'ABRIR MEU COFRE', segPorVela: widget.segPorVela, aoVencer: () => _guardar('partida1'), aoContinuar: _seguir),
      'cofre' => CofreBoasVindasTela(dados: _d!, aoAbrir: () => _guardar('cofre'), aoContinuar: _seguir),
      'avatar' => EditorPersonagem(api: widget.api, obrigatorio: true, kit: (_d!['kit'] as Map?)?.cast<String, dynamic>(), aoConcluir: () => _direto('avatar')),
      'mesa' => MesaGuiada(api: widget.api, aoConcluir: () => _direto('mesa')),
      'partida2' => PartidaTreinoTela(treino: Treino.estrategia, avatar: _avatar, botao: 'IR PARA O JOGO', segPorVela: widget.segPorVela, aoVencer: () => _guardar('partida2'), aoContinuar: _seguir),
      _ => Stack(children: [
          widget.child,
          if (_convida) Positioned.fill(child: _ConviteBatalha(aoFechar: () => setState(() => _convida = false))),
        ]),
    };
    return AnimatedSwitcher(duration: const Duration(milliseconds: 400), child: KeyedSubtree(key: ValueKey(_etapa), child: tela));
  }
}

/// A primeira vez na tela inicial: o BATALHAR aceso. Um toque em qualquer lugar apaga; no botão, já procura adversário.
class _ConviteBatalha extends StatelessWidget {
  const _ConviteBatalha({required this.aoFechar});
  final VoidCallback aoFechar;

  @override
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerUp: (_) => aoFechar(),
        child: FocoMentor(pedido: () => const Pedido('Você já tem dinheiro, avatar, setups e uma vitória. Toque em BATALHAR e enfrente seu primeiro adversário.', titulo: 'Agora é pra valer!', alvos: ['home_trade'], toca: true)),
      );
}

/// Minha Mesa pela primeira vez: coloca o primeiro setup com as próprias mãos e completa a mesa com um botão.
class MesaGuiada extends StatefulWidget {
  const MesaGuiada({super.key, required this.api, required this.aoConcluir});
  final Api api;
  final VoidCallback aoConcluir;

  @override
  State<MesaGuiada> createState() => _MesaGuiadaState();
}

class _MesaGuiadaState extends State<MesaGuiada> {
  int? _n;
  bool _saindo = false;

  Pedido? _pedido() {
    final n = _n;
    if (n == null || _saindo) return null;
    if (Alvos.retangulo('troca_colocar') != null) {
      return const Pedido('Cada setup reconhece um movimento do gráfico e avisa a hora de entrar. Toque em COLOCAR NA MESA.', titulo: 'Seu primeiro setup', alvos: ['troca_colocar'], toca: true, progresso: (2, 4));
    }
    if (n == 0) return const Pedido('Estes são os setups que vão para a batalha com você. Toque no monitor para colocar o primeiro.', titulo: 'Esta é a sua mesa', alvos: ['mesa_monitor_0'], toca: true, progresso: (1, 4));
    if (n < 3) return const Pedido('Faltam os outros monitores. Toque em MONTAR PARA MIM e eu completo com os setups que você ganhou.', titulo: 'Boa!', alvos: ['mesa_montar'], toca: true, progresso: (3, 4));
    return Pedido('Quando um destes setups aparecer no gráfico, ele avisa você na hora. Vamos testar numa partida?', titulo: 'Mesa pronta!', alvos: const ['mesa_monitores'], botao: 'VAMOS', progresso: (4, 4), aoBotao: () {
      setState(() => _saindo = true);
      widget.aoConcluir();
    });
  }

  @override
  Widget build(BuildContext context) => FundoApp(
        child: Stack(children: [
          Positioned.fill(
            child: Navigator(
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (_) => Scaffold(backgroundColor: Colors.transparent, body: MesaTradeTela(api: widget.api, aoMudar: (d) => _n = ((d['equipados'] as List?) ?? const []).length)),
              ),
            ),
          ),
          Positioned.fill(child: FocoMentor(pedido: _pedido)),
        ]),
      );
}
