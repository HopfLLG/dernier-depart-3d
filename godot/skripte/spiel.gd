extends Node3D
## Das Spiel: verbindet Kern (Regeln), Welt (Raeume) und Fenster (Oberflaeche).

const Kern := preload("res://skripte/kern.gd")
const Welt := preload("res://skripte/welt.gd")
const Gitter := preload("res://skripte/gitter.gd")
const Spieler := preload("res://skripte/spieler.gd")
const Pakete := preload("res://skripte/pakete.gd")
const Fenster := preload("res://skripte/fenster.gd")
const Speicher := preload("res://skripte/speicher.gd")
const Klang := preload("res://skripte/klang.gd")
const PAKET := "drehbuch"
const Vorspann := preload("res://skripte/vorspann.gd")
const Auftakt := preload("res://skripte/auftakt.gd")
const Bonus := preload("res://skripte/bonus.gd")
const Erfahrung := preload("res://skripte/erfahrung.gd")
const STIMMEN := "stimmen"
const VORSPANN := "vorspann"
const NAMEN := {"vorspann": "Prologue", "stimmen": "Voix"}
const NAH := 1.9
const BILD_MAX := 1100  ## laengere Seite der Bilder aus dem Paket, spart Texturspeicher
## Knoten bzw. Merker, bei denen die Kiste aufgeht: [Merker, Knoten] je Stufe
const KISTE := {"zu": "visseuse_donnee", "rolle": "ouverture", "auf": "decouverte", "offen": "bords"}
const SUCHZEIT := 75.0  ## Bei Suchaufgaben erscheint die Raute erst nach einer Weile

var kern: RefCounted
var welt: Node3D
var gitter: RefCounted
var spieler: Camera3D
var pakete: Node
var ui: CanvasLayer
var e := {}            ## Spielstand
var f := {}            ## offener Dialog: knoten, zeilen, i, ton, bis (so viele Zeilen gehoeren zur Antwort)
var gehalten := ""
var demo := false
var im_spiel := false
var regler := {"de": false, "ruhig": false, "ton": true, "stimmen": true, "musik": true}
var _dateien := {}
var _dann: Callable
var _karte := false
var _neue_notiz := false
var _such := 0.0
var _suchziel := ""
var _suchzeit := SUCHZEIT
var _kreis: MeshInstance3D
var _ton := AudioStreamPlayer.new()
var _tonstueck := ""
var _schritte: Array[AudioStreamPlayer] = []
var _beginn := 0
var _hilfen := 0
var _probe := false
var _uhr := 0.0
var _raum := ""
var _datei_ruf: JavaScriptObject
var klang: Node
var _gesagt := ""
var _signalpause := 0.0  ## kurz nach einem Signal wartet die Stimme
var _ladetext := ""
var _neu_wartet := false
var _tuerstand := []
var _nur_stimmen := false
var vorspann: Node3D
var _vorspann_daten := {}
var auftakt: Node3D
var bonus: Control
var xp := Erfahrung.new()
var _passer := ""
var _fehlt := {}        ## Pakete, die es auf dem Server nicht gibt


func _ready() -> void:
	get_viewport().scaling_3d_scale = 0.75
	regler.merge(Speicher.lesen("regler"), true)
	klang = Klang.new()
	add_child(klang)
	klang.stellen(regler)
	add_child(_ton)
	_ton.finished.connect(func() -> void: _ton_aus())
	for n in 2:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://ton/schritt%d.wav" % (n + 1))
		p.volume_db = -11
		add_child(p)
		_schritte.append(p)
	pakete = Pakete.new()
	add_child(pakete)
	ui = Fenster.new()
	ui.de = regler.de
	add_child(ui)
	ui.weiter.connect(_weiter)
	ui.gewaehlt.connect(_waehlen)
	ui.geschlossen.connect(_schliessen)
	ui.deutsch.connect(func() -> void:
		regler.de = not regler.de
		_regler_neu())
	ui.carnet_auf.connect(_carnet)
	ui.menue_auf.connect(func() -> void:
		if f.is_empty():
			_karte = true
			ui.menue(regler, kern.code(e) if im_spiel and not e.flags.is_empty() else ""))
	ui.gegenstand.connect(func(o: String) -> void:
		gehalten = "" if gehalten == o else o
		_zeigen())
	ui.ton_gewaehlt.connect(_ton_an)
	ui.fortsetzen.connect(func() -> void:
		if _vorspann_offen():
			_vorspann_an(true)
		else:
			_spielen(_gespeichert(), true))
	ui.ueberspringen.connect(func() -> void:
		_passer = ""
		_karte = true
		ui.ueberspringen_feld(vorspann.d.text.ueberspringen, vorspann.d.text.ueberspringen_wer, "", ""))
	ui.zahl.connect(_passer_zahl)
	ui.neues_spiel.connect(func() -> void:
		if _gespeichert() != null or _vorspann_offen():
			ui.frage_neu()
		else:
			_neu())
	ui.stand_code.connect(_stand_code)
	ui.schalter.connect(_schalter)
	ui.geklickt.connect(func() -> void: klang.signal_("klick"))
	ui.noch_einmal.connect(func() -> void:
		if vorspann:
			vorspann.noch_einmal()
			return
		_ton_aus()
		_gesagt = ""
		_zeigen())
	ui.stimmen_holen.connect(func() -> void:
		_nur_stimmen = true
		ui.code_feld("Tapez le code de la classe. Bitte den Klassencode eintippen."))
	pakete.fortschritt.connect(func(a: float) -> void:
		if _ladetext != "":
			_ladetext = "%s : %d %%" % [_ladetext.get_slice(" : ", 0), roundi(a * 100)]
			ui.ladestand(_ladetext))
	ui.code_eingegeben.connect(_klassencode)
	ui.ohne_code.connect(func() -> void:
		demo = true
		_laden(FileAccess.get_file_as_bytes("res://demo/drehbuch.json"), {}))
	if OS.has_feature("web"):
		_ohne_netz()
		var suche := str(JavaScriptBridge.eval("location.search", true))
		_probe = suche.contains("probe")
		if suche.contains("suche="):
			_suchzeit = suche.get_slice("suche=", 1).to_float()
	await pakete.vorbereiten()
	if pakete.paket_da(PAKET):
		_paket()
	else:
		_code_karte()


