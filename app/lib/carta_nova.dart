import 'dart:math';

import 'package:flutter/material.dart';

import 'carta_setup.dart' show IlustracaoSetup;

/// Proporção da carta no estilo novo (altura ÷ largura).
const double proporcaoCartaNova = 1.39;

const _amarelo = Color(0xFFFFD23F);

/// O que vai na caixa de baixo da carta.
sealed class RodapeCarta {
  const RodapeCarta();
}

/// Carta ainda bloqueada: precisa chegar a uma liga.
class RodapeLiga extends RodapeCarta {
  const RodapeLiga(this.liga);
  final String liga;
}

/// Carta liberada na liga, juntando fragmentos.
class RodapeFragmentos extends RodapeCarta {
  const RodapeFragmentos(this.tem, this.custo);
  final int tem, custo;
}

/// Carta do jogador: mostra o bônus do nível.
class RodapeBonus extends RodapeCarta {
  const RodapeBonus(this.nivel);
  final int nivel;
}

/// Palavras que ficam em amarelo na descrição.
const _destaques = {
  'alta', 'baixa', 'engole', 'engolfo', 'suporte', 'resistência', 'tendência', 'rompe', 'rompimento', 'rompeu', 'volume', 'cruza', 'cruzamento',
  'reversão', 'pavio', 'sombra', 'gap', 'média', 'médias', 'nuvem', 'vwap', 'fibonacci', 'pivô', 'canal', 'máxima', 'mínima', 'divergência',
  'sobrevendido', 'sobrecomprado', 'força', 'compra', 'venda', 'topo', 'fundo',
};

/// Carta de setup no estilo novo: a moldura é uma arte pronta (azul, cantos dourados, losango do nível, faixa do nome, fita roxa, caixa de descrição e caixa de
/// baixo, tudo vazio) e o app escreve por cima. Base de 300 x 417; escala com [largura]. Frente e verso usam a mesma moldura.
class _Contornado extends StatelessWidget {
  const _Contornado(this.t, this.f);
  final String t;
  final double f;

  @override
  Widget build(BuildContext context) {
    // contorno feito com sombras em volta (um Text só)
    final w = f * 0.075;
    const escuro = Color(0xFF2A0E5C);
    return Text(t, maxLines: 1, style: TextStyle(fontSize: f, fontWeight: FontWeight.w900, height: 1.0, letterSpacing: -0.3, color: Colors.white, shadows: [
      for (var i = 0; i < 12; i++) Shadow(color: escuro, offset: Offset(w * cos(i * pi / 6), w * sin(i * pi / 6))),
      Shadow(color: const Color(0xFF1A0640), offset: Offset(0, f * 0.1)),
    ]));
  }
}

class _Cadeado extends StatelessWidget {
  const _Cadeado(this.tam);
  final double tam;

  @override
  Widget build(BuildContext context) => ShaderMask(
        shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF2F4FF), Color(0xFF8E94B8)]).createShader(r),
        child: Icon(Icons.lock_rounded, size: tam * 1.25, color: Colors.white),
      );
}

Color _hex(Object? v, Color padrao) {
  final m = RegExp(r'^#([0-9a-fA-F]{6})$').firstMatch('$v');
  return m == null ? padrao : Color(0xFF000000 | int.parse(m.group(1)!, radix: 16));
}

