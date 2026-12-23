import 'package:flutter/material.dart';

import '../perfil_jogador.dart' show FotoPerfil;
import '../perfil_pecas.dart' show TextoOuro, rubik;
import 'cla_api.dart';
import 'cla_arte.dart';
import 'cla_busca.dart' show FichaCla;
import 'cla_casa.dart';
import 'cla_pecas.dart';
import 'cla_recrutar.dart';
import 'cla_tema.dart';

const _ordemCargo = {'lider': 0, 'oficial': 1, 'veterano': 2, 'membro': 3};

/// "2026-03-14T03:00:00.000Z" → "03/2026" (horário de Brasília).
String mesAno(String? iso) {
  final d = DateTime.tryParse(iso ?? '')?.toUtc().subtract(const Duration(hours: 3));
  return d == null ? '—' : '${d.month.toString().padLeft(2, '0')}/${d.year}';
}

/// O que cada registro do histórico diz, com o desenho dele.
(String, IconData) registroCla(Map h) {
  final para = cargosNome[(h['detalhe'] is Map ? h['detalhe'] as Map : const {})['para']];
  return switch ('${h['tipo']}') {
    'criou' => ('Criou o clã', Icons.flag_rounded),
    'entrou' => ('Entrou no clã', Icons.login_rounded),
    'saiu' => ('Saiu do clã', Icons.logout_rounded),
    'expulso' => ('Expulso pelo líder', Icons.person_remove_rounded),
    'promovido' => (para == null ? 'Promovido' : 'Promovido a $para', Icons.keyboard_double_arrow_up_rounded),
    'rebaixado' => (para == null ? 'Cargo alterado' : 'Passou a $para', Icons.keyboard_double_arrow_down_rounded),
    'lider_alterado' => ('Virou líder', Icons.military_tech_rounded),
    'dissolvido' => ('Clã encerrado', Icons.block_rounded),
    'sucessao_falhou' => ('Troca de líder não concluída', Icons.history_rounded),
    'silenciado' => ('Silenciado no bate-papo', Icons.volume_off_rounded),
    'mensagem_ocultada_auto' => ('Mensagem ocultada por denúncias', Icons.visibility_off_rounded),
    'mural_removido' => ('Aviso removido', Icons.delete_outline_rounded),
    final t when t.startsWith('denuncia_') => ('Denúncia analisada', Icons.shield_rounded),
    final t when t.startsWith('guerra_') => ('Guerra encerrada', Icons.sports_kabaddi_rounded),
    _ => ('Registro do clã', Icons.history_rounded),
  };
}

/// A aba MEMBROS: o resumo do clã, a lista (ou o histórico) e os botões de convidar e de sair.
class ClaMembros extends StatefulWidget {
  const ClaMembros({super.key, required this.api, required this.cla, required this.eu, required this.aoMudar});
  final ClaApi api;
  final Map<String, dynamic> cla;
  final String eu;

  /// Mudou algo no clã (cargo, liderança, saída): quem mostra a aba busca os dados de novo.
  final Future<void> Function() aoMudar;
  @override
  State<ClaMembros> createState() => _ClaMembrosState();
}

class _ClaMembrosState extends State<ClaMembros> {
  final List<Map<String, dynamic>> _hist = [];
  bool _historico = false, _buscando = false, _fim = false, _saindo = false;
  String? _erro;

  String get _id => widget.cla['id'] as String;
  String get _cargo => widget.cla['meu_cargo'] as String? ?? 'membro';

  List<Map<String, dynamic>> get _membros {
    final l = ((widget.cla['membros_lista'] as List?) ?? const []).whereType<Map>().map((m) => m.cast<String, dynamic>()).toList();
    int o(Map m) => (_ordemCargo[m['cargo']] ?? 3) * 2 + (m['online'] == true ? 0 : 1);
    return l..sort((a, b) => o(a) != o(b) ? o(a).compareTo(o(b)) : '${a['desde']}'.compareTo('${b['desde']}'));
  }

