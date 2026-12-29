extends Node
## Stands the player at places in a level and photographs what they see.
## -- --chapter=altar --at="x,y,z>x,y,z;..." [--clean]

func _ready() -> void:
	run.call_deferred()


func run() -> void:
	Dev.skip_intro = true
	Game.save_path = "user://test_view_%d.save" % OS.get_process_id()  # never the player's own
	Game.settings_path = Game.save_path + ".settings"
	var id := "outskirts"
	var spots := ""
	var clean := false
	var tag := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--where="):
			id = a.trim_prefix("--where=")
		elif a.begins_with("--at="):
			spots = a.trim_prefix("--at=")
		elif a.begins_with("--tag="):
			tag = a.trim_prefix("--tag=")
		elif a == "--clean":
			clean = true
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.name = "Main"
	get_tree().root.add_child(main)
	Game.checkpoint = &""
	Game.goto_chapter(StringName(id), &"")
	while main.is_busy() or Game.player == null:
		await get_tree().process_frame
	var p := Game.player
	p.god = true
	main.ui_layer.visible = not clean
	p.view.visible = not clean
	await get_tree().create_timer(0.2).timeout
	var n := 0
	for s in spots.split(";"):
		var two := s.split(">")
		p.lock(false)
		p.sink = 0.0
		p.lean = 0.0
		p.set_physics_process(false)
		p.global_position = vec(two[0])
		p.reset_physics_interpolation()
		p.look_toward(vec(two[1]))
		for k in 24:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		n += 1
		if OS.get_cmdline_user_args().has("--map"):
			main.ui_layer.open_map()
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
		if OS.get_cmdline_user_args().has("--fps"):
			await measure("%s spot %d" % [id, n])
			continue
		get_viewport().get_texture().get_image().save_jpg("res://logs/shots/at_%s_%s%d.jpg" % [id, tag, n], 0.9)
	if FileAccess.file_exists(Game.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	get_tree().quit()


func measure(what: String) -> void:
	await get_tree().create_timer(0.8).timeout
	var worst := 0.0
	var frames := 0
	var t0 := Time.get_ticks_usec()
	var last := t0
	while last - t0 < 1600000:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
		frames += 1
	print("FPS %s: %.0f, slowest frame %.1f ms, draws %d, vram %d MB, gpu %.1f ms, cpu %.1f + physics %.1f ms, tris %.1f M" % [what, frames * 1000000.0 / (last - t0), worst, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576, RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6])


func vec(s: String) -> Vector3:
	var f := s.split_floats(",")
	if Game.level and Game.level.get(&"land") is Atarax and not OS.get_cmdline_user_args().has("--sea"):  # heights above the ground there
		f[1] += Game.level.land.height_at(f[0], f[2])
	return Vector3(f[0], f[1], f[2])
