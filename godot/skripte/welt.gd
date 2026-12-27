extends Node3D
## Raeume nach dem Grundriss aus dem Paket: Waende, Tueren, Stellen, Figuren.
## Gibt es zu einem Raum ein Modell, bleiben die grauen Kloetze unsichtbar und fangen nur noch Fingertipps ab.

const Figur := preload("res://skripte/figur.gd")
const Raummodelle := preload("res://skripte/raummodelle.gd")
const Kistenszene := preload("res://skripte/kistenszene.gd")
const Geraete := preload("res://skripte/geraete.gd")
const TUERHOEHE := 2.25

var figuren := {}  ## Stelle -> Figur
var _d: Dictionary
var _stellen := {}
var _tueren := {}
var _raute: MeshInstance3D
var _ziel := ""
var _stoffe := {}
var _modelle := Raummodelle.new()
var stimmung := preload("res://skripte/stimmung.gd").new()
var _waende := []   ## Bilder aus dem Paket: [Ort, Netz, Textur]
var kiste: Node3D
var _schoen := {}  ## Raeume mit Modell
var geraete := {}  ## Automaten fuer die Bonusspiele


func bauen(drehbuch: Dictionary, bilder := {}) -> void:
	_d = drehbuch
	_licht()
	add_child(_modelle)
	for r: Dictionary in _d.raeume:
		if Raummodelle.gibt_es(r.lieu):
			_schoen[r.lieu] = true
			_modelle.dazu(r)
	_modelle.tueren_haengen(_d)
	stimmung.bauen(_modelle.raeume)
	for w: Dictionary in _d.get("wandbilder", []):
		_wandbild(w, bilder)
	for i: int in _d.raeume.size():
		_raum(_d.raeume[i], i)
	for o: Dictionary in _d.hindernisse:
		var h := 0.85
		_klotz(Vector3((o.x0 + o.x1) / 2.0, h / 2, (o.z0 + o.z1) / 2.0), Vector3(o.x1 - o.x0, h, o.z1 - o.z0), Color(0.52, 0.51, 0.50), not _schoen.has(raum_bei(Vector2((o.x0 + o.x1) / 2.0, (o.z0 + o.z1) / 2.0)).lieu))
	for n: String in _d.tueren:
		_tuer(n, _d.tueren[n])
	for n: String in _d.punkte:
		_stelle(n, _d.punkte[n])
	var plaetze := Geraete.plaetze(_d.raeume)
	for n: String in plaetze:
		var p: Dictionary = plaetze[n]
		var k := _klotz(Vector3(p.x, 0.9, p.z), Vector3(p.b, 1.8, p.t), Color.WHITE, false)
		k.set_meta("bonus", n)
		var g := Geraete.bauen(n)
		g.position.y = -0.9
		g.rotation_degrees.y = p.dreh
		k.add_child(g)
		var l := _schild(p.name, Vector3(0, 1.08, 0), 26)
		l.visibility_range_begin = 0.9
		l.visibility_range_end = 6.0
		k.add_child(l)
		geraete[n] = k
	_raute = MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = 0.13
	m.height = 0.36
	m.radial_segments = 4
	m.rings = 1
	_raute.mesh = m
	var s := StandardMaterial3D.new()
	s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s.albedo_color = Color(0.98, 0.76, 0.36)
	_raute.material_override = s
	_raute.visible = false
	add_child(_raute)


func _licht() -> void:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.80, 0.84, 0.90)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 0.96, 0.90)
	e.ambient_light_energy = 0.62
	var w := WorldEnvironment.new()
	w.environment = e
	add_child(w)
	var l := DirectionalLight3D.new()
	l.light_color = Color(1, 0.95, 0.86)
	l.light_energy = 0.55
	l.rotation_degrees = Vector3(-55, -35, 0)
	l.light_cull_mask = 3
	add_child(l)


func _stoff(farbe: Color) -> StandardMaterial3D:
	if not _stoffe.has(farbe):
		var m := StandardMaterial3D.new()
		m.albedo_color = farbe
		m.roughness = 1.0
		m.metallic_specular = 0.1
		_stoffe[farbe] = m
	return _stoffe[farbe]


