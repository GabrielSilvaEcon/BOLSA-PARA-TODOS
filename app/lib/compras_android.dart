import 'dart:async';
import 'dart:io' show Platform;

import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import 'api.dart';

bool get comprasNoAparelho => Platform.isAndroid;

StreamSubscription<List<PurchaseDetails>>? _ouvindo;
Api? _api;
void Function(Map<String, dynamic>)? _aoEntregar;
final Map<String, ProductDetails> _produtos = {};
({String produto, Completer<Map<String, dynamic>?> fim})? _agora; // a compra que a pessoa está fazendo nesta tela

/// Ouve a Google Play e entrega o que foi pago e ficou no caminho: o app fechou na hora, a internet caiu, o Pix demorou a cair.
Future<void> retomarCompras(Api api, {void Function(Map<String, dynamic>)? aoEntregar}) async {
  _api = api;
  _aoEntregar = aoEntregar;
  if (!comprasNoAparelho) return;
  try {
    if (!await InAppPurchase.instance.isAvailable()) return;
    _ouvindo ??= InAppPurchase.instance.purchaseStream.listen((l) => l.forEach(_chegou), onError: (_) {});
    await InAppPurchase.instance.restorePurchases(); // no Android: as pagas que o servidor ainda não confirmou como entregues
  } catch (_) {} // sem a loja do Google neste aparelho
}

/// Os preços como a Google Play cobra, na moeda da pessoa. Vazio se a loja não respondeu.
Future<Map<String, String>> precosDaLoja(Iterable<String> produtos) async {
  try {
    if (!comprasNoAparelho || !await InAppPurchase.instance.isAvailable()) return const {};
    final r = await InAppPurchase.instance.queryProductDetails(produtos.toSet());
    for (final p in r.productDetails) {
      _produtos[p.id] = p;
    }
  } catch (_) {}
  return {for (final p in _produtos.values) p.id: p.price};
}

/// Abre a janela da Google Play e espera o servidor entregar. Nulo = a pessoa desistiu. {pendente, msg} = pagou por um meio que demora a confirmar.
Future<Map<String, dynamic>?> comprarNaPlay(Api api, String produto) async {
  if (_agora != null) return null; // toque duplo
  final fim = Completer<Map<String, dynamic>?>();
  fim.future.ignore(); // o erro sai pelo `await` lá embaixo, mesmo que chegue antes dele
  _agora = (produto: produto, fim: fim);
  try {
    final marca = '${(await api.post('/compras/iniciar', {'produto': produto}))['marca']}';
    await retomarCompras(api, aoEntregar: _aoEntregar);
    if (_ouvindo == null) throw ApiErro('As compras funcionam no jogo instalado pela Google Play.');
    if (!_produtos.containsKey(produto)) await precosDaLoja([produto]);
    final p = _produtos[produto];
    if (p == null) throw ApiErro('As compras funcionam no jogo instalado pela Google Play.');
    // autoConsume: false → quem diz ao Google que entregou é o servidor, depois de entregar
    final abriu = await InAppPurchase.instance.buyConsumable(purchaseParam: GooglePlayPurchaseParam(productDetails: p, applicationUserName: marca), autoConsume: false);
    if (!abriu) throw ApiErro('A loja da Google Play não respondeu. Tente de novo.');
    return await fim.future;
  } on ApiErro {
    rethrow;
  } catch (_) {
    throw ApiErro('A loja da Google Play não respondeu. Tente de novo.');
  } finally {
    _agora = null;
  }
}

Future<void> _chegou(PurchaseDetails c) async {
  final minha = _agora, api = _api;
  final fim = minha != null && (c.productID == minha.produto || c.productID.isEmpty) && !minha.fim.isCompleted ? minha.fim : null;
  switch (c.status) {
    case PurchaseStatus.canceled:
      fim?.complete(null);
    case PurchaseStatus.error:
      fim?.completeError(ApiErro('A Google Play não concluiu a compra. Nada foi cobrado.'));
    case PurchaseStatus.pending:
      fim?.complete({'pendente': true, 'msg': 'Pagamento em análise. Assim que a Google Play confirmar, o jogo entrega sozinho.'});
    case PurchaseStatus.purchased || PurchaseStatus.restored:
      if (api == null) return;
      try {
        final r = await api.post('/compras/confirmar', {'produto': c.productID, 'codigo': c.verificationData.serverVerificationData});
        if (fim != null) {
          if (!fim.isCompleted) fim.complete(r);
        } else if (r['pendente'] != true) {
          _aoEntregar?.call(r);
        }
      } catch (e) {
        // sem internet: a compra continua guardada na Google Play e volta na próxima abertura do jogo
        if (fim != null && !fim.isCompleted) fim.completeError(e is ApiErro ? e : ApiErro('Não consegui confirmar agora. Sua compra está guardada e o jogo tenta de novo sozinho.'));
      }
  }
}
