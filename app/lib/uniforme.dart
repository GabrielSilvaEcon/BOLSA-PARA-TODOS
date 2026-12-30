import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'personagem/personagem.dart' show personagemDe;

part 'corpo_mulher.dart';

/// O dourado da jaqueta do Passe Premium: em vez de uma cor só, [tingir] pinta com brilho de metal.
const _ouroMetal = 0xF2B632;

/// Do vinco ao reflexo: (claridade da arte, r, g, b).
const _metal = [(0, 58, 28, 4), (150, 158, 92, 12), (256, 238, 172, 38), (330, 255, 214, 92), (430, 255, 246, 196)];

/// As cores do uniforme (os mesmos ids do servidor, personagem.py). A cor que o app não conhece, ou "original", é a da arte.
const coresUniforme = {
  'jaqueta': {'vermelho': 0xC8283A, 'verde': 0x1B8A50, 'roxo': 0x7340B8, 'rosa': 0xE2558F, 'laranja': 0xE87420, 'turquesa': 0x18A3A8, 'preto': 0x33363F, 'branco': 0xEDEEF3, 'ouro': 0xF2B632},
  'calca': {'marinho': 0x26407E, 'cinza': 0x7E8694, 'caqui': 0xA98C60, 'vinho': 0x7E2238, 'roxo': 0x54358A, 'verde': 0x4E6440, 'branco': 0xE6E3DA},
  'tenis': {'vermelho': 0xE2434B, 'azul': 0x4AA3F0, 'verde': 0x4CC47E, 'rosa': 0xF58CB8, 'laranja': 0xFF8A2B, 'ouro': 0xF6CB55, 'preto': 0x4A4E59},
};

/// Uma arte do corpo feminino na caixa da arte masculina de mesmo nome (pode passar dela): o lugar da imagem e o centro e o raio do rosto.
class CorpoEla {
  const CorpoEla(this.onde, this.rosto, this.raio);
  final Rect onde;
  final Offset rosto;
  final double raio;
}

/// Uma folha do corpo feminino: o lugar de um quadro na caixa do movimento, o rosto em cada quadro e as alturas da cintura e do tornozelo no quadro.
class FolhaEla {
  const FolhaEla(this.onde, this.rostos, this.raio, this.cintura, this.tornozelo);
  final Rect onde;
  final List<Offset> rostos;
  final double raio, cintura, tornozelo;
}

/// O avatar usa o corpo feminino?
bool ehEla(Object? avatar) => configDoAvatar(avatar)['corpo'] == 'feminino';

/// As medidas do corpo feminino para [arte], ou null se o avatar usa o masculino.
CorpoEla? corpoEla(String arte, Object? avatar) => ehEla(avatar) ? _ela[arte] : null;

/// As peças de [avatar] ("pg:{...}" ou a própria configuração).
Map<String, String> configDoAvatar(Object? avatar) {
  Object? m = avatar;
  if (m is String) {
    try {
      m = m.startsWith('pg:') ? jsonDecode(m.substring(3)) : null;
    } catch (_) {
      m = null;
    }
  }
  return personagemDe(m);
}

/// As cores que o avatar veste, na ordem jaqueta, calça e tênis; null = a original.
List<int?> _coresDe(Map<String, String> c) => [for (final MapEntry(:key, :value) in coresUniforme.entries) value[c[key]]];

/// A arte do corpo ([arte] = "resultado/danca4") com o corpo e o uniforme de [avatar] ("pg:{...}" ou a configuração). No uniforme original é a própria arte.
ImageProvider arteCorpo(String arte, Object? avatar) {
  final cfg = configDoAvatar(avatar), c = _coresDe(cfg);
  if (cfg['corpo'] == 'feminino') arte = 'mulher/${arte.split('/').last}';
  return c.every((x) => x == null) ? AssetImage('assets/$arte.webp') : _ArteTingida(arte, c[0], c[1], c[2]);
}

/// A imagem do corpo numa caixa em que a arte masculina ocupa [ele]; [k] = pontos de tela por ponto da arte. Vai dentro de um Stack.
Widget camadaCorpo(String arte, Object? avatar, Rect ele, double k) {
  final r = corpoEla(arte, avatar)?.onde ?? ele;
  return Positioned(
    left: r.left * k,
    top: r.top * k,
    width: r.width * k,
    height: r.height * k,
    child: Image(image: arteCorpo(arte, avatar), gaplessPlayback: true, fit: BoxFit.fill, filterQuality: FilterQuality.medium),
  );
}

/// A arte pintada uma vez só; quem guarda e descarta é o cache de imagens do Flutter.
@immutable
class _ArteTingida extends ImageProvider<_ArteTingida> {
  const _ArteTingida(this.arte, this.jaqueta, this.calca, this.tenis);
  final String arte;
  final int? jaqueta, calca, tenis;

