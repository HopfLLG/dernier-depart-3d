extends Node
## Startet das Spiel, mit ?technik in der Adresse die Technikprobe aus M1.

func _ready() -> void:
	var suche := str(JavaScriptBridge.eval("location.search", true)) if OS.has_feature("web") else OS.get_environment("PROBE_SUCHE")
	var technik := suche.contains("technik")
	if technik and not ResourceLoader.exists("res://modelle/testraum.glb"):
		# Der Testraum liegt in einem eigenen Paket, damit ihn nicht jedes Geraet mitlaedt
		var p := preload("res://skripte/pakete.gd").new()
		add_child(p)
		await p.vorbereiten()
		var x: String = await p.kapitel("technik")
		if x != "":
			OS.alert(x)
			return
		p.queue_free()
	var n := Node3D.new()
	n.set_script(load("res://skripte/haupt.gd" if technik else "res://skripte/spiel.gd"))
	add_child(n)
