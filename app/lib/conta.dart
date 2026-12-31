import 'dart:convert' show utf8;

import 'package:flutter/material.dart' hide Semantics, Text;

import 'aviso.dart';
import 'idioma/idioma.dart';
import 'idioma/pecas.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'admin_banco.dart';
import 'admin_moderacao.dart';
import 'central_seguranca.dart';
import 'api.dart';
import 'avisos_celular.dart';
import 'cla/cla_pecas.dart' show RecadoCla;
import 'compartilhar.dart' show compartilharArquivo;
import 'painel_retorno.dart';
import 'pecas_ouro.dart';
import 'protecao.dart' show Protecao;
import 'responsavel_tela.dart' show abrirResponsavel;
import 'situacao_conta.dart';
import 'termos.dart';
import 'perfil_pecas.dart' show rubik;
import 'som.dart';
import 'toque.dart';

const _vermelho = Color(0xFFEF6664), _clara = Color(0xFFADBED0), _azulValor = Color(0xFF81A5D4);

/// Ações de segurança que dependem do Supabase (login do app). Em teste entram versões falsas.
class SegurancaConta {
  const SegurancaConta({this.alterarSenha = _alterarSenha, this.sairOutros = _sairOutros, this.entraComSenha = _entraComSenha, this.sairTudo = _sairTudo});
  final Future<void> Function(String nova) alterarSenha;
  final Future<void> Function() sairOutros;
  final bool Function() entraComSenha;
  final Future<void> Function() sairTudo;

  static Future<void> _sairTudo() async {
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (_) {}
  }

  static Future<void> _alterarSenha(String nova) async {
    await Supabase.instance.client.auth.updateUser(UserAttributes(password: nova));
  }

  static Future<void> _sairOutros() async {
    await Supabase.instance.client.auth.signOut(scope: SignOutScope.others);
  }

  static bool _entraComSenha() {
    try {
      final u = Supabase.instance.client.auth.currentUser;
      final provs = (u?.appMetadata['providers'] as List?)?.map((e) => '$e').toList() ?? [u?.appMetadata['provider']?.toString() ?? ''];
      return provs.contains('email');
    } catch (_) {
      return false;
    }
  }
}

/// Configurações (a engrenagem da tela inicial): conta, som, quem vê o perfil, cópia dos dados, sair e excluir a conta.
/// Cada linha com seta abre uma janela.
class ContaTela extends StatefulWidget {
  const ContaTela({super.key, required this.api, this.seguranca = const SegurancaConta()});
  final Api api;
  final SegurancaConta seguranca;

  @override
  State<ContaTela> createState() => _ContaTelaState();
}

class _ContaTelaState extends State<ContaTela> {
  Map<String, dynamic>? _c;
  List<Map> _atividades = const [];
  Map<String, dynamic>? _priv; // privacidade do perfil (nula = não deu para ler)
  Map _opcoes = const {};
  Map? _perfil; // o que os outros veem: nome de exibição, usuário e bio (nulo = não deu para ler)
  final _exibicao = TextEditingController(), _usuario = TextEditingController(), _bio = TextEditingController();
  String? _erro;
  Map<String, dynamic>? _situacao; // advertências e bloqueios desta conta (nulo = nenhum, ou servidor antigo)
  bool _admin = false;
  bool _ocupado = false;
  final _nome = TextEditingController();
  final _nova = TextEditingController();
  final _conf = TextEditingController();

  /// Com uma janela aberta, os recados e as mudanças aparecem dentro dela.
  final _mudou = ValueNotifier<int>(0);
  int _janelas = 0;
  (String, bool)? _recado;

  @override
  void initState() {
    super.initState();
    final antes = widget.api.lembrar('/conta');
    if (antes != null) _mostrar(antes, widget.api.lembrar('/perfil'), widget.api.lembrar('/conta/atividades'));
    _carregar();
    AvisosCelular.preparar();
  }

  /// Voltou dos ajustes do celular: a permissão pode ter mudado.
  final _volta = AppLifecycleListener(onResume: AvisosCelular.conferir);

