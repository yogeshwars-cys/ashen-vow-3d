## Run state, queued story lines, and the save file.
extends Node

signal said(speaker: StringName, text: String, seconds: float)
signal objective_changed(text: String)
signal chapter_started(id: StringName, title: String)
signal note_found(id: StringName)
signal boss_started(title: String)
signal boss_health(ratio: float)
signal boss_ended()
signal enemy_killed(enemy: Node, how: StringName)
signal player_died()
signal checkpoint_reached(id: StringName)
signal ending_started(id: StringName)
signal hit_landed(result: StringName, kind: StringName)
signal prompt(text: String)
signal place_entered(title: String)

var save_path := "user://vow3d.save"
var settings_path := "user://vow3d_settings.json"

var player: Node3D = null
var level: Node3D = null
var chapter: StringName = &""
var checkpoint: StringName = &""
var flags: Dictionary = {}
var notes: Array[StringName] = []
var settings: Dictionary = {}

var _queue: Array = []
var _saying := false
var _say_left := 0.0


func _init() -> void:
	settings = default_settings()
	for a in OS.get_cmdline_args():
		if a.contains("tests/") or a.contains("logs/tmp/"):  # a test never reads, writes or clears the player's own save
			save_path = "user://test_%d.save" % OS.get_process_id()
			settings_path = save_path + ".settings"


func _ready() -> void:
	load_settings()
	Sfx.apply_settings(settings)


func _process(delta: float) -> void:
	if not _saying:
		return
	_say_left -= TimeFx.real_delta(delta)
	if _say_left <= 0.0:
		_advance_say()


func default_settings() -> Dictionary:
	return {
		"sensitivity": 1.0,
		"fov": 96.0,
		"master": 1.0,
		"music": 0.8,
		"sfx": 1.0,
		"shake": 1.0,
		"quality": 1,
		"invert_y": false,
		"hold_blade": true,
		"subtitles": true,
		"fullscreen": false,
	}


func say(line_id: StringName) -> void:
	if not StoryData.LINES.has(line_id):
		return
	var block: Array = StoryData.LINES[line_id]
	for entry in block:
		var row: Array = entry
		_enqueue(StringName(row[0]), str(row[1]), float(row[2]))


func say_text(speaker: StringName, text: String, seconds: float) -> void:
	_enqueue(speaker, text, seconds)


func clear_say() -> void:
	var was := _saying or not _queue.is_empty()
	_queue.clear()
	_saying = false
	_say_left = 0.0
	if was:
		said.emit(&"none", "", 0.0)


func set_flag(flag_name: StringName, value: Variant = true) -> void:
	flags[flag_name] = value


func has_flag(flag_name: StringName) -> bool:
	return bool(flags.get(flag_name, false))


## Blades the knight has picked up so far.
func armoury() -> Array[StringName]:
	var out: Array[StringName] = [&"longsword"]
	for id in [&"greatsword", &"rapier"]:
		if has_flag(StringName("has_" + id)):
			out.append(id)
	return out


## Things kept from what he has slain: [id, name, what it looks like]
const SPOILS := [
	[&"serpent_scales", "Serpent scales", "Eleven of them, each as wide as a hand. They are still warm."],
	[&"serpent_fang", "Serpent fang", "Hollow, and as long as a dagger. Something in it still moves."],
	[&"venom_sac", "Venom sac", "Tied shut with its own vein. Do not let it touch the skin."],
]


func carried() -> Array:
	return SPOILS.filter(func(r: Array) -> bool: return has_flag(StringName("item_" + r[0])))


## What the four places off the road have given him.
func bless(p: Node3D) -> void:
	p.max_flasks = 3 + int(has_flag(&"gift_norelis")) + int(has_flag(&"gift_nomenia"))
	p.max_health = 100.0 + 20.0 * (int(has_flag(&"gift_port_dirac")) + int(has_flag(&"gift_illenwood")))


func found_note(id: StringName) -> void:
	if not notes.has(id):
		notes.append(id)
	note_found.emit(id)


func reach_checkpoint(id: StringName) -> void:
	checkpoint = id
	if is_instance_valid(player) and &"weapon" in player:
		flags[&"held"] = player.weapon
	checkpoint_reached.emit(id)
	save_game()


func new_game() -> void:
	flags.clear()
	notes.clear()
	checkpoint = &""
	chapter = &""
	goto_chapter(&"arrival", &"")


func has_save() -> bool:
	return FileAccess.file_exists(save_path)


func save_game() -> bool:
	var payload := {
		"version": 1,
		"chapter": String(chapter),
		"checkpoint": String(checkpoint),
		"flags": _string_dict(flags),
		"notes": _string_notes(),
		"settings": settings.duplicate(true),
	}
	var text := JSON.stringify(payload)
	if text == "":
		return false
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	return true


