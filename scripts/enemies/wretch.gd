## One of the dead of Atarax, up again. Slow, rotten, many. Some walk, some drag themselves, some only seem to be dead.
## mood: roam, crawl, feast (busy with a body), lie (one of the corpses until someone comes close)
class_name Wretch
extends EnemyBase

var mood: StringName = &"roam"
var home := Vector3.ZERO
var _goal := Vector3.INF
var _rest := 0.0
var _low := 0.0  # how far down it is: 1 on its belly
var _rise := 0.0
var _phase := randf() * TAU
var _strolls := Vector3.ZERO


func _setup() -> void:
	kind = &"wretch"
	home = position
	max_health = 34.0
	max_poise = 30.0
	width = 0.30
	height = 1.70
	walk_speed = randf_range(1.0, 1.7)
	keep = 1.8
	sight = 13.0
	turn_rate = 2.6
	voice = "dead_moan"
	var hang := randf_range(8, 24)
	idle_pose = {"spine": Vector3(-14, 0, 7), "chest": Vector3(-16, 6, 5), "neck": Vector3(-6, 0, 0), "head": Vector3(-14, 10, 22), "upper_arm_r": Vector3(hang + 10, 0, 8), "forearm_r": Vector3(18, 0, 0),
		"upper_arm_l": Vector3(hang, 0, -6), "forearm_l": Vector3(12, 0, 0), "hand_r": Vector3(14, 0, 0), "hand_l": Vector3(20, 0, 0), "thigh_r": Vector3(10, 0, 4), "shin_r": Vector3(-20, 0, 0), "thigh_l": Vector3(4, 0, -4), "shin_l": Vector3(-12, 0, 0)}
	ready_pose = {"spine": Vector3(-20, 0, -4), "chest": Vector3(-16, -8, 0), "neck": Vector3(8, 0, 0), "head": Vector3(28, 8, -18), "upper_arm_r": Vector3(78, 0, 14), "forearm_r": Vector3(24, 0, 0),
		"upper_arm_l": Vector3(62, 0, -18), "forearm_l": Vector3(38, 0, 0), "hand_r": Vector3(-22, 0, 0), "hand_l": Vector3(-16, 0, 0), "thigh_r": Vector3(12, 0, 4), "shin_r": Vector3(-24, 0, 0), "thigh_l": Vector3(8, 0, -4), "shin_l": Vector3(-18, 0, 0)}
	attacks = [
		attack_defaults({"range": 1.9, "windup": 0.72, "damage": 9.0, "reach": 2.0, "lunge": 2.6, "strike": 0.30, "recover": 0.95, "sound": "enemy_windup",
			"wind_pose": {"spine": Vector3(8, 0, 0), "chest": Vector3(12, 16, 0), "head": Vector3(26, -10, 0), "upper_arm_r": Vector3(150, 0, 30), "forearm_r": Vector3(40, 0, 0), "upper_arm_l": Vector3(110, 0, -30), "forearm_l": Vector3(50, 0, 0), "thigh_r": Vector3(20, 0, 0), "shin_r": Vector3(-30, 0, 0)},
			"hit_pose": {"spine": Vector3(-38, 0, 0), "chest": Vector3(-30, -10, 0), "head": Vector3(40, 0, 0), "upper_arm_r": Vector3(66, 0, 4), "forearm_r": Vector3(16, 0, 0), "upper_arm_l": Vector3(58, 0, -4), "forearm_l": Vector3(20, 0, 0), "thigh_l": Vector3(24, 0, 0), "shin_l": Vector3(-30, 0, 0)}}),
	]
	match mood:
		&"crawl":
			_low = 1.0
			height = 0.75
			width = 0.36
			walk_speed = randf_range(0.8, 1.2)
			max_health = 24.0
			sight = 10.0
			attacks[0].reach = 1.75
			attacks[0].range = 1.6
			attacks[0].lunge = 3.4
		&"lie":
			_low = 1.0
			sight = 5.2
		&"feast":
			idle_pose = {"spine": Vector3(-30, 0, 0), "chest": Vector3(-34, 0, 0), "neck": Vector3(-14, 0, 0), "head": Vector3(-20, 0, 0), "upper_arm_r": Vector3(64, 0, 6), "forearm_r": Vector3(44, 0, 0), "upper_arm_l": Vector3(52, 0, -6), "forearm_l": Vector3(66, 0, 0),
				"thigh_r": Vector3(74, 0, 10), "shin_r": Vector3(-148, 0, 0), "thigh_l": Vector3(66, 0, -10), "shin_l": Vector3(-146, 0, 0), "foot_r": Vector3(-40, 0, 0), "foot_l": Vector3(-40, 0, 0)}
			sight = 8.0


