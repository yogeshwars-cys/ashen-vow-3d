## Command-line boot, autopilot, screenshots, and a perf line every five seconds.
extends Node

var god := false
var skip_intro := false
var perf := false

var _quit_after := -1.0
var _quit_left := -1.0
var _shots: Array = []
var _clock := 0.0
var _chapter := &""
var _checkpoint := &""
var _auto_path := ""
var _commands: Array = []
var _index := 0
var _frame := 0
var _running := false
var _seen := -1
var _waiting := false
var _wait_flag := &""
var _mouse := Vector2(960, 540)
var _stroke_left := 0
var _stroke_step := Vector2.ZERO
var _held: Array[String] = []
var _tap_release: Array = []
var _perf_t := 0.0
var _perf_samples: Array[float] = []


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -128
	process_physics_priority = -128


func _ready() -> void:
	_parse_args(OS.get_cmdline_user_args())
	if god:
		Game.set_flag(&"god", true)
	call_deferred("_boot")


func _physics_process(_delta: float) -> void:
	_tick_auto()


func _process(delta: float) -> void:
	_tick_auto()
	_tick_clock(delta)


func run_file(path: String) -> void:
	stop()
	var text := _read_text(path)
	if text == "":
		push_warning("Autopilot file missing: %s" % path)
		return
	var cursor := 0
	for raw_line in text.split("\n"):
		var line := raw_line.strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		var parts := line.split(" ", false)
		if parts.size() < 2:
			continue
		var when := parts[0]
		var at := 0
		if when.begins_with("+"):
			cursor += int(when.substr(1))
			at = cursor
		else:
			at = int(when)
			cursor = at
		_commands.append({
			"frame": at,
			"verb": parts[1],
			"args": parts.slice(2),
		})
	_frame = 0
	_index = 0
	_running = not _commands.is_empty()


func stop() -> void:
	_running = false
	_commands.clear()
	_index = 0
	_frame = 0
	_waiting = false
	_wait_flag = &""
	_stroke_left = 0
	_stroke_step = Vector2.ZERO
	_tap_release.clear()
	for action_name in _held.duplicate():
		_set_action(action_name, false)
	_held.clear()


func capture(path: String) -> bool:
	if DisplayServer.get_name() == "headless" or OS.has_feature("headless"):
		return false
	var vp := get_viewport()
	if vp == null:
		return false
	var tex := vp.get_texture()
	if tex == null:
		return false
	var image := tex.get_image()
	if image == null or image.is_empty():
		return false
	var abs_path := _absolute(path)
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	return image.save_png(abs_path) == OK


func low_fps(samples: Array) -> float:
	if samples.is_empty():
		return 0.0
	var copy: Array = samples.duplicate()
	copy.sort()
	return float(copy[low_index(copy.size())])


func low_index(count: int) -> int:
	if count <= 1:
		return 0
	return clampi(int(floor(float(count) * 0.01)), 0, count - 1)


func _boot() -> void:
	if _auto_path != "":
		run_file(_auto_path)
	if _chapter != &"":
		Game.goto_chapter(_chapter, _checkpoint)
	elif skip_intro:
		Game.new_game()
	if _quit_after >= 0.0:
		_quit_left = _quit_after


func _parse_args(args: PackedStringArray) -> void:
	for arg in args:
		if arg.begins_with("--chapter="):
			_chapter = StringName(arg.trim_prefix("--chapter="))
		elif arg.begins_with("--checkpoint="):
			_checkpoint = StringName(arg.trim_prefix("--checkpoint="))
		elif arg.begins_with("--autopilot="):
			_auto_path = arg.trim_prefix("--autopilot=")
		elif arg.begins_with("--shot="):
			var rest := arg.trim_prefix("--shot=")
			var at_mark := rest.rfind("@")
			var png := rest
			var sec := 0.0
			if at_mark >= 0:
				png = rest.substr(0, at_mark)
				sec = float(rest.substr(at_mark + 1))
			_shots.append({"path": png, "at": sec, "done": false})
		elif arg.begins_with("--quit-after="):
			_quit_after = float(arg.trim_prefix("--quit-after="))
		elif arg == "--god":
			god = true
		elif arg == "--skip-intro":
			skip_intro = true
		elif arg == "--perf":
			perf = true


func _tick_auto() -> void:
	var frame_i := Engine.get_process_frames()
	if frame_i == _seen:
		return
	_seen = frame_i
	if not _running:
		return
	# The frame clock pauses on waitfor so a later +n stays relative to the wait.
	if _waiting and not Game.has_flag(_wait_flag):
		return
	_waiting = false
	_frame += 1
	_pump()


func _pump() -> void:
	var still: Array = []
	for item in _tap_release:
		if int(item["frame"]) <= _frame:
			_set_action(str(item["action"]), false)
		else:
			still.append(item)
	_tap_release = still
	while _index < _commands.size():
		var cmd: Dictionary = _commands[_index]
		if int(cmd["frame"]) > _frame:
			break
		_index += 1
		if not _exec(cmd):
			break
	if _stroke_left > 0:
		_emit_look(_stroke_step.x, _stroke_step.y)
		_stroke_left -= 1


