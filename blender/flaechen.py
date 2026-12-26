"""Rechnet kachelbare Materialbilder (512 x 512, Alpha = Glanz) nach bau/flaechen.
Aufruf: blender -b -P blender/flaechen.py   Danach: python3 blender/schilder.py"""
import numpy as np, os, struct, zlib
N = 512
AUS = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "bau", "flaechen")
os.makedirs(AUS, exist_ok=True)
Y, X = np.mgrid[0:N, 0:N].astype(float)


def rausch(saat, beta=1.6, sx=1.0, sy=1.0):
    """Kachelbares Rauschen 0..1. sx, sy strecken das Muster."""
    r = np.random.default_rng(saat)
    f = np.fft.fft2(r.standard_normal((N, N)))
    ky, kx = np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N, indexing="ij")
    k = np.sqrt((kx * sx) ** 2 + (ky * sy) ** 2)
    k[0, 0] = 1e9
    b = np.real(np.fft.ifft2(f / k ** beta))
    b = (b - b.mean()) / (b.std() + 1e-9)
    return np.clip(b * 0.18 + 0.5, 0, 1)


def misch(a, b, t):
    t = np.asarray(t)[..., None]
    return np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t


def grau(v):
    return np.repeat(np.asarray(v, float)[..., None], 3, 2)


def relief(h, staerke=1.0):
    """Gemaltes Licht von links oben auf einem Hoehenbild"""
    dx = np.roll(h, 1, 1) - np.roll(h, -1, 1)
    dy = np.roll(h, 1, 0) - np.roll(h, -1, 0)
    return 1 - np.clip((dx + dy) * staerke, -0.45, 0.45)


def kante(u, breite):
    """0 an der Fuge, 1 in der Flaeche; u in 0..1"""
    d = np.minimum(u, 1 - u)
    return np.clip(d / breite, 0, 1)


def zufall(i, j, saat):
    return np.random.default_rng(saat).random((64, 64))[i.astype(int) % 64, j.astype(int) % 64]


def png(name, rgb, glanz):
    a = np.dstack([np.clip(rgb, 0, 1), np.clip(np.broadcast_to(glanz, (N, N)), 0.03, 1)])  # Alpha 0 wuerde die Farbe loeschen
    a = (a * 255 + 0.5).astype(np.uint8)
    roh = b"".join(b"\0" + z.tobytes() for z in a)
    t = lambda k, d: struct.pack(">I", len(d)) + k + d + struct.pack(">I", zlib.crc32(k + d))
    open(os.path.join(AUS, name + ".png"), "wb").write(b"\x89PNG\r\n\x1a\n" + t(b"IHDR", struct.pack(">IIBBBBB", N, N, 8, 6, 0, 0, 0)) + t(b"IDAT", zlib.compress(roh, 6)) + t(b"IEND", b""))


# Putz: Rollenstruktur und leichte Wolken
h = rausch(1, 0.7) * 0.6 + rausch(2, 1.2) * 0.4
png("putz", grau((0.86 + (rausch(3, 2.2) - 0.5) * 0.06) * relief(h, 0.24)), 0.12)

# Metrofliesen, Kachel 1,2 m: 4 x 8 Stueck im Verband
rei = np.floor(Y / 64); u = (X / 128 + (rei % 2) * 0.5) % 4; v = (Y / 64) % 1
f = np.minimum(kante(u % 1, 0.028), kante(v, 0.056)); s = np.minimum(kante(u % 1, 0.08), kante(v, 0.16))
ton = 0.84 + zufall(rei, np.floor(u), 5) * 0.12 + (rausch(6, 2) - 0.5) * 0.06
png("fliesen", grau(np.where(f < 1, 0.60, ton) * np.where(f < 1, 1, relief(s, 0.35))), np.where(f < 1, 0.1, 0.85))

# Linoleum mit Sprenkeln
b = 0.80 + (rausch(8, 2) - 0.5) * 0.14; sp = rausch(9, 0.35)
c = grau(b); c = misch(c, (0.97, 0.95, 0.90), sp > 0.80); c = misch(c, (0.48, 0.52, 0.60), sp < 0.20)
png("lino", c * grau(0.97 + rausch(10, 1.4) * 0.06), 0.45 + rausch(11, 2) * 0.25)

