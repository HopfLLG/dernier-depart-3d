"""Baut Testraum und Kapitelraum, backt das Licht mit Cycles und schreibt .glb + Texturen.
Aufruf: blender -b -P blender/raeume.py -- [entwurf] [nur-kapitel]
Koordinaten wie im Spiel: x nach Osten, z nach Sueden, y nach oben (Blender: x, -z, y)."""
import bpy, math, os, sys, random
import numpy as np

HIER = os.path.dirname(os.path.abspath(__file__))
GODOT = os.path.join(os.path.dirname(HIER), "godot")
ENTWURF = "entwurf" in sys.argv
PROBEN = 48 if ENTWURF else 768


def leeren():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.samples = PROBEN
    s.cycles.max_bounces = 8
    s.cycles.sample_clamp_indirect = 4
    try:
        p = bpy.context.preferences.addons["cycles"].preferences
        p.compute_device_type = "METAL"
        p.get_devices()
        for d in p.devices:
            d.use = True
        s.cycles.device = "GPU"
    except Exception as e:  # ohne Grafikkarte rechnet Cycles auf dem Prozessor
        print("CPU:", e)
    w = bpy.data.worlds.new("W")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.35, 0.45, 0.7, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.0
    s.world = w


def stoff(name, farbe, farbe2=None, massstab=4.0, streck=(1, 1, 1), leuchten=0.0, muster="noise"):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = next(x for x in n if x.type == "BSDF_PRINCIPLED")
    b.inputs["Roughness"].default_value = 0.9
    b.inputs["Base Color"].default_value = (*farbe, 1)
    if leuchten:
        b.inputs["Emission Color"].default_value = (*farbe, 1)
        b.inputs["Emission Strength"].default_value = leuchten
    if farbe2:
        k = n.new("ShaderNodeTexCoord")
        v = n.new("ShaderNodeMapping")
        v.inputs["Scale"].default_value = streck
        l.new(k.outputs["Object"], v.inputs[0])
        r = n.new("ShaderNodeValToRGB")
        r.color_ramp.elements[0].color = (*farbe, 1)
        r.color_ramp.elements[1].color = (*farbe2, 1)
        if muster == "noise":
            t = n.new("ShaderNodeTexNoise")
            t.inputs["Detail"].default_value = 6
            r.color_ramp.elements[0].position = 0.35
            r.color_ramp.elements[1].position = 0.65
        else:
            t = n.new("ShaderNodeTexChecker")
        t.inputs["Scale"].default_value = massstab
        l.new(v.outputs[0], t.inputs["Vector"])
        l.new(t.outputs["Fac"] if "Fac" in t.outputs else t.outputs[0], r.inputs[0])
        l.new(r.outputs[0], b.inputs["Base Color"])
    return m


def fertig(o, mat, gruppe="statisch"):
    o.data.materials.append(mat)
    g = o.vertex_groups.new(name=gruppe)
    g.add(range(len(o.data.vertices)), 1.0, "REPLACE")
    return o


def kasten(x0, x1, y0, y1, z0, z1, mat, fase=0.0, dreh=0.0, gruppe="statisch"):
    bpy.ops.mesh.primitive_cube_add(size=1, location=((x0 + x1) / 2, -(z0 + z1) / 2, (y0 + y1) / 2), rotation=(0, 0, dreh))
    o = bpy.context.object
    o.scale = (x1 - x0, z1 - z0, y1 - y0)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if fase:
        f = o.modifiers.new("f", "BEVEL")
        f.width, f.segments = fase, 2
        bpy.ops.object.modifier_apply(modifier="f")
    return fertig(o, mat, gruppe)


def rohr(p, q, r, mat, ecken=14):
    from mathutils import Vector
    a, b = Vector((p[0], -p[2], p[1])), Vector((q[0], -q[2], q[1]))
    d = b - a
    bpy.ops.mesh.primitive_cylinder_add(vertices=ecken, radius=r, depth=d.length, location=(a + b) / 2)
    o = bpy.context.object
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = d.to_track_quat("Z", "Y")
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    bpy.ops.object.shade_smooth_by_angle()
    return fertig(o, mat)


