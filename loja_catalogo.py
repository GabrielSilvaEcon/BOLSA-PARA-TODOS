"""Catálogo de itens COSMÉTICOS da Loja Ticker (Fase 8). Módulo puro: sem Streamlit, sem banco, sem rede.

Como a loja é modular
- Cada item é um dicionário feito por `_item(...)`. Para vender algo novo basta acrescentar UMA linha em ITENS (ou em ITENS_SAZONAIS).
- Cada tipo de item (`kind`) é uma FAMÍLIA em FAMILIAS: diz o rótulo, o grupo da vitrine e se é "equipável" (um por vez, no seu espaço).
  Para criar um tipo novo (ex.: "trilha_som") acrescente uma linha em FAMILIAS e, se quiser uma subcategoria nova, uma em SUBGRUPOS.
- A vitrine (loja_vitrine.py) e a tela (tickercoins_app.py) leem tudo daqui: nada de lista de categorias escrita à mão nas telas.
- Compra, débito, extrato, estorno e idempotência continuam todos em tickercoins.py. Cosmético só DEBITA Ticker Coins: nunca concede XP, TC ou T$.

Raridade e preço: cada raridade tem uma FAIXA de preço em TC.
Sazonal: `janela=("MM-DD","MM-DD")` só permite COMPRAR dentro das datas (pode atravessar o ano). Quem comprou fica com o item para sempre.
"""
from __future__ import annotations

from datetime import date

# ------------------------------------------------------------------ raridade
RARIDADES = {
    "comum": {"rotulo": "Comum", "cor": "#9FB2C8", "ordem": 1, "faixa": (30, 80)},
    "raro": {"rotulo": "Raro", "cor": "#4DA3FF", "ordem": 2, "faixa": (80, 200)},
    "epico": {"rotulo": "Épico", "cor": "#B06BFF", "ordem": 3, "faixa": (220, 400)},
    "lendario": {"rotulo": "Lendário", "cor": "#FFB938", "ordem": 4, "faixa": (450, 900)},
}

# ------------------------------------------------------------------ famílias (tipos de item)
# kind -> rótulo no singular, subgrupo da vitrine, equipável (um por vez no espaço `kind`)
FAMILIAS = {
    "tema": {"rotulo": "Tema visual", "sub": "temas", "equipavel": True},
    "moldura": {"rotulo": "Moldura", "sub": "molduras", "equipavel": True},
    "fundo": {"rotulo": "Fundo do perfil", "sub": "fundos", "equipavel": True},
    "efeito_nivel": {"rotulo": "Efeito de nível", "sub": "efeitos", "equipavel": True},
    "efeito_conquista": {"rotulo": "Efeito de conquista", "sub": "efeitos", "equipavel": True},
    "efeito_bau": {"rotulo": "Efeito de cofre", "sub": "efeitos", "equipavel": True},
    "selo": {"rotulo": "Selo", "sub": "selos", "equipavel": True},
    "distintivo": {"rotulo": "Emblema", "sub": "selos", "equipavel": True},
    "bonus_limite": {"rotulo": "Benefício", "sub": "beneficios", "equipavel": False},
    "escudo": {"rotulo": "Proteção de ofensiva", "sub": "beneficios", "equipavel": False},
    "velas": {"rotulo": "Cor dos candles", "sub": "batalha", "equipavel": True},           # só visual: o gráfico da batalha
    "fundo_batalha": {"rotulo": "Fundo da batalha", "sub": "batalha", "equipavel": True},
    "golpe": {"rotulo": "Setup especial", "sub": "batalha", "equipavel": True},             # só visual: o que o adversário vê quando a pessoa ativa um setup
    "comemoracao": {"rotulo": "Comemoração", "sub": "batalha", "equipavel": True},          # só visual: o que o personagem de quem venceu faz no pódio
    "avatar": {"rotulo": "Item de avatar", "sub": "avatar", "equipavel": False},     # usado no editor do personagem (personagem.py)
}
# (id, rótulo, grupo principal, texto de "em preparação" quando não há item real)
SUBGRUPOS = (
    ("batalha", "Visual da batalha", "especiais", "Nenhum visual de batalha disponível agora."),
    ("fundos", "Fundos de perfil", "especiais", "Nenhum fundo disponível agora."),
    ("efeitos", "Efeitos", "especiais", "Nenhum efeito disponível agora."),
    ("selos", "Selos e emblemas", "especiais", "Nenhum selo disponível agora."),
    ("beneficios", "Benefícios", "beneficios", "Nenhum benefício disponível agora."),
    ("avatar", "Itens de avatar", "especiais", "Nenhum item de avatar disponível agora."),
)
# Grupos principais mostrados como abas da loja (a terceira é a que já existia: bônus de uso diário).
GRUPOS = (("especiais", "Itens especiais"), ("beneficios", "Benefícios"))


