"""Zehn Figuren mit gemeinsamem Skelett: Gesicht, Frisur und Kleidung aus wenigen Bausteinen.
Aufruf: blender -b -P blender/figuren.py [-- bild]   schreibt godot/modelle/figuren.glb, mit "bild" auch bau/figuren.png
Blender: Blick nach -y, z oben. Eckfarbe: Wurzel der linearen Farbe, Alpha 1 Haut, 0.6 Stoff, 0.3 Haar, 0.1 glatt."""
import bpy, math, os, random, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pastell import hexfarbe
from mathutils import Euler, Vector

WURZEL = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HAUT, STOFF, HAAR, GLATT = 1.0, 0.6, 0.3, 0.1
KM = np.array([0, 0, 1.60])          # Kopfmitte
KR = np.array([0.108, 0.120, 0.142])  # Kopfhalbachsen
AUGE = np.array([0.041, -0.090, 1.617])


NATUR = {"#1a0f0c", "#120b0a", "#2a0a0a", "#efe9df"}  # Wimpern, Mund, Haut, Haar, Augen und Lippen behalten ihre Farbe, Kleidung geht ins Pastell


def lin(h, roh=False):
    if not isinstance(h, str): return np.array(h, float)
    if not roh and h not in NATUR: h = hexfarbe(h, 0.85)
    v = np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)])
    return np.where(v <= 0.04045, v / 12.92, ((v + 0.055) / 1.055) ** 2.4)
def mix(a, b, t): return lin(a, True) * (1 - t) + lin(b, True) * t
def glatt(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def g2(x, z, x0, z0, sx, sz): return np.exp(-((x - x0) / sx) ** 2 - ((z - z0) / sz) ** 2)


K = {"huefte": ((0, 0, .92), (0, 0, 1.08), None), "brust": ((0, 0, 1.08), (0, 0, 1.40), "huefte"), "kopf": ((0, 0, 1.43), (0, 0, 1.72), "brust"),
     "kiefer": ((0, -.02, 1.545), (0, -.10, 1.545), "kopf"), "lid": ((0, AUGE[1], AUGE[2]), (0, AUGE[1] - .05, AUGE[2]), "kopf"), "brauen": ((0, -.10, 1.655), (0, -.14, 1.655), "kopf")}
for s, v in (("l", 1), ("r", -1)):
    K["auge_" + s] = ((AUGE[0] * v, AUGE[1], AUGE[2]), (AUGE[0] * v, AUGE[1] - .05, AUGE[2]), "kopf")
    K["oberarm_" + s] = ((.180 * v, 0, 1.365), (.235 * v, 0, 1.10), "brust")
    K["unterarm_" + s] = ((.235 * v, 0, 1.10), (.262 * v, -.02, .86), "oberarm_" + s)
    K["hand_" + s] = ((.262 * v, -.02, .86), (.270 * v, -.03, .76), "unterarm_" + s)
    K["oberbein_" + s] = ((.088 * v, 0, .92), (.092 * v, -.005, .50), "huefte")
    K["unterbein_" + s] = ((.092 * v, -.005, .50), (.092 * v, 0, .08), "oberbein_" + s)


class Netz:
    def __init__(s): s.v, s.f, s.c, s.w, s.uv = [], [], [], [], []

    def gitter(s, P, farbe, w, art=STOFF, rund=True, mitte=None, innen=False, uv=(6, 6)):
        """P: Reihen x Spalten x 3. farbe: Farbe oder f(P)->Reihen x Spalten x 3. w: Knochen, dict oder f(p)->dict"""
        P = np.asarray(P, float); m, n = P.shape[:2]; o = len(s.v)
        C = farbe(P) if callable(farbe) else np.broadcast_to(lin(farbe), P.shape)
        lang = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P.mean(1), axis=0), axis=1))])
        for i in range(m):
            for j in range(n):
                s.v.append(tuple(P[i, j])); s.c.append((*np.sqrt(np.clip(C[i, j], 0, 1)), art))
                s.w.append(w(P[i, j]) if callable(w) else w if isinstance(w, dict) else {w: 1.0})
                s.uv.append((abs(2 * j / n - 1) * uv[0] * 0.5 if rund else j / max(1, n - 1) * uv[0], lang[i] * uv[1]))
        F, summe = [], 0.0
        for i in range(m - 1):
            for j in range(n if rund else n - 1):
                k = (j + 1) % n; q = (i * n + j, i * n + k, (i + 1) * n + k, (i + 1) * n + j)
                a, b, c, d = (P[x // n, x % n] for x in q); N = np.cross(c - a, d - b)
                ref = mitte if mitte is not None else (P[i].mean(0) + P[i + 1].mean(0)) / 2
                summe += float(np.dot(N, (a + b + c + d) / 4 - ref)); F.append(q)
        if (summe < 0) != innen: F = [q[::-1] for q in F]
        s.f += [tuple(o + x for x in q) for q in F]

    def kugel(s, p, r, farbe, w, art=STOFF, n=14, m=9, dreh=(0, 0, 0), form=None):
        th = np.linspace(0.001, math.pi - 0.001, m)[:, None]; ph = np.linspace(0, 2 * math.pi, n, endpoint=False)[None]
        D = np.stack([np.sin(th) * np.cos(ph), np.sin(th) * np.sin(ph), np.cos(th) * np.ones_like(ph)], -1)
        if form: D = form(D)
        R = np.array(Euler([math.radians(x) for x in dreh]).to_matrix())
        P = (D * (np.array(r) if isinstance(r, tuple) else r)) @ R.T + np.array(p)
        s.gitter(P, farbe, w, art, mitte=np.array(p, float))

    def rohr(s, punkte, r, farbe, w, art=STOFF, n=8, flach=1.0, quer=(0, 1, 0), zu=True):
        """Schlauch entlang von Punkten, r: Zahl oder je Punkt; flach staucht quer zur Richtung"""
        p = [np.array(q, float) for q in punkte]; r = [r] * len(p) if np.isscalar(r) else list(r)
        if zu:
            p = [p[0]] + p + [p[-1]]; r = [r[0] * .05] + r + [r[-1] * .05]
        P = []
        for i, q in enumerate(p):
            d = p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)]
            if np.linalg.norm(d) < 1e-9: d = p[-1] - p[0]
            d /= np.linalg.norm(d) + 1e-9; a = np.cross(d, quer); a /= np.linalg.norm(a) + 1e-9; b = np.cross(d, a)
            P.append([q + r[i] * (math.cos(t) * a + flach * math.sin(t) * b) for t in np.linspace(0, 2 * math.pi, n, endpoint=False)])
        s.gitter(P, farbe, w, art)

    def huelle(s, ringe, farbe, w, art=STOFF, n=28, von=0.0, bis=360.0, dick=0.0, e=2.3, uv=(8, 8)):
        """Kleidung aus liegenden Ringen (z, rx, ry[, y]). Winkel ab vorn (-y) gegen den Uhrzeigersinn; offen mit Dicke"""
        rund = bis - von >= 359.9
        W = np.radians(np.linspace(von, bis, n, endpoint=not rund))
        def ring(q, d):
            z, rx, ry = q[:3]; y0 = q[3] if len(q) > 3 else 0
            sx, cy = np.sin(W), -np.cos(W); k = (np.abs(sx) ** e + np.abs(cy) ** e) ** (-1 / e)
            return np.stack([(rx - d) * sx * k, (ry - d) * cy * k + y0, np.full_like(W, z)], -1)
        A = np.array([ring(q, 0) for q in ringe]); achse = np.array([0, 0, np.mean([q[0] for q in ringe])])
        s.gitter(A, farbe, w, art, rund, uv=uv, mitte=achse if rund is False else None)
        if dick:
            I = np.array([ring(q, dick) for q in ringe]); dunkel = (lambda P: (farbe(P) if callable(farbe) else np.broadcast_to(lin(farbe), P.shape)) * .55)
            s.gitter(I, dunkel, w, art, rund, uv=uv, mitte=achse, innen=True)
            for a, b in ((A[0], I[0]), (A[-1], I[-1])): s.gitter([a, b], farbe, w, art, rund, mitte=achse + (0, 0, (A[0, 0, 2] + A[-1, 0, 2] - 2 * a[0, 2]) * 5 + achse[2] * 0))
            if not rund:
                for j in (0, -1): s.gitter(np.stack([A[:, j], I[:, j]], 1), farbe, w, art, False, mitte=A[:, j].mean(0) + (A[:, 3 if j == 0 else -4] - A[:, j]).mean(0))


# ------------------------------------------------------------------ Gewichte
def w_rumpf(p):
    t = float(glatt(.98, 1.16, p[2])); a = float(glatt(.155, .215, abs(p[0])) * glatt(1.22, 1.32, p[2])) * .6; k = float(glatt(1.41, 1.47, p[2])) * .6
    b = {"huefte": 1 - t, "brust": t * (1 - a) * (1 - k), "kopf": t * k * (1 - a)}
    b["oberarm_" + ("l" if p[0] > 0 else "r")] = t * a; return b
def w_schoss(p):
    t = float(glatt(.98, 1.16, p[2])); b = float(glatt(.92, .62, p[2])) * .55; r = float(glatt(-.05, .05, p[0]))
    return {"brust": t, "huefte": (1 - t) * (1 - b), "oberbein_l": (1 - t) * b * r, "oberbein_r": (1 - t) * b * (1 - r)}
def w_arm(s): return lambda p: {"oberarm_" + s: float(glatt(1.045, 1.155, p[2])), "unterarm_" + s: 1 - float(glatt(1.045, 1.155, p[2]))}
def w_bein(s):
    def f(p):
        h = float(glatt(.84, .96, p[2])); u = float(glatt(.56, .44, p[2])); return {"huefte": h, "oberbein_" + s: (1 - h) * (1 - u), "unterbein_" + s: (1 - h) * u}
    return f


