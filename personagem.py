"""Criador de personagem (avatar humano em camadas 2D). Lógica PURA: catálogo de peças, validação e normalização da configuração.

O que se guarda é a CONFIGURAÇÃO (ids das peças e cores), nunca uma imagem: o app monta o personagem em camadas a partir dela,
nos três ângulos (frente, 3/4, perfil). A configuração mora no documento do perfil (perfis.py, campo "personagem"), sem tabela nova.

Catálogo: cada categoria tem peças {id, nome, preco_tc, disponivel}. preco_tc = 0 é grátis (coleção básica). Peças com preço ficam
prontas para a Loja (TickerCoins): o servidor só aceita uma peça paga se ela estiver na lista de peças compradas da conta.
Para adicionar uma peça nova: incluir aqui + a arte em app/assets/personagem/<angulo>/<categoria>/<id>.webp (ver ARTE no fim).
"""
from __future__ import annotations

from datetime import datetime, timezone

VERSAO = 1
ANGULOS = ("frente", "tres_quartos", "perfil")
LANCAMENTO = "2026-12-14"                 # contas criadas a partir desta data precisam criar o personagem no primeiro acesso


def _p(id_, nome, preco=0, disponivel=True):
    return {"id": id_, "nome": nome, "preco_tc": preco, "disponivel": disponivel}


# Cores: valores hex (o app usa para tingir a peça). Peças: ids estáveis (nunca renomear: ficam gravados nos perfis).
PELES = [("pele1", "Clara", "#F6D7C3"), ("pele2", "Clara rosada", "#EDC0A5"), ("pele3", "Média", "#D9A27E"), ("pele4", "Morena clara", "#C68A62"),
         ("pele5", "Morena", "#A86B45"), ("pele6", "Marrom", "#8A5232"), ("pele7", "Marrom escura", "#6B3D24"), ("pele8", "Retinta", "#4A2A18")]
CORES_CABELO = [("preto", "Preto", "#1C1A1A"), ("castanho_esc", "Castanho escuro", "#3B2618"), ("castanho", "Castanho", "#6A4428"), ("ruivo", "Ruivo", "#A8471E"),
                ("loiro_esc", "Loiro escuro", "#B5884A"), ("loiro", "Loiro", "#E2C27A"), ("grisalho", "Grisalho", "#A9A9A9"), ("branco", "Branco", "#EDEDED"),
                ("azul", "Azul neon", "#2E8BFF"), ("rosa", "Rosa", "#E05A9C")]
CORES_ROUPA = [("azul", "Azul", "#1F5BFF"), ("preto", "Preto", "#1B1E27"), ("branco", "Branco", "#E9EDF5"), ("cinza", "Cinza", "#6C7489"),
               ("vermelho", "Vermelho", "#D62334"), ("verde", "Verde", "#13A05A"), ("dourado", "Dourado", "#E0A21C"), ("roxo", "Roxo", "#7A3FE0")]

