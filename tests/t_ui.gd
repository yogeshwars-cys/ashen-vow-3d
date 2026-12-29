extends Node
## Drives the real main scene's interface. -- --look saves a picture of each screen; run with --resolution WxH.

var fails := 0
var look := false
var ui: UiRoot
var backup := {}


func check(what: String, ok: bool, info: String = "") -> void:
	print(("PASS " if ok else "FAIL ") + what + ("  " + info if info != "" else ""))
	if not ok:
		fails += 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	look = OS.get_cmdline_user_args().has("--look")
	Game.save_path = "user://test_%d.save" % OS.get_process_id()
	Game.settings_path = Game.save_path + ".settings"
	for p in [Game.save_path, Game.settings_path]:
		backup[p] = FileAccess.get_file_as_bytes(p) if FileAccess.file_exists(p) else null
	run.call_deferred()


func run() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.name = "Main"
	get_tree().root.add_child(main)
	await wait(1.5)
	ui = get_tree().root.find_children("*", "UiRoot", true, false)[0]
	check("the title opens first", ui.screen == &"title")
	await shot("title")
	ui._open_settings(&"title")
	await wait(0.3)
	await shot("settings")
	var old: float = Game.settings.fov
	ui.set_option("fov", 101.0)
	Game.settings.fov = 80.0
	Game.load_settings()
	check("settings are kept on disk", is_equal_approx(float(Game.settings.fov), 101.0), str(Game.settings.fov))
	ui.set_option("fov", old)
	ui._close_settings()
	check("back returns to the title", ui.screen == &"title")
	Game.new_game()
	await wait(4.5)
	check("a new vow starts play", ui.screen == &"" and is_instance_valid(Game.player), str(ui.screen))
	await shot("card")
	var p: Node = Game.player
	if is_instance_valid(p) and p.has_signal(&"hurt"):
		p.health = 55.0
		p.hurt.emit(20.0, Vector3(1, 0, 0))
	Game.boss_started.emit("The Hanging Choir")
	Game.boss_health.emit(0.7)
	Game.said.emit(&"voice", "There you are. I was beginning to think you had found something better to do.", 4.0)
	Game.prompt.emit("E   Kneel")
	await wait(0.5)
	await shot("hud")
	Game.said.emit(&"none", "", 0.0)
	Game.prompt.emit("")
	Game.boss_ended.emit()
	ui.pause()
	await wait(0.3)
	check("escape pauses", get_tree().paused and ui.screen == &"pause")
	await shot("pause")
	ui._resume()
	check("return unpauses", not get_tree().paused and ui.screen == &"")
	ui.open_note(StoryData.NOTES.keys()[0])
	await wait(0.6)
	check("a page opens", ui.screen == &"note")
	await shot("note")
	ui._close_note()
	Game.player_died.emit()
	await wait(2.0)
	await shot("death")
	ui._death.visible = false
	for id in [&"forty_first", &"ashen"]:
		Game.ending_started.emit(id)
		await wait(6.0 if look else 0.5)
		check("ending %s shows" % id, ui.screen == &"ending")
		await shot("ending_%s" % id)
		ui._skip = true
		await wait(0.4)
		check("ending %s reaches the credits" % id, ui.screen == &"credits", str(ui.screen))
		if id == &"ashen":
			await wait(1.8)
			await shot("credits")
		ui._skip = true
		await wait(0.5)
		check("credits return to the title", ui.screen == &"title", str(ui.screen))
	for f in backup:
		if backup[f] == null:
			if FileAccess.file_exists(f):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
		else:
			FileAccess.open(f, FileAccess.WRITE).store_buffer(backup[f])
	print("DONE fails=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)


func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func shot(id: String) -> void:
	if not look:
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://logs/shots/ui%d_%s.png" % [img.get_height(), id])