# ------------------------------------------------------------------ Kopf
def kopfform(D, F):
    """Richtungen -> Punkte. F: kiefer (schmal), kinn, backen, nase, alter"""
    x, y, z = D[..., 0], D[..., 1], D[..., 2]
    P = D * KR
    unten = np.clip(-z, 0, 1); vorn = glatt(.1, .75, -y)
    P[..., 0] *= 1 - F["kiefer"] * unten ** 1.35 + .03 * np.exp(-((z + .05) / .3) ** 2)
    P[..., 1] *= 1 - .10 * unten * (1 - vorn)
    X, Z = P[..., 0], P[..., 2]; b = np.zeros_like(x)
    for v in (1, -1):
        b += -.0125 * g2(X, Z, .041 * v, .019, .026, .017)                      # Augenhoehle
        b += .0065 * g2(X, Z, .036 * v, .050, .030, .011) * F["braue"]           # Brauenbogen
        b += .0085 * g2(X, Z, .052 * v, -.030, .024, .022) * F["backen"]         # Wange
        b += .0065 * g2(X, Z, .0105 * v, -.026, .0065, .0065) * F["nase"]        # Nasenfluegel
        b += -.0022 * g2(X, Z, .034 * v, -.050, .008, .018) * F["alter"]         # Lachfalte
    b += F["nase"] * (.0215 * g2(X, Z, 0, -.021, .0105, .0115) + .0145 * g2(X, Z, 0, -.004, .0080, .0170) + .0060 * g2(X, Z, 0, .016, .0080, .0170))
    b += .0045 * g2(X, Z, 0, -.058, .026, .013) - .0045 * g2(X, Z, 0, -.081, .024, .007) + .0150 * g2(X, Z, 0, -.103, .024, .017) * F["kinn"]
    P[..., 1] -= b * vorn
    return P + KM


def kopf(m, f):
    F = dict(kiefer=.30, kinn=1, backen=1, nase=1, alter=0, braue=.6); F.update(f.get("form", {}))
    th = np.pi * np.linspace(0, 1, 34) ** 1.35 * .78; ph = np.linspace(0, 2 * math.pi, 52, endpoint=False)
    T, H = np.meshgrid(th, ph, indexing="ij")
    P = kopfform(np.stack([np.sin(T) * np.cos(H), -np.cos(T), np.sin(T) * np.sin(H)], -1), F)
    haut = lin(f["haut"]); rose = mix(f["haut"], "#c23f35", .55); tief = haut * np.array([.62, .50, .46])
    def farbe(Q):
        X, Y, Z = Q[..., 0], Q[..., 1], Q[..., 2] - KM[2]; vorn = glatt(.0, -.06, Y)[..., None]; C = np.broadcast_to(haut, Q.shape).copy()
        def auf(ziel, a):
            nonlocal C; a = np.clip(a, 0, 1)[..., None] * vorn; C = C * (1 - a) + ziel * a
        for v in (1, -1): auf(rose, .42 * g2(X, Z, .054 * v, -.032, .024, .019)); auf(tief, .50 * g2(X, Z, .041 * v, .020, .030, .021)); auf(tief, .8 * g2(X, Z, .0065 * v, -.0325, .0045, .003))
        auf(rose, .30 * g2(X, Z, 0, -.022, .013, .011)); auf(tief, .35 * g2(X, Z, 0, -.083, .022, .006))
        if f.get("bart"):
            a, F2 = f["bart"]; g = glatt(-.040, -.058, Z) * (1 - g2(X, Z, 0, -.062, .030, .010) * .9); g = np.maximum(g, glatt(.080, .092, np.abs(X)) * glatt(.02, -.03, Z)); auf(lin(F2), a * g)
        C *= (1 - .30 * glatt(-.105, -.150, Z))[..., None]
        return C
    def w(p):
        k = float(glatt(-.052, -.066, p[2] - KM[2]) * glatt(-.02, -.07, p[1])); return {"kopf": 1 - k, "kiefer": k}
    m.gitter(P, farbe, w, HAUT, mitte=KM)
    front = P[(P[..., 1] < -.03)]
    def flaeche(x, z):
        d = (front[:, 0] - x) ** 2 + (front[:, 2] - z) ** 2; i = np.argsort(d)[:4]; g = 1 / (d[i] + 1e-7); return float((front[i, 1] * g).sum() / g.sum())
    # Hals und Ohren
    dicke = f.get("hals", .050)
    m.gitter([[(r * math.cos(a), .012 + .010 * (1.5 - z) + r * .95 * math.sin(a), z) for a in np.linspace(0, 2 * math.pi, 18, endpoint=False)] for z, r in ((1.36, dicke * 1.45), (1.41, dicke * 1.12), (1.45, dicke), (1.50, dicke), (1.555, dicke * 1.10))], lambda Q: np.broadcast_to(haut * .80, Q.shape), lambda p: {"brust": 1 - float(glatt(1.40, 1.49, p[2])), "kopf": float(glatt(1.40, 1.49, p[2]))}, HAUT)
    for v in (1, -1):
        m.kugel((.107 * v, .008, 1.598), (.010, .020, .030), lambda Q: mix(f["haut"], "#b8443a", .12) * (1 - .35 * g2(Q[..., 1], Q[..., 2], -.002, 1.600, .010, .016))[..., None], "kopf", HAUT, 14, 9, (8, 0, -14 * v))
        if f.get("ohrring"): m.kugel((.116 * v, .002, 1.560), .0065, f["ohrring"], "kopf", GLATT, 8, 6)
    # Augen: Kugel mit Pol nach vorn, Iris und Pupille als Farbringe
    iris = lin(f.get("iris", "#4a2c18"))
    for s, v in (("l", 1), ("r", -1)):
        p = AUGE * (v, 1, 1); q = np.array([0, .10, .20, .24, .42, .50, .56, .95, 1.5]); n = 18
        R = np.array([[p + .0232 * np.array([math.sin(t) * math.cos(a), -math.cos(t), math.sin(t) * math.sin(a)]) for a in np.linspace(0, 2 * math.pi, n, endpoint=False)] for t in q])
        ring = np.array([[.004] * 3] * 3 + [iris * .55, iris * 1.5, iris * .45, [.80, .78, .74], [.80, .78, .74], [.55, .50, .47]])
        m.gitter(R, lambda Q: np.repeat(ring[:, None], n, 1), "auge_" + s, GLATT, mitte=p)
        m.kugel(p + np.array([.0062, -.0222, .0072]), .0029, (1, 1, 1), "auge_" + s, GLATT, 7, 5)
        # Lider: Schale um die Augachse x; das obere dreht sich beim Blinzeln nach unten
        for name, a0, a1, offen in (("lid", f.get("lid", 33), 175, True), ("kopf", -34, -150, False)):
            A = np.radians(np.linspace(a0, a1, 7)); B = np.linspace(.12, math.pi - .12, 13)
            S = np.array([[p + .0252 * np.array([-math.cos(b), -math.sin(b) * math.cos(a), math.sin(b) * math.sin(a)]) for b in B] for a in A])
            rand = np.linspace(0, 1, 7)[:, None, None]
            unten = mix(f["haut"], "#5a2418", .22); kante = lin("#1a0f0c") if offen else unten * .7
            m.gitter(S, lambda Q: np.where(rand < .01, kante, np.broadcast_to(unten, Q.shape)), name, HAUT, False, mitte=p)
            if offen and f.get("frau"): m.rohr([S[0][j] * (1, 1, 1) + (0, -.0014 - .0010 * abs(j - 6) / 6, .0004) for j in range(1, 12)], [.0006] + [.0016] * 9 + [.0006], "#120b0a", "lid", GLATT, 5)
        # Braue
        X = np.linspace(.014, .072, 7); hoch = .0555 + f.get("brauenhoehe", 0)
        m.rohr([(x * v, flaeche(x * v, KM[2] + hoch) - .0015, KM[2] + hoch + .0075 * math.sin(math.pi * min(1, i / 6 * .95 + .02)) - .004 * (i / 6) ** 2 - f.get("streng", 0) * (1 - i / 6)) for i, x in enumerate(X)], [q * f.get("braue", 1) for q in (.0030, .0044, .0046, .0042, .0036, .0026, .0012)], f.get("brauenfarbe", f["haar"]), "brauen", HAAR, 7, .6)
    # Mund: Oberlippe fest, Unterlippe am Kiefer, dazwischen Dunkel und Zaehne
    b, zm = f.get("mund", .025), KM[2] - .0585; lippe = mix(f["haut"], f.get("lippe", "#9c3030"), .62 if f.get("frau") else .28)
    X = np.linspace(-b, b, 11); t = X / b; laecheln = f.get("laecheln", .0035) * t ** 2; y = np.array([flaeche(x, zm) for x in X])
    dunkel = np.array([[(x * .96, y[i] - .0010, zm + laecheln[i] + d) for i, x in enumerate(X)] for d in (.0010, -.0010)])
    for z0, wer in ((dunkel[0], 0), (dunkel[1], 1)): pass
    o = len(m.v); m.gitter(dunkel, "#2a0a0a", "kopf", GLATT, False, mitte=np.array([0, 0, zm]))
    for i in range(11): m.w[o + 11 + i] = {"kopf": float(t[i] ** 4), "kiefer": 1 - float(t[i] ** 4)}
    m.gitter([[(x * .7, y[i] - .0016, zm + laecheln[i] + d) for i, x in enumerate(X)] for d in (.0008, -.0046)], "#efe9df", "kopf", GLATT, False, mitte=np.array([0, 0, zm]))
    voll = f.get("lippen", 1)
    m.rohr([(x, y[i] - .0014 * (1 - t[i] ** 4), zm + laecheln[i] + .0026 * (1 - t[i] ** 2) * voll - .0010 * math.exp(-(t[i] / .16) ** 2)) for i, x in enumerate(X)], [.0012 + .0028 * voll * (1 - q * q) ** .6 for q in t], lippe, "kopf", GLATT, 8)
    o = len(m.v)
    m.rohr([(x * .97, y[i] - .0016 * (1 - t[i] ** 4), zm + laecheln[i] - .0038 * (1 - t[i] ** 2) * voll) for i, x in enumerate(X)], [.0012 + .0035 * voll * (1 - q * q) ** .6 for q in t], lippe * 1.12, "kopf", GLATT, 8)
    for i in range(o, len(m.v)): q = min(1, abs(m.v[i][0]) / b) ** 4; m.w[i] = {"kopf": q, "kiefer": 1 - q}
    if f.get("schnurrbart"):
        for v in (1, -1): m.rohr([(v * x, flaeche(v * x, KM[2] + z) - .006 + a, KM[2] + z) for x, z, a in ((.001, -.040, 0), (.010, -.042, -.001), (.021, -.046, 0), (.031, -.054, .002))], [.0055, .0080, .0070, .0022], f["schnurrbart"], "kopf", HAAR, 9)
    if f.get("brille"):
        for v in (1, -1):
            p = np.array([.043 * v, -.1245, 1.614]); m.rohr([p + (.0275 * math.cos(a), abs(.0275 * math.cos(a) + .043 - .043) * .0 + .10 * (.043 + v * .0275 * math.cos(a)) ** 1 * .5 - .002, .0235 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 21)], .0021, f["brille"], "kopf", GLATT, 6, zu=False)
            m.rohr([(.070 * v, -.121, 1.619), (.104 * v, -.075, 1.618), (.112 * v, .000, 1.615)], .0020, f["brille"], "kopf", GLATT, 5)
        m.rohr([(-.017, -.1265, 1.618), (0, -.130, 1.621), (.017, -.1265, 1.618)], .0020, f["brille"], "kopf", GLATT, 5)
    return F


