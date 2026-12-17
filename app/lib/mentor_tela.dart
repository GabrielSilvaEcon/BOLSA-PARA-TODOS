// Aba Mentor da tela de resultado: o diagnóstico educativo da partida, montado no servidor (mentor.py) só com regras sobre o que o jogador fez.
// A tela só desenha: cabeçalho, diagnóstico, ponto de atenção, o que fez bem, o que poderia ter feito diferente, lição, desafio e a memória
// das últimas partidas (hábitos e evolução).
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _ouro = Color(0xFFF2B84B);
const _verde = Color(0xFF26D07C);
const _vermelho = Color(0xFFFF4D6D);
const _azul = Color(0xFF4FC3FF);
const _roxo = Color(0xFF9B6BFF);
const _lilas = Color(0xFFC8D6EE);

/// Nível de linguagem escolhido pelo jogador (vale para todas as partidas, guardado no aparelho). null = o sugerido pelo servidor.
const mentorNiveis = {'iniciante': 'Iniciante', 'intermediario': 'Intermediário', 'avancado': 'Avançado'};

class MentorPartida extends StatefulWidget {
  const MentorPartida({super.key, required this.dados, this.aoTreinar});
  final Map dados;

  /// Abre a Escola do Caçador no treino ligado ao desafio ({modulo, passo}). Sem ele, o botão não aparece.
  final void Function(Map escola)? aoTreinar;

  @override
  State<MentorPartida> createState() => _MentorPartidaState();
}

class _MentorPartidaState extends State<MentorPartida> {
  static const _chave = 'mentor_nivel';
  static String? _escolhido;
  bool _aula = false;                              // resumo curto; a aula completa abre no botão                       // lembrado entre telas sem reler o aparelho
  Map get dados => widget.dados;

  @override
  void initState() {
    super.initState();
    if (_escolhido == null) {
      SharedPreferences.getInstance().then((p) {
        final v = p.getString(_chave);
        if (v != null && mentorNiveis.containsKey(v) && mounted) setState(() => _escolhido = v);
      }).catchError((_) {});
    }
  }

  String get _nivel => _escolhido ?? (mentorNiveis.containsKey('${dados['nivel']}') ? '${dados['nivel']}' : 'iniciante');

  void _escolher(String n) {
    setState(() => _escolhido = n);
    SharedPreferences.getInstance().then((p) => p.setString(_chave, n)).catchError((_) => false);
  }