# Holzmaserung, laeuft entlang u
def maser(saat):
    g = rausch(saat, 1.5, 1.6, 0.10) * 7 + rausch(saat + 1, 1.8, 1.0, 0.2) * 3
    ringe = 0.5 + 0.5 * np.sin(g * 2 * np.pi)
    fein = rausch(saat + 2, 0.6, 1.2, 0.05)
    return ringe * 0.45 + fein * 0.55
m = maser(20)
png("holz", misch((0.80, 0.74, 0.68), (1.0, 0.98, 0.95), np.clip(m * 1.2 - 0.1, 0, 1)), 0.35)

# Fischgraet-Parkett, Kachel 1,6 m: Staebe 0,1 x 0,4 m
z = 32; cx, cy = np.floor(X / z), np.floor(Y / z); L = 4
k = (cx + cy) % (2 * L); quer = k < L
# waagerechte Staebe: versetzt je Zeile; senkrechte: versetzt je Spalte
pu = np.where(quer, (X - (cx - k) * z) / (L * z), (Y - (cy - (k - L)) * z) / (L * z))
pv = np.where(quer, (Y / z) % 1, (X / z) % 1)
idn = np.where(quer, (cx - k) % 16 * 31 + cy % 16 * 7, (cy - (k - L)) % 16 * 13 + cx % 16 * 17 + 400)
zf = np.random.default_rng(4).random(4000)[idn.astype(int) % 4000]; zg = np.random.default_rng(7).random(4000)[idn.astype(int) % 4000]
um = (pu * 128 + zg * 500).astype(int) % N; vm = (pv * 32 + zf * 480).astype(int) % N
mm = m[vm, um]
fu = np.minimum(kante(pu % 1, 0.012), kante(pv, 0.05))
c = misch((0.60, 0.42, 0.27), (0.86, 0.67, 0.46), np.clip(mm * 0.55 + zf * 0.55 - 0.05, 0, 1))
png("parkett", c * grau(0.45 + 0.55 * fu), 0.35 + fu * 0.35)

# Dielen/Bretter fuer Moebel und Kisten: 4 Bretter
rei = np.floor(Y / 128); zf = np.array([0.2, 0.75, 0.45, 0.95])[rei.astype(int)]
mm = m[((Y % 128) + zf * 400).astype(int) % N, (X + zf * 333).astype(int) % N]
fu = kante((Y / 128) % 1, 0.025)
png("bretter", misch((0.70, 0.57, 0.42), (0.95, 0.85, 0.69), np.clip(mm * 0.7 + zf * 0.3, 0, 1)) * grau(0.4 + 0.6 * fu), 0.15)

# Beton mit Flecken, Rissen und Dehnfugen (Kachel 4 m)
w = rausch(30, 1.9); fl = rausch(31, 1.1); riss = np.abs(rausch(32, 1.7) - 0.5)
b = 0.72 + (w - 0.5) * 0.17 + (fl - 0.5) * 0.10
b *= np.where(riss < 0.0035, 0.72, 1) * relief(rausch(33, 0.6), 0.25)
fu = np.minimum(kante(X / N, 0.006), kante(Y / N, 0.006))
png("beton", misch(grau(b) * np.array([1, 0.985, 0.96]), grau(b * 0.55), 1 - fu), 0.25 + np.clip(w - 0.45, 0, 1) * 1.2)

# Gestrichene Ziegel, Kachel 1,2 m: 5 Steine x 16 Reihen
rei = np.floor(Y / 32); u = (X / 102.4 + (rei % 2) * 0.5) % 5; v = (Y / 32) % 1
f = np.minimum(kante(u % 1, 0.05), kante(v, 0.15)); r = rausch(41, 0.9)
b = (0.76 + zufall(rei, np.floor(u), 42) * 0.18) * (0.62 + 0.38 * f) * relief(f * 0.5 + r * 0.5, 0.45)
png("ziegel", grau(b), 0.1)

# Lackiertes Metall mit Kratzern und Abrieb
kr = rausch(50, 0.9, 0.04, 1.2)
b = 0.86 + (rausch(51, 2) - 0.5) * 0.12 + (kr > 0.86) * 0.09 - (rausch(52, 1.2) > 0.86) * 0.10
png("metall", grau(b), 0.6)

# Gebuerstetes Metall
png("stahl", grau(0.66 + rausch(53, 0.6, 1.2, 0.02) * 0.34), 0.95)

# Karton
b = 0.86 + (rausch(55, 1.5) - 0.5) * 0.12 + np.sin(Y / N * 2 * np.pi * 64) * 0.018
png("karton", grau(b) * np.array([0.90, 0.74, 0.55]), 0.05)

