## Fades, level swaps, and the player spawn. UI attaches when its script exists.
extends Node

const FADE_SEC := 0.4
const PLAYER_SCENE := "res://scenes/player.tscn"
const UI_PATH := "res://scripts/ui/ui_root.gd"
const FLY := preload("res://scripts/core/fly_rig.gd")
const GREY := preload("res://scripts/core/grey_room.gd")

var world: Node3D
var ui_layer: CanvasLayer
var _fade: ColorRect
var _title: Label  # shown over the black while a chapter is built
var _busy := false
var _running_swap := false
var _has_pending := false
var _pending_id: StringName = &""
var _pending_cp: StringName = &""


var _warm := false


func _ready() -> void:
	world = Node3D.new()
	world.name = "World"
	add_child(world)
	var fade_layer := CanvasLayer.new()
	fade_layer.name = "Fade"
	fade_layer.layer = 120
	add_child(fade_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title = Label.new()
	_title.visible = false
	fade_layer.add_child(_title)
	_title.anchor_right = 1.0
	_title.anchor_top = 0.36
	_title.anchor_bottom = 0.36
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 74)
	_title.add_theme_color_override("font_color", Color(0.902, 0.847, 0.784))
	_attach_ui()
	call_deferred("_boot")


func is_busy() -> bool:
	return _busy


func fade_alpha() -> float:
	if _fade == null:
		return 0.0
	return _fade.color.a


func _boot() -> void:
	if Game.chapter != &"":
		return
	if ui_layer != null and not Dev.skip_intro:
		_fade_to(0.0)
		return
	if Dev.skip_intro:
		return
	Game.new_game()


func swap_level(id: StringName, checkpoint_id: StringName = &"") -> void:
	_pending_id = id
	_pending_cp = checkpoint_id
	_has_pending = true
	if _running_swap:
		return
	_running_swap = true
	_busy = true
	_drain()


func _drain() -> void:
	while true:
		if not _has_pending:
			await _fade_to(0.0)
			if _has_pending:
				continue
			break
		var id := _pending_id
		var cp := _pending_cp
		_has_pending = false
		await _perform(id, cp)
	_running_swap = false
	_busy = false


func _perform(id: StringName, checkpoint_id: StringName) -> void:
	await _fade_to(1.0)
	if _has_pending:
		return
	_title.visible = checkpoint_id == &"" and not StoryData.CHAPTERS.get(id, {}).get("quiet", false)
	if _title.visible:
		if ui_layer is UiRoot:
			_title.add_theme_font_override("font", ui_layer.caps)
		_title.text = str((StoryData.CHAPTERS.get(id, {}) as Dictionary).get("title", ""))
		for i in 2:
			await get_tree().process_frame
	_clear_world()
	var level := _make_level(id)
	world.add_child(level)
	if level.has_method(&"build") and level.get_child_count() == 0:
		level.call(&"build")
	if _has_pending:
		return
	Game.level = level
	var spawn := Transform3D.IDENTITY
	if level.has_method(&"spawn_point"):
		var point: Variant = level.call(&"spawn_point", checkpoint_id)
		if point is Transform3D:
			spawn = point
	_make_player(spawn)
	Quality.apply(get_tree())
	await _warm_up()
	_title.visible = false


## Draws one of everything behind the black, so the first cut of the game doesn't stall on shader compiles.
func _warm_up() -> void:
	if _warm or DisplayServer.get_name() == "headless" or Game.player == null or not (&"camera" in Game.player):
		return
	_warm = true
	var cam: Camera3D = Game.player.camera
	var root := Node3D.new()
	cam.add_child(root)
	root.position = Vector3(0, 0, -2.5)
	var rope := Tendril.new()
	var mats: Array = [MeshSlicer.flesh_cap(), MeshSlicer.stone_cap(), MeshSlicer.wood_cap(), rope.mat]
	rope.free()
	for i in mats.size():
		var mi := MeshInstance3D.new()
		mi.mesh = BoxMesh.new()
		mi.scale = Vector3.ONE * 0.2
		mi.position.x = i * 0.3 - 0.4
		mi.material_override = mats[i]
		root.add_child(mi)
	for kind in [&"acolyte", &"penitent", &"cantor"]:
		var e := EnemyBase.spawn(kind, root, Vector3(0, -1, -1), 0)
		e.process_mode = Node.PROCESS_MODE_DISABLED
		e._heart_tick(0.1)
		e.heart.visible = true
	for kind in [&"blood", &"sparks", &"dust", &"light", &"glint"]:
		Slicer.burst(kind, root.global_position, Vector3.UP)
	Game.player.warm_up(true)
	for i in 10:
		await get_tree().process_frame
	if is_instance_valid(root):
		root.queue_free()
	if is_instance_valid(Game.player):
		Game.player.warm_up(false)