def equipaveis() -> tuple:
    return tuple(k for k, f in FAMILIAS.items() if f["equipavel"])


def subgrupo_de(kind: str) -> str | None:
    f = FAMILIAS.get(kind)
    return f["sub"] if f else None


# ------------------------------------------------------------------ temas visuais
# Paleta no mesmo formato de design/temas.py (+ "brilho": duas cores de luz no fundo). Contraste conferido nos testes (WCAG).
_POS, _NEG = "#4BE3A0", "#FF7A93"


def _paleta(fundo, cartao, elevado, borda, texto, apoio, destaque, sobre, secundaria, brilho):
    return {"fundo": fundo, "cartao": cartao, "elevado": elevado, "borda": borda, "texto": texto, "apoio": apoio,
            "destaque": destaque, "sobre_destaque": sobre, "secundaria": secundaria, "positivo": _POS, "negativo": _NEG, "brilho": brilho}


PALETAS = {
    "oceano": _paleta("#071A33", "#0E2B4D", "#163D69", "#2A5C99", "#EAF4FF", "#A9C6E8", "#38B6FF", "#04121F", "#2F7DE1", ("#1B6FD1", "#38B6FF")),
    "ouro": _paleta("#0A1033", "#141D48", "#1E2B66", "#8A6D1E", "#FFF8E6", "#D3C9A6", "#F2B84B", "#1A1202", "#C9A24B", ("#F2B84B", "#3B4CCA")),
    "esmeralda": _paleta("#06140E", "#0E2619", "#163A27", "#1F6B43", "#E9FBF1", "#A6D6BA", "#2EE59D", "#04140B", "#1FA97A", ("#1FA97A", "#2EE59D")),
    "safira": _paleta("#050A38", "#0F1A66", "#18297F", "#3D63FF", "#F1F5FF", "#C0CAE6", "#D5DDEB", "#0B1230", "#3D63FF", ("#3D63FF", "#D5DDEB")),
    "aurora": _paleta("#0D0A2E", "#1B1452", "#2A2075", "#6A4BE0", "#F5F2FF", "#CDC3F7", "#7DE3FF", "#06121A", "#9B6BFF", ("#9B6BFF", "#2BD4C0")),
    "blackfriday": _paleta("#0B0B10", "#17171F", "#22222E", "#7A6514", "#FFF9E0", "#D9D0A0", "#FFD400", "#1A1500", "#C9A800", ("#FFD400", "#3A3A4A")),
    "natal": _paleta("#0A1F14", "#13301F", "#1D4429", "#B3202A", "#FFF6EA", "#F0D6C6", "#FF6B74", "#2A0508", "#E2B04A", ("#C2242F", "#2E8B57")),
}


# ------------------------------------------------------------------ itens
def _item(pid, kind, nome, desc, raridade, preco, cor, efeito, *, janela=None, evento=None, validade_h=None) -> dict:
    return {"id": pid, "categoria": "personalizacao", "nome": nome, "descricao": desc, "icone": "estrela", "cor": cor, "preco": preco,
            "validade_h": validade_h, "raridade": raridade, "janela": janela, "evento": evento, "efeito": {"kind": kind, **efeito}}


