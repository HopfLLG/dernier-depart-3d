extends Node3D
## Technikprobe (M1): Testraum, Figur, Ton, Spielstand, Kapitelpaket, Klassencode, Messung.

const Wege := preload("res://skripte/wege.gd")
const Spieler := preload("res://skripte/spieler.gd")
const Figur := preload("res://skripte/figur.gd")
const Pakete := preload("res://skripte/pakete.gd")
const Messung := preload("res://skripte/messung.gd")
const Oberflaeche := preload("res://skripte/oberflaeche.gd")
const Speicher := preload("res://skripte/speicher.gd")

## Belastungsstufen: Figuren, zusaetzliche Zeichenaufrufe, Dreiecke je Lastkugel, Texturspeicher (MB)
const STUFEN := [
	{"figuren": 1, "kugeln": 0, "ringe": 0, "mb": 0},
	{"figuren": 3, "kugeln": 15, "ringe": 12, "mb": 0},
	{"figuren": 5, "kugeln": 40, "ringe": 16, "mb": 80},
	{"figuren": 8, "kugeln": 75, "ringe": 16, "mb": 150},  # Zielwerte aus dem Plan
	{"figuren": 12, "kugeln": 120, "ringe": 20, "mb": 200},
	{"figuren": 16, "kugeln": 180, "ringe": 24, "mb": 300},
]
const SCHAERFEN := [0.5, 0.6, 0.75, 0.9, 1.0]
const RUNDEN := [
	[Vector2(3.2, 2.2), Vector2(9.3, 2.0), Vector2(9.6, 5.2), Vector2(3.4, 5.0)],
	[Vector2(8.6, 4.4), Vector2(6.2, 2.4)], [Vector2(10.7, 1.4), Vector2(10.6, 5.8)],
	[Vector2(6.4, 5.6), Vector2(8.6, 5.9)], [Vector2(5.8, 1.6), Vector2(3.0, 1.7)],
	[Vector2(2.8, 4.6), Vector2(5.4, 4.8)], [Vector2(8.9, 1.3), Vector2(6.0, 3.2)],
	[Vector2(9.8, 3.0), Vector2(7.4, 5.1)],
]
const TOUR := [Vector2(10.4, 3.5), Vector2(9.6, 5.8), Vector2(6, 5.2), Vector2(2.6, 4.6), Vector2(2.8, 2.2), Vector2(6, 2.2)]
const SAETZE := ["Guten Tag! Ich bin nur eine Platzhalterfigur.", "Tippe auf die Tür am Ende des Raums. Dahinter liegt ein Paket, das erst dann geladen wird."]

var wege := Wege.new()
var spieler: Camera3D
var pakete: Node
var messung: Node
var ui: CanvasLayer
var figuren: Array[Node3D] = []
var stufe := 1
var schaerfe := 2
var von_hand := false
var ton_an := true
var tuer: Node3D
var tuer_winkel := 0.0
var laedt := false
var kapitel_da := false
var merker := {}
var _kugeln: Array[MeshInstance3D] = []
var _ballast: Array[Texture2D] = []
var _kreis: MeshInstance3D
var _toene := {}
var _dann: Callable
var _satz := -1
var _saetze: Array = []
var _uhr := 0.0
var _langsam := 0.0
var _tour := -1
var _probe := false
var _gewaermt := 0.0


