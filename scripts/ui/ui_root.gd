## Builds and runs every screen: title, chapter card, subtitles, notes, pause, settings, death, endings and credits.
class_name UiRoot
extends CanvasLayer

const BONE := Color(0.902, 0.847, 0.784)
const GOLD := Color(0.93, 0.74, 0.40)
const SPEAKER := {&"voice": Color(0.95, 0.78, 0.45), &"vesna": Color(0.92, 0.89, 0.84), &"choir": Color(0.86, 0.36, 0.28), &"acolyte": Color(0.76, 0.64, 0.56), &"soldier": Color(0.72, 0.79, 0.86), &"knight": Color(0.90, 0.88, 0.84), &"none": Color(0.82, 0.78, 0.72)}
const NAMES := {&"voice": "The Voice", &"vesna": "Mother Vesna", &"choir": "The Choir", &"acolyte": "Acolyte", &"soldier": "Helnian Soldier", &"knight": "The Knight"}

var serif: FontVariation
var caps: FontVariation
var hud: Hud
var screen: StringName = &""  # title, pause, settings, note, ending, credits or empty while playing

var _root: Control
var _title: Control
var _title_art: TextureRect
var _continue: Button
var _pause: Control
var _settings: Control
var _settings_back: StringName = &"title"
var _note: Control
var _map: MapSheet
var _note_title: Label
var _note_text: Label
var _note_open_t := 0.0
var _death: Control
var _card: Control
var _card_title: Label
var _card_goal: Label
var _sub: Label
var _sub_name: Label
var _prompt: Label
var _hint: Label
var _ending: Control
var _ending_art: TextureRect
var _ending_text: Label
var _ending_flood: ColorRect
var _credits: Control
var _pages: Label
var _time := 0.0
var _skip := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fonts()
	_root = _full(Control.new(), self)
	_root.theme = _theme()
	hud = Hud.new()
	hud.font = caps
	_root.add_child(hud)
	_build_talk()
	_build_card()
	_build_note()
	_map = MapSheet.new()
	_map.font = caps
	_full(_map, _root)
	_build_death()
	_build_title()
	_build_pause()
	_build_settings()
	_build_ending()
	_build_credits()
	Game.said.connect(_on_said)
	Game.prompt.connect(func(t: String) -> void:
		_prompt.text = t)
	Game.objective_changed.connect(func(t: String) -> void: _card_goal.text = t)
	Game.chapter_started.connect(_on_chapter)
	Game.note_found.connect(open_note)
	Game.player_died.connect(_on_died)
	Game.place_entered.connect(_on_place)
	Game.checkpoint_reached.connect(func(_id: StringName) -> void: _flash_hint("The vow is remembered here."))
	Game.ending_started.connect(_on_ending)
	Quality.apply(get_tree())
	_apply_window()
	if Dev.skip_intro or Game.chapter != &"":
		_go(&"")
	else:
		_go(&"title")


# ---------------------------------------------------------------- pieces

func _fonts() -> void:
	var sys := SystemFont.new()
	sys.font_names = PackedStringArray(["EB Garamond", "Garamond", "Palatino Linotype", "Book Antiqua", "Georgia", "serif"])
	sys.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	serif = FontVariation.new()
	serif.base_font = sys
	caps = FontVariation.new()
	caps.base_font = sys
	caps.spacing_glyph = 3


func _theme() -> Theme:
	var t := Theme.new()
	t.default_font = serif
	t.default_font_size = 32
	t.set_color("font_color", "Label", BONE)
	for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		t.set_stylebox(s, "Button", StyleBoxEmpty.new())
		t.set_stylebox(s, "CheckBox", StyleBoxEmpty.new())
	for k in ["Button", "CheckBox"]:
		t.set_color("font_color", k, Color(BONE, 0.72))
		t.set_color("font_hover_color", k, GOLD)
		t.set_color("font_focus_color", k, GOLD)
		t.set_color("font_pressed_color", k, GOLD)
		t.set_color("font_hover_pressed_color", k, GOLD)
		t.set_color("font_disabled_color", k, Color(BONE, 0.22))
	var bar := StyleBoxFlat.new()
	bar.bg_color = Color(BONE, 0.2)
	bar.content_margin_top = 1
	bar.content_margin_bottom = 1
	t.set_stylebox("slider", "HSlider", bar)
	var fill := StyleBoxFlat.new()
	fill.bg_color = GOLD
	fill.content_margin_top = 1
	fill.content_margin_bottom = 1
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	return t


func _full(c: Control, parent: Node) -> Control:
	parent.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _shade(parent: Control, a: float) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0.01, 0.008, 0.008, a)
	_full(r, parent)
	return r


