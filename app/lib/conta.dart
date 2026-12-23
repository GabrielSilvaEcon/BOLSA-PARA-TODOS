import 'som.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'admin_banco.dart';
import 'aprender.dart' show FundoCidade;
import 'api.dart';

const _lilas = Color(0xFFD4E2F7);
const _verde = Color(0xFF26D07C);
const _vermelho = Color(0xFFFF5A7A);
const _ouro = Color(0xFFF2B84B);
const _azul = Color(0xFF4F9BFF);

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

/// Configurações (a engrenagem da tela inicial): dados da conta, quem vê o perfil, som, segurança, atividades, cópia dos dados e sair da conta.
/// Preferências de exibição e painel do Streamlit não entram: o app novo ainda não usa essas configurações.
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
  String? _erro;
  bool _admin = false;
  bool _ocupado = false;
  final _nome = TextEditingController();
  final _nova = TextEditingController();
  final _conf = TextEditingController();

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _nome.dispose();
    _nova.dispose();
    _conf.dispose();
    super.dispose();
  }

  Future<void> _clasTeste() async {
    setState(() => _ocupado = true);
    String msg;
    try {
      final r = await widget.api.post('/admin/cla/teste', {});
      msg = 'Pronto! Seu clã tem ${r['membros_meu_cla']} membros e o clã "${r['nome_rival']}" tem ${r['membros_rival']}.';
    } catch (e) {
      msg = 'Não deu: $e';
    }
    if (!mounted) return;
    setState(() => _ocupado = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.api.get('/conta');
      List<Map> ativ = const [];
      try {
        ativ = ((await widget.api.get('/conta/atividades'))['itens'] as List).whereType<Map>().toList();
      } catch (_) {}
      Map? perfil;
      try {
        perfil = await widget.api.get('/perfil');
      } catch (_) {}
      var admin = false;
      try {
        admin = (await widget.api.get('/admin/eu'))['admin'] == true; // só mostra o atalho; cada rota de admin confere o papel de novo
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _c = r;
        _admin = admin;
        _atividades = ativ;
        if (perfil?['privacidade'] is Map) (_priv = Map<String, dynamic>.from(perfil!['privacidade'] as Map), _opcoes = (perfil['opcoes'] as Map?) ?? const {});
        _erro = null;
        if (_nome.text.isEmpty) _nome.text = '${r['nome'] ?? ''}';
      });
    } catch (e) {
      if (mounted) setState(() => _erro = '$e');
    }
  }

  void _aviso(String t, {bool erro = false}) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t), backgroundColor: erro ? _vermelho : null));

  Future<void> _roda(Future<void> Function() f) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    try {
      await f();
    } catch (e) {
      _aviso('$e', erro: true);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  /// Exclusão definitiva (exigência da Google Play): pede para digitar EXCLUIR (e a senha, se a conta tiver senha própria) e encerra a sessão.
  Future<void> _excluir() async {
    final conf = TextEditingController(), senha = TextEditingController();
    final comSenha = _c?['com_senha'] == true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
          builder: (ctx, set) => AlertDialog(
                backgroundColor: const Color(0xFF14284F),
                title: const Text('Excluir minha conta', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Isso apaga sua conta, seu saldo, histórico, carteira, amigos e mensagens. Não dá para desfazer.',
                      style: TextStyle(color: _lilas)),
                  const SizedBox(height: 12),
                  if (comSenha) TextField(controller: senha, obscureText: true, decoration: const InputDecoration(labelText: 'Sua senha')),
                  TextField(controller: conf, onChanged: (_) => set(() {}), decoration: const InputDecoration(labelText: 'Digite EXCLUIR para confirmar')),
                ]),
                actions: [
                  TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: _vermelho),
                    onPressed: conf.text.trim().toUpperCase() == 'EXCLUIR' ? () => Navigator.of(ctx).pop(true) : null,
                    child: const Text('Excluir para sempre'),
                  ),
                ],
              )),
    );
    if (ok != true || !mounted) return;
    await _roda(() async {
      final r = await widget.api.post('/conta/excluir', {'senha': senha.text, 'confirmacao': conf.text.trim().toUpperCase()});
      if (!mounted) return;
      _aviso('${r['msg'] ?? 'Conta excluída.'}');
      await widget.seguranca.sairTudo();
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    });
  }

  Future<void> _salvarNome() => _roda(() async {
        final r = await widget.api.post('/conta/nome', {'nome': _nome.text.trim()});
        _aviso('${r['msg'] ?? 'Nome atualizado.'}');
        await _carregar();
      });

  /// Cada mudança de privacidade é gravada na hora; se o servidor recusar, a opção volta ao que era.
  Future<void> _mudarPriv(String k, Object? v) async {
    final antes = _priv!;
    if (_ocupado || antes[k] == v) return;
    setState(() => _priv = {...antes, k: v});
    await _roda(() async {
      try {
        await widget.api.post('/perfil', {'privacidade': _priv});
      } catch (_) {
        if (mounted) setState(() => _priv = antes);
        rethrow;
      }
    });
  }

  Future<void> _sair() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF10274A),
        title: const Text('Sair da sua conta neste aparelho?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Sim, sair')),
        ],
      ),
    );
    if (ok != true) return;
    await widget.seguranca.sairTudo();
    if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  Widget _privacidade() {
    final p = _priv!;
    Widget lista(String k, String rot) {
      final op = (_opcoes[k] as Map?) ?? const {};
      return DropdownButtonFormField<String>(
        key: Key('priv_$k'),
        isExpanded: true,
        initialValue: op.containsKey(p[k]) ? '${p[k]}' : null,
        decoration: InputDecoration(labelText: rot, labelStyle: const TextStyle(color: _lilas)),
        dropdownColor: const Color(0xFF143362),
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        items: [for (final e in op.entries) DropdownMenuItem(value: '${e.key}', child: Text('${e.value}'))],
        onChanged: (v) => _mudarPriv(k, v),
      );
    }

    return _caixa('Quem vê meu perfil', Icons.visibility_rounded, _azul, [
      lista('visivel', 'Quem vê meu perfil'),
      lista('pedidos', 'Quem pode me pedir amizade'),
      for (final (k, t) in const [('mostrar_bio', 'Mostrar minha bio'), ('mostrar_nivel', 'Mostrar nível e XP'), ('mostrar_conquistas', 'Mostrar conquistas'), ('mostrar_jogos', 'Mostrar desempenho nos jogos')])
        Row(children: [
          Expanded(child: Text(t, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
          Switch(key: Key('priv_$k'), value: p[k] != false, onChanged: (v) => _mudarPriv(k, v)),
        ]),
    ]);
  }

  Future<void> _trocarSenha() => _roda(() async {
        final n = _nova.text, c = _conf.text;
        if (n.length < 8) throw 'A nova senha precisa ter pelo menos 8 caracteres.';
        if (n != c) throw 'As senhas não são iguais.';
        await widget.seguranca.alterarSenha(n);
        _nova.clear();
        _conf.clear();
        _aviso('Senha alterada.');
      });

  Future<void> _sairOutros() => _roda(() async {
        await widget.seguranca.sairOutros();
        _aviso('Os outros aparelhos foram desconectados.');
      });

  Future<void> _copiarDados() => _roda(() async {
        final r = await widget.api.get('/conta/dados');
        await Clipboard.setData(ClipboardData(text: '${r['json']}'));
        _aviso('Seus dados foram copiados. Cole numa conversa ou nota para guardar.');
        await _carregar();
      });

  Widget _caixa(String titulo, IconData ic, Color cor, List<Widget> filhos) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18), color: const Color(0xFF10274A).withValues(alpha: 0.92), border: Border.all(color: cor, width: 1.6)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(ic, color: cor, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(titulo, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white))),
          ]),
          const SizedBox(height: 10),
          ...filhos,
        ]),
      );

  Widget _linha(String r, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 110, child: Text(r, style: const TextStyle(color: _lilas, fontSize: 13))),
          Expanded(child: Text(v.isEmpty ? '—' : v, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14))),
        ]),
      );

  InputDecoration _campo(String rot) => InputDecoration(
        labelText: rot,
        labelStyle: const TextStyle(color: _lilas),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.08),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      );

  String _provedor(String p) => {'google': 'Google', 'senha': 'E-mail e senha', 'ambos': 'Google e senha'}[p] ?? p;

  String _data(String iso) => iso.length >= 10 ? '${iso.substring(8, 10)}/${iso.substring(5, 7)}/${iso.substring(0, 4)}' : iso;

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final senha = widget.seguranca.entraComSenha();
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
          title: const Text('Configurações', style: TextStyle(fontWeight: FontWeight.w900)), backgroundColor: Colors.transparent, foregroundColor: Colors.white),
      extendBodyBehindAppBar: true,
      body: Stack(fit: StackFit.expand, children: [
        const FundoCidade(),
        SafeArea(
          child: c == null
              ? Center(
                  child: _erro != null
                      ? Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(_erro!, style: const TextStyle(color: Colors.white), textAlign: TextAlign.center),
                          const SizedBox(height: 8),
                          OutlinedButton(onPressed: _carregar, child: const Text('Tentar de novo'))
                        ])
                      : const CircularProgressIndicator(),
                )
              : ListView(padding: const EdgeInsets.fromLTRB(16, 56, 16, 28), children: [
                  _caixa('Dados da conta', Icons.badge_rounded, _azul, [
                    _linha('E-mail', '${c['email']}'),
                    _linha('Cadastro', _data('${c['cadastro'] ?? ''}')),
                    _linha('Entra com', _provedor('${c['provedor'] ?? ''}')),
                    _linha('Tipo de conta', '${c['tipo'] ?? ''}'),
                    _linha('E-mail confirmado', c['email_verificado'] == true ? 'Sim' : 'Não'),
                    const SizedBox(height: 10),
                    TextField(controller: _nome, maxLength: 60, style: const TextStyle(color: Colors.white), decoration: _campo('Nome')),
                    const Text('O e-mail identifica a conta e não pode ser trocado.', style: TextStyle(color: _lilas, fontSize: 12)),
                    const SizedBox(height: 8),
                    FilledButton(onPressed: _ocupado ? null : _salvarNome, child: const Text('Salvar nome')),
                  ]),
                  if (_admin)
                    _caixa('Administração', Icons.admin_panel_settings_rounded, _ouro, [
                      const Text('Só administradores veem esta área.', style: TextStyle(color: _lilas, fontSize: 12.5)),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => BancoPerguntasTela(api: widget.api))),
                        icon: const Icon(Icons.fact_check_rounded),
                        label: const Text('Banco de perguntas do Aprender'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _ocupado ? null : _clasTeste,
                        icon: const Icon(Icons.groups_rounded),
                        label: const Text('Criar clãs de teste'),
                      ),
                    ]),
                  if (_priv != null) _privacidade(),
                  _caixa('Segurança', Icons.lock_rounded, _verde, [
                    if (senha) ...[
                      const Text('Alterar senha', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      TextField(
                          controller: _nova,
                          obscureText: true,
                          style: const TextStyle(color: Colors.white),
                          decoration: _campo('Nova senha (mínimo 8 caracteres)')),
                      const SizedBox(height: 8),
                      TextField(controller: _conf, obscureText: true, style: const TextStyle(color: Colors.white), decoration: _campo('Repita a nova senha')),
                      const SizedBox(height: 8),
                      FilledButton(onPressed: _ocupado ? null : _trocarSenha, child: const Text('Alterar senha')),
                      const SizedBox(height: 12),
                    ] else
                      const Padding(
                          padding: EdgeInsets.only(bottom: 10),
                          child:
                              Text('Você entra com o Google: a senha e a verificação são gerenciadas pela sua conta Google.', style: TextStyle(color: _lilas))),
                    OutlinedButton.icon(
                        onPressed: _ocupado ? null : _sairOutros,
                        icon: const Icon(Icons.devices_other_rounded),
                        label: const Text('Desconectar os outros aparelhos')),
                  ]),
                  _caixa('Som', Icons.volume_up_rounded, _azul, [
                    ValueListenableBuilder<bool>(
                      valueListenable: Som.ligado,
                      builder: (_, on, __) => Row(children: [
                        const Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Efeitos sonoros', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                            Text('Toques, seções do menu e resultado da partida.', style: TextStyle(color: _lilas, fontSize: 12)),
                          ]),
                        ),
                        Switch(value: on, onChanged: Som.definir),
                      ]),
                    ),
                    ValueListenableBuilder<bool>(
                      valueListenable: Musica.ligada,
                      builder: (_, on, __) => Row(children: [
                        const Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Música de fundo', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                            Text('Trilha do jogo fora das partidas.', style: TextStyle(color: _lilas, fontSize: 12)),
                          ]),
                        ),
                        Switch(value: on, onChanged: Musica.definir),
                      ]),
                    ),
                  ]),
                  _caixa('Atividades da conta', Icons.history_rounded, _ouro, [
                    if (_atividades.isEmpty)
                      const Text('Ainda não há atividades registradas.', style: TextStyle(color: _lilas))
                    else
                      for (final a in _atividades.take(15))
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(children: [
                            Expanded(
                                child: Text('${a['rotulo']}',
                                    style: TextStyle(color: a['tom'] == 'erro' ? _vermelho : Colors.white, fontWeight: FontWeight.w700))),
                            Text('${a['quando']}'.replaceFirst('T', ' '), style: const TextStyle(color: _lilas, fontSize: 12)),
                          ]),
                        ),
                  ]),
                  _caixa('Privacidade e seus dados', Icons.shield_rounded, const Color(0xFF8B6CFF), [
                    const Text(
                        'Guardamos só o necessário: nome e e-mail para identificar você, seus dados do jogo (visíveis só para você, nem a administração vê) e registros de segurança. Sua senha nunca fica em texto.',
                        style: TextStyle(color: _lilas, fontSize: 13)),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                        onPressed: _ocupado ? null : _copiarDados, icon: const Icon(Icons.copy_rounded), label: const Text('Copiar meus dados')),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: _ocupado ? null : _excluir,
                      style: OutlinedButton.styleFrom(foregroundColor: _vermelho, side: const BorderSide(color: _vermelho)),
                      icon: const Icon(Icons.delete_forever_rounded),
                      label: const Text('Excluir minha conta'),
                    ),
                  ]),
                  OutlinedButton.icon(
                    key: const Key('conta_sair'),
                    onPressed: _ocupado ? null : _sair,
                    style: OutlinedButton.styleFrom(foregroundColor: _vermelho, side: const BorderSide(color: _vermelho), padding: const EdgeInsets.symmetric(vertical: 14)),
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text('Sair da conta', style: TextStyle(fontWeight: FontWeight.w900)),
                  ),
                ]),
        ),
      ]),
    );
  }
}