ITENS = [
    # --- temas visuais
    _item("tema_oceano", "tema", "Tema Oceano", "Azul-marinho e azul: o app inteiro no clima do mar.", "raro", 120, "#38B6FF", {"paleta": "oceano"}),
    _item("tema_esmeralda", "tema", "Tema Esmeralda", "Verde sobre tons escuros, calmo e elegante.", "raro", 150, "#2EE59D", {"paleta": "esmeralda"}),
    _item("tema_safira", "tema", "Tema Safira", "Azul intenso com detalhes em prata.", "raro", 180, "#3D63FF", {"paleta": "safira"}),
    _item("tema_ouro", "tema", "Tema Ouro", "Dourado sobre azul-marinho, o visual de quem chegou longe.", "epico", 300, "#F2B84B", {"paleta": "ouro"}),
    _item("tema_aurora", "tema", "Tema Aurora", "Roxo e azul com luzes suaves no fundo.", "lendario", 600, "#9B6BFF", {"paleta": "aurora", "luz": True}),
    # --- molduras (aro em volta do Caramelo no perfil)
    _item("mold_bronze", "moldura", "Moldura Bronze", "Aro bronze no seu perfil.", "comum", 40, "#CD7F32", {"cor": "#CD7F32", "estilo": "solido"}),
    _item("mold_prata", "moldura", "Moldura Prata", "Aro prateado no seu perfil.", "raro", 100, "#C7D0E0", {"cor": "#C7D0E0", "estilo": "solido"}),
    _item("mold_platina", "moldura", "Moldura Platina", "Aro platina com brilho suave.", "epico", 260, "#9FE7F5", {"cor": "#9FE7F5", "estilo": "brilho"}),
    _item("mold_diamante", "moldura", "Moldura Diamante", "Aro cristalino com brilho azul.", "epico", 360, "#6FB6FF", {"cor": "#6FB6FF", "estilo": "brilho"}),
    _item("mold_lend_aurora", "moldura", "Moldura Lendária Aurora", "Aro que muda de cor devagar.", "lendario", 650, "#9B6BFF",
          {"cor": "#9B6BFF", "estilo": "gira", "cores": ["#9B6BFF", "#2BD4C0", "#38B6FF"]}),
    _item("mold_lend_solar", "moldura", "Moldura Lendária Solar", "Aro dourado com brilho que pulsa de leve.", "lendario", 750, "#FFB938",
          {"cor": "#FFB938", "estilo": "pulsa"}),
    # --- visual da batalha (só aparência do gráfico; não muda nada na partida)
    _item("velas_neon", "velas", "Candles Neon", "Ciano e rosa neon nos candles da batalha.", "raro", 120, "#00E5FF", {"alta": "#00E5FF", "baixa": "#FF3DCB"}),
    _item("velas_ouro", "velas", "Candles Ouro e Roxo", "Alta dourada, queda roxa.", "epico", 260, "#FFC83C", {"alta": "#FFC83C", "baixa": "#9B6BFF"}),
    _item("velas_gelo", "velas", "Candles Gelo", "Azul-gelo e branco nos candles.", "raro", 110, "#9FE7F5", {"alta": "#9FE7F5", "baixa": "#E8EEFF"}),
    _item("velas_retro", "velas", "Candles Retrô", "Verde e laranja de terminal antigo.", "comum", 50, "#39FF14", {"alta": "#39FF14", "baixa": "#FF8C1A"}),
    _item("fbat_cidade", "fundo_batalha", "Fundo Aurora", "Cortinas de luz azul e roxa no céu, com o meio limpo para os candles.", "raro", 140, "#3FD0FF", {"de": "#04142E", "para": "#020817", "img": "fbat_cidade"}),
    _item("fbat_espaco", "fundo_batalha", "Fundo Espaço", "Nebulosa roxa e um planeta no canto.", "raro", 160, "#5B3DFF", {"de": "#1A0B3D", "para": "#02010A", "img": "fbat_espaco"}),
    _item("fbat_wallstreet", "fundo_batalha", "Fundo Chuva de Ouro", "Poeira de ouro na noite azul, com o meio limpo para os candles.", "epico", 300, "#F2B84B", {"de": "#081233", "para": "#03081C", "img": "fbat_wallstreet"}),
    _item("fbat_vulcao", "fundo_batalha", "Fundo Vulcão", "Lava e brasas para batalhas quentes.", "epico", 340, "#FF5A36", {"de": "#3D0A05", "para": "#0D0202", "img": "fbat_vulcao"}),
    _item("fbat_arena", "fundo_batalha", "Fundo Ouro e Gelo", "De um lado o ouro do touro, do outro o gelo do urso.", "lendario", 600, "#FFC83C", {"de": "#060D26", "para": "#02040F", "img": "fbat_arena"}),
    # --- golpes: a animação que o adversário vê quando a pessoa ativa um setup (quem não tem nenhum usa a Energia, de graça)
    _item("golpe_touro", "golpe", "Investida do Touro", "Um touro de ouro nasce do gráfico e avança contra a tela do adversário.", "lendario", 450, "#FFC23E", {"golpe": "touro"}),
    _item("golpe_urso", "golpe", "Patada do Urso", "Um urso de gelo sai dos cristais e acerta a tela do adversário.", "lendario", 450, "#7FD4FF", {"golpe": "urso"}),
    {**_item("golpe_foguete", "golpe", "Foguete para a Lua", "Você decola no foguete e acerta a lua.", "lendario", 450, "#FF9A3C", {"golpe": "foguete"}), "so_em": {"texto": "Combo Rumo à Lua", "como": "vem no combo Rumo à Lua, na Loja"}},
    {**_item("golpe_sino", "golpe", "Sino da Bolsa", "O sino do pregão toca e a onda de som atravessa a tela.", "lendario", 750, "#FFD45E", {"golpe": "sino"}), "so_em": {"texto": "Cofre Lendário", "como": "sai do Cofre Lendário"}},
    {**_item("golpe_baleia", "golpe", "Salto da Baleia", "Uma baleia gigante salta do ouro líquido e a onda cobre a tela do adversário.", "lendario", 900, "#4F8FE0", {"golpe": "baleia"}), "so_liga": "Baleia"},
    # --- comemorações: o personagem de quem venceu, no pódio, nos dois celulares (quem não tem nenhuma usa os Punhos no Alto, de graça)
    _item("com_grafico", "comemoracao", "Rumo ao Topo", "O gráfico sobe em degraus e leva você para o alto.", "epico", 350, "#2BC873", {"comemoracao": "grafico"}),
    _item("com_danca", "comemoracao", "Dança do Trader", "Você dança na batida, com os candles pulando atrás.", "epico", 400, "#B66BFF", {"comemoracao": "danca"}),
    _item("com_dinheiro", "comemoracao", "Chuva de Dinheiro", "Você pula de braços abertos enquanto chovem notas de T$.", "lendario", 450, "#4FC07A", {"comemoracao": "dinheiro"}),
    _item("com_estatua", "comemoracao", "Estátua de Ouro", "Você vira uma estátua de ouro, dos pés à cabeça.", "lendario", 600, "#FFC23E", {"comemoracao": "estatua"}),
    {**_item("com_trono", "comemoracao", "Trono de Ouro", "Um trono de ouro cai no pódio, você senta e a coroa de louros desce na sua cabeça.", "lendario", 900, "#9B4DFF", {"comemoracao": "trono"}), "so_em": {"texto": "Pass Premium", "como": "vem com o Pass Premium"}},
    # --- fundos do cartão de perfil
    _item("fundo_noite", "fundo", "Fundo Noite Azul", "Degradê azul-noite no seu cartão de perfil.", "comum", 50, "#2F7DE1",
          {"de": "#17306B", "para": "#0B1233"}),
    _item("fundo_floresta", "fundo", "Fundo Floresta", "Degradê verde-escuro no seu cartão de perfil.", "raro", 110, "#2EE59D",
          {"de": "#14573A", "para": "#071A12"}),
    _item("fundo_aurora", "fundo", "Fundo Aurora", "Degradê roxo e azul com luz no canto.", "epico", 280, "#9B6BFF",
          {"de": "#4B34A8", "para": "#101A52", "luz": "#2BD4C0"}),
    # --- efeitos de celebração (cores e formato do confete)
    _item("fx_nivel_estrelas", "efeito_nivel", "Subida de nível: Chuva de estrelas", "Estrelas douradas ao subir de nível.", "raro", 140, "#FFD66B",
          {"formas": "estrela", "cores": ["#FFD66B", "#FFF1B8", "#F2B84B"]}),
    _item("fx_nivel_neon", "efeito_nivel", "Subida de nível: Neon", "Faíscas neon ao subir de nível.", "epico", 300, "#7DE3FF",
          {"formas": "bolha", "cores": ["#7DE3FF", "#B06BFF", "#2BD4C0"]}),
    _item("fx_conquista_fogos", "efeito_conquista", "Conquista: Fogos", "Cores de fogos de artifício nas suas conquistas.", "raro", 150, "#FF6B8A",
          {"formas": "bolha", "cores": ["#FF6B8A", "#FFD66B", "#7DE3FF", "#3DDC97"]}),
    _item("fx_conquista_ouro", "efeito_conquista", "Conquista: Chuva de ouro", "Chuva dourada nas suas conquistas.", "epico", 320, "#F2B84B",
          {"formas": "estrela", "cores": ["#F2B84B", "#FFD66B", "#FFF1B8"]}),
    # --- efeito de abertura de baú (cores dos brilhos ao abrir)
    _item("fx_bau_dourado", "efeito_bau", "Cofre: Brilho dourado", "Brilhos dourados ao abrir cofres.", "raro", 140, "#FFD66B",
          {"formas": "estrela", "cores": ["#FFD66B", "#FFF1B8", "#F2B84B"]}),
    _item("fx_bau_cristal", "efeito_bau", "Cofre: Cristal", "Faíscas de cristal ao abrir cofres.", "epico", 300, "#7DE3FF",
          {"formas": "bolha", "cores": ["#7DE3FF", "#B8F1FF", "#9B6BFF"]}),
    # --- proteção de ofensiva (benefício de 7 dias: perdoa 1 dia sem estudo; o registro da janela é feito na compra, em jornada.registrar_escudo)
    {**_item("escudo_ofensiva", "escudo", "Escudo de ofensiva", "Perdoa 1 dia sem estudo nos 7 dias seguintes à compra, sem zerar a sequência.", "comum", 70, "#3DDC97",
             {}, validade_h=168), "icone": "escudo"},
    # --- selos decorativos (aparecem ao lado do nome no perfil)
    _item("selo_cometa", "selo", "Selo Cometa", "Um cometa ao lado do seu nome.", "raro", 130, "#7DE3FF", {"emoji": "☄️"}),
    _item("selo_coroa", "selo", "Selo Coroa", "Uma coroa ao lado do seu nome.", "epico", 340, "#FFB938", {"emoji": "👑"}),
]

