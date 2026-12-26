"""Rechnet Raumklaenge (nahtlose Schleifen) und kleine Signale nach godot/ton.
Aufruf: blender -b -P blender/toene.py   (Blender nur wegen numpy)"""
import math, os, struct, wave
import numpy as np
Z = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "godot", "ton")
R = 22050
r = np.random.default_rng(7)


def schreibe(name, a, spitze):
    a = a / (np.abs(a).max() + 1e-9) * spitze
    with wave.open(os.path.join(Z, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((a * 32767).astype("<i2").tobytes())


def rauschen(sek, tief, hoch, steil=1.0):
    """Rauschen im Band tief..hoch Hz. Im Frequenzraum gebaut, daher ohne Naht wiederholbar."""
    n = int(sek * R); f = np.fft.rfftfreq(n, 1 / R); s = np.fft.rfft(r.standard_normal(n))
    g = 1 / (1 + (tief / np.maximum(f, 1e-3)) ** 4) / (1 + (f / hoch) ** 4) / np.maximum(f, 20) ** (steil / 2)
    a = np.fft.irfft(s * g, n); return a / a.std()


def ton(sek, hz, schleife=True):
    t = np.arange(int(sek * R)) / R
    if schleife: hz = round(hz * sek) / sek
    return np.sin(2 * np.pi * hz * t)


def dazu(a, b, sek):
    """b ab Sekunde sek in die Schleife a mischen, ueber das Ende hinaus wieder vorn"""
    i = (np.arange(len(b)) + int(sek * R)) % len(a); np.add.at(a, i, b)


def klang(hz, dauer, laut=1.0, an=0.004, rutsch=1.0):
    t = np.arange(int(dauer * R)) / R; f = hz * rutsch ** (t / dauer)
    return laut * np.sin(2 * np.pi * np.cumsum(f) / R) * np.minimum(1, t / an) * np.exp(-t / dauer * 5)


def tick(hz, laut):
    t = np.arange(int(0.03 * R)) / R
    return laut * (np.sin(2 * np.pi * hz * t) + 0.5 * r.standard_normal(len(t))) * np.exp(-t * 260)


L = 12.0
# Flur: Lueftung und leises Netzbrummen
a = rauschen(L, 60, 420) * 0.5 + 0.10 * ton(L, 100) + 0.05 * ton(L, 200) + 0.03 * ton(L, 300); schreibe("ort_couloir", a, 0.5)
# Werkstatt: ruhig, Wanduhr, ab und zu knackt das Holz
a = rauschen(L, 80, 300) * 0.05
for i in range(12): dazu(a, tick(2300 if i % 2 else 1900, 0.5), i)
for s in (3.4, 8.7): dazu(a, tick(420, 0.35), s)
schreibe("ort_atelier", a, 0.32)
# Ueberwachung: Rechnerluefter, feines Pfeifen, Meldeton
a = rauschen(L, 180, 900, 0.8) * 0.5 * (1 + 0.08 * ton(L, 0.5)) + 0.05 * ton(L, 1180)
for s in (2.0, 7.5): dazu(a, klang(1250, 0.10, 0.5), s); dazu(a, klang(1560, 0.10, 0.4), s + 0.13)
schreibe("ort_surveillance", a, 0.5)


def regen(dichte, nah):
    a = rauschen(L, 500, 5200, 0.6) * 0.30 * (1 + 0.12 * ton(L, 0.25)) + rauschen(L, 60, 260) * 0.12
    for _ in range(int(dichte * L)):
        dazu(a, klang(r.uniform(900, 3400), r.uniform(0.012, 0.05), r.uniform(0.1, 1.0) ** 2 * nah, 0.001, r.uniform(1.0, 1.5)), r.uniform(0, L))
    return a
schreibe("ort_nord", regen(22, 0.9), 0.4)
# Rampe: starker Regen aufs Blechdach, Motor des Lastwagens
a = regen(70, 1.5) + rauschen(L, 150, 700) * 0.12
m = sum(k * ton(L, h) for h, k in ((27, 0.5), (54, 0.4), (81, 0.22), (135, 0.10))) * (1 + 0.25 * ton(L, 13.5)); schreibe("ort_quai", a + m * 0.35, 0.6)
# Transportbuero: Heizkoerper und Uhr
a = rauschen(L, 90, 500) * 0.10
for i in range(12): dazu(a, tick(2700, 0.35), i + 0.4)
schreibe("ort_transport", a, 0.34)


def signal(name, teile, dauer, spitze=0.5):
    a = np.zeros(int(dauer * R))
    for b, s in teile: i = int(s * R); n = min(len(b), len(a) - i); a[i:i + n] += b[:n]
    schreibe(name, a, spitze)
signal("klick", [(klang(720, 0.06, 1), 0)], 0.09, 0.25)
signal("richtig", [(klang(659, 0.5), 0), (klang(988, 0.7, 0.8), 0.09), (klang(1318, 0.8, 0.35), 0.18)], 1.0, 0.4)
signal("hilfe", [(klang(440, 0.4, 1, 0.01, 0.88), 0), (klang(392, 0.5, 0.7, 0.01, 0.94), 0.14)], 0.7, 0.35)
def strich(d): n = int(d * R); return rauschen(d, 1800, 6500, 0.4) * np.sin(np.linspace(0, math.pi, n)) ** 0.7 * 0.25
signal("notiz", [(strich(0.14), 0), (strich(0.09), 0.17), (strich(0.20), 0.28)], 0.55, 0.35)
signal("nehmen", [(klang(520, 0.25), 0), (klang(780, 0.35, 0.8), 0.07), (tick(1500, 0.8), 0)], 0.45, 0.35)
# Akkuschrauber: vier kurze Laeufe
def motor(d): t = np.arange(int(d * R)) / R; f = 210 + 190 * np.minimum(1, t / 0.08); p = 2 * np.pi * np.cumsum(f) / R; return (np.sign(np.sin(p)) * 0.25 + np.sin(2 * p) * 0.4 + 0.25 * r.standard_normal(len(t))) * np.minimum(1, np.minimum(t, d - t) / 0.03)
signal("schrauber", [(motor(0.24), 0.05), (motor(0.24), 0.38), (motor(0.24), 0.70), (motor(0.26), 1.02)], 1.35, 0.3)
# Museum: grosser stiller Saal. Alarm: weiche Zweitonfolge, kein Schrillen
a = rauschen(L, 50, 260) * 0.12 + rauschen(L, 300, 900) * 0.02
for s in (2.2, 6.9, 9.8): dazu(a, tick(500, 0.12), s)
schreibe("ort_saal", a, 0.25)
def huepf(hz, d): t = np.arange(int(d * R)) / R; return (np.sin(2 * np.pi * hz * t) + 0.25 * np.sin(4 * np.pi * hz * t)) * np.minimum(1, np.minimum(t, d - t) / 0.02)
signal("alarm", [(huepf(740 if i % 2 == 0 else 587, 0.34), i * 0.36) for i in range(14)], 5.1, 0.35)
print("Toene fertig")
