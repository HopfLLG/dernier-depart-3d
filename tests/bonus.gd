extends SceneTree
## Laesst die Bonusspiele ohne Bild von einem einfachen Mitspieler spielen: nichts bleibt haengen, alles endet.
## godot --headless --path godot -s ../tests/bonus.gd
const Bonus := preload("res://skripte/bonus.gd")
const DT := 1.0 / 60

func _initialize() -> void:
	seed(7)
	var gut := true
	for koennen in [0.0, 0.6, 0.8]:
		var zeiten := []; var punkte := []; var lang := 0
		for r in 40:
			var f := Bonus.Flipper.new(); f.neu()
			var t := 0.0
			var trifft := true
			var war := false
			while not f.aus and t < 1200:
				f.finger.clear()
				if f.ort.y < 500: war = false
				elif not war:
					war = true
					trifft = randf() < koennen
				if f.wartet: f.runter(1, Vector2.ZERO)
				elif trifft and koennen > 0:
					for i in 2:
						if f.ort.y > 575 and f.ort.y < 660 and f.fahrt.y > 0 and (f.ort.x < 241) == (i == 0) and absf(f.ort.x - 241) < 62: f.finger[i] = Vector2(100 if i == 0 else 900, 0)
				f.schritt(DT); t += DT
			if t >= 1200: lang += 1; print("  haengt bei ", f.ort, f.fahrt, f.tor)
			zeiten.append(t); punkte.append(f.punkte); f.free()
		zeiten.sort(); punkte.sort()
		print("Flipper Können %.1f: Dauer %d/%d/%d s, Punkte %d/%d/%d, hängt %d" % [koennen, zeiten[0], zeiten[20], zeiten[39], punkte[0], punkte[20], punkte[39], lang])
		gut = gut and lang == 0
	for art in ["still", "mittel", "gut"]:
		var siege := 0; var zeit := 0.0; var lang := 0; var tore := [0, 0]
		for r in 40:
			var k := Bonus.Kicker.new(); k.neu(); k.los(1)
			var t := 0.0; var y := 350.0; var fehl := 0.0
			while not k.aus and t < 1200:
				if art != "still":
					if randf() < DT * 2: fehl = randf_range(-1, 1) * (0.35 if art == "mittel" else 0.12)
					var soll := 350 + (k._bot(0) + fehl) * 220
					y = move_toward(y, soll, DT * (380 if art == "mittel" else 900)); k.finger[5] = Vector2(100, y)
				k.schritt(DT); t += DT
			if t >= 1200: lang += 1
			siege += int(k.tore[0] == 5); zeit += t; tore[0] += k.tore[0]; tore[1] += k.tore[1]; k.free()
		print("Kicker %s: %d von 40 gewonnen, Tore %s, im Schnitt %d s, hängt %d" % [art, siege, tore, zeit / 40, lang])
		gut = gut and lang == 0
	for fehler in [0.0, 0.10, 0.2]:
		var hoch := []
		for r in 40:
			var k := Bonus.Kisten.new(); k.neu()
			var t := 0.0
			while not k.aus and t < 300:
				if k.faellt.is_empty():
					var ziel: float = k.turm[-1][0] if k.turm.size() else 500.0
					if absf(k.kran() - ziel) < 14 + 400 * randf() * fehler: k.runter(1, Vector2.ZERO)
				k.schritt(DT); t += DT
			hoch.append(k.turm.size()); k.free()
		hoch.sort(); print("Kisten Ungenauigkeit %.2f: %d/%d/%d Kisten" % [fehler, hoch[0], hoch[20], hoch[39]])
	print("ok" if gut else "FEHLER")
	quit(0 if gut else 1)