def flaeche(ecken, mat, gruppe="statisch"):
    """Ebene aus vier Ecken im Uhrzeigersinn, von innen gesehen"""
    me = bpy.data.meshes.new("f")
    me.from_pydata([(x, -z, y) for x, y, z in ecken], [], [(0, 1, 2, 3)])
    o = bpy.data.objects.new("f", me)
    bpy.context.collection.objects.link(o)
    return fertig(o, mat, gruppe)


def bogen(x, z0, z1, hoch, scheitel, dicke, breite, mat, n=18):
    """Gewoelberippe quer durch den Raum"""
    me = bpy.data.meshes.new("bogen")
    v, f = [], []
    mz, rz = (z0 + z1) / 2, (z1 - z0) / 2
    for i in range(n + 1):
        a = math.pi * i / n
        z, y = mz - rz * math.cos(a), hoch + (scheitel - hoch) * math.sin(a)
        for xx in (x - breite / 2, x + breite / 2):
            v += [(xx, -z, y), (xx, -(mz - (rz - dicke) * math.cos(a)), hoch + (scheitel - dicke - hoch) * math.sin(a))]
    for i in range(n):
        a, b = i * 4, i * 4 + 4
        f += [(a, b, b + 1, a + 1), (a + 2, a + 3, b + 3, b + 2), (a + 1, b + 1, b + 3, a + 3)]
    me.from_pydata(v, [], f)
    o = bpy.data.objects.new("bogen", me)
    bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    return fertig(o, mat)


def gewoelbe(x0, x1, z0, z1, hoch, scheitel, mat, n=20):
    me = bpy.data.meshes.new("g")
    mz, rz = (z0 + z1) / 2, (z1 - z0) / 2
    p = [(mz - rz * math.cos(math.pi * i / n), hoch + (scheitel - hoch) * math.sin(math.pi * i / n)) for i in range(n + 1)]
    v = [(x, -z, y) for z, y in p for x in (x0, x1)]
    f = [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(n)]
    # Stirnseiten ueber der Wandhoehe
    f += [tuple(2 * i for i in range(n + 1)), tuple(2 * i + 1 for i in reversed(range(n + 1)))]
    me.from_pydata(v, [], f)
    o = bpy.data.objects.new("g", me)
    bpy.context.collection.objects.link(o)
    for q in me.polygons[:n]:
        q.use_smooth = True
    return fertig(o, mat)


def licht(x, y, z, watt, groesse, farbe=(1, 0.72, 0.42)):
    d = bpy.data.lights.new("l", "POINT")
    d.energy, d.color, d.shadow_soft_size = watt, farbe, groesse
    o = bpy.data.objects.new("l", d)
    o.location = (x, -z, y)
    bpy.context.collection.objects.link(o)


def flaechenlicht(x, y, z, watt, bx, bz, farbe, ziel):
    from mathutils import Vector
    d = bpy.data.lights.new("a", "AREA")
    d.shape, d.size, d.size_y, d.energy, d.color = "RECTANGLE", bx, bz, watt, farbe
    o = bpy.data.objects.new("a", d)
    o.location = (x, -z, y)
    o.rotation_euler = (Vector((ziel[0], -ziel[2], ziel[1])) - o.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(o)


def backen(o, groesse, datei, uv_neu=True):
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    if uv_neu:
        while o.data.uv_layers:
            o.data.uv_layers.remove(o.data.uv_layers[0])
        o.data.uv_layers.new(name="UVMap")
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.003, area_weight=0.0, scale_to_bounds=False)
        bpy.ops.uv.average_islands_scale()
        bpy.ops.uv.pack_islands(margin=0.003, rotate=True)
        bpy.ops.object.mode_set(mode="OBJECT")
    bild = bpy.data.images.new(datei, groesse, groesse, float_buffer=True)
    for m in o.data.materials:
        k = m.node_tree.nodes.new("ShaderNodeTexImage")
        k.image = bild
        m.node_tree.nodes.active = k
    b = bpy.context.scene.render.bake
    b.use_pass_glossy = b.use_pass_transmission = False
    b.margin = 10
    bpy.ops.object.bake(type="COMBINED")
    a = np.empty(groesse * groesse * 4, dtype=np.float32)
    bild.pixels.foreach_get(a)
    a = a.reshape(-1, 4)
    rgb = np.maximum(a[:, :3], 0)
    # weiche Lichter: ueber 0,6 sanft auslaufen lassen, Farbton bleibt
    hell = rgb.max(axis=1, keepdims=True) + 1e-6
    neu = np.where(hell < 0.6, hell, 0.6 + 0.4 * (1 - np.exp(-(hell - 0.6) / 0.4)))
    rgb = rgb * neu / hell
    srgb = np.where(rgb <= 0.0031308, rgb * 12.92, 1.055 * np.power(np.maximum(rgb, 1e-8), 1 / 2.4) - 0.055)
    aus = bpy.data.images.new("aus", groesse, groesse)
    aus.pixels.foreach_set(np.concatenate([srgb, np.ones((len(srgb), 1), np.float32)], 1).astype(np.float32).ravel())
    aus.filepath_raw, aus.file_format = datei, "PNG"
    aus.save()
    print("gebacken", os.path.basename(datei), "mittlere Helligkeit", round(float(srgb.mean()), 3))


