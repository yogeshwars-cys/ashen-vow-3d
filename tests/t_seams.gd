extends Node
## Runs through the open land at a knight's running speed and looks for a frame that differs from the last far more than its
## neighbours do: something popped. -- [--from=x,z] [--road=name] [--metres=n]   With --fixed-fps 30.

const STEP := 7.6 / 30.0


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	Dev.skip_intro = true
	var road := "crossing"
	var metres := 330.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--road="):
			road = a.trim_prefix("--road=")
		if a.begins_with("--metres="):
			metres = float(a.trim_prefix("--metres="))
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.name = "Main"
	get_tree().root.add_child(main)
	Game.goto_chapter(&"outskirts", &"")
	while main.is_busy() or Game.player == null:
		await get_tree().process_frame
	var p := Game.player
	var level: Node = Game.level
	main.ui_layer.visible = false
	p.view.visible = false
	p.god = true
	p.set_physics_process(false)
	p.set_process(false)
	level._rain.visible = false
	for c: Dictionary in level.camps:
		Game.flags[StringName("camp_" + c.id)] = true
	var cam := Camera3D.new()
	cam.fov = 75.0
	cam.far = 24000.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	level.add_child(cam)
	cam.make_current()
	var pts: Array[Vector3] = level.road_points(road)
	var leg := 0
	var done := 0.0
	var at := pts[0]
	var eye := at + Vector3(0, 1.7, 0)
	var ahead := (pts[1] - pts[0]).normalized()
	var was: PackedByteArray
	var diffs: Array[float] = []
	var tiles: Array[float] = []
	var spots: Array[Vector3] = []
	var keep: Array[Image] = []
	while done < metres and leg < pts.size() - 1:
		var to := pts[leg + 1]
		if Vector2(at.x - to.x, at.z - to.z).length() < STEP * 1.5:
			leg += 1
			continue
		at = at.move_toward(to, STEP)
		at.y = level.land.height_at(at.x, at.z)
		eye = eye.lerp(at + Vector3(0, 1.7, 0), 0.2)
		eye.x = at.x
		eye.z = at.z
		ahead = ahead.lerp((to - at).normalized() * Vector3(1, 0, 1), 0.04).normalized()
		cam.look_at_from_position(eye, eye + ahead)
		p.global_position = at
		done += STEP
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.resize(96, 54, Image.INTERPOLATE_LANCZOS)
		im.convert(Image.FORMAT_L8)
		var now := im.get_data()
		if was.size() > 0:
			var sum := 0.0
			var worst := 0.0
			for ty in 6:
				for tx in 8:
					var s := 0.0
					for y in 9:
						for x in 12:
							var i := (ty * 9 + y) * 96 + tx * 12 + x
							s += absf(now[i] - was[i])
					sum += s
					worst = maxf(worst, s / 108.0)
			diffs.append(sum / 5184.0)
			tiles.append(worst)
			spots.append(at)
		was = now
	# a pop stands out against the half second around it
	var pops := 0
	for i in range(20, tiles.size() - 8):
		var around := tiles.slice(i - 8, i) + tiles.slice(i + 1, i + 9)
		around.sort()
		if tiles[i] > around[8] * 2.5 + 2.0 and not level.beams.values().any(func(b: Node3D) -> bool: return b.global_position.distance_to(spots[i]) < 6.0):  # the road runs through a ward
			pops += 1
			print("POP %.1f against %.1f at %s" % [tiles[i], around[8], spots[i].snappedf(1)])
	print("SEAMS %s: %d frames over %d m, mean change %.2f of 255, %d jumps" % [road, diffs.size(), int(done), diffs.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / maxi(diffs.size(), 1), pops])
	print("%s seams" % ("PASS" if pops == 0 else "FAIL"))
	get_tree().quit()