# Itens de data comemorativa: só COMPRÁVEIS na janela; depois de comprados ficam para sempre.
ITENS_SAZONAIS = [
    _item("tema_natal", "tema", "Tema Natal", "Verde e vermelho de Natal, só na temporada.", "epico", 320, "#FF6B74", {"paleta": "natal"},
          janela=("12-01", "01-06"), evento="Natal"),
    _item("mold_natal", "moldura", "Moldura de Natal", "Aro festivo vermelho e verde.", "raro", 140, "#FF6B74",
          {"cor": "#FF6B74", "estilo": "gira", "cores": ["#FF6B74", "#2E8B57", "#E2B04A"]}, janela=("12-01", "01-06"), evento="Natal"),
    _item("fundo_natal", "fundo", "Fundo de Natal", "Degradê verde e vermelho no cartão de perfil.", "raro", 120, "#2E8B57",
          {"de": "#1B5E3A", "para": "#3D0B12", "luz": "#E2B04A"}, janela=("12-01", "01-06"), evento="Natal"),
]
ITENS_SAZONAIS += [
    _item("tema_blackfriday", "tema", "Tema Black Friday", "Preto e amarelo-ouro, só na semana da Black Friday.", "epico", 300, "#FFD400",
          {"paleta": "blackfriday"}, janela=("11-20", "11-30"), evento="Black Friday"),
    _item("mold_blackfriday", "moldura", "Moldura Black Friday", "Aro amarelo-ouro com brilho que pulsa.", "raro", 140, "#FFD400",
          {"cor": "#FFD400", "estilo": "pulsa"}, janela=("11-20", "11-30"), evento="Black Friday"),
    _item("fx_bau_blackfriday", "efeito_bau", "Cofre: Black Friday", "Brilhos amarelo-ouro ao abrir cofres, só na temporada.", "raro", 160, "#FFD400",
          {"formas": "estrela", "cores": ["#FFD400", "#FFFFFF", "#F2B84B"]}, janela=("11-20", "11-30"), evento="Black Friday"),
]



