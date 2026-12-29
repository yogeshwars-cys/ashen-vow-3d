extends Node
## Pictures of the opening ride. -- --at=8,20,30 [--turn=yaw,pitch] [--name=ride]  Run with --fixed-fps 30.


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	run.call_deferred()


func run() -> void:
	Dev.skip_intro = true
	var times := [6.0, 14.0]
	var turn: Variant = null
	var tag := "ride"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--at="):
			times = Array(a.trim_prefix("--at=").split(",")).map(func(s: String) -> float: return float(s))
		if a.begins_with("--turn="):
			var v := a.trim_prefix("--turn=").split(",")
			turn = Vector2(float(v[0]), float(v[1]))
		if a.begins_with("--name="):
			tag = a.trim_prefix("--name=")
	Game.save_path = "user://test_ride.save"
	Game.settings_path = "user://test_ride.settings"
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.name = "Main"
	get_tree().root.add_child(main)
	Game.goto_chapter(&"arrival", &"")
	while main.is_busy() or Game.player == null:
		await get_tree().process_frame
	var level: Node = Game.level
	var t0 := Time.get_ticks_msec()
	var frames := 0
	for t: float in times:
		while level.clock < t:
			await get_tree().process_frame
			frames += 1
			if turn != null:
				Game.player.yaw = turn.x
				Game.player.pitch = turn.y
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("logs/shots/%s_%02d.jpg" % [tag, int(t)], 0.9)
	print("RIDE %d frames, %.1f ms each, draws %d, tris %d, vram %d MB" % [frames, (Time.get_ticks_msec() - t0) / float(maxi(frames, 1)),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])
	get_tree().quit()
