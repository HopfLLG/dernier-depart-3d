extends PanelContainer
## Kleine Szene vor und nach einem Bonusspiel: Eine Figur spricht, danach eine Frage. Alle Texte kommen aus dem Paket.

signal weg
signal gewertet(gut: bool)

const Bildnis := preload("res://skripte/bildnis.gd")
const NAMEN := ["szene_weiter", "szene_0", "szene_1", "szene_2"]
var _spiel: Node
var _ui: Node
var _saetze: Array
var _frage := {}
var _d: Dictionary
var _i := 0
var _falsch := []
var _fertig := false
var _knopf_text: Dictionary
var _bild: SubViewport
var _rechts: VBoxContainer
var _gesagt := ""


## saetze: was die Figur sagt. frage: {fr, de, choix} oder leer
func bauen(spiel: Node, d: Dictionary, saetze: Array, frage: Dictionary, knopf_text: Dictionary) -> void:
	_spiel = spiel
	_ui = spiel.ui
	_d = d
	_saetze = saetze
	_frage = frage.duplicate(true)
	_knopf_text = knopf_text
	if _frage.has("choix"):
		_frage.choix.shuffle()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	offset_left = 30
	offset_right = -30
	offset_top = 74
	offset_bottom = -20
	mouse_filter = MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", _ui._kasten(Color(_ui.FLAECHE, 1.0), 22, 22, _ui.LINIE))
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 24)
	add_child(r)
	var wer: String = saetze[0].qui
	var person: Dictionary = spiel.kern.d.personen[wer]
	var links := VBoxContainer.new()
	links.size_flags_horizontal = SIZE_EXPAND_FILL
	links.size_flags_stretch_ratio = 0.62
	links.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_child(links)
	_bild = Bildnis.new()
	_bild.bauen(wer, Vector2i(440, 520), Color.from_string(str(person.farbe), Color.GRAY).lerp(Color.WHITE, 0.72), 30.0)
	add_child(_bild)
	var b := TextureRect.new()
	b.texture = _bild.get_texture()
	b.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	b.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	b.custom_minimum_size.y = 400
	b.mouse_filter = MOUSE_FILTER_IGNORE
	links.add_child(b)
	_ui._zeile(links, _ui._beide(person), 19, _ui.LEISE).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rechts = VBoxContainer.new()
	_rechts.size_flags_horizontal = SIZE_EXPAND_FILL
	_rechts.alignment = BoxContainer.ALIGNMENT_CENTER
	_rechts.add_theme_constant_override("separation", 14)
	r.add_child(_rechts)
	_zeigen()


func _satz(s: Dictionary) -> void:
	_ui._zeile(_rechts, _ui.klar(s.fr), 28)
	if _ui.de:
		_ui._zeile(_rechts, s.de, 18, _ui.LEISE)
	if s.fr != _gesagt:
		_gesagt = s.fr
		_bild.reden(true, 0.6 + 0.055 * str(s.fr).length())
		_spiel.klang.schweig()
		_spiel.klang.sprich(s.qui, s.fr, 0.1)


func _zeigen() -> void:
	for n: String in NAMEN:
		_ui.knoepfe.erase(n)
	for k in _rechts.get_children():
		_rechts.remove_child(k)
		k.queue_free()
	if _fertig:
		_satz(_d.juste)
	elif not _falsch.is_empty():
		_satz(_d.faux)
	else:
		_satz(_saetze[_i])
	var fragen: bool = not _frage.is_empty() and _i == _saetze.size() - 1
	if fragen and not _fertig:
		_ui._zeile(_rechts, _ui._beide(_frage), 21, _ui.AKZENT)
		for i: int in _frage.choix.size():
			var b: Button = _ui._mitbruch(_ui._knopf(_rechts, "szene_%d" % i, _ui.klar(_frage.choix[i].fr), _antwort.bind(i)))
			b.custom_minimum_size.y = 62
			b.add_theme_font_size_override("font_size", 22)
			b.disabled = i in _falsch
		return
	var ende: bool = _fertig or _i == _saetze.size() - 1
	var w: Button = _ui._knopf(_rechts, "szene_weiter", _ui._beide(_knopf_text) if ende else "Continuer", _weiter, 200)
	w.size_flags_horizontal = SIZE_SHRINK_END
	w.custom_minimum_size.y = 62


func _weiter() -> void:
	if _fertig or _i == _saetze.size() - 1:
		weg.emit()
		return
	_i += 1
	_zeigen()


func _antwort(i: int) -> void:
	var gut: bool = _frage.choix[i].get("ok", false)
	_spiel.klang.signal_("richtig" if gut else "hilfe")
	if gut:
		_fertig = true
	else:
		_falsch.append(i)
		_gesagt = ""
	gewertet.emit(gut)
	_zeigen()


func abbauen() -> void:
	for n: String in NAMEN:
		_ui.knoepfe.erase(n)
	_spiel.klang.schweig()
	visible = false
	queue_free()


## Fuer die Browsertests: Nummer der richtigen Antwort, -1 ohne Frage
func zustand() -> Dictionary:
	var r := -1
	for i: int in _frage.get("choix", []).size():
		if _frage.choix[i].get("ok", false):
			r = i
	return {"satz": _i, "richtig": r if _i == _saetze.size() - 1 else -1, "fertig": _fertig}
