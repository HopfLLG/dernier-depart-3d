"""Baukasten fuer die Raeume: sammelt Flaechen, backt das Licht und schreibt .glb + Lichtbild.

Jede Flaeche hat zwei Texturkoordinaten: UV fuer das scharfe Materialbild (Kacheln in Metern),
UV2 fuer das weiche, gebackene Licht. Die Eckenfarbe traegt den Farbton, ihr Alpha die Nummer des
Materialbilds (+128 = leuchtet selbst). So braucht ein ganzer Raum nur einen Zeichenaufruf.
Koordinaten wie im Spiel: x nach Osten, y nach oben, z nach Sueden (Blender: x, -z, y)."""
import bpy, json, math, os, random, struct, sys, zlib
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pastell import hexfarbe

HIER = os.path.dirname(os.path.abspath(__file__))
ZIEL = os.path.join(os.path.dirname(HIER), "godot", "raeume")
ENTWURF = "entwurf" in sys.argv
FL = json.load(open(os.path.join(HIER, "flaechen.json")))
# Kachelgroesse in Metern
MASS = dict(putz=2, fliesen=1.2, lino=2, holz=1, parkett=1.6, bretter=0.8, beton=4, ziegel=1.2, metall=1.5, stahl=1, karton=1, stoff=0.4, teppich=1, decke=1.2, lamellen=0.8, marmor=1.2, kork=1, laub=0.7, glatt=1)
LAENGS = {"holz", "bretter", "stahl"}
TUERHOEHE = 2.25
LICHTSPANNE = 4.0


def lin(h):
    if not isinstance(h, str):
        return h
    h = hexfarbe(h)
    return tuple((int(h[i:i + 2], 16) / 255) ** 2.2 for i in (1, 3, 5))


