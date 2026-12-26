"""Richtet die sechs Raeume ein. Aufruf: blender -b -P blender/untergeschoss.py -- [entwurf] [raum ...]
Der Grundriss entspricht dem Spiel. Was in den Laufweg ragt, steht mit sperre() in godot/raeume/raeume.json."""
import json, math, os, random, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bau import Raum, tafel, VIERTEL, ZIEL

os.makedirs(ZIEL, exist_ok=True)
T = {n: dict(porte=n, x=x, z=z, largeur=b, mur=m, panneau=p) for n, x, z, b, m, p in (
    ("atelier", 8, -2, 1.8, "x", "ATELIER"), ("surveillance", 13.5, 2, 1.4, "x", "SURVEILLANCE"), ("nord", 23, -2, 1.8, "x", "SORTIE NORD"),
    ("transport", 28, 2, 1.4, "x", "TRANSPORT"), ("quai", 44, 0, 3, "z", "QUAI DE CHARGEMENT"))}
GOLD, MESSING, EISEN, EICHE, NUSS = "#c99a3a", "#d9b45a", "#24282e", "#c98f55", "#7a4a2a"
WARM, NEUTRAL, KALT = (1, 0.70, 0.40), (1, 0.89, 0.74), (0.80, 0.90, 1)


# ---------------------------------------------------------------- Moebel und Kleinteile
def gerahmt(r, seite, a, y, b, h, S, rect, rahmen=GOLD, leuchte=False, passe="#f3eee0"):
    e = 0.07
    r.wk(seite, a - b / 2 - e, a + b / 2 + e, y - h / 2 - e, y - h / 2 + 0.01, 0, 0.05, "holz", rahmen, 0.012)
    r.wk(seite, a - b / 2 - e, a + b / 2 + e, y + h / 2 - 0.01, y + h / 2 + e, 0, 0.05, "holz", rahmen, 0.012)
    r.wk(seite, a - b / 2 - e, a - b / 2 + 0.01, y - h / 2, y + h / 2, 0, 0.05, "holz", rahmen, 0.012)
    r.wk(seite, a + b / 2 - 0.01, a + b / 2 + e, y - h / 2, y + h / 2, 0, 0.05, "holz", rahmen, 0.012)
    r.wb(seite, a, y, b, h, "glatt", d=0.010, F=passe)
    p = 0.05 if passe else 0
    r.wb(seite, a, y, b - 2 * p, h - 2 * p, S, rect, d=0.016)
    if leuchte:
        r.wk(seite, a - 0.18, a + 0.18, y + h / 2 + 0.17, y + h / 2 + 0.205, 0.13, 0.17, "stahl", MESSING, 0.01)
        r.wk(seite, a - 0.012, a + 0.012, y + h / 2 + 0.10, y + h / 2 + 0.20, 0, 0.14, "stahl", MESSING)
        r.wk(seite, a - 0.16, a + 0.16, y + h / 2 + 0.163, y + h / 2 + 0.17, 0.135, 0.165, glut=1, F="#ffe2ae")
        x, z = {"n": (a, r.z0 + 0.32), "s": (a, r.z1 - 0.32), "w": (r.x0 + 0.32, a), "o": (r.x1 - 0.32, a)}[seite]
        r.licht(x, y + h / 2 + 0.13, z, 7, WARM, r=0.05)


def wandlampe(r, seite, a, y=2.0, watt=22, schirm="#f4d9a6"):
    r.wk(seite, a - 0.05, a + 0.05, y - 0.12, y + 0.08, 0, 0.02, "stahl", MESSING, 0.008)
    r.wk(seite, a - 0.012, a + 0.012, y - 0.05, y - 0.026, 0, 0.13, "stahl", MESSING)
    x, z = {"n": (a, r.z0 + 0.24), "s": (a, r.z1 - 0.24), "w": (r.x0 + 0.24, a), "o": (r.x1 - 0.24, a)}[seite]
    r.dreh(x, y - 0.04, z, [(0.05, 0), (0.10, 0.16), (0.085, 0.16), (0.045, 0.01), (0, 0.01)], "glatt", schirm, 14, 1)
    r.licht(x, y + 0.2, z, watt, WARM, r=0.07)


def deckenfeld(r, x, z, b, t, watt, farbe=NEUTRAL, F="#fff3dc"):
    y = r.h
    for x0, x1, z0, z1 in ((x - b / 2 - 0.04, x + b / 2 + 0.04, z - t / 2 - 0.04, z - t / 2), (x - b / 2 - 0.04, x + b / 2 + 0.04, z + t / 2, z + t / 2 + 0.04), (x - b / 2 - 0.04, x - b / 2, z - t / 2, z + t / 2), (x + b / 2, x + b / 2 + 0.04, z - t / 2, z + t / 2)):
        r.k(x0, x1, y - 0.05, y, z0, z1, "metall", "#e9ecef")
    r.liegend(x, y - 0.03, z, b, t, "glatt", F=F, glut=1, unten=True)
    r.licht(x, y - 0.07, z, watt, farbe, b, t)


def haengelampe(r, x, z, y, watt, F="#2f6f73", gross=0.26):
    r.rohr((x, y + 0.24, z), (x, r.h, z), 0.008, "glatt", EISEN, 6)
    r.zyl(x, z, r.h - 0.05, r.h, 0.06, "stahl", MESSING, 12)
    r.dreh(x, y, z, [(gross, 0), (gross * 0.92, 0.07), (gross * 0.45, 0.19), (0.05, 0.24), (0, 0.24)], "metall", F, 22)
    r.dreh(x, y, z, [(gross - 0.006, 0.001), (gross * 0.90, 0.07), (gross * 0.43, 0.18), (0, 0.22)], "glatt", "#fff0d2", 22, innen=True)
    r.kugel(x, y + 0.05, z, 0.055, F="#ffe6b8", glut=1, n=12)
    r.licht(x, y - 0.03, z, watt, WARM, r=0.08)


def pflanze(r, x, z, h=1.3, topf="#c8643c", art=0, y=0):
    with r.bei(x, z, y=y):
        r.dreh(0, 0, 0, [(0.13, 0), (0.19, 0.30), (0.205, 0.30), (0.205, 0.35), (0.17, 0.35), (0.165, 0.31), (0, 0.31)], "putz", topf, 18)
        if art == 1:  # Kugelbaum
            r.rohr((0, 0.3, 0), (0.01, h - 0.3, 0), 0.022, "holz", NUSS)
            for a, b, c, q in ((0, h - 0.12, 0, 0.27), (0.12, h - 0.30, 0.08, 0.17), (-0.11, h - 0.27, -0.08, 0.18)): r.kugel(a, b, c, q, "laub", "#ffffff", 14)
            return
        for i in range(17):
            a, l = i * 2.4 + r.r.random(), h * r.r.uniform(0.45, 1.0) - 0.3
            nei = r.r.uniform(0.10, 0.42) * (1.5 if l < h * 0.4 else 1); br = r.r.uniform(0.045, 0.075)
            F = r.r.choice(["#3f8a45", "#57a04a", "#2f7040", "#79b356", "#4a9450"])
            c, s = math.cos(a), math.sin(a); p = []
            for j in range(5):
                t = j / 4; d = 0.03 + nei * t * t * l * 1.4; w = br * math.sin(math.pi * (0.18 + 0.80 * t)) * (1 if j < 4 else 0.2)
                hy = 0.3 + l * (t - 0.32 * t * t * t * nei * 2)
                p.append(((c * d - s * w, hy, s * d + c * w), (c * d + s * w, hy, s * d - c * w)))
            for j in range(4):
                q = [p[j][0], p[j][1], p[j + 1][1], p[j + 1][0]]
                r.poly(q, "glatt", F); r.poly(q[::-1], "glatt", F)


def heizkoerper(r, seite, a, b=1.2, F="#eef0ec"):
    n = int(b / 0.075)
    for i in range(n):
        q = a - b / 2 + (i + 0.5) * b / n
        r.wk(seite, q - 0.026, q + 0.026, 0.14, 0.76, 0.03, 0.12, "metall", F, 0.012)
    for y in (0.18, 0.70): r.wk(seite, a - b / 2 - 0.05, a + b / 2 + 0.05, y - 0.02, y + 0.02, 0.055, 0.095, "metall", F, 0.01)
    r.wk(seite, a + b / 2 + 0.04, a + b / 2 + 0.10, 0.66, 0.74, 0.05, 0.11, "glatt", "#c0392b", 0.01)


def bank(r, x, z, b=1.6, sitz="#b5382f", dreh=0):
    with r.bei(x, z, dreh):
        r.k(-b / 2, b / 2, 0.40, 0.50, -0.2, 0.2, "stoff", sitz, 0.035)
        r.k(-b / 2 + 0.03, b / 2 - 0.03, 0.34, 0.40, -0.17, 0.17, "holz", NUSS, 0.008)
        for i in (-1, 1):
            for j in (-1, 1): r.zyl(i * (b / 2 - 0.12), j * 0.13, 0, 0.35, 0.016, "stahl", MESSING, 10, 0.024)


def stuhl(r, x, z, dreh, F="#2f6f73", rolle=False):
    with r.bei(x, z, dreh):
        r.k(-0.23, 0.23, 0.43, 0.51, -0.22, 0.22, "stoff", F, 0.03)
        r.k(-0.21, 0.21, 0.62, 1.02, 0.19, 0.25, "stoff", F, 0.03)
        for i in (-0.15, 0.15): r.rohr((i, 0.45, 0.22), (i, 0.68, 0.24), 0.012, "stahl", "#8a9096")
        if rolle:
            r.zyl(0, 0, 0.09, 0.43, 0.028, "stahl", "#9aa0a6", 10)
            for i in range(5):
                a = i * 1.2566; r.rohr((0, 0.11, 0), (0.25 * math.cos(a), 0.07, 0.25 * math.sin(a)), 0.018, "glatt", EISEN, 6); r.kugel(0.25 * math.cos(a), 0.035, 0.25 * math.sin(a), 0.033, F="#15181c", n=8)
        else:
            for i in (-0.19, 0.19):
                for j in (-0.18, 0.18): r.rohr((i, 0, j), (i * 0.92, 0.44, j * 0.92), 0.015, "holz", NUSS, 6)


def monitor(r, x, y, z, richtung, b=0.52, h=0.32, bilder=None):
    with r.bei(x, z, {"n": 180, "s": 0, "w": -90, "o": 90}[richtung], y=y):
        r.k(-0.11, 0.11, 0.001, 0.015, -0.08, 0.08, "metall", "#30343a", 0.005); r.k(-0.02, 0.02, 0.01, 0.16, -0.03, -0.01, "metall", "#30343a")
        r.k(-b / 2, b / 2, 0.13, 0.13 + h, -0.02, 0.012, "glatt", "#1b1e22", 0.008)
        r.bild(0, 0.13 + h / 2, 0.0135, "s", b - 0.035, h - 0.035, "tafel", tafel(13), glut=1)


def tastatur(r, x, y, z, dreh=0):
    with r.bei(x, z, dreh, y=y):
        r.k(-0.21, 0.21, 0.001, 0.018, -0.07, 0.07, "glatt", "#d8d4c8", 0.004); r.liegend(0, 0.0195, 0, 0.40, 0.13, "tafel", tafel(14)); r.k(0.27, 0.33, 0.001, 0.028, -0.045, 0.045, "glatt", "#2a2e34", 0.012)


def tasse(r, x, z, y, F="#f4f1ea", voll="#3a2114"):
    r.dreh(x, y, z, [(0.026, 0), (0.038, 0.02), (0.042, 0.09), (0.037, 0.09), (0.035, 0.075)], "glatt", F, 14)
    r.dreh(x, y + 0.075, z, [(0.036, 0), (0, 0.0005)], "glatt", voll, 14); r.k(x + 0.04, x + 0.066, y + 0.03, y + 0.07, z - 0.006, z + 0.006, "glatt", F, 0.004)
    r.dreh(x, y - 0.0, z, [(0.0, 0.002), (0.075, 0.008), (0.078, 0.012), (0, 0.006)], "glatt", F, 16)


def papiere(r, x, z, y, n=3, dreh=0):
    for i in range(n):
        with r.bei(x + r.r.uniform(-0.05, 0.05), z + r.r.uniform(-0.04, 0.04), dreh + r.r.uniform(-20, 20), y=y + 0.002 * i):
            q = r.r.randrange(4); r.liegend(0, 0.003, 0, 0.21, 0.29, "brett", (q * 0.242 + 0.045, 0.075, q * 0.242 + 0.215, 0.33) if q < 2 else (0.035, 0.67, 0.21, 0.92))


def karton(r, x, z, b, h, t, dreh=0, y=0, F="#ffffff"):
    with r.bei(x, z, dreh, y=y):
        r.k(-b / 2, b / 2, 0.001, h, -t / 2, t / 2, "karton", F, 0.006)
        r.k(-b / 2 - 0.001, b / 2 + 0.001, h - 0.10, h + 0.002, -0.03, 0.03, "glatt", "#d9b98a")
        g = min(h, b) * 0.45
        r.bild(b * 0.22, h * 0.42, t / 2 + 0.002, "s", g, g, "tafel", tafel(6)); r.bild(-b * 0.22, h * 0.42, -t / 2 - 0.002, "n", g, g, "tafel", tafel(7))


