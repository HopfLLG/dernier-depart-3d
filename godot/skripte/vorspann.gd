extends Node3D
## Vor und nach dem Fall: Rundumfotos zum Durchlaufen, Videoanruf, Stationen am Tisch, Zugfahrt, Brief.
## Alle Bilder, Texte und Orte kommen aus dem geschuetzten Paket.

signal fertig
signal zum_titel

const Fenster := preload("res://skripte/fenster.gd")
const Bildnis := preload("res://skripte/bildnis.gd")
const Stationen := preload("res://skripte/stationen.gd")
const Speicher := preload("res://skripte/speicher.gd")
const MERK := "vorspann_stand"
const LAT_MIN := -0.6
const LAT_MAX := 0.45
const WEIT := 40.0
const RUNDUM := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D foto : source_color, filter_linear, repeat_enable;
varying vec3 richtung;
void vertex() { richtung = VERTEX; }
void fragment() {
	vec3 r = normalize(richtung);
	ALBEDO = texture(foto, vec2(atan(r.z, r.x) / TAU, 0.5 - asin(clamp(r.y, -1.0, 1.0)) / PI)).rgb;
}"""

var spiel: Node
var ui: CanvasLayer
var klang: Node
var d := {}
var dateien := {}
var st := {}          ## wird gespeichert
var zeilen := []
var i := 0
var offen := false    ## ein Satz steht da
var _danach := Callable()
var _antwort = null
var _titel = null
var _kamera := Camera3D.new()
var _kugel := MeshInstance3D.new()
var _foto: ShaderMaterial
var _lon := 0.0
var _lat := 0.0
var _ziel = null
var _beschaeftigt := false
var _schwarz := ColorRect.new()
var _pfeile := Control.new()
var _pfeil_liste := []
var _beruehrt := {}
var _ebenen := {}
var _anruf: SubViewport
var _telefon: PanelContainer
var tafel: PanelContainer
var tafel_inhalt: VBoxContainer
var _roller: ScrollContainer
var _tafel_name := ""
var stationen: Node
var _ton := AudioStreamPlayer.new()
var tonstueck := ""
var _druck := Vector2.INF
var _finger := -10000
var _finger_nr := 0  ## wie in spieler.gd: Nummern sind auf dem iPad beliebig
var _reise: Control
var _tisch: Node3D
const KICKER_ORT := "escalier"
const KICKER_PFEIL := {"id": "kicker", "u": 0.56, "v": 0.525, "fr": "Baby-foot", "de": "Kicker", "nach": null, "zeilen": null, "tut": "kicker", "erst_nach": null}
var _bahnhof: TextureRect
var _bilanz := ""
var _sagt := ""


func bauen(s: Node, daten: Dictionary, dat: Dictionary) -> void:
	spiel = s
	ui = s.ui
	klang = s.klang
	d = daten
	dateien = dat
	position.y = 400
	_kamera.fov = 66
	_kamera.far = 100
	add_child(_kamera)
	var m := SphereMesh.new()
	m.radius = 50
	m.height = 100
	_kugel.mesh = m
	_kugel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_foto = ShaderMaterial.new()
	_foto.shader = Shader.new()
	_foto.shader.code = RUNDUM
	_kugel.material_override = _foto
	add_child(_kugel)
	add_child(_ton)
	_ton.finished.connect(ton_aus)
	_pfeile.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pfeile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ganz_unten(_pfeile)
	_schwarz.color = Color(0.13, 0.12, 0.16, 1)
	_schwarz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_schwarz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ganz_unten(_schwarz)
	ui.wurzel.move_child(_pfeile, 0)
	stationen = Stationen.new()
	stationen.v = self
	add_child(stationen)
	_kamera.current = true
	get_viewport().scaling_3d_scale = 1.0


func _ganz_unten(k: Control) -> void:
	ui.wurzel.add_child(k)
	ui.wurzel.move_child(k, 0)


func abbauen() -> void:
	for b: Node in [_anruf, stationen.bildnis]:
		if is_instance_valid(b):
			b.render_target_update_mode = SubViewport.UPDATE_DISABLED
	ton_aus()
	klang.schweig()
	for k: Node in [_schwarz, _pfeile, _telefon, tafel, _reise, _bahnhof]:
		if is_instance_valid(k):
			k.queue_free()
	ui.dialog({})
	get_viewport().scaling_3d_scale = 0.75
	queue_free()


static func gespeichert() -> bool:
	return not Speicher.lesen(MERK).is_empty()


static func vergessen() -> void:
	Speicher.schreiben(MERK, {})


func merken() -> void:
	Speicher.schreiben(MERK, st)


func beginnen(weiter_: bool) -> void:
	st = Speicher.lesen(MERK) if weiter_ else {}
	if st.is_empty():
		st = {"szene": "schule", "station": d.schule.start, "gesehen": []}
	match st.szene:
		"schule":
			_ankommen(st.station)
		"zeitung", "zeugen":
			await _ankommen(d.schule.tisch, true)
			stationen.oeffnen(st.szene)
		_:
			reise(false)


func rueckfahrt(bilanz: String) -> void:
	_bilanz = bilanz
	st = {"szene": "zurueck", "gesehen": []}
	reise(true)


# --- Rundumfotos ---

static func richtung(p: Dictionary) -> Vector3:
	var lon: float = p.u * TAU
	var lat: float = (0.5 - p.v) * PI
	return Vector3(cos(lon) * cos(lat), sin(lat), sin(lon) * cos(lat))


func _bild(n: String) -> Texture2D:
	var b := Image.new()
	b.load_webp_from_buffer(dateien["schule/%s.webp" % n])
	return ImageTexture.create_from_image(b)


func drehen(p: Dictionary, sofort := false) -> void:
	var lat := clampf((0.5 - p.v) * PI, LAT_MIN, LAT_MAX)
	if sofort:
		_lon = p.u * TAU
		_lat = lat
		_ziel = null
	else:
		_druck = Vector2.INF
		_ziel = Vector2(_lon + angle_difference(_lon, p.u * TAU), lat)


func _ankommen(id: String, still := false) -> void:
	_beschaeftigt = true
	st.station = id
	merken()
	_pfeile_weg()
	_telefon_weg()
	zeigen()
	var t := create_tween()
	t.tween_property(_schwarz, "color:a", 1.0, 0.25)
	await t.finished
	var s: Dictionary = d.schule.stationen[id]
	# Erst das alte Bild freigeben: zwei Panoramen auf einmal waeren 67 MB
	_foto.set_shader_parameter("foto", null)
	await get_tree().process_frame
	_foto.set_shader_parameter("foto", _bild(s.bild))
	_kamera.fov = 66
	_kugel.visible = true
	drehen(s.vue, true)
	for n: String in _ebenen:
		_ebenen[n].queue_free()
	_ebenen = {}
	if _anruf:
		_anruf.queue_free()
		_anruf = null
	if id == d.schule.tisch:
		_blatt("zeitung", d.schule.tisch_ecken)
	await get_tree().process_frame
	t = create_tween()
	t.tween_property(_schwarz, "color:a", 0.0, 0.4)
	_beschaeftigt = false
	if still:
		zeigen()
		return
	_kicker(id)
	_pfeile_bauen(s.pfeile + ([KICKER_PFEIL] if id == KICKER_ORT else []))
	if not s.ankunft.is_empty() and id not in st.gesehen:
		st.gesehen.append(id)
		if id == d.schule.start:
			_telefon_an()
		sagen(s.ankunft, _telefon_weg)
	elif id == d.schule.anruf:
		_anrufen()
	else:
		zeigen()


func _anrufen() -> void:
	_beschaeftigt = true
	zeigen()
	await get_tree().create_timer(0.8).timeout
	klang.signal_("notiz")
	drehen(d.schule.tafel_mitte)
	create_tween().tween_property(_kamera, "fov", 84.0, 1.4)
	await get_tree().create_timer(1.4).timeout
	klang.signal_("notiz")
	_anruf = Bildnis.new()
	_anruf.bauen(d.schule.anrufer, Vector2i(960, 540), Color(0.66, 0.74, 0.86), 36.0)
	add_child(_anruf)
	var x: Dictionary = d.text
	_anruf.beschriften([
		{"balken": Color(0.25, 0.27, 0.38, 0.75), "ort": Vector2.ZERO, "gross": Vector2(960, 52)},
		{"text": x.anruf_kopf, "ort": Vector2(24, 6), "gross": Vector2(600, 40), "schrift": 27},
		{"text": x.anruf_zeit, "ort": Vector2(736, 6), "gross": Vector2(200, 40), "schrift": 27, "lage": HORIZONTAL_ALIGNMENT_RIGHT},
		{"balken": Color(0.25, 0.27, 0.38, 0.75), "ort": Vector2(0, 474), "gross": Vector2(960, 66)},
		{"text": x.anruf_name, "ort": Vector2(0, 482), "gross": Vector2(960, 50), "schrift": 32, "lage": HORIZONTAL_ALIGNMENT_CENTER}])
	_legen("tafel", d.schule.tafel, _anruf.get_texture())
	_beschaeftigt = false
	sagen(d.schule.gespraech, _abschied, d.schule.antwort, d.text.anruf)


func _abschied() -> void:
	klang.signal_("richtig")
	sagen(d.schule.abschied, func() -> void:
		_beschaeftigt = true
		zeigen()
		drehen(d.schule.umdrehen)
		await get_tree().create_timer(1.5).timeout
		_ankommen(d.schule.tisch), null, d.text.anruf)


## Ein Bild auf vier Ecken im Foto legen, etwa auf die Tafel. Gesucht ist die Ebene, in der die Ecken ein Parallelogramm bilden.
func _legen(n: String, ecken: Array, bild: Texture2D) -> void:
	var r: Array[Vector3] = []
	for e: Dictionary in ecken:
		r.append(richtung(e))
	var b := Basis(r[2], -r[1], -r[3])
	var t := b.inverse() * -r[0]
	var p := [r[0], r[1] * t.y, r[2] * t.x, r[3] * t.z]
	var gross := 0.0
	for q: Vector3 in p:
		gross = maxf(gross, q.length())
	var f := SurfaceTool.new()
	f.begin(Mesh.PRIMITIVE_TRIANGLES)
	var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for k in [0, 1, 2, 0, 2, 3]:
		f.set_uv(uv[k])
		f.add_vertex(p[k] / gross * WEIT * 0.6)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = bild
	m.render_priority = 1
	var k := MeshInstance3D.new()
	k.mesh = f.commit()
	k.material_override = m
	add_child(k)
	_ebenen[n] = k


## Zeitung bzw. Brief auf dem Tisch, einmal gezeichnet
func _blatt(art: String, ecken: Array) -> void:
	var s := SubViewport.new()
	s.size = Vector2i(512, 512)
	s.transparent_bg = true
	s.disable_3d = true
	s.render_target_update_mode = SubViewport.UPDATE_ONCE
	var blatt := func(ort: Vector2, gross: Vector2, dreh: float, farbe: Color) -> ColorRect:
		var schatten := ColorRect.new()
		schatten.color = Color(0, 0, 0, 0.22)
		schatten.size = gross
		schatten.position = ort + Vector2(7, 9)
		schatten.rotation = dreh
		s.add_child(schatten)
		var b := ColorRect.new()
		b.color = farbe
		b.size = gross
		b.position = ort
		b.rotation = dreh
		s.add_child(b)
		return b
	var zeile := func(wo: Node, text: String, y: float, breit: float, schrift: int, farbe: Color, lage := HORIZONTAL_ALIGNMENT_CENTER) -> void:
		var l := Label.new()
		l.text = text
		l.position = Vector2(20, y)
		l.size.x = breit - 40
		l.horizontal_alignment = lage
		l.add_theme_font_size_override("font_size", schrift)
		l.add_theme_color_override("font_color", farbe)
		wo.add_child(l)
	var strich := func(wo: Node, r: Rect2, farbe: Color) -> void:
		var c := ColorRect.new()
		c.color = farbe
		c.position = r.position
		c.size = r.size
		wo.add_child(c)
	if art == "zeitung":
		blatt.call(Vector2(86, 40), Vector2(400, 400), 0.13, Color(0.91, 0.89, 0.83))
		var b: ColorRect = blatt.call(Vector2(44, 72), Vector2(400, 400), -0.05, Color(0.96, 0.94, 0.89))
		var x: Array = d.text.zeitung
		var dunkel := Color(0.16, 0.14, 0.13)
		zeile.call(b, x[0], 12, 400.0, 44, dunkel)
		strich.call(b, Rect2(20, 74, 360, 4), dunkel)
		zeile.call(b, x[1], 80, 400.0, 18, dunkel)
		zeile.call(b, x[2], 108, 400.0, 36, dunkel)
		zeile.call(b, x[3], 150, 400.0, 36, dunkel)
		strich.call(b, Rect2(20, 214, 160, 150), Color(0.55, 0.53, 0.48))
		for k in 7:
			strich.call(b, Rect2(196, 216 + k * 22, 184, 9), Color(0.73, 0.70, 0.64))
	else:
		var b: ColorRect = blatt.call(Vector2(66, 66), Vector2(372, 410), -0.07, Color(0.985, 0.975, 0.95))
		var x: Array = d.text.brief
		var blau := Color(0.17, 0.27, 0.48)
		zeile.call(b, x[0], 22, 372.0, 40, blau)
		for k in 8:
			strich.call(b, Rect2(42, 96 + k * 28, 150 if k == 7 else 288, 7), Color(0.60, 0.64, 0.72))
		zeile.call(b, x[1], 330, 350.0, 34, blau, HORIZONTAL_ALIGNMENT_RIGHT)
	add_child(s)
	_legen("tisch", ecken, s.get_texture())


# --- Kicker im Treppenhaus ---

func _kicker(id: String) -> void:
	if is_instance_valid(_tisch):
		_tisch.queue_free()
	_tisch = null
	if id != KICKER_ORT:
		return
	_tisch = preload("res://skripte/geraete.gd").bauen("kicker")
	var r := richtung({"u": KICKER_PFEIL.u, "v": 0.5})
	_tisch.position = Vector3(r.x, 0, r.z) * 3.5 + Vector3(0, -1.55, 0)
	_tisch.rotation.y = atan2(-r.x, -r.z) + 0.35
	add_child(_tisch)


# --- Pfeile ---

func _pfeile_weg() -> void:
	for c in _pfeile.get_children():
		c.queue_free()
	_pfeil_liste = []


func _pfeile_bauen(liste: Array) -> void:
	_pfeile_weg()
	for p: Dictionary in liste:
		var b: Button = ui._knopf(_pfeile, "pfeil_" + str(p.id), ui._beide(p), _pfeil.bind(p))
		if p.tut == "kicker":
			b.add_theme_stylebox_override("normal", ui._kasten(Color(0.86, 0.94, 0.87), 22, 18, Color(0.55, 0.73, 0.60)))
		elif p.nach != null or p.tut != null:
			b.add_theme_stylebox_override("normal", ui._kasten(ui.MARKIERT, 22, 18, Color(0.86, 0.68, 0.36)))
		b.add_theme_font_size_override("font_size", 24)
		var h: Button = null
		if p.nach != null or (p.tut != null and p.tut != "kicker"):
			h = ui._knopf(_pfeile, "rand_" + str(p.id), ui._beide(p), drehen.bind(p))
			h.add_theme_font_size_override("font_size", 19)
			var z := Polygon2D.new()
			z.color = ui.AKZENT
			z.name = "zeiger"
			h.add_child(z)
		_pfeil_liste.append({"p": p, "knopf": b, "rand": h})


func _pfeil(p: Dictionary) -> void:
	if _beschaeftigt or offen:
		return
	_beruehrt[p.id] = true
	if p.nach != null:
		klang.signal_("tuer")
		_ankommen(p.nach)
	elif p.zeilen != null:
		sagen(p.zeilen)
	elif p.tut == "kicker":
		spiel.bonus_auf("kicker")
	elif p.tut == "tisch":
		klang.signal_("nehmen")
		_pfeile_weg()
		if st.szene == "zurueck":
			_brief()
		else:
			stationen.oeffnen("zeitung")


func _pfeile_setzen() -> void:
	var g: Vector2 = ui.wurzel.size
	var frei: bool = not offen and not _beschaeftigt and not spiel._karte and not is_instance_valid(tafel)
	for x: Dictionary in _pfeil_liste:
		var r := richtung(x.p) * 30.0
		var welt := _kamera.global_position + r
		var hinten := _kamera.is_position_behind(welt)
		var o := _kamera.unproject_position(welt)
		var b: Button = x.knopf
		var drin := not hinten and Rect2(b.size.x * 0.4, 60, g.x - b.size.x * 0.8, g.y - 110).has_point(o)
		b.visible = frei and drin
		b.position = (o - b.size / 2).round()
		if x.rand:
			var h: Button = x.rand
			h.visible = frei and not drin and (x.p.erst_nach == null or _beruehrt.has(x.p.erst_nach))
			var links := angle_difference(_lon, x.p.u * TAU) < 0
			h.position = Vector2(34 if links else g.x - h.size.x - 34, g.y * 0.5)
			var s := -1 if links else 1
			var m := Vector2(-8 if links else h.size.x + 8, h.size.y / 2)
			h.get_node("zeiger").polygon = PackedVector2Array([m + Vector2(0, -11), m + Vector2(0, 11), m + Vector2(15 * s, 0)])


# --- Handy-Nachricht ---

func _telefon_an() -> void:
	klang.signal_("notiz")
	_telefon = PanelContainer.new()
	_telefon.add_theme_stylebox_override("panel", ui._kasten(Color(0.90, 0.95, 0.90, 0.97), 24, 26, Color(0.62, 0.77, 0.66)))
	_telefon.custom_minimum_size.x = 440
	_telefon.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_telefon.offset_top = 150
	_telefon.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui.wurzel.add_child(_telefon)
	ui.wurzel.move_child(_telefon, 2)
	_telefon_text()


func _telefon_text() -> void:
	for c in _telefon.get_children():
		_telefon.remove_child(c)
		c.queue_free()
	var l := VBoxContainer.new()
	l.add_theme_constant_override("separation", 10)
	_telefon.add_child(l)
	ui._zeile(l, "Messages · " + d.schule.nachricht.expediteur, 18, ui.LEISE)
	ui._satz(l, d.schule.nachricht.fr, 25)
	if ui.de:
		ui._zeile(l, d.schule.nachricht.de, 19, ui.LEISE)


func _telefon_weg() -> void:
	if is_instance_valid(_telefon):
		_telefon.queue_free()
	_telefon = null


# --- Saetze ---

## Zeigt Saetze nacheinander, dann geht es weiter. antwort: ein Antwortknopf statt „Continuer“ am Ende
func sagen(liste: Array, danach := Callable(), antwort = null, titel = null) -> void:
	zeilen = liste
	i = 0
	offen = true
	_danach = danach
	_antwort = antwort
	_titel = titel
	_sagt = ""
	zeigen()


func weiter() -> void:
	if not offen:
		return
	if i < zeilen.size() - 1:
		i += 1
		zeigen()
	elif _antwort == null:
		_ende()


func waehlen(_id: String) -> void:
	if offen and _antwort != null and i == zeilen.size() - 1:
		_ende()


func _ende() -> void:
	# In einer Station bleibt der letzte Satz als Aufgabe stehen
	var f := _danach
	_danach = Callable()
	if not f.is_valid() and is_instance_valid(tafel):
		return
	offen = false
	zeigen()
	if f.is_valid():
		f.call()


func noch_einmal() -> void:
	ton_aus()
	_sagt = ""
	zeigen()


## Oberflaeche an den Zustand anpassen, auch nach dem Sprachwechsel
func zeigen() -> void:
	var ort: String = Fenster.klar(d.text.schule.fr)
	var ziel := ""
	var uhr := ""
	if st.szene in ["reise", "zurueck"] and is_instance_valid(_reise):
		ort = _reise.get_meta("ort")
		uhr = _reise.get_meta("uhr")
	elif st.has("station"):
		if st.station in [d.schule.anruf, d.schule.tisch]:
			uhr = "A318"
		if not offen and not _beschaeftigt and not is_instance_valid(tafel):
			ziel = ui._beide(d.text.brief_ziel if st.szene == "zurueck" else d.schule.stationen[st.station].ziel)
	ui.kopf(ort, uhr, ziel, 0, false)
	ui.knoepfe.carnet.visible = false
	ui.passer(st.szene in ["schule", "zeitung", "zeugen", "reise"])
	if is_instance_valid(_telefon):
		_telefon_text()
	for x: Dictionary in _pfeil_liste:
		x.knopf.text = ui._beide(x.p)
		if x.rand:
			x.rand.text = ui._beide(x.p)
	if not offen or zeilen.is_empty():
		ui.dialog({})
		klang.schweig()
		_sagt = ""
		if _anruf:
			_anruf.reden(false)
		return
	var l: Dictionary = zeilen[i]
	var wer: Dictionary = spiel.kern.d.personen[l.qui]
	var letzte := i == zeilen.size() - 1
	var x := {"wer": l.qui, "text": l, "name": wer, "farbe": wer.get("farbe", ""), "stimme": klang.hat_stimme(l.qui, l.fr) and spiel.regler.stimmen and spiel.regler.ton}
	if _titel != null:
		x.titel = _titel
	if letzte and _antwort != null:
		x.antworten = [_antwort]
	elif letzte and not _danach.is_valid() and is_instance_valid(tafel):
		x.antworten = []
	ui.dialog(x)
	var satz := "%d|%s" % [i, l.fr]
	if satz != _sagt:
		_sagt = satz
		if is_instance_valid(_anruf):
			drehen(d.schule.tafel_mitte)  # wer weggeschaut hat, sieht den Anruf wieder
		klang.schweig()
		if tonstueck == "":
			klang.sprich(l.qui, l.fr, 0.35)
		for b: Node in [_anruf, stationen.bildnis]:
			if is_instance_valid(b):
				b.reden(b.figur.person == l.qui, 0.6 + 0.055 * str(l.fr).length())


# --- Tafel fuer die Stationen ---

func tafel_neu(name_: String, titel: Variant = null) -> VBoxContainer:
	var rollt := 0
	if is_instance_valid(tafel):
		if _tafel_name == name_:
			rollt = _roller.scroll_vertical
		tafel_weg()
	_tafel_name = name_
	tafel = PanelContainer.new()
	tafel.set_anchors_preset(Control.PRESET_FULL_RECT)
	tafel.offset_left = 30
	tafel.offset_right = -30
	tafel.offset_top = 70
	ui.wurzel.add_child(tafel)
	ui.wurzel.move_child(tafel, 2)
	_roller = ScrollContainer.new()
	_roller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_roller.scroll_deadzone = 10
	tafel.add_child(_roller)
	tafel_inhalt = VBoxContainer.new()
	tafel_inhalt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tafel_inhalt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tafel_inhalt.add_theme_constant_override("separation", 12)
	_roller.add_child(tafel_inhalt)
	if titel != null:
		ui._zeile(tafel_inhalt, ui._beide(titel).replace("\n", "  ·  "), 24, ui.AKZENT)
	_tafel_platz()
	if rollt:
		_rollen.call_deferred(rollt)
	return tafel_inhalt


func _rollen(y: int) -> void:
	await get_tree().process_frame
	if is_instance_valid(_roller):
		_roller.scroll_vertical = y


func tafel_weg() -> void:
	# Der Knopf, der das ausloest, meldet noch: erst danach freigeben
	if is_instance_valid(tafel):
		tafel.visible = false
		tafel.queue_free()
	tafel = null


func _tafel_platz() -> void:
	if is_instance_valid(tafel):
		tafel.offset_bottom = (ui._dialog.position.y - ui.wurzel.size.y - 10) if ui._dialog.visible else -14.0


# --- Hoertexte ---

func ton(stueck: String) -> void:
	if tonstueck == stueck:
		ton_aus()
		return
	klang.schweig()
	klang.leiser(true)
	_ton.stream = AudioStreamMP3.load_from_buffer(dateien["ton/%s.mp3" % stueck])
	_ton.play()
	tonstueck = stueck
	stationen.ton_steht()


func ton_aus() -> void:
	_ton.stop()
	klang.leiser(false)
	if tonstueck != "":
		tonstueck = ""
		stationen.ton_steht()


# --- Zugfahrt ---

func reise(zurueck: bool) -> void:
	st.szene = "zurueck" if zurueck else "reise"
	if not zurueck:
		merken()
	tafel_weg()
	_pfeile_weg()
	_kugel.visible = false
	_schwarz.color.a = 1.0
	_reise = Karte.new()
	_reise.d = d.reise.karte
	_reise.zurueck = zurueck
	_reise.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reise.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.wurzel.add_child(_reise)
	ui.wurzel.move_child(_reise, 2)
	_bahnhof = TextureRect.new()
	_bahnhof.texture = _bild("bahnhof")
	_bahnhof.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bahnhof.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bahnhof.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bahnhof.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.wurzel.add_child(_bahnhof)
	ui.wurzel.move_child(_bahnhof, 3)
	var recht := Label.new()
	recht.text = Fenster.typo(d.text.bild_recht)
	recht.position = Vector2(20, 74)
	recht.add_theme_font_size_override("font_size", 14)
	recht.add_theme_stylebox_override("normal", ui._kasten(Color(ui.FLAECHE, 0.8), 8, 8))
	_bahnhof.add_child(recht)
	_etappe(0)


func _etappe(n: int) -> void:
	var zurueck: bool = st.szene == "zurueck"
	var liste: Array = d.reise.zurueck if zurueck else d.reise.hin
	var e: Dictionary = liste[n]
	_bahnhof.visible = e.scene == "gare"
	_reise.set_meta("uhr", e.heure)
	_reise.set_meta("ort", d.text.am_bahnsteig if e.scene == "gare" else d.text.in_paris if e.scene == "paris" else d.text.reise_zurueck if zurueck else d.text.reise_hin)
	_reise.anteil = 0.0 if (e.scene == "carte" or (e.scene == "paris" and zurueck)) else 1.0
	_reise.faehrt = e.scene == "carte"
	_reise.uhren = [e.heure, d.reise.zurueck_bis if zurueck else d.reise.hin_bis]
	var ende := n == liste.size() - 1
	sagen([e.ligne], (func() -> void: _angekommen(zurueck)) if ende else _etappe.bind(n + 1),
		(d.text.gymnasium if zurueck else d.text.museum).merged({"id": "ankommen"}) if ende else null)


func _angekommen(zurueck: bool) -> void:
	if not zurueck:
		fertig.emit()
		return
	_reise.queue_free()
	_reise = null
	_bahnhof.queue_free()
	_bahnhof = null
	st.station = d.schule.tisch
	_foto.set_shader_parameter("foto", _bild(d.schule.stationen[d.schule.tisch].bild))
	_kugel.visible = true
	drehen({"u": 0.74, "v": 0.6}, true)
	_blatt("brief", d.schule.tisch_ecken)
	create_tween().tween_property(_schwarz, "color:a", 0.0, 0.6)
	var p: Dictionary = d.text.brief_pfeil.merged({"id": "brief", "nach": null, "zeilen": null, "tut": "tisch", "erst_nach": null})
	for x: Dictionary in d.schule.stationen[d.schule.tisch].pfeile:
		p.merge({"u": x.u, "v": x.v})
	_pfeile_bauen([p])
	sagen([d.reise.ankunft])


func _brief() -> void:
	klang.signal_("notiz")
	var b: Dictionary = d.reise.brief
	var l := tafel_neu("brief")
	var blau := Color(0.17, 0.27, 0.48)
	var absatz := func(t: Dictionary, groesse := 22) -> void:
		ui._zeile(l, Fenster.klar(t.fr), groesse, blau)
		if ui.de:
			ui._zeile(l, t.de, 17, ui.LEISE)
	absatz.call(b.salut, 28)
	for t: Dictionary in b.paragraphes:
		absatz.call(t)
	var n := 0
	for t: Dictionary in b.consignes:
		n += 1
		absatz.call({"fr": "%d.  %s" % [n, t.fr], "de": "     " + str(t.de)})
	absatz.call(b.fin)
	ui._zeile(l, b.signature, 28, blau).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if _bilanz != "":
		var z0: Label = ui._zeile(l, _bilanz, 22, ui.AKZENT)
		z0.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var z := HBoxContainer.new()
	z.add_theme_constant_override("separation", 10)
	l.add_child(z)
	ui._knopf(z, "brief_carnet", "Carnet d’enquête", func() -> void: spiel._carnet(), 200)
	ui._knopf(z, "brief_ende", "Écran de titre" + ("\nZum Startbild" if ui.de else ""), func() -> void: zum_titel.emit(), 200)
	zeigen()


func auffrischen() -> void:
	if is_instance_valid(tafel):
		if _tafel_name == "brief":
			_brief()
		else:
			stationen.zeigen()
	zeigen()


func _unhandled_input(e: InputEvent) -> void:
	# Waehrend das Spiel selbst den Blick fuehrt, zaehlt Wischen nicht
	if spiel._karte or _beschaeftigt or not _kugel.visible or is_instance_valid(tafel):
		_druck = Vector2.INF
		return
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		_finger = Time.get_ticks_msec()
		if e is InputEventScreenTouch and e.pressed:
			_finger_nr = e.index
		if e.index != _finger_nr:
			return
	elif not e is InputEventMouse or e.device == InputEvent.DEVICE_ID_EMULATION or Time.get_ticks_msec() - _finger < 1000:
		return
	if e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
		_druck = e.position if e.pressed else Vector2.INF
		# Im Anruf kehrt der Blick zum Bildschirm zurueck, ausser beim letzten Satz: „Retournez-vous !“
		if not e.pressed and is_instance_valid(_anruf) and offen and (_antwort != null or i < zeilen.size() - 1):
			drehen(d.schule.tafel_mitte)
	elif (e is InputEventScreenDrag or e is InputEventMouseMotion) and _druck != Vector2.INF:
		# Das Bild folgt dem Finger
		var k: float = deg_to_rad(_kamera.fov) / ui.wurzel.size.y
		var w: Vector2 = e.position - _druck
		_lon -= w.x * k
		_lat = clampf(_lat + w.y * k, LAT_MIN, LAT_MAX)
		_druck = e.position
		_ziel = null


func _process(dt: float) -> void:
	if _ziel != null and _druck == Vector2.INF:
		var a := 1.0 - exp(-dt * (2.0 if spiel.regler.ruhig else 3.2))
		_lon = lerpf(_lon, _ziel.x, a)
		_lat = lerpf(_lat, _ziel.y, a)
		if absf(_lon - _ziel.x) < 0.002:
			_ziel = null
	_kamera.basis = Basis.looking_at(Vector3(cos(_lon) * cos(_lat), sin(_lat), sin(_lon) * cos(_lat)))
	_pfeile_setzen()
	_tafel_platz()
	if klang.spricht():
		for b: Node in [_anruf, stationen.bildnis]:
			if is_instance_valid(b) and b.figur.spricht:
				b.figur.mund = klang.mund()
	if is_instance_valid(_reise) and _reise.faehrt:
		_reise.set_meta("uhr", _reise.uhr())
		ui.ort.text = "%s   %s" % [Fenster.typo(_reise.get_meta("ort")), _reise.get_meta("uhr")]


func zustand() -> Dictionary:
	return {"szene": st.szene, "station": st.get("station", ""), "offen": offen, "zeile": zeilen[i].fr if offen and i < zeilen.size() else "", "beschaeftigt": _beschaeftigt,
		"tafel": _tafel_name if is_instance_valid(tafel) else "", "lon": _lon, "z": st.get("z", {}), "t": st.get("t", {}), "ton": tonstueck, "faehrt": is_instance_valid(_reise) and _reise.anteil > 0 and _reise.anteil < 1}


## Vereinfachte Karte: Strecke, Orte, fahrender Zug
class Karte extends Control:
	const DAUER := 9.0
	var d := {}
	var zurueck := false
	var anteil := 0.0
	var faehrt := false
	var uhren := ["", ""]

	func _process(dt: float) -> void:
		if faehrt:
			anteil = minf(1.0, anteil + dt / DAUER)
			if anteil >= 1:
				faehrt = false
		queue_redraw()

	func _weich() -> float:
		return smoothstep(0.0, 1.0, anteil)

	func uhr() -> String:
		var m := []
		for t: String in uhren:
			m.append(int(t.get_slice(" h ", 0)) * 60 + int(t.get_slice(" h ", 1)))
		var j := roundi(lerpf(m[0], m[1], _weich()))
		return "%d h %02d" % [j / 60, j % 60]

	func _draw() -> void:
		var schrift := get_theme_default_font()
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.86, 0.91, 0.94))
		var m := minf(size.x / 1000.0, (size.y - 60) / 720.0)
		var o := Vector2((size.x - 1000 * m) / 2, 40)
		var an := func(p: Array) -> Vector2: return o + Vector2(p[0], p[1]) * m
		for g: Array in d.grenzen:
			var l := PackedVector2Array()
			for p: Array in g:
				l.append(an.call(p))
			for k in l.size() - 1:
				draw_dashed_line(l[k], l[k + 1], Color(0.62, 0.69, 0.76), 3, 12)
		for l: Array in d.laender:
			var g := schrift.get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
			draw_string(schrift, an.call([l[1], l[2]]) - Vector2(g.x / 2, 0), l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.62, 0.69, 0.76))
		var weg := PackedVector2Array()
		for p: Dictionary in d.orte:
			weg.append(an.call(p.p))
		if zurueck:
			weg.reverse()
		draw_polyline(weg, Color(1, 1, 1), 9, true)
		draw_polyline(weg, Color(0.70, 0.75, 0.82), 4, true)
		var lang := 0.0
		for k in weg.size() - 1:
			lang += weg[k].distance_to(weg[k + 1])
		var rest := lang * _weich()
		var bis := PackedVector2Array([weg[0]])
		for k in weg.size() - 1:
			var s := weg[k].distance_to(weg[k + 1])
			if rest <= s:
				bis.append(weg[k].lerp(weg[k + 1], rest / s))
				break
			bis.append(weg[k + 1])
			rest -= s
		if bis.size() > 1 and bis[0] != bis[1]:
			draw_polyline(bis, Color(0.86, 0.50, 0.48), 7, true)
		for p: Dictionary in d.orte:
			var w: Vector2 = an.call(p.p)
			draw_circle(w, 11, Color.WHITE)
			draw_circle(w, 7, Color(0.36, 0.44, 0.60))
			var g := schrift.get_string_size(p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
			draw_string(schrift, w + Vector2(-g.x / 2 + p.sx * (g.x / 2 + (34 if p.sx < 0 else 16)), p.sy * 24 + 7), p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.22, 0.19, 0.25))
		var z := bis[-1]
		draw_style_box(_wagen(Color(0.86, 0.45, 0.43), 12), Rect2(z - Vector2(25, 13), Vector2(50, 26)))
		draw_style_box(_wagen(Color(0.98, 0.95, 0.88), 3), Rect2(z - Vector2(15, 7), Vector2(30, 8)))

	func _wagen(f: Color, rund: int) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = f
		s.set_corner_radius_all(rund)
		return s
