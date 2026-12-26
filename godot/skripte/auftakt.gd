extends Node3D
## Auftakt ohne Worte: eine Fahrt durch den Ausstellungssaal. Drei Bilder, ein Schatten, eine leere Stelle.
## Die Bilder kommen aus dem geschuetzten Paket. Was fehlt, wer es war und wie, bleibt offen.

signal fertig

const Raummodelle := preload("res://skripte/raummodelle.gd")
const RAUM := {"lieu": "saal", "x0": 0.0, "x1": 17.0, "z0": 0.0, "z1": 9.0, "hauteur": 4.5}
const HAENGT := [["manet", 2.9, 0.88, 1.10], ["cezanne", 6.6, 1.22, 1.00], ["renoir", 10.3, 1.30, 0.94]]
## [Sekunde, Standort, Blickpunkt]
const FAHRT := [
	[0.0, Vector3(1.3, 1.75, 7.4), Vector3(3.6, 1.9, 0.5)],
	[5.0, Vector3(3.1, 1.62, 4.2), Vector3(3.5, 1.9, 0.0)],
	[8.5, Vector3(6.3, 1.60, 3.7), Vector3(6.7, 1.9, 0.0)],
	[12.0, Vector3(9.6, 1.60, 3.5), Vector3(9.7, 1.9, 0.0)],
	[14.6, Vector3(10.2, 1.62, 3.6), Vector3(12.6, 1.7, 9.0)],
	[17.4, Vector3(11.0, 1.62, 4.2), Vector3(17.0, 1.6, 4.7)],
	[20.0, Vector3(12.4, 1.62, 4.6), Vector3(14.0, 1.9, 0.0)],
	[25.5, Vector3(13.6, 1.66, 2.9), Vector3(14.0, 1.95, 0.0)]]
