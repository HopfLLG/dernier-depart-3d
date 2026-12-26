"""Platzhalterfigur: ein Netz, ein Material (Eckfarben), Skelett, Bewegungen stehen/gehen/sprechen.
Aufruf: blender -b -P blender/figur.py"""
import bpy, math, os
from mathutils import Vector

ZIEL = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "godot", "modelle", "figur.glb")
bpy.ops.wm.read_factory_settings(use_empty=True)
HAUT, HAAR, JACKE, HOSE, SCHUH, HEMD, AUGE, WEISS = (.62, .36, .22), (.055, .03, .025), (.10, .20, .24), (.09, .075, .07), (.05, .03, .02), (.72, .60, .42), (.02, .015, .01), (.9, .88, .82)

# Knochen: Name -> (Kopf, Ende, Eltern). Die Figur schaut in Blender nach -y, im Spiel nach +z.
K = {
    "huefte": ((0, 0, .92), (0, 0, 1.08), None),
    "brust": ((0, 0, 1.08), (0, 0, 1.40), "huefte"),
    "kopf": ((0, 0, 1.42), (0, 0, 1.72), "brust"),
}
for s, v in (("l", 1), ("r", -1)):
    K["oberarm_" + s] = ((.20 * v, 0, 1.36), (.255 * v, 0, 1.10), "brust")
    K["unterarm_" + s] = ((.255 * v, 0, 1.10), (.275 * v, -.02, .85), "oberarm_" + s)
    K["oberbein_" + s] = ((.095 * v, 0, .92), (.10 * v, -.005, .50), "huefte")
    K["unterbein_" + s] = ((.10 * v, -.005, .50), (.10 * v, 0, .08), "oberbein_" + s)

teile = []
def fertig(o, farbe, knochen):
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.shade_smooth()
    c = o.data.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    for d in c.data:
        d.color = (*farbe, 1)
    g = o.vertex_groups.new(name=knochen)
    g.add(range(len(o.data.vertices)), 1, "REPLACE")
    teile.append(o)

def kugel(p, r, farbe, knochen, seg=24, ringe=14):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=ringe, location=p)
    o = bpy.context.object
    o.scale = r if isinstance(r, tuple) else (r, r, r)
    fertig(o, farbe, knochen)

def drehkoerper(profil, farbe, knochen, mitte=(0, 0), tiefe=1.0, n=32):
    v, f = [], []
    for r, z in profil:
        v += [(mitte[0] + r * math.cos(2 * math.pi * i / n), mitte[1] + tiefe * r * math.sin(2 * math.pi * i / n), z) for i in range(n)]
    for j in range(len(profil) - 1):
        f += [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for i in range(n)]
    f += [tuple(reversed(range(n))), tuple(range((len(profil) - 1) * n, len(profil) * n))]
    me = bpy.data.meshes.new("d"); me.from_pydata(v, [], f)
    o = bpy.data.objects.new("d", me); bpy.context.collection.objects.link(o)
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
    fertig(o, farbe, knochen)

def glied(a, b, r0, r1, farbe, knochen, n=18):
    a, b = Vector(a), Vector(b); d = b - a; q = d.to_track_quat("Z", "Y")
    v, f, ringe = [], [], 7
    for j in range(ringe):
        t = j / (ringe - 1); r = r0 + (r1 - r0) * t + .008 * math.sin(math.pi * t)
        for i in range(n):
            v.append(a + d * t + q @ Vector((r * math.cos(2 * math.pi * i / n), r * math.sin(2 * math.pi * i / n), 0)))
    for j in range(ringe - 1):
        f += [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for i in range(n)]
    me = bpy.data.meshes.new("g"); me.from_pydata(v, [], f)
    o = bpy.data.objects.new("g", me); bpy.context.collection.objects.link(o)
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
    fertig(o, farbe, knochen)
    kugel(a, r0, farbe, knochen, n, 10); kugel(b, r1, farbe, knochen, n, 10)

