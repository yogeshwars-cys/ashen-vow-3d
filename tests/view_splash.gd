extends Node
## Splashes on the swamp, big and small, at four moments. -> logs/shots/splash_*.jpg


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	Dev.skip_intro = true
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(main)
	Game.goto_chapter(&"outskirts", &"swamp")
	while main.is_busy() or Game.player == null:
		await get_tree().process_frame
	var land: Atarax = Game.level.land
	var c := Vector3(land.swamp.x, land.swamp.y, land.swamp.z)
	var p := Game.player
	p.god = true
	p.lock(false)
	p.global_position = Game.level.ground(c.x - 9.0, c.z + 10.0, 0.1)
	p.look_toward(c + Vector3(0, 0.6, 0))
	for k in 60:
		await get_tree().physics_frame
	var way := ((c - p.global_position) * Vector3(1, 0, 1)).normalized()
	var side := Vector3(-way.z, 0, way.x)
	for round_ in 2:
		if round_ == 0:
			Splash.up(Game.level, p.global_position + way * 5.0 - side * 2.0, 1.5)
			Splash.up(Game.level, p.global_position + way * 5.5 + side * 2.2, 0.9)
		else:
			Splash.up(Game.level, p.global_position + way * 2.2, 1.5)
		var t := 0.0
		for at: float in [0.09, 0.22, 0.42, 0.7]:
			while t < at:
				await get_tree().process_frame
				t += get_process_delta_time()
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("res://logs/shots/splash_%d_%02d.jpg" % [round_, int(at * 100)], 0.92)
		for k in 120:
			await get_tree().physics_frame
	var calm := await _worst(c, p, 0)
	var busy := await _worst(c, p, 10)
	print("COST mean/worst frame: calm %.1f / %.1f ms, ten splashes as in a sweep %.1f / %.1f ms" % [calm.x, calm.y, busy.x, busy.y])
	get_tree().quit()


func _worst(c: Vector3, p: Node3D, many: int) -> Vector2:
	var t := 0.0
	var n := 0
	var worst := 0.0
	var put := 0
	while t < 2.0:
		var was := Time.get_ticks_usec()
		if put < many and t > put * 0.085:
			Splash.up(Game.level, p.global_position.lerp(c, 0.3) + Vector3(put * 0.6 - 3.0, 0, 0), 0.65)
			put += 1
		await get_tree().process_frame
		var d := (Time.get_ticks_usec() - was) / 1000.0
		t += d / 1000.0
		n += 1
		worst = maxf(worst, d)
	return Vector2(t * 1000.0 / n, worst)
