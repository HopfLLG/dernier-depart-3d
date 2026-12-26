#!/usr/bin/env python3
"""Malt Plakate, Plaene, Bildschirme und Schilder und legt alle Flaechen als .webp in godot/flaechen ab.
Braucht Pillow. Vorher: blender -b -P blender/flaechen.py"""
import json, math, os, random
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageStat
from pastell import bild as pastellbild
W = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROH, ZIEL = os.path.join(W, "bau", "flaechen"), os.path.join(W, "godot", "flaechen")
os.makedirs(ZIEL, exist_ok=True)
S = 2  # gemalt wird doppelt so gross
F = "/System/Library/Fonts/Supplemental/"
R = random.Random(3)


def schrift(art, g):
    n = {"fett": "Arial Bold.ttf", "norm": "Arial.ttf", "serif": "Georgia.ttf", "serif_f": "Georgia Bold.ttf", "kursiv": "Georgia Italic.ttf", "deko": "Futura.ttc"}[art]
    return ImageFont.truetype(F + n, int(g * S))


class Blatt:
    def __init__(s, b=512, h=512, f="#ffffff"):
        s.b, s.h = b, h
        s.i = Image.new("RGB", (b * S, h * S), f)
        s.d = ImageDraw.Draw(s.i)

    def r(s, x0, y0, x1, y1, f, rand=None, w=1, rund=0):
        s.d.rounded_rectangle([x0 * S, y0 * S, x1 * S, y1 * S], rund * S, f, rand, int(w * S))

    def e(s, x, y, a, b, f, rand=None, w=1):
        s.d.ellipse([(x - a) * S, (y - b) * S, (x + a) * S, (y + b) * S], f, rand, int(w * S))

    def p(s, pkt, f):
        s.d.polygon([(x * S, y * S) for x, y in pkt], f)

    def l(s, pkt, f, w=1):
        s.d.line([(x * S, y * S) for x, y in pkt], f, int(w * S), joint="curve")

    def t(s, x, y, text, art, g, f, anker="mm"):
        s.d.text((x * S, y * S), text, f, schrift(art, g), anchor=anker)

    def dazu(s, o, x, y):
        s.i.paste(o.i, (int(x * S), int(y * S)))


def striche(b, x0, y0, x1, y1, farbe, n, lang, dick, winkel=0.0, streu=0.5):
    """Pinselstriche in einer Flaeche; farbe(u, v) liefert RGB"""
    for _ in range(n):
        u, v = R.random(), R.random()
        c = farbe(u, v)
        if c is None:
            continue
        x, y = x0 + u * (x1 - x0), y0 + v * (y1 - y0)
        a = winkel + R.uniform(-streu, streu)
        c = tuple(max(0, min(255, int(k + R.gauss(0, 13)))) for k in c)
        l = lang * R.uniform(0.6, 1.3)
        p = [(max(x0, min(x1, x + q * l * math.cos(a))), max(y0, min(y1, y + q * l * math.sin(a)))) for q in (-0.5, 0.5)]
        b.l(p, c, dick * R.uniform(0.6, 1.4))


def mix(a, b, t):
    t = max(0, min(1, t))
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


# --- Vier eigene Landschaften im Stil des Impressionismus ---
def seerosen(u, v):
    c = mix((60, 98, 140), (120, 160, 150), 0.5 + 0.5 * math.sin(u * 7 + v * 3))
    for cx, cy in ((0.2, 0.3), (0.6, 0.45), (0.35, 0.7), (0.8, 0.75), (0.75, 0.2)):
        if ((u - cx) / 0.15) ** 2 + ((v - cy) / 0.055) ** 2 < 1:
            return (225, 150, 170) if ((u - cx) / 0.05) ** 2 + ((v - cy + 0.02) / 0.03) ** 2 < 1 else (90, 140, 80)
    return c


def heu(u, v):
    if v < 0.42:
        return mix((250, 190, 120), (170, 170, 205), 1 - v / 0.42)
    if abs(u - 0.42) < 0.17 * min(1, (v - 0.30) / 0.2) and v < 0.74:
        return mix((205, 140, 60), (110, 70, 80), (u - 0.25) / 0.34)
    return mix((190, 170, 80), (120, 140, 70), v) if u < 0.42 or v > 0.80 else (105, 100, 120)


