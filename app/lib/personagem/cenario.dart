import 'package:flutter/material.dart';

import '../api.dart';
import 'aro_vip.dart';
import 'comprar_peca.dart';
import '../perfil_pecas.dart';
import 'editor_pecas.dart';
import 'personagem.dart';

/// Os cenários desenhados pelo app. Os outros são arte: assets/perfil/cenario_<id>.webp.
const cenariosDesenhados = {'alta', 'calmo'};

/// O cenário atrás do avatar (Meu Perfil, Editar Avatar e o perfil visto pelos outros). `desenho` faz a versão desenhada na medida da tela;
/// ela também cobre um cenário que esta versão do app ainda não tem.
class CenarioPerfil extends StatelessWidget {
  const CenarioPerfil(this.id, {super.key, required this.desenho, this.alinhamento = Alignment.center, this.esmaecer = false});
  final String id;
  final CustomPainter Function(bool calmo) desenho;
  final Alignment alinhamento;

  /// Some aos poucos em cima e embaixo (no Meu Perfil o nome fica por cima).
  final bool esmaecer;

  @override
  Widget build(BuildContext context) {
    if (cenariosDesenhados.contains(id)) return CustomPaint(painter: desenho(id == 'calmo'), size: Size.infinite);
    final arte = Image.asset('assets/perfil/cenario_$id.webp', fit: BoxFit.cover, alignment: alinhamento, width: double.infinity, height: double.infinity, gaplessPlayback: true,
        errorBuilder: (_, __, ___) => CustomPaint(painter: desenho(false), size: Size.infinite));
    if (!esmaecer) return arte;
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, .1, .55, .95], colors: [Colors.transparent, Colors.white, Colors.white, Colors.transparent]).createShader(r),
      child: arte,
    );
  }
}

/// O cenário inteiro na largura que tiver, com o rosto no meio (na escolha, na Loja e no perfil visto pelos outros).
class MiniCenario extends StatelessWidget {
  const MiniCenario(this.id, {super.key, this.cfg = personagemPadrao, this.rosto});
  final String id;
  final Map<String, String> cfg;

  /// No lugar do medalhão com o rosto de [cfg].
  final Widget? rosto;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, c) {
        final v = c.maxWidth / 1125;
        return ClipRect(
          child: OverflowBox(
            minHeight: 675 * v,
            maxHeight: 675 * v,
            child: Stack(alignment: Alignment.center, children: [
              Positioned.fill(child: CenarioPerfil(id, desenho: (calmo) => FundoPalco(v, calmo: calmo))),
              rosto ??
                  AroVip(de: cfg, child: Container(
                    width: 400 * v,
                    height: 400 * v,
                    padding: EdgeInsets.all(14 * v),
                    decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [ouroClaro, ouroEscuro])),
                    child: ClipOval(child: ColoredBox(color: const Color(0xFF13306E), child: PersonagemFigura(cfg: cfg, tamanho: 372 * v, busto: true))),
                  )),
            ]),
          ),
        );
      });
}

/// O avatar salvo por último neste aparelho: as telas trocam na hora, sem mostrar o antigo enquanto o servidor responde.
final avatarSalvo = ValueNotifier<Map<String, dynamic>?>(null);

/// Salva o avatar no servidor e avisa as telas.
Future<void> salvarPersonagem(Api api, Map<String, String> cfg) async {
  final r = await api.post('/perfil/personagem', {'personagem': cfg});
  avatarSalvo.value = {...(r['personagem'] as Map?)?.cast<String, dynamic>() ?? cfg};
}

