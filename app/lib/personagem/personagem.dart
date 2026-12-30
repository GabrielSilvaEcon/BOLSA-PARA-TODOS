// Personagem do jogador (avatar montado em camadas). O servidor guarda só a CONFIGURAÇÃO (ids das peças e cores: personagem.py);
// aqui o app monta a imagem. Estilo "Adventurer" de Lisa Wischofsky (licença CC BY 4.0, crédito no fim do editor de avatar): as peças em SVG
// ficam em assets/personagem/adventurer.json (gerado por tools/exportar_adventurer.mjs), com marcadores {{pele}} e {{cabelo}}.
import 'dart:convert';

import 'package:flutter/material.dart' hide Text;

import '../idioma/pecas.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_svg/flutter_svg.dart';

import '../uniforme.dart' show PecaUniforme, coresUniforme;

/// A licença pede o nome de quem criou, o endereço dela e o aviso de que mudamos as peças.
const creditoPersonagem = 'Personagens: estilo "Adventurer" de Lisa Wischofsky, via DiceBear, com alterações nossas. Licença CC BY 4.0: toque para ler.';
final licencaPersonagem = Uri.parse('https://creativecommons.org/licenses/by/4.0/');

/// Cores do catálogo (as mesmas do servidor), para desenhar sem depender da rede.
const coresPele = {'pele1': 'f6d7c3', 'pele2': 'f2d3b1', 'pele3': 'ecad80', 'pele4': 'd49a6a', 'pele5': 'b87445', 'pele6': '9e5622', 'pele7': '763900', 'pele8': '4a2a18'};
const coresCabelo = {
  'preto': '0e0e0e', 'castanho_esc': '562306', 'castanho': '6a4e35', 'castanho_cl': '796a45', 'ruivo': 'cb6820', 'ruivo_esc': 'ac6511', 'vermelho': 'ab2a18',
  'loiro_esc': 'b9a05f', 'loiro': 'e5d7a3', 'grisalho': 'afafaf', 'verde': '3eac2c', 'azul': '85c2c6', 'rosa': 'dba3be', 'roxo': '592454', 'platinado': 'f2efe6', 'azul_eletrico': '1f6fe5', 'rosa_choque': 'e8387a', 'laranja_neon': 'ff7a1a', 'turquesa': '18c7b5',
};

/// Fundos do círculo atrás do rosto (os mesmos do servidor).
const coresFundo = {
  'ouro': 'ddae50', 'ceu': '7cc8f5', 'gelo': 'dce6f0', 'alta': '4cc47e', 'baixa': 'eb6a60', 'laranja': 'ffa04d', 'sol': 'ffd95a', 'menta': '8fe8d0', 'rosa': 'ff9fc6', 'roxo': 'a77bea',
  'noite': '1c3a66', 'grafite': '4a5263',
};

/// O degradê do fundo escolhido, ou null para a tela usar o dela. No automático, pele escura ganha azul-claro, para o rosto não sumir.
List<Color>? fundoDe(Map<String, String> c) {
  var f = c['fundo'] ?? 'auto';
  if (f == 'auto') f = const {'pele6', 'pele7', 'pele8'}.contains(c['pele']) ? 'ceu' : '';
  final h = coresFundo[f];
  if (h == null) return null;
  final cor = Color(int.parse('FF$h', radix: 16));
  return [Color.lerp(cor, Colors.white, .28)!, cor, Color.lerp(cor, Colors.black, .2)!];
}

const personagemPadrao = <String, String>{
  'pele': 'pele3', 'cabelo': 'short04', 'cor_cabelo': 'castanho_esc', 'olhos': 'variant12', 'sobrancelhas': 'variant03', 'boca': 'variant23',
  'detalhe': 'nenhum', 'oculos': 'nenhum', 'brinco': 'nenhum', 'chapeu': 'nenhum', 'piercing': 'nenhum',
  'barba': 'nenhum', 'fundo': 'auto', 'cenario': 'alta',
  'corpo': 'masculino', 'jaqueta': 'original', 'calca': 'original', 'tenis': 'original',
};