def abschliessen(ordner, name, atlas, atlas_boden):
    """Alles verbinden, backen, nach Gruppen trennen, als .glb schreiben"""
    netze = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.name != "boden"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in netze:
        o.select_set(True)
    bpy.context.view_layer.objects.active = netze[0]
    bpy.ops.object.join()
    raum = bpy.context.object
    raum.name = "raum"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    backen(raum, atlas, os.path.join(ordner, name + "_licht.png"))
    boden = bpy.data.objects["boden"]
    backen(boden, atlas_boden, os.path.join(ordner, name + "_boden.png"), uv_neu=False)

    if "tuer" in raum.vertex_groups:
        gi = raum.vertex_groups["tuer"].index
        bpy.ops.object.select_all(action="DESELECT")
        raum.select_set(True)
        bpy.context.view_layer.objects.active = raum
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_mode(type="VERT")
        bpy.ops.mesh.select_all(action="DESELECT")
        bpy.ops.object.mode_set(mode="OBJECT")
        for v in raum.data.vertices:
            v.select = any(g.group == gi for g in v.groups)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.separate(type="SELECTED")
        bpy.ops.object.mode_set(mode="OBJECT")
        t = next(o for o in bpy.context.selected_objects if o != raum)
        t.name = "tuer"
    leer = bpy.data.materials.new("gebacken")
    for o in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
        o.vertex_groups.clear()
        o.data.materials.clear()
        o.data.materials.append(leer)
        o.data.name = o.name
        for p in o.data.polygons:
            p.material_index = 0
    dreiecke = sum(len(p.vertices) - 2 for o in bpy.context.scene.objects if o.type == "MESH" for p in o.data.polygons)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(ordner, name + ".glb"), export_format="GLB", export_yup=True,
                              export_apply=True, export_lights=False, export_cameras=False, export_animations=False)
    print(name, "Dreiecke", dreiecke)


def boden(x0, x1, z0, z1, mat):
    o = flaeche([(x0, 0, z0), (x0, 0, z1), (x1, 0, z1), (x1, 0, z0)], mat)
    o.name = "boden"
    u = o.data.uv_layers.new(name="UVMap")
    for i, c in enumerate([(0, 1), (0, 0), (1, 0), (1, 1)]):
        u.data[i].uv = c
    return o


def waende(x0, x1, z0, z1, h, oben, unten, leiste, tuer_ost=None, tuer_west=None):
    """Waende mit Sockel. tuer_* = (Mitte z, Breite, Hoehe)"""
    def stueck(fest, a, b, y0, y1, seite, mat):
        if seite == "n":
            flaeche([(a, y0, fest), (b, y0, fest), (b, y1, fest), (a, y1, fest)], mat)
        elif seite == "s":
            flaeche([(b, y0, fest), (a, y0, fest), (a, y1, fest), (b, y1, fest)], mat)
        elif seite == "o":
            flaeche([(fest, y0, a), (fest, y0, b), (fest, y1, b), (fest, y1, a)], mat)
        else:
            flaeche([(fest, y0, b), (fest, y0, a), (fest, y1, a), (fest, y1, b)], mat)
    s = 1.15
    for seite, fest, a, b, t in (("n", z0, x0, x1, None), ("s", z1, x0, x1, None), ("o", x1, z0, z1, tuer_ost), ("w", x0, z0, z1, tuer_west)):
        teile = [(a, b, 0)] if not t else [(a, t[0] - t[1] / 2, 0), (t[0] + t[1] / 2, b, 0)]
        for p, q, _ in teile:
            stueck(fest, p, q, 0, s, seite, unten)
            stueck(fest, p, q, s, h, seite, oben)
            d = 0.035
            for y0, y1, dd in ((0, 0.14, 0.03), (s - 0.03, s + 0.05, d)):
                if seite == "n": kasten(p, q, y0, y1, fest, fest + dd, leiste)
                elif seite == "s": kasten(p, q, y0, y1, fest - dd, fest, leiste)
                elif seite == "o": kasten(fest - dd, fest, y0, y1, p, q, leiste)
                else: kasten(fest, fest + dd, y0, y1, p, q, leiste)
        if t:
            stueck(fest, t[0] - t[1] / 2, t[0] + t[1] / 2, t[2], h, seite, oben)


