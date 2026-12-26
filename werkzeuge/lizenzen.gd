extends SceneTree
## Schreibt die Lizenztexte der Engine und ihrer Bestandteile. Ziel: Umgebungsvariable ZIEL


func _initialize() -> void:
	var a := PackedStringArray(["Dieses Spiel laeuft mit der Godot Engine (https://godotengine.org).", "", Engine.get_license_text(), "", "Bestandteile:"])
	for t: Dictionary in Engine.get_copyright_info():
		for p: Dictionary in t.parts:
			a.append("- %s: %s. Lizenz: %s" % [t.name, "; ".join(PackedStringArray(p.copyright)), p.license])
	var l := Engine.get_license_info()
	for n: String in l:
		a.append("\n===== %s =====\n%s" % [n, l[n]])
	FileAccess.open(OS.get_environment("ZIEL"), FileAccess.WRITE).store_string("\n".join(a))
	quit()