# Rumpf
drehkoerper([(.12, .84), (.150, .88), (.150, .95), (.12, 1.04), (.10, 1.10)], HOSE, "huefte", tiefe=.74)
drehkoerper([(.192, .85), (.190, .94), (.166, 1.05), (.178, 1.18), (.197, 1.30), (.185, 1.37), (.12, 1.42), (.065, 1.445)], JACKE, "brust", tiefe=.72)
drehkoerper([(.06, 1.37), (.056, 1.44), (.056, 1.50)], HAUT, "kopf", tiefe=.95, n=20)
kugel((0, -.105, 1.33), (.055, .035, .10), HEMD, "brust")
for y in (1.02, 1.12, 1.22):
    kugel((0, -.130 - .02 * (y - 1), y), .011, HEMD, "brust", 10, 8)
# Kopf, etwas groesser als in Wirklichkeit
kugel((0, 0, 1.60), (.118, .125, .145), HAUT, "kopf", 40, 26)
kugel((0, -.035, 1.535), (.088, .088, .078), HAUT, "kopf", 30, 18)
kugel((0, .028, 1.645), (.132, .128, .135), HAAR, "kopf", 36, 22)
kugel((0, .095, 1.745), .062, HAAR, "kopf", 26, 16)
kugel((0, -.130, 1.578), (.017, .024, .019), HAUT, "kopf", 14, 10)
kugel((0, -.119, 1.522), (.030, .010, .007), (.36, .10, .08), "kopf", 16, 10)
for v in (1, -1):
    kugel((.044 * v, -.104, 1.612), (.023, .016, .020), WEISS, "kopf", 18, 12)
    kugel((.043 * v, -.117, 1.611), (.012, .008, .013), AUGE, "kopf", 14, 10)
    kugel((.045 * v, -.116, 1.646), (.026, .009, .006), HAAR, "kopf", 14, 8)
    kugel((.118 * v, .005, 1.590), (.016, .026, .034), HAUT, "kopf", 14, 10)
for s, v in (("l", 1), ("r", -1)):
    a, b, _ = K["oberarm_" + s]; glied(a, b, .060, .049, JACKE, "oberarm_" + s)
    a, b, _ = K["unterarm_" + s]; glied(a, b, .049, .036, JACKE, "unterarm_" + s)
    kugel((.278 * v, -.028, .795), (.030, .040, .058), HAUT, "unterarm_" + s, 20, 14)
    kugel((.258 * v, -.058, .815), (.013, .016, .034), HAUT, "unterarm_" + s, 12, 8)
    a, b, _ = K["oberbein_" + s]; glied(a, b, .084, .062, HOSE, "oberbein_" + s, 22)
    a, b, _ = K["unterbein_" + s]; glied(a, b, .062, .046, HOSE, "unterbein_" + s, 22)
    kugel((.10 * v, -.045, .045), (.050, .115, .046), SCHUH, "unterbein_" + s, 22, 14)

bpy.ops.object.select_all(action="DESELECT")
for o in teile: o.select_set(True)
bpy.context.view_layer.objects.active = teile[0]
bpy.ops.object.join()
netz = bpy.context.object; netz.name = "koerper"; netz.data.name = "koerper"
d = netz.modifiers.new("d", "DECIMATE"); d.ratio = 11800 / sum(len(p.vertices) - 2 for p in netz.data.polygons)
bpy.ops.object.modifier_apply(modifier="d")
m = bpy.data.materials.new("figur"); m.use_nodes = True
farbe = m.node_tree.nodes.new("ShaderNodeVertexColor"); farbe.layer_name = "Col"
bsdf = next(x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED")
m.node_tree.links.new(farbe.outputs[0], bsdf.inputs["Base Color"]); bsdf.inputs["Roughness"].default_value = .8
netz.data.materials.clear(); netz.data.materials.append(m)
print("Figur Dreiecke", sum(len(p.vertices) - 2 for p in netz.data.polygons))

arm = bpy.data.armatures.new("skelett"); rig = bpy.data.objects.new("skelett", arm)
bpy.context.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode="EDIT")
for n, (a, b, e) in K.items():
    k = arm.edit_bones.new(n); k.head, k.tail = a, b
    # Drehachse x aller Knochen zeigt nach +x: positive Drehung schwingt nach vorn oder hinten, je nach Richtung
    k.align_roll(Vector((0, -1, 0)))
    if e: k.parent = arm.edit_bones[e]