func _label(parent: Node, text: String, px: int, color: Color = BONE, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("shadow_offset_y", 2)
	if font:
		l.add_theme_font_override("font", font)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## A box pinned to a fraction of the screen, with its contents stacked.
func _stack(parent: Control, x: float, y: float, w: float, h: float, gap := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	parent.add_child(v)
	v.anchor_left = x
	v.anchor_right = x + w
	v.anchor_top = y
	v.anchor_bottom = y + h
	v.offset_left = 0
	v.offset_right = 0
	v.offset_top = 0
	v.offset_bottom = 0
	v.add_theme_constant_override("separation", gap)
	return v


func _button(parent: Node, text: String, act: Callable, px := 40) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", px)
	b.add_theme_font_override("font", caps)
	b.pressed.connect(func() -> void:
		Sfx.play("ui_accept", null, -8.0)
		act.call())
	b.focus_entered.connect(func() -> void: Sfx.play("ui_move", null, -14.0))
	b.mouse_entered.connect(b.grab_focus)
	parent.add_child(b)
	return b


func _build_talk() -> void:
	var v := _stack(_root, 0.2, 0.74, 0.6, 0.16, 2)
	v.alignment = BoxContainer.ALIGNMENT_END
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub_name = _label(v, "", 23, BONE, caps)
	_sub = _label(v, "", 37)
	for l: Label in [_sub_name, _sub]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_constant_override("outline_size", 9)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.62))
	var p := _stack(_root, 0.25, 0.62, 0.5, 0.08)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt = _label(p, "", 31, GOLD, caps)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_constant_override("outline_size", 9)
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.62))
	var h := _stack(_root, 0.25, 0.09, 0.5, 0.08)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint = _label(h, "", 28, BONE, caps)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.modulate.a = 0.0


func _build_card() -> void:
	_card = _full(Control.new(), _root)
	var v := _stack(_card, 0.1, 0.36, 0.8, 0.24, 12)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_title = _label(v, "", 74, BONE, caps)
	_card_goal = _label(v, "", 34, Color(BONE, 0.75))
	for l: Label in [_card_title, _card_goal]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.modulate.a = 0.0


func _build_note() -> void:
	_note = _full(Control.new(), _root)
	_shade(_note, 0.72)
	var v := _stack(_note, 0.3, 0.3, 0.4, 0.4, 26)
	_note_title = _label(v, "", 30, GOLD, caps)
	_note_text = _label(v, "", 44)
	_note_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label(v, "E   Put it down", 27, Color(BONE, 0.5), caps)
	_note.visible = false


func _build_death() -> void:
	_death = _full(Control.new(), _root)
	_shade(_death, 0.55)
	var l := _label(_death, "The vow holds.", 62, GOLD, caps)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_death.modulate.a = 0.0
	_death.visible = false


func _art(parent: Control, name: String) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Assets.tex(name)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_full(t, parent)
	return t


func _build_title() -> void:
	_title = _full(Control.new(), _root)
	_shade(_title, 1.0)
	_title_art = _art(_title, "title_art")
	var g := TextureRect.new()
	var grad := GradientTexture2D.new()
	grad.gradient = Gradient.new()
	grad.gradient.colors = PackedColorArray([Color(0, 0, 0, 0.86), Color(0, 0, 0, 0)])
	grad.fill_to = Vector2(0.62, 0)
	g.texture = grad
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_full(g, _title)
	var ash := CPUParticles2D.new()
	ash.amount = 90
	ash.lifetime = 14.0
	ash.preprocess = 14.0
	ash.position = Vector2(960, -20)
	ash.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	ash.emission_rect_extents = Vector2(1100, 10)
	ash.direction = Vector2(0.3, 1)
	ash.spread = 14
	ash.gravity = Vector2(3, 6)
	ash.initial_velocity_min = 30
	ash.initial_velocity_max = 80
	ash.scale_amount_min = 1.0
	ash.scale_amount_max = 3.2
	ash.color = Color(0.85, 0.78, 0.7, 0.42)
	_title.add_child(ash)
	var v := _stack(_title, 0.075, 0.2, 0.42, 0.7, 12)
	_label(v, "ASHEN VOW", 118, BONE, caps)
	_label(v, "You promised.", 30, Color(GOLD, 0.85))
	var gap := Control.new()
	gap.custom_minimum_size.y = 96
	v.add_child(gap)
	_continue = _button(v, "Continue", func() -> void: Game.continue_game())
	_button(v, "New vow", func() -> void: Game.new_game())
	_button(v, "Settings", func() -> void: _open_settings(&"title"))
	_button(v, "Quit", func() -> void: get_tree().quit())
	_title.visible = false