func _klotz(mitte: Vector3, groesse: Vector3, farbe: Color, sichtbar := true) -> StaticBody3D:
	var k := StaticBody3D.new()
	k.position = mitte
	if sichtbar:
		var n := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = groesse
		n.mesh = b
		n.material_override = _stoff(farbe)
		n.name = "netz"
		k.add_child(n)
	var c := CollisionShape3D.new()
	var f := BoxShape3D.new()
	f.size = groesse
	c.shape = f
	c.name = "form"
	k.add_child(c)
	add_child(k)
	return k


func _raum(r: Dictionary, nr: int) -> void:
	var h: float = r.hauteur
	var an := not _schoen.has(r.lieu)
	var grau := 0.70 - 0.035 * (nr % 4)
	var wand := Color(grau, grau * 0.985, grau * 0.955)
	var mitte := Vector3((r.x0 + r.x1) / 2.0, 0, (r.z0 + r.z1) / 2.0)
	var mass := Vector3(r.x1 - r.x0, 0.1, r.z1 - r.z0)
	_klotz(mitte - Vector3(0, 0.05, 0), mass, Color(0.44, 0.42, 0.40), an).set_meta("boden", true)
	_klotz(mitte + Vector3(0, h + 0.05, 0), mass, Color(0.82, 0.81, 0.79), an)
	for seite in ["n", "s", "w", "o"]:
		var laengs: bool = seite in ["n", "s"]
		var fest: float = {"n": r.z0, "s": r.z1, "w": r.x0, "o": r.x1}[seite]
		var von: float = r.x0 if laengs else r.z0
		var bis: float = r.x1 if laengs else r.z1
		var innen := 0.05 if seite in ["n", "w"] else -0.05
		var luecken := []
		for t: Dictionary in _d.tueren.values():
			var auf: float = t.z if laengs else t.x
			var bei: float = t.x if laengs else t.z
			if (t.mur == "x") == laengs and absf(auf - fest) < 0.01 and bei > von and bei < bis:
				luecken.append([bei - t.largeur / 2.0, bei + t.largeur / 2.0])
		luecken.sort()
		var hier := von
		for l: Array in luecken + [[bis, bis]]:
			if l[0] > hier:
				_wand(laengs, fest + innen, hier, l[0], 0, h, wand, an)
			if l[1] > l[0]:
				_wand(laengs, fest + innen, l[0], l[1], TUERHOEHE, h, wand, an)
			hier = l[1]


func _wand(laengs: bool, fest: float, a: float, b: float, y0: float, y1: float, farbe: Color, an: bool) -> void:
	var m := (a + b) / 2
	_klotz(Vector3(m, (y0 + y1) / 2, fest) if laengs else Vector3(fest, (y0 + y1) / 2, m),
		Vector3(b - a, y1 - y0, 0.1) if laengs else Vector3(0.1, y1 - y0, b - a), farbe, an)


func _schild(text: String, wo: Vector3, groesse := 40) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = groesse
	l.pixel_size = 0.004
	l.outline_size = 10
	l.outline_modulate = Color(0.99, 0.97, 0.94)
	l.modulate = Color(0.24, 0.20, 0.28)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = wo
	l.add_to_group("schilder")
	l.visibility_range_begin = 2.1  # aus der Naehe steht der Name im Dialog
	l.visibility_range_end = 11
	return l


func _tuer(n: String, t: Dictionary) -> void:
	var laengs: bool = t.mur == "x"
	var b: float = t.largeur
	var k := _klotz(Vector3(t.x, TUERHOEHE / 2, t.z), Vector3(b, TUERHOEHE, 0.12) if laengs else Vector3(0.12, TUERHOEHE, b), Color(0.45, 0.36, 0.28), not _modelle.tueren.has(n))
	k.set_meta("tuer", n)
	_tueren[n] = k
	# Schild auf beiden Seiten der Wand
	for seite in [1, -1]:
		var schild := _schild(t.panneau, Vector3(t.x, TUERHOEHE + 0.25, t.z) + (Vector3(0, 0, 0.13) if laengs else Vector3(0.13, 0, 0)) * seite, 52)
		schild.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		schild.double_sided = false
		schild.modulate = Color(1.0, 0.97, 0.9)  # hell auf dem blauen Blech
		schild.outline_modulate = Color(0.13, 0.2, 0.33)
		schild.outline_size = 4
		schild.rotation.y = (0.0 if laengs else PI / 2) + (0.0 if seite == 1 else PI)
		schild.visibility_range_begin = 0
		schild.visibility_range_end = 20
		add_child(schild)