# ------------------------------------------------------------------ Haare
def haare(m, f, F):
    H = f["frisur"]; hell = lin(f["haar"]); r = random.Random(7)
    def strich(Q):
        a = np.arctan2(Q[..., 0], Q[..., 1]); return hell * (1 + .28 * np.sin(a * 23 + 2 * np.sin(a * 7)) + .10 * np.sin(a * 51))[..., None]
    # Haaransatz: Tiefe (Polwinkel in Grad) nach Richtung; 0 = vorn, 180 = hinten
    ansatz = {"lang": (54, 84, 108, 122), "kurz": (52, 76, 88, 116), "muetze": (64, 80, 90, 116)}[H.get("ansatz", "lang")]
    dick, unten = H.get("dick", .012), H.get("unten", 0)
    n, reihen = 48, 13; A = np.linspace(0, 2 * math.pi, n, endpoint=False); P = []
    for i in range(reihen + 1):
        t = min(1, i / (reihen - 1)); zeile = []
        for a in A:
            g = abs((math.degrees(a) + 180) % 360 - 180)
            tief = np.interp(g, (0, 26, 52, 74, 96, 180), (ansatz[0], ansatz[0] + 2, ansatz[0] + 9, ansatz[1], ansatz[2], ansatz[3]))
            if H.get("scheitel"): tief -= 7 * math.exp(-(((math.degrees(a) + 180) % 360 - 180 - H["scheitel"]) / 16) ** 2)
            th = math.radians(tief) * t; d = np.array([math.sin(th) * math.sin(a), -math.sin(th) * math.cos(a), math.cos(th)])
            p = kopfform(d[None], F)[0]; q = dick * (.55 + .45 * math.sin(math.pi * min(1, t * .85 + .1))) * (1 + H.get("welle", .10) * math.sin(a * 11 + 5 * t) + .08 * math.sin(a * 23))
            if i == reihen: q = -.004
            p = p + (p - KM) / np.linalg.norm(p - KM) * q
            if H.get("hoch"): p[2] += H["hoch"] * math.exp(-(th / .75) ** 2)
            zeile.append(p)
        P.append(zeile)
    m.gitter(P, strich, "kopf", HAAR, mitte=KM)
    if unten:  # Bob: Vorhang von Schlaefe zu Schlaefe
        W = np.radians(np.linspace(60, 300, 36)); S = []
        for i, t in enumerate(np.linspace(0, 1, 9)):
            e = lambda a: 1 - .075 * math.exp(-((min(a - W[0], W[-1] - a)) / .16) ** 2)
            S.append([(math.sin(a) * e(a) * (.086 + .040 * math.sin(math.pi / 2 * min(1, t / .42)) - .008 * t ** 3 + .0015 * math.sin(a * 19)), -math.cos(a) * e(a) * (.096 + .040 * math.sin(math.pi / 2 * min(1, t / .42)) - .012 * t ** 3) + .010, 1.690 - t * (unten + .025) - .016 * (1 - abs(math.cos(a))) * t) for a in W])
        S = np.array(S); m.gitter(S, strich, lambda p: {"kopf": 1.0}, HAAR, False, mitte=KM); I = S.copy(); I[..., :2] *= .88; m.gitter(I, lambda Q: strich(Q) * .5, "kopf", HAAR, False, mitte=KM, innen=True)
        m.gitter([S[-1], I[-1]], strich, "kopf", HAAR, False, mitte=np.array([0, 0, 2.0]))
        for j in (0, -1): m.gitter(np.stack([S[:, j], I[:, j]], 1), strich, "kopf", HAAR, False, mitte=np.array([0, .1, 1.6]))
    if H.get("dutt"):
        x, y, z, q = H["dutt"]
        def dreh(D):
            a = np.arctan2(D[..., 2], D[..., 0]); return D * (1 + .06 * np.sin(a * 5 + D[..., 1] * 6))[..., None]
        m.kugel((x, y, z), (q, q * .86, q * .92), lambda Q: hell * (1 + .3 * np.sin(np.arctan2(Q[..., 2] - z, Q[..., 0]) * 5 + (Q[..., 1] - y) / q * 6))[..., None], "kopf", HAAR, 22, 14, form=dreh)
        m.rohr([(x + q * .62 * math.cos(a), y - q * .55 * (1 if z < 1.7 else .45), z - (0 if z < 1.7 else q * .55) + q * .62 * math.sin(a) * (1 if z < 1.7 else .4)) for a in np.linspace(0, 2 * math.pi, 15)], q * .15, H.get("band", f["haar"]), "kopf", STOFF, 7, zu=False)
    if H.get("zopf"):
        m.rohr([(0, .105, 1.690), (0, .150, 1.700), (.006, .182, 1.655), (.012, .180, 1.580), (.010, .165, 1.500), (.004, .165, 1.440)], [.022, .030, .036, .034, .026, .008], strich, lambda p: {"kopf": .55 + .45 * float(glatt(1.50, 1.66, p[2])), "brust": .45 * (1 - float(glatt(1.50, 1.66, p[2])))}, HAAR, 14)
        m.rohr([(.0 + .024 * math.cos(a), .118, 1.692 + .024 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 13)], .0075, H["zopf"], "kopf", STOFF, 7, zu=False)
    if H.get("pony"):  # Straehnen ueber der Stirn: (Startwinkel, Endwinkel, Tiefe)
        for a0, a1, t1, q in H["pony"]:
            Q = []
            for t in np.linspace(0, 1, 6):
                a, th = math.radians(a0 + (a1 - a0) * t), math.radians(28 + (t1 - 28) * t); p = kopfform(np.array([[math.sin(th) * math.sin(a), -math.sin(th) * math.cos(a), math.cos(th)]]), F)[0]; Q.append(p + (p - KM) / np.linalg.norm(p - KM) * (.010 + .008 * math.sin(math.pi * t)))
            m.rohr(Q, [q * k for k in (.6, 1, 1.05, .95, .65, .15)], lambda Z: np.broadcast_to(hell * 1.08, Z.shape), "kopf", HAAR, 8, .5, (0, 1, .3))
    if H.get("locken"):
        zahl, q = H["locken"]
        for i in range(zahl):  # gleichmaessig auf der Kopfhaube verteilt
            z = 1 - 1.18 * (i + .5) / zahl; a = i * 2.39996; g = abs((math.degrees(a) + 180) % 360 - 180); th = math.acos(z)
            if math.degrees(th) > np.interp(g, (0, 26, 52, 74, 96, 180), (ansatz[0], ansatz[0] + 2, ansatz[0] + 9, ansatz[1], ansatz[2], ansatz[3])) - 2: continue
            p = kopfform(np.array([[math.sin(th) * math.sin(a), -math.sin(th) * math.cos(a), z]]), F)[0]; p += (p - KM) / np.linalg.norm(p - KM) * dick * .8
            m.kugel(p, q * r.uniform(.8, 1.2), hell * r.uniform(.8, 1.25), "kopf", HAAR, 7, 5)
    if H.get("strubbel"):
        for i in range(H["strubbel"]):
            z = 1 - .62 * (i + .5) / H["strubbel"]; a = i * 2.39996; th = math.acos(z); d = np.array([math.sin(th) * math.sin(a), -math.sin(th) * math.cos(a), z]); p = kopfform(d[None], F)[0] + d * .006
            zug = np.array([.030 * math.sin(a + .9), -.030 * math.cos(a + .9) - .012, .012 + .014 * r.random()]); m.rohr([p, p + zug * .5 + d * .010, p + zug * 1.15 + d * .008], [.014, .012, .002], hell * r.uniform(.8, 1.25), "kopf", HAAR, 6)


# ------------------------------------------------------------------ Koerper und Kleidung
def kante(ringe, zz):
    """Zusaetzliche Ringpaare, damit Farben an den Hoehen zz scharf wechseln"""
    R = np.array([(q[0], q[1], q[2], q[3] if len(q) > 3 else 0) for q in ringe]); z = sorted(set(R[:, 0]) | {a + d for a in zz for d in (-.0004, .0004)})
    return [(a, *(np.interp(a, R[:, 0], R[:, i]) for i in (1, 2, 3))) for a in z]


