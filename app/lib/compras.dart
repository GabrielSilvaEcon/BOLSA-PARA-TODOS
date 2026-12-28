/// Compra de TC e do Passe Premium pela Google Play. Só existe no Android; no navegador não há venda.
library;

export 'compras_vazio.dart' if (dart.library.io) 'compras_android.dart';