def kiste(x, z, b, h, t, dreh, holz, holz2):
    kasten(x - b / 2, x + b / 2, 0.04, h, z - t / 2, z + t / 2, holz, dreh=dreh)
    c, s = math.cos(dreh), math.sin(dreh)
    def teil(x0, x1, y0, y1, z0, z1):
        mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
        px, pz = x + mx * c + mz * s, z - mx * s + mz * c
        bx, bz = (x1 - x0) / 2, (z1 - z0) / 2
        kasten(px - bx, px + bx, y0, y1, pz - bz, pz + bz, holz2, 0.006, dreh)
    for zz in (-t / 2 - 0.012, t / 2 + 0.012):
        for xx in (-b / 2 + 0.05, b / 2 - 0.05):
            teil(xx - 0.05, xx + 0.05, 0, h + 0.02, zz - 0.014, zz + 0.014)
        for yy in (0.08, h - 0.05):
            teil(-b / 2 + 0.1, b / 2 - 0.1, yy - 0.05, yy + 0.05, zz - 0.012, zz + 0.012)
    teil(-b / 2 - 0.01, b / 2 + 0.01, h, h + 0.03, -t / 2 - 0.01, t / 2 + 0.01)


def leuchte(x, y, z, eisen, glas, watt=95, wand=None):
    if wand is None:
        rohr((x, y + 0.2, z), (x, y + 0.9, z), 0.012, eisen, 8)
        bpy.ops.mesh.primitive_cone_add(vertices=28, radius1=0.26, radius2=0.05, depth=0.2, end_fill_type="NOTHING", location=(x, -z, y + 0.12))
        o = bpy.context.object
        d = o.modifiers.new("d", "SOLIDIFY"); d.thickness = 0.012
        bpy.ops.object.modifier_apply(modifier="d")
        bpy.ops.object.shade_smooth_by_angle()
        fertig(o, eisen)
    else:
        rohr((x, y - 0.1, wand), (x, y - 0.1, z), 0.014, eisen, 8)
        rohr((x, y - 0.12, z), (x, y - 0.07, z), 0.07, eisen)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=0.075, location=(x, -z, y + 0.02))
    o = bpy.context.object
    bpy.ops.object.shade_smooth()
    o.visible_shadow = False
    fertig(o, glas)
    licht(x, y - 0.06, z, watt, 0.09)


