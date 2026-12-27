extends Control
## Drei Spielchen zur Auflockerung: Flipper, Kicker, Kisten stapeln. Freiwillig, ohne Einfluss auf den Spielstand.
## Jedes Spiel rechnet in einem Feld von 1000 x 700 und zeichnet sich selbst.

signal zu

const TEXTE := {
	"flipper": [{"fr": "Flipper", "de": "Flipper"}, {"fr": "Touchez pour lancer la bille. À gauche et à droite : les flippers.", "de": "Tippen startet die Kugel. Links und rechts tippen bewegt die Flipper."}],
	"kicker": [{"fr": "Baby-foot", "de": "Kicker"}, {"fr": "Glissez le doigt de haut en bas. Cinq buts pour gagner !", "de": "Finger hoch und runter schieben. Wer zuerst fünf Tore hat, gewinnt."}],
	"kisten": [{"fr": "Empilez les caisses !", "de": "Kisten stapeln"}, {"fr": "Touchez pour lâcher la caisse au bon moment.", "de": "Tippt im richtigen Moment, damit die Kiste fällt."}]}
const TINTE := Color(0.25, 0.22, 0.30)
const HELL := Color(0.99, 0.97, 0.94)

const Szene := preload("res://skripte/bonusszene.gd")

var art := ""
var feld: Feld
var _ui: Node
var _klang: Node
var _hinweis: Label
var _spiel: Node
var _d := {}            ## Rahmengeschichte aus dem Paket, leer ohne
var _szene: Szene
var _gefragt := false   ## die Frage kam in dieser Sitzung schon
var _runde := 0


func bauen(spiel: Node, welches: String) -> void:
	art = welches
	_spiel = spiel
	_d = spiel.kern.d.get("bonus", {}).get(art, {})
	_ui = spiel.ui
	_klang = spiel.klang
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var grund := ColorRect.new()
	grund.color = Color(0.87, 0.90, 0.95)
	grund.set_anchors_preset(PRESET_FULL_RECT)
	grund.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(grund)
	var kopf := HBoxContainer.new()
	kopf.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	kopf.offset_left = 20
	kopf.offset_right = -14
	kopf.offset_top = 14
	kopf.add_theme_constant_override("separation", 10)
	kopf.mouse_filter = MOUSE_FILTER_IGNORE
	var titel: Label = _ui._zeile(kopf, _ui._beide(TEXTE[art][0]).replace("\n", "  ·  "), 28, _ui.AKZENT)
	titel.size_flags_horizontal = SIZE_EXPAND_FILL
	titel.mouse_filter = MOUSE_FILTER_IGNORE
	feld = {"flipper": Flipper, "kicker": Kicker, "kisten": Kisten}[art].new()
	feld.set_anchors_preset(PRESET_FULL_RECT)
	feld.offset_top = 70
	feld.offset_bottom = -44
	feld.rekord = int(Speicher.lesen("bonus").get(art, 0))
	feld.geschichte(_d)
	feld.laut.connect(func(n: String) -> void: _klang.signal_(n))
	feld.ende.connect(_ende)
	add_child(feld)
	_ui._knopf(kopf, "bonus_neu", "Rejouer", neu, 120)
	_ui._knopf(kopf, "bonus_zu", "Quitter", _hinaus, 120)
	add_child(kopf)
	_hinweis = Label.new()
	_hinweis.text = _ui.typo(_ui._beide(TEXTE[art][1]).replace("\n", "  ·  "))
	_hinweis.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_hinweis.offset_top = -38
	_hinweis.offset_bottom = -8
	_hinweis.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hinweis.add_theme_font_size_override("font_size", 16 if _ui.de else 20)
	_hinweis.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_hinweis)
	neu()
	if _offen():
		_szene_an(_d.avant, {}, {"fr": "Jouer", "de": "Spielen"})


## Die Geschichte dazu gibt es einmal je Ermittlung
func _offen() -> bool:
	return not _d.is_empty() and not _spiel.xp.geloest("bonus", art)


func _szene_an(saetze: Array, frage: Dictionary, knopf: Dictionary) -> void:
	_szene_weg()
	feld.finger.clear()
	feld.process_mode = Node.PROCESS_MODE_DISABLED
	_szene = Szene.new()
	add_child(_szene)
	_szene.bauen(_spiel, _d, saetze, frage, knopf)
	_szene.weg.connect(_szene_weg)
	_szene.gewertet.connect(func(gut: bool) -> void: _spiel.bonus_werten(art, gut))


func _szene_weg() -> void:
	if is_instance_valid(_szene):
		_szene.abbauen()
	_szene = null
	feld.process_mode = Node.PROCESS_MODE_INHERIT


## Wer mitgespielt hat, bekommt danach die Frage, auch ohne Rekord
func _nachher() -> void:
	if not _offen() or _gefragt or not feld.gespielt():
		return
	_gefragt = true
	var fall: String = feld.fall()
	var frage: Dictionary = _d.question.get(fall, _d.question.get("*", {})).duplicate(true)
	if _d.has("titres"):
		frage.choix = feld.antworten()
	_szene_an(_d.apres[fall] + _d.get("suite", []), frage, {"fr": "Retour au jeu", "de": "Zurück zum Spiel"})


func _hinaus() -> void:
	if not is_instance_valid(_szene):
		_nachher()
		if is_instance_valid(_szene):
			return
	zu.emit()


