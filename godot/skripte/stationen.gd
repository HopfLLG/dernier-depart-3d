extends Node
## Stationen am Tisch: Hoertexte zuordnen, Bogen ausfuellen, Bilder finden; dann Aussagen aufnehmen, ordnen und berichten.
## Texte, Loesungen und Reihenfolgen stehen im geschuetzten Paket.

const Bildnis := preload("res://skripte/bildnis.gd")
const Bonus := preload("res://skripte/bonus.gd")
const PARALLEL := 4.0  ## Sekunden zwischen zwei Abfragen im Klassenmodus

var v: Node3D
var bildnis: SubViewport
var _fehler := 0
var _getadelt := false  ## zuletzt stand ein Hinweis auf einen Fehler da
var _zeigt = null       ## hervorgehobene Loesung
var _blatt := 1         ## aufgeschlagener Artikel
var _wahl := {}         ## halb fertiger Bericht
var _runde := {}        ## Antwort auf die laufende Spur: {ok}
var _server := {}
var _meldung := ""
var _stumm := 0  ## so viele Abfragen in Folge ohne Antwort
var _abfrage := 0.0
var _laeuft := false
var _code := ""


func oeffnen(szene: String) -> void:
	v.st.szene = szene
	if szene == "zeitung" and not v.st.has("z"):
		v.st.z = {"teil": "artikel", "k": 0, "fertig": [], "antworten": {}}
	if szene == "zeugen" and not v.st.has("t"):
		v.st.t = {"teil": "intro", "klasse": false, "sitzung": "", "team": "", "rolle": "", "rang": 0, "fragen": [], "karten": [], "spuren": []}
	v.merken()
	zeigen()
	var s: Dictionary = v.d.zeitung.saetze if szene == "zeitung" else v.d.zeugen.saetze
	if szene == "zeitung":
		_sag([{"artikel": s.articles, "bogen": s.fiche, "guide": s.guide, "welches": s.quel, "ende": s.fin}[v.st.z.teil]], _zu_den_zeugen if v.st.z.teil == "ende" else Callable())
	else:
		var a: Dictionary = {"intro": s.debut, "modus": [s.debut[1]], "anmelden": [s.debut[1]], "fragen": [s.dossier], "warten": [s.mesIndices, s.attendre],
			"leiste": [s.mur], "spuren": [s.pistes], "bericht": [s.rapport], "ende": [s.fin]}
		var ende: bool = v.st.t.teil == "ende"
		if ende and v.st.t.klasse:
			_sag([s.get("pause", s.envoye)])
		else:
			_sag(a[v.st.t.teil], v.reise.bind(false) if ende else Callable())


func zeigen() -> void:
	if v.st.szene == "zeitung":
		_zeitung()
	else:
		_zeugen()


func _sag(zeilen: Array, danach := Callable()) -> void:
	v.sagen(zeilen, danach)


func _knopf(wo: Node, name_: String, t: Variant, tut: Callable, links := false) -> Button:
	var b: Button = v.ui._mitbruch(v.ui._knopf(wo, name_, v.ui._beide(t) if t is Dictionary else v.ui.klar(t), tut))
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	if links:
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	return b


func _reihe(wo: Node, spalten: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = spalten
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	wo.add_child(g)
	return g


func _spalte(wo: Node, anteil := 1.0) -> VBoxContainer:
	var s := VBoxContainer.new()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_stretch_ratio = anteil
	s.add_theme_constant_override("separation", 9)
	wo.add_child(s)
	return s


func _kasten(wo: Node, farbe := Color(1, 1, 1, 0.75), linie := Color(0.86, 0.80, 0.78)) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", v.ui._kasten(farbe, 12, 14, linie))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	wo.add_child(p)
	var k := _spalte(p)
	k.add_theme_constant_override("separation", 5)
	return k


func _hoeren(wo: Node, text: Dictionary, n: int, stueck: String) -> void:
	var b := _knopf(wo, "hoeren", {"fr": text.fr % n, "de": text.de % n}, v.ton.bind(stueck))
	b.set_meta("stueck", stueck)
	# Gross, in eigener Farbe und mit Lautsprecher: Hier faengt die Aufgabe an
	b.custom_minimum_size.y = 104
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 32 if not v.ui.de else 26)
	var zeichen := Lautsprecher.new()
	zeichen.name = "zeichen"
	zeichen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zeichen.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	zeichen.offset_right = 116
	b.add_child(zeichen)
	_hoeren_farbe(b)


func ton_steht() -> void:
	var b = v.ui.knoepfe.get("hoeren")
	if is_instance_valid(b):
		_hoeren_farbe(b)


