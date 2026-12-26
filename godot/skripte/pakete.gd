extends Node
## Laedt Pakete nach: Kapitelpakete vom Webserver, geschuetzte Pakete erst nach dem Klassencode.
## Jedes Paket wird mit SHA-256 geprueft und im Browser aufbewahrt.

signal fortschritt(anteil: float)

const Speicher := preload("res://skripte/speicher.gd")

var basis := ""
var konfig := {}
var _laufend: HTTPRequest
var endgueltig := false  ## der letzte Fehler lag nicht am Netz, Wiederholen hilft nicht


func _process(_d: float) -> void:
	if _laufend and _laufend.get_body_size() > 0:
		fortschritt.emit(float(_laufend.get_downloaded_bytes()) / _laufend.get_body_size())


func vorbereiten() -> void:
	if OS.has_feature("web"):
		basis = JavaScriptBridge.eval("new URL('.', location.href).href", true)
	else:
		basis = OS.get_environment("PROBE_BASIS")
	var a := await _holen(basis + "konfig.json?t=%d" % int(Time.get_unix_time_from_system()))
	if a.code == 200:
		var w = JSON.parse_string(a.inhalt.get_string_from_utf8())
		if w is Dictionary:
			konfig = w


func server_da() -> bool:
	return str(konfig.get("supabase_url", "")) != ""


func _holen(url: String, kopf := PackedStringArray(), methode := HTTPClient.METHOD_GET, daten := "") -> Dictionary:
	var h := HTTPRequest.new()
	h.accept_gzip = false  # im Browser ist die Antwort schon ausgepackt
	h.timeout = 420 if methode == HTTPClient.METHOD_GET else 45  # im Schulnetz laden viele Geraete gleichzeitig
	add_child(h)
	if h.request(url, kopf, methode, daten) != OK:
		h.queue_free()
		return {"code": 0, "inhalt": PackedByteArray()}
	_laufend = h
	var r: Array = await h.request_completed
	if _laufend == h:
		_laufend = null
	h.queue_free()
	return {"code": r[1] if r[0] == HTTPRequest.RESULT_SUCCESS else 0, "inhalt": r[3]}


static func summe(daten: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(daten)
	return h.finish().hex_encode()


func _ablegen(name_: String, daten: PackedByteArray, sha: String) -> bool:
	var f := FileAccess.open("user://" + name_, FileAccess.WRITE)
	if not f:
		return false
	f.store_buffer(daten)
	f.close()
	Speicher.schreiben(name_ + "_info", {"sha256": sha})
	return true


func _vorhanden(name_: String, sha := "") -> bool:
	if not FileAccess.file_exists("user://" + name_):
		return false
	var soll := str(Speicher.lesen(name_ + "_info").get("sha256", ""))
	if soll == "" or (sha != "" and sha != soll):
		return false
	return FileAccess.get_sha256("user://" + name_) == soll


## Oeffentliches Kapitelpaket. Ergebnis: "" oder Fehlertext
func kapitel(name_: String) -> String:
	var info: Dictionary = konfig.get("kapitel", {}).get(name_, {})
	var datei := name_ + ".pck"
	var sha := str(info.get("sha256", ""))
	if not _vorhanden(datei, sha):
		if sha == "":
			return "Keine Angaben zum Kapitelpaket. Bitte die Seite neu laden."
		var a := await _holen(basis + datei + "?v=" + sha.left(12))
		if a.code != 200:
			return "Das Kapitel konnte nicht geladen werden. Bitte WLAN prüfen und noch einmal tippen."
		if summe(a.inhalt) != sha:
			return "Das Kapitel ist unvollständig angekommen. Bitte noch einmal tippen."
		if not _ablegen(datei, a.inhalt, sha):
			return "Der Browser lässt das Speichern nicht zu. Ist der private Modus an?"
	if not ProjectSettings.load_resource_pack("user://" + datei, false):
		return "Das Kapitelpaket lässt sich nicht öffnen."
	return ""


func paket_da(name_: String) -> bool:
	return _vorhanden(name_ + ".zip")


## Wie mit_code, bei Netzfehlern bis zu dreimal
func mit_geduld(name_: String, code: String) -> String:
	var x := ""
	for i in 3:
		x = await mit_code(name_, code)
		if x == "" or endgueltig:
			break
		await get_tree().create_timer(3.0 * (i + 1)).timeout
	return x


## Geschuetztes Paket: Code pruefen lassen, kurzlebigen Link holen, laden. Ergebnis: "" oder Fehlertext
func mit_code(name_: String, code: String) -> String:
	var schluessel := str(konfig.get("supabase_key", ""))
	var a := await _holen(str(konfig.supabase_url).trim_suffix("/") + "/functions/v1/paket",
		PackedStringArray(["Content-Type: application/json", "apikey: " + schluessel]),
		HTTPClient.METHOD_POST, JSON.stringify({"code": code, "paket": name_}))
	var w = JSON.parse_string(a.inhalt.get_string_from_utf8()) if a.code else null
	endgueltig = a.code in [403, 404, 429, 500]
	if a.code == 403:
		return "Dieser Code stimmt nicht."
	if a.code == 429:
		return "Zu viele Versuche. Bitte ein paar Minuten warten."
	if a.code == 404:
		return "Der Code stimmt, aber der Paketeintrag fehlt auf dem Server (eintrag_alles.sql ausführen)."
	if a.code == 500:
		return "Der Server findet die Paketdatei nicht (%s.zip im Bucket „pakete“?)." % name_
	if a.code != 200 or not w is Dictionary or not w.has("url"):
		return "Der Server antwortet nicht. Bitte später noch einmal versuchen."
	var d := await _holen(str(w.url))
	if d.code == 200 and summe(d.inhalt) != str(w.sha256):
		return "Paketdatei und Eintrag passen nicht zusammen. Bitte %s.zip und eintrag_alles.sql aus demselben Stand hochladen." % name_
	if d.code != 200:
		return "Das Paket konnte nicht vollständig geladen werden. Bitte noch einmal versuchen."
	if not _ablegen(name_ + ".zip", d.inhalt, str(w.sha256)):
		return "Der Browser lässt das Speichern nicht zu. Ist der private Modus an?"
	return ""


## Paket aus einer Datei uebernehmen (Weg ohne Server). Ergebnis: "" oder Fehlertext
func aus_datei(name_: String, daten: PackedByteArray, muss: String) -> String:
	if not _ablegen("neu.zip", daten, summe(daten)):
		return "Der Browser lässt das Speichern nicht zu. Ist der private Modus an?"
	if not lesen("neu").has(muss):
		return "Diese Datei ist kein Spielpaket."
	_ablegen(name_ + ".zip", daten, summe(daten))
	DirAccess.remove_absolute("user://neu.zip")
	return ""


## Dateien eines geschuetzten Pakets. ZIP mit reinen Daten: Es kann keinen Programmcode mitbringen.
func lesen(name_: String) -> Dictionary:
	var z := ZIPReader.new()
	var aus := {}
	if z.open("user://" + name_ + ".zip") == OK:
		for f in z.get_files():
			aus[f] = z.read_file(f)
		z.close()
	return aus