func _stelle(n: String, p: Dictionary) -> void:
	var o: Dictionary = p.ort
	var wer: Variant = _d.punkt_person.get(n)
	var k: StaticBody3D
	if wer != null:
		k = _klotz(Vector3(o.x, 0.9, o.z), Vector3(0.75, 1.8, 0.75), Color.WHITE, false)
		var f := Figur.new()
		f.person = wer
		f.position = Vector3(0, -0.9, 0)
		var a := deg_to_rad(o.get("dir", 0))
		f.ruhe = atan2(cos(a), sin(a))
		k.add_child(f)
		figuren[n] = f
		k.add_child(_schild(str(p.nom.fr).get_slice(",", 0), Vector3(0, 1.08, 0)))
	else:
		# Was am Boden steht, reicht bis zum Boden; Kleines und Wandschilder bekommen eine gut treffbare Groesse
		var g := Vector3(0.5, 0.42, 0.5)
		var an := not _schoen.has(p.lieu)
		if o.r:
			var breit := clampf(o.r * 1.5, 0.45, 1.9)
			g = Vector3(breit, o.y * 1.5, breit)
			k = _klotz(Vector3(o.x, g.y / 2, o.z), g, Color(0.60, 0.53, 0.42), an)
		else:
			k = _klotz(Vector3(o.x, o.y, o.z), g, Color(0.60, 0.53, 0.42), an)
		# An der Wand ragt das Schild in den Raum, sonst verschwindet es halb im Putz
		var r := raum_bei(Vector2(o.x, o.z))
		var frei := Vector3(clampf(o.x, r.x0 + 1.1, r.x1 - 1.1) - o.x, 0, clampf(o.z, r.z0 + 1.1, r.z1 - 1.1) - o.z)
		var l := _schild(p.nom.fr, Vector3(0, g.y / 2 + 0.2, 0) + frei, 26)
		l.visibility_range_begin = 0.9
		l.visibility_range_end = 4.2  # nur in der Naehe, sonst steht der ganze Raum voller Woerter
		k.add_child(l)
	k.set_meta("stelle", n)
	_stellen[n] = k


## Bild aus dem Paket, zum Beispiel auf einer Kiste. dir: Blickrichtung in Grad, 0 = Osten, 90 = Sueden
func _wandbild(w: Dictionary, bilder: Dictionary) -> void:
	var f: Dictionary = _d.fotos[w.foto]
	if not bilder.has(f.src):
		return
	var n := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(f.l, f.h) * minf(w.b / f.l, w.h / f.h)
	n.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = bilder[f.src]
	m.albedo_color = Color(0.88, 0.86, 0.82)
	n.material_override = m
	n.position = Vector3(w.x, w.y, w.z)
	n.rotation.y = PI / 2 - deg_to_rad(w.dir)
	add_child(n)
	_waende.append([Vector2(w.x, w.z), n, bilder[f.src]])


## Die Kiste, auf die der Blickpunkt eines Dialogs zeigt, kann aufgehen
func kiste_bauen(nah: Vector2) -> void:
	if _waende.is_empty() or kiste:
		return
	var w: Array = _waende[0]
	for x: Array in _waende:
		if x[0].distance_to(nah) < w[0].distance_to(nah):
			w = x
	kiste = Kistenszene.new()
	add_child(kiste)
	kiste.global_transform = w[1].global_transform
	kiste.translate_object_local(Vector3(-0.17, 0, 0) if w[1].global_basis.z.x < 0 else Vector3(0.17, 0, 0))
	kiste.bauen(w[1], w[2])


