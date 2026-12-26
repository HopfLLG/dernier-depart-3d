extends RefCounted
## Spielregeln ohne Grafik. Das Drehbuch kommt als Daten aus dem Paket, hier steht kein Inhalt.
## Spielstand: {flags: [], notes: [], voie: "N"/"T"/null, essais: {}, minutes: int}
## Bedingungen sind Entscheidungsbaeume: ["f", merker, ja, nein], ["v", N, T, keiner], ["e", zaehler, [0..4]], {"=": wert}

const ALPHABET := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"

var d: Dictionary


func _init(drehbuch: Dictionary) -> void:
	d = _ganzzahlen(drehbuch)


## JSON kennt nur Kommazahlen. Uhrzeiten sollen ganze Zahlen sein.
static func _ganzzahlen(x: Variant) -> Variant:
	if x is Dictionary:
		for k: Variant in x:
			x[k] = _ganzzahlen(x[k])
	elif x is Array:
		for i: int in x.size():
			x[i] = _ganzzahlen(x[i])
	elif x is float and x == floorf(x):
		return int(x)
	return x


func neu() -> Dictionary:
	return {"flags": [], "notes": [], "voie": null, "essais": {}, "minutes": d.start}


static func wert(baum: Variant, e: Dictionary) -> Variant:
	while baum is Array:
		match baum[0]:
			"f": baum = baum[2] if e.flags.has(baum[1]) else baum[3]
			"v": baum = baum[1] if e.voie == "N" else baum[2] if e.voie == "T" else baum[3]
			_: baum = baum[2][mini(int(e.essais.get(baum[1], 0)), baum[2].size() - 1)]
	return baum["="]


static func anwenden(e: Dictionary, f: Variant) -> Dictionary:
	if not f:
		return e
	var n := e.duplicate(true)
	for x: String in f.get("flags", []):
		if not n.flags.has(x):
			n.flags.append(x)
	for x: String in f.get("notes", []):
		if not n.notes.has(x):
			n.notes.append(x)
	if f.get("essai"):
		n.essais[f.essai] = int(n.essais.get(f.essai, 0)) + 1
	if f.get("voie"):
		n.voie = f.voie
	if f.has("heure"):
		n.minutes = maxi(n.minutes, f.heure)
	return n


func betreten(e: Dictionary, knoten: String) -> Dictionary:
	var k: Dictionary = d.noeuds[knoten]
	return anwenden(e, wert(k.entree, e)) if k.has("entree") else e


func zeilen(e: Dictionary, knoten: String) -> Array:
	return wert(d.noeuds[knoten].lignes, e)


func antworten(e: Dictionary, knoten: String) -> Array:
	return wert(d.noeuds[knoten].choix, e).filter(func(c: Dictionary) -> bool: return not c.has("si") or wert(c.si, e))


## Antwort waehlen -> {e, knoten (oder null), antwort: Zeilen vor dem naechsten Knoten}
func waehlen(e: Dictionary, knoten: String, id: String) -> Dictionary:
	for c: Dictionary in antworten(e, knoten):
		if c.id == id:
			var n := anwenden(e, c.get("effet"))
			var antwort: Array = wert(c.reponse, n) if c.has("reponse") else []
			var ziel: Variant = wert(c.vers, n)
			if ziel != null:
				n = betreten(n, ziel)
			return {"e": n, "knoten": ziel, "antwort": antwort}
	push_error("Antwort gibt es hier nicht: " + id)
	return {"e": e, "knoten": knoten, "antwort": []}


## Stelle antippen, wahlweise mit einem Gegenstand -> {e, knoten (oder null), zeilen, vorher: Zahl der Zeilen vor dem Knoten}
func antippen(e: Dictionary, stelle: String, gegenstand := "") -> Dictionary:
	var p: Dictionary = d.punkte[stelle]
	var a: Dictionary = wert(p.mit[gegenstand] if gegenstand != "" else p.aktion, e)
	var n := anwenden(e, a.get("effet"))
	if a.has("gag"):
		return {"e": n, "knoten": null, "zeilen": a.gag, "vorher": 0}
	n = betreten(n, a.noeud)
	var vor: Array = a.get("avant", [])
	return {"e": n, "knoten": a.noeud, "zeilen": vor + zeilen(n, a.noeud), "vorher": vor.size()}


