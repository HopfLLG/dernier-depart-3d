extends RefCounted
## Automaten fuer die Bonusspiele, aus Quadern gebaut. Ein Netz und ein Zeichenaufruf je Geraet, vorne ist +z.

## Platz im Museum. b, t: Breite und Tiefe am Boden in Weltrichtung, dreh in Grad
const PLATZ := {
	"flipper": {"lieu": "couloir", "x": 10.05, "z": -1.27, "b": 0.74, "t": 1.36, "dreh": 0.0, "name": "Flipper"},
	"kisten": {"lieu": "quai", "x": 44.52, "z": -3.55, "b": 0.9, "t": 0.86, "dreh": 90.0, "name": "La grue"}}
const DUNKEL := Color(0.33, 0.36, 0.46)


static func plaetze(raeume: Array) -> Dictionary:
	var aus := {}
	for n: String in PLATZ:
		for r: Dictionary in raeume:
			var p: Dictionary = PLATZ[n]
			if r.lieu == p.lieu and p.x > r.x0 and p.x < r.x1 and p.z > r.z0 and p.z < r.z1:
				aus[n] = p
	return aus


static func _quader(s: SurfaceTool, m: Vector3, g: Vector3, f: Color, neigung := 0.0) -> void:
	var b := Basis(Vector3.RIGHT, neigung)
	for achse in 3:
		for seite in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[achse] = seite
			var u := Vector3.ZERO
			var v := Vector3.ZERO
			u[(achse + 1) % 3] = 1
			v[(achse + 2) % 3] = 1
			var e := []
			for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				e.append(m + b * ((n + u * k.x + v * k.y) * g / 2))
			for i: int in ([0, 2, 1, 0, 3, 2] if seite > 0 else [0, 1, 2, 0, 2, 3]):
				s.set_normal(b * n)
				s.set_color(f)
				s.add_vertex(e[i])