def _itens_avatar() -> list[dict]:
    """Peças pagas do personagem (personagem.py) viram itens da Loja: id "av_<campo>_<peça>". Comprar libera a peça no editor."""
    import personagem as PG
    out = []
    fontes = [(campo, cat["nome"], cat["pecas"]) for campo, cat in PG.CATALOGO.items()] + [(c, n, list(PG._ids(c).values())) for c, n in (("cor_cabelo", "Cor do cabelo"), ("fundo", "Fundo do avatar"))]
    for campo, nome_cat, pecas in fontes:
        for p in pecas:
            if p["preco_tc"]:
                rar = "lendario" if p["preco_tc"] >= 450 else "epico" if p["preco_tc"] >= 220 else "raro" if p["preco_tc"] >= 80 else "comum"
                out.append(_item(f"av_{campo}_{p['id']}", "avatar", p["nome"], f"Item para o seu avatar ({nome_cat}).", rar, p["preco_tc"],
                                 RARIDADES[rar]["cor"], {"campo": campo, "peca": p["id"]}))
                out[-1].update(so_liga=p.get("so_liga"), so_em=p.get("so_em"))
    return out


ITENS_AVATAR = _itens_avatar()
ITENS_LIGA = [i for i in ITENS_AVATAR if i["so_liga"]]       # só se ganham no caminho da liga: não se vendem nem saem de cofre ou do Passe
ITENS_PASSE = [i for i in ITENS_AVATAR if i["so_em"]]        # a jaqueta dourada: só de quem tem ou já teve o Pass Premium
ITENS_AVATAR = [i for i in ITENS_AVATAR if not i["so_liga"] and not i["so_em"]]
# Tema visual e moldura saíram do jogo (decisão do dono): continuam no código para quem já tem, mas não são vendidos.
RETIRADOS = {"tema", "moldura"}
ITENS = [i for i in ITENS if i["efeito"]["kind"] not in RETIRADOS]
ITENS_SAZONAIS = [i for i in ITENS_SAZONAIS if i["efeito"]["kind"] not in RETIRADOS]
TODOS = ITENS + ITENS_SAZONAIS + ITENS_AVATAR + ITENS_LIGA + ITENS_PASSE
POR_ID = {i["id"]: i for i in TODOS}