def testraum():
    leeren()
    putz = stoff("putz", (0.62, 0.47, 0.30), (0.74, 0.60, 0.42), 2.2)
    sockel = stoff("sockel", (0.07, 0.15, 0.14), (0.10, 0.20, 0.18), 3)
    leiste = stoff("leiste", (0.22, 0.10, 0.045), (0.30, 0.15, 0.07), 5, (0.3, 3, 3))
    stein = stoff("stein", (0.50, 0.40, 0.29), (0.64, 0.53, 0.40), 5)
    holz = stoff("holz", (0.42, 0.23, 0.10), (0.58, 0.35, 0.17), 4, (1, 1, 9))
    holz2 = stoff("holz2", (0.33, 0.17, 0.07), (0.46, 0.26, 0.12), 6, (1, 1, 5))
    eisen = stoff("eisen", (0.04, 0.045, 0.05))
    messing = stoff("messing", (0.62, 0.36, 0.10), (0.42, 0.22, 0.07), 7)
    glas = stoff("glas", (1, 0.78, 0.48), leuchten=5)
    stoffrot = stoff("samt", (0.33, 0.035, 0.03), (0.42, 0.06, 0.045), 8)
    fliesen = stoff("fliesen", (0.55, 0.46, 0.35), (0.20, 0.13, 0.09), 1.0, (2, 2, 2), muster="checker")
    X, Z, H = 12, 7, 2.7
    boden(0, X, 0, Z, fliesen)
    waende(0, X, 0, Z, H, putz, sockel, leiste, tuer_ost=(3.5, 1.5, 2.3))
    gewoelbe(0, X, 0, Z, H, 4.0, putz)
    for x in (0.25, 3, 6, 9, 11.75):
        bogen(x, 0, Z, H, 4.0, 0.2, 0.42, stein)
        for z0, z1 in ((0, 0.2), (Z - 0.2, Z)):
            kasten(x - 0.21, x + 0.21, 0, H, z0, z1, stein, 0.02)
            zz0, zz1 = (0, 0.28) if z0 == 0 else (Z - 0.28, Z)
            kasten(x - 0.28, x + 0.28, H - 0.12, H + 0.04, zz0, zz1, stein, 0.03)
            kasten(x - 0.27, x + 0.27, 0, 0.22, zz0, zz1, stein, 0.03)
    # Tuer zum Kapitelraum
    for z0, z1 in ((2.6, 2.75), (4.25, 4.4)):
        kasten(X - 0.09, X + 0.12, 0, 2.42, z0, z1, leiste, 0.012)
    kasten(X - 0.09, X + 0.12, 2.3, 2.45, 2.6, 4.4, leiste, 0.012)
    kasten(X + 0.0, X + 0.07, 0.01, 2.3, 2.75, 4.25, holz2, gruppe="tuer")
    for y0, y1 in ((0.2, 0.95), (1.12, 2.1)):
        for z0, z1 in ((2.9, 3.42), (3.58, 4.1)):
            kasten(X - 0.025, X + 0.0, y0, y1, z0, z1, holz, 0.02, gruppe="tuer")
    kasten(X - 0.06, X, 1.0, 1.06, 2.82, 2.94, messing, 0.01, gruppe="tuer")
    # Kisten, Bank, Staffelei, Rohre
    kiste(1.5, 1.0, 1.3, 1.0, 0.55, 0.06, holz, holz2)
    kiste(1.35, 6.05, 1.0, 0.75, 0.8, -0.2, holz, holz2)
    kiste(7.5, 0.85, 1.5, 1.35, 0.4, -0.03, holz, holz2)
    kasten(4.0, 5.2, 0.4, 0.5, 6.1, 6.55, stoffrot, 0.04)
    for x in (4.08, 5.06):
        for z in (6.15, 6.45):
            kasten(x, x + 0.06, 0, 0.42, z, z + 0.06, holz2)
    for a, b in (((4.05, 0, 1.0), (4.42, 1.9, 0.55)), ((4.95, 0, 1.0), (4.58, 1.9, 0.55)), ((4.5, 0, 0.3), (4.5, 1.85, 0.52))):
        rohr(a, b, 0.022, holz2, 8)
    kasten(4.0, 5.0, 0.72, 0.76, 0.72, 0.9, holz2)
    rahmen = [(3.95, 5.05, 0.77, 0.86), (3.95, 5.05, 1.61, 1.70), (3.95, 4.04, 0.86, 1.61), (4.96, 5.05, 0.86, 1.61)]
    for x0, x1, y0, y1 in rahmen:
        kasten(x0, x1, y0, y1, 0.74, 0.80, messing, 0.012)
    leinwand = stoff("leinwand", (0.10, 0.18, 0.24), (0.62, 0.36, 0.16), 2.4, (1, 1, 2.2))
    kasten(4.03, 4.97, 0.85, 1.62, 0.75, 0.765, leinwand)
    for y in (2.45, 2.32):
        rohr((0.0, y, 6.9), (12, y, 6.9), 0.035, messing)
    for x, z in ((1.6, 3.5), (4.5, 3.5), (7.5, 3.5), (10.5, 3.5)):
        leuchte(x, 2.55, z, eisen, glas, 60)
    leuchte(4.5, 2.2, 6.6, eisen, glas, 22, wand=7)
    leuchte(10.5, 2.0, 0.35, eisen, glas, 26, wand=0)
    flaechenlicht(6, 3.6, 3.5, 60, 9, 3, (1, 0.83, 0.65), (6, 0, 3.5))
    abschliessen(os.path.join(GODOT, "modelle"), "testraum", 512 if ENTWURF else 2048, 512 if ENTWURF else 1024)


