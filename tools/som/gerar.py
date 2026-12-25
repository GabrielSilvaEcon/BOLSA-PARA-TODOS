"""Gera os efeitos sonoros do app do zero (sem amostras de terceiros, então sem licença). Uso: python3 tools/som/gerar.py"""
import wave, numpy as np, pathlib
SR = 22050
OUT = pathlib.Path(__file__).resolve().parents[2] / "app" / "assets" / "som"

def tom(f, d, vol=0.5, tipo="seno", ataque=0.004, queda=6.0, f2=None):
    t = np.arange(int(SR * d)) / SR
    freq = f if f2 is None else np.linspace(f, f2, t.size)
    fase = 2 * np.pi * np.cumsum(np.broadcast_to(freq, t.shape)) / SR
    onda = np.sin(fase) if tipo == "seno" else np.sign(np.sin(fase)) * 0.5 + 0.5 * np.sin(fase)
    env = np.exp(-queda * t / d) * np.minimum(1, t / ataque)
    return onda * env * vol

def seq(partes, gap=0.0):
    return np.concatenate([np.concatenate([p, np.zeros(int(SR * gap))]) for p in partes])

def mix(*ondas):
    n = max(o.size for o in ondas)
    r = np.zeros(n)
    for o in ondas: r[:o.size] += o
    return r

