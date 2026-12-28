import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart' show Api;
import 'empurrao.dart';
import 'idioma/idioma.dart';

/// Os tipos de aviso que o jogador liga e desliga em Configurações.
enum TipoAviso {
  premios('Cofres e prêmios'),
  guerra('Guerra do clã'),
  temporada('Fim da temporada'),
  social('Amigos e mensagens'); // estes quem manda é o servidor (empurrao.dart)

  const TipoAviso(this.nome);
  final String nome;
}

/// Um aviso com hora marcada. [abrir] é a tela para onde o toque leva.
class AvisoMarcado {
  const AvisoMarcado(this.quando, this.tipo, this.titulo, this.texto, this.abrir);
  final DateTime quando;
  final TipoAviso tipo;
  final String titulo, texto, abrir;
}

/// Os avisos dos próximos dias, decididos com o que o jogo sabe agora. O jogo refaz a lista sempre que a tela inicial carrega, então quem está
/// jogando não recebe o "volte". No máximo um por dia, sempre entre 10h e 21h do celular; no mesmo dia vale o mais urgente.
List<AvisoMarcado> planejarAvisos({
  required DateTime agora,
  required Map agenda,
  int cofres = 0,
  int premiosLiga = 0,
  int premiosPasse = 0,
  Set<TipoAviso> ligados = const {TipoAviso.premios, TipoAviso.guerra, TipoAviso.temporada},
}) {
  DateTime de(Object? ms) => DateTime.fromMillisecondsSinceEpoch((ms as num).toInt());
  DateTime diurno(DateTime d) => d.hour < 10 ? DateTime(d.year, d.month, d.day, 10) : (d.hour >= 21 ? DateTime(d.year, d.month, d.day, 20, 30) : d);
  final porDia = <String, AvisoMarcado>{};
  void marcar(AvisoMarcado a) {
    if (ligados.contains(a.tipo) && a.quando.isAfter(agora)) porDia.putIfAbsent('${a.quando.year}-${a.quando.month}-${a.quando.day}', () => a);
  }

  // do mais urgente para o menos: o primeiro a marcar fica com o dia
  if (agenda['temporada_fim'] case final num f) {
    marcar(AvisoMarcado(diurno(de(f).subtract(const Duration(hours: 30))), TipoAviso.temporada, 'A temporada acaba amanhã', 'Resgate os prêmios da liga antes que ela termine.', 'liga'));
  }
  for (final g in (agenda['guerras'] as List?) ?? const []) {
    final ini = de((g as List)[0]), fim = de(g[1]), abre = diurno(ini), acaba = diurno(fim.subtract(const Duration(hours: 5)));
    if (abre.isBefore(fim)) marcar(AvisoMarcado(abre, TipoAviso.guerra, 'A guerra de clãs começou', 'Todos os clãs no mesmo ativo. Entre e lucre para o seu.', 'guerra'));
    if (acaba.isAfter(ini) && acaba.isBefore(fim)) marcar(AvisoMarcado(acaba, TipoAviso.guerra, 'A guerra está acabando', 'Últimas horas para levar seu clã ao topo.', 'guerra'));
  }
  for (final d in const [1, 3, 7, 14]) {
    final q = DateTime(agora.year, agora.month, agora.day + d, 19);
    marcar(switch (d) {
      1 || 3 when cofres > 0 => AvisoMarcado(q, TipoAviso.premios, cofres == 1 ? 'Você tem 1 cofre para abrir' : 'Você tem $cofres cofres para abrir', 'Venha ver o que tem dentro.', 'cofres'),
      1 || 3 when premiosLiga + premiosPasse > 0 => AvisoMarcado(q, TipoAviso.premios, 'Você tem prêmios esperando', 'Entre para resgatar.', premiosLiga > 0 ? 'liga' : 'passe'),
      1 || 3 => AvisoMarcado(q, TipoAviso.premios, 'Hoje tem cofre para ganhar', 'As primeiras vitórias do dia valem cofre.', ''),
      _ => AvisoMarcado(q, TipoAviso.premios, 'Sua mesa está esperando', 'Que tal uma batalha de 2 minutos?', ''),
    });
  }
  return porDia.values.toList()..sort((a, b) => a.quando.compareTo(b.quando));
}

/// A ponte com o Android (app/nativo): guarda as escolhas do jogador, pede a permissão e marca os avisos no celular.
class AvisosCelular {
  AvisosCelular._();
  static const _canal = MethodChannel('tickerhunters/avisos');

  /// "sim", "nao" (bloqueado nos ajustes do celular), "perguntar" ou null onde não existe (site e testes).
  static final situacao = ValueNotifier<String?>(null);
  static final Map<TipoAviso, ValueNotifier<bool>> ligado = {for (final t in TipoAviso.values) t: ValueNotifier(true)};

  /// Soma 1 quando o jogador toca num aviso com o app já aberto.
  static final tocou = ValueNotifier<int>(0);
  static bool _lido = false;
  static Map? _home;
  static int _cofres = 0;
  static Api? _api;