CATALOGO: dict[str, dict] = {
    "rosto": {"nome": "Rosto", "pecas": [_p("oval", "Oval"), _p("redondo", "Redondo"), _p("quadrado", "Quadrado"), _p("longo", "Longo"), _p("coracao", "Coração")]},
    "olhos": {"nome": "Olhos", "pecas": [_p("amendoa", "Amendoado"), _p("redondos", "Redondos"), _p("puxados", "Puxados"), _p("caidos", "Caídos"), _p("estreitos", "Estreitos")]},
    "sobrancelhas": {"nome": "Sobrancelhas", "pecas": [_p("retas", "Retas"), _p("arqueadas", "Arqueadas"), _p("grossas", "Grossas"), _p("finas", "Finas")]},
    "nariz": {"nome": "Nariz", "pecas": [_p("reto", "Reto"), _p("largo", "Largo"), _p("fino", "Fino"), _p("arrebitado", "Arrebitado")]},
    "boca": {"nome": "Boca", "pecas": [_p("sorriso", "Sorriso"), _p("neutra", "Neutra"), _p("carnuda", "Carnuda"), _p("fina", "Fina"), _p("confiante", "Confiante")]},
    "cabelo": {"nome": "Cabelo", "pecas": [_p("raspado", "Raspado"), _p("curto", "Curto"), _p("topete", "Topete"), _p("ondulado", "Ondulado curto"),
                                            _p("cacheado", "Cacheado"), _p("black", "Black power"), _p("tranças", "Tranças"), _p("longo_liso", "Longo liso"),
                                            _p("longo_ondulado", "Longo ondulado"), _p("coque", "Coque"), _p("careca", "Careca")]},
    "barba": {"nome": "Barba", "pecas": [_p("nenhuma", "Sem barba"), _p("rala", "Rala"), _p("cavanhaque", "Cavanhaque"), _p("bigode", "Bigode"), _p("cheia", "Cheia")]},
    "oculos": {"nome": "Óculos", "pecas": [_p("nenhum", "Sem óculos"), _p("redondo", "Redondo"), _p("quadrado", "Quadrado"), _p("aviador", "Aviador"),
                                            _p("visor_neon", "Visor neon", preco=150, disponivel=False)]},
    "acessorio": {"nome": "Acessórios", "pecas": [_p("nenhum", "Nenhum"), _p("brinco", "Brinco"), _p("fone", "Fone de ouvido"), _p("bone", "Boné"),
                                                  _p("headset_pro", "Headset pro", preco=200, disponivel=False)]},
    "roupa": {"nome": "Roupa", "pecas": [_p("camiseta", "Camiseta"), _p("polo", "Polo"), _p("jaqueta", "Jaqueta"), _p("moletom", "Moletom"),
                                          _p("esportiva", "Esportiva"), _p("terno", "Blazer"), _p("futurista", "Futurista"),
                                          _p("armadura_neon", "Armadura neon", preco=400, disponivel=False)]},
}
CORES: dict[str, list] = {"pele": PELES, "cor_cabelo": CORES_CABELO, "cor_roupa": CORES_ROUPA}
# ordem das abas no editor (cores ficam junto da peça que tingem)
ABAS = [("pele", "Pele"), ("rosto", "Rosto"), ("olhos", "Olhos"), ("sobrancelhas", "Sobrancelhas"), ("nariz", "Nariz"), ("boca", "Boca"),
        ("cabelo", "Cabelo"), ("cor_cabelo", "Cor do cabelo"), ("barba", "Barba"), ("oculos", "Óculos"), ("acessorio", "Acessórios"),
        ("roupa", "Roupa"), ("cor_roupa", "Cor da roupa")]

PADRAO = {"v": VERSAO, "pele": "pele3", "rosto": "oval", "olhos": "amendoa", "sobrancelhas": "retas", "nariz": "reto", "boca": "sorriso",
          "cabelo": "curto", "cor_cabelo": "castanho_esc", "barba": "nenhuma", "oculos": "nenhum", "acessorio": "nenhum",
          "roupa": "jaqueta", "cor_roupa": "azul"}
CAMPOS = tuple(k for k in PADRAO if k != "v")


class ErroPersonagem(ValueError):
    pass


def _ids(campo: str) -> dict:
    if campo in CORES:
        return {c[0]: {"id": c[0], "nome": c[1], "cor": c[2], "preco_tc": 0, "disponivel": True} for c in CORES[campo]}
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
            raise ErroPersonagem(f"{p['nome']} ainda não é seu: em breve na Loja.")
        out[k] = v
    return out


def obrigatorio(conta_criada_em: str, personagem) -> bool:
    """Conta nova (criada a partir do lançamento) sem personagem precisa criá-lo antes de jogar. Contas antigas: opcional."""
    return normalizar(personagem) is None and str(conta_criada_em or "")[:10] >= LANCAMENTO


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


# ARTE (etapa 2): app/assets/personagem/<angulo>/<camada>/<id>.webp, 1024×1024, fundo transparente, mesmo enquadramento em todas.
# Ordem das camadas (de trás para frente): cabelo_tras · roupa · pescoco/pele · rosto · boca · nariz · olhos · sobrancelhas · barba ·
# cabelo · oculos · acessorio. Peças tingíveis (pele, cabelo, roupa) vêm em tons de cinza e o app aplica a cor escolhida.