const SCHATTEN := Vector2(14.4, 17.0)
const ALARM := 20.2
const ENDE := 27.0
const LAEUFER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float takt = 0.0;
uniform float deckung = 0.0;
float stab(vec2 p, vec2 a, vec2 b, float r) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)) - r;
}
void fragment() {
	// Umriss einer laufenden Gestalt in einem weiten Mantel, unkenntlich weich
	vec2 p = vec2((0.5 - UV.x) * 1.6, 1.0 - UV.y);
	float s = sin(takt), c = cos(takt);
	float d = length((p - vec2(0.09, 0.86)) * vec2(1.0, 0.85)) - 0.065;
	d = min(d, stab(p, vec2(0.05, 0.72), vec2(-0.02, 0.48), 0.10));
	d = min(d, stab(p, vec2(-0.02, 0.46), vec2(0.17 * s, 0.24), 0.055));
	d = min(d, stab(p, vec2(0.17 * s, 0.24), vec2(0.24 * s - 0.09 - 0.05 * c, 0.03), 0.035));
	d = min(d, stab(p, vec2(-0.02, 0.46), vec2(-0.17 * s, 0.24), 0.055));
	d = min(d, stab(p, vec2(-0.17 * s, 0.24), vec2(-0.24 * s - 0.09 + 0.05 * c, 0.03), 0.035));
	d = min(d, stab(p, vec2(0.05, 0.70), vec2(0.20, 0.56), 0.04));
	ALBEDO = vec3(0.23, 0.22, 0.30);
	ALPHA = deckung * smoothstep(0.035, -0.03, d);
}"""

var _spiel: Node
var _kamera := Camera3D.new()
var _modell := Raummodelle.new()
var _laeufer := MeshInstance3D.new()
var _stoff := ShaderMaterial.new()
var _decke := ColorRect.new()
var _knopf: Control
var _t := 0.0
var _schritt := 0.0
var _links := false
var _alarm := false
var _aus := false
var _los := 3  ## erste Bilder nach dem Laden ruckeln, die Uhr wartet


static func gibt_es() -> bool:
	return Raummodelle.gibt_es(RAUM.lieu)


func bauen(spiel: Node) -> void:
	_spiel = spiel
	position.y = 800
	add_child(_modell)
	_modell.dazu(RAUM)
	for b: Array in HAENGT:
		if spiel.ui.bilder.has(b[0]):
			_bild(spiel.ui.bilder[b[0]], b[1], Vector2(b[2], b[3]))
	var q := QuadMesh.new()
	q.size = Vector2(3.6, 2.25)
	_laeufer.mesh = q
	_stoff.shader = Shader.new()
	_stoff.shader.code = LAEUFER
	_laeufer.material_override = _stoff
	_laeufer.rotation.y = PI
	_laeufer.position = Vector3(6, 1.25, 8.82)
	add_child(_laeufer)
	_kamera.fov = 60
	_kamera.near = 0.08
	_kamera.far = 60
	add_child(_kamera)
	_kamera.current = true
	_stellen(0.0)
	_decke.set_anchors_preset(Control.PRESET_FULL_RECT)
	_decke.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_decke.color = Color(0.13, 0.12, 0.16, 1)
	spiel.ui.wurzel.add_child(_decke)
	spiel.ui.wurzel.move_child(_decke, 0)
	_knopf = MarginContainer.new()
	_knopf.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_knopf.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_knopf.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_knopf.offset_right = -24
	_knopf.offset_bottom = -24
	spiel.ui.wurzel.add_child(_knopf)
	spiel.ui._knopf(_knopf, "auftakt_weiter", "Continuer", _schluss, 150)
	spiel.klang.raum("saal")


## Bild fuellt den Rahmen, ueberstehende Raender fallen weg
func _bild(b: Texture2D, x: float, g: Vector2) -> void:
	var n := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = g
	n.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = b
	m.albedo_color = Color(0.97, 0.95, 0.92)
	var v := (g.x / g.y) / (float(b.get_width()) / b.get_height())
	var s := Vector2(minf(1, v), minf(1, 1 / v))
	m.uv1_scale = Vector3(s.x, s.y, 1)
	m.uv1_offset = Vector3((1 - s.x) / 2, (1 - s.y) / 2, 0)
	n.material_override = m
	n.position = Vector3(x, 1.98, 0.122)
	add_child(n)


func _stellen(t: float) -> void:
	var i := 0
	while i < FAHRT.size() - 2 and t > FAHRT[i + 1][0]:
		i += 1
	var a: Array = FAHRT[i]
	var b: Array = FAHRT[i + 1]
	var x := clampf((t - a[0]) / (b[0] - a[0]), 0, 1)
	if _spiel.regler.ruhig:
		x = 1.0  # ruhige Darstellung: stehende Bilder statt Fahrt
	else:
		x = x * x * (3 - 2 * x)
	_kamera.position = a[1].lerp(b[1], x)
	_kamera.look_at(global_position + a[2].lerp(b[2], x))


func _process(dt: float) -> void:
	if _los > 0:
		_los -= 1
		return
	_t += minf(dt, 0.1)
	_stellen(_t)
	var s := inverse_lerp(SCHATTEN.x, SCHATTEN.y, _t)
	_stoff.set_shader_parameter("deckung", 0.62 * smoothstep(0.0, 0.12, s) * (1 - smoothstep(0.88, 1.0, s)))
	_stoff.set_shader_parameter("takt", _t * 11.0)
	_laeufer.position.x = lerpf(8.0, 16.4, clampf(s, 0, 1))
	_schritt -= dt
	if s > 0 and s < 1.5 and _schritt <= 0:
		_schritt = 0.29
		_links = not _links
		_spiel._schritte[0 if _links else 1].play()
	if not _alarm and _t > ALARM:
		_alarm = true
		_spiel.klang.signal_("alarm")
	var schwarz := maxf(1 - _t / 1.4, smoothstep(ENDE - 1.3, ENDE, _t))
	if _spiel.regler.ruhig:
		for f: Array in FAHRT.slice(1, -1):
			schwarz = maxf(schwarz, 1 - absf(_t - f[0]) / 0.4)
	# Warnlicht: langsames Atmen, kein Blitzen
	var rot := 0.0 if _t < ALARM or _spiel.regler.ruhig else 0.13 * (0.5 - 0.5 * cos((_t - ALARM) * TAU / 1.6))
	_decke.color = Color(0.92, 0.45, 0.45, rot).lerp(Color(0.13, 0.12, 0.16, 1), clampf(schwarz, 0, 1))
	if _t >= ENDE:
		_schluss()


func _schluss() -> void:
	if _aus:
		return
	_aus = true
	set_process(false)
	fertig.emit()


func abbauen() -> void:
	_decke.queue_free()
	_knopf.visible = false
	_knopf.queue_free()
	_spiel.ui.knoepfe.erase("auftakt_weiter")
	queue_free()