def koerper(m, f):
    sch, br, ta, hu, bauch = f["masse"]  # Schulter, Brust, Taille, Huefte (halbe Breiten), Bauch nach vorn
    ob, hose, arm = f["oben"], f["hose"], f.get("aermel", f["oben"]); tz = .69
    ringe = [(.845, hu * .97, hu * tz), (.90, hu, hu * .70), (.97, hu * .97, hu * .69 + bauch * .4, -bauch * .3), (1.05, ta * 1.02, ta * .72 + bauch, -bauch * .7), (1.10, ta, ta * .72 + bauch * .8, -bauch * .6), (1.18, (ta + br) / 2, br * .66 + bauch * .3, -bauch * .2 - .002),
             (1.25, br, br * .70 + (.010 if f.get("frau") else 0), -.006 if f.get("frau") else 0), (1.31, br * 1.03, br * .66), (1.355, sch * .97, br * .57), (1.39, sch * .80, br * .47, .004), (1.415, sch * .56, br * .40, .007), (1.437, .066, .062, .010), (1.450, .057, .056, .012)]
    streifen, F2 = f.get("muster", (9, ob)); kanten = [.945] + [i * streifen for i in range(100) if .95 < i * streifen < 1.40]
    obf = lambda Q: np.where((Q[..., 2] < .945)[..., None], lin(f.get("unten", hose)), np.where((np.floor(Q[..., 2] / streifen) % 2 == 0)[..., None], lin(ob), lin(F2)))
    m.huelle(kante(ringe, kanten), obf, w_rumpf, n=30)
    def dazu(d, a, b): return [(q[0], q[1] + d, q[2] + d, q[3] if len(q) > 3 else 0) for q in ringe[a:b]]
    # Beine
    bw = f.get("beinweite", 1)
    for s, v in (("l", 1), ("r", -1)):
        R = []
        for z, r, x, y in ((.93, .082, .070, .004), (.86, .086, .084, .002), (.74, .079, .089, 0), (.62, .069, .091, -.002), (.52, .062, .092, -.006), (.46, .060, .092, -.004), (.36, .059, .092, .004), (.22, .054, .092, .004), (.10, .053, .092, .002), (.075, .055, .092, .002)):
            q = r * (1 + (bw - 1) * float(glatt(.75, .2, z)) + .2 * (bw - 1)); R.append([(x * v + q * math.cos(a), y + q * 1.04 * math.sin(a), z + (.004 * math.sin(3 * a) if z < .2 else 0)) for a in np.linspace(0, 2 * math.pi, 16, endpoint=False)])
        m.gitter(R, hose, w_bein(s))
        # Schuh mit Sohle und Kappe
        if f.get("absatz"): m.huelle_schuh = None
        def schuh(D): D = D.copy(); D[..., 2] = np.where(D[..., 2] < -.35, -.35, D[..., 2]); D[..., 0] *= 1 - .18 * np.clip(-D[..., 1], -1, 1) * (-1 if False else 1) * .4; return D
        m.kugel((.094 * v, -.040, .040), (.046, .118, .056), f["schuh"], "unterbein_" + s, GLATT, 18, 11, form=schuh); m.kugel((.094 * v, -.040, .016), (.049, .122, .018), f.get("sohle", "#15110f"), "unterbein_" + s, GLATT, 18, 7); m.kugel((.092 * v, .020, .080), (.050, .056, .040), f["schuh"], "unterbein_" + s, GLATT, 14, 8)
        if f.get("schnuerung"):
            for i in range(3): m.rohr([(.094 * v - .022, -.052 - .024 * i, .088 - .010 * i), (.094 * v, -.056 - .024 * i, .096 - .011 * i), (.094 * v + .022, -.052 - .024 * i, .088 - .010 * i)], .0032, f["schnuerung"], "unterbein_" + s, GLATT, 5)
        # Arm: Schulter, Ellbogen, Aermelende; danach Hand
        dk = f.get("armdicke", 1); a, b, c = (np.array(K["oberarm_" + s][0]), np.array(K["oberarm_" + s][1]), np.array(K["unterarm_" + s][1])); a = a * (sch / .185, 1, 1); kurz = f.get("kurzarm")
        bahn = [(a + (-.034 * v, 0, .031), .006), (a + (-.029 * v, 0, .028), .024), (a + (-.019 * v, 0, .017), .041), (a + (-.008 * v, 0, -.002), .052), (a + (.003 * v, 0, -.030), .057), (a * .66 + b * .34, .054), (a * .38 + b * .62, .049), (b + (0, 0, .03), .046), (b + (0, .004, 0), .046), (b + (0, 0, -.03), .045), (b * .5 + c * .5, .042), (c + (0, 0, .035), .038), (c + (0, 0, .012), .040), (c + (0, 0, .010), .030)]
        def ringarm(liste, extra=0): return [[p + np.array([(r * dk + extra) * math.cos(t), (r * dk + extra) * 1.02 * math.sin(t), (r * dk) * .22 * v * math.cos(t)]) for t in np.linspace(0, 2 * math.pi, 16, endpoint=False)] for p, r in liste]
        def wa(p, f0=w_arm(s)):
            q = f0(p); g = float(glatt(.185, .125, abs(p[0]))) * .75; q = {k: x * (1 - g) for k, x in q.items()}; q["brust"] = g; return q
        if kurz: m.gitter(ringarm(bahn[:7]), arm, wa); m.gitter(ringarm(bahn[6:12], -.008), f["haut"], w_arm(s), HAUT); m.gitter(ringarm([bahn[6], (bahn[6][0], .038)]), arm, wa)
        else:
            m.gitter(ringarm(bahn), arm, wa)
            if f.get("bund"): m.gitter(ringarm([(c + (0, 0, .034), .0385), (c + (0, 0, .030), .0410), (c + (0, 0, .012), .0412), (c + (0, 0, .008), .032)], .0015), f["bund"], w_arm(s))
        hand(m, f, s, v, c)
    # Guertel
    if f.get("guertel"):
        m.huelle([(.930, hu + .004, hu * .70 + .004 + bauch * .2, -bauch * .15), (.931, hu + .009, hu * .70 + .009 + bauch * .2, -bauch * .15), (.964, hu + .008, hu * .70 + .008 + bauch * .3, -bauch * .2), (.965, hu + .002, hu * .70 + .002 + bauch * .3, -bauch * .2)], f["guertel"], "huefte", GLATT, 28)
        vorn = -(hu * .70 + .012 + bauch * .5); m.rohr([(-.014, vorn, .948), (.014, vorn, .948)], .014, "#c9a24a", "huefte", GLATT, 4, .35, (0, 1, 0))
    return ringe, dazu


def hand(m, f, s, v, c):
    wh = lambda p: {"hand_" + s: float(glatt(.885, .850, p[2])), "unterarm_" + s: 1 - float(glatt(.885, .850, p[2]))}
    h = mix(f["haut"], "#c25a48", .08); q = .92 if f.get("frau") else 1.06; o = np.array(c)
    m.gitter([[o + np.array([rx * q * math.cos(t), y + ry * q * math.sin(t), z]) for t in np.linspace(0, 2 * math.pi, 12, endpoint=False)] for z, rx, ry, y in ((.040, .021, .023, 0), (.012, .019, .022, 0), (-.012, .019, .029, -.004), (-.040, .017, .036, -.006), (-.066, .013, .034, -.007), (-.074, .006, .026, -.007))], h, wh, HAUT)
    for i, (y, l) in enumerate(((-.034, .052), (-.016, .060), (.002, .056), (.018, .044))):
        a = o + np.array([0, y * q, -.062]); m.rohr([a, a + np.array([-.004 * v, 0, -l * .45]), a + np.array([-.013 * v, .001, -l * .78]), a + np.array([-.022 * v, .002, -l])], [.0088 * q, .0084 * q, .0078 * q, .0056 * q], h, "hand_" + s, HAUT, 7)
    a = o + np.array([-.004 * v, -.030 * q, -.022]); m.rohr([a, a + np.array([-.010 * v, -.016, -.020]), a + np.array([-.016 * v, -.020, -.044]), a + np.array([-.018 * v, -.018, -.056])], [.0115 * q, .0100 * q, .0088 * q, .0055 * q], h, "hand_" + s, HAUT, 7)
    if f.get("uhr") and s == "l": m.gitter([[o + np.array([(r) * math.cos(t), r * 1.08 * math.sin(t), z]) for t in np.linspace(0, 2 * math.pi, 14, endpoint=False)] for z, r in ((.012, .022), (.010, .026), (-.004, .026), (-.006, .021))], f["uhr"], "unterarm_" + s, GLATT)


def vorn(ringe, z, x=0.0, e=2.3):
    """Tiefe der Kleidung vorn bei (x, z)"""
    R = np.array([(q[0], q[1], q[2], q[3] if len(q) > 3 else 0) for q in ringe]); rx, ry, y0 = (np.interp(z, R[:, 0], R[:, i]) for i in (1, 2, 3))
    return y0 - ry * max(0, 1 - min(1, abs(x) / rx) ** e) ** (1 / e)


def kragen(m, ringe, F, spitz=.055, auf=.030, d=.006, w=w_rumpf):
    """Hemdkragen mit zwei Spitzen"""
    for v in (1, -1):
        Q = []
        for t in np.linspace(0, 1, 9):
            a = math.radians(8 + 172 * t); r = .066 + .004 * t; o = np.array([v * math.sin(a) * r, -math.cos(a) * r * .98 + .012, 1.452 + .012 * t])
            u = np.array([v * math.sin(a) * (r + .018) + v * .010 * (1 - t), -math.cos(a) * (r + .022) + .012 - .004 * (1 - t), 1.452 - spitz * (1 - t) ** 2 * .75 - .020])
            Q.append([o + (0, 0, .004), (o + u) / 2 + np.array([v * math.sin(a), -math.cos(a), 0]) * .008, u, u * (.97, .97, 1)])
        m.gitter(np.array(Q), F, w, STOFF, False, mitte=np.array([0, .012, 1.40]))


def revers(m, ringe, d, F, unten, oben=1.425, breit=.062, w=w_rumpf, spalt=.030):
    """Umgeschlagene Mantelkanten"""
    for v in (1, -1):
        Q = []
        for t in np.linspace(0, 1, 9):
            z = unten + (oben - unten) * t; x0 = spalt + .018 * math.sin(math.pi * t) * 0 + (.045 - spalt) * t; x1 = x0 + breit * math.sin(math.pi * (.10 + .78 * t)) ** .8 + .004
            y = lambda x: vorn(ringe, z, x) - d
            Q.append([(v * x0, y(x0) + .002, z), (v * x0, y(x0) - .006, z), (v * (x0 + x1) / 2, y((x0 + x1) / 2) - .009, z), (v * x1, y(x1) - .005, z - .006), (v * x1, y(x1) + .002, z - .006)])
        m.gitter(np.array(Q), F, w, STOFF, False, mitte=np.array([0, .05, 1.2]))


