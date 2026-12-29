"""Desenha as texturas e sintetiza os sons da Manopla do Infinito (Pillow, numpy, ffmpeg)."""
import os, subprocess, sys
import numpy as np
from PIL import Image, ImageDraw

MOD = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "manopla_infinito")
PRE = "manopla_infinito_"


def nova(n=32):
    im = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def salvar(im, nome):
    im.save(os.path.join(MOD, "textures", PRE + nome + ".png"))


# ---------- Manopla: peças de metal com relevo e luz calculada ----------
N, SS = 64, 6
yy, xx = (np.mgrid[0:N * SS, 0:N * SS] + 0.5) / SS
LUZ_DIR = np.array([-0.55, -0.65, 0.62]) / np.linalg.norm([-0.55, -0.65, 0.62])
OURO = np.array([(38, 18, 8), (84, 44, 12), (134, 78, 18), (184, 118, 28), (222, 160, 46), (246, 200, 84), (255, 232, 150), (255, 250, 224)], float)
CORES = {"poder": (170, 60, 255), "espaco": (40, 120, 255), "realidade": (255, 40, 50),
         "mente": (255, 205, 20), "tempo": (30, 220, 95), "alma": (255, 125, 20)}


def capsula(p, q, r1, r2):
    """Distância até a borda (positiva dentro) de uma cápsula que afina."""
    p, q = np.array(p, float), np.array(q, float)
    v = q - p
    t = np.clip(((xx - p[0]) * v[0] + (yy - p[1]) * v[1]) / (v @ v), 0, 1)
    return r1 + (r2 - r1) * t - np.hypot(xx - p[0] - t * v[0], yy - p[1] - t * v[1])


def poligono(pts, arred=0):
    """Distância até a borda (positiva dentro) de um polígono convexo em sentido horário."""
    d = np.full(xx.shape, 1e9)
    for (x1, y1), (x2, y2) in zip(pts, pts[1:] + pts[:1]):
        c = np.hypot(x2 - x1, y2 - y1)
        d = np.minimum(d, ((x2 - x1) * (yy - y1) - (y2 - y1) * (xx - x1)) / c)
    return d + arred


def reduzir(img):
    a = img[..., 3:4]
    soma = (img[..., :3] * a).reshape(N, SS, N, SS, 3).sum((1, 3))
    peso = a.reshape(N, SS, N, SS, 1).sum((1, 3))
    out = np.zeros((N, N, 4), "uint8")
    out[..., :3] = np.clip(soma / np.maximum(peso, 1e-6), 0, 255)
    out[..., 3] = np.where(peso[..., 0] > SS * SS * 0.45, 255, 0)
    return out


tela = np.zeros((N * SS, N * SS, 4))


