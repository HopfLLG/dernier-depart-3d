extends SceneTree
## Sucht je Weg die kuerzeste Folge von Handlungen bis zum Ende. DREHBUCH=… WEGE=ausgabe.json
const Kern := preload("res://skripte/kern.gd")

func _init() -> void:
	var k := Kern.new(JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("DREHBUCH"))))
	var liste := [[k.neu(), null, -1, null]]  # Stand, Knoten, Vorgaenger, Handlung
	var gesehen := {}
	var gefunden := {}
	var i := 0
	while i < liste.size() and gefunden.size() < 2:
		var e: Dictionary = liste[i][0]
		var n: Variant = liste[i][1]
		var neu := []
		if n != null and k.d.noeuds[n].get("ui", "") == "fin":
			if not gefunden.has(e.voie):
				var weg := []
				var j := i
				while j > 0:
					weg.push_front(liste[j][3])
					j = liste[j][2]
				gefunden[e.voie] = weg
		elif n != null and not k.antworten(e, n).is_empty():
			for a: Dictionary in k.antworten(e, n):
				var r: Dictionary = k.waehlen(e, n, a.id)
				neu.append([r.e, r.knoten, i, {"wahl": a.id, "code": k.code(r.e), "knoten": r.knoten}])
		else:
			for p: String in k.d.punkte:
				if k.sichtbar(e, p):
					for o: String in [""] + k.taschen(e):
						var r: Dictionary = k.antippen(e, p, o)
						neu.append([r.e, r.knoten, i, {"stelle": p, "mit": o, "code": k.code(r.e), "knoten": r.knoten}])
		for x: Array in neu:
			var s := "%s|%s" % [x[3].code, x[1]]
			if not gesehen.has(s):
				gesehen[s] = true
				liste.append(x)
		i += 1
	for v: Variant in gefunden:
		print("Weg ", v, ": ", gefunden[v].size(), " Handlungen")
	print(liste.size(), " Zustände")
	FileAccess.open(OS.get_environment("WEGE"), FileAccess.WRITE).store_string(JSON.stringify(gefunden))
	quit(0 if gefunden.size() == 2 else 1)