def kiste(r, x, z, b, h, t, dreh=0, y=0, F="#ffffff", zeichen=True):
    """Transportkiste aus Brettern mit Leisten"""
    with r.bei(x, z, dreh, y=y):
        r.k(-b / 2, b / 2, 0.06, h, -t / 2, t / 2, "bretter", F)
        for i in (-1, 1):
            r.k(i * b / 3 - 0.05, i * b / 3 + 0.05, 0, 0.06, -t / 2, t / 2, "bretter", "#a8794a")
            for zz in (-t / 2 - 0.022, t / 2):
                r.k(i * (b / 2 - 0.045) - 0.045, i * (b / 2 - 0.045) + 0.045, 0.06, h, zz, zz + 0.022, "holz", "#c08a50", 0.004)
            for xx in (-b / 2 - 0.022, b / 2):
                r.k(xx, xx + 0.022, 0.06, h, i * (t / 2 - 0.045) - 0.045, i * (t / 2 - 0.045) + 0.045, "holz", "#c08a50", 0.004)
        for yy in (0.10, h - 0.055):
            for zz in (-t / 2 - 0.022, t / 2): r.k(-b / 2 + 0.09, b / 2 - 0.09, yy - 0.04, yy + 0.05, zz, zz + 0.02, "holz", "#c08a50", 0.004)
            for xx in (-b / 2 - 0.022, b / 2): r.k(xx, xx + 0.02, yy - 0.04, yy + 0.05, -t / 2 + 0.09, t / 2 - 0.09, "holz", "#c08a50", 0.004)
        if zeichen:
            g = min(h, b, t) * 0.34
            r.bild(b * 0.18, h * 0.52, t / 2 + 0.004, "s", g, g, "tafel", tafel(6)); r.bild(-b * 0.18, h * 0.52, -t / 2 - 0.004, "n", g, g, "tafel", tafel(7)); r.bild(-b / 2 - 0.004, h * 0.52, 0.0, "w", g, g, "tafel", tafel(6))


def schrank(r, x, z, b, h, t, dreh, F, faecher=4):
    """Aktenschrank mit Schubladen, Vorderseite lokal nach +z"""
    with r.bei(x, z, dreh):
        r.k(-b / 2, b / 2, 0, h, -t / 2, t / 2, "metall", F, 0.012)
        for i in range(faecher):
            y0 = 0.06 + i * (h - 0.1) / faecher; y1 = y0 + (h - 0.1) / faecher - 0.025
            r.k(-b / 2 + 0.025, b / 2 - 0.025, y0, y1, t / 2 - 0.004, t / 2 + 0.016, "metall", F, 0.008)
            r.k(-0.07, 0.07, y1 - 0.09, y1 - 0.065, t / 2 + 0.02, t / 2 + 0.045, "stahl", "#c8ccd0", 0.006); r.bild(0, y1 - 0.14, t / 2 + 0.0175, "s", 0.12, 0.05, "glatt", F="#f4f1e6")


def regal(r, x, z, b, h, t, dreh, F=EICHE, boeden=5, inhalt="ordner", rueck=None):
    """Regal, offen nach lokal +z. inhalt: ordner, buecher, farben, karton"""
    with r.bei(x, z, dreh):
        for i in (-1, 1): r.k(i * b / 2 - 0.018, i * b / 2 + 0.018, 0, h, -t / 2, t / 2, "holz", F, 0.005)
        r.flaeche([(-b / 2, 0, -t / 2 + 0.01), (b / 2, 0, -t / 2 + 0.01), (b / 2, h, -t / 2 + 0.01), (-b / 2, h, -t / 2 + 0.01)], (0, 0, 1), "holz", rueck or F)
        g = (h - 0.12) / boeden
        for i in range(boeden + 1): r.k(-b / 2, b / 2, 0.06 + i * g, 0.09 + i * g, -t / 2, t / 2, "holz", F, 0.005)
        for i in range(boeden):
            y0 = 0.09 + i * g; hh = g - 0.05
            if inhalt in ("ordner", "buecher"):
                v = 0.5 if (inhalt == "ordner") != (i == boeden - 1) else 0.0; hh = min(hh, 0.33); c = r.r.random()
                q = b - 0.06 - (r.r.choice([0, 0.18, 0.3]) if i % 2 else 0); u0 = c; u1 = c + q / 1.05
                p = [(-b / 2 + 0.03, y0, t / 2 - 0.05), (-b / 2 + 0.03 + q, y0, t / 2 - 0.05), (-b / 2 + 0.03 + q, y0 + hh, t / 2 - 0.05), (-b / 2 + 0.03, y0 + hh, t / 2 - 0.05)]
                r.flaeche(p, (0, 0, 1), "ordner", "#ffffff", [(u0, v + 0.004), (u1, v + 0.004), (u1, v + 0.47), (u0, v + 0.47)])
                r.k(-b / 2 + 0.03, -b / 2 + 0.03 + q, y0, y0 + hh * 0.96, -t / 2 + 0.02, t / 2 - 0.055, "karton", "#efe6d2")
                if q < b - 0.2: r.kugel(b / 2 - 0.12, y0 + 0.07, 0, 0.07, "putz", r.r.choice(["#d9663c", "#3f8a8a", "#e0b040"]), 12)
            elif inhalt == "farben":
                xx = -b / 2 + 0.09
                while xx < b / 2 - 0.06:
                    F2 = r.r.choice(["#d23b2f", "#e8862e", "#f2c230", "#4c9a50", "#2e7fb8", "#273f8f", "#8a3f8f", "#e9e2d0", "#c9446a", "#3fa8a0"]); q = r.r.uniform(0.035, 0.055); hq = min(hh - 0.03, r.r.uniform(0.10, 0.22))
                    r.zyl(xx, r.r.uniform(-0.03, 0.05), y0, y0 + hq, q, "glatt", F2, 12); r.zyl(xx, 0.01, y0 + hq, y0 + hq + 0.015, q * 0.8, "stahl", "#d5d8da", 10); xx += q * 2 + 0.025
            else:
                xx = -b / 2 + 0.05
                while xx < b / 2 - 0.25:
                    q = r.r.uniform(0.22, 0.42); q = min(q, b / 2 - 0.04 - xx); karton(r2(r, xx + q / 2, y0), 0, 0, q, min(hh - 0.02, r.r.uniform(0.16, 0.34)), t * 0.75) if False else r.k(xx, xx + q, y0, y0 + min(hh - 0.02, r.r.uniform(0.16, 0.34)), -t * 0.38, t * 0.38, "karton", r.r.choice(["#ffffff", "#f0d8b0", "#d8e6ee"]), 0.006); xx += q + 0.04


def tisch(r, x, z, b, t, h=0.78, F=EICHE, beine=EISEN, dreh=0):
    with r.bei(x, z, dreh):
        r.k(-b / 2, b / 2, h - 0.045, h, -t / 2, t / 2, "holz", F, 0.012)
        r.k(-b / 2 + 0.06, b / 2 - 0.06, h - 0.12, h - 0.045, -t / 2 + 0.05, t / 2 - 0.05, "holz", F)
        for i in (-1, 1):
            for j in (-1, 1): r.k(i * (b / 2 - 0.07) - 0.03, i * (b / 2 - 0.07) + 0.03, 0, h - 0.05, j * (t / 2 - 0.07) - 0.03, j * (t / 2 - 0.07) + 0.03, "holz", beine, 0.008)


def tischlampe(r, x, y, z, F="#2e7d5b", watt=9):
    with r.bei(x, z, y=y):
        r.zyl(0, 0, 0.001, 0.025, 0.08, "stahl", MESSING, 16); r.rohr((0, 0.02, 0), (0, 0.36, 0), 0.009, "stahl", MESSING)
        r.dreh(0, 0.30, 0, [(0.15, 0), (0.07, 0.14), (0, 0.14)], "metall", F, 18); r.dreh(0, 0.301, 0, [(0.147, 0), (0.068, 0.13), (0, 0.13)], "glatt", "#ffe2ae", 18, 1, True)
    r.licht(x, y + 0.30, z, watt, WARM, r=0.05)


def papierkorb(r, x, z, F="#3f6f8f"):
    r.dreh(x, 0, z, [(0.11, 0), (0.15, 0.34), (0.14, 0.34), (0.10, 0.02), (0, 0.02)], "metall", F, 16)
    for a, b in ((0.03, 0.02), (-0.05, -0.03)): r.kugel(x + a, 0.30, z + b, 0.055, "glatt", "#f2efe6", 7)


def loescher(r, x, z, seite_d):
    r.dreh(x, 0.28, z, [(0, 0), (0.075, 0.01), (0.085, 0.05), (0.085, 0.42), (0.05, 0.50), (0.025, 0.52), (0.025, 0.56), (0, 0.56)], "metall", "#d3261f", 18)
    r.k(x - 0.02, x + 0.09, 0.83, 0.86, z - 0.012, z + 0.012, "glatt", "#1a1c20", 0.004); r.rohr((x - 0.02, 0.82, z), (x - 0.10, 0.70, z + 0.03 * seite_d), 0.011, "glatt", "#1a1c20"); r.rohr((x - 0.10, 0.70, z + 0.03 * seite_d), (x - 0.10, 0.42, z + 0.03 * seite_d), 0.011, "glatt", "#1a1c20")
    r.k(x - 0.05, x + 0.05, 0.48, 0.62, z + 0.082 * seite_d - 0.003, z + 0.082 * seite_d + 0.003, "glatt", "#f4f1ea")


def boden(r, S, F, rand=None, breit=0.35, linie=None):
    """Boden, wahlweise mit andersfarbigem Rand und schmaler Zierlinie"""
    r.gruppe = "boden"
    def feld(x0, x1, z0, z1, S, F): r.flaeche([(x0, 0, z0), (x1, 0, z0), (x1, 0, z1), (x0, 0, z1)], (0, 1, 0), S, F)
    x0, x1, z0, z1 = r.x0, r.x1, r.z0, r.z1
    for b, S2, F2 in ([(breit, *rand)] if rand else []) + ([(0.05, *linie)] if linie else []):
        feld(x0, x1, z0, z0 + b, S2, F2); feld(x0, x1, z1 - b, z1, S2, F2); feld(x0, x0 + b, z0 + b, z1 - b, S2, F2); feld(x1 - b, x1, z0 + b, z1 - b, S2, F2)
        x0, x1, z0, z1 = x0 + b, x1 - b, z0 + b, z1 - b
    feld(x0, x1, z0, z1, S, F)
    r.gruppe = "raum"


def decke(r, S="decke", F="#ffffff"):
    r.flaeche([(r.x0, r.h, r.z0), (r.x1, r.h, r.z0), (r.x1, r.h, r.z1), (r.x0, r.h, r.z1)], (0, -1, 0), S, F)


def teppich(r, x0, x1, z0, z1, F, rand=GOLD):
    r.k(x0, x1, 0, 0.008, z0, z1, "teppich", rand); r.k(x0 + 0.07, x1 - 0.07, 0, 0.011, z0 + 0.07, z1 - 0.07, "teppich", F)


