import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../mensagens.dart' show EscreverTela;
import 'cla_api.dart';
import 'cla_arte.dart';
import 'cla_busca.dart';
import 'cla_casa.dart';
import 'cla_editar.dart';
import 'cla_guerra_viva.dart';
import 'cla_membros.dart';
import 'cla_social.dart';
import 'cla_tema.dart';

export 'cla_arte.dart' show BrasaoClan, brasoes;
export 'cla_busca.dart';
export 'cla_membros.dart';

/// "1.234,56" ou "1234.5" → centavos (só para ENVIAR ao servidor; quem valida limites é o servidor).
int? paraCentavos(String t) {
  var s = t.trim().replaceAll('T\$', '').replaceAll(' ', '');
  if (s.isEmpty) return null;
  if (s.contains(',')) {
    s = s.replaceAll('.', '').replaceAll(',', '.');
  }
  final v = double.tryParse(s);
  if (v == null || v <= 0) return null;
  return (v * 100).round();
}

Future<int?> pedirValor(BuildContext context, {required String titulo, String? dica, int? sugestao, String confirmar = 'Confirmar'}) {
  final c = TextEditingController(text: sugestao == null ? '' : (sugestao / 100).toStringAsFixed(2).replaceAll('.', ','));
  return showDialog<int>(
    context: context,
    builder: (ctx) => ClaTema(
      child: AlertDialog(
        backgroundColor: ClaCores.painel,
        title: Text(titulo),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          if (dica != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(dica, style: const TextStyle(color: ClaCores.texto2))),
          TextField(controller: c, autofocus: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(prefixText: 'T\$ ', labelText: 'Valor')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              final v = paraCentavos(c.text);
              if (v == null) return;
              Navigator.pop(ctx, v);
            },
            child: Text(confirmar),
          ),
        ],
      ),
    ),
  );
}

/// 1. Página inicial dos clãs.
class ClaInicio extends StatefulWidget {
  const ClaInicio({super.key, required this.api, ClaApi? cla}) : _cla = cla;
  final Api api;
  final ClaApi? _cla;
  @override
  State<ClaInicio> createState() => _ClaInicioState();
}

class _ClaInicioState extends State<ClaInicio> {
  late final ClaApi _c = widget._cla ?? ClaApi(widget.api);
  Map<String, dynamic>? _d;
  int _aba = 0; // 0 bate-papo, 1 guerra, 2 membros
  bool _aoVivo = false;
  bool _carregando = true;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar({bool forcar = false}) async {
    try {
      final r = await _c.meu(forcar: forcar);
      var aoVivo = false;
      final cla = r['cla'] as Map?;
      if (cla != null) {
        final id = cla['id'] as String;
        try {
          aoVivo = (await _c.guerraViva(id))['guerra']?['estado'] == 'ao_vivo';
        } catch (_) {}      // a etiqueta AO VIVO é enfeite: a aba abre a guerra mesmo assim
      }
      if (mounted) setState(() {
        _d = r;
        _aoVivo = aoVivo;
        if (cla == null) _aba = 0;
        _carregando = false;
        _erro = null;
      });
    } catch (e) {
      if (mounted) setState(() {
        _carregando = false;
        if (_d == null) _erro = e.toString(); // numa recarga que falhou, fica o que já estava na tela
      });
    }
  }