/// Moldura + o que as duas faces têm em comum: nível no losango, nome na faixa de cima, a fita roxa e a janela da arte (o desenho do padrão).
Widget _cartaBase({
  required double largura,
  required Map<String, dynamic> setup,
  required int? nivel,
  required String fita,
  required Widget corpo,
  Widget? rodape,
  Widget? sobreJanela,
}) {
  final k = largura / 300;
  final cores = (setup['cores'] as Map?) ?? const {};
  Widget em(double x0, double y0, double x1, double y1, Widget f) => Positioned(left: x0 * k, top: y0 * k, width: (x1 - x0) * k, height: (y1 - y0) * k, child: f);
  return SizedBox(
    width: largura,
    height: largura * proporcaoCartaNova,
    child: Stack(clipBehavior: Clip.none, children: [
      Positioned.fill(child: Image.asset('assets/cartas/moldura_setup.webp', fit: BoxFit.fill, errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF14264F)))),
      // janela da arte (desenho do padrão); a fita roxa fica por cima da base dela
      em(46, 90, 254, 226, ClipRRect(
        borderRadius: BorderRadius.circular(8 * k),
        child: Stack(children: [
          Positioned.fill(
            child: Image.asset('assets/cartas/arte_${setup['id']}.webp',
                key: Key('arte_carta_${setup['id']}'),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Padding(
                      padding: EdgeInsets.fromLTRB(10 * k, 14 * k, 8 * k, 18 * k),
                      child: CustomPaint(painter: IlustracaoSetup('${setup['id']}', _hex(cores['principal'], const Color(0xFF4DA3FF)), _hex(cores['brilho'], const Color(0xFFFFD76A)), brilhoVelas: true)),
                    )),
          ),
          if (sobreJanela != null) Positioned.fill(child: sobreJanela),
        ]),
      )),
      // nível no losango
      if (nivel != null) em(28, 28, 92, 92, Center(child: _Contornado('$nivel', 30 * k))),
      // nome na faixa de cima
      em(104, 41, 260, 72, Align(alignment: Alignment.centerLeft, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: _Contornado('${setup['nome']}', 22 * k)))),
      // fita roxa
      em(70, 236, 230, 266, Center(child: FittedBox(fit: BoxFit.scaleDown, child: _Contornado(fita, 15 * k)))),
      // caixa de descrição
      em(50, 285, 250, 338, corpo),
      // caixa de baixo
      if (rodape != null) em(50, 353, 250, 377, rodape),
    ]),
  );
}

class CartaNova extends StatelessWidget {
  const CartaNova({super.key, required this.setup, required this.largura, this.nivel, this.rodape});

  /// Monta a carta a partir do que o servidor manda: com nível (carta do jogador) mostra o bônus;
  /// bloqueada pela liga mostra o cadeado; liberada sem ser dela mostra os fragmentos.
  factory CartaNova.doSetup(Map<String, dynamic> s, double largura) {
    final nv = (s['nivel'] as num?)?.toInt();
    RodapeCarta? r;
    if (nv != null) {
      r = RodapeBonus(nv);
    } else if (s['aberto'] == false) {
      r = RodapeLiga('${s['liga_nome'] ?? ''}');
    } else if (s['custo'] is num && (s['custo'] as num) > 0) {
      r = RodapeFragmentos(((s['frag'] as num?) ?? 0).toInt(), (s['custo'] as num).toInt());
    }
    return CartaNova(setup: s, largura: largura, nivel: nv, rodape: r);
  }

  final Map<String, dynamic> setup;
  final double largura;
  final int? nivel;
  final RodapeCarta? rodape;

  Map get _c => (setup['carta'] as Map?) ?? const {};

  String get _descricao {
    final g = '${_c['gatilho'] ?? ''}';
    if (g.isNotEmpty) return g;
    return '${setup['resumo'] ?? ''}';
  }