# ---------------------------------------------------------------- Raeume
def couloir():
    r = Raum("couloir", 0, 44, -2, 2, 3.2, T)
    boden(r, "lino", "#cfdcec", ("lino", "#35507c"), 0.42, ("lino", "#e3b448"))
    r.waende([(0, 1.1, "fliesen", "#5d8fc4"), (1.1, 3.2, "putz", "#d5e3f3")], sockel="#22385c", leiste=(1.08, "holz", "#b9763c"))
    decke(r)
    r.tueren_bauen("#8a5630", "#b5713c", "#c98549")
    teppich(r, 1.2, 42.6, -0.75, 0.75, "#a5322f")
    # Pfeiler und Unterzuege gliedern die Laenge
    for x in (4.8, 10.6, 17.2, 25.2, 33.2, 40.6):
        for q in "ns":
            r.wk(q, x - 0.2, x + 0.2, 0, 3.0, 0, 0.12, "putz", "#f1e6cf", 0.02); r.wk(q, x - 0.24, x + 0.24, 0, 0.22, 0, 0.16, "holz", "#22385c", 0.015)
            r.wk(q, x - 0.25, x + 0.25, 2.72, 2.84, 0, 0.17, "putz", GOLD, 0.02)
        r.k(x - 0.2, x + 0.2, 2.94, 3.2, -1.9, 1.9, "putz", "#f1e6cf", 0.02)
    for x in (2.6, 7.7, 13.9, 19.6, 23, 29.2, 36.9, 42.2): deckenfeld(r, x, 0, 1.5, 0.45, 60)
    for x, q in ((4.8, "n"), (4.8, "s"), (10.6, "n"), (10.6, "s"), (17.2, "n"), (17.2, "s"), (25.2, "n"), (25.2, "s"), (33.2, "n"), (33.2, "s"), (40.6, "n"), (40.6, "s")):
        with r.bei(0, 0): wandlampe_pfeiler(r, q, x)
    # Rohre unter der Decke
    for z, F, d in ((1.62, "#c8743c", 0.045), (1.47, "#e9ecee", 0.035), (-1.62, "#3f7fae", 0.045)):
        r.rohr((0.1, 2.78, z), (43.9, 2.78, z), d, "stahl", F, 10)
        for x in range(2, 44, 4): r.zyl(x, z, 2.76, 3.2, 0.012, "stahl", "#8a9096", 6); r.rohr((x - 0.04, 2.78, z), (x + 0.04, 2.78, z), d + 0.012, "stahl", "#8a9096", 10)
    # Bilder und Plakate
    for q, a, b, h, v, F in (("n", 2.6, 1.35, 0.95, 0, GOLD), ("n", 12.7, 1.35, 0.95, 1, GOLD), ("n", 14.6, 0.95, 0.95, 3, "#5a2f1c"), ("n", 28.0, 1.5, 1.05, 2, GOLD), ("n", 31.0, 1.35, 0.95, 3, GOLD), ("s", 3.3, 1.2, 0.9, 2, "#5a2f1c"), ("s", 9.0, 1.2, 0.9, 3, GOLD), ("s", 15.7, 1.2, 0.9, 0, GOLD), ("s", 19.4, 1.5, 1.0, 1, GOLD), ("s", 30.4, 1.4, 1.0, 0, GOLD), ("s", 36.8, 1.35, 0.95, 1, "#5a2f1c")):
        gerahmt(r, q, a, 1.82, b, h, "gemaelde", VIERTEL[v], F, True)
    for q, a, v in (("n", 6.1, 0), ("n", 38.4, 1), ("s", 26.3, 1), ("n", 20.2, 0)): gerahmt(r, q, a, 1.8, 0.62, 1.2, "plakat2", (v * 0.5, 0, v * 0.5 + 0.5, 1), "#1c2026", passe="#ffffff")
    gerahmt(r, "n", 36.0, 1.72, 0.75, 1.05, "plakat", (0, 0, 1, 1), "#1c2026", True, "#ffffff")
    r.wk("w", -0.86, 0.86, 1.14, 2.06, 0, 0.02, "stahl", "#c8ccd0", 0.008); r.wb("w", 0, 1.6, 1.62, 0.82, "plan", d=0.024); wandlampe(r, "w", -1.25, 1.75, 12); wandlampe(r, "w", 1.25, 1.75, 12)
    # Kaffeeautomat bei 6 / 1,45
    with r.bei(6, 1.58, 180):
        r.k(-0.42, 0.42, 0.05, 1.86, -0.28, 0.24, "metall", "#a8232a", 0.03); r.k(-0.38, 0.38, 0, 0.06, -0.25, 0.2, "glatt", "#15181c")
        r.k(-0.36, 0.36, 1.52, 1.80, 0.235, 0.255, "glatt", "#1c1f24", 0.01); r.bild(0, 1.66, 0.258, "s", 0.66, 0.24, "tafel", tafel(11), glut=1)
        r.k(-0.36, 0.12, 0.72, 1.46, 0.235, 0.252, "glatt", "#2a1a14", 0.008); r.k(-0.28, 0.04, 0.76, 1.12, 0.250, 0.256, "glatt", "#0c0d10"); r.k(-0.28, 0.04, 0.76, 0.78, 0.24, 0.30, "stahl", "#c8ccd0")
        r.dreh(-0.12, 0.78, 0.275, [(0.022, 0), (0.032, 0.09), (0, 0.088)], "glatt", "#f5efe2", 12); r.bild(-0.12, 1.29, 0.2535, "s", 0.42, 0.28, "plakat", (0.08, 0.22, 0.92, 0.68), glut=1)
        r.bild(0.25, 1.22, 0.2415, "s", 0.19, 0.40, "tafel", tafel(10)); r.k(0.17, 0.33, 0.80, 0.90, 0.238, 0.25, "stahl", "#d5d8da", 0.004); r.k(-0.34, 0.34, 0.20, 0.55, 0.238, 0.25, "metall", "#8c1a20", 0.01)
    r.licht(6, 1.55, 1.15, 5, WARM); papierkorb(r, 5.35, 1.62, "#2f6f73")
    with r.bei(7.35, 1.60, 180):  # Wasserspender
        r.k(-0.17, 0.17, 0, 1.0, -0.17, 0.17, "metall", "#eef1f2", 0.02); r.dreh(0, 1.0, 0, [(0.06, 0), (0.135, 0.06), (0.135, 0.33), (0.05, 0.38), (0, 0.38)], "glatt", "#7fc0e6", 18); r.k(-0.1, 0.1, 0.72, 0.9, 0.165, 0.172, "glatt", "#2a3a4a"); r.k(-0.07, -0.03, 0.80, 0.84, 0.17, 0.21, "glatt", "#2f7fd0"); r.k(0.03, 0.07, 0.80, 0.84, 0.17, 0.21, "glatt", "#d0392f")
    loescher(r, 16, -1.75, 1); r.wb("n", 16, 1.45, 0.3, 0.3, "tafel", tafel(2)); r.k(15.88, 16.12, 0.50, 0.53, -1.9, -1.84, "stahl", "#c8ccd0")
    # Anschlagbrett, Uhr, Schilder
    r.wk("n", 18.05, 19.35, 1.26, 2.14, 0, 0.03, "holz", EICHE, 0.01); r.wb("n", 18.7, 1.7, 1.2, 0.8, "brett", d=0.034)
    r.wb("s", 11.7, 1.75, 0.36, 0.36, "tafel", tafel(8)); r.wb("n", 26.4, 1.75, 0.36, 0.36, "tafel", tafel(3)); r.wb("s", 42.2, 1.8, 0.4, 0.4, "tafel", tafel(4))
    for x in (10.6, 33.2):
        for q, d in (("w", -0.215), ("o", 0.215)): r.bild(x + d, 3.07, 0, q, 0.5, 0.25, "tafel", (0.004, 0.754, 0.496, 0.996), glut=1)
    r.dreh(43.88, 0, 0, [(0.001, 0), (0.001, 0.001)], n=3) if False else r.wb("o", 0, 2.92, 0.44, 0.44, "tafel", tafel(5))
    # Sitzbaenke, Heizkoerper, Pflanzen
    bank(r, 31, -1.66); bank(r, 13.0, -1.66, 1.5, "#2f6f73"); r.sperre(12.2, 13.8, -2, -1.44); r.sperre(30.2, 31.8, -2, -1.44)
    for q, a in (("s", 9.0), ("n", 28.0), ("s", 30.6), ("s", 19.4)): heizkoerper(r, q, a, 1.2)
    for x, z, h, F, a in ((1.0, -1.55, 1.7, "#c8643c", 0), (1.0, 1.55, 1.5, "#d9a441", 1), (11.6, -1.62, 1.2, "#2f6f73", 0), (24.5, -1.60, 1.5, "#d9a441", 1), (34.4, -1.58, 1.6, "#c8643c", 0), (39.7, -1.6, 1.4, "#2f6f73", 0), (43.2, -1.72 + 0.1, 1.5, "#c8643c", 1), (32.4, 1.6, 1.25, "#d9a441", 0)):
        pflanze(r, x, z, h, F, a); r.sperre(x - 0.2, x + 0.2, z - 0.2, z + 0.2)
    # Vitrine
    with r.bei(22.6, 1.62, 180):
        r.k(-0.85, 0.85, 0, 0.82, -0.24, 0.22, "holz", NUSS, 0.015); r.k(-0.87, 0.87, 0.82, 0.86, -0.26, 0.24, "holz", GOLD, 0.01); r.k(-0.82, 0.82, 0.86, 0.87, -0.22, 0.2, "stoff", "#7a1f2a")
        for x in (-0.84, 0.84):
            for z in (-0.23, 0.21): r.k(x - 0.012, x + 0.012, 0.86, 1.52, z - 0.012, z + 0.012, "stahl", MESSING)
        r.k(-0.87, 0.87, 1.52, 1.57, -0.26, 0.24, "holz", GOLD, 0.01); r.liegend(0, 1.517, -0.01, 1.6, 0.36, "glatt", F="#ffe9c4", glut=1, unten=True)
        r.dreh(-0.52, 0.87, 0, [(0.05, 0), (0.09, 0.05), (0.13, 0.17), (0.09, 0.30), (0.045, 0.36), (0.07, 0.42), (0, 0.41)], "glatt", "#2b6f9f", 20); r.dreh(0.02, 0.87, 0, [(0.10, 0), (0.10, 0.02), (0.02, 0.05), (0.02, 0.14), (0.14, 0.24), (0.12, 0.24), (0, 0.16)], "stahl", GOLD, 20)
        r.k(0.42, 0.62, 0.87, 0.93, -0.06, 0.06, "marmor", "#ffffff"); r.kugel(0.52, 1.16, 0, 0.09, "putz", "#f3ede0", 16, hoch=1.25); r.dreh(0.52, 0.93, 0, [(0.10, 0), (0.11, 0.07), (0.045, 0.12), (0.045, 0.17), (0, 0.17)], "putz", "#f3ede0", 16)
    r.licht(22.6, 1.48, 1.62, 7, NEUTRAL, 1.4, 0.3); r.sperre(21.7, 23.5, 1.35, 2)
    # Transportwagen mit verpackten Bildern
    with r.bei(39, 1.42):
        r.k(-0.8, 0.8, 0.18, 0.24, -0.36, 0.36, "bretter", "#c9935a", 0.01); r.rohr((-0.78, 0.24, -0.3), (-0.78, 1.05, -0.3), 0.018, "stahl", "#2f5fa8"); r.rohr((-0.78, 0.24, 0.3), (-0.78, 1.05, 0.3), 0.018, "stahl", "#2f5fa8"); r.rohr((-0.78, 1.05, -0.3), (-0.78, 1.05, 0.3), 0.018, "stahl", "#2f5fa8")
        for x in (-0.6, 0.6):
            for z in (-0.28, 0.28): r.rohr((x, 0.09, z - 0.025), (x, 0.09, z + 0.025), 0.09, "glatt", "#1a1c20", 12)
        for i, (b, h, F) in enumerate(((1.25, 0.95, "#ffffff"), (1.0, 0.75, "#e8d2a6"), (1.15, 0.62, "#ffffff"))): r.k(-b / 2, b / 2, 0.24, 0.24 + h, 0.22 - i * 0.13, 0.30 - i * 0.13, "karton", F, 0.008); r.k(-0.04, 0.04, 0.24, 0.245 + h, 0.215 - i * 0.13, 0.305 - i * 0.13, "glatt", "#c0392b")
        r.bild(0.3, 0.56, -0.045, "n", 0.26, 0.26, "tafel", tafel(6)); r.k(0.2, 0.62, 0.241, 0.5, -0.33, -0.1, "karton", "#ffffff", 0.006)
    r.sperre(38.15, 39.85, 1.0, 2)
    kiste(r, 35.0, 1.52, 0.85, 1.0, 0.5, 3); kiste(r, 34.2, 1.55, 0.55, 0.6, 0.45, -5); r.sperre(33.9, 35.5, 1.2, 2)
    return r, 2048


def wandlampe_pfeiler(r, q, x):
    """Leuchte auf dem Pfeiler, 12 cm vor der Wand"""
    v = -1 if q == "s" else 1; z = v * -1.62
    r.k(x - 0.05, x + 0.05, 1.88, 2.10, min(z, z - v * 0.16), max(z, z - v * 0.16) , "stahl", MESSING, 0.008)
    zz = z + v * 0.05
    r.dreh(x, 1.96, zz, [(0.05, 0), (0.10, 0.17), (0.085, 0.17), (0.045, 0.01), (0, 0.01)], "glatt", "#ffd9a0", 14, 1)
    r.licht(x, 2.2, zz + v * 0.03, 9, WARM, r=0.07)