func _ready() -> void:
	randomize()
	_umgebung()
	_raum(load("res://modelle/testraum.glb"), load("res://modelle/testraum_licht.png"), load("res://modelle/testraum_boden.png"), Vector3(6, 2, 3.5), Vector3(12.2, 4.2, 7.2))
	spieler = Spieler.new()
	spieler.wege = wege
	spieler.fov = 62
	spieler.near = 0.08
	spieler.far = 40
	add_child(spieler)
	spieler.getippt.connect(_getippt)
	spieler.schritt.connect(func() -> void: _spiele("schritt%d" % randi_range(1, 2), -9))
	spieler.angekommen.connect(_angekommen)
	_kreis_bauen()
	_toene_laden()
	pakete = Pakete.new()
	add_child(pakete)
	pakete.fortschritt.connect(func(a: float) -> void: ui.hinweis("Kapitel wird geladen: %d %%" % int(a * 100)))
	messung = Messung.new()
	add_child(messung)
	messung.beendet.connect(_lauf_fertig)
	ui = Oberflaeche.new()
	add_child(ui)
	ui.gestartet.connect(_starten)
	ui.neu_gewaehlt.connect(func() -> void:
		merker = {}
		spieler.ort = Vector2(2.6, 3.9)
		spieler.drehung = -PI / 2
		_starten())
	ui.code_eingegeben.connect(_code)
	ui.ohne_code.connect(_spielen)
	ui.stufe_gewaehlt.connect(func(r: int) -> void: _stufe(clampi(stufe + r, 1, STUFEN.size())))
	ui.aufloesung_gewaehlt.connect(func() -> void:
		von_hand = true
		_schaerfe((schaerfe + 1) % SCHAERFEN.size()))
	ui.ton_gewaehlt.connect(func() -> void: _ton(not ton_an))
	ui.sanft_gewaehlt.connect(func() -> void:
		spieler.sanft = not spieler.sanft
		ui.knoepfe.sanft.text = "Ruhig: an" if spieler.sanft else "Ruhig: aus")
	ui.lauf_gewaehlt.connect(_lauf)
	ui.karte_zu.connect(_naechster_satz)
	_stufe(1)
	_schaerfe(schaerfe)

	merker = Speicher.lesen("spielstand")
	if merker.has("x"):
		var p := Vector2(merker.x, merker.z)
		if Wege.RAEUME[0].has_point(p):
			spieler.ort = p
			spieler.drehung = merker.drehung
		schaerfe = clampi(int(merker.get("schaerfe", schaerfe)), 0, SCHAERFEN.size() - 1)
		_schaerfe(schaerfe)
	var alt := Speicher.lesen("messung")
	var abbruch := ""
	if alt.get("laeuft", false):
		abbruch = "Der letzte Lauf endete ohne Abschluss nach etwa %d:%02d Minuten (Laststufe %d)." % [int(alt.sekunden) / 60, int(alt.sekunden) % 60, int(alt.get("stufe", 0))]
		alt.laeuft = false
		Speicher.schreiben("messung", alt)
	if OS.has_feature("web"):
		var suche := str(JavaScriptBridge.eval("location.search", true))
		_probe = suche.contains("probe")
		if suche.contains("lauf="):
			messung.dauer = maxf(5, suche.get_slice("lauf=", 1).to_float())
	await pakete.vorbereiten()
	ui.titel(merker.has("x"), abbruch)


func _umgebung() -> void:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.09, 0.065, 0.05)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 0.80, 0.62)
	e.ambient_light_energy = 0.55
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var w := WorldEnvironment.new()
	w.environment = e
	add_child(w)
	# Einziges Echtzeitlicht, nur fuer Figuren
	var l := DirectionalLight3D.new()
	l.light_color = Color(1, 0.82, 0.62)
	l.light_energy = 1.0
	l.light_cull_mask = Figur.EBENE
	l.shadow_enabled = false
	l.rotation_degrees = Vector3(-52, -58, 0)
	add_child(l)


func _raum(szene: PackedScene, licht: Texture2D, boden: Texture2D, mitte: Vector3, groesse: Vector3) -> Node3D:
	var r: Node3D = szene.instantiate()
	add_child(r)
	var fest := StandardMaterial3D.new()
	fest.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fest.albedo_texture = licht
	fest.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Boden: gebackenes Licht als Leuchten, darueber die Spiegelung aus der Probe
	var glanz := StandardMaterial3D.new()
	glanz.albedo_color = Color.BLACK
	glanz.emission_enabled = true
	glanz.emission = Color.BLACK
	glanz.emission_texture = boden
	glanz.roughness = 0.08
	glanz.metallic_specular = 0.8
	glanz.cull_mode = BaseMaterial3D.CULL_DISABLED
	for n: MeshInstance3D in r.find_children("*", "MeshInstance3D", true, false):
		n.material_override = glanz if n.name == "boden" else fest
		if n.name == "tuer":
			tuer = Node3D.new()
			tuer.position = Vector3(12.035, 0, 2.75)
			add_child(tuer)
			n.reparent(tuer)
	var p := ReflectionProbe.new()
	# Die Probe blendet zu ihrem Rand hin aus. Deshalb reicht sie weit unter den Boden.
	p.position = mitte - Vector3(0, 1.5, 0)
	p.origin_offset = Vector3(0, 1.2, 0)
	p.size = groesse + Vector3(0, 3, 0)
	p.blend_distance = 0.1
	p.box_projection = true
	p.interior = true
	p.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	p.update_mode = ReflectionProbe.UPDATE_ONCE
	p.intensity = 1.8
	p.cull_mask = 1
	add_child(p)
	return r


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