func _hoeren_farbe(b: Button) -> void:
	var an: bool = v.tonstueck == b.get_meta("stueck")
	for art in ["normal", "hover", "pressed"]:
		var s: StyleBoxFlat = v.ui._kasten(Color(1.0, 0.90, 0.68) if an else Color(0.985, 0.885, 0.860), 18, 18, Color(0.86, 0.64, 0.30) if an else Color(0.80, 0.52, 0.50))
		s.set_border_width_all(3)
		s.content_margin_left = 122
		b.add_theme_stylebox_override(art, s)
	b.get_node("zeichen").an = an


## Hoersymbol: runder Knopf mit Lautsprecher, beim Abspielen laufen die Schallwellen
class Lautsprecher extends Control:
	var an := false
	var _t := 0.0

	func _process(dt: float) -> void:
		_t = _t + dt if an else 0.0
		queue_redraw()

	func _draw() -> void:
		var m := Vector2(66, size.y / 2)
		draw_circle(m, 37, Color(0.72, 0.38, 0.38), true, -1, true)
		var w := Color(1, 0.985, 0.96)
		draw_colored_polygon(PackedVector2Array([m + Vector2(-22, -7), m + Vector2(-13, -7), m + Vector2(-1, -18), m + Vector2(-1, 18), m + Vector2(-13, 7), m + Vector2(-22, 7)]), w)
		for k in 2:
			var a := 1.0 if not an else 0.35 + 0.65 * maxf(0, sin(_t * 5.0 - k * 1.1))
			draw_arc(m + Vector2(-1, 0), 11.0 + k * 9.0, -0.85, 0.85, 20, Color(w, a), 4, true)


func _xp(aufgabe: String, gut: bool) -> void:
	if gut:
		v.spiel.xp.richtig("vorspann", aufgabe)
		# Das „Non ...“ von vorhin soll nicht unter der richtigen Antwort stehen bleiben
		if _getadelt and not v._danach.is_valid():
			v.offen = false
			v.zeigen()
		_getadelt = false
	else:
		_getadelt = true
		v.spiel.xp.daneben("vorspann", aufgabe)


## Erst noch einmal versuchen, dann ein Stichwort, dann die Loesung zeigen
func _daneben(aufgabe: String, nochmal: Dictionary, tipp: Dictionary, loesung: Dictionary, was: Variant) -> void:
	v.klang.signal_("hilfe")
	_xp(aufgabe, false)
	_fehler += 1
	if _fehler >= 3:
		_zeigt = was
	_sag([nochmal if _fehler == 1 else tipp if _fehler == 2 else loesung])
	zeigen()


func _richtig(aufgabe: String) -> void:
	v.klang.signal_("richtig")
	_xp(aufgabe, true)
	_fehler = 0
	_zeigt = null


# --- Zeitungen ---