  @override
  void dispose() {
    _volta.dispose();
    for (final c in [_exibicao, _usuario, _bio]) {
      c.dispose();
    }
    _nome.dispose();
    _nova.dispose();
    _conf.dispose();
    _mudou.dispose();
    super.dispose();
  }

  void _muda(VoidCallback f) {
    if (!mounted) return;
    setState(f);
    _mudou.value++;
  }

  /// Põe na tela a conta e o perfil (que pode faltar).
  void _mostrar(Map<String, dynamic> conta, Map? perfil, Map? atividades) {
    _c = conta;
    _atividades = ((atividades?['itens'] as List?) ?? const []).whereType<Map>().toList();
    _perfil = perfil;
    if (perfil?['privacidade'] is Map) (_priv = Map<String, dynamic>.from(perfil!['privacidade'] as Map), _opcoes = (perfil['opcoes'] as Map?) ?? const {});
    if (_nome.text.isEmpty) _nome.text = '${conta['nome'] ?? ''}';
  }

  Future<void> _carregar() async {
    Future<Map<String, dynamic>?> talvez(String c) async {
      try {
        return await widget.api.get(c);
      } catch (_) {
        return null; // sem isto a tela abre igual, só com menos coisas
      }
    }

    try {
      // todos de uma vez: um não espera o outro
      final conta = widget.api.get('/conta');
      final outros = Future.wait([for (final c in const ['/conta/atividades', '/perfil', '/conta/situacao', '/admin/eu']) talvez(c)]);
      final r = await conta;
      final [ativ, perfil, situacao, admin] = await outros;
      _muda(() {
        _mostrar(r, perfil, ativ);
        _admin = admin?['admin'] == true; // só mostra o atalho; cada rota de admin confere o papel de novo
        _situacao = ((situacao?['itens'] as List?) ?? const []).isNotEmpty ? situacao : null;
        _erro = null;
      });
    } catch (e) {
      if (mounted) setState(() => _erro = '$e');
    }
  }

  void _aviso(String t, {bool erro = false}) {
    if (!mounted) return;
    if (_janelas > 0) return _muda(() => _recado = (t, erro));
    avisar(context, t, tom: erro ? TomAviso.erro : TomAviso.bom);
  }

  /// Faz o pedido e devolve true quando deu certo.
  Future<bool> _roda(Future<void> Function() f) async {
    if (_ocupado) return false;
    _muda(() => (_ocupado = true, _recado = null));
    try {
      await f();
      return true;
    } catch (e) {
      _aviso('$e', erro: true);
      return false;
    } finally {
      _muda(() => _ocupado = false);
    }
  }

