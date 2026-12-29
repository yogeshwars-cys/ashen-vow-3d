## Half a man. From the waist down it is something the swamp gave it. Claws close by, venom from afar.
class_name Naga
extends EnemyBase

var tail: SnakeBody
var home := Vector3.ZERO
var _coil := 0.0


func _setup() -> void:
	kind = &"naga"
	home = position
	max_health = 78.0
	max_poise = 62.0
	height = 1.95
	width = 0.38
	walk_speed = 2.7
	keep = 3.8
	sight = 17.0
	turn_rate = 5.0
	voice = "naga_voice"
	idle_pose = {"spine": Vector3(-6, 0, 0), "chest": Vector3(-16, 0, 4), "neck": Vector3(-6, 0, 0), "head": Vector3(6, 12, 10), "upper_arm_r": Vector3(14, 0, 12), "forearm_r": Vector3(40, 0, 0), "upper_arm_l": Vector3(20, 0, -12), "forearm_l": Vector3(34, 0, 0)}
	ready_pose = {"spine": Vector3(-4, 0, 0), "chest": Vector3(-14, 10, 0), "neck": Vector3(4, 0, 0), "head": Vector3(14, -8, 0), "upper_arm_r": Vector3(40, 0, 40), "forearm_r": Vector3(74, 0, 0), "upper_arm_l": Vector3(46, 0, -38), "forearm_l": Vector3(68, 0, 0), "hand_r": Vector3(-24, 0, 0), "hand_l": Vector3(-24, 0, 0)}
	attacks = [
		attack_defaults({"range": 2.4, "windup": 0.56, "damage": 13.0, "reach": 2.55, "lunge": 4.2, "recover": 0.6,
			"wind_pose": {"spine": Vector3(4, -28, 0), "chest": Vector3(8, -34, 0), "head": Vector3(10, 44, 0), "upper_arm_r": Vector3(70, 0, 96), "forearm_r": Vector3(64, 0, 0), "upper_arm_l": Vector3(54, 0, -20), "forearm_l": Vector3(60, 0, 0)},
			"hit_pose": {"spine": Vector3(-24, 28, 0), "chest": Vector3(-18, 40, 0), "head": Vector3(16, -40, 0), "upper_arm_r": Vector3(86, 44, 8), "forearm_r": Vector3(10, 0, 0), "upper_arm_l": Vector3(-10, 0, -40)}}),
		attack_defaults({"range": 3.6, "min_range": 1.8, "windup": 0.74, "damage": 18.0, "reach": 2.5, "lunge": 8.0, "strike": 0.32, "recover": 0.95, "weight": 0.7, "kind": &"heavy",
			"wind_pose": {"spine": Vector3(16, 0, 0), "chest": Vector3(20, 0, 0), "head": Vector3(-14, 0, 0), "upper_arm_r": Vector3(158, 0, 26), "forearm_r": Vector3(50, 0, 0), "upper_arm_l": Vector3(158, 0, -26), "forearm_l": Vector3(50, 0, 0)},
			"hit_pose": {"spine": Vector3(-36, 0, 0), "chest": Vector3(-30, 0, 0), "head": Vector3(44, 0, 0), "upper_arm_r": Vector3(60, 0, 2), "forearm_r": Vector3(12, 0, 0), "upper_arm_l": Vector3(60, 0, -2), "forearm_l": Vector3(12, 0, 0)}}),
		attack_defaults({"range": 13.0, "min_range": 5.0, "windup": 0.95, "damage": 0.0, "reach": 0.0, "recover": 1.1, "weight": 0.9, "sound": "snake_strike", "spit": true,
			"wind_pose": {"spine": Vector3(18, 0, 0), "chest": Vector3(22, 0, 0), "neck": Vector3(18, 0, 0), "head": Vector3(26, 0, 0), "upper_arm_r": Vector3(-30, 0, 44), "upper_arm_l": Vector3(-30, 0, -44), "forearm_r": Vector3(30, 0, 0), "forearm_l": Vector3(30, 0, 0)},
			"hit_pose": {"spine": Vector3(-26, 0, 0), "chest": Vector3(-24, 0, 0), "neck": Vector3(6, 0, 0), "head": Vector3(30, 0, 0), "upper_arm_r": Vector3(-46, 0, 30), "upper_arm_l": Vector3(-46, 0, -30)}}),
	]


func _dress() -> void:
	skin = SnakeBody.rot_skin(1.0)
	body_mesh.material_override = skin
	tail = SnakeBody.make(3.9, 0.165, 26, 14, 80)
	for i in tail.girths.size():
		tail.girths[i] = 0.165 * minf(1.0, 1.02 * pow(1.0 - float(i) / (tail.girths.size() - 1), 0.62)) + 0.004
	add_child(tail)
	tail.lay(global_position + Vector3(0, 0.6, 0), global_basis.z)


func _nearest_range() -> float:
	return 2.15


func _process(delta: float) -> void:
	if tail == null:
		return
	_coil += delta * (1.4 + velocity.length() * 1.6)
	var hips := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("hips"))
	var me := get_global_transform_interpolated()
	var w := sin(_coil) * 0.13
	tail.points[0] = hips * Vector3(0, -0.06, 0.03)
	tail.points[1] = hips * Vector3(w * 0.2, -0.24, 0.05)
	tail.points[2] = hips * Vector3(w * 0.6, -0.40, 0.10)
	tail.points[3] = me * Vector3(w, 0.38, 0.22)
	tail.points[4] = me * Vector3(w * 1.3, 0.22, 0.34)
	tail.points[5] = me * Vector3(w * 1.4, 0.15, 0.50)
	tail.backs[0] = me.basis.z
	tail.drag(delta, 6, 0.6 + velocity.length() * 0.8)
	tail.carry_backs(me.basis.z, Vector3.UP, 0.18)
	tail.show_points()
	tail.mat.set_shader_parameter("flash", _flash)
	if _burning >= 0.0:
		tail.mat.set_shader_parameter("burn", clampf((_burning - 0.7) / 1.9, 0.0, 1.0) * 1.1)


func _strike(delta: float, gap: Vector3) -> void:
	if _attack.has("spit"):
		_go(Vector3.ZERO, 0)
		if not _struck and _t >= _attack.hit_at:
			_struck = true
			var mouth := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("head")).origin) - global_basis.z * 0.25 + Vector3(0, 0.05, 0)
			var to: Vector3 = target.global_position + Vector3(0, 1.25, 0)
			Venom.spit(self, mouth, to, 12.0, 12.0)
		if _t >= _attack.strike:
			_enter(&"recover")
		return
	super(delta, gap)


func _come_apart(cut: BladeCut) -> void:
	var whole := tail.baked()
	Game.level.add_child(whole)
	whole.global_position = tail.points[0]
	tail.visible = false
	if Slicer.slice_node(whole, cut, {"cap": MeshSlicer.flesh_cap(), "burst": &"blood", "impulse": 2.0}).is_empty() and is_instance_valid(whole):
		get_tree().create_timer(6.0).timeout.connect(whole.queue_free)
	super(cut)


func take_death_pose() -> void:
	animator.speed = 6.0
	animator.drop = 0.72
	animator.target = {"spine": Vector3(-50, 0, 20), "chest": Vector3(-40, 0, 14), "neck": Vector3(-20, 0, 0), "head": Vector3(-30, 24, 0), "upper_arm_r": Vector3(50, 0, 24), "upper_arm_l": Vector3(40, 0, -30)}