func _zeitung() -> void:
	var z: Dictionary = v.st.z
	var d: Dictionary = v.d.zeitung
	var x: Dictionary = v.d.text
	var l: VBoxContainer = v.tafel_neu("zeitung_" + str(z.teil))
	match z.teil:
		"artikel":
			_hoeren(l, x.artikel, z.k + 1, "artikel-%d" % (z.k + 1))
			if _zeigt != null:
				_artikel(l, d.artikel[z.k])
			var g := _reihe(l, 2)
			for n: float in d.reihe:
				var a: Dictionary = d.artikel[int(n) - 1]
				var da: bool = n in z.fertig
				var b := _knopf(g, "artikel_%d" % n, ("%d   " % n if da else "") + str(a.titreDe) + "\n" + str(a.texteDe), _artikel_wahl.bind(int(n)), true)
				b.size_flags_vertical = Control.SIZE_EXPAND_FILL
				b.add_theme_font_size_override("font_size", 19)
				b.disabled = da
				v.ui.markieren(b, _zeigt is int and _zeigt == int(n))
		"bogen":
			var r := HBoxContainer.new()
			r.add_theme_constant_override("separation", 18)
			l.add_child(r)
			var links := _spalte(r, 1.15)
			var tasten := HBoxContainer.new()
			tasten.add_theme_constant_override("separation", 8)
			links.add_child(tasten)
			for n in range(1, 5):
				var b := _knopf(tasten, "seite_%d" % n, "Article %d" % n, func() -> void:
					_blatt = n
					zeigen())
				b.add_theme_font_size_override("font_size", 17)
				v.ui.markieren(b, n == _blatt)
			_artikel(links, d.artikel[_blatt - 1])
			var rechts := _spalte(r)
			v.ui._zeile(rechts, v.ui._beide(x.bogen).replace("\n", "  ·  "), 21, v.ui.AKZENT)
			for f: Dictionary in d.bogen:
				if z.antworten.has(f.id):
					v.ui._zeile(rechts, v.ui.klar(f.fr) + "  " + v.ui.klar(f.options[z.antworten[f.id]].fr), 17, v.ui.GRUEN)
			if z.k < d.bogen.size():
				var f: Dictionary = d.bogen[z.k]
				v.ui._zeile(rechts, v.ui._beide(f).replace("\n", "  ·  "), 24)
				for n in f.options.size():
					v.ui.markieren(_knopf(rechts, "antwort_%d" % n, f.options[n], _bogen_wahl.bind(n)), _zeigt is int and _zeigt == n)
			else:
				v.ui._zeile(rechts, v.ui._beide(x.bogen_voll), 21, v.ui.GRUEN)
		_:
			if z.teil == "guide":
				_hoeren(l, x.guide, z.k + 1, "guide-%d" % (z.k + 1))
			var g := _reihe(l, 4)
			for id: String in d.bilder_reihe:
				var t: Dictionary = d.bilder.filter(func(y: Dictionary) -> bool: return y.id == id)[0]
				var da: bool = t.texte in z.fertig
				var k := _spalte(g)
				var b := TextureButton.new()
				b.texture_normal = v.ui.bilder.get(id)
				b.ignore_texture_size = true
				b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
				b.custom_minimum_size = Vector2(220, 330)
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b.mouse_filter = Control.MOUSE_FILTER_PASS
				b.disabled = z.teil == "ende" or (z.teil == "guide" and da)
				b.pressed.connect(_bild_wahl.bind(id))
				k.add_child(b)
				v.ui.knoepfe["bild_" + id] = b
				if _zeigt is String and _zeigt == id:
					var h := ColorRect.new()
					h.color = Color(0.93, 0.70, 0.30)
					h.custom_minimum_size.y = 8
					k.add_child(h)
				if da:
					var n: Label = v.ui._text(k, "%s\n« %s »" % [t.peintre, t.titre], 18)
					n.text = v.ui.typo(n.text)
					if z.teil == "ende" and not t.has("pasCelui"):
						n.add_theme_color_override("font_color", v.ui.AKZENT)
				elif z.teil == "ende":
					k.modulate.a = 0.5


func _artikel(wo: Node, a: Dictionary) -> void:
	var k := _kasten(wo, Color(0.985, 0.965, 0.915), Color(0.80, 0.74, 0.63))
	v.ui._zeile(k, v.ui.typo(a.titre), 23)
	v.ui._zeile(k, v.ui.typo(a.texte), 20)
	if v.ui.de:
		v.ui._zeile(k, a.texteDe, 17, v.ui.LEISE)


func _artikel_wahl(n: int) -> void:
	var z: Dictionary = v.st.z
	var s: Dictionary = v.d.zeitung.saetze
	var a: Dictionary = v.d.zeitung.artikel[z.k]
	if n != int(a.n):
		_daneben("artikel/%d" % a.n, s.pasArticle, a.indice, s.voilaArticle, int(a.n))
		return
	_richtig("artikel/%d" % a.n)
	v.ton_aus()
	z.fertig.append(a.n)
	z.k += 1
	if z.k == v.d.zeitung.artikel.size():
		z.merge({"teil": "bogen", "k": 0, "fertig": []}, true)
		_sag([s.fiche])
	v.merken()
	zeigen()


func _bogen_wahl(n: int) -> void:
	var z: Dictionary = v.st.z
	var s: Dictionary = v.d.zeitung.saetze
	var f: Dictionary = v.d.zeitung.bogen[z.k]
	if n != int(f.bonne):
		v.klang.signal_("hilfe")
		_xp("bogen/" + str(f.id), false)
		_fehler += 1
		_blatt = int(f.article)
		if _fehler >= 2:
			_zeigt = int(f.bonne)
		_sag([s.voilaReponse if _fehler >= 2 else s.relire[str(int(f.article))]])
		zeigen()
		return
	_richtig("bogen/" + str(f.id))
	z.antworten[f.id] = n
	z.k += 1
	if z.k == v.d.zeitung.bogen.size():
		_sag(s.resume, func() -> void:
			z.merge({"teil": "guide", "k": 0, "fertig": []}, true)
			v.merken()
			_sag([s.guide])
			zeigen())
	else:
		v.merken()
	zeigen()


func _bild_wahl(id: String) -> void:
	var z: Dictionary = v.st.z
	var s: Dictionary = v.d.zeitung.saetze
	var liste: Array = v.d.zeitung.bilder
	if z.teil == "welches":
		var g: Dictionary = liste.filter(func(y: Dictionary) -> bool: return y.id == id)[0]
		if g.has("pasCelui"):
			v.klang.signal_("hilfe")
			_xp("welches", false)
			_sag([g.pasCelui])
			return
		_richtig("welches")
		z.teil = "ende"
		v.merken()
		_sag([s.trouve, s.fin], _zu_den_zeugen)
		zeigen()
		return
	var t: Dictionary = liste[z.k]
	if id != t.id:
		_daneben("guide/" + str(t.id), s.pasTableau, t.indice, s.voilaTableau, t.id)
		return
	_richtig("guide/" + str(t.id))
	v.ton_aus()
	z.fertig.append(t.texte)
	z.k += 1
	if z.k == liste.size():
		z.teil = "welches"
		_sag([s.quel])
	v.merken()
	zeigen()