  Future<void> _maisHistorico({bool zerar = false}) async {
    if (_buscando) return;
    setState(() {
      _buscando = true;
      _erro = null;
    });
    try {
      final r = await widget.api.historico(_id, antes: zerar || _hist.isEmpty ? null : _hist.last['criado_em'] as String);
      final novos = ((r['itens'] as List?) ?? const []).cast<Map<String, dynamic>>();
      if (!mounted) return;
      setState(() {
        if (zerar) _hist.clear();
        _hist.addAll(novos);
        _fim = novos.length < 30;
      });
    } catch (e) {
      if (mounted) setState(() => _erro = e.toString());
    } finally {
      if (mounted) setState(() => _buscando = false);
    }
  }

  Future<void> _fazer(Future<Object?> Function() acao, String feito) async {
    try {
      await acao();
      if (mounted) aviso(context, feito);
      await widget.aoMudar();
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
    }
  }

  Future<void> _acao(String v, Map<String, dynamic> m) async {
    final email = m['email'] as String, nome = m['nome'] as String;
    if (v == 'expulsar') {
      final ok = await perguntarCla(context, titulo: 'Expulsar $nome?', sim: 'EXPULSAR', cor: CorBotao.vermelho, corpo: Text('$nome sai do clã na hora e só volta com um convite ou se você aceitar um novo pedido.', textAlign: TextAlign.center, style: rubik(15, cor: const Color(0xFFD3DEE6))));
      if (ok && mounted) await _fazer(() => widget.api.expulsar(_id, email), '$nome foi expulso do clã.');
      return;
    }
    if (v == 'lideranca') {
      final ok = await perguntarCla(context, titulo: 'Passar a liderança?', sim: 'PASSAR', cor: CorBotao.vermelho, corpo: Text('$nome vira líder do clã e você deixa de ser. Só $nome poderá devolver.', textAlign: TextAlign.center, style: rubik(15, cor: const Color(0xFFD3DEE6))));
      if (ok && mounted) await _fazer(() => widget.api.lideranca(_id, email), '$nome agora é líder do clã.');
      return;
    }
    await _fazer(() => widget.api.cargo(_id, email, v), '$nome agora é ${cargosNome[v]!.toLowerCase()}.');
  }

  Future<void> _sair() async {
    final outros = _membros.length > 1, lider = _cargo == 'lider';
    if (lider && outros) {
      aviso(context, 'Antes de sair, passe a liderança para outro membro: toque nos três pontinhos ao lado do nome.', erro: true);
      return;
    }
    final ok = await perguntarCla(context, titulo: 'Sair do clã?', sim: 'SAIR', nao: 'FICAR', cor: CorBotao.vermelho, corpo: Text(lider ? 'Só você está no clã: ao sair, ele será encerrado.' : 'Você pode entrar em outro clã depois.', textAlign: TextAlign.center, style: rubik(15, cor: const Color(0xFFD3DEE6))));
    if (!ok || !mounted) return;
    setState(() => _saindo = true);
    await _fazer(() => widget.api.sair(_id), 'Você saiu do clã.');
    if (mounted) setState(() => _saindo = false);
  }

