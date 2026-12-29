"""Gera a arte dos desejos de dimensão, incursão e recomeço: modelos .b3d animados, texturas e sons."""
import os
import struct
import subprocess

import numpy as np
from PIL import Image

MOD = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "manopla_infinito")
PRE = "manopla_infinito_"
SR = 44100
rng = np.random.default_rng(11)
PX = 16  # pixels por bloco


def salvar(im, nome):
    Image.fromarray(np.clip(im, 0, 255).astype(np.uint8)).save(os.path.join(MOD, "textures", PRE + nome + ".png"))


def cor(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float)


# ---------- modelos ----------
class Modelo:
    """Caixas e cristais presos a ossos. Cada face ganha um pedaço da textura."""

    def __init__(self, lado=128):
        self.lado = lado
        self.tex = np.zeros((lado, lado, 4))
        self.x = self.y = self.fila = 0
        self.vert, self.tri = [], []
        self.ossos = {}

    def osso(self, nome, pivo, pai=None):
        self.ossos[nome] = {"pivo": np.array(pivo, float), "pai": pai, "ids": [], "giros": {}}

    def espaco(self, w, h):
        w, h = max(1, int(np.ceil(w))), max(1, int(np.ceil(h)))
        if self.x + w > self.lado:
            self.x, self.y, self.fila = 0, self.y + self.fila, 0
        assert self.y + h <= self.lado, "textura cheia"
        x, y = self.x, self.y
        self.x += w
        self.fila = max(self.fila, h)
        return x, y, w, h

    def face(self, osso, pontos, pintura, w, h, nome):
        x, y, w, h = self.espaco(w, h)
        im = pintura(nome, w, h)
        if im.shape[2] == 3:
            im = np.dstack([im, np.full((h, w), 255.0)])
        self.tex[y:y + h, x:x + w] = im
        n = np.cross(pontos[1] - pontos[0], pontos[2] - pontos[0])
        n = n / np.linalg.norm(n)
        e = 0.02
        uv = [(x + e, y + h - e), (x + e, y + e), (x + w - e, y + e), (x + w - e, y + h - e)]
        if len(pontos) == 3:
            uv = [(x + e, y + h - e), (x + w / 2, y + e), (x + w - e, y + h - e)]
        i = len(self.vert)
        for p, (u, v) in zip(pontos, uv):
            self.vert.append((*p, *n, u / self.lado, v / self.lado))
            self.ossos[osso]["ids"].append(len(self.vert) - 1)
        self.tri.append((i, i + 1, i + 2))
        if len(pontos) == 4:
            self.tri.append((i, i + 2, i + 3))

    def caixa(self, osso, a, b, pintura):
        (x0, y0, z0), (x1, y1, z1) = a, b
        p = lambda *c: np.array(c, float)
        w, h, d = (x1 - x0) * PX, (y1 - y0) * PX, (z1 - z0) * PX
        # A frente da criatura olha para +Z.
        self.face(osso, [p(x1, y0, z1), p(x1, y1, z1), p(x0, y1, z1), p(x0, y0, z1)], pintura, w, h, "frente")
        self.face(osso, [p(x0, y0, z0), p(x0, y1, z0), p(x1, y1, z0), p(x1, y0, z0)], pintura, w, h, "tras")
        self.face(osso, [p(x1, y0, z0), p(x1, y1, z0), p(x1, y1, z1), p(x1, y0, z1)], pintura, d, h, "lado")
        self.face(osso, [p(x0, y0, z1), p(x0, y1, z1), p(x0, y1, z0), p(x0, y0, z0)], pintura, d, h, "lado")
        self.face(osso, [p(x0, y1, z0), p(x0, y1, z1), p(x1, y1, z1), p(x1, y1, z0)], pintura, w, d, "topo")
        self.face(osso, [p(x0, y0, z1), p(x0, y0, z0), p(x1, y0, z0), p(x1, y0, z1)], pintura, w, d, "baixo")

    def cristal(self, osso, base, ponta, r, pintura):
        """Ponta de cristal de quatro lados, inclinada da base até a ponta."""
        base, ponta = np.array(base, float), np.array(ponta, float)
        eixo = (ponta - base) / np.linalg.norm(ponta - base)
        u = np.cross(eixo, [0, 0, 1] if abs(eixo[2]) < 0.9 else [1, 0, 0])
        u /= np.linalg.norm(u)
        v = np.cross(eixo, u)
        meio = base + (ponta - base) * 0.35
        anel = [meio + r * (np.cos(k * np.pi / 2) * u + np.sin(k * np.pi / 2) * v) for k in range(4)]
        alt = np.linalg.norm(ponta - base) * PX
        for k in range(4):
            a, b = anel[k], anel[(k + 1) % 4]
            for tri, h in (([a, ponta, b], alt * 0.65), ([b, base, a], alt * 0.35)):
                # Normal sempre para fora.
                n = np.cross(tri[1] - tri[0], tri[2] - tri[0])
                if np.dot(n, sum(tri) / 3 - (base + ponta) / 2) < 0:
                    tri = tri[::-1]
                self.face(osso, tri, pintura, max(3, r * 2 * PX), max(3, h), "cristal")

    def girar(self, osso, quadro, graus, eixo="x"):
        self.ossos[osso]["giros"].setdefault(quadro, []).append((eixo, graus))

    def gravar(self, nome, quadros):
        def pedaco(tag, dados):
            return tag.encode() + struct.pack("<i", len(dados)) + dados

        def no(nome_, pos, dentro):
            return pedaco("NODE", nome_.encode() + b"\0" + struct.pack("<10f", *pos, 1, 1, 1, 1, 0, 0, 0) + dentro)

        def quat(giros):
            q = np.array([1.0, 0, 0, 0])
            for eixo, g in giros:
                m = np.radians(g) / 2
                r = np.zeros(4)
                r[0], r[1 + "xyz".index(eixo)] = np.cos(m), np.sin(m)
                a, b = q, r
                q = np.array([a[0] * b[0] - a[1:] @ b[1:], *(a[0] * b[1:] + b[0] * a[1:] + np.cross(a[1:], b[1:]))])
            return q

        def osso(n):
            o = self.ossos[n]
            pai = self.ossos[o["pai"]]["pivo"] if o["pai"] else np.zeros(3)
            pos = o["pivo"] - pai
            dentro = pedaco("BONE", b"".join(struct.pack("<if", i, 1.0) for i in o["ids"]))
            giros = dict(o["giros"])
            giros.setdefault(0, [])
            chaves = b"".join(struct.pack("<i7f", q + 1, *pos, *quat(g)) for q, g in sorted(giros.items()))
            dentro += pedaco("KEYS", struct.pack("<i", 5) + chaves)
            for f, dados in self.ossos.items():
                if dados["pai"] == n:
                    dentro += osso(f)
            return no(n, pos, dentro)

        vrts = struct.pack("<3i", 1, 1, 2) + b"".join(struct.pack("<8f", *v) for v in self.vert)
        tris = struct.pack("<i", 0) + b"".join(struct.pack("<3i", *t) for t in self.tri)
        malha = pedaco("MESH", struct.pack("<i", 0) + pedaco("VRTS", vrts) + pedaco("TRIS", tris))
        corpo = malha + pedaco("ANIM", struct.pack("<2if", 0, quadros, 25.0))
        corpo += b"".join(osso(n) for n, o in self.ossos.items() if not o["pai"])
        tudo = struct.pack("<i", 1)
        tudo += pedaco("TEXS", b"t.png\0" + struct.pack("<2i5f", 1, 2, 0, 0, 1, 1, 0))
        tudo += pedaco("BRUS", struct.pack("<i", 1) + b"m\0" + struct.pack("<5f3i", 1, 1, 1, 1, 0, 1, 0, 0))
        tudo += no("raiz", (0, 0, 0), corpo)
        with open(os.path.join(MOD, "models", PRE + nome + ".b3d"), "wb") as f:
            f.write(pedaco("BB3D", tudo))
        salvar(self.tex, nome)