# ------------------------------------------------------------------ combos
# Sempre 3 itens que combinam, por cerca de 30% a menos.
COMBOS = [
    {"id": "combo_primeiro", "nome": "Primeiro Trade", "preco": 195, "itens": ["av_chapeu_bone", "av_oculos_oc_3d", "velas_retro"]},
    {"id": "combo_gelo", "nome": "Urso no Gelo", "preco": 430, "itens": ["av_cenario_urso", "av_chapeu_urso", "velas_gelo"]},
    {"id": "combo_neon", "nome": "Trader Neon", "preco": 365, "itens": ["av_cenario_neon", "av_chapeu_headset", "velas_neon"]},
    {"id": "combo_touro", "nome": "Touro em Fúria", "preco": 590, "itens": ["av_cenario_touro", "av_chapeu_touro", "fbat_vulcao"]},
    {"id": "combo_lua", "nome": "Rumo à Lua", "preco": 600, "itens": ["golpe_foguete", "av_cenario_lua", "fbat_espaco"]},
    {"id": "combo_magnata", "nome": "Magnata", "preco": 565, "itens": ["av_chapeu_cartola", "fbat_wallstreet", "velas_ouro"]},
]


def combo(cid: str) -> dict | None:
    return next((c for c in COMBOS if c["id"] == cid), None)


