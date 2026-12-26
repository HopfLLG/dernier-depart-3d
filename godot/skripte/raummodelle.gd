extends Node3D
## Eingerichtete Raeume aus Blender: scharfe Materialkacheln mal gebackenes Licht (siehe blender/bau.py)

const ORDNER := "res://raeume/"
const LICHT := """
vec3 farbe(vec2 uv, vec2 uv2, vec4 ton, float blick, out float glanz) {
	int nr = int(ton.a * 255.0 + 0.5);
	bool glut = nr > 127;
	vec4 t = texture(flaechen, vec3(uv, float(nr & 127)));
	vec3 a = pow(t.rgb, vec3(2.2)) * ton.rgb;
	a = pow(a, vec3(0.74)) * 0.96 + 0.02;  // Pastell: kein Schwarz, Fugen und Schatten bleiben weich
	vec3 l = texture(licht, uv2).rgb;
	l = l * l * 4.0;
	l = 1.02 * pow(l, vec3(0.62));
	l = max(l, vec3(mindest));
	if (glut) l = vec3(1.7);
	glanz = t.a;
	// Streiflicht: glatte Flaechen werden zum flachen Blickwinkel hin heller
	vec3 c = a * l + l * glanz * 0.22 * pow(1.0 - blick, 4.0);
	c *= 1.45;
	c = mix(vec3(dot(c, vec3(0.30, 0.59, 0.11))), c, 0.88);
	vec3 weich = 0.6 + 0.4 * (1.0 - exp(-(c - 0.6) / 0.4));
	return mix(c, weich, step(vec3(0.6), c));
}
"""
const KOPF := """
uniform sampler2DArray flaechen : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D licht : filter_linear, repeat_disable;  // weich genug ohne Mipmaps
uniform float mindest = 0.0;
"""

static var _flaechen: Texture2DArray
var tueren := {}  ## Tuername -> Array von Fluegeln
var _shader := {}
var raeume := {}  ## lieu -> Szene


static func gibt_es(lieu: String) -> bool:
	return ResourceLoader.exists(ORDNER + lieu + ".glb")


## Zusaetzliche Hindernisse durch die Einrichtung
static func sperren(lieu: String) -> Array:
	if not gibt_es(lieu):
		return []
	return angaben(lieu).get("sperren", [])


static func angaben(lieu: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(ORDNER + "raeume.json")).get(lieu, {})


static func flaechen() -> Texture2DArray:
	if not _flaechen:
		var namen := []
		for n in ResourceLoader.list_directory("res://flaechen"):
			if n.ends_with(".webp"):
				namen.append(n)
		namen.sort()
		var bilder: Array[Image] = []
		for n: String in namen:
			var b: Image = load("res://flaechen/" + n)
			b = b.duplicate()
			b.convert(Image.FORMAT_RGBA8)
			b.generate_mipmaps()
			bilder.append(b)
		_flaechen = Texture2DArray.new()
		_flaechen.create_from_images(bilder)
	return _flaechen


func _stoff(licht: Texture2D, spiegelt: bool) -> ShaderMaterial:
	if not _shader.has(spiegelt):
		var s := Shader.new()
		if spiegelt:
			s.code = "shader_type spatial;\n" + KOPF + LICHT + """
void fragment() {
	float g;
	vec3 c = farbe(UV, UV2, COLOR, 1.0, g);
	ALBEDO = vec3(0.0);
	EMISSION = c;
	ROUGHNESS = mix(0.75, 0.12, g);
	SPECULAR = 0.9 * smoothstep(0.02, 0.35, g);
}"""
		else:
			s.code = "shader_type spatial;\nrender_mode unshaded;\n" + KOPF + LICHT + """
void fragment() {
	float g;
	ALBEDO = farbe(UV, UV2, COLOR, clamp(dot(NORMAL, VIEW), 0.0, 1.0), g);
}"""
		_shader[spiegelt] = s
	var m := ShaderMaterial.new()
	m.shader = _shader[spiegelt]
	m.set_shader_parameter("flaechen", flaechen())
	m.set_shader_parameter("licht", licht)
	return m