def knoepfe(m, ringe, zz, F, d=.004, x=0.0, r=.0068, w=w_rumpf):
    for z in zz: m.kugel((x, vorn(ringe, z, x) - d, z), (r, r * .45, r), F, w((x, 0, z)), GLATT, 8, 6)


def mantel(m, ringe, F, saum=.50, spalt=30, weit=.055, d=.016, knopf="#1a1c22"):
    R = [(saum, ringe[1][1] + weit, ringe[1][2] + weit * .9), ((saum + .85) / 2, ringe[1][1] + weit * .62, ringe[1][2] + weit * .6), (.86, ringe[1][1] + .026, ringe[1][2] + .026)] + [(q[0], q[1] + d, q[2] + d, q[3] if len(q) > 3 else 0) for q in ringe[2:11]] + [(1.440, .079, .076, .010)]
    m.huelle(R, F, lambda p: w_rumpf(p) if p[2] > 1.0 else w_schoss(p), n=34, von=spalt * .5, bis=360 - spalt * .5, dick=.007)
    return R


def tasche(m, R, x, z, b, h, F, w=w_schoss, d=.004):
    Q = [[(x + b * (u - .5), vorn(R, z + h * (t - .5), x + b * (u - .5)) - d - .004 * (1 - abs(2 * u - 1) ** 6) * (1 - abs(2 * t - 1) ** 6), z + h * (t - .5)) for u in np.linspace(0, 1, 5)] for t in np.linspace(0, 1, 5)]
    m.gitter(np.array(Q), F, w, STOFF, False, mitte=np.array([x, .1, z])); m.rohr([q for q in Q[-1]], .0035, lin(F) * .8 if isinstance(F, str) else F, w, STOFF, 5)


def krawatte(m, R, F, z0=1.02):
    m.kugel((0, vorn(R, 1.415) - .022, 1.425), (.014, .010, .015), F, w_rumpf, STOFF, 10, 7)
    zz = np.linspace(1.418, z0, 9); m.gitter(np.array([[(x * b, vorn(R, min(z, 1.40), 0) - .010 - .004 * (1 - abs(x)), z - (.018 * (1 - abs(x)) if i == 8 else 0)) for x in (-1, -.5, 0, .5, 1)] for i, z in enumerate(zz) for b in [.010 + .014 * i / 8]]), F, w_rumpf, STOFF, False, mitte=np.array([0, .1, 1.2]))


def schal(m, F, F2=None, lang=.24):
    fa = (lambda Q: np.where((np.sin(np.arctan2(Q[..., 0], Q[..., 1]) * 9 + Q[..., 2] * 60) > .2)[..., None], lin(F), lin(F2))) if F2 else F
    for z, r, q in ((1.432, .086, .026), (1.462, .078, .023)): m.rohr([(r * math.sin(a), .010 - r * .98 * math.cos(a), z + .008 * math.cos(a) * -1 + .004 * math.sin(3 * a)) for a in np.linspace(-math.pi, math.pi, 23)], q, fa, "brust", STOFF, 10, zu=False)
    for x, l in ((.030, lang), (-.012, lang * .78)): m.rohr([(x, -.105, 1.425), (x * 1.3, -.140, 1.38), (x * 1.5, -.150, 1.40 - l * .55), (x * 1.6, -.148, 1.40 - l)], [.020, .026, .030, .031], fa, "brust", STOFF, 10, .42, (0, 1, 0))


def schirmmuetze(m, F, F2, abzeichen=None, art="uniform"):
    H = [(1.655, .117, .128), (1.690, .120, .132), (1.692, .122, .134)] + ([(1.700, .124, .136), (1.735, .146, .156), (1.752, .143, .152), (1.762, .100, .108), (1.764, .002, .002)] if art == "uniform" else [(1.720, .118, .130), (1.750, .100, .112), (1.768, .066, .076), (1.774, .002, .002)])
    m.huelle([(z, a, b, .008) for z, a, b in H], lambda Q: np.where((Q[..., 2] < 1.6915)[..., None], lin(F2), lin(F)), "kopf", STOFF, 30, e=2.0)
    S = []
    for t in np.linspace(0, 1, 6): S.append([(math.sin(a) * (.110 + .030 * t * math.cos(a) ** .5 * .6), -(math.cos(a) * (.118 + .066 * t)) + .008, 1.664 - .020 * t * t - .012 * t * abs(math.sin(a)) * 0 + .010 * abs(math.sin(a)) * t) for a in np.radians(np.linspace(-68, 68, 15))])
    S = np.array(S); m.gitter(S, F2, "kopf", GLATT, False, mitte=np.array([0, -.1, 1.4])); m.gitter(S - (0, 0, .004), lin(F2) * .6, "kopf", GLATT, False, mitte=np.array([0, -.1, 1.4]), innen=True)
    if abzeichen: m.kugel((0, -.136, 1.712), (.015, .006, .018), abzeichen, "kopf", GLATT, 10, 7)


def ausweis(m, R, x, z, F="#f4f1ea", band=None):
    y = vorn(R, z, x) - .010
    if band:
        for v in (1, -1): m.rohr([(v * .060, -.050, 1.440), (v * .050, vorn(R, 1.36, .05) - .010, 1.36), (x + v * .010, y, z + .045)], .0042, band, "brust", STOFF, 5, .4)
    m.rohr([(x, y, z + .040), (x, y, z - .040)], .028, F, "brust", GLATT, 4, .10, (0, 1, 0)); m.kugel((x, y - .004, z + .010), (.010, .002, .012), "#3b2a22", "brust", GLATT, 8, 5)


# ------------------------------------------------------------------ Die Personen. Welche Kennung zu wem gehoert, steht nur im Spielpaket.
W_, M_ = (.158, .142, .118, .148, 0), (.185, .166, .150, .150, 0)
PERSONEN = {}
def person(k):
    def f(fn): PERSONEN[k] = fn; return fn
    return f

def grund(**f):
    NATUR.update(f[k] for k in ("haut", "haar", "iris", "lippe", "brauenfarbe") if k in f); NATUR.update(x for k in ("bart", "schnurrbart") for x in (f.get(k) if isinstance(f.get(k), tuple) else [f.get(k)]) if isinstance(x, str))
    m = Netz(); F = kopf(m, f); haare(m, f, F); R, d = koerper(m, f); return m, R, d

@person("a")  # Ermittlerin: dunkelblauer Mantel, orangefarbener Schal, hoher Dutt
def _():
    m, R, d = grund(frau=1, haut="#8a5a3c", haar="#17100e", iris="#3a2010", lippe="#8a2430", lippen=1.15, form=dict(kiefer=.33, backen=1.15, nase=.95), frisur=dict(dick=.010, dutt=(0, .055, 1.772, .056), welle=.05), ohrring="#d9b45a", masse=W_, oben="#efe6d6", hose="#23283a", schuh="#2a1712", aermel="#2f4274", uhr="#c9a24a", guertel="#3a2216")
    M = mantel(m, R, "#2f4274", .46); revers(m, M, .000, "#3a5088", 1.02); knoepfe(m, M, (.98, .88, .78), "#d9b45a", .006, .050); tasche(m, M, .105, .82, .070, .030, "#273763"); tasche(m, M, -.105, .82, .070, .030, "#273763")
    knoepfe(m, R, (1.10, 1.18, 1.26, 1.34), "#b8ab93"); schal(m, "#e0862c", "#c96a1c"); return m, 1.72

@person("b")  # Kunsthandwerkerin: grauer Kittel mit Farbflecken, roter Zopf
def _():
    m, R, d = grund(frau=1, haut="#efc9ab", haar="#a0461f", iris="#4f7a3a", lippe="#c04a48", form=dict(kiefer=.30, backen=1.2, nase=.85), frisur=dict(dick=.013, zopf="#2f8f8a", pony=((-34, -58, 74, .016), (-14, -40, 66, .015), (12, 40, 68, .015), (32, 58, 76, .015))), masse=W_, oben="#4f7fc0", muster=(.022, "#f1ece0"), hose="#34548c", schuh="#efece4", sohle="#d9d4c8", schnuerung="#d9663c", aermel="#a3a8a8", bund="#8b9090", laecheln=.006)
    M = mantel(m, R, "#a3a8a8", .60, 34, .045); kragen(m, R, "#b4b8b8"); knoepfe(m, M, (1.24, 1.12, 1.0, .88, .76), "#5f6466", .006, .040)
    for x in (.100, -.100): tasche(m, M, x, .86, .085, .095, "#959a9a")
    r = random.Random(3); FF = ["#d23b2f", "#f2c230", "#2e7fb8", "#4c9a50", "#e8862e"]
    for i in range(11): x, z = r.choice((-1, 1)) * r.uniform(.055, .13), r.uniform(.68, 1.22); m.kugel((x, vorn(M, z, x) - .001, z), (r.uniform(.005, .012), .002, r.uniform(.005, .014)), FF[i % 5], w_schoss((x, 0, z)), GLATT, 7, 5)
    for i, F in enumerate(("#c98f55", "#2f5fa8", "#b5382f")): m.rohr([(.085 + i * .013, vorn(M, .90, .09) - .012, .86), (.082 + i * .016, vorn(M, .93, .09) - .016, .945 + .01 * i)], .0040, F, "huefte", GLATT, 6); m.kugel((.082 + i * .016, vorn(M, .93, .09) - .016, .955 + .01 * i), (.005, .005, .012), "#3a2418", "huefte", GLATT, 7, 5)
    return m, 1.64

