extends "res://skripte/stil.gd"
## Oberflaeche des Spiels: Kopfzeile, Dialog, Carnet, Taschen, Fotos, Menue. Meldet nur Signale.

signal weiter
signal gewaehlt(id: String)
signal geschlossen
signal deutsch
signal carnet_auf
signal menue_auf
signal gegenstand(id: String)
signal ton_gewaehlt(stueck: String)
signal neues_spiel
signal fortsetzen
signal stand_code(text: String)
signal schalter(name_: String)
signal noch_einmal
signal stimmen_holen
signal ueberspringen
signal zahl(z: String)

const LEISE := Color(0.42, 0.37, 0.44)
const GRUEN := Color(0.16, 0.42, 0.24)
const ORANGE := Color(0.68, 0.29, 0.08)

var bilder := {}  ## Dateiname -> Texture2D
var de := false
var ort: Label
var ziel: Label
var _kopf: Control
var _dialog: PanelContainer
var _inhalt: VBoxContainer
var _taschen: VBoxContainer
var _wort: PanelContainer
var _wort_text: Label
var _wort_zeit := 0.0
var _eingabe := ""
var _ladestand: Label


var xp := 0:
	set(n):
		xp = n
		if ort:
			kopfzeile(_raum, _uhr)
var _raum := ""
var _uhr := ""
var _xp_schild: Label


func _ready() -> void:
	grund()
	_kopf = Control.new()
	_kopf.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_kopf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kopf.visible = false
	wurzel.add_child(_kopf)
	ort = Label.new()
	ort.position = Vector2(14, 14)
	ort.add_theme_stylebox_override("normal", _kasten(FLAECHE, 12, 14))
	_kopf.add_child(ort)
	var z := HBoxContainer.new()
	z.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 14)
	z.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	z.add_theme_constant_override("separation", 8)
	_kopf.add_child(z)
	_knopf(z, "passer", "Passer", func() -> void: ueberspringen.emit(), 90).visible = false
	_knopf(z, "carnet", "Carnet 0", func() -> void: carnet_auf.emit(), 120)
	_knopf(z, "deutsch", "Deutsch", func() -> void: deutsch.emit(), 100)
	_knopf(z, "menue", "Menu", func() -> void: menue_auf.emit(), 80)
	ziel = Label.new()
	ziel.position = Vector2(14, 72)
	ziel.custom_minimum_size.x = 420
	ziel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ziel.add_theme_stylebox_override("normal", _kasten(Color(FLAECHE, 0.8), 12, 14))
	_kopf.add_child(ziel)

	_taschen = VBoxContainer.new()
	_taschen.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 14)
	_taschen.grow_vertical = Control.GROW_DIRECTION_BEGIN
	wurzel.add_child(_taschen)

	_dialog = PanelContainer.new()
	_dialog.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 14)
	_dialog.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_dialog.offset_left = 70
	_dialog.offset_right = -70
	_dialog.visible = false
	wurzel.add_child(_dialog)

	_wort = PanelContainer.new()
	_wort.add_theme_stylebox_override("panel", _kasten(Color(1.0, 0.93, 0.74), 10, 14, Color(0.86, 0.68, 0.36)))
	_wort.visible = false
	_wort.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wort_text = Label.new()
	_wort_text.add_theme_color_override("font_color", Color(0.2, 0.12, 0.07))
	_wort_text.add_theme_font_size_override("font_size", 22)
	_wort.add_child(_wort_text)
	wurzel.add_child(_wort)


func _process(dt: float) -> void:
	if _wort_zeit > 0:
		_wort_zeit -= dt
		if _wort_zeit <= 0:
			_wort.visible = false


## Franzoesische Typografie: Vor ! ? : ; » darf die Zeile nicht umbrechen. Im Web bricht Godot auch
## an geschuetzten Leerzeichen um, deshalb das leere Zeichen aus schrift/leer.ttf.
const FEST := "\u2800"

static func typo(t: String) -> String:
	for z in ["!", "?", ":", ";", "»"]:
		t = t.replace(" " + z, FEST + z)
	return t.replace("« ", "«" + FEST)


## {mot|Uebersetzung} -> mot
static func klar(t: String) -> String:
	var r := RegEx.create_from_string("\\{([^|}]+)\\|[^}]+\\}")
	return typo(r.sub(t, "$1", true))