bpy.ops.object.mode_set(mode="POSE")
netz.parent = rig; mod = netz.modifiers.new("a", "ARMATURE"); mod.object = rig
bpy.context.scene.render.fps = 24

def bewegung(name, laenge, werte):
    """werte: Knochen -> Funktion(t 0..1) -> (x, y, z) in Grad; 'hoch' hebt die Huefte"""
    rig.animation_data_create()
    rig.animation_data.action = bpy.data.actions.new(name)
    rig.animation_data.action.use_fake_user = True
    for fr in range(0, laenge + 1, 3):
        t = fr / laenge
        for pb in rig.pose.bones:
            pb.rotation_mode = "QUATERNION"
            from mathutils import Euler
            w = werte.get(pb.name, lambda t: (0, 0, 0))(t)
            pb.rotation_quaternion = Euler([math.radians(x) for x in w]).to_quaternion()
            pb.keyframe_insert("rotation_quaternion", frame=fr)
        h = rig.pose.bones["huefte"]; h.location = (0, werte.get("hoch", lambda t: 0)(t), 0)
        h.keyframe_insert("location", frame=fr)

S = lambda t, n=1, p=0: math.sin(2 * math.pi * (n * t + p))
bewegung("stehen", 72, {"brust": lambda t: (1.2 * S(t), 0, 0), "kopf": lambda t: (-1 * S(t), 5 * S(t, 1, .2), 0),
    "oberarm_l": lambda t: (2 * S(t), 0, 1.5), "oberarm_r": lambda t: (2 * S(t), 0, -1.5),
    "unterarm_l": lambda t: (6, 0, 0), "unterarm_r": lambda t: (6, 0, 0), "hoch": lambda t: .003 * S(t)})
bein = 27
bewegung("gehen", 24, {
    "oberbein_l": lambda t: (bein * S(t), 0, 0), "oberbein_r": lambda t: (-bein * S(t), 0, 0),
    "unterbein_l": lambda t: (-24 - 22 * S(t, 1, .25), 0, 0), "unterbein_r": lambda t: (-24 + 22 * S(t, 1, .25), 0, 0),
    "oberarm_l": lambda t: (-22 * S(t), 0, 0), "oberarm_r": lambda t: (22 * S(t), 0, 0),
    "unterarm_l": lambda t: (18, 0, 0), "unterarm_r": lambda t: (18, 0, 0),
    "brust": lambda t: (-2, 5 * S(t), 0), "kopf": lambda t: (1, -4 * S(t), 0), "hoch": lambda t: -.012 + .014 * S(t, 2, .1)})
bewegung("sprechen", 72, {"brust": lambda t: (1.5 * S(t), 3 * S(t), 0), "kopf": lambda t: (3 * S(t, 3), 6 * S(t, 1, .1), 2 * S(t, 2)),
    "oberarm_r": lambda t: (30 + 10 * S(t, 2), 0, -6), "unterarm_r": lambda t: (62 + 16 * S(t, 2, .15), 0, 0),
    "oberarm_l": lambda t: (8 + 4 * S(t), 0, 2), "unterarm_l": lambda t: (22 + 8 * S(t, 2), 0, 0)})
bpy.ops.object.mode_set(mode="OBJECT")
bpy.ops.export_scene.gltf(filepath=ZIEL, export_format="GLB", export_yup=True, export_animation_mode="ACTIONS",
                          export_vertex_color="MATERIAL", export_force_sampling=True)
