import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' hide Semantics, Text;

import 'idioma/idioma.dart';
import 'idioma/pecas.dart' hide tr;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'links_email.dart';
import 'pecas_ouro.dart';
import 'perfil_pecas.dart' show rubik;
import 'termos.dart';

/// Entrar, criar conta e recuperar a senha, pelo Supabase Auth (e-mail e senha).
class LoginTela extends StatefulWidget {
  const LoginTela({super.key});

  @override
  State<LoginTela> createState() => _LoginTelaState();
}

class _LoginTelaState extends State<LoginTela> {
  final _email = TextEditingController();
  final _senha = TextEditingController();
  final _nome = TextEditingController();
  bool _criando = false;
  bool _aberto = false; // o quadro de e-mail e senha por cima da cena
  bool _ocupado = false;
  String? _aviso;

  @override
  void initState() {
    super.initState();
    linkVencido.addListener(_avisarLink);
    _avisarLink();
  }

  /// O link do e-mail não valeu: diz o que houve e como pedir outro.
  void _avisarLink() {
    if (!linkVencido.value) return;
    linkVencido.value = false;
    _aviso = 'Este link não vale mais. Tente entrar; se não conseguir, peça outro e abra neste aparelho.';
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    linkVencido.removeListener(_avisarLink);
    _email.dispose();
    _senha.dispose();
    _nome.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    final email = _email.text.trim();
    final senha = _senha.text;
    if (!email.contains('@') || senha.length < 6) {
      setState(() => _aviso = 'Informe um e-mail válido e uma senha de pelo menos 6 caracteres.');
      return;
    }
    setState(() {
      _ocupado = true;
      _aviso = null;
    });
    try {
      final auth = Supabase.instance.client.auth;
      if (_criando) {
        await auth.signUp(email: email, password: senha, data: {'full_name': _nome.text.trim(), 'idioma': idiomaAtual.value.codigo}, emailRedirectTo: linkDoEmail);
        setState(() => _aviso = 'Enviamos um e-mail para confirmar sua conta. Abra o link neste aparelho.');
      } else {
        await auth.signInWithPassword(email: email, password: senha);
        // a tela principal troca sozinha quando o login acontece (ver main.dart)
      }
    } on AuthException catch (e) {
      setState(() => _aviso = _traduzir(e.message));
    } catch (_) {
      setState(() => _aviso = 'Não consegui entrar agora. Tente de novo em instantes.');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  /// Entrar com o Google: quem já entrava assim no app antigo cai na MESMA conta do jogo (o servidor liga pelo e-mail confirmado).
  Future<void> _google() async {
    setState(() {
      _ocupado = true;
      _aviso = null;
    });
    try {
      await Supabase.instance.client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: kIsWeb ? linkDeTeste : linkGoogleApp,
        queryParams: const {'prompt': 'select_account'},
      );
      // o navegador abre a tela do Google; ao voltar, a sessão aparece e a tela principal troca sozinha (ver main.dart)
    } on AuthException catch (e) {
      setState(() => _aviso = _traduzir(e.message));
    } catch (_) {
      setState(() => _aviso = 'Não consegui abrir o login do Google agora. Tente de novo em instantes.');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _esqueci() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() => _aviso = 'Digite seu e-mail acima, depois toque em "Esqueci a senha".');
      return;
    }
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(email, redirectTo: linkDoEmail);
      setState(() => _aviso = 'Se o e-mail estiver cadastrado, você recebe o link para trocar a senha. Abra neste aparelho.');
    } catch (_) {
      setState(() => _aviso = 'Não consegui enviar agora. Tente de novo em instantes.');
    }
  }

  String _traduzir(String msg) {
    final m = msg.toLowerCase();
    if (m.contains('invalid login')) return 'E-mail ou senha incorretos. Se você costuma entrar com o Google, volte e toque em "Entrar com o Google".';
    if (m.contains('not confirmed')) return 'Confirme seu e-mail antes de entrar. Abra o link que enviamos.';
    if (m.contains('already registered') || m.contains('already been registered')) return 'Este e-mail já tem conta. Toque em "Já tenho conta".';
    if (m.contains('rate limit') || m.contains('security purposes')) return 'Muitos pedidos seguidos. Espere um pouco e tente de novo.';
    return msg;
  }

  void _abrir({required bool criar}) => setState(() => (_aberto = true, _criando = criar, _aviso = null));
  void _fechar() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => (_aberto = false, _aviso = null));
  }

  static const _fundo = Color(0xFF162E62);
  TextStyle _inter(double t, {bool forte = false, Color cor = Colors.white}) => TextStyle(fontFamily: 'Inter', fontSize: t, height: 1.2, letterSpacing: 0, fontWeight: forte ? FontWeight.w700 : FontWeight.w400, color: cor);

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_aberto,
        onPopInvokedWithResult: (saiu, _) {
          if (!saiu) _fechar();
        },
        child: Scaffold(
          backgroundColor: _fundo,
          resizeToAvoidBottomInset: false,
          body: MediaQuery.withNoTextScaling(
            child: LayoutBuilder(builder: (context, z) {
              // o desenho tem 1449x2576; em telas mais compridas a sobra vira respiro, em telas largas ele fica no meio
              final u = [z.maxWidth / 1449, z.maxHeight / 2576].reduce((a, b) => a < b ? a : b);
              final sobra = z.maxHeight - 2576 * u, lado = (z.maxWidth - 1449 * u) / 2, cena = sobra * .42, pe = sobra * .68;
              Widget borda(bool esq) => Positioned(
                    left: esq ? lado : null,
                    right: esq ? null : lado,
                    top: 0,
                    bottom: 0,
                    width: 140 * u,
                    child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: esq ? Alignment.centerLeft : Alignment.centerRight, end: esq ? Alignment.centerRight : Alignment.centerLeft, colors: [_fundo, _fundo.withValues(alpha: 0)])))),
                  );
              return Stack(children: [
                Positioned(
                  left: lado,
                  top: cena,
                  width: 1449 * u,
                  height: 2010 * u,
                  child: Semantics(label: 'TickerHunters', header: true, child: Image.asset('assets/entrar/cena.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
                ),
                // o alto e o pé da arte se misturam ao fundo
                Positioned(left: 0, right: 0, top: cena - 1, height: 90 * u, child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_fundo, _fundo.withValues(alpha: 0)]))))),
                Positioned(left: 0, right: 0, top: cena + 1840 * u, height: 172 * u, child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_fundo.withValues(alpha: 0), _fundo]))))),
                if (lado > 1) ...[borda(true), borda(false)],
                Positioned(left: lado, top: pe, width: 1449 * u, height: 2576 * u, child: _pe(u)),
                if (_aberto) Positioned.fill(child: _quadro(context, z, escalaArte(z.maxWidth))),
              ]);
            }),
          ),
        ),
      );

  Widget _pe(double u) {
    Widget meio(double centro, double alt, Widget c) => Positioned(left: 0, right: 0, top: (centro - alt / 2) * u, height: alt * u, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: c)));
    Widget botao(Key chave, String arte, double larg, String t, bool claro, VoidCallback f) => Semantics(
          button: true,
          child: GestureDetector(
            key: chave,
            behavior: HitTestBehavior.opaque,
            onTap: _ocupado ? null : f,
            child: Container(
              width: 922 * u,
              height: 141 * u,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(29 * u),
                color: claro ? const Color(0xFFFDFDFE) : null,
                gradient: claro ? null : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1E4280), Color(0xFF2B467E)]),
                border: claro ? null : Border.all(color: const Color(0xFFD0A13D), width: 5.5 * u),
                boxShadow: [BoxShadow(color: const Color(0x66050B14), blurRadius: 16 * u, offset: Offset(0, 7 * u))],
              ),
              padding: EdgeInsets.symmetric(horizontal: 30 * u),
              child: FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: [
                Image.asset('assets/entrar/$arte.webp', width: larg * u, filterQuality: FilterQuality.medium),
                SizedBox(width: (claro ? 22 : 24) * u),
                Text(t, style: _inter(52.4 * u, forte: true, cor: claro ? const Color(0xFF1A2F60) : Colors.white)),
              ])),
            ),
          ),
        );
    return Stack(children: [
      if (_aviso != null && !_aberto)
        Positioned(
          left: 150 * u,
          right: 150 * u,
          bottom: (2576 - 1870) * u,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 40 * u, vertical: 30 * u),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(28 * u), color: const Color(0xF019346F), border: Border.all(color: const Color(0xFFD0A13D), width: 4 * u)),
            child: Text(_aviso!, textAlign: TextAlign.center, style: _inter(44 * u)),
          ),
        ),
      meio(1927, 90, Text('Aprenda. Opere. Vença.', style: _inter(57.5 * u, forte: true))),
      meio(2089, 141, botao(const Key('entrar_google'), 'google', 78, 'Entrar com o Google', true, _google)),
      meio(2270, 141, botao(const Key('entrar_email'), 'carta', 80, 'Entrar com e-mail', false, () => _abrir(criar: false))),
      meio(
        2409,
        110,
        Semantics(
          button: true,
          child: GestureDetector(
            key: const Key('entrar_criar'),
            behavior: HitTestBehavior.opaque,
            onTap: _ocupado ? null : () => _abrir(criar: true),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 60 * u, vertical: 26 * u),
              child: Text.rich(TextSpan(text: 'Não tem conta? ', style: _inter(42.6 * u, cor: const Color(0xFFA4ADBA)), children: [TextSpan(text: 'Criar conta', style: _inter(42.3 * u, forte: true, cor: const Color(0xFFE6B642)))])),
            ),
          ),
        ),
      ),
      meio(2478, 50, Text('Jogo educativo. Sem recomendação de compra ou venda.', style: _inter(33 * u, cor: const Color(0xFF99A2AF)))),
      meio(2534, 78, _termos(35 * u, const Color(0xFFAFB8C4))),
    ]);
  }

  /// Quem entra pela primeira vez cria a conta: o aviso fica em todo caminho de entrada, e o toque abre os textos.
  Widget _termos(double tam, Color cor) => Semantics(
        button: true,
        child: GestureDetector(
          key: const Key('entrar_termos'),
          behavior: HitTestBehavior.opaque,
          onTap: () async {
            if (!await abrirTermos() && mounted) setState(() => _aviso = 'Não consegui abrir o navegador.');
          },
          child: Center(child: Text('Ao entrar, você aceita os Termos e a Privacidade.', style: _inter(tam, cor: cor).copyWith(decoration: TextDecoration.underline, decorationColor: cor))),
        ),
      );

  /// O quadro de e-mail e senha (e do nome, para quem está criando a conta).
  Widget _quadro(BuildContext context, BoxConstraints z, double u) {
    final m = MediaQuery.of(context);
    Widget link(String t, VoidCallback f) => TextButton(onPressed: _ocupado ? null : f, child: Text(t, style: rubik(46 * u, p: FontWeight.w500, cor: ouroLetra)));
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _fechar,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        color: const Color(0xB3060C18),
        padding: m.viewInsets + m.viewPadding + EdgeInsets.symmetric(vertical: 30 * u),
        alignment: Alignment.center,
        child: GestureDetector(
          onTap: () {},
          child: SizedBox(
            width: 1240 * u,
            child: PainelOuro(
              u: u,
              fio: true,
              child: Padding(
                padding: EdgeInsets.all(12 * u),
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(52 * u, 40 * u, 52 * u, 30 * u),
                  child: AutofillGroup(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Row(children: [
                        VoltarOuro(u: u, tam: 116, aoTocar: _fechar),
                        Expanded(child: Text(_criando ? 'CRIAR CONTA' : 'ENTRAR', textAlign: TextAlign.center, style: rubik(64 * u, p: FontWeight.w600, cor: ouroLetra))),
                        SizedBox(width: 116 * u),
                      ]),
                      SizedBox(height: 16 * u),
                      if (_criando) CampoOuro('Nome de jogador', key: const Key('campo_nome'), u: u, controle: _nome, acao: TextInputAction.next),
                      CampoOuro('E-mail', key: const Key('campo_email'), u: u, controle: _email, tipo: TextInputType.emailAddress, dicas: const [AutofillHints.email], acao: TextInputAction.next),
                      CampoOuro('Senha (mínimo 6 caracteres)', key: const Key('campo_senha'), u: u, controle: _senha, senha: true, dicas: const [AutofillHints.password], aoEnviar: (_) => _enviar()),
                      if (_aviso != null) Padding(padding: EdgeInsets.only(top: 32 * u), child: Text(_aviso!, textAlign: TextAlign.center, style: rubik(46 * u, cor: const Color(0xFFFFC9A8)))),
                      SizedBox(height: 40 * u),
                      BotaoOuro(_ocupado ? 'AGUARDE…' : (_criando ? 'CRIAR CONTA' : 'ENTRAR'), key: const Key('entrar_enviar'), u: u, larg: 1000, alt: 136, tam: 56, aoTocar: _ocupado ? null : _enviar),
                      SizedBox(height: 14 * u),
                      Wrap(alignment: WrapAlignment.center, children: [
                        if (!_criando) link('Esqueci a senha', _esqueci),
                        link(_criando ? 'Já tenho conta' : 'Quero criar uma conta', () => setState(() => (_criando = !_criando, _aviso = null))),
                      ]),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
