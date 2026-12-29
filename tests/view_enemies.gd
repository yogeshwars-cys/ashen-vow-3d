extends Node3D
## Renders each kind in its key poses from the player's distance. logs/shots/enemies_<kind>.png is a strip.


func _ready() -> void:
	add_child(Atmosphere.make(&"nave"))
	add_child(Kit.floor_slab(Vector3.ZERO, Vector3(16, 0.4, 16), 0.0, &"stone"))
	add_child(Kit.wall(Vector3(0, 0, -5), 14, 6, 0.6, 0.0, 3))
	for x in [-2.5, 2.5]:
		var l := OmniLight3D.new()
		l.position = Vector3(x, 2.8, 1.5)
		l.light_color = Color(1.0, 0.76, 0.5)
		l.light_energy = 3.4
		l.omni_range = 11
		l.shadow_enabled = true
		add_child(l)
	Game.level = self
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.64, 3.6)
	cam.fov = 40
	add_child(cam)
	cam.make_current()
	cam.look_at(Vector3(0, 1.1, 0))
	for kind: StringName in [&"acolyte", &"penitent", &"cantor"]:
		var shots: Array[Image] = []
		var probe := EnemyBase.spawn(kind, self, Vector3(0, 0, -30), 0)
		var n := probe.attacks.size()
		probe.queue_free()
		var poses: Array = ["ready"]
		for i in n:
			poses.append_array(["w%d" % i, "h%d" % i])
		poses.append_array(["broken", "walk", "cut"])
		for what: String in poses:
			var e := EnemyBase.spawn(kind, self, Vector3.ZERO, PI + 0.35)
			await get_tree().process_frame
			e.set_physics_process(false)
			if what == "ready" or what == "cut" or what == "walk":
				e.animator.target = e.ready_pose
			elif what == "broken":
				e._enter(&"broken")
				e._heart_tick(0.5)
			else:
				var a: Dictionary = e.attacks[int(what[1])]
				e.animator.target = a.wind_pose if what[0] == "w" else a.hit_pose
			if what == "walk":
				e.animator.walk_amount = 1.0
			for i in 40:
				if what == "walk":
					e.animator.step(0.02)
				e.animator.update(0.033)
			await get_tree().process_frame
			if what == "cut":
				var c := BladeCut.new()
				c.plane = Plane(Vector3(0.5, 1, 0).normalized(), e.center())
				c.stroke = Vector2(1, -0.5)
				e._come_apart(c)
				await get_tree().create_timer(0.22).timeout
			for i in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img = img.get_region(Rect2i(img.get_width() / 2 - img.get_height() / 3, 0, img.get_height() * 2 / 3, img.get_height()))
			img.resize(300, 450)
			shots.append(img)
			if is_instance_valid(e):
				e.queue_free()
			for r in Slicer.pieces():
				r.queue_free()
			await get_tree().process_frame
		var strip := Image.create(300 * shots.size(), 450, false, shots[0].get_format())
		for i in shots.size():
			strip.blit_rect(shots[i], Rect2i(0, 0, 300, 450), Vector2i(i * 300, 0))
		strip.save_png("res://logs/shots/enemies_%s.png" % kind)
	get_tree().quit()