  Widget _seletor() => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(children: [
          for (final e in mentorNiveis.entries)
            Expanded(
              child: GestureDetector(
                onTap: () => _escolher(e.key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    gradient: _nivel == e.key
                        ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFD76A), Color(0xFFE09A1E)])
                        : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF173A7A), Color(0xFF0B1E48)]),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _nivel == e.key ? const Color(0xFFFFF1B8) : const Color(0x884F8FFF), width: 1.4),
                    boxShadow: _nivel == e.key ? [BoxShadow(color: _ouro.withValues(alpha: 0.55), blurRadius: 12)] : null,
                  ),
                  child: Text(e.value, textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: _nivel == e.key ? const Color(0xFF2A1600) : Colors.white)),
                ),
              ),
            ),
        ]),
      );

  static List<Map> _lista(Object? x) => [for (final e in (x is List ? x : const [])) if (e is Map) e];

  int _ordem = 0;   // ordem de entrada dos cartões (animação em cascata)

  Widget _card({required IconData icone, required String titulo, required Color cor, required List<Widget> filhos}) {
    final atraso = 90 * (_ordem++);
    return TweenAnimationBuilder<double>(
      key: ValueKey('$titulo-$_nivel'),
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 380 + atraso),
      curve: Interval(atraso / (380 + atraso), 1, curve: Curves.easeOutBack),
      builder: (_, v, filho) => Opacity(opacity: v.clamp(0, 1), child: Transform.translate(offset: Offset(0, 18 * (1 - v)), child: filho)),
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        decoration: ShapeDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [Color.lerp(const Color(0xFF0B1A44), cor, 0.28)!, const Color(0xF00B1A44), Color.lerp(const Color(0xFF0B1A44), cor, 0.12)!]),
          shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: cor, width: 2.2)),
          shadows: [BoxShadow(color: cor.withValues(alpha: 0.55), blurRadius: 16, spreadRadius: 0.5)],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(shape: BoxShape.circle, color: cor.withValues(alpha: 0.18), boxShadow: [BoxShadow(color: cor.withValues(alpha: 0.45), blurRadius: 10)]),
              child: Icon(icone, color: cor, size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(titulo, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: cor, letterSpacing: .5,
                shadows: [Shadow(color: cor.withValues(alpha: 0.6), blurRadius: 8)]))),
          ]),
          const SizedBox(height: 8),
          ...filhos,
        ]),
      ),
    );
  }

  static Widget _txt(String s, {double tam = 14, Color cor = Colors.white, FontWeight peso = FontWeight.w500}) =>
      Text(s, style: TextStyle(fontSize: tam, height: 1.35, color: cor, fontWeight: peso));

  Widget _item(String titulo, String texto, Color cor) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 6), child: Icon(Icons.circle, size: 8, color: cor)),
          const SizedBox(width: 8),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _txt(titulo, peso: FontWeight.w800),
            _txt(texto, tam: 13, cor: _lilas),
          ])),
        ]),
      );

  Widget _nota(Map n) {
    final v = n['valor'] is num ? (n['valor'] as num).toDouble() : null;
    final cor = v == null ? _lilas : (v >= 70 ? _verde : (v >= 40 ? _ouro : _vermelho));
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: _txt('${n['nome']}', peso: FontWeight.w800)),
          Text(v == null ? '—' : v.round().toString(), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: cor)),
        ]),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: (v ?? 0) / 100),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (_, k, __) => LinearProgressIndicator(value: k, minHeight: 8, color: cor, backgroundColor: const Color(0x33FFFFFF)),
          ),
        ),
        if (n['motivo'] != null) Padding(padding: const EdgeInsets.only(top: 3), child: _txt('${n['motivo']}', tam: 12.5, cor: _lilas)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final at = dados['atencao'] is Map ? dados['atencao'] as Map : null;
    final bem = _lista(dados['bem']), dif = _lista(dados['diferente']);
    final pad = dados['padroes'] is Map ? dados['padroes'] as Map : const {};
    final habitos = _lista(pad['habitos']), evol = _lista(pad['evolucao']);
    final num = pad['numeros'] is Map ? pad['numeros'] as Map : const {};
    final notasEvol = _lista(num['notas']);
    final estr = num['estrategia'] is Map ? num['estrategia'] as Map : null;
    final expec = num['expectativa'] is Map ? num['expectativa'] as Map : null;
    final leitura = _lista(dados['leitura']);
    final notas = _lista(dados['notas']);
    final fora = dados['fora'] is Map ? dados['fora'] as Map : null;
    _ordem = 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Container(
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: _ouro, width: 2.4),
              boxShadow: [BoxShadow(color: _ouro.withValues(alpha: 0.55), blurRadius: 14)]),
          child: ClipOval(child: Image.asset('assets/home/mascote_principal.webp', width: 72, height: 72, fit: BoxFit.cover)),
        ),
        const SizedBox(width: 12),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('MENTOR TICKERHUNTERS', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: _ouro, letterSpacing: .5,
              shadows: [Shadow(color: Color(0xAA000000), offset: Offset(0, 2), blurRadius: 3)])),
          SizedBox(height: 2),
          Text('Sua evolução começa com suas decisões.', style: TextStyle(fontSize: 13, fontStyle: FontStyle.italic, color: Colors.white)),
        ])),
      ]),
      _seletor(),
      _card(icone: Icons.insights_rounded, titulo: 'DIAGNÓSTICO DA PARTIDA', cor: _azul, filhos: [_txt('${dados['diagnostico'] ?? ''}', tam: 14.5, peso: FontWeight.w700)]),
      if (notas.isNotEmpty)
        _card(icone: Icons.speed_rounded, titulo: 'SUAS NOTAS', cor: _ouro, filhos: [
          _txt('Avaliam as suas decisões, não o lucro.', tam: 12, cor: _lilas),
          for (final n in notas) _nota(n),
        ]),
      if (at != null)
        _card(icone: Icons.priority_high_rounded, titulo: 'PRINCIPAL PONTO DE ATENÇÃO', cor: _vermelho, filhos: [
          _txt('${at['titulo']}', tam: 15, peso: FontWeight.w900),
          if (_aula) ...[
            const SizedBox(height: 6),
            _item('O que aconteceu', '${at['o_que']}', _vermelho),
            _item('Por que merece atenção', '${at['porque']}', _ouro),
          ],
          _item('Como melhorar', '${at['como']}', _verde),
        ]),
      _card(icone: Icons.school_rounded, titulo: 'LIÇÃO DO MENTOR', cor: _roxo, filhos: [_txt('${(dados['licoes'] is Map ? (dados['licoes'] as Map)[_nivel] : null) ?? dados['licao'] ?? ''}')]),
      _card(icone: Icons.flag_rounded, titulo: 'DESAFIO PARA A PRÓXIMA PARTIDA', cor: _ouro, filhos: [
        _txt('${dados['desafio'] ?? ''}', peso: FontWeight.w700),
        if (dados['escola'] is Map && widget.aoTreinar != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: () => widget.aoTreinar!(dados['escola'] as Map),
                style: FilledButton.styleFrom(backgroundColor: _ouro, foregroundColor: const Color(0xFF2A1600)),
                icon: const Icon(Icons.school_rounded, size: 18),
                label: const Text('Treinar isso na Escola', style: TextStyle(fontWeight: FontWeight.w900)),
              ),
            ),
          ),
      ]),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        onPressed: () => setState(() => _aula = !_aula),
        style: OutlinedButton.styleFrom(foregroundColor: _azul, side: const BorderSide(color: _azul, width: 1.6), padding: const EdgeInsets.symmetric(vertical: 12)),
        icon: Icon(_aula ? Icons.expand_less_rounded : Icons.menu_book_rounded),
        label: Text(_aula ? 'Fechar aula completa' : 'Ver aula completa', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
      ),
      if (_aula) ...[
        if (leitura.isNotEmpty)
          _card(icone: Icons.candlestick_chart_rounded, titulo: 'QUANDO VOCÊ ENTROU', cor: _azul, filhos: [
            for (final l in leitura) ...[
              if (l['mini'] is Map) Padding(padding: const EdgeInsets.only(top: 8), child: MiniGraficoEntrada(dados: l['mini'] as Map)),
              _item('O que o gráfico mostrava', '${l['texto']}', _azul),
            ],
          ]),
        if (bem.isNotEmpty)
          _card(icone: Icons.check_circle_rounded, titulo: 'VOCÊ FEZ BEM', cor: _verde, filhos: [for (final b in bem) _item('${b['titulo']}', '${b['texto']}', _verde)]),
        if (dif.isNotEmpty)
          _card(icone: Icons.alt_route_rounded, titulo: 'O QUE VOCÊ PODERIA TER FEITO DIFERENTE', cor: _ouro, filhos: [for (final d in dif) _item('${d['titulo']}', '${d['texto']}', _ouro)]),
        if (habitos.isNotEmpty || evol.isNotEmpty || notasEvol.isNotEmpty || estr != null || expec != null)
          _card(icone: Icons.history_rounded, titulo: 'SEU HISTÓRICO', cor: _roxo, filhos: [
            for (final h in habitos) _item('Hábito que se repete', '${h['texto']}', _vermelho),
            for (final e in evol) _item('Evolução', '${e['texto']}', _verde),
            for (final n in notasEvol) _item(n['sobe'] == true ? 'Nota subindo' : 'Nota caindo', '${n['texto']}', n['sobe'] == true ? _verde : _vermelho),
            if (estr != null) _item('Sua estratégia mais forte', '${estr['texto']}', _ouro),
            if (expec != null) _item('Seus números', '${expec['texto']}', _azul),
          ]),
        if (fora != null)
          _card(icone: Icons.visibility_rounded, titulo: 'ENQUANTO VOCÊ ESTAVA DE FORA', cor: _roxo, filhos: [
            _txt('${fora['texto']}', tam: 13.5),
            const SizedBox(height: 4),
            _txt('Só aprendizado: isto não muda nenhuma nota.', tam: 12, cor: _lilas),
          ]),
      ],
      const SizedBox(height: 8),
    ]);
  }
}