def pele(base, variacao=0.12, brilho=None, chance=0.0, sombra=True):
    """Pintura com ruído, luz de cima e rachaduras brilhantes opcionais."""
    def pintar(face, w, h):
        k = 1 + rng.uniform(-variacao, variacao, (h, w, 1))
        if sombra and face not in ("topo", "baixo"):
            k = k * np.linspace(1.12, 0.78, h)[:, None, None]
        k = k * {"topo": 1.15, "baixo": 0.6}.get(face, 1)
        im = np.clip(cor(base) * k, 0, 255)
        if brilho is not None and w > 3 and h > 3:
            for _ in range(int(np.ceil(w * h * chance))):
                x, y = rng.integers(0, w), rng.integers(0, h)
                for _ in range(rng.integers(3, 7)):
                    im[y % h, x % w] = cor(brilho)
                    x, y = x + rng.integers(-1, 2), y + rng.integers(0, 2)
        return im
    return pintar


def gema(base):
    def pintar(_, w, h):
        t = np.linspace(1.45, 0.75, h)[:, None, None] * (1 + rng.uniform(-0.08, 0.08, (h, w, 1)))
        im = np.clip(cor(base) * t, 0, 255)
        im[:, : max(1, w // 4)] = np.clip(im[:, : max(1, w // 4)] * 1.3 + 25, 0, 255)
        return im
    return pintar


def com_rosto(pintura, desenhar):
    def pintar(face, w, h):
        im = pintura(face, w, h)
        if face == "frente":
            desenhar(im, w, h)
        return im
    return pintar


def andar(m, pernas, graus, inicio=50, passo=5):
    for i, (n, fase) in enumerate(pernas):
        for q, s in ((0, 0), (1, 1), (2, 0), (3, -1), (4, 0)):
            m.girar(n, inicio + q * passo, s * graus * fase)


# Golem de Cristal: pedra escura rachada, com cristais nas costas e nos ombros
def golem():
    m = Modelo(128)
    pedra = pele("#4a3f6b", 0.14, "#6ff2ff", 0.012)
    m.osso("corpo", (0, 1.0, 0))
    m.osso("cabeca", (0, 2.3, 0.1), "corpo")
    m.osso("braco_d", (0.85, 2.15, 0), "corpo")
    m.osso("braco_e", (-0.85, 2.15, 0), "corpo")
    m.osso("perna_d", (0.38, 1.0, 0))
    m.osso("perna_e", (-0.38, 1.0, 0))
    m.caixa("corpo", (-0.7, 1.35, -0.42), (0.7, 2.35, 0.42), pedra)
    m.caixa("corpo", (-0.5, 0.95, -0.32), (0.5, 1.35, 0.32), pedra)

    def rosto(im, w, h):
        for x in (1, w - 4):
            im[h // 2 - 1:h // 2 + 1, x:x + 3] = cor("#9ffaff")
        im[h - 2, 3:w - 3] = cor("#2a2342")
    m.caixa("cabeca", (-0.35, 2.3, -0.25), (0.35, 2.85, 0.45), com_rosto(pedra, rosto))
    m.cristal("cabeca", (0, 2.8, 0), (0, 3.35, -0.1), 0.13, gema("#b06bff"))
    for s, n in ((1, "braco_d"), (-1, "braco_e")):
        a, b = sorted((s * 0.72, s * 1.14))
        m.caixa(n, (a, 1.2, -0.24), (b, 2.3, 0.24), pedra)
        a, b = sorted((s * 0.68, s * 1.22))
        m.caixa(n, (a, 0.55, -0.3), (b, 1.2, 0.3), pele("#5b4d85", 0.14, "#6ff2ff", 0.02))
        m.cristal(n, (s * 0.95, 2.2, 0), (s * 1.3, 2.95, -0.1), 0.17, gema("#4fdcff"))
        m.cristal(n, (s * 0.8, 2.2, -0.1), (s * 0.85, 2.7, -0.35), 0.12, gema("#ff7ad9"))
        p = "perna_d" if s > 0 else "perna_e"
        a, b = sorted((s * 0.14, s * 0.62))
        m.caixa(p, (a, 0, -0.26), (b, 1.0, 0.26), pedra)
    for x, y, h, c in ((-0.35, 1.9, 0.9, "#b06bff"), (0.3, 2.0, 1.1, "#4fdcff"), (0, 1.6, 0.8, "#ff7ad9")):
        m.cristal("corpo", (x, y, -0.35), (x * 1.5, y + h * 0.7, -0.35 - h * 0.7), 0.18, gema(c))
    for q, g in ((0, 0), (20, 3), (40, 0)):
        m.girar("corpo", q, g)
        m.girar("braco_d", q, -g, "z")
        m.girar("braco_e", q, g, "z")
    andar(m, (("perna_d", 1), ("perna_e", -1), ("braco_d", -0.8), ("braco_e", 0.8)), 32)
    for n in ("braco_d", "braco_e"):
        for q, g in ((80, 0), (86, -125), (90, -30), (96, 0)):
            m.girar(n, q, g)
    m.gravar("golem", 100)


# Medusa Astral: sino transparente que flutua, com tentáculos em ondas
def medusa():
    m = Modelo(128)

    def gel(base, alfa):
        p = pele(base, 0.08)

        def pintar(face, w, h):
            im = p(face, w, h)
            a = np.full((h, w), float(alfa))
            for _ in range(w * h // 40):
                a[rng.integers(0, h), rng.integers(0, w)] = 255
            if w > 4 and h > 4:
                a[[0, -1], :] = a[:, [0, -1]] = min(255, alfa + 60)
            return np.dstack([im, a])
        return pintar
    m.osso("sino", (0, 1.3, 0))
    m.caixa("sino", (-0.32, 1.35, -0.32), (0.32, 1.85, 0.32), pele("#fff0a8", 0.1, "#ff9df0", 0.03))
    m.caixa("sino", (-0.7, 1.25, -0.7), (0.7, 1.9, 0.7), gel("#c77dff", 120))
    m.caixa("sino", (-0.5, 1.9, -0.5), (0.5, 2.15, 0.5), gel("#e0a6ff", 130))
    k = 0
    for x in (-0.5, 0, 0.5):
        for z in (-0.5, 0, 0.5):
            if x == 0 and z == 0:
                continue
            a, b = "t%d" % k, "u%d" % k
            c = "#7df9ff" if k % 2 else "#ff9df0"
            m.osso(a, (x, 1.25, z), "sino")
            m.osso(b, (x, 0.65, z), a)
            m.caixa(a, (x - 0.07, 0.65, z - 0.07), (x + 0.07, 1.25, z + 0.07), gel(c, 190))
            m.caixa(b, (x - 0.045, 0.05, z - 0.045), (x + 0.045, 0.65, z + 0.045), gel(c, 160))
            for q in range(0, 101, 10):
                f = q / 50 * 2 * np.pi + k * 0.8
                m.girar(a, q, 14 * np.sin(f) + x * 0)
                m.girar(a, q, 10 * np.cos(f), "z")
                m.girar(b, q, 24 * np.sin(f - 1.1))
            k += 1
    m.gravar("medusa", 100)


# Rastejante do Vazio: baixo, comprido, com seis pernas e olhos magenta
def rastejante():
    m = Modelo(128)
    casca = pele("#1d2244", 0.2, "#ff3fd0", 0.008)
    m.osso("corpo", (0, 0.6, 0))
    m.osso("cabeca", (0, 0.7, 0.6), "corpo")
    m.osso("cauda", (0, 0.7, -0.7), "corpo")
    m.caixa("corpo", (-0.32, 0.42, -0.1), (0.32, 0.92, 0.6), casca)
    m.caixa("corpo", (-0.26, 0.45, -0.75), (0.26, 0.85, -0.1), casca)

    def rosto(im, w, h):
        for x, y in ((1, 2), (w - 3, 2), (2, 5), (w - 4, 5)):
            im[y:y + 2, x:x + 2] = cor("#ff5fe0")
        im[h - 2, 1:w - 1:2] = cor("#e8ecff")
    m.caixa("cabeca", (-0.3, 0.45, 0.6), (0.3, 0.98, 1.15), com_rosto(casca, rosto))
    m.cristal("cabeca", (0.18, 0.95, 0.75), (0.42, 1.45, 0.55), 0.08, gema("#ff3fd0"))
    m.cristal("cabeca", (-0.18, 0.95, 0.75), (-0.42, 1.45, 0.55), 0.08, gema("#ff3fd0"))
    for i, z in enumerate((0.4, 0.05, -0.35)):
        m.cristal("corpo", (0, 0.85, z), (0, 1.4 - i * 0.1, z - 0.3), 0.11, gema("#8a5bff"))
    m.caixa("cauda", (-0.1, 0.6, -1.4), (0.1, 0.8, -0.7), casca)
    m.cristal("cauda", (0, 0.7, -1.35), (0, 1.05, -1.9), 0.13, gema("#ff3fd0"))
    pernas = []
    for i, z in enumerate((0.42, 0.0, -0.45)):
        for s in (1, -1):
            n = "p%d%d" % (i, s > 0)
            m.osso(n, (s * 0.3, 0.6, z), "corpo")
            a, b = sorted((s * 0.3, s * 0.72))
            m.caixa(n, (a, 0.52, z - 0.07), (b, 0.68, z + 0.07), casca)
            a, b = sorted((s * 0.6, s * 0.74))
            m.caixa(n, (a, 0, z - 0.07), (b, 0.55, z + 0.07), pele("#343c78", 0.15))
            pernas.append((n, s * (1 if i % 2 else -1)))
    for q, g in ((0, 0), (20, 10), (40, 0)):
        m.girar("cauda", q, -g)
        m.girar("cabeca", q, g / 3)
    andar(m, pernas, 30)
    for q, g in ((50, 14), (60, -14), (70, 14)):
        m.girar("cauda", q, g, "y")
    for q, g in ((80, 0), (85, -35), (90, 15), (96, 0)):
        m.girar("cabeca", q, g)
    m.gravar("rastejante", 100)


# Saltitante: bolinha fofa de orelhas compridas
def saltitante():
    m = Modelo(64)
    pelo = pele("#e9dcff", 0.05, "#a8f0ff", 0.01)
    m.osso("corpo", (0, 0.15, 0))
    m.osso("orelha_d", (0.17, 0.75, 0), "corpo")
    m.osso("orelha_e", (-0.17, 0.75, 0), "corpo")
    m.osso("pe_d", (0.2, 0.15, 0.05))
    m.osso("pe_e", (-0.2, 0.15, 0.05))

    def rosto(im, w, h):
        for x in (1, w - 4):
            im[3:7, x:x + 3] = cor("#241a4a")
            im[3, x] = im[4, x + 1] = cor("#ffffff")
        im[6, w // 2 - 1:w // 2 + 1] = cor("#ff8ac8")
        im[7, 1] = im[7, w - 2] = cor("#ffb8dc")
    m.caixa("corpo", (-0.36, 0.1, -0.36), (0.36, 0.78, 0.36), com_rosto(pelo, rosto))
    m.caixa("corpo", (-0.12, 0.3, -0.52), (0.12, 0.54, -0.36), pele("#ffffff", 0.03))
    for s, n, p in ((1, "orelha_d", "pe_d"), (-1, "orelha_e", "pe_e")):
        a, b = sorted((s * 0.08, s * 0.27))
        m.caixa(n, (a, 0.75, -0.06), (b, 1.4, 0.06), com_rosto(pelo, lambda im, w, h: im.__setitem__((slice(1, h - 1), slice(1, w - 1)), cor("#ff9ad0"))))
        a, b = sorted((s * 0.07, s * 0.33))
        m.caixa(p, (a, 0, -0.15), (b, 0.15, 0.42), pele("#cfc0f0", 0.05))
        for q, g in ((0, 0), (20, 9), (40, 0), (50, 0), (56, -40), (64, 25), (70, 0)):
            m.girar(n, q, g)
            m.girar(n, q, s * -8, "z")
        for q, g in ((50, 0), (57, 55), (65, 20), (70, 0)):
            m.girar(p, q, g)
    for q, g in ((0, 0), (50, 0), (56, -14), (64, 10), (70, 0)):
        m.girar("corpo", q, g)
    m.gravar("saltitante", 100)


# ---------- a outra Terra ----------
def terra():
    larg, alt = 128, 64
    lon = np.linspace(0, 2 * np.pi, larg, endpoint=False)
    lat = np.linspace(np.pi / 2, -np.pi / 2, alt)
    lo, la = np.meshgrid(lon, lat)
    p = np.stack([np.cos(la) * np.cos(lo), np.sin(la), np.cos(la) * np.sin(lo)], -1)

    def campo(oitavas, escala):
        s = np.zeros((alt, larg))
        for o in range(oitavas):
            for _ in range(7):
                d = rng.normal(size=3)
                d *= escala * 2 ** o / np.linalg.norm(d)
                s += np.sin(p @ d + rng.uniform(0, 7)) / 2 ** o
        return s
    relevo, nuvem = campo(4, 2.2), campo(4, 3.5)
    im = np.where((relevo > 0.9)[..., None], cor("#4c9a3f"), cor("#1f5fae"))
    im = np.where((relevo > 2.6)[..., None], cor("#a98d55"), im)
    im = np.where(((relevo > 0.4) & (relevo <= 0.9))[..., None], cor("#3b86d0"), im)
    im = np.where((np.abs(la) + relevo * 0.02 > 1.25)[..., None], cor("#f2f7ff"), im)
    im = np.where((nuvem > 2.4)[..., None], im * 0.25 + 190, im)
    # Rachaduras de lava, porque ela está vindo destruir tudo.
    for _ in range(9):
        x, y = rng.integers(0, larg), rng.integers(12, 52)
        for _ in range(26):
            im[y % alt, x % larg] = cor("#ff7a2a")
            x, y = x + rng.integers(-1, 2), np.clip(y + rng.integers(-1, 2), 4, 59)
    salvar(im, "terra")
    linhas, colunas, aneis = [], 28, 16
    for i in range(aneis + 1):
        a = np.pi / 2 - np.pi * i / aneis
        for j in range(colunas + 1):
            b = 2 * np.pi * j / colunas
            linhas.append("v %.4f %.4f %.4f" % (np.cos(a) * np.cos(b), np.sin(a), np.cos(a) * np.sin(b)))
            linhas.append("vt %.4f %.4f" % (j / colunas, 1 - i / aneis))
            linhas.append("vn %.4f %.4f %.4f" % (np.cos(a) * np.cos(b), np.sin(a), np.cos(a) * np.sin(b)))
    for i in range(aneis):
        for j in range(colunas):
            a = i * (colunas + 1) + j + 1
            b = a + colunas + 1
            linhas.append("f " + " ".join("%d/%d/%d" % (k, k, k) for k in (a, a + 1, b + 1, b)))
    with open(os.path.join(MOD, "models", PRE + "terra.obj"), "w") as f:
        f.write("\n".join(linhas) + "\n")


# ---------- blocos da dimensão ----------
def blocos():
    def base(c, v=0.12):
        return cor(c) * (1 + rng.uniform(-v, v, (16, 16, 1)))
    terra_ = base("#3d2f63", 0.16)
    salvar(terra_, "astral_terra")
    topo = base("#2fb8a8", 0.14)
    for _ in range(14):
        topo[rng.integers(0, 16), rng.integers(0, 16)] = cor("#8dfff0")
    salvar(topo, "astral_grama")
    lado = terra_.copy()
    for x in range(16):
        h = rng.integers(3, 6)
        lado[:h, x] = topo[:h, x]
    salvar(lado, "astral_grama_lado")
    pedra = base("#54497f", 0.1)
    for _ in range(6):
        x, y = rng.integers(0, 16, 2)
        for _ in range(7):
            pedra[y % 16, x % 16] = cor("#3a315c")
            x, y = x + rng.integers(0, 2), y + rng.integers(-1, 2)
    salvar(pedra, "astral_pedra")
    gy, gx = np.mgrid[0:16, 0:16]
    for nome, c in (("roxo", "#a45bff"), ("ciano", "#48dcff"), ("rosa", "#ff6fd0")):
        k = 0.8 + 0.35 * (((gx + gy) // 4) % 2) + 0.2 * (((gx - gy) // 5) % 2) + rng.uniform(-0.05, 0.05, (16, 16))
        salvar(cor(c) * k[..., None] + 14, "astral_cristal_" + nome)
    tronco = cor("#2b1c45") * (0.75 + 0.5 * rng.uniform(0, 1, (1, 16, 1))) * (1 + rng.uniform(-0.1, 0.1, (16, 16, 1)))
    for _ in range(4):
        x, y = rng.integers(0, 16), rng.integers(0, 12)
        tronco[y:y + 4, x] = cor("#7dfff0")
    salvar(tronco, "astral_tronco")
    r = np.hypot(gx - 7.5, gy - 7.5)
    salvar(np.where((r.astype(int) % 3 == 0)[..., None], cor("#4a3370"), cor("#6b4f9c")), "astral_tronco_topo")
    folha = np.dstack([base("#ff7ad0", 0.25), np.where(rng.uniform(size=(16, 16)) < 0.2, 0, 255)])
    salvar(folha, "astral_folhas")
    flor = np.zeros((16, 16, 4))
    for x, h in ((3, 6), (7, 11), (8, 9), (12, 7), (5, 4), (10, 5)):
        flor[16 - h:, x] = [*cor("#2fd0b8"), 255]
        flor[16 - h - 1:16 - h + 1, x:x + 2] = [*cor("#fff29a" if h > 6 else "#8dfff0"), 255]
    salvar(flor, "astral_flor")
    # Portal: espiral em 8 quadros
    n = 48
    py, px = np.mgrid[-1:1:n * 1j, -1:1:n * 1j]
    r, a = np.hypot(px, py), np.arctan2(py, px)
    quadros = []
    for q in range(8):
        braco = np.sin(3 * a + 9 * r - q / 8 * 2 * np.pi) * 0.5 + 0.5
        c = cor("#2a0f5c") * (1 - braco[..., None]) + cor("#7de8ff") * braco[..., None]
        c = np.where((r > 0.8)[..., None], cor("#ffb347") * (0.8 + 0.4 * rng.uniform(size=(n, n, 1))), c)
        c = c + 160 * np.clip(0.25 - r, 0, 1)[..., None] * 4
        alfa = np.where(r < 0.8, 225, np.where(r < 0.97 - 0.1 * rng.uniform(size=(n, n)), 255, 0))
        quadros.append(np.dstack([c, alfa]))
    salvar(np.vstack(quadros), "portal")


# ---------- sons ----------
def som(nome, onda):
    onda = np.clip(onda / np.abs(onda).max() * 0.8, -1, 1)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "3", os.path.join(MOD, "sounds", PRE + nome + ".ogg")],
                   input=(onda * 32767).astype("<i2").tobytes(), check=True)


def ruido(n, corte):
    k = max(1, int(SR / corte))
    return np.convolve(rng.normal(size=n + k - 1), np.ones(k) / np.sqrt(k), "valid")


def sons():
    # Incursão: terremoto que cresce, com um coro grave
    d = 15.0
    t = np.arange(int(SR * d)) / SR
    sobe = (t / d) ** 1.6
    coro = sum(np.sin(2 * np.pi * f * t + 0.6 * np.sin(2 * np.pi * 0.35 * t + f)) for f in (55, 58.3, 82.4, 110, 116.5))
    som("incursao", (ruido(t.size, 160) * 1.1 + coro * 0.45 + ruido(t.size, 1200) * 0.25 * sobe) * (0.12 + sobe) * np.minimum(1, (d - t) * 6))
    # Aceleração: um tique-taque cada vez mais rápido até virar um tom
    d = 15.0
    t = np.arange(int(SR * d)) / SR
    freq = 1.5 * (60 / 1.5) ** (t / d)
    fase = np.cumsum(freq) / SR
    tique = np.exp(-(fase % 1) / freq * 60) * np.sin(2 * np.pi * np.where(fase.astype(int) % 2 == 0, 1500, 1100) * t)
    tom = np.sin(2 * np.pi * np.cumsum(70 * 10 ** (t / d)) / SR) * (t / d) ** 2 * 0.6
    som("acelera", (tique + tom) * (0.4 + 0.6 * t / d) * np.minimum(1, (d - t) * 6))
    # Renascer: acorde que abre depois do branco
    t = np.arange(int(SR * 3.5)) / SR
    s = sum(np.sin(2 * np.pi * f * t) * np.clip(t * 2 - i * 0.18, 0, 1) for i, f in enumerate((130.8, 196, 261.6, 329.6, 392, 659.3, 784)))
    som("renascer", s * np.exp(-np.maximum(t - 1.4, 0) * 1.6))
    # Criaturas da dimensão
    t = np.arange(int(SR * 0.7)) / SR
    som("cristal", sum(np.sin(2 * np.pi * f * t) * np.exp(-t * k) for f, k in ((1660, 7), (2490, 9), (3320, 12), (4150, 15))))
    t = np.arange(int(SR * 0.8)) / SR
    g = np.sign(np.sin(2 * np.pi * np.cumsum(95 - 45 * t / 0.8) / SR)) * 0.5 + ruido(t.size, 700) * 0.5
    som("rugido", np.convolve(g, np.ones(40) / 40, "same") * np.minimum(1, t * 14) * np.exp(-t * 3.2) * (1 + 0.5 * np.sin(2 * np.pi * 23 * t)))


for fazer in (golem, medusa, rastejante, saltitante, terra, blocos, sons):
    fazer()