## Sobald das Spiel laeuft, legt der Browser einen Vorrat fuer den Start ohne Netz an
func _ohne_netz() -> void:
	await get_tree().create_timer(12.0).timeout
	JavaScriptBridge.eval("if ('serviceWorker' in navigator) navigator.serviceWorker.register('ohnenetz.js').catch(() => {})", true)


# --- Paket ---

func _code_karte() -> void:
	ui.code_abfrage(pakete.server_da(), "Demofassung ansehen")
	_dateiknopf(true)


func _klassencode(code: String) -> void:
	ui.code_meldung("Code wird geprüft …", true)
	var x: String = await pakete.mit_code(PAKET, code)
	if x != "":
		ui.code_meldung(x, false)
	else:
		_paket()
		_stimmen_laden(code)


## Nach dem Drehbuch im Hintergrund. Fehlt das Paket auf dem Server, bleibt das Spiel stumm, aber spielbar.
func _stimmen_laden(code: String) -> String:
	if _ladetext != "":
		return ""
	var x := ""
	for n: String in [VORSPANN, STIMMEN]:
		if pakete.paket_da(n):
			continue
		_ladetext = "%s : 0 %%" % NAMEN[n]
		if not im_spiel and not vorspann and not auftakt:
			_titel()
		var y: String = await pakete.mit_geduld(n, code)
		_ladetext = ""
		if y == "" and n == VORSPANN:
			_vorspann_oeffnen()
			if _neu_wartet:
				_neu_wartet = false
				_neu()
		elif y == "":
			klang.stimmen_oeffnen("user://%s.zip" % STIMMEN)
		else:
			print("%s: %s" % [n, y])
			if n == VORSPANN and _neu_wartet:
				# lieber ohne Vorspann spielen als gar nicht
				_neu_wartet = false
				_spielen(kern.neu())
			if pakete.endgueltig:
				_fehlt[n] = true
			if n == STIMMEN:
				x = y
	if vorspann:
		vorspann.noch_einmal()
	elif not im_spiel and _karte and ui.knoepfe.has("neu"):
		_titel()
	elif im_spiel and not f.is_empty():
		_gesagt = ""
		_zeigen()
	return x


func _stimmenstand() -> String:
	if demo:
		return ""
	if _ladetext != "":
		return _ladetext
	var fehlt := (klang.stimmen == null) or (_vorspann_daten.is_empty() and not _fehlt.has(VORSPANN))
	return "holen" if fehlt and pakete.server_da() else ""


## Safari oeffnet die Dateiauswahl nur bei einem Tipp auf ein echtes Seitenelement.
## Deshalb liegt dieser eine Knopf als HTML ueber dem Spiel.
func _dateiknopf(an: bool) -> void:
	if not OS.has_feature("web"):
		return
	if not an:
		JavaScriptBridge.eval("document.getElementById('paketwahl')?.remove()", true)
		return
	_datei_ruf = JavaScriptBridge.create_callback(func(a: Array) -> void: _aus_datei(Marshalls.base64_to_raw(str(a[0]))))
	JavaScriptBridge.get_interface("window").__paket = _datei_ruf
	JavaScriptBridge.eval("""(() => {
		document.getElementById('paketwahl')?.remove()
		const l = document.createElement('label'); l.id = 'paketwahl'; l.textContent = 'Paketdatei öffnen'
		l.style.cssText = 'position:fixed;left:50%;bottom:22px;transform:translateX(-50%);padding:12px 22px;border-radius:12px;border:2px solid #a3bddb;background:#fdf8f1;color:#383040;font:18px system-ui;cursor:pointer;z-index:5'
		const i = document.createElement('input'); i.type = 'file'; i.accept = '.zip,application/zip'; i.style.display = 'none'
		i.onchange = () => { const r = new FileReader(); r.onload = () => window.__paket(r.result.slice(r.result.indexOf(',') + 1)); if (i.files[0]) r.readAsDataURL(i.files[0]) }
		l.append(i); document.body.append(l)
	})()""", true)


func _aus_datei(daten: PackedByteArray) -> void:
	if pakete.aus_datei(VORSPANN, daten, "vorspann.json") == "":
		ui.code_abfrage(pakete.server_da(), "Demofassung ansehen")
		ui._meldung.text = "Der Vorspann ist geladen. Jetzt noch drehbuch.zip öffnen."
		return
	if pakete.aus_datei(STIMMEN, daten, "lippen.json") == "":
		klang.stimmen_oeffnen("user://%s.zip" % STIMMEN)
		ui.code_abfrage(pakete.server_da(), "Demofassung ansehen")
		ui._meldung.text = "Die Stimmen sind geladen. Jetzt noch drehbuch.zip öffnen."
		return
	var x: String = pakete.aus_datei(PAKET, daten, "drehbuch.json")
	if x != "":
		ui.code_abfrage(pakete.server_da(), "Demofassung ansehen")
		ui._meldung.text = x
	else:
		_paket()