Map<String, String> personagemDe(Object? x) {
  final m = <String, String>{...personagemPadrao};
  if (x is Map) {
    for (final k in personagemPadrao.keys) {
      final v = x[k];
      if (v is String && v.isNotEmpty) m[k] = v;
    }
  }
  return m;
}

/// Peças SVG carregadas uma vez só.
class PecasPersonagem {
  static Map<String, Map<String, String>>? _pecas;
  static Future<Map<String, Map<String, String>>>? _carga;

  static Future<Map<String, Map<String, String>>> carregar() => _carga ??= rootBundle.loadString('assets/personagem/adventurer.json').then((s) {
        final j = jsonDecode(s) as Map<String, dynamic>;
        return _pecas = {for (final e in j.entries) e.key: (e.value as Map).cast<String, String>()};
      });

  static Map<String, Map<String, String>>? get prontas => _pecas;

  /// Usado em testes para não depender do arquivo.
  static void definir(Map<String, Map<String, String>> p) {
    _pecas = p;
    _carga = Future.value(p);
  }
}

// cabelos que escondem a orelha (o pacote some com o brinco nesses)
const _cabeloSemBrinco = {'long01', 'long04', 'long05', 'long06', 'long20', 'long22', 'long24', 'long26'};

/// Monta o SVG da configuração (mesma ordem de camadas do pacote original).
String svgPersonagem(Map<String, String> c, Map<String, Map<String, String>> p) {
  String peca(String grupo, String? id) => (id == null || id == 'nenhum' || id == 'careca') ? '' : (p[grupo]?[id] ?? '');
  String g(String s) => s.isEmpty ? '' : '<g transform="translate(-161 -83)">$s</g>';
  String pecaOuLoja(String grupo, String? id) => (p[grupo]?.containsKey(id) ?? false) ? g(peca(grupo, id)) : peca('loja', id); // do pacote (deslocada) ou desenhada para o jogo
  final liga = c['chapeu'], corte = p['liga_corte']?[liga]; // peça de liga: a arte vai por cima (PersonagemFigura); aqui só some o cabelo que sairia por fora dela
  final brinco = _cabeloSemBrinco.contains(c['cabelo']) || (p['liga_sem_brinco']?.containsKey(liga) ?? false) ? '' : pecaOuLoja('earrings', c['brinco']);
  final corpo = [
    peca('base', 'default'),
    peca('loja', c['barba']),
    g(peca('eyes', c['olhos'])),
    g(peca('eyebrows', c['sobrancelhas'])),
    g(peca('mouth', c['boca'])),
    pecaOuLoja('features', c['detalhe']),
    pecaOuLoja('glasses', c['oculos']),
    peca('loja', c['piercing']),
    g(peca('hair', c['cabelo'])),
    peca('loja', c['chapeu']),
    brinco,
  ].join();
  return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 762 762" fill="none">${corte == null ? corpo : '<defs><clipPath id="corte"><path d="$corte"/></clipPath></defs><g clip-path="url(#corte)">$corpo</g>'}</svg>'
      .replaceAll('{{pele}}', '#${coresPele[c['pele']] ?? coresPele['pele3']}')
      .replaceAll('{{cabelo}}', '#${coresCabelo[c['cor_cabelo']] ?? coresCabelo['castanho_esc']}');
}

/// O personagem montado. Use em qualquer lugar (perfil, ranking, clã...): `PersonagemFigura(cfg: ..., tamanho: 48)`.
class PersonagemFigura extends StatelessWidget {
  const PersonagemFigura({super.key, required this.cfg, this.tamanho = 120, this.busto = false, this.cabe = false, this.disco = false});
  final Map<String, String> cfg;
  final double tamanho;

  /// true = enquadrado para ícones redondos (listas, ranking): aproxima um pouco o rosto e pinta o fundo escolhido pelo jogador.
  final bool busto;

  /// true = a peça da cabeça tem de caber inteira no quadrado (cartões da coleção e da Loja). Só muda as peças das ligas, que passam do topo.
  final bool cabe;

  /// true = mostra o fundo do avatar num círculo atrás do rosto (quando o item é o próprio fundo).
  final bool disco;

  @override
  Widget build(BuildContext context) {
    if (disco) {
      return SizedBox.square(
        dimension: tamanho,
        child: Stack(alignment: Alignment.center, children: [
          FractionallySizedBox(widthFactor: .92, heightFactor: .92, child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: fundoDe(cfg) ?? const [Color(0xFFF5C951), Color(0xFFD18A25)])))),
          PersonagemFigura(cfg: cfg, tamanho: tamanho * .8, cabe: true),
        ]),
      );
    }
    final pronto = PecasPersonagem.prontas;
    final enquadra = busto || cabe;
    // cabelos compridos passam do quadro do rosto: só o ícone redondo corta; sobre o corpo eles aparecem inteiros
    // as peças das ligas são arte, não SVG: o fundo dela atrás da cabeça, o rosto no meio e a frente por cima, nas medidas do adventurer.json
    Widget desenho(Map<String, Map<String, String>> p) {
      final id = cfg['chapeu'], lugar = p['liga_lugar']?[id];
      if (lugar == null) return Transform.scale(scale: busto ? 1.15 : 1, child: SvgPicture.string(svgPersonagem(cfg, p), width: tamanho, height: tamanho, allowDrawingOutsideViewBox: !busto));
      List<double> medidas(String s) => [for (final v in s.split(' ')) double.parse(v)];
      final l = medidas(lugar), q = enquadra ? medidas(p['liga_busto']![id]!) : const [0.0, 0.0, 762.0], k = tamanho / q[2];
      Widget arte(String n) => Positioned(
            left: (l[0] - q[0]) * k,
            top: (l[1] - q[1]) * k,
            width: l[2] * k,
            height: l[3] * k,
            child: Image.asset('assets/personagem/$n.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium, gaplessPlayback: true, excludeFromSemantics: true),
          );
      return SizedBox.square(
        dimension: tamanho,
        child: Stack(clipBehavior: Clip.none, children: [
          if (p['liga_fundo']?.containsKey(id) ?? false) arte('${id}_fundo'),
          Positioned(left: -q[0] * k, top: -q[1] * k, width: 762 * k, height: 762 * k, child: SvgPicture.string(svgPersonagem(cfg, p), width: 762 * k, height: 762 * k, allowDrawingOutsideViewBox: !busto)),
          arte(id!),
        ]),
      );
    }

    final filho = pronto != null
        ? desenho(pronto)
        : FutureBuilder(
            future: PecasPersonagem.carregar(),
            builder: (_, s) => s.hasData ? desenho(s.data!) : const SizedBox.shrink(),
          );
    final fundo = busto ? fundoDe(cfg) : null;
    return Container(
      width: tamanho,
      height: tamanho,
      decoration: fundo == null ? null : BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: fundo)),
      child: busto ? ClipRect(child: filho) : filho,
    );
  }
}