def tafel(i, breit=1):
    x, y = (i % 4) / 4, 1 - (i // 4) / 4
    return (x + 0.004, y - 0.246, x + 0.25 * breit - 0.004, y - 0.004)


VIERTEL = [(0, 0.5, 0.5, 1), (0.5, 0.5, 1, 1), (0, 0, 0.5, 0.5), (0.5, 0, 1, 0.5)]


class Raum:
    def __init__(s, name, x0, x1, z0, z1, h, tueren):
        s.name, s.x0, s.x1, s.z0, s.z1, s.h = name, x0, x1, z0, z1, h
        s.V, s.P, s.hindernisse, s.lichter = [], [], [], []
        s.gruppe, s.m = "raum", (0, 0, 0, 0)
        s.tueren = tueren
        s.r = random.Random(name)
        s.fern = 0

    # --- Grundlagen ---
    def bei(s, x=0, z=0, dreh=0, y=0):
        """with r.bei(x, z, grad): alles darin liegt um diesen Punkt"""
        r = s
        class K:
            def __enter__(k): k.alt = r.m; r.m = (x, y, z, math.radians(dreh)); return r
            def __exit__(k, *a): r.m = k.alt
        return K()

    def welt(s, p):
        x, y, z, a = s.m
        c, n = math.cos(a), math.sin(a)
        return (x + p[0] * c + p[2] * n, y + p[1], z - p[0] * n + p[2] * c)

    def poly(s, pkt, S, F, uv=None, glut=0, glatt=False, idx=None):
        """pkt lokal, gegen den Uhrzeigersinn von aussen gesehen (rechte Hand)"""
        if idx is None:
            idx = list(range(len(s.V), len(s.V) + len(pkt)))
            s.V += [s.welt(p) for p in pkt]
        if uv is None:
            a, b, c = np.array(pkt[0]), np.array(pkt[1]), np.array(pkt[-1])
            n = np.abs(np.cross(b - a, c - a))
            g = MASS.get(S, 1)
            if n[1] >= n[0] and n[1] >= n[2]: uv = [(p[0], -p[2]) for p in pkt]
            elif n[0] >= n[2]: uv = [(p[2], p[1]) for p in pkt]
            else: uv = [(p[0], p[1]) for p in pkt]
            if S in LAENGS:
                e = [max(q[k] for q in uv) - min(q[k] for q in uv) for k in (0, 1)]
                if e[1] > e[0]: uv = [(q[1], q[0]) for q in uv]
            uv = [(q[0] / g + s.fern, q[1] / g + s.fern * 0.61) for q in uv]
        s.P.append((idx, uv, lin(F), S, glut, s.gruppe, glatt))

    def flaeche(s, pkt, nach, S, F="#ffffff", uv=None, glut=0):
        """Viereck, das in Richtung nach zeigt"""
        a, b, c = (np.array(pkt[i], float) for i in (0, 1, 2))
        if np.dot(np.cross(b - a, c - a), nach) < 0:
            pkt = pkt[::-1]; uv = uv[::-1] if uv else None
        s.poly(pkt, S, F, uv, glut)

    def k(s, x0, x1, y0, y1, z0, z1, S="glatt", F="#ffffff", fase=0.0, glut=0):
        """Quader, wahlweise mit gebrochenen Kanten"""
        s.fern = s.r.random() if S in ("holz", "bretter", "karton", "metall", "stoff") else 0
        A, B = (x0, y0, z0), (x1, y1, z1)
        m = [(A[i] + B[i]) / 2 for i in range(3)]
        f = min(fase, *[(B[i] - A[i]) / 2.01 for i in range(3)])
        def ecke(v, achse):  # Ecke v (0/1 je Achse), auf der Flaeche senkrecht zu achse
            return tuple((A, B)[v[i]][i] + (0 if i == achse or not f else (f if v[i] == 0 else -f)) for i in range(3))
        def dazu(p):
            a, b, c = (np.array(q) for q in p[:3])
            if np.dot(np.cross(b - a, c - a), np.mean([np.array(q) for q in p], 0) - m) < 0: p = p[::-1]
            s.poly(p, S, F, None, glut)
        for a in range(3):
            i, j = [q for q in range(3) if q != a]
            for w in (0, 1):
                if a == 1 and w == 0 and y0 <= 0.001 and s.m[1] == 0: continue  # steht auf dem Boden
                vs = []
                for p, q in ((0, 0), (1, 0), (1, 1), (0, 1)):
                    v = [0, 0, 0]; v[a], v[i], v[j] = w, p, q; vs.append(v)
                dazu([ecke(v, a) for v in vs])
        if f:
            for a in range(3):  # Kanten laengs der Achse a
                i, j = [q for q in range(3) if q != a]
                for p in (0, 1):
                    for q in (0, 1):
                        v0, v1 = [0, 0, 0], [0, 0, 0]
                        v0[i] = v1[i] = p; v0[j] = v1[j] = q; v1[a] = 1
                        dazu([ecke(v0, i), ecke(v1, i), ecke(v1, j), ecke(v0, j)])
            for n in range(8):
                v = [n & 1, n >> 1 & 1, n >> 2 & 1]
                dazu([ecke(v, 0), ecke(v, 1), ecke(v, 2)])
        s.fern = 0

    def dreh(s, x, y, z, profil, S="glatt", F="#ffffff", n=16, glut=0, innen=False):
        """Drehkoerper aus [(Radius, Hoehe), ...], von unten nach oben"""
        rmax = max(r for r, _ in profil); st = len(s.V); g = MASS.get(S, 1)
        for r, h in profil:
            s.V += [s.welt((x + r * math.cos(2 * math.pi * i / n), y + h, z + r * math.sin(2 * math.pi * i / n))) for i in range(n)]
        weg = 0
        for j in range(len(profil) - 1):
            (r0, h0), (r1, h1) = profil[j], profil[j + 1]
            w1 = weg + math.hypot(r1 - r0, h1 - h0)
            for i in range(n):
                q = (i + 1) % n
                ix = [st + j * n + i, st + (j + 1) * n + i, st + (j + 1) * n + q, st + j * n + q]
                um = 2 * math.pi * rmax / g
                uv = [(i / n * um, weg / g), (i / n * um, w1 / g), ((i + 1) / n * um, w1 / g), ((i + 1) / n * um, weg / g)]
                if r0 < 1e-6: ix.pop(3); uv.pop(3)
                elif r1 < 1e-6: ix.pop(2); uv.pop(2)
                if innen: ix.reverse(); uv.reverse()
                s.P.append((ix, uv, lin(F), S, glut, s.gruppe, True))
            weg = w1

    def zyl(s, x, z, y0, y1, r, S="glatt", F="#ffffff", n=16, r2=None, glut=0):
        r2 = r if r2 is None else r2
        s.dreh(x, y0, z, ([(0, 0)] if y0 > 0.001 or s.m[1] else []) + [(r, 0), (r2, y1 - y0), (0, y1 - y0)], S, F, n, glut)

    def kugel(s, x, y, z, r, S="glatt", F="#ffffff", n=16, glut=0, hoch=1.0):
        s.dreh(x, y, z, [(r * math.sin(math.pi * i / 8) if 0 < i < 8 else 0, -r * hoch * math.cos(math.pi * i / 8)) for i in range(9)], S, F, n, glut)

    def rohr(s, p, q, r, S="glatt", F="#ffffff", n=8, glut=0):
        a, b = np.array(p, float), np.array(q, float)
        d = b - a; l = np.linalg.norm(d); d /= l
        h = np.cross(d, (0, 1, 0) if abs(d[1]) < 0.9 else (1, 0, 0)); h /= np.linalg.norm(h); w = np.cross(d, h)
        st = len(s.V); g = MASS.get(S, 1)
        for e in (a, b):
            s.V += [s.welt(tuple(e + r * (math.cos(2 * math.pi * i / n) * h + math.sin(2 * math.pi * i / n) * w))) for i in range(n)]
        for i in range(n):
            j = (i + 1) % n; u0, u1 = i / n * 6.283 * r / g, (i + 1) / n * 6.283 * r / g
            s.P.append(([st + i, st + j, st + n + j, st + n + i], [(0, u0), (0, u1), (l / g, u1), (l / g, u0)], lin(F), S, glut, s.gruppe, True))
        for o, rng in ((st, range(n - 1, -1, -1)), (st + n, range(n))):
            s.P.append(([o + i for i in rng], [(math.cos(6.283 * i / n) * r / g, math.sin(6.283 * i / n) * r / g) for i in rng], lin(F), S, glut, s.gruppe, False))

    def bild(s, x, y, z, richtung, b, h, S, rect=(0, 0, 1, 1), F="#ffffff", glut=0):
        """Aufrechtes Bild, Mitte x, y, z; richtung = Blick nach n, s, o, w (dorthin zeigt die Vorderseite)"""
        re, no = {"s": ((1, 0, 0), (0, 0, 1)), "n": ((-1, 0, 0), (0, 0, -1)), "w": ((0, 0, 1), (-1, 0, 0)), "o": ((0, 0, -1), (1, 0, 0))}[richtung]
        p = [(x + re[0] * a * b / 2, y + c * h / 2, z + re[2] * a * b / 2) for a, c in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        u0, v0, u1, v1 = rect
        s.flaeche(p, no, S, F, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)], glut)

    def liegend(s, x, y, z, b, t, S, rect=(0, 0, 1, 1), F="#ffffff", glut=0, unten=False):
        u0, v0, u1, v1 = rect
        s.flaeche([(x - b / 2, y, z + t / 2), (x + b / 2, y, z + t / 2), (x + b / 2, y, z - t / 2), (x - b / 2, y, z - t / 2)], (0, -1 if unten else 1, 0), S, F, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)], glut)

    def licht(s, x, y, z, watt, farbe=(1, 0.86, 0.66), b=0, t=0, ziel=None, r=0.06):
        s.lichter.append((x, y, z, watt, farbe, b, t, ziel, r))

    def sperre(s, x0, x1, z0, z1):
        s.hindernisse.append(dict(x0=round(x0, 2), x1=round(x1, 2), z0=round(z0, 2), z1=round(z1, 2)))

    # --- Waende: seite n, s, w, o; a laeuft an der Wand entlang (x oder z), d in den Raum hinein ---
    def wk(s, seite, a0, a1, y0, y1, d0, d1, S="glatt", F="#ffffff", fase=0.0, glut=0):
        """Quader an der Wand, d ab Wandoberflaeche"""
        d0, d1 = d0 + 0.1, d1 + 0.1
        if seite == "n": s.k(a0, a1, y0, y1, s.z0 + d0, s.z0 + d1, S, F, fase, glut)
        elif seite == "s": s.k(a0, a1, y0, y1, s.z1 - d1, s.z1 - d0, S, F, fase, glut)
        elif seite == "w": s.k(s.x0 + d0, s.x0 + d1, y0, y1, a0, a1, S, F, fase, glut)
        else: s.k(s.x1 - d1, s.x1 - d0, y0, y1, a0, a1, S, F, fase, glut)

    def wb(s, seite, a, y, b, h, S, rect=(0, 0, 1, 1), d=0.012, F="#ffffff", glut=0):
        d += 0.1
        x, z = {"n": (a, s.z0 + d), "s": (a, s.z1 - d), "w": (s.x0 + d, a), "o": (s.x1 - d, a)}[seite]
        s.bild(x, y, z, {"n": "s", "s": "n", "w": "o", "o": "w"}[seite], b, h, S, rect, F, glut)

    def loecher(s, seite):
        l = []
        for t in s.tueren.values():
            auf, bei = (t["z"], t["x"]) if t["mur"] == "x" else (t["x"], t["z"])
            fest = {"n": s.z0, "s": s.z1, "w": s.x0, "o": s.x1}[seite]
            if (t["mur"] == "x") == (seite in "ns") and abs(auf - fest) < 0.01 and (s.x0 if seite in "ns" else s.z0) < bei < (s.x1 if seite in "ns" else s.z1):
                l.append((bei - t["largeur"] / 2, bei + t["largeur"] / 2, 0, TUERHOEHE, t))
        return l

    def waende(s, zonen, extra=(), sockel="#5a4a3b", leiste=None, sockel_h=0.14):
        """zonen = [(y0, y1, Flaeche, Farbe)], extra = [(seite, a0, a1, y0, y1)] fuer weitere Oeffnungen"""
        s.offen = {}
        for q in "nswo":
            a, b = (s.x0, s.x1) if q in "ns" else (s.z0, s.z1)
            L = [l[:4] for l in s.loecher(q)] + [e[1:] for e in extra if e[0] == q]
            s.offen[q] = L
            schnitte = sorted({a, b, *[v for l in L for v in l[:2]]})
            no = {"n": (0, 0, 1), "s": (0, 0, -1), "w": (1, 0, 0), "o": (-1, 0, 0)}[q]
            fest = {"n": s.z0 + 0.1, "s": s.z1 - 0.1, "w": s.x0 + 0.1, "o": s.x1 - 0.1}[q]
            for p, r in zip(schnitte, schnitte[1:]):
                hier = [l for l in L if l[0] < (p + r) / 2 < l[1]]
                for y0, y1, S, F in zonen:
                    ys = sorted({y0, y1, *[v for l in hier for v in l[2:] if y0 < v < y1]})
                    for u, v in zip(ys, ys[1:]):
                        if any(l[2] < (u + v) / 2 < l[3] for l in hier): continue
                        e = [(p, u), (r, u), (r, v), (p, v)]
                        s.flaeche([(x, y, fest) if q in "ns" else (fest, y, x) for x, y in e], no, S, F)
                if not any(l[2] < 0.05 for l in hier):
                    r1 = 0.11 if any(abs(l[0] - r) < 0.01 for l in L) else 0
                    p1 = 0.11 if any(abs(l[1] - p) < 0.01 for l in L) else 0
                    if sockel: s.wk(q, p + p1, r - r1, 0, sockel_h, 0, 0.025, "holz" if leiste else "glatt", sockel)
                    if leiste: s.wk(q, p + p1, r - r1, leiste[0], leiste[0] + 0.07, 0, 0.035, leiste[1], leiste[2], 0.012)

    def tueren_bauen(s, rahmen, blatt, fuellung, griff="#d9b45a"):
        for q in "nswo":
            for a0, a1, _, h, t in s.loecher(q):
                b = 0.11
                for p0, p1 in ((a0 - b, a0 + 0.02), (a1 - 0.02, a1 + b)): s.wk(q, p0, p1, 0, h + b, -0.1, 0.03, "holz", rahmen, 0.01)
                s.wk(q, a0 - b - 0.03, a1 + b + 0.03, h - 0.02, h + b + 0.02, -0.1, 0.045, "holz", rahmen, 0.012)
                m, w = (a0 + a1) / 2, len(t["panneau"]) * 0.135 + 0.3
                s.wk(q, m - w / 2, m + w / 2, h + 0.13, h + 0.41, 0, 0.018, "metall", "#1d3a63", 0.006)
                s.wk(q, m - w / 2 - 0.02, m + w / 2 + 0.02, h + 0.11, h + 0.43, 0, 0.008, "stahl", "#d9b45a")
                s.gruppe = "tuer_" + t["porte"] + "_0"
                if t["largeur"] > 2.5:
                    s.wk(q, a0, a1, 0.005, h, -0.1, -0.06, "lamellen", "#c7d0d6")
                    s.wk(q, a0, a1, 0.005, 0.16, -0.06, -0.045, "tafel_warn", "#ffffff")
                else:
                    n = 2 if t["largeur"] > 1.5 else 1
                    for i in range(n):
                        s.gruppe = "tuer_%s_%d" % (t["porte"], i)
                        l0 = a0 + 0.02 + (a1 - a0 - 0.04) * i / n; l1 = l0 + (a1 - a0 - 0.04) / n
                        s.wk(q, l0 + 0.003, l1 - 0.003, 0.005, h - 0.02, -0.1, -0.075, "holz", blatt)
                        for y0, y1 in ((0.2, 0.92), (1.12, 2.06)):
                            s.wk(q, l0 + 0.12, l1 - 0.12, y0, y1, -0.075, -0.055, "holz", fuellung, 0.018)
                        g = l1 - 0.07 if i == 0 else l0 + 0.07
                        s.wk(q, g - 0.025, g + 0.025, 0.92, 1.14, -0.075, -0.068, "stahl", griff)
                        s.wk(q, min(g, g + (-0.11 if i == 0 else 0.11)), max(g, g + (-0.11 if i == 0 else 0.11)), 1.03, 1.055, -0.04, -0.02, "stahl", griff, 0.006)
                s.gruppe = "raum"

    # --- Backen und Schreiben ---
    def fertig(s, pixel, mitte=0.74, proben=512):
        szene_leeren(96 if ENTWURF else proben)
        if ENTWURF: pixel //= 2
        me = bpy.data.meshes.new(s.name)
        me.from_pydata([(x, -z, y) for x, y, z in s.V], [], [p[0] for p in s.P])
        gr = list(dict.fromkeys(p[5] for p in s.P))
        bild = bpy.data.images.new("licht", pixel, pixel, float_buffer=True)
        for g in gr: me.materials.append(backstoff(g, bild))
        uv = me.uv_layers.new(name="flaeche"); uv2 = me.uv_layers.new(name="licht")
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER"); wurf = me.color_attributes.new("wurf", "FLOAT_COLOR", "CORNER")
        U, C, W = [], [], []
        for p, (ix, u, f, S, glut, g, glatt) in zip(me.polygons, s.P):
            if S == "tafel_warn":
                S = "tafel"; e = max(q[0] for q in u) - min(q[0] for q in u)
                u = [(0.004, 0.02 + 0.2 * (q[1] - min(w[1] for w in u)) / max(1e-6, max(w[1] for w in u) - min(w[1] for w in u))) for q in u]
            nr = FL[S][0] + (128 if glut else 0); mi = FL[S][1:]
            p.material_index = gr.index(g); p.use_smooth = glatt
            for q in u: U += q; C += (*f, nr / 255); W += (*[f[i] * mi[i] for i in range(3)], glut)
        uv.data.foreach_set("uv", U); col.data.foreach_set("color", C); wurf.data.foreach_set("color", W)
        me.validate()
        me.set_sharp_from_angle(angle=math.radians(42))
        o = bpy.data.objects.new(s.name, me); bpy.context.collection.objects.link(o)
        o.select_set(True); bpy.context.view_layer.objects.active = o
        me.uv_layers.active = me.uv_layers["licht"]; me.uv_layers["licht"].active_render = True
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(50), island_margin=0.0, area_weight=0.0, scale_to_bounds=False)
        bpy.ops.uv.average_islands_scale()
        bpy.ops.uv.pack_islands(margin=2.5 / pixel, margin_method="ADD", rotate=True, shape_method="AABB")
        bpy.ops.object.mode_set(mode="OBJECT")
        for l in s.lichter: lampe(*l)
        b = bpy.context.scene.render.bake
        b.margin, b.use_pass_direct, b.use_pass_indirect, b.use_pass_color = 6, True, True, False
        bpy.ops.object.bake(type="DIFFUSE", pass_filter={"DIRECT", "INDIRECT"})
        a = np.empty(pixel * pixel * 4, np.float32); bild.pixels.foreach_get(a)
        a = np.maximum(a.reshape(pixel, pixel, 4)[::-1, :, :3], 0)
        h = a.mean(2); faktor = mitte / np.median(h[h > 0.004])
        # Fuer die Augen: Schatten anheben, Farbstich der Lampen mildern
        h = np.maximum(a.mean(2, keepdims=True), 1e-6)
        a = h + (a - h) * 0.32
        a *= (h * faktor / mitte) ** -0.42
        a = np.sqrt(np.clip(a * faktor / LICHTSPANNE, 0, 1))
        png(os.path.join(ZIEL, s.name + "_licht.png"), a)
        # Namen der Materialien werden zu Objektnamen
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.separate(type="MATERIAL"); bpy.ops.object.mode_set(mode="OBJECT")
        dreiecke = 0
        for q in [q for q in bpy.context.scene.objects if q.type == "MESH"]:
            i = q.data.materials[q.data.polygons[0].material_index].name if len(q.data.materials) > 1 else q.data.materials[0].name
            q.name = q.data.name = i
            q.data.materials.clear()
            q.data.color_attributes.remove(q.data.color_attributes["wurf"])
            q.data.color_attributes.active_color = q.data.color_attributes["Col"]
            q.data.uv_layers.active = q.data.uv_layers["flaeche"]; q.data.uv_layers["flaeche"].active_render = True
            dreiecke += sum(len(p.vertices) - 2 for p in q.data.polygons)
        for l in [l for l in bpy.context.scene.objects if l.type != "MESH"]: bpy.data.objects.remove(l)
        bpy.ops.export_scene.gltf(filepath=os.path.join(ZIEL, s.name + ".glb"), export_format="GLB", export_yup=True, export_apply=True,
                                  export_materials="NONE", export_vertex_color="ACTIVE", export_active_vertex_color_when_no_material=True, export_animations=False)
        print("RAUM", s.name, "Dreiecke", dreiecke, "Flaechen", len(s.P), "Belichtung", round(float(faktor), 3), "Gruppen", gr)
        # mittlere Lichtfarbe fuer die Figuren
        t = (a.reshape(-1, 3) ** 2 * LICHTSPANNE); t = t[h.reshape(-1) > 0.004].mean(0)
        return s.hindernisse, [round(float(v), 3) for v in t]