def hafen(u, v):
    if (u - 0.68) ** 2 + ((v - 0.28) * 1.0) ** 2 < 0.0028:
        return (245, 110, 40)
    if v > 0.5 and abs(u - 0.68) < 0.03 + 0.05 * R.random():
        return (235, 140, 80)
    if abs(v - 0.62) < 0.02 and abs(u - 0.35) < 0.10:
        return (35, 45, 60)
    return mix((150, 165, 180), (225, 170, 140), v * 2) if v < 0.5 else mix((95, 125, 145), (60, 90, 115), (v - 0.5) * 2)


def mohn(u, v):
    if v < 0.38:
        return mix((125, 170, 215), (225, 230, 230), v / 0.38 + 0.3 * math.sin(u * 9))
    if v < 0.46:
        return (70, 105, 75)
    return (215, 55, 40) if R.random() < 0.28 * (v - 0.3) * 2 else mix((140, 165, 85), (95, 130, 60), v)


def gemaelde():
    b = Blatt()
    for i, f in enumerate((seerosen, heu, hafen, mohn)):
        x, y = (i % 2) * 256, (i // 2) * 256
        striche(b, x, y, x + 256, y + 256, f, 2600, 26, 7, 0.0 if i != 3 else 1.2, 0.5)
        striche(b, x, y, x + 256, y + 256, f, 5200, 13, 3.4, 0.1 if i != 3 else 1.3, 0.7)
    return b


def plakat():
    """Ausstellungsplakat, Seitenverhaeltnis 0,75 : 1,05 auf ein Quadrat gestaucht"""
    b = Blatt(512, 717, "#7c2d2a")
    b.r(18, 18, 494, 699, None, "#f0d9a8", 3)
    b.t(256, 92, "Cafés", "serif_f", 104, "#f6ead2")
    b.t(256, 176, "de Paris", "kursiv", 62, "#f0c070")
    # Cafétisch mit Tasse und Glas
    b.r(40, 226, 472, 560, "#e9c489"); striche(b, 40, 226, 472, 560, lambda u, v: mix((236, 190, 120), (196, 120, 80), v + 0.25 * math.sin(u * 8)), 1700, 30, 9)
    b.e(256, 520, 170, 34, "#5a2f22"); b.e(256, 512, 170, 32, "#f3ead8")
    b.e(200, 506, 60, 13, "#cfc4b2"); b.p([(160, 440), (240, 440), (228, 502), (172, 502)], "#ffffff"); b.e(200, 440, 40, 9, "#4a2616"); b.e(248, 465, 14, 17, None, "#ffffff", 6)
    b.p([(300, 380), (346, 380), (334, 500), (312, 500)], "#b8cf7c"); b.l([(300, 372), (312, 504), (334, 504), (346, 372)], "#fdfaf0", 4)
    b.t(256, 606, "EXPOSITION", "deko", 50, "#f6ead2"); b.t(256, 660, "à Lyon", "serif", 40, "#f0c070")
    return b


def plakat2():
    """Zwei Plakate nebeneinander: Licht und Farbe / Paris"""
    b = Blatt(512, 512)
    a = Blatt(256, 512, "#1f4d63")
    for i, c in enumerate(("#f2c14e", "#f08a4b", "#e4572e", "#a63d57", "#4b3f72")):
        a.e(128, 210, 104 - i * 20, 104 - i * 20, c)
    a.r(0, 214, 256, 330, "#1f4d63")
    for k in range(9):
        a.r(40 + k * 4, 224 + k * 11, 216 - k * 4 - (k % 3) * 14, 229 + k * 11, "#f2c14e")
    a.t(128, 376, "LUMIÈRE", "deko", 42, "#f7f0dc"); a.t(128, 420, "& COULEUR", "deko", 30, "#f2c14e"); a.t(128, 470, "Collection permanente", "norm", 15, "#cfe0e6")
    c = Blatt(256, 512, "#e8dcc0")
    c.r(0, 0, 256, 300, "#8fb8d0"); c.e(196, 74, 30, 30, "#fff2c4")
    c.p([(128, 40), (134, 40), (150, 170), (190, 330), (164, 330), (142, 252), (120, 252), (98, 330), (72, 330), (112, 170)], "#3b4a63")
    c.r(92, 246, 170, 254, "#3b4a63"); c.r(106, 170, 156, 176, "#3b4a63")
    for k in range(15):
        c.e(12 + k * 17, 322, 17, 20 + (k * 7) % 11, "#547a4c")
    c.r(0, 330, 256, 512, "#c8553d"); c.t(128, 392, "PARIS", "deko", 62, "#fbf1da"); c.t(128, 446, "ville des arts", "kursiv", 27, "#fbf1da")
    b.dazu(a, 0, 0); b.dazu(c, 256, 0)
    return b


def plan():
    b = Blatt(1024, 512, "#f2ede0")
    b.r(10, 10, 1014, 502, None, "#2b3a4a", 4); b.t(40, 50, "PLAN DU SOUS-SOL", "deko", 34, "#2b3a4a", "lm")
    k, ox, oz = 14.4, 50, 262
    for x0, x1, z0, z1, n, f in ((0, 44, -2, 2, "Couloir", "#c3d2e6"), (2, 14, -12, -2, "Atelier", "#f0d6a8"), (10, 17, 2, 9, "Surveill.", "#a9bdd8"), (18, 28, -11, -2, "Sortie nord", "#cfe0d2"), (24, 32, 2, 9, "Transport", "#e9c9a9"), (44, 64, -9, 11, "Quai", "#d8d2c2")):
        b.r(ox + x0 * k, oz + z0 * k, ox + x1 * k, oz + z1 * k, f, "#2b3a4a", 4)
        b.t(ox + (x0 + x1) / 2 * k, oz + (z0 + z1) / 2 * k, n, "fett", 21, "#2b3a4a")
    b.e(ox + 12, oz, 10, 10, "#c0392b"); b.t(ox + 6, oz + 60, "Vous êtes ici", "fett", 22, "#c0392b", "lm"); b.l([(ox + 14, oz + 46), (ox + 12, oz + 14)], "#c0392b", 3)
    b.r(560, 440, 586, 466, "#2e9e5b"); b.t(598, 453, "Sortie de secours", "norm", 19, "#2b3a4a", "lm")
    return b


def ecrans():
    b = Blatt(1024, 384, "#0c0f14")
    for n in range(12):
        i, j = n % 6, n // 6
        x, y = 12 + i * 168, 12 + j * 186
        if n == 10:
            b.r(x, y, x + 156, y + 174, "#07090c"); b.t(x + 78, y + 92, "PAS DE SIGNAL", "fett", 16, "#e04a3a")
        else:
            f = [(78, 98, 126), (92, 104, 112), (70, 92, 100)][n % 3]
            b.r(x, y, x + 156, y + 174, tuple(f))
            vx, vy = x + 50 + (n * 23) % 60, y + 66
            hell = tuple(int(c * 1.35) for c in f); dunkel = tuple(int(c * 0.6) for c in f)
            b.p([(x, y + 174), (vx - 16, vy + 20), (vx + 16, vy + 20), (x + 156, y + 174)], hell)
            b.p([(x, y), (vx - 16, vy - 16), (vx - 16, vy + 20), (x, y + 174)], tuple(int(c * 0.82) for c in f))
            b.r(vx - 16, vy - 16, vx + 16, vy + 20, dunkel)
            for q in range(n % 4):
                px, py = x + 34 + q * 38, y + 118 + (q * 17 + n * 9) % 30
                b.e(px, py - 24, 6, 7, dunkel); b.r(px - 8, py - 16, px + 8, py + 16, dunkel, rund=5)
            for z in range(0, 174, 4):
                b.l([(x, y + z), (x + 156, y + z)], tuple(int(c * 0.9) for c in f), 0.4)
        b.t(x + 8, y + 14, "CAM %02d" % (n + 1), "fett", 14, "#9fe39f", "lm"); b.e(x + 145, y + 14, 4, 4, "#e04a3a")
    return b


def brett():
    """Pinnwand mit Lieferscheinen"""
    b = Blatt(512, 512, "#a9794c")
    for _ in range(5200):
        x, y = R.random() * 512, R.random() * 512
        b.e(x, y, R.uniform(0.6, 2), R.uniform(0.6, 1.6), R.choice(["#8a5f38", "#c0915f", "#714b2a"]))
    for i in range(8):
        w, h = R.randint(96, 116), R.randint(140, 168)
        z = Image.new("RGBA", (w * S, h * S), R.choice(["#f7f4ec", "#f7f4ec", "#fff2a8", "#d9e8f2", "#f6d9d0"]))
        d = ImageDraw.Draw(z)
        d.rectangle([10 * S, 12 * S, (w - 30) * S, 20 * S], "#33475b")
        for k in range(9):
            d.rectangle([10 * S, (32 + k * 12) * S, (10 + R.randint(40, w - 24)) * S, (35 + k * 12) * S], "#8a8a8a")
        if i % 3 == 0:
            d.ellipse([(w - 46) * S, (h - 44) * S, (w - 12) * S, (h - 10) * S], None, "#c0392b", 3 * S)
        z = z.rotate(R.uniform(-6, 6), expand=True, resample=Image.BICUBIC)
        x, y = 14 + (i % 4) * 124, 24 + (i // 4) * 236 + R.randint(-6, 16)
        sch = Image.new("RGBA", z.size, (30, 15, 5, 110)); b.i.paste(sch, ((x + 4) * S, (y + 5) * S), z.split()[3].point(lambda a: a * 0.4))
        b.i.paste(z, (x * S, y * S), z)
        b.e(x + w / 2, y + 9, 5, 5, R.choice(["#d0312d", "#2f6fb2", "#e0a020", "#2e9e5b"]))
    return b


def tafel():
    """4 x 4 kleine Schilder"""
    b = Blatt(512, 512, "#e8e8e8")
    def feld(i, f): x, y = (i % 4) * 128, (i // 4) * 128; b.r(x, y, x + 128, y + 128, f); return x, y
    # 0,1: Notausgang (doppelt breit)
    b.r(0, 0, 256, 128, "#1f8a4c"); b.t(158, 64, "SORTIE", "fett", 42, "#ffffff"); b.p([(16, 64), (48, 34), (48, 52), (74, 52), (74, 76), (48, 76), (48, 94)], "#ffffff")
    x, y = feld(2, "#c62828"); b.r(x + 44, y + 40, x + 76, y + 108, "#fff", rund=8); b.r(x + 52, y + 24, x + 68, y + 40, "#fff"); b.l([(x + 68, y + 30), (x + 92, y + 44), (x + 94, y + 74)], "#fff", 6)
    x, y = feld(3, "#ffffff"); b.e(x + 64, y + 64, 50, 50, "#fff", "#c62828", 10); b.r(x + 32, y + 58, x + 86, y + 70, "#222"); b.l([(x + 28, y + 28), (x + 100, y + 100)], "#c62828", 10)
    x, y = feld(4, "#f5f5f0"); b.p([(x + 64, y + 12), (x + 118, y + 108), (x + 10, y + 108)], "#f2c100"); b.p([(x + 70, y + 38), (x + 50, y + 74), (x + 64, y + 74), (x + 56, y + 100), (x + 82, y + 64), (x + 68, y + 64)], "#1c1c1c")
    x, y = feld(5, "#f7f4ec"); b.e(x + 64, y + 64, 58, 58, "#fdfcf6", "#24303c", 7)   # Uhr 15:15
    for k in range(12): a = k * math.pi / 6; b.l([(x + 64 + 44 * math.sin(a), y + 64 - 44 * math.cos(a)), (x + 64 + 51 * math.sin(a), y + 64 - 51 * math.cos(a))], "#24303c", 4)
    b.l([(x + 64, y + 64), (x + 92, y + 70)], "#24303c", 7); b.l([(x + 64, y + 64), (x + 106, y + 64)], "#24303c", 4); b.e(x + 64, y + 64, 5, 5, "#c62828")
    x, y = feld(6, "#c9995c"); b.t(x + 64, y + 100, "FRAGILE", "fett", 24, "#8c1c13"); b.p([(x + 42, y + 20), (x + 86, y + 20), (x + 78, y + 52), (x + 68, y + 58), (x + 68, y + 76), (x + 80, y + 82), (x + 48, y + 82), (x + 60, y + 76), (x + 60, y + 58), (x + 50, y + 52)], "#8c1c13")
    x, y = feld(7, "#c9995c")
    for q in (36, 92): b.p([(x + q, y + 16), (x + q + 24, y + 48), (x + q + 9, y + 48), (x + q + 9, y + 96), (x + q - 9, y + 96), (x + q - 9, y + 48), (x + q - 24, y + 48)], "#26262b")
    b.r(x + 10, y + 104, x + 118, y + 114, "#26262b")
    x, y = feld(8, "#1d4e89"); b.t(x + 64, y + 44, "PERSONNEL", "fett", 18, "#fff"); b.t(x + 64, y + 72, "AUTORISÉ", "fett", 18, "#fff"); b.t(x + 64, y + 100, "UNIQUEMENT", "fett", 14, "#cfe0f2")
    x, y = feld(9, "#fbfbf8"); b.r(x, y, x + 128, y + 30, "#c0392b"); b.t(x + 64, y + 15, "MARDI", "fett", 18, "#fff"); b.t(x + 64, y + 80, "12", "serif_f", 74, "#222")
    x, y = feld(10, "#2b2f36")   # Bedienfeld
    for k in range(12): b.r(x + 14 + (k % 3) * 36, y + 12 + (k // 3) * 28, x + 42 + (k % 3) * 36, y + 32 + (k // 3) * 28, ["#e8c25a", "#d9d9d9", "#d9d9d9", "#7fb685"][k % 4], rund=4)
    x, y = feld(11, "#12202c"); b.t(x + 64, y + 34, "CAFÉ", "fett", 32, "#ffd68a"); b.t(x + 64, y + 66, "CHOCOLAT", "fett", 17, "#fff"); b.t(x + 64, y + 90, "THÉ · 1 €", "fett", 18, "#fff")
    w = Blatt(128, 128, "#f2c100")   # Warnstreifen, kachelt waagerecht
    for k in range(-3, 4): w.p([(k * 64, 128), (k * 64 + 32, 128), (k * 64 + 160, 0), (k * 64 + 128, 0)], "#1c1c1c")
    b.dazu(w, 0, 384)
    x, y = feld(13, "#10151c")   # Bildschirm
    b.r(x + 6, y + 8, x + 122, y + 24, "#2f6fb2")
    for k in range(6): b.r(x + 10, y + 34 + k * 14, x + 40 + (k * 37) % 70, y + 41 + k * 14, ["#7fd1a0", "#d9d9d9", "#f0c070"][k % 3])
    x, y = feld(14, "#e9e4d8")   # Tastatur
    for r in range(5):
        for k in range(9): b.r(x + 6 + k * 13, y + 14 + r * 21, x + 16 + k * 13, y + 31 + r * 21, "#4a4f58", rund=2)
    x, y = feld(15, "#181b20")   # Leuchtdioden
    for k in range(40):
        b.r(x + 8 + (k % 8) * 15, y + 12 + (k // 8) * 23, x + 18 + (k % 8) * 15, y + 18 + (k // 8) * 23, R.choice(["#35e07a", "#35e07a", "#1c5a38", "#ffb52e", "#2f8fff"]))
    return b


def ordner():
    """Zwei Fachreihen: oben Aktenordner, unten Buecher"""
    b = Blatt(512, 512, "#1e1712")
    x = 0
    while x < 512:
        w = min(R.randint(28, 36), 512 - x); c = R.choice(["#b03a2e", "#2f5fa8", "#2e7d5b", "#d9a02b", "#3a3f47", "#7a4a8a", "#c7c2b4"])
        b.r(x, 14 + R.randint(0, 6), x + w - 1.5, 256, c); b.r(x + 5, 48, x + w - 6, 118, "#f4f1e8"); b.l([(x + 8, 66), (x + w - 10, 66)], "#666", 2); b.l([(x + 8, 78), (x + w - 14, 78)], "#666", 2); b.e(x + w / 2, 204, 6, 6, "#15151a"); x += w
    x = 0
    while x < 512:
        w = min(R.randint(12, 30), 512 - x); h = R.randint(8, 66); c = R.choice(["#7b2d26", "#22403a", "#d3b27a", "#2b3a67", "#8d5b2f", "#c9563c", "#e6dcc6", "#4f6d7a"])
        b.r(x, 262 + h, x + w - 1, 512, c); b.r(x + 2, 280 + h, x + w - 3, 285 + h, "#e8c46a"); b.r(x + 2, 480, x + w - 3, 483, "#e8c46a"); x += w
    return b


def regen():
    b = Blatt(512, 512)
    for y in range(512):
        b.l([(0, y), (512, y)], tuple(int(c) for c in (mix((176, 192, 208), (206, 212, 214), y / 230) if y < 230 else mix((110, 120, 128), (84, 92, 100), (y - 230) / 282))), 1.2)
    x = 0
    while x < 512:   # Haeuserzeile
        w = R.randint(46, 84); h = R.randint(90, 150); c = R.choice(["#a79c8c", "#b7a68c", "#9aa0a6", "#a58d7c"])
        b.r(x, 300 - h, x + w, 306, c); b.p([(x - 2, 300 - h), (x + w + 2, 300 - h), (x + w - 8, 280 - h), (x + 8, 280 - h)], "#59636e")
        for q in range(int(w // 18)):
            for z in range(int(h // 30)): b.r(x + 6 + q * 18, 308 - h + z * 30, x + 16 + q * 18, 326 - h + z * 30, R.choice(["#4a5560", "#4a5560", "#ffd98a"]))
        x += w
    for q in (60, 210, 390): b.r(q, 190, q + 4, 320, "#2c3238"); b.e(q + 2, 188, 7, 7, "#ffe2a0")
    for q, w in ((90, 60), (300, 74)): b.r(q, 322, q + w, 346, "#37506e", rund=8); b.r(q + 12, 310, q + w - 14, 326, "#37506e", rund=7); b.e(q + 14, 347, 7, 7, "#15181c"); b.e(q + w - 14, 347, 7, 7, "#15181c")
    for _ in range(26): b.e(R.random() * 512, R.uniform(360, 500), R.uniform(14, 46), R.uniform(2, 5), R.choice(["#8f9ba6", "#a7b0b6", "#c9b487"]))
    i = b.i.filter(ImageFilter.GaussianBlur(2.2 * S)); b.i = i; b.d = ImageDraw.Draw(i)
    for _ in range(420): x, y = R.random() * 512, R.random() * 512; b.l([(x, y), (x - 3, y + R.uniform(10, 30))], "#dfe7ee", 0.7)
    return b


def karte():
    """Landkarte Frankreichs, stark vereinfacht"""
    b = Blatt(512, 512, "#a9cfe0")
    kontur = [(250, 40), (330, 92), (420, 130), (404, 210), (372, 250), (402, 300), (410, 372), (352, 412), (290, 396), (262, 440), (150, 410), (160, 300), (128, 238), (44, 196), (60, 168), (128, 172), (134, 128), (186, 130), (214, 76)]
    b.p([(0, 0), (250, 0), (228, 28), (150, 70), (60, 90), (0, 80)], "#d8d3c0"); b.p([(270, 30), (300, 0), (512, 0), (512, 420), (414, 372), (406, 300), (376, 250), (408, 210), (424, 130), (332, 90)], "#d8d3c0"); b.p([(148, 412), (262, 442), (250, 512), (20, 512), (30, 400)], "#d8d3c0")
    b.p(kontur, "#f1dfa8"); b.l(kontur + kontur[:1], "#9a6b3a", 4)
    st = {"Paris": (250, 158), "Lyon": (336, 288), "Marseille": (352, 396), "Lille": (262, 66), "Bordeaux": (168, 318), "Strasbourg": (406, 160), "Nantes": (134, 222), "Reims": (292, 128)}
    for a, z in (("Paris", "Lyon"), ("Lyon", "Marseille"), ("Paris", "Lille"), ("Paris", "Bordeaux"), ("Paris", "Strasbourg"), ("Paris", "Nantes")): b.l([st[a], st[z]], "#c0392b", 3)
    for n, (x, y) in st.items(): b.e(x, y, 6, 6, "#2b3a4a"); b.t(x + 10, y - 13, n, "fett", 17, "#2b3a4a", "lm")
    b.r(0, 0, 511, 511, None, "#6b4a2b", 7)
    return b


def staffelei():
    """Angefangenes Bild auf der Staffelei: rechts noch Skizze"""
    b = Blatt(512, 512, "#e9dcc2")
    def f(u, v):
        if u > 0.62 + 0.10 * math.sin(v * 9): return None
        if v < 0.45: return mix((120, 165, 205), (245, 205, 160), v / 0.45)
        if abs(u - 0.3) < 0.09 and v < 0.8: return (170, 85, 60)
        return mix((95, 130, 80), (190, 160, 80), (v - 0.45) * 1.6 + 0.2 * math.sin(u * 14))
    striche(b, 0, 0, 512, 512, f, 2400, 40, 11); striche(b, 0, 0, 512, 512, f, 4200, 20, 5)
    for p in ([(300, 230), (400, 212), (512, 226)], [(360, 230), (360, 380), (440, 380), (440, 222)], [(352, 230), (400, 170), (450, 224)], [(310, 420), (512, 398)], [(384, 380), (384, 320), (414, 320), (414, 380)]): b.l(p, "#7a6a58", 2)
    return b


BILDER = {"gemaelde": gemaelde, "plakat": plakat, "plakat2": plakat2, "plan": plan, "ecrans": ecrans, "brett": brett, "tafel": tafel, "ordner": ordner, "regen": regen, "karte": karte, "staffelei": staffelei}
GLANZ = {"ecrans": 0.9, "regen": 0.9, "plakat": 0.35, "plakat2": 0.35, "gemaelde": 0.3}
FLAECHEN = ["putz", "fliesen", "lino", "holz", "parkett", "bretter", "beton", "ziegel", "metall", "stahl", "karton", "stoff", "teppich", "decke", "lamellen", "marmor", "kork", "laub", "glatt"]
# Wie stark ein Bild ins Pastell geht. Graue Flaechen tragen keine eigene Farbe, sie faerbt die Eckenfarbe.
PASTELL = {"parkett": 0.75, "bretter": 0.6, "karton": 0.5, "marmor": 1.0, "kork": 0.6, "laub": 0.8, "gemaelde": 0.55, "staffelei": 0.55, "plakat": 0.8, "plakat2": 0.8, "plan": 0.7,
           "ecrans": 0.35, "brett": 0.7, "tafel": 0.45, "ordner": 1, "regen": 0.5, "karte": 0.8}
mittel = {}
for n, name in enumerate(FLAECHEN + list(BILDER)):
    if name in BILDER:
        i = BILDER[name]().i.resize((512, 512), Image.LANCZOS)
        i.putalpha(int(255 * GLANZ.get(name, 0.15)))
    else:
        i = Image.open(os.path.join(ROH, name + ".png"))
    if name in PASTELL: i = pastellbild(i, PASTELL[name])
    i.save(os.path.join(ZIEL, "%02d_%s.webp" % (n, name)), quality=86, alpha_quality=70, method=6)
    mittel[name] = [n] + [round(sum(((v / 255) ** 2.2) * a for v, a in enumerate(k.histogram())) / (512 * 512), 4) for k in i.convert("RGB").split()]
json.dump(mittel, open(os.path.join(W, "blender", "flaechen.json"), "w"), indent=0)
u = Image.new("RGB", (6 * 340, 5 * 340))
for k, n in enumerate(sorted(os.listdir(ZIEL))):
    if n.endswith("webp"):
        k = int(n[:2]); u.paste(Image.open(os.path.join(ZIEL, n)).convert("RGB").resize((336, 336)), ((k % 6) * 340, (k // 6) * 340))
u.save(os.path.join(W, "bau", "flaechen.jpg"), quality=88)
print(len(mittel), "Flächen,", sum(os.path.getsize(os.path.join(ZIEL, n)) for n in os.listdir(ZIEL)) // 1000, "KB")