/// Como se ganha o visual de uma liga. Todo mundo começa na Sardinha: a peça dela vem no primeiro prêmio do caminho.
String comoGanhaLiga(Object? liga) => liga == 'Sardinha' ? 'Junte 100 troféus e resgate no caminho das ligas.' : 'Chegue à Liga $liga e resgate no caminho das ligas.';

/// Só a peça de cabeça de uma liga, sem o rosto (caminho das ligas).
class PecaDaLiga extends StatelessWidget {
  const PecaDaLiga(this.id, {super.key});
  final String id;
  static const _comFundo = {'liga_espada', 'liga_tubarao', 'liga_orca', 'liga_baleia'};

  @override
  Widget build(BuildContext context) => FittedBox(
        child: Stack(children: [
          for (final n in [if (_comFundo.contains(id)) '${id}_fundo', id]) Image.asset('assets/personagem/$n.webp', filterQuality: FilterQuality.medium, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
        ]),
      );
}

/// Só a peça, sem o rosto (editor, Loja, Coleção, prêmios). O enquadramento de cada uma é medido por tools/medir_pecas.mjs.
/// [cfg] dá a cor do cabelo e o tom de pele da pessoa. [disco] põe a luz clara atrás: sem ela, o que é preto some no azul.
class PecaSozinha extends StatelessWidget {
  const PecaSozinha(this.campo, this.id, {super.key, this.cfg = personagemPadrao, this.disco = false});
  final String campo, id;
  final Map<String, String> cfg;
  final bool disco;

