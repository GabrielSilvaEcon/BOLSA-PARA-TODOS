import 'package:flutter/material.dart';

import 'cla_api.dart';
import 'cla_inicio.dart' show pedirValor;
import 'cla_tema.dart';

/// Reserva do Clã. Educacional (T$ virtuais): aqui só se MOSTRA o que o servidor calcula e se pedem resgates/saques/reinvestimentos com `chave` de operação.
/// Nenhum juro, rateio, limite ou saldo é calculado no app.
class ClaReserva extends StatefulWidget {
  const ClaReserva({super.key, required this.api, required this.clanId});
  final ClaApi api;
  final String clanId;
  @override
  State<ClaReserva> createState() => _ClaReservaState();
}

class _ClaReservaState extends State<ClaReserva> {
  Map<String, dynamic>? _d;
  final List<Map<String, dynamic>> _extrato = [];
  bool _carregando = true, _ocupado = false, _fimExtrato = false;
  String? _erro;

  static const _rotulo = {
    'deposito': 'Depósito inicial', 'resgate_parcial': 'Resgate parcial', 'resgate_total': 'Resgate total', 'rendimento_individual': 'Rendimento individual', 'dividendo': 'Dividendo do clã',
    'reinvestimento': 'Reinvestimento', 'saque_rendimento': 'Saque de rendimento', 'resgate_expulsao': 'Resgate integral', 'ajuste': 'Ajuste',
  };

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      final r = await widget.api.reserva(widget.clanId);
      final aberta = (r['minha'] as Map)['aberta'] == true;
      Map<String, dynamic>? ex;
      if (aberta) ex = await widget.api.extrato(widget.clanId);
      if (!mounted) return;
      setState(() {
        _d = r;
        _extrato
          ..clear()
          ..addAll(((ex?['itens'] as List?) ?? const []).cast<Map<String, dynamic>>());
        _fimExtrato = _extrato.length < 30;
        _carregando = false;
        _erro = null;
      });
    } catch (e) {
      if (mounted) setState(() {
        _carregando = false;
        _erro = e.toString();
      });
    }
  }

  Future<void> _maisExtrato() async {
    if (_extrato.isEmpty) return;
    try {
      final r = await widget.api.extrato(widget.clanId, antesSeq: _extrato.last['seq'] as int);
      final n = (r['itens'] as List).cast<Map<String, dynamic>>();
      if (mounted) setState(() {
        _extrato.addAll(n);
        _fimExtrato = n.length < 30;
      });
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
    }
  }

  Future<void> _op(String titulo, Future<Map<String, dynamic>> Function(String chave) f) async {
    setState(() => _ocupado = true);
    try {
      await f(chaveOp());
      if (mounted) aviso(context, '$titulo concluído.');
      await _carregar();
    } catch (e) {
      if (mounted) aviso(context, e.toString(), erro: true);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _resgatar() async {
    final v = await pedirValor(context, titulo: 'Resgate parcial', dica: 'O valor sai do capital aplicado e vai para a sua Carteira. O servidor garante o saldo mínimo da Reserva.');
    if (v != null) _op('Resgate', (k) => widget.api.resgatar(widget.clanId, v, k));
  }

  Future<void> _sacar() async {
    final v = await pedirValor(context, titulo: 'Sacar rendimentos', dica: 'Saca do saldo disponível (rendimentos e dividendos) para a Carteira.', confirmar: 'Sacar');
    if (v != null) _op('Saque', (k) => widget.api.sacar(widget.clanId, v, k));
  }

  Future<void> _reinvestir() async {
    final v = await pedirValor(context, titulo: 'Reinvestir', dica: 'Move do saldo disponível para o capital aplicado: passa a render nas próximas semanas.', confirmar: 'Reinvestir');
    if (v != null) _op('Reinvestimento', (k) => widget.api.reinvestir(widget.clanId, v, k));
  }

  @override
  Widget build(BuildContext context) {
    final m = (_d?['minha'] as Map?)?.cast<String, dynamic>();
    final cla = (_d?['cla'] as Map?)?.cast<String, dynamic>();
    final selic = (_d?['selic'] as Map?)?.cast<String, dynamic>();
    final aberta = m?['aberta'] == true;
    return ClaTela(
      titulo: 'Reserva do Clã',
      child: ClaEstado(
        carregando: _carregando,
        erro: _erro,
        aoTentar: () {
          setState(() {
            _carregando = true;
            _erro = null;
          });
          _carregar();
        },
        child: m == null
            ? const SizedBox.shrink()
            : RefreshIndicator(
                onRefresh: _carregar,
                child: ListView(padding: const EdgeInsets.all(14), children: [
                  const ClaPainel(child: Text('Funcionalidade educacional do jogo, com T\$ virtuais. Não é banco, fundo ou produto de investimento real: serve para aprender renda fixa e juros compostos.', style: TextStyle(color: ClaCores.texto2, fontSize: 12, height: 1.35))),
                  const SizedBox(height: 10),
                  if (!aberta)
                    const ClaEstado(vazio: 'Você não tem Reserva aberta neste clã. Ela é criada com o depósito inicial ao entrar.')
                  else ...[
                    ClaPainel(
                      destaque: true,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('CAPITAL APLICADO', style: TextStyle(color: ClaCores.texto2, fontSize: 11, fontWeight: FontWeight.w800)),
                        Text(tcentavos(m['capital'] as num?), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: ClaCores.ouroClaro)),
                        const SizedBox(height: 8),
                        Row(children: [
                          Expanded(child: _kpi('Disponível para sacar', tcentavos(m['disponivel'] as num?))),
                          Expanded(child: _kpi('Depósito inicial', tcentavos(m['deposito_inicial'] as num?))),
                        ]),
                        const SizedBox(height: 6),
                        Text('Na Reserva desde ${dataBr(m['desde'] as String?)}', style: const TextStyle(color: ClaCores.texto2, fontSize: 11)),
                      ]),
                    ),
                    const SizedBox(height: 10),
                    SwitchListTile(
                      value: m['reinvestir'] == true,
                      activeColor: ClaCores.ouro,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Reinvestir rendimento individual automaticamente'),
                      subtitle: const Text('Juros compostos: o rendimento da semana passa a render também'),
                      onChanged: _ocupado
                          ? null
                          : (v) async {
                              try {
                                await widget.api.reinvestirAuto(widget.clanId, v);
                                await _carregar();
                              } catch (e) {
                                if (mounted) aviso(context, e.toString(), erro: true);
                              }
                            },
                    ),
                    Row(children: [
                      Expanded(child: ClaBotao('Sacar rendimentos', secundario: true, ocupado: _ocupado, aoPressionar: (m['disponivel'] as num? ?? 0) > 0 ? _sacar : null)),
                      const SizedBox(width: 8),
                      Expanded(child: ClaBotao('Reinvestir', secundario: true, ocupado: _ocupado, aoPressionar: (m['disponivel'] as num? ?? 0) > 0 ? _reinvestir : null)),
                    ]),
                    const SizedBox(height: 8),
                    ClaBotao('Resgate parcial', ocupado: _ocupado, aoPressionar: _resgatar),
                    const Padding(padding: EdgeInsets.only(top: 8), child: Text('Não há novos aportes enquanto você está no clã. Para resgatar tudo, saia do clã (o servidor devolve capital, rendimentos e dividendos).', style: TextStyle(color: ClaCores.texto2, fontSize: 12))),
                  ],
                  if (((m['config'] as Map?)?['emissao_ativa']) != true) ...[
                    const ClaTitulo('Rendimentos'),
                    const ClaPainel(destaque: true, child: Text('Os rendimentos da Reserva ainda não estão ativos: por enquanto não há pagamento semanal de rendimento nem de dividendos. O que você depositou continua seu: dá para resgatar a qualquer momento, e não haverá pagamento retroativo quando forem ativados.', style: TextStyle(height: 1.4))),
                  ],
                  const ClaTitulo('Como rende'),
                  ClaPainel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(selic == null ? 'Taxa de referência ainda não coletada. Nenhum rendimento é pago sem taxa.' : 'Taxa de referência (Selic, anual efetiva): ${((double.tryParse('${selic['taxa_aa']}') ?? 0) * 100).toStringAsFixed(2)}% a.a. · vigente desde ${dataBr(selic['vigencia'] as String?)}\nFonte: ${selic['fonte']}', style: const TextStyle(height: 1.4)),
                    const SizedBox(height: 6),
                    const Text('Fechamento semanal: 90% do rendimento é individual (proporcional ao capital e ao tempo) e 10% é dividendo dividido igualmente entre os membros pelo tempo de participação. O período usa a taxa efetiva do dia a dia, não a taxa anual dividida por 52.', style: TextStyle(color: ClaCores.texto2, fontSize: 12, height: 1.35)),
                  ])),
                  if (cla != null) ...[
                    const ClaTitulo('O clã'),
                    ClaPainel(child: Row(children: [
                      Expanded(child: _kpi('Capital total do clã', tcentavos(cla['capital_total'] as num?))),
                      Expanded(child: _kpi('Reservas abertas', '${cla['contas']}')),
                    ])),
                    const Padding(padding: EdgeInsets.only(top: 6), child: Text('Saldos individuais de outros membros nunca são exibidos, nem para o líder.', style: TextStyle(color: ClaCores.texto2, fontSize: 11))),
                  ],
                  if (aberta) ...[
                    const ClaTitulo('Extrato'),
                    if (_extrato.isEmpty) const Text('Sem lançamentos.', style: TextStyle(color: ClaCores.texto2)),
                    for (final l in _extrato)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(_rotulo[l['tipo']] ?? '${l['tipo']}'),
                        subtitle: Text(dataBr(l['criado_em'] as String?), style: const TextStyle(color: ClaCores.texto2, fontSize: 11)),
                        trailing: Text(tcentavos(((l['delta_capital'] as num?) ?? 0) + ((l['delta_disponivel'] as num?) ?? 0), sinal: true), style: TextStyle(fontWeight: FontWeight.w800, color: ((l['delta_capital'] as num?) ?? 0) + ((l['delta_disponivel'] as num?) ?? 0) >= 0 ? ClaCores.verde : ClaCores.vermelho)),
                      ),
                    if (!_fimExtrato) TextButton(onPressed: _maisExtrato, child: const Text('Ver mais')),
                  ],
                ]),
              ),
      ),
    );
  }

  Widget _kpi(String t, String v) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: const TextStyle(color: ClaCores.texto2, fontSize: 11)), Text(v, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))]);
}
