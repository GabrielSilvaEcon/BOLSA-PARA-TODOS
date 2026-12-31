import 'dart:convert' show jsonDecode, jsonEncode;
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Semantics, Text;

import 'aviso.dart';
import 'idioma/idioma.dart' show tr;
import 'idioma/pecas.dart';

import 'animacoes.dart' show Conta, Flutua, Pressionavel, Respira, Salta;
import 'api.dart';
import 'cofres.dart' show coresCofre;
import 'compras.dart';
import 'comemoracao.dart' show ComemoracaoCapa, verComemoracao;
import 'confete.dart';
import 'confirmacao.dart' show mostrarRecado;
import 'corpo_inteiro.dart' show CorpoDanca, posesDanca;
import 'efeitos_home.dart' show Brilhos, Efeitos, PassaLuz, RaiosLuz;
import 'previa_item.dart';
import 'mesa_pecas.dart' show Confere;
import 'monitor_setup.dart';
import 'navegacao.dart' show abrirAba, saldoMudou;
import 'passe_pecas.dart';
import 'pecas_ouro.dart' show BotaoOuro, barlow, cinzaLetra, janelaOuro, larguraMaxArte;
import 'perfil_pecas.dart' show TextoOuro, rubik;
import 'personagem/cenario.dart' show MiniCenario;
import 'protecao.dart' show Protecao;
import 'responsavel_tela.dart' show abrirResponsavel;
import 'revelacao.dart' show Premio, revelarPremios;
import 'som.dart';
import 'toque.dart';

/// Passe de temporada: barra de nível e 50 níveis com prêmio grátis e premium. Os pontos vêm das partidas online.
class PasseTela extends StatefulWidget {
  const PasseTela({super.key, required this.api, this.comprar});
  final Api api;

  /// A compra em dinheiro: devolve o passe já liberado (null = a pessoa desistiu). Sem ela, a tela só mostra o preço e avisa que a venda abre em breve.
  final Future<Map<String, dynamic>?> Function()? comprar;

  @override
  State<PasseTela> createState() => _PasseTelaState();
}

class _PasseTelaState extends State<PasseTela> with SingleTickerProviderStateMixin {
  /// O relógio de todos os brilhos da tela.
  late final _luz = AnimationController(vsync: this, duration: const Duration(seconds: 8));

  /// A lista dos andares, que abre no nível do jogador.
  ScrollController? _lista;
  double _andarAlto = 0;

