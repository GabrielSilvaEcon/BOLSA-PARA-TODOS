import 'package:flutter/material.dart';

import 'animacoes.dart';
import 'api.dart';
import 'aprender.dart' show FundoCidade;
import 'arte_cartao.dart';
import 'tour.dart';

/// Central de Ajuda (atalho da aba Jogos): perguntas frequentes sobre cada parte do app novo e o glossário de termos do mercado
/// (o mesmo glossário central do app antigo, vindo do servidor). Uma busca filtra as perguntas e os termos ao mesmo tempo.
class AjudaTela extends StatefulWidget {
  const AjudaTela({super.key, required this.api});
  final Api api;

  @override
  State<AjudaTela> createState() => _AjudaTelaState();
}

const _lilas = Color(0xFFD4E2F7);

// (seção, ícone, cor, arte, [(pergunta, resposta)])
const _faq = [
  (
    'Começando',
    Icons.rocket_launch_rounded,
    Color(0xFF6CA3FF),
    'velas',
    [
      (
        'O que é o TickerHunters?',
        'Um jogo para aprender a investir: você estuda no Aprender, treina nos jogos e monta uma carteira virtual, tudo com dinheiro de mentira (T\$) e dados reais do mercado.'
      ),
      ('O que são Ticker Coins (TC)?', 'A moeda do jogo. Você ganha nas missões da carteira, no desafio do dia, nos torneios e nas temporadas, e usa na Loja para comprar itens de avatar, fundos e efeitos. TC não é dinheiro de verdade.'),
      ('Como subo de nível?', 'Ganhando XP: cada lição, revisão, missão e partida dá XP. A barra do nível fica no topo da tela e no seu Perfil.'),
      ('O que é o Ticker Pass?', 'O passe da temporada: uma trilha de 20 níveis que dura um mês. As partidas online dão pontos (vitória 10, empate 6, derrota 4) e cada nível tem um prêmio grátis e um premium. Fica no banner Ticker Pass da tela inicial.'),
    ]
  ),
  (
    'Jogos',
    Icons.sports_esports_rounded,
    Color(0xFF26D07C),
    'arena',
    [
      (
        'Como funciona o Trade Battle?',
        'Você recebe um gráfico real sem saber qual é o ativo, monta a sua estratégia (pode desenhar no gráfico) e opera enquanto o tempo passa. No fim, o ativo e as datas são revelados.'
      ),
      (
        'Como a nota do Trade Battle é calculada?',
        '70% vem da operação (resultado e controle de risco) e 30% da sua leitura do gráfico, quando você desenha suportes, resistências, rompimentos e tendências. Stop e alvo vêm do setup, quando você entra pela entrada dele. Desenhar é opcional.'
      ),
      (
        'Como funciona o Ticker Battle?',
        'Você monta um baralho de até 5 cartas de empresas, no máximo 1 Épica e 1 Lendária. São 3 rodadas: em cada uma você escolhe qual carta entra e qual indicador disputa, e vence quem tiver o melhor número. Ganha a batalha quem somar mais rodadas. Cartas do mesmo setor no baralho dão sinergia: 2 cartas ganham +1 nível de evolução nos indicadores, 3 ou mais ganham +2.'
      ),
      ('Quais partidas contam para o ranking?', 'Só as online (contra outras pessoas). As partidas contra o sistema são treino: aparecem no seu Histórico de partidas, mas não mudam o ranking.'),
    ]
  ),
  (
    'Aprender',
    Icons.menu_book_rounded,
    Color(0xFF2BA7C9),
    'cidade',
    [
      ('Como funciona a trilha?', 'São unidades com lições curtas. Nada fica trancado: você pode fazer na ordem que quiser. A próxima lição recomendada pisca com "COMEÇAR".'),
      ('E se eu errar uma pergunta?', 'Ela volta no fim da lição e vai para a Revisão. Não há vidas: errar faz parte de aprender.'),
      ('O que é a sequência (ofensiva)?', 'Quantos dias seguidos você estudou. Estude um pouco todo dia para não perder a sequência.'),
    ]
  ),
  (
    'Carteira e Mercado',
    Icons.account_balance_wallet_rounded,
    Color(0xFFF2B84B),
    'moedas',
    [
      ('O que é a Carteira?', 'Uma carteira virtual com T\$ para você comprar e vender ativos reais, ao preço real, e acompanhar o resultado. As missões da carteira dão XP, TC e mais capital.'),
      ('O que mostra o Mercado?', 'Como estão Ibovespa, dólar e bitcoin hoje e o gráfico real de ações, FIIs, ETFs e criptomoedas. No gráfico você marca suporte, resistência e tendência. O app não diz o que comprar.'),
      ('Como funciona o aviso das minhas linhas?', 'Você marca um suporte ou uma resistência no gráfico e, quando o preço chegar lá, aparece um aviso no sino do app. O sino ao lado de DESENHAR liga e desliga.'),
      ('O que é o Treino Gráfico?', 'Trechos antigos de gráficos reais, sem nome. Você marca o suporte e a resistência, escolhe o que vem depois e o app corrige na hora.'),
      ('O que é o Cenário econômico?', 'Um resumo de juros, inflação, dólar e emprego no Brasil, com os setores que tendem a ganhar ou sofrer nesse ambiente.'),
    ]
  ),
  (
    'Loja e perfil',
    Icons.storefront_rounded,
    Color(0xFFFF6B8A),
    'loja',
    [
      ('O que tem na Loja?', 'Itens de avatar, fundos e efeitos, comprados com TC. Os cofres (o diário é grátis) ficam na tela inicial, logo acima do botão BATALHA.'),
      ('Como troco meu avatar ou nome?', 'Toque no seu avatar no topo da tela, abra o Perfil e toque em Editar. O nome de usuário pode ser trocado de novo depois de 7 dias.'),
    ]
  ),
  (
    'Segurança',
    Icons.verified_user_rounded,
    Color(0xFF4F9BFF),
    'cofre',
    [
      ('O app recomenda investimentos?', 'Não. Tudo aqui é educativo: as leituras explicam os números, mas nunca dizem para comprar ou vender.'),
      ('De onde vêm os dados?', 'De fontes públicas: B3 (via Yahoo e Fundamentus), CoinGecko, Banco Central e IBGE. Às vezes uma fonte demora; tente de novo em instantes.'),
    ]
  ),
];