func _paket() -> void:
	demo = false
	_dateien = pakete.lesen(PAKET)
	_vorspann_oeffnen()
	if klang.stimmen == null and pakete.paket_da(STIMMEN):
		klang.stimmen_oeffnen("user://%s.zip" % STIMMEN)
	_laden(_dateien.get("drehbuch.json", PackedByteArray()), _dateien)


func _laden(roh: PackedByteArray, dateien: Dictionary) -> void:
	var w = JSON.parse_string(roh.get_string_from_utf8())
	if not w is Dictionary or w.get("format") != 1:
		ui.code_abfrage(pakete.server_da(), "Demofassung ansehen")
		ui._meldung.text = "Das Spielpaket passt nicht zu dieser Version."
		return
	_dateiknopf(false)
	kern = Kern.new(w)
	for n: String in dateien:
		if n.ends_with(".webp"):
			var b := Image.new()
			if b.load_webp_from_buffer(dateien[n]) == OK:
				var gross := maxi(b.get_width(), b.get_height())
				if gross > BILD_MAX:
					b.resize(b.get_width() * BILD_MAX / gross, b.get_height() * BILD_MAX / gross, Image.INTERPOLATE_LANCZOS)
				b.generate_mipmaps()
				ui.bilder[n.get_file().get_basename()] = ImageTexture.create_from_image(b)
	for alt: Node in [welt, spieler, _kreis]:
		if is_instance_valid(alt):
			alt.free()
	welt = Welt.new()
	add_child(welt)
	welt.bauen(kern.d, ui.bilder)
	var auf: Dictionary = kern.d.noeuds.get(KISTE.rolle, {})
	if auf.has("blick"):
		welt.kiste_bauen(Vector2(auf.blick.nach_x, auf.blick.nach_z))
	gitter = Gitter.new(kern.d)
	spieler = Spieler.new()
	spieler.wege = gitter
	spieler.fov = 62
	spieler.near = 0.08
	spieler.far = 80
	add_child(spieler)
	spieler.getippt.connect(_getippt)
	spieler.schritt.connect(func() -> void: _schritte.pick_random().play())
	spieler.angekommen.connect(_angekommen)
	spieler.sanft = regler.ruhig
	welt.stimmung.ruhig(regler.ruhig)
	_kreis_bauen()
	xp.laden(demo)
	ui.xp = xp.summe()
	if not xp.neu.is_connected(_xp_neu):
		xp.neu.connect(_xp_neu)
	e = kern.neu()
	_ort_setzen()
	_welt_neu()
	if welt.kiste:
		welt.kiste.vorwaermen(spieler)
	_titel()


func _kreis_bauen() -> void:
	_kreis = MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.24
	t.outer_radius = 0.29
	t.rings = 32
	t.ring_segments = 4
	_kreis.mesh = t
	_kreis.scale.y = 0.15
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1, 0.86, 0.55)
	_kreis.material_override = m
	_kreis.visible = false
	add_child(_kreis)


# --- Titel, Spielstand ---

func _merkname() -> String:
	return "stand_demo" if demo else "stand"


func _gespeichert() -> Variant:
	var w := Speicher.lesen(_merkname())
	# Ein leerer Stand zaehlt nur, wenn davor schon der Vorspann gespielt wurde
	var leer: bool = w.is_empty() or (w.get("flags", []).is_empty() and (demo or _vorspann_daten.is_empty()))
	return null if leer else kern.aus_speicher(w)


func _titel(hinweis := "") -> void:
	_vorspann_weg()
	_nur_stimmen = false
	im_spiel = false
	_karte = true
	spieler.gesperrt = true
	klang.schweig()
	ui.start(kern.d.titel, _gespeichert() != null or _vorspann_offen(), hinweis, _stimmenstand())


## Neue Ermittlung: erst der Vorspann, wenn sein Paket da ist
func _neu() -> void:
	if not demo and _vorspann_daten.is_empty() and _ladetext.begins_with(NAMEN[VORSPANN]):
		_neu_wartet = true  # es geht los, sobald er da ist
		_titel("Encore un instant : le prologue arrive.\nEinen Moment noch, der Vorspann wird geladen.")
		return
	_neu_wartet = false
	if demo or _vorspann_daten.is_empty():
		_spielen(kern.neu())
	elif Auftakt.gibt_es():
		_auftakt_an()
	else:
		_vorspann_an(false)


## Eine Fahrt durch den Ausstellungssaal, dann beginnt der Vorspann in der Schule
func _auftakt_an() -> void:
	_vorspann_weg()
	im_spiel = false
	_karte = false
	f = {}
	ui.karte_weg()
	ui.dialog({})
	ui._kopf.visible = false
	welt.visible = false
	spieler.gesperrt = true
	auftakt = Auftakt.new()
	add_child(auftakt)
	auftakt.fertig.connect(func() -> void:
		auftakt.abbauen()
		auftakt = null
		_vorspann_an(false))
	auftakt.bauen(self)


func _vorspann_oeffnen() -> void:
	if not pakete.paket_da(VORSPANN):
		return
	var a: Dictionary = pakete.lesen(VORSPANN)
	var w = JSON.parse_string(a.get("vorspann.json", PackedByteArray()).get_string_from_utf8())
	if w is Dictionary and w.get("format") == 1:
		_vorspann_daten = {"d": w, "dateien": a}


func _vorspann_offen() -> bool:
	return not demo and not _vorspann_daten.is_empty() and Vorspann.gespeichert()


func _vorspann_bauen() -> void:
	im_spiel = false
	_karte = false
	f = {}
	ui.karte_weg()
	welt.visible = false
	spieler.gesperrt = true
	klang.raum("schule")
	vorspann = Vorspann.new()
	add_child(vorspann)
	vorspann.bauen(self, _vorspann_daten.d, _vorspann_daten.dateien)


