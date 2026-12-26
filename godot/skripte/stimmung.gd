extends RefCounted
## Atmosphaere: Lichtkegel unter den Lampen, fallender Regen, Staub im Licht.
## Alles bewegt der Grafikchip, je Raum ein bis drei Zeichenaufrufe. Bei ruhiger Darstellung steht es still oder faellt weg.

## lieu -> Lampen [x, y, z, Halbmesser des Schirms]
const LAMPEN := {
	"atelier": [[4.5, 2.45, -10.4, 0.32], [8.6, 2.45, -7.2, 0.32], [11.9, 2.45, -9.0, 0.32], [4.2, 2.45, -4.6, 0.32], [11.9, 2.45, -4.4, 0.32]],
	"transport": [[28.3, 1.98, 7.3, 0.24]],
}
## Regen: [Raum, Mitte, Drehung um y, Groesse]
const REGEN := [["quai", Vector3(65.9, 2.3, 1), -PI / 2, Vector2(15, 6.2)], ["nord", Vector3(23, 1.55, -11.2), 0.0, Vector2(5.2, 3.1)]]
## Staub: Raum -> Kasten, in dem er schwebt
const STAUB := {"quai": AABB(Vector3(53, 0.4, -5), Vector3(9, 3.4, 11)), "atelier": AABB(Vector3(3.5, 0.6, -11), Vector3(9.5, 1.9, 8))}

const KEGEL_CODE := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
varying float tiefe;
void vertex() { tiefe = UV.y; }
void fragment() {
	float rand = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float nah = smoothstep(0.6, 2.2, -VERTEX.z);
	ALBEDO = vec3(1.0, 0.90, 0.70);
	ALPHA = 0.34 * pow(1.0 - tiefe, 1.6) * smoothstep(0.05, 0.9, rand) * nah;
}"""
const REGEN_CODE := """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec2 mass = vec2(1.0);
float wuerfel(float n) { return fract(sin(n * 91.7) * 4375.5); }
void fragment() {
	float a = 0.0;
	for (int i = 0; i < 2; i++) {
		float dicht = i == 0 ? 9.0 : 15.0;
		float x = (UV.x * mass.x + (1.0 - UV.y) * mass.y * 0.07) * dicht;
		float s = floor(x) + float(i) * 57.0, z = wuerfel(s);
		float y = fract(UV.y * mass.y * (0.42 + 0.2 * z) - TIME * (1.5 + z) + z * 7.0);
		float strich = smoothstep(0.80, 0.97, y) * (1.0 - smoothstep(0.985, 1.0, y));
		a += strich * (1.0 - smoothstep(0.05, 0.13, abs(fract(x) - 0.5))) * (i == 0 ? 1.0 : 0.6);
	}
	ALBEDO = vec3(0.66, 0.76, 0.88);  // dunkler als der Himmel, heller als das Pflaster
	ALPHA = clamp(a, 0.0, 1.0) * 0.55;
}"""
const STAUB_CODE := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
varying float hell;
void vertex() {
	float n = INSTANCE_CUSTOM.x * 40.0;
	vec3 m = MODEL_MATRIX[3].xyz + vec3(sin(TIME * 0.11 + n) * 0.7, sin(TIME * 0.17 + n * 1.7) * 0.35, cos(TIME * 0.09 + n * 2.3) * 0.7);
	vec4 o = VIEW_MATRIX * vec4(m, 1.0);
	o.xy += VERTEX.xy * 0.011;
	hell = (0.45 + 0.55 * sin(TIME * 0.6 + n * 5.0)) * smoothstep(0.7, 1.8, -o.z) * (1.0 - smoothstep(5.0, 9.0, -o.z));
	POSITION = PROJECTION_MATRIX * o;
}
void fragment() {
	ALBEDO = vec3(1.0, 0.95, 0.85);
	ALPHA = 0.55 * max(hell, 0.0) * (1.0 - smoothstep(0.35, 1.0, length(UV * 2.0 - 1.0)));
}"""

var _bewegt: Array[Node3D] = []


func bauen(raeume: Dictionary) -> void:
	var lampen := LAMPEN.duplicate()
	lampen["quai"] = []
	for x: float in [48.0, 53.0, 58.0]:
		for z: float in [-5.0, 1.6, 7.6]:
			lampen.quai.append([x, 4.3, z, 0.42])
	for r: String in lampen:
		if raeume.has(r):
			_kegel(raeume[r], lampen[r])
	for g: Array in REGEN:
		if raeume.has(g[0]):
			var q := QuadMesh.new()
			q.size = g[3]
			var n := _netz(raeume[g[0]], q, REGEN_CODE)
			(n.material_override as ShaderMaterial).set_shader_parameter("mass", g[3])
			n.position = g[1]
			n.rotation.y = g[2]
			_bewegt.append(n)
	for r: String in STAUB:
		if raeume.has(r):
			_staub(raeume[r], STAUB[r])


func ruhig(an: bool) -> void:
	for n in _bewegt:
		n.visible = not an


func _stoff(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = code
	return m


func _netz(wo: Node3D, netz: Mesh, code: String) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = netz
	n.material_override = _stoff(code)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers = 8  # nicht in den Spiegelungen
	wo.add_child(n)
	return n


func _viele(wo: Node3D, netz: Mesh, code: String, zahl: int, zufall := false) -> MultiMeshInstance3D:
	var v := MultiMesh.new()
	v.transform_format = MultiMesh.TRANSFORM_3D
	v.use_custom_data = zufall
	v.mesh = netz
	v.instance_count = zahl
	var n := MultiMeshInstance3D.new()
	n.multimesh = v
	n.material_override = _stoff(code)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers = 8
	wo.add_child(n)
	return n


func _kegel(wo: Node3D, lampen: Array) -> void:
	var k := CylinderMesh.new()
	k.top_radius = 0.92
	k.bottom_radius = 2.5
	k.height = 1.0
	k.cap_top = false
	k.cap_bottom = false
	k.radial_segments = 20
	k.rings = 0
	var n := _viele(wo, k, KEGEL_CODE, lampen.size())
	for i in lampen.size():
		var l: Array = lampen[i]
		var hoch: float = l[3] * 5.0
		n.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(l[3], hoch, l[3])), Vector3(l[0], l[1] - hoch / 2.0, l[2])))


func _staub(wo: Node3D, k: AABB) -> void:
	var z := RandomNumberGenerator.new()
	z.seed = 7
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	var n := _viele(wo, q, STAUB_CODE, 70, true)
	for i in 70:
		n.multimesh.set_instance_transform(i, Transform3D(Basis(), k.position + k.size * Vector3(z.randf(), z.randf(), z.randf())))
		n.multimesh.set_instance_custom_data(i, Color(z.randf(), 0, 0, 0))
	n.custom_aabb = k.grow(1)
	_bewegt.append(n)