def atelier():
    r = Raum("atelier", 2, 14, -12, -2, 3.6, T)
    boden(r, "parkett", "#ffffff", ("holz", "#8a5630"), 0.3)
    r.waende([(0, 1.05, "holz", "#6f8f86"), (1.05, 3.6, "putz", "#f6dfae")], sockel="#4d3423", leiste=(1.02, "holz", "#8a5630"))
    decke(r, "bretter", "#f3e6cd"); r.tueren_bauen("#8a5630", "#b5713c", "#c98549")
    # Fugen in der Taefelung
    for q, a0, a1 in (("n", 2, 14), ("s", 2, 14), ("w", -12, -2), ("o", -12, -2)):
        a = a0 + 0.5
        while a < a1 - 0.2:
            if not any(l[0] - 0.2 < a < l[1] + 0.2 for l in r.offen[q]): r.wk(q, a - 0.035, a + 0.035, 0.14, 1.02, 0, 0.018, "holz", "#5f7d75", 0.006)
            a += 0.6
    for x in (4.9, 8.0, 11.1): r.k(x - 0.11, x + 0.11, 3.32, 3.6, -11.9, -2.1, "holz", "#8a5630", 0.02)
    teppich(r, 6.6, 11.0, -9.0, -5.4, "#2f6f73", "#e3b448"); r.k(7.4, 10.2, 0, 0.0125, -8.2, -6.2, "teppich", "#c9543a")
    # Oberlichter: hohe Fenster mit Tageslicht
    for a in (3.6, 6.6, 9.6, 12.4):
        r.wk("n", a - 0.85, a + 0.85, 2.52, 3.22, 0, 0.04, "holz", "#f3eee0", 0.01); r.wb("n", a, 2.87, 1.52, 0.54, "regen", (0.1, 0.55, 0.9, 1), d=0.045, F="#ffffff", glut=1)
        r.wk("n", a - 0.02, a + 0.02, 2.60, 3.14, 0.04, 0.06, "holz", "#f3eee0"); r.wk("n", a - 0.9, a + 0.9, 2.46, 2.52, 0, 0.12, "holz", "#f3eee0", 0.01); r.licht(a, 2.9, -11.7, 55, KALT, 1.5, 0.5, (a, 0.6, -7.5))
    # Werkbank bei 4,5 / -10,5 (4,6 x 2,2)
    tisch(r, 4.5, -10.5, 4.5, 2.1, 0.92, "#d9a066", "#6b4226"); r.k(2.5, 6.5, 0.22, 0.26, -11.4, -9.6, "holz", "#b5793f", 0.008)
    for i, (b, h) in enumerate(((0.9, 0.35), (0.6, 0.45), (0.75, 0.3), (0.5, 0.4))): karton(r, 3.0 + i * 0.95, -10.5, b * 0.8, h, 0.7, r.r.uniform(-8, 8), 0.26, "#ffffff")
    y = 0.92
    r.k(4.4, 5.8, y, y + 0.02, -10.75, -9.85, "stoff", "#e9dfca"); r.k(4.55, 5.65, y + 0.02, y + 0.05, -10.65, -9.95, "holz", GOLD, 0.01); r.liegend(5.1, y + 0.052, -10.3, 0.96, 0.58, "gemaelde", VIERTEL[2])
    for x, z, F in ((3.15, -10.15, "#d9d0b8"), (3.4, -10.4, "#3f8a8a"), (2.95, -10.45, "#c8643c")):
        r.dreh(x, y, z, [(0.055, 0), (0.065, 0.13), (0.055, 0.13), (0.05, 0.02), (0, 0.02)], "putz", F, 14)
        for i in range(6): a = i * 1.05; r.rohr((x + 0.02 * math.cos(a), y + 0.03, z + 0.02 * math.sin(a)), (x + 0.075 * math.cos(a), y + 0.27 + 0.03 * (i % 3), z + 0.075 * math.sin(a)), 0.005, "glatt", ["#c98f55", "#2f5fa8", "#b5382f"][i % 3], 5); r.kugel(x + 0.08 * math.cos(a), y + 0.29 + 0.03 * (i % 3), z + 0.08 * math.sin(a), 0.012, F=["#3a2114", "#e0b040", "#7a1f2a"][i % 3], n=6, hoch=2)
    r.dreh(3.8, y, -9.85, [(0.2, 0), (0.21, 0.012), (0, 0.014)], "holz", "#e0b27a", 22)
    for i, F in enumerate(("#d23b2f", "#e8862e", "#f2c230", "#4c9a50", "#2e7fb8", "#5a3f8f", "#f4f1ea")): a = i * 0.8; r.kugel(3.8 + 0.135 * math.cos(a), y + 0.018, -9.85 + 0.135 * math.sin(a), 0.03, F=F, n=9, hoch=0.5)
    for i, F in enumerate(("#d23b2f", "#f2c230", "#2e7fb8", "#4c9a50", "#e8862e")): r.rohr((4.15 + i * 0.05, y + 0.016, -9.72), (4.13 + i * 0.05, y + 0.016, -9.60), 0.015, "glatt", F, 8)
    tischlampe(r, 6.35, y, -10.9, "#2e7d5b", 14); r.k(5.9, 6.2, y, y + 0.16, -11.3, -11.0, "holz", NUSS, 0.01); papiere(r, 6.3, -10.1, y, 4)
    r.zyl(6.1, -9.95 - 0.1, y, y + 0.012, 0.06, "stahl", "#e0b84a", 18)
    # Staffelei bei 12 / -9,5, Leinwand zum Raum
    with r.bei(12, -9.5, 205):
        for a, b in (((-0.42, 0, 0.28), (-0.06, 1.95, -0.05)), ((0.42, 0, 0.28), (0.06, 1.95, -0.05)), ((0, 0, -0.5), (0, 1.9, -0.07))): r.rohr(a, b, 0.022, "holz", NUSS)
        r.k(-0.5, 0.5, 0.78, 0.82, 0.08, 0.22, "holz", NUSS, 0.006); r.k(-0.52, 0.52, 0.82, 1.62, 0.09, 0.12, "stoff", "#f3ead6", 0.004); r.bild(0, 1.22, 0.1225, "s", 1.02, 0.78, "staffelei")
    r.zyl(12.75, -9.0, 0, 0.62, 0.17, "holz", EICHE, 18, 0.15); r.k(12.6, 12.9, 0.62, 0.64, -9.12, -8.88, "holz", "#e0b27a", 0.004); stuhl_rund(r, 11.4, -8.7)
    # Radioregal bei 3 / -4: offen nach Osten
    regal(r, 2.36, -4, 1.8, 2.0, 0.42, 90, EICHE, 4, "farben", "#3f5f58"); r.sperre(2, 2.7, -5, -3)
    with r.bei(2.85, -4, 90):
        r.k(-0.35, 0.35, 0.0, 0.92, -0.18, 0.18, "holz", "#c9543a", 0.02); r.k(-0.19, 0.19, 0.92, 1.16, -0.09, 0.09, "holz", "#3f7d6a", 0.03)
        r.k(-0.15, 0.03, 0.96, 1.12, 0.088, 0.094, "stoff", "#e9d9b0"); r.k(0.06, 0.16, 1.04, 1.11, 0.088, 0.094, F="#ffdf9a", glut=1); r.rohr((0.11, 0.99, 0.09), (0.11, 0.99, 0.11), 0.022, "stahl", MESSING, 12); r.rohr((0.15, 1.16, 0), (0.34, 1.52, -0.03), 0.004, "stahl", "#c8ccd0", 5)
        for i in range(2): r.k(-0.31, 0.31, 0.08 + i * 0.41, 0.45 + i * 0.41, 0.178, 0.19, "holz", "#d9694a", 0.01); r.kugel(0, 0.27 + i * 0.41, 0.2, 0.02, "stahl", MESSING, 8)
    # Leinwandrollen bei 13 / -4
    r.k(12.55, 13.5, 0, 0.42, -4.42, -3.58, "bretter", "#c9935a", 0.01)
    for x, z, h, F in ((12.75, -4.15, 1.6, "#f2eee4"), (13.0, -3.85, 1.4, "#d9c49a"), (13.25, -4.1, 1.72, "#f5f2ea"), (13.3, -3.8, 1.25, "#b8cbd6"), (12.85, -3.95, 1.5, "#e8c9b0"), (13.1, -4.2, 1.35, "#ece6d6")): r.zyl(x, z, 0.3, h, 0.075, "stoff", F, 14); r.zyl(x, z, h, h + 0.002, 0.03, "glatt", "#6b4a2b", 8)
    # Kittel an der Westwand bei z -7,5
    r.wk("w", -8.3, -6.7, 1.66, 1.78, 0, 0.03, "holz", NUSS, 0.01)
    for a, F in ((-8.0, "#8f979c"), (-7.5, "#7d868c"), (-7.0, "#a3a9ac")):
        r.wk("w", a - 0.012, a + 0.012, 1.68, 1.70, 0.03, 0.12, "stahl", MESSING)
        with r.bei(2.24, a): r.dreh(0, 0.62, 0, [(0.18, 0), (0.15, 0.4), (0.125, 0.75), (0.14, 0.92), (0.05, 1.03), (0, 1.04)], "stoff", F, 10); r.k(-0.05, 0.05, 0.72, 1.45, 0.17, 0.215, "stoff", F, 0.02); r.k(-0.05, 0.05, 0.72, 1.45, -0.215, -0.17, "stoff", F, 0.02); r.k(0.10, 0.135, 1.0, 1.55, -0.008, 0.008, "glatt", "#e9e6dc")
    # Bilderwand
    for q, a, y0, b, h, v, F in (("w", -10.4, 1.9, 1.1, 0.8, 0, GOLD), ("w", -5.7, 1.95, 0.8, 0.6, 2, "#5a2f1c"), ("o", -5.6, 1.95, 1.0, 0.75, 1, GOLD), ("o", -10.9, 1.8, 0.8, 0.8, 3, GOLD), ("s", 4.6, 1.95, 1.5, 1.05, 3, GOLD), ("s", 11.4, 1.95, 1.4, 1.0, 0, GOLD), ("n", 8.0, 1.80, 1.3, 0.9, 1, GOLD), ("n", 10.9, 1.80, 1.1, 0.8, 2, "#5a2f1c")): gerahmt(r, q, a, y0, b, h, "gemaelde", VIERTEL[v], F, q in "ns")
    gerahmt(r, "s", 6.1, 1.85, 0.55, 1.05, "plakat2", (0, 0, 0.5, 1), "#1c2026", passe="#ffffff"); r.wb("s", 9.6, 2.05, 0.4, 0.4, "tafel", tafel(5))
    # Bilderlager an der Ostwand
    with r.bei(13.55, -7.7, -90):
        for i in range(9): r.k(-0.98 + i * 0.24, -0.95 + i * 0.24, 0.1, 1.45, -0.3, 0.3, "holz", EICHE, 0.004)
        r.k(-1.0, 1.0, 0.06, 0.10, -0.32, 0.32, "holz", EICHE, 0.006); r.k(-1.0, 1.0, 1.42, 1.46, -0.32, 0.32, "holz", EICHE, 0.006)
        for i in range(8): h = 0.65 + r.r.random() * 0.6; r.k(-0.90 + i * 0.24, -0.84 + i * 0.24, 0.1, 0.1 + h, -0.26, 0.27 + r.r.random() * 0.06, "stoff", r.r.choice(["#d9c49a", "#c9543a", "#3f6f8f", "#e8dfc8", "#7a8f5a"]), 0.004); r.k(-0.79 + i * 0.24, -0.75 + i * 0.24, 0.1, 0.05 + h, -0.26, 0.25, "holz", GOLD, 0.004)
        r.dreh(-0.55, 1.46, 0, [(0.12, 0), (0.12, 0.05), (0.06, 0.09), (0.14, 0.20), (0.06, 0.28), (0.055, 0.33), (0.10, 0.42), (0.09, 0.52), (0, 0.58)], "putz", "#f3ede0", 18); r.dreh(0.1, 1.46, 0, [(0.07, 0), (0.12, 0.10), (0.05, 0.25), (0.07, 0.29), (0, 0.28)], "glatt", "#2b6f9f", 16); r.dreh(0.62, 1.46, 0, [(0.09, 0), (0.11, 0.14), (0.10, 0.14), (0, 0.02)], "putz", "#d9663c", 16)
    r.sperre(13.15, 14, -8.8, -6.6)
    regal(r, 10.6, -2.33, 1.5, 2.0, 0.36, 180, EICHE, 5, "buecher") if False else None
    tisch(r, 12.2, -2.52, 1.8, 0.6, 0.8, "#d9a066", "#6b4226"); r.sperre(11.3, 13.1, -2.85, -2)
    for i, F in enumerate(("#d23b2f", "#f2c230", "#2e7fb8", "#4c9a50", "#c9446a", "#e8862e", "#3fa8a0")): r.zyl(11.5 + i * 0.16, -2.45, 0.8, 0.94 + 0.05 * (i % 3), 0.055, "glatt", F, 14); r.zyl(11.5 + i * 0.16, -2.45, 0.94 + 0.05 * (i % 3), 0.955 + 0.05 * (i % 3), 0.058, "stahl", "#d5d8da", 14)
    pflanze(r, 13.45, -11.35, 1.9, "#c8643c"); r.sperre(13.1, 14, -11.7, -11); pflanze(r, 2.6, -8.95, 1.3, "#d9a441", 1); r.sperre(2.35, 2.85, -9.2, -8.7); pflanze(r, 6.75, -2.5, 1.4, "#2f6f73"); r.sperre(6.5, 7.0, -2.8, -2)
    kiste(r, 5.4, -2.65, 1.1, 0.8, 0.6, 2); kiste(r, 5.25, -2.62, 0.7, 0.5, 0.45, -6, 0.8); r.sperre(4.8, 6.0, -3.0, -2)
    papierkorb(r, 7.35, -11.4, "#c9543a"); r.sperre(7.1, 7.6, -11.6, -11.2)
    for x, z, F in ((4.5, -10.4, "#2f6f73"), (8.6, -7.2, "#c9543a"), (11.9, -9.0, "#2f6f73"), (4.2, -4.6, "#d9a441"), (11.9, -4.4, "#2f6f73")): haengelampe(r, x, z, 2.45, 75, F, 0.32)
    return r, 2048