/// A folha do lápis: escolhe o cenário do perfil. A escolha já aparece no palco, atrás da folha, e só vale depois de salvar.
/// O que ainda não é da pessoa também dá para testar: a barra de baixo mostra o preço, e fechar sem comprar volta ao dela.
Future<void> escolherCenario(BuildContext context, Api api,
    {required List<Map<String, dynamic>> itens, required Map<String, String> cfg, required String Function() atual, required bool Function(Map<String, dynamic>) livre, required void Function(String) aoEscolher, required void Function(String) aoErro}) async {
  final altura = MediaQuery.sizeOf(context).height * .52;
  var lista = seusPrimeiro(itens, livre), meu = atual();
  Map<String, dynamic>? teste;
  if (lista.where((i) => i['id'] == meu).firstOrNull case final it? when !livre(it)) teste = it; // já estava testando
  if (teste != null) meu = '${lista.firstWhere((i) => i['id'] == personagemPadrao['cenario'], orElse: () => lista.first)['id']}';
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x33000000),
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 520),
    builder: (ctx) => MediaQuery.withNoTextScaling(
      child: LayoutBuilder(builder: (_, c) {
        final u = c.maxWidth / 1125;
        return StatefulBuilder(builder: (ctx, muda) {
          void escolhe(Map<String, dynamic> it) {
            aoEscolher('${it['id']}');
            muda(() => livre(it) ? (teste, meu) = (null, '${it['id']}') : teste = it);
          }

          Future<void> compra(Map<String, dynamic> it) async {
            try {
              if (!await comprarPeca(ctx, api, 'cenario', it, cfg: {...cfg, 'cenario': '${it['id']}'})) return;
            } catch (e) {
              if (ctx.mounted) Navigator.of(ctx).pop(); // o aviso aparece na tela, que fica atrás da folha
              return aoErro('$e');
            }
            lista = seusPrimeiro(itens, livre);
            if (ctx.mounted) escolhe(it);
          }

          return Container(
            height: altura,
            decoration: BoxDecoration(
              color: const Color(0xFF0F1F33),
              borderRadius: BorderRadius.vertical(top: Radius.circular(40 * u)),
              border: Border(top: BorderSide(color: ouroMedio, width: 5 * u)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: EdgeInsets.fromLTRB(43 * u, 30 * u, 30 * u, 16 * u),
                child: Row(children: [
                  Expanded(child: Align(alignment: Alignment.centerLeft, child: FittedBox(fit: BoxFit.scaleDown, child: TextoOuro('CENÁRIO DO PERFIL', tam: 44 * u)))),
                  BotaoRedondo(key: const Key('cenario_fechar'), u: u * 84 / 98, icone: Icons.close_rounded, rotulo: 'Fechar', aoTocar: () => Navigator.of(ctx).pop()),
                ]),
              ),
              Expanded(
                child: GridView.count(
                  padding: EdgeInsets.fromLTRB(43 * u, 8 * u, 43 * u, 40 * u + (teste == null ? MediaQuery.paddingOf(ctx).bottom : 0)),
                  crossAxisCount: 2,
                  mainAxisSpacing: 28 * u,
                  crossAxisSpacing: 28 * u,
                  childAspectRatio: 505 / 385,
                  children: [
                    for (final it in lista)
                      CartaoCenario(
                        key: ValueKey('opcao_cenario_${it['id']}'),
                        u: u,
                        nome: '${it['nome']}',
                        preco: livre(it) ? null : it['so_liga'] != null ? 'Liga ${it['so_liga']}' : '${it['preco_tc']} TC',
                        escolhido: atual() == it['id'],
                        aoTocar: () => escolhe(it),
                        child: MiniCenario('${it['id']}', rosto: const SizedBox.shrink()),
                      ),
                  ],
                ),
              ),
              if (teste case final it?)
                Padding(
                  padding: EdgeInsets.fromLTRB(43 * u, 18 * u, 43 * u, 24 * u + MediaQuery.paddingOf(ctx).bottom),
                  child: BarraTeste(u: u, item: it, aoComprar: () => compra(it), aoTirar: () => escolhe(lista.firstWhere((i) => i['id'] == meu, orElse: () => lista.first))),
                ),
            ]),
          );
        });
      }),
    ),
  );
  if (teste != null) aoEscolher(meu);
}
