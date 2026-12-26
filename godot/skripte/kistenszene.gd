extends Node3D
## Eine Kiste geht auf: 1 = Vorderwand abgenommen, 2 = Rolle liegt bereit, 3 = Leinwand aufgerollt.
## Alles aus einfachen Formen vor der gebackenen Kiste. Vorne ist +z, der Ursprung liegt in der Mitte der Vorderwand.

const BRETT := Vector2(1.32, 0.86)
var stufe := 0
var _platte: Node3D
var _fach: MeshInstance3D
var _rolle: MeshInstance3D
var _leinwand: MeshInstance3D
var _breite := 0.6
var _ruf: Tween


func bauen(platte: MeshInstance3D, bild: Texture2D) -> void:
	_fach = _flaeche(BRETT, """
	vec2 r = min(UV, 1.0 - UV) * vec2(1.32, 0.86);
	float t = smoothstep(0.0, 0.16, min(r.x, r.y));
	vec3 c = mix(vec3(0.62, 0.47, 0.33), vec3(0.24, 0.17, 0.13), t);
	c *= 0.9 + 0.1 * step(0.5, fract(UV.y * 5.0));
	ALBEDO = c * smoothstep(0.0, 0.012, min(r.x, r.y));""")
	_fach.position.z = 0.003
	_fach.visible = false
	add_child(_fach)
	_platte = Node3D.new()
	add_child(_platte)
	var b := MeshInstance3D.new()
	var k := BoxMesh.new()
	k.size = Vector3(BRETT.x, BRETT.y, 0.03)
	b.mesh = k
	b.material_override = _farbe(Color(0.70, 0.66, 0.58))
	b.position.z = 0.012
	b.visible = false
	_platte.add_child(b)
	platte.reparent(_platte)
	platte.position.z += 0.030
	_rolle = MeshInstance3D.new()
	var z := CylinderMesh.new()
	z.top_radius = 0.045
	z.bottom_radius = 0.045
	z.height = 0.70
	z.radial_segments = 20
	_rolle.mesh = z
	_rolle.material_override = _farbe(Color(0.62, 0.53, 0.40))
	_rolle.visible = false
	add_child(_rolle)
	_breite = 0.70 * bild.get_width() / bild.get_height()
	# Der Rand ist ausgefranst wie mit einem Messer geschnitten
	_leinwand = _flaeche(Vector2(1, 0.70), """
	float zack = 0.010 * sin(UV.x * 61.0) + 0.006 * sin(UV.x * 143.0 + 1.0);
	float zack2 = 0.010 * sin(UV.y * 53.0 + 2.0) + 0.005 * sin(UV.y * 171.0);
	if (UV.y < 0.014 + zack || UV.y > 0.986 + zack || UV.x < 0.016 + zack2) discard;
	vec3 c = texture(bild, UV).rgb;
	float rand = min(min(UV.y, 1.0 - UV.y), UV.x);
	ALBEDO = mix(vec3(0.72, 0.62, 0.46), c, smoothstep(0.018, 0.030, rand)) * 0.92;""", bild)
	_leinwand.visible = false
	add_child(_leinwand)


## Alle Stoffe einmal winzig zeichnen, solange die Titelkarte steht. Sonst ruckelt es beim ersten Oeffnen.
func vorwaermen(kamera: Camera3D) -> void:
	var liste := []
	for n: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		var k := n.duplicate() as MeshInstance3D
		k.visible = true
		kamera.add_child(k)
		k.transform = Transform3D(Basis().scaled(Vector3.ONE * 0.002), Vector3(0, 0, -1))
		liste.append(k)
	for i in 4:
		await get_tree().process_frame
	for k: Node in liste:
		if is_instance_valid(k):
			k.queue_free()


func _farbe(f: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = f
	m.roughness = 1.0
	return m


func _flaeche(g: Vector2, code: String, bild: Texture2D = null) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = g
	n.mesh = q
	var s := Shader.new()
	s.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled;\nuniform sampler2D bild : source_color, filter_linear_mipmap;\nvoid fragment() {" + code + "\n}"
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_shader_parameter("bild", bild)
	n.material_override = m
	return n


func _abrollen(t: float) -> void:
	var b := maxf(0.001, _breite * t)
	_leinwand.scale.x = b
	_leinwand.position = Vector3(-_breite / 2 + b / 2, 0.0, 0.17)
	_rolle.position = Vector3(-_breite / 2 + b, 0.0, 0.17 + 0.02 * (1 - t))
	var d := lerpf(1.0, 0.22, t)
	_rolle.scale = Vector3(d, 1, d)


## sofort: beim Laden eines Spielstands ohne Bewegung
func zeigen(neu: int, sofort := false) -> void:
	if neu == stufe:
		return
	var alt := stufe
	stufe = neu
	if _ruf:
		_ruf.kill()
	_platte.get_child(0).visible = neu >= 1
	_fach.visible = neu >= 1
	_rolle.visible = neu >= 2
	_leinwand.visible = neu >= 3
	var weg := Transform3D(Basis(Vector3.RIGHT, -0.16), Vector3(-1.28, -0.24, 0.10)) if neu >= 1 else Transform3D.IDENTITY
	if sofort or neu < alt:
		_platte.transform = weg
		_abrollen(1.0 if neu >= 3 else 0.0)
		return
	_ruf = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if alt < 1:
		# erst loesen, dann nach vorn, dann neben die Kiste stellen
		_ruf.tween_interval(1.3)
		_ruf.tween_property(_platte, "position", Vector3(0, 0.02, 0.32), 0.9)
		_ruf.tween_property(_platte, "transform", Transform3D(Basis(Vector3.RIGHT, -0.05), Vector3(-1.28, 0.05, 0.34)), 1.1)
		_ruf.tween_property(_platte, "transform", weg, 0.5)
	if neu >= 2 and alt < 2:
		_abrollen(0.0)
		var ziel := _rolle.position
		_rolle.position = Vector3(ziel.x + 0.25, -0.30, -0.02)
		_ruf.tween_property(_rolle, "position", ziel, 1.2)
	if neu >= 3:
		_ruf.tween_method(_abrollen, 0.0, 1.0, 2.2)