  static const _grupo = {'cabelo': 'hair', 'olhos': 'eyes', 'sobrancelhas': 'eyebrows', 'boca': 'mouth', 'detalhe': 'features', 'oculos': 'glasses', 'brinco': 'earrings'};

  Widget _desenho(Map<String, Map<String, String>> p) {
    if (campo == 'cor_cabelo') return PecaSozinha('cabelo', cfg['cabelo'] == 'careca' ? personagemPadrao['cabelo']! : cfg['cabelo']!, cfg: {...cfg, 'cor_cabelo': id});
    if (p['liga_lugar']?.containsKey(id) ?? false) return PecaDaLiga(id);
    final q = p['so_peca']?['$campo/$id']?.split(' ');
    if (q == null) return const FittedBox(child: Icon(Icons.block_rounded, color: Color(0xB3FFFFFF))); // "nenhum", careca ou uma peça que este app ainda não tem
    final doPacote = p[_grupo[campo]]?[id], s = doPacote == null ? p['loja']![id]! : '<g transform="translate(-161 -83)">$doPacote</g>';
    return SvgPicture.string('<svg xmlns="http://www.w3.org/2000/svg" viewBox="${q[0]} ${q[1]} ${q[2]} ${q[2]}" fill="none">$s</svg>'
        .replaceAll('{{pele}}', '#${coresPele[cfg['pele']] ?? coresPele['pele3']}')
        .replaceAll('{{cabelo}}', '#${coresCabelo[cfg['cor_cabelo']] ?? coresCabelo['castanho_esc']}'));
  }

  @override
  Widget build(BuildContext context) {
    if (campo == 'corpo' || coresUniforme.containsKey(campo)) return PecaUniforme(campo, id, corpo: cfg['corpo']);
    if (campo == 'fundo' || campo == 'pele') {
      final tom = Color(int.parse('FF${coresPele[id] ?? coresPele['pele3']}', radix: 16));
      return FractionallySizedBox(
        widthFactor: .86,
        heightFactor: .86,
        child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: campo == 'pele' ? [Color.lerp(tom, Colors.white, .12)!, tom] : fundoDe({...cfg, 'fundo': id}) ?? const [Color(0xFFF5C951), Color(0xFFE9AE39), Color(0xFFD18A25)]))),
      );
    }
    final p = PecasPersonagem.prontas;
    final peca = p != null ? _desenho(p) : FutureBuilder(future: PecasPersonagem.carregar(), builder: (_, s) => s.hasData ? _desenho(s.data!) : const SizedBox.shrink());
    if (!disco || id == 'nenhum' || id == 'careca') return peca;
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: RadialGradient(radius: .5, colors: [Color(0xFF9AD0F2), Color(0xFF6FB2E0), Color(0x006FB2E0)], stops: [0, .62, 1])),
      child: FractionallySizedBox(widthFactor: .86, heightFactor: .86, child: peca),
    );
  }
}

/// O jogador que ainda não criou o avatar: a sombra de um rosto com um "?".
class RostoSombra extends StatelessWidget {
  const RostoSombra({super.key, this.busto = true});
  final bool busto;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, c) {
        final l = c.biggest.shortestSide.isFinite ? c.biggest.shortestSide : 48.0;
        return Center(
          child: SizedBox.square(
            dimension: l,
            child: Stack(alignment: Alignment.center, children: [
              // preto por cima do desenho: sobra só o contorno do rosto
              ColorFiltered(colorFilter: const ColorFilter.mode(Color(0xFF0B1426), BlendMode.srcATop), child: PersonagemFigura(cfg: personagemPadrao, tamanho: l, busto: busto)),
              Align(alignment: const Alignment(0, .18), child: Text('?', textScaler: TextScaler.noScaling, style: TextStyle(fontFamily: 'Barlow', fontWeight: FontWeight.w800, fontSize: l * .5, height: 1, color: const Color(0xFFF2D08A)))),
            ]),
          ),
        );
      });
}