def stuhl_rund(r, x, z):
    r.zyl(x, z, 0.50, 0.55, 0.17, "holz", "#c9543a", 18)
    for i in range(3): a = i * 2.094; r.rohr((x + 0.19 * math.cos(a), 0, z + 0.19 * math.sin(a)), (x + 0.10 * math.cos(a), 0.5, z + 0.10 * math.sin(a)), 0.014, "holz", NUSS)
    r.sperre(x - 0.15, x + 0.15, z - 0.15, z + 0.15)


def surveillance():
    r = Raum("surveillance", 10, 17, 2, 9, 3.0, T)
    boden(r, "teppich", "#4a6690", ("lino", "#22304a"), 0.25)
    r.waende([(0, 1.0, "holz", "#4b6a94"), (1.0, 3.0, "putz", "#a9c6e6")], sockel="#1d2b45", leiste=(0.97, "holz", "#d08a45"))
    decke(r, "decke", "#c8d4e4"); r.tueren_bauen("#8a5630", "#b5713c", "#c98549")
    # Pult mit Bildschirmwand
    r.k(11.5, 15.5, 0.74, 0.80, 8.0, 8.9, "holz", "#c98549", 0.012); r.k(11.55, 15.45, 0, 0.74, 8.55, 8.9, "metall", "#3a4658")
    for x in (11.52, 12.85, 14.1, 15.42): r.k(x - 0.02, x + 0.02, 0, 0.74, 8.02, 8.6, "metall", "#3a4658")
    r.wk("s", 11.72, 15.28, 1.0, 2.42, 0, 0.08, "metall", "#1a1f28", 0.02); r.wb("s", 13.5, 1.71, 3.4, 1.27, "ecrans", d=0.085, glut=1)
    r.licht(13.5, 1.7, 8.72, 30, (0.55, 0.75, 1), 3.2, 1.2, (13.5, 1.3, 5))
    monitor(r, 12.35, 0.8, 8.4, "n"); monitor(r, 14.35, 0.8, 8.4, "n"); tastatur(r, 12.35, 0.8, 8.14, 180); tastatur(r, 14.2, 0.8, 8.14, 180); tasse(r, 15.2, 8.2, 0.80, "#d9663c"); papiere(r, 13.35, 8.25, 0.8, 4); tischlampe(r, 11.75, 0.8, 8.35, "#c9543a", 10)
    r.dreh(13.0, 0.8, 8.35, [(0.05, 0), (0.05, 0.16), (0, 0.16)], "metall", "#20252c", 12); r.rohr((13.0, 0.95, 8.35), (13.0, 1.12, 8.28), 0.006, "stahl", "#9aa0a6", 6)
    stuhl(r, 12.2, 7.35, 0, "#c9543a", True); r.sperre(11.95, 13.0, 7.1, 8.0)
    # Server
    for z in (4.0, 4.75):
        with r.bei(16.5, z, -90):
            r.k(-0.34, 0.34, 0, 2.05, -0.38, 0.36, "metall", "#2a3342", 0.015)
            for i in range(6): r.k(-0.28, 0.28, 0.14 + i * 0.31, 0.41 + i * 0.31, 0.355, 0.372, "metall", "#3c485b", 0.006); r.bild(0.03, 0.275 + i * 0.31, 0.3735, "s", 0.44, 0.14, "tafel", tafel(15), glut=1)
    r.sperre(16.05, 17, 3.55, 5.2); r.licht(15.9, 1.2, 4.4, 3, (0.4, 1, 0.65))
    for z in (6.2, 6.75, 7.3): schrank(r, 16.55, z, 0.5, 1.35, 0.6, -90, ["#d08a45", "#3f7f86", "#d08a45"][int((z - 6.2) / 0.5)])
    r.sperre(16.15, 17, 5.9, 9); pflanze(r, 16.55, 6.2, 0.75, "#c8643c", y=1.35); karton(r, 16.55, 6.95, 0.35, 0.28, 0.4, -85, 1.35)
    regal(r, 10.32, 6.4, 1.6, 2.1, 0.38, 90, "#c98549", 5, "ordner", "#2c456b"); regal(r, 10.32, 4.6, 1.6, 2.1, 0.38, 90, "#c98549", 5, "buecher", "#2c456b"); r.sperre(10, 10.6, 3.7, 7.3)
    # Schluesselkasten, Uhr, Plan
    gerahmt(r, "n", 11.3, 1.75, 1.2, 0.62, "plan", (0, 0, 1, 1), "#1c2026", passe="#ffffff"); r.wb("n", 15.1, 2.1, 0.42, 0.42, "tafel", tafel(5)); r.wb("n", 15.9, 1.7, 0.34, 0.34, "tafel", tafel(9))
    r.wk("w", 7.75, 8.35, 1.3, 1.95, 0, 0.05, "holz", NUSS, 0.01); r.wb("w", 8.05, 1.625, 0.52, 0.57, "stoff", (0, 0, 1.4, 1.6), 0.052, "#7a1f2a")
    for i in range(12): a, y = 7.88 + (i % 4) * 0.115, 1.80 - (i // 4) * 0.17; r.wk("w", a - 0.012, a + 0.012, y - 0.10, y, 0.054, 0.062, "stahl", MESSING); r.wk("w", a - 0.02, a + 0.02, y - 0.14, y - 0.09, 0.054, 0.064, "glatt", ["#d0312d", "#2f6fb2", "#e0a020", "#2e9e5b"][i % 4])
    r.wb("o", 3.0, 1.75, 0.34, 0.34, "tafel", tafel(4)); gerahmt(r, "o", 6.75, 1.95, 1.2, 0.7, "gemaelde", VIERTEL[2], GOLD)
    teppich(r, 12.2, 14.8, 4.0, 5.9, "#c9543a"); papierkorb(r, 15.85, 8.5); loescher(r, 15.0, 2.25, 1)
    r.k(10.9, 11.7, 0.0, 0.42, 2.18, 2.6, "stoff", "#d9a441", 0.05); r.k(10.9, 11.7, 0.38, 0.8, 2.12, 2.3, "stoff", "#d9a441", 0.05); r.sperre(10.8, 11.8, 2, 2.65)
    for x in (12, 15): deckenfeld(r, x, 5.2, 1.1, 0.5, 48, (0.92, 0.95, 1), "#eaf2ff")
    for a in (3.0, 8.4): wandlampe(r, "w", a, 2.1, 16)
    wandlampe(r, "o", 8.3, 2.1, 16)
    return r, 1024


def nord():
    r = Raum("nord", 18, 28, -11, -2, 3.6, T)
    boden(r, "marmor", "#ffffff", ("beton", "#33507c"), 0.3, ("glatt", "#d9a441"))
    r.waende([(0, 1.1, "marmor", "#a9c4e0"), (1.1, 3.6, "putz", "#dce9f5")], [("n", 21.2, 24.8, 0, 2.7)], sockel="#22385c", leiste=(1.07, "stahl", "#d9b45a"))
    decke(r, "putz", "#f7f3ea"); r.tueren_bauen("#8a5630", "#b5713c", "#c98549")
    for z in (-8.6, -6.4, -4.2): r.k(18.1, 27.9, 3.36, 3.6, z - 0.12, z + 0.12, "putz", "#c9dcef", 0.02)
    # Glasfront mit Regen
    r.bild(23, 1.55, -11.25, "s", 5.2, 3.1, "regen", glut=1); r.licht(23, 1.5, -10.95, 150, (0.78, 0.88, 1), 3.4, 2.5, (23, 0.9, -5))
    for x in (21.2, 22.1, 23.0, 23.9, 24.8): r.k(x - 0.04, x + 0.04, 0, 2.7, -10.98, -10.86, "metall", "#1f3b5c", 0.008)
    for y in (0.0, 0.95, 2.18, 2.64): r.k(21.2, 24.8, y, y + 0.08, -10.98, -10.86, "metall", "#1f3b5c", 0.008)
    for x in (22.85, 23.15): r.k(x - 0.015, x + 0.015, 0.75, 1.55, -10.84, -10.80, "stahl", MESSING, 0.006)
    r.wb("n", 23, 3.02, 1.0, 0.5, "tafel", (0.004, 0.754, 0.496, 0.996), glut=1); r.licht(23, 2.9, -10.6, 5, (0.4, 1, 0.6))
    r.k(21.5, 24.5, 0, 0.014, -10.7, -9.3, "teppich", "#3a4048"); r.k(22.3, 23.7, 0, 0.016, -9.3, -2.6, "teppich", "#a5322f")
    # Metalldetektor bei 20,5 / -9
    with r.bei(20.5, -9):
        for x in (-0.5, 0.5): r.k(x - 0.07, x + 0.07, 0, 2.15, -0.3, 0.3, "metall", "#dfe5ea", 0.03); r.k(x - 0.075, x + 0.075, 0.5, 1.8, -0.18, 0.18, "glatt", "#2f6fb2", 0.01)
        r.k(-0.57, 0.57, 2.15, 2.36, -0.3, 0.3, "metall", "#dfe5ea", 0.03); r.k(-0.3, 0.3, 2.2, 2.31, 0.3, 0.31, "glatt", "#15181c"); r.k(-0.24, -0.02, 2.23, 2.28, 0.309, 0.313, F="#39e07f", glut=1)
    with r.bei(18.75, -9.0):  # Roentgenband
        r.k(-0.35, 0.35, 0.0, 0.62, -1.2, 1.2, "metall", "#5a6f86", 0.02); r.k(-0.3, 0.3, 0.62, 0.66, -1.2, 1.2, "glatt", "#1a1c20"); r.k(-0.4, 0.4, 0.55, 1.35, -0.5, 0.5, "metall", "#e6ebef", 0.04)
        for z in (-0.505, 0.505): r.k(-0.28, 0.28, 0.66, 1.05, min(z, z * 1.01), max(z, z * 1.01), "glatt", "#101216")
        r.k(-0.24, 0.2, 0.66, 0.78, 0.65, 1.05, "glatt", "#d9a441", 0.02); r.k(-0.12, 0.12, 0.70, 0.92, 0.75, 0.95, "stoff", "#7a1f2a", 0.04); r.bild(0.403, 1.1, 0.0, "o", 0.34, 0.34, "tafel", tafel(3))
    r.sperre(18, 19.2, -10.4, -7.6)
    # Empfangstresen
    r.k(24.6, 26.8, 0, 1.0, -9.9, -9.35, "holz", "#3f6f9f", 0.02); r.k(24.5, 26.9, 1.0, 1.06, -10.0, -9.25, "marmor", "#ffffff", 0.01)
    for i in range(7): r.k(24.75 + i * 0.3, 24.93 + i * 0.3, 0.12, 0.9, -9.352, -9.33, "holz", "#c98549", 0.008)
    monitor(r, 26.2, 1.06, -9.65, "n"); r.dreh(25.1, 1.06, -9.6, [(0.05, 0), (0.08, 0.08), (0.05, 0.2), (0.06, 0.24), (0, 0.23)], "glatt", "#2b6f9f", 16)
    for i in range(9): a = i * 0.7; r.rohr((25.1, 1.26, -9.6), (25.1 + 0.13 * math.cos(a), 1.48 + 0.05 * (i % 3), -9.6 + 0.13 * math.sin(a)), 0.004, "glatt", "#3f8a45", 4); r.kugel(25.1 + 0.13 * math.cos(a), 1.5 + 0.05 * (i % 3), -9.6 + 0.13 * math.sin(a), 0.035, F=["#e4572e", "#f2c14e", "#f4f1ea", "#c9446a"][i % 4], n=8)
    papiere(r, 25.6, -9.6, 1.06, 3); r.sperre(24.4, 27.0, -10.9, -9.15); stuhl(r, 25.7, -10.35, 180, "#c9543a", True); regal(r, 27.2, -10.68, 1.2, 2.0, 0.34, 0, "#c98549", 5, "ordner", "#2c456b"); r.sperre(26.6, 28, -11, -10.4)
    # Absperrung
    for x in (21.9, 24.1):
        zs = (-7.6, -6.0, -4.4) if x > 23 else (-6.0, -4.4)
        for z in zs: r.zyl(x, z, 0, 0.03, 0.15, "stahl", MESSING, 18); r.zyl(x, z, 0.03, 0.95, 0.022, "stahl", MESSING, 10); r.kugel(x, 0.97, z, 0.04, "stahl", MESSING, 12); r.sperre(x - 0.05, x + 0.05, z - 0.05, z + 0.05)
        for z0, z1 in zip(zs, zs[1:]):
            p = [(x, 0.90 - 0.22 * math.sin(math.pi * i / 6), z0 + (z1 - z0) * i / 6) for i in range(7)]
            for a, b in zip(p, p[1:]): r.rohr(a, b, 0.02, "stoff", "#b5382f", 8)
        r.sperre(x - 0.05, x + 0.05, zs[0], zs[-1])
    # Schirmstaender bei 27,3 / -4,5
    r.dreh(27.3, 0, -4.5, [(0.16, 0), (0.20, 0.52), (0.185, 0.52), (0.15, 0.02), (0, 0.02)], "stahl", GOLD, 18)
    for i, F in enumerate(("#1f6fb2", "#c0392b", "#f2c14e", "#22262c", "#2e7d5b")): a = i * 1.257; x, z = 27.3 + 0.08 * math.cos(a), -4.5 + 0.08 * math.sin(a); r.dreh(x, 0.1, z, [(0.01, 0), (0.035, 0.35), (0.045, 0.62), (0.01, 0.68), (0.008, 0.86), (0, 0.86)], "stoff", F, 9); r.rohr((x, 0.95, z), (x + 0.05 * math.cos(a), 1.0, z + 0.05 * math.sin(a)), 0.012, "holz", NUSS, 6)
    # Spinde, Bank, Bilder, Pflanzen
    for i in range(5): F = ["#d9663c", "#3f7f86", "#e0b040"][i % 3]; r.wk("w", -6.9 + i * 0.5, -6.42 + i * 0.5, 0.08, 1.9, 0, 0.42, "metall", F, 0.012); r.wk("w", -6.86 + i * 0.5, -6.46 + i * 0.5, 0.14, 1.84, 0.42, 0.435, "metall", F, 0.008); r.wk("w", -6.52 + i * 0.5, -6.50 + i * 0.5, 0.95, 1.10, 0.44, 0.46, "stahl", "#e5e8ea"); r.wk("w", -6.78 + i * 0.5, -6.54 + i * 0.5, 1.55, 1.70, 0.436, 0.439, "glatt", "#22304a")
    r.sperre(18, 18.6, -7.0, -4.3)
    gerahmt(r, "w", -3.2, 1.95, 1.2, 0.9, "gemaelde", VIERTEL[3], GOLD, True); gerahmt(r, "o", -7.2, 1.95, 1.7, 1.2, "gemaelde", VIERTEL[0], GOLD, True); gerahmt(r, "s", 19.8, 1.95, 1.4, 1.0, "gemaelde", VIERTEL[1], GOLD, True); gerahmt(r, "s", 26.2, 1.9, 0.75, 1.05, "plakat", (0, 0, 1, 1), "#1c2026", True, "#ffffff")
    gerahmt(r, "n", 19.4, 1.95, 0.62, 1.2, "plakat2", (0.5, 0, 1, 1), "#1c2026", passe="#ffffff"); r.wb("n", 25.6, 2.2, 0.5, 0.5, "tafel", tafel(5))
    bank(r, 27.55, -7.2, 1.8, "#2f6f73", 90); r.sperre(27.25, 28, -8.2, -6.2)
    for x, z, h, F, a in ((20.9 - 0.6, -10.5, 1.8, "#c8643c", 0), (27.4, -2.6, 1.7, "#d9a441", 1), (18.6, -2.6, 1.7, "#2f6f73", 0), (27.45, -5.6, 1.2, "#c8643c", 0)): pflanze(r, x, z, h, F, a); r.sperre(x - 0.22, x + 0.22, z - 0.22, z + 0.22)
    for x in (20.4, 25.6):
        for z in (-7.5, -3.3): deckenfeld(r, x, z, 1.1, 0.5, 62)
    for x, z in ((23, -5.3),):  # Kronleuchter aus Kugeln
        r.rohr((x, 2.6, z), (x, 3.6, z), 0.012, "stahl", MESSING)
        for i in range(8): a = i * 0.785; r.rohr((x, 2.7, z), (x + 0.5 * math.cos(a), 2.62 + 0.1 * (i % 2), z + 0.5 * math.sin(a)), 0.008, "stahl", MESSING, 6); r.kugel(x + 0.5 * math.cos(a), 2.60 + 0.1 * (i % 2), z + 0.5 * math.sin(a), 0.075, F="#ffe6b8", glut=1, n=12)
        r.licht(x, 2.45, z, 70, WARM, r=0.4)
    return r, 1024


def transport():
    r = Raum("transport", 24, 32, 2, 9, 3.0, T)
    boden(r, "parkett", "#f0dcc4", ("holz", "#7a4a2a"), 0.25)
    r.waende([(0, 1.0, "holz", "#e2ab84"), (1.0, 3.0, "putz", "#f3d9a4")], sockel="#5a3220", leiste=(0.97, "holz", "#7a4a2a"))
    decke(r, "decke", "#fbf4e6"); r.tueren_bauen("#8a5630", "#b5713c", "#c98549")
    teppich(r, 26.2, 30.2, 3.6, 6.7, "#3f7f86", "#e3b448")
    # Schreibtisch 26 bis 30,5 / 7 bis 8
    r.k(26, 30.5, 0.75, 0.80, 7.0, 8.0, "holz", "#c98549", 0.012)
    for x0 in (26.06, 29.75):
        r.k(x0, x0 + 0.69, 0, 0.75, 7.08, 7.95, "holz", "#a8623a", 0.01)
        for i in range(3): r.k(x0 + 0.05, x0 + 0.64, 0.06 + i * 0.23, 0.27 + i * 0.23, 7.95, 7.965, "holz", "#c98549", 0.008); r.kugel(x0 + 0.345, 0.17 + i * 0.23, 7.975, 0.018, "stahl", MESSING, 8)
    r.k(26.75, 29.75, 0.2, 0.75, 7.12, 7.15, "holz", "#a8623a")
    with r.bei(29.3, 7.5, 180, y=0.80):  # rotes Telefon
        r.k(-0.12, 0.12, 0.001, 0.055, -0.1, 0.1, "glatt", "#cf2f27", 0.02); r.k(-0.13, 0.13, 0.075, 0.115, -0.09, -0.035, "glatt", "#b3231c", 0.018); r.k(-0.02, 0.02, 0.05, 0.08, -0.08, -0.04, "glatt", "#b3231c"); r.dreh(0, 0.055, 0.03, [(0.06, 0), (0.055, 0.012), (0, 0.012)], "glatt", "#f4f1ea", 16)
        for i in range(8): r.rohr((-0.12 - i * 0.03, 0.012 + 0.012 * (i % 2), -0.06), (-0.15 - i * 0.03, 0.012 + 0.012 * ((i + 1) % 2), -0.06), 0.006, "glatt", "#1a1c20", 5)
    with r.bei(26.8, 7.5, y=0.80): r.dreh(0, 0.02, 0, [(0.022, 0), (0.016, 0.05), (0.026, 0.10), (0, 0.125)], "holz", NUSS, 12); r.k(-0.05, 0.05, 0.001, 0.025, -0.03, 0.03, "glatt", "#20242a", 0.004); r.k(0.09, 0.23, 0.001, 0.018, -0.05, 0.05, "glatt", "#2f5fa8", 0.005); r.k(0.10, 0.22, 0.018, 0.02, -0.04, 0.04, "stoff", "#7a1f2a")
    monitor(r, 28.3, 0.8, 7.75 - 0.15, "s", 0.56, 0.34); tastatur(r, 28.3, 0.8, 7.85); papiere(r, 27.4, 7.5, 0.8, 5); tasse(r, 28.85, 7.3, 0.8, "#3f7f86"); tischlampe(r, 30.15, 0.8, 7.45, "#2e7d5b", 12)
    r.k(27.0, 27.32, 0.8, 0.83, 7.62, 7.88, "glatt", "#22262c", 0.006); r.k(27.0, 27.32, 0.87, 0.90, 7.62, 7.88, "glatt", "#22262c", 0.006); r.k(27.0, 27.02, 0.8, 0.9, 7.62, 7.88, "glatt", "#22262c"); stuhl(r, 28.3, 8.45, 180 + 180, "#c9543a", True)
    # Lieferscheine an der Ostwand
    r.wk("o", 4.74, 6.26, 0.84, 2.36, 0, 0.035, "holz", NUSS, 0.012); r.wb("o", 5.5, 1.6, 1.4, 1.4, "brett", d=0.04)
    for z, F in ((3.0, "#3f7f86"), (3.6, "#d08a45")): schrank(r, 31.6, z, 0.55, 1.4, 0.55, -90, F)
    r.sperre(31.2, 32, 2.6, 4.0); pflanze(r, 31.6, 3.0, 0.8, "#c8643c", y=1.4); karton(r, 31.6, 3.6, 0.4, 0.3, 0.42, 95, 1.4)
    regal(r, 24.32, 4.4, 1.7, 2.1, 0.38, 90, "#c98549", 5, "ordner", "#8a4a2c"); regal(r, 24.32, 6.4, 1.7, 2.1, 0.38, 90, "#c98549", 4, "karton", "#8a4a2c"); r.sperre(24, 24.6, 3.4, 7.4)
    # Karte, Kalender, Uhr, Bilder
    r.wk("s", 26.9, 28.3 + 0.2, 1.2, 2.6, 0, 0.03, "holz", NUSS, 0.01); r.wb("s", 27.7, 1.9, 1.48, 1.3, "karte", d=0.035); gerahmt(r, "s", 29.6, 1.95, 0.62, 1.15, "plakat2", (0.5, 0, 1, 1), "#1c2026", passe="#ffffff"); r.wb("s", 25.7, 1.8, 0.4, 0.4, "tafel", tafel(9)); r.wb("n", 29.6, 2.0, 0.42, 0.42, "tafel", tafel(5))
    gerahmt(r, "n", 25.7, 1.8, 1.3, 0.95, "gemaelde", VIERTEL[3], GOLD, True); gerahmt(r, "n", 30.9, 1.8, 1.0, 0.8, "gemaelde", VIERTEL[2], GOLD, True); wandlampe(r, "o", 7.4, 2.0, 18); wandlampe(r, "w", 8.2, 2.0, 18); wandlampe(r, "o", 2.45 + 1.95, 2.2, 10)
    # Pakete, Sackkarre, Besucherstuhl, Pflanzen
    for x, z, b, h, t, d, y in ((30.2, 2.6, 0.6, 0.45, 0.5, 4, 0), (30.25, 2.62, 0.45, 0.35, 0.4, -10, 0.45), (30.85, 2.6, 0.5, 0.6, 0.45, -3, 0)): karton(r, x, z, b, h, t, d, y)
    r.sperre(29.8, 31.2, 2, 2.95)
    with r.bei(25.0, 2.45, 0):
        for i in (-0.18, 0.18): r.rohr((i, 0.12, 0.0), (i, 1.25, -0.16), 0.016, "stahl", "#d9402f")
        for y in (0.4, 0.75, 1.1, 1.24): r.rohr((-0.18, y, -0.14 * y), (0.18, y, -0.14 * y), 0.012, "stahl", "#d9402f")
        r.k(-0.24, 0.24, 0.03, 0.05, 0.0, 0.26, "stahl", "#c8ccd0")
        for i in (-0.23, 0.23): r.rohr((i - 0.03, 0.12, -0.05), (i + 0.03, 0.12, -0.05), 0.12, "glatt", "#1a1c20", 14)
        r.k(-0.2, 0.2, 0.05, 0.42, 0.0, 0.26, "karton", "#ffffff", 0.006)
    r.sperre(24.6, 25.4, 2, 2.8); stuhl(r, 26.6, 4.7, 60, "#d9a441"); r.sperre(26.35, 26.85, 4.45, 4.95)
    pflanze(r, 31.5, 8.45, 1.7, "#d9a441"); r.sperre(31.2, 32, 8.1, 9); pflanze(r, 24.6, 8.5, 1.5, "#c8643c", 1); r.sperre(24.3, 24.9, 8.2, 8.8); papierkorb(r, 30.85, 7.6, "#c9543a"); r.sperre(30.6, 31.1, 7.4, 7.9)
    for x in (26.4, 29.8): deckenfeld(r, x, 5.0, 1.1, 0.5, 46)
    haengelampe(r, 28.3, 7.3, 1.98, 34, "#2e7d5b", 0.24)
    return r, 1024


def quai():
    r = Raum("quai", 44, 64, -9, 11, 6.0, T)
    boden(r, "beton", "#e9e2d4")
    r.waende([(0, 1.3, "ziegel", "#c9643f"), (1.3, 1.42, "metall", "#f2c12e"), (1.42, 6.0, "ziegel", "#f0e4cc")], [("o", -4, 6, 0, 4.6)], sockel="#3a3f47", sockel_h=0.10)
    r.flaeche([(44, 6, -9), (64, 6, -9), (64, 6, 11), (44, 6, 11)], (0, -1, 0), "lamellen", "#b8c6d0"); r.tueren_bauen("#3f5f86", "#3f7f86", "#4f959c")
    # Stahltraeger und Stuetzen
    for x in (47.5, 52.5, 57.5, 62.5):
        for y0, y1, b in ((5.35, 5.42, 0.16), (5.72, 5.79, 0.16), (5.42, 5.72, 0.03)): r.k(x - b, x + b, y0, y1, -8.9, 10.9, "metall", "#2f6fa0")
        for q in "ns":
            r.wk(q, x - 0.16, x + 0.16, 0, 5.4, 0, 0.05, "metall", "#2f6fa0"); r.wk(q, x - 0.03, x + 0.03, 0, 5.4, 0.05, 0.24, "metall", "#2f6fa0"); r.wk(q, x - 0.16, x + 0.16, 0, 5.4, 0.24, 0.29, "metall", "#2f6fa0"); r.wk(q, x - 0.17, x + 0.17, 0, 1.1, 0.29, 0.30, "metall", "#f2c12e")
    for z in (-5, 1, 7): r.k(44.1, 63.9, 5.79, 5.93, z - 0.07, z + 0.07, "metall", "#3f7fae")
    for z, F, d in ((10.5, "#c8743c", 0.07), (10.25, "#c0392b", 0.05)): r.rohr((44.1, 4.6, z), (63.9, 4.6, z), d, "stahl", F, 10)
    # Tor nach draussen
    r.bild(66.6, 2.3, 1, "w", 15, 6.2, "regen", glut=1); r.licht(64.6, 2.6, 1, 520, (0.82, 0.90, 1), 9.6, 4.2, (54, 0.6, 1)); r.k(63.9, 66.6, -0.03, -0.001, -5, 7, "beton", "#9aa2a8")
    for z in (-4.12, 6.0): r.k(63.78, 64.0, 0, 4.7, z, z + 0.12, "metall", "#f2c12e", 0.01)
    r.k(63.75, 64.0, 4.6, 5.1, -4.2, 6.2, "lamellen", "#8fa3b3"); r.wk("o", -4.0, 6.0, 4.55, 4.62, 0, 0.12, "metall", "#f2c12e")
    # Lastwagen (Heck nach Westen, offen), belegt 58,6 bis 65 / -0,3 bis 2,3
    with r.bei(58.6, 1):
        r.k(0.0, 6.6, 0.42, 0.55, -1.22, 1.22, "metall", "#2a2f36"); r.flaeche([(0.02, 0.55, -1.2), (6.5, 0.55, -1.2), (6.5, 0.55, 1.2), (0.02, 0.55, 1.2)], (0, 1, 0), "bretter", "#c9a070")
        B = "#2467b0"
        for z0, z1 in ((-1.25, -1.2), (1.2, 1.25)): r.k(0, 6.5, 0.55, 3.1, z0, z1, "lamellen" if False else "metall", B)
        r.k(0, 6.5, 3.05, 3.12, -1.25, 1.25, "metall", B); r.k(6.45, 6.5, 0.55, 3.1, -1.25, 1.25, "metall", "#d9dde0")
        for z in (-1.255, 1.205): r.k(0, 6.5, 1.0, 1.22, z, z + 0.05, "metall", "#f2c14e")
        for z in (-1.25, 1.19): r.k(-0.03, 0.05, 0.5, 3.14, z, z + 0.06, "metall", "#e6ebef", 0.008)
        r.k(-0.03, 0.05, 3.06, 3.16, -1.25, 1.25, "metall", "#e6ebef", 0.008); r.k(-0.05, 0.04, 0.34, 0.5, -1.25, 1.25, "tafel_warn")
        for z in (-1.05, 0.93): r.k(-0.055, -0.045, 0.38, 0.47, z, z + 0.12, F="#ff5a3a", glut=1)
        for z, d in ((-1.25, 1), (1.25, -1)):  # Tuerfluegel, nach aussen geklappt
            with r.bei(58.6, 1 + z, 0): r.k(0.02, 1.2, 0.55, 3.05, -d * 0.09 - 0.02, -d * 0.09 + 0.02, "metall", "#1f5a9c", 0.008)
        with r.bei(58.6, 1):
            for x in (1.3, 5.2):
                for z in (-1.02, 1.02): r.rohr((x, 0.42, z - 0.13), (x, 0.42, z + 0.13), 0.42, "glatt", "#17191d", 20); r.rohr((x, 0.42, z - 0.135), (x, 0.42, z + 0.135), 0.2, "stahl", "#c8ccd0", 14)
            for x, z, b, h in ((2.6, -0.6, 1.0, 1.2), (3.9, 0.5, 1.2, 1.5), (5.3, -0.3, 1.1, 1.0)): kiste(r, 58.6 + x, 1 + z, b, h, 0.9, 4, 0.55)
            r.licht(59.4, 2.85, 1, 14, WARM)
    # Rampe zum Lastwagen
    r.flaeche([(57.2, 0.01, 0.0), (58.6, 0.54, 0.0), (58.6, 0.54, 2.0), (57.2, 0.01, 2.0)], (0, 1, 0), "stahl", "#cfd5d9")
    for z, n in ((0.0, -1), (2.0, 1)): r.flaeche([(57.2, 0, z), (58.6, 0, z), (58.6, 0.54, z)] + [(57.2, 0.01, z)], (0, 0, n), "metall", "#f2c12e")
    r.sperre(57.1, 58.6, -0.1, 2.1)
    # Vier Bilderkisten, Vorderseite nach Westen
    for i, z in enumerate((-4.8, -1.6, 1.6, 4.8)):
        kiste(r, 54, z, 1.0, 1.36, 1.6, 0, 0, "#ffffff", False); r.k(53.44, 53.476, 0.30, 1.16, z - 0.66, z + 0.66, "glatt", "#f7f3e8", 0.004); r.bild(53.436, 1.02, z + 0.47, "w", 0.26, 0.26, "tafel", tafel(6)); r.bild(53.436, 0.55, z + 0.47, "w", 0.26, 0.26, "tafel", tafel(7))
    # Audioguide-Saeule bei 46,5 / -6,5
    with r.bei(46.5, -6.5, 45):
        r.k(-0.3, 0.3, 0, 0.06, -0.25, 0.25, "stahl", "#8a9096", 0.01); r.k(-0.24, 0.24, 0.06, 1.12, -0.16, 0.16, "metall", "#1f6f78", 0.03); r.k(-0.26, 0.26, 1.12, 1.5, -0.06, 0.12, "metall", "#e3b448", 0.03); r.bild(0, 1.32, 0.123, "s", 0.42, 0.28, "tafel", tafel(13), glut=1)
        for x in (-0.12, 0.12): r.dreh(x, 0.72, 0.16, [(0.0, 0), (0.05, 0.01), (0.05, 0.09), (0, 0.10)], "glatt", "#15181c", 12)
        for i in range(6): a0, a1 = math.pi * i / 6, math.pi * (i + 1) / 6; r.rohr((0.12 * math.cos(a0), 0.82 + 0.13 * math.sin(a0), 0.18), (0.12 * math.cos(a1), 0.82 + 0.13 * math.sin(a1), 0.18), 0.014, "glatt", "#15181c", 6)
    r.licht(46.9, 1.4, -6.1, 5, WARM)
    # Paletten bei 47,5 / 9,3
    for x, z, n in ((47.1, 9.4, 5), (48.4, 9.35, 2)):
        for i in range(n):
            y, w = i * 0.145, r.r.uniform(-3, 3)
            with r.bei(x, z, w, y=y):
                for j in range(5): r.k(-0.58, 0.58, 0.10, 0.125, -0.46 + j * 0.2, -0.32 + j * 0.2, "bretter", r.r.choice(["#ffffff", "#e0c49a", "#c9a070"]))
                for zz in (-0.42, 0, 0.42): r.k(-0.58, 0.58, 0.001, 0.10, zz - 0.05, zz + 0.05, "bretter", "#c9a070")
    karton(r, 48.4, 9.35, 0.8, 0.6, 0.7, 6, 0.27); karton(r, 48.45, 9.3, 0.5, 0.4, 0.5, -12, 0.87)
    stapler(r, 59, -6.5)
    r.k(60.6, 61.25, 0.0, 0.32, -7.6, -7.25, "metall", "#c9302a", 0.02) if False else r.k(59.85, 60.45, 0.0, 0.3, -7.55, -7.2, "metall", "#c9302a", 0.02); r.rohr((60.0, 0.36, -7.37), (60.3, 0.36, -7.37), 0.014, "stahl", "#22262c")
    r.k(60.02, 60.22, 0.375, 0.45, -7.42, -7.33, "glatt", "#2f7f3f", 0.015)
    # Hochregale an der Nordwand
    for n, x in enumerate((46.6 + 1.5, 51.2, 54.4, 57.4 + 3.4)):
        for i in (-1.45, 1.45):
            for z in (-8.8, -8.0): r.k(x + i - 0.045, x + i + 0.045, 0, 4.2, z - 0.045, z + 0.045, "metall", "#1f5a9c", 0.006)
            for j in range(6): r.rohr((x + i, 0.3 + j * 0.65, -8.8 if j % 2 else -8.0), (x + i, 0.95 + j * 0.65, -8.0 if j % 2 else -8.8), 0.014, "metall", "#1f5a9c", 5)
        for y in (0.12, 1.55, 3.0):
            for z in (-8.8, -8.0): r.k(x - 1.45, x + 1.45, y, y + 0.11, z - 0.03, z + 0.03, "metall", "#ee7a2a", 0.006)
            r.k(x - 1.42, x + 1.42, y + 0.11, y + 0.13, -8.82, -7.98, "bretter", "#d9b98a")
            xx = x - 1.3
            while xx < x + 0.75:
                b = r.r.uniform(0.5, 0.95); b = min(b, x + 1.35 - xx); h = r.r.uniform(0.45, 1.05)
                (kiste if r.r.random() < 0.55 else karton)(r, xx + b / 2, -8.4, b, h, 0.66, 0, y + 0.13, r.r.choice(["#ffffff", "#ffe6c0", "#dfeaf2"])); xx += b + 0.12
        r.sperre(x - 1.6, x + 1.6, -9, -7.85)
    # Suedwand: Kistenstapel, Werkbank, Spinde
    for x, z, b, h, t, y in ((51.3, 10.2, 1.3, 1.1, 0.9, 0), (52.8, 10.2, 1.2, 1.4, 0.9, 0), (51.5, 10.2, 0.9, 0.7, 0.8, 1.1), (54.3, 10.25, 1.4, 0.9, 0.8, 0), (54.1, 10.25, 0.9, 0.8, 0.7, 0.9)): kiste(r, x, z, b, h, t, r.r.uniform(-3, 3), y)
    r.sperre(50.5, 55.1, 9.65, 11)
    tisch(r, 60.2, 10.35, 2.4, 0.8, 0.9, "#c9935a", "#2f5f86"); r.sperre(58.9, 61.5, 9.8, 11); r.wk("s", 59.0, 61.4, 1.3 + 0.2, 2.5, 0, 0.03, "bretter", "#3f7f86", 0.01)
    for i in range(9): a = 59.2 + i * 0.25; h = r.r.uniform(0.2, 0.5); F = r.r.choice(["#c0392b", "#f2c14e", "#22262c", "#e0813a"]); r.wk("s", a - 0.018, a + 0.018, 2.35 - h, 2.35, 0.03, 0.055, "glatt", F, 0.006); r.wk("s", a - 0.045, a + 0.045, 2.28 - h, 2.36 - h, 0.03, 0.05, "stahl", "#c8ccd0", 0.006)
    r.k(59.4, 59.9, 0.9, 1.15, 10.2, 10.5, "metall", "#2f7f3f", 0.02); r.k(60.4, 60.55, 0.9, 1.08, 10.2, 10.45, "metall", "#c0392b", 0.02); tischlampe(r, 61.1, 0.9, 10.35, "#ee7a2a", 12)
    # Fasser, Leitkegel, Poller, Schilder, Pinnwand
    for x, z, F in ((62.9, 9.9, "#1f6fb2"), (62.95, 9.2, "#e07a2a"), (62.2, 10.2, "#2e7d5b")):
        r.dreh(x, 0, z, [(0.28, 0), (0.29, 0.03), (0.28, 0.06), (0.28, 0.28), (0.295, 0.30), (0.28, 0.32), (0.28, 0.58), (0.295, 0.60), (0.28, 0.62), (0.28, 0.85), (0.29, 0.88), (0.27, 0.86), (0, 0.86)], "metall", F, 20)
    r.sperre(61.8, 64, 8.8, 11)
    for x, z in ((57.0, -2.0), (57.0, 4.2), (61.3, -5.0)): r.k(x - 0.17, x + 0.17, 0, 0.03, z - 0.17, z + 0.17, "glatt", "#22262c", 0.008); r.dreh(x, 0.03, z, [(0.13, 0), (0.095, 0.2)], "glatt", "#ee5a24", 16); r.dreh(x, 0.23, z, [(0.095, 0), (0.07, 0.14)], "glatt", "#f7f4ec", 16); r.dreh(x, 0.37, z, [(0.07, 0), (0.03, 0.22), (0, 0.22)], "glatt", "#ee5a24", 16); r.sperre(x - 0.12, x + 0.12, z - 0.12, z + 0.12)
    for z in (-1.75, 1.75): r.zyl(44.55, z, 0, 0.95, 0.075, "metall", "#f2c12e", 16); r.zyl(44.55, z, 0.45, 0.62, 0.077, "glatt", "#1c1f24", 16); r.kugel(44.55, 0.95, z, 0.075, "metall", "#f2c12e", 14); r.sperre(44.4, 44.7, z - 0.1, z + 0.1)
    for a, i in ((-3.2, 4), (3.2, 3), (-4.1, 8), (4.1, 2)): r.wb("w", a, 2.1, 0.55, 0.55, "tafel", tafel(i))
    r.wb("w", 0, 3.5, 1.3, 1.3, "tafel", tafel(5)); r.wk("w", 6.0, 8.0, 1.5, 2.7, 0, 0.03, "holz", NUSS, 0.01); r.wb("w", 7.0, 2.1, 1.88, 1.08, "brett", d=0.035); gerahmt(r, "w", -6.6, 2.3, 1.0, 1.4, "plakat", (0, 0, 1, 1), "#1c2026", passe="#ffffff"); gerahmt(r, "s", 48.0, 2.7, 1.9, 1.25, "gemaelde", VIERTEL[2], GOLD)
    loescher(r, 44.3, -2.6, 1); loescher(r, 56.4, 10.7, -1); r.wb("s", 56.4, 1.75, 0.4, 0.4, "tafel", tafel(2)); pflanze(r, 44.75, 10.3, 2.0, "#c8643c"); pflanze(r, 44.7, 4.9, 1.6, "#d9a441", 1); r.sperre(44.3, 45.1, 9.9, 10.7); r.sperre(44.4, 45.0, 4.6, 5.2)
    # Linien auf dem Boden
    for x0, x1, z0, z1 in ((50.95, 51.05, -5.6, 7.5), (56.45, 56.55, -5.6, 7.5), (51.05, 56.45, -5.65, -5.55), (51.05, 56.45, 7.4, 7.5)): r.k(x0, x1, 0, 0.004, z0, z1, "metall", "#f2c12e")
    for i in range(6): r.k(45.2 + i * 0.95, 45.75 + i * 0.95, 0, 0.004, -0.09, 0.09, "metall", "#f7f4ec")
    for z in (-1.1, 1.1): r.k(44.2, 50.95, 0, 0.004, z - 0.04, z + 0.04, "metall", "#2f7fc0")
    for x in (48, 53, 58):
        for z in (-5, 1.6, 7.6): haengelampe(r, x, z, 4.3, 210, "#1f6f78", 0.42)
    return r, 2048


def stapler(r, x, z):
    G = "#f0ae1c"
    with r.bei(x, z, 0):
        r.k(-0.55, 0.55, 0.28, 0.85, -0.45, 1.25, "metall", G, 0.05); r.k(-0.52, 0.52, 0.85, 1.15, 0.65, 1.25, "metall", G, 0.08); r.k(-0.53, 0.53, 0.32, 0.72, 1.2, 1.4, "metall", "#2a2f36", 0.05)
        r.k(-0.28, 0.28, 0.85, 0.98, 0.05, 0.55, "stoff", "#22262c", 0.04); r.k(-0.28, 0.28, 0.95, 1.45, 0.5, 0.62, "stoff", "#22262c", 0.04)
        for i in (-0.5, 0.5): r.rohr((i, 0.8, -0.35), (i * 0.92, 2.1, -0.15), 0.028, "metall", "#2a2f36"); r.rohr((i, 1.1, 1.1), (i * 0.92, 2.1, 0.8), 0.028, "metall", "#2a2f36"); r.rohr((i * 0.92, 2.1, -0.15), (i * 0.92, 2.1, 0.8), 0.028, "metall", "#2a2f36")
        for j in range(5): r.rohr((-0.46, 2.1, -0.1 + j * 0.21), (0.46, 2.1, -0.1 + j * 0.21), 0.016, "metall", "#2a2f36")
        r.rohr((0, 0.85, -0.3), (0, 1.2, -0.15), 0.02, "metall", "#2a2f36")
        for i in range(12): a, b = i * 0.5236, (i + 1) * 0.5236; r.rohr((0.16 * math.cos(a), 1.21 + 0.05 * math.sin(a), -0.14 + 0.15 * math.sin(a)), (0.16 * math.cos(b), 1.21 + 0.05 * math.sin(b), -0.14 + 0.15 * math.sin(b)), 0.014, "glatt", "#15181c", 5)
        for i in (-0.36, 0.36): r.k(i - 0.045, i + 0.045, 0.08, 2.35, -0.68, -0.56, "metall", "#2a2f36", 0.008); r.k(i - 0.06, i + 0.06, 0.06, 0.10, -1.75, -0.68, "stahl", "#8a9096", 0.008)
        for y in (0.35, 1.2, 2.25): r.k(-0.36, 0.36, y, y + 0.09, -0.66, -0.58, "metall", "#2a2f36")
        r.k(-0.42, 0.42, 0.12, 0.55, -0.72, -0.68, "metall", "#2a2f36", 0.01)
        for zz, q in ((-0.25, 0.30), (0.95, 0.25)):
            for i in (-0.52, 0.52): r.rohr((i - 0.1, q, zz), (i + 0.1, q, zz), q, "glatt", "#17191d", 20); r.rohr((i - 0.105, q, zz), (i + 0.105, q, zz), q * 0.5, "stahl", G, 14)
        r.zyl(0.3, 0.7, 2.12, 2.2, 0.05, F="#ff9a2a", glut=1); r.bild(-0.552, 0.6, 0.4, "w", 0.3, 0.3, "tafel", tafel(4))


def saal():
    """Ausstellungssaal fuer den Auftakt (godot/skripte/auftakt.gd). Die drei Bilder an der Nordwand haengt das Spiel hinein, die vierte Stelle ist leer."""
    r = Raum("saal", 0, 17, 0, 9, 4.5, {})
    boden(r, "parkett", "#e0b98c", ("holz", "#b98a62"), 0.30)
    r.waende([(0, 0.92, "glatt", "#dfe6df"), (0.92, 3.9, "putz", "#9fc0b4"), (3.9, 4.5, "putz", "#f3ece0")], [("o", 3.0, 6.0, 0, 3.0)], sockel="#cdd8cf", leiste=(0.90, "glatt", "#eee6d6"))
    decke(r, "decke", "#f7f2ea")
    for q in "nswo": L = 17 if q in "ns" else 9; r.wk(q, 0, L, 3.84, 3.98, 0, 0.09, "glatt", "#f6f0e4", 0.03); r.wk(q, 0, L, 4.36, 4.5, 0, 0.16, "glatt", "#f6f0e4", 0.05)
    # Kassetten in der Vertaefelung
    for q, L in (("n", 17), ("s", 17), ("w", 9)):
        a = 0.5
        while a < L - 1.3: r.wk(q, a, a + 1.1, 0.24, 0.80, 0, 0.018, "glatt", "#eaf0ea", 0.012); a += 1.35
    # Durchgang nach Osten mit dunklerem Nachbarsaal
    for a, b in ((2.8, 3.02), (5.98, 6.2)): r.wk("o", a, b, 0, 3.1, -0.1, 0.07, "glatt", "#efe6da", 0.02)
    r.wk("o", 2.7, 6.3, 2.98, 3.28, -0.1, 0.10, "glatt", "#efe6da", 0.03)
    r.flaeche([(16.9, 0, 3), (20.5, 0, 3), (20.5, 0, 6), (16.9, 0, 6)], (0, 1, 0), "parkett", "#c9a27c"); r.flaeche([(16.9, 3, 3), (20.5, 3, 3), (20.5, 3, 6), (16.9, 3, 6)], (0, -1, 0), "putz", "#cfd9d4")
    r.flaeche([(20.5, 0, 3), (20.5, 0, 6), (20.5, 3, 6), (20.5, 3, 3)], (-1, 0, 0), "putz", "#b9a6c4")
    for z, n in ((3, 1), (6, -1)): r.flaeche([(16.9, 0, z), (20.5, 0, z), (20.5, 3, z), (16.9, 3, z)], (0, 0, n), "putz", "#b9a6c4")
    r.licht(19.2, 2.8, 4.5, 26, WARM, 1, 1); r.dreh(20.0, 0, 4.5, [(0.24, 0), (0.24, 0.9), (0.28, 0.95), (0, 0.95)], "glatt", "#efe6da", 18); r.dreh(20.0, 0.95, 4.5, [(0.07, 0), (0.17, 0.18), (0.20, 0.36), (0.09, 0.52), (0.12, 0.60), (0, 0.58)], "glatt", "#7fa6c4", 18)
    # Nordwand: drei Rahmen, Platz 4 leer
    for a, b, h in ((2.9, 0.98, 1.20), (6.6, 1.32, 1.10), (10.3, 1.40, 1.04)):
        gerahmt(r, "n", a, 1.98, b, h, "glatt", (0, 0, 1, 1), GOLD, True, "#f3eee0")
        r.wk("n", a - b / 2 - 0.13, a + b / 2 + 0.13, 1.98 - h / 2 - 0.13, 1.98 + h / 2 + 0.13, 0, 0.022, "holz", "#b98a3a", 0.01)
        r.wk("n", a + b / 2 + 0.26, a + b / 2 + 0.50, 1.32, 1.47, 0, 0.012, "glatt", "#fbf7ee"); r.wk("n", a + b / 2 + 0.29, a + b / 2 + 0.45, 1.41, 1.425, 0.012, 0.014, "glatt", "#8a8078"); r.wk("n", a + b / 2 + 0.29, a + b / 2 + 0.42, 1.37, 1.38, 0.012, 0.014, "glatt", "#b0a8a0")
    a = 14.0; r.wb("n", a, 1.98, 1.12, 1.44, "putz", (0, 0, 0.56, 0.72), 0.004, "#b3d0c5")
    for x in (a - 0.3, a + 0.3): r.wk("n", x - 0.012, x + 0.012, 2.50, 2.54, 0, 0.035, "stahl", MESSING)
    r.wk("n", a - 0.18, a + 0.18, 2.93, 2.965, 0.13, 0.17, "stahl", MESSING, 0.01); r.wk("n", a - 0.012, a + 0.012, 2.86, 2.96, 0, 0.14, "stahl", MESSING); r.wk("n", a - 0.16, a + 0.16, 2.923, 2.93, 0.135, 0.165, glut=1, F="#ffe2ae"); r.licht(a, 2.89, 0.34, 12, WARM, r=0.05)
    r.wk("n", a + 0.82, a + 1.06, 1.32, 1.47, 0, 0.012, "glatt", "#fbf7ee"); r.wk("n", a + 0.85, a + 1.01, 1.41, 1.425, 0.012, 0.014, "glatt", "#8a8078"); r.wk("n", a + 0.85, a + 0.98, 1.37, 1.38, 0.012, 0.014, "glatt", "#b0a8a0")
    # Absperrung: Pfosten mit Kordel, die letzte ist gerissen
    P = [1.6, 4.4, 5.2, 8.0, 8.9, 11.7, 12.7, 15.3]
    for x in P: r.zyl(x, 1.25, 0, 0.03, 0.15, "stahl", MESSING, 18); r.zyl(x, 1.25, 0.03, 0.88, 0.02, "stahl", MESSING, 10); r.kugel(x, 0.91, 1.25, 0.04, "stahl", MESSING, 10)
    for x0, x1 in zip(P[::2], P[1::2]):
        n = 10
        if x0 > 12: q = [(x0, 0.84, 1.25), (x0 + 0.10, 0.45, 1.28), (x0 + 0.20, 0.10, 1.32), (x0 + 0.5, 0.03, 1.45), (x0 + 0.95, 0.03, 1.36), (x0 + 1.4, 0.03, 1.55)]
        else: q = [(x0 + (x1 - x0) * i / n, 0.84 - 0.26 * (1 - (2 * i / n - 1) ** 2), 1.25) for i in range(n + 1)]
        for u, v in zip(q, q[1:]): r.rohr(u, v, 0.022, "glatt", "#c9707c", 7)
    # Baenke, Teppich, Suedwand, Westwand
    for x in (4.75, 10.3): bank(r, x, 5.2, 2.2, "#d98f94")
    teppich(r, 1.6, 15.4, 3.9, 6.5, "#b9cfd9", "#e8d3a2")
    for a, b, h, v in ((3.0, 1.5, 1.1, 0), (7.0, 1.1, 0.85, 3), (10.8, 1.6, 1.15, 1), (14.4, 1.1, 0.85, 2)): gerahmt(r, "s", a, 1.98, b, h, "gemaelde", VIERTEL[v], GOLD, True)
    gerahmt(r, "w", 4.5, 2.1, 2.1, 1.5, "gemaelde", VIERTEL[1], GOLD, True)
    for z in (1.4, 7.7): pflanze(r, 0.75, z, 1.7, "#d9a58c"); pflanze(r, 16.3, z, 1.5, "#d9a58c", 1)
    loescher(r, 16.6, 6.95, 1) if False else None
    # Oberlicht: langes Glasdach
    for x in (2.6, 5.55, 8.5, 11.45, 14.4): deckenfeld(r, x, 4.5, 2.5, 2.6, 62, (0.94, 0.97, 1), "#f2f7ff")
    return r, 1024


ALLE = dict(saal=saal, couloir=couloir, atelier=atelier, surveillance=surveillance, nord=nord, transport=transport, quai=quai)
wahl = [a for a in sys.argv if a in ALLE] or list(ALLE)
datei = os.path.join(ZIEL, "raeume.json")
info = json.load(open(datei)) if os.path.exists(datei) else {}
HELL = dict(saal=0.66, couloir=0.62, atelier=0.60, surveillance=0.46, nord=0.62, transport=0.60, quai=0.55)
for n in wahl:
    r, px = ALLE[n]()
    sperren, licht = r.fertig(px, HELL[n])
    info[n] = dict(sperren=sperren, licht=licht)
json.dump(info, open(datei, "w"), indent=1)