func auffrischen(sichtbar: Array, offen: Array) -> void:
	for n: String in _stellen:
		_schalten(_stellen[n], n in sichtbar)
	for n: String in _tueren:
		_schalten(_tueren[n], n not in offen)
		_modelle.tuer(n, n in offen)


## Nur zeichnen, was von hier aus zu sehen sein kann: der eigene Raum, der Flur, Raeume hinter offenen Tueren
func sicht(von: Vector2, offen: Array) -> void:
	var hier: String = raum_bei(von).lieu
	var flur: String = _d.raeume[0].lieu
	var da := {hier: true}
	var tuer_hier = _d.tueren.get(hier)
	if hier == flur or tuer_hier == null or hier in offen:
		da[flur] = true
		for n: String in offen:
			var t: Dictionary = _d.tueren[n]
			var weit := 20.0 if hier == flur else 7.0
			if t.largeur > 2.5 and (hier == flur or von.distance_to(Vector2(tuer_hier.x, tuer_hier.z)) < 2.5):
				weit = 99.0  # das grosse Tor am Ende sieht man durch den ganzen Flur
			if (hier == flur and von.distance_to(Vector2(t.x, t.z)) < weit) or (tuer_hier != null and Vector2(tuer_hier.x, tuer_hier.z).distance_to(Vector2(t.x, t.z)) < weit):
				da[_raum_zur_tuer(n)] = true
	for r: String in _modelle.raeume:
		_modelle.raeume[r].visible = da.has(r)
	for n: String in figuren:
		var o: Vector2 = figuren[n].welt_ort()
		figuren[n].visible = da.has(raum_bei(o).lieu) and von.distance_to(o) < 30.0
	for n: String in geraete:
		geraete[n].visible = da.has(Geraete.PLATZ[n].lieu)
	for w: Array in _waende:
		w[1].visible = da.has(raum_bei(w[0]).lieu)


func _raum_zur_tuer(n: String) -> String:
	for r: Dictionary in _d.raeume:
		if r.lieu == n:
			return n
	return _d.raeume[0].lieu


func _schalten(k: StaticBody3D, an: bool) -> void:
	k.visible = an
	(k.get_node("form") as CollisionShape3D).disabled = not an


func ziel(n: String) -> void:
	_ziel = n
	_raute.visible = n != ""
	if n != "":
		var o: Dictionary = _d.punkte[n].ort
		var hoch: float = 2.25 if _d.punkt_person.has(n) else (o.y * 1.5 if o.r else o.y + 0.21) + 0.6
		_raute.position = Vector3(o.x, hoch, o.z)


## Wer dran ist. dauer: so lange redet die Person, wenn es keine Aufnahme gibt
func spricht(wer: String, dauer := 0.0) -> void:
	_raute.visible = _ziel != "" and wer == ""
	get_tree().call_group("schilder", "set_visible", wer == "")
	for n: String in figuren:
		figuren[n].spricht = figuren[n].person == wer and _stellen[n].visible
		figuren[n].rede = dauer
		figuren[n].mund = -1.0


## Wo die Person steht, die gerade spricht. INF: niemand in der Naehe
func sprecher(von: Vector2) -> Vector2:
	for n: String in figuren:
		if figuren[n].spricht and figuren[n].welt_ort().distance_to(von) < 5.0:
			return figuren[n].welt_ort()
	return Vector2.INF


func mund(offen: float) -> void:
	for n: String in figuren:
		if figuren[n].spricht:
			figuren[n].mund = offen


func raum_bei(p: Vector2) -> Dictionary:
	for r: Dictionary in _d.raeume:
		if p.x >= r.x0 and p.x <= r.x1 and p.y >= r.z0 and p.y <= r.z1:
			return r
	return _d.raeume[0]


func _process(_dt: float) -> void:
	if _raute.visible:
		_raute.rotation.y += _dt * 1.6
		_raute.position.y += sin(Time.get_ticks_msec() * 0.004) * _dt * 0.12
