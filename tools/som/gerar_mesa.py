"""Sons da mesa do Trade Game: um para cada desfecho de operação e para a ordem de entrada executada (todos diferentes entre si).
Gerados do zero (sem amostras de terceiros). Uso: python3 tools/som/gerar_mesa.py"""
import wave, numpy as np, pathlib
SR = 22050
OUT = pathlib.Path(__file__).resolve().parents[2] / "app" / "assets" / "som"


def tom(f, d, vol=0.5, tipo="seno", ataque=0.004, queda=6.0, f2=None):
    t = np.arange(int(SR * d)) / SR
    freq = f if f2 is None else np.linspace(f, f2, t.size)
    fase = 2 * np.pi * np.cumsum(np.broadcast_to(freq, t.shape)) / SR
    if tipo == "seno":
        onda = np.sin(fase)
    elif tipo == "tri":
        onda = 2 / np.pi * np.arcsin(np.sin(fase))
    else:
        onda = np.sign(np.sin(fase)) * 0.5 + 0.5 * np.sin(fase)
    return onda * np.exp(-queda * t / d) * np.minimum(1, t / ataque) * vol


def seq(partes, gap=0.0):
    return np.concatenate([np.concatenate([p, np.zeros(int(SR * gap))]) for p in partes])


def mix(*ondas):
    r = np.zeros(max(o.size for o in ondas))
    for o in ondas:
        r[:o.size] += o
    return r


def ruido(d, vol=0.3, queda=8.0, semente=3):
    t = np.arange(int(SR * d)) / SR
    return np.random.default_rng(semente).standard_normal(t.size) * np.exp(-queda * t / d) * vol


def atraso(o, s):
    return np.concatenate([np.zeros(int(SR * s)), o])


