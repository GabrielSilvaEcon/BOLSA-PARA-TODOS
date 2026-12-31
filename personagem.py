"""Criador de personagem (avatar humano em camadas 2D). Lógica PURA: catálogo de peças, validação e normalização da configuração.

O que se guarda é a CONFIGURAÇÃO (ids das peças e cores), nunca uma imagem: o app monta o personagem em camadas a partir dela,
de frente. A configuração mora no documento do perfil (perfis.py, campo "personagem"), sem tabela nova.

Catálogo: cada categoria tem peças {id, nome, preco_tc, disponivel}. preco_tc = 0 é grátis: só o avatar básico com que a conta começa. Peças com preço ficam
prontas para a Loja (TickerCoins): o servidor só aceita uma peça paga se ela estiver na lista de peças compradas da conta.
Para adicionar uma peça nova: incluir aqui + o desenho SVG em app/assets/personagem/adventurer.json.
"""
from __future__ import annotations

from datetime import datetime, timezone

VERSAO = 2
ANGULOS = ("frente",)
LANCAMENTO = "2026-12-14"                 # contas criadas a partir desta data precisam criar o personagem no primeiro acesso


def _p(id_, nome, preco=0, disponivel=True):
    return {"id": id_, "nome": nome, "preco_tc": preco, "disponivel": disponivel}


# Estilo "Adventurer" (Lisa Wischofsky, licença CC BY 4.0: crédito obrigatório na tela Sobre do app). As peças em SVG ficam em
# app/assets/personagem/adventurer.json (gerado por tools/exportar_adventurer.mjs). Ids = nomes das peças do pacote (estáveis).
# Cores: valores hex (o app pinta a pele e o cabelo). Peças: ids estáveis (nunca renomear: ficam gravados nos perfis).
PELES = [("pele1", "Clara", "#F6D7C3"), ("pele2", "Clara rosada", "#F2D3B1"), ("pele3", "Média", "#ECAD80"), ("pele4", "Morena clara", "#D49A6A"),
         ("pele5", "Morena", "#B87445"), ("pele6", "Marrom", "#9E5622"), ("pele7", "Marrom escura", "#763900"), ("pele8", "Retinta", "#4A2A18")]
CORES_CABELO = [("preto", "Preto", "#0E0E0E"), ("castanho_esc", "Castanho escuro", "#562306"), ("castanho", "Castanho", "#6A4E35"),
                ("castanho_cl", "Castanho claro", "#796A45"), ("ruivo", "Ruivo", "#CB6820"), ("ruivo_esc", "Ruivo escuro", "#AC6511"),
                ("vermelho", "Vermelho", "#AB2A18"), ("loiro_esc", "Loiro escuro", "#B9A05F"), ("loiro", "Loiro", "#E5D7A3"),
                ("grisalho", "Grisalho", "#AFAFAF"), ("verde", "Verde", "#3EAC2C"), ("azul", "Azul", "#85C2C6"), ("rosa", "Rosa", "#DBA3BE"),
                ("roxo", "Roxo", "#592454"), ("platinado", "Platinado", "#F2EFE6"), ("azul_eletrico", "Azul elétrico", "#1F6FE5"),
                ("rosa_choque", "Rosa-choque", "#E8387A"), ("laranja_neon", "Laranja neon", "#FF7A1A"), ("turquesa", "Turquesa", "#18C7B5")]
# Fundo do círculo atrás do rosto. "auto" (grátis) = o fundo de cada tela, e já faz o rosto aparecer bem em qualquer tom de pele; as cores são pagas. No "auto", nas
# peles escuras ele vira azul-claro, para o rosto não sumir.
FUNDOS = [("auto", "Automático", "#D9AA50"), ("ouro", "Ouro", "#DDAE50"), ("ceu", "Azul-claro", "#7CC8F5"), ("gelo", "Gelo", "#DCE6F0"), ("alta", "Verde alta", "#4CC47E"),
          ("baixa", "Vermelho baixa", "#EB6A60"), ("laranja", "Laranja", "#FFA04D"), ("sol", "Amarelo", "#FFD95A"), ("menta", "Menta", "#8FE8D0"),
          ("rosa", "Rosa", "#FF9FC6"), ("roxo", "Roxo", "#A77BEA"), ("noite", "Azul-noite", "#1C3A66"), ("grafite", "Grafite", "#4A5263")]
