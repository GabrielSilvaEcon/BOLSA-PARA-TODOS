import 'dart:async';

import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/pecas.dart';

import 'api.dart';
import 'confirmacao.dart';
import 'cla/cla_api.dart' show chaveOp;
import 'cla/cla_arte.dart' show BrasaoClan;
import 'cla/cla_aviso.dart';
import 'cla/cla_casa.dart';
import 'cla/cla_pecas.dart';
import 'cla/cla_tema.dart';
import 'grafico_tela.dart' show rotaGrafico;
import 'navegacao.dart';
import 'notif_icones.dart';
import 'opcoes_jogador.dart' show motivoDaDenuncia;
import 'perfil_jogador.dart' show FotoPerfil;
import 'perfil_pecas.dart' show TextoOuro, rubik;
import 'social.dart' show SocialTela;
import 'toque.dart';

const _apagado = Color(0xFFA0B5C7);

/// Mensagens (o sino): conversas com amigos, avisos do clã e os alertas do sistema numa caixa só. O lápis abre "Nova mensagem".
/// O servidor decide tudo (quem é amigo, bloqueios, limite de envio); o app só mostra e pede.
class MensagensTela extends StatefulWidget {
  const MensagensTela({super.key, required this.api});
  final Api api;

  @override
  State<MensagensTela> createState() => _MensagensTelaState();
}

/// Abre as Mensagens por cima de tudo, na tela inteira.
Future<void> abrirMensagens(BuildContext context, Api api) => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => MensagensTela(api: api)));

String _dois(int n) => n.toString().padLeft(2, '0');

String quandoBr(Object? v) {
  final d = DateTime.tryParse(v?.toString() ?? '')?.toLocal();
  return d == null ? '' : '${_dois(d.day)}/${_dois(d.month)} ${_dois(d.hour)}:${_dois(d.minute)}';
}

/// Só o que ajuda a achar a mensagem: a hora se for de hoje, "ontem" ou o dia.
String quandoCurto(Object? v, {DateTime? agora}) {
  final d = DateTime.tryParse(v?.toString() ?? '')?.toLocal();
  if (d == null) return '';
  final a = agora ?? DateTime.now(), dias = DateTime.utc(a.year, a.month, a.day).difference(DateTime.utc(d.year, d.month, d.day)).inDays;
  return dias <= 0 ? '${_dois(d.hour)}:${_dois(d.minute)}' : dias == 1 ? 'ontem' : '${_dois(d.day)}/${_dois(d.month)}${d.year == a.year ? '' : '/${_dois(d.year % 100)}'}';
}

class _MensagensTelaState extends State<MensagensTela> {
  List<Map<String, dynamic>> _conversas = [], _avisos = [], _sistema = [];
  bool _carregando = true, _semMensagens = false;
  String? _erro;
  int _aba = 0;

  @override
  void initState() {
    super.initState();
    final antes = widget.api.lembrar('/mensagens');
    if (antes != null) _receber(antes);
    _carregar();
  }

  void _receber(Map<String, dynamic> r) {
    _conversas = _lista(r['conversas']);
    _avisos = _lista(r['avisos']);
    _sistema = _lista(r['sistema']);
    _semMensagens = false;
    _carregando = false;
    _erro = null;
  }

