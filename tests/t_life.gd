extends Node
## Death, respawn, falling, saving and continuing in the real game.

var fails := 0


func check(what: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + what + "  " + info)
	if not ok:
		fails += 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	run.call_deferred()


func settle(main: Node) -> void:
	await get_tree().physics_frame
	while main.is_busy() or Game.player == null:
		await get_tree().process_frame
	for i in 20:
		await get_tree().physics_frame


func run() -> void:
	Dev.skip_intro = true
	Game.save_path = "user://test_%d.save" % OS.get_process_id()
	Game.settings_path = Game.save_path + ".settings"
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.name = "Main"
	get_tree().root.add_child(main)
	Game.set_flag(&"has_greatsword")
	Game.goto_chapter(&"nave", &"")
	await settle(main)
	check("found blades are carried", Game.player.weapons.has(&"greatsword") and not Game.player.weapons.has(&"rapier"))
	Game.player.teleport(Transform3D(Basis.IDENTITY, Vector3(0, 0.1, -11.4)))
	Game.player.flasks = 0
	for i in 20:
		await get_tree().physics_frame
	check("the kneeling desk saves and refills", Game.checkpoint == &"nave" and Game.player.flasks == 3, str(Game.checkpoint))
	var first := Game.player
	var hit := HitInfo.new()
	hit.damage = 999.0
	hit.parryable = false
	first.take_hit(hit)
	check("a killing blow kills", first.dead)
	for i in 60 * 8:
		await get_tree().physics_frame
		if is_instance_valid(Game.player) and Game.player != first:
			break
	await settle(main)
	var at: Vector3 = Game.player.global_position
	check("the knight wakes at the last desk", not Game.player.dead and Game.player.health == 100.0 and at.distance_to(Vector3(0, 0, -11.6)) < 1.0, str(at))
	check("time runs normally again", is_equal_approx(Engine.time_scale, 1.0))
	first = Game.player
	first.global_position = Vector3(40, -90, 0)
	for i in 60 * 8:
		await get_tree().physics_frame
		if is_instance_valid(Game.player) and Game.player != first:
			break
	await settle(main)
	check("falling out of the world is survivable", Game.player.global_position.y > -1.0)
	Game.flags.clear()
	Game.notes.clear()
	Game.chapter = &""
	Game.checkpoint = &""
	check("continue reads the save", Game.continue_game() and Game.chapter == &"nave" and Game.checkpoint == &"nave" and Game.has_flag(&"has_greatsword"))
	await settle(main)
	check("continue puts the knight at the desk", Game.player.global_position.distance_to(Vector3(0, 0, -11.6)) < 1.0)
	if FileAccess.file_exists(Game.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	print("DONE fails=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)