/// Miniatura do gráfico até a vela anterior à entrada (nada do futuro), com a média e a linha da entrada.
class MiniGraficoEntrada extends StatelessWidget {
  const MiniGraficoEntrada({super.key, required this.dados});
  final Map dados;

  @override
  Widget build(BuildContext context) => Container(
        height: 110,
        decoration: BoxDecoration(color: const Color(0x55000000), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0x334FC3FF))),
        child: CustomPaint(painter: _PintorMini(dados), size: Size.infinite),
      );
}

class _PintorMini extends CustomPainter {
  _PintorMini(this.d);
  final Map d;

  @override
  void paint(Canvas c, Size s) {
    final vs = [for (final v in (d['velas'] is List ? d['velas'] as List : const [])) if (v is List && v.length == 4) [for (final x in v) (x as num).toDouble()]];
    if (vs.isEmpty) return;
    final e = (d['entrada'] as num?)?.toDouble();
    final m = (d['media'] as num?)?.toDouble();
    var lo = vs.map((v) => v[2]).reduce((a, b) => a < b ? a : b), hi = vs.map((v) => v[1]).reduce((a, b) => a > b ? a : b);
    for (final x in [e, m]) {
      if (x != null) {
        lo = x < lo ? x : lo;
        hi = x > hi ? x : hi;
      }
    }
    final pad = (hi - lo) * 0.08 + 1e-9;
    lo -= pad;
    hi += pad;
    const ml = 6.0, mr = 34.0, mv = 8.0;
    double y(double p) => mv + (hi - p) / (hi - lo) * (s.height - 2 * mv);
    final w = (s.width - ml - mr) / vs.length;
    for (var k = 0; k < vs.length; k++) {
      final v = vs[k];
      final x = ml + w * (k + 0.5);
      final cor = v[3] >= v[0] ? const Color(0xFF26D07C) : const Color(0xFFFF4D6D);
      final p = Paint()..color = cor;
      c.drawLine(Offset(x, y(v[1])), Offset(x, y(v[2])), p..strokeWidth = 1);
      final t = y(v[0] > v[3] ? v[0] : v[3]), b = y(v[0] > v[3] ? v[3] : v[0]);
      c.drawRect(Rect.fromLTRB(x - w * 0.32, t, x + w * 0.32, (b - t).abs() < 1 ? t + 1 : b), p);
    }
    if (m != null) {
      c.drawLine(Offset(ml, y(m)), Offset(s.width - mr, y(m)), Paint()..color = const Color(0xAAFFD66B)..strokeWidth = 1);
    }
    if (e != null) {
      final cor = d['direcao'] == 'baixa' ? const Color(0xFFFF4D6D) : const Color(0xFF26D07C);
      final yy = y(e);
      for (var x = ml; x < s.width - mr; x += 8) {
        c.drawLine(Offset(x, yy), Offset(x + 4, yy), Paint()..color = cor..strokeWidth = 1.4);
      }
      final tp = TextPainter(
          text: TextSpan(text: d['direcao'] == 'baixa' ? 'VENDA' : 'COMPRA', style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w900, color: cor)),
          textDirection: TextDirection.ltr)
        ..layout();
      tp.paint(c, Offset(s.width - mr + 2, yy - tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(_PintorMini o) => o.d != d;
}