func _dress() -> void:
	skin = SnakeBody.rot_skin(randf_range(0.85, 1.3))
	skin.set_shader_parameter("tint", Vector3(randf_range(0.85, 1.1), randf_range(0.9, 1.1), randf_range(0.8, 1.05)))
	body_mesh.material_override = skin


func _equip() -> void:
	if mood == &"feast":
		animator.drop = 0.42
	if mood == &"lie":
		_stand(0.6)
	_settle(0.0)


func _think(delta: float) -> void:
	if state == &"idle" and mood != &"lie" and mood != &"feast":
		_wander(delta)
	if state == &"idle" and _voice_t <= 0.0 and mood != &"lie":
		_say(false)
		_voice_t = randf_range(6.0, 16.0)
	if state == &"chase" and mood == &"feast":
		animator.drop = 0.0
	super(delta)


## Goes nowhere in particular, stops, goes on.
func _wander(delta: float) -> void:
	_rest -= delta
	if _rest > 0.0:
		return
	if _goal == Vector3.INF or ((_goal - global_position) * Vector3(1, 0, 1)).length() < 0.8:
		_rest = randf_range(0.5, 5.0)
		_goal = home + Vector3(randf_range(-9, 9), 0, randf_range(-9, 9))
		return
	var d := ((_goal - global_position) * Vector3(1, 0, 1)).normalized()
	d = _steer(d)
	if d == Vector3.ZERO:
		_goal = home
		_rest = 1.5
		return
	_face(d, delta, 1.4)
	_strolls = d


func _go(dir: Vector3, speed: float) -> void:
	if state == &"idle" and _strolls != Vector3.ZERO:
		super(_strolls, walk_speed * 0.5)
		_strolls = Vector3.ZERO
		return
	super(dir, speed)


func _physics_process(delta: float) -> void:
	super(delta)
	if state == &"dead":
		return
	if mood == &"lie" and state != &"idle":  # it gets up
		_rise = minf(1.0, _rise + delta / 1.5)
		move_scale = 0.0 if _rise < 1.0 else 1.0
		_low = 1.0 - smoothstep(0.0, 1.0, _rise)
		if _rise < 1.0:
			_cool = maxf(_cool, 0.6)
		elif _short:
			_stand(height)
	_settle(delta)


var _short := false


## How tall it is to be bumped into and struck.
func _stand(tall: float) -> void:
	_short = tall < height
	for cs: CollisionShape3D in find_children("*", "CollisionShape3D", true, false):
		var cap := cs.shape as CapsuleShape3D
		if cap:
			cap.height = maxf(tall, cap.radius * 2.0)
			cs.position.y = cap.height * 0.5


func _settle(delta: float) -> void:
	_phase += delta * (1.2 + velocity.length() * 2.6)
	_model.rotation.x = -1.42 * _low
	_model.position = Vector3(0, 0.13 * _low, 0.85 * _low)
	if _low > 0.5 and (state == &"idle" or state == &"chase" or state == &"circle" or state == &"alert"):
		if mood == &"lie":
			animator.target = {"head": Vector3(4, 60, 0), "upper_arm_r": Vector3(140, 0, 40), "forearm_r": Vector3(40, 0, 0), "upper_arm_l": Vector3(8, 0, -20), "thigh_l": Vector3(20, 0, -24), "shin_l": Vector3(-50, 0, 0)}
		else:
			var s := sin(_phase)
			animator.walk_amount *= 0.25
			animator.target = {"spine": Vector3(10, s * 9, 0), "chest": Vector3(16, s * 12, 0), "neck": Vector3(26, 0, 0), "head": Vector3(38, -s * 10, s * 8), "upper_arm_r": Vector3(118 + s * 42, 0, 26), "forearm_r": Vector3(44 - s * 34, 0, 0),
				"upper_arm_l": Vector3(118 - s * 42, 0, -26), "forearm_l": Vector3(44 + s * 34, 0, 0), "thigh_r": Vector3(8 + s * 10, 0, 12), "shin_r": Vector3(-14, 0, 0), "thigh_l": Vector3(2, 0, -9)}


func take_death_pose() -> void:
	if _low > 0.5:
		animator.speed = 5.0
		animator.target = {"head": Vector3(-6, 40, 0), "upper_arm_r": Vector3(150, 0, 30), "upper_arm_l": Vector3(60, 0, -40)}
	else:
		super()