PELES_ESCURAS = {"pele6", "pele7", "pele8"}

# Olhos e bocas exagerados demais (caretas) ficam de fora do editor.
_OLHOS_FORA = {"variant08", "variant23"}
_BOCAS_FORA = {"variant07", "variant10", "variant11", "variant13", "variant14", "variant15", "variant18", "variant24", "variant26",
               "variant27", "variant28"}
_CABELOS = ([f"short{i:02d}" for i in range(1, 20)] + [f"long{i:02d}" for i in range(1, 27)])


# Avatar básico (decisão do dono): a conta nova começa com pouco e o resto é vendido na Loja (TickerCoins) ou vem em cofre, liga e Passe.
# Todos os tons de pele são sempre grátis, e há cabelo básico liso e crespo: aparência natural de ninguém depende de pagar.
CABELOS_BASICOS = {"careca", "short01", "short04", "short14", "short17", "long01", "long07", "long10"}
CORES_BASICAS = {"preto", "castanho_esc", "castanho", "loiro", "ruivo"}
ROSTO_BASICO = {"olhos": {"variant01", "variant07", "variant12", "variant24"}, "sobrancelhas": {"variant03", "variant09", "variant10"},
                "boca": {"variant01", "variant02", "variant09", "variant23"}}
PRECO_SIMPLES = {"cabelo": 70, "cor_cabelo": 50, "olhos": 50, "sobrancelhas": 40, "boca": 50, "fundo": 40}
CABELOS_RAROS = {"short03", "short09", "long05", "long09", "long14", "long15", "long22", "long24", "long26"}           # 120 TC
CABELOS_EPICOS = {"short15", "short16", "short18", "long03", "long06", "long08", "long16", "long17", "long19", "long20", "long23"}  # 250 TC
CORES_PAGAS = {"verde": 100, "azul": 100, "rosa": 100, "roxo": 100, "vermelho": 100, "platinado": 100, "azul_eletrico": 100, "rosa_choque": 100, "laranja_neon": 100, "turquesa": 100}                                         # cores fantasia
OCULOS_PAGOS = {"variant01": 60, "variant04": 60, "variant03": 80, "variant05": 80}
BRINCOS_PAGOS = {"variant01": 60, "variant02": 60, "variant04": 60, "variant03": 80, "variant05": 80, "variant06": 80}


def _preco_cabelo(c):
    return 250 if c in CABELOS_EPICOS else 120 if c in CABELOS_RAROS else 0 if c in CABELOS_BASICOS else PRECO_SIMPLES["cabelo"]


# Nome de cada peça, como aparece embaixo dela no editor e na Loja.
NOMES_CABELO = {
    "short01": "Curto liso", "short02": "Franja", "short03": "Cacheado", "short04": "Social", "short05": "Coque", "short06": "Franjão", "short07": "Ondulado",
    "short08": "Bagunçado", "short09": "Topete solto", "short10": "Repartido", "short11": "Topete", "short12": "Tufo", "short13": "Ralo", "short14": "Curtinho",
    "short15": "Moicano", "short16": "Espetado", "short17": "Crespo", "short18": "Dreads curtos", "short19": "Raspado",
    "long01": "Chanel", "long02": "Chanel solto", "long03": "Flores coloridas", "long04": "Desfiado", "long05": "Comprido liso", "long06": "Ondas longas",
    "long07": "Franja reta", "long08": "Coroa de flores", "long09": "Comprido solto", "long10": "Coque alto", "long11": "Coque e franja", "long12": "Meio preso",
    "long13": "Dois coques", "long14": "Marias baixas", "long15": "Maria-chiquinha", "long16": "Trança", "long17": "Cachos de lado", "long18": "Flor no cabelo",
    "long19": "Rabo de cavalo", "long20": "Franja no rosto", "long21": "Repicado", "long22": "Volumoso", "long23": "Coques redondos", "long24": "Ondas curtas",
    "long25": "Joãozinho", "long26": "Chanel desfiado"}