class _AjudaTelaState extends State<AjudaTela> {
  final _busca = TextEditingController();
  List<Map>? _termos;
  String _q = '';
  String? _aberto;
  String _nivel = 'iniciante';
  int _mostrar = 40;

  @override
  void initState() {
    super.initState();
    _carregarTermos();
  }

  bool _falhouTermos = false;

  void _carregarTermos() {
    _termos = null;
    _falhouTermos = false;
    if (mounted) setState(() {});
    widget.api.get('/ajuda/glossario/completo').catchError((_) => widget.api.get('/ajuda/glossario')).then((r) {
      if (mounted) setState(() => _termos = ((r['termos'] as List?) ?? const []).cast<Map>());
    }).catchError((_) {
      if (mounted) setState(() => _falhouTermos = true); // sem internet / servidor fora: avisa e oferece tentar de novo (antes ficava vazio, sem explicação)
    });
  }

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  String _sem(String s) {
    const de = 'áàâãäéèêëíìîïóòôõöúùûüç', para = 'aaaaaeeeeiiiiooooouuuuc';
    final b = StringBuffer();
    for (final ch in s.toLowerCase().split('')) {
      final i = de.indexOf(ch);
      b.write(i >= 0 ? para[i] : ch);
    }
    return b.toString();
  }

  bool _bate(String t) => _q.isEmpty || _sem(t).contains(_sem(_q));