func _zu_den_zeugen() -> void:
	oeffnen("zeugen")


# --- Zeugen ---

func _zeuge() -> String:
	var t: Dictionary = v.st.t
	return t.rolle if t.klasse else v.d.zeugen.wer[mini(t.rang, v.d.zeugen.wer.size() - 1)]


func _karten() -> Array:
	var aus: Array = v.st.t.karten.duplicate()
	if v.st.t.klasse:
		for k: String in _server.get("cartes", []):
			if k not in aus:
				aus.append(k)
	return aus.map(func(k: String) -> Dictionary: return v.d.zeugen.karten[k])


func _karte(wo: Node, c: Dictionary, fertig := true) -> VBoxContainer:
	var f := Color.from_string(str(v.spiel.kern.d.personen[c.temoin].get("farbe", "")), Color.GRAY)
	var k := _kasten(wo, f.lerp(Color.WHITE, 0.86), f.lerp(Color.WHITE, 0.45))
	v.ui._zeile(k, v.ui.typo("%s · %s" % [c.heure, c.lieu]), 16, v.ui.LEISE)
	v.ui._zeile(k, v.ui._beide(c), 19)
	v.ui._zeile(k, str(v.d.zeugen.namen[c.temoin].nom) + (" · " + str(v.d.zeugen.arten[c.type].fr) if fertig else ""), 15, v.ui.LEISE)
	return k


func _zeugen() -> void:
	var t: Dictionary = v.st.t
	var d: Dictionary = v.d.zeugen
	var x: Dictionary = v.d.text
	var titel: Dictionary = x.zeugen
	if t.klasse and t.team != "" and t.teil != "anmelden":
		titel = {"fr": "%s   (%s, %s)" % [x.zeugen.fr, t.team, t.sitzung], "de": x.zeugen.de}
	elif t.teil == "fragen":
		titel = {"fr": x.zeugen.fr + "   " + str(x.zeuge_n.fr) % (t.rang + 1), "de": str(x.zeugen.de) + "   " + str(x.zeuge_n.de) % (t.rang + 1)}
	var l: VBoxContainer = v.tafel_neu("zeugen_%s_%d" % [t.teil, t.rang], titel)
	if t.klasse and _stumm >= 2 and t.teil in ["warten", "leiste", "spuren", "bericht"]:
		v.ui._zeile(l, v.ui._beide(x.kein_netz), 18, v.ui.ORANGE)
		_knopf(l, "ohne_klasse", x.allein, _ohne_klasse)
	match t.teil:
		"intro":
			_knopf(l, "los", x.los, func() -> void: _teil("modus" if v.d.klasse.url != "" else "fragen", d.saetze.debut[1] if v.d.klasse.url != "" else d.saetze.dossier))
		"modus":
			_knopf(l, "klasse", x.klasse, func() -> void:
				t.klasse = true
				_teil("anmelden", d.saetze.debut[1])).custom_minimum_size.y = 90
			_knopf(l, "allein", x.allein, _allein).custom_minimum_size.y = 90
		"anmelden":
			_anmelden(l)
		"fragen":
			_fragen(l)
		"warten":
			if _server.get("ouverte", false):
				_knopf(l, "zum_team", x.zum_team, _teil.bind("leiste", d.saetze.mur)).custom_minimum_size.y = 70
			else:
				v.ui._zeile(l, v.ui._beide(x.zu), 22)
			if _meldung != "":
				v.ui._zeile(l, _meldung, 18, v.ui.ORANGE)
			var g := _reihe(l, 2)
			for c: Dictionary in _karten():
				if c.temoin == t.rolle:
					_karte(g, c)
		"leiste":
			var wer := {}
			for c: Dictionary in _karten():
				wer[c.temoin] = true
			var b := _knopf(l, "zu_spuren", x.spuren, func() -> void:
				if wer.size() < 2:
					v.klang.signal_("hilfe")
					_sag([d.saetze.deuxTemoins])
				else:
					_teil("spuren", d.saetze.pistes))
			v.ui.markieren(b, wer.size() >= 2)
			_leiste(l)
		"spuren":
			_spuren(l)
		"bericht":
			_bericht(l)
		"ende":
			_bericht_text(_kasten(l), t.bericht)
			# Mit der Klasse: Wer fertig ist, wartet hier auf die anderen und darf spielen
			if t.klasse:
				_knopf(l, "pause_kicker", Bonus.TEXTE.kicker[0], func() -> void: v.spiel.bonus_auf("kicker")).custom_minimum_size.y = 70
				_knopf(l, "zum_bahnhof", x.bahnhof, func() -> void: _sag([d.saetze.fin], v.reise.bind(false))).custom_minimum_size.y = 70


