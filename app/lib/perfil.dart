import 'dart:convert';

import 'package:flutter/material.dart';

import 'api.dart';
import 'personagem/editor_personagem.dart';
import 'personagem/personagem.dart';

const _lilas = Color(0xFFD4E2F7);

/// Imagem de avatar vinda do servidor: arquivo do app ("avatares/x.webp") ou data URI. Sem imagem, o mascote.
Widget imagemAvatar(Object? img, {BoxFit fit = BoxFit.cover}) {
  final mascote = Image.asset('assets/home/mascote_principal.webp', fit: fit);
  final t = img is String && img.isNotEmpty ? img : null;
  if (t == null) return mascote;
  if (t.startsWith('pg:')) {
    // personagem criado (jogador ou bot): o servidor manda a configuração e o app desenha
    try {
      final cfg = personagemDe(jsonDecode(t.substring(3)));
      return LayoutBuilder(builder: (_, c) {
        final lado = c.biggest.shortestSide.isFinite ? c.biggest.shortestSide : 48.0;
        return Center(child: PersonagemFigura(cfg: cfg, tamanho: lado, busto: true));
      });
    } catch (_) {
      return mascote;
    }
  }
  if (t.startsWith('data:')) {
    return Image.memory(base64Decode(t.substring(t.indexOf(',') + 1)), fit: fit, errorBuilder: (_, __, ___) => mascote);
  }
  return Image.asset('assets/$t', fit: fit, errorBuilder: (_, __, ___) => mascote);
}

Color _hex(Object? h, [Color p = const Color(0xFF6CA3FF)]) {
  final s = '${h ?? ''}'.replaceFirst('#', '');
  final v = s.length == 6 ? int.tryParse(s, radix: 16) : null;
  return v == null ? p : Color(0xFF000000 | v);
}


/// Avatar grande no anel da raridade, girando devagar (o brilho da borda dá a volta).
class AvatarRaridade extends StatefulWidget {
  const AvatarRaridade({super.key, required this.img, required this.cor, this.tamanho = 96, this.personagem});
  final Object? img;

  /// Configuração do personagem criado (quando houver): substitui a imagem genérica.
  final Object? personagem;
  final Color cor;
  final double tamanho;

  @override
  State<AvatarRaridade> createState() => _AvatarRaridadeState();
}

