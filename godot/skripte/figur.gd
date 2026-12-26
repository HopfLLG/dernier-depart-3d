extends Node3D
## Platzhalterfigur: geht eine Runde, bleibt stehen, wenn man sie anspricht.

const NETZ := preload("res://modelle/figur.glb")
const EBENE := 2

static var _schatten: Material

var runde := PackedVector2Array()
var tempo := 0.95
var spricht := false
var person := ""
var ruhe = null       ## Blickrichtung im Stehen
var farbe = null      ## Einfaerbung, solange es nur eine Platzhalterfigur gibt
var _naechster := 0
var _spieler: AnimationPlayer
var _pause := 0.0


func _ready() -> void:
	var f := NETZ.instantiate()
	add_child(f)
	for n: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false):
		n.layers = EBENE
		if farbe != null:
			n.layers = 1
			var m: StandardMaterial3D = n.get_active_material(0).duplicate()
			m.albedo_color = Color.WHITE.lerp(farbe.lightened(0.45), 0.75)
			n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spieler = f.find_children("*", "AnimationPlayer", true, false)[0]
	for a in _spieler.get_animation_list():
		_spieler.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	_spieler.play("stehen")
	_spieler.seek(randf() * 2)
	if not _schatten:
		_schatten = _schattenstoff()
	var s := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(0.95, 0.95)
	s.mesh = q
	s.material_override = _schatten
	s.position.y = 0.012
	add_child(s)


func _schattenstoff() -> Material:
	var g := Gradient.new()
	g.set_color(0, Color(0.03, 0.015, 0.01, 0.62))
	g.set_color(1, Color(0.03, 0.015, 0.01, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 64
	t.height = 64
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = t
	return m


func ort() -> Vector2:
	return Vector2(position.x, position.z)


func bewegung(name_: String) -> void:
	if _spieler.current_animation != name_:
		_spieler.play(name_, 0.3)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	if spricht:
		var k := get_viewport().get_camera_3d().global_position - global_position
		rotation.y = lerp_angle(rotation.y, atan2(k.x, k.z), minf(1, dt * 5))
		bewegung("sprechen")
		return
	if runde.is_empty():
		if ruhe != null:
			rotation.y = lerp_angle(rotation.y, ruhe, minf(1, dt * 3))
		bewegung("stehen")
		return
	if _pause > 0:
		_pause -= dt
		bewegung("stehen")
		return
	var v := runde[_naechster] - ort()
	if v.length() < tempo * dt:
		_naechster = (_naechster + 1) % runde.size()
		_pause = 1.6
		return
	v = v.normalized()
	position += Vector3(v.x, 0, v.y) * tempo * dt
	rotation.y = lerp_angle(rotation.y, atan2(v.x, v.y), minf(1, dt * 6))
	bewegung("gehen")