static func bauen(n: String) -> Node3D:
	var k := Node3D.new()
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	match n:
		"flipper":
			for x in [-0.31, 0.31]:
				_quader(s, Vector3(x, 0.33, 0.60), Vector3(0.06, 0.66, 0.06), Color(0.80, 0.82, 0.87))
				_quader(s, Vector3(x, 0.38, -0.55), Vector3(0.06, 0.76, 0.06), Color(0.80, 0.82, 0.87))
			_quader(s, Vector3(0, 0.80, 0.02), Vector3(0.72, 0.30, 1.30), Color(0.86, 0.52, 0.50), 0.09)
			_quader(s, Vector3(0, 0.955, 0.03), Vector3(0.64, 0.02, 1.20), Color(0.82, 0.90, 0.98), 0.09)
			for p: Array in [[-0.14, -0.22, Color(0.95, 0.60, 0.58)], [0.14, -0.22, Color(0.50, 0.66, 0.90)], [0.0, 0.02, Color(0.97, 0.78, 0.42)]]:
				_quader(s, Vector3(p[0], 0.985 - p[1] * 0.09, p[1]), Vector3(0.11, 0.05, 0.11), p[2], 0.09)
			for x in [-0.10, 0.10]:
				_quader(s, Vector3(x, 0.935, 0.45), Vector3(0.14, 0.04, 0.035), Color(0.70, 0.32, 0.32), 0.09)
			for x in [-0.35, 0.35]:
				_quader(s, Vector3(x, 0.965, 0.03), Vector3(0.03, 0.05, 1.28), Color(0.93, 0.94, 0.97), 0.09)
			_quader(s, Vector3(0, 1.40, -0.54), Vector3(0.74, 0.70, 0.22), Color(0.42, 0.52, 0.72))
			_quader(s, Vector3(0, 1.40, -0.425), Vector3(0.64, 0.58, 0.02), Color(1.0, 0.90, 0.70))
			for i in 5:
				_quader(s, Vector3(-0.24 + i * 0.12, 1.22, -0.41), Vector3(0.07, 0.07, 0.02), [Color(0.95, 0.60, 0.58), Color(0.60, 0.80, 0.68), Color(0.97, 0.78, 0.42)][i % 3])
			_text(k, "FLIPPER", Vector3(0, 1.47, -0.40), 46)
		"kisten":
			_quader(s, Vector3(0, 0.45, 0), Vector3(0.78, 0.90, 0.74), Color(0.50, 0.68, 0.72))
			_quader(s, Vector3(0, 0.05, 0.02), Vector3(0.82, 0.10, 0.78), DUNKEL)
			_quader(s, Vector3(0, 0.93, 0.24), Vector3(0.78, 0.07, 0.40), Color(0.97, 0.82, 0.52), 0.18)
			_quader(s, Vector3(-0.18, 1.03, 0.26), Vector3(0.03, 0.16, 0.03), DUNKEL)
			_quader(s, Vector3(-0.18, 1.12, 0.26), Vector3(0.08, 0.08, 0.08), Color(0.86, 0.45, 0.43))
			_quader(s, Vector3(0.16, 0.985, 0.26), Vector3(0.12, 0.05, 0.12), Color(0.86, 0.45, 0.43), 0.18)
			_quader(s, Vector3(0, 1.22, -0.14), Vector3(0.78, 0.66, 0.46), Color(0.50, 0.68, 0.72))
			_quader(s, Vector3(0, 1.24, 0.10), Vector3(0.64, 0.50, 0.03), Color(0.88, 0.93, 0.98))
			for q: Array in [[-0.02, 1.06, 0.0], [0.03, 1.19, 0.3], [-0.01, 1.32, 0.6]]:
				_quader(s, Vector3(q[0], q[1], 0.125), Vector3(0.20, 0.12, 0.02), Color(0.90, 0.72, 0.50).darkened(q[2] * 0.2))
			_quader(s, Vector3(0.0, 1.46, 0.125), Vector3(0.50, 0.03, 0.02), Color(0.45, 0.58, 0.76))
			_quader(s, Vector3(0, 1.64, -0.06), Vector3(0.78, 0.20, 0.52), Color(0.97, 0.82, 0.52))
			_text(k, "LA GRUE", Vector3(0, 1.64, 0.21), 44)
		"kicker":
			for x in [-0.62, 0.62]:
				for z in [-0.30, 0.30]:
					_quader(s, Vector3(x, 0.36, z), Vector3(0.09, 0.72, 0.09), Color(0.62, 0.44, 0.34))
			_quader(s, Vector3(0, 0.76, 0), Vector3(1.40, 0.14, 0.76), Color(0.76, 0.56, 0.42))
			_quader(s, Vector3(0, 0.84, 0), Vector3(1.28, 0.02, 0.64), Color(0.60, 0.80, 0.63))
			for z in [-0.35, 0.35]:
				_quader(s, Vector3(0, 0.89, z), Vector3(1.40, 0.14, 0.05), Color(0.76, 0.56, 0.42))
			for x in [-0.675, 0.675]:
				_quader(s, Vector3(x, 0.89, 0), Vector3(0.05, 0.14, 0.76), Color(0.76, 0.56, 0.42))
			for i in 8:
				var x := -0.56 + i * 0.16
				var rot := i in [0, 1, 3, 5]
				var f := Color(0.90, 0.48, 0.46) if rot else Color(0.42, 0.58, 0.84)
				_quader(s, Vector3(x, 0.98, 0.12 if rot else -0.12), Vector3(0.018, 0.018, 1.02), Color(0.85, 0.87, 0.92))
				_quader(s, Vector3(x, 0.98, 0.60 if rot else -0.60), Vector3(0.04, 0.04, 0.12), DUNKEL)
				for j in [1, 2, 3, 3, 3, 3, 2, 1][i]:
					var z: float = (j - ([1, 2, 3, 3, 3, 3, 2, 1][i] - 1) / 2.0) * 0.19
					_quader(s, Vector3(x, 0.955, z), Vector3(0.045, 0.14, 0.06), f)
					_quader(s, Vector3(x, 1.045, z), Vector3(0.045, 0.045, 0.045), Color(0.96, 0.84, 0.74))
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	# im hellen Flur sonst ueberstrahlt, vor dem Foto der Schule sonst zu dunkel
	m.albedo_color = Color(1.28, 1.25, 1.22) if n == "kicker" else Color(0.80, 0.79, 0.78)
	m.roughness = 0.75
	var netz := MeshInstance3D.new()
	netz.mesh = s.commit()
	netz.material_override = m
	netz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	k.add_child(netz)
	# Weicher Fleck am Boden, sonst schwebt das Geraet
	var fleck := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = {"flipper": Vector2(1.25, 1.9), "kisten": Vector2(1.35, 1.3), "kicker": Vector2(2.1, 1.35)}[n]
	fleck.mesh = q
	fleck.rotation.x = -PI / 2
	fleck.position.y = 0.012
	var v := GradientTexture2D.new()
	v.gradient = Gradient.new()
	v.gradient.set_color(0, Color(0.20, 0.18, 0.26, 0.55))
	v.gradient.set_color(1, Color(0.20, 0.18, 0.26, 0.0))
	v.fill = GradientTexture2D.FILL_RADIAL
	v.fill_from = Vector2(0.5, 0.5)
	v.fill_to = Vector2(0.5, 0.0)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = v
	fleck.material_override = sm
	k.add_child(fleck)
	return k


static func _text(k: Node3D, t: String, wo: Vector3, gross: int) -> void:
	var l := Label3D.new()
	l.text = t
	l.font_size = gross
	l.pixel_size = 0.0028
	l.outline_size = 0
	l.modulate = Color(0.55, 0.25, 0.27)
	l.double_sided = false
	l.position = wo
	k.add_child(l)
