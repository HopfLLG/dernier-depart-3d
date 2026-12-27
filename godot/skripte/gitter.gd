extends RefCounted
## Wegsuche ueber den Grundriss aus dem Paket. Raster 25 cm wie im bisherigen Spiel.

const Raummodelle := preload("res://skripte/raummodelle.gd")
const ZELLE := 0.25
const RADIUS := 0.3

var raster := AStarGrid2D.new()
var _ecke: Vector2
var _d: Dictionary
var _moebel := []


func _init(drehbuch: Dictionary) -> void:
	_d = drehbuch
	for r: Dictionary in _d.raeume:
		_moebel.append_array(Raummodelle.sperren(r.lieu))
	var geraete := preload("res://skripte/geraete.gd").plaetze(_d.raeume)
	for n: String in geraete:
		var g: Dictionary = geraete[n]
		_moebel.append({"x0": g.x - g.b / 2, "x1": g.x + g.b / 2, "z0": g.z - g.t / 2, "z1": g.z + g.t / 2})
	var feld := Rect2(_d.raeume[0].x0, _d.raeume[0].z0, 0, 0)
	for r: Dictionary in _d.raeume:
		feld = feld.merge(_rechteck(r))
	feld = feld.grow(1)
	_ecke = feld.position.floor()
	raster.region = Rect2i(Vector2i.ZERO, Vector2i((feld.end - _ecke) / ZELLE) + Vector2i.ONE)
	raster.cell_size = Vector2(ZELLE, ZELLE)
	raster.offset = _ecke + Vector2(ZELLE, ZELLE) / 2
	raster.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	raster.update()


static func _rechteck(r: Dictionary) -> Rect2:
	return Rect2(r.x0, r.z0, r.x1 - r.x0, r.z1 - r.z0)


func _fuellen(r: Rect2, zu: bool) -> void:
	# alle Zellen, deren Mitte im Rechteck liegt
	var a := Vector2i(((r.position - _ecke) / ZELLE - Vector2(0.5, 0.5)).ceil())
	var b := Vector2i(((r.end - _ecke) / ZELLE - Vector2(0.5, 0.5)).floor())
	raster.fill_solid_region(Rect2i(a, b - a + Vector2i.ONE).intersection(raster.region), zu)


func bauen(offene_tueren: Array, sichtbare_stellen: Array) -> void:
	raster.fill_solid_region(raster.region, true)
	for r: Dictionary in _d.raeume:
		_fuellen(_rechteck(r).grow(-RADIUS - 0.1), false)
	for n: String in offene_tueren:
		var t: Dictionary = _d.tueren[n]
		var h: float = t.largeur / 2.0 - RADIUS
		var halb := Vector2(h, 0.8) if t.mur == "x" else Vector2(0.8, h)
		_fuellen(Rect2(Vector2(t.x, t.z) - halb, halb * 2), false)
	for o: Dictionary in _d.hindernisse + _moebel:
		_fuellen(_rechteck(o).grow(RADIUS), true)
	for n: String in sichtbare_stellen:
		var p: Dictionary = _d.punkte[n].ort
		if not p.r:
			continue
		var r: float = p.r + RADIUS
		var m := Vector2(p.x, p.z)
		var von := zelle(m - Vector2(r, r))
		var bis := zelle(m + Vector2(r, r))
		for x in range(von.x, bis.x + 1):
			for y in range(von.y, bis.y + 1):
				var z := Vector2i(x, y)
				if raster.is_in_boundsv(z) and raster.get_point_position(z).distance_to(m) < r:
					raster.set_point_solid(z, true)


func zelle(p: Vector2) -> Vector2i:
	return Vector2i(((p - _ecke) / ZELLE).floor())


func frei(p: Vector2) -> bool:
	var z := zelle(p)
	return raster.is_in_boundsv(z) and not raster.is_point_solid(z)


## Freie Stelle nahe p, moeglichst im Abstand ideal und auf der Seite, von der man kommt. INF, wenn keine da ist.
func naechste(p: Vector2, weit: float, von: Vector2, ideal := 0.0) -> Vector2:
	var beste := Vector2.INF
	var note := INF
	var m := zelle(p)
	var n := ceili(weit / ZELLE)
	for x in range(m.x - n, m.x + n + 1):
		for y in range(m.y - n, m.y + n + 1):
			var z := Vector2i(x, y)
			if not raster.is_in_boundsv(z) or raster.is_point_solid(z):
				continue
			var q := raster.get_point_position(z)
			var a := q.distance_to(p)
			if a > weit:
				continue
			var s := absf(a - ideal) + q.distance_to(von) * 0.15
			if s < note:
				note = s
				beste = q
	return beste


func weg(von: Vector2, nach: Vector2) -> PackedVector2Array:
	if not frei(nach):
		nach = naechste(nach, 1.5, von)
	var start := von if frei(von) else naechste(von, 1.5, von)
	if nach == Vector2.INF or start == Vector2.INF:
		return PackedVector2Array()
	var roh := raster.get_point_path(zelle(start), zelle(nach))
	if roh.is_empty():
		return roh
	roh[roh.size() - 1] = nach
	var glatt := PackedVector2Array()
	var hier := start
	var i := 0
	while i < roh.size():
		var j := roh.size() - 1
		while j > i and not sicht(hier, roh[j]):
			j -= 1
		glatt.append(roh[j])
		hier = roh[j]
		i = j + 1
	return glatt


func sicht(a: Vector2, b: Vector2) -> bool:
	var n := int(a.distance_to(b) / 0.1) + 1
	for i in range(1, n + 1):
		if not frei(a.lerp(b, float(i) / n)):
			return false
	return true