  @override
  Widget build(BuildContext context) {
    final u = escalaCla(MediaQuery.sizeOf(context).width);
    final membros = _membros;
    return Column(children: [
      Expanded(
        child: ListaCla(
          key: ValueKey(_historico),
          u: u,
          altCabeca: 465,
          cabeca: Column(children: [
            SizedBox(height: 48 * u),
            _resumo(u, membros),
            SizedBox(height: 36 * u),
            Row(children: [
              for (final (i, (k, t)) in [('mb_lista', 'LISTA'), ('mb_historico', 'HISTÓRICO')].indexed) ...[
                if (i == 1) SizedBox(width: 38 * u),
                Expanded(
                  child: BotaoGuerra(t, key: Key(k), alt: 100 * u, tam: 42.5 * u, aceso: _historico == (i == 1), cor: _historico == (i == 1) ? CorBotao.ouro : CorBotao.azul, aoTocar: () {
                    if (_historico == (i == 1)) return;
                    setState(() => _historico = i == 1);
                    if (_historico) _maisHistorico(zerar: true);
                  }),
                ),
              ],
            ]),
            SizedBox(height: 36 * u),
          ]),
          aoPuxar: () => _historico ? _maisHistorico(zerar: true) : widget.aoMudar(),
          quantos: _historico ? _hist.length + 1 : membros.length,
          item: (_, i) => _historico ? _registro(u, i) : _linha(u, membros[i]),
        ),
      ),
      RodapeCla(
        u: u,
        child: Row(children: [
          Expanded(
            child: podeConvidar(_cargo)
                ? BotaoGuerra('CONVIDAR', key: const Key('mb_convidar'), alt: 112 * u, tam: 42 * u, cor: CorBotao.azul, arte: 'ic_convite', aoTocar: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ClaRecrutar(api: widget.api, cla: widget.cla))))
                : BotaoGuerra('CARGOS', key: const Key('mb_cargos'), alt: 112 * u, tam: 42 * u, cor: CorBotao.azul, icone: Icons.military_tech_rounded, aoTocar: () => showDialog<void>(context: context, builder: (_) => const CargosCla())),
          ),
          SizedBox(width: 38 * u),
          Expanded(child: BotaoGuerra('SAIR DO CLÃ', key: const Key('mb_sair'), alt: 112 * u, tam: 42 * u, cor: CorBotao.vermelho, arte: 'ic_sair', ocupado: _saindo, aoTocar: _saindo ? null : _sair)),
        ]),
      ),
    ]);
  }

  Widget _resumo(double u, List<Map<String, dynamic>> membros) {
    final c = widget.cla, lema = '${c['lema'] ?? ''}'.trim(), desc = '${c['descricao'] ?? ''}'.trim();
    final online = membros.where((m) => m['online'] == true).length;
    return Semantics(
      button: true,
      child: GestureDetector(
        key: const Key('mb_resumo'),
        onTap: () => showDialog<void>(context: context, builder: (_) => FichaCla(api: widget.api, clan: c, membro: true)), // o lema e a descrição por inteiro
        child: PainelGuerra(
          u: u,
          padding: EdgeInsets.fromLTRB(40 * u, 34 * u, 44 * u, 30 * u),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: 159 * u),
            child: Row(children: [
              BrasaoClan(brasao: c['brasao'] as String?, tamanho: 126 * u),
              SizedBox(width: 34 * u),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  TextoOuro(lema.isEmpty ? '${c['nome']}' : lema, tam: (lema.length > 24 ? 37 : 48.5) * u, peso: FontWeight.w500, linhas: 2),
                  if (desc.isNotEmpty) Padding(padding: EdgeInsets.only(top: 6 * u), child: Text(desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: rubik(33.5 * u, cor: claApagado))),
                ]),
              ),
              SizedBox(width: 20 * u),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                TextoOuro('${c['membros']}/${c['max_membros'] ?? 20}', tam: 50.5 * u),
                Text('membros', style: rubik(33 * u, cor: claApagado)),
                SizedBox(height: 12 * u),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 21 * u, height: 21 * u, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF45C765), boxShadow: [BoxShadow(color: const Color(0x8045C765), blurRadius: 10 * u)])),
                  SizedBox(width: 14 * u),
                  Text('$online online', style: rubik(32.5 * u, cor: const Color(0xFF45C765))),
                ]),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _linha(double u, Map<String, dynamic> m) {
    final cargo = m['cargo'] as String? ?? 'membro', lider = cargo == 'lider', souEu = m['email'] == widget.eu;
    final mando = _cargo == 'lider', menu = mando && !lider && !souEu;
    PopupMenuItem<String> item(String v, IconData ic, String t, {Color cor = Colors.white, String? sub}) => PopupMenuItem(
          value: v,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Icon(ic, size: 22, color: claOuroLetra),
              const SizedBox(width: 12),
              Flexible(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: rubik(15.5, cor: cor)), if (sub != null) Text(sub, style: rubik(12.5, cor: claApagado))])),
            ]),
          ),
        );
    return PainelGuerra(
      key: ValueKey('mb_${m['email']}'),
      u: u,
      ouro: lider,
      cores: lider ? const [Color(0xFF4D4335), Color(0xFF484532)] : (souEu ? const [Color(0xFF235262), Color(0xFF2B5263)] : const [Color(0xFF17384B), Color(0xFF132D44)]),
      borda: souEu && !lider ? const [Color(0xFF437B88), Color(0xFF3B6F7E)] : null,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: 156 * u),
        child: Row(children: [
          SizedBox(width: 33 * u),
          FotoPerfil(m, api: widget.api.api, tam: 122 * u, online: m['online'] == true),
          SizedBox(width: 35 * u),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(souEu ? 'Você' : '${m['nome']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(44 * u, p: FontWeight.w500)),
              SizedBox(height: 2 * u),
              Text(m['online'] == true ? 'Online agora' : 'No clã desde ${mesAno(m['desde'] as String?)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(34 * u, cor: lider ? const Color(0xFFA8AEAB) : claApagado)),
            ]),
          ),
          SizedBox(width: 14 * u),
          _Cargo(cargo, u: u),
          if (menu)
            PopupMenuButton<String>(
              key: ValueKey('mb_menu_${m['email']}'),
              tooltip: 'Opções de ${m['nome']}',
              color: const Color(0xFF1B3A5A),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFB08B4E), width: 1.5)),
              padding: EdgeInsets.zero,
              onSelected: (v) => _acao(v, m),
              itemBuilder: (_) => [
                for (final (c, ic) in const [('oficial', Icons.star_rounded), ('veterano', Icons.person_search_rounded), ('membro', Icons.person_rounded)])
                  if (c != cargo) item(c, ic, _ordemCargo[c]! < _ordemCargo[cargo]! ? 'Promover a ${cargosNome[c]}' : 'Rebaixar a ${cargosNome[c]}', sub: cargosFaz[c]),
                item('lideranca', Icons.military_tech_rounded, 'Passar a liderança'),
                item('expulsar', Icons.person_remove_rounded, 'Expulsar do clã', cor: const Color(0xFFFF9B94)),
              ],
              child: Padding(padding: EdgeInsets.fromLTRB(37 * u, 22 * u, 32 * u, 22 * u), child: RedondoCla(u: u * 92 / 110, icone: Icons.more_horiz_rounded, tam: 66)),
            )
          else
            SizedBox(width: (mando ? 161 : 36) * u),
        ]),
      ),
    );
  }

  Widget _registro(double u, int i) {
    if (i == _hist.length) {
      if (_erro != null) return RecadoCla(u: u, texto: _erro, aoTentar: _maisHistorico);
      if (_buscando) return RecadoCla(u: u);
      if (_hist.isEmpty) return RecadoCla(u: u, texto: 'Sem registros ainda.');
      return _fim ? const SizedBox.shrink() : Center(child: SizedBox(width: 420 * u, child: BotaoGuerra('VER MAIS', alt: 96 * u, cor: CorBotao.azul, tam: 37 * u, aoTocar: _maisHistorico)));
    }
    final h = _hist[i];
    final (texto, icone) = registroCla(h);
    return PainelGuerra(
      u: u,
      padding: EdgeInsets.symmetric(horizontal: 33 * u, vertical: 20 * u),
      child: Row(children: [
        Container(width: 92 * u, height: 92 * u, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF122A40), border: Border.all(color: const Color(0xFFB08B4E), width: 4 * u)), child: Icon(icone, size: 52 * u, color: claOuroLetra)),
        SizedBox(width: 32 * u),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${h['nome'] ?? '${h['email']}'.split('@').first}', maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(39 * u, p: FontWeight.w500)),
            Text(texto, style: rubik(33.5 * u, cor: const Color(0xFFB9C8D3))),
          ]),
        ),
        SizedBox(width: 14 * u),
        Text(dataBr(h['criado_em'] as String?).replaceFirst(' ', '\n'), textAlign: TextAlign.right, style: rubik(30 * u, cor: claApagado)),
      ]),
    );
  }
}

