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

# Tela verde do tempo parado
salvar(Image.new("RGBA", (16, 16), (53, 224, 106, 45)), "tempo")

# Brilho redondo das partículas
g = np.hypot(*(np.mgrid[0:16, 0:16] - 7.5)) / 7.5
im = np.full((16, 16, 4), 255, "uint8")
im[..., 3] = (np.clip(1 - g, 0, 1) ** 0.8 * 255).astype("uint8")
Image.fromarray(im).save(os.path.join(MOD, "textures", PRE + "brilho.png"))

# Sons
SR = 44100


def som(nome, onda):
    onda = np.clip(onda / np.abs(onda).max() * 0.8, -1, 1)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "3", os.path.join(MOD, "sounds", PRE + nome + ".ogg")],
                   input=(onda * 32767).astype("<i2").tobytes(), check=True)


def varredura(a, b, dur):
    t = np.arange(int(SR * dur)) / SR
    return t, np.sin(2 * np.pi * np.cumsum(a * (b / a) ** (t / dur)) / SR)


t, s = varredura(900, 60, 0.6)
som("disparo", (s + 0.5 * rng.normal(size=t.size) * np.exp(-t * 9)) * np.exp(-t * 5))
t, s = varredura(200, 1400, 0.5)
som("teleporte", s * np.sin(np.pi * t / 0.5) * (1 + 0.5 * np.sin(2 * np.pi * 30 * t)))
t = np.arange(int(SR * 1.6)) / SR
clique = rng.normal(size=t.size) * np.exp(-t * 90)
grave = np.sin(2 * np.pi * 48 * t) * np.exp(-np.maximum(t - 0.12, 0) * 3) * (t > 0.12)
som("estalo", clique * 1.2 + grave)
