extends Node3D
## Eine Person: Koerper, Kleidung und Bewegungen aus blender/figuren.py. Blick, Lider und Mund bewegt dieses Skript.

const NETZ := preload("res://modelle/figuren.glb")
const Raummodelle := preload("res://skripte/raummodelle.gd")
const EBENE := 2
const NAH := 5.5  ## ab hier schaut die Person einen an
## Wer wie aussieht: Pruefsumme der Kennung -> Figur. Die Namen selbst stehen nur im Spielpaket.
const AUSSEHEN := {"7746c2bf": "a", "2dc899c8": "b", "90cc33a4": "c", "65069fc7": "d", "c4cf94e7": "e", "b2744d30": "f", "4e7c524e": "g", "beca7a2d": "h", "a09d599c": "i", "1534cf2a": "j", "d41f1b7f": "c", "5c2a3441": "b", "0d05845a": "k", "156cf397": "l", "2ad4b476": "m", "a98c4871": "j"}
const UMGEFAERBT := "a98c4871"  ## teilt sich die Figur mit jemandem, traegt aber andere Farben
const RUHE := {"a": "stehen", "b": "stehen", "c": "stehen", "d": "stehen_haende", "e": "stehen_huefte", "f": "stehen_huefte", "g": "stehen_haende", "h": "stehen_huefte", "i": "stehen", "j": "stehen", "k": "stehen", "l": "stehen", "m": "stehen"}
const STOFF := """
shader_type spatial;
render_mode diffuse_lambert_wrap;
uniform sampler2DArray flaechen : filter_linear_mipmap, repeat_enable;
uniform float anders = 0.0;
void fragment() {
	float haut = smoothstep(0.8, 0.95, COLOR.a);
	float stoff = step(0.45, COLOR.a) * (1.0 - haut);
	float haar = step(0.2, COLOR.a) * step(COLOR.a, 0.45);
	vec3 roh = mix(COLOR.rgb, COLOR.grb, stoff * anders);
	roh = mix(roh, vec3(0.80, 0.66, 0.42) * (0.55 + dot(COLOR.rgb, vec3(0.9))), haar * anders);
	vec3 c = roh * roh;
	// Gewebe aus derselben Stoffkachel wie die Moebel
	float faden = texture(flaechen, vec3(UV, 11.0)).g / max(0.05, textureLod(flaechen, vec3(UV, 11.0), 8.0).g);
	c *= mix(1.0, faden, 0.55 * stoff);
	float rand = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	// Dunkles nicht absaufen lassen, dann formen: Deckenlicht von oben, Hauptlicht schraeg von vorn, Boden dunkler
	c = pow(c, vec3(0.72)) * 0.94 + 0.010;
	vec3 welt = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float oben = welt.y * 0.5 + 0.5;
	float seite = clamp(dot(NORMAL, normalize(vec3(-0.65, 0.35, 0.68))) * 0.6 + 0.4, 0.0, 1.0);
	vec3 form = mix(vec3(0.46, 0.44, 0.46), vec3(1.02), oben * 0.45 + seite * 0.55);
	form = mix(form, sqrt(form) * vec3(1.0, 0.95, 0.92), haut * 0.6);
	c *= form * (1.0 + 0.22 * stoff);
	c = mix(c, vec3(dot(c, vec3(0.30, 0.59, 0.11))), 0.22 * stoff);
	ALBEDO = c;
	ROUGHNESS = mix(mix(mix(0.35, 0.9, stoff), 0.55, haar), 0.6, haut);
	SPECULAR = mix(0.4, 0.15, stoff);
	// Streiflicht: hebt die Person vom Raum ab, Haut schimmert warm
	EMISSION = c * rand * mix(vec3(0.9), vec3(0.9, 0.5, 0.4), haut);
}"""

static var _schatten: Material
static var _stoff: ShaderMaterial

var runde := PackedVector2Array()
var tempo := 0.95
var spricht := false  ## ist im Gespraech dran
var rede := 0.0       ## ohne Aufnahme: so lange bewegt sich der Mund noch
var mund := -1.0      ## Mundoeffnung aus der Aufnahme, -1 = keine
var person := ""
var ruhe = null       ## Blickrichtung im Stehen
var _naechster := 0
var _spieler: AnimationPlayer
var _pause := 0.0
var _knochen: Skeleton3D
var _nr := {}
var _achsen := {}     ## Knochen -> Ruhelage im Modell
var _still := "stehen"
var _rede := "sprechen"
var _rede_zeit := 0.0
var _zeit := randf() * 20.0
var _blinzeln := randf() * 3.0
var _blick := Vector2.ZERO
var _mund := 0.0


static func aussehen(wer: String) -> String:
	var h := wer.sha256_text()
	return AUSSEHEN.get(h.left(8), "abcdefghijklm"[h.left(4).hex_to_int() % 13])