## Beide Sprachen untereinander, Deutsch nur auf Wunsch
func _beide(t: Dictionary) -> String:
	return klar(t.fr) + ("\n" + str(t.de) if de and t.get("de", "") != "" else "")


func _satz(wo: Node, text: String, groesse := 25) -> RichTextLabel:
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.scroll_active = false
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("normal_font_size", groesse)
	l.add_theme_color_override("default_color", SCHRIFT)
	var r := RegEx.create_from_string("\\{([^|}]+)\\|([^}]+)\\}")
	l.text = r.sub(typo(text), "[url=$2][color=#a94a0c]$1[/color][/url]", true)
	l.meta_clicked.connect(func(m: Variant) -> void: wort(str(m)))
	wo.add_child(l)
	return l


func wort(uebersetzung: String) -> void:
	_wort_text.text = uebersetzung
	_wort.reset_size()
	var p := wurzel.get_local_mouse_position()
	_wort.position = Vector2(clampf(p.x - _wort.size.x / 2, 10, wurzel.size.x - _wort.size.x - 10), p.y - 74)
	_wort.visible = true
	_wort_zeit = 3.5


func _zeile(wo: Node, text: String, groesse := 20, farbe := SCHRIFT) -> Label:
	var l := _text(wo, text, groesse)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.add_theme_color_override("font_color", farbe)
	return l


func _mitbruch(b: Button) -> Button:
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


func _leeren(k: Node) -> void:
	for c in k.get_children():
		k.remove_child(c)
		c.queue_free()
	for n: String in knoepfe.keys():
		if not is_instance_valid(knoepfe[n]) or knoepfe[n].is_queued_for_deletion() or not knoepfe[n].is_inside_tree():
			knoepfe.erase(n)


func kopf(raum: String, uhr: String, ziel_text: String, notizen: int, neu: bool) -> void:
	_kopf.visible = true
	kopfzeile(raum, uhr)
	ziel.text = ziel_text
	ziel.visible = ziel_text != ""
	knoepfe.carnet.text = "Carnet %d" % notizen
	markieren(knoepfe.carnet, neu)
	markieren(knoepfe.deutsch, de)
	knoepfe.carnet.visible = true
	passer(false)


func kopfzeile(raum: String, uhr: String) -> void:
	_raum = raum
	_uhr = uhr
	ort.text = "%s   %s" % [typo(raum), uhr] + ("   %d XP" % xp if xp > 0 else "")


## "+100 XP" steigt kurz unter der Kopfzeile auf
func xp_zeigen(n: int, ruhig: bool) -> void:
	if is_instance_valid(_xp_schild):
		_xp_schild.queue_free()
	var l := Label.new()
	_xp_schild = l
	l.text = "+%d XP" % n
	l.add_theme_font_size_override("font_size", 30)
	l.add_theme_color_override("font_color", Color(0.45, 0.34, 0.12))
	l.add_theme_stylebox_override("normal", _kasten(Color(1.0, 0.92, 0.68, 0.96), 20, 20, Color(0.90, 0.76, 0.42)))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.z_index = 50
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	l.anchor_left = 0.82
	l.anchor_right = 0.82
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.offset_top = 76
	wurzel.add_child(l)
	var t := l.create_tween()
	if not ruhig:
		l.offset_top = 104
		t.tween_property(l, "offset_top", 76.0, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	t.tween_interval(1.5)
	t.tween_property(l, "modulate:a", 0.0, 0.4)
	t.tween_callback(l.queue_free)


func passer(an: bool) -> void:
	knoepfe.passer.visible = an


## Zehn Ziffern und Loeschen. tut bekommt die Ziffer, "" beim Loeschen
func zahlenfeld(wo: Node, vorn: String, tut: Callable) -> void:
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	wo.add_child(g)
	for z: String in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "", "0"]:
		var b := _knopf(g, vorn + (z if z != "" else "weg"), z if z != "" else "Effacer", tut.bind(z), 90)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Vier Ziffern der Lehrkraft
