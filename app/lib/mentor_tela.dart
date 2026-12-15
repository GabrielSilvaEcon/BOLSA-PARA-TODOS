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
  const MentorPartida({super.key, required this.dados});
  final Map dados;

  @override
  State<MentorPartida> createState() => _MentorPartidaState();
}

class _MentorPartidaState extends State<MentorPartida> {
  static const _chave = 'mentor_nivel';
  static String? _escolhido;                       // lembrado entre telas sem reler o aparelho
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
                    color: _nivel == e.key ? _roxo.withValues(alpha: 0.35) : const Color(0x66061433),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _nivel == e.key ? _ouro : const Color(0x553F78D8), width: _nivel == e.key ? 1.6 : 1),
                  ),
                  child: Text(e.value, textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: _nivel == e.key ? _ouro : _lilas)),
                ),
              ),
            ),
        ]),
      );

  static List<Map> _lista(Object? x) => [for (final e in (x is List ? x : const [])) if (e is Map) e];

  Widget _card({required IconData icone, required String titulo, required Color cor, required List<Widget> filhos}) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.all(14),
        decoration: ShapeDecoration(
          color: const Color(0xE60B1A44),
          shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: cor, width: 1.6)),
          shadows: [BoxShadow(color: cor.withValues(alpha: 0.35), blurRadius: 12)],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icone, color: cor, size: 22),
            const SizedBox(width: 8),
            Expanded(child: Text(titulo, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: cor, letterSpacing: .4))),
          ]),
          const SizedBox(height: 8),
          ...filhos,
        ]),
      );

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

  @override
  Widget build(BuildContext context) {
    final at = dados['atencao'] is Map ? dados['atencao'] as Map : null;
    final bem = _lista(dados['bem']), dif = _lista(dados['diferente']);
    final pad = dados['padroes'] is Map ? dados['padroes'] as Map : const {};
    final habitos = _lista(pad['habitos']), evol = _lista(pad['evolucao']);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        ClipOval(child: Image.asset('assets/home/mascote_principal.webp', width: 64, height: 64, fit: BoxFit.cover)),
        const SizedBox(width: 12),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('MENTOR TICKERHUNTERS', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: _ouro, letterSpacing: .5)),
          SizedBox(height: 2),
          Text('Sua evolução começa com suas decisões.', style: TextStyle(fontSize: 13, fontStyle: FontStyle.italic, color: _lilas)),
        ])),
      ]),
      _seletor(),
      _card(icone: Icons.insights_rounded, titulo: 'DIAGNÓSTICO DA PARTIDA', cor: _azul, filhos: [_txt('${dados['diagnostico'] ?? ''}', tam: 14.5, peso: FontWeight.w700)]),
      if (at != null)
        _card(icone: Icons.priority_high_rounded, titulo: 'PRINCIPAL PONTO DE ATENÇÃO', cor: _vermelho, filhos: [
          _txt('${at['titulo']}', tam: 15, peso: FontWeight.w900),
          const SizedBox(height: 6),
          _item('O que aconteceu', '${at['o_que']}', _vermelho),
          _item('Por que merece atenção', '${at['porque']}', _ouro),
          _item('Como melhorar', '${at['como']}', _verde),
        ]),
      if (bem.isNotEmpty)
        _card(icone: Icons.check_circle_rounded, titulo: 'VOCÊ FEZ BEM', cor: _verde, filhos: [for (final b in bem) _item('${b['titulo']}', '${b['texto']}', _verde)]),
      if (dif.isNotEmpty)
        _card(icone: Icons.alt_route_rounded, titulo: 'O QUE VOCÊ PODERIA TER FEITO DIFERENTE', cor: _ouro, filhos: [for (final d in dif) _item('${d['titulo']}', '${d['texto']}', _ouro)]),
      if (habitos.isNotEmpty || evol.isNotEmpty)
        _card(icone: Icons.history_rounded, titulo: 'SEU HISTÓRICO', cor: _roxo, filhos: [
          for (final h in habitos) _item('Hábito que se repete', '${h['texto']}', _vermelho),
          for (final e in evol) _item('Evolução', '${e['texto']}', _verde),
        ]),
      _card(icone: Icons.school_rounded, titulo: 'LIÇÃO DO MENTOR', cor: _roxo, filhos: [_txt('${(dados['licoes'] is Map ? (dados['licoes'] as Map)[_nivel] : null) ?? dados['licao'] ?? ''}')]),
      _card(icone: Icons.flag_rounded, titulo: 'DESAFIO PARA A PRÓXIMA PARTIDA', cor: _ouro, filhos: [_txt('${dados['desafio'] ?? ''}', peso: FontWeight.w700)]),
      const SizedBox(height: 8),
    ]);
  }
}