  @override
  Widget build(BuildContext context) {
    final todos = (_termos ?? const <Map>[]).where((t) => _bate(_textoBusca(t))).toList();
    final termos = _q.isEmpty ? todos.take(_mostrar).toList() : todos;
    var ordem = 0;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(fit: StackFit.expand, children: [
        const FundoCidade(),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(padding: const EdgeInsets.fromLTRB(12, 4, 12, 30), children: [
              Row(children: [
                IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white)),
                const Expanded(child: Text('Central de Ajuda', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white))),
              ]),
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  color: const Color(0xE60B2C5E),
                  border: Border.all(color: const Color(0xFF6CA3FF), width: 1.6),
                ),
                child: TextField(
                  controller: _busca,
                  onChanged: (t) => setState(() => _q = t.trim()),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 14),
                    prefixIcon: Icon(Icons.search_rounded, color: Color(0xFF9BBFFF)),
                    hintText: 'Busque: ranking, suporte, clã…',
                    hintStyle: TextStyle(color: Color(0xFF93ADD6), fontWeight: FontWeight.w500),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // tour guiado do primeiro acesso, de novo (os prêmios já recebidos não se repetem)
              Pressionavel(
                aoTocar: () {
                  Navigator.of(context).popUntil((r) => r.isFirst);
                  Tour.rever();
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: const LinearGradient(colors: [Color(0xFF1A3A80), Color(0xFF0B1A47)]),
                    border: Border.all(color: const Color(0xFFF7C84A), width: 1.6),
                  ),
                  child: Row(children: [
                    Image.asset('assets/home/urso_joinha.webp', height: 46),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Rever o tour guiado', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFFF7C84A))),
                        Text('O Hunter mostra de novo o caminho: aprender, analisar, comprar e jogar.', style: TextStyle(fontSize: 12.5, color: Colors.white)),
                      ]),
                    ),
                    const Icon(Icons.play_circle_fill_rounded, color: Color(0xFFF7C84A), size: 32),
                  ]),
                ),
              ),
              for (final (secao, ic, cor, arte, perguntas) in _faq)
                if (perguntas.any((p) => _bate('${p.$1} ${p.$2}'))) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
                    child: Row(children: [
                      Icon(ic, color: cor, size: 20),
                      const SizedBox(width: 6),
                      Flexible(child: Text(secao, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white))),
                    ]),
                  ),
                  Entrada(
                    ordem: ordem++,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: cor.withValues(alpha: 0.9), width: 1.6),
                        gradient: LinearGradient(
                            begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(cor, const Color(0xFF0B2C5E), 0.5)!, Color.lerp(cor, const Color(0xFF082450), 0.8)!]),
                        image: arteCartao(arte, opacidade: 0.35),
                      ),
                      child: Column(children: [
                        for (final (i, p) in perguntas.where((p) => _bate('${p.$1} ${p.$2}')).indexed) ...[
                          if (i > 0) const Divider(height: 1, color: Color(0x33FFFFFF)),
                          _pergunta(p.$1, p.$2),
                        ],
                      ]),
                    ),
                  ),
                ],
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
                child: Row(children: [
                  const Icon(Icons.translate_rounded, color: Color(0xFFFFD27A), size: 20),
                  const SizedBox(width: 6),
                  const Expanded(child: Text('Glossário do investidor', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white))),
                  if (_termos != null) Text('${todos.length} termos', style: const TextStyle(fontSize: 12, color: _lilas)),
                ]),
              ),
              if (_termos == null && _falhouTermos)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(children: [
                    const Text('Não consegui carregar o glossário agora.', style: TextStyle(color: Colors.white)),
                    TextButton(onPressed: _carregarTermos, child: const Text('Tentar de novo')),
                  ]),
                )
              else if (_termos == null)
                const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())),
              if (_termos != null && termos.isEmpty) const Text('Nenhum termo encontrado.', style: TextStyle(color: _lilas)),
              for (final t in termos) _termo(t),
              if (_q.isEmpty && todos.length > termos.length)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: OutlinedButton(onPressed: () => setState(() => _mostrar += 40), child: Text('Mostrar mais (${todos.length - termos.length} restantes)')),
                ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _pergunta(String p, String r) {
    final aberto = _aberto == p || _q.isNotEmpty;
    return InkWell(
      onTap: () => setState(() => _aberto = _aberto == p ? null : p),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 250),
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(p, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900, color: Colors.white))),
              Icon(aberto ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: Colors.white),
            ]),
            if (aberto) Padding(padding: const EdgeInsets.only(top: 6), child: Text(r, style: const TextStyle(fontSize: 13, height: 1.35, color: Color(0xFFEDF4FF)))),
          ]),
        ),
      ),
    );
  }

  /// Texto usado na busca: nome, definição e (no glossário central) nome em português e inglês e apelidos (P/E, P/B…).
  String _textoBusca(Map t) {
    final c = t['central'] as Map?;
    return '${t['termo']} ${t['definicao'] ?? t['oque'] ?? ''} ${c == null ? '' : '${c['pt']} ${c['en']} ${(c['alias'] as List?)?.join(' ') ?? ''}'}';
  }

  Widget _linha(String rotulo, String texto, {Color? cor}) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(rotulo, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: Color(0xFFFFD27A))),
          Text(texto, style: TextStyle(fontSize: 12.5, height: 1.3, color: cor ?? Colors.white)),
        ]),
      );

  /// Corpo do termo aberto. No glossário central, três níveis (Iniciante, Intermediário, Avançado) como no Streamlit;
  /// nos demais, O que é, Para que serve e Fórmula.
  List<Widget> _detalhe(Map t) {
    final c = t['central'] as Map?;
    if (c == null) {
      final uso = '${t['uso'] ?? t['pra_que'] ?? ''}';
      final formula = '${t['formula'] ?? ''}';
      final rel = (t['relacionados'] as List?)?.join(', ') ?? '';
      return [
        if (uso.isNotEmpty) _linha('Para que serve', uso, cor: const Color(0xFFB8F5D6)),
        if (formula.isNotEmpty) _linha('Fórmula', formula),
        if (rel.isNotEmpty) _linha('Relacionados', rel),
      ];
    }
    final niveis = (c['niveis'] as Map?) ?? const {};
    final linhas = ((niveis[_nivel] as List?) ?? const []).whereType<Map>().toList();
    return [
      const SizedBox(height: 8),
      Row(children: [
        for (final n in const [('iniciante', 'Iniciante'), ('intermediario', 'Intermediário'), ('avancado', 'Avançado')])
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: ChoiceChip(
                label: FittedBox(child: Text(n.$2, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800))),
                selected: _nivel == n.$1,
                showCheckmark: false,
                padding: const EdgeInsets.symmetric(horizontal: 2),
                labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                onSelected: (_) => setState(() => _nivel = n.$1),
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
      ]),
      for (final l in linhas) _linha('${l['r']}', '${l['t']}'),
      if (((c['classes'] as List?) ?? const []).isNotEmpty) _linha('Vale para', (c['classes'] as List).join(' · '), cor: _lilas),
      if (((c['alias'] as List?) ?? const []).isNotEmpty) _linha('Também chamado de', (c['alias'] as List).join(', '), cor: _lilas),
    ];
  }

  Widget _termo(Map t) {
    final id = 'g_${t['termo']}';
    final aberto = _aberto == id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Pressionavel(
        aoTocar: () => setState(() => _aberto = aberto ? null : id),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: const Color(0xD9103570),
            border: Border.all(color: aberto ? const Color(0xFFFFD27A) : const Color(0xFF4F88E6), width: 1.4),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('${t['termo']}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Color(0xFFFFE08A)))),
              Icon(aberto ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: Colors.white, size: 20),
            ]),
            Text('${t['definicao'] ?? t['oque'] ?? ''}', maxLines: aberto ? null : 2, overflow: aberto ? null : TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: Colors.white)),
            if (aberto) ..._detalhe(t),
          ]),
        ),
      ),
    );
  }
}