def preco_combo(c: dict, tem: set) -> dict:
    """O que falta do combo e quanto custa só isso, com o mesmo desconto: {"faltam": [ids], "de": soma normal, "preco"}."""
    soma = lambda ids: sum(POR_ID[i]["preco"] for i in ids)
    faltam = [i for i in c["itens"] if i not in tem]
    de = soma(faltam)
    return {"faltam": faltam, "de": de, "preco": c["preco"] if len(faltam) == len(c["itens"]) else round(c["preco"] * de / soma(c["itens"]))}


# ------------------------------------------------------------------ regras puras
def _md(d: date) -> str:
    return f"{d.month:02d}-{d.day:02d}"


def na_janela(item: dict, hoje: date) -> bool:
    """True se o item pode ser COMPRADO hoje. Sem janela, sempre. A janela pode atravessar o ano (12-01 a 01-06)."""
    j = item.get("janela")
    if not j:
        return True
    a, b, h = j[0], j[1], _md(hoje)
    return (a <= h <= b) if a <= b else (h >= a or h <= b)


def texto_janela(item: dict) -> str:
    j = item.get("janela")
    if not j:
        return ""
    f = lambda s: f"{s[3:]}/{s[:2]}"
    return f"{item.get('evento') or 'Temporada'}: {f(j[0])} a {f(j[1])}"


def validar() -> list[str]:
    """Problemas do catálogo (lista vazia = ok). Usada nos testes para que um item novo mal feito não passe despercebido."""
    erros, vistos = [], set()
    for i in TODOS:
        pid, ef = i["id"], i["efeito"]
        if pid in vistos:
            erros.append(f"{pid}: id repetido")
        vistos.add(pid)
        if ef["kind"] not in FAMILIAS:
            erros.append(f"{pid}: tipo desconhecido {ef['kind']}")
        r = RARIDADES.get(i["raridade"])
        if not r:
            erros.append(f"{pid}: raridade inválida")
        elif not (r["faixa"][0] <= i["preco"] <= r["faixa"][1]):
            erros.append(f"{pid}: preço {i['preco']} fora da faixa de {i['raridade']}")
        if ef["kind"] == "tema" and ef.get("paleta") not in PALETAS:
            erros.append(f"{pid}: paleta inexistente")
    for c in COMBOS:
        fora = [i for i in c["itens"] if i not in POR_ID]
        if fora or len(c["itens"]) < 2 or c["preco"] >= sum(POR_ID[i]["preco"] for i in c["itens"] if i in POR_ID):
            erros.append(f"{c['id']}: combo inválido {fora}")
    return erros
