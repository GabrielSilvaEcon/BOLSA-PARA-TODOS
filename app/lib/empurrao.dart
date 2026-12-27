/// Avisos mandados pelo servidor com o jogo fechado (Firebase). Só existe no Android, e só quando o app foi montado com o projeto do Firebase.
library;

export 'empurrao_vazio.dart' if (dart.library.io) 'empurrao_android.dart';
