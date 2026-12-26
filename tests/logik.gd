extends SceneTree
## godot --headless --path godot -s ../tests/logik.gd
const Wege := preload("res://skripte/wege.gd")
const Pakete := preload("res://skripte/pakete.gd")
const Speicher := preload("res://skripte/speicher.gd")
const Haupt := preload("res://skripte/haupt.gd")
var fehler := 0

func pruefe(name_: String, ok: bool) -> void:
	print("ok     " if ok else "FEHLER ", name_)
	if not ok:
		fehler += 1

func _init() -> void:
	var w := Wege.new()
	pruefe("Start ist frei", w.frei(Vector2(2.6, 3.9)))
	pruefe("Wand ist nicht frei", not w.frei(Vector2(0.1, 3)))
	pruefe("Kiste ist nicht frei", not w.frei(Vector2(1.5, 1.0)))
	var p := w.weg(Vector2(2.6, 3.9), Vector2(10.4, 3.5))
	pruefe("Weg durch den Raum", p.size() > 0 and p[p.size() - 1].distance_to(Vector2(10.4, 3.5)) < 0.01)
	pruefe("Geschlossene Tür sperrt", w.weg(Vector2(10, 3.5), Vector2(14, 3.5)).is_empty())
	w.tuer_offen = true
	w.auffrischen()
	p = w.weg(Vector2(10, 3.5), Vector2(17.5, 3.5))
	pruefe("Offene Tür lässt durch", p.size() > 1)
	var hier := Vector2(10, 3.5)
	var gut := true
	for q in p:
		gut = gut and w.sicht(hier, q)
		hier = q
	pruefe("Weg schneidet kein Hindernis", gut)
	var tour := true
	for i in Haupt.TOUR.size():
		tour = tour and not w.weg(Haupt.TOUR[i], Haupt.TOUR[(i + 1) % Haupt.TOUR.size()]).is_empty()
	pruefe("Messrunde ist begehbar", tour)
	var rund := true
	for r: Array in Haupt.RUNDEN:
		for i in r.size():
			rund = rund and w.sicht(r[i], r[(i + 1) % r.size()])
	pruefe("Figuren laufen durch kein Hindernis", rund)
	Speicher.schreiben("test", {"x": 1.5, "wort": "é"})
	pruefe("Spielstand schreiben und lesen", Speicher.lesen("test") == {"x": 1.5, "wort": "é"})
	pruefe("Fehlender Spielstand ist leer", Speicher.lesen("gibtsnicht").is_empty())
	pruefe("SHA-256", Pakete.summe("abc".to_utf8_buffer()).begins_with("ba7816bf8f01cfea"))
	quit(1 if fehler else 0)
