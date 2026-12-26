extends CanvasLayer
## Alle Bedienelemente. Baut sich selbst auf und meldet nur Signale.

signal gestartet
signal code_eingegeben(code: String)
signal ohne_code
signal stufe_gewaehlt(richtung: int)
signal aufloesung_gewaehlt
signal lauf_gewaehlt
signal ton_gewaehlt
signal sanft_gewaehlt
signal neu_gewaehlt
signal karte_zu

const DUNKEL := Color(0.12, 0.08, 0.06, 0.92)
const PAPIER := Color(0.96, 0.90, 0.79)
const GOLD := Color(0.89, 0.65, 0.35)
const LAENGE := 8

var werte: Label
var knoepfe := {}
var _leiste: Control
var _dialog: PanelContainer
var _dialog_text: Label
var _karte: Control
var _hinweis: Label
var _hinweis_zeit := 0.0
var _ziffern := ""
var _anzeige: Label
var _meldung: Label
var _tasten: Array[Button] = []


func _ready() -> void:
	var wurzel := Control.new()
	wurzel.set_anchors_preset(Control.PRESET_FULL_RECT)
	wurzel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wurzel.theme = _thema()
	add_child(wurzel)

	_leiste = VBoxContainer.new()
	_leiste.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 14)
	_leiste.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_leiste.visible = false
	wurzel.add_child(_leiste)
	var zeile := HBoxContainer.new()
	zeile.add_theme_constant_override("separation", 6)
	_leiste.add_child(zeile)
	_knopf(zeile, "weniger", "–", func() -> void: stufe_gewaehlt.emit(-1), 48)
	var st := _knopf(zeile, "stufe", "Last 1/6", func() -> void: stufe_gewaehlt.emit(1), 130)
	st.tooltip_text = "Belastungsstufe"
	_knopf(zeile, "mehr", "+", func() -> void: stufe_gewaehlt.emit(1), 48)
	var zeile2 := HBoxContainer.new()
	zeile2.alignment = BoxContainer.ALIGNMENT_END
	zeile2.add_theme_constant_override("separation", 6)
	_leiste.add_child(zeile2)
	_knopf(zeile2, "aufloesung", "Schärfe", func() -> void: aufloesung_gewaehlt.emit(), 170)
	var zeile3 := HBoxContainer.new()
	zeile3.alignment = BoxContainer.ALIGNMENT_END
	zeile3.add_theme_constant_override("separation", 6)
	_leiste.add_child(zeile3)
	_knopf(zeile3, "sanft", "Ruhig: aus", func() -> void: sanft_gewaehlt.emit(), 120)
	_knopf(zeile3, "ton", "Ton: an", func() -> void: ton_gewaehlt.emit(), 100)
	var zeile4 := HBoxContainer.new()
	zeile4.alignment = BoxContainer.ALIGNMENT_END
	_leiste.add_child(zeile4)
	_knopf(zeile4, "lauf", "15-Minuten-Lauf", func() -> void: lauf_gewaehlt.emit(), 226)

	var wp := PanelContainer.new()
	wp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wp.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 14)
	wurzel.add_child(wp)
	werte = Label.new()
	werte.add_theme_font_size_override("font_size", 17)
	wp.add_child(werte)

	_hinweis = Label.new()
	_hinweis.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 34)
	_hinweis.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hinweis.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hinweis.add_theme_stylebox_override("normal", _kasten(DUNKEL, 12, 16))
	_hinweis.visible = false
	wurzel.add_child(_hinweis)

	_dialog = PanelContainer.new()
	_dialog.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 24)
	_dialog.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_dialog.offset_left = 140
	_dialog.offset_right = -140
	_dialog.visible = false
	wurzel.add_child(_dialog)
	var ds := HBoxContainer.new()
	ds.add_theme_constant_override("separation", 20)
	_dialog.add_child(ds)
	_dialog_text = Label.new()
	_dialog_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialog_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dialog_text.add_theme_font_size_override("font_size", 23)
	ds.add_child(_dialog_text)
	_knopf(ds, "weiter", "Weiter", func() -> void: karte_zu.emit(), 120)


