extends Node3D
## Renders sculpted figures close up. -- --fig=soldier --out=file.png


func _ready() -> void:
	var fig := "soldier"
	var out := "logs/shots/figure.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fig="):
			fig = a.trim_prefix("--fig=")
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.36, 0.40, 0.44)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.8, 0.9)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, 140, 0)
	sun.light_energy = 1.7
	sun.light_color = Color(1.0, 0.9, 0.8)
	sun.shadow_enabled = true
	add_child(sun)
	var f := Figure.make(fig)
	add_child(f)
	var cam := Camera3D.new()
	add_child(cam)
	cam.near = 0.02
	var views: Array = {
		"soldier": [[Vector3(0, 1.15, -1.45), Vector3(0, 0.75, -0.2), 50], [Vector3(0.0, 1.2, -0.95), Vector3(0, 1.17, -0.25), 28], [Vector3(-1.0, 1.2, -1.0), Vector3(0, 0.75, -0.2), 50], [Vector3(-0.35, 1.2, -0.75), Vector3(0, 1.17, -0.25), 28]],
		"driver": [[Vector3(0.5, 1.3, 1.6), Vector3(0, 0.8, 0), 50], [Vector3(-1.2, 1.2, -1.2), Vector3(0, 0.8, 0), 50]],
		"horse": [[Vector3(-3.4, 1.5, -0.6), Vector3(0, 1.1, -0.4), 50], [Vector3(0.7, 2.0, 2.6), Vector3(0, 1.2, -0.4), 50]],
		"knight": [[Vector3(0, 1.18, -0.05), Vector3(0, 0.55, -0.45), 70], [Vector3(-0.9, 1.0, -1.0), Vector3(0, 0.4, -0.3), 50]],
	}[fig]
	var sheet := Image.create(960 * mini(views.size(), 2), 720 * ceili(views.size() / 2.0), false, Image.FORMAT_RGB8)
	get_window().size = Vector2i(960, 720)
	for i in views.size():
		cam.look_at_from_position(views[i][0], views[i][1])
		cam.fov = views[i][2]
		if f.head:
			f.watch(views[i][0])
		for k in 45:
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.resize(960, 720)
		sheet.blit_rect(img, Rect2i(0, 0, 960, 720), Vector2i((i % 2) * 960, (i / 2) * 720))
	sheet.save_png(out)
	get_tree().quit()