  Future<void> _abrir(Widget t) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => t));
    if (mounted) _carregar(forcar: true);
  }

  @override
  Widget build(BuildContext context) {
    final cla = _d?['cla'] as Map<String, dynamic>?;
    if (!_carregando && _erro == null) {
      if (cla != null) return _casa(cla);
      return ClaBusca(api: widget.api, cla: _c, convites: ((_d?['convites'] as List?) ?? const []).cast<Map<String, dynamic>>(), aoMudar: () => _carregar(forcar: true));
    }
    return ClaTema(
      child: Scaffold(
        backgroundColor: claNoite,
        body: Column(children: [
          TopoCla(u: escalaCla(MediaQuery.sizeOf(context).width), titulo: 'CLÃS'),
          Expanded(
            child: ClaEstado(
              carregando: _carregando,
              erro: _erro,
              aoTentar: () {
                setState(() {
                  _carregando = true;
                  _erro = null;
                });
                _carregar(forcar: true);
              },
            ),
          ),
        ]),
      ),
    );
  }

  void _irPara(int i) {
    if (i == 2 && _aba != 2) _carregar(forcar: true); // quem está online e os cargos, como estão agora
    setState(() => _aba = i);
  }

  Widget _menu(Map<String, dynamic> cla, double u) {
    final id = cla['id'] as String, cargo = cla['meu_cargo'] as String?;
    final gerencia = cargo == 'lider' || cargo == 'oficial';
    PopupMenuItem<String> item(String v, IconData ic, String t) => PopupMenuItem(value: v, child: ListTile(leading: Icon(ic, color: ClaCores.ouro), title: Text(t)));
    return PopupMenuButton<String>(
      tooltip: 'Gestão do clã',
      color: const Color(0xFF1B3A5A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFB08B4E), width: 1.5)),
      padding: EdgeInsets.zero,
      onSelected: (v) => switch (v) {
        'cargos' => showDialog<void>(context: context, builder: (_) => const CargosCla()),
        'recrutamento' => _abrir(ClaRecrutamento(api: _c, clanId: id, cargo: cargo!)),
        'moderacao' => _abrir(ClaModeracao(api: _c, clanId: id)),
        'editar' => _abrir(ClaEditar(api: _c, clanId: id)),
        _ => _abrir(EscreverTela(api: widget.api, paraCla: id)),   // aviso: só o líder (chega nas Mensagens de cada membro)
      },
      itemBuilder: (_) => [
        item('cargos', Icons.military_tech_outlined, 'Cargos do clã'),
        if (podeConvidar(cargo)) item('recrutamento', Icons.person_add_alt_1_outlined, 'Recrutamento'),
        if (gerencia) item('moderacao', Icons.shield_outlined, 'Moderação'),
        if (cargo == 'lider') item('editar', Icons.edit_outlined, 'Editar clã'),
        if (cargo == 'lider') item('aviso', Icons.campaign_outlined, 'Aviso para o clã'),
      ],
      child: RedondoCla(u: u, icone: Icons.settings_rounded, tam: 72),
    );
  }

  Map<String, String> _porEmail(Map cla, String campo) => {for (final m in ((cla['membros_lista'] as List?) ?? const []).whereType<Map>()) '${m['email']}': '${m[campo] ?? ''}'};

  /// MEU CLÃ: o salão com o brasão em cima, as três abas e, quase na tela toda, o bate-papo (ou a guerra, ou os membros).
  Widget _casa(Map<String, dynamic> cla) {
    final id = cla['id'] as String, cargo = cla['meu_cargo'] as String?, eu = _d?['eu'] as String? ?? '';
    final tela = MediaQuery.sizeOf(context), u = escalaCla(tela.width);
    final baixo = MediaQuery.viewInsetsOf(context).bottom > 0 || tela.height < 540;
    return ClaTema(
      child: Scaffold(
        backgroundColor: claNoite,
        body: Column(children: [
          TopoCla(u: u, titulo: 'MEU CLÃ', direita: _menu(cla, u)),
          SalaoCla(
            u: u,
            cla: cla,
            baixo: baixo,
            faixa: _aba != 0,
            abas: AbasCla(u: u, atual: _aba, membros: ((cla['membros'] as num?) ?? 0).toInt(), aoVivo: _aoVivo, aoTocar: _irPara),
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: Stack(children: [
                // o bate-papo continua montado nas outras abas: o texto que estava sendo escrito não se perde
                Offstage(
                  offstage: _aba != 0,
                  child: TickerMode(
                    enabled: _aba == 0,
                    child: ClaChat(
                      key: ValueKey('chat_$id'),
                      api: _c,
                      clanId: id,
                      eu: eu,
                      nomes: _porEmail(cla, 'nome'),
                      fotos: _porEmail(cla, 'avatar_img'),
                      cargos: _porEmail(cla, 'cargo'),
                      moderador: cargo == 'lider' || cargo == 'oficial',
                      ativo: _aba == 0,
                      embutido: true,
                      trocas: true,
                    ),
                  ),
                ),
                if (_aba == 1) ClaGuerraViva(api: _c, clanId: id, eu: eu, fotos: _porEmail(cla, 'avatar_img')),
                if (_aba == 2) ClaMembros(api: _c, cla: cla, eu: eu, aoMudar: () => _carregar(forcar: true)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// 2. Busca de clãs (com paginação e ordenação).
/// 3. Criação de clã. O servidor valida tudo (nome, sigla, limites, taxa, saldo); o app só envia com uma `chave` de operação.
class ClaCriar extends StatefulWidget {
  const ClaCriar({super.key, required this.api, required this.cla});
  final Api api;
  final ClaApi cla;
  @override
  State<ClaCriar> createState() => _ClaCriarState();
}

class _ClaCriarState extends State<ClaCriar> {
  final _nome = TextEditingController(), _sigla = TextEditingController(), _lema = TextEditingController(), _desc = TextEditingController();
  String _brasao = brasoes.first;
  bool _publico = true, _aprov = false, _enviando = false;
  final String _chave = chaveOp();
  String? _erro;

  Future<void> _criar() async {
    setState(() {
      _enviando = true;
      _erro = null;
    });
    try {
      await widget.cla.criar({
        'chave': _chave,
        'nome': _nome.text,
        'sigla': _sigla.text,
        'lema': _lema.text,
        'descricao': _desc.text,
        'brasao': _brasao,
        'publico': _publico,
        'aprovacao_manual': _aprov,
      });
      if (!mounted) return;
      Navigator.of(context).maybePop(); // a tela dos clãs recarrega e já abre o clã novo
    } catch (e) {
      if (mounted) setState(() {
        _enviando = false;
        _erro = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) => ClaTela(
        titulo: 'Criar clã',
        child: ListView(padding: const EdgeInsets.all(14), children: [
          TextField(controller: _nome, maxLength: 24, decoration: const InputDecoration(labelText: 'Nome do clã')),
          TextField(controller: _sigla, maxLength: 4, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'Sigla (2 a 4 letras)')),
          TextField(controller: _lema, maxLength: 60, decoration: const InputDecoration(labelText: 'Lema')),
          TextField(controller: _desc, maxLength: 300, maxLines: 3, decoration: const InputDecoration(labelText: 'Descrição')),
          const ClaTitulo('Brasão'),
          EscolhaBrasao(atual: _brasao, aoEscolher: (b) => setState(() => _brasao = b)),
          const ClaTitulo('Recrutamento'),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: _publico, onChanged: (v) => setState(() => _publico = v), title: const Text('Clã público'), subtitle: const Text('Privado: só entra por convite ou solicitação aprovada'), activeColor: ClaCores.ouro),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: _aprov, onChanged: (v) => setState(() => _aprov = v), title: const Text('Aprovar solicitações'), subtitle: const Text('Mesmo sendo público, quem quer entrar precisa ser aprovado'), activeColor: ClaCores.ouro),
          const SizedBox(height: 8),
          const Text('Criar um clã tem uma taxa em T\$ definida pelo servidor (não volta). Entrar em um clã é grátis.', style: TextStyle(color: ClaCores.texto2, fontSize: 12, height: 1.3)),
          if (_erro != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_erro!, style: const TextStyle(color: ClaCores.vermelho))),
          const SizedBox(height: 14),
          ClaBotao('Criar clã', aoPressionar: _criar, ocupado: _enviando),
        ]),
      );
}

/// 5. Recrutamento: solicitações pendentes, convites (o olheiro só convida) e regras de entrada.
class ClaRecrutamento extends StatefulWidget {
  const ClaRecrutamento({super.key, required this.api, required this.clanId, required this.cargo});
  final ClaApi api;
  final String clanId;
  final String cargo;
  @override
  State<ClaRecrutamento> createState() => _ClaRecrutamentoState();
}

class _ClaRecrutamentoState extends State<ClaRecrutamento> {
  List<Map<String, dynamic>> _sol = [];
  bool _carregando = true;
  String? _erro;
  final _email = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.cargo != 'veterano') _carregar(); // o olheiro só convida: os pedidos são do líder e dos gestores
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.api.solicitacoes(widget.clanId);
      if (mounted) setState(() {
        _sol = (r['itens'] as List).cast<Map<String, dynamic>>();
        _carregando = false;
        _erro = null;
      });
    } catch (e) {
      if (mounted) setState(() {
        _carregando = false;
        _erro = e.toString();
      });
    }
  }

  Future<void> _decidir(Map<String, dynamic> s, bool ok) async {
    try {
      await widget.api.decidirSolicitacao(widget.clanId, s['id'] as String, ok);
      await _carregar();
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
    }
  }

  Future<void> _convidar() async {
    try {
      await widget.api.convidar(widget.clanId, _email.text.trim());
      _email.clear();
      if (mounted) aviso(context, 'Convite enviado.');
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
    }
  }

  @override
  Widget build(BuildContext context) => ClaTela(
        titulo: 'Recrutamento',
        child: ListView(padding: const EdgeInsets.all(14), children: [
          const ClaTitulo('Convidar jogador'),
          Row(children: [
            Expanded(child: TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(hintText: 'E-mail do jogador', isDense: true))),
            const SizedBox(width: 8),
            FilledButton(onPressed: _convidar, child: const Text('Convidar')),
          ]),
          if (widget.cargo == 'veterano')
            const Padding(padding: EdgeInsets.only(top: 14), child: Text('O convite aparece para o jogador na tela Clãs. Quem aceita entra direto.', style: TextStyle(color: ClaCores.texto2)))
          else ...[
          const ClaTitulo('Solicitações para entrar'),
          if (_carregando)
            const Center(child: CircularProgressIndicator(color: ClaCores.ouro))
          else if (_erro != null)
            ClaEstado(erro: _erro, aoTentar: _carregar)
          else if (_sol.isEmpty)
            const Text('Nenhuma solicitação pendente.', style: TextStyle(color: ClaCores.texto2))
          else
            for (final s in _sol)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ClaPainel(
                  child: Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text((s['email'] as String).split('@').first, style: const TextStyle(fontWeight: FontWeight.w800)), if ((s['mensagem'] as String).isNotEmpty) Text(s['mensagem'] as String, style: const TextStyle(color: ClaCores.texto2, fontSize: 12))])),
                    TextButton(onPressed: () => _decidir(s, false), child: const Text('Recusar')),
                    FilledButton(onPressed: () => _decidir(s, true), child: const Text('Aceitar')),
                  ]),
                ),
              ),
          const Padding(padding: EdgeInsets.only(top: 8), child: Text('Quem é aceito ainda precisa tocar em Entrar para concluir a entrada.', style: TextStyle(color: ClaCores.texto2, fontSize: 12))),
          ],
        ]),
      );
}