# Stoff: Leinwandbindung
g = 0.5 + 0.5 * np.sin(X / N * 2 * np.pi * 64) * np.sin(Y / N * 2 * np.pi * 64)
png("stoff", grau(0.70 + g * 0.22 + (rausch(57, 1.6) - 0.5) * 0.16), 0.02)

# Teppich: Schlingen und Rautenmuster (Kachel 1 m)
sch = rausch(58, 0.25); u, v = (X + Y) / N * 4 % 1, (X - Y) / N * 4 % 1
mu = np.minimum(kante(u, 0.10), kante(v, 0.10)) < 1; pk = (np.abs(u - 0.5) < 0.1) & (np.abs(v - 0.5) < 0.1)
png("teppich", grau((0.80 + 0.18 * (mu | pk)) * (0.80 + sch * 0.36)), 0.0)

# Akustikdecke: vier Platten 0,6 m mit Loechern
u, v = (X / 256) % 1, (Y / 256) % 1; f = np.minimum(kante(u, 0.02), kante(v, 0.02))
lx, ly = (X % 16) - 8, (Y % 16) - 8; lo = (lx ** 2 + ly ** 2 < 5) & (np.minimum(kante(u, 0.09), kante(v, 0.09)) >= 1)
png("decke", grau((0.93 + (rausch(61, 1.2) - 0.5) * 0.05) * np.where(f < 1, 0.62, 1) * np.where(lo, 0.68, 1)), 0.05)

# Wellblech / Rolltor: waagerechte Lamellen
w = (Y / 64) % 1; h = np.sin(w * np.pi) ** 0.5
png("lamellen", grau((0.55 + 0.42 * np.clip(1 - np.abs(w - 0.35) * 1.5, 0, 1)) * (0.94 + rausch(63, 1.6, 0.2, 1) * 0.12) * np.where(w < 0.05, 0.45, 1)), 0.5)

# Bodenplatten 0,6 m im Schachbrett aus Marmor (Kachel 1,2 m)
i, j = np.floor(X / 256), np.floor(Y / 256); u, v = (X / 256) % 1, (Y / 256) % 1
ader = np.abs(rausch(65, 1.7) - 0.5); ad = np.clip(1 - ader / 0.022, 0, 1) * 0.55
hell = misch((0.90, 0.88, 0.84), (0.62, 0.62, 0.64), np.clip(ad + (rausch(66, 2) - 0.5) * 0.4, 0, 1))
dunkel = misch((0.24, 0.31, 0.42), (0.60, 0.68, 0.78), np.clip(ad * 0.9 + (rausch(67, 2) - 0.5) * 0.5, 0, 1))
c = np.where(((i + j) % 2 == 0)[..., None], hell, dunkel); f = np.minimum(kante(u, 0.008), kante(v, 0.008))
png("marmor", c * grau(0.55 + 0.45 * f), 0.3 + 0.7 * f)

# Kork
k1 = rausch(70, 0.5)
png("kork", misch(misch((0.74, 0.55, 0.36), (0.86, 0.68, 0.47), rausch(71, 0.9)), (0.42, 0.27, 0.16), k1 < 0.22), 0.0)

# Laub, fuer Pflanzen
r = np.random.default_rng(80); c = np.zeros((N, N, 3)) + (0.10, 0.22, 0.10)
for n in range(520):
    x, y, a, l = r.random() * N, r.random() * N, r.random() * 6.283, 26 + r.random() * 30
    dx, dy = (X - x + N / 2) % N - N / 2, (Y - y + N / 2) % N - N / 2
    p, q = dx * np.cos(a) + dy * np.sin(a), -dx * np.sin(a) + dy * np.cos(a)
    t = np.clip(p / l * 0.5 + 0.5, 0, 1); inn = np.abs(q) < np.sin(t * np.pi) * l * 0.30 * (np.abs(p) < l)
    fa = np.array([0.20, 0.45, 0.18]) * (0.65 + r.random() * 0.75) + (np.array([0.10, 0.08, 0]) * r.random())
    c = np.where(inn[..., None], fa * grau(0.80 + 0.3 * (q / l + 0.3)) * grau(np.where(np.abs(q) < 1.0, 1.25, 1)), c)
png("laub", c, 0.3)

# Glatt: einfarbig, fuer Kleinteile
png("glatt", grau(0.95 + (rausch(90, 1.4) - 0.5) * 0.05), 0.45)
print("Flaechen fertig")
