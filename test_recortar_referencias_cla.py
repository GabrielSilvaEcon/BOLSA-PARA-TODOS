"""Recortes das referências dos Clãs: todos existem, têm tamanho útil e não são quase pretos nem lisos (arte de verdade)."""
from tools import recortar_referencias_cla as C


def test_todos_os_recortes_saem_com_tamanho_util():
    pecas = C.recortar()
    assert set(pecas) == set(C.RECORTES) and len(pecas) == 6
    for nome, im in pecas.items():
        assert im.width >= 130 and im.height >= 80, nome


def test_recortes_tem_arte_e_nao_so_fundo_liso():
    for nome, im in C.recortar().items():
        g = im.convert("L")
        px = list(g.getdata())
        media = sum(px) / len(px)
        assert 25 < media < 200, (nome, media)                       # nem preto total nem estourado
        assert max(px) - min(px) > 120, nome                         # tem contraste (detalhes, brilho)


def test_gravar_cria_webp(tmp_path):
    arquivos = C.gravar(C.recortar(), tmp_path)
    assert len(arquivos) == 6 and all(p.suffix == ".webp" and p.stat().st_size > 2000 for p in arquivos)