func _teil(neu: String, satz: Variant = null) -> void:
	v.st.t.teil = neu
	_abfrage = 0
	v.merken()
	if satz != null:
		_sag(satz if satz is Array else [satz])
	zeigen()


## Der Server bleibt weg: mit dem weitermachen, was schon da ist, sonst alle vier Zeugen selbst befragen
func _ohne_klasse() -> void:
	var t: Dictionary = v.st.t
	var da := _karten()
	var wer := {}
	for c: Dictionary in da:
		wer[c.temoin] = true
	if t.teil == "warten" or wer.size() < 2:
		_allein()
		return
	t.karten = da.map(func(c: Dictionary) -> String: return c.id)
	t.klasse = false
	_meldung = ""
	_teil(t.teil)


func _allein() -> void:
	v.st.t.merge({"klasse": false, "rang": 0, "karten": [], "fragen": []}, true)
	v.Speicher.schreiben("klasse", {})
	_meldung = ""
	_teil("fragen", v.d.zeugen.saetze.dossier)


## Links die Person, rechts was sie gesagt hat und die Art des Hinweises
func _fragen(l: Node) -> void:
	var t: Dictionary = v.st.t
	var d: Dictionary = v.d.zeugen
	var x: Dictionary = v.d.text
	var wer := _zeuge()
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 18)
	l.add_child(r)
	var links := _spalte(r, 0.85)
	if not is_instance_valid(bildnis) or bildnis.figur.person != wer:
		if is_instance_valid(bildnis):
			bildnis.queue_free()
		bildnis = Bildnis.new()
		var f := Color.from_string(str(v.spiel.kern.d.personen[wer].get("farbe", "")), Color.GRAY).lerp(Color.WHITE, 0.72)
		bildnis.bauen(wer, Vector2i(640, 400), f, 27.0)
		add_child(bildnis)
	var b := TextureRect.new()
	b.texture = bildnis.get_texture()
	b.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	b.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	b.custom_minimum_size.y = 210
	links.add_child(b)
	v.ui._zeile(links, v.ui._beide(d.namen[wer]), 19, v.ui.LEISE)
	for q: Dictionary in d.fragen[wer]:
		v.ui.markieren(_knopf(links, "frage_" + str(q.id), q, _frage.bind(q)), q.id not in t.fragen)
	var rechts := _spalte(r)
	v.ui._zeile(rechts, v.ui._beide(x.hinweise).replace("\n", "  ·  "), 21, v.ui.AKZENT)
	var alle := true
	for q: Dictionary in d.fragen[wer]:
		if q.id not in t.fragen:
			alle = false
			continue
		for id: String in q.indices:
			if id in t.karten:
				continue
			alle = false
			var k := _karte(rechts, d.karten[id], false)
			var z := HBoxContainer.new()
			z.add_theme_constant_override("separation", 6)
			k.add_child(z)
			for a: String in d.arten:
				var n := _knopf(z, "art_%s_%s" % [id, a], d.arten[a], _art.bind(id, a))
				n.add_theme_font_size_override("font_size", 16)
				v.ui.markieren(n, _zeigt is String and _zeigt == id and d.karten[id].type == a)
	if alle:
		_knopf(rechts, "habe", x.habe, _habe).custom_minimum_size.y = 64
		v.ui.markieren(v.ui.knoepfe.habe, true)
	for id: String in t.karten:
		if d.karten[id].temoin == wer:
			_karte(rechts, d.karten[id])


func _frage(q: Dictionary) -> void:
	if q.id not in v.st.t.fragen:
		v.st.t.fragen.append(q.id)
		v.merken()
	zeigen()
	_sag([q.reponse])


func _art(id: String, a: String) -> void:
	var t: Dictionary = v.st.t
	var s: Dictionary = v.d.zeugen.saetze
	var c: Dictionary = v.d.zeugen.karten[id]
	if a != c.type:
		v.klang.signal_("hilfe")
		_xp("art/" + id, false)
		_fehler = _fehler + 1 if _wahl.get("art") == id else 1
		_wahl.art = id
		if _fehler >= 2:
			_zeigt = id
		_sag([s.typeVoila] if _fehler >= 2 else [s.typeFaux, v.d.zeugen.arten[c.type].aide])
		zeigen()
		return
	_richtig("art/" + id)
	t.karten.append(id)
	v.merken()
	if t.klasse:
		_ruf("carte", {"p_carte": id})
	zeigen()