NOMES_OLHOS = {1: "Cílios abertos", 2: "Olhar de lado", 3: "Curiosos", 4: "Sonolentos", 5: "Cílios baixos", 6: "Cílios longos", 7: "Amendoados", 9: "Arregalados",
               10: "Desconfiados", 11: "Firmes", 12: "Atentos", 13: "Espertos", 14: "Semicerrados", 15: "Preocupados", 16: "Cansados", 17: "Sérios",
               18: "Entediados", 19: "Sorrindo", 20: "Fechados", 21: "Piscada", 22: "Piscadela", 24: "Redondos", 25: "Distraídos", 26: "Surpresos"}
NOMES_SOBRANCELHAS = {1: "Grossa brava", 2: "Brava", 3: "Reta", 4: "Monocelha", 5: "Pontinhos", 6: "Fininha", 7: "Preocupada", 8: "Levantada", 9: "Arqueada",
                      10: "Suave", 11: "Surpresa", 12: "Desconfiada", 13: "Com falha", 14: "Rala", 15: "Curtinha"}
NOMES_BOCA = {1: "Sorriso aberto", 2: "Sorriso leve", 3: "Espanto", 4: "Torta", 5: "Sorriso e batom", 6: "Batom", 8: "Biquinho", 9: "Séria", 12: "Língua de lado",
              16: "Língua de fora", 17: "Beijo", 19: "Ondulada", 20: "Assobio", 21: "Boquinha", 22: "Dentes", 23: "Sorrisão", 25: "Gargalhada", 29: "Bico",
              30: "Risada"}
NOMES_OCULOS = {1: "Escuros", 2: "Armação grossa", 3: "De leitura", 4: "Redondos", 5: "Meia armação"}
NOMES_BRINCO = {1: "Argola", 2: "Pérola", 3: "Três pontos", 4: "Duplo", 5: "Cartilagem", 6: "Ponto"}


def _var(campo, n, fora, nomes):
    return [_p(v, nomes[i], preco=0 if v in ROSTO_BASICO[campo] else PRECO_SIMPLES[campo]) for i in range(1, n + 1) if (v := f"variant{i:02d}") not in fora]


def _preco_cor(campo, c):
    """Pele é sempre grátis; no cabelo, as cores básicas; no fundo, só o automático."""
    if campo == "cor_cabelo":
        return 0 if c in CORES_BASICAS else CORES_PAGAS.get(c, PRECO_SIMPLES["cor_cabelo"])
    return PRECO_SIMPLES["fundo"] if campo == "fundo" and c != "auto" else 0


# Cenários que só se ganham ao entrar numa liga (caminho_liga.py), nunca na Loja: {id: nome da liga}. O preço deles só define a raridade.
SO_LIGA = {"liga_atum": "Atum", "liga_espada": "Peixe-Espada", "liga_tubarao": "Tubarão", "liga_orca": "Orca", "liga_baleia": "Baleia"}
# Peças de cabeça que só se ganham na liga de mesmo nome (caminho_liga.py): (id, nome, preço que define a raridade, liga). São arte em
# app/assets/personagem/<id>.webp (e <id>_fundo.webp, atrás da cabeça); as medidas ficam nos grupos "liga_*" do adventurer.json.
CABECAS_LIGA = [("liga_sardinha", "Boné da Sardinha", 150, "Sardinha"), ("liga_atum", "Quepe do Atum", 200, "Atum"), ("liga_espada", "Elmo do Peixe-Espada", 200, "Peixe-Espada"),
                ("liga_tubarao", "Capuz do Tubarão", 350, "Tubarão"), ("liga_orca", "Capuz da Orca", 400, "Orca"), ("liga_baleia", "Coroa da Baleia", 900, "Baleia")]


