extends SubViewport
## Eine Person als lebendes Bild: Kopf und Schultern vor schlichtem Grund, spricht und blinzelt

const Figur := preload("res://skripte/figur.gd")
var figur: Node3D


func bauen(wer: String, groesse: Vector2i, grund: Color, breit := 34.0) -> void:
	size = groesse
	own_world_3d = true
	msaa_3d = Viewport.MSAA_2X
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var k := Camera3D.new()
	k.position = Vector3(0, 1.52, 1.45)
	k.rotation.x = -0.05
	k.fov = breit
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = grund
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 0.96, 0.90)
	e.ambient_light_energy = 0.66
	k.environment = e
	add_child(k)
	k.current = true
	var l := DirectionalLight3D.new()
	l.light_color = Color(1, 0.95, 0.86)
	l.light_energy = 0.55
	l.rotation_degrees = Vector3(-50, 32, 0)
	l.light_cull_mask = 3
	add_child(l)
	figur = Figur.new()
	figur.person = wer
	figur.ruhe = 0.12
	add_child(figur)


func reden(an: bool, dauer := 0.0) -> void:
	figur.spricht = an
	figur.rede = dauer
	figur.mund = -1.0


func beschriften(texte: Array) -> void:
	for t: Dictionary in texte:
		if t.has("balken"):
			var b := ColorRect.new()
			b.color = t.balken
			b.position = t.ort
			b.size = t.gross
			add_child(b)
			continue
		var l := Label.new()
		l.text = t.text
		l.position = t.ort
		l.size = t.gross
		l.horizontal_alignment = t.get("lage", HORIZONTAL_ALIGNMENT_LEFT)
		l.add_theme_font_size_override("font_size", t.schrift)
		l.add_theme_color_override("font_color", t.get("farbe", Color.WHITE))
		add_child(l)