func dazu(r: Dictionary) -> void:
	var licht: Texture2D = load(ORDNER + r.lieu + "_licht.png")
	var szene: Node3D = load(ORDNER + r.lieu + ".glb").instantiate()
	add_child(szene)
	raeume[r.lieu] = szene
	var stoff := _stoff(licht, false)
	# Gebacken sind die Tueren geschlossen, ihre Schmalseiten liegen dann im Dunkeln
	var tuerstoff := _stoff(licht, false)
	tuerstoff.set_shader_parameter("mindest", 0.5)
	for n: MeshInstance3D in szene.find_children("*", "MeshInstance3D", true, false):
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.lod_bias = 4
		if n.name == "boden":
			n.material_override = _stoff(licht, true)
			n.layers = 4  # bekommt kein Echtzeitlicht und spiegelt sich nicht selbst
		else:
			n.material_override = stoff
			if str(n.name).begins_with("tuer_"):
				n.material_override = tuerstoff
				var t := str(n.name).trim_prefix("tuer_")
				var name_ := t.left(t.rfind("_"))
				if not tueren.has(name_):
					tueren[name_] = []
				tueren[name_].append([n, int(t.right(1))])
	var p := ReflectionProbe.new()
	var g := Vector3(r.x1 - r.x0, r.hauteur, r.z1 - r.z0)
	p.position = Vector3((r.x0 + r.x1) / 2.0, r.hauteur / 2.0 - 1.5, (r.z0 + r.z1) / 2.0)
	p.origin_offset = Vector3(0, 1.2, 0)
	p.size = g + Vector3(0, 3, 0)
	p.blend_distance = 0.1
	p.box_projection = true
	p.interior = true
	# Figuren stehen im Licht ihres Raums
	var l: Array = angaben(r.lieu).get("licht", [0.6, 0.6, 0.6])
	p.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	p.ambient_color = Color(l[0], l[1], l[2]).linear_to_srgb()
	p.ambient_color_energy = 1.35
	p.update_mode = ReflectionProbe.UPDATE_ONCE
	p.intensity = 1.6
	p.cull_mask = 1
	add_child(p)


## Nach dem Laden aller Raeume: Fluegel an ihre Angeln haengen
func tueren_haengen(d: Dictionary) -> void:
	var flur: Dictionary = d.raeume[0]
	for n: String in tueren.keys():
		if not d.tueren.has(n):
			tueren.erase(n)
			continue
		var t: Dictionary = d.tueren[n]
		var liste := []
		for i in 2:
			var angel := Node3D.new()
			var laengs: bool = t.mur == "x"
			var seite := -0.5 if i == 0 else 0.5
			angel.position = Vector3(t.x + (t.largeur * seite if laengs else 0.0), 0, t.z + (0.0 if laengs else t.largeur * seite))
			add_child(angel)
			var da := false
			for f: Array in tueren[n]:
				if f[1] == i:
					f[0].reparent(angel)
					da = true
			if da:
				# vom Flur weg, breite Tore nach oben
				var weg := signf(t.z - (flur.z0 + flur.z1) / 2.0) if laengs else signf(t.x - (flur.x0 + flur.x1) / 2.0)
				var w := deg_to_rad(96) * -weg * (1 if i == 0 else -1) * (1 if laengs else -1)
				liste.append({"angel": angel, "winkel": 0.0 if t.largeur > 2.5 else w, "hub": 2.24 if t.largeur > 2.5 else 0.0})
			else:
				angel.queue_free()
		tueren[n] = {"fluegel": liste, "offen": null}


func tuer(n: String, offen: bool) -> void:
	if not tueren.has(n) or tueren[n].offen == offen:
		return
	var sofort: bool = tueren[n].offen == null
	tueren[n].offen = offen
	for f: Dictionary in tueren[n].fluegel:
		var w: float = f.winkel if offen else 0.0
		var h: float = f.hub if offen else 0.0
		if sofort:
			f.angel.rotation.y = w
			f.angel.position.y = h
		else:
			var b := create_tween().set_parallel().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
			b.tween_property(f.angel, "rotation:y", w, 1.1)
			b.tween_property(f.angel, "position:y", h, 1.1)