func _exec(cmd: Dictionary) -> bool:
	var verb := str(cmd["verb"])
	var args: PackedStringArray = PackedStringArray(cmd["args"])
	match verb:
		"press":
			if args.size() >= 1:
				_set_action(args[0], true)
		"release":
			if args.size() >= 1:
				_set_action(args[0], false)
		"tap":
			if args.size() >= 1:
				_set_action(args[0], true)
				_tap_release.append({"frame": _frame + 1, "action": args[0]})
		"look":
			if args.size() >= 2:
				_emit_look(float(args[0]), float(args[1]))
		"stroke":
			if args.size() >= 3:
				var frames := maxi(int(float(args[2])), 1)
				_stroke_step = Vector2(float(args[0]), float(args[1])) / float(frames)
				_stroke_left = frames
		"teleport":
			_teleport(args)
		"face":
			_face(args)
		"shot":
			if args.size() >= 1:
				capture(args[0])
		"waitfor":
			if args.size() >= 1:
				_wait_flag = StringName(args[0])
				if not Game.has_flag(_wait_flag):
					_waiting = true
					return false
		"print":
			_print_expr(args)
		"quit":
			get_tree().quit(0)
		_:
			push_warning("Unknown autopilot verb: %s" % verb)
	return true


func _set_action(action_name: String, pressed: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action_name
	ev.pressed = pressed
	ev.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	if pressed:
		if not _held.has(action_name):
			_held.append(action_name)
	else:
		_held.erase(action_name)


func _emit_look(dx: float, dy: float) -> void:
	var ev := InputEventMouseMotion.new()
	var relative := Vector2(dx, dy)
	ev.relative = relative
	ev.velocity = relative * 60.0
	if "screen_relative" in ev:
		ev.screen_relative = relative
		ev.screen_velocity = ev.velocity
	_mouse += relative
	ev.position = _mouse
	ev.global_position = _mouse
	ev.button_mask = Input.get_mouse_button_mask()
	# Local coords skip the canvas inverse. parse_input_event scales relative
	# by that inverse (a headless window against the 1920 viewport was 30x).
	var vp := get_viewport()
	if vp != null:
		vp.push_input(ev, true)


func _teleport(args: PackedStringArray) -> void:
	if args.size() < 3 or Game.player == null or not is_instance_valid(Game.player):
		return
	Game.player.global_position = Vector3(float(args[0]), float(args[1]), float(args[2]))
	Game.player.reset_physics_interpolation()


func _face(args: PackedStringArray) -> void:
	if Game.player == null or not is_instance_valid(Game.player):
		return
	var target := Vector3.ZERO
	if args.size() >= 3:
		target = Vector3(float(args[0]), float(args[1]), float(args[2]))
	elif args.size() == 1:
		var node := get_tree().root.get_node_or_null(args[0])
		if node == null and Game.level != null:
			node = Game.level.get_node_or_null(NodePath(args[0]))
		if node == null:
			node = get_tree().root.find_child(args[0], true, false)
		if node is Node3D:
			target = (node as Node3D).global_position
		else:
			return
	else:
		return
	if Game.player.global_position.distance_squared_to(target) < 0.0001:
		return
	if Game.player.has_method(&"look_toward"):
		Game.player.look_toward(target, 0.0)
		return
	Game.player.look_at(target, Vector3.UP)


func _print_expr(args: PackedStringArray) -> void:
	var code := " ".join(args)
	var expr := Expression.new()
	if expr.parse(code) != OK:
		print(code)
		return
	var result: Variant = expr.execute([], Game, false)
	if expr.has_execute_failed():
		print(code)
	else:
		print(result)


func _tick_clock(delta: float) -> void:
	var real := TimeFx.real_delta(delta)
	_clock += real
	for shot in _shots:
		if bool(shot["done"]):
			continue
		if _clock >= float(shot["at"]):
			capture(str(shot["path"]))
			shot["done"] = true
	if _quit_left >= 0.0:
		_quit_left -= real
		if _quit_left <= 0.0:
			_quit_left = -1.0
			get_tree().quit(0)
	if perf:
		_perf_tick(real)


func _perf_tick(real: float) -> void:
	_perf_samples.append(1.0 / maxf(real, 0.0001))
	_perf_t += real
	if _perf_t < 5.0:
		return
	var avg := 0.0
	for sample in _perf_samples:
		avg += sample
	avg /= float(_perf_samples.size())
	var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var vram := int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
	print("PERF avg %.1f 1%% low %.1f draws %d vram %d" % [avg, low_fps(_perf_samples), draws, vram])
	_perf_t = 0.0
	_perf_samples.clear()


func _read_text(path: String) -> String:
	var candidates: Array[String] = [path]
	if not path.begins_with("res://") and not path.begins_with("user://") and not path.is_absolute_path():
		candidates.append("res://".path_join(path))
		candidates.append("user://".path_join(path))
	for candidate in candidates:
		if not FileAccess.file_exists(candidate):
			continue
		var file := FileAccess.open(candidate, FileAccess.READ)
		if file == null:
			continue
		var text := file.get_as_text()
		file.close()
		return text
	return ""


func _absolute(path: String) -> String:
	if path.begins_with("res://") or path.begins_with("user://"):
		return ProjectSettings.globalize_path(path)
	if path.is_absolute_path():
		return path
	return ProjectSettings.globalize_path("res://".path_join(path))