/// Mensagens privadas: escolhe um membro e abre a conversa (o chat privado é o mesmo componente, com o par).
class ClaPrivadas extends StatelessWidget {
  const ClaPrivadas({super.key, required this.api, required this.clanId, required this.eu, required this.membros});
  final ClaApi api;
  final String clanId;
  final String eu;
  final List<Map<String, dynamic>> membros;

  @override
  Widget build(BuildContext context) {
    final outros = membros.where((m) => m['email'] != eu).toList();
    return ClaTela(
      titulo: 'Mensagens privadas',
      child: outros.isEmpty
          ? const ClaEstado(vazio: 'Você é o único membro por enquanto.')
          : ListView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: outros.length,
              itemBuilder: (c, i) {
                final m = outros[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ClaPainel(
                    aoTocar: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ClaChat(api: api, clanId: clanId, eu: eu, com: m['email'] as String, titulo: m['nome'] as String))),
                    child: Row(children: [
                      Container(width: 10, height: 10, decoration: BoxDecoration(shape: BoxShape.circle, color: m['online'] == true ? ClaCores.verde : ClaCores.borda)),
                      const SizedBox(width: 10),
                      Expanded(child: Text(m['nome'] as String, style: const TextStyle(fontWeight: FontWeight.w700))),
                      const Icon(Icons.chevron_right, color: ClaCores.texto2),
                    ]),
                  ),
                );
              },
            ),
    );
  }
}