  List<InlineSpan> _spans(double f) {
    final base = TextStyle(fontSize: f, color: const Color(0xFFC9D6FF), fontWeight: FontWeight.w600, height: 1.18);
    final amarelo = base.copyWith(color: _amarelo, fontWeight: FontWeight.w900);
    final out = <InlineSpan>[];
    for (final m in RegExp(r'[A-Za-zÀ-ÿ]+|[^A-Za-zÀ-ÿ]+').allMatches(_descricao)) {
      final t = m.group(0)!;
      out.add(TextSpan(text: t, style: _destaques.contains(t.toLowerCase()) ? amarelo : base));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final k = largura / 300;
    final tipo = switch ('${setup['tipo']}') { 'candle' => 'CANDLE', 'indicador' => 'INDICADOR', _ => 'ESTRATÉGIA' };
    final (dirTxt, dirCor, dirIcone) = switch ('${setup['direcao']}') {
      'venda' => ('Venda', const Color(0xFFFF4D6D), Icons.south_rounded),
      'ambos' => ('Ambos', _amarelo, Icons.swap_vert_rounded),
      _ => ('Compra', const Color(0xFF26D07C), Icons.north_rounded),
    };
    final compacta = largura < 200;
    final sub = '${setup['subtitulo'] ?? ''}'.trim();
    final fita = sub.isNotEmpty ? sub : tipo[0] + tipo.substring(1).toLowerCase();
    return _cartaBase(
      largura: largura,
      setup: setup,
      nivel: nivel,
      fita: fita,
      corpo: compacta
          // carta pequena: só o tipo e o sentido, em letra grande
          ? Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(tipo, style: TextStyle(fontSize: 20 * k, height: 1.0, fontWeight: FontWeight.w900, color: const Color(0xFFC9D6FF), letterSpacing: 1 * k)),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(dirIcone, size: 22 * k, color: dirCor),
                    Text(dirTxt, style: TextStyle(fontSize: 22 * k, height: 1.0, fontWeight: FontWeight.w900, color: dirCor)),
                  ]),
                ]),
              ),
            )
          : Center(child: Text.rich(TextSpan(children: _spans(12 * k)), textAlign: TextAlign.center, maxLines: 4, overflow: TextOverflow.ellipsis)),
      rodape: compacta || rodape == null ? null : _rodape(k, rodape!),
      sobreJanela: compacta ? null : Align(
        alignment: Alignment.topRight,
        child: Padding(
          padding: EdgeInsets.all(6 * k),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 7 * k, vertical: 2 * k),
            decoration: BoxDecoration(color: const Color(0xCC0A1240), borderRadius: BorderRadius.circular(9 * k), border: Border.all(color: const Color(0xFF6E8CFF), width: 1.2 * k)),
            child: Text(tipo, style: TextStyle(fontSize: 8.5 * k, fontWeight: FontWeight.w900, color: const Color(0xFFBFD0FF), letterSpacing: .6 * k)),
          ),
        ),
      ),
    );
  }

  Widget _rodape(double k, RodapeCarta r) {
    Widget linha(Widget icone, String t1, String t2) => Padding(
          padding: EdgeInsets.symmetric(horizontal: 8 * k),
          child: Row(children: [
            icone,
            SizedBox(width: 7 * k),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: '$t1 ', style: TextStyle(fontSize: 11 * k, fontWeight: FontWeight.w800, color: const Color(0xFFE3E8FF))),
                  TextSpan(text: t2, style: TextStyle(fontSize: 12.5 * k, fontWeight: FontWeight.w900, color: _amarelo)),
                ])),
              ),
            ),
          ]),
        );
    return switch (r) {
      RodapeLiga(:final liga) => linha(_Cadeado(15 * k), 'Desbloqueie na', 'Liga $liga'),
      RodapeBonus(:final nivel) => linha(Icon(Icons.bolt_rounded, size: 18 * k, color: _amarelo), 'Nível $nivel ·', '+$nivel% nos ganhos'),
      RodapeFragmentos(:final tem, :final custo) => Padding(
          padding: EdgeInsets.symmetric(horizontal: 8 * k, vertical: 4 * k),
          child: Row(children: [
            Icon(Icons.extension_rounded, size: 16 * k, color: const Color(0xFFB57BFF)),
            SizedBox(width: 6 * k),
            Expanded(
              child: Stack(alignment: Alignment.center, children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(6 * k),
                  child: SizedBox(height: 13 * k, child: LinearProgressIndicator(value: custo <= 0 ? 1 : (tem / custo).clamp(0, 1).toDouble(), color: const Color(0xFF29B6F6), backgroundColor: const Color(0xFF0B0E26))),
                ),
                Text('$tem/$custo', style: TextStyle(fontSize: 9.5 * k, fontWeight: FontWeight.w900, color: Colors.white)),
              ]),
            ),
            SizedBox(width: 6 * k),
            Text('Faltam ${max(0, custo - tem)}', style: TextStyle(fontSize: 9.5 * k, fontWeight: FontWeight.w800, color: const Color(0xFF9FC4FF))),
          ]),
        ),
    };
  }
}

/// Os 6 números do jogador com este setup (a grade do botão "Ver meu desempenho").
class DesempenhoSetup extends StatelessWidget {
  const DesempenhoSetup({super.key, required this.est, this.k = 1});
  final Map est;
  final double k;

  static const _verde = Color(0xFF26D07C), _vermelho = Color(0xFFFF4D6D);

