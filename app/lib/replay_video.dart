import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Semantics, Text;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_quick_video_encoder/flutter_quick_video_encoder.dart';

import 'api.dart' show motivoDoServidor;
import 'aviso.dart';
import 'compartilhar.dart';
import 'convite.dart';
import 'idioma/pecas.dart';
import 'pecas_ouro.dart';
import 'perfil_pecas.dart' show rubik;
import 'replay.dart';
import 'visual_batalha.dart';

/// Quem monta o arquivo do vídeo. Os testes trocam por um falso.
class GravadorVideo {
  const GravadorVideo();
  Future<String> abrir(int largura, int altura, int fps) async {
    final f = '${Directory.systemTemp.path}/replay_tickerhunters.mp4';
    await FlutterQuickVideoEncoder.setLogLevel(LogLevel.none);
    await FlutterQuickVideoEncoder.setup(
        width: largura, height: altura, fps: fps, videoBitrate: 4500000, profileLevel: ProfileLevel.any, audioChannels: 0, audioBitrate: 0, sampleRate: 0, filepath: f);
    return f;
  }

  Future<void> quadro(Uint8List rgba) => FlutterQuickVideoEncoder.appendVideoFrame(rgba);
  Future<void> fechar() => FlutterQuickVideoEncoder.finish();
}

GravadorVideo gravadorVideo = const GravadorVideo();

/// Abre a tela que mostra o vídeo do replay e o compartilha.
Future<void> abrirVideoReplay(BuildContext context, DadosReplay d, {String titulo = '', String estado = '', Future<void> Function()? noCla}) =>
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => VideoReplayTela(d: d, titulo: titulo, estado: estado, noCla: noCla)));

/// Um quadro do vídeo em pé (1449 x 2576 pontos da arte): o replay inteiro e, no fim, o resultado com o convite.
/// Nada que identifique alguém: só "Eu" e "Rival".
class QuadroVideo extends StatelessWidget {
  const QuadroVideo({super.key, required this.d, required this.titulo, required this.estado, required this.t, required this.u});
  final DadosReplay d;
  final String titulo, estado;

  /// Segundos de vídeo.
  final double t, u;

  /// O gráfico anda até [replay]; o convite fecha o vídeo.
  static const replay = 11.0, dura = 14.5;

