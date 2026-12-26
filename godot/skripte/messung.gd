extends Node
## Bildrate, Grafikwerte und der 15-Minuten-Lauf mit Protokoll. Ein Absturz ist am naechsten Start erkennbar.

signal beendet(bericht: Dictionary)

const Speicher := preload("res://skripte/speicher.gd")

var laeuft := false
var dauer := 900.0
var zeit := 0.0
var fps := 0.0
var fps_tief := 0.0  ## langsamstes Prozent der letzten Bilder
var zusatz := {}     ## Stufe, Aufloesung usw. fuer den Bericht
var _fenster := PackedFloat32Array()
var _stelle := 0
var _haeufig := PackedInt32Array()  ## Lauf: Anzahl Bilder je Millisekunde Dauer
var _bilder := 0
var _pausen := 0
var _gesichert := 0.0


func _ready() -> void:
	_fenster.resize(240)


func _process(dt: float) -> void:
	if dt > 1.0:  # Tab lag im Hintergrund
		_pausen += 1
		return
	_fenster[_stelle] = dt
	_stelle = (_stelle + 1) % _fenster.size()
	if _stelle % 20 == 0:
		var s := _fenster.duplicate()
		s.sort()
		var summe := 0.0
		var n := 0
		for x in s:
			if x > 0:
				summe += x
				n += 1
		if n:
			fps = n / summe
			fps_tief = 1.0 / s[s.size() - 3]
	if laeuft:
		zeit += dt
		_bilder += 1
		_haeufig[mini(int(dt * 1000), 999)] += 1
		if zeit - _gesichert > 5:
			_gesichert = zeit
			Speicher.schreiben("messung", bericht())
		if zeit >= dauer:
			stopp(true)


func start() -> void:
	laeuft = true
	zeit = 0
	_bilder = 0
	_pausen = 0
	_gesichert = 0
	_haeufig = PackedInt32Array()
	_haeufig.resize(1000)
	Speicher.schreiben("messung", bericht())


func stopp(vollstaendig: bool) -> void:
	laeuft = false
	var b := bericht()
	b.vollstaendig = vollstaendig
	Speicher.schreiben("messung", b)
	beendet.emit(b)


func bericht() -> Dictionary:
	var rest := int(_bilder * 0.01)
	var grenze := 999
	while grenze > 0 and rest >= _haeufig[grenze]:
		rest -= _haeufig[grenze]
		grenze -= 1
	var langsam := 0
	for i in range(34, 1000):
		langsam += _haeufig[i]
	var b := {
		"laeuft": laeuft, "vollstaendig": false, "sekunden": int(zeit), "pausen": _pausen,
		"fps": snappedf(_bilder / maxf(zeit, 0.001), 0.1),
		"fps_tief": snappedf(1000.0 / (grenze + 1), 0.1),
		"langsam_prozent": snappedf(100.0 * langsam / maxi(_bilder, 1), 0.1),
	}
	b.merge(zusatz)
	b.merge(grafik())
	return b


static func grafik() -> Dictionary:
	return {
		"dreiecke": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"aufrufe": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"textur_mb": snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.1),
		"knoten": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"objekte": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"betriebsmittel": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
	}