func ueberspringen_feld(titel_: Dictionary, wer: Dictionary, code: String, meldung: String) -> void:
	var v := karte(typo(titel_.fr), 460)
	_text(v, _beide(wer), 18)
	_text(v, " ".join((code + "·".repeat(4 - code.length())).split("")), 38)
	if meldung != "":
		_text(v, meldung, 18).add_theme_color_override("font_color", ORANGE)
	zahlenfeld(v, "p_", func(z: String) -> void: zahl.emit(z))
	_knopf(v, "karte_zu", "Retour", func() -> void: geschlossen.emit())


func taschen(liste: Array, namen: Dictionary, gehalten: String) -> void:
	_leeren(_taschen)
	_taschen.visible = not liste.is_empty()
	if liste.is_empty():
		return
	var t := _zeile(_taschen, "Touchez une personne ou un objet." if gehalten != "" else "Vos poches", 18)
	t.add_theme_stylebox_override("normal", _kasten(Color(FLAECHE, 0.8), 10, 12))
	t.autowrap_mode = TextServer.AUTOWRAP_OFF
	var z := HBoxContainer.new()
	z.add_theme_constant_override("separation", 8)
	_taschen.add_child(z)
	for o: String in liste:
		var b := _knopf(z, "objet_" + o, _beide(namen[o]), func() -> void: gegenstand.emit(o), 130)
		b.custom_minimum_size.y = 62
		if o == gehalten:
			b.add_theme_stylebox_override("normal", _kasten(Color(1.0, 0.90, 0.66), 12, 12, Color(0.86, 0.68, 0.36)))


## Ein Schritt im Dialog. x: titel, wer, name, farbe, text, ton, antworten (nur beim letzten Satz), extras …
func dialog(x: Dictionary) -> void:
	_wort.visible = false
	_leeren(_dialog)
	_dialog.visible = not x.is_empty()
	_taschen.visible = false
	if x.is_empty():
		return
	_inhalt = VBoxContainer.new()
	_inhalt.add_theme_constant_override("separation", 10)
	_dialog.add_child(_inhalt)
	if x.has("titel") or x.get("schliessbar", false):
		var k := HBoxContainer.new()
		_inhalt.add_child(k)
		var t := _zeile(k, _beide(x.titel).replace("\n", "  ·  ") if x.has("titel") else "", 19, AKZENT)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if x.get("schliessbar", false):
			_knopf(k, "schliessen", "Fermer", func() -> void: geschlossen.emit(), 90)
	if x.has("foto"):
		_foto(x)
	elif x.has("karten"):
		_karten(x)
	if not x.get("toene", {}).is_empty():
		_toene(_inhalt, x.toene)
	if x.has("code"):
		_zeile(_inhalt, x.code_text, 20)
		_text(_inhalt, x.code, 38).add_theme_color_override("font_color", AKZENT)
		_zeile(_inhalt, x.bilanz, 17, LEISE)
	var satz := HBoxContainer.new()
	satz.add_theme_constant_override("separation", 14)
	_inhalt.add_child(satz)
	if x.wer != "consigne":
		var f := Color.from_string(str(x.farbe), Color.GRAY).lerp(Color.WHITE, 0.62)
		var bild := PanelContainer.new()
		bild.add_theme_stylebox_override("panel", _kasten(f, 30, 8, f.darkened(0.25)))
		bild.custom_minimum_size = Vector2(60, 60)
		bild.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		satz.add_child(bild)
		var kurz := ""
		for w in str(x.name.fr).get_slice(",", 0).split(" "):
			kurz += w.left(1)
		var ini := _text(bild, kurz.left(2).to_upper(), 22)
		ini.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	satz.add_child(v)
	if x.wer != "consigne":
		var wer := _zeile(v, _beide(x.name).replace("\n", "  ·  ") + (" (crie de loin)" if x.get("ruft", false) else ""), 18, LEISE)
		wer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var s := _satz(v, x.text.fr)
	if x.get("ton"):
		s.add_theme_color_override("default_color", GRUEN if x.ton == "ok" else ORANGE)
	if de and x.text.de != "":
		_zeile(v, x.text.de, 19, LEISE)
	if x.get("stimme", false):
		var h := _knopf(satz, "noch_einmal", "Réécouter", func() -> void: noch_einmal.emit(), 100)
		h.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		h.custom_minimum_size.y = 44
		h.add_theme_font_size_override("font_size", 17)
	if not x.has("antworten"):
		var r := HBoxContainer.new()
		r.alignment = BoxContainer.ALIGNMENT_END
		_inhalt.add_child(r)
		_knopf(r, "weiter", "OK" if x.get("letzte", false) else "Continuer", func() -> void: weiter.emit(), 150)
	elif not x.has("foto") and not x.get("nur_karten", false):
		for a: Dictionary in x.antworten:
			_mitbruch(_knopf(_inhalt, "wahl_" + a.id, _beide(a), func() -> void: gewaehlt.emit(a.id)))