class _AvatarRaridadeState extends State<AvatarRaridade> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tamanho;
    return SizedBox(
      width: t,
      height: t,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _c,
            builder: (ctx, _) => Transform.rotate(
              angle: _c.value * 6.283,
              child: Container(
                width: t,
                height: t,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: SweepGradient(colors: [widget.cor, Colors.white, widget.cor, widget.cor.withValues(alpha: 0.4), widget.cor]),
                  boxShadow: [BoxShadow(color: widget.cor.withValues(alpha: 0.6), blurRadius: 16)],
                ),
              ),
            ),
          ),
          ClipOval(
            child: SizedBox(
              width: t - 8,
              height: t - 8,
              child: ColoredBox(
                color: const Color(0xFF152845),
                child: widget.personagem is Map ? PersonagemFigura(cfg: personagemDe(widget.personagem), tamanho: t - 8, busto: true) : imagemAvatar(widget.img),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Editar perfil: nome, nome de usuário, bio, avatar (Coleção de Avatares), moldura e tema da Loja e privacidade. Nada é gravado até Salvar.
class EditarPerfilTela extends StatefulWidget {
  const EditarPerfilTela({super.key, required this.api, required this.perfil, this.abrirPrivacidade = false});
  final Api api;
  final Map<String, dynamic> perfil;
  final bool abrirPrivacidade;

  @override
  State<EditarPerfilTela> createState() => _EditarPerfilTelaState();
}

class _EditarPerfilTelaState extends State<EditarPerfilTela> {
  late final _nome = TextEditingController(text: '${widget.perfil['nome'] ?? ''}');
  late final _usuario = TextEditingController(text: '${widget.perfil['usuario'] ?? ''}');
  late final _bio = TextEditingController(text: '${widget.perfil['bio'] ?? ''}');
  late String _avatar = '${widget.perfil['avatar']}';
  late Object? _avatarImg = widget.perfil['avatar_img'];
  late final Map<String, dynamic> _priv = Map<String, dynamic>.from((widget.perfil['privacidade'] as Map?) ?? const {});
  late String? _moldura = (widget.perfil['moldura'] as Map?)?['equipado'] as String?;
  late String? _tema = (widget.perfil['tema'] as Map?)?['equipado'] as String?;
  Map<String, dynamic>? _col;
  bool _salvando = false;
  String _erro = '';
  final _rolagem = ScrollController();
  final _chavePriv = GlobalKey();

  @override
  void initState() {
    super.initState();
    widget.api.get('/perfil/avatares').then((r) {
      if (mounted) setState(() => _col = r);
    }).catchError((_) {});
    if (widget.abrirPrivacidade) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final c = _chavePriv.currentContext;
        if (c != null) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 500));
      });
    }
  }

  @override
  void dispose() {
    _nome.dispose();
    _usuario.dispose();
    _bio.dispose();
    _rolagem.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    setState(() {
      _salvando = true;
      _erro = '';
    });
    try {
      final p = widget.perfil;
      final corpo = <String, dynamic>{
        if (_nome.text.trim() != '${p['nome'] ?? ''}') 'nome': _nome.text.trim(),
        if (_usuario.text.trim() != '${p['usuario'] ?? ''}') 'usuario': _usuario.text.trim(),
        if (_bio.text.trim() != '${p['bio'] ?? ''}') 'bio': _bio.text.trim(),
        if (_avatar != '${p['avatar']}') 'avatar': _avatar,
        'privacidade': _priv,
      };
      await widget.api.post('/perfil', corpo);
      for (final (tipo, novo) in [('moldura', _moldura), ('tema', _tema)]) {
        if (novo != (widget.perfil[tipo] as Map?)?['equipado']) await widget.api.post('/loja/equipar', {'pid': novo, 'tipo': tipo});
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Perfil atualizado!')));
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) setState(() => _erro = e.toString());
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rarCor = _hex(((_col?['itens'] as List?)?.cast<Map>().firstWhere((a) => a['id'] == _avatar, orElse: () => const {}) ?? const {})['cor'], _hex((widget.perfil['raridade'] as Map?)?['cor']));
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: const Color(0xFF0C1E3A),
        title: const Text('Editar perfil', style: TextStyle(fontWeight: FontWeight.w900)),
        actions: [
          TextButton(
            onPressed: _salvando ? null : _salvar,
            child: const Text('Salvar', style: TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
      body: ListView(
        controller: _rolagem,
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 30),
        children: [
          Center(
            child: AvatarRaridade(img: _avatarImg, cor: rarCor, tamanho: 110, personagem: widget.perfil['personagem']),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => EditorPersonagem(api: widget.api, xp: (((widget.perfil['nivel'] as Map?)?['pct'] as num?) ?? 1).toDouble()))),
              icon: const Icon(Icons.face_retouching_natural_rounded),
              label: const Text('Editar avatar', style: TextStyle(fontWeight: FontWeight.w900)),
            ),
          ),
          const SizedBox(height: 14),
          _campo('Nome de exibição', _nome, max: 30),
          _campo('Nome de usuário (@)', _usuario, max: 20, ajuda: 'Único no app. Dá para trocar uma vez a cada 7 dias.'),
          _campo('Bio', _bio, max: 160, linhas: 3),
          const SizedBox(height: 6),
          const SizedBox(height: 14),
          KeyedSubtree(key: _chavePriv, child: _titulo('Privacidade', '')),
          _privacidade(),
          if (_erro.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                _erro,
                style: const TextStyle(color: Color(0xFFFF8FA3), fontWeight: FontWeight.w700),
              ),
            ),
          const SizedBox(height: 16),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF12A83C),
                textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
              ),
              onPressed: _salvando ? null : _salvar,
              icon: _salvando ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)) : const Icon(Icons.check_rounded),
              label: const Text('Salvar perfil'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _titulo(String t, String s) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                t,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white),
              ),
            ),
            Text(s, style: const TextStyle(color: _lilas)),
          ],
        ),
      );

  Widget _campo(String rot, TextEditingController c, {int max = 30, int linhas = 1, String? ajuda}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          maxLength: max,
          maxLines: linhas,
          decoration: InputDecoration(
            labelText: rot,
            helperText: ajuda,
            filled: true,
            fillColor: const Color(0xFF143362),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      );

  Widget _privacidade() {
    final op = (widget.perfil['opcoes'] as Map?) ?? const {};
    final vis = (op['visivel'] as Map?) ?? const {}, ped = (op['pedidos'] as Map?) ?? const {};
    Widget sw(String k, String t) => Material(type: MaterialType.transparency, child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(t, style: const TextStyle(color: Colors.white)),
          value: _priv[k] != false,
          onChanged: (v) => setState(() => _priv[k] = v),
        ));
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: const Color(0xFF143362),
        border: Border.all(color: const Color(0x664F88E6)),
      ),
      child: Column(
        children: [
          DropdownButtonFormField<String>(
            initialValue: vis.containsKey(_priv['visivel']) ? '${_priv['visivel']}' : null,
            decoration: const InputDecoration(labelText: 'Quem vê meu perfil'),
            dropdownColor: const Color(0xFF143362),
            items: [for (final e in vis.entries) DropdownMenuItem(value: '${e.key}', child: Text('${e.value}'))],
            onChanged: (v) => setState(() => _priv['visivel'] = v),
          ),
          DropdownButtonFormField<String>(
            initialValue: ped.containsKey(_priv['pedidos']) ? '${_priv['pedidos']}' : null,
            decoration: const InputDecoration(labelText: 'Quem pode me pedir amizade'),
            dropdownColor: const Color(0xFF143362),
            items: [for (final e in ped.entries) DropdownMenuItem(value: '${e.key}', child: Text('${e.value}'))],
            onChanged: (v) => setState(() => _priv['pedidos'] = v),
          ),
          sw('mostrar_bio', 'Mostrar minha bio'),
          sw('mostrar_nivel', 'Mostrar nível e XP'),
          sw('mostrar_conquistas', 'Mostrar conquistas'),
          sw('mostrar_jogos', 'Mostrar desempenho nos jogos'),
          sw('mostrar_historico', 'Mostrar últimas partidas'),
        ],
      ),
    );
  }
}