func _toene_laden() -> void:
	for n in ["schritt1", "schritt2", "tuer", "raum"]:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://ton/%s.wav" % n)
		add_child(p)
		_toene[n] = p
	_toene.raum.volume_db = -20
	_toene.raum.finished.connect(func() -> void: _spiele("raum", -20))


func _spiele(name_: String, db := -6.0) -> void:
	if _toene.has(name_):
		_toene[name_].volume_db = db
		_toene[name_].play()


func _ton(an: bool) -> void:
	ton_an = an
	AudioServer.set_bus_mute(0, not an)
	ui.knoepfe.ton.text = "Ton: an" if an else "Ton: aus"


# --- Ablauf ---

func _starten() -> void:
	_spiele("raum", -20)
	if pakete.paket_da("testpaket"):
		_paket_nutzen()
		_spielen()
	else:
		ui.code_abfrage(pakete.server_da())


func _code(code: String) -> void:
	ui.code_meldung("Code wird geprüft …", true)
	var f: String = await pakete.mit_code("testpaket", code)
	if f != "":
		ui.code_meldung(f, false)
		return
	_paket_nutzen()
	_spielen()


func _paket_nutzen() -> void:
	var d: Dictionary = pakete.lesen("testpaket")
	if d.has("texte.json"):
		var w = JSON.parse_string(d["texte.json"].get_string_from_utf8())
		if w is Dictionary and w.get("saetze") is Array:
			_saetze = w.saetze
	if d.has("ton.mp3"):
		var p := AudioStreamPlayer.new()
		p.stream = AudioStreamMP3.load_from_buffer(d["ton.mp3"])
		add_child(p)
		_toene["paket"] = p


func _spielen() -> void:
	ui.spielen()
	spieler.gesperrt = false
	if merker.get("tuer", false):
		_tuer_oeffnen()


func _getippt(punkt: Vector2) -> void:
	if messung.laeuft or _satz >= 0:
		return
	var von := spieler.project_ray_origin(punkt)
	var r := spieler.project_ray_normal(punkt)
	var weit := 1e9
	if r.y < -0.01:
		weit = -von.y / r.y
	# Figur
	var f := figuren[0]
	var naehe := Geometry3D.get_closest_points_between_segments(von, von + r * 20, f.position + Vector3(0, 0.25, 0), f.position + Vector3(0, 1.6, 0))
	if naehe[0].distance_to(naehe[1]) < 0.45 and von.distance_to(naehe[0]) < weit:
		f.spricht = true
		var richtung: Vector2 = (spieler.ort - f.ort()).normalized()
		_gehen(f.ort() + richtung * 1.5, _reden)
		return
	# Tuer
	if not wege.tuer_offen and r.x > 0.01:
		var t := (12.0 - von.x) / r.x
		var p := von + r * t
		if t < weit + 0.1 and p.y < 2.4 and p.z > 2.6 and p.z < 4.4:
			_gehen(Vector2(10.6, 3.5), _tuer_oeffnen)
			return
	if weit < 1e8:
		_gehen(Vector2(von.x + r.x * weit, von.z + r.z * weit), Callable())


func _gehen(nach: Vector2, dann: Callable) -> void:
	_dann = dann
	if spieler.ort.distance_to(nach) < 0.35 or not spieler.gehe(nach):
		if dann.is_valid():
			_angekommen()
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
	_sichern()


func _reden() -> void:
	spieler.schaue(figuren[0].ort())
	_satz = 0
	ui.dialog(_texte()[0])
	_spiele("paket", -4)


func _texte() -> Array:
	return _saetze if not _saetze.is_empty() else SAETZE


func _naechster_satz() -> void:
	_satz += 1
	if _satz < _texte().size():
		ui.dialog(_texte()[_satz])
	else:
		_satz = -1
		ui.dialog("")
		figuren[0].spricht = false


