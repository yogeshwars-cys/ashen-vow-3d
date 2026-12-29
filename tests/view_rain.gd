extends Node3D
## Counts how much of the picture is rain as time goes by, standing still and moving.


func _ready() -> void:
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color.BLACK
	add_child(we)
	var r := Rain.new()
	r.amount = 1.0
	r.tint = Color.WHITE
	add_child(r)
	var c := Camera3D.new()
	c.position = Vector3(-0.4, 1.1, 0)
	c.rotation.y = -PI / 2
	c.fov = 45
	add_child(c)
	var clock := 0.0
	for shot in 12:
		while clock < 3.0 + shot * 8.0:
			await get_tree().process_frame
			clock += get_process_delta_time()
			r.gone = minf(clock, 40.0) * 1.5
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		var lit := 0
		for x in range(0, im.get_width(), 2):
			for y in range(0, im.get_height(), 2):
				if im.get_pixel(x, y).r > 0.08:
					lit += 1
		print("RAIN t=%5.1f  %.2f%% lit" % [clock, 400.0 * lit / (im.get_width() * im.get_height())])
	get_tree().quit()