@person("c")  # Wachmann am Bildschirm: schwarze Dienstkleidung, Locken, kurzer Bart
def _():
    m, R, d = grund(haut="#c08a60", haar="#1a1311", iris="#3a2212", hals=.057, bart=(.72, "#241814"), form=dict(kiefer=.20, kinn=1.2, nase=1.15, braue=1), braue=1.35, frisur=dict(dick=.008, ansatz="kurz", locken=(110, .0145)), masse=M_, oben="#2b2f3a", hose="#20232b", schuh="#111214", guertel="#0f1012", armdicke=1.08, bund="#1d2029", uhr="#1a1c20")
    kragen(m, R, "#363b48"); knoepfe(m, R, (1.06, 1.14, 1.22, 1.30, 1.38), "#0f1014")
    m.gitter([[(x, vorn(R, z, x) - .006, z) for x in np.linspace(.045, .125, 7)] for z in (1.262, 1.300)], "#e9c23c", w_rumpf, STOFF, False, mitte=np.array([0, .1, 1.28])); tasche(m, R, -.080, 1.27, .066, .070, "#343a47", w_rumpf)
    for v in (1, -1): m.rohr([(v * .090, .002, 1.414), (v * .160, .002, 1.396)], .024, "#e9c23c", w_rumpf, STOFF, 6, .22, (0, 0, 1))
    m.rohr([(-.158, -.030, .90), (-.158, -.030, 1.00)], .022, "#15171b", "huefte", GLATT, 6); m.rohr([(-.158, -.040, 1.0), (-.158, -.040, 1.07)], .0045, "#15171b", "huefte", GLATT, 6); ausweis(m, R, .052, 1.16); return m, 1.78

@person("d")  # Aelterer Waechter: blaue Uniform, Krawatte, Muetze, grauer Schnurrbart
def _():
    m, R, d = grund(haut="#e8b598", haar="#a9a7a3", brauenfarbe="#8f8b85", iris="#4a7096", hals=.058, form=dict(kiefer=.16, backen=1.5, nase=1.35, alter=1, kinn=1.1), schnurrbart="#a3a09b", braue=1.3, lid=27, frisur=dict(dick=.008, ansatz="muetze"), masse=(.188, .172, .176, .168, .030), oben="#dfe8f2", hose="#1f2c4c", schuh="#14110f", aermel="#2f4a80", bund="#d9b45a", armdicke=1.10)
    J = [(q[0], q[1] + .012, q[2] + .012, q[3] if len(q) > 3 else 0) for q in R]; J = [(.80, R[0][1] + .026, R[0][2] + .030, -.010)] + J[:11]
    m.huelle(J, "#2f4a80", lambda p: w_rumpf(p) if p[2] > 1 else w_schoss(p), n=34, von=5, bis=355, dick=.006); revers(m, J, 0, "#37568f", 1.20, breit=.048, spalt=.012)
    knoepfe(m, J, (1.17, 1.08, .99, .90), "#e3b84e", .005, .016, .0085); kragen(m, R, "#eef3f8"); krawatte(m, R, "#8f2430", 1.16)
    for x in (.095, -.095): tasche(m, J, x, .90, .078, .040, "#28406f"); tasche(m, J, x, 1.27, .066, .030, "#28406f", w_rumpf)
    m.kugel((.090, vorn(J, 1.315, .09) - .004, 1.318), (.014, .006, .018), "#e3b84e", w_rumpf((.09, 0, 1.3)), GLATT, 10, 7); schirmmuetze(m, "#2f4a80", "#18243f", "#e3b84e")
    m.rohr([(.176 * math.sin(a) * .9, 0, 0) for a in (0, 1)], .001, "#d9b45a", "huefte") if False else None; return m, 1.80

@person("e")  # Disponentin: weisse Bluse, orangefarbene Weste, blonder Bob
def _():
    m, R, d = grund(frau=1, haut="#f1cbb0", haar="#ddb04e", iris="#3f78a8", lippe="#c23a48", form=dict(kiefer=.31, nase=.88), frisur=dict(dick=.014, unten=.140, scheitel=28, pony=((26, -18, 62, .018), (24, -40, 70, .017), (30, 54, 74, .015))), brauenfarbe="#a87c34", masse=W_, oben="#f4f3ee", hose="#2f3540", schuh="#8a4a2c", guertel="#6b3a20", bund="#ffffff", ohrring="#3fa8a0")
    kragen(m, R, "#ffffff"); knoepfe(m, R, (1.04, 1.12, 1.20, 1.28, 1.36), "#c9c4b8")
    V = [(q[0], q[1] + .012, q[2] + .012, q[3] if len(q) > 3 else 0) for q in R[2:10]]
    vf = lambda Q: np.where(((np.abs(Q[..., 2] - 1.075) < .020) | (np.abs(Q[..., 2] - 1.175) < .020))[..., None], lin("#eef0ea"), lin("#ff7a1a")); V = kante(V, (1.055, 1.095, 1.155, 1.195))
    for v in (1, -1): m.rohr([(v * x, vorn(V, z, x) - .001, z) for x, z in ((.084, 1.195), (.084, 1.26), (.085, 1.32), (.088, 1.375))], .015, "#eef0ea", w_rumpf, STOFF, 6, .22, (0, 1, 0))
    m.huelle(V, vf, w_rumpf, n=44, von=11, bis=349, dick=.005); ausweis(m, V, -.075, 1.235); m.rohr([(.070, vorn(V, 1.25, .07) - .006, 1.215), (.070, vorn(V, 1.27, .07) - .006, 1.300)], .0045, "#2f5fa8", "brust", GLATT, 6); return m, 1.68

@person("f")  # Fahrer: offene blaue Arbeitsjacke, helles Hemd, Cordhose, petrolfarbene Kappe, Dreitagebart
def _():
    m, R, d = grund(haut="#d99a70", haar="#4a3322", iris="#5a6a3a", hals=.058, form=dict(kiefer=.17, backen=1.2, nase=1.25, kinn=1.25), bart=(.80, "#3a281c"), braue=1.4, laecheln=.005, frisur=dict(dick=.010, ansatz="muetze"), masse=(.190, .174, .170, .160, .020), oben="#ece2cf", muster=(.036, "#c9b48e"), hose="#7a5a3c", beinweite=1.15, schuh="#4a3222", sohle="#1a1512", schnuerung="#e0b84a", aermel="#4a78b4", bund="#365c8f", armdicke=1.12, guertel="#2a1a12")
    J = [(.84, R[0][1] + .024, R[0][2] + .026, -.006)] + [(q[0], q[1] + .014, q[2] + .014, q[3] if len(q) > 3 else 0) for q in R[1:11]]
    m.huelle(J, "#4a78b4", lambda p: w_rumpf(p) if p[2] > 1 else w_schoss(p), n=34, von=20, bis=340, dick=.007); revers(m, J, 0, "#5a8ac6", 1.27, breit=.050, spalt=.050); knoepfe(m, J, (1.22, 1.12, 1.02, .92), "#e8edf0", .005, .068)
    for v in (1, -1): tasche(m, J, v * .112, 1.24, .070, .075, "#416ba2", w_rumpf); tasche(m, J, v * .120, .94, .075, .080, "#416ba2")
    schirmmuetze(m, "#1f6f78", "#17545b", None, "kappe"); m.rohr([(-.125, .110, .93), (-.140, .118, .80), (-.130, .112, .70)], [.018, .026, .022], "#e0863a", w_schoss, STOFF, 8, .4); return m, 1.79

@person("g")  # Restauratorin: weisser Kittel, gruener Pullover, silberner Dutt, Brille
def _():
    m, R, d = grund(frau=1, haut="#e0b48e", haar="#c4beb4", brauenfarbe="#8f887e", iris="#5a4a2a", lippe="#b0444a", form=dict(kiefer=.30, alter=.7, nase=1.0), frisur=dict(dick=.013, dutt=(0, .128, 1.640, .046), scheitel=-24, band="#7a3f8f"), brille="#7a2f3a", ohrring="#4c9a8a", masse=(.156, .144, .126, .150, .004), oben="#6f8f52", hose="#46424e", schuh="#6b4a34", aermel="#f1f1ec", bund="#dcdcd6")
    M = mantel(m, R, "#f1f1ec", .50, 34); revers(m, M, 0, "#ffffff", 1.10); knoepfe(m, M, (1.04, .92, .80), "#b9b9b2", .006, .048)
    for x in (.105, -.105): tasche(m, M, x, .84, .085, .095, "#e4e4de")
    m.rohr([(.074 * math.sin(a), .010 - .072 * math.cos(a), 1.448) for a in np.linspace(-math.pi, math.pi, 21)], .015, "#7f9f60", w_rumpf, STOFF, 8, zu=False)
    for i, F in enumerate(("#2f5fa8", "#c98f55")): m.rohr([(.072 + .014 * i, vorn(M, 1.24, .075) - .008, 1.21), (.072 + .014 * i, vorn(M, 1.27, .075) - .009, 1.31)], .0042, F, "brust", GLATT, 6)
    tasche(m, M, .080, 1.235, .064, .070, "#e4e4de", w_rumpf); return m, 1.66

@person("h")  # Sicherheitschefin: schwarzer Hosenanzug, dunkler Bob, Ausweis
def _():
    m, R, d = grund(frau=1, haut="#d9a47e", haar="#2a1a14", iris="#3a2412", lippe="#a02838", form=dict(kiefer=.32, nase=.95, braue=.9), streng=.003, braue=1.15, laecheln=.0015, frisur=dict(dick=.012, unten=.110, pony=((-30, -34, 77, .017), (-16, -18, 76, .017), (-2, -2, 75, .017), (12, 14, 76, .017), (26, 32, 77, .017))), masse=W_, oben="#e9d9c4", hose="#2c2e3a", schuh="#101114", aermel="#30333f", uhr="#c8ccd0")
    J = [(.79, R[0][1] + .032, R[0][2] + .030)] + [(q[0], q[1] + .013, q[2] + .013, q[3] if len(q) > 3 else 0) for q in R[:11]]
    m.huelle(J, "#30333f", lambda p: w_rumpf(p) if p[2] > 1 else w_schoss(p), n=34, von=9, bis=351, dick=.006); revers(m, J, 0, "#3f4352", 1.13, spalt=.022); knoepfe(m, J, (1.08, 1.0), "#c8ccd0", .005, .024)
    ausweis(m, J, 0, 1.17, "#f4f1ea", "#c0392b"); m.rohr([(.110, .000, 1.560), (.118, .012, 1.50), (.085, .050, 1.42)], .0030, "#e9ecee", "kopf", GLATT, 5); return m, 1.70