func _tuer_oeffnen() -> void:
	if laedt or wege.tuer_offen:
		return
	spieler.schaue(Vector2(12, 3.5))
	if not kapitel_da:
		laedt = true
		ui.hinweis("Kapitel wird geladen …", 60)
		var f: String = await pakete.kapitel("kapitel2")
		laedt = false
		if f != "":
			ui.hinweis(f, 7)
			return
		_raum(load("res://kapitel2/kapitelraum.glb"), load("res://kapitel2/kapitelraum_licht.png"), load("res://kapitel2/kapitelraum_boden.png"), Vector3(15.12, 2, 3.5), Vector3(6.1, 4.4, 6.1))
		kapitel_da = true
	ui.hinweis("Kapitelpaket geladen. Die Tür ist offen.")
	_spiele("tuer", -6)
	wege.tuer_offen = true
	wege.auffrischen()
	tuer_winkel = deg_to_rad(100)
	merker.tuer = true
	_sichern()


func _sichern() -> void:
	merker.merge({"x": spieler.ort.x, "z": spieler.ort.y, "drehung": spieler.drehung, "schaerfe": schaerfe}, true)
	Speicher.schreiben("spielstand", merker)


# --- Belastung und Messung ---

func _stufe(n: int) -> void:
	stufe = n
	var s: Dictionary = STUFEN[n - 1]
	while figuren.size() > s.figuren:
		figuren.pop_back().queue_free()
	while figuren.size() < s.figuren:
		var i := figuren.size()
		var f := Figur.new()
		var runde := PackedVector2Array()
		for p: Vector2 in RUNDEN[i % RUNDEN.size()]:
			runde.append(p + Vector2(0.45, 0.35) * (i / RUNDEN.size()))
		f.runde = runde
		f.position = Vector3(runde[0].x, 0, runde[0].y)
		f.tempo = randf_range(0.8, 1.1)
		add_child(f)
		figuren.append(f)
	_ballast_setzen(s.mb)
	for k in _kugeln:
		k.queue_free()
	_kugeln.clear()
	# Kleine Kugeln am unteren Bildrand: gleiche Last in jeder Blickrichtung
	for i: int in s.kugeln:
		var k := MeshInstance3D.new()
		var m := SphereMesh.new()
		m.radius = 0.011
		m.height = 0.022
		m.radial_segments = s.ringe * 2
		m.rings = s.ringe
		k.mesh = m
		var stoff := StandardMaterial3D.new()
		stoff.albedo_color = Color.from_hsv(fmod(i * 0.13, 1), 0.45, 0.9)
		if not _ballast.is_empty():
			stoff.albedo_texture = _ballast[i % _ballast.size()]
		k.material_override = stoff
		k.layers = Figur.EBENE
		k.position = Vector3((i % 30 - 14.5) * 0.026, -0.50 + 0.026 * (i / 30), -1.0)
		spieler.add_child(k)
		_kugeln.append(k)
	if ui.knoepfe.has("stufe"):
		ui.knoepfe.stufe.text = "Last %d/%d" % [n, STUFEN.size()]
		ui.knoepfe.weniger.disabled = n == 1
		ui.knoepfe.mehr.disabled = n == STUFEN.size()


## fuellt den Texturspeicher auf den Zielwert auf
func _ballast_setzen(ziel_mb: int) -> void:
	var stueck := 2048 * 2048 * 4 / 1048576.0
	var anzahl := maxi(0, int((ziel_mb - 71) / stueck))
	while _ballast.size() > anzahl:
		_ballast.pop_back()
	while _ballast.size() < anzahl:
		var b := Image.create_empty(2048, 2048, false, Image.FORMAT_RGBA8)
		b.fill(Color.from_hsv(randf(), 0.2, 0.9))
		_ballast.append(ImageTexture.create_from_image(b))


func _schaerfe(n: int) -> void:
	schaerfe = n
	get_viewport().scaling_3d_scale = SCHAERFEN[n]
	ui.knoepfe.aufloesung.text = "Schärfe: %d %%" % roundi(SCHAERFEN[n] * 100)


func _flaeche() -> String:
	var g := DisplayServer.window_get_size()
	return "%d × %d" % [g.x, g.y]


func _lauf() -> void:
	if messung.laeuft:
		messung.stopp(false)
		return
	if _satz >= 0 or laedt:
		return
	_dann = Callable()
	ui.knoepfe.lauf.text = "Lauf abbrechen"
	for n in ["weniger", "stufe", "mehr", "aufloesung"]:
		ui.knoepfe[n].disabled = true
	von_hand = true  # waehrend der Messung bleibt die Schaerfe gleich
	messung.zusatz = {"stufe": stufe, "schaerfe": roundi(SCHAERFEN[schaerfe] * 100), "flaeche": _flaeche()}
	messung.start()
	_tour = 0
	spieler.gehe(TOUR[0])