def metal(d, altura, tom=0.0, borda=0.9):
    """Pinta uma peça: contorno escuro, relevo iluminado e reflexo."""
    dentro = d > 0
    gy, gx = np.gradient(altura, 1 / SS)
    n = np.stack([-gx, -gy, np.ones_like(gx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    dif = np.clip(n @ LUZ_DIR, 0, 1)
    brilho = np.clip(n @ ((LUZ_DIR + [0, 0, 1]) / np.linalg.norm(LUZ_DIR + [0, 0, 1])), 0, 1) ** 28
    v = np.clip(0.1 + 0.72 * dif + 0.45 * brilho + tom, 0, 1) * (len(OURO) - 1)
    i = np.clip(v.astype(int), 0, len(OURO) - 2)
    cor = OURO[i] + (OURO[i + 1] - OURO[i]) * (v - i)[..., None]
    cor = np.where((d < borda)[..., None], OURO[0], cor)
    tela[dentro, :3] = cor[dentro]
    tela[dentro, 3] = 1


def tubo(p, q, r1, r2, tom=0.0):
    d = capsula(p, q, r1, r2)
    r = max(r1, r2)
    metal(d, np.sqrt(np.clip(r * r - (r - np.clip(d, 0, r)) ** 2, 0, None)), tom)


def placa(pts, chanfro=2.2, curva=0.012, cx=35, tom=0.0):
    d = poligono(pts)
    metal(d, np.minimum(np.clip(d, 0, None), chanfro) * 0.9 - curva * (xx - cx) ** 2, tom)


def entre(p, q, t):
    return (p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t)


def dedo(base, ponta, r):
    """Três placas sobrepostas, da ponta para a base."""
    for a, b, k in ((0.74, 1.0, 0.86), (0.4, 0.68, 0.95), (0.0, 0.34, 1.0)):
        tubo(entre(base, ponta, a), entre(base, ponta, b), r * k, r * k * 0.93)


# Punho: três anéis que abrem para baixo
placa([(21, 43), (49, 43), (51, 51), (19, 51)], tom=-0.12)
placa([(18, 49), (52, 49), (54, 56), (16, 56)])
placa([(15, 54), (55, 54), (57, 63), (13, 63)], chanfro=2.8, tom=0.04)
# Polegar
tubo((21, 40), (13, 33), 5.6, 4.9, -0.05)
tubo((11, 29), (7, 22), 5.2, 4.3)
# Dedos
dedo((48.5, 26), (54.5, 13), 4.7)
dedo((40, 24), (43.5, 7), 5.1)
dedo((31, 23), (31, 5.5), 5.2)
dedo((22, 25), (18, 8), 5.0)
# Dorso da mão, com placa central elevada
placa([(18, 26), (27, 22), (43, 22), (53, 27), (51, 40), (46, 46), (24, 46), (18, 39)], chanfro=3)
placa([(27, 30), (43, 30), (45, 37), (40, 44), (30, 44), (25, 37)], chanfro=1.6, tom=0.06)

ENCAIXES = {"poder": (22.5, 26.5, 3.1, 3.1), "espaco": (31, 25, 3.1, 3.1), "realidade": (39.7, 25, 3.1, 3.1),
            "alma": (48, 27, 3.1, 3.1), "tempo": (13.5, 33.5, 3.0, 3.0), "mente": (35, 37, 5.2, 4.8)}


def oval(x, y, rx, ry):
    return (1 - np.hypot((xx - x) / rx, (yy - y) / ry)) * min(rx, ry)


for nome, (x, y, rx, ry) in ENCAIXES.items():
    aro = oval(x, y, rx + 1.3, ry + 1.3)
    metal(aro, np.sin(np.clip(aro / 1.6, 0, 1) * np.pi) * 1.2, 0.1, 0.5)
    tela[oval(x, y, rx, ry) > 0, :3] = (30, 14, 10)

salvar(Image.fromarray(reduzir(tela)), "manopla")


def pintar_joia(d, x, y, r, cor):
    """Joia polida: escura na borda, acesa embaixo, reflexo branco em cima."""
    cor = np.array(cor, float)
    img = np.zeros((N * SS, N * SS, 4))
    prof = np.clip(d / r, 0, 1)
    luz = np.clip(0.5 + 0.75 * prof ** 0.7 + 0.3 * (yy - y) / r * prof, 0.3, 1.5)[..., None]
    rgb = np.where(luz <= 1, cor * luz, cor + (255 - cor) * (luz - 1) * 1.1)
    reflexo = np.clip(1 - np.hypot((xx - x + 0.36 * r) / (0.42 * r), (yy - y + 0.4 * r) / (0.3 * r)), 0, 1)[..., None]
    rgb = rgb + (255 - rgb) * np.clip(reflexo * 2.2, 0, 1)
    img[d > 0, :3] = rgb[d > 0]
    img[d > 0, 3] = 1
    return img


# Aura: halo da joia em uso
for nome, (x, y, rx, ry) in ENCAIXES.items():
    py, px = np.mgrid[0:N, 0:N] + 0.5
    d = np.hypot((px - x) / rx, (py - y) / ry)
    aura = np.zeros((N, N, 4), "uint8")
    aura[..., :3] = np.clip(np.array(CORES[nome]) * 0.6 + 120, 0, 255)
    aura[..., 3] = np.where(d < 0.8, 90, np.clip(255 - (d - 0.8) * 235, 0, 255))
    salvar(Image.fromarray(aura), "aura_" + nome)

for nome, (x, y, rx, ry) in ENCAIXES.items():
    salvar(Image.fromarray(reduzir(pintar_joia(oval(x, y, rx, ry), x, y, min(rx, ry), CORES[nome]))), "encaixe_" + nome)

# Joias soltas: lapidadas, uma face de cada tom
CENTRO, FORA, DENTRO = (32, 33), 25, 14
ang = np.radians(np.arange(8) * 45 + 22.5)
for nome, cor in CORES.items():
    cor = np.array(cor, float)
    g = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    gd = ImageDraw.Draw(g)
    fora = [((CENTRO[0] + np.cos(a) * FORA * 0.88) * 4, (CENTRO[1] + np.sin(a) * FORA) * 4) for a in ang]
    dentro = [((CENTRO[0] + np.cos(a) * DENTRO * 0.88) * 4, (CENTRO[1] + np.sin(a) * DENTRO) * 4) for a in ang]

    def tom(k):
        c = cor * k if k <= 1 else cor + (255 - cor) * (k - 1)
        return (*np.clip(c, 0, 255).astype(int).tolist(), 255)

    gd.polygon([((px - 128) * 1.1 + 128, (py - 132) * 1.1 + 132) for px, py in fora], fill=tom(0.22))
    for i in range(8):
        j = (i + 1) % 8
        meio = (ang[i] + np.radians(22.5))
        k = 0.85 - 0.45 * (np.cos(meio) * 0.6 + np.sin(meio) * 0.8)
        gd.polygon([fora[i], fora[j], dentro[j], dentro[i]], fill=tom(k))
    gd.polygon(dentro, fill=tom(1.18))
    gd.polygon([dentro[4], dentro[5], dentro[6], dentro[1]], fill=tom(1.42))
    gd.ellipse((92, 78, 112, 92), fill=(255, 255, 255, 255))
    g = g.resize((32, 32), Image.BOX)
    p = np.array(g)
    p[..., 3] = np.where(p[..., 3] > 110, 255, 0)
    salvar(Image.fromarray(p), "joia_" + nome)

# Veio no minério
im, d = nova(16)
for x, y, r in ((7, 7, 2), (3, 4, 1), (12, 4, 1), (4, 12, 1), (12, 11, 1)):
    d.rectangle((x - r, y - r, x + r, y + r), fill=(110, 110, 110, 255))
    d.rectangle((x - r + 1, y - r, x + r, y + r - 1), fill=(215, 215, 215, 255))
    d.point((x, y - r + 1), fill=(255, 255, 255, 255))
salvar(im, "minerio")

rng = np.random.default_rng(6)
c = np.repeat(rng.integers(105, 135, (16, 16, 1)), 3, 2).astype("uint8")
Image.fromarray(c).save(os.path.join(MOD, "textures", PRE + "pedra.png"))

# Ilusão: vermelho translúcido com borda
im, d = nova(16)
d.rectangle((0, 0, 15, 15), fill=(255, 50, 60, 45), outline=(255, 90, 90, 95))
salvar(im, "ilusao")

# Buraco negro: disco escuro com anel de luz inclinado
yy2, xx2 = (np.mgrid[0:128, 0:128] - 63.5) / 63.5
r = np.hypot(xx2, yy2)
u, w = xx2 * 0.95 + yy2 * 0.3, (-xx2 * 0.3 + yy2 * 0.95) / 0.3
disco = np.exp(-((np.hypot(u, w) - 0.78) / 0.13) ** 2)
halo = np.exp(-((r - 0.45) / 0.06) ** 2) + 0.35 * np.exp(-((r - 0.5) / 0.2) ** 2)
luz = np.clip(halo * 0.9, 0, 1)
frente = (w > 0) | (r > 0.43)
luz = np.where(r < 0.41, 0, luz)
luz = np.clip(np.maximum(luz, disco * frente), 0, 1)
quente = np.clip(luz * 1.5 - 0.5, 0, 1)[..., None]
cor = np.array((110, 80, 255)) * (1 - quente) + np.array((255, 235, 190)) * quente
im = np.zeros((128, 128, 4), "uint8")
im[..., :3] = cor * np.where(r < 0.42, luz, 1)[..., None]
im[..., 3] = np.clip(np.maximum(luz * 255, (r < 0.42) * 255), 0, 255) * (r < 1)
Image.fromarray(im).save(os.path.join(MOD, "textures", PRE + "buraco.png"))

salvar(Image.new("RGBA", (16, 16), (255, 255, 255, 255)), "branco")
im = Image.new("RGBA", (24, 24), (29, 26, 46, 240))
ImageDraw.Draw(im).rectangle((0, 0, 23, 23), outline=(201, 162, 39, 255), width=2)
salvar(im, "painel")

# Modelos simples: caixas com uma textura em faixas
def modelo(nome, caixas, cores):
    """caixas: (x1, y1, z1, x2, y2, z2, giro em graus, índice da cor)."""
    tam = 16
    im = Image.new("RGBA", (tam * len(cores), tam))
    for i, cor in enumerate(cores):
        ruido = rng.integers(-12, 13, (tam, tam, 1))
        px = np.clip(np.array(cor) + ruido, 0, 255).astype("uint8")
        im.paste(Image.fromarray(px).convert("RGBA"), (i * tam, 0))
    salvar(im, nome)
    v, vt, faces = [], [], []
    for i in range(len(cores)):
        a, b = (i + 0.03) / len(cores), (i + 0.97) / len(cores)
        vt += [(a, 0.03), (b, 0.03), (b, 0.97), (a, 0.97)]
    for x1, y1, z1, x2, y2, z2, giro, c in caixas:
        g, base = np.radians(giro), len(v)
        cx, cz = (x1 + x2) / 2, (z1 + z2) / 2
        for x, y, z in ((x1, y1, z1), (x2, y1, z1), (x2, y2, z1), (x1, y2, z1), (x1, y1, z2), (x2, y1, z2), (x2, y2, z2), (x1, y2, z2)):
            dx, dz = x - cx, z - cz
            v.append((cx + dx * np.cos(g) - dz * np.sin(g), y, cz + dx * np.sin(g) + dz * np.cos(g)))
        for f in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 4, 7, 3), (1, 2, 6, 5), (3, 7, 6, 2), (0, 1, 5, 4)):
            faces.append(" ".join(f"{base + k + 1}/{c * 4 + j + 1}" for j, k in enumerate(f)))
    with open(os.path.join(MOD, "models", PRE + nome + ".obj"), "w") as arq:
        arq.writelines(f"v {x:.4f} {y:.4f} {z:.4f}\n" for x, y, z in v)
        arq.writelines(f"vt {a:.4f} {b:.4f}\n" for a, b in vt)
        arq.writelines(f"f {f}\n" for f in faces)


LA, ROSTO, OLHO, PATA = (238, 236, 228), (226, 184, 160), (25, 22, 28), (190, 150, 128)
modelo("ovelha", [
    (-0.36, 0.42, -0.55, 0.36, 1.08, 0.45, 0, 0),
    (-0.24, 0.78, 0.42, 0.24, 1.26, 0.86, 0, 1),
    (-0.28, 1.12, 0.38, 0.28, 1.38, 0.74, 0, 0),
    (-0.2, 1.0, 0.85, -0.08, 1.12, 0.885, 0, 2),
    (0.08, 1.0, 0.85, 0.2, 1.12, 0.885, 0, 2),
    (-0.3, 0, 0.18, -0.12, 0.45, 0.36, 0, 3), (0.12, 0, 0.18, 0.3, 0.45, 0.36, 0, 3),
    (-0.3, 0, -0.46, -0.12, 0.45, -0.28, 0, 3), (0.12, 0, -0.46, 0.3, 0.45, -0.28, 0, 3),
], [LA, ROSTO, OLHO, PATA])
modelo("blocos", [
    (-0.35, 0.0, -0.35, 0.35, 0.44, 0.35, 12, 0), (-0.27, 0.45, -0.38, 0.43, 0.89, 0.32, -20, 1),
    (-0.42, 0.9, -0.3, 0.28, 1.34, 0.4, 32, 0), (-0.25, 1.35, -0.25, 0.25, 1.8, 0.25, -8, 2),
], [(150, 40, 48), (190, 70, 60), (120, 26, 44)])

# Tela verde do tempo parado
salvar(Image.new("RGBA", (16, 16), (53, 224, 106, 45)), "tempo")

# Brilho redondo das partículas
g = np.hypot(*(np.mgrid[0:16, 0:16] - 7.5)) / 7.5
im = np.full((16, 16, 4), 255, "uint8")
im[..., 3] = (np.clip(1 - g, 0, 1) ** 0.8 * 255).astype("uint8")
Image.fromarray(im).save(os.path.join(MOD, "textures", PRE + "brilho.png"))

# Sons
SR = 44100

os.makedirs(os.path.join(MOD, "models"), exist_ok=True)


# Lua e sol gigantes dos desejos
yy, xx = np.mgrid[-1:1:128j, -1:1:128j]
rr = np.hypot(xx, yy)
rng_ceu = np.random.default_rng(7)
luz = np.full((128, 128), 0.93)
for _ in range(26):
    cx, cy, cr = rng_ceu.uniform(-0.8, 0.8), rng_ceu.uniform(-0.8, 0.8), rng_ceu.uniform(0.05, 0.2)
    dd = np.hypot(xx - cx, yy - cy) / cr
    luz = np.where(dd < 1, luz * 0.86, np.where(dd < 1.2, np.minimum(luz * 1.07, 1), luz))
borda = np.clip((0.93 - rr) * 40, 0, 1)
for nome_ceu, base in (("lua", (232, 234, 245)), ("sol", (255, 226, 120))):
    k = luz if nome_ceu == "lua" else 1.08 - 0.25 * rr ** 2
    im = np.dstack([np.clip(c * k, 0, 255) for c in base] + [255 * borda]).astype(np.uint8)
    Image.fromarray(im).save(os.path.join(MOD, "textures", PRE + nome_ceu + ".png"))

# Meteoro: rocha escura com rachaduras de lava
pontos = np.random.default_rng(3).uniform(0, 16, (9, 2))
gy, gx = np.mgrid[0:16, 0:16] + 0.5
dist = np.sort([np.minimum(abs(gx - a), 16 - abs(gx - a)) ** 2 + np.minimum(abs(gy - b), 16 - abs(gy - b)) ** 2 for a, b in pontos], axis=0) ** 0.5
fenda = np.clip(1.4 - (dist[1] - dist[0]), 0, 1)[..., None]
rocha = np.array([62, 44, 40]) * np.random.default_rng(4).uniform(0.75, 1.25, (16, 16, 1))
im = rocha * (1 - fenda) + np.array([255, 150, 40]) * fenda
Image.fromarray(np.clip(im, 0, 255).astype(np.uint8)).save(os.path.join(MOD, "textures", PRE + "meteoro.png"))


def som(nome, onda):
    onda = np.clip(onda / np.abs(onda).max() * 0.8, -1, 1)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "3", os.path.join(MOD, "sounds", PRE + nome + ".ogg")],
                   input=(onda * 32767).astype("<i2").tobytes(), check=True)