def kapitelraum():
    """Liegt oestlich der Tuer. Eigenes Paket, damit das Nachladen geprueft wird."""
    leeren()
    putz = stoff("putz", (0.20, 0.27, 0.36), (0.28, 0.36, 0.46), 2)
    sockel = stoff("sockel", (0.09, 0.10, 0.15), (0.13, 0.15, 0.21), 3)
    leiste = stoff("leiste", (0.30, 0.22, 0.13))
    stein = stoff("stein", (0.55, 0.52, 0.47), (0.72, 0.69, 0.63), 5)
    holz = stoff("holz", (0.42, 0.23, 0.10), (0.58, 0.35, 0.17), 4, (1, 1, 9))
    holz2 = stoff("holz2", (0.33, 0.17, 0.07), (0.46, 0.26, 0.12), 6, (1, 1, 5))
    eisen = stoff("eisen", (0.04, 0.045, 0.05))
    glas = stoff("glas", (1, 0.78, 0.48), leuchten=5)
    fliesen = stoff("fliesen", (0.38, 0.40, 0.43), (0.14, 0.16, 0.20), 1.0, (2, 2, 2), muster="checker")
    x0, x1, z0, z1, H = 12.12, 18.12, 0.5, 6.5, 3.0
    boden(x0, x1, z0, z1, fliesen)
    waende(x0, x1, z0, z1, H, putz, sockel, leiste, tuer_west=(3.5, 1.5, 2.3))
    gewoelbe(x0, x1, z0, z1, H, 4.2, putz)
    # Tuerlaibung und Schwelle zum Testraum, bekommen hier ihr Licht
    kasten(11.985, 12.15, 0, 2.3, 2.70, 2.765, leiste)
    kasten(11.985, 12.15, 0, 2.3, 4.235, 4.30, leiste)
    kasten(11.985, 12.15, 2.285, 2.36, 2.70, 4.30, leiste)
    kasten(11.995, 12.13, -0.05, 0.006, 2.75, 4.25, leiste)
    # Vase auf Sockel
    kasten(15.6, 16.4, 0, 0.12, 3.1, 3.9, stein, 0.02)
    kasten(15.7, 16.3, 0.12, 0.95, 3.2, 3.8, stein, 0.02)
    kasten(15.62, 16.38, 0.95, 1.05, 3.12, 3.88, stein, 0.02)
    profil = [(0.10, 0), (0.13, 0.03), (0.06, 0.09), (0.09, 0.15), (0.21, 0.32), (0.23, 0.46), (0.17, 0.58), (0.08, 0.66), (0.09, 0.74), (0.14, 0.78)]
    n, v, f = 32, [], []
    for r, y in profil:
        v += [(16 + r * math.cos(2 * math.pi * i / n), -3.5 + r * math.sin(2 * math.pi * i / n), 1.05 + y) for i in range(n)]
    for j in range(len(profil) - 1):
        f += [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for i in range(n)]
    me = bpy.data.meshes.new("vase"); me.from_pydata(v, [], f)
    o = bpy.data.objects.new("vase", me); bpy.context.collection.objects.link(o)
    for p in me.polygons: p.use_smooth = True
    fertig(o, stoff("vase", (0.06, 0.20, 0.30), (0.50, 0.40, 0.20), 6))
    kiste(17.3, 1.3, 1.0, 1.1, 0.7, 0.1, holz, holz2)
    kiste(17.2, 5.7, 1.1, 0.7, 0.8, -0.15, holz, holz2)
    leuchte(13.9, 2.6, 3.5, eisen, glas, 55)
    flaechenlicht(16, 4.0, 3.5, 75, 1.4, 1.4, (0.75, 0.86, 1), (16, 0, 3.5))
    abschliessen(os.path.join(GODOT, "kapitel2"), "kapitelraum", 512 if ENTWURF else 1024, 512)


random.seed(4)
if "nur-kapitel" not in sys.argv:
    testraum()
kapitelraum()
