extends Camera3D
## Ich-Ansicht: Tippen = gehen, Wischen = umsehen. Werte aus dem bisherigen Spiel.

signal getippt(ort: Vector2)
signal schritt
signal angekommen

const AUGEN := 1.58
const TEMPO := 2.4
const TEMPO_SANFT := 1.7
const NEIGUNG_MIN := -0.7
const NEIGUNG_MAX := 0.25
const NIVEAU := -0.05

var wege: RefCounted
var pfad := PackedVector2Array()
var ort := Vector2(2.6, 3.9)
var drehung := -PI / 2
var neigung := NIVEAU
var sanft := false
var gesperrt := true
var ziel_drehung = null
var ziel_neigung = null  ## im Gespraech: rueckt das Gesicht ueber das Dialogfenster
var _druck := Vector2.INF
var _letzte := Vector2.ZERO
var _druck_zeit := 0
var _finger_zeit := -10000
var _finger_nr := 0  ## Safari nummeriert Finger beliebig, nicht ab 0. Der zuletzt aufgesetzte zaehlt
var _wischt := false
var _takt := 0.0


func _unhandled_input(e: InputEvent) -> void:
	if gesperrt:
		_druck = Vector2.INF
		return
	# Finger kommen als Beruehrung und zusaetzlich als nachgeahmte Maus an. Nur eins davon darf zaehlen.
	if e is InputEventScreenTouch:
		_finger_zeit = Time.get_ticks_msec()
		if e.pressed:
			_finger_nr = e.index
		elif e.index != _finger_nr:
			return
		if e.canceled:
			_druck = Vector2.INF
		else:
			_taste(e.pressed, e.position)
	elif e is InputEventScreenDrag:
		_finger_zeit = Time.get_ticks_msec()
		if e.index == _finger_nr:
			_ziehen(e.position, true)
	elif e.device == InputEvent.DEVICE_ID_EMULATION or Time.get_ticks_msec() - _finger_zeit < 1000:
		return
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_taste(e.pressed, e.position)
	elif e is InputEventMouseMotion:
		_ziehen(e.position, false)


func _taste(gedrueckt: bool, stelle: Vector2) -> void:
	if gedrueckt:
		_druck = stelle
		_letzte = stelle
		_druck_zeit = Time.get_ticks_msec()
		_wischt = false
	elif _druck != Vector2.INF:
		_druck = Vector2.INF
		if not _wischt and Time.get_ticks_msec() - _druck_zeit < 600:
			getippt.emit(stelle)


func _ziehen(stelle: Vector2, finger: bool) -> void:
	if _druck == Vector2.INF:
		return
	if not _wischt and stelle.distance_to(_druck) > 9:
		_wischt = true
	if _wischt:
		# Finger: langsamer drehen und kaum neigen, sonst kippt der Blick an die Decke
		var k := (0.0022 if sanft else 0.0032) if finger else (0.0028 if sanft else 0.0045)
		var d := stelle - _letzte
		drehung += d.x * k
		ziel_neigung = null
		neigung = clampf(neigung + d.y * k * (0.4 if finger else 0.8), NEIGUNG_MIN, NEIGUNG_MAX)
		ziel_drehung = null
	_letzte = stelle


func gehe(nach: Vector2) -> bool:
	pfad = wege.weg(ort, nach)
	ziel_drehung = null
	return not pfad.is_empty()


func schaue(nach: Vector2) -> void:
	var d := nach - ort
	ziel_drehung = atan2(-d.x, -d.y)


## Neigung, bei der etwas auf Augenhoehe in der Mitte des freien Bildteils liegt. frei: Anteil des Bildes ueber dem Fenster
func ueber_fenster(frei: float) -> void:
	ziel_neigung = -clampf(atan((1.0 - clampf(frei, 0.3, 1.0) * 1.04) * tan(deg_to_rad(fov / 2))), 0.05, 0.40)


## Blickrichtung fuer einen Ort, zu dem man noch unterwegs ist
func schaue_von(von: Vector2, nach: Vector2) -> void:
	ziel_drehung = atan2(von.x - nach.x, von.y - nach.y)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	var schnell := TEMPO_SANFT if sanft else TEMPO
	if not gesperrt:
		_tasten(dt, schnell)
	if not pfad.is_empty():
		var v := pfad[0] - ort
		var l := v.length()
		if l <= schnell * dt:
			ort = pfad[0]
			pfad.remove_at(0)
			if pfad.is_empty():
				angekommen.emit()
		else:
			ort += v / l * schnell * dt
			_takt += schnell * dt
			if _takt > 0.72:
				_takt = 0
				schritt.emit()
		if l > 0.05 and _druck == Vector2.INF:
			drehung = lerp_angle(drehung, atan2(-v.x, -v.y), minf(1, dt * (2.5 if sanft else 4.0)))
		neigung = lerpf(neigung, NIVEAU, minf(1, dt * 2))
	elif ziel_drehung != null:
		drehung = lerp_angle(drehung, ziel_drehung, minf(1, dt * 4))
		if absf(angle_difference(drehung, ziel_drehung)) < 0.01:
			ziel_drehung = null
	if ziel_neigung != null and pfad.is_empty():
		neigung = lerpf(neigung, ziel_neigung, minf(1, dt * (2.0 if sanft else 3.0)))
		if not gesperrt and absf(neigung - ziel_neigung) < 0.005:
			ziel_neigung = null
	position = Vector3(ort.x, AUGEN, ort.y)
	rotation = Vector3(neigung, drehung, 0)


## Laptop: WASD bzw. ZQSD gehen, Pfeile links/rechts drehen
func _tasten(dt: float, schnell: float) -> void:
	var t := func(a: Key, b := KEY_NONE) -> float: return 1.0 if Input.is_physical_key_pressed(a) or (b != KEY_NONE and Input.is_physical_key_pressed(b)) else 0.0
	var dreh: float = t.call(KEY_LEFT) - t.call(KEY_RIGHT)
	var vor: float = t.call(KEY_W, KEY_UP) - t.call(KEY_S, KEY_DOWN)
	var quer: float = t.call(KEY_D) - t.call(KEY_A)
	if dreh:
		drehung += dreh * dt * (1.2 if sanft else 1.9)
		ziel_drehung = null
	if vor or quer:
		pfad = PackedVector2Array()
		ziel_drehung = null
		var v := (Vector2(-sin(drehung), -cos(drehung)) * vor + Vector2(cos(drehung), -sin(drehung)) * quer) * schnell * dt
		if wege.frei(ort + Vector2(v.x, 0)):
			ort.x += v.x
		if wege.frei(ort + Vector2(0, v.y)):
			ort.y += v.y
