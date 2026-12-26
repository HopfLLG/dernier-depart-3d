extends SceneTree
## Vergleicht den Spielkern mit den Antworten des bisherigen Spiels, Spielstand fuer Spielstand.
## DREHBUCH=… REFERENZ=… godot --headless --path godot -s ../tests/vergleich.gd   (FALL=n zeigt einen Fall)
const Kern := preload("res://skripte/kern.gd")

var k: RefCounted

func kan(x: Variant) -> String:
	if x == null:
		return "null"
	if x is Array:
		return "[" + ",".join(x.map(kan)) + "]"
	if x is Dictionary:
		var n: Array = x.keys()
		n.sort()
		return "{" + ",".join(n.map(func(s: String) -> String: return s + ":" + kan(x[s]))) + "}"
	return str(x)

func fall(e: Dictionary, n: Variant) -> String:
	var t := PackedStringArray()
	var c: String = k.code(e)
	t.append("code " + c)
	t.append("gelesen " + kan(k.aus_code(c)))
	t.append("uhr " + Kern.uhr(e.minutes))
	if n == null:
		t.append("taschen " + kan(k.taschen(e)))
		t.append("ziel " + kan(k.ziel(e)))
		for p: String in k.d.punkte:
			if not k.sichtbar(e, p):
				t.append(p + " weg")
				continue
			for o: String in [""] + k.taschen(e):
				var r: Dictionary = k.antippen(e, p, o)
				t.append(" ".join([p, o if o else "null", kan(r.knoten), kan(r.zeilen), kan(r.e)]))
		for p: String in k.d.tueren:
			t.append(" ".join([p, kan(k.offen(e, p)), kan(k.zu(e, p))]))
	else:
		for a: Dictionary in k.antworten(e, n):
			var r: Dictionary = k.waehlen(e, n, a.id)
			var l: Array = r.antwort + (k.zeilen(r.e, r.knoten) if r.knoten != null else [])
			t.append(" ".join([a.id, a.fr, a.de, kan(a.get("ton")), kan(r.knoten), kan(l), kan(r.e)]))
	return "\n".join(t)

func _init() -> void:
	k = Kern.new(JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("DREHBUCH"))))
	var ref: Dictionary = Kern._ganzzahlen(JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("REFERENZ"))))
	if OS.has_environment("FALL"):
		var f: Dictionary = ref.faelle[int(OS.get_environment("FALL"))]
		print(fall(f.e, f.n))
		quit()
		return
	var falsch := 0
	for i: int in ref.faelle.size():
		var f: Dictionary = ref.faelle[i]
		if fall(f.e, f.n).sha256_text().left(16) != f.h:
			falsch += 1
			if falsch < 4:
				print("FEHLER  Spielstand ", i)
	print("Spielstände: %d verglichen, %d Abweichungen" % [ref.faelle.size(), falsch])
	var cf := 0
	for c: Array in ref.codes:
		if kan(k.aus_code(c[0])) != c[1]:
			cf += 1
			if cf < 4:
				print("FEHLER  Code ", c[0], "\n  alt ", c[1], "\n  neu ", kan(k.aus_code(c[0])))
	print("Codes: %d verglichen, %d Abweichungen" % [ref.codes.size(), cf])
	quit(1 if falsch or cf else 0)
