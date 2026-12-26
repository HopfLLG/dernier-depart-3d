extends Node
## Alles, was klingt: Stimmen aus dem geschuetzten Paket, Musik, Raumgeraeusche, Signale.
## Im Web spielt Godot jeden Ton als Ganzes ab. Die Mundbewegung kommt deshalb aus vorab gerechneten Werten.

const ORT := "res://ton/ort_%s.wav"
const SIGNALE := {"klick": -14.0, "richtig": -9.0, "hilfe": -9.0, "notiz": -7.0, "nehmen": -9.0, "tuer": -8.0, "schrauber": -14.0, "alarm": -15.0}
const RAUM_LAUT := {"couloir": -25.0, "atelier": -23.0, "surveillance": -27.0, "nord": -24.0, "quai": -21.0, "transport": -24.0, "saal": -24.0}
const MUSIK := -21.0
const MUSIK_LEISE := -31.0
const TAKT := 25.0
const STILL := -60.0

var stimmen: ZIPReader
var _lippen := {}
var _stimme := AudioStreamPlayer.new()
var _musik := AudioStreamPlayer.new()
var _raeume := {}
var _signale := {}
var _raum := ""
var _mund := ""
var _seit := 0.0
var _leise := false
var _warten := 0.0   ## kurze Pause vor dem Satz, wenn gerade ein Signal erklingt


func _ready() -> void:
	for b in ["stimme", "musik"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	_stimme.bus = "stimme"
	add_child(_stimme)
	_stimme.finished.connect(func() -> void: _mund = "")
	_musik.bus = "musik"
	_musik.stream = load("res://ton/musik.mp3")
	_musik.stream.loop = true
	_musik.volume_db = STILL
	add_child(_musik)
	for n: String in SIGNALE:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://ton/%s.wav" % n)
		p.volume_db = SIGNALE[n]
		add_child(p)
		_signale[n] = p


func stellen(regler: Dictionary) -> void:
	AudioServer.set_bus_mute(0, not regler.ton)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("stimme"), not regler.stimmen)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("musik"), not regler.musik)


func signal_(n: String) -> void:
	_signale[n].play()


## Beim Betreten eines Raums: alter Klang blendet aus, neuer ein
func raum(lieu: String) -> void:
	if lieu == _raum:
		return
	_raum = lieu
	if lieu != "" and not _musik.playing:
		_musik.play()
	if lieu != "" and not _raeume.has(lieu) and ResourceLoader.exists(ORT % lieu):
		var p := AudioStreamPlayer.new()
		var s: AudioStreamWAV = load(ORT % lieu)
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
		p.stream = s
		p.volume_db = STILL
		add_child(p)
		_raeume[lieu] = p


## Musik zuruecknehmen, solange Hoertexte laufen
func leiser(an: bool) -> void:
	_leise = an


func _process(dt: float) -> void:
	if _warten > 0:
		_warten -= dt
		if _warten <= 0:
			_stimme.play()
			_seit = 0.0
	else:
		_seit += dt
		if _mund != "" and _seit * TAKT > _mund.length() + 12:
			_mund = ""
	for n: String in _raeume:
		var p: AudioStreamPlayer = _raeume[n]
		var soll: float = RAUM_LAUT.get(n, -24.0) - (6.0 if _mund != "" or _leise else 0.0) if n == _raum else STILL
		if n == _raum and not p.playing:
			p.volume_db = -45
			p.play()
		p.volume_db = move_toward(p.volume_db, soll, dt * 26)
		if p.playing and p.volume_db <= STILL + 1:
			p.stop()
	if _musik.playing:
		_musik.volume_db = move_toward(_musik.volume_db, STILL if _raum == "" else MUSIK_LEISE if _mund != "" or _leise else MUSIK, dt * 24)


# --- Stimmen ---

func stimmen_oeffnen(pfad: String) -> void:
	stimmen = ZIPReader.new()
	if stimmen.open(pfad) != OK or not stimmen.file_exists("lippen.json"):
		stimmen = null
		return
	_lippen = JSON.parse_string(stimmen.read_file("lippen.json").get_string_from_utf8())


## Name der Aufnahme: FNV-1a ueber Sprecher und Wortlaut ohne Worthilfen
static func schluessel(wer: String, text: String) -> String:
	var r := RegEx.create_from_string("\\{([^|}]+)\\|[^}]+\\}")
	var h := 0x811c9dc5
	var t := wer + "|" + r.sub(text, "$1", true)
	for i in t.length():
		h = ((h ^ t.unicode_at(i)) * 0x01000193) & 0xffffffff
	return "%08x" % h


func hat_stimme(wer: String, text: String) -> bool:
	return stimmen != null and _lippen.has(schluessel(wer, text))


func sprich(wer: String, text: String, warten := 0.0) -> bool:
	schweig()
	if not hat_stimme(wer, text):
		return false
	var k := schluessel(wer, text)
	_stimme.stream = AudioStreamMP3.load_from_buffer(stimmen.read_file(k + ".mp3"))
	_mund = _lippen[k]
	_seit = 0.0
	_warten = maxf(warten, 0.02)
	return true


func schweig() -> void:
	_stimme.stop()
	_mund = ""
	_warten = 0.0


func spricht() -> bool:
	return _mund != ""


## Mundoeffnung 0 bis 1 zum laufenden Satz
func mund() -> float:
	var i := _seit * TAKT
	if _warten > 0 or int(i) >= _mund.length():
		return 0.0
	var a := float(_mund.unicode_at(int(i)) - 48)
	var b := float(_mund.unicode_at(mini(int(i) + 1, _mund.length() - 1)) - 48)
	return lerpf(a, b, fposmod(i, 1.0)) / 9.0
