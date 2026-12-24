// Personagem do jogador (avatar montado em camadas). O servidor guarda só a CONFIGURAÇÃO (ids das peças e cores: personagem.py);
// aqui o app monta a imagem. Estilo "Adventurer" de Lisa Wischofsky (licença CC BY 4.0, crédito na tela Sobre): as peças em SVG
// ficam em assets/personagem/adventurer.json (gerado por tools/exportar_adventurer.mjs), com marcadores {{pele}} e {{cabelo}}.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_svg/flutter_svg.dart';

const creditoPersonagem = 'Personagens: estilo "Adventurer" de Lisa Wischofsky (CC BY 4.0), via DiceBear.';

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
};

Map<String, String> personagemDe(Object? x) {
  final m = <String, String>{...personagemPadrao};
  if (x is Map) {
    for (final k in personagemPadrao.keys) {
      final v = x[k];
      if (v is String && v.isNotEmpty) m[k] = v;
    }
    if (x['vip'] is String) m['vip'] = x['vip'] as String; // borda do Passe Premium (aro_vip.dart)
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
  final brinco = _cabeloSemBrinco.contains(c['cabelo']) ? '' : pecaOuLoja('earrings', c['brinco']);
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
  return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 762 762" fill="none">$corpo</svg>'
      .replaceAll('{{pele}}', '#${coresPele[c['pele']] ?? coresPele['pele3']}')
      .replaceAll('{{cabelo}}', '#${coresCabelo[c['cor_cabelo']] ?? coresCabelo['castanho_esc']}');
}

/// O personagem montado. Use em qualquer lugar (perfil, ranking, clã...): `PersonagemFigura(cfg: ..., tamanho: 48)`.
class PersonagemFigura extends StatelessWidget {
  const PersonagemFigura({super.key, required this.cfg, this.tamanho = 120, this.busto = false});
  final Map<String, String> cfg;
  final double tamanho;

  /// true = enquadrado para ícones redondos (listas, ranking): aproxima um pouco o rosto e pinta o fundo escolhido pelo jogador.
  final bool busto;

  @override
  Widget build(BuildContext context) {
    final pronto = PecasPersonagem.prontas;
    Widget desenho(Map<String, Map<String, String>> p) => SvgPicture.string(svgPersonagem(cfg, p), width: tamanho, height: tamanho);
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
      child: busto ? ClipRect(child: Transform.scale(scale: 1.15, child: filho)) : filho,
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