  @override
  Widget build(BuildContext context) {
    int n(String x) => (est[x] as num?)?.toInt() ?? 0;
    final taxa = est['taxa'] as num?, ret = est['retorno_medio'] as num?, lucro = est['lucro_total'] as num?, melhor = est['melhor_entrada'] as num?;
    String pct(num v) => '${v > 0 ? '+' : v < 0 ? '−' : ''}${v.abs().toStringAsFixed(1).replaceAll('.', ',')}%';
    String tc(num v) {
      final p = v.abs().toStringAsFixed(2).split('.');
      final mil = p[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
      return '${v > 0.004 ? '+' : v < -0.004 ? '−' : ''}T\$ $mil,${p[1]}';
    }

    Color corDe(num? v) => v == null ? Colors.white : (v > 0 ? _verde : (v < 0 ? _vermelho : Colors.white));
    Widget quadro(String rot, String valor, Color cor, [double? barra]) => Container(
          decoration: BoxDecoration(color: const Color(0xFF14183A), borderRadius: BorderRadius.circular(10 * k), border: Border.all(color: const Color(0xFF4B45D6), width: 1.6 * k)),
          padding: EdgeInsets.symmetric(horizontal: 6 * k, vertical: 1 * k),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(rot, style: TextStyle(fontSize: 9.5 * k, fontWeight: FontWeight.w600, color: const Color(0xFFAAB6E8))))),
            Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(valor, style: TextStyle(fontSize: 17 * k, fontWeight: FontWeight.w900, color: cor)))),
            if (barra != null)
              Padding(
                padding: EdgeInsets.fromLTRB(4 * k, 1 * k, 4 * k, 2 * k),
                child: ClipRRect(
                  key: const Key('barra_acerto'),
                  borderRadius: BorderRadius.circular(3 * k),
                  child: SizedBox(height: 5 * k, child: LinearProgressIndicator(value: barra.clamp(0, 1).toDouble(), color: cor, backgroundColor: const Color(0xFF0B0E26))),
                ),
              ),
          ]),
        );
    final quadros = [
      ('Ativações', '${n('ativacoes')}', Colors.white, null),
      ('Entradas', '${n('entradas')}', Colors.white, null),
      ('Acerto', taxa == null ? '—' : '${taxa.toInt()}%', taxa == null ? Colors.white : (taxa >= 50 ? _verde : _vermelho), taxa == null ? null : taxa / 100),
      ('Lucro total', lucro == null ? '—' : tc(lucro), corDe(lucro), null),
      ('Retorno médio', ret == null ? '—' : pct(ret), corDe(ret), null),
      ('Melhor entrada', melhor == null ? '—' : tc(melhor), corDe(melhor), null),
    ];
    return GridView.count(
      shrinkWrap: true,
      crossAxisCount: 2,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      mainAxisSpacing: 6 * k,
      crossAxisSpacing: 6 * k,
      childAspectRatio: 2.2,
      children: [for (final (r, v, cor, b) in quadros) quadro(r, v, cor, b)],
    );
  }
}

/// Verso da carta (a mesma moldura): como usar o setup (regra de entrada, stop e alvo), o nível com o bônus, uma linha do seu uso e o botão do desempenho completo.
class CartaNovaVerso extends StatelessWidget {
  const CartaNovaVerso({super.key, required this.setup, required this.largura});
  final Map<String, dynamic> setup;
  final double largura;

  static const _verde = Color(0xFF26D07C), _vermelho = Color(0xFFFF4D6D);