func save_settings() -> void:
	var file := FileAccess.open(settings_path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(settings))


func load_settings() -> void:
	if FileAccess.file_exists(settings_path):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(settings_path))
		if data is Dictionary:
			_merge_settings(data)


## Chapter title in the save file, for the title screen.
func saved_chapter() -> String:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path)) if has_save() else null
	if data is Dictionary:
		var id := StringName(str(data.get("chapter", "")))
		return str((StoryData.CHAPTERS.get(&"outskirts" if id == &"field" else id, {}) as Dictionary).get("title", ""))
	return ""


func continue_game() -> bool:
	if not _read_save():
		return false
	goto_chapter(chapter, checkpoint)
	return true


func goto_chapter(id: StringName, checkpoint_id: StringName = &"") -> void:
	TimeFx.clear()
	clear_say()
	chapter = id
	checkpoint = checkpoint_id
	var info: Dictionary = {}
	if StoryData.CHAPTERS.has(id):
		info = StoryData.CHAPTERS[id]
	var title := str(info.get("title", String(id)))
	chapter_started.emit(id, title)
	objective_changed.emit(str(info.get("objective", "")))
	var main := _main()
	if main != null and main.has_method(&"swap_level"):
		main.swap_level(id, checkpoint_id)


func respawn() -> void:
	var id := chapter if chapter != &"" else &"outskirts"
	goto_chapter(id, checkpoint)


func start_ending(id: StringName) -> void:
	ending_started.emit(id)
	var line_id := _ending_line(id)
	if line_id != &"":
		say(line_id)


func _ending_line(id: StringName) -> StringName:
	match String(id):
		"forty_first", "THE FORTY-FIRST", "keep", "ending_forty_first":
			return &"ending_forty_first"
		"ashen", "ASHEN VOW", "break", "ending_ashen":
			return &"ending_ashen"
		_:
			if StoryData.LINES.has(id):
				return id
			return &""


func _enqueue(speaker: StringName, text: String, seconds: float) -> void:
	_queue.append([speaker, text, maxf(seconds, 0.05)])
	if not _saying:
		_advance_say()


func _advance_say() -> void:
	if _queue.is_empty():
		_saying = false
		_say_left = 0.0
		said.emit(&"none", "", 0.0)
		return
	var row: Array = _queue.pop_front()
	_saying = true
	_say_left = float(row[2])
	said.emit(row[0], str(row[1]), _say_left)


func _read_save() -> bool:
	if not has_save():
		return false
	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return false
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		push_warning("Save file is not readable.")
		return false
	var data: Dictionary = parsed
	chapter = StringName(str(data.get("chapter", "")))
	checkpoint = StringName(str(data.get("checkpoint", "")))
	if chapter == &"field":  # a save from before the land was open
		chapter = &"outskirts"
		checkpoint = &""
	flags.clear()
	var raw_flags: Variant = data.get("flags", {})
	if raw_flags is Dictionary:
		for key in (raw_flags as Dictionary).keys():
			flags[StringName(str(key))] = _coerce_flag((raw_flags as Dictionary)[key])
	notes.clear()
	var raw_notes: Variant = data.get("notes", [])
	if raw_notes is Array:
		for item in raw_notes:
			var id := StringName(str(item))
			if id != &"" and not notes.has(id):
				notes.append(id)
	var raw_settings: Variant = data.get("settings", {})
	if raw_settings is Dictionary:
		_merge_settings(raw_settings)
	return true


func _merge_settings(raw: Dictionary) -> void:
	var merged := default_settings()
	for key in raw.keys():
		merged[str(key)] = raw[key]
	settings = merged
	Sfx.apply_settings(settings)


func _string_dict(source: Dictionary) -> Dictionary:
	var out := {}
	for key in source.keys():
		out[str(key)] = _json_safe(source[key])
	return out


func _string_notes() -> Array:
	var out: Array = []
	for note_id in notes:
		out.append(String(note_id))
	return out


func _json_safe(value: Variant) -> Variant:
	if value is StringName:
		return String(value)
	if value is bool or value is int or value is float or value is String or value == null:
		return value
	return str(value)


func _coerce_flag(value: Variant) -> Variant:
	if value is float and is_finite(value) and is_equal_approx(value, round(value)) and absf(value) < 1000000000000.0:
		return int(round(value))
	return value


func _main() -> Node:
	var root := get_tree().root
	var direct := root.get_node_or_null("Main")
	if direct != null:
		return direct
	return root.find_child("Main", true, false)
