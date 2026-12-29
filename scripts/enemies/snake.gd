## A swamp snake as long as a man, fat with what it has eaten. One good blow ends it; there are always more.
class_name Snake
extends EnemyBase

var tail: SnakeBody
var home := Vector3.ZERO
var _head: Node3D
var _jaw: Node3D
var _lift := 0.14
var _reach_ := 0.0
var _open := 0.0
var _sway := randf() * TAU
var _goal := Vector3.INF


func _setup() -> void:
	kind = &"snake"
	home = position
	max_health = 14.0
	max_poise = 200.0  # it does not stagger, it dies
	height = 0.55
	width = 0.26
	walk_speed = randf_range(2.4, 3.3)
	keep = 2.7
	sight = 13.0
	turn_rate = 7.0
	voice = "snake_hiss"
	attacks = [attack_defaults({"range": 2.9, "windup": 0.55, "damage": 8.0, "reach": 1.75, "lunge": 8.5, "strike": 0.26, "recover": 0.8, "sound": "snake_strike", "wind_pose": {}, "hit_pose": {}})]


func _make_model() -> Node3D:
	var n := Assets.model("serpent")
	n.scale = Vector3.ONE * randf_range(0.36, 0.46)
	_head = n
	_jaw = n.find_child("Lower", true, false)
	return n


func _dress() -> void:
	skin = SnakeBody.rot_skin(1.0)
	for mi: MeshInstance3D in _head.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = skin
	tail = SnakeBody.make(randf_range(2.4, 3.6), 0.21 * _head.scale.x * 1.15, 22, 10, 60)
	var hue := randf()
	tail.mat.set_shader_parameter("back", Vector3(0.050, 0.052, 0.026).lerp(Vector3(0.060, 0.036, 0.024), hue))
	add_child(tail)
	tail.lay(global_position + Vector3(0, 0.1, 0), global_basis.z)


func center() -> Vector3:
	return _head.global_position if is_instance_valid(_head) and _head.is_inside_tree() else global_position + Vector3(0, 0.3, 0)


func _glint() -> void:
	Slicer.burst(&"glint", center(), Vector3.UP)


func _think(delta: float) -> void:
	if state == &"idle" and process_mode != PROCESS_MODE_DISABLED:
		if _goal == Vector3.INF or ((_goal - global_position) * Vector3(1, 0, 1)).length() < 0.7:
			_goal = home + Vector3(randf_range(-7, 7), 0, randf_range(-7, 7))
		var d := _steer(((_goal - global_position) * Vector3(1, 0, 1)).normalized())
		if d == Vector3.ZERO:
			_goal = Vector3.INF
		super(delta)
		if state == &"idle":
			_face(d, delta, 2.0)
			_go(d, walk_speed * 0.35)
		return
	super(delta)


func _process(delta: float) -> void:
	if state == &"dead" or tail == null:
		return
	_sway += delta * (3.0 + velocity.length() * 2.0)
	var lift := 0.13
	var out := 0.0
	var gape := 0.0
	match state:
		&"alert", &"circle", &"recover":
			lift = 0.42
		&"chase":
			lift = 0.26
		&"windup":
			lift = 0.72
			out = -0.45
			gape = 1.0
		&"strike":
			lift = 0.62
			out = 0.75
			gape = 0.8 if _t < 0.15 else 0.1
	var quick := 1.0 - exp(-delta * (26.0 if state == &"strike" else 7.0))
	_lift = lerpf(_lift, lift, quick)
	_reach_ = lerpf(_reach_, out, quick)
	_open = lerpf(_open, gape, 1.0 - exp(-delta * 14.0))
	var me := get_global_transform_interpolated()
	var side := sin(_sway) * 0.16 * clampf(velocity.length(), 0.3, 1.0)
	_head.position = Vector3(side, _lift, -_reach_)
	_head.rotation = Vector3(-0.10 + _open * 0.28, side * 1.2, 0)
	if _jaw:
		_jaw.rotation.x = -_open * 0.95
	var neck := me * (_head.position + _head.basis * Vector3(0, 0.0, 0.10))
	tail.points[0] = neck
	tail.points[1] = neck + me.basis * Vector3(-side * 0.4, -_lift * 0.18, tail.gap * 0.9)
	tail.points[2] = me * Vector3(side * 0.2, _lift * 0.35, tail.gap * 1.9 - _reach_ * 0.5)
	tail.drag(delta, 3, 0.5 + velocity.length() * 0.9)
	tail.mat.set_shader_parameter("flash", _flash)


func _come_apart(cut: BladeCut) -> void:
	var whole := tail.baked()
	Game.level.add_child(whole)
	whole.global_position = tail.points[0]
	tail.visible = false
	var made := Slicer.slice_node(whole, cut, {"cap": MeshSlicer.flesh_cap(), "burst": &"blood", "sfx": "slice_wet", "impulse": 2.6})
	made.append_array(Slicer.slice_node(_model, cut, {"cap": MeshSlicer.flesh_cap(), "burst": &"blood", "impulse": 2.6}))
	if is_instance_valid(whole) and made.is_empty():
		whole.queue_free()
		tail.visible = true
	elif is_instance_valid(whole):
		get_tree().create_timer(5.0).timeout.connect(whole.queue_free)
	Slicer.burst(&"blood", center(), Vector3.UP)
	_die(&"cut", not made.is_empty())


func take_death_pose() -> void:
	_head.rotation = Vector3(0.2, 0, 2.6)
	_head.position.y = 0.12


func _burn(delta: float) -> void:
	_burning += delta
	var k := clampf((_burning - 0.6) / 1.4, 0.0, 1.0) * 1.1
	skin.set_shader_parameter("burn", k)
	tail.mat.set_shader_parameter("burn", k)
	if k >= 1.1:
		queue_free()