func _vorspann_an(weiter_: bool) -> void:
	if not weiter_:
		_xp_leeren(["vorspann", "fall", "bonus"])
		Speicher.schreiben("klasse", {})
	_vorspann_bauen()
	vorspann.fertig.connect(_vorspann_fertig)
	vorspann.beginnen(weiter_)


func _vorspann_fertig() -> void:
	Vorspann.vergessen()
	_vorspann_weg()
	_spielen(kern.neu())


func _vorspann_weg() -> void:
	if vorspann:
		vorspann.abbauen()
		vorspann = null
		welt.visible = true
		spieler.current = true


func _rueckfahrt(bilanz: String) -> void:
	_vorspann_bauen()
	vorspann.zum_titel.connect(func() -> void: _titel())
	vorspann.rueckfahrt(bilanz)


## Ueberspringen nur mit dem Code der Lehrkraft
func _passer_zahl(z: String) -> void:
	_passer = _passer.left(-1) if z == "" else _passer + z
	var falsch: bool = _passer.length() == 4 and _passer != vorspann.d.passer
	if _passer == vorspann.d.passer:
		_vorspann_fertig()
		return
	if falsch:
		klang.signal_("hilfe")
		_passer = ""
	ui.ueberspringen_feld(vorspann.d.text.ueberspringen, vorspann.d.text.ueberspringen_wer, _passer, ui._beide(vorspann.d.text.falsch) if falsch else "")


func _bilanz(schluss := false) -> String:
	var m := maxi(1, roundi((Time.get_ticks_msec() - _beginn) / 60000.0))
	var t := "%d min · %d aide%s · %d XP" % [m, _hilfen, "" if _hilfen == 1 else "s", xp.summe()]
	var b := xp.bericht() if schluss else {}
	if b.is_empty():
		return t
	return "%s : %d XP\nSans faute : %d sur %d" % [b.rang.fr, b.xp, b.gut, b.von] + ("\nBonus : +%d XP" % b.bonus if b.bonus else "") + ("\n%s, fehlerfrei: %d von %d" % [b.rang.de, b.gut, b.von] if regler.de else "")


func _xp_neu(n: int) -> void:
	ui.xp = xp.summe()
	ui.xp_zeigen(n, regler.ruhig)


func _xp_leeren(teile: Array) -> void:
	xp.leeren(teile)
	ui.xp = xp.summe()


## Antwort im Fall werten. Nur echte Aufgaben zaehlen: Es muss auch eine falsche Antwort geben.
func _xp_werten(id: String, ton: String) -> void:
	if ton not in ["ok", "aide"] or not kern.antworten(e, f.knoten).any(func(a: Dictionary) -> bool: return a.get("ton", "") == "aide"):
		return
	# In einem Knoten koennen mehrere Aufgaben stecken (t1_A, t2_B ...)
	var aufgabe: String = f.knoten + ("/" + id.get_slice("_", 0) if kern.d.noeuds[f.knoten].get("karten", "") != "" else "")
	if ton == "ok":
		xp.richtig("fall", aufgabe)
	else:
		xp.daneben("fall", aufgabe)


func _spielen(stand: Dictionary, geht_weiter := false) -> void:
	# Ein Code von einem anderen Geraet bringt keine XP mit. Der eigene Stand behaelt seine.
	if not geht_weiter:
		var alt: Variant = _gespeichert()
		if stand.flags.is_empty() or alt == null or kern.kapitel(alt) != kern.kapitel(stand):
			_xp_leeren(["fall"])
	e = stand
	f = {}
	gehalten = ""
	im_spiel = true
	_karte = false
	_beginn = Time.get_ticks_msec()
	_hilfen = 0
	var b := Speicher.lesen("bilanz") if geht_weiter else {}
	if b.get("kapitel") == kern.kapitel(e):
		_beginn -= int(b.dauer)
		_hilfen = int(b.hilfen)
	ui.karte_weg()
	_ort_setzen()
	_welt_neu()
	_kiste(true)
	Speicher.schreiben(_merkname(), e)
	_zeigen()
	if e.flags.is_empty():
		_karte = true
		ui.hilfe()
		_zeigen()


## Fuer die Lehrkraft: ihr Code zum Ueberspringen und zwei Ziffern fuehren an eine Stelle des Vorspanns
func _sprung(text: String) -> bool:
	if demo or _vorspann_daten.is_empty() or text.length() != 6 or text.left(4) != str(_vorspann_daten.d.passer):
		return false
	var d: Dictionary = _vorspann_daten.d
	var n := int(text.right(2)) - 1
	var karten: Array = d.zeugen.karten.keys()
	var z := func(teil: String) -> Dictionary: return {"szene": "zeitung", "station": d.schule.tisch, "gesehen": [], "z": {"teil": teil, "k": 0, "fertig": [], "antworten": {}}}
	var t := func(teil: String, mit: Array, spuren := []) -> Dictionary: return {"szene": "zeugen", "station": d.schule.tisch, "gesehen": [],
		"t": {"teil": teil, "klasse": false, "sitzung": "", "team": "", "rolle": "", "rang": 0, "fragen": [], "karten": mit, "spuren": spuren}}
	var stellen := [null, {"szene": "schule", "station": d.schule.start, "gesehen": []}, {"szene": "schule", "station": d.schule.anruf, "gesehen": []},
		{"szene": "schule", "station": d.schule.tisch, "gesehen": []}, z.call("artikel"), z.call("bogen"), z.call("guide"), z.call("welches"),
		t.call("intro", []), t.call("fragen", []), t.call("leiste", karten), t.call("spuren", karten),
		t.call("bericht", karten, d.zeugen.spuren.map(func(x: Dictionary) -> float: return float(x.id))), {"szene": "reise", "gesehen": []}, null]
	if n < 0 or n >= stellen.size():
		return false
	ui.eingabe_leeren()
	if n == 0:
		_auftakt_an()
	elif n == stellen.size() - 1:
		_rueckfahrt("")
	else:
		Speicher.schreiben(Vorspann.MERK, stellen[n])
		_vorspann_an(true)
	return true


