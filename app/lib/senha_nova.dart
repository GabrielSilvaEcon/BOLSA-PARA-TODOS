import 'package:flutter/material.dart' hide Text;

import 'idioma/pecas.dart';
import 'links_email.dart';
import 'pecas_ouro.dart';
import 'perfil_pecas.dart' show rubik;

/// Quem chegou pelo link "trocar senha" do e-mail escolhe a senha nova aqui, antes de entrar no jogo.
class SenhaNovaTela extends StatefulWidget {
  const SenhaNovaTela({super.key, required this.alterar});
  final Future<void> Function(String nova) alterar;

  @override
  State<SenhaNovaTela> createState() => _SenhaNovaTelaState();
}

class _SenhaNovaTelaState extends State<SenhaNovaTela> {
  final _nova = TextEditingController(), _conf = TextEditingController();
  bool _ocupado = false;
  String? _aviso;

  @override
  void dispose() {
    _nova.dispose();
    _conf.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    final n = _nova.text;
    final erro = n.length < 8 ? 'A nova senha precisa ter pelo menos 8 caracteres.' : (n != _conf.text ? 'As senhas não são iguais.' : null);
    setState(() => (_aviso = erro, _ocupado = erro == null));
    if (erro != null) return;
    try {
      await widget.alterar(n);
      escolhendoSenha.value = false; // a porta de entrada troca para o jogo
    } catch (e) {
      if (mounted) {
        setState(() => _aviso = '$e'.contains('same_password') || '$e'.contains('different from the old')
            ? 'Essa já é a sua senha. Escolha outra.'
            : 'Não consegui trocar a senha agora. Tente de novo em instantes.');
      }
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: fundoNoite,
        body: MediaQuery.withNoTextScaling(
          child: LayoutBuilder(builder: (context, z) {
            final u = escalaArte(z.maxWidth);
            return Stack(fit: StackFit.expand, children: [
              Image.asset('assets/entrar/cena.webp', fit: BoxFit.cover, alignment: Alignment.topCenter),
              const ColoredBox(color: Color(0xCC060C18)),
              SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(vertical: 30 * u),
                    child: SizedBox(
                      width: 1240 * u,
                      child: PainelOuro(
                        u: u,
                        fio: true,
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(64 * u, 60 * u, 64 * u, 44 * u),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            FittedBox(fit: BoxFit.scaleDown, child: Text('ESCOLHA UMA SENHA NOVA', style: rubik(64 * u, p: FontWeight.w600, cor: ouroLetra))),
                            SizedBox(height: 26 * u),
                            CampoOuro('Nova senha (mínimo 8 caracteres)', key: const Key('nova_senha'), u: u, controle: _nova, senha: true, dicas: const [AutofillHints.newPassword], acao: TextInputAction.next),
                            CampoOuro('Repita a nova senha', key: const Key('nova_confirma'), u: u, controle: _conf, senha: true, dicas: const [AutofillHints.newPassword], aoEnviar: (_) => _salvar()),
                            if (_aviso != null) Padding(padding: EdgeInsets.only(top: 32 * u), child: Text(_aviso!, textAlign: TextAlign.center, style: rubik(46 * u, cor: const Color(0xFFFFC9A8)))),
                            SizedBox(height: 44 * u),
                            BotaoOuro(_ocupado ? 'AGUARDE…' : 'SALVAR SENHA', key: const Key('nova_salvar'), u: u, larg: 1000, alt: 136, tam: 56, aoTocar: _ocupado ? null : _salvar),
                            SizedBox(height: 14 * u),
                            TextButton(
                              key: const Key('nova_depois'),
                              onPressed: _ocupado ? null : () => escolhendoSenha.value = false,
                              child: Text('Agora não', style: rubik(46 * u, p: FontWeight.w500, cor: ouroLetra)),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ]);
          }),
        ),
      );
}
