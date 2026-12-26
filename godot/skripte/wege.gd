extends RefCounted
## Grundriss als Daten und Wegsuche. Ohne Grafik, damit die Tests ihn direkt pruefen.

const ZELLE := 0.25
const ABSTAND := 0.3
const FELD := Rect2(0, 0, 18.25, 7)
const RAEUME := [Rect2(0, 0, 12, 7), Rect2(12.12, 0.5, 6, 6)]
const TUER := Rect2(11.4, 2.75, 1.4, 1.5)
## Hindernisse: Rect2(x, z, Breite, Tiefe)
const HINDERNISSE := [
	Rect2(0.82, 0.68, 1.36, 0.64), Rect2(0.8, 5.55, 1.12, 1.02), Rect2(6.72, 0.62, 1.56, 0.46),
	Rect2(4.0, 6.1, 1.2, 0.45), Rect2(4.0, 0.3, 1.0, 0.75),
	Rect2(15.55, 3.05, 0.9, 0.9), Rect2(16.75, 0.9, 1.1, 0.8), Rect2(16.6, 5.25, 1.2, 0.9),
]

var tuer_offen := false
var personen: Array[Vector2] = []
var gitter := AStarGrid2D.new()


func _init() -> void:
	gitter.region = Rect2i(0, 0, int(FELD.size.x / ZELLE), int(FELD.size.y / ZELLE))
	gitter.cell_size = Vector2(ZELLE, ZELLE)
	gitter.offset = Vector2(ZELLE, ZELLE) / 2
	gitter.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	gitter.update()
	auffrischen()


func auffrischen() -> void:
	for x in gitter.region.size.x:
		for y in gitter.region.size.y:
			var z := Vector2i(x, y)
			gitter.set_point_solid(z, not frei(gitter.get_point_position(z)))


func frei(p: Vector2) -> bool:
	var drin := tuer_offen and TUER.grow_individual(0, -ABSTAND, 0, -ABSTAND).has_point(p)
	for r: Rect2 in RAEUME:
		drin = drin or r.grow(-ABSTAND).has_point(p)
	if not drin:
		return false
	for h: Rect2 in HINDERNISSE:
		if h.grow(ABSTAND).has_point(p):
			return false
	for q in personen:
		if q.distance_to(p) < 0.55:
			return false
	return true


func zelle(p: Vector2) -> Vector2i:
	return Vector2i((p / ZELLE).floor()).clamp(Vector2i.ZERO, gitter.region.size - Vector2i.ONE)


## naechste freie Zelle, sonst (-1, -1)
func naechste(p: Vector2, weit := 1.5) -> Vector2i:
	var m := zelle(p)
	var beste := Vector2i(-1, -1)
	var abstand := weit
	var n := int(weit / ZELLE)
	for x in range(m.x - n, m.x + n + 1):
		for y in range(m.y - n, m.y + n + 1):
			var z := Vector2i(x, y)
			if gitter.is_in_boundsv(z) and not gitter.is_point_solid(z):
				var d := gitter.get_point_position(z).distance_to(p)
				if d < abstand:
					abstand = d
					beste = z
	return beste


func weg(von: Vector2, nach: Vector2) -> PackedVector2Array:
	var a := naechste(von)
	var b := naechste(nach)
	if a.x < 0 or b.x < 0:
		return PackedVector2Array()
	var roh := gitter.get_point_path(a, b)
	if roh.is_empty():
		return roh
	if frei(nach):
		roh[roh.size() - 1] = nach
	# Umwege des Rasters glaetten
	var glatt := PackedVector2Array()
	var hier := von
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