  List<Map<String, dynamic>> _lista(Object? v) => ((v as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();

  Future<void> _carregar() async {
    try {
      final r = await widget.api.get('/mensagens');
      if (!mounted) return;
      setState(() => _receber(r));
    } catch (_) {
      // servidor ainda sem Mensagens: mostra só os alertas, como o sino antigo
      try {
        final a = await widget.api.get('/alertas');
        if (!mounted) return;
        setState(() {
          _sistema = _lista(a['itens']);
          _semMensagens = true;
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
  }

  /// Tocar no alerta marca como lido e leva ao assunto: o gráfico, os Amigos ou, sem destino, o texto inteiro.
  Future<void> _lerAlerta(Map<String, dynamic> n) async {
    if (n['lida'] != true && n['id'] != null) {
      setState(() => n['lida'] = true);
      widget.api.post('/alertas/lidas', {'ids': ['${n['id']}']}).then((_) => saldoMudou.value++).catchError((_) => 0);
    }
    final g = n['grafico'];
    if (g is Map) {
      await Navigator.of(context).push(rotaGrafico(widget.api, caminho: '${g['caminho']}', codigo: '${g['codigo']}', moeda: '${g['moeda']}'));
    } else if (n['pagina'] == 'jogos-amigos' || _tipo(n) == 'amizade') {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SocialTela(api: widget.api)));
    } else {
      await _ler('${n['titulo'] ?? ''}', '${n['texto'] ?? ''}');
    }
  }

  Future<void> _abrirAviso(Map<String, dynamic> a) async {
    if (_avisos.any((x) => x['novo'] == true)) {
      setState(() {
        for (final x in _avisos) {
          x['novo'] = false;
        }
      });
      widget.api.post('/mensagens/avisos/vistos').then((_) => saldoMudou.value++).catchError((_) => 0);
    }
    await _ler('${a['titulo']} · ${a['clan']}', '${a['texto']}');
  }

  Future<void> _ler(String titulo, String texto) =>
      mostrarRecado(context, titulo: titulo, texto: texto, botao: 'FECHAR');

  Future<void> _abrirConversa(Map<String, dynamic> c) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ConversaTela(api: widget.api, com: '${c['com_h']}', nome: '${c['nome'] ?? 'Jogador'}', foto: c['avatar_img'])));
    if (mounted) _carregar();
  }

  Future<void> _escrever() async {
    if (_semMensagens) {
      aviso(context, 'Mensagens ainda não estão disponíveis. Tente mais tarde.');
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NovaMensagem(api: widget.api)));
    if (mounted) _carregar();
  }

  String _tipo(Map<String, dynamic> n) => tipoDeNotificacao(titulo: '${n['titulo'] ?? ''}', importancia: '${n['importancia'] ?? ''}');

  /// Arrastar para o lado: marca como lida e tira da caixa (o servidor guarda; não volta, a não ser conversa com mensagem nova).
  Widget _arrastavel(String tipo, String id, Map<String, dynamic> m, List<Map<String, dynamic>> lista, Widget filho) {
    if (_semMensagens && tipo != 'sistema') return filho;
    return Dismissible(
      key: ValueKey('$tipo:$id'),
      background: _fundoArrastar(Alignment.centerLeft),
      secondaryBackground: _fundoArrastar(Alignment.centerRight),
      onDismissed: (_) {
        setState(() => lista.remove(m));
        widget.api.post('/mensagens/dispensar', {'tipo': tipo, 'id': id}).then((_) {
          saldoMudou.value++; // o número do sino do topo cai
        }).catchError((_) {
          if (mounted) {
            aviso(context, 'Não consegui limpar agora. Tente de novo.', erro: true);
            _carregar(); // volta a mensagem que não saiu no servidor
          }
        });
      },
      child: filho,
    );
  }