func _habe() -> void:
	var t: Dictionary = v.st.t
	var s: Dictionary = v.d.zeugen.saetze
	if t.klasse:
		_teil("warten", [s.mesIndices, s.attendre])
	elif t.rang < v.d.zeugen.wer.size() - 1:
		t.rang += 1
		_teil("fragen", s.seulsSuite)
	else:
		_teil("leiste", s.mur)
	if t.teil != "fragen" and is_instance_valid(bildnis):
		bildnis.render_target_update_mode = SubViewport.UPDATE_DISABLED


## Zeitleiste: links die Uhrzeit, rechts die Hinweise. Was keine Uhrzeit hat, steht darunter.
func _leiste(l: Node) -> void:
	var x: Dictionary = v.d.text
	v.ui._zeile(l, v.ui._beide(x.leiste).replace("\n", "  ·  "), 21, v.ui.AKZENT)
	var mit := _karten().filter(func(c: Dictionary) -> bool: return c.has("tri"))
	mit.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.tri < b.tri)
	for c: Dictionary in mit:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 12)
		l.add_child(r)
		var u: Label = v.ui._text(r, v.ui.typo(c.heure), 19)
		u.custom_minimum_size.x = 150
		u.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		u.add_theme_color_override("font_color", v.ui.AKZENT)
		var s := ColorRect.new()
		s.color = v.ui.LINIE
		s.custom_minimum_size.x = 5
		r.add_child(s)
		_karte(r, c)
	v.ui._zeile(l, v.ui._beide(x.ohne_zeit).replace("\n", "  ·  "), 21, v.ui.AKZENT)
	var g := _reihe(l, 2)
	for c: Dictionary in _karten():
		if not c.has("tri"):
			_karte(g, c)


func _spuren(l: Node) -> void:
	var t: Dictionary = v.st.t
	var d: Dictionary = v.d.zeugen
	var x: Dictionary = v.d.text
	var nr: int = _runde.get("nr", 0)
	if nr == 0:
		for p: Dictionary in d.spuren:
			if p.id not in t.spuren:
				nr = int(p.id)
				break
	if nr == 0:
		_knopf(l, "zum_bericht", x.bericht, _teil.bind("bericht", d.saetze.rapport))
	else:
		var p: Dictionary = d.spuren[nr - 1]
		var k := _kasten(l, Color(1.0, 0.965, 0.87), Color(0.88, 0.74, 0.48))
		v.ui._zeile(k, str(x.spur.fr) % nr, 21, v.ui.AKZENT)
		v.ui._zeile(k, v.ui._beide(p), 21)
		if _runde.is_empty():
			for o: Dictionary in p.options:
				_knopf(k, "spur_" + str(o.id), {"fr": "%s · %s" % [o.id, o.fr], "de": o.de}, _spur.bind(nr, o), true)
		elif not _runde.ok:
			_knopf(k, "nochmal", x.nochmal, func() -> void:
				_runde = {}
				zeigen())
		else:
			_knopf(k, "spur_weiter", x.spur2 if nr < d.spuren.size() else x.bericht, func() -> void:
				_runde = {}
				if nr < d.spuren.size():
					zeigen()
				else:
					_teil("bericht", d.saetze.rapport))
	_leiste(l)


func _spur(nr: int, o: Dictionary) -> void:
	var t: Dictionary = v.st.t
	var ok: bool = o.id == v.d.zeugen.spuren[nr - 1].bonne
	if t.klasse:
		if _laeuft:
			return
		_laeuft = true
		var a = await _ruf("piste", {"p_piste": nr, "p_choix": o.id})
		_laeuft = false
		if a == null or a == "refuse":
			_sag([v.d.zeugen.saetze.echec if a == null else v.d.zeugen.saetze.deuxTemoins])
			return
		ok = a == "juste"
	v.klang.signal_("richtig" if ok else "hilfe")
	_xp("spur/%d" % nr, ok)
	if ok:
		if float(nr) not in t.spuren:  # die Standabfrage kann schneller gewesen sein
			t.spuren.append(float(nr))
		v.merken()
	_runde = {"nr": nr, "ok": ok}
	zeigen()
	_sag([o.retour])


# --- Bericht aus Bausteinen ---