## Vier Bildkarten A bis D
func _karten(x: Dictionary) -> void:
	var z := HBoxContainer.new()
	z.alignment = BoxContainer.ALIGNMENT_CENTER
	z.add_theme_constant_override("separation", 12)
	_inhalt.add_child(z)
	var reihe: Array = x.fotos.keys()
	reihe.sort()  # sonst verriete die Reihenfolge der Datei die Loesung
	for c: String in reihe:
		var k := VBoxContainer.new()
		z.add_child(k)
		var ziel_id := ""
		for a: Dictionary in x.get("antworten", []):
			if x.karten != "" and str(a.id).ends_with(x.karten + c):
				ziel_id = a.id
		_bild(k, x.fotos[c], Vector2(190, 200), "karte_" + c, ziel_id)
		_text(k, c, 20)


func _bild(wo: Node, foto: Dictionary, platz: Vector2, name_: String, ziel_id: String) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = bilder.get(foto.src)
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	var m: float = minf(platz.x / foto.l, platz.y / foto.h)
	b.custom_minimum_size = Vector2(foto.l, foto.h) * m
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = ziel_id == ""
	if ziel_id != "":
		b.pressed.connect(func() -> void: gewaehlt.emit(ziel_id))
		knoepfe[name_] = b
	wo.add_child(b)
	return b


## Grosses Foto mit Klickflaechen, daneben die Details als Liste
func _foto(x: Dictionary) -> void:
	var z := HBoxContainer.new()
	z.add_theme_constant_override("separation", 20)
	_inhalt.add_child(z)
	var foto: Dictionary = x.fotos[x.foto]
	var hoch := clampf(wurzel.size.y - 460, 260, 520)
	var b := _bild(z, foto, Vector2(440, hoch), "", "")
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var liste := VBoxContainer.new()
	liste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	liste.alignment = BoxContainer.ALIGNMENT_CENTER
	z.add_child(liste)
	for a: Dictionary in x.get("antworten", []):
		_mitbruch(_knopf(liste, "wahl_" + a.id, _beide(a), func() -> void: gewaehlt.emit(a.id)))
		for f: Dictionary in foto.zones:
			if f.id == a.id:
				var k := Button.new()
				k.flat = true
				k.focus_mode = Control.FOCUS_NONE
				for st in ["normal", "hover", "pressed"]:
					k.add_theme_stylebox_override(st, StyleBoxEmpty.new())
				k.anchor_left = f.x0
				k.anchor_right = f.x1
				k.anchor_top = f.y0
				k.anchor_bottom = f.y1
				k.pressed.connect(func() -> void: gewaehlt.emit(a.id))
				b.add_child(k)
				knoepfe["zone_" + a.id] = k


func _toene(wo: Node, toene: Dictionary) -> void:
	var z := HBoxContainer.new()
	z.alignment = BoxContainer.ALIGNMENT_CENTER
	z.add_theme_constant_override("separation", 8)
	wo.add_child(z)
	for t: String in toene:
		var b := _knopf(z, "ton_" + t, _beide(toene[t]), func() -> void: ton_gewaehlt.emit(t), 120)
		b.toggle_mode = false


func markieren(b: Button, an: bool) -> void:
	if an:
		b.add_theme_stylebox_override("normal", _kasten(MARKIERT, 12, 12, Color(0.86, 0.68, 0.36)))
	else:
		b.remove_theme_stylebox_override("normal")


func ton_laeuft(stueck: String) -> void:
	for n: String in knoepfe:
		if n.begins_with("ton_") and is_instance_valid(knoepfe[n]):
			markieren(knoepfe[n], n == "ton_" + stueck)


# --- Karten in der Bildmitte ---