func _build_pause() -> void:
	_pause = _full(Control.new(), _root)
	_shade(_pause, 0.8)
	var v := _stack(_pause, 0.12, 0.26, 0.3, 0.6, 12)
	_label(v, "The vow waits", 52, BONE, caps)
	var gap := Control.new()
	gap.custom_minimum_size.y = 28
	v.add_child(gap)
	_button(v, "Return", _resume)
	_button(v, "Settings", func() -> void: _open_settings(&"pause"))
	_button(v, "Return to the last altar", func() -> void:
		_resume()
		Game.respawn())
	_button(v, "Leave", func() -> void:
		_resume()
		_to_title())
	var p := _stack(_pause, 0.54, 0.26, 0.36, 0.6, 10)
	_label(p, "Pages found", 30, GOLD, caps)
	_pages = _label(p, "", 29, Color(BONE, 0.8))
	_pages.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pause.visible = false


func _build_settings() -> void:
	_settings = _full(Control.new(), _root)
	_shade(_settings, 0.93)
	var v := _stack(_settings, 0.24, 0.09, 0.52, 0.84, 14)
	_label(v, "Settings", 50, BONE, caps)
	_slider(v, "Mouse sensitivity", "sensitivity", 0.2, 3.0, 0.05, func(x: float) -> String: return "%.2f" % x)
	_slider(v, "Field of view", "fov", 80, 115, 1, func(x: float) -> String: return "%d°" % int(x))
	_slider(v, "Master volume", "master", 0, 1, 0.05, _pct)
	_slider(v, "Music", "music", 0, 1, 0.05, _pct)
	_slider(v, "Effects", "sfx", 0, 1, 0.05, _pct)
	_slider(v, "Camera shake", "shake", 0, 1, 0.05, _pct)
	_slider(v, "Quality", "quality", 0, 2, 1, func(x: float) -> String: return ["Low", "Medium", "High"][int(x)])
	_check(v, "Invert vertical look", "invert_y")
	_check(v, "Hold for blade mode (off: press to toggle)", "hold_blade")
	_check(v, "Subtitles", "subtitles")
	_check(v, "Fullscreen (F11)", "fullscreen")
	_button(v, "Back", _close_settings)
	_settings.visible = false


func _pct(x: float) -> String:
	return "%d%%" % roundi(x * 100)


func _slider(parent: Node, text: String, key: String, lo: float, hi: float, step: float, show_as: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	parent.add_child(row)
	var l := _label(row, text, 32)
	l.custom_minimum_size.x = 400
	var s := HSlider.new()
	s.name = "Set_" + key
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(Game.settings.get(key, lo))
	s.custom_minimum_size = Vector2(340, 34)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(s)
	var v := _label(row, show_as.call(s.value), 29, Color(BONE, 0.7))
	v.custom_minimum_size.x = 120
	s.focus_entered.connect(func() -> void: l.add_theme_color_override("font_color", GOLD))
	s.focus_exited.connect(func() -> void: l.add_theme_color_override("font_color", BONE))
	s.mouse_entered.connect(s.grab_focus)
	s.value_changed.connect(func(x: float) -> void:
		v.text = show_as.call(x)
		set_option(key, int(x) if key == "quality" else x))


func _check(parent: Node, text: String, key: String) -> void:
	var c := CheckBox.new()
	c.name = "Set_" + key
	c.text = text
	c.button_pressed = bool(Game.settings.get(key, true))
	c.mouse_entered.connect(c.grab_focus)
	c.toggled.connect(func(on: bool) -> void: set_option(key, on))
	parent.add_child(c)


func set_option(key: String, value: Variant) -> void:
	Game.settings[key] = value
	Sfx.apply_settings(Game.settings)
	if key == "quality":
		Quality.apply(get_tree())
	elif key == "fullscreen":
		_apply_window()
	Game.save_settings()


func _apply_window() -> void:
	if DisplayServer.get_name() != "headless":
		var full: bool = Game.settings.get("fullscreen", false)
		var now := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		if full != now:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_WINDOWED)


func _build_ending() -> void:
	_ending = _full(Control.new(), _root)
	_ending_flood = _shade(_ending, 1.0)
	_ending_art = _art(_ending, "ending_vow")
	_ending_text = _label(_ending, "", 40)
	_ending_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ending_text.anchor_top = 0.74
	_ending_text.anchor_left = 0.15
	_ending_text.anchor_right = 0.85
	_ending_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ending_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ending_text.add_theme_constant_override("outline_size", 8)
	_ending_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_ending.visible = false