func _bericht_text(k: Node, b: Dictionary) -> void:
	var d: Dictionary = v.d.zeugen
	var x: Dictionary = v.d.text
	v.ui._zeile(k, v.ui._beide(x.b_titel).replace("\n", "  ·  "), 21, v.ui.AKZENT)
	var suche := func(liste: Array, id: String) -> String: return liste.filter(func(y: Dictionary) -> bool: return y.id == id)[0].fr
	var saetze := PackedStringArray()
	if b.has("hypothese"):
		saetze.append("%s %s." % [x.wir, suche.call(d.vermutungen, b.hypothese)])
	if b.has("carte1"):
		saetze.append(d.karten[b.carte1].selon)
	if b.has("form"):
		saetze.append(d.karten[b.carte2].aussi[0])
	if b.has("inconnu"):
		saetze.append("%s %s." % [x.wir_nicht, suche.call(d.unbekannt, b.inconnu)])
	v.ui._zeile(k, v.ui.typo(" ".join(saetze)) if saetze.size() else "…", 23)


func _bericht(l: Node) -> void:
	var d: Dictionary = v.d.zeugen
	var x: Dictionary = v.d.text
	var k := _kasten(l, Color(0.985, 0.975, 0.93), Color(0.80, 0.74, 0.63))
	_bericht_text(k, _wahl)
	var kopf := func(t: Dictionary) -> void: v.ui._zeile(l, v.ui._beide(t).replace("\n", "  ·  "), 21, v.ui.AKZENT)
	if not _wahl.has("hypothese"):
		kopf.call(x.b_verdacht)
		for h: Dictionary in d.vermutungen:
			_knopf(l, "verdacht_" + str(h.id), h, _setze.bind("hypothese", h.id))
	elif not _wahl.has("carte1") or not _wahl.has("carte2"):
		var erste := not _wahl.has("carte1")
		kopf.call(x.b_karte1 if erste else x.b_karte2)
		var g := _reihe(l, 2)
		for c: Dictionary in _karten():
			var b := _knopf(g, "karte_" + str(c.id), {"fr": "%s · %s" % [d.namen[c.temoin].nom, c.fr], "de": c.de}, func() -> void:
				if not erste and c.temoin == d.karten[_wahl.carte1].temoin:
					v.klang.signal_("hilfe")
					_sag([d.saetze.memeTemoin])
				else:
					_setze("carte1" if erste else "carte2", c.id), true)
			b.add_theme_font_size_override("font_size", 18)
			b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	elif not _wahl.has("form"):
		kopf.call(x.b_form)
		var id: String = _wahl.carte2
		for n: int in [[1, 0, 2], [2, 1, 0], [0, 2, 1]][id.unicode_at(1) % 3]:
			_knopf(l, "form_%d" % n, d.karten[id].aussi[n], func() -> void:
				if n == 0:
					_xp("form", true)
					_setze("form", 0)
					return
				v.klang.signal_("hilfe")
				_xp("form", false)
				_fehler += 1
				_sag([d.saetze.get("formeImparfait", d.saetze.formeFaux) if d.karten[id].get("imparfait", false) else d.saetze.formeFaux])
				if _fehler >= 2:
					_setze("form", 0))
	elif not _wahl.has("inconnu"):
		kopf.call(x.b_offen)
		for h: Dictionary in d.unbekannt:
			_knopf(l, "offen_" + str(h.id), h, func() -> void:
				if h.has("connu"):
					v.klang.signal_("hilfe")
					_sag([h.connu])
				else:
					_setze("inconnu", h.id))
	else:
		var b := _knopf(l, "senden", x.b_senden, _senden)
		b.custom_minimum_size.y = 70
		v.ui.markieren(b, true)
	if _wahl.has("hypothese"):
		_knopf(l, "neu_waehlen", x.b_neu, func() -> void:
			_wahl = {}
			zeigen())


func _setze(was: String, wert: Variant) -> void:
	_fehler = 0
	_wahl[was] = wert
	zeigen()


func _senden() -> void:
	var t: Dictionary = v.st.t
	var s: Dictionary = v.d.zeugen.saetze
	if t.klasse:
		if _laeuft:
			return
		_laeuft = true
		var a = await _ruf("rapport", {"p_hypothese": _wahl.hypothese, "p_carte1": _wahl.carte1, "p_carte2": _wahl.carte2, "p_inconnu": _wahl.inconnu})
		_laeuft = false
		if a == null or a == "refuse":
			_sag([s.echec])
			return
	v.klang.signal_("richtig")
	t.bericht = _wahl.duplicate()
	t.teil = "ende"
	v.merken()
	zeigen()
	if t.klasse:
		_sag([s.envoye] + ([s.pause] if s.has("pause") else []))
	else:
		_sag([s.envoyeLocal, s.fin], v.reise.bind(false))


# --- Klassenmodus ---