def como_ganha_liga(liga: str) -> str:
    """Todo mundo começa na Sardinha: a peça dela vem no primeiro prêmio do caminho (100 troféus)."""
    return "junte 100 troféus" if liga == "Sardinha" else f"chegue à Liga {liga}"


# Cenários do perfil por coleção: (id, nome, preço em TC). As coleções aparecem nesta ordem em Minha Coleção.
CENARIOS = {
    "Culturas do mundo": [("brasil", "Brasil", 250), ("portugal", "Portugal", 250), ("africa", "África", 250), ("inglaterra", "Inglaterra", 250),
                          ("eua", "Estados Unidos", 250), ("mexico", "México", 250), ("italia", "Itália", 250), ("india", "Índia", 250)],
    "Lifestyle": [("setup", "Setup gamer", 250), ("churrasco", "Churrasco na laje", 250), ("academia", "Academia", 250), ("garagem", "Garagem dos sonhos", 250)],
    "Mercado": [("alta", "Mercado em alta", 0), ("calmo", "Mercado calmo", 100), ("touro", "Touro dourado", 250), ("urso", "Urso no gelo", 250), ("lua", "Rumo à Lua", 250),
                ("centro", "Centro financeiro", 150), ("moedas", "Chuva de moedas", 150), ("neon", "Neon", 150)],
    "Arenas das ligas": [("liga_atum", "Arena do Atum", 200), ("liga_espada", "Arena do Peixe-Espada", 200), ("liga_tubarao", "Arena do Tubarão", 350),
                         ("liga_orca", "Arena da Orca", 400), ("liga_baleia", "Arena da Baleia", 900)],
    "Anime": [("noite_anime", "Noite na cidade", 250), ("samurai", "Templo do samurai", 250)],
}
COLECOES = tuple(CENARIOS)