  Map<String, dynamic>? _d;
  String? _precoPlay; // como a Google Play cobra, na moeda da pessoa
  String? _erro;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    _d = widget.api.lembrar('/passe');
    _carregar();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!Efeitos.ligados(context)) {
      _luz.stop();
    } else if (!_luz.isAnimating) {
      _luz.repeat();
    }
  }

  @override
  void dispose() {
    _luz.dispose();
    _lista?.dispose();
    super.dispose();
  }

  /// Um efeito por cima (ou por trás) de uma peça, sem atrapalhar o toque. Some com os efeitos reduzidos.
  Widget _efeito(CustomPainter p) => Efeitos.ligados(context) ? IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: p))) : const SizedBox.shrink();

  Future<void> _carregar() async {
    try {
      final r = await widget.api.get('/passe');
      if (mounted) setState(() => (_d = r, _erro = null));
    } catch (e) {
      if (mounted) setState(() => _erro = '$e');
    }
  }

  Future<Map<String, dynamic>?> _comprarNaPlay() async {
    if (!Protecao.pode('compras')) {
      await abrirResponsavel(context, widget.api);
      return null;
    }
    final r = await comprarNaPlay(widget.api, 'passe_premium');
    if (r?['pendente'] == true && mounted) await mostrarRecado(context, titulo: 'COMPRA EM ANÁLISE', texto: '${r!['msg']}');
    return (r?['passe'] as Map?)?.cast<String, dynamic>();
  }

  void _aviso(String t, {TomAviso tom = TomAviso.erro, String? titulo}) => avisar(context, t, tom: tom, titulo: titulo);

  Future<void> _resgatar(int n, String t) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    try {
      final r = await widget.api.post('/passe/resgatar', {'nivel': n, 'trilha': t});
      final pass = r['passe'] as Map<String, dynamic>?;
      if (mounted) {
        setState(() => _d = {...?_d, ...?pass});
        saldoMudou.value++;
        await revelarPremios(context, Premio.da(r), abrirMesa: _irMesa, api: widget.api);
      }
    } catch (e) {
      if (mounted) _aviso('$e');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  void _irMesa() {
    Navigator.of(context).popUntil((r) => r.isFirst);
    abrirAba(5);
  }

  Future<void> _premium() async {
    final vende = _d?['venda'] == true && comprasNoAparelho;
    if (vende) _precoPlay ??= (await precosDaLoja(const ['passe_premium']))['passe_premium'];
    if (!mounted) return;
    final preco = _precoPlay ?? 'R\$ ${_d?['preco_reais'] ?? ''}', comprar = widget.comprar ?? (vende ? _comprarNaPlay : null), linhas = (_d!['linhas'] as List).cast<Map>();
    final ok = await janelaOuro<bool>(
        context,
        (c, u) => [
              TextoOuro('PASSE PREMIUM', tam: 96 * u),
              SizedBox(height: 100 * u),
              // o que só quem ativa tem: a jaqueta dourada e o Trono de Ouro (toque para ver inteiro)
              Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                SizedBox(width: 400 * u, height: 520 * u, child: _comJaqueta()),
                SizedBox(width: 90 * u),
                Semantics(
                  button: true,
                  label: 'Ver o Trono de Ouro',
                  child: Pressionavel(
                    key: const Key('passe_ver_trono'),
                    aoTocar: () => verComemoracao(c, tipo: 'trono', nome: 'Trono de Ouro', personagem: _personagem),
                    child: SizedBox(
                      width: 470 * u,
                      height: 520 * u,
                      child: Stack(clipBehavior: Clip.none, children: [
                        Positioned.fill(child: ComemoracaoCapa('trono', cfg: _personagem)),
                        Positioned(right: 0, bottom: 0, child: Container(width: 118 * u, height: 118 * u, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFF6BC36)), child: Icon(Icons.play_arrow_rounded, size: 90 * u, color: const Color(0xFF3A2205)))),
                      ]),
                    ),
                  ),
                ),
              ]),
              SizedBox(height: 60 * u),
              Text('Comemoração Trono de Ouro: na hora e sua para sempre', textAlign: TextAlign.center, style: rubik(52 * u, p: FontWeight.w600, cor: const Color(0xFFF4D471))),
              SizedBox(height: 22 * u),
              Text('Jaqueta dourada exclusiva: na hora e sua para sempre', textAlign: TextAlign.center, style: rubik(52 * u, p: FontWeight.w600, cor: const Color(0xFFF4D471))),
              SizedBox(height: 34 * u),
              Text('Abre a pista premium. Você ganha exatamente os prêmios que estão à mostra, cada um ao chegar no nível dele. Nada é sorteado.', textAlign: TextAlign.center, style: rubik(44 * u, cor: cinzaLetra)),
              SizedBox(height: 34 * u),
              BotaoOuro('VER OS ${linhas.length} PRÊMIOS', key: const Key('passe_ver_premios'), u: u, larg: 1000, alt: 132, tam: 52, azul: true, aoTocar: () => _todos(linhas)),
              SizedBox(height: 56 * u),
              if (comprar != null)
                BotaoOuro('ATIVAR POR $preco', key: const Key('passe_confirmar'), u: u, larg: 1000, alt: 156, tam: 64, aoTocar: () => Navigator.pop(c, true))
              else ...[
                TextoOuro('$preco por temporada', tam: 68 * u),
                SizedBox(height: 14 * u),
                Text('A venda abre em breve.', key: const Key('passe_em_breve'), textAlign: TextAlign.center, style: rubik(48 * u, p: FontWeight.w600)),
              ],
              SizedBox(height: 26 * u),
              BotaoOuro(comprar == null ? 'ENTENDI' : 'AGORA NÃO', key: const Key('passe_agora_nao'), u: u, larg: 1000, alt: 138, tam: 54, azul: true, aoTocar: () => Navigator.pop(c, false)),
            ]);
    if (ok != true || comprar == null) return;
    try {
      final novo = await comprar();
      if (novo != null && mounted) {
        setState(() => _d = {...?_d, ...novo});
        Som.tocar('recorde');
        await _festa();
        // mostra o primeiro prêmio que acabou de abrir
        if (mounted && _lista?.hasClients == true) {
          final alvo = _comeco((_d!['linhas'] as List).cast<Map>(), (_d!['nivel'] as num).toInt()) * _andarAlto;
          await _lista!.animateTo(math.min(alvo, _lista!.position.maxScrollExtent), duration: const Duration(milliseconds: 900), curve: Curves.easeInOutCubic);
        }
      }
    } catch (e) {
      if (mounted) _aviso('$e');
    }
  }

  /// Todos os prêmios da pista premium, um por um, antes da compra.
  Future<void> _todos(List<Map> linhas) => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (c) => Scaffold(
          backgroundColor: const Color(0xFF152E69),
          appBar: AppBar(backgroundColor: const Color(0xFF183370), foregroundColor: Colors.white, title: Text('Prêmios premium', style: barlow(22, forte: true))),
          body: GridView.builder(
            key: const Key('passe_todos'),
            padding: EdgeInsets.fromLTRB(12, 12, 12, 12 + MediaQuery.paddingOf(c).bottom),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 150, mainAxisExtent: 172, crossAxisSpacing: 8, mainAxisSpacing: 8),
            itemCount: linhas.length,
            itemBuilder: (_, k) {
              final p = linhas[k]['p'] as Map;
              return DecoratedBox(
                decoration: BoxDecoration(color: const Color(0xFF1F3F86), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFCB8B38), width: 1.4)),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(children: [
                    FittedBox(fit: BoxFit.scaleDown, child: Text('NÍVEL ${linhas[k]['nivel']}', style: barlow(14, forte: true, cor: const Color(0xFFF4D471)))),
                    const SizedBox(height: 6),
                    Expanded(child: ExcludeSemantics(child: _figura(p))),
                    const SizedBox(height: 6),
                    SizedBox(height: 48, child: Center(child: Text(_nome(p), maxLines: 3, textAlign: TextAlign.center, textScaler: TextScaler.noScaling, style: rubik(13, p: FontWeight.w600)))),
                  ]),
                ),
              );
            },
          ),
        ),
      ));

  /// As peças do avatar da pessoa, para ela se ver no trono.
  Map? get _personagem {
    final img = '${_d?['avatar_img'] ?? ''}';
    if (!img.startsWith('pg:')) return null;
    try {
      return jsonDecode(img.substring(3)) as Map;
    } catch (_) {
      return null;
    }
  }

  /// A pessoa com a jaqueta dourada, que só quem tem ou já teve o Passe pode usar.
  Widget _comJaqueta() => FittedBox(
        child: SizedBox(
          width: posesDanca[1].larg,
          height: posesDanca[1].alt + 70, // a cabeça passa um pouco por cima da arte da pose
          child: Align(alignment: Alignment.bottomCenter, child: SizedBox(width: posesDanca[1].larg, height: posesDanca[1].alt, child: CorpoDanca(1, key: const Key('passe_jaqueta'), avatar: 'pg:${jsonEncode({...?_personagem, 'jaqueta': 'ouro'})}'))),
        ),
      );

  /// A comemoração de quem ativou: a pessoa com a jaqueta dourada, raios e confete, com o que acabou de abrir.
  Future<void> _festa() {
    final prontos = [for (final l in (_d!['linhas'] as List).cast<Map>()) if ((l['p'] as Map)['pode'] == true) l].length;
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Fechar',
      barrierColor: const Color(0xE60F2057),
      transitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (c, _, __) => Material(
        type: MaterialType.transparency,
        child: Stack(alignment: Alignment.center, children: [
          const Positioned.fill(child: ConfeteLeve(quantidade: 60)),
          Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox.square(
              dimension: 300,
              child: Stack(alignment: Alignment.center, children: [
                Positioned.fill(child: _efeito(RaiosLuz(_luz))),
                Salta(child: Flutua(altura: 8, child: SizedBox(height: 280, child: _comJaqueta()))),
                SizedBox.square(dimension: 270, child: _efeito(Brilhos(_luz, quantos: 12, tam: 16))),
              ]),
            ),
            Salta(atraso: 250, child: const LetraPasse('PREMIUM ATIVADO!', tam: 38, ouro: true, contorno: Color(0xFF6C3A10))),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30),
              child: Text('A Jaqueta dourada e o Trono de Ouro já estão em Minha Coleção.\n${prontos == 0 ? 'Jogue e ganhe os prêmios dos dois lados.' : prontos == 1 ? '1 prêmio premium já está esperando você.' : '$prontos prêmios premium já estão esperando você.'}',
                  textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: 22),
            BotaoPasse(
              key: const Key('passe_festa_ok'),
              u: .36,
              larg: 600,
              alt: 150,
              ouro: true,
              aoTocar: () => Navigator.of(c).pop(),
              child: const LetraPasse('VER PRÊMIOS', tam: 24, contorno: Color(0xFF73440C)),
            ),
          ]),
        ]),
      ),
    );
  }

  static const _visuais = {
    'velas_retro': 'Gráfico Retrô', 'velas_gelo': 'Gráfico Gelo', 'velas_neon': 'Gráfico Neon', 'velas_ouro': 'Gráfico Ouro e Roxo',
    'fbat_cidade': 'Fundo Aurora', 'fbat_espaco': 'Fundo Espaço', 'fbat_wallstreet': 'Fundo Chuva de Ouro', 'fbat_vulcao': 'Fundo Vulcão',
  };

  /// O nome do prêmio por extenso (leitor de tela e aviso de quem toca antes da hora).
  String _nome(Map p) => switch (p['tipo']) {
        'ts' => 'T\$ ${p['valor']}',
        'tc' => '${p['valor']} TC',
        'fragmentos' => p['setup'] is Map ? '${p['valor']}x ${tr('${p['nome']}')}' : '${p['valor']} setups',
        'item' => _visuais[p['id']] ?? 'Visual',
        'avatar' => '${p['nome'] ?? 'Avatar'}',
        _ => 'Prêmio',
      };

  /// O que vai escrito em cima da figura.
  String? _escrito(Map p) => switch (p['tipo']) {
        'ts' || 'tc' => '${p['valor']}',
        'fragmentos' => 'x${p['valor']}',
        _ => null,
      };

  /// O que é o prêmio, escrito embaixo dele: ninguém joga nem paga sem saber o que vem.
  String? _legenda(Map p) => switch (p['tipo']) {
        'fragmentos' || 'avatar' => p['nome'] as String?,
        'item' => _visuais[p['id']],
        _ => null,
      };

  String _arte(Map p) => 'assets/${switch (p['tipo']) {
        'ts' => 'moedas/ts_monte',
        'tc' => 'loja/moedas',
        'fragmentos' => 'passe/ic_cartas',
        'item' => 'passe/p_${_visuais.containsKey(p['id']) ? p['id'] : 'velas_gelo'}',
        _ => 'passe/av_raro',
      }}.webp';

  /// O desenho do próprio prêmio: a peça de avatar, o setup ou o visual que vai sair.
  Widget _figura(Map p) {
    if (p['tipo'] == 'avatar' && p['previa'] is Map) return _Peca(p);
    if (p['setup'] case final Map s) return LayoutBuilder(builder: (_, c) => Center(child: MonitorSetup(s: s.cast<String, dynamic>(), larg: math.min(c.maxWidth, c.maxHeight / MonitorSetup.proporcao), nivel: 1)));
    return Image.asset(_arte(p), fit: BoxFit.contain, excludeFromSemantics: true);
  }

  /// Tempo até o fim da temporada (ela vira no começo de cada mês).
  String _faltam(DateTime mes) {
    final d = DateTime.utc(mes.year, mes.month + 1).difference(DateTime.now().toUtc());
    if (d.isNegative) return '0H';
    return d.inDays > 0 ? '${d.inDays}D ${d.inHours % 24}H' : '${d.inHours}H ${d.inMinutes % 60}M';
  }

  static DateTime _mes(String temp) {
    final p = temp.split('-');
    return DateTime.utc(int.tryParse(p.first) ?? DateTime.now().year, int.tryParse(p.length > 1 ? p[1] : '') ?? DateTime.now().month);
  }

  static const _meses = ['JANEIRO', 'FEVEREIRO', 'MARÇO', 'ABRIL', 'MAIO', 'JUNHO', 'JULHO', 'AGOSTO', 'SETEMBRO', 'OUTUBRO', 'NOVEMBRO', 'DEZEMBRO'];

  void _comoSobe(Map d) => janelaOuro<void>(
      context,
      (c, u) => [
            TextoOuro('COMO SUBIR DE NÍVEL', tam: 84 * u),
            SizedBox(height: 40 * u),
            Text('Cada partida online dá pontos para o passe:', textAlign: TextAlign.center, style: rubik(48 * u, cor: cinzaLetra)),
            SizedBox(height: 26 * u),
            for (final (n, k) in const [('Vitória', 'vitoria'), ('Empate', 'empate'), ('Derrota', 'derrota')])
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 200 * u, vertical: 8 * u),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text(n, style: rubik(54 * u, p: FontWeight.w600)),
                  Text('+${d['pontos']?[k]}', style: rubik(54 * u, p: FontWeight.w600, cor: const Color(0xFFF4D471))),
                ]),
              ),
            SizedBox(height: 26 * u),
            Text('A cada ${d['pontos_nivel']} pontos você sobe um nível.', textAlign: TextAlign.center, style: rubik(48 * u, cor: cinzaLetra)),
            SizedBox(height: 50 * u),
            BotaoOuro('ENTENDI', u: u, larg: 1000, alt: 146, tam: 60, aoTocar: () => Navigator.pop(c)),
          ]);

  /// Onde a lista abre: um andar antes do jogador, ou no primeiro prêmio que ele ainda não pegou.
  int _comeco(List<Map> linhas, int atual) {
    final i = linhas.indexWhere((l) => l['nivel'] == atual) - 1, k = linhas.indexWhere((l) => (l['g'] as Map)['pode'] == true || (l['p'] as Map)['pode'] == true);
    return math.max(0, k >= 0 ? math.min(i, k) : i);
  }

  // ---- o topo: a cena com o nome do passe

  Widget _cena(double u, double alt, double folga, DateTime mes) => SizedBox(
        height: alt * u,
        child: Stack(fit: StackFit.expand, clipBehavior: Clip.hardEdge, children: [
          Image.asset('assets/passe/cena.webp', fit: BoxFit.cover, alignment: Alignment.bottomCenter, excludeFromSemantics: true),
          _efeito(NotasVoando(_luz)),
          Positioned(
            left: 62 * u,
            top: math.min((folga + 16) * u, (alt - 410) * u).clamp(folga * u, double.infinity),
            child: Semantics(
              button: true,
              label: 'Voltar',
              child: Toque(key: const Key('voltar'), behavior: HitTestBehavior.opaque, onTap: () => Navigator.maybePop(context), child: CustomPaint(size: Size(87 * u, 88 * u), painter: VoltarPasse(u))),
            ),
          ),
          Positioned(
            left: 60 * u,
            bottom: 172 * u,
            width: 452 * u,
            height: 94 * u,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(child: FittedBox(alignment: Alignment.centerLeft, child: LetraPasse('TICKER PASS', key: const Key('passe_logo'), tam: 90 * u, ouro: true, contorno: const Color(0xFF5A300F)))),
              Positioned.fill(child: _efeito(Brilhos(_luz, quantos: 8, tam: 20 * u, voltas: 4))),
            ]),
          ),
          Positioned(
            left: 62 * u,
            bottom: 128 * u,
            width: 446 * u,
            height: 46 * u,
            child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('TEMPORADA DE ${_meses[mes.month - 1]}', style: barlow(43 * u, forte: true).copyWith(shadows: [Shadow(color: const Color(0xCC0A1020), blurRadius: 8 * u, offset: Offset(0, 3 * u))]))),
          ),
          Positioned(
            left: 60 * u,
            bottom: 46 * u,
            height: 60 * u,
            child: DecoratedBox(
              decoration: BoxDecoration(color: const Color(0xCC16233C), borderRadius: BorderRadius.circular(22 * u)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(width: 3 * u),
                CustomPaint(size: Size.square(54 * u), painter: RelogioPasse(u)),
                SizedBox(width: 14 * u),
                Text(_faltam(mes), style: barlow(41 * u, forte: true)),
                SizedBox(width: 24 * u),
              ]),
            ),
          ),
        ]),
      );

  /// A moeda do nível e o tubo dos pontos; a faixa roxa de ativar cai por cima das pistas.
  Widget _nivel(double u, Map d, bool premium) {
    final frac = ((d['no_nivel'] as num) / (d['pontos_nivel'] as num)).clamp(0.0, 1.0).toDouble(), cheio = (d['nivel'] as num) >= (d['niveis'] as num? ?? 50);
    return SizedBox(
      height: 224 * u,
      child: CustomPaint(
        painter: PainelNivel(u),
        child: Toque(
          behavior: HitTestBehavior.opaque,
          onTap: () => _comoSobe(d),
          child: Stack(children: [
            Positioned(
              left: 110 * u,
              top: 72 * u,
              width: 662 * u,
              height: 84 * u,
              child: Stack(fit: StackFit.expand, children: [
                Conta(cheio ? 1 : frac, builder: (v) => CustomPaint(painter: TuboPontos(u, .09 + v * .91))),
                Padding(padding: EdgeInsets.all(9 * u), child: _efeito(PassaLuz(_luz, raio: 34 * u, vezes: 3, atraso: .4))),
                Center(
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Image.asset('assets/inicio/trofeu.webp', height: 50 * u, excludeFromSemantics: true),
                    SizedBox(width: 10 * u),
                    LetraPasse(cheio ? 'COMPLETO' : '${d['no_nivel']}/${d['pontos_nivel']}', tam: 46 * u, contorno: const Color(0xFF4A2A10)),
                  ]),
                ),
              ]),
            ),
            Positioned(
              left: 60 * u,
              top: 49 * u,
              child: Semantics(label: 'Nível ${d['nivel']}', child: MoedaNivel((d['nivel'] as num).toInt(), key: const Key('passe_nivel'), tam: 128 * u)),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _faixa(double u, bool premium) => SizedBox(
        width: 346 * u,
        height: 292 * u,
        child: Stack(children: [
          Positioned.fill(child: Image.asset('assets/passe/faixa_ativar.webp', fit: BoxFit.fill, excludeFromSemantics: true)),
          Positioned.fill(child: _efeito(Brilhos(_luz, quantos: 7, tam: 24 * u, voltas: 4))),
          Positioned(
            left: 55 * u,
            top: 132 * u,
            child: premium
                ? BotaoPasse(u: u, larg: 236, alt: 86, ouro: true, child: LetraPasse('ATIVO', tam: 46 * u, contorno: const Color(0xFF73440C)))
                : Respira(ate: 1.04, child: BotaoPasse(key: const Key('passe_ativar_faixa'), u: u, larg: 236, alt: 86, aoTocar: _premium, child: LetraPasse('ATIVAR', tam: 46 * u, contorno: const Color(0xFF1C5A28)))),
          ),
        ]),
      );

  Widget _pistas(double u) {
    Widget lado(String t, List<int> cores, Color fio, Widget Function(String) letra, Alignment al) => Expanded(
          child: Container(
            alignment: al,
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [for (final c in cores) Color(c)], stops: const [0, .2, 1]),
              border: Border(bottom: BorderSide(color: fio, width: 6 * u)),
            ),
            child: letra(t),
          ),
        );
    return SizedBox(
      height: 141 * u,
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        lado('PISTA GRÁTIS', const [0xFF1A356D, 0xFF29447B, 0xFF30487F], const Color(0xFF3B5791), (t) => Text(t, style: barlow(48 * u, forte: true, cor: const Color(0xFFABBED0)).copyWith(shadows: [Shadow(color: const Color(0xFF182E60), offset: Offset(0, 4 * u))])), const Alignment(.03, .3)),
        SizedBox(width: 54 * u, child: CustomPaint(painter: TrilhoPasse(u, _luz, de: 0, ate: 0, anda: false))),
        lado('PISTA PREMIUM', const [0xFF5B351E, 0xFF774A23, 0xFF8D5C29], const Color(0xFFCB8B38), (t) => LetraPasse(t, tam: 48 * u, ouro: true, contorno: const Color(0xFF55300F), grossura: .08), const Alignment(0, .3)),
      ]),
    );
  }

  // ---- os andares: um por nível

  Widget _premio(double u, int n, String t, Map p, {required bool premium, required int atual}) {
    if (p['tipo'] == 'nada') return SizedBox(width: 340 * u, height: 404 * u); // a pista grátis só tem prêmio de dois em dois níveis
    final pego = p['pego'] == true, pode = p['pode'] == true, prem = t == 'p', escrito = _escrito(p), legenda = _legenda(p), fig = _figura(p);
    return Semantics(
      button: pode,
      label: '${_nome(p)}, nível $n, ${prem ? 'premium' : 'grátis'}${pego ? ', resgatado' : pode ? ', resgatar' : ''}',
      child: Toque(
        key: Key('passe_${t}_$n'),
        behavior: HitTestBehavior.opaque,
        onTap: pode
            ? () => _resgatar(n, t)
            : pego
                ? null
                : prem && !premium
                    ? _premium
                    : () => _aviso('Chegue ao nível $n do passe para ganhar.', tom: TomAviso.trancado, titulo: _nome(p)),
        child: SizedBox(
          width: 340 * u,
          height: 404 * u,
          child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
            if (pode || n == atual && !pego) Positioned(top: 0, width: 420 * u, height: 360 * u, child: const _Clarao()),
            if (pode) Positioned(top: 10 * u, width: 400 * u, height: 340 * u, child: _efeito(RaiosLuz(_luz, forca: .9))),
            Positioned(
              top: (legenda == null ? (pode ? 40 : 74) : pode ? 18 : 44) * u,
              width: 282 * u,
              height: (legenda == null ? (pode ? 226 : 240) : pode ? 196 : 226) * u,
              child: pego
                  ? ColorFiltered(colorFilter: const ColorFilter.mode(Color(0x8C0A1626), BlendMode.srcATop), child: fig)
                  : pode
                      ? Flutua(altura: 8 * u, child: fig)
                      : fig,
            ),
            if (escrito != null && !pego)
              Positioned(
                top: (legenda == null ? (pode ? 205 : 232) : pode ? 158 : 204) * u,
                child: ExcludeSemantics(child: LetraPasse(escrito, tam: (legenda == null ? 80 : 64) * u, contorno: Color(p['tipo'] == 'ts' ? 0xFF143A1E : 0xFF1B140E))),
              ),
            if (legenda != null)
              Positioned(
                top: (pode ? 232 : 282) * u,
                width: 330 * u,
                height: 50 * u,
                child: ExcludeSemantics(child: FittedBox(fit: BoxFit.scaleDown, child: LetraPasse(legenda, tam: 40 * u, contorno: const Color(0xFF1B140E)))),
              ),
            if (pego)
              Positioned(
                top: 128 * u,
                child: Stack(alignment: Alignment.center, children: [
                  Confere(tam: 164 * u, cor: const Color(0xFF145A22)),
                  Confere(tam: 142 * u, cor: const Color(0xFF43CF4F)),
                ]),
              ),
            if (pode) ...[
              Positioned(top: 300 * u, child: IgnorePointer(child: Respira(ate: 1.05, child: BotaoPasse(u: u, larg: 262, alt: 84, child: LetraPasse('RESGATAR', tam: 46 * u, contorno: const Color(0xFF1C5A28)))))),
              Positioned(top: 40 * u, width: 300 * u, height: 240 * u, child: _efeito(Brilhos(_luz, quantos: 9, tam: 20 * u, voltas: 4))),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _andar(double u, Map l, int atual, bool premium) {
    final n = l['nivel'] as int, eu = n == atual, p = l['p'] as Map;
    return SizedBox(
      height: 404 * u,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned(left: 0, top: 0, width: 568 * u, height: 404 * u, child: Image.asset('assets/passe/andar_${const ['a', 'b', 'c', 'b'][n % 4]}.webp', fit: BoxFit.fill, excludeFromSemantics: true)),
        Positioned(right: 0, top: 0, width: 567 * u, height: 404 * u, child: Image.asset('assets/passe/andar_premium.webp', fit: BoxFit.fill, excludeFromSemantics: true)),
        // a luz do dourado acende em cascata, de cima para baixo
        Positioned(right: 0, top: 0, width: 567 * u, height: 404 * u, child: _efeito(PassaLuz(_luz, raio: 0, atraso: n % 6 * .06, cor: const Color(0xFFFFE8A2)))),
        Positioned(left: 568 * u, top: 0, width: 54 * u, height: 404 * u, child: RepaintBoundary(child: CustomPaint(painter: TrilhoPasse(u, _luz, de: n <= atual ? 0 : 1, ate: n < atual ? 0 : 1, anda: Efeitos.ligados(context))))),
        Positioned(left: 116 * u, top: 0, child: _premio(u, n, 'g', l['g'] as Map, premium: premium, atual: atual)),
        Positioned(left: 735 * u, top: 0, child: _premio(u, n, 'p', p, premium: premium, atual: atual)),
        if (!premium) Positioned(left: 862 * u, top: 0, child: IgnorePointer(child: Image.asset('assets/passe/cadeado.webp', width: 86 * u, height: 68 * u, fit: BoxFit.fill, excludeFromSemantics: true))),
        Positioned(
          left: 595 * u - 160 * u,
          top: 34 * u,
          width: 320 * u,
          height: 320 * u,
          child: IgnorePointer(
            child: Stack(alignment: Alignment.center, children: [
              if (eu) const Positioned.fill(child: _Clarao()),
              if (eu) Positioned.fill(child: _efeito(RaiosLuz(_luz))),
              eu ? Respira(ate: 1.05, child: MoedaNivel(n, tam: 184 * u)) : MoedaNivel(n, tam: 138 * u),
              if (eu) SizedBox.square(dimension: 210 * u, child: _efeito(Brilhos(_luz, quantos: 8, tam: 21 * u, voltas: 4))),
            ]),
          ),
        ),
      ]),
    );
  }

  /// O prêmio do último nível, sempre à vista; tocar leva até ele.
  Widget _final(double u, Map l) {
    final g = l['g'] as Map, p = l['p'] as Map;
    Widget lado(Map x, double cx, double larg, double topo, double alt) => Positioned(
          left: (cx - larg / 2) * u,
          top: topo * u,
          width: larg * u,
          height: alt * u,
          child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
            if (x['raridade'] == 'lendario') Positioned.fill(left: -50 * u, right: -50 * u, top: -20 * u, bottom: -20 * u, child: _efeito(RaiosLuz(_luz))),
Positioned.fill(child: Padding(padding: EdgeInsets.only(top: _legenda(x) == null ? 0 : 14 * u, bottom: _legenda(x) == null ? 0 : 30 * u), child: _figura(x))),
            if ((_escrito(x) ?? _legenda(x)) case final String t) Positioned(bottom: -4 * u, left: 0, right: 0, height: 52 * u, child: FittedBox(fit: BoxFit.scaleDown, child: LetraPasse(t, tam: 42 * u, ouro: x['tipo'] == 'avatar', contorno: const Color(0xFF45240C)))),
            Positioned.fill(child: _efeito(Brilhos(_luz, quantos: 6, tam: 20 * u, voltas: 4))),
          ]),
        );
    return Semantics(
      button: true,
      label: 'Prêmios do nível ${l['nivel']}: ${_nome(g)} e ${_nome(p)}',
      child: Toque(
        key: const Key('passe_premios_finais'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _lista?.animateTo(_lista!.position.maxScrollExtent, duration: const Duration(milliseconds: 900), curve: Curves.easeInOutCubic),
        child: SizedBox(
          width: 1065 * u,
          height: 222 * u,
          child: ExcludeSemantics(
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(child: CustomPaint(painter: CaixaFinal(u))),
              Positioned.fill(child: _efeito(PassaLuz(_luz, raio: 26 * u, atraso: .5))),
              lado(g, 207, 220, 8, 204),
              Positioned(left: (532 - 78) * u, top: 32 * u, child: Stack(clipBehavior: Clip.none, children: [Positioned(left: -60 * u, top: -60 * u, right: -60 * u, bottom: -60 * u, child: _efeito(RaiosLuz(_luz))), MoedaNivel(l['nivel'] as int, tam: 156 * u)])),
              lado(p, 877, 250, -34, 246),
            ]),
          ),
        ),
      ),
    );
  }

  /// Some quando a lista chega ao último andar, que mostra os mesmos prêmios.
  Widget _soAteOFim(double andar, Widget f) => ListenableBuilder(
        listenable: _lista!,
        child: f,
        builder: (_, f) {
          final p = _lista!.hasClients && _lista!.position.hasContentDimensions ? _lista!.position : null, fim = p != null && p.pixels > p.maxScrollExtent - andar;
          return IgnorePointer(ignoring: fim, child: AnimatedOpacity(opacity: fim ? 0 : 1, duration: const Duration(milliseconds: 220), child: f));
        },
      );

  Widget _rodape(double u, Map d, bool premium, double folga) => CustomPaint(
        painter: RodapePasse(u),
        child: Padding(
          padding: EdgeInsets.only(top: 46 * u, bottom: math.max(34 * u, folga + 12 * u)),
          child: Center(
            heightFactor: 1,
            child: premium
                ? SizedBox(
                    height: 108 * u,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Image.asset('assets/passe/touro.webp', height: 88 * u, excludeFromSemantics: true),
                      SizedBox(width: 18 * u),
                      LetraPasse('PASSE PREMIUM ATIVO', tam: 54 * u, ouro: true, contorno: const Color(0xFF55300F), grossura: .1),
                    ]),
                  )
                : Respira(
                    ate: 1.03,
                    child: Stack(clipBehavior: Clip.none, children: [
                      BotaoPasse(
                        key: const Key('passe_premium'),
                        u: u,
                        larg: 722,
                        alt: 110,
                        ouro: true,
                        rotulo: 'Ativar Premium por ${d['preco_reais']} reais',
                        aoTocar: _premium,
                        child: ExcludeSemantics(
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Image.asset('assets/passe/touro.webp', height: 88 * u),
                            SizedBox(width: 16 * u),
                            LetraPasse('ATIVAR PREMIUM', tam: 58 * u, contorno: const Color(0xFF73440C)),
                            SizedBox(width: 26 * u),
                            LetraPasse('R\$ ${d['preco_reais'] ?? ''}', tam: 58 * u, contorno: const Color(0xFF73440C)),
                          ]),
                        ),
                      ),
                      Positioned.fill(child: _efeito(PassaLuz(_luz, raio: 18 * u, vezes: 3))),
                      Positioned.fill(child: _efeito(Brilhos(_luz, quantos: 9, tam: 21 * u, voltas: 4))),
                    ]),
                  ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final d = _d;
    if (d == null) {
      return Scaffold(
        backgroundColor: const Color(0xFF183370),
        appBar: AppBar(backgroundColor: const Color(0xFF183370)),
        body: Center(child: _erro == null ? const CircularProgressIndicator() : Text('Não deu para abrir o passe.\n$_erro', textAlign: TextAlign.center)),
      );
    }
    final atual = (d['nivel'] as num).toInt(), linhas = (d['linhas'] as List).cast<Map>(), premium = d['premium'] == true, mes = _mes('${d['temp']}');
    return Scaffold(
      backgroundColor: const Color(0xFF152E69),
      body: MediaQuery.withNoTextScaling(
        child: LayoutBuilder(builder: (c, z) {
          final larg = math.min(z.maxWidth, larguraMaxArte), u = larg / 1189, borda = MediaQuery.paddingOf(context), folga = borda.top / u;
          // em tela baixa a cena encolhe, para caberem mais andares
          final cena = math.max(folga + 366, math.min(553.0, 553 - (2576 - z.maxHeight / u) * .45));
          _andarAlto = 404 * u;
          _lista ??= ScrollController(initialScrollOffset: _comeco(linhas, atual) * _andarAlto);
          return Center(
            child: SizedBox(
              width: larg,
              child: Column(children: [
                Expanded(
                  child: Stack(children: [
                    Column(children: [
                      _cena(u, cena, folga, mes),
                      _nivel(u, d, premium),
                      _pistas(u),
                      Expanded(
                        child: Stack(children: [
                          Positioned.fill(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [SizedBox(width: 78 * u, child: Image.asset('assets/passe/ceu.webp', fit: BoxFit.cover, alignment: Alignment.bottomCenter, excludeFromSemantics: true))])),
                          ListView.builder(
                            controller: _lista,
                            padding: EdgeInsets.only(bottom: 24 * u),
                            itemExtent: 404 * u,
                            itemCount: linhas.length,
                            itemBuilder: (_, k) => _andar(u, linhas[k], atual, premium),
                          ),
                          if (linhas.isNotEmpty) Positioned(left: 62 * u, bottom: 30 * u, child: _soAteOFim(404 * u, _final(u, linhas.last))),
                        ]),
                      ),
                    ]),
                    Positioned(left: 800 * u, top: (cena - 13) * u, child: _faixa(u, premium)),
                  ]),
                ),
                _rodape(u, d, premium, borda.bottom),
              ]),
            ),
          );
        }),
      ),
    );
  }
}

