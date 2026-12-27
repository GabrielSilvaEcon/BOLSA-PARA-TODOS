import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// Um cliente que mantém a conexão aberta entre um pedido e outro: abrir uma nova a cada toque custa de 2 a 3 idas e voltas até o servidor.
http.Client novoCliente() {
  final c = http.Client();
  if (c is! IOClient) return c; // testes trocam o cliente
  c.close();
  return IOClient(HttpClient()
    ..idleTimeout = const Duration(seconds: 45)
    ..connectionTimeout = const Duration(seconds: 12));
}