## stimmen: "" = da oder nicht zu haben, "holen" = Knopf zeigen, sonst Text zum Ladestand
func start(titel_: Dictionary, stand: bool, hinweis := "", stimmen := "") -> void:
	_kopf.visible = false
	_taschen.visible = false
	var v := karte(typo(titel_.fr), 560)
	if titel_.de != "":
		_text(v, titel_.de, 18)
	if hinweis != "":
		_text(v, hinweis, 18).add_theme_color_override("font_color", ORANGE)
	if stand:
		_knopf(v, "fortsetzen", "Continuer l’enquête" + ("\nErmittlung fortsetzen" if de else ""), func() -> void: fortsetzen.emit())
	_knopf(v, "neu", "Nouvelle enquête" + ("\nNeue Ermittlung" if de else ""), func() -> void: neues_spiel.emit())
	_knopf(v, "stand", "Entrer un code" + ("\nSpielstand-Code eingeben" if de else ""), func() -> void: code_feld())
	if stimmen == "holen":
		_knopf(v, "stimmen", "Télécharger les voix" + ("\nStimmen laden (Klassencode)" if de else ""), func() -> void: stimmen_holen.emit())
	elif stimmen != "":
		_ladestand = _text(v, stimmen, 17)
		_ladestand.add_theme_color_override("font_color", LEISE)
	_knopf(v, "titel_deutsch", "Deutsch: " + ("an" if de else "aus"), func() -> void: deutsch.emit())


## Eigenes Tastenfeld fuer die Spielstand-Codes: Ziffern und Buchstaben ohne I, L, O, U
func code_feld(meldung := "") -> void:
	var v := karte("Code", 720)
	var a := _text(v, "", 28)
	var m := _text(v, meldung if meldung != "" else "Tapez votre code." + (" Tippt euren Code ein." if de else ""), 18)
	if meldung != "":
		m.add_theme_color_override("font_color", ORANGE)
	var zeigen := func() -> void:
		var t := PackedStringArray()
		for i in range(0, _eingabe.length(), 4):
			t.append(_eingabe.substr(i, 4))
		a.text = "-".join(t) if _eingabe != "" else "····-····"
	var g := GridContainer.new()
	g.columns = 8
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	v.add_child(g)
	for z in "0123456789ABCDEFGHJKMNPQRSTVWXYZ":
		var b := _knopf(g, "z_" + z, z, func() -> void:
			if _eingabe.length() < 40:
				_eingabe += z
			zeigen.call(), 74)
		b.custom_minimum_size.y = 54
	var u := HBoxContainer.new()
	u.alignment = BoxContainer.ALIGNMENT_CENTER
	u.add_theme_constant_override("separation", 10)
	v.add_child(u)
	_knopf(u, "z_zurueck", "Retour", func() -> void: geschlossen.emit(), 140)
	_knopf(u, "z_loeschen", "Effacer", func() -> void:
		_eingabe = _eingabe.left(-1)
		zeigen.call(), 140)
	_knopf(u, "z_ok", "OK", func() -> void: stand_code.emit(_eingabe), 140)
	zeigen.call()


func eingabe_leeren() -> void:
	_eingabe = ""


func carnet(notizen: Array, d: Dictionary, akte: Dictionary, stempel := false) -> void:
	var v := karte("Carnet d’enquête", 760)
	var r := ScrollContainer.new()
	r.custom_minimum_size = Vector2(690, clampf(wurzel.size.y - 330, 240, 560))
	r.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(r)
	var l := VBoxContainer.new()
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_constant_override("separation", 10)
	r.add_child(l)
	if d.has("zeugen_carnet"):
		_zeile(l, _beide(d.zeugen_carnet.titre).replace("\n", "  ·  "), 19, AKZENT)
		for z: Dictionary in d.zeugen_carnet.notes:
			_zeile(l, "–  " + typo(z.fr), 21)
			if de:
				_zeile(l, "     " + str(z.de), 17, LEISE)
	elif notizen.is_empty():
		_zeile(l, "Le carnet est encore vide." + ("\nDas Notizbuch ist noch leer." if de else ""))
	for rubrik: String in d.rubriken:
		var hier := notizen.filter(func(n: String) -> bool: return d.notizen[n].rubrique == rubrik)
		if hier.is_empty():
			continue
		_zeile(l, _beide(d.rubriken[rubrik]).replace("\n", "  ·  "), 19, AKZENT)
		for n: String in hier:
			_zeile(l, "–  " + typo(d.notizen[n].fr), 21)
			if de:
				_zeile(l, "     " + str(d.notizen[n].de), 17, LEISE)
	if not akte.is_empty():
		_toene(v, akte)
	if stempel:
		_stempel(v)
	_knopf(v, "karte_zu", "Fermer", func() -> void: geschlossen.emit())


