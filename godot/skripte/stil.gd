extends CanvasLayer
## Gemeinsames Aussehen und die Eingabe des Klassencodes

signal code_eingegeben(code: String)
signal ohne_code
signal geklickt

const FLAECHE := Color(0.992, 0.972, 0.945, 0.95)
const SCHRIFT := Color(0.22, 0.19, 0.25)
const AKZENT := Color(0.60, 0.27, 0.27)
const LINIE := Color(0.86, 0.71, 0.70)
const TASTE := Color(0.885, 0.925, 0.970)
const TASTE_LINIE := Color(0.64, 0.74, 0.86)
const MARKIERT := Color(1.0, 0.89, 0.66)
const LAENGE := 8

var wurzel: Control
var knoepfe := {}
var _karte: Control
var _ziffern := ""
var _anzeige: Label
var _meldung: Label
var _tasten: Array[Button] = []


func grund() -> void:
	wurzel = Control.new()
	wurzel.set_anchors_preset(Control.PRESET_FULL_RECT)
	wurzel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wurzel.theme = _thema()
	add_child(wurzel)


func _kasten(farbe: Color, rand := 14, innen := 18, linie := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = farbe
	s.set_corner_radius_all(rand)
	s.content_margin_left = innen
	s.content_margin_right = innen
	s.content_margin_top = innen * 0.6
	s.content_margin_bottom = innen * 0.6
	if linie.a > 0:
		s.border_color = linie
		s.set_border_width_all(2)
	return s


func _thema() -> Theme:
	var t := Theme.new()
	t.default_font_size = 20
	var schrift := FontVariation.new()
	schrift.base_font = ThemeDB.fallback_font
	schrift.fallbacks = [load("res://schrift/leer.ttf")]
	t.default_font = schrift
	t.set_color("font_color", "Label", SCHRIFT)
	t.set_stylebox("panel", "PanelContainer", _kasten(FLAECHE, 16, 18, LINIE))
	for f in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		t.set_color(f, "Button", SCHRIFT)
	t.set_color("font_disabled_color", "Button", Color(SCHRIFT, 0.55))
	t.set_stylebox("normal", "Button", _kasten(TASTE, 12, 12, TASTE_LINIE))
	t.set_stylebox("hover", "Button", _kasten(Color(0.93, 0.955, 0.985), 12, 12, Color(0.48, 0.61, 0.78)))
	t.set_stylebox("pressed", "Button", _kasten(Color(0.965, 0.855, 0.850), 12, 12, Color(0.80, 0.56, 0.56)))
	t.set_stylebox("disabled", "Button", _kasten(Color(0.93, 0.92, 0.92), 12, 12, Color(0.84, 0.83, 0.84)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	return t


func _knopf(wo: Node, name_: String, text: String, tut: Callable, breite := 0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(breite, 48)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func() -> void: geklickt.emit())
	b.pressed.connect(tut)
	wo.add_child(b)
	knoepfe[name_] = b
	return b


func karte_weg() -> void:
	if _karte:
		_karte.queue_free()
		_karte = null


## Karte in der Bildmitte, gibt den Kasten fuer den Inhalt zurueck
func karte(titel: String, breite := 460) -> VBoxContainer:
	karte_weg()
	_karte = ColorRect.new()
	_karte.color = Color(0.36, 0.34, 0.45, 0.38)
	_karte.set_anchors_preset(Control.PRESET_FULL_RECT)
	wurzel.add_child(_karte)
	var mitte := CenterContainer.new()
	mitte.set_anchors_preset(Control.PRESET_FULL_RECT)
	_karte.add_child(mitte)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _kasten(FLAECHE, 20, 34, LINIE))
	p.custom_minimum_size.x = breite
	mitte.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	var t := _text(v, titel, 32)
	t.add_theme_color_override("font_color", AKZENT)
	return v


func _text(wo: Node, text: String, groesse := 20) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", groesse)
	wo.add_child(l)
	return l


func code_abfrage(server: bool, ohne := "Ohne Code weiter") -> void:
	_ziffern = ""
	_tasten.clear()
	var v := karte("Klassencode", 420)
	_anzeige = _text(v, "", 34)
	_meldung = _text(v, "Acht Ziffern eingeben" if server else "Der Server ist noch nicht eingerichtet.", 18)
	if server:
		var g := GridContainer.new()
		g.columns = 3
		g.add_theme_constant_override("h_separation", 10)
		g.add_theme_constant_override("v_separation", 10)
		v.add_child(g)
		for z: String in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "Löschen", "0", "OK"]:
			var b := _knopf(g, "taste_" + z, z, _taste.bind(z), 110)
			b.custom_minimum_size.y = 62
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_tasten.append(b)
		_zeigen()
	else:
		_anzeige.visible = false
	_knopf(v, "ohne", ohne, func() -> void: ohne_code.emit())


func _taste(z: String) -> void:
	if z == "Löschen":
		_ziffern = _ziffern.left(-1)
	elif z == "OK":
		if _ziffern.length() == LAENGE:
			code_eingegeben.emit(_ziffern)
	elif _ziffern.length() < LAENGE:
		_ziffern += z
	_zeigen()


func _zeigen() -> void:
	var voll := _ziffern + "·".repeat(LAENGE - _ziffern.length())
	_anzeige.text = " ".join(voll.left(4).split("")) + "   " + " ".join(voll.right(4).split(""))
	knoepfe["taste_OK"].disabled = _ziffern.length() < LAENGE


func code_meldung(text: String, wartet: bool) -> void:
	_meldung.text = text
	for b in _tasten:
		b.disabled = wartet
	if not wartet:
		_ziffern = ""
		_zeigen()
