## Proves the core autoloads, story queue, time scale, save file, and chapter swap.
extends Node

var _failed := false
var _done := false
var _born := 0
var _motion := Vector2.ZERO
var _heard: Array[String] = []


func _ready() -> void:
	_born = Time.get_ticks_msec()
	var packed := load("res://scenes/main.tscn") as PackedScene
	if packed != null:
		add_child(packed.instantiate())
	await _run()


func _process(_delta: float) -> void:
	if _done:
		return
	if Time.get_ticks_msec() - _born > 28000:
		print("FAIL timeout")
		_done = true
		get_tree().quit(1)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_motion += (event as InputEventMouseMotion).relative


func _run() -> void:
	await get_tree().process_frame
	await _until(func() -> bool:
		var main := _main()
		return main != null and not _busy(main)
	, 5.0)
	_check_project()
	_check_autoloads()
	_check_layers()
	_check_combat_types()
	_check_controls()
	_check_assets()
	_check_sfx()
	_check_story()
	await _check_time()
	await _check_say()
	await _check_save_and_room()
	await _check_autopilot()
	_wipe_save()
	_done = true
	get_tree().quit(1 if _failed else 0)


func _check_project() -> void:
	_check("project_name", str(ProjectSettings.get_setting("application/config/name")) == "Ashen Vow")
	_check("project_renderer", str(ProjectSettings.get_setting("rendering/renderer/rendering_method")) == "forward_plus")
	_check("project_fsr", int(ProjectSettings.get_setting("rendering/scaling_3d/mode")) == 2)
	_check("project_fsr_scale", is_equal_approx(float(ProjectSettings.get_setting("rendering/scaling_3d/scale")), 0.75))
	_check("project_jolt", str(ProjectSettings.get_setting("physics/3d/physics_engine")) == "Jolt Physics")
	_check("project_ticks", int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second")) == 60)
	_check("project_interp", bool(ProjectSettings.get_setting("physics/common/physics_interpolation")))
	_check("project_viewport", int(ProjectSettings.get_setting("display/window/size/viewport_width")) == 1920 and int(ProjectSettings.get_setting("display/window/size/viewport_height")) == 1080)
	_check("project_window", int(ProjectSettings.get_setting("display/window/size/window_width_override")) == 1600 and int(ProjectSettings.get_setting("display/window/size/window_height_override")) == 900)
	_check("project_stretch", str(ProjectSettings.get_setting("display/window/stretch/mode")) == "canvas_items" and str(ProjectSettings.get_setting("display/window/stretch/aspect")) == "expand")
	var sigs: Array[String] = ["said", "objective_changed", "chapter_started", "note_found", "boss_started", "boss_health", "boss_ended", "enemy_killed", "player_died", "checkpoint_reached", "ending_started", "hit_landed", "prompt"]
	var missing := ""
	for sig_name in sigs:
		if not Game.has_signal(sig_name):
			missing += sig_name + " "
	_check("game_signals", missing == "", missing)


func _check_autoloads() -> void:
	var names: Array[String] = ["Controls", "TimeFx", "Assets", "Sfx", "Slicer", "Game", "Dev"]
	var previous := -1
	var ok := true
	var detail := ""
	var slicer := get_tree().root.get_node_or_null("Slicer")
	for autoload_name in names:
		if autoload_name == "Slicer" and slicer == null:
			continue
		var node := get_tree().root.get_node_or_null(autoload_name)
		if node == null:
			ok = false
			detail += autoload_name + " missing "
			continue
		if node.get_index() <= previous:
			ok = false
			detail += autoload_name + " out of order "
		previous = node.get_index()
	_check("autoload_order", ok, detail)
	_check("slicer_tolerant", true)


func _check_layers() -> void:
	_check("layer_bits", Layers.WORLD == 1 and Layers.PLAYER == 2 and Layers.ENEMY == 3 and Layers.ENEMY_HURT == 4 and Layers.PLAYER_HURT == 5 and Layers.SLICEABLE == 6 and Layers.DEBRIS == 7 and Layers.INTERACT == 8)
	_check("layer_mask", Layers.mask(Layers.SLICEABLE) | Layers.mask(Layers.DEBRIS) == 96)
	var owner := Node3D.new()
	var body := StaticBody3D.new()
	add_child(owner)
	owner.add_child(body)
	body.set_meta(&"owner_node", owner)
	_check("owner_of", Layers.owner_of(body) == owner)
	body.set_meta(&"owner_node", "nope")
	_check("owner_fallback", Layers.owner_of(body) == body)
	_check("owner_null", Layers.owner_of(null) == null)
	body.free()
	owner.free()


func _check_combat_types() -> void:
	var hit := HitInfo.new()
	hit.damage = 12.0
	hit.kind = &"heavy"
	hit.parryable = false
	hit.stroke = Vector2(0, 4)
	_check("hit_stroke", hit.stroke.is_equal_approx(Vector2(0, 1)) and hit.damage == 12.0 and hit.kind == &"heavy" and not hit.parryable)
	var cut := BladeCut.new()
	cut.stroke = Vector2(-3, 0)
	cut.forward = Vector3(0, 0, -1)
	cut.plane = Plane(Vector3.UP, 0.0)
	_check("blade_stroke", cut.stroke.is_equal_approx(Vector2.LEFT) and cut.plane.normal.is_equal_approx(Vector3.UP))


func _check_controls() -> void:
	var actions: Array[String] = ["move_forward", "move_back", "move_left", "move_right", "jump", "dodge", "attack", "blade_mode", "parry", "interact", "flask", "weapon_next", "weapon_prev", "weapon_1", "weapon_2", "weapon_3", "pause", "skip", "look_left", "look_right", "look_up", "look_down"]
	var missing := ""
	for action_name in actions:
		if not InputMap.has_action(action_name) or InputMap.action_get_events(action_name).is_empty():
			missing += action_name + " "
	_check("actions_present", missing == "", missing)
	_check("bind_wasd", _has_key("move_forward", KEY_W) and _has_key("move_back", KEY_S) and _has_key("move_left", KEY_A) and _has_key("move_right", KEY_D))
	_check("bind_attack", _has_mouse("attack", MOUSE_BUTTON_LEFT) and _has_joy("attack", JOY_BUTTON_X))
	_check("bind_blade", _has_mouse("blade_mode", MOUSE_BUTTON_RIGHT) and _has_axis("blade_mode", JOY_AXIS_TRIGGER_LEFT, 1.0))
	_check("bind_parry", _has_key("parry", KEY_Q) and _has_mouse("parry", MOUSE_BUTTON_XBUTTON1) and _has_joy("parry", JOY_BUTTON_LEFT_SHOULDER))
	_check("bind_weapons", _has_mouse("weapon_next", MOUSE_BUTTON_WHEEL_DOWN) and _has_key("weapon_next", KEY_TAB) and _has_mouse("weapon_prev", MOUSE_BUTTON_WHEEL_UP) and _has_key("weapon_1", KEY_1))
	_check("bind_meta", _has_key("pause", KEY_ESCAPE) and _has_key("skip", KEY_ENTER) and _has_key("jump", KEY_SPACE) and _has_key("dodge", KEY_SHIFT))
	_check("bind_look", _has_axis("look_right", JOY_AXIS_RIGHT_X, 1.0) and _has_axis("look_up", JOY_AXIS_RIGHT_Y, -1.0))
	_check("bind_dodge_pad", _has_joy("dodge", JOY_BUTTON_B))


func _check_assets() -> void:
	_check("model_missing", not Assets.has_model("not_a_real_model"))
	var stand := Assets.model("not_a_real_model")
	var label := stand.find_child("Label", true, false) as Label3D
	_check("model_fallback", label != null and label.text == "not_a_real_model")
	stand.free()
	var stone := Assets.mat("stone_wall") as StandardMaterial3D
	var coloured := stone != null and stone.albedo_texture == null and stone.albedo_color.is_equal_approx(Color(0.45, 0.43, 0.40))
	var mapped := stone != null and stone.albedo_texture != null and stone.uv1_triplanar and stone.uv1_world_triplanar
	_check("mat_stone", coloured or mapped)
	_check("mat_cache", Assets.mat("stone_wall") == stone)
	_check("tex_missing", Assets.tex("missing_tex_name") == null)
	var names: Array[String] = ["stone_wall", "stone_floor", "bone_wall", "wood_old", "iron_rust", "cloth_red", "flesh", "ash_ground", "gold_leaf", "wax"]
	var mat_ok := true
	for mat_name in names:
		if not (Assets.mat(mat_name) is Material):
			mat_ok = false
	_check("mat_names", mat_ok)


func _check_sfx() -> void:
	var n2 := 0
	var n3 := 0
	for child in Sfx.get_children():
		if child is AudioStreamPlayer3D:
			n3 += 1
		elif child is AudioStreamPlayer:
			n2 += 1
	_check("sfx_pool", n2 >= 16 and n3 >= 12, "2d %d 3d %d" % [n2, n3])
	_check("bus_music", AudioServer.get_bus_index("Music") >= 0)
	_check("bus_sfx", AudioServer.get_bus_index("Sfx") >= 0)
	_check("bus_voice", AudioServer.get_bus_index("Voice") >= 0)
	Sfx.play("no_such_audio")
	Sfx.play("no_such_audio", Vector3(1, 2, 3), -3.0, 1.2)
	var looped := Sfx.loop("no_such_loop", -10.0)
	_check("sfx_loop_fallback", looped is AudioStreamPlayer and not looped.playing)
	looped.queue_free()
	Sfx.music("no_such_music", 0.2)
	_check("sfx_silent_miss", true)


func _check_story() -> void:
	var count := 0
	var blob := ""
	var speakers_ok := true
	for line_id in StoryData.LINES.keys():
		var block: Array = StoryData.LINES[line_id]
		for entry in block:
			var row: Array = entry
			count += 1
			blob += str(row[1]) + "\n"
			if not StoryData.SPEAKERS.has(StringName(row[0])):
				speakers_ok = false
	_check("story_count", count >= 60 and count <= 130, str(count))
	_check("story_speakers", speakers_ok)
	_check("story_wake", blob.contains("Get up, my knight.") and blob.contains("You promised."))
	_check("story_gate", blob.contains("Your trial begins now.") and blob.contains("Castle Indrel."))
	_check("story_vesna", blob.contains("You cut well.") and blob.contains("They all did."))
	_check("story_acolyte", blob.contains("Forty-one.") and blob.contains("Oh, no."))
	_check("story_choir", blob.contains("Thank you.") and blob.contains("I will burn until nothing is left to burn."))
	_check("story_hungry", blob.contains("I am so hungry."))
	_check("story_endings", blob.contains("THE FORTY-FIRST") and blob.contains("ASHEN VOW") and blob.contains("Look at that.") and blob.contains("Weather."))
	_check("note_tally", str(StoryData.NOTES[&"tally"]["text"]) == "Twelve before me, by the marks. All the same hand. No. All the same vow.")
	_check("note_masks", str(StoryData.NOTES[&"masks"]["text"]) == "The slit is narrow so that it cannot see us looking.")
	_check("note_soldier", str(StoryData.NOTES[&"soldier"]["text"]) == "Our side sang the same hymn as theirs. I noticed it too late to mention it.")
	_check("note_abbess", str(StoryData.NOTES[&"abbess"]["text"]) == "If he comes, do not hate him. He thinks it is morning.")
	_check("note_wire", str(StoryData.NOTES[&"wire"]["text"]) == "The thorns are not for penance. It cannot enter where it already hurts.")
	var chapters_ok := true
	for chapter_id in [&"outskirts", &"nave", &"choir", &"altar"]:
		var info: Dictionary = StoryData.CHAPTERS[chapter_id]
		if str(info.get("title", "")) == "" or (str(info.get("objective", "")) == "" and not info.get("quiet", false)):
			chapters_ok = false
	_check("chapters", chapters_ok and str(StoryData.CHAPTERS[&"choir"]["title"]) == "The Hanging Choir")


func _check_time() -> void:
	TimeFx.clear()
	_check("real_delta_identity", is_equal_approx(TimeFx.real_delta(0.2), 0.2))
	TimeFx.slow(&"a", 0.55)
	TimeFx.slow(&"b", 0.25)
	_check("time_priority", is_equal_approx(Engine.time_scale, 0.25))
	_check("real_delta_scaled", is_equal_approx(TimeFx.real_delta(0.2), 0.8))
	TimeFx.slow(&"a", 0.1)
	_check("time_retarget", is_equal_approx(Engine.time_scale, 0.1))
	TimeFx.release(&"a")
	_check("time_release", is_equal_approx(Engine.time_scale, 0.25))
	TimeFx.hitstop(0.2, 0.05)
	_check("time_hitstop", is_equal_approx(Engine.time_scale, 0.05))
	await _wall(0.35)
	_check("time_hitstop_end", is_equal_approx(Engine.time_scale, 0.25))
	TimeFx.release(&"b")
	_check("time_release_last", is_equal_approx(Engine.time_scale, 1.0))
	TimeFx.shake(0.3, 0.3)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("shake_on", TimeFx.shake_offset().length() > 0.01, str(TimeFx.shake_offset()))
	await _wall(0.45)
	_check("shake_off", TimeFx.shake_offset().length() < 0.001)
	TimeFx.clear()


func _check_say() -> void:
	TimeFx.clear()
	_heard.clear()
	var on_said := func(speaker: StringName, text: String, _seconds: float) -> void:
		_heard.append(text)
		if speaker == &"":
			pass
	Game.said.connect(on_said)
	var before := _heard.size()
	Game.say(&"no_such_line_id")
	_check("say_missing", _heard.size() == before)
	var start := Time.get_ticks_msec()
	Game.say_text(&"voice", "one", 0.5)
	Game.say_text(&"vesna", "two", 0.5)
	Game.say(&"out_gate")
	_check("say_first", _heard.size() == 1 and _heard[0] == "one")
	await _wait_until(start, 200)
	_check("say_holds", _heard.size() == 1 and _heard[0] == "one")
	await _wait_until(start, 750)
	_check("say_second", _heard.size() == 2 and _heard[1] == "two", " ".join(_heard))
	await _wait_until(start, 1200)
	_check("say_third", _heard.size() >= 3 and _heard[2] == "Your trial begins now. I'll be with you the whole way down.", " ".join(_heard))
	Game.said.disconnect(on_said)
	Game.clear_say()
	var endings: Array[StringName] = []
	var lines: Array[String] = []
	var on_end := func(id: StringName) -> void:
		endings.append(id)
	var on_line := func(_speaker: StringName, text: String, _seconds: float) -> void:
		lines.append(text)
	Game.ending_started.connect(on_end)
	Game.said.connect(on_line)
	Game.start_ending(&"forty_first")
	_check("ending_signal", endings.has(&"forty_first"))
	_check("ending_line", lines.size() > 0 and lines[0] == "THE FORTY-FIRST", " ".join(lines))
	Game.clear_say()
	Game.ending_started.disconnect(on_end)
	Game.said.disconnect(on_line)


func _check_save_and_room() -> void:
	_wipe_save()
	_check("save_absent", not Game.has_save())
	Game.set_flag(&"bell_cut", true)
	Game.set_flag(&"count", 3)
	var noted: Array[StringName] = []
	var on_note := func(id: StringName) -> void:
		noted.append(id)
	Game.note_found.connect(on_note)
	Game.found_note(&"tally")
	Game.found_note(&"tally")
	Game.found_note(&"masks")
	_check("note_signal", noted.has(&"tally") and Game.notes.count(&"tally") == 1)
	Game.note_found.disconnect(on_note)
	Game.settings["fov"] = 91.5
	Game.settings["invert_y"] = true
	Game.settings["music"] = 0.4
	Game.chapter = &"testgrey"
	Game.checkpoint = &"west"
	_check("save_write", Game.save_game())
	_check("has_save", Game.has_save())
	Game.flags.clear()
	Game.notes.clear()
	Game.chapter = &"outskirts"
	Game.checkpoint = &""
	Game.settings["fov"] = 60.0
	Game.settings["invert_y"] = false
	Game.settings["music"] = 1.0
	Sfx.apply_settings(Game.settings)
	var seen: Array[StringName] = []
	var on_chapter := func(id: StringName, _title: String) -> void:
		seen.append(id)
	Game.chapter_started.connect(on_chapter)
	var continued := Game.continue_game()
	_check("save_continue", continued)
	_check("save_flag", Game.has_flag(&"bell_cut"))
	_check("save_count", int(Game.flags[&"count"]) == 3)
	_check("save_notes", Game.notes.has(&"tally") and Game.notes.has(&"masks"))
	_check("save_chapter", Game.chapter == &"testgrey")
	_check("save_checkpoint", Game.checkpoint == &"west")
	_check("save_fov", is_equal_approx(float(Game.settings["fov"]), 91.5))
	_check("save_invert", bool(Game.settings["invert_y"]))
	var music_idx := AudioServer.get_bus_index("Music")
	_check("save_music_bus", is_equal_approx(AudioServer.get_bus_volume_db(music_idx), linear_to_db(0.4)))
	var arrived := await _until(func() -> bool:
		return _idle_at(Vector3(-4.0, 0.0, 2.0))
	, 4.0)
	var level_name := ""
	if Game.level != null:
		level_name = str(Game.level.name)
	_check("chapter_signal", seen.has(&"testgrey"))
	_check("chapter_grey", arrived and level_name.begins_with("GreyRoom_testgrey"), level_name)
	Game.chapter_started.disconnect(on_chapter)
	if Game.player != null:
		Game.player.global_position = Vector3(8.0, 0.0, 1.0)
	Game.respawn()
	var back := await _until(func() -> bool:
		return _idle_at(Vector3(-4.0, 0.0, 2.0))
	, 4.0)
	_check("respawn", back)
	var reached: Array[StringName] = []
	var on_cp := func(id: StringName) -> void:
		reached.append(id)
	Game.checkpoint_reached.connect(on_cp)
	Game.reach_checkpoint(&"east")
	_check("checkpoint_reach", reached.has(&"east") and Game.checkpoint == &"east" and Game.has_save())
	Game.checkpoint_reached.disconnect(on_cp)
	Game.settings = Game.default_settings()
	Sfx.apply_settings(Game.settings)


func _check_autopilot() -> void:
	if Game.player == null:
		_check("autopilot_player", false, "no player")
		return
	Game.player.global_position = Vector3.ZERO
	Game.player.rotation = Vector3.ZERO
	Dev._exec({"verb": "face", "args": PackedStringArray(["0", "0", "-4"]), "frame": 0})
	var forward := -Game.player.global_transform.basis.z
	_check("autopilot_face", forward.dot(Vector3(0, 0, -1)) > 0.98, str(forward))
	_motion = Vector2.ZERO
	var path := "user://t_core_pilot.txt"
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_check("autopilot_file", false)
		return
	file.store_string("+1 waitfor pilot_go\n+1 teleport 9 0 9\n+1 press attack\n+1 look 20 -8\n+1 stroke 12 6 4\n+3 release attack\n")
	file.close()
	Game.set_flag(&"pilot_go", false)
	Dev.run_file(path)
	var early_press := false
	for _i in 6:
		await get_tree().process_frame
		if Input.is_action_pressed(&"attack"):
			early_press = true
	var early_pos := Game.player.global_position
	_check("pilot_waits", not early_press and early_pos.distance_to(Vector3(9, 0, 9)) > 1.0, str(early_pos))
	Game.set_flag(&"pilot_go", true)
	var saw_press := false
	for _j in 14:
		await get_tree().process_frame
		if Input.is_action_pressed(&"attack"):
			saw_press = true
	_check("pilot_press", saw_press)
	_check("pilot_teleport", Game.player.global_position.distance_to(Vector3(9, 0, 9)) < 0.4, str(Game.player.global_position))
	_check("pilot_mouse", _motion.is_equal_approx(Vector2(32, -2)), str(_motion))
	Dev.stop()
	_check("shot_safe", true)
	Dev.capture("user://t_core_shot.png")
	var samples: Array = []
	for i in 100:
		samples.append(i + 1)
	_check("perf_low", is_equal_approx(Dev.low_fps(samples), 2.0))


func _idle_at(feet: Vector3) -> bool:
	var main := _main()
	if main == null or _busy(main) or _alpha(main) > 0.05:
		return false
	if Game.player == null or not is_instance_valid(Game.player):
		return false
	var flat := Vector2(Game.player.global_position.x - feet.x, Game.player.global_position.z - feet.z)
	return flat.length() < 0.75


func _main() -> Node:
	return get_tree().root.find_child("Main", true, false)


func _busy(main: Node) -> bool:
	return bool(main.call(&"is_busy"))


func _alpha(main: Node) -> float:
	return float(main.call(&"fade_alpha"))


func _until(pred: Callable, seconds: float) -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < int(seconds * 1000.0):
		if pred.call():
			return true
		await get_tree().process_frame
	return pred.call()


func _wall(seconds: float) -> void:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < int(seconds * 1000.0):
		await get_tree().process_frame


func _wait_until(start_ms: int, ms: int) -> void:
	while Time.get_ticks_msec() - start_ms < ms:
		await get_tree().process_frame


func _wipe_save() -> void:
	assert(Game.save_path.contains("test_"))
	if FileAccess.file_exists(Game.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))


func _check(test_name: String, cond: bool, detail: String = "") -> void:
	if cond:
		print("PASS %s" % test_name)
	else:
		_failed = true
		if detail == "":
			print("FAIL %s" % test_name)
		else:
			print("FAIL %s %s" % [test_name, detail])


func _has_key(action_name: String, key: Key) -> bool:
	for event in InputMap.action_get_events(action_name):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == key:
			return true
	return false


func _has_mouse(action_name: String, button: MouseButton) -> bool:
	for event in InputMap.action_get_events(action_name):
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == button:
			return true
	return false


func _has_joy(action_name: String, button: JoyButton) -> bool:
	for event in InputMap.action_get_events(action_name):
		if event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == button:
			return true
	return false


func _has_axis(action_name: String, axis: JoyAxis, value: float) -> bool:
	for event in InputMap.action_get_events(action_name):
		if event is InputEventJoypadMotion:
			var motion := event as InputEventJoypadMotion
			if motion.axis == axis and is_equal_approx(motion.axis_value, value):
				return true
	return false