CATALOGO: dict[str, dict] = {
    "cabelo": {"nome": "Cabelo", "pecas": [_p("careca", "Careca")] + [_p(c, NOMES_CABELO[c], preco=_preco_cabelo(c)) for c in _CABELOS]},
    "olhos": {"nome": "Olhos", "pecas": _var("olhos", 26, _OLHOS_FORA, NOMES_OLHOS)},
    "sobrancelhas": {"nome": "Sobrancelhas", "pecas": _var("sobrancelhas", 15, (), NOMES_SOBRANCELHAS)},
    "boca": {"nome": "Boca", "pecas": _var("boca", 30, _BOCAS_FORA, NOMES_BOCA)},
    "detalhe": {"nome": "Detalhes", "pecas": [_p("nenhum", "Nenhum"), _p("mustache", "Bigode", preco=40), _p("blush", "Bochecha rosada", preco=40),
                                              _p("birthmark", "Pinta", preco=40), _p("freckles", "Sardas", preco=40), _p("det_curativo", "Curativo", preco=40), _p("det_coracao", "Coração", preco=40), _p("det_suor", "Suando frio", preco=40),
                                              _p("det_olheiras", "Olheiras", preco=40), _p("det_cicatriz", "Cicatriz", preco=80), _p("det_pintura", "Alta e baixa", preco=80)]},
    "barba": {"nome": "Barba", "pecas": [_p("nenhum", "Sem barba"), _p("barba_rala", "Por fazer"), _p("barba_cavanhaque", "Cavanhaque", preco=60), _p("barba_fino", "Bigode fino", preco=60),
                                          _p("barba_costeleta", "Costeleta", preco=60), _p("barba_cheia", "Barba cheia", preco=120), _p("barba_imperial", "Bigode imperial", preco=120),
                                          _p("barba_viking", "Barba viking", preco=250)]},
    "oculos": {"nome": "Óculos", "pecas": [_p("nenhum", "Sem óculos")] + [_p(f"variant0{i}", NOMES_OCULOS[i], preco=OCULOS_PAGOS.get(f"variant0{i}", 0)) for i in range(1, 6)]
               + [_p("oc_aviador", "Aviador", preco=80), _p("oc_3d", "Óculos 3D", preco=80), _p("oc_coracao", "Corações", preco=80), _p("oc_estrela", "Estrelas", preco=80),
                  _p("oc_tapa_olho", "Tapa-olho", preco=80), _p("oc_monoculo", "Monóculo", preco=150), _p("oc_pixel", "Pixel", preco=150), _p("oc_visor", "Visor de trader", preco=250)]},
    # Itens da Loja (desenhados para o TickerHunters no traço do Adventurer; grupo "loja" do adventurer.json)
    "chapeu": {"nome": "Cabeça", "pecas": [_p("nenhum", "Nada"), _p("bandana", "Bandana", preco=150), _p("bone", "Boné TH", preco=150),
                                            _p("touca", "Touca", preco=150), _p("headset", "Headset gamer", preco=250), _p("coroa", "Coroa de campeão", preco=500),
                                            _p("viseira", "Viseira", preco=150), _p("cowboy", "Chapéu de cowboy", preco=150), _p("capelo", "Formatura", preco=150), _p("noel", "Gorro de Natal", preco=150),
                                            _p("touro", "Chifres de touro", preco=250), _p("urso", "Gorro de urso", preco=250), _p("cartola", "Cartola", preco=250), _p("louros", "Louros de ouro", preco=250),
                                            _p("viking", "Capacete viking", preco=250), _p("mago", "Chapéu de mago", preco=250), _p("aureola", "Auréola", preco=250)]
               + [{**_p(i, n, preco=t), "so_liga": l} for i, n, t, l in CABECAS_LIGA]},
    # Cenário atrás do avatar no perfil. "alta" e "calmo" o app desenha; os outros são arte em app/assets/perfil/cenario_<id>.webp.
    "cenario": {"nome": "Cenário do perfil", "pecas": [{**_p(i, n, preco=t), "colecao": c, "so_liga": SO_LIGA.get(i)} for c, xs in CENARIOS.items() for i, n, t in xs]},
    "piercing": {"nome": "Piercing", "pecas": [_p("nenhum", "Sem piercing"), _p("piercing", "Completo", preco=100), _p("pi_sobrancelha", "Sobrancelha", preco=80),
                                                 _p("pi_labio", "Lábio", preco=80), _p("pi_nariz", "Nariz", preco=80)]},
    "brinco": {"nome": "Brincos", "pecas": [_p("nenhum", "Sem brinco")] + [_p(f"variant0{i}", NOMES_BRINCO[i], preco=BRINCOS_PAGOS.get(f"variant0{i}", 0)) for i in range(1, 7)]
               + [_p("br_argolao", "Argolão", preco=80), _p("br_raio", "Raio", preco=80), _p("br_barras", "Alta e baixa", preco=120), _p("br_diamante", "Diamante", preco=250)]},
}
# Cores do uniforme (jaqueta com luvas, calça e tênis). Só a original é grátis (decisão do dono). O app pinta com as cores de app/lib/uniforme.dart.
_TONS = {"jaqueta": ("Jaqueta", 120, (("vermelho", "vermelha"), ("verde", "verde"), ("roxo", "roxa"), ("rosa", "rosa"), ("laranja", "laranja"), ("turquesa", "turquesa"), ("preto", "preta"), ("branco", "branca"))),
         "calca": ("Calça", 80, (("marinho", "azul-marinho"), ("cinza", "cinza"), ("caqui", "cáqui"), ("vinho", "vinho"), ("roxo", "roxa"), ("verde", "verde-musgo"), ("branco", "branca"))),
         "tenis": ("Tênis", 80, (("vermelho", "vermelho"), ("azul", "azul"), ("verde", "verde"), ("rosa", "rosa"), ("laranja", "laranja"), ("ouro", "dourado"), ("preto", "preto")))}
UNIFORME = tuple(_TONS)
for _c, (_nome, _preco, _tons) in _TONS.items():
    CATALOGO[_c] = {"nome": _nome, "pecas": [_p("original", "Original")] + [_p(i, f"{_nome} {n}", preco=_preco) for i, n in _tons]}
