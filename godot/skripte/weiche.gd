extends Node
## Startet das Spiel, mit ?technik in der Adresse die Technikprobe aus M1.

func _ready() -> void:
	var suche := str(JavaScriptBridge.eval("location.search", true)) if OS.has_feature("web") else OS.get_environment("PROBE_SUCHE")
	var n := Node3D.new()
	n.set_script(load("res://skripte/haupt.gd" if suche.contains("technik") else "res://skripte/spiel.gd"))
	add_child(n)