@person("i")  # Alte Dame: violettes Kleid, beige Strickjacke, weisse Locken, Brille, Handtasche
def _():
    m, R, d = grund(frau=1, haut="#efc9b2", haar="#e4dfd8", brauenfarbe="#b0a89e", iris="#5a7a9a", lippe="#b84a5a", form=dict(kiefer=.24, backen=1.45, alter=1.3, nase=1.1, kinn=.9), lid=28, laecheln=.007, frisur=dict(dick=.014, ansatz="kurz", locken=(95, .0195)), brille="#b8862e", ohrring="#f2ece0", masse=(.156, .152, .146, .158, .014), oben="#8a4f86", hose="#cfae98", unten="#8a4f86", schuh="#5a2f3a", aermel="#c9ab86", bund="#b89870")
    rock = [(.40, .200, .175, -.004), (.52, .192, .168, -.006), (.68, .180, .152, -.006), (.82, .168, .130, -.006), (.93, .160, .118, -.005), (1.02, .152, .118, -.008)]
    m.huelle(kante(rock, (.44, .455, .475, .49)), lambda Q: np.where((((Q[..., 2] > .44) & (Q[..., 2] < .455)) | ((Q[..., 2] > .475) & (Q[..., 2] < .49)))[..., None], lin("#f0d2e0"), lin("#8a4f86")), w_schoss, n=40, dick=.006)
    J = [(.80, .182, .146, -.004), (.88, .178, .136, -.006)] + [(q[0], q[1] + .013, q[2] + .013, q[3] if len(q) > 3 else 0) for q in R[2:11]]
    m.huelle(J, "#c9ab86", lambda p: w_rumpf(p) if p[2] > 1 else w_schoss(p), n=34, von=17, bis=343, dick=.008); knoepfe(m, J, (1.24, 1.14, 1.04, .94, .85), "#8a5a34", .005, .056)
    for i in range(17): a = math.radians(-78 + 156 * i / 16); x = .078 * math.sin(a); z = 1.420 - .060 * math.cos(a); m.kugel((x, vorn(R, min(z, 1.40), x) - .008, z), .0062, "#f7f1e6", "brust", GLATT, 7, 5)
    m.rohr([(.264, -.02, .765), (.300, -.02, .70), (.300, -.02, .60)], .001, "#7a2f3a", "hand_l") if False else None
    m.kugel((.285, -.030, .600), (.040, .095, .075), "#8f2f3f", "hand_l", GLATT, 14, 9); m.rohr([(.285, -.030 + .060 * math.cos(a), .655 + .095 * math.sin(a)) for a in np.linspace(0, math.pi, 11)], .0062, "#6f2430", "hand_l", GLATT, 6); m.kugel((.285, -.030, .672), (.012, .014, .012), "#d9b45a", "hand_l", GLATT, 8, 6); return m, 1.60

@person("j")  # Jugendlicher: tuerkisfarbener Kapuzenpulli, Rucksack, Turnschuhe, Strubbelhaar
def _():
    m, R, d = grund(haut="#efc6a8", haar="#8a5228", iris="#5a7a3a", hals=.046, form=dict(kiefer=.26, backen=1.15, nase=.85, kinn=.85, braue=.4), braue=1.1, laecheln=.006, frisur=dict(dick=.014, ansatz="kurz", strubbel=34, pony=((-32, -48, 72, .017), (-12, -30, 74, .018), (6, -8, 71, .017), (24, 22, 74, .016))), masse=(.164, .150, .138, .140, 0), oben="#2f9a9a", hose="#34456e", beinweite=1.06, schuh="#f2efe8", sohle="#e4572e", schnuerung="#e4572e", bund="#257c7c")
    m.huelle([(.885, .146, .106), (.890, .156, .114), (.935, .157, .115), (.945, .146, .106)], "#257c7c", "huefte", n=28); tasche(m, R, 0, 1.03, .170, .110, "#2a8b8b", w_rumpf, .006)
    m.rohr([(.092 * math.sin(a), .030 - .088 * math.cos(a), 1.432 + .022 * (1 - math.cos(a)) * .5) for a in np.linspace(.35, 2 * math.pi - .35, 21)], [.012] + [.026 + .012 * math.sin(math.pi * i / 18) for i in range(19)] + [.012], "#2f9a9a", w_rumpf, STOFF, 10)
    for v in (1, -1): m.rohr([(v * .020, -.094, 1.405), (v * .024, vorn(R, 1.33, .02) - .009, 1.34), (v * .026, vorn(R, 1.26, .02) - .010, 1.265)], .0036, "#f4f1ea", "brust", GLATT, 6); m.rohr([(v * .108, .050, 1.425), (v * .112, -.045, 1.405), (v * .118, vorn(R, 1.30, .118) - .006, 1.30), (v * .128, vorn(R, 1.18, .125) - .004, 1.18), (v * .135, .040, 1.09)], .019, "#e0a02e", w_rumpf, STOFF, 6, .28, (0, 1, 0))
    m.kugel((0, .175, 1.215), (.135, .085, .185), "#e0a02e", "brust", STOFF, 20, 13, form=lambda D: np.sign(D) * np.abs(D) ** .72); m.kugel((0, .240, 1.150), (.095, .035, .085), "#c98a1e", "brust", STOFF, 16, 9, form=lambda D: np.sign(D) * np.abs(D) ** .72); return m, 1.62


@person("k")  # Juengerer Saalaufseher: dunkelblauer Pullover mit Schulterstuecken, Krawatte, braunes Haar mit Seitenscheitel
def _():
    m, R, d = grund(haut="#f0c8a8", haar="#5a3a22", iris="#4f7a6a", hals=.056, form=dict(kiefer=.19, kinn=1.1, nase=1.05, braue=.8), braue=1.15, laecheln=.004, frisur=dict(dick=.013, ansatz="kurz", scheitel=30, pony=((28, -20, 72, .018), (26, -44, 74, .017), (30, 48, 76, .014))), masse=M_, oben="#33507f", hose="#2a3350", schuh="#1a1614", guertel="#1a1614", bund="#2c4570", uhr="#8a5a34")
    kragen(m, R, "#dfe8f2"); krawatte(m, R, "#3f8a84", 1.24)
    for v in (1, -1): m.rohr([(v * .090, .002, 1.414), (v * .160, .002, 1.396)], .024, "#e3c27a", w_rumpf, STOFF, 6, .22, (0, 0, 1))
    ausweis(m, R, .070, 1.24); return m, 1.77

@person("l")  # Besucherin: rotbraune Wellen, gruener Mantel, helles Tuch, Brille
def _():
    m, R, d = grund(frau=1, haut="#f3d2ba", haar="#8a4a34", iris="#5a6f4a", lippe="#b8505a", form=dict(kiefer=.28, backen=1.3, alter=.4, nase=1.05), frisur=dict(dick=.016, unten=.150, scheitel=-20, pony=((-24, -36, 70, .018), (-20, 24, 72, .017), (-26, 52, 76, .015))), brille="#3f5a7a", ohrring="#d9a45a", masse=W_, oben="#efe3d0", hose="#6a5a6f", schuh="#5a3a2f", aermel="#6fa08c", bund="#5f8f7c")
    M = mantel(m, R, "#6fa08c", .56, 32, .045); revers(m, M, 0, "#82b09c", 1.10); knoepfe(m, M, (1.04, .92, .80), "#8a5a34", .006, .045)
    for x in (.100, -.100): tasche(m, M, x, .84, .085, .080, "#5f8f7c")
    schal(m, "#f0c9b4", "#e0a894"); return m, 1.66

@person("m")  # Besucher mit Fotoapparat: schwarze Locken, senfgelbe Jacke, gestreiftes Hemd
def _():
    m, R, d = grund(haut="#cf9a6c", haar="#1d1512", iris="#4a2f18", hals=.053, form=dict(kiefer=.21, kinn=1.05, nase=1.15, braue=.8), braue=1.3, laecheln=.006, bart=(.55, "#2a1c14"), frisur=dict(dick=.016, ansatz="kurz", locken=(120, .0185)), masse=M_, oben="#f0ebe0", muster=(.026, "#7fa0c0"), hose="#4a5a78", schuh="#efece4", sohle="#d9d4c8", schnuerung="#8a8f98", aermel="#dba83e", bund="#c08f30")
    J = [(.86, R[0][1] + .022, R[0][2] + .024, -.006)] + [(q[0], q[1] + .014, q[2] + .014, q[3] if len(q) > 3 else 0) for q in R[1:11]]
    m.huelle(J, "#dba83e", lambda p: w_rumpf(p) if p[2] > 1 else w_schoss(p), n=34, von=22, bis=338, dick=.007); kragen(m, R, "#c9962f")
    for v in (1, -1): tasche(m, J, v * .115, .95, .072, .075, "#c9962f"); m.rohr([(v * .070, .010, 1.440), (v * .082, vorn(J, 1.34, .08) - .010, 1.34), (v * .055, vorn(J, 1.22, .055) - .016, 1.215)], .0075, "#3a3f4c", w_rumpf, STOFF, 6)
    y = vorn(J, 1.18, 0); m.kugel((0, y - .020, 1.180), (.064, .026, .042), "#2f333f", "brust", GLATT, 16, 9, form=lambda D: np.sign(D) * np.abs(D) ** .5); m.kugel((0, y - .050, 1.176), (.027, .024, .027), "#4a5060", "brust", GLATT, 14, 9); m.kugel((0, y - .068, 1.176), (.017, .008, .017), "#8fb0cf", "brust", GLATT, 10, 7)
    return m, 1.75


# ------------------------------------------------------------------ Blender-Objekte, Skelett, Bewegungen
bpy.ops.wm.read_factory_settings(use_empty=True)
arm = bpy.data.armatures.new("skelett"); rig = bpy.data.objects.new("skelett", arm); bpy.context.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode="EDIT")
for n, (a, b, e) in K.items():
    k = arm.edit_bones.new(n); k.head, k.tail = a, b; k.align_roll(Vector((0, -1, 0)) if abs(b[2] - a[2]) > .01 else Vector((0, 0, 1)))
    if e: k.parent = arm.edit_bones[e]
