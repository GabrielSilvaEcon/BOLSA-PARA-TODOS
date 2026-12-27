import 'package:flutter/material.dart' hide Text;

import 'avisos_celular.dart';
import 'idioma/pecas.dart';
import 'pecas_ouro.dart';

/// A pergunta do jogo antes da do Android, para o jogador saber o que vai receber.
Future<void> convidarAvisos(BuildContext context) async {
  final sim = await janelaOuro<bool>(context, (c, u) => [
        Icon(Icons.notifications_active_rounded, size: 190 * u, color: ouroLetra),
        SizedBox(height: 24 * u),
        Text('QUER RECEBER AVISOS?', textAlign: TextAlign.center, style: barlow(76 * u, forte: true, cor: ouroLetra)),
        SizedBox(height: 26 * u),
        Text('Cofre para abrir, guerra do clã, fim da temporada, amigos e mensagens. Você escolhe quais em Configurações.', textAlign: TextAlign.center, style: barlow(50 * u, cor: Colors.white)),
        SizedBox(height: 56 * u),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          BotaoOuro('AGORA NÃO', key: const Key('avisos_nao'), u: u, larg: 530, alt: 130, tam: 46, azul: true, aoTocar: () => Navigator.pop(c, false)),
          BotaoOuro('QUERO', key: const Key('avisos_sim'), u: u, larg: 530, alt: 130, tam: 46, aoTocar: () => Navigator.pop(c, true)),
        ]),
      ]);
  if (sim == true) await AvisosCelular.pedir();
}