def salvar(nome, onda):
    onda = onda / max(1.0, np.abs(onda).max()) * 0.9
    with wave.open(str(OUT / f"{nome}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((onda * 32767).astype("<i2").tobytes())


# Saída no LUCRO (você encerrou ou fim da rodada): cascata de moedas subindo
salvar("op_lucro", mix(*[atraso(tom(f, 0.16, 0.3, "quad", queda=5), i * 0.055) for i, f in enumerate((1568, 1976, 2349, 2637, 3136))]))
# Saída no PREJUÍZO (você encerrou ou fim da rodada): duas notas suaves descendo, sem drama
salvar("op_prejuizo", seq([tom(494, 0.14, 0.35, "tri", queda=4), tom(370, 0.3, 0.35, "tri", queda=4)], 0.02))
# ALVO executado: sino de acerto (dois toques e brilho longo)
salvar("ordem_alvo", mix(seq([mix(tom(1319, 0.12, 0.35), tom(2638, 0.12, 0.12)), mix(tom(1760, 0.6, 0.38, queda=3), tom(3520, 0.6, 0.12, queda=3), tom(2637, 0.6, 0.1, queda=3))], 0.01)))
# STOP no prejuízo: batida grave (porta fechando) com um zumbido curto
salvar("ordem_stop", mix(tom(110, 0.35, 0.55, queda=5, f2=70), ruido(0.06, 0.35, 10), atraso(tom(220, 0.18, 0.18, "quad", queda=5), 0.05)))
# STOP no lucro (stop móvel protegeu o ganho): escudo, brilho metálico subindo
salvar("ordem_stop_lucro", mix(tom(660, 0.45, 0.3, queda=3, f2=1320), tom(990, 0.45, 0.18, queda=3, f2=1980), atraso(tom(2640, 0.25, 0.12, queda=4), 0.18)))
# LIMITE de perda atingido: alarme de dois tons
salvar("ordem_limite", seq([tom(880, 0.12, 0.35, "quad", queda=2), tom(660, 0.12, 0.35, "quad", queda=2)] * 2, 0.02))
# Ordem de ENTRADA executada (limite / stop de entrada): clique de trava + bipe
salvar("ordem_entrada", mix(ruido(0.025, 0.5, 12, semente=9), atraso(tom(1200, 0.09, 0.3, "quad", queda=5), 0.03), atraso(tom(1800, 0.12, 0.25, "quad", queda=5), 0.1)))

# SEQUÊNCIA de acertos (2, 3, 4, 5+ saídas no lucro seguidas): o mesmo arpejo, cada nível mais agudo e com mais notas
for n, base in ((2, 523), (3, 587), (4, 659), (5, 740)):
    notas = [base * r for r in (1, 1.25, 1.5, 2)[: min(n, 4)]] + ([base * 2.5] if n >= 5 else [])
    salvar(f"seq_{n}", mix(*[atraso(mix(tom(f, 0.22, 0.32, "quad", queda=4), tom(f * 2, 0.22, 0.1, queda=4)), i * 0.07) for i, f in enumerate(notas)],
                           atraso(tom(notas[-1] * 2, 0.5, 0.12, queda=3), len(notas) * 0.07)))

# APRENDER: resposta certa (ding duplo brilhante), resposta errada (buzz suave, sem punir), fim da lição e lição perfeita
salvar("resp_certa", seq([mix(tom(1047, 0.09, 0.35), tom(2093, 0.09, 0.1)), mix(tom(1568, 0.35, 0.38, queda=4), tom(3136, 0.35, 0.1, queda=4))], 0.0))
salvar("resp_errada", mix(tom(233, 0.28, 0.35, "tri", queda=3), tom(247, 0.28, 0.3, "tri", queda=3)))
salvar("licao_fim", seq([mix(tom(f, 0.14, 0.3, "quad", queda=3), tom(f * 2, 0.14, 0.08)) for f in (523, 659, 784)] + [mix(tom(1047, 0.6, 0.35, queda=3), tom(784, 0.6, 0.2, queda=3))]))
salvar("licao_perfeita", mix(seq([mix(tom(f, 0.12, 0.3, "quad", queda=3), tom(f * 1.5, 0.12, 0.1)) for f in (659, 784, 988, 1175)] + [mix(tom(1319, 0.9, 0.35, queda=2.5), tom(1976, 0.9, 0.18, queda=2.5), tom(2637, 0.9, 0.1, queda=2.5))]),
                             atraso(mix(*[atraso(tom(f, 0.12, 0.12, queda=5), i * 0.06) for i, f in enumerate((3136, 3520, 3951, 4186, 4699))]), 0.55)))
# NOVO RECORDE pessoal: fanfarra de metais curta (dó-sol-dó subindo) + acorde longo com brilho de sinos por cima
salvar("recorde", mix(seq([mix(tom(f, 0.11, 0.32, "quad", queda=2), tom(f * 2, 0.11, 0.1)) for f in (523, 784, 1047)] + [mix(tom(1047, 1.1, 0.34, "quad", queda=1.8), tom(1319, 1.1, 0.24, queda=1.8), tom(1568, 1.1, 0.22, queda=1.8))]),
                      atraso(mix(*[atraso(tom(f, 0.2, 0.1, queda=6), i * 0.08) for i, f in enumerate((2093, 2637, 3136, 4186, 3136, 4186))]), 0.4)))
# ADVERSÁRIO ENCONTRADO (portal da batalha): golpe grave de tambor + varredura subindo + acorde de metais
salvar("achou", mix(mix(tom(55, 0.9, 0.55, queda=3.5, f2=40), ruido(0.25, 0.25, queda=14)),
                    tom(300, 0.7, 0.18, "tri", queda=1.5, f2=1200),
                    atraso(mix(tom(392, 1.0, 0.3, "quad", queda=2), tom(587, 1.0, 0.22, "quad", queda=2), tom(784, 1.0, 0.18, queda=2)), 0.45)))


# FECHOU A OPERAÇÃO (o som principal, bem claro, por cima da música):
# GANHO: arpejo maior subindo (dó-mi-sol-dó) com acorde brilhante no fim e moedas tilintando
def _ganho():
    notas = (523, 659, 784, 1047)
    arp = mix(*[atraso(mix(tom(f, 0.22, 0.42, "tri", queda=4), tom(f * 2, 0.22, 0.12, queda=5)), i * 0.075) for i, f in enumerate(notas)])
    acorde = atraso(mix(*[tom(f, 0.75, 0.22, "tri", queda=3.2) for f in (1047, 1319, 1568, 2093)]), 0.3)
    moedas = mix(*[atraso(tom(f, 0.09, 0.16, "quad", queda=6), 0.32 + i * 0.07) for i, f in enumerate((2637, 3136, 2794, 3520, 3136))])
    return mix(arp, acorde, moedas)


# PERDA: "uó-uó-uóóó" descendo (três notas graves e a última tremendo), claro mas sem susto
def _perda():
    def nota(f, d, vib=0.0):
        t = np.arange(int(SR * d)) / SR
        freq = f * (1 + vib * np.sin(2 * np.pi * 6 * t))
        fase = 2 * np.pi * np.cumsum(freq) / SR
        onda = 0.6 * (2 / np.pi * np.arcsin(np.sin(fase))) + 0.25 * np.sin(2 * fase) + 0.15 * np.sign(np.sin(fase))
        env = np.minimum(1, t / 0.02) * np.minimum(1, (d - t) / 0.06)
        return onda * env * 0.5
    return seq([nota(392, 0.2), nota(370, 0.2), nota(349, 0.2), nota(330, 0.55, vib=0.025)], 0.03)


for _n, _o in (("saida_ganho", _ganho()), ("saida_perda", _perda())):
    salvar(_n, _o / np.abs(_o).max())  # no volume máximo (0.9): precisa aparecer por cima da música