func neu() -> void:
	_szene_weg()
	_gefragt = false
	_runde += 1
	for n in ["bonus_1", "bonus_2"]:
		if is_instance_valid(_ui.knoepfe.get(n)):
			_ui.knoepfe[n].get_parent().queue_free()
		_ui.knoepfe.erase(n)
	feld.finger.clear()
	feld.neu()
	if art == "kicker":
		var k := HBoxContainer.new()
		k.add_theme_constant_override("separation", 20)
		k.set_anchors_and_offsets_preset(PRESET_CENTER)
		k.grow_horizontal = GROW_DIRECTION_BOTH
		k.grow_vertical = GROW_DIRECTION_BOTH
		add_child(k)
		for n in [1, 2]:
			var b: Button = _ui._knopf(k, "bonus_%d" % n, _ui._beide([{"fr": "1 joueur", "de": "gegen den Computer"}, {"fr": "2 joueurs", "de": "zu zweit an einem Gerät"}][n - 1]), func() -> void:
				feld.los(n)
				k.queue_free()
				_ui.knoepfe.erase("bonus_1")
				_ui.knoepfe.erase("bonus_2"), 250)
			b.custom_minimum_size.y = 96
			b.add_theme_font_size_override("font_size", 28)


func _ende() -> void:
	var runde := _runde
	get_tree().create_timer(2.0).timeout.connect(func() -> void:
		if is_inside_tree() and runde == _runde and not is_instance_valid(_szene):
			_nachher())
	if feld.punkte > feld.rekord and art != "kicker":
		feld.rekord = feld.punkte
		var w := Speicher.lesen("bonus")
		w[art] = feld.punkte
		Speicher.schreiben("bonus", w)


func abbauen() -> void:
	_szene_weg()
	for n: String in ["bonus_neu", "bonus_zu", "bonus_1", "bonus_2"]:
		_ui.knoepfe.erase(n)
	visible = false
	queue_free()


## Fuer die Browsertests
func zustand() -> Dictionary:
	var z := feld.zustand()
	z.merge({"szene": _szene.zustand() if is_instance_valid(_szene) else null, "art": art, "punkte": feld.punkte, "aus": feld.aus, "finger": feld.finger.size()})
	return z


const Speicher := preload("res://skripte/speicher.gd")


# =============== Gemeinsames ===============

