import 'package:supabase_flutter/supabase_flutter.dart';

/// Aviso em tempo real de uma sala online: o servidor manda "mudou" no canal `sala:<id>` (Supabase Realtime) e o app busca o estado na hora.
/// É só um atalho: a consulta a cada segundo continua valendo, então se o tempo real falhar a partida segue igual a antes.
/// Devolve a função que desliga o aviso (chamar no dispose).
void Function() ouvirSala(String pid, void Function() aoMudar) {
  try {
    final cli = Supabase.instance.client;
    final canal = cli.channel('sala:$pid');
    canal.onBroadcast(event: 'mudou', callback: (_) => aoMudar()).subscribe();
    return () {
      try {
        cli.removeChannel(canal);
      } catch (_) {}
    };
  } catch (_) {
    return () {}; // Supabase não iniciado (testes, versão sem login): fica só a consulta normal
  }
}