def szene_leeren(proben):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    c = bpy.context.scene
    c.render.engine = "CYCLES"
    c.cycles.samples, c.cycles.max_bounces, c.cycles.diffuse_bounces, c.cycles.sample_clamp_indirect = proben, 6, 6, 3
    c.cycles.use_denoising = True
    try:
        p = bpy.context.preferences.addons["cycles"].preferences
        p.compute_device_type = "METAL"; p.get_devices()
        for d in p.devices: d.use = True
        c.cycles.device = "GPU"
    except Exception as e:
        print("CPU:", e)
    w = bpy.data.worlds.new("W"); w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.0
    c.world = w


def backstoff(name, bild):
    m = bpy.data.materials.new(name); m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = next(x for x in n if x.type == "BSDF_PRINCIPLED")
    b.inputs["Roughness"].default_value = 1; b.inputs["Specular IOR Level"].default_value = 0
    a = n.new("ShaderNodeAttribute"); a.attribute_name = "wurf"
    l.new(a.outputs["Color"], b.inputs["Base Color"]); l.new(a.outputs["Color"], b.inputs["Emission Color"]); l.new(a.outputs["Alpha"], b.inputs["Emission Strength"])
    t = n.new("ShaderNodeTexImage"); t.image = bild; n.active = t
    return m