def varredura(a, b, dur):
    t = np.arange(int(SR * dur)) / SR
    return t, np.sin(2 * np.pi * np.cumsum(a * (b / a) ** (t / dur)) / SR)


def tempo_(dur):
    return np.arange(int(SR * dur)) / SR


def ruido(t, corte):
    """Ruído suave: quanto menor o corte, mais grave."""
    n = max(1, int(SR / corte))
    return np.convolve(rng.normal(size=t.size + n - 1), np.ones(n) / np.sqrt(n), "valid")


def eco(x, atraso, ganho, vezes):
    passo = int(SR * atraso)
    out = np.concatenate([x, np.zeros(passo * vezes)])
    for i in range(1, vezes + 1):
        out[passo * i:passo * i + x.size] += x * ganho ** i
    return out


# Poder: explosão grave
t, s = varredura(420, 38, 0.9)
som("poder", s * np.exp(-t * 4) + 0.7 * ruido(t, 900) * np.exp(-t * 6))
# Raio curto, sem explosão
t, s = varredura(1500, 220, 0.3)
som("raio", (s + 0.4 * np.sign(s)) * np.exp(-t * 9))
# Espaço: portal que abre e estala
t, s = varredura(110, 900, 0.55)
som("espaco", eco((s + 0.6 * ruido(t, 2500)) * (t / 0.55) ** 2 * np.minimum(1, (0.55 - t) * 40), 0.09, 0.4, 3))
# Realidade: sinos desafinados e ondulando
t = tempo_(1.1)
s = sum(np.sin(2 * np.pi * f * t + 3 * np.sin(2 * np.pi * 5 * t)) * np.exp(-t * k) for f, k in ((523, 3), (740, 4), (988, 5), (1397, 6)))
som("realidade", s)
# Mente: coro que sobe por dentro da cabeça
t = tempo_(1.2)
s = sum(np.sin(2 * np.pi * (f + d) * t * (1 + 0.04 * t)) for f in (220, 277, 330) for d in (-1.5, 0, 1.8))
som("mente", s * np.sin(np.pi * t / 1.2) * (1 + 0.4 * np.sin(2 * np.pi * 7 * t)))
# Tempo: tique-taque que desacelera até parar
t = tempo_(2.0)
s = 0.35 * np.sin(2 * np.pi * np.cumsum(260 * np.exp(-t * 1.6) + 30) / SR) * np.exp(-t * 1.2)
quando, passo = 0.0, 0.11
while quando < 1.75:
    i = int(quando * SR)
    k = tempo_(0.04)
    s[i:i + k.size] += (np.sin(2 * np.pi * 2400 * k) * np.exp(-k * 160))[: s.size - i]
    quando, passo = quando + passo, passo * 1.38