  Widget _fundoArrastar(Alignment a) => LayoutBuilder(builder: (_, c) {
        final u = c.maxWidth / 1099;
        return Container(
          padding: EdgeInsets.symmetric(horizontal: 50 * u),
          alignment: a,
          decoration: BoxDecoration(color: const Color(0xFF194B49), borderRadius: BorderRadius.circular(28 * u)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.done_all_rounded, color: const Color(0xFF45C46B), size: 60 * u),
            SizedBox(width: 16 * u),
            Text('LIMPAR', style: rubik(40.2 * u, p: FontWeight.w600, cor: const Color(0xFF45C46B))),
          ]),
        );
      });

  int _naoLidas(Map<String, dynamic> c) => (c['nao_lidas'] as num?)?.toInt() ?? 0;

  /// O que a aba mostra, da mais nova para a mais antiga: a hora, se ainda não foi vista e como desenhar.
  List<(String, bool, Widget Function(double))> get _linhas => [
        if (_aba <= 1)
          for (final c in _conversas)
            ('${c['em']}', _naoLidas(c) > 0, (u) => _arrastavel('conversa', '${c['com_h']}', c, _conversas, _Cartao(
                  u: u,
                  arte: FotoPerfil({'h': c['com_h'], 'avatar_img': c['avatar_img']}, api: widget.api, tam: 125.5 * u),
                  titulo: '${c['nome'] ?? 'Jogador'}',
                  texto: '${c['minha'] == true ? 'Você: ' : ''}${c['ultima'] ?? ''}',
                  em: c['em'],
                  novas: _naoLidas(c),
                  aoTocar: () => _abrirConversa(c),
                ))),
        if (_aba == 0 || _aba == 2)
          for (final a in _avisos)
            ('${a['em']}', a['novo'] == true, (u) => _arrastavel('aviso', '${a['id']}', a, _avisos, _Cartao(
                  u: u,
                  arte: IconeNotif('cla', tamanho: 134 * u),
                  titulo: '${a['titulo']} · ${a['clan']}',
                  texto: '${a['texto']}',
                  em: a['em'],
                  novas: a['novo'] == true ? -1 : 0,
                  aoTocar: () => _abrirAviso(a),
                ))),
        if (_aba == 0 || _aba == 3)
          for (final n in _sistema)
            ('${n['quando']}', n['lida'] != true, (u) => _arrastavel('sistema', '${n['id']}', n, _sistema, _Cartao(
                  u: u,
                  arte: IconeNotif(_tipo(n), tamanho: 134 * u),
                  titulo: '${n['titulo'] ?? ''}',
                  texto: '${n['texto'] ?? ''}',
                  em: n['quando'],
                  novas: n['lida'] == true ? 0 : -1,
                  aoTocar: () => _lerAlerta(n),
                ))),
      ]..sort((a, b) => b.$1.compareTo(a.$1));

  static const _vazio = ['Nada por aqui ainda.', 'Nenhuma conversa.\nToque no lápis para escrever a um amigo.', 'Nenhum aviso do clã.', 'Nenhum alerta por enquanto.'];

  @override
  Widget build(BuildContext context) {
    final tela = MediaQuery.sizeOf(context), u = escalaCla(tela.width);
    final linhas = _linhas, novas = [for (final l in linhas) if (l.$2) l], antigas = [for (final l in linhas) if (!l.$2) l];
    Widget titulo(String t, {bool primeiro = false}) => Padding(padding: EdgeInsets.only(top: (primeiro ? 52 : 28) * u, bottom: 24 * u), child: TextoOuro(t, tam: 42.2 * u));
    final itens = <Widget Function()>[
      if (_semMensagens) () => Padding(padding: EdgeInsets.only(top: 40 * u), child: Text('Conversas e avisos ainda não estão disponíveis. Por enquanto aparecem só os alertas.', style: rubik(37.1 * u, cor: _apagado))),
      if (_carregando)
        () => RecadoCla(u: u)
      else if (_erro != null)
        () => RecadoCla(u: u, texto: _erro, aoTentar: () {
              setState(() => _carregando = true);
              _carregar();
            })
      else if (linhas.isEmpty)
        () => RecadoCla(u: u, texto: _vazio[_aba]),
      if (novas.isNotEmpty) () => titulo('NOVAS', primeiro: true),
      for (final l in novas) () => Padding(padding: EdgeInsets.only(bottom: 22.5 * u), child: l.$3(u)),
      if (antigas.isNotEmpty) () => titulo('ANTERIORES', primeiro: novas.isEmpty),
      for (final l in antigas) () => Padding(padding: EdgeInsets.only(bottom: 22.5 * u), child: l.$3(u)),
    ];
    return ClaTema(
      child: Scaffold(
        backgroundColor: claNoite,
        body: MediaQuery.withNoTextScaling(
          child: Column(children: [
            TopoCla(
              u: u,
              titulo: 'MENSAGENS',
              direita: RedondoCla(key: const Key('msg_escrever'), u: u, arte: 'ic_lapis', tam: 49, rotulo: 'Nova mensagem', aoTocar: _escrever),
            ),
            SizedBox(height: 52 * u),
            AbasMoldura(
              u: u,
              atual: _aba,
              aoTocar: (i) => setState(() => _aba = i),
              abas: [
                ('tudo', 'TUDO', 0),
                ('conversas', 'CONVERSAS', _conversas.fold(0, (s, c) => s + _naoLidas(c))),
                ('avisos', 'AVISOS', _avisos.where((a) => a['novo'] == true).length),
                ('sistema', 'SISTEMA', _sistema.where((n) => n['lida'] != true).length),
              ],
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _carregar,
                child: ListView.builder(
                  key: ValueKey(_aba),
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.only(bottom: 10 * u),
                  itemCount: itens.length,
                  itemBuilder: (_, i) => Center(child: SizedBox(width: 1099 * u, child: itens[i]())),
                ),
              ),
            ),
            if (tela.height > 540)
              RodapeCla(
                u: u,
                padding: const EdgeInsets.fromLTRB(46, 51, 46, 52),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(children: [
                    Image.asset('assets/cla/ic_arrastar.webp', height: 58 * u, filterQuality: FilterQuality.medium),
                    SizedBox(width: 28 * u),
                    Text('Arraste para o lado para limpar', style: rubik(41.9 * u, cor: _apagado)),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Uma linha da caixa: arte, título, a primeira linha do texto e a hora. [novas]: quantas não lidas; -1 = nova sem contagem (ponto dourado); 0 = já vista.
class _Cartao extends StatelessWidget {
  const _Cartao({required this.u, required this.arte, required this.titulo, required this.texto, required this.em, required this.novas, required this.aoTocar});
  final double u;
  final Widget arte;
  final String titulo, texto;
  final Object? em;
  final int novas;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final nova = novas != 0;
    return Semantics(
      button: true,
      child: Toque(
        behavior: HitTestBehavior.opaque,
        onTap: aoTocar,
        child: PainelGuerra(
          u: u,
          alt: 195.5 * u,
          padding: EdgeInsets.only(left: 34.5 * u, right: 38.5 * u),
          borda: nova ? const [Color(0xFFE4BC5D), Color(0xFFB07F3A)] : const [Color(0xFF2C518E), Color(0xFF31548C)],
          cores: nova ? const [Color(0xFF1A4785), Color(0xFF1D3C7A)] : const [Color(0xFF1B3D77), Color(0xFF1D3D76)],
          child: Row(children: [
            SizedBox(width: 125.5 * u, child: OverflowBox(maxWidth: 140 * u, maxHeight: 140 * u, child: arte)),
            SizedBox(width: 35 * u),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(45.1 * u, p: FontWeight.w500)),
                SizedBox(height: 8 * u),
                Text(texto.replaceAll('\n', ' '), maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(38.4 * u, cor: const Color(0xFFAFC0CE))),
              ]),
            ),
            SizedBox(width: 24 * u),
            Padding(
              padding: EdgeInsets.only(top: 12 * u),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(quandoCurto(em), style: rubik(38 * u, cor: _apagado)),
                SizedBox(height: 7 * u),
                SizedBox(
                  height: 54 * u,
                  child: novas > 0
                      ? SeloCla(novas, u: u)
                      : novas < 0
                          ? Center(widthFactor: 1, child: Container(width: 27 * u, height: 27 * u, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFEDB148))))
                          : null,
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Conversa com um amigo: balões, consulta a cada 10 s só com a tela aberta e campo de resposta.
class ConversaTela extends StatefulWidget {
  const ConversaTela({super.key, required this.api, required this.com, required this.nome, this.foto});
  final Api api;
  final String com;
  final String nome;
  final Object? foto;

  @override
  State<ConversaTela> createState() => _ConversaTelaState();
}

class _ConversaTelaState extends State<ConversaTela> {
  final _texto = TextEditingController();
  List<Map<String, dynamic>> _itens = [];
  bool _carregando = true, _enviando = false;
  String? _erro, _erroEnvio, _chave;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    final antes = widget.api.lembrar('/mensagens/conversa/${widget.com}');
    if (antes != null) _receber(antes);
    _carregar();
    _timer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) _carregar();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _texto.dispose();
    super.dispose();
  }

  void _receber(Map<String, dynamic> r) {
    _itens = ((r['itens'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    _carregando = false;
    _erro = null;
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.api.get('/mensagens/conversa/${widget.com}');
      if (!mounted) return;
      setState(() => _receber(r));
    } catch (e) {
      if (mounted) setState(() {
        _carregando = false;
        _erro = e.toString();
      });
    }
  }

  Future<void> _enviar() async {
    final t = _texto.text.trim();
    if (t.isEmpty || _enviando) return;
    _chave ??= chaveOp();       // a mesma intenção reenviada (erro, toque duplo) usa a mesma chave: o servidor não duplica
    setState(() {
      _enviando = true;
      _erroEnvio = null;
    });
    try {
      await widget.api.post('/mensagens/enviar', {'para': widget.com, 'texto': t, 'chave': _chave});
      _texto.clear();
      _chave = null;
      await _carregar();
    } catch (e) {
      if (mounted) setState(() => _erroEnvio = e.toString());
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _denunciar(Map<String, dynamic> m) async {
    final motivo = await motivoDaDenuncia(context, {'nome': widget.nome, 'avatar_img': widget.foto, 'linha': 'mensagem na conversa'});
    if (motivo == null || !mounted) return;
    try {
      final r = await widget.api.post('/mensagens/${m['id']}/denunciar', {'motivo': motivo, 'texto': motivo == 'outro' ? 'Mensagem imprópria' : ''});
      if (mounted) aviso(context, '${r['msg'] ?? 'Denúncia enviada.'}');
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tela = MediaQuery.sizeOf(context), u = escalaCla(tela.width), lado = (tela.width - 1189 * u) / 2;
    final itens = _itens;
    return ClaTema(
      child: Scaffold(
        backgroundColor: claNoite,
        body: MediaQuery.withNoTextScaling(
          child: Column(children: [
            if (tela.height - MediaQuery.viewInsetsOf(context).bottom > 300)
              TopoCla(u: u, titulo: widget.nome.toUpperCase(), direita: FotoPerfil({'h': widget.com, 'avatar_img': widget.foto}, api: widget.api, tam: 116 * u))
            else
              SizedBox(height: MediaQuery.paddingOf(context).top), // deitado, com o teclado aberto, o espaço é todo da conversa
            Expanded(
              child: _carregando || _erro != null || itens.isEmpty
                  ? SingleChildScrollView(child: RecadoCla(u: u, texto: _carregando ? null : _erro ?? 'Nenhuma mensagem ainda. Diga olá!', aoTentar: _erro == null ? null : _carregar))
                  : ListView.builder(
                      reverse: true,
                      padding: EdgeInsets.fromLTRB(lado + 57 * u, 40 * u, lado + 57 * u, 34 * u),
                      itemCount: itens.length,
                      itemBuilder: (_, i) {
                        final m = itens[itens.length - 1 - i], meu = m['meu'] == true;
                        return Padding(
                          padding: EdgeInsets.symmetric(vertical: 13 * u),
                          child: Align(alignment: meu ? Alignment.centerRight : Alignment.centerLeft, child: BalaoCla('${m['texto']}', u: u, meu: meu, rodape: quandoBr(m['em']), aoSegurar: meu ? null : () => _denunciar(m))),
                        );
                      },
                    ),
            ),
            BarraEscreverCla(u: u, texto: _texto, ocupado: _enviando, aoEnviar: _enviar, max: 1000, erro: _erroEnvio),
          ]),
        ),
      ),
    );
  }
}

/// Nova mensagem: escolher o amigo já abre a conversa. O líder também acha aqui o aviso para o clã.
class NovaMensagem extends StatefulWidget {
  const NovaMensagem({super.key, required this.api});
  final Api api;

  @override
  State<NovaMensagem> createState() => _NovaMensagemState();
}

class _NovaMensagemState extends State<NovaMensagem> {
  List<Map<String, dynamic>>? _amigos; // nulo = carregando
  Map<String, dynamic>? _cla; // só se eu for o líder
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
    _lerCla();
  }

  Future<void> _carregar() async {
    if (_erro != null) setState(() => _erro = null);
    try {
      final r = await widget.api.get('/social');
      if (mounted) setState(() => _amigos = ((r['amigos'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList());
    } catch (e) {
      if (mounted) setState(() => _erro = e.toString());
    }
  }

  Future<void> _lerCla() async {
    try {
      final c = (await widget.api.get('/clas/meu'))['cla'];
      if (mounted && c is Map && c['meu_cargo'] == 'lider') setState(() => _cla = Map<String, dynamic>.from(c));
    } catch (_) {} // sem isso só falta o atalho do aviso
  }

  void _trocarPor(Widget t) => Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => t));

  @override
  Widget build(BuildContext context) {
    final u = escalaCla(MediaQuery.sizeOf(context).width), amigos = _amigos, c = _cla;
    final itens = <Widget>[
      if (c != null) ...[
        _titulo(u, 'SEU CLÃ'),
        _linha(u, 'nm_cla', SizedBox(width: 125 * u, child: Center(child: BrasaoClan(brasao: c['brasao'] as String?, tamanho: 118 * u))), 'Aviso para o clã', '${c['nome'] ?? ''}', () => _trocarPor(ClaAviso(api: widget.api, cla: c))),
      ],
      _titulo(u, 'SEUS AMIGOS'),
      if (_erro != null)
        RecadoCla(u: u, texto: _erro, aoTentar: _carregar)
      else if (amigos == null)
        RecadoCla(u: u)
      else if (amigos.isEmpty)
        RecadoCla(u: u, texto: 'Você ainda não tem amigos no jogo.\nAdicione pela tela Amigos.')
      else
        for (final a in amigos)
          _linha(u, 'nm_${a['h']}', FotoMembro(a['avatar_img'], tam: 125 * u), '${a['nome'] ?? a['usuario'] ?? 'Amigo'}', [if (a['usuario'] != null) '@${a['usuario']}', if (a['nivel'] != null) 'Nível ${a['nivel']}'].join(' · '),
              () => _trocarPor(ConversaTela(api: widget.api, com: '${a['h']}', nome: '${a['nome'] ?? a['usuario'] ?? 'Amigo'}', foto: a['avatar_img']))),
    ];
    return ClaTema(
      child: Scaffold(
        backgroundColor: claNoite,
        body: MediaQuery.withNoTextScaling(
          child: Column(children: [
            TopoCla(u: u, titulo: 'NOVA MENSAGEM'),
            Expanded(
              child: ListView.builder(
                padding: EdgeInsets.only(bottom: 40 * u + MediaQuery.paddingOf(context).bottom),
                itemCount: itens.length,
                itemBuilder: (_, i) => Center(child: SizedBox(width: 1099 * u, child: itens[i])),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _titulo(double u, String t) => Padding(padding: EdgeInsets.only(top: 50 * u, bottom: 24 * u), child: TextoOuro(t, tam: 42.2 * u));

  Widget _linha(double u, String chave, Widget arte, String titulo, String sub, VoidCallback aoTocar) => Padding(
        padding: EdgeInsets.only(bottom: 22.5 * u),
        child: Semantics(
          button: true,
          child: Toque(
            key: Key(chave),
            behavior: HitTestBehavior.opaque,
            onTap: aoTocar,
            child: PainelGuerra(
              u: u,
              alt: 195.5 * u,
              padding: EdgeInsets.symmetric(horizontal: 34.5 * u),
              child: Row(children: [
                arte,
                SizedBox(width: 35 * u),
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(45.1 * u, p: FontWeight.w500)),
                    if (sub.isNotEmpty) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: rubik(38.4 * u, cor: _apagado)),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, size: 80 * u, color: const Color(0xFFE8B34E)),
              ]),
            ),
          ),
        ),
      );
}