func _stand_code(text: String) -> void:
	if _sprung(text):
		return
	var s = kern.aus_code(text)
	if s == null and text.length() == 8 and text.is_valid_int() and pakete.server_da():
		# Acht Ziffern sind der Klassencode: hier getippt, holt er das Drehbuch neu
		ui.eingabe_leeren()
		ui.code_feld("Code wird geprüft …")
		if _nur_stimmen:
			_nur_stimmen = false
			var y: String = await _stimmen_laden(text)
			if y != "":
				_nur_stimmen = true
				ui.code_feld(y)
			return
		var x: String = await pakete.mit_code(PAKET, text)
		if x == "":
			demo = false
			_paket()
			_stimmen_laden(text)
		else:
			ui.code_feld(x)
	elif s == null:
		ui.code_feld("Ce code ne marche pas. Vérifiez les lettres et les chiffres." + ("\nDieser Code stimmt nicht." if regler.de else ""))
	else:
		ui.eingabe_leeren()
		_spielen(s)


func _ort_setzen() -> void:
	var o: Dictionary = kern.d.kapitel[kern.kapitel(e)].ort
	spieler.pfad = PackedVector2Array()
	spieler.ort = Vector2(o.x, o.z)
	spieler.drehung = -PI / 2 - deg_to_rad(o.dir)
	spieler.neigung = Spieler.NIVEAU
	_kreis.visible = false


func _schalter(n: String) -> void:
	match n:
		"titel":
			_titel()
		"neu":
			_neu()
		_:
			regler[n] = not regler[n]
			_regler_neu()
			ui.menue(regler, kern.code(e) if im_spiel and not e.flags.is_empty() else "")


func _regler_neu() -> void:
	Speicher.schreiben("regler", regler)
	ui.de = regler.de
	spieler.sanft = regler.ruhig
	welt.stimmung.ruhig(regler.ruhig)
	klang.stellen(regler)
	if vorspann:
		vorspann.auffrischen()
	elif not im_spiel:
		_titel()
	else:
		_zeigen()


# --- Aenderungen am Spielstand ---

func _aendern(neu: Dictionary) -> void:
	if neu.notes.size() > e.notes.size():
		_neue_notiz = true
		_signal("notiz")
	elif kern.taschen(neu).size() > kern.taschen(e).size():
		_signal("nehmen")
	if kern.kapitel(neu) > kern.kapitel(e):
		_beginn = Time.get_ticks_msec()
		_hilfen = 0
	e = neu
	if gehalten != "" and gehalten not in kern.taschen(e):
		gehalten = ""
	Speicher.schreiben(_merkname(), e)
	Speicher.schreiben("bilanz", {"kapitel": kern.kapitel(e), "dauer": Time.get_ticks_msec() - _beginn, "hilfen": _hilfen})
	_welt_neu()


func _welt_neu() -> void:
	var sichtbar: Array = kern.d.punkte.keys().filter(func(n: String) -> bool: return kern.sichtbar(e, n))
	var offen: Array = kern.d.tueren.keys().filter(func(n: String) -> bool: return kern.offen(e, n))
	welt.auffrischen(sichtbar, offen)
	if im_spiel and not _tuerstand.is_empty() and offen.size() > _tuerstand.size():
		klang.signal_("tuer")
	_tuerstand = offen
	gitter.bauen(offen, sichtbar)
	var z: Dictionary = kern.ziel(e)
	var schluessel := "%s|%s" % [z.point, z.get("cherche", false)]
	if schluessel != _suchziel:
		_suchziel = schluessel
		_such = _suchzeit if z.get("cherche", false) else 0.0
	welt.ziel(z.point if _such <= 0 else "")


# --- Welt antippen ---

func _getippt(punkt: Vector2) -> void:
	if not f.is_empty() or _karte:
		return
	var von := spieler.project_ray_origin(punkt)
	var q := PhysicsRayQueryParameters3D.create(von, von + spieler.project_ray_normal(punkt) * 60)
	var t := get_world_3d().direct_space_state.intersect_ray(q)
	if t.is_empty():
		return
	var k: Node = t.collider
	if k.has_meta("stelle"):
		zur_stelle(k.get_meta("stelle"))
	elif k.has_meta("tuer"):
		var n: String = k.get_meta("tuer")
		var o := Vector2(kern.d.tueren[n].x, kern.d.tueren[n].z)
		_hingehen(o, 3.2, 1.3, func() -> void: _gag(kern.zu(e, n)))
	elif k.has_meta("bonus"):
		var o := Vector2(k.position.x, k.position.z)
		_hingehen(o, 1.7, 1.35, func() -> void:
			spieler.schaue(o)
			var zu := _bonus_zu(k.get_meta("bonus"))
			if zu.is_empty():
				bonus_auf(k.get_meta("bonus"))
			else:
				_gag(zu))
	elif k.has_meta("boden"):
		_hingehen(Vector2(t.position.x, t.position.z), 0, 0, Callable())


