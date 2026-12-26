extends RefCounted
## Kleine JSON-Dateien im Browserspeicher (user:// liegt im Web in IndexedDB)

static func lesen(name_: String) -> Dictionary:
	var pfad := "user://%s.json" % name_
	if not FileAccess.file_exists(pfad):
		return {}
	var w = JSON.parse_string(FileAccess.get_file_as_string(pfad))
	return w if w is Dictionary else {}


static func schreiben(name_: String, wert: Dictionary) -> void:
	var f := FileAccess.open("user://%s.json" % name_, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(wert))
		f.close()