  Future<T?> _janela<T>(String titulo, List<Widget> Function(BuildContext, double) corpo) async {
    _janelas++;
    _recado = null;
    try {
      return await janelaOuro<T>(context, (c, u) => [
            ListenableBuilder(
              listenable: _mudou,
              builder: (c, _) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(titulo, textAlign: TextAlign.center, style: rubik(62 * u, p: FontWeight.w600, cor: ouroLetra)),
                SizedBox(height: 26 * u),
                ...corpo(c, u),
                if (_recado case (final t, final erro)) Padding(padding: EdgeInsets.only(top: 30 * u), child: Text(t, textAlign: TextAlign.center, style: rubik(46 * u, cor: erro ? _vermelho : const Color(0xFF63CE90)))),
              ]),
            ),
          ]);
    } finally {
      _janelas--;
    }
  }

  Widget _texto(String t, double u, {TextAlign? al}) => Text(t, textAlign: al, style: rubik(47 * u, cor: _clara));
  Widget _botao(String t, double u, VoidCallback? f, {Key? chave, bool azul = false}) =>
      Padding(padding: EdgeInsets.only(top: 34 * u), child: Center(child: BotaoOuro(t, key: chave, u: u, larg: 780, alt: 124, tam: 48, azul: azul, aoTocar: _ocupado ? null : f)));

  // ------------------------------------------------------------------ janelas

  Future<void> _dados() => _janela('DADOS DA CONTA', (c, u) {
        final d = _c!;
        Widget linha(String r, String v) => Padding(
              padding: EdgeInsets.symmetric(vertical: 13 * u),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 370 * u, child: _texto(r, u)),
                Expanded(child: Text(v.isEmpty ? '—' : v, style: rubik(47 * u, p: FontWeight.w500))),
              ]),
            );
        return [
          linha('E-mail', '${d['email']}'),
          linha('Cadastro', _data('${d['cadastro'] ?? ''}')),
          linha('Entra com', _provedor('${d['provedor'] ?? ''}')),
          linha('Tipo de conta', '${d['tipo'] ?? ''}'),
          CampoOuro('Nome', u: u, controle: _nome, max: 60),
          SizedBox(height: 24 * u),
          _texto('O e-mail identifica a conta e não pode ser trocado.', u),
          _botao('SALVAR NOME', u, _salvarNome, chave: const Key('conta_salvar_nome')),
        ];
      });

  Future<void> _salvarNome() => _roda(() async {
        final r = await widget.api.post('/conta/nome', {'nome': _nome.text.trim()});
        await _carregar();
        _aviso('${r['msg'] ?? 'Nome atualizado.'}');
      });

  /// Nome de exibição, @usuário e bio.
  Future<void> _editarPerfil() async {
    final p = _perfil!;
    String v(String k) => '${p[k] ?? ''}';
    _exibicao.text = v('nome');
    _usuario.text = v('usuario');
    _bio.text = v('bio');
    final ok = await _janela<bool>('EDITAR PERFIL', (c, u) => [
          CampoOuro('Nome de exibição', u: u, controle: _exibicao, max: 30),
          CampoOuro('Nome de usuário (@)', u: u, controle: _usuario, max: 20),
          SizedBox(height: 14 * u),
          _texto('Único no app. Dá para trocar uma vez a cada 7 dias.', u),
          CampoOuro('Bio', u: u, controle: _bio, max: 160),
          _botao('SALVAR PERFIL', u, () async {
            final novo = {for (final (k, x) in [('nome', _exibicao), ('usuario', _usuario), ('bio', _bio)]) if (x.text.trim() != v(k)) k: x.text.trim()};
            if ((novo.isEmpty || await _roda(() async => await widget.api.post('/perfil', novo))) && c.mounted) Navigator.pop(c, novo.isNotEmpty);
          }, chave: const Key('conta_salvar_perfil')),
        ]);
    if (ok != true) return;
    _aviso('Perfil atualizado!');
    await _carregar();
  }

  Future<void> _senha() async {
    if (!widget.seguranca.entraComSenha()) {
      await _janela<void>('ALTERAR SENHA', (c, u) => [
            _texto('Você entra com o Google: a senha e a verificação são gerenciadas pela sua conta Google.', u, al: TextAlign.center),
            _botao('ENTENDI', u, () => Navigator.pop(c)),
          ]);
      return;
    }
    final ok = await _janela<bool>('ALTERAR SENHA', (c, u) => [
          CampoOuro('Nova senha (mínimo 8 caracteres)', u: u, controle: _nova, senha: true, acao: TextInputAction.next),
          CampoOuro('Repita a nova senha', u: u, controle: _conf, senha: true),
          _botao('ALTERAR SENHA', u, () async {
            if (await _trocarSenha() && c.mounted) Navigator.pop(c, true);
          }, chave: const Key('conta_trocar_senha')),
        ]);
    _nova.clear();
    _conf.clear();
    if (ok == true) _aviso('Senha alterada.');
  }

  Future<bool> _trocarSenha() => _roda(() async {
        final n = _nova.text, c = _conf.text;
        if (n.length < 8) throw 'A nova senha precisa ter pelo menos 8 caracteres.';
        if (n != c) throw 'As senhas não são iguais.';
        await widget.seguranca.alterarSenha(n);
      });

  Future<bool> _perguntar(String titulo, String texto, String sim) async =>
      await _janela<bool>(titulo, (c, u) => [
            _texto(texto, u, al: TextAlign.center),
            SizedBox(height: 40 * u),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              BotaoOuro('CANCELAR', u: u, larg: 530, alt: 124, tam: 46, azul: true, aoTocar: () => Navigator.pop(c, false)),
              BotaoOuro(sim, key: const Key('conta_sim'), u: u, larg: 530, alt: 124, tam: 46, aoTocar: () => Navigator.pop(c, true)),
            ]),
          ]) ==
      true;

  Future<void> _sairOutros() async {
    if (!await _perguntar('OUTROS APARELHOS', 'Quem estiver usando sua conta em outro celular ou computador vai precisar entrar de novo.', 'DESCONECTAR')) return;
    await _roda(() async {
      await widget.seguranca.sairOutros();
      _aviso('Os outros aparelhos foram desconectados.');
    });
  }

  Future<void> _verAtividades() => _janela('ATIVIDADES DA CONTA', (c, u) => [
        if (_atividades.isEmpty)
          _texto('Ainda não há atividades registradas.', u, al: TextAlign.center)
        else
          for (final a in _atividades.take(15))
            Padding(
              padding: EdgeInsets.symmetric(vertical: 18 * u),
              child: Row(children: [
                Expanded(child: Text('${a['rotulo']}', style: rubik(48 * u, p: FontWeight.w500, cor: a['tom'] == 'erro' ? _vermelho : Colors.white))),
                SizedBox(width: 24 * u),
                Text(_quando('${a['quando']}'), style: rubik(41 * u, cor: _clara)),
              ]),
            ),
      ]);

  /// Cada mudança de privacidade é gravada na hora; se o servidor recusar, a opção volta ao que era.
  Future<void> _mudarPriv(String k, Object? v) async {
    final antes = _priv!;
    if (_ocupado || antes[k] == v) return;
    _muda(() => _priv = {...antes, k: v});
    await _roda(() async {
      try {
        await widget.api.post('/perfil', {'privacidade': _priv});
      } catch (_) {
        _muda(() => _priv = antes);
        rethrow;
      }
    });
  }

  Map _op(String k) => (_opcoes[k] as Map?) ?? const {};

  List<Widget> _escolhas(String k, double u) => [
        for (final e in _op(k).entries)
          Semantics(
            selected: _priv![k] == e.key,
            button: true,
            child: Toque(
              key: Key('priv_${k}_${e.key}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => _mudarPriv(k, e.key),
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 24 * u),
                child: Row(children: [
                  Expanded(child: Text('${e.value}', style: rubik(52 * u, p: _priv![k] == e.key ? FontWeight.w500 : FontWeight.w400))),
                  _bolinha(u, _priv![k] == e.key),
                ]),
              ),
            ),
          ),
      ];

  Future<void> _quemVe() => _janela('QUEM VÊ MEU PERFIL', (c, u) => [
        ..._escolhas('visivel', u),
        Container(height: 3 * u, margin: EdgeInsets.symmetric(vertical: 18 * u), color: const Color(0xFF2E5193)),
        for (final (k, t) in const [('mostrar_bio', 'Mostrar minha bio'), ('mostrar_nivel', 'Mostrar nível e XP'), ('mostrar_conquistas', 'Mostrar conquistas'), ('mostrar_jogos', 'Mostrar desempenho nos jogos')])
          Row(children: [
            Expanded(child: Text(t, style: rubik(50 * u))),
            ChaveOuro(key: Key('priv_$k'), u: u, rotulo: t, ligada: _priv![k] != false, aoMudar: (v) => _mudarPriv(k, v)),
          ]),
      ]);

  Future<void> _quemPede() => _janela('PEDIDOS DE AMIZADE', (c, u) => [_texto('Quem pode me pedir amizade', u, al: TextAlign.center), SizedBox(height: 16 * u), ..._escolhas('pedidos', u)]);

  /// O idioma do jogo: vale na hora, e o app volta para o começo já traduzido.
  Future<void> _idioma() => _janela('IDIOMA', (c, u) => [
        for (final i in Idioma.values)
          Semantics(
            selected: idiomaAtual.value == i,
            button: true,
            child: Toque(
              key: Key('idioma_${i.codigo}'),
              behavior: HitTestBehavior.opaque,
              onTap: () {
                Navigator.pop(c);
                if (i != idiomaAtual.value) trocarIdioma(i);
              },
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 24 * u),
                child: Row(children: [
                  Expanded(child: TextoLivre(i.nome, style: rubik(52 * u, p: idiomaAtual.value == i ? FontWeight.w500 : FontWeight.w400))),
                  _bolinha(u, idiomaAtual.value == i),
                ]),
              ),
            ),
          ),
      ]);

  Widget _bolinha(double u, bool marcada) => Container(
        width: 58 * u,
        height: 58 * u,
        padding: EdgeInsets.all(11 * u),
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: marcada ? ouroLetra : const Color(0xFF5D7BA9), width: 5 * u)),
        child: marcada ? const DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: ouroLetra)) : null,
      );

  Future<void> _copiarDados() => _roda(() async {
        final r = await widget.api.get('/conta/dados');
        await compartilharArquivo(utf8.encode('${r['json']}'), 'meus_dados_tickerhunters.json', tr('Meus dados do TickerHunters'));
        await _carregar();
      });

  Future<void> _sair() async {
    if (!await _perguntar('SAIR DA CONTA', 'Sair da sua conta neste aparelho? Seu progresso continua guardado.', 'SIM, SAIR')) return;
    await widget.seguranca.sairTudo();
    if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  /// Exclusão definitiva (exigência da Google Play): pede para digitar EXCLUIR (e a senha, se a conta tiver senha própria) e encerra a sessão.
  Future<void> _excluir() async {
    final conf = TextEditingController(), senha = TextEditingController();
    final comSenha = _c?['com_senha'] == true;
    bool pode() => {'EXCLUIR', tr('EXCLUIR')}.contains(conf.text.trim().toUpperCase()); // a palavra no idioma em uso
    final ok = await _janela<bool>('EXCLUIR MINHA CONTA', (c, u) => [
          _texto('Isso apaga sua conta, seu saldo, histórico, carteira, amigos e mensagens. Não dá para desfazer.', u, al: TextAlign.center),
          if (comSenha) CampoOuro('Sua senha', u: u, controle: senha, senha: true),
          CampoOuro('Digite EXCLUIR para confirmar', u: u, controle: conf, aoMudar: (_) => _mudou.value++),
          _botao('EXCLUIR PARA SEMPRE', u, pode() ? () => Navigator.pop(c, true) : null, chave: const Key('conta_excluir_sim')),
          _botao('CANCELAR', u, () => Navigator.pop(c, false), azul: true),
        ]);
    if (ok != true || !mounted) return;
    await _roda(() async {
      final r = await widget.api.post('/conta/excluir', {'senha': senha.text, 'confirmacao': 'EXCLUIR'});
      if (!mounted) return;
      _aviso('${r['msg'] ?? 'Conta excluída.'}');
      await widget.seguranca.sairTudo();
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    });
  }

  Future<void> _clasTeste() => _roda(() async {
        final r = await widget.api.post('/admin/cla/teste', {});
        _aviso('Pronto! Seu clã tem ${r['membros_meu_cla']} membros e o clã "${r['nome_rival']}" tem ${r['membros_rival']}.');
      });

  String _provedor(String p) => {'google': 'Google', 'senha': 'E-mail e senha', 'ambos': 'Google e senha'}[p] ?? p;
  String _data(String iso) => iso.length >= 10 ? '${iso.substring(8, 10)}/${iso.substring(5, 7)}/${iso.substring(0, 4)}' : iso;
  String _quando(String iso) => iso.length >= 16 ? '${iso.substring(8, 10)}/${iso.substring(5, 7)} ${iso.substring(11, 16)}' : iso;

  // ------------------------------------------------------------------ tela

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFF142E62),
        resizeToAvoidBottomInset: false,
        body: MediaQuery.withNoTextScaling(
          child: LayoutBuilder(builder: (context, z) {
            final u = escalaArte(z.maxWidth), topo = MediaQuery.paddingOf(context).top, lado = (z.maxWidth - 1449 * u) / 2;
            return DecoratedBox(
              decoration: const BoxDecoration(gradient: RadialGradient(center: Alignment(0, .05), radius: 1.1, colors: [Color(0xFF17387F), Color(0xFF18356D), Color(0xFF122C61)])),
              child: Stack(children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: topo + 331 * u,
                  bottom: 0,
                  child: _c == null
                      ? SingleChildScrollView(child: Padding(padding: EdgeInsets.only(top: 60 * u), child: RecadoCla(u: u * 1.2, texto: _erro, aoTentar: _erro == null ? null : _carregar)))
                      : SingleChildScrollView(
                          key: const Key('conta_lista'),
                          padding: EdgeInsets.fromLTRB(lado + 80 * u, 95 * u, lado + 80 * u, 60 * u + MediaQuery.paddingOf(context).bottom),
                          child: Column(children: _corpo(_c!, u)),
                        ),
                ),
                Positioned(left: 0, right: 0, top: 0, child: _topo(u, topo, z.maxWidth)),
              ]),
            );
          }),
        ),
      );

  Widget _topo(double u, double topo, double larg) => Stack(children: [
        Container(height: topo + 322 * u, decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [.05, 1], colors: [Color(0xFF173369), Color(0xFF1D4083)]))),
        if (larg > 1449 * u) Positioned(left: 0, right: 0, top: topo + 317 * u, child: Container(height: 12 * u, color: const Color(0xFFBC8435))),
        Padding(
          padding: EdgeInsets.only(top: topo),
          child: Center(
            heightFactor: 1,
            child: SizedBox(
              width: 1449 * u,
              height: 384 * u,
              child: Stack(children: [
                IgnorePointer(child: Image.asset('assets/config/topo.webp', width: 1449 * u, height: 384 * u, fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
                Positioned(left: 80 * u, top: 80 * u, child: VoltarOuro(u: u, tam: 157)),
                Positioned(left: 300 * u, top: 92 * u, child: Semantics(label: 'Configurações', header: true, child: Image.asset('assets/config/titulo.webp', width: 852 * u, filterQuality: FilterQuality.medium))),
              ]),
            ),
          ),
        ),
      ]);

  Widget _cartao(String titulo, double u, List<Widget> linhas) => Padding(
        padding: EdgeInsets.only(bottom: 51 * u),
        child: PainelOuro(
          u: u,
          borda: 5.5,
          cores: const [Color(0xFF1E4387), Color(0xFF19346F)],
          child: Padding(
            padding: EdgeInsets.fromLTRB(53 * u, 0, 53 * u, 14 * u),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(height: 114 * u, child: Padding(padding: EdgeInsets.only(top: 50 * u), child: Text(titulo, style: rubik(50.7 * u, p: FontWeight.w500, cor: ouroLetra)))),
              for (final (i, l) in linhas.indexed) ...[if (i > 0) Container(height: 3 * u, color: const Color(0xFF2A4B91)), l],
            ]),
          ),
        ),
      );

  Widget _linha(String arte, String texto, double u, {VoidCallback? aoTocar, String? valor, Widget? direita, Key? chave, IconData? icone}) => Semantics(
        button: aoTocar != null,
        child: Toque(
          key: chave,
          behavior: HitTestBehavior.opaque,
          onTap: aoTocar,
          child: SizedBox(
            height: 144.5 * u,
            child: Row(children: [
              SizedBox(
                width: 74 * u,
                child: icone != null ? Icon(icone, size: 74 * u, color: ouroLetra) : OverflowBox(maxWidth: 120 * u, maxHeight: 120 * u, child: Image.asset('assets/config/ic_$arte.webp', scale: 1, width: _largIcone[arte]! * u, filterQuality: FilterQuality.medium)),
              ),
              SizedBox(width: 34 * u),
              Expanded(child: Align(alignment: Alignment.centerLeft, child: FittedBox(fit: BoxFit.scaleDown, child: Text(texto, maxLines: 1, style: rubik(49.2 * u))))),
              SizedBox(width: 20 * u),
              if (valor != null) Text(valor, style: rubik(49.3 * u, cor: _azulValor)),
              if (direita != null) direita else if (aoTocar != null) Padding(padding: EdgeInsets.only(left: 32 * u, right: 8 * u), child: Image.asset('assets/config/ic_seta.webp', width: 44 * u, filterQuality: FilterQuality.medium)),
            ]),
          ),
        ),
      );

  /// Largura de cada ícone na arte.
  static const _largIcone = {'email': 94.0, 'senha': 72.0, 'aparelho': 72.0, 'relogio': 72.0, 'som': 80.0, 'musica': 80.0, 'olho': 82.0, 'amigos': 82.0, 'copia': 82.0};

  List<Widget> _corpo(Map c, double u) {
    final ok = c['email_verificado'] == true;
    Widget chave(String arte, String t, ValueNotifier<bool> v, Future<void> Function(bool) f, {IconData? icone}) =>
        _linha(arte, t, u, icone: icone, direita: ValueListenableBuilder<bool>(valueListenable: v, builder: (_, on, __) => ChaveOuro(u: u, rotulo: t, ligada: on, aoMudar: f)));
    return [
      if (_perfil?['nome'] != null || _perfil?['usuario'] != null)
        _cartao('PERFIL', u, [_linha('', 'Editar perfil', u, icone: Icons.edit_rounded, chave: const Key('conta_perfil'), aoTocar: _ocupado ? null : _editarPerfil)]),
      _cartao('CONTA', u, [
        _linha('email', '${c['email']}', u,
            chave: const Key('conta_dados'),
            aoTocar: _dados,
            direita: Container(
              height: 75 * u,
              padding: EdgeInsets.symmetric(horizontal: 25 * u),
              alignment: Alignment.center,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(16 * u), color: ok ? const Color(0xFF22565D) : const Color(0xFF4A3A20), border: Border.all(color: ok ? const Color(0xFF389271) : const Color(0xFFCC9831), width: 3.6 * u)),
              child: Text(ok ? 'Confirmado' : 'Não confirmado', style: rubik(40 * u, cor: ok ? const Color(0xFF62CB8C) : const Color(0xFFF5C248))),
            )),
        _linha('senha', 'Alterar senha', u, chave: const Key('conta_senha'), aoTocar: _senha),
        _linha('aparelho', 'Desconectar outros aparelhos', u, chave: const Key('conta_outros'), aoTocar: _sairOutros),
        _linha('relogio', 'Atividades da conta', u, chave: const Key('conta_atividades'), aoTocar: _verAtividades),
      ]),
      _cartao('SOM', u, [chave('som', 'Efeitos sonoros', Som.ligado, Som.definir), chave('musica', 'Música de fundo', Musica.ligada, Musica.definir)]),
      ValueListenableBuilder<String?>(
        valueListenable: AvisosCelular.situacao,
        builder: (_, s, __) => switch (s) {
          null => const SizedBox.shrink(), // só no celular
          'sim' => _cartao('AVISOS NO CELULAR', u, [
              for (final (t, i) in const [(TipoAviso.premios, Icons.card_giftcard_rounded), (TipoAviso.guerra, Icons.shield_outlined), (TipoAviso.temporada, Icons.event_outlined), (TipoAviso.social, Icons.chat_bubble_outline_rounded)])
                chave('', t.nome, AvisosCelular.ligado[t]!, (v) => AvisosCelular.definir(t, v), icone: i),
            ]),
          _ => _cartao('AVISOS NO CELULAR', u, [_linha('', 'Ligar os avisos', u, icone: Icons.notifications_none_rounded, chave: const Key('conta_avisos'), aoTocar: AvisosCelular.pedir)]),
        },
      ),
      _cartao('IDIOMA', u, [_linha('', 'Idioma do jogo', u, icone: Icons.language_rounded, chave: const Key('conta_idioma'), valor: idiomaAtual.value.nome, aoTocar: _idioma)]),
      ValueListenableBuilder(
        valueListenable: Protecao.estado,
        builder: (_, __, ___) => !Protecao.ativa
            ? const SizedBox.shrink()
            : _cartao('RESPONSÁVEL', u, [_linha('', 'Área do Responsável', u, icone: Icons.family_restroom_rounded, chave: const Key('conta_responsavel'), valor: Protecao.supervisao ? 'Ativa' : 'Criar', aoTocar: () => abrirResponsavel(context, widget.api))]),
      ),
      _cartao('PRIVACIDADE', u, [
        if (_priv != null) ...[
          _linha('olho', 'Quem vê meu perfil', u, chave: const Key('conta_visivel'), valor: '${_op('visivel')[_priv!['visivel']] ?? ''}', aoTocar: _quemVe),
          _linha('amigos', 'Pedidos de amizade', u, chave: const Key('conta_pedidos'), valor: '${_op('pedidos')[_priv!['pedidos']] ?? ''}', aoTocar: _quemPede),
        ],
        _linha('copia', 'Baixar meus dados', u, chave: const Key('conta_copiar'), aoTocar: _ocupado ? null : _copiarDados),
        _linha('', 'Termos e Privacidade', u, icone: Icons.description_outlined, chave: const Key('conta_termos'), aoTocar: () async {
          if (!await abrirTermos() && mounted) _aviso('Não consegui abrir o navegador.', erro: true);
        }),
        _linha('', 'Licenças', u, icone: Icons.copyright_rounded, chave: const Key('conta_licencas'), aoTocar: () => showLicensePage(context: context, applicationName: 'TickerHunters')),
      ]),
      if (_situacao case final s?)
        _cartao('REGRAS DO JOGO', u, [
          _linha('', 'Advertências e bloqueios', u, icone: Icons.gavel_rounded, chave: const Key('conta_situacao'), aoTocar: () async {
            await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SituacaoConta(api: widget.api, dados: s, seguranca: widget.seguranca)));
            if (mounted) await _carregar();
          }),
        ]),
      if (_admin)
        _cartao('ADMINISTRAÇÃO', u, [
          _linha('', 'Central de segurança', u, icone: Icons.shield_outlined, chave: const Key('conta_central'), aoTocar: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CentralSegurancaTela(api: widget.api)))),
          _linha('', 'Painel de retorno', u, icone: Icons.insights_rounded, chave: const Key('conta_retorno'), aoTocar: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PainelRetornoTela(api: widget.api)))),
          _linha('', 'Denúncias e contestações', u, icone: Icons.flag_outlined, chave: const Key('conta_denuncias'), aoTocar: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ModeracaoTela(api: widget.api)))),
          _linha('', 'Banco de perguntas do Aprender', u, icone: Icons.fact_check_outlined, aoTocar: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => BancoPerguntasTela(api: widget.api)))),
          _linha('', 'Criar clãs de teste', u, icone: Icons.groups_outlined, aoTocar: _ocupado ? null : _clasTeste),
        ]),
      Semantics(
        button: true,
        child: Toque(
          key: const Key('conta_sair'),
          behavior: HitTestBehavior.opaque,
          onTap: _ocupado ? null : _sair,
          child: Container(
            height: 141 * u,
            alignment: Alignment.center,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(36 * u), border: Border.all(color: const Color(0xFF7A3B4B), width: 6 * u), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3C4C72), Color(0xFF304571)])),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Image.asset('assets/config/ic_sair.webp', width: 76 * u, filterQuality: FilterQuality.medium),
              SizedBox(width: 21 * u),
              Text('SAIR DA CONTA', style: rubik(51 * u, p: FontWeight.w500, cor: _vermelho)),
            ]),
          ),
        ),
      ),
      Toque(
        key: const Key('conta_excluir'),
        behavior: HitTestBehavior.opaque,
        onTap: _ocupado ? null : _excluir,
        child: Padding(padding: EdgeInsets.fromLTRB(40 * u, 28 * u, 40 * u, 30 * u), child: Text('Excluir minha conta', style: rubik(44 * u, cor: const Color(0xFF91737C)))),
      ),
    ];
  }
}
