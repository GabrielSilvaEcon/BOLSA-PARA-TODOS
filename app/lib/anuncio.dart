/// Vídeo premiado (AdMob). Só existe no Android; no link de teste do navegador os anúncios não aparecem.
library;

export 'anuncio_vazio.dart' if (dart.library.io) 'anuncio_android.dart';
