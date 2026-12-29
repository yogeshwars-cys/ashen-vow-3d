extends Node
## Stands creatures in the open land before the camera and photographs them. -- --who=wretch:roam,wretch:crawl,naga,snake --at="x,z" [--awake] -> logs/shots/foes_N.jpg
func _ready() -> void:
	run.call_deferred()


func run() -> void:
	Dev.skip_intro = true
	Game.save_path = "user://test_foes_%d.save" % OS.get_process_id()
	Game.settings_path = Game.save_path + ".settings"
	var who := "wretch:roam,wretch:crawl,wretch:lie,wretch:feast,naga,snake"
	var at := Vector2(-352, 575)
	var tag := "a"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--who="):
			who = a.trim_prefix("--who=")
		elif a.begins_with("--at="):
			at = Vector2(float(a.trim_prefix("--at=").split(",")[0]), float(a.split(",")[1]))
		elif a.begins_with("--tag="):
			tag = a.trim_prefix("--tag=")
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.name = "Main"
	get_tree().root.add_child(main)
	Game.goto_chapter(&"outskirts", &"basetone")
	while main.is_busy() or Game.player == null:
		await get_tree().process_frame
	var p := Game.player
	p.god = true
	main.ui_layer.visible = false
	p.view.visible = false
	p.set_physics_process(false)
	var land: Atarax = Game.level.land
	p.global_position = Vector3(at.x, land.height_at(at.x, at.y) + 0.1, at.y)
	p.reset_physics_interpolation()
	var n := 0
	var all: Array = []
	var list := who.split(",")
	for w in list:
		var q := w.split(":")
		var x := at.x + (n - (list.size() - 1) * 0.5) * 1.6
		var z := at.y - 4.2 - 0.6 * (n % 2)
		all.append(EnemyBase.spawn(StringName(q[0]), Game.level, Vector3(x, land.surface_at(x, z) + 0.05, z), PI + 0.4 * (n % 3 - 1), StringName(q[1]) if q.size() > 1 else &""))
		n += 1
	p.look_toward(p.global_position + Vector3(0, 0.9, -5))
	for shot in 3:
		await get_tree().create_timer([0.9, 0.9, 1.3][shot]).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("res://logs/shots/foes_%s%d.jpg" % [tag, shot + 1], 0.9)
		if shot == 0:
			for e: Variant in all:
				if is_instance_valid(e):
					e.alert_now()
	get_tree().quit()