def salvar(nome, onda):
    onda = onda / max(1.0, np.abs(onda).max()) * 0.9
    with wave.open(str(OUT / f"{nome}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((onda * 32767).astype("<i2").tobytes())

salvar("toque", tom(880, 0.05, 0.35, queda=9))
salvar("moeda", seq([tom(988, 0.07, 0.4, "quad"), tom(1319, 0.28, 0.4, "quad", queda=5)]))
salvar("vitoria", seq([mix(tom(f, 0.22, 0.35), tom(f * 2, 0.22, 0.12)) for f in (523, 659, 784)] + [mix(tom(1047, 0.7, 0.35, queda=3), tom(784, 0.7, 0.25, queda=3), tom(659, 0.7, 0.2, queda=3))], 0.0))
salvar("empate", seq([tom(587, 0.18, 0.35), tom(587, 0.35, 0.35, queda=4)], 0.05))
salvar("derrota", seq([tom(392, 0.22, 0.35), tom(311, 0.5, 0.35, queda=4)], 0.03))
salvar("ativar", mix(tom(300, 0.45, 0.4, queda=3, f2=1200), tom(450, 0.45, 0.2, queda=3, f2=1800)))
salvar("erro", tom(180, 0.18, 0.4, "quad", queda=6))

# ---------------------------------------------------------------------------------------------------------------------
# Sons das seções do menu de baixo (curtos, ~0,3-0,6 s)
def ruido(d, vol=0.3, queda=8.0, corte=None):
    n = int(SR * d); t = np.arange(n) / SR
    r = np.random.default_rng(7).standard_normal(n)
    if corte:  # passa-alta simples
        a = np.exp(-2 * np.pi * corte / SR); y = np.zeros(n); px = 0.0
        for i in range(n): y[i] = a * ((y[i - 1] if i else 0) + r[i] - px); px = r[i]
        r = y
    return r * np.exp(-queda * t / d) * vol

# Aprender: página virando (sopro de ruído com subida e um "tic" de papel)
salvar("sec_aprender", mix(ruido(0.32, 0.35, 5, corte=2500) * np.sin(np.linspace(0, np.pi, int(SR * 0.32))), np.concatenate([np.zeros(int(SR * 0.22)), ruido(0.06, 0.25, 9, corte=4000)])))
# Negociar: bipes eletrônicos de terminal de mercado subindo
salvar("sec_negociar", seq([tom(1046, 0.06, 0.3, "quad", queda=4), tom(1318, 0.06, 0.3, "quad", queda=4), tom(1568, 0.14, 0.3, "quad", queda=5)], 0.02))
# Batalha: espadas batendo (metal: parciais inarmônicas + estalo)
salvar("sec_batalha", mix(*[tom(f, 0.6, v, queda=7) for f, v in ((1870, .3), (2650, .22), (3420, .16), (4980, .1), (1240, .12))], ruido(0.05, 0.5, 10, corte=3000)))
# Ranking: fanfarra curta de conquista
salvar("sec_ranking", seq([mix(tom(f, 0.1, 0.32, "quad", queda=3), tom(f * 1.5, 0.1, 0.1)) for f in (523, 659)] + [mix(tom(784, 0.4, 0.33, "quad", queda=3), tom(1047, 0.4, 0.18, queda=3))]))
# Loja: moedas caindo / caixa registradora
salvar("sec_loja", seq([tom(2093, 0.05, 0.3, queda=5), tom(2637, 0.05, 0.3, queda=5), mix(tom(3136, 0.35, 0.3, queda=4), tom(4186, 0.35, 0.15, queda=4))], 0.03))

# ---------------------------------------------------------------------------------------------------------------------
# Trilha ambiente original (loop de 32 compassos, ~96 s, 80 BPM): pad de acordes, baixo pulsante, arpejo eletrônico
# discreto e percussão leve. Sem amostras: tudo sintetizado. Começa e termina no mesmo acorde para o loop não ter emenda.
def musica():
    bpm = 80; tempo = 60 / bpm; comp = 4 * tempo; SRm = SR
    prog = [(57, [57, 60, 64, 69]), (53, [53, 57, 60, 65]), (48, [48, 55, 60, 64]), (55, [55, 59, 62, 67])]  # Am F C G
    def hz(m): return 440 * 2 ** ((m - 69) / 12)
    total = int(SRm * comp * 32); out = np.zeros(total)
    def add(onda, ini):
        i = int(ini * SRm); j = min(total, i + onda.size); out[i:j] += onda[: j - i]
    def nota(f, d, vol, brilho=0.0, ataque=0.01, liber=0.2):
        t = np.arange(int(SRm * d)) / SRm
        o = np.sin(2 * np.pi * f * t) + brilho * np.sin(2 * np.pi * 2 * f * t) * 0.5 + brilho * np.sin(2 * np.pi * 3 * f * t) * 0.25
        env = np.minimum(1, t / ataque) * np.minimum(1, (d - t) / liber)
        return o * np.clip(env, 0, 1) * vol
    for c in range(32):
        raiz, ac = prog[c % 4]; t0 = c * comp
        sec = c // 8  # 4 seções: só pad, +baixo, +arpejo, +percussão — e o último bloco volta a esvaziar (emenda suave)
        for m in ac:  # pad
            add(nota(hz(m), comp + 0.3, 0.05, 0.15, ataque=0.6, liber=0.6), t0)
        if sec >= 1:  # baixo em colcheias
            for k in range(8):
                add(nota(hz(raiz - 12), tempo / 2 * 0.9, 0.14 if k % 2 == 0 else 0.09, 0.3, liber=0.05), t0 + k * tempo / 2)
        if sec in (2, 3):  # arpejo em semicolcheias
            for k in range(16):
                add(nota(hz(ac[[0, 1, 2, 3, 2, 1, 2, 3][k % 8]] + 12), tempo / 4 * 0.8, 0.04, 0.6, ataque=0.003, liber=0.05), t0 + k * tempo / 4)
        if sec == 2 or (sec == 3 and c < 30):  # percussão leve: bumbo, chimbal
            for k in range(4):
                tk = np.arange(int(SRm * 0.25)) / SRm
                add(np.sin(2 * np.pi * (110 * np.exp(-tk * 18) + 40) * tk) * np.exp(-tk * 14) * 0.22, t0 + k * tempo)
                add(ruido(0.04, 0.05, 9, corte=6000), t0 + k * tempo + tempo / 2)
    # suaviza a emenda do loop (os 50 ms das pontas se cruzam)
    n = int(SRm * 0.05); f = np.linspace(0, 1, n)
    out[:n] = out[:n] * f + out[-n:] * (1 - f); out = out[:-n]
    return out

import subprocess, tempfile
m = musica(); m = m / np.abs(m).max() * 0.8
with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
    with wave.open(tmp.name, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((m * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp.name, "-c:a", "libvorbis", "-q:a", "3", str(OUT / "musica_ambiente.ogg")], check=True)


# ---------------------------------------------------------------------------------------------------------------------
# Trilha da BATALHA (Trade Game): 128 BPM, Lá menor, bumbo em todos os tempos, baixo pulsante em semicolcheias, caixa
# nos tempos 2 e 4, chimbal e um riff de sintetizador. Loop de 32 compassos (~60 s) que volta ao começo sem emenda.
def musica_batalha():
    bpm = 128; tempo = 60 / bpm; comp = 4 * tempo; SRm = SR
    prog = [(45, [57, 60, 64]), (41, [53, 57, 60]), (43, [55, 59, 62]), (40, [52, 56, 59])]   # Am F G E (tensão)
    def hz(m): return 440 * 2 ** ((m - 69) / 12)
    total = int(SRm * comp * 32); out = np.zeros(total)
    def add(onda, ini):
        i = int(ini * SRm); j = min(total, i + onda.size); out[i:j] += onda[: j - i]
    def serra(f, d, vol, ataque=0.003, liber=0.03):
        t = np.arange(int(SRm * d)) / SRm
        o = sum(np.sin(2 * np.pi * f * k * t) / k for k in range(1, 6))
        env = np.minimum(1, t / ataque) * np.clip((d - t) / liber, 0, 1)
        return o * env * vol
    riff = [0, 0, 12, 0, 7, 0, 10, 12, 0, 0, 12, 0, 15, 12, 10, 7]
    for c in range(32):
        raiz, ac = prog[(c // 2) % 4]; t0 = c * comp
        sec = c // 8                                   # intro, entra riff, tudo, tudo (último volta à intro no fim)
        for k in range(4):                             # bumbo
            tk = np.arange(int(SRm * 0.3)) / SRm
            add(np.sin(2 * np.pi * (140 * np.exp(-tk * 25) + 45) * tk) * np.exp(-tk * 12) * 0.5, t0 + k * tempo)
        for k in range(16):                            # baixo pulsante
            add(serra(hz(raiz), tempo / 4 * 0.85, 0.10 if k % 4 else 0.14), t0 + k * tempo / 4)
        for k in range(8):                             # chimbal
            add(ruido(0.03, 0.08 if k % 2 else 0.05, 10, corte=7000), t0 + k * tempo / 2)
        if sec >= 1:                                   # caixa no 2 e no 4
            for k in (1, 3):
                add(ruido(0.16, 0.22, 7, corte=1500), t0 + k * tempo)
        if sec in (1, 2, 3):                           # riff
            for k in range(16):
                add(serra(hz(ac[0] + 12 + riff[k]), tempo / 4 * 0.7, 0.045), t0 + k * tempo / 4)
        if sec >= 2:                                   # acorde sustentado
            for m in ac:
                add(serra(hz(m), comp, 0.018, ataque=0.2, liber=0.3), t0)
    n = int(SRm * 0.03); f = np.linspace(0, 1, n)
    out[:n] = out[:n] * f + out[-n:] * (1 - f); out = out[:-n]
    return out

m = musica_batalha(); m = np.tanh(m / np.abs(m).max() * 1.4) * 0.8
with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
    with wave.open(tmp.name, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((m * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp.name, "-c:a", "libvorbis", "-q:a", "3", str(OUT / "musica_batalha.ogg")], check=True)

# sino do pregão (abertura da guerra de clãs): 3 badaladas de sino, parciais inarmônicas com queda longa
def badalada(f=660, d=1.6):
    return mix(*[tom(f * r, d, v, queda=q) for r, v, q in ((0.5, .22, 3), (1, .4, 4), (1.19, .18, 6), (1.56, .14, 7), (2, .16, 6), (2.51, .08, 9), (2.66, .07, 10), (3.01, .05, 12))])

if __name__ == "__main__" and "sino" in __import__("sys").argv:
    salvar("sino", mix(badalada(), np.concatenate([np.zeros(int(SR * .38)), badalada()]), np.concatenate([np.zeros(int(SR * .76)), badalada(d=2.2)])))

# tique do fechamento (contagem 10…1 nos últimos segundos da partida): clique seco de relógio
if __name__ == "__main__" and "tique" in __import__("sys").argv:
    salvar("tique", mix(tom(1800, 0.05, .35, queda=9), tom(3600, 0.03, .12, queda=12), ruido(0.02, .10, 14, corte=6000)))

# golpe especial do setup: a energia carregando (2,3 s subindo) e o golpe (estouro grave com ruído)
if __name__ == "__main__" and "golpe" in __import__("sys").argv:
    n = int(SR * 2.25); t = np.arange(n) / SR; k = t / t[-1]
    fase = 2 * np.pi * np.cumsum(70 + 420 * k ** 2.2) / SR
    chia = np.random.default_rng(3).normal(0, 1, n); chia = np.convolve(chia, np.ones(6) / 6, "same")
    carga = (np.sin(fase) * .3 + np.sin(fase * 1.5) * .14 + chia * .16 * k) * (.12 + .88 * k ** 1.6) * (1 + .35 * np.sin(2 * np.pi * np.cumsum(5 + 22 * k) / SR))
    carga[-int(SR * .03):] *= np.linspace(1, 0, int(SR * .03))
    salvar("golpe_carga", np.tanh(carga * 1.3) * .7)
    n = int(SR * 1.25); t = np.arange(n) / SR
    grave = np.sin(2 * np.pi * np.cumsum(38 + 120 * np.exp(-t * 9)) / SR) * np.exp(-t * 3.4)
    ru = np.random.default_rng(5).normal(0, 1, n); lp = np.convolve(ru, np.ones(24) / 24, "same") * 2.6
    salvar("golpe_solta", np.tanh((grave * .95 + lp * .5 * np.exp(-t * 4.2) + ru * .22 * np.exp(-t * 16)) * 1.5) * .85)

# o som próprio de cada golpe, durante a carga (a batida sai em 2,3 s): o galope do touro, o gelo do urso e o motor do foguete
if __name__ == "__main__" and "golpes" in __import__("sys").argv:
    N = int(SR * 2.3); T = np.arange(N) / SR; rng = np.random.default_rng(9)
    def grosso(x, k): return np.convolve(x, np.ones(k) / k, "same") * k ** .5
    def em(base, onda, ini):
        i = int(ini * SR); j = min(base.size, i + onda.size)
        if i < j: base[i:j] += onda[: j - i]
    y = np.zeros(N)                                    # touro: bufa duas vezes, raspa e galopa cada vez mais forte
    for ini in (1.05, 1.42):
        n = int(SR * .26); k = np.linspace(0, 1, n); em(y, grosso(rng.normal(0, 1, n), 5) * np.sin(np.pi * k) ** 1.5 * .16, ini)
    for i, ini in enumerate(np.cumsum([1.62, .12, .13, .12, .12, .11])):
        n = int(SR * .2); k = np.arange(n) / SR; em(y, np.sin(2 * np.pi * np.cumsum(55 + 90 * np.exp(-k * 40)) / SR) * np.exp(-k * 20) * (.45 + .1 * i), ini)
    salvar("golpe_touro", np.tanh(y * 1.2) * .8)
    y = np.zeros(N)                                    # urso: cristais estalando enquanto ele sai do gelo
    for i in range(46):
        ini = .28 + 1.9 * rng.random() ** 1.3; n = int(SR * (.05 + .12 * rng.random())); k = np.arange(n) / SR; fr = 1700 + 3600 * rng.random()
        em(y, (np.sin(2 * np.pi * fr * k) * .5 + np.sin(2 * np.pi * fr * 1.51 * k) * .25 + rng.normal(0, .5, n) * np.exp(-k * 160)) * np.exp(-k * 38) * (.1 + .22 * rng.random()), ini)
    y += grosso(rng.normal(0, 1, N), 40) * .05 * np.clip((T - .3) / .4, 0, 1) * np.clip((1.1 - T) / .3, 0, 1)
    salvar("golpe_urso", np.tanh(y * 1.3) * .75)
    ar = grosso(rng.normal(0, 1, N), 28)               # foguete: o motor sobe até a decolagem
    y = ar * (.05 + .3 * np.clip((T - .8) / 1.1, 0, 1) ** 1.6) + np.sin(2 * np.pi * np.cumsum(42 + 60 * T / 2.3) / SR) * .22 * np.clip((T - .6) / 1.2, 0, 1)
    y[-int(SR * .05):] *= np.linspace(1, 0, int(SR * .05)); y[: int(SR * .1)] *= np.linspace(0, 1, int(SR * .1))
    salvar("golpe_foguete", np.tanh(y * 1.3) * .8)
    y = np.zeros(N)                                    # baleia: a água sobe, ela canta em dois tons e o mergulho puxa o ar até a batida
    mar = grosso(rng.normal(0, 1, N), 34)
    y += mar * (.05 + .16 * np.exp(-((T - .5) / .22) ** 2) + .12 * np.exp(-((T - 1.35) / .2) ** 2) + .3 * np.clip((T - 1.7) / .6, 0, 1) ** 2)
    for ini, d, f0, f1, vol in ((.35, 1.0, 92, 178, .34), (1.15, .85, 196, 128, .3)):
        n = int(SR * d); k = np.linspace(0, 1, n); fr = f0 + (f1 - f0) * np.sin(np.pi / 2 * k) + 3 * np.sin(2 * np.pi * 5.5 * k * d)
        fs = 2 * np.pi * np.cumsum(fr) / SR
        em(y, (np.sin(fs) + .45 * np.sin(2 * fs) + .22 * np.sin(3 * fs)) * np.sin(np.pi * k) ** .8 * vol, ini)
    y[-int(SR * .04):] *= np.linspace(1, 0, int(SR * .04)); y[: int(SR * .08)] *= np.linspace(0, 1, int(SR * .08))
    salvar("golpe_baleia", np.tanh(y * 1.25) * .8)

# a batida da Dança do Trader: 12 tempos a 120 BPM (6 s). Nos tempos 0 a 9 ele dança; no 10 a música bate e ele cruza os braços
if __name__ == "__main__" and "danca" in __import__("sys").argv:
    tempo = .5; y = np.zeros(int(SR * 6)); rng = np.random.default_rng(12)
    def poe(onda, ini, vol=1.0):
        i = int(ini * SR); j = min(y.size, i + onda.size)
        if i < j: y[i:j] += onda[: j - i] * vol
    def hz(m): return 440 * 2 ** ((m - 69) / 12)
    def synth(m, d, queda, brilho=5):
        t = np.arange(int(SR * d)) / SR
        return sum(np.sin(2 * np.pi * hz(m) * k * t) / k for k in range(1, brilho + 1)) * np.exp(-t * queda) * np.minimum(1, t / .004) * np.clip((d - t) / .02, 0, 1)
    def bumbo():
        t = np.arange(int(SR * .28)) / SR
        return np.sin(2 * np.pi * np.cumsum(48 + 130 * np.exp(-t * 32)) / SR) * np.exp(-t * 11)
    def palma():
        t = np.arange(int(SR * .2)) / SR; r = rng.normal(0, 1, t.size); r = np.diff(r, prepend=0)
        return r * (np.exp(-t * 26) + .8 * np.exp(-np.abs(t - .012) * 300) + .8 * np.exp(-np.abs(t - .024) * 300)) * .5
    baixo = [45, 45, 57, 45, 48, 48, 60, 48, 43, 43, 55, 43, 40, 40, 52, 40, 45, 45, 57, 57]
    riff = [(0, 69), (.75, 72), (1.5, 76), (2, 72), (2.75, 76), (3.5, 79), (4, 74), (4.75, 79), (5.5, 83), (6, 71), (6.75, 76), (7.5, 80), (8, 81), (8.5, 84), (9, 88), (9.5, 91)]
    for b in range(10):
        poe(bumbo(), b * tempo, .62)
        if b % 2: poe(palma(), b * tempo, .3)
        poe(np.diff(rng.normal(0, 1, int(SR * .05)), prepend=0) * np.exp(-np.arange(int(SR * .05)) / SR * 90), (b + .5) * tempo, .11)
    for k, m in enumerate(baixo): poe(synth(m, .23, 5), k * tempo / 2, .2)
    for b, m in riff: poe(synth(m, .3, 9, 4), b * tempo, .12)
    poe(bumbo(), 5, .8); poe(palma(), 5, .35)
    for m in (57, 64, 69, 73, 76, 81): poe(synth(m, .95, 3.2), 5, .09)      # o acorde final, em Lá maior
    salvar("danca", np.tanh(y * 1.25) * .85)