## Stempel fuer alle drei Bonusspiele, etwas schief wie von Hand gesetzt
func _stempel(v: Node) -> void:
	var mitte := CenterContainer.new()
	mitte.custom_minimum_size.y = 84
	v.add_child(mitte)
	var halter := Control.new()
	halter.custom_minimum_size = Vector2(330, 60)
	mitte.add_child(halter)
	var l := Label.new()
	l.text = "ÉQUIPE COMPLÈTE"
	l.size = Vector2(330, 60)
	l.pivot_offset = l.size / 2
	l.rotation_degrees = -4
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 23)
	l.add_theme_color_override("font_color", Color(0.72, 0.36, 0.38))
	l.add_theme_stylebox_override("normal", _kasten(Color(1, 1, 1, 0), 10, 8, Color(0.80, 0.50, 0.50)))
	halter.add_child(l)


func ladestand(text: String) -> void:
	if is_instance_valid(_ladestand):
		_ladestand.text = text


func menue(regler: Dictionary, code := "") -> void:
	var v := karte("Menu", 460)
	_knopf(v, "ruhig", "Mouvement doux" + FEST + ": " + ("oui" if regler.ruhig else "non") + ("\nRuhige Bewegung gegen Schwindel" if de else ""), func() -> void: schalter.emit("ruhig"))
	var z := HBoxContainer.new()
	z.add_theme_constant_override("separation", 8)
	v.add_child(z)
	for t: Array in [["ton", "Sons", "Ton"], ["stimmen", "Voix", "Stimmen"], ["musik", "Musique", "Musik"]]:
		var b := _knopf(z, t[0], t[1] + FEST + ": " + ("oui" if regler[t[0]] else "non") + ("\n" + t[2] if de else ""), func() -> void: schalter.emit(t[0]))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = t[0] != "ton" and not regler.ton
	_knopf(v, "hilfe", "Comment jouer ?" + ("\nWie spielt man?" if de else ""), func() -> void: hilfe())
	_knopf(v, "zum_titel", "Écran de titre" + ("\nZum Startbild. Der Spielstand bleibt." if de else ""), func() -> void: schalter.emit("titel"))
	if code != "":
		_text(v, typo("Votre code : ") + code + ("\nDamit spielt ihr auf einem anderen Gerät weiter." if de else ""), 18)
	_text(v, "Voix et musique créées par IA" + (" · Stimmen und Musik: KI" if de else ""), 14).add_theme_color_override("font_color", LEISE)
	_knopf(v, "karte_zu", "Fermer", func() -> void: geschlossen.emit())


func hilfe() -> void:
	var v := karte("Comment jouer ?", 640)
	for z: Array in [["Touchez le sol : vous marchez jusque-là.", "Auf den Boden tippen: Ihr lauft dorthin."],
			["Glissez : vous regardez autour de vous.", "Wischen: Ihr schaut euch um."],
			["Touchez une personne ou un objet : vous lui parlez ou vous le regardez.", "Person oder Gegenstand antippen: ansprechen oder ansehen."],
			["Le losange jaune montre où aller.", "Die gelbe Raute zeigt, wohin es geht."],
			["Une bonne réponse du premier coup : 100 XP. Après une erreur, un peu moins.", "Gleich richtig: 100 XP. Nach einem Fehler etwas weniger."],
			["Touchez un mot orange pour voir sa traduction.", "Ein oranges Wort antippen: Die Übersetzung erscheint."]]:
		_zeile(v, typo(z[0]), 21)
		_zeile(v, z[1], 17, LEISE)
	_knopf(v, "karte_zu", "Compris !", func() -> void: geschlossen.emit())


func frage_neu() -> void:
	var v := karte("Recommencer ?", 520)
	_text(v, "Le carnet sera vidé." + ("\nDas Notizbuch wird geleert, alles beginnt von vorn." if de else ""))
	_knopf(v, "ja_neu", "Oui, recommencer", func() -> void: schalter.emit("neu"))
	_knopf(v, "nein_neu", "Non", func() -> void: geschlossen.emit())