som("tempo", s)
# Alma: sopro com vozes caindo
t = tempo_(2.4)
s = sum(np.sin(2 * np.pi * np.cumsum(f * (1 - 0.12 * t) * (1 + 0.02 * np.sin(2 * np.pi * 4.5 * t))) / SR) for f in (330, 392, 494))
som("alma", (s + 0.8 * ruido(t, 1500)) * np.sin(np.pi * t / 2.4) ** 1.5)
# Buraco negro: ronco grave crescente
t = tempo_(5.8)
s = np.sin(2 * np.pi * 41 * t) + 0.7 * np.sin(2 * np.pi * 61.5 * t + 2 * np.sin(2 * np.pi * 0.8 * t)) + 0.9 * ruido(t, 260)
som("buraco", s * np.minimum(1, t / 0.6) * (0.5 + 0.5 * t / 5.8) * np.minimum(1, (5.8 - t) * 5))
# Ovelha: "méé" sintetizado
t = tempo_(0.9)
fase = np.cumsum(330 + 14 * np.sin(2 * np.pi * 9 * t) - 40 * t) / SR
s = sum(np.sin(2 * np.pi * fase * h) * g for h, g in ((1, 0.5), (2, 1), (3, 0.9), (4, 0.4), (6, 0.35)))
som("ovelha", s * (1 + 0.5 * np.sin(2 * np.pi * 9 * t)) * np.minimum(1, t * 25) * np.minimum(1, (0.9 - t) * 6))
# Trocar e encaixar joia
t = tempo_(0.12)
som("troca", 0.5 * np.sin(2 * np.pi * 1320 * t) * np.exp(-t * 40))
t = tempo_(0.9)
som("encaixe", sum(np.sin(2 * np.pi * f * t) * np.exp(-t * 5) * (t > d) for f, d in ((523, 0), (659, 0.08), (784, 0.16), (1047, 0.24))))
# Desejo: acorde das seis joias subindo, com sinos no fim
t = tempo_(2.6)
s = sum(np.sin(2 * np.pi * f * t) * np.clip((t - i * 0.14) * 6, 0, 1) for i, f in enumerate((131, 196, 262, 330, 392, 523)))
s = s * np.exp(-np.maximum(t - 1.1, 0) * 2.2) + 1.5 * sum(np.sin(2 * np.pi * f * t) * np.exp(-np.maximum(t - 1, 0) * 5) * (t > 1) for f in (1047, 1319, 1568))
som("desejo", s * np.minimum(1, (2.6 - t) * 4))
# Estalo: estalo seco, silêncio e um grave enorme com vento de pó
t = tempo_(4.2)
clique = (rng.normal(size=t.size) + np.sin(2 * np.pi * 1900 * t)) * np.exp(-t * 110)
depois = np.maximum(t - 0.28, 0)
grave = np.sin(2 * np.pi * np.cumsum(34 + 50 * np.exp(-depois * 5)) / SR) * np.exp(-depois * 1.7) * (t > 0.28)
vento = ruido(t, 1800) * np.clip((t - 0.9) / 0.8, 0, 1) * np.clip((4.2 - t) / 1.6, 0, 1)
som("estalo", 0.9 * clique + 2.2 * grave + 0.35 * vento)