func zur_stelle(n: String) -> void:
	var o: Dictionary = kern.d.punkte[n].ort
	var ideal: float = 1.75 if kern.d.punkt_person.has(n) else 1.0 + o.r
	_hingehen(Vector2(o.x, o.z), NAH + o.r, ideal, func() -> void:
		spieler.schaue(Vector2(o.x, o.z))
		_antippen(n))


## Geht hin und tut dann etwas. nah: Aus diesem Abstand geht es sofort, 0 = genau dorthin gehen
func _hingehen(ziel: Vector2, nah: float, ideal: float, dann: Callable) -> void:
	_dann = dann
	if nah > 0 and spieler.ort.distance_to(ziel) <= nah:
		spieler.pfad = PackedVector2Array()
		_angekommen()
		return
	var p: Vector2 = gitter.naechste(ziel, nah + 0.6, spieler.ort, ideal) if nah > 0 else ziel
	if p == Vector2.INF or not spieler.gehe(p):
		if nah > 0 and spieler.ort.distance_to(ziel) < nah + 1.5:
			_angekommen()
		else:
			_dann = Callable()
		return
	var z: Vector2 = spieler.pfad[spieler.pfad.size() - 1]
	_kreis.position = Vector3(z.x, 0.02, z.y)
	_kreis.visible = true


func _angekommen() -> void:
	_kreis.visible = false
	var d := _dann
	_dann = Callable()
	if d.is_valid():
		d.call()


## Im Klassenmodus oeffnet ein Bonusspiel erst, wenn die Aufgabe davor geschafft ist. Sonst ist es immer offen.
## Gibt den Hinweis zurueck, solange es zu ist. Merker und Hinweis stehen im Paket.
func _bonus_zu(n: String) -> Array:
	var b: Dictionary = kern.d.get("bonus", {}).get(n, {})
	if demo or not b.has("frei") or not Speicher.lesen("klasse").get("an", false) or b.frei in e.flags:
		return []
	return b.zu


## Bonusspiel ueber dem Bild. Der Fall wartet, auch die Zeit in der Bilanz steht still
func bonus_auf(n: String) -> void:
	if bonus:
		return
	_ton_aus()
	klang.schweig()
	var karte := _karte
	_karte = true
	if im_spiel:
		_zeigen()
	bonus = Bonus.new()
	ui.wurzel.add_child(bonus)
	bonus.bauen(self, n)
	get_viewport().disable_3d = true
	var seit := Time.get_ticks_msec()
	bonus.zu.connect(func() -> void:
		get_viewport().disable_3d = false
		_beginn += Time.get_ticks_msec() - seit
		_karte = karte
		bonus.abbauen()
		bonus = null
		if im_spiel:
			_zeigen())


func bonus_werten(n: String, gut: bool) -> void:
	if gut:
		xp.richtig("bonus", n)
	else:
		xp.daneben("bonus", n)


func _antippen(n: String) -> void:
	var o := gehalten if gehalten in kern.taschen(e) else ""
	gehalten = ""
	var r: Dictionary = kern.antippen(e, n, o)
	_aendern(r.e)
	_oeffnen(r.knoten, r.zeilen, r.vorher, "")


func _gag(zeilen: Array) -> void:
	if not zeilen.is_empty():
		_oeffnen(null, zeilen, 0, "")


# --- Dialog ---

func _oeffnen(knoten: Variant, zeilen: Array, bis: int, ton: String) -> void:
	_ton_aus()
	if zeilen.is_empty() and knoten == null:
		f = {}
	else:
		f = {"knoten": knoten, "zeilen": zeilen, "i": 0, "ton": ton, "bis": bis, "saat": randi()}
	# Manche Dialoge haben einen festen Blickpunkt
	if knoten != null and kern.d.noeuds[knoten].has("blick"):
		var b: Dictionary = kern.d.noeuds[knoten].blick
		if spieler.ort.distance_to(Vector2(b.x, b.z)) > 0.3:
			spieler.gehe(Vector2(b.x, b.z))
		spieler.schaue_von(Vector2(b.x, b.z), Vector2(b.nach_x, b.nach_z))
	_zeigen()


func _letzte() -> bool:
	return f.i >= f.zeilen.size() - 1


func _antworten() -> Array:
	if f.is_empty() or f.knoten == null:
		return []
	var a: Array = kern.antworten(e, f.knoten)
	if kern.d.noeuds[f.knoten].get("mischen", false):
		var z := RandomNumberGenerator.new()
		z.seed = f.saat
		for i in range(a.size() - 1, 0, -1):
			var j := z.randi_range(0, i)
			var t: Dictionary = a[i]
			a[i] = a[j]
			a[j] = t
	return a


func _weiter() -> void:
	if vorspann:
		vorspann.weiter()
		return
	if f.is_empty():
		return
	if not _letzte():
		f.i += 1
	elif _antworten().is_empty():
		f = {}
	_zeigen()


func _waehlen(id: String) -> void:
	if vorspann:
		vorspann.waehlen(id)
		return
	if id == "zug" and not f.is_empty():
		_rueckfahrt(_bilanz(true))
		return
	if f.is_empty() or f.knoten == null or not _letzte():
		return
	var ton := ""
	var gibt_es := false
	for a: Dictionary in _antworten():
		if a.id == id:
			gibt_es = true
			ton = a.get("ton", "")
	if not gibt_es:
		return
	if ton == "aide":
		_hilfen += 1
		_signal("hilfe")
	elif ton == "ok":
		_signal("richtig")
	_xp_werten(id, ton)
	var r: Dictionary = kern.waehlen(e, f.knoten, id)
	_aendern(r.e)
	_oeffnen(r.knoten, r.antwort + (kern.zeilen(e, r.knoten) if r.knoten != null else []), r.antwort.size(), ton)