  @override
  Widget build(BuildContext context) {
    final fim = Curves.easeOut.transform(((t - replay - .6) / .5).clamp(0.0, 1.0)), salto = Curves.easeOutBack.transform(((t - replay - .7) / .6).clamp(0.0, 1.0));
    final pos = d.pos((t / replay).clamp(0.0, 1.0)), pct = d.placar(d.velas.length, true, null);
    Widget logo(double larg) => Image.asset('assets/resultado/logo_ouro.webp', width: larg * u, fit: BoxFit.contain, filterQuality: FilterQuality.medium, semanticLabel: 'TickerHunters');
    Widget frase(String s, double tam, {Color cor = Colors.white, double larg = 1280}) => SizedBox(
        width: larg * u, height: tam * 1.25 * u, child: FittedBox(fit: BoxFit.scaleDown, child: Text(s, maxLines: 1, style: rubik(tam * u, p: FontWeight.w700, cor: cor))));
    return SizedBox(
      width: 1449 * u,
      height: 2576 * u,
      child: MediaQuery.withNoTextScaling(
        child: DecoratedBox(
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF214A8B), Color(0xFF193876), Color(0xFF112D6C)])),
          child: Stack(children: [
            Positioned(left: 0, right: 0, top: 60 * u, child: Center(child: logo(400))),
            Positioned(left: 0, right: 0, top: 296 * u, child: Center(child: frase(titulo.isEmpty ? 'REPLAY DO DUELO' : 'REPLAY · $titulo', 74, cor: const Color(0xFFF5BF46)))),
            Positioned(left: 57 * u, top: 420 * u, width: 1336 * u, child: CenaReplay(d, pos, u: u, altGrafico: 1520 * u, anonimo: true)),
            Positioned(left: 0, right: 0, top: 2392 * u, child: Center(child: frase('Você teria comprado ou vendido?', 72))),
            if (fim > 0)
              Positioned.fill(
                child: Opacity(
                  opacity: fim,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(gradient: RadialGradient(center: Alignment(0, -.25), radius: 1.1, colors: [Color(0xF51E4B96), Color(0xFA112D6C)])),
                    child: Transform.scale(
                      scale: .7 + .3 * salto,
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        logo(900),
                        SizedBox(height: 120 * u),
                        if (estado.isNotEmpty) Image.asset('assets/resultado/t_$estado.webp', width: 900 * u, height: 380 * u, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
                        if (estado != 'derrota' && pct > 0) frase('+${pct.toStringAsFixed(2).replaceAll('.', ',')}%', 170, cor: const Color(0xFF45C07C)),
                        SizedBox(height: 110 * u),
                        frase(estado == 'vitoria' ? 'VOCÊ CONSEGUE ME VENCER?' : 'BORA PRA REVANCHE?', 92),
                        SizedBox(height: 70 * u),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(40 * u),
                            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF8DD8A), Color(0xFFE6A62F)]),
                            boxShadow: [BoxShadow(color: const Color(0x99040A14), blurRadius: 24 * u, offset: Offset(0, 12 * u))],
                          ),
                          child: Padding(padding: EdgeInsets.symmetric(horizontal: 70 * u, vertical: 34 * u), child: frase('JOGUE GRÁTIS', 100, cor: const Color(0xFF3A2506), larg: 760)),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Mostra o vídeo rodando e o grava, quadro por quadro, quando a pessoa pede para compartilhar.
class VideoReplayTela extends StatefulWidget {
  const VideoReplayTela({super.key, required this.d, this.titulo = '', this.estado = '', this.noCla});
  final DadosReplay d;
  final String titulo, estado;

  /// Manda o replay no chat do clã. Nulo: a partida não é um duelo do histórico.
  final Future<void> Function()? noCla;

  /// O vídeo sai em 720 x 1280.
  static const fps = 24, quadros = QuadroVideo.dura * fps;

  @override
  State<VideoReplayTela> createState() => _VideoReplayTelaState();
}

class _VideoReplayTelaState extends State<VideoReplayTela> with SingleTickerProviderStateMixin {
  static const _larg = 360.0, _alt = 640.0; // o quadro é sempre deste tamanho por dentro: a gravação não depende do aparelho
  final _foto = GlobalKey(), _t = ValueNotifier<double>(0);
  late final AnimationController _a = AnimationController(vsync: this, duration: Duration(milliseconds: (QuadroVideo.dura * 1000).round()))..addListener(() => _t.value = _a.value * QuadroVideo.dura);
  double? _feito; // 0 a 1 enquanto grava
  String? _pronto; // o vídeo já gravado: compartilhar de novo não grava outra vez

  @override
  void initState() {
    super.initState();
    _a.repeat();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // as artes do final e o fundo de batalha prontos antes: nenhum quadro sai sem eles
    if (visualBatalha.value.imagem case final String f) precacheImage(AssetImage(f, bundle: DefaultAssetBundle.of(context)), context);
    for (final a in ['logo_ouro', if (widget.estado.isNotEmpty) 't_${widget.estado}']) {
      precacheImage(AssetImage('assets/resultado/$a.webp', bundle: DefaultAssetBundle.of(context)), context);
    }
  }

  @override
  void dispose() {
    _a.dispose();
    _t.dispose();
    super.dispose();
  }

  Future<ui.Image> _fotografa(double t) async {
    _t.value = t;
    SchedulerBinding.instance.scheduleFrame();
    await SchedulerBinding.instance.endOfFrame;
    return (_foto.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
  }

  /// Grava o vídeo; devolve nulo se a pessoa saiu da tela no meio.
  Future<String?> _grava() async {
    final f = await gravadorVideo.abrir((_larg * 2).round(), (_alt * 2).round(), VideoReplayTela.fps);
    var fechado = false;
    try {
      for (var i = 0; i < VideoReplayTela.quadros; i++) {
        if (!mounted) return null;
        final img = await _fotografa(i / VideoReplayTela.fps);
        final b = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
        img.dispose();
        await gravadorVideo.quadro(b!.buffer.asUint8List());
        if (mounted) setState(() => _feito = (i + 1) / VideoReplayTela.quadros);
      }
      fechado = true;
      await gravadorVideo.fechar();
      return f;
    } finally {
      if (!fechado) await gravadorVideo.fechar().catchError((_) {}); // solta o gravador do aparelho
    }
  }

  bool _mandando = false, _mandado = false;

  Future<void> _mandaNoCla() async {
    if (_mandando || _mandado) return;
    setState(() => _mandando = true);
    try {
      await widget.noCla!();
      _mandado = true;
      if (mounted) avisar(context, 'Replay enviado no chat do clã!', tom: TomAviso.bom, embaixo: 100);
    } catch (e) {
      if (mounted) avisar(context, motivoDoServidor(e) ?? 'Não consegui mandar agora. Tente de novo.', tom: TomAviso.erro, embaixo: 100);
    } finally {
      if (mounted) setState(() => _mandando = false);
    }
  }

  Future<void> _compartilha() async {
    if (_feito != null) return;
    final texto = textoDoReplay(estado: widget.estado, ativo: widget.titulo, pct: widget.d.placar(widget.d.velas.length, true, null));
    _a.stop();
    setState(() => _feito = 0);
    try {
      try {
        _pronto ??= await _grava();
      } catch (_) {
        // aparelho que não grava vídeo: vai a imagem do resultado
        if (!mounted) return;
        final img = await _fotografa(QuadroVideo.dura);
        final png = (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
        img.dispose();
        if (mounted) await enviarComTexto(context, texto, () => compartilharPng(png, texto));
        return;
      }
      if (mounted && _pronto != null) await enviarComTexto(context, texto, () => compartilharVideo(_pronto!, texto));
    } catch (_) {
      if (mounted) avisar(context, 'Não consegui compartilhar agora. Tente de novo.', tom: TomAviso.erro);
    } finally {
      if (mounted) {
        setState(() => _feito = null);
        _a.repeat();
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: fundoNoite,
        body: SafeArea(
          child: LayoutBuilder(builder: (context, z) {
            final u = min(z.maxWidth / 1449, z.maxHeight / 2500);
            return Center(
              child: SizedBox(
                width: 1449 * u,
                height: z.maxHeight,
                child: Column(children: [
                  SizedBox(
                    height: 210 * u,
                    child: Row(children: [
                      SizedBox(width: 65 * u),
                      VoltarOuro(u: u, tam: 134),
                      Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text('Vídeo do replay', style: rubik(72 * u, p: FontWeight.w700))))),
                      SizedBox(width: 199 * u),
                    ]),
                  ),
                  Expanded(
                    child: FittedBox(
                      child: Container(
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFE6A62F), width: 2)),
                        padding: const EdgeInsets.all(2),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(11),
                          child: RepaintBoundary(
                            key: _foto,
                            child: SizedBox(
                              width: _larg,
                              height: _alt,
                              child: ValueListenableBuilder(
                                valueListenable: _t,
                                builder: (_, t, __) => FittedBox(child: QuadroVideo(d: widget.d, titulo: widget.titulo, estado: widget.estado, t: t, u: _larg / 1449)),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 330 * u,
                    child: Center(
                      child: _feito == null
                          ? widget.noCla == null
                              ? BotaoOuro('COMPARTILHAR VÍDEO', key: const Key('video_enviar'), u: u, larg: 1000, alt: 170, tam: 74, aoTocar: _compartilha)
                              : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                                  Opacity(opacity: _mandando || _mandado ? .55 : 1, child: BotaoOuro(_mandado ? 'ENVIADO' : 'CHAT DO CLÃ', key: const Key('video_cla'), u: u, larg: 640, alt: 160, tam: 62, aoTocar: _mandaNoCla)),
                                  SizedBox(width: 40 * u),
                                  BotaoOuro('OUTROS APPS', key: const Key('video_enviar'), u: u, larg: 640, alt: 160, tam: 62, azul: true, aoTocar: _compartilha),
                                ])
                          : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                              Text('Preparando o vídeo… ${(_feito! * 100).floor()}%', style: rubik(56 * u, p: FontWeight.w500)),
                              SizedBox(height: 30 * u),
                              SizedBox(
                                width: 1000 * u,
                                child: ClipRRect(borderRadius: BorderRadius.circular(20 * u), child: LinearProgressIndicator(value: _feito, minHeight: 32 * u, color: const Color(0xFFEEB336), backgroundColor: const Color(0xFF22427C))),
                              ),
                              SizedBox(height: 20 * u),
                              Text('Não feche esta tela.', style: rubik(44 * u, cor: cinzaLetra)),
                            ]),
                    ),
                  ),
                ]),
              ),
            );
          }),
        ),
      );
}
