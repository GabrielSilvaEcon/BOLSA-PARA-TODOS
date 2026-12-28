import 'package:http/http.dart' as http;

/// No navegador, quem guarda as conexões é o próprio navegador.
http.Client novoCliente() => http.Client();