/// A luz dourada parada atrás do que está em destaque.
class _Clarao extends StatelessWidget {
  const _Clarao();
  @override
  Widget build(BuildContext context) => const DecoratedBox(
        decoration: BoxDecoration(gradient: RadialGradient(colors: [Color(0xB3FFCE48), Color(0x59FFBA32), Color(0x00FFBA32)], stops: [.2, .55, 1])),
      );
}

/// A peça de avatar que sai neste nível, com a luz da raridade atrás.
class _Peca extends StatelessWidget {
  const _Peca(this.p);
  final Map p;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, c) {
        final previa = (p['previa'] as Map).cast<String, dynamic>(), cor = coresCofre[p['raridade']] ?? const Color(0xFF7FB6F5);
        if (previa['campo'] == 'cenario') {
          final larg = math.min(c.maxWidth, c.maxHeight * 1.45), raio = BorderRadius.circular(larg * .07);
          return RepaintBoundary(
            child: Center(
              child: Container(
                key: const Key('passe_cenario'),
                width: larg,
                height: larg * .6,
                foregroundDecoration: BoxDecoration(borderRadius: raio, border: Border.all(color: Color.lerp(cor, Colors.white, .35)!, width: larg * .018)),
                decoration: BoxDecoration(borderRadius: raio, boxShadow: [BoxShadow(color: cor, blurRadius: larg * .16)]),
                child: ClipRRect(borderRadius: raio, child: MiniCenario('${previa['peca']}', rosto: const SizedBox.shrink())),
              ),
            ),
          );
        }
        final lado = c.biggest.shortestSide;
        return RepaintBoundary(
          child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
            SizedBox.square(
              dimension: lado * 1.12,
              child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [cor, cor.withValues(alpha: .75), cor.withValues(alpha: 0)], stops: const [.3, .58, 1]))),
            ),
            PreviaItem(previa, tamanho: lado * .92),
          ]),
        );
      });
}
