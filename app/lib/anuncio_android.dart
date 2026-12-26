import 'dart:async';
import 'dart:io' show Platform;

import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'api.dart' show ApiErro;
import 'protecao.dart' show Protecao;

bool get anunciosNoAparelho => Platform.isAndroid;

bool _pronto = false;

/// Liga o AdMob só na primeira vez que a pessoa toca em assistir. Anúncios sem perfil da pessoa e de classificação leve: o jogo tem menores de 18.
Future<void> _preparar() async {
  final c = Completer<void>();
  void fim([_]) => c.isCompleted ? null : c.complete();
  // consentimento de privacidade, onde a lei exige (o Google decide pelo país); se falhar, `canRequestAds` diz se dá para seguir
  ConsentInformation.instance.requestConsentInfoUpdate(ConsentRequestParameters(), () => ConsentForm.loadAndShowConsentFormIfRequired(fim), fim);
  await c.future;
  if (!await ConsentInformation.instance.canRequestAds()) throw ApiErro('Para ganhar TC com vídeos, aceite os anúncios na tela de privacidade.');
  // a conta pode ter mudado neste aparelho: o pedido de tratamento de adolescente é refeito a cada vídeo
  await MobileAds.instance.updateRequestConfiguration(RequestConfiguration(maxAdContentRating: MaxAdContentRating.pg, ageRestrictedTreatment: Protecao.ativa ? AgeRestrictedTreatment.teen : AgeRestrictedTreatment.unspecified));
  if (_pronto) return;
  await MobileAds.instance.initialize();
  _pronto = true;
}

/// Abre o vídeo e espera a pessoa fechar. True = assistiu até o fim. Quem entrega o prêmio é o servidor, avisado pelo Google: vão junto a [conta] e
/// [para] o que é (vazio = TC; "mentor:<partida>" = uma consulta ao Mentor).
Future<bool> assistirAnuncio({required String bloco, required String conta, String? para}) async {
  await _preparar();
  final carregou = Completer<RewardedAd>();
  await RewardedAd.load(
    adUnitId: bloco,
    request: const AdRequest(nonPersonalizedAds: true),
    rewardedAdLoadCallback: RewardedAdLoadCallback(
      onAdLoaded: (a) => carregou.isCompleted ? a.dispose() : carregou.complete(a),
      onAdFailedToLoad: (_) => carregou.isCompleted ? null : carregou.completeError(ApiErro('Nenhum vídeo disponível agora. Tente daqui a pouco.')),
    ),
  );
  final ad = await carregou.future.timeout(const Duration(seconds: 20), onTimeout: () {
    final e = ApiErro('O vídeo demorou para carregar. Tente de novo.');
    if (!carregou.isCompleted) carregou.completeError(e);
    throw e;
  });
  var ganhou = false;
  final fechou = Completer<bool>();
  ad.fullScreenContentCallback = FullScreenContentCallback(
    onAdDismissedFullScreenContent: (a) {
      a.dispose();
      fechou.complete(ganhou);
    },
    onAdFailedToShowFullScreenContent: (a, _) {
      a.dispose();
      fechou.completeError(ApiErro('Não foi possível abrir o vídeo. Tente de novo.'));
    },
  );
  await ad.setServerSideOptions(ServerSideVerificationOptions(userId: conta, customData: para));
  await ad.show(onUserEarnedReward: (_, __) => ganhou = true);
  return fechou.future;
}
