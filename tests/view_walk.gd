extends Node3D
## Pictures from the feet of someone standing in the land, or flying over it, with bodies and small things, but nobody in it.
## -- --view=name:x,z,up:x,z,up:fov ... [--clear=metres] [--gloom=0..1] [--solid]


func _ready() -> void:
	var shots: Array[String] = []
	var reach := 2400.0
	var gloom := 0.6
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--view="):
			shots.append(a.trim_prefix("--view="))
		if a.begins_with("--clear="):
			reach = float(a.trim_prefix("--clear="))
		if a.begins_with("--gloom="):
			gloom = float(a.trim_prefix("--gloom="))
	var sky := Atmosphere.make(&"land")
	add_child(sky)
	Atmosphere.weather(sky, gloom, reach)
	RenderingServer.global_shader_parameter_set(&"mist_shape", Vector4(38.0, 22.0, 1.0, 0.0))
	var t0 := Time.get_ticks_msec()
	var land := Atarax.new(true)
	add_child(land)
	var t1 := Time.get_ticks_msec()
	if OS.get_cmdline_user_args().has("--solid"):
		land.harden()
	var under := Underfoot.new(land)
	add_child(under)
	land.stand_at(Vector3.ZERO, Vector2(0, -1), Vector3.ZERO)
	print("LAND ready in %d ms, bodies %d ms" % [t1 - t0, Time.get_ticks_msec() - t1])
	var cam := Camera3D.new()
	cam.far = 24000.0
	add_child(cam)
	Quality.apply(get_tree())
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	for s in shots:
		var part := s.split(":")
		var v := func(t: String) -> Vector3:
			var p := t.split(",")
			return Vector3(float(p[0]), land.height_at(float(p[0]), float(p[1])) + float(p[2]), float(p[1]))
		cam.fov = float(part[3])
		cam.look_at_from_position(v.call(part[1]), v.call(part[2]))
		for i in 24:
			await get_tree().process_frame
		var gpu := 0.0
		for i in 16:
			await get_tree().process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()) / 16.0
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("res://logs/shots/%s.jpg" % part[0], 0.92)
		print("LAND %s gpu %.1f ms, draws %d, tris %d, vram %d MB" % [part[0], gpu, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])
		if OS.get_cmdline_user_args().has("--cost"):
			await costs()
	get_tree().quit()


func gpu_now(n := 14) -> float:
	for i in 5:
		await get_tree().process_frame
	var all: Array[float] = []
	for i in n:
		await get_tree().process_frame
		all.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	all.sort()
	return all[n / 2]


## What each shader and effect costs here.
func costs() -> void:
	var by := {}
	for g: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		var m := g.material_override as ShaderMaterial
		if m and g.visible:
			var n := m.shader.resource_path.get_file() + (" near" if g is MultiMeshInstance3D and g.visibility_range_end > 0.0 else "") + (" %d" % g.multimesh.instance_count if g.get_parent() is Underfoot else "")
			by.get_or_add(n, []).append(g)
	var whole := await gpu_now(30)
	print("COST everything %.2f" % whole)
	for n: String in by:
		for g: GeometryInstance3D in by[n]:
			g.visible = false
		set_process(false)
		print("COST %5.2f  %s (%d)" % [whole - await gpu_now(), n, by[n].size()])
		for g: GeometryInstance3D in by[n]:
			g.visible = true
	var env: Environment = (find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	for p in ["ssao_enabled", "volumetric_fog_enabled", "glow_enabled"]:
		env.set(p, false)
		print("COST %5.2f  %s" % [whole - await gpu_now(), p])
		env.set(p, true)
	for l: Light3D in find_children("*", "Light3D", true, false):
		if l.shadow_enabled:
			l.shadow_enabled = false
			print("COST %5.2f  shadow" % (whole - await gpu_now()))
			l.shadow_enabled = true
