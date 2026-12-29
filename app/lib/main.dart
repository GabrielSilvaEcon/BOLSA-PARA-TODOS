import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Text;

import 'idioma/idioma.dart';
import 'idioma/pecas.dart' hide tr;
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'abertura.dart';
import 'api.dart';
import 'avisos_celular.dart';
import 'config.dart';
import 'conta.dart' show ContaTela;
import 'erros_app.dart';
import 'links_email.dart';
import 'login.dart';
import 'navegacao.dart';
import 'senha_nova.dart';
import 'protecao.dart';
import 'som.dart';
import 'treino/comeco.dart';
import 'recordes.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  vigiarErros();
  // acorda o servidor grátis já na abertura (sem esperar o login): quando o jogador chega na Home, ele já está de pé
  http.get(Uri.parse('$apiBase/saude')).timeout(const Duration(seconds: 90)).then((_) {}, onError: (_) {});
  final configurado = supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty;
  if (configurado) {
    await Supabase.initialize(url: supabaseUrl, anonKey: supabaseKey);
  }
  Som.iniciar();
  await iniciarIdioma();
  if (configurado) {
    vigiarLinksDoEmail();
    // saiu da conta: este celular para de avisar
    Supabase.instance.client.auth.onAuthStateChange.listen((e) {
      if (e.event == AuthChangeEvent.signedOut) AvisosCelular.esquecer();
    }, onError: (_) {});
  }
  LicenseRegistry.addLicense(() async* {
    for (final f in const ['Baloo2', 'Barlow', 'Inter', 'LilitaOne', 'Nunito', 'Rubik']) {
      yield LicenseEntryWithLineBreaks([f], await rootBundle.loadString('assets/fonts/$f-OFL.txt'));
    }
  });
  runApp(TickerHuntersApp(configurado: configurado));
}

class TickerHuntersApp extends StatelessWidget {
  const TickerHuntersApp({super.key, required this.configurado});
  final bool configurado;

  @override
  Widget build(BuildContext context) {
    const azul = Color(0xFF3B7BFF);
    const fundo = Color(0xFF0F2970);
    return ValueListenableBuilder(
      valueListenable: idiomaAtual,
      builder: (_, idioma, __) => DefaultAssetBundle(
      bundle: pacoteArtes, // os letreiros desenhados no idioma em uso
      child: MaterialApp(
      key: ValueKey(idioma), // trocou o idioma: tudo é montado de novo
      title: 'TickerHunters',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: Colors.transparent, // o fundo do app (FundoApp) vem por trás de cada tela
        pageTransitionsTheme: const PageTransitionsTheme(builders: {TargetPlatform.android: _ComFundo(), TargetPlatform.iOS: _ComFundo()}),
        colorScheme: ColorScheme.fromSeed(seedColor: azul, brightness: Brightness.dark, surface: fundo),
        // Nunito: SemiBold (600) nos textos; Black (900) nos números e destaques (w800/w900). Títulos em Baloo 2.
        fontFamily: 'Nunito',
        textTheme: temaTitulos(ThemeData(brightness: Brightness.dark, fontFamily: 'Nunito').textTheme),
        dialogTheme: const DialogThemeData(
            titleTextStyle: TextStyle(fontFamily: 'Baloo2', fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white),
            contentTextStyle: TextStyle(fontSize: 14, height: 1.3, color: Colors.white),
            insetPadding: EdgeInsets.symmetric(horizontal: 40, vertical: 24)),
      ),
      home: configurado ? const AberturaTela(depois: PortaDeEntrada()) : const _SemConfiguracao(),
      // tour guiado do primeiro acesso: fica por cima de tudo (inclusive das telas cheias, como a lição)
      builder: (context, child) => ToqueComSom(child: child ?? const SizedBox.shrink()),
    ),
    ));
  }
}

/// Depois do lançamento, o endereço do navegador serve só para cuidar da conta (baixar os dados, excluir): o jogo é no app da loja, que recebe a faixa de
/// idade da Google Play. Ligado em .github/workflows/app_web.yml.
const soConta = bool.fromEnvironment('SO_CONTA');

/// Mostra o login enquanto não há sessão, e o app (Home e barra de baixo) quando há. Troca sozinha ao entrar ou sair.
class PortaDeEntrada extends StatelessWidget {
  const PortaDeEntrada({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: Supabase.instance.client.auth.onAuthStateChange,
      builder: (context, _) {
        final sessao = Supabase.instance.client.auth.currentSession;
        if (sessao == null) return const LoginTela();
        final api = Api(tokenAtual: () => Supabase.instance.client.auth.currentSession?.accessToken);
        if (kIsWeb && soConta) return ContaTela(api: api);
        Recordes.sincronizar(api); // recordes do aparelho + os da conta
        return ValueListenableBuilder<bool>(
          valueListenable: escolhendoSenha,
          builder: (_, senha, jogo) => senha ? SenhaNovaTela(alterar: (n) => Supabase.instance.client.auth.updateUser(UserAttributes(password: n))) : jogo!,
          child: PortaoComeco(api: api, child: VigiaProtecao(api: api, child: Principal(api: api))),
        );
      },
    );
  }
}

class _SemConfiguracao extends StatelessWidget {
  const _SemConfiguracao();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
          child: Padding(padding: EdgeInsets.all(24), child: Text('App sem configuração do Supabase. Avise o administrador.', textAlign: TextAlign.center))),
    );
  }
}

/// Toda tela aberta ganha o fundo do app por trás (as telas usam Scaffold transparente).
class _ComFundo extends PageTransitionsBuilder {
  const _ComFundo();
  static const _base = ZoomPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> a, Animation<double> b, Widget child) =>
      _base.buildTransitions(route, context, a, b, FundoApp(child: child));
}

/// O fundo do aplicativo: o azul das telas, sem desenho (aparece atrás de cada tela e enquanto ela carrega).
class FundoApp extends StatelessWidget {
  const FundoApp({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF214A8B), Color(0xFF193876), Color(0xFF112D6C)])),
        child: child,
      );
}


/// Baloo 2: fonte oficial dos títulos (embutida no app).
TextTheme temaTitulos(TextTheme t) {
  TextStyle? b(TextStyle? x) => x?.copyWith(fontFamily: 'Baloo2', fontWeight: FontWeight.w800);
  return t.copyWith(
    displayLarge: b(t.displayLarge), displayMedium: b(t.displayMedium), displaySmall: b(t.displaySmall),
    headlineLarge: b(t.headlineLarge), headlineMedium: b(t.headlineMedium), headlineSmall: b(t.headlineSmall),
    titleLarge: b(t.titleLarge));
}
