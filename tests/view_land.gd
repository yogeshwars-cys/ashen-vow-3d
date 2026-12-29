extends Node3D
## Pictures of the land itself, without the ride. -- --view=name:x,z,up:x,z,up:fov  (map metres, up above the ground)  [--clear=metres]


func _ready() -> void:
	var shots: Array[String] = []
	var reach := 2400.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--view="):
			shots.append(a.trim_prefix("--view="))
		if a.begins_with("--clear="):
			reach = float(a.trim_prefix("--clear="))
	var sky := Atmosphere.make(&"road")
	add_child(sky)
	Atmosphere.weather(sky, 0.35, reach)
	RenderingServer.global_shader_parameter_set(&"mist_shape", Vector4(38.0, 22.0, 1.0, 0.0))
	var t0 := Time.get_ticks_msec()
	var land := Atarax.new()
	add_child(land)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--land="):  # try another shader on the ground
			land.land.shader = load(a.trim_prefix("--land="))
	var turn := deg_to_rad(land.ride.heading)
	land.stand_at(Vector3.ZERO, Vector2(sin(turn), -cos(turn)), Vector3.ZERO)
	print("LAND ready in %d ms" % (Time.get_ticks_msec() - t0))
	var cam := Camera3D.new()
	cam.far = 24000.0
	add_child(cam)
	for s in shots:
		var part := s.split(":")
		var v := func(t: String) -> Vector3:
			var p := t.split(",")
			return Vector3(float(p[0]), land.height_at(float(p[0]), float(p[1])) + float(p[2]), float(p[1])) 
		cam.fov = float(part[3])
		cam.look_at_from_position(land.transform * (v.call(part[1]) as Vector3), land.transform * (v.call(part[2]) as Vector3))
		for i in 10:
			await get_tree().process_frame
		var t := Time.get_ticks_usec()
		for i in 20:
			await get_tree().process_frame
		var ms := (Time.get_ticks_usec() - t) / 20000.0
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("logs/shots/%s.jpg" % part[0], 0.9)
		print("LAND %s %.1f ms, draws %d, tris %d" % [part[0], ms, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	get_tree().quit()