func _process(dt: float) -> void:
	if _hinweis_zeit > 0:
		_hinweis_zeit -= dt
		if _hinweis_zeit <= 0:
			_hinweis.visible = false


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
	t.set_color("font_color", "Label", PAPIER)
	t.set_stylebox("panel", "PanelContainer", _kasten(DUNKEL))
	for f in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		t.set_color(f, "Button", PAPIER)
	t.set_color("font_disabled_color", "Button", Color(PAPIER, 0.4))
	t.set_stylebox("normal", "Button", _kasten(DUNKEL, 12, 12, Color(GOLD, 0.45)))
	t.set_stylebox("hover", "Button", _kasten(Color(0.24, 0.16, 0.10, 0.95), 12, 12, GOLD))
	t.set_stylebox("pressed", "Button", _kasten(Color(0.42, 0.27, 0.14, 0.97), 12, 12, GOLD))
	t.set_stylebox("disabled", "Button", _kasten(Color(DUNKEL, 0.6), 12, 12, Color(GOLD, 0.15)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	return t


func _knopf(wo: Node, name_: String, text: String, tut: Callable, breite := 0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(breite, 48)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(tut)
	wo.add_child(b)
	knoepfe[name_] = b
	return b


func hinweis(text: String, dauer := 3.5) -> void:
	_hinweis.text = text
	_hinweis.visible = text != ""
	_hinweis_zeit = dauer


func dialog(text: String) -> void:
	_dialog_text.text = text
	_dialog.visible = text != ""
	if text != "":
		_hinweis.visible = false


func spielen() -> void:
	karte_weg()
	_leiste.visible = true


func karte_weg() -> void:
	if _karte:
		_karte.queue_free()
		_karte = null


## Karte in der Bildmitte, gibt den Kasten fuer den Inhalt zurueck
func karte(titel: String, breite := 460) -> VBoxContainer:
	karte_weg()
	_karte = ColorRect.new()
	_karte.color = Color(0.05, 0.03, 0.02, 0.45)
	_karte.set_anchors_preset(Control.PRESET_FULL_RECT)
	get_child(0).add_child(_karte)
	var mitte := CenterContainer.new()
	mitte.set_anchors_preset(Control.PRESET_FULL_RECT)
	_karte.add_child(mitte)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _kasten(DUNKEL, 20, 34, Color(GOLD, 0.35)))
	p.custom_minimum_size.x = breite
	mitte.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	var t := _text(v, titel, 32)
	t.add_theme_color_override("font_color", GOLD)
	return v


func _text(wo: Node, text: String, groesse := 20) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", groesse)
	wo.add_child(l)
	return l


func titel(weiter: bool, abbruch := "") -> void:
	var v := karte("Technikprobe", 540)
	_text(v, "Boden antippen: gehen. Wischen: umsehen.\nFigur oder Tür antippen: ausprobieren.")
	if abbruch != "":
		_text(v, abbruch, 18).add_theme_color_override("font_color", Color(1, 0.62, 0.45))
	_knopf(v, "start", "Weiterspielen" if weiter else "Starten", func() -> void: gestartet.emit())
	if weiter:
		_knopf(v, "neu", "Neu beginnen", func() -> void: neu_gewaehlt.emit())


func code_abfrage(server: bool) -> void:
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
	_knopf(v, "ohne", "Ohne Code weiter", func() -> void: ohne_code.emit())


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


func bericht(b: Dictionary, ziel: bool) -> void:
	var v := karte("Lauf beendet" if b.vollstaendig else "Lauf abgebrochen", 660)
	_text(v, "Ziel erreicht: mindestens 30 Bilder pro Sekunde" if ziel else "Ziel nicht erreicht", 22)
	var s: int = b.sekunden
	_text(v, "\n".join([
		"Dauer %d:%02d Minuten, Laststufe %d, Schärfe %d %%" % [s / 60, s % 60, b.stufe, b.schaerfe],
		"Durchschnitt %.1f Bilder/s, langsamstes Prozent %.1f" % [b.fps, b.fps_tief],
		"%.1f %% der Bilder dauerten länger als 33 ms" % b.langsam_prozent,
		"Zuletzt %d Dreiecke, %d Zeichenaufrufe, %.0f MB Texturen" % [b.dreiecke, b.aufrufe, b.textur_mb],
		"Bildfläche %s, Unterbrechungen %d" % [b.flaeche, b.pausen]]), 19)
	_text(v, "Bitte ein Bildschirmfoto machen.", 18)
	_knopf(v, "zu", "Schließen", karte_weg)
