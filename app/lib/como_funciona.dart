import 'package:flutter/material.dart';

/// Botão azul "i" (canto da tela): abre o pop-up "Como funciona" sem ocupar espaço na tela do jogo.
class BotaoInfo extends StatelessWidget {
  const BotaoInfo({super.key, required this.titulo, required this.itens, this.tamanho = 38});
  final String titulo;
  final List<String> itens;
  final double tamanho;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Como funciona',
        child: GestureDetector(
          key: const ValueKey('botao_info'),
          onTap: () => mostrarComoFunciona(context, titulo: titulo, itens: itens),
          child: Container(
            width: tamanho,
            height: tamanho,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(tamanho * .28),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5CB8FF), Color(0xFF1E6FE0)]),
              border: Border.all(color: const Color(0xFF0B2A6B), width: 2),
              boxShadow: const [BoxShadow(color: Color(0x88000000), offset: Offset(0, 2), blurRadius: 3)],
            ),
            child: Text('i', style: TextStyle(fontSize: tamanho * .58, fontWeight: FontWeight.w900, color: Colors.white, height: 1, shadows: const [Shadow(color: Color(0xFF0B2A6B), offset: Offset(0, 1.5))])),
          ),
        ),
      );
}

/// Pop-up "Como funciona": faixa com o título e o X, caixa clara com os itens e o botão Fechar.
Future<void> mostrarComoFunciona(BuildContext context, {required String titulo, required List<String> itens}) => showDialog<void>(
      context: context,
      barrierColor: const Color(0xCC000000),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 40),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2E7BFF), Color(0xFF1546B8)]),
                border: Border.all(color: const Color(0xFFF2B84B), width: 2.5),
              ),
              child: Row(children: [
                Expanded(
                  child: Text(titulo,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontFamily: 'Baloo2', fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(color: Color(0xFF0B1E4A), offset: Offset(0, 2), blurRadius: 1)])),
                ),
                GestureDetector(
                  onTap: () => Navigator.of(ctx).pop(),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(9),
                      gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFF6B6B), Color(0xFFD42A2A)]),
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: const Icon(Icons.close_rounded, color: Colors.white, size: 22),
                  ),
                ),
              ]),
            ),
            Flexible(
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: Color(0xFFFBF6E9),
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(16)),
                  boxShadow: [BoxShadow(color: Color(0x66000000), offset: Offset(0, 4), blurRadius: 8)],
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    for (final t in itens)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Padding(padding: EdgeInsets.only(top: 2), child: Icon(Icons.check_circle_rounded, size: 18, color: Color(0xFF2E7BFF))),
                          const SizedBox(width: 8),
                          Expanded(child: Text(t, style: const TextStyle(fontSize: 14.5, height: 1.35, fontWeight: FontWeight.w600, color: Color(0xFF14254F)))),
                        ]),
                      ),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: 220,
              child: GestureDetector(
                onTap: () => Navigator.of(ctx).pop(),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5CB8FF), Color(0xFF1E6FE0)]),
                    border: Border.all(color: const Color(0xFF0B2A6B), width: 2),
                  ),
                  child: const Text('Fechar', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white)),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