class Feld extends Control:
	signal laut(n: String)
	signal ende
	const G := Vector2(1000, 700)
	var finger := {}      ## Nummer -> Ort im Feld. Safari vergibt beliebige Nummern, die Maus hat -1
	var punkte := 0
	var rekord := 0
	var aus := false
	var _m := 1.0
	var _o := Vector2.ZERO
	var _finger_zeit := -10000

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_STOP

	func neu() -> void:
		pass

	func schritt(_dt: float) -> void:
		pass

	func malen() -> void:
		pass

	func runter(_nr: int, _p: Vector2) -> void:
		pass

	func zustand() -> Dictionary:
		return {}

	func geschichte(_d: Dictionary) -> void:
		pass

	## Fuer die Rahmengeschichte: Wurde gespielt, und wie ging es aus?
	func gespielt() -> bool:
		return punkte > 0

	func fall() -> String:
		return ""

	func antworten() -> Array:
		return []

	func fertig() -> void:
		aus = true
		ende.emit()

	func _notification(was: int) -> void:
		if was == NOTIFICATION_APPLICATION_FOCUS_OUT or was == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			finger.clear()

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventScreenTouch:
			_finger_zeit = Time.get_ticks_msec()
			_taste(e.index, e.pressed and not e.canceled, e.position)
		elif e is InputEventScreenDrag:
			_finger_zeit = Time.get_ticks_msec()
			if finger.has(e.index):
				finger[e.index] = _ins_feld(e.position)
		elif e.device == InputEvent.DEVICE_ID_EMULATION or Time.get_ticks_msec() - _finger_zeit < 1000:
			pass
		elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			_taste(-1, e.pressed, e.position)
		elif e is InputEventMouseMotion and finger.has(-1):
			finger[-1] = _ins_feld(e.position)
		accept_event()

	func _taste(nr: int, an: bool, p: Vector2) -> void:
		if an:
			finger[nr] = _ins_feld(p)
			runter(nr, finger[nr])
		else:
			finger.erase(nr)

	func _ins_feld(p: Vector2) -> Vector2:
		return (p - _o) / _m

	func _process(dt: float) -> void:
		schritt(minf(dt, 0.05))
		queue_redraw()

	func _draw() -> void:
		_m = minf(size.x / G.x, size.y / G.y)
		_o = (size - G * _m) / 2
		draw_set_transform(_o, 0, Vector2(_m, _m))
		malen()

	func kasten(r: Rect2, farbe: Color, rund := 0.0, linie := Color.TRANSPARENT, dick := 3) -> void:
		var s := StyleBoxFlat.new()
		s.bg_color = farbe
		s.set_corner_radius_all(int(rund))
		if linie.a > 0:
			s.border_color = linie
			s.set_border_width_all(dick)
		draw_style_box(s, r)

	func schrift(t: String, mitte: Vector2, gross: int, farbe := TINTE) -> void:
		var f := get_theme_default_font()
		var b := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, gross)
		draw_string(f, mitte + Vector2(-b.x / 2, gross * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, gross, farbe)

	func tafel(oben: String, unten: String) -> void:
		kasten(Rect2(270, 265, 460, 170), HELL, 24, Color(0.86, 0.71, 0.70), 4)
		schrift(oben, Vector2(500, 325), 42, Color(0.60, 0.27, 0.27))
		schrift(unten, Vector2(500, 388), 24)


# =============== Flipper ===============

class Flipper extends Feld:
	const R := 11.0
	const ZUG := 620.0       ## Gefaelle des Tisches
	const ARM := 67.0
	const RUHE := 0.46
	const HOCH := -0.50
	const ANGEL := [Vector2(158, 612), Vector2(324, 612)]
	const PILZE := [[Vector2(165, 235), 32.0, Color(0.95, 0.62, 0.60)], [Vector2(317, 235), 32.0, Color(0.58, 0.72, 0.90)], [Vector2(241, 335), 34.0, Color(0.97, 0.80, 0.50)]]
	const PFOSTEN := [Vector2(92, 432), Vector2(390, 432)]
	const GASSEN := [Vector2(171, 112), Vector2(241, 104), Vector2(311, 112)]
	const TISCH := Vector2(240, 0)

	var ort := Vector2.ZERO
	var fahrt := Vector2.ZERO
	var kugeln := 3
	var wartet := true
	var tor := false          ## Klappe zur Abschussbahn
	var winkel := [RUHE, RUHE]
	var dreh := [0.0, 0.0]
	var licht := [false, false, false]
	var faktor := 1
	var blitz := [0.0, 0.0, 0.0, 0.0, 0.0]
	var _waende: Array[PackedVector2Array] = []
	var marke := {}          ## Rekord einer Figur aus dem Paket: {nom, points}
	var _still := 0.0
	var _zeit := 0.0         ## seit dem Abschuss
	var _gerettet := false   ## frueh verlorene Kugel kommt einmal zurueck
	var _meldung := 0.0
	var _drin := -1

	func _init() -> void:
		super()
		var bogen := PackedVector2Array([Vector2(20, 520), Vector2(20, 190)])
		for i in range(1, 25):
			var a := PI + PI * i / 24.0
			bogen.append(Vector2(260 + 240 * cos(a), 190 + 172 * sin(a)))
		bogen.append(Vector2(500, 660))
		bogen.append(Vector2(462, 660))
		bogen.append(Vector2(462, 200))
		_waende.append(bogen)
		_waende.append(PackedVector2Array([Vector2(20, 520), Vector2(150, 606)]))
		_waende.append(PackedVector2Array([Vector2(462, 520), Vector2(332, 606)]))
		# Abweiser: lenken die Kugel vom Rand zu den Pilzen
		_waende.append(PackedVector2Array([Vector2(20, 205), Vector2(66, 262), Vector2(20, 335)]))
		_waende.append(PackedVector2Array([Vector2(462, 215), Vector2(416, 268), Vector2(462, 335)]))
		for x in [136, 206, 276, 346]:
			_waende.append(PackedVector2Array([Vector2(x, 92), Vector2(x, 126)]))

	func neu() -> void:
		punkte = 0
		kugeln = 3
		aus = false
		faktor = 1
		licht = [false, false, false]
		_gerettet = false
		_meldung = 0.0
		_bereit()

	func _bereit() -> void:
		wartet = true
		tor = false
		ort = Vector2(481, 645)
		fahrt = Vector2.ZERO
		_still = 0.0

	func runter(_nr: int, _p: Vector2) -> void:
		if wartet and not aus:
			wartet = false
			fahrt = Vector2(0, -randf_range(930, 1120))
			_zeit = 0.0
			laut.emit("schrauber")

	func gedrueckt(seite: int) -> bool:
		for p: Vector2 in finger.values():
			if (p.x < 500) == (seite == 0):
				return true
		return Input.is_physical_key_pressed(KEY_LEFT if seite == 0 else KEY_RIGHT)

	func schritt(dt: float) -> void:
		_zeit += dt
		_meldung = maxf(0, _meldung - dt)
		for i in 5:
			blitz[i] = maxf(0, blitz[i] - dt * 5)
		if wartet and not aus and Input.is_physical_key_pressed(KEY_SPACE):
			runter(-2, Vector2.ZERO)
		var n := maxi(1, ceili(dt * 480))
		var h := dt / n
		for s in n:
			for i in 2:
				var soll := HOCH if gedrueckt(i) and not aus else RUHE
				var alt: float = winkel[i]
				winkel[i] = move_toward(alt, soll, h * (17.0 if soll == HOCH else 9.0))
				dreh[i] = (winkel[i] - alt) / h
			if not wartet and not aus:
				_teil(h)

	func _teil(h: float) -> void:
		fahrt.y += ZUG * h
		fahrt = fahrt.limit_length(1250)
		ort += fahrt * h
		for w in _waende:
			for i in w.size() - 1:
				_an_strecke(w[i], w[i + 1], R, 0.42)
		if not tor and ort.x < 448:
			tor = true
		if tor:
			_an_strecke(Vector2(462, 200), Vector2(498, 158), R, 0.4)
		for i in 3:
			var p: Array = PILZE[i]
			var d: Vector2 = ort - p[0]
			if d.length() < p[1] + R:
				var q := d.normalized() if d.length() > 0.01 else Vector2.UP
				ort = p[0] + q * (p[1] + R + 0.1)
				fahrt = fahrt.bounce(q) * 0.5 + q * 430
				blitz[i] = 1.0
				punkte += 50 * faktor
				laut.emit("klick")
		for i in 2:
			var d: Vector2 = ort - PFOSTEN[i]
			if d.length() < 15 + R:
				var q := d.normalized() if d.length() > 0.01 else Vector2.UP
				ort = PFOSTEN[i] + q * (15.1 + R)
				fahrt = fahrt.bounce(q) * 0.6 + q * 190
				blitz[3 + i] = 1.0
				punkte += 10 * faktor
				laut.emit("klick")
		var in_gasse := -1
		for i in 3:
			if ort.distance_to(GASSEN[i]) < 20:
				in_gasse = i
		if in_gasse >= 0 and in_gasse != _drin and not licht[in_gasse]:
			licht[in_gasse] = true
			punkte += 100 * faktor
			laut.emit("notiz")
			if false not in licht:
				punkte += 500 * faktor
				faktor = mini(faktor + 1, 5)
				licht = [false, false, false]
				laut.emit("richtig")
		_drin = in_gasse
		for i in 2:
			var a: Vector2 = ANGEL[i]
			var b := spitze(i)
			var q := Geometry2D.get_closest_point_to_segment(ort, a, b)
			var d := ort - q
			if d.length() < R + 9:
				var nrm := d.normalized() if d.length() > 0.01 else Vector2.UP
				ort = q + nrm * (R + 9.05)
				# Geschwindigkeit des Arms an der Beruehrstelle. Rechts laeuft der Winkel gespiegelt
				var arm := q - a
				var w: float = dreh[i] * (1 if i == 0 else -1)
				var v := Vector2(-arm.y, arm.x) * w
				var rel := (fahrt - v).dot(nrm)
				if rel < 0:
					fahrt -= nrm * rel * (1.0 + (0.45 if absf(w) > 1 else 0.25))
		# Liegt die Kugel irgendwo fest, bekommt sie einen Schubs
		_still = _still + h if fahrt.length() < 25 and not gedrueckt(0) and not gedrueckt(1) else 0.0
		if _still > 1.2:
			_still = 0
			fahrt += Vector2(randf_range(-160, 160), -260)
		if tor == false and ort.y > 640 and fahrt.length() < 40:
			_bereit()  # zu schwach abgeschossen
		if ort.y > 712 or not Rect2(-20, -20, 560, 760).has_point(ort):
			if _zeit < 12 and not _gerettet:
				_gerettet = true
				_meldung = 2.0
				laut.emit("notiz")
			else:
				kugeln -= 1
				_gerettet = false
				laut.emit("hilfe")
				if kugeln == 0:
					fertig()
			_bereit()

	func spitze(i: int) -> Vector2:
		var a: float = winkel[i]
		return ANGEL[i] + Vector2(cos(a) * (1 if i == 0 else -1), sin(a)) * ARM

	func _an_strecke(a: Vector2, b: Vector2, r: float, feder: float) -> void:
		var q := Geometry2D.get_closest_point_to_segment(ort, a, b)
		var d := ort - q
		var l := d.length()
		if l < r and l > 0.0001:
			var n := d / l
			ort = q + n * r
			var v := fahrt.dot(n)
			if v < 0:
				fahrt -= n * v * (1 + (feder if v < -60 else 0.0))

	func malen() -> void:
		var t := TISCH
		kasten(Rect2(t.x - 8, -4, 536, 712), Color(0.72, 0.45, 0.43), 40)
		kasten(Rect2(t.x + 6, 6, 508, 694), Color(0.93, 0.95, 0.985), 34)
		var innen := PackedVector2Array()
		for p in _waende[0]:
			innen.append(p + t)
		# Verzierung: weiche Kreise auf dem Tisch
		for k in 4:
			draw_circle(t + Vector2(241, 280), 190 - k * 40, Color(0.80 + k * 0.03, 0.87 + k * 0.02, 0.95, 0.55), true, -1, true)
		schrift("LE DERNIER DÉPART", t + Vector2(241, 480), 24, Color(0.62, 0.70, 0.82))
		schrift("× %d" % faktor, t + Vector2(241, 520), 30, Color(0.80, 0.55, 0.53))
		draw_polyline(innen, Color(0.36, 0.42, 0.58), 7, true)
		for i in range(1, _waende.size()):
			var w := _waende[i]
			var l := PackedVector2Array()
			for p in w:
				l.append(t + p)
			if w.size() == 3:
				draw_colored_polygon(l, Color(0.60, 0.78, 0.66))
			draw_polyline(l, Color(0.36, 0.42, 0.58), 7, true)
			for p in l:
				draw_circle(p, 3.5, Color(0.36, 0.42, 0.58), true, -1, true)
		if tor:
			draw_line(t + Vector2(462, 200), t + Vector2(498, 158), Color(0.80, 0.55, 0.53), 5, true)
		for i in 3:
			draw_circle(t + GASSEN[i], 19, Color(1.0, 0.86, 0.48) if licht[i] else Color(0.84, 0.88, 0.94), true, -1, true)
			schrift("ART"[i], t + GASSEN[i], 24, TINTE if licht[i] else Color(0.55, 0.60, 0.70))
			var p: Array = PILZE[i]
			draw_circle(t + p[0] + Vector2(3, 6), p[1], Color(0.3, 0.35, 0.5, 0.22), true, -1, true)
			draw_circle(t + p[0], p[1] + blitz[i] * 5, HELL, true, -1, true)
			draw_circle(t + p[0], p[1] - 6 + blitz[i] * 5, (p[2] as Color).lerp(Color.WHITE, blitz[i] * 0.45), true, -1, true)
			schrift("50", t + p[0], 20, HELL if blitz[i] < 0.5 else TINTE)
		for i in 2:
			draw_circle(t + PFOSTEN[i], 15 + blitz[3 + i] * 3, Color(0.60, 0.78, 0.66), true, -1, true)
			draw_circle(t + PFOSTEN[i], 7, HELL, true, -1, true)
			var a: Vector2 = t + ANGEL[i]
			var b := t + spitze(i)
			for f: Array in [[11.0, Color(0.60, 0.27, 0.27)], [7.0, Color(0.93, 0.58, 0.55)]]:
				draw_line(a, b, f[1], f[0] * 2, true)
				draw_circle(a, f[0] + 1, f[1], true, -1, true)
				draw_circle(b, f[0], f[1], true, -1, true)
		if not aus:
			draw_circle(t + ort + Vector2(2, 4), R, Color(0.2, 0.2, 0.3, 0.25), true, -1, true)
			draw_circle(t + ort, R, Color(0.55, 0.58, 0.66), true, -1, true)
			draw_circle(t + ort - Vector2(3, 3), 5, Color(0.93, 0.95, 1.0), true, -1, true)
		schrift("SCORE", Vector2(118, 70), 22, Color(0.45, 0.45, 0.55))
		schrift(str(punkte), Vector2(118, 115), 46)
		schrift("RECORD", Vector2(882, 70), 22, Color(0.45, 0.45, 0.55))
		schrift(str(maxi(rekord, punkte)), Vector2(882, 115), 46)
		if not marke.is_empty():
			schrift(marke.nom, Vector2(882, 180), 22, Color(0.45, 0.45, 0.55))
			schrift(str(int(marke.points)), Vector2(882, 220), 38, Color(0.36, 0.55, 0.42) if punkte >= marke.points else TINTE)
		for i in kugeln:
			draw_circle(Vector2(88 + i * 30, 170), 10, Color(0.55, 0.58, 0.66), true, -1, true)
		for i in 2:
			var m := Vector2(118 if i == 0 else 882, 560)
			draw_circle(m, 62, Color(0.93, 0.58, 0.55, 0.9 if gedrueckt(i) else 0.35), true, -1, true)
			var s := -1 if i == 0 else 1
			draw_colored_polygon(PackedVector2Array([m + Vector2(24 * s, 0), m + Vector2(-14 * s, -26), m + Vector2(-14 * s, 26)]), HELL)
		if _meldung > 0:
			kasten(Rect2(t.x + 101, 370, 280, 60), HELL, 18, Color(0.60, 0.78, 0.66), 4)
			schrift("Encore un essai !", t + Vector2(241, 399), 26)
		if aus:
			tafel("Partie terminée", "%d points" % punkte)

	func geschichte(d: Dictionary) -> void:
		marke = d.get("marke", {})

	func fall() -> String:
		return "record" if punkte >= marke.get("points", INF) else "normal"

	func zustand() -> Dictionary:
		return {"wartet": wartet, "kugeln": kugeln, "links": gedrueckt(0), "rechts": gedrueckt(1), "ort": [ort.x, ort.y]}


# =============== Kicker ===============

class Kicker extends Feld:
	const R := 13.0
	const OBEN := 60.0
	const UNTEN := 640.0
	const MITTE := 350.0
	const TOR := 125.0
	const ZIEL := 5
	## [Ort der Stange, Mannschaft, Figuren, Abstand, Weg nach oben und unten]
	const STANGEN := [[70.0, 0, 1, 0.0, 110.0], [190.0, 0, 2, 220.0, 120.0], [310.0, 1, 3, 185.0, 82.0], [430.0, 0, 3, 185.0, 82.0],
		[570.0, 1, 3, 185.0, 82.0], [690.0, 0, 3, 185.0, 82.0], [810.0, 1, 2, 220.0, 120.0], [930.0, 1, 1, 0.0, 110.0]]
	const FARBE := [Color(0.90, 0.50, 0.48), Color(0.42, 0.58, 0.82)]
	var ball := Vector2(500, 350)
	var fahrt := Vector2.ZERO
	var tore := [0, 0]
	var schub := [0.0, 0.0]   ## Stellung der Stangen je Mannschaft, -1 bis 1
	var spieler_zahl := 0
	var pause := 0.0
	var jubel := -1
	var _tritt := {}
	var _irrt := 0.0
	var _irrt_uhr := 0.0
	var _still := 0.0

	func neu() -> void:
		tore = [0, 0]
		punkte = 0
		aus = false
		spieler_zahl = 0
		schub = [0.0, 0.0]
		jubel = -1
		_anstoss(randi() % 2)

	func los(n: int) -> void:
		spieler_zahl = n
		pause = 0.8

	func _anstoss(zu_wem: int) -> void:
		ball = Vector2(500, MITTE)
		fahrt = Vector2(-300 if zu_wem == 0 else 300, 0).rotated(randf_range(-0.6, 0.6))
		pause = 1.1
		_still = 0.0

	func schritt(dt: float) -> void:
		for k: Vector2i in _tritt.keys():
			_tritt[k] -= dt * 5
			if _tritt[k] <= 0:
				_tritt.erase(k)
		if spieler_zahl == 0 or aus:
			return
		for seite in 2:
			var soll: float = schub[seite]
			var schnell := 9.0
			if seite == 1 and spieler_zahl == 1:
				_irrt_uhr -= dt
				if _irrt_uhr <= 0:
					_irrt_uhr = randf_range(0.35, 0.8)
					_irrt = randf_range(-70, 70)
				soll = _bot(1)
				schnell = 1.25
			else:
				for p: Vector2 in finger.values():
					if spieler_zahl == 1 or (p.x < 500) == (seite == 0):
						soll = clampf((p.y - MITTE) / 220.0, -1, 1)
				var t := [[KEY_W, KEY_S], [KEY_UP, KEY_DOWN]][seite] as Array
				for k in 2:
					if Input.is_physical_key_pressed(t[k]) or (spieler_zahl == 1 and Input.is_physical_key_pressed([KEY_UP, KEY_DOWN][k])):
						soll = -1.0 if k == 0 else 1.0
						schnell = 3.5
			schub[seite] = move_toward(schub[seite], soll, dt * schnell)
		if pause > 0:
			pause -= dt
			if pause <= 0:
				jubel = -1
			return
		var n := maxi(1, ceili(dt * 240))
		for i in n:
			if pause <= 0 and not aus:
				_teil(dt / n)

	## Der Computer schiebt die naechste Figur der wichtigsten Stange vor den Ball
	func _bot(seite: int) -> float:
		var beste: Array = []
		for s: Array in STANGEN:
			if s[1] == seite and (s[0] > ball.x - 10) == (seite == 1) and (beste.is_empty() or absf(s[0] - ball.x) < absf(beste[0] - ball.x)):
				beste = s
		if beste.is_empty():
			return 0.0
		var nah := INF
		for i in beste[2]:
			var ruhe: float = MITTE + (i - (beste[2] - 1) / 2.0) * beste[3]
			var d: float = ball.y + _irrt - ruhe
			if absf(d) < absf(nah):
				nah = d
		return clampf(nah / beste[4], -1, 1)

	func figur(s: Array, i: int) -> Vector2:
		return Vector2(s[0], MITTE + (i - (s[2] - 1) / 2.0) * s[3] + schub[s[1]] * s[4])

	func _teil(h: float) -> void:
		ball += fahrt * h
		fahrt *= 1.0 - 0.10 * h
		if ball.y < OBEN + R or ball.y > UNTEN - R:
			ball.y = clampf(ball.y, OBEN + R, UNTEN - R)
			fahrt.y = -fahrt.y * 0.95
			laut.emit("klick")
		if ball.x < 30 + R or ball.x > 970 - R:
			if absf(ball.y - MITTE) < TOR - 6:
				if ball.x < 18 or ball.x > 982:
					_tor(1 if ball.x < 500 else 0)
				return
			ball.x = clampf(ball.x, 30 + R, 970 - R)
			fahrt.x = -fahrt.x * 0.9
			laut.emit("klick")
		for j in STANGEN.size():
			var s: Array = STANGEN[j]
			var vor := 1 if s[1] == 0 else -1
			# Baelle von hinten laesst die eigene Mannschaft durch
			if fahrt.x * vor > 40 or absf(ball.x - s[0]) > 15 + R:
				continue
			for i in s[2]:
				var p := figur(s, i)
				if absf(ball.y - p.y) < 25 + R:
					var ab := (ball.y - p.y) / (25 + R)
					fahrt = Vector2(vor, 0).rotated((ab * 0.75 + randf_range(-0.12, 0.12)) * vor) * randf_range(600, 820)
					ball.x = s[0] + vor * (15 + R)
					_tritt[Vector2i(j, i)] = 1.0
					laut.emit("klick")
					break
		if absf(fahrt.x) < 150:
			fahrt.x = 150 * (1 if fahrt.x >= 0 else -1)
		_still = _still + h if fahrt.length() < 190 else 0.0
		if _still > 2:
			_still = 0
			fahrt = fahrt.rotated(randf_range(-0.7, 0.7)) * 2.2

	func _tor(fuer: int) -> void:
		tore[fuer] += 1
		punkte = tore[0]
		jubel = fuer
		laut.emit("richtig" if fuer == 0 or spieler_zahl == 2 else "hilfe")
		if tore[fuer] >= ZIEL:
			fertig()
			return
		_anstoss(1 - fuer)

	func malen() -> void:
		kasten(Rect2(0, 30, 1000, 640), Color(0.70, 0.50, 0.38), 26)
		kasten(Rect2(26, 56, 948, 588), Color(0.66, 0.82, 0.68), 10)
		for i in 6:
			draw_rect(Rect2(30 + i * 156.7, 60, 78, 580), Color(1, 1, 1, 0.10))
		var w := Color(1, 1, 1, 0.75)
		draw_line(Vector2(500, 60), Vector2(500, 640), w, 4)
		draw_arc(Vector2(500, MITTE), 80, 0, TAU, 48, w, 4, true)
		draw_circle(Vector2(500, MITTE), 7, w, true, -1, true)
		for s in 2:
			var x := 0.0 if s == 0 else 970.0
			kasten(Rect2(x, MITTE - TOR, 30, TOR * 2), FARBE[s].darkened(0.25), 4)
			draw_rect(Rect2(30 if s == 0 else 850, MITTE - 150, 120, 300), w, false, 4)
		draw_circle(ball + Vector2(3, 5), R, Color(0.1, 0.25, 0.15, 0.25), true, -1, true)
		draw_circle(ball, R, Color(1, 0.99, 0.95), true, -1, true)
		draw_arc(ball, R, 0, TAU, 24, Color(0.4, 0.4, 0.45), 2, true)
		for j in STANGEN.size():
			var s: Array = STANGEN[j]
			draw_line(Vector2(s[0] + 3, 34), Vector2(s[0] + 3, 668), Color(0.1, 0.25, 0.15, 0.18), 8)
			draw_line(Vector2(s[0], 30), Vector2(s[0], 670), Color(0.78, 0.80, 0.85), 8)
			draw_line(Vector2(s[0] - 2, 30), Vector2(s[0] - 2, 670), Color(0.96, 0.97, 1.0), 2)
			for i in s[2]:
				var p := figur(s, i)
				var vor := 1 if s[1] == 0 else -1
				var t: float = _tritt.get(Vector2i(j, i), 0.0)
				var f: Color = FARBE[s[1]]
				kasten(Rect2(p.x - 9 + vor * (6 + 14 * t), p.y - 13, 18, 26), f.darkened(0.35), 6)
				kasten(Rect2(p.x - 14, p.y - 26, 28, 52), f, 10, f.darkened(0.25), 2)
				draw_circle(p, 11, Color(0.97, 0.86, 0.76), true, -1, true)
		schrift(str(tore[0]), Vector2(440, 6), 52, FARBE[0].darkened(0.2))
		schrift(":", Vector2(500, 2), 44)
		schrift(str(tore[1]), Vector2(560, 6), 52, FARBE[1].darkened(0.2))
		if aus:
			var rot: bool = tore[0] >= ZIEL
			tafel(("Rouge gagne !" if rot else "Bleu gagne !") if spieler_zahl == 2 else "Gagné !" if rot else "Perdu !", "%d : %d" % [tore[0], tore[1]])
		elif jubel >= 0 and pause > 0:
			kasten(Rect2(390, 180, 220, 84), HELL, 22, FARBE[jubel], 4)
			schrift("But !", Vector2(500, 222), 44, FARBE[jubel].darkened(0.3))

	func gespielt() -> bool:
		return tore[0] + tore[1] > 0

	func fall() -> String:
		return "deux" if spieler_zahl == 2 else "arret" if not aus else "gagne" if tore[0] >= ZIEL else "perdu"

	func zustand() -> Dictionary:
		return {"tore": tore, "schub": schub, "spieler": spieler_zahl, "ort": [ball.x, ball.y]}


# =============== Kisten stapeln ===============

class Kisten extends Feld:
	const H := 78.0
	const BODEN := 640.0
	var turm := []           ## [Mitte, Breite, Farbton, Titel]
	var titel := []          ## Bildtitel fuer die Kisten, leer ohne Paket
	var _nr := 0
	var haengt := {}
	var faellt := {}
	var truemmer := []
	var leben := 3
	var uhr := 0.0
	var kamera := 0.0
	var lob := 0.0
	var lob_text := ""

	func neu() -> void:
		clip_contents = true
		titel.shuffle()
		_nr = 0
		turm = []
		truemmer = []
		faellt = {}
		leben = 3
		punkte = 0
		aus = false
		kamera = 0.0
		lob = 0.0
		uhr = randf() * TAU
		_naechste()

	func _naechste() -> void:
		haengt = {"b": maxf(105, randf_range(140, 185) - turm.size() * 2.0), "ton": randf(), "titel": titel[_nr % titel.size()] if titel.size() else ""}
		_nr += 1

	func kran() -> float:
		var weit := minf(290, 220 + turm.size() * 7.0)
		return 500 + sin(uhr) * weit

	func oben() -> float:
		return BODEN - turm.size() * H

	func runter(_nr: int, _p: Vector2) -> void:
		if not aus and faellt.is_empty() and not haengt.is_empty():
			faellt = {"x": kran(), "y": kamera_y() + 150, "v": 0.0, "b": haengt.b, "ton": haengt.ton, "titel": haengt.titel}
			haengt = {}
			laut.emit("klick")

	func kamera_y() -> float:
		return -kamera

	func schritt(dt: float) -> void:
		uhr += dt * minf(3.0, 1.45 + turm.size() * 0.07)
		lob = maxf(0, lob - dt)
		kamera = lerpf(kamera, maxf(0, (turm.size() - 3) * H), 1 - exp(-dt * 4))
		if not faellt.is_empty():
			faellt.v += 1900 * dt
			faellt.y += faellt.v * dt
			if faellt.y >= oben() - H / 2:
				_landen()
		for t: Dictionary in truemmer:
			t.v += Vector2(0, 1500) * dt
			t.p += t.v * dt
			t.w += t.d * dt
		truemmer = truemmer.filter(func(t: Dictionary) -> bool: return t.p.y < 1100 - kamera)

	func _landen() -> void:
		var x: float = faellt.x
		var daneben := false
		var genau := false
		if turm.is_empty():
			x = clampf(x, 330, 670)
		else:
			var u: Array = turm[-1]
			var d: float = x - u[0]
			daneben = absf(d) > u[1] / 2  # der Schwerpunkt muss auf der unteren Kiste liegen
			genau = absf(d) < 9
			if genau:
				x = u[0]
		if daneben:
			leben -= 1
			var s := signf(x - turm[-1][0])
			truemmer.append({"p": Vector2(x, oben() - H / 2), "v": Vector2(s * 170, -120), "w": 0.0, "d": s * 3.5, "b": faellt.b, "ton": faellt.ton, "titel": faellt.titel})
			laut.emit("hilfe")
			faellt = {}
			if leben == 0:
				fertig()
			else:
				_naechste()
			return
		turm.append([x, faellt.b, faellt.ton, faellt.titel])
		punkte += 3 if genau else 1
		lob = 0.9
		lob_text = "Parfait ! +3" if genau else "+1"
		laut.emit("richtig" if genau else "klick")
		faellt = {}
		_naechste()

	func _kiste(m: Vector2, b: float, ton: float, name_: String, w := 0.0) -> void:
		draw_set_transform(_o + m * _m, w, Vector2(_m, _m))
		var holz := Color(0.90, 0.74, 0.54).lerp(Color(0.84, 0.66, 0.48), ton)
		var r := Rect2(-b / 2, -H / 2, b, H)
		kasten(r, holz, 4, holz.darkened(0.28), 3)
		for i in range(1, 4):
			draw_line(Vector2(-b / 2 + 4, -H / 2 + i * H / 4), Vector2(b / 2 - 4, -H / 2 + i * H / 4), holz.darkened(0.14), 2)
		for s in [-1, 1]:
			draw_rect(Rect2(s * (b / 2 - 12) - 7, -H / 2 + 4, 14, H - 8), holz.lightened(0.14))
		if name_ != "":
			var gross := 21
			while gross > 11 and get_theme_default_font().get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, gross).x > b - 18:
				gross -= 1
			kasten(Rect2(-b / 2 + 5, -17, b - 10, 34), HELL, 3)
			schrift(name_, Vector2.ZERO, gross)
			draw_set_transform(_o, 0, Vector2(_m, _m))
			return
		kasten(Rect2(-24, -19, 48, 38), HELL, 3)
		var rot := Color(0.80, 0.40, 0.36)
		for s in [-1, 1]:
			draw_line(Vector2(s * 9, 12), Vector2(s * 9, -4), rot, 4)
			draw_colored_polygon(PackedVector2Array([Vector2(s * 9 - 7, -3), Vector2(s * 9 + 7, -3), Vector2(s * 9, -13)]), rot)
		draw_set_transform(_o, 0, Vector2(_m, _m))

	func malen() -> void:
		# Halle: Backstein, unten der Boden
		kasten(Rect2(120, 0, 760, 700), Color(0.94, 0.90, 0.86), 20)
		for i in 9:
			var y := fposmod(i * 90.0 + kamera * 0.5, 810.0) - 60
			for k in 4:
				var x := 165.0 + k * 180 + (90 if i % 2 else 0)
				if y > 6 and y < 660 and x < 790:
					kasten(Rect2(x, y, 70, 26), Color(0.90, 0.82, 0.77), 4)
		var b := BODEN + kamera
		if b < 700:
			draw_rect(Rect2(120, b, 760, 700 - b), Color(0.70, 0.71, 0.76))
			for i in 10:
				draw_rect(Rect2(126 + i * 76, b, 38, 9), Color(0.97, 0.82, 0.45))
		for i in turm.size():
			var y := BODEN - i * H - H / 2 + kamera
			if y < 760:
				_kiste(Vector2(turm[i][0], y), turm[i][1], turm[i][2], turm[i][3])
		for t: Dictionary in truemmer:
			_kiste(t.p + Vector2(0, kamera), t.b, t.ton, t.titel, t.w)
		# Kran
		var x := kran()
		draw_rect(Rect2(120, 14, 760, 20), Color(0.45, 0.58, 0.76))
		for i in 19:
			draw_line(Vector2(124 + i * 40, 32), Vector2(144 + i * 40, 16), Color(0.62, 0.73, 0.88), 3)
		kasten(Rect2(x - 38, 6, 76, 36), Color(0.96, 0.76, 0.42), 8, Color(0.78, 0.56, 0.26))
		var tief := 150 - H / 2 - 14
		draw_line(Vector2(x, 42), Vector2(x, tief), Color(0.35, 0.36, 0.42), 4)
		draw_arc(Vector2(x, tief + 4), 9, -0.6, PI + 0.4, 16, Color(0.35, 0.36, 0.42), 5, true)
		if not haengt.is_empty() and not aus:
			for s in [-1, 1]:
				draw_line(Vector2(x, tief), Vector2(x + s * haengt.b * 0.36, 150 - H / 2), Color(0.35, 0.36, 0.42), 3, true)
			_kiste(Vector2(x, 150), haengt.b, haengt.ton, haengt.titel)
		if not faellt.is_empty():
			_kiste(Vector2(faellt.x, faellt.y + kamera), faellt.b, faellt.ton, faellt.titel)
		if lob > 0:
			schrift(lob_text, Vector2(500, 250 - (0.9 - lob) * 40), 40, Color(0.60, 0.27, 0.27, minf(1, lob * 2)))
		schrift("CAISSES", Vector2(60, 90), 20, Color(0.45, 0.45, 0.55))
		schrift(str(turm.size()), Vector2(60, 135), 48)
		schrift("SCORE", Vector2(60, 210), 20, Color(0.45, 0.45, 0.55))
		schrift(str(punkte), Vector2(60, 255), 48)
		schrift("RECORD", Vector2(940, 90), 20, Color(0.45, 0.45, 0.55))
		schrift(str(maxi(rekord, punkte)), Vector2(940, 135), 48)
		for i in 3:
			kasten(Rect2(26 + i * 24, 310, 20, 20), Color(0.86, 0.66, 0.46) if i < leben else Color(0.80, 0.82, 0.86), 4)
		if aus:
			tafel("Partie terminée", "%d caisses · %d points" % [turm.size(), punkte])

	func geschichte(d: Dictionary) -> void:
		titel = d.get("titres", []).duplicate()

	func gespielt() -> bool:
		return turm.size() > 0

	func fall() -> String:
		return "haut" if turm.size() >= 6 else "bas"

	## Die unterste Kiste und zwei andere, moeglichst aus dem Stapel
	func antworten() -> Array:
		var unten: String = turm[0][3]
		var andere := []
		var stapel := turm.map(func(k: Array) -> String: return k[3])
		stapel.shuffle()
		for n: String in stapel + titel:
			if n != unten and n not in andere and andere.size() < 2:
				andere.append(n)
		return [{"fr": unten, "ok": true}, {"fr": andere[0]}, {"fr": andere[1]}]

	func zustand() -> Dictionary:
		return {"kisten": turm.size(), "leben": leben, "kran": kran(), "turm": turm[-1][0] if turm.size() else 500.0, "faellt": not faellt.is_empty()}