# A jaqueta de quem tem ou já teve o Passe Premium (api/main.py, _pecas_do_passe): nunca se vende nem sai de cofre. O preço só define a raridade.
CATALOGO["jaqueta"]["pecas"].append({**_p("ouro", "Jaqueta dourada", preco=900), "so_em": {"texto": "Pass Premium", "como": "vem com o Pass Premium"}})
# O corpo que aparece na busca, no resultado e nos golpes. Escolher é grátis: aparência de ninguém depende de pagar.
CATALOGO["corpo"] = {"nome": "Corpo", "pecas": [_p("masculino", "Masculino"), _p("feminino", "Feminino")]}
CORES: dict[str, list] = {"pele": PELES, "cor_cabelo": CORES_CABELO, "fundo": FUNDOS}
# ordem das abas no editor (cores ficam junto da peça que tingem)
ABAS = [("pele", "Pele"), ("fundo", "Fundo"), ("cabelo", "Cabelo"), ("cor_cabelo", "Cor do cabelo"), ("olhos", "Olhos"), ("sobrancelhas", "Sobrancelhas"),
        ("boca", "Boca"), ("detalhe", "Detalhes"), ("oculos", "Óculos"), ("barba", "Barba"), ("brinco", "Brincos"), ("chapeu", "Cabeça"), ("piercing", "Piercing"), ("cenario", "Cenário"),
        ("corpo", "Corpo"), ("jaqueta", "Jaqueta"), ("calca", "Calça"), ("tenis", "Tênis")]

PADRAO = {"v": VERSAO, "pele": "pele3", "cabelo": "short04", "cor_cabelo": "castanho_esc", "olhos": "variant12", "sobrancelhas": "variant03",
          "boca": "variant23", "detalhe": "nenhum", "oculos": "nenhum", "brinco": "nenhum", "chapeu": "nenhum", "piercing": "nenhum",
          "barba": "nenhum", "fundo": "auto", "cenario": "alta",
          "corpo": "masculino", "jaqueta": "original", "calca": "original", "tenis": "original"}
CAMPOS = tuple(k for k in PADRAO if k != "v")


class ErroPersonagem(ValueError):
    pass


def _ids(campo: str) -> dict:
    if campo in CORES:
        return {c[0]: {"id": c[0], "nome": c[1], "cor": c[2], "preco_tc": _preco_cor(campo, c[0]), "disponivel": True}
                for c in CORES[campo]}
    return {p["id"]: p for p in CATALOGO[campo]["pecas"]}


def normalizar(cfg) -> dict | None:
    """Configuração gravada → configuração válida (campo desconhecido ou peça removida volta ao padrão). None se não houver personagem."""
    if not isinstance(cfg, dict) or not cfg:
        return None
    out = dict(PADRAO)
    for k in CAMPOS:
        v = str(cfg.get(k) or "")
        if v in _ids(k):
            out[k] = v
    return out


def liberadas(compradas: set[str] | None, atual) -> set[str]:
    """Peças que a pessoa pode usar: as compradas + as que já estão no avatar dela (quem usava uma peça antes de ela virar paga continua com ela)."""
    out = set(compradas or ())
    a = normalizar(atual)
    if a:
        out |= {f"{k}:{a[k]}" for k in CAMPOS}
    return out


def validar(cfg, compradas: set[str] | None = None) -> dict:
    """Configuração enviada pelo editor. Recusa peça inexistente, indisponível ou paga e não comprada (`compradas` = {"categoria:id"})."""
    if not isinstance(cfg, dict):
        raise ErroPersonagem("Configuração do personagem inválida.")
    compradas = compradas or set()
    out = {"v": VERSAO}
    for k in CAMPOS:
        v = str(cfg.get(k) or PADRAO[k])
        p = _ids(k).get(v)
        if not p:
            raise ErroPersonagem("Escolha uma das opções disponíveis.")
        if p["preco_tc"] and f"{k}:{v}" not in compradas:
            raise ErroPersonagem(f"{p['nome']} ainda não é seu: " + (f"{como_ganha_liga(p['so_liga'])}." if p.get("so_liga") else f"{p['so_em']['como']}." if p.get("so_em") else "compre na Loja."))
        out[k] = v
    return out