func _anmelden(l: Node) -> void:
	var t: Dictionary = v.st.t
	var d: Dictionary = v.d.zeugen
	var x: Dictionary = v.d.text
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 26)
	l.add_child(r)
	var links := _spalte(r, 0.7)
	v.ui._zeile(links, v.ui._beide(x.sitzung), 20)
	v.ui._text(links, " ".join((_code + "·".repeat(4 - _code.length())).split("")), 38)
	v.ui.zahlenfeld(links, "s_", func(z: String) -> void:
		_meldung = ""
		_code = _code.left(-1) if z == "" else (_code + z).left(4)
		zeigen())
	var rechts := _spalte(r)
	v.ui._zeile(rechts, v.ui._beide(x.team), 20)
	var g := _reihe(rechts, 4)
	for n in d.teams.size():
		var team: String = d.teams[n]
		var b := _knopf(g, "team_%d" % n, team, func() -> void:
			t.team = team
			zeigen())
		b.add_theme_font_size_override("font_size", 17)
		v.ui.markieren(b, t.team == team)
	v.ui._zeile(rechts, v.ui._beide(x.zeuge), 20)
	g = _reihe(rechts, 2)
	for wer: String in d.wer:
		v.ui.markieren(_knopf(g, "rolle_" + wer, str(d.namen[wer].nom), func() -> void:
			t.rolle = wer
			zeigen()), t.rolle == wer)
	_knopf(rechts, "beitreten", x.beitreten, _beitreten).disabled = _code.length() < 4 or t.team == "" or t.rolle == "" or _laeuft
	if _meldung != "":
		v.ui._zeile(rechts, _meldung, 18, v.ui.ORANGE)
	_knopf(rechts, "allein", x.allein, _allein)


func _beitreten() -> void:
	var t: Dictionary = v.st.t
	_laeuft = true
	t.sitzung = _code
	var a = await _ruf("rejoindre", {"p_equipe": t.team, "p_role": t.rolle})
	_laeuft = false
	if a == "ok":
		v.klang.signal_("richtig")
		_meldung = ""
		t.merge({"karten": [], "fragen": []}, true)
		v.Speicher.schreiben("klasse", {"an": true})
		_teil("fragen", v.d.zeugen.saetze.dossier)
		return
	v.klang.signal_("hilfe")
	_meldung = v.ui._beide(v.d.text.kein_netz if a == null else v.d.text.sitzung_falsch)
	zeigen()


## Zufaelliger Geraeteschluessel, nur in diesem Browser. Kein Name, keine Anmeldung.
func _geraet() -> String:
	var w: Dictionary = v.Speicher.lesen("geraet")
	if not w.has("k"):
		w = {"k": Crypto.new().generate_random_bytes(16).hex_encode()}
		v.Speicher.schreiben("geraet", w)
	return w.k


## Aufruf einer Serverfunktion. null: keine Verbindung
func _ruf(was: String, mit := {}) -> Variant:
	var h := HTTPRequest.new()
	h.accept_gzip = false  # im Browser ist die Antwort schon ausgepackt
	h.timeout = 8
	add_child(h)
	mit.merge({"p_session": v.st.t.sitzung, "p_jeton": _geraet()})
	var aus = null
	if h.request(str(v.d.klasse.url) + "/rest/v1/rpc/orsay_" + was, ["Content-Type: application/json", "apikey: " + str(v.d.klasse.key)], HTTPClient.METHOD_POST, JSON.stringify(mit)) == OK:
		var r: Array = await h.request_completed
		if r[0] == HTTPRequest.RESULT_SUCCESS and r[1] == 200:
			aus = JSON.parse_string(r[3].get_string_from_utf8())
			if aus == null:
				aus = {} if was == "etat" else ""
	h.queue_free()
	return aus


func _process(dt: float) -> void:
	if not v or v.st.get("szene", "") != "zeugen" or not v.st.t.klasse or v.st.t.teil not in ["warten", "leiste", "spuren", "bericht"]:
		return
	_abfrage -= dt
	if _abfrage > 0:
		return
	_abfrage = PARALLEL
	var a = await _ruf("etat")
	if v.st.szene != "zeugen":
		return
	var vorher := JSON.stringify([_server, _meldung, _stumm >= 2])
	if a == null:
		_stumm += 1
		_meldung = v.ui._beide(v.d.text.netz_wartet)
	else:
		_stumm = 0
		_server = a
		_meldung = ""
		# Notizen, die beim Notieren nicht angekommen sind, nachreichen
		for k: String in v.st.t.karten:
			if k not in a.get("cartes", []):
				_ruf("carte", {"p_carte": k})
		for p: float in a.get("pistes", []):
			if p not in v.st.t.spuren and _runde.get("nr", 0) != int(p) and not _laeuft:
				v.st.t.spuren.append(p)
	if vorher != JSON.stringify([_server, _meldung, _stumm >= 2]) and (v.st.t.teil != "bericht" or _stumm == 2 or _stumm == 0):
		zeigen()