func _ready() -> void:
	var art := aussehen(person)
	_still = RUHE[art]
	var f := NETZ.instantiate()
	add_child(f)
	for n: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false):
		if not str(n.name).begins_with("fig_" + art):
			n.free()
			continue
		f.scale = Vector3.ONE * float(str(n.name).get_slice("_", 2)) / 174.0
		n.layers = EBENE
		n.material_override = _kleidung()
		if person.sha256_text().left(8) == UMGEFAERBT:
			n.material_override = _stoff.duplicate()
			n.material_override.set_shader_parameter("anders", 1.0)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_knochen = f.find_children("*", "Skeleton3D", true, false)[0]
	for k: String in ["kopf", "brust", "kiefer", "lid", "brauen", "auge_l", "auge_r"]:
		_nr[k] = _knochen.find_bone(k)
		_achsen[k] = _knochen.get_bone_global_rest(_nr[k]).basis.get_rotation_quaternion()
	_spieler = f.find_children("*", "AnimationPlayer", true, false)[0]
	_spieler.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for a in _spieler.get_animation_list():
		_spieler.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	_spieler.play(_still)
	_spieler.seek(randf() * 4, true)
	if not _schatten:
		_schatten = _schattenstoff()
	var s := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(0.95, 0.95)
	s.mesh = q
	s.material_override = _schatten
	s.position.y = 0.016
	add_child(s)


static func _kleidung() -> ShaderMaterial:
	if not _stoff:
		_stoff = ShaderMaterial.new()
		_stoff.shader = Shader.new()
		_stoff.shader.code = STOFF
		_stoff.set_shader_parameter("flaechen", Raummodelle.flaechen())
	return _stoff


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


func welt_ort() -> Vector2:
	return Vector2(global_position.x, global_position.z)


func bewegung(name_: String) -> void:
	if _spieler.current_animation != name_:
		_spieler.play(name_, 0.3)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var kamera := get_viewport().get_camera_3d()
	if not kamera or (kamera.global_position.distance_to(global_position) > 22 and runde.is_empty()):
		return
	var dt := minf(delta, 0.05)
	_gehen(dt, kamera)
	_spieler.advance(dt)
	_gesicht(dt, kamera)


func _gehen(dt: float, kamera: Camera3D) -> void:
	if spricht:
		var k := kamera.global_position - global_position
		rotation.y = lerp_angle(rotation.y, atan2(k.x, k.z), minf(1, dt * 5))
		rede -= dt
		if mund < 0 and rede <= 0:
			bewegung(_still)
			return
		_rede_zeit -= dt
		if _rede_zeit <= 0:
			_rede_zeit = randf_range(3.0, 5.0)
			_rede = "sprechen_beide" if _rede == "sprechen" else "sprechen"
		bewegung(_rede)
		return
	if runde.is_empty():
		if ruhe != null:
			rotation.y = lerp_angle(rotation.y, ruhe, minf(1, dt * 3))
		bewegung(_still)
		return
	if _pause > 0:
		_pause -= dt
		bewegung(_still)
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


## Dreht einen Knochen zusaetzlich zur laufenden Bewegung um die Achsen der Figur (x nach unten, y nach links)
func _drehen(k: String, unten: float, links: float, neu := false) -> void:
	var a: Quaternion = _achsen[k]
	var d := a.inverse() * Quaternion(Vector3.UP, links) * Quaternion(Vector3.RIGHT, unten) * a
	var basis_ := _knochen.get_bone_rest(_nr[k]).basis.get_rotation_quaternion() if neu else _knochen.get_bone_pose_rotation(_nr[k])
	_knochen.set_bone_pose_rotation(_nr[k], basis_ * d)


func _heben(k: String, hoch: float) -> void:
	_knochen.set_bone_pose_position(_nr[k], _knochen.get_bone_rest(_nr[k]).origin + (_achsen.kopf as Quaternion).inverse() * Vector3(0, hoch, 0))


func _gesicht(dt: float, kamera: Camera3D) -> void:
	_zeit += dt
	# Blick: zur Kamera, sonst langsam durch den Raum. x nach links, y nach unten, im Bogenmass
	var k := to_local(kamera.global_position) - Vector3(0, 1.58, 0)
	var ziel := Vector2(0.35 * sin(_zeit * 0.31) * sin(_zeit * 0.13 + 1), 0.06 * sin(_zeit * 0.23))
	if k.length() < NAH:
		var links := atan2(k.x, k.z)
		if absf(links) < 1.75:
			ziel = Vector2(clampf(links, -1.05, 1.05), clampf(-atan2(k.y, Vector2(k.x, k.z).length()), -0.35, 0.4))
	_blick = _blick.lerp(ziel, minf(1, dt * 4))
	_drehen("brust", 0, _blick.x * 0.15)
	_drehen("kopf", _blick.y * 0.7, _blick.x * 0.62)
	var rest := (ziel - _blick * Vector2(0.77, 0.7)).clamp(Vector2(-0.42, -0.25), Vector2(0.42, 0.25))
	for a in ["auge_l", "auge_r"]:
		_drehen(a, rest.y, rest.x, true)
	# Blinzeln
	_blinzeln -= dt
	if _blinzeln < 0:
		_blinzeln = randf_range(2.0, 5.0)
	var zu := maxf(0, 1 - absf(_blinzeln - 0.08) / 0.08)
	_drehen("lid", rest.y * 0.5 + zu * 1.05, 0, true)
	# Mund und Brauen
	var auf := maxf(0, sin(_zeit * 13.0) * 0.55 + sin(_zeit * 8.1 + 1) * 0.5) * (0.6 + 0.4 * sin(_zeit * 1.9)) if spricht and rede > 0 else 0.0
	if mund >= 0:
		auf = mund
	_mund = lerpf(_mund, auf, minf(1, dt * 18))
	_heben("kiefer", -0.0125 * _mund)
	_heben("brauen", 0.004 * maxf(0, sin(_zeit * 1.7)) if spricht else 0.0)