func sichtbar(e: Dictionary, stelle: String) -> bool:
	return wert(d.punkte[stelle].sichtbar, e)


func offen(e: Dictionary, tuer: String) -> bool:
	return wert(d.tueren[tuer].offen, e)


func zu(e: Dictionary, tuer: String) -> Array:
	return wert(d.tueren[tuer].zu, e)


func taschen(e: Dictionary) -> Array:
	return wert(d.taschen, e)


func ziel(e: Dictionary) -> Dictionary:
	return wert(d.ziel, e)


func kapitel(e: Dictionary) -> int:
	var k := 0
	for i: int in d.kapitel.size():
		if d.kapitel[i].merker != null and e.flags.has(d.kapitel[i].merker):
			k = i
	return k


static func uhr(m: int) -> String:
	return "%d h %02d" % [m / 60, m % 60]


# --- Spielstand-Code. Gleiches Format wie im bisherigen Spiel. Die Zahl hat ueber 64 Bit,
# deshalb rechnen wir mit einer Liste von Bits, das kleinste zuerst.

static func _pruefsumme(bits: Array) -> int:
	var s := 7
	for i in range(0, bits.size(), 5):
		var g := 0
		for k in 5:
			if i + k < bits.size() and bits[i + k]:
				g |= 1 << k
		s = (s * 33 + g + 1) % 1021
	return s


func code(e: Dictionary) -> String:
	var koerper := []
	for x: String in d.bits:
		match x[0]:
			"f": koerper.append(e.flags.has(x.substr(2)))
			"n": koerper.append(e.notes.has(x.substr(2)))
			_: koerper.append(e.voie == x.substr(2))
	koerper.append(true)
	var s := _pruefsumme(koerper)
	var alle := []
	for k in 10:
		alle.append(bool(s >> k & 1))
	alle.append_array(koerper)
	var t := ""
	for i in range(0, alle.size(), 5):
		var g := 0
		for k in 5:
			if i + k < alle.size() and alle[i + k]:
				g |= 1 << k
		t = ALPHABET[g] + t
	t = t.lstrip("0")
	while t.length() % 4:
		t = "0" + t
	var teile := PackedStringArray()
	for i in range(0, t.length(), 4):
		teile.append(t.substr(i, 4))
	return "-".join(teile)


## Spielstand aus einem Code oder null (Tippfehler, fremder Code)
func aus_code(text: String) -> Variant:
	var t := text.to_upper().replace("O", "0").replace("I", "1").replace("L", "1")
	for z in ["-", " ", "\t", "\n", "\r", "\u00a0"]:
		t = t.replace(z, "")
	if t == "" or t.length() > 40:
		return null
	var alle := []
	for i in range(t.length() - 1, -1, -1):
		var g := ALPHABET.find(t[i])
		if g < 0:
			return null
		for k in 5:
			alle.append(bool(g >> k & 1))
	var s := 0
	for k in 10:
		if k < alle.size() and alle[k]:
			s |= 1 << k
	var koerper := alle.slice(10)
	while not koerper.is_empty() and not koerper[-1]:
		koerper.pop_back()
	if koerper.is_empty() or s != _pruefsumme(koerper) or koerper.size() - 1 > d.bits.size():
		return null
	var e := neu()
	for i in koerper.size() - 1:
		if koerper[i]:
			var x: String = d.bits[i]
			match x[0]:
				"f": e.flags.append(x.substr(2))
				"n": e.notes.append(x.substr(2))
				_:
					if e.voie != null:
						return null
					e.voie = x.substr(2)
	e.minutes = wert(d.kapitel[kapitel(e)].uhr, e)
	return e


## Gespeicherten Stand pruefen: Unbekanntes faellt weg, nie halb uebernommen
func aus_speicher(w: Dictionary) -> Variant:
	if not (w.get("flags") is Array and w.get("notes") is Array and w.get("essais") is Dictionary):
		return null
	var e = aus_code(code({"flags": w.flags, "notes": w.notes, "voie": w.get("voie")}))
	if e == null:
		return null
	for k: String in w.essais:
		e.essais[k] = int(w.essais[k])
	e.minutes = int(w.get("minutes", e.minutes))
	return e