def lampe(x, y, z, watt, farbe, b, t, ziel, r):
    from mathutils import Vector
    d = bpy.data.lights.new("l", "AREA" if b else "POINT")
    d.energy, d.color = watt, farbe
    if b: d.shape, d.size, d.size_y = "RECTANGLE", b, t
    else: d.shadow_soft_size = r
    o = bpy.data.objects.new("l", d); o.location = (x, -z, y)
    if b:
        q = ziel or (x, 0, z)
        o.rotation_euler = (Vector((q[0], -q[2], q[1])) - o.location).to_track_quat("-Z", "Y").to_euler() if ziel else (0, 0, 0)
    bpy.context.collection.objects.link(o)


def png(datei, a):
    h, b = a.shape[:2]
    # leichtes Rauschen gegen Farbstufen
    a = np.clip(a * 255 + np.random.default_rng(1).random(a.shape), 0, 255).astype(np.uint8)
    roh = b"".join(b"\0" + z.tobytes() for z in a)
    t = lambda k, d: struct.pack(">I", len(d)) + k + d + struct.pack(">I", zlib.crc32(k + d))
    open(datei, "wb").write(b"\x89PNG\r\n\x1a\n" + t(b"IHDR", struct.pack(">IIBBBBB", b, h, 8, 2, 0, 0, 0)) + t(b"IDAT", zlib.compress(roh, 6)) + t(b"IEND", b""))
