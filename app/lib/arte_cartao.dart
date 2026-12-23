/// Ilustrações do app em assets/cards/.
const artesCartao = ['velas', 'moedas', 'cidade', 'touro', 'seta', 'cofre', 'arena', 'loja'];

/// Uma arte fixa para cada texto (o mesmo setor ou indicador sempre com a mesma ilustração).
String arteDe(String chave) => artesCartao[chave.codeUnits.fold<int>(0, (a, b) => a + b) % artesCartao.length];