func _build_credits() -> void:
	_credits = _full(Control.new(), _root)
	_shade(_credits, 1.0)
	var v := _stack(_credits, 0.2, 0.36, 0.6, 0.4, 18)
	for row: Array in [["ASHEN VOW", 84, BONE], ["Design and direction", 24, Color(BONE, 0.6)], ["yogeshwars-cys", 36, GOLD]]:
		var l := _label(v, row[0], row[1], row[2], caps)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_credits.visible = false


# ---------------------------------------------------------------- flow

func _go(to: StringName) -> void:
	screen = to
	_title.visible = to == &"title"
	_pause.visible = to == &"pause"
	_settings.visible = to == &"settings"
	_note.visible = to == &"note"
	_ending.visible = to == &"ending"
	_credits.visible = to == &"credits"
	_map.visible = to == &"map"
	hud.visible = to == &"" or to == &"note"
	var menu := to in [&"title", &"pause", &"settings"]
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if menu else Input.MOUSE_MODE_CAPTURED
	if to == &"title":
		_continue.disabled = not Game.has_save()
		var at := Game.saved_chapter()
		_continue.text = "Continue" + ("   " + at if at != "" else "")
		Sfx.music("mus_title")
	if menu:
		_focus_first({&"title": _title, &"pause": _pause, &"settings": _settings}[to])


func _focus_first(c: Control) -> void:
	for b: Control in c.find_children("*", "Control", true, false):
		if (b is Button and not b.disabled) or b is HSlider:
			b.grab_focus.call_deferred()
			return


func _open_settings(from: StringName) -> void:
	_settings_back = from
	_go(&"settings")


func _close_settings() -> void:
	_go(_settings_back)


func pause() -> void:
	if screen != &"" or not is_instance_valid(Game.player) or Game.player.get(&"dead") == true:
		return
	get_tree().paused = true
	var lines: PackedStringArray = []
	for id in Game.notes:
		var n: Dictionary = StoryData.NOTES.get(id, {})
		lines.append(str(n.get("title", id)) + "\n" + str(n.get("text", "")) + "\n")
	_pages.text = "\n".join(lines) if lines.size() > 0 else "None yet."
	_go(&"pause")


func open_map() -> void:
	if screen != &"" or not is_instance_valid(Game.player) or Game.player.get(&"dead") == true or not (Game.level and Game.level.get(&"land") is Atarax):
		return
	get_tree().paused = true
	Sfx.play("note_open")
	_go(&"map")
	_map.queue_redraw()


func _resume() -> void:
	get_tree().paused = false
	_go(&"")


func _to_title() -> void:
	get_tree().paused = false
	TimeFx.clear()
	Game.clear_say()
	var main := get_tree().root.get_node_or_null("Main")
	if main and main.has_method(&"clear_world"):
		main.clear_world()
	Game.chapter = &""
	_go(&"title")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_F11:
		(_settings.find_child("Set_fullscreen", true, false) as CheckBox).button_pressed = not Game.settings.get("fullscreen", false)
	elif event.is_action_pressed(&"pause"):
		match screen:
			&"":
				pause()
			&"pause":
				_resume()
			&"settings":
				_close_settings()
			&"note":
				_close_note()
			&"map":
				_resume()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"map") and screen in [&"", &"map"]:
		if screen == &"map":
			_resume()
		else:
			open_map()
		get_viewport().set_input_as_handled()
	elif screen == &"note" and _note_open_t > 0.25 and (event.is_action_pressed(&"interact") or event.is_action_pressed(&"skip") or event.is_action_pressed(&"attack")):
		_close_note()
		get_viewport().set_input_as_handled()
	elif screen in [&"ending", &"credits"] and event.is_action_pressed(&"skip"):
		_skip = true


func open_note(id: StringName) -> void:
	var n: Dictionary = StoryData.NOTES.get(id, {})
	if n.is_empty():
		return
	_note_title.text = str(n.title)
	_note_text.text = str(n.text)
	_note_open_t = 0.0
	Sfx.play("note_open")
	if is_instance_valid(Game.player) and Game.player.has_method(&"lock"):
		Game.player.lock(true)
	_go(&"note")
	_note.modulate.a = 0.0
	_tween().tween_property(_note, "modulate:a", 1.0, 0.25)


func _close_note() -> void:
	if is_instance_valid(Game.player) and Game.player.has_method(&"lock"):
		Game.player.lock(false)
	_go(&"")


func _tween() -> Tween:
	return create_tween().set_ignore_time_scale(true)


