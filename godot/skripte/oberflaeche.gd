extends "res://skripte/stil.gd"
## Alle Bedienelemente. Baut sich selbst auf und meldet nur Signale.

signal gestartet
signal stufe_gewaehlt(richtung: int)
signal aufloesung_gewaehlt
signal lauf_gewaehlt
signal ton_gewaehlt
signal sanft_gewaehlt
signal neu_gewaehlt
signal karte_zu


var werte: Label
var _leiste: Control
var _dialog: PanelContainer
var _dialog_text: Label
var _hinweis: Label
var _hinweis_zeit := 0.0


func _ready() -> void:
	grund()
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
	_hinweis.add_theme_stylebox_override("normal", _kasten(FLAECHE, 12, 16))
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


func titel(weiter: bool, abbruch := "") -> void:
	var v := karte("Technikprobe", 540)
	_text(v, "Boden antippen: gehen. Wischen: umsehen.\nFigur oder Tür antippen: ausprobieren.")
	if abbruch != "":
		_text(v, abbruch, 18).add_theme_color_override("font_color", Color(0.68, 0.29, 0.08))
	_knopf(v, "start", "Weiterspielen" if weiter else "Starten", func() -> void: gestartet.emit())
	if weiter:
		_knopf(v, "neu", "Neu beginnen", func() -> void: neu_gewaehlt.emit())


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