/// Os cargos do clã e o que cada um pode fazer.
class CargosCla extends StatelessWidget {
  const CargosCla({super.key});
  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: const Color(0xFF17324A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0xFFB08B4E), width: 1.6)),
        title: Text('Cargos do clã', textAlign: TextAlign.center, style: rubik(20, p: FontWeight.w600, cor: claOuroLetra)),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final c in cargosNome.keys) ...[
              _Cargo(c, u: .44),
              Padding(padding: const EdgeInsets.only(top: 6, bottom: 16), child: Text(cargosFaz[c]!, style: rubik(14.5, cor: const Color(0xFFD3DEE6)))),
            ],
            Text('Só o líder dá os cargos. Se ele ficar 30 dias sem abrir o clã, assume o membro ativo de maior cargo.', style: rubik(13, cor: claApagado)),
          ]),
        ),
        actions: [BotaoGuerra('ENTENDI', alt: 44, cor: CorBotao.ouro, tam: 15, aoTocar: () => Navigator.pop(context))],
      );
}

/// A etiqueta do cargo: dourada com coroa, azul ou verde-água; "Membro" é só texto.
class _Cargo extends StatelessWidget {
  const _Cargo(this.cargo, {required this.u});
  final String cargo;
  final double u;
  @override
  Widget build(BuildContext context) {
    final nome = cargosNome[cargo] ?? cargo;
    final (fundo, letra) = switch (cargo) {
      'lider' => (const [Color(0xFFF0C669), Color(0xFFE0B052)], const Color(0xFF4A3410)),
      'oficial' => (const [Color(0xFF72B4E8), Color(0xFF61A4D8)], const Color(0xFF12304F)),
      'veterano' => (const [Color(0xFF4FC6BC), Color(0xFF3FB1A9)], const Color(0xFF0E3A3D)),
      _ => (null, claApagado),
    };
    if (fundo == null) return Text(nome, style: rubik(34.5 * u, cor: letra));
    return Container(
      height: 58 * u,
      padding: EdgeInsets.symmetric(horizontal: 18.5 * u),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12 * u), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: fundo), boxShadow: [BoxShadow(color: const Color(0x66050B16), blurRadius: 5 * u, offset: Offset(0, 3 * u))]),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (cargo == 'lider') ...[CustomPaint(size: Size(36 * u, 30 * u), painter: _Coroa(letra)), SizedBox(width: 13 * u)],
        Text(nome.toUpperCase(), textScaler: TextScaler.noScaling, style: rubik(32 * u, p: FontWeight.w500, cor: letra)),
      ]),
    );
  }
}

class _Coroa extends CustomPainter {
  _Coroa(this.cor);
  final Color cor;
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..color = cor, w = s.width, h = s.height;
    c.drawPath(Path()..addPolygon([Offset(w * .04, h * .28), Offset(w * .29, h * .5), Offset(w * .5, h * .08), Offset(w * .71, h * .5), Offset(w * .96, h * .28), Offset(w * .86, h * .74), Offset(w * .14, h * .74)], true), p);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(w * .14, h * .83, w * .86, h), Radius.circular(h * .06)), p);
    for (final o in [Offset(w * .05, h * .24), Offset(w * .5, h * .07), Offset(w * .95, h * .24)]) {
      c.drawCircle(o, h * .09, p);
    }
  }

  @override
  bool shouldRepaint(_Coroa o) => o.cor != cor;
}