bpy.ops.object.mode_set(mode="OBJECT")
mat = bpy.data.materials.new("figur"); mat.use_nodes = True; nt = mat.node_tree; bsdf = next(x for x in nt.nodes if x.type == "BSDF_PRINCIPLED"); bsdf.inputs["Roughness"].default_value = .7
fa = nt.nodes.new("ShaderNodeVertexColor"); fa.layer_name = "Col"; ga = nt.nodes.new("ShaderNodeGamma"); ga.inputs[1].default_value = 2; nt.links.new(fa.outputs[0], ga.inputs[0]); nt.links.new(ga.outputs[0], bsdf.inputs["Base Color"])
nur = [a for a in sys.argv[sys.argv.index("--") + 1:] if a in PERSONEN] if "--" in sys.argv else []
objekte = {}
for kenn, bau in PERSONEN.items():
    if nur and kenn not in nur: continue
    m, gross = bau(); me = bpy.data.meshes.new("fig_" + kenn); me.from_pydata(m.v, [], m.f); me.shade_smooth()
    c = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); c.data.foreach_set("color", np.array(m.c, dtype=np.float32).ravel()); me.color_attributes.active_color = c
    uv = me.uv_layers.new(name="UV"); ecken = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", ecken); uv.data.foreach_set("uv", np.array(m.uv, dtype=np.float32)[ecken].ravel())
    o = bpy.data.objects.new("fig_%s_%d" % (kenn, round(gross * 100)), me); bpy.context.collection.objects.link(o); me.materials.append(mat)
    gr = {n: o.vertex_groups.new(name=n) for n in K}
    for i, w in enumerate(m.w):
        su = sum(w.values()) or 1
        for n, x in w.items():
            if x > .004: gr[n].add([i], x / su, "REPLACE")
    o.parent = rig; mod = o.modifiers.new("a", "ARMATURE"); mod.object = rig; objekte[kenn] = (o, gross)
    print("FIGUR", kenn, "Dreiecke", sum(len(p.vertices) - 2 for p in me.polygons), "Ecken", len(me.vertices))

bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode="POSE"); bpy.context.scene.render.fps = 24; rig.animation_data_create()
def bewegung(name, laenge, werte):
    """werte: Knochen -> Funktion(t 0..1) -> Grad um die Weltachsen x, y, z in Ruhelage; 'hoch' hebt, 'seit' verschiebt die Huefte"""
    rig.animation_data.action = bpy.data.actions.new(name); rig.animation_data.action.use_fake_user = True
    for fr in range(0, laenge + 1, 3):
        t = fr / laenge
        for pb in rig.pose.bones:
            if pb.name in ("kiefer", "lid", "brauen", "auge_l", "auge_r"): continue   # bewegt das Spiel selbst
            R = pb.bone.matrix_local.to_3x3(); w = werte.get(pb.name, lambda t: (0, 0, 0))(t)
            pb.rotation_mode = "QUATERNION"; pb.rotation_quaternion = (R.inverted() @ Euler([math.radians(x) for x in w]).to_matrix() @ R).to_quaternion(); pb.keyframe_insert("rotation_quaternion", frame=fr)
        h = rig.pose.bones["huefte"]; h.location = h.bone.matrix_local.to_3x3().inverted() @ Vector((werte.get("seit", lambda t: 0)(t), 0, werte.get("hoch", lambda t: 0)(t))); h.keyframe_insert("location", frame=fr)
S = lambda t, n=1, p=0: math.sin(2 * math.pi * (n * t + p))
# x negativ hebt Arme und Beine nach vorn. y positiv dreht den linken Arm (+x) nach innen
def ruhe(seit, arm_l, arm_r, u_l, u_r, kipp=0):
    return {"seit": lambda t: seit + .008 * S(t), "hoch": lambda t: -.003 + .002 * S(t, 2), "huefte": lambda t: (0, seit * 110 + .8 * S(t), 0), "brust": lambda t: (.9 * S(t, 2), -seit * 150 - 1.0 * S(t), kipp + 1.5 * S(t, 1, .2)), "kopf": lambda t: (1.0 * S(t, 2, .1), seit * 60, 2.5 * S(t, 1, .3)),
            "oberbein_l": lambda t: (0, -seit * 170, 0), "oberbein_r": lambda t: (0, -seit * 170, 0),
            "oberarm_l": lambda t: (arm_l[0] + 1.2 * S(t, 2), arm_l[1], arm_l[2]), "oberarm_r": lambda t: (arm_r[0] + 1.2 * S(t, 2, .1), arm_r[1], arm_r[2]), "unterarm_l": lambda t: (u_l[0] + S(t, 2), u_l[1], u_l[2]), "unterarm_r": lambda t: (u_r[0] + S(t, 2), u_r[1], u_r[2])}
bewegung("stehen", 120, ruhe(.012, (2, 4, 0), (0, -4, 0), (-12, 0, 0), (-10, 0, 0)))
bewegung("stehen_haende", 120, ruhe(-.008, (-14, 6, 0), (-14, -6, 0), (-62, 0, -48), (-66, 0, 50)))          # Haende vor dem Bauch
bewegung("stehen_huefte", 120, ruhe(.016, (22, -30, 0), (0, -4, 0), (-18, 70, 0), (-12, 0, 0), 3))             # Hand an der Huefte
geh = 27
bewegung("gehen", 24, {"oberbein_l": lambda t: (-geh * S(t), 0, 0), "oberbein_r": lambda t: (geh * S(t), 0, 0), "unterbein_l": lambda t: (24 + 22 * S(t, 1, .25), 0, 0), "unterbein_r": lambda t: (24 - 22 * S(t, 1, .25), 0, 0),
    "oberarm_l": lambda t: (22 * S(t), 3, 0), "oberarm_r": lambda t: (-22 * S(t), -3, 0), "unterarm_l": lambda t: (-20, 0, 0), "unterarm_r": lambda t: (-20, 0, 0), "brust": lambda t: (2, 0, 5 * S(t)), "kopf": lambda t: (-1, 0, -4 * S(t)), "hoch": lambda t: -.012 + .014 * S(t, 2, .1)})
def rede(l, r):
    a = ruhe(.006, (0, 0, 0), (0, 0, 0), (0, 0, 0), (0, 0, 0)); a.update({"kopf": lambda t: (3 * S(t, 3) + 1.5 * S(t, 5), 2.5 * S(t, 2), 5 * S(t, 1, .1)), "brust": lambda t: (1.6 * S(t, 2), 0, 3 * S(t))}); a.update(l); a.update(r); return a
bewegung("sprechen", 108, rede({"oberarm_l": lambda t: (-4 + 3 * S(t), 5, 0), "unterarm_l": lambda t: (-24 + 8 * S(t, 2), 0, -8)},
    {"oberarm_r": lambda t: (-22 + 9 * S(t, 2), -8, 0), "unterarm_r": lambda t: (-68 + 16 * S(t, 3, .15), 0, 12 + 14 * S(t, 2)), "hand_r": lambda t: (0, 24 * S(t, 3), -20)}))
bewegung("sprechen_beide", 108, rede({"oberarm_l": lambda t: (-20 + 7 * S(t, 2), 4, 0), "unterarm_l": lambda t: (-66 + 12 * S(t, 2, .2), 0, -4 + 14 * S(t, 2)), "hand_l": lambda t: (0, -20, 0)},
    {"oberarm_r": lambda t: (-20 + 7 * S(t, 2, .1), -4, 0), "unterarm_r": lambda t: (-66 + 12 * S(t, 2, .3), 0, 4 - 14 * S(t, 2)), "hand_r": lambda t: (0, 20, 0)}))
bpy.ops.object.mode_set(mode="OBJECT")
if not nur:
    bpy.ops.export_scene.gltf(filepath=os.path.join(WURZEL, "godot", "modelle", "figuren.glb"), export_format="GLB", export_yup=True, export_animation_mode="ACTIONS", export_vertex_color="ACTIVE", export_force_sampling=True)

if "bild" in sys.argv:
    sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.samples = 40; sc.cycles.use_denoising = True; sc.view_settings.view_transform = "Standard"
    posen = dict(a="stehen", b="sprechen", c="stehen", d="stehen_haende", e="sprechen_beide", f="stehen_huefte", g="stehen_haende", h="stehen_huefte", i="stehen", j="stehen", k="stehen", l="stehen", m="sprechen")
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.55, .60, .68, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .55
    for p, e, g, f in (((-3, -4, 4), 260, 1.5, (1, .92, .82)), ((3, 1.5, 3), 180, 1, (.8, .9, 1))):
        l = bpy.data.lights.new("l", "AREA"); l.energy, l.size, l.color = e, g, f; q = bpy.data.objects.new("l", l); q.location = p; q.rotation_euler = (Vector((0, 0, 1)) - Vector(p)).to_track_quat("-Z", "Y").to_euler(); bpy.context.collection.objects.link(q)
    kam = bpy.data.cameras.new("k"); ko = bpy.data.objects.new("k", kam); bpy.context.collection.objects.link(ko); sc.camera = ko; aus = os.path.join(WURZEL, "bau", "figuren"); os.makedirs(aus, exist_ok=True)
    for kenn, (o, gross) in objekte.items():
        for q, _ in objekte.values(): q.hide_render = q is not o
        rig.animation_data.action = bpy.data.actions[posen[kenn]]; sc.frame_set(20)
        for art, ziel, ort, lens, gr in (("ganz", (0, 0, .92), (1.1, -4.0, 1.35), 70, (420, 760)), ("kopf", (0, 0, 1.58), (.26, -1.25, 1.62), 85, (560, 560)), ("seite", (0, 0, 1.52), (1.35, -.45, 1.60), 85, (560, 560))):
            ko.location = ort; ko.rotation_euler = (Vector(ziel) - Vector(ort)).to_track_quat("-Z", "Y").to_euler(); kam.lens = lens; sc.render.resolution_x, sc.render.resolution_y = gr; sc.render.filepath = os.path.join(aus, "%s_%s.png" % (kenn, art)); bpy.ops.render.render(write_still=True)
