extends Node3D
## Windowed look at the hands, swings and blade mode in a lit room. Saves logs/shots/player_*.png
## -- --part=swings|blade

var p: Player


func _ready() -> void:
	var part := "swings"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = a.trim_prefix("--part=")
	add_child(Atmosphere.make(&"nave"))
	add_child(Kit.floor_slab(Vector3.ZERO, Vector3(14, 0.4, 14), 0.0, &"stone"))
	add_child(Kit.wall(Vector3(0, 0, -5), 12, 6, 0.6, 0.0, 3))
	add_child(Kit.column_cluster(Vector3(2.4, 0, -3.4), 6.0, 0.0, 2))
	var l := OmniLight3D.new()
	l.position = Vector3(-1.5, 2.6, -0.5)
	l.light_color = Color(1.0, 0.72, 0.42)
	l.light_energy = 3.0
	l.omni_range = 11
	l.shadow_enabled = true
	add_child(l)
	Game.level = self
	p = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	p.position = Vector3(0, 0.1, 0)
	p.god = true
	Game.player = p
	add_child(p)
	var dummy := Sliceable.new()
	dummy.cap_kind = "flesh"
	dummy.burst = &"blood"
	dummy.add_child(Assets.model("penitent"))
	var body := StaticBody3D.new()
	body.collision_layer = Layers.mask(Layers.SLICEABLE) | Layers.mask(Layers.WORLD)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.height = 2.2
	cap.radius = 0.4
	cs.shape = cap
	cs.position.y = 1.1
	body.add_child(cs)
	dummy.add_child(body)
	dummy.position = Vector3(-0.1, 0, -2.3)
	dummy.rotation.y = PI
	add_child(dummy)
	await _wait(0.8)
	await _snap("res://logs/shots/player_%s_idle.png" % part)
	if part == "swings":
		for w: StringName in WeaponData.ORDER:
			p.equip(w)
			await _wait(0.7)
			await _snap("res://logs/shots/player_%s_idle.png" % w)
			var data := WeaponData.of(w)
			for i in 3:
				var stroke: Vector2 = [Vector2(-1, 0), Vector2(1, -1), Vector2(0, -1)][i]
				p.stamina = 100
				p._start_swing(stroke.normalized())
				await _wait(data.startup + data.active * [0.55, 0.55, 0.9][i])
				await _snap("res://logs/shots/player_%s_%d.png" % [w, i])
				await _wait(0.9)
	else:
		Input.action_press(&"blade_mode")
		await _real(0.35)
		for i in 3:
			p.blade_stroke = [Vector2(1, 0.12), Vector2(-0.7, -0.7), Vector2(0.15, -1)][i].normalized()
			await _real(0.35)
			await _snap("res://logs/shots/player_blade_%d.png" % i)
			p._blade_cut(p.blade_stroke)
			await _real(0.05)
			await _snap("res://logs/shots/player_blade_cut_%d.png" % i)
			await _real(0.5)
			await _snap("res://logs/shots/player_blade_after_%d.png" % i)
		Input.action_release(&"blade_mode")
	print("fps ", Performance.get_monitor(Performance.TIME_FPS))
	get_tree().quit()


func _snap(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _real(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