func _schliessen() -> void:
	_ton_aus()
	if vorspann:
		_karte = false
		ui.karte_weg()
		return
	if _karte and not im_spiel:
		_titel()
		return
	if _karte:
		_karte = false
		ui.karte_weg()
	else:
		f = {}
	_zeigen()


func _carnet() -> void:
	if not im_spiel and not vorspann:
		return
	_karte = true
	_neue_notiz = false
	ui.carnet(e.notes, kern.d, _toene(kern.d.akte), xp.stempel())


func _toene(liste: Array) -> Dictionary:
	var aus := {}
	for t: String in liste:
		if _dateien.has("ton/%s.mp3" % t) and not demo:
			aus[t] = kern.d.toene[t]
	return aus


func _kiste(sofort := false) -> void:
	if not welt.kiste:
		return
	var s := 0
	if KISTE.offen in e.flags and f.get("knoten") != KISTE.rolle:
		s = 3
	elif KISTE.zu in e.flags:
		s = 1 if f.get("knoten") == KISTE.rolle and not _letzte() else 2
	if s == 1 and welt.kiste.stufe == 0 and not sofort:
		klang.signal_("schrauber")
	welt.kiste.zeigen(s, sofort)


func _signal(n: String) -> void:
	klang.signal_(n)
	_signalpause = 0.5


func _ton_an(stueck: String) -> void:
	if _tonstueck == stueck:
		_ton_aus()
		return
	_ton.stream = AudioStreamMP3.load_from_buffer(_dateien["ton/%s.mp3" % stueck])
	_ton.play()
	klang.schweig()
	klang.leiser(true)
	_tonstueck = stueck
	ui.ton_laeuft(stueck)


func _ton_aus() -> void:
	_ton.stop()
	klang.leiser(false)
	_tonstueck = ""
	ui.ton_laeuft("")


## Oberflaeche an den Zustand anpassen
func _zeigen() -> void:
	if not im_spiel:
		return
	spieler.gesperrt = _karte or not f.is_empty()
	_kiste()
	var z: Dictionary = kern.ziel(e)
	_raum = welt.raum_bei(spieler.ort).nom
	ui.kopf(_raum, Kern.uhr(e.minutes), Fenster.klar(z.fr) + ("\n" + str(z.de) if regler.de else "") if f.is_empty() else "", e.notes.size() + kern.d.get("zeugen_carnet", {}).get("notes", []).size(), _neue_notiz)
	if f.is_empty():
		ui.dialog({})
		welt.spricht("")
		if spieler.ziel_neigung != null:
			spieler.ziel_neigung = Spieler.NIVEAU
		klang.schweig()
		_gesagt = ""
		ui.taschen(kern.taschen(e), kern.d.gegenstaende, gehalten)
		return
	var l: Dictionary = f.zeilen[f.i] if f.zeilen.size() else {"qui": "consigne", "fr": "", "de": ""}
	var x := {"wer": l.qui, "text": l, "name": kern.d.personen[l.qui], "farbe": kern.d.personen[l.qui].get("farbe", ""), "ruft": l.get("crie", false),
		"letzte": _letzte() and f.knoten == null, "ton": f.ton if f.i < f.bis and l.qui == "consigne" else ""}
	if f.knoten != null:
		var n: Dictionary = kern.d.noeuds[f.knoten]
		if n.has("titre"):
			x.titel = n.titre
		if n.has("ton"):
			x.toene = _toene(Kern.wert(n.ton, e))
		if n.has("karten"):
			x.karten = n.karten
			x.fotos = kern.d.fotos
		if _letzte():
			x.antworten = _antworten()
			x.schliessbar = n.get("schliessbar", false)
			x.nur_karten = n.get("karten", "") != "" and x.antworten.all(func(a: Dictionary) -> bool: return kern.d.fotos.keys().any(func(c: String) -> bool: return str(a.id).ends_with(n.karten + c)))
			if n.has("foto"):
				x.foto = n.foto
				x.fotos = kern.d.fotos
			if n.has("halte"):
				x.code = kern.code(Kern.anwenden(e, {"flags": [n.halte.merker]}))
				x.code_text = "Notez ce code pour le chapitre %d :" % n.halte.kapitel + ("\nSchreibt diesen Code für Kapitel %d auf:" % n.halte.kapitel if regler.de else "")
				x.bilanz = _bilanz()
			if n.get("ui", "") == "fin":
				x.schliessbar = true
				if not _vorspann_daten.is_empty() and not demo:
					x.antworten = x.get("antworten", []) + [_vorspann_daten.d.text.zug.merged({"id": "zug"})]
	x.stimme = klang.hat_stimme(l.qui, l.fr) and regler.stimmen and regler.ton
	ui.dialog(x)
	ui.ton_laeuft(_tonstueck)
	# Nur ein neuer Satz wird gesprochen, nicht jede Aenderung der Oberflaeche
	var satz := "%s|%d|%d|%s" % [f.knoten, f.saat, f.i, l.fr]
	if satz != _gesagt:
		_gesagt = satz
		klang.schweig()
		if _tonstueck == "":
			klang.sprich(l.qui, l.fr, _signalpause)
		_signalpause = 0.0
		welt.spricht(l.qui, 0.6 + 0.055 * str(l.fr).length())
		var wo: Vector2 = welt.sprecher(spieler.ort)
		if wo != Vector2.INF and spieler.pfad.is_empty() and f.knoten != KISTE.auf and not (f.knoten != null and kern.d.noeuds[f.knoten].has("blick")):
			spieler.schaue(wo)
	_blick_heben.call_deferred()