def obrigatorio(conta_criada_em: str, personagem) -> bool:
    """Toda conta sem personagem precisa criá-lo antes de jogar (os avatares antigos de bichos saíram do jogo)."""
    return normalizar(personagem) is None


def catalogo_tela(compradas: set[str] | None = None) -> dict:
    """Catálogo para o editor: abas na ordem, peças (com preço e se é da pessoa) e cores."""
    compradas = compradas or set()
    abas = []
    for k, nome in ABAS:
        itens = []
        for p in _ids(k).values():
            dono = not p["preco_tc"] or f"{k}:{p['id']}" in compradas
            itens.append({**p, "liberado": dono})
        abas.append({"id": k, "nome": nome, "tipo": "cor" if k in CORES else "peca", "itens": itens})
    return {"versao": VERSAO, "abas": abas, "padrao": PADRAO, "angulos": list(ANGULOS)}


def agora_iso() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


# Itens da Loja: uma peça nova entra no CATALOGO com preco_tc > 0 e o desenho SVG no adventurer.json (mesmo enquadramento 762×762).


BOCAS_BATOM = ("variant05", "variant06", "variant08")
PRECO_BOT = 75                            # os bots usam as peças simples também, para não terem todos a mesma cara


def de_bot(nome: str) -> dict:
    """Personagem do bot, sorteado pelo nome (sempre o mesmo para o mesmo nome), só com peças simples (até PRECO_BOT) e disponíveis.
    Os bots do jogo (bots.NOMES) têm rosto e corpo que combinam com o nome; um nome de fora da lista ganha o que sair no sorteio."""
    import hashlib
    import random
    import bots
    rng = random.Random(int(hashlib.sha256(("bot|" + str(nome)).encode()).hexdigest()[:12], 16))
    out = dict(PADRAO)
    for k in ("pele", "cabelo", "cor_cabelo", "olhos", "sobrancelhas", "boca", "detalhe", "oculos"):
        ops = [i for i, p in _ids(k).items() if p["preco_tc"] <= PRECO_BOT and p.get("disponivel", True)]
        out[k] = rng.choice(sorted(ops))
    if rng.random() < 0.7:
        out["oculos"] = "nenhum"
    if rng.random() < 0.6:
        out["detalhe"] = "nenhum"
    if rng.random() < 0.3:
        out["barba"] = rng.choice([i for i, p in _ids("barba").items() if p["preco_tc"] <= PRECO_BOT])
    if out["cabelo"].startswith("long") and out["barba"] == "nenhum" and out["detalhe"] != "mustache":
        out["corpo"] = "feminino"
    if nome in bots.NOMES:
        mulher = nome in bots.MULHERES
        out["corpo"] = "feminino" if mulher else "masculino"
        out["cabelo"] = rng.choice(sorted(i for i, p in _ids("cabelo").items()
                                          if i.startswith("long" if mulher else "short") and p["preco_tc"] <= PRECO_BOT and p.get("disponivel", True)))
        if mulher:
            out["barba"] = "nenhum"
            if out["detalhe"] == "mustache":
                out["detalhe"] = "nenhum"
        if (mulher and rng.random() < 0.4) or (not mulher and out["boca"] in BOCAS_BATOM):
            out["boca"] = rng.choice([i for i, p in _ids("boca").items()
                                      if (i in BOCAS_BATOM) == mulher and p["preco_tc"] <= PRECO_BOT and p.get("disponivel", True)])
    return out


# ---- imagem do personagem para telas web (a mesa do Trade Game roda num iframe e não usa o desenho do app) ----
# Mesma montagem de app/lib/personagem/personagem.dart (svgPersonagem): mesmas peças, mesma ordem de camadas e cores.
_CABELO_SEM_BRINCO = {"long01", "long04", "long05", "long06", "long20", "long22", "long24", "long26"}
_PECAS = None


