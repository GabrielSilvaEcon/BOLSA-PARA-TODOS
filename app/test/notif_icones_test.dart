import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickerhunters/notif_icones.dart';

import 'cla_test.dart' show montar;

void main() {
  group('tipoDeNotificacao (pelo título, sem depender do servidor)', () {
    test('títulos reais de hoje caem no ícone certo', () {
      const casos = {
        'Volatilidade da carteira elevada: 45,9% ao ano': 'alerta',
        'GABRIEL aceitou sua solicitação de amizade': 'amizade',
        'Concentração: PETR3 pesa 20% da carteira': 'alerta',
        'Queda acumulada da carteira: -24% do pico recente': 'queda',
        'Você caiu para 4º no ranking geral': 'ranking',
        'Você é o 1º do ranking geral': 'ranking',
        'Você entrou no ranking geral': 'ranking',
        'PETR4: variação incomum de -7,08%': 'variacao_preco',
        'Nova conquista desbloqueada': 'conquista',
        'Nova missão disponível': 'missao',
        'Você recebeu uma recompensa': 'recompensa',
        'Guerra de clãs começou': 'batalha_cla',
        'Convite para um clã': 'convite_cla',
        'Aviso do líder · Lobos': 'cla',
        'Nova mensagem de Bia': 'mensagem',
        'Fim da temporada': 'temporada',
        'Partida encontrada: oponente pronto': 'partida_encontrada',
        '@bia desafiou você no Trade Battle': 'partida_encontrada',
        'Partida finalizada: você venceu': 'partida_finalizada',
        'Nova aula disponível': 'aprender',
        'Dica do dia': 'dica',
        'Alvo atingido em VALE3': 'alvo',
        'Stop atingido em VALE3': 'stop',
        'Lucro de 5% na operação': 'lucro',
        'Relatório da operação': 'relatorio',
        'Manutenção programada': 'sistema',
      };
      casos.forEach((titulo, tipo) => expect(tipoDeNotificacao(titulo: titulo), tipo, reason: titulo));
    });

    test('sem pista: importância alta vira alerta; o resto, sistema; nulo e vazio não quebram', () {
      expect(tipoDeNotificacao(titulo: 'Algo novo', importancia: 'alta'), 'alerta');
      expect(tipoDeNotificacao(titulo: 'Algo novo', importancia: 'media'), 'sistema');
      expect(tipoDeNotificacao(titulo: null), 'sistema');
      expect(tipoDeNotificacao(titulo: ''), 'sistema');
      expect(tipoDeNotificacao(titulo: 'RANKING'), 'ranking');   // maiúsculas e acentos não atrapalham
    });

    test('palavras que só contêm "cla"/"stop"/"alvo" dentro delas não enganam', () {
      expect(tipoDeNotificacao(titulo: 'Esclarecimento sobre a classificação'), 'sistema');
      expect(tipoDeNotificacao(titulo: 'Você subiu na classificação do clã', importancia: 'baixa'), 'cla');
      expect(tipoDeNotificacao(titulo: 'Novidade no clã: bem-vindo'), 'cla');
      expect(tipoDeNotificacao(titulo: 'Seus clãs favoritos'), 'cla');
    });

    test('todo tipo devolvido tem um arquivo de ícone previsto', () {
      for (final t in tiposDeIcone) {
        expect(caminhoIconeNotif(t), 'assets/notif/$t.webp');
      }
      expect(tiposDeIcone.length, 24);
      expect(caminhoIconeNotif('inexistente'), 'assets/notif/sistema.webp');
    });
  });

  group('IconeNotif', () {
    testWidgets('mostra a imagem do tipo; tipo desconhecido usa o ícone de sistema, sem erro', (t) async {
      await montar(t, const Scaffold(body: Center(child: IconeNotif('ranking', tamanho: 44))));
      expect(t.takeException(), isNull);
      expect(find.byType(Image), findsOneWidget);
      expect(t.getSize(find.byType(Image)), const Size(44, 44));
      await montar(t, const Scaffold(body: Center(child: IconeNotif('xyz'))));
      expect(t.takeException(), isNull);
    });
  });
}