## Erst wenn das Fenster seine Groesse kennt
func _blick_heben() -> void:
	await get_tree().process_frame
	if im_spiel and not f.is_empty() and ui._dialog.visible:
		spieler.ueber_fenster(ui._dialog.global_position.y / ui.wurzel.size.y)


func _process(dt: float) -> void:
	if not kern:
		_uhr += dt
		if _probe and _uhr > 0.12:
			_uhr = 0
			_melden()
		return
	if im_spiel:
		klang.raum(welt.raum_bei(spieler.ort).lieu)
		welt.sicht(spieler.ort, _tuerstand)
		if klang.spricht():
			welt.mund(klang.mund())
		elif not f.is_empty() and klang.stimmen != null:
			welt.mund(-1.0)
	if _kreis.visible:
		var p := 1.0 + 0.08 * sin(Time.get_ticks_msec() * 0.006)
		_kreis.scale = Vector3(p, 0.15, p)
	if _such > 0 and im_spiel:
		_such -= dt
		if _such <= 0:
			welt.ziel(kern.ziel(e).point)
	_uhr += dt
	if _uhr < 0.12:
		return
	_uhr = 0
	if im_spiel and f.is_empty() and welt.raum_bei(spieler.ort).nom != _raum:
		_raum = welt.raum_bei(spieler.ort).nom
		ui.kopfzeile(_raum, Kern.uhr(e.minutes))
	if _probe:
		_melden()


## Nur mit ?probe in der Adresse: Zustand und Befehle fuer die Browsertests
func _melden() -> void:
	if not kern:
		var g0 := get_viewport().get_visible_rect().size
		JavaScriptBridge.eval("window.__probe=" + JSON.stringify({"knoepfe": _knopforte(), "breite": g0.x, "hoehe": g0.y,
			"meldung": ui._meldung.text if is_instance_valid(ui._meldung) else ""}), true)
		return
	var b = JavaScriptBridge.eval("(() => { const b = window.__befehl; window.__befehl = null; return b ? JSON.stringify(b) : '' })()", true)
	if b:
		var w: Dictionary = JSON.parse_string(str(b))
		if w.has("rueckfahrt"):
			_rueckfahrt(_bilanz(true))
		if w.has("vorspann") and vorspann:
			Speicher.schreiben(Vorspann.MERK, w.vorspann)
			_vorspann_weg()
			_vorspann_daten.d.klasse.url = w.get("klasse", _vorspann_daten.d.klasse.url)
			_vorspann_an(true)
		if w.has("bonus"):
			bonus_auf(w.bonus)
		if w.has("blick"):
			spieler.pfad = PackedVector2Array()
			spieler.ziel_drehung = null
			spieler.ort = Vector2(w.blick[0], w.blick[1])
			spieler.schaue(Vector2(w.blick[2], w.blick[3]))
			spieler.drehung = spieler.ziel_drehung
			spieler.neigung = w.blick[4] if w.blick.size() > 4 else Spieler.NIVEAU
			ui.wurzel.visible = w.has("mit_ui")
		if w.has("stelle") and f.is_empty() and not _karte:
			gehalten = w.get("mit", "")
			if w.get("gehen", false):
				zur_stelle(w.stelle)
			else:
				_antippen(w.stelle)
	var orte := _knopforte()
	var sicht := get_viewport().get_visible_rect().size
	var stellen := {}
	for n: String in kern.d.punkte:
		var o: Dictionary = kern.d.punkte[n].ort
		var v := Vector3(o.x, o.y, o.z)
		if kern.sichtbar(e, n) and not spieler.is_position_behind(v) and spieler.position.distance_to(v) < 14:
			var s := spieler.unproject_position(v)
			stellen[n] = [s.x, s.y]
	var geraete := {}
	for n: String in welt.geraete:
		var s := spieler.unproject_position(welt.geraete[n].position)
		geraete[n] = [s.x, s.y]
	var g := preload("res://skripte/messung.gd").grafik()
	JavaScriptBridge.eval("window.__probe=" + JSON.stringify({
		"knoepfe": orte, "breite": sicht.x, "hoehe": sicht.y, "x": spieler.ort.x, "z": spieler.ort.y, "drehung": spieler.drehung,
		"geht": not spieler.pfad.is_empty(), "stellen": stellen, "geraete": geraete, "im_spiel": im_spiel, "karte": _karte, "e": e, "ziel": kern.ziel(e).point, "raute": welt._raute.visible,
		"knoten": f.get("knoten"), "zeile": f.zeilen[f.i].fr if not f.is_empty() and f.zeilen.size() else "", "offen": not f.is_empty(),
		"unterkante": ui._dialog.get_global_rect().end.y if ui._dialog.visible else 0.0, "oberkante": ui._dialog.global_position.y if ui._dialog.visible else 0.0,
		"code": kern.code(e), "ton": _tonstueck, "spielt": _ton.playing, "stimme": klang.spricht(), "mund": klang.mund(), "wort": ui._wort_text.text if ui._wort.visible else "", "grafik": g, "fps": Engine.get_frames_per_second(), "demo": demo, "auftakt": auftakt._t if auftakt else -1.0, "vorspann": vorspann.zustand() if vorspann else null, "xp": xp._w, "xp_summe": xp.summe(), "bonus": bonus.zustand() if bonus else null}), true)


func _knopforte() -> Dictionary:
	var orte := {}
	for n: String in ui.knoepfe:
		var k = ui.knoepfe[n]
		if is_instance_valid(k) and k.is_visible_in_tree() and not k.disabled:
			var m: Vector2 = k.get_global_transform_with_canvas() * (k.size / 2)
			orte[n] = [m.x, m.y]
	return orte
