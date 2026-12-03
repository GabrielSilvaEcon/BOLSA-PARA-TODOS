"""Kit de arte da tela do clã: peças recortadas, as com transparência têm cantos vazios e corpo cheio, e o salão é opaco."""
from tools import recortar_kit_cla as K


def test_todas_as_pecas_saem_com_tamanho_util():
    pecas = K.recortar()
    assert set(pecas) == set(K.PECAS) and len(pecas) == 7
    for nome, im in pecas.items():
        assert im.width >= 60 and im.height >= 85, nome


def test_pecas_rgba_tem_cantos_transparentes_e_corpo_opaco():
    for nome, im in K.recortar().items():
        if nome == "kit_salao":
            assert im.mode == "RGB"
            continue
        a = im.getchannel("A")
        w, h = im.size
        assert max(a.getpixel(p) for p in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]) < 30, nome
        cheios = sum(1 for v in a.getdata() if v > 200) / (w * h)
        assert cheios > 0.25, (nome, cheios)


def test_salao_tem_arte_e_nao_so_fundo_liso():
    g = K.recortar()["kit_salao"].convert("L")
    px = list(g.getdata())
    assert 20 < sum(px) / len(px) < 170 and max(px) - min(px) > 100


def test_gravar_cria_webp(tmp_path):
    arquivos = K.gravar(K.recortar(), tmp_path)
    assert len(arquivos) == 7 and all(p.suffix == ".webp" and p.stat().st_size > 1500 for p in arquivos)