def _pecas() -> dict:
    global _PECAS
    if _PECAS is None:
        import json
        import os
        with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "app", "assets", "personagem", "adventurer.json"), encoding="utf-8") as f:
            _PECAS = json.load(f)
    return _PECAS


def fundo_de(cfg) -> str | None:
    """Cor do círculo atrás do rosto, ou None para usar a da própria tela."""
    f = cfg.get("fundo") or "auto"
    if f == "auto":
        f = "ceu" if cfg.get("pele") in PELES_ESCURAS else ""
    return next((h for i, _, h in FUNDOS if i == f), None)


def _arte_liga(nome: str, lugar: str) -> str:
    """A imagem de uma peça de liga dentro do SVG, no lugar dela."""
    import base64
    import os
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "app", "assets", "personagem", nome + ".webp"), "rb") as f:
        dados = base64.b64encode(f.read()).decode()
    x, y, w, h = lugar.split()
    return f'<image href="data:image/webp;base64,{dados}" x="{x}" y="{y}" width="{w}" height="{h}" preserveAspectRatio="none"/>'


def svg(cfg) -> str:
    """SVG do personagem (busto aproximado, para bolinhas de avatar). Sem configuração válida, o personagem padrão."""
    c = {**PADRAO, **(normalizar(cfg) or {})}
    p = _pecas()

    def peca(grupo, id_):
        return "" if (not id_ or id_ in ("nenhum", "careca")) else (p.get(grupo, {}).get(id_) or "")

    def g(s):
        return f'<g transform="translate(-161 -83)">{s}</g>' if s else ""
    def loja_ou(grupo, id_):                                   # peça do pacote original (deslocada) ou desenhada para o jogo
        return g(peca(grupo, id_)) or peca("loja", id_)
    liga = c.get("chapeu")                                      # peça de liga: arte atrás e na frente da cabeça, e o cabelo não sai por fora dela
    brinco = "" if c.get("cabelo") in _CABELO_SEM_BRINCO or liga in p.get("liga_sem_brinco", {}) else loja_ou("earrings", c.get("brinco"))
    cor_fundo = fundo_de(c)
    x, y, lado = p["liga_busto"][liga].split() if liga in p.get("liga_busto", {}) else ("50", "50", "662")
    fundo = f'<rect x="{x}" y="{y}" width="{lado}" height="{lado}" fill="{cor_fundo}"/>' if cor_fundo else ""
    corpo = "".join([peca("base", "default"), peca("loja", c.get("barba")), g(peca("eyes", c.get("olhos"))), g(peca("eyebrows", c.get("sobrancelhas"))),
                     g(peca("mouth", c.get("boca"))), loja_ou("features", c.get("detalhe")), loja_ou("glasses", c.get("oculos")),
                     peca("loja", c.get("piercing")), g(peca("hair", c.get("cabelo"))), peca("loja", c.get("chapeu")), brinco])
    if liga in p.get("liga_lugar", {}):
        if p["liga_corte"].get(liga):
            corpo = f'<defs><clipPath id="corte"><path d="{p["liga_corte"][liga]}"/></clipPath></defs><g clip-path="url(#corte)">{corpo}</g>'
        corpo = (_arte_liga(liga + "_fundo", p["liga_lugar"][liga]) if liga in p["liga_fundo"] else "") + corpo + _arte_liga(liga, p["liga_lugar"][liga])
    corpo = fundo + corpo
    pele = dict((i, h) for i, _, h in PELES).get(c.get("pele"), "#ECAD80")
    cab = dict((i, h) for i, _, h in CORES_CABELO).get(c.get("cor_cabelo"), "#562306")
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{x} {y} {lado} {lado}" fill="none">{corpo}</svg>'
            .replace("{{pele}}", pele).replace("{{cabelo}}", cab))


def uri(cfg) -> str:
    import base64
    return "data:image/svg+xml;base64," + base64.b64encode(svg(cfg).encode()).decode()