  @override
  Future<_ArteTingida> obtainKey(ImageConfiguration c) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_ArteTingida k, ImageDecoderCallback decode) => OneFrameImageStreamCompleter(_pinta());

  Future<ImageInfo> _pinta() async {
    final l = await Future.wait([_abre('assets/$arte.webp'), _abre('assets/uniforme/${arte.startsWith('mulher/') ? 'mulher_' : ''}${arte.split('/').last}.webp')]);
    final arteImg = l[0], mascara = l[1];
    try {
      final b = await Future.wait([for (final i in l) i.toByteData(format: ui.ImageByteFormat.rawStraightRgba)]);
      final px = await compute(tingir, (arte: b[0]!.buffer.asUint8List(), mascara: b[1]!.buffer.asUint8List(), larg: arteImg.width, alt: arteImg.height, largM: mascara.width, altM: mascara.height, cores: [jaqueta, calca, tenis]));
      final pronta = Completer<ui.Image>();
      ui.decodeImageFromPixels(px, arteImg.width, arteImg.height, ui.PixelFormat.rgba8888, pronta.complete);
      return ImageInfo(image: await pronta.future, debugLabel: 'uniforme $arte');
    } catch (_) {
      return ImageInfo(image: arteImg.clone()); // sem memória para pintar: melhor o uniforme original do que ninguém na tela
    } finally {
      arteImg.dispose();
      mascara.dispose();
    }
  }

  static Future<ui.Image> _abre(String a) async {
    final c = await ui.instantiateImageCodecFromBuffer(await rootBundle.loadBuffer(a));
    try {
      return (await c.getNextFrame()).image;
    } finally {
      c.dispose();
    }
  }

  @override
  bool operator ==(Object o) => o is _ArteTingida && o.arte == arte && o.jaqueta == jaqueta && o.calca == calca && o.tenis == tenis;
  @override
  int get hashCode => Object.hash(arte, jaqueta, calca, tenis);
}

typedef Tinta = ({Uint8List arte, Uint8List mascara, int larg, int alt, int largM, int altM, List<int?> cores});

/// Troca a cor de cada peça e devolve os pontos já multiplicados pela transparência. A máscara tem metade do tamanho: R = jaqueta, G = calça, B = tênis.
/// O sombreado vem do claro e escuro da própria arte; o dourado, o zíper e as luzes do golpe ficam como são.
Uint8List tingir(Tinta t) {
  final a = t.arte, m = t.mascara, out = Uint8List(a.length);
  // brilho normal de cada peça na arte, em 0..255
  const base = [50, 38, 224];
  int rampa(int x, int de, int ate) => x <= de ? 0 : (x >= ate ? 256 : (x - de) * 256 ~/ (ate - de));
  for (var y = 0; y < t.alt; y++) {
    final ym = min(y * t.altM ~/ t.alt, t.altM - 1) * t.largM;
    for (var x = 0; x < t.larg; x++) {
      final i = (y * t.larg + x) * 4, al = a[i + 3];
      if (al == 0) continue;
      var r = a[i], g = a[i + 1], b = a[i + 2];
      final int xm = min<int>(x * t.largM ~/ t.larg, t.largM - 1), j = (ym + xm) * 4, luz = (r * 77 + g * 151 + b * 28) >> 8, limpo = 256 - rampa(r - b, 31, 71);
      final r0 = r, g0 = g, b0 = b;
      for (var k = 0; k < 3; k++) {
        final cor = t.cores[k];
        if (cor == null || m[j + k] < 4) continue;
        var w = m[j + k] * limpo ~/ 255;
        if (k < 2) w = w * (256 - rampa(luz, 92, 128)) >> 8;
        if (k == 0 && cor == _ouroMetal) {
          // reflexos largos em diagonal, como tecido metalizado, por cima do sombreado da arte
          final onda = sin((x * .8 + y) * 6.2832 / 150), claro = luz * 256 / base[k], c = (claro * 1.02 + (onda > 0 ? 105 : 45) * onda * min(1, claro / 200)).clamp(0, 429); // o contorno preto continua preto
          var q = 1;
          while (c >= _metal[q].$1) {
            q++;
          }
          final p = _metal[q - 1], n = _metal[q], f = (c - p.$1) / (n.$1 - p.$1);
          r += ((p.$2 + (n.$2 - p.$2) * f).round() - r0) * w ~/ 256;
          g += ((p.$3 + (n.$3 - p.$3) * f).round() - g0) * w ~/ 256;
          b += ((p.$4 + (n.$4 - p.$4) * f).round() - b0) * w ~/ 256;
          continue;
        }
        final s = min(luz * 256 ~/ base[k], 320);
        r += (min(((cor >> 16) & 255) * s >> 8, 255) - r0) * w ~/ 256;
        g += (min(((cor >> 8) & 255) * s >> 8, 255) - g0) * w ~/ 256;
        b += (min((cor & 255) * s >> 8, 255) - b0) * w ~/ 256;
      }
      out[i] = max(0, min(r, 255)) * al ~/ 255;
      out[i + 1] = max(0, min(g, 255)) * al ~/ 255;
      out[i + 2] = max(0, min(b, 255)) * al ~/ 255;
      out[i + 3] = al;
    }
  }
  return out;
}

/// Uma peça do uniforme sozinha (cartão do editor e da Loja), recortada do corpo em pé (corpo_pe: o último quadro da folha "triste").
class PecaUniforme extends StatelessWidget {
  const PecaUniforme(this.campo, this.id, {super.key, this.corpo});
  final String campo, id;
  final String? corpo;

  static const _arte = Size(228, 388);
  static const _recorte = {'jaqueta': Rect.fromLTRB(0, 0, 228, 246), 'calca': Rect.fromLTRB(24, 164, 214, 336), 'tenis': Rect.fromLTRB(8, 306, 228, 388), 'corpo': Rect.fromLTRB(0, 0, 228, 388)};

  @override
  Widget build(BuildContext context) {
    final r = _recorte[campo]!;
    return Center(
      child: AspectRatio(
        aspectRatio: r.width / r.height,
        child: LayoutBuilder(builder: (_, z) {
          final k = z.maxWidth / r.width;
          return ClipRect(
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned(
                left: -r.left * k,
                top: -r.top * k,
                width: _arte.width * k,
                height: _arte.height * k,
                child: Image(image: arteCorpo('resultado/corpo_pe', {'corpo': corpo, campo: id}), fit: BoxFit.fill, filterQuality: FilterQuality.medium, gaplessPlayback: true),
              ),
            ]),
          );
        }),
      ),
    );
  }
}