  static Future<T?> _chamar<T>(String m, [Object? a]) async {
    if (kIsWeb) return null;
    try {
      return await _canal.invokeMethod<T>(m, a);
    } catch (_) {
      return null;
    }
  }

  static Future<void> preparar() async {
    if (!_lido) {
      _lido = true;
      if (!kIsWeb) {
        _canal.setMethodCallHandler((c) async {
          if (c.method == 'abriu') tocou.value++;
        });
      }
      try {
        final sp = await SharedPreferences.getInstance();
        for (final t in TipoAviso.values) {
          ligado[t]!.value = sp.getBool('aviso_${t.name}') ?? true;
        }
      } catch (_) {}
    }
    situacao.value = await _chamar<String>('situacao');
  }

  /// A permissão pode ter mudado nos ajustes do celular: confere e remarca.
  static Future<void> conferir() async {
    await preparar();
    await _marcar();
  }

  /// Conta de 16 e 17 anos: os avisos começam desligados. Quem já escolheu neste aparelho continua com a escolha.
  static Future<void> comecarDesligado() async {
    await preparar();
    try {
      final sp = await SharedPreferences.getInstance();
      for (final t in TipoAviso.values) {
        if (sp.getBool('aviso_${t.name}') == null) ligado[t]!.value = false;
      }
    } catch (_) {}
    await _marcar();
  }

  static Future<void> definir(TipoAviso t, bool v) async {
    ligado[t]!.value = v;
    try {
      await (await SharedPreferences.getInstance()).setBool('aviso_${t.name}', v);
    } catch (_) {}
    await _marcar();
  }

  /// A tela inicial carregou: refaz os avisos com o que ela trouxe.
  static Future<void> atualizar({Map? home, int? cofres, Api? api}) async {
    _api = api ?? _api;
    _home = home ?? _home;
    _cofres = cofres ?? _cofres;
    if (_home == null) return;
    await preparar();
    await _marcar();
  }

  static Future<void> _marcar() async {
    final h = _home, api = _api;
    if (api != null) unawaited(sincronizarEmpurrao(api, ligado: situacao.value == 'sim' && ligado[TipoAviso.social]!.value, aoTocar: () => tocou.value++));
    if (h == null || situacao.value != 'sim') return;
    await _enviar(planejarAvisos(
      agora: DateTime.now(),
      agenda: (h['agenda'] as Map?) ?? const {},
      cofres: _cofres,
      premiosLiga: (((h['competicao'] as Map?)?['premios'] as num?) ?? 0).toInt(),
      premiosPasse: (((h['passe'] as Map?)?['prontos'] as num?) ?? 0).toInt(),
      ligados: {for (final t in TipoAviso.values) if (ligado[t]!.value) t},
    ));
  }

  static Future<void> _enviar(List<AvisoMarcado> l) => _chamar<void>('agendar', {
        'nome': tr('Avisos do jogo'),
        'social': tr(TipoAviso.social.nome),
        'lista': jsonEncode([for (final a in l.take(30)) {'quando': a.quando.millisecondsSinceEpoch, 'titulo': tr(a.titulo), 'texto': tr(a.texto), 'abrir': a.abrir}]),
      });

  /// Saiu da conta: nada mais avisa neste celular.
  static Future<void> esquecer() {
    _home = null;
    _cofres = 0;
    _api = null;
    unawaited(sairDoEmpurrao());
    return _enviar(const []);
  }

  /// Pede a permissão do Android (ou, se já foi negada, abre os ajustes do celular).
  static Future<void> pedir() async {
    if (situacao.value == 'perguntar' && await _chamar<bool>('pedir') == true) {
      situacao.value = 'sim';
      return _marcar();
    }
    await _chamar<void>('ajustes');
  }

  /// A tela pedida pelo aviso que abriu o app (uma vez só).
  static Future<String?> aberto() async {
    final a = await _chamar<String>('aberto');
    return a == null || a.isEmpty ? destinoDoEmpurrao() : a;
  }

  /// Convidar para ligar os avisos: uma vez só, do segundo dia de jogo em diante.
  static Future<bool> convidar() async {
    if (situacao.value != 'perguntar') return false;
    try {
      final sp = await SharedPreferences.getInstance(), a = DateTime.now(), hoje = '${a.year}-${a.month}-${a.day}', primeiro = sp.getString('aviso_primeiro_dia');
      if (primeiro == null) await sp.setString('aviso_primeiro_dia', hoje);
      if (primeiro == null || primeiro == hoje || sp.getBool('aviso_convite') == true) return false;
      return await sp.setBool('aviso_convite', true);
    } catch (_) {
      return false;
    }
  }

  @visibleForTesting
  static void zerar() {
    _lido = false;
    _home = null;
    _cofres = 0;
    situacao.value = null;
    for (final v in ligado.values) {
      v.value = true;
    }
  }
}