func _fade_to(target: float) -> void:
	var start := _fade.color.a
	if absf(start - target) <= 0.001:
		_fade.color.a = target
		return
	var elapsed := 0.0
	while elapsed < FADE_SEC:
		await get_tree().process_frame
		elapsed += TimeFx.real_delta(get_process_delta_time())
		var k := clampf(elapsed / FADE_SEC, 0.0, 1.0)
		_fade.color.a = lerpf(start, target, k)
	_fade.color.a = target


func _clear_world() -> void:
	Game.player = null
	Game.level = null
	while world.get_child_count() > 0:
		var child := world.get_child(0)
		world.remove_child(child)
		child.free()


func clear_world() -> void:
	_clear_world()


func _make_level(id: StringName) -> Node3D:
	var path := "res://scripts/levels/level_%s.gd" % String(id)
	if ResourceLoader.exists(path):
		var scr := load(path) as Script
		if scr != null:
			var native := scr.get_instance_base_type()
			var node: Node3D = null
			if native != "" and ClassDB.class_exists(native) and ClassDB.is_parent_class(native, &"Node3D"):
				node = ClassDB.instantiate(native) as Node3D
			if node == null:
				node = Node3D.new()
			node.name = String(id)
			node.set_meta(&"chapter_id", id)
			node.set_script(scr)
			return node
	var grey := Node3D.new()
	grey.name = "GreyRoom_%s" % String(id)
	grey.set_meta(&"chapter_id", id)
	grey.set_script(GREY)
	return grey


func _make_player(xform: Transform3D) -> Node3D:
	var node: Node3D = null
	if ResourceLoader.exists(PLAYER_SCENE):
		var packed := load(PLAYER_SCENE) as PackedScene
		if packed != null:
			var inst := packed.instantiate()
			if inst is Node3D:
				node = inst
	if node == null:
		node = Node3D.new()
		node.name = "FlyRig"
		node.set_script(FLY)
	node.transform = xform
	if &"weapons" in node:
		node.weapons = Game.armoury()
		var held := StringName(str(Game.flags.get(&"held", "longsword")))
		node.weapon = held if node.weapons.has(held) else &"longsword"
	if Dev.god and (&"god" in node):
		node.set(&"god", true)
	Game.player = node
	world.add_child(node)
	if &"max_flasks" in node:
		Game.bless(node)
		node.health = node.max_health
		node.flasks = node.max_flasks
		node.falls_hurt = Game.level.get(&"land") is Atarax
		node.camera.far = maxf(node.camera.far, 24000.0) if node.falls_hurt else node.camera.far
	return node


func _attach_ui() -> void:
	if not ResourceLoader.exists(UI_PATH):
		return
	var scr := load(UI_PATH) as Script
	if scr == null:
		return
	var native := scr.get_instance_base_type()
	if native == "" or not ClassDB.class_exists(native) or not ClassDB.is_parent_class(native, &"Node"):
		return
	var node := ClassDB.instantiate(native) as Node
	if node == null:
		return
	node.name = "UIRoot"
	node.set_script(scr)
	if node is Control:
		var layer := CanvasLayer.new()
		layer.name = "UI"
		layer.layer = 10
		add_child(layer)
		layer.add_child(node)
		(node as Control).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ui_layer = layer
	elif node is CanvasLayer:
		(node as CanvasLayer).name = "UI"
		(node as CanvasLayer).layer = 10
		add_child(node)
		ui_layer = node
	else:
		add_child(node)