func _lauf_fertig(b: Dictionary) -> void:
	_tour = -1
	spieler.pfad = PackedVector2Array()
	ui.knoepfe.lauf.text = "15-Minuten-Lauf"
	ui.knoepfe.aufloesung.disabled = false
	ui.knoepfe.stufe.disabled = false
	ui.knoepfe.weniger.disabled = stufe == 1
	ui.knoepfe.mehr.disabled = stufe == STUFEN.size()
	ui.bericht(b, b.vollstaendig and b.fps >= 30 and b.fps_tief >= 30)


func _process(dt: float) -> void:
	if tuer and tuer.rotation.y != tuer_winkel:
		tuer.rotation.y = move_toward(tuer.rotation.y, tuer_winkel, dt * 1.6)
	if _kreis.visible:
		var p := 1.0 + 0.08 * sin(Time.get_ticks_msec() * 0.006)
		_kreis.scale = Vector3(p, 0.15, p)
	if messung.laeuft and spieler.pfad.is_empty():
		_tour = (_tour + 1) % TOUR.size()
		spieler.gehe(TOUR[_tour])
	# Ruckelt es, rechnet das Spiel mit weniger Pixeln (nicht waehrend der Messung)
	_gewaermt += dt
	if not von_hand and _gewaermt > 4 and not spieler.gesperrt and dt < 1:
		_langsam = _langsam + dt if dt > 0.036 else maxf(0, _langsam - dt * 0.5)
		if _langsam > 1.5 and schaerfe > 0:
			_langsam = 0
			_schaerfe(schaerfe - 1)
	_uhr += dt
	if _uhr > 0.5:
		_uhr = 0
		var g := Messung.grafik()
		var t := "%d Bilder/s  (tief %d)\n%s Dreiecke\n%d Zeichenaufrufe\n%d MB Texturen" % [roundi(messung.fps), roundi(messung.fps_tief), _punkte(g.dreiecke), g.aufrufe, g.textur_mb]
		if messung.laeuft:
			t += "\nLauf %d:%02d von %d:%02d" % [int(messung.zeit) / 60, int(messung.zeit) % 60, int(messung.dauer) / 60, int(messung.dauer) % 60]
		ui.werte.text = t
		if _probe:
			_melden(g)


static func _punkte(n: int) -> String:
	return "%d.%03d" % [n / 1000, n % 1000] if n >= 1000 else str(n)


## Nur mit ?probe in der Adresse: Zustand fuer die Browsertests
func _melden(g: Dictionary) -> void:
	var orte := {}
	for n: String in ui.knoepfe:
		var b = ui.knoepfe[n]
		if is_instance_valid(b) and b.is_visible_in_tree():
			var m: Vector2 = b.get_global_transform_with_canvas() * (b.size / 2)
			orte[n] = [m.x, m.y]
	var fig := figuren[0].position + Vector3(0, 1.2, 0)
	var sicht := get_viewport().get_visible_rect().size
	var tp := Vector3(12, 1.2, 3.5)
	JavaScriptBridge.eval("window.__probe=" + JSON.stringify({
		"knoepfe": orte, "breite": sicht.x, "hoehe": sicht.y, "x": spieler.ort.x, "z": spieler.ort.y,
		"drehung": spieler.drehung, "neigung": spieler.neigung, "geht": not spieler.pfad.is_empty(),
		"figur": null if spieler.is_position_behind(fig) else [spieler.unproject_position(fig).x, spieler.unproject_position(fig).y],
		"tuer": null if spieler.is_position_behind(tp) else [spieler.unproject_position(tp).x, spieler.unproject_position(tp).y],
		"figur_ort": [figuren[0].position.x, figuren[0].position.z], "offen": wege.tuer_offen, "dialog": ui._dialog_text.text if ui._dialog.visible else "",
		"meldung": ui._meldung.text if is_instance_valid(ui._meldung) else "",
		"lauf": messung.laeuft, "grafik": g, "fps": messung.fps, "stufe": stufe, "bestaendig": OS.is_userfs_persistent(),
		"paketton": _toene.has("paket") and _toene.paket.playing}), true)
