#!/usr/bin/env python3
"""Erzeugt godot/schrift/leer.ttf: eine Schrift mit einem einzigen, leeren Zeichen (U+2800).

Godot bricht Zeilen auch an geschuetzten Leerzeichen um. Fuer franzoesische Satzzeichen („Quoi ?“)
nimmt die Oberflaeche deshalb dieses Zeichen: Es sieht aus wie ein Leerzeichen und haelt zusammen."""
import os, struct as s
P = s.pack
def tab(*g): return P(">" + "".join(f for f, _ in g), *[w for _, w in g])
BREIT = 230
head = P(">IIIIHHqqhhhhHHhhh", 0x10000, 0x10000, 0, 0x5F0F3CF5, 0, 1000, 0, 0, 0, 0, 0, 0, 0, 8, 2, 0, 0)
hhea = P(">IhhhHhhhhhhhhhhhH", 0x10000, 800, -200, 0, BREIT, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 2)
maxp = P(">I14H", 0x10000, 2, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0)
hmtx = P(">HhHh", BREIT, 0, BREIT, 0)
sub = P(">HHHHHHH", 4, 32, 0, 4, 4, 1, 0) + P(">HHHHHhhHH", 0x2800, 0xFFFF, 0, 0x2800, 0xFFFF, 1 - 0x2800, 1, 0, 0)
cmap = P(">HHHHI", 0, 1, 3, 1, 12) + sub
os2 = P(">HhHHHhhhhhhhhhhh10sIIII4sHHHhhhHHII", 3, BREIT, 400, 5, 0, *([0] * 11), b"\0" * 10, 0, 0, 0, 0, b"LEER", 64, 0x2800, 0x2800, 800, -200, 0, 800, 200, 0, 0) + P(">hhHHH", 0, 0, 0, 32, 0)
namen = [(1, "Leer"), (2, "Regular"), (4, "Leer"), (6, "Leer")]
dat = b"".join(n.encode("utf-16-be") for _, n in namen); recs = b""; o = 0
for i, n in namen:
    l = len(n) * 2; recs += P(">6H", 3, 1, 0x409, i, l, o); o += l
name = P(">HHH", 0, len(namen), 6 + 12 * len(namen)) + recs + dat
post = P(">IIhhIIIII", 0x30000, 0, 0, 0, 0, 0, 0, 0, 0)
T = {b"OS/2": os2, b"cmap": cmap, b"glyf": b"\0" * 4, b"head": head, b"hhea": hhea, b"hmtx": hmtx, b"loca": P(">HHH", 0, 0, 0), b"maxp": maxp, b"name": name, b"post": post}
def summe(d): d += b"\0" * (-len(d) % 4); return sum(s.unpack(f">{len(d) // 4}I", d)) & 0xFFFFFFFF
kopf = P(">IHHHH", 0x10000, len(T), 128, 3, len(T) * 16 - 128); koerper = b""; ab = 12 + 16 * len(T)
for t, d in sorted(T.items()):
    kopf += t + P(">III", summe(d), ab + len(koerper), len(d)); koerper += d + b"\0" * (-len(d) % 4)
open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "schrift", "leer.ttf"), "wb").write(kopf + koerper)
