extends RefCounted
## XP: je weniger Fehler bis zur richtigen Antwort, desto mehr. Jede Aufgabe zaehlt einmal, erneutes Loesen bringt nichts.
## Liegt nur auf diesem Geraet und beruehrt weder den Spielstand noch seinen Code.

signal neu(punkte: int)

const Speicher := preload("res://skripte/speicher.gd")
const STUFEN := [100, 60, 30, 10]
const BONUS := [50, 25, 10]  ## Fragen zu den Bonusspielen, zaehlen nicht fuer den Rang
const RAENGE := [[0.85, {"fr": "As de l’enquête", "de": "Ass der Ermittlung"}], [0.6, {"fr": "Fin limier", "de": "Spürnase"}], [0.0, {"fr": "Équipe tenace", "de": "Hartnäckiges Team"}]]

## Teil ("vorspann", "fall") -> Aufgabe -> [Fehler, XP]
var _w := {"vorspann": {}, "fall": {}, "bonus": {}}
var _name := "xp"


func laden(demo: bool) -> void:
	_name = "xp_demo" if demo else "xp"
	var w := Speicher.lesen(_name)
	for t: String in _w:
		_w[t] = {}
		if w.get(t) is Dictionary:
			for a: String in w[t]:
				var x: Variant = w[t][a]
				if x is Array and x.size() == 2:
					_w[t][a] = [int(x[0]), int(x[1])]


func leeren(teile: Array) -> void:
	for t: String in teile:
		_w[t] = {}
	Speicher.schreiben(_name, _w)


func daneben(teil: String, aufgabe: String) -> void:
	var x: Array = _w[teil].get_or_add(aufgabe, [0, 0])
	if x[1] == 0:
		x[0] += 1
		Speicher.schreiben(_name, _w)


func richtig(teil: String, aufgabe: String) -> void:
	var x: Array = _w[teil].get_or_add(aufgabe, [0, 0])
	if x[1] > 0:
		return
	var stufen := BONUS if teil == "bonus" else STUFEN
	x[1] = stufen[mini(x[0], stufen.size() - 1)]
	Speicher.schreiben(_name, _w)
	neu.emit(x[1])


func geloest(teil: String, aufgabe: String) -> bool:
	return _w[teil].get(aufgabe, [0, 0])[1] > 0


func _zusammen(liste: Array) -> int:
	return liste.reduce(func(s: int, x: Array) -> int: return s + x[1], 0)


func summe() -> int:
	return _zusammen(_alle()) + bonus()


func bonus() -> int:
	return _zusammen(_w.bonus.values())


## Alle drei Bonusfragen geloest: Stempel im Notizbuch
func stempel() -> bool:
	return _w.bonus.size() == 3 and _w.bonus.values().all(func(x: Array) -> bool: return x[1] > 0)


func _alle() -> Array:
	return _w.vorspann.values() + _w.fall.values()


## Fuer die Abrechnung: Rang nach dem Anteil an den moeglichen Punkten der bearbeiteten Aufgaben
func bericht() -> Dictionary:
	var alle := _alle()
	if alle.is_empty():
		return {}
	var gut := alle.filter(func(x: Array) -> bool: return x[1] == STUFEN[0]).size()
	var teil := _zusammen(alle) / float(alle.size() * STUFEN[0])
	for r: Array in RAENGE:
		if teil >= r[0]:
			return {"xp": _zusammen(alle), "bonus": bonus(), "gut": gut, "von": alle.size(), "rang": r[1]}
	return {}