  @override
  Widget build(BuildContext context) {
    final k = largura / 300;
    final c = (setup['carta'] as Map?) ?? const {};
    String t(String x) => '${c[x] ?? ''}';
    final est = (setup['estatisticas'] as Map?) ?? const {};
    final entradas = (est['entradas'] as num?)?.toInt() ?? 0;
    final taxa = est['taxa'] as num?;
    final nivel = (setup['nivel'] as num?)?.toInt();
    final (dirTxt, dirCor) = switch ('${setup['direcao']}') {
      'venda' => ('Venda', _vermelho),
      'ambos' => ('Ambos', _amarelo),
      _ => ('Compra', _verde),
    };
    var gatilho = t('gatilho');
    if (gatilho.isEmpty) gatilho = '${setup['resumo'] ?? ''}';
    final alvo = t('alvo_curto').isEmpty ? t('alvo') : t('alvo_curto');
    final melhor = t('melhor');
    Widget item(Color cor, String texto, {int linhas = 2}) => Padding(
          padding: EdgeInsets.only(bottom: 2 * k),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: EdgeInsets.only(top: 2.5 * k), child: Container(width: 7 * k, height: 7 * k, decoration: BoxDecoration(color: cor, shape: BoxShape.circle))),
            SizedBox(width: 5 * k),
            Expanded(child: Text(texto, maxLines: linhas, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 9.6 * k, fontWeight: FontWeight.w600, color: const Color(0xFFDCE4FF), height: 1.1))),
          ]),
        );
    final compacta = largura < 200;
    final corpo = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: SizedBox(
        width: 200 * k,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          item(dirCor, '$dirTxt: $gatilho'),
          item(_amarelo, 'Stop: ${t('stop')}${alvo.isEmpty ? '' : ' | $alvo'}'),
          if (melhor.isNotEmpty) item(const Color(0xFFD7DDF0), melhor, linhas: 1),
        ]),
      ),
    );
    final linhaUso = entradas == 0 ? 'Sem entradas ainda' : '$entradas ${entradas == 1 ? 'entrada' : 'entradas'}${taxa == null ? '' : ' · ${taxa.toInt()}% de acerto'}';
    return _cartaBase(
      largura: largura,
      setup: setup,
      nivel: nivel,
      fita: 'Como usar',
      corpo: compacta ? Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text('Como usar', style: TextStyle(fontSize: 22 * k, fontWeight: FontWeight.w900, color: const Color(0xFFC9D6FF))))) : corpo,
      rodape: compacta
          ? null
          : Padding(
              padding: EdgeInsets.fromLTRB(8 * k, 2 * k, 4 * k, 2 * k),
              child: Row(children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(nivel == null ? 'Carta ainda bloqueada' : 'Nível $nivel · +$nivel% de bônus', style: TextStyle(fontSize: 10.5 * k, height: 1.1, fontWeight: FontWeight.w900, color: _amarelo)),
                      Text(linhaUso, style: TextStyle(fontSize: 8.8 * k, height: 1.1, fontWeight: FontWeight.w600, color: const Color(0xFF9FC4FF))),
                    ]),
                  ),
                ),
                SizedBox(width: 4 * k),
                GestureDetector(
                  key: const Key('ver_desempenho'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _abrirDesempenho(context, est),
                  child: Container(
                    width: 66 * k,
                    padding: EdgeInsets.symmetric(vertical: 2 * k, horizontal: 3 * k),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: const Color(0xFF7C3FE0), borderRadius: BorderRadius.circular(6 * k), border: Border.all(color: const Color(0xFFB57BFF), width: 1 * k)),
                    child: FittedBox(fit: BoxFit.scaleDown, child: Text('Ver meu\ndesempenho', textAlign: TextAlign.center, style: TextStyle(fontSize: 8.4 * k, fontWeight: FontWeight.w800, color: Colors.white, height: 1.05))),
                  ),
                ),
              ]),
            ),
      sobreJanela: compacta ? null : Stack(children: [
        Positioned(left: 6 * k, top: 6 * k, child: _selo(k, dirTxt.toUpperCase(), dirCor)),
        Positioned(right: 6 * k, top: 6 * k, child: _selo(k, 'STOP', _amarelo)),
      ]),
    );
  }

  static Widget _selo(double k, String t, Color cor) => Container(
        padding: EdgeInsets.symmetric(horizontal: 7 * k, vertical: 2 * k),
        decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(6 * k)),
        child: Text(t, style: TextStyle(fontSize: 9 * k, fontWeight: FontWeight.w900, color: cor == _amarelo ? const Color(0xFF3A2A00) : Colors.white)),
      );

  static void _abrirDesempenho(BuildContext context, Map est) => showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          backgroundColor: const Color(0xFF101A3A),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0xFF4B6CE0), width: 2)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('SEU DESEMPENHO', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: _amarelo, letterSpacing: 1)),
              const SizedBox(height: 12),
              DesempenhoSetup(est: est),
              const SizedBox(height: 12),
              TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Fechar')),
            ]),
          ),
        ),
      );
}

/// Dorso da carta (o logo do jogo): aparece antes de revelar uma carta nova, no cofre e na animação de abertura.
class CartaDorso extends StatelessWidget {
  const CartaDorso({super.key, required this.largura});
  final double largura;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: largura,
        height: largura * proporcaoCartaNova,
        child: Image.asset('assets/cartas/dorso_carta.webp', key: const Key('dorso_carta'), fit: BoxFit.fill, errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF14264F))),
      );
}