func _process(delta: float) -> void:
	var real := TimeFx.real_delta(delta)
	_time += real
	_note_open_t += real
	if _title.visible:
		var k := 1.04 + sin(_time * 0.11) * 0.02
		_title_art.pivot_offset = _title_art.size * 0.5
		_title_art.scale = Vector2(k, k)
		var m := (_root.get_local_mouse_position() / _root.size - Vector2(0.5, 0.5)) if DisplayServer.get_name() != "headless" else Vector2.ZERO
		_title_art.position = _title_art.position.lerp(-m * 18.0, 1.0 - exp(-real * 3.0))
	if _ending.visible:
		_ending_art.pivot_offset = _ending_art.size * 0.5
		_ending_art.scale = Vector2.ONE * (1.0 + minf(_time * 0.0025, 0.1))


func _on_said(speaker: StringName, text: String, _seconds: float) -> void:
	var on: bool = Game.settings.get("subtitles", true) and screen != &"ending"
	_sub.text = text if on else ""
	_sub_name.text = NAMES.get(speaker, "") if on and text != "" else ""
	var c: Color = SPEAKER.get(speaker, BONE)
	_sub.add_theme_color_override("font_color", c)
	_sub_name.add_theme_color_override("font_color", Color(c, 0.7))
	if screen == &"ending" and text != "":
		_ending_text.text = text
		_ending_text.add_theme_color_override("font_color", c)
		_ending_text.modulate.a = 0.0
		_tween().tween_property(_ending_text, "modulate:a", 1.0, 0.5)


func _on_chapter(id: StringName, title: String) -> void:
	_prompt.text = ""
	_death.visible = false
	_go(&"")
	if Game.checkpoint != &"" or StoryData.CHAPTERS.get(id, {}).get("quiet", false):
		_card.modulate.a = 0.0
		return
	_card_title.text = title
	_card.modulate.a = 0.0
	var main := get_tree().root.get_node_or_null("Main")
	while main and main.is_busy():
		await get_tree().process_frame
	var tw := _tween()
	tw.tween_interval(0.6)
	tw.tween_property(_card, "modulate:a", 1.0, 1.2)
	tw.tween_interval(2.4)
	tw.tween_property(_card, "modulate:a", 0.0, 1.4)


## The name of a place, on walking into it.
func _on_place(title: String) -> void:
	_card_title.text = title
	_card_goal.text = Game.level.goal() if Game.level.has_method(&"goal") else ""
	Sfx.play("checkpoint", null, -16.0, 0.6)
	var tw := _tween()
	tw.tween_property(_card, "modulate:a", 1.0, 1.0)
	tw.tween_interval(2.6)
	tw.tween_property(_card, "modulate:a", 0.0, 1.4)


func _flash_hint(text: String) -> void:
	_hint.text = text
	var tw := _tween()
	tw.tween_property(_hint, "modulate:a", 0.9, 0.6)
	tw.tween_interval(2.2)
	tw.tween_property(_hint, "modulate:a", 0.0, 1.0)
	Sfx.play("checkpoint", null, -6.0)


func _on_died() -> void:
	_death.visible = true
	_death.modulate.a = 0.0
	var tw := _tween()
	tw.tween_interval(0.7)
	tw.tween_property(_death, "modulate:a", 1.0, 0.9)


func _on_ending(id: StringName) -> void:
	var ashen := String(id).contains("ashen")
	_time = 0.0
	_skip = false
	_go(&"ending")
	_ending_text.text = ""
	_ending_art.texture = Assets.tex("ending_ashen" if ashen else "ending_vow")
	_ending_flood.color = Color(0, 0, 0) if ashen else Color(1.0, 0.86, 0.55)
	_ending_art.modulate.a = 0.0
	_ending.modulate.a = 0.0
	Sfx.music("mus_morning" if ashen else "mus_altar")
	var tw := _tween()
	tw.tween_property(_ending, "modulate:a", 1.0, 1.4)
	tw.tween_interval(1.6)
	tw.tween_property(_ending_art, "modulate:a", 1.0, 3.0)
	await _hold(6.0)
	while Game._saying and not _skip:
		await get_tree().process_frame
	await _hold(3.0)
	Game.clear_say()
	_skip = false
	_go(&"credits")
	_credits.modulate.a = 0.0
	_tween().tween_property(_credits, "modulate:a", 1.0, 1.5)
	await _hold(8.0)
	_to_title()


func _hold(seconds: float) -> void:
	var t := 0.0
	while t < seconds and not _skip:
		await get_tree().process_frame
		t += TimeFx.real_delta(get_process_delta_time())
