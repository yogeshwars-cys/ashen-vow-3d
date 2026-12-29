## Shared brain and body of the cult: senses, circling, telegraphed attacks, breaking, and coming apart along a cut.
class_name EnemyBase
extends CharacterBody3D

signal died(how: StringName)

const KINDS := {&"acolyte": "res://scripts/enemies/acolyte.gd", &"penitent": "res://scripts/enemies/penitent.gd", &"cantor": "res://scripts/enemies/cantor.gd",
	&"wretch": "res://scripts/enemies/wretch.gd", &"snake": "res://scripts/enemies/snake.gd", &"naga": "res://scripts/enemies/naga.gd"}
const MAX_ATTACKERS := 2
const REST_POSE := {"upper_arm_r": Vector3(6, 0, 4), "upper_arm_l": Vector3(6, 0, -4), "forearm_r": Vector3(18, 0, 0), "forearm_l": Vector3(18, 0, 0)}

static var _attackers: Array = []

var kind: StringName = &"acolyte"
var max_health := 45.0
var health := 45.0
var max_poise := 40.0
var poise := 40.0
var state: StringName = &"idle"
var target: Node3D
var sight := 15.0
var walk_speed := 2.4
var keep := 3.4  # circling distance
var turn_rate := 5.5
var height := 1.75
var width := 0.36
var broken_time := 2.6
var attacks: Array = []  # dictionaries, see _attack_defaults
var idle_pose := REST_POSE
var ready_pose := REST_POSE
var animator: BodyAnimator
var skeleton: Skeleton3D
var body_mesh: MeshInstance3D
var skin: ShaderMaterial
var heart: MeshInstance3D
var guard_line: MeshInstance3D
var guard_angle := -1.0
var armoured := false
var voice := "acolyte_voice"
var move_scale := 1.0

var _model: Node3D
var _t := 0.0
var _attack := {}
var _struck := false
var _cool := 1.0
var _side := 1.0
var _flash := 0.0
var _heart_light: OmniLight3D
var _knock := Vector3.ZERO
var _burning := -1.0
var _glinted := false
var _last_how: StringName = &"hit"
var _seen_t := 0.0
var _voice_t := 0.0


static func spawn(of_kind: StringName, parent: Node, pos: Vector3, yaw: float, mood := &"") -> EnemyBase:
	var scr: GDScript = load(KINDS.get(of_kind, KINDS[&"acolyte"]))
	var e: EnemyBase = scr.new()
	e.kind = of_kind
	e.position = pos
	e.rotation.y = yaw
	if mood != &"":
		e.set(&"mood", mood)
	parent.add_child(e)
	return e


func _setup() -> void:
	pass


func _ready() -> void:
	add_to_group(&"enemy")
	_setup()
	health = max_health
	poise = max_poise
	_side = 1.0 if randf() < 0.5 else -1.0
	_cool = randf_range(0.3, 0.9)
	collision_layer = Layers.mask(Layers.ENEMY)
	collision_mask = Layers.mask(Layers.WORLD) | Layers.mask(Layers.ENEMY) | Layers.mask(Layers.PLAYER)
	floor_snap_length = 0.4
	var cap := CapsuleShape3D.new()
	cap.radius = width
	cap.height = height
	var cs := CollisionShape3D.new()
	cs.shape = cap
	cs.position.y = height * 0.5
	add_child(cs)
	var area := Area3D.new()
	area.collision_layer = Layers.mask(Layers.ENEMY_HURT)
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta(&"owner_node", self)
	var hurt := CapsuleShape3D.new()
	hurt.radius = width + 0.1
	hurt.height = height + 0.1
	var hs := CollisionShape3D.new()
	hs.shape = hurt
	hs.position.y = height * 0.5
	area.add_child(hs)
	add_child(area)
	_model = _make_model()
	add_child(_model)
	skeleton = _model.find_children("*", "Skeleton3D", true, false).pop_front()
	body_mesh = _model.find_children("*", "MeshInstance3D", true, false).pop_front()
	body_mesh.extra_cull_margin = 1.5
	_dress()
	animator = BodyAnimator.new(skeleton)
	animator.target = idle_pose
	if skeleton:
		_build_heart()
	_equip()


func _make_model() -> Node3D:
	return Assets.model(String(kind))


func _equip() -> void:
	pass


func _dress() -> void:
	var old := body_mesh.get_active_material(0)
	skin = ShaderMaterial.new()
	skin.shader = preload("res://shaders/enemy_skin.gdshader")
	if old is BaseMaterial3D:
		skin.set_shader_parameter("albedo_tex", old.albedo_texture)
		skin.set_shader_parameter("normal_tex", old.normal_texture)
		skin.set_shader_parameter("roughness", old.roughness)
		skin.set_shader_parameter("metallic", old.metallic)
	body_mesh.material_override = skin


func _build_heart() -> void:
	heart = MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = 0.075
	m.height = 0.17
	m.radial_segments = 16
	m.rings = 8
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ember_heart.gdshader")
	mat.render_priority = 20
	m.material = mat
	heart.mesh = m
	heart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	heart.set_meta(&"no_slice", true)
	heart.visible = false
	animator.attach("chest", heart, Vector3.UP, Vector3.RIGHT, Vector3(0, height * 0.06, -0.06))
	_heart_light = OmniLight3D.new()
	_heart_light.light_color = Color(1.0, 0.42, 0.12)
	_heart_light.omni_range = 2.6
	_heart_light.light_energy = 0.0
	heart.add_child(_heart_light)


func attack_defaults(d: Dictionary) -> Dictionary:
	var base := {"range": 2.0, "windup": 0.55, "strike": 0.22, "recover": 0.7, "hit_at": 0.1, "damage": 12.0, "reach": 2.2, "arc": 0.2, "lunge": 0.0, "parryable": true,
		"weight": 1.0, "min_range": 0.0, "sound": "swing_light", "poise": 0.0, "kind": &"light", "speed": 22.0}
	base.merge(d, true)
	return base


func center() -> Vector3:
	return global_position + Vector3(0, height * 0.62, 0)


func alive() -> bool:
	return state != &"dead"


func alert_now() -> void:
	if state == &"idle" or state == &"patrol":
		_enter(&"alert")


# ---------------------------------------------------------------- brain

func _physics_process(delta: float) -> void:
	_t += delta
	_voice_t -= delta
	if _burning >= 0.0:
		_burn(delta)
	if state == &"dead":
		return
	_flash = maxf(0.0, _flash - delta * 7.0)
	skin.set_shader_parameter("flash", _flash)
	if target == null or not is_instance_valid(target):
		target = Game.player
	_think(delta)
	_heart_tick(delta)
	_knock = _knock.move_toward(Vector3.ZERO, 16.0 * delta)
	if not is_on_floor():
		velocity.y -= 19.0 * delta
	else:
		velocity.y = -0.3
	var before := global_position
	move_and_slide()
	var went := (global_position - before) * Vector3(1, 0, 1)
	if animator:
		var along := went.dot(-global_basis.z)
		animator.step(along if absf(along) > went.length() * 0.4 else went.length())
		animator.walk_amount = clampf(went.length() / delta / maxf(walk_speed, 0.1), 0.0, 1.0)
		animator.update(delta)
	if global_position.y < -60.0:
		_die(&"fall")


func _go(dir: Vector3, speed: float) -> void:
	velocity.x = dir.x * speed * move_scale + _knock.x
	velocity.z = dir.z * speed * move_scale + _knock.z


func _face(dir: Vector3, delta: float, rate: float) -> void:
	if dir.length_squared() > 0.001:
		rotation.y = rotate_toward(rotation.y, atan2(-dir.x, -dir.z), rate * delta)


func to_target() -> Vector3:
	if not is_instance_valid(target):
		return Vector3.FORWARD * 99.0
	return (target.global_position - global_position) * Vector3(1, 0, 1)


func _target_ok() -> bool:
	return is_instance_valid(target) and target.is_inside_tree() and not target.get(&"dead") == true


func can_see() -> bool:
	if not _target_ok() or to_target().length() > sight:
		return false
	var eye := global_position + Vector3(0, height * 0.9, 0)
	var q := PhysicsRayQueryParameters3D.create(eye, target.global_position + Vector3(0, 1.4, 0), Layers.mask(Layers.WORLD), [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _enter(next: StringName) -> void:
	if state == &"windup" or state == &"strike":
		if next != &"strike" and next != &"windup":
			_attackers.erase(self)
	state = next
	_t = 0.0
	match next:
		&"idle":
			animator.target = idle_pose
		&"alert":
			_say(true)
			animator.target = ready_pose
		&"chase", &"circle":
			animator.target = ready_pose
			animator.speed = 9.0
			animator.drop = 0.0
		&"broken":
			_attack = {}
			animator.target = {"hips": Vector3(8, 0, 0), "spine": Vector3(14, 0, 6), "chest": Vector3(20, 0, 0), "head": Vector3(28, 14, 0), "upper_arm_r": Vector3(-24, 0, 34),
				"upper_arm_l": Vector3(-24, 0, -34), "forearm_r": Vector3(12, 0, 0), "forearm_l": Vector3(12, 0, 0), "thigh_r": Vector3(18, 0, 6), "thigh_l": Vector3(24, 0, -6),
				"shin_r": Vector3(-104, 0, 0), "shin_l": Vector3(-108, 0, 0), "foot_r": Vector3(6, 0, 0), "foot_l": Vector3(8, 0, 0)}
			animator.drop = height * 0.215
			animator.speed = 13.0
			Sfx.play("enemy_hurt", center())


func _think(delta: float) -> void:
	var gap := to_target()
	var dist := gap.length()
	match state:
		&"idle":
			_go(Vector3.ZERO, 0)
			if can_see():
				_seen_t += delta
				if _seen_t > 0.15:
					_enter(&"alert")
		&"alert":
			_go(Vector3.ZERO, 0)
			_face(gap, delta, turn_rate)
			if _t > 0.55:
				_enter(&"chase")
		&"chase", &"circle":
			_hunt(delta, gap, dist)
		&"windup":
			_windup(delta, gap)
		&"strike":
			_strike(delta, gap)
		&"recover":
			_go(Vector3.ZERO, 0)
			_face(gap, delta, turn_rate * 0.4)
			if _t > 0.12:
				animator.speed = 6.0
				animator.target = ready_pose
			if _t >= _attack.get("recover", 0.6):
				_cool = randf_range(0.5, 1.3)
				_enter(&"circle")
		&"stagger":
			_go(Vector3.ZERO, 0)
			if _t > 0.45:
				_enter(&"circle")
		&"broken":
			_go(Vector3.ZERO, 0)
			if _t > broken_time:
				poise = max_poise
				_cool = 0.6
				_enter(&"circle")


func _hunt(delta: float, gap: Vector3, dist: float) -> void:
	if not _target_ok():
		_go(Vector3.ZERO, 0)
		return
	_cool -= delta
	_face(gap, delta, turn_rate)
	if _voice_t <= 0.0:
		_say(false)
	var dir := gap.normalized()
	var pick := _choose(dist)
	if _cool <= 0.0 and not pick.is_empty() and _take_token():
		_attack = pick
		_struck = false
		_glinted = false
		_enter(&"windup")
		animator.speed = 11.0
		animator.target = _attack.wind_pose
		Sfx.play("enemy_windup", center(), -4.0, 0.8 if _attack.kind == &"heavy" else 1.0)
		return
	var closing := _cool < 0.35 and (_attackers.size() < MAX_ATTACKERS or _attackers.has(self))
	var want := keep if not closing else _nearest_range()
	var push := 0.0
	if dist > want + (0.05 if closing else 0.4):
		push = 1.0
	elif dist < want - 0.5:
		push = -0.7
	if _t > 2.4:
		_t = 0.0
		if randf() < 0.45:
			_side = -_side
	var move := dir * push + dir.cross(Vector3.UP) * _side * (0.55 if absf(push) < 0.5 else 0.18)
	move = _steer(move) + _apart()
	_go(move.limit_length(1.0), walk_speed * (1.45 if dist > keep + 3.0 else 1.0))


func _nearest_range() -> float:
	var r := 99.0
	for a: Dictionary in attacks:
		r = minf(r, a.range)
	return r - 0.25


func _choose(dist: float) -> Dictionary:
	var pool: Array = []
	var sum := 0.0
	for a: Dictionary in attacks:
		if dist <= a.range and dist >= a.min_range:
			pool.append(a)
			sum += a.weight
	var roll := randf() * sum
	for a: Dictionary in pool:
		roll -= a.weight
		if roll <= 0.0:
			return a
	return {}


func _take_token() -> bool:
	_attackers = _attackers.filter(func(e: Variant) -> bool: return is_instance_valid(e) and (e.state == &"windup" or e.state == &"strike" or e == self))
	if _attackers.has(self):
		return true
	if _attackers.size() >= MAX_ATTACKERS:
		return false
	_attackers.append(self)
	return true


## Slides around whatever is in the way.
func _steer(move: Vector3) -> Vector3:
	if move.length_squared() < 0.01:
		return move
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3(0, 0.6, 0)
	for turn in [0.0, 0.6, -0.6, 1.2, -1.2]:
		var d := move.rotated(Vector3.UP, turn * _side)
		var q := PhysicsRayQueryParameters3D.create(from, from + d.normalized() * 1.3, Layers.mask(Layers.WORLD), [get_rid()])
		if space.intersect_ray(q).is_empty():
			# never step off a ledge
			var down := PhysicsRayQueryParameters3D.create(from + d.normalized() * 1.0, from + d.normalized() * 1.0 + Vector3.DOWN * 2.2, Layers.mask(Layers.WORLD), [get_rid()])
			if not space.intersect_ray(down).is_empty():
				return d
	return Vector3.ZERO


func _apart() -> Vector3:
	var out := Vector3.ZERO
	for e: Node3D in get_tree().get_nodes_in_group(&"enemy"):
		if e == self or not e.alive():
			continue
		var d := (global_position - e.global_position) * Vector3(1, 0, 1)
		if d.length() < 1.7 and d.length() > 0.01:
			out += d.normalized() * (1.7 - d.length())
	return out


func _windup(delta: float, gap: Vector3) -> void:
	_go(Vector3.ZERO, 0)
	_face(gap, delta, turn_rate * 1.1)
	if not _glinted and _t > _attack.windup - 0.24:
		_glinted = true
		_glint()
	if _t >= _attack.windup:
		_enter(&"strike")
		animator.speed = _attack.speed
		animator.target = _attack.hit_pose
		Sfx.play(_attack.sound, center())


func _strike(_delta: float, gap: Vector3) -> void:
	var forward := -global_basis.z
	var run: float = _attack.lunge if gap.length() > 1.25 else 0.0
	_go(forward, run / maxf(move_scale, 0.01))
	if not _struck and _t >= _attack.hit_at:
		if _try_hit():
			_struck = true
	if state == &"strike" and _t >= _attack.strike:
		_enter(&"recover")


func _try_hit() -> bool:
	var gap := to_target()
	if not _target_ok() or gap.length() > _attack.reach or absf(target.global_position.y - global_position.y) > 1.9:
		return false
	if gap.normalized().dot(-global_basis.z) < _attack.arc:
		return false
	var hit := HitInfo.new()
	hit.damage = _attack.damage
	hit.kind = _attack.kind
	hit.direction = gap.normalized()
	hit.point = target.global_position + Vector3(0, 1.2, 0)
	hit.source = self
	hit.parryable = _attack.parryable
	var got: StringName = target.take_hit(hit)
	if got == &"parried":
		on_parried()
	return got != &"immune"


func on_parried() -> void:
	_knock = global_basis.z * 3.0
	poise -= 45.0 if armoured else 100.0
	if poise <= 0.0:
		_enter(&"broken")
	else:
		_enter(&"stagger")
		animator.target = {"chest": Vector3(24, 20, 0), "spine": Vector3(12, 0, 0), "upper_arm_r": Vector3(-30, 0, 50), "head": Vector3(14, 0, 0)}
		animator.speed = 20.0


func _glint() -> void:
	var at := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("hand_r")).origin)
	Slicer.burst(&"glint", at, Vector3.UP)


func _say(loud: bool) -> void:
	_voice_t = randf_range(3.5, 8.0)
	Sfx.play(voice, center(), 0.0 if loud else -7.0, randf_range(0.92, 1.08))


func _heart_tick(delta: float) -> void:
	if heart == null:
		return
	var seen: bool = state == &"broken"
	heart.visible = seen
	var pow_to := 0.0
	if seen:
		pow_to = 1.6 if is_instance_valid(target) and target.get(&"blade_mode") == true else 0.9
	_heart_light.light_energy = lerpf(_heart_light.light_energy, pow_to * 1.6, 1.0 - exp(-delta * 9.0))
	(heart.mesh as SphereMesh).material.set_shader_parameter("power", pow_to)
	skin.set_shader_parameter("inner", 0.6 if seen else 0.0)
	if guard_line:
		guard_line.visible = armoured and state != &"dead"


# ---------------------------------------------------------------- being hit

func take_hit(hit: HitInfo) -> StringName:
	if state == &"dead":
		return &"dead"
	if state == &"idle":
		_enter(&"alert")
	if animator:
		animator.shove(global_basis.inverse() * hit.direction, 190.0 if hit.kind == &"heavy" else 120.0)
	if armoured and state != &"broken":
		poise -= hit.poise * (1.6 if hit.kind == &"heavy" else 0.75)
		Slicer.burst(&"sparks", hit.point, -hit.direction)
		Sfx.play("hit_armor", hit.point)
		if poise <= 0.0:
			_knock = hit.direction * Vector3(1, 0, 1) * 2.5
			_enter(&"broken")
			return &"hit"
		return &"blocked"
	_flash = 1.0
	health -= hit.damage * (1.5 if state == &"broken" else 1.0)
	poise -= hit.poise
	_knock = hit.direction * Vector3(1, 0, 1) * (4.5 if hit.kind == &"heavy" else 2.4)
	Slicer.burst(&"blood", hit.point, hit.direction)
	Sfx.play("hit_flesh", hit.point)
	if health <= 0.0:
		_die(&"hit")
		return &"dead"
	if state != &"broken":
		if poise <= 0.0:
			_enter(&"broken")
		elif state != &"strike" or hit.kind == &"heavy":
			if max_poise < 100.0:
				_enter(&"stagger")
				Sfx.play("enemy_hurt", center(), -4.0)
	return &"hit"


func heart_position() -> Vector3:
	return heart.global_position if heart else center()


func on_blade_cut(cut: BladeCut) -> StringName:
	if state == &"dead":
		return &"ignored"
	if state == &"idle":
		_enter(&"alert")
	if state == &"broken" and absf(cut.plane.distance_to(heart_position())) < 0.13:
		_come_apart(cut)
		return &"core"
	if armoured and state != &"broken":
		var deg := rad_to_deg(atan2(cut.stroke.y, cut.stroke.x))
		if absf(angle_difference(deg_to_rad(deg * 2.0), deg_to_rad(guard_angle * 2.0))) * 0.5 > deg_to_rad(25.0):
			Slicer.burst(&"sparks", center() - global_basis.z * width, -global_basis.z)
			return &"blocked"
		_split_armour(cut)
		return &"cut"
	_come_apart(cut)
	return &"cut"


func _split_armour(_cut: BladeCut) -> void:
	armoured = false


func _come_apart(cut: BladeCut) -> void:
	_drop_things()
	var made := Slicer.slice_node(_model, cut, {"cap": MeshSlicer.flesh_cap(), "burst": &"blood", "sfx": "slice_wet", "impulse": 2.4})
	if made.is_empty():
		take_death_pose()
	else:
		Slicer.burst(&"light", center(), Vector3.UP)
		for m in made:
			m.linear_velocity += -global_basis.z * -0.4 + velocity * 0.4
			m.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 1.4
	_die(&"cut", not made.is_empty())


## Weapons fall to the floor on their own.
func _drop_things() -> void:
	if skeleton == null:
		return
	for at: BoneAttachment3D in skeleton.find_children("*", "BoneAttachment3D", true, false):
		for thing: Node in at.get_children():
			if thing == heart or not thing.has_meta(&"drops"):
				continue
			var xf: Transform3D = thing.global_transform
			at.remove_child(thing)
			var rb := RigidBody3D.new()
			rb.collision_layer = Layers.mask(Layers.DEBRIS)
			rb.collision_mask = Layers.mask(Layers.WORLD)
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(0.12, 0.7, 0.08)
			cs.shape = bs
			cs.position.y = 0.3
			rb.add_child(cs)
			rb.add_child(thing)
			thing.transform = Transform3D.IDENTITY
			get_parent().add_child(rb)
			rb.global_transform = xf.orthonormalized()
			rb.linear_velocity = Vector3(randf_range(-1, 1), 1.5, randf_range(-1, 1))
			rb.angular_velocity = Vector3(randf_range(-4, 4), 2, randf_range(-4, 4))
			get_tree().create_timer(14.0).timeout.connect(rb.queue_free)


func take_death_pose() -> void:
	animator.speed = 7.0
	animator.drop = height * 0.40
	animator.target = {"spine": Vector3(-46, 0, 14), "chest": Vector3(-34, 0, 8), "head": Vector3(-36, 20, 0), "thigh_r": Vector3(62, 0, 8), "thigh_l": Vector3(48, 0, -12),
		"shin_r": Vector3(-128, 0, 0), "shin_l": Vector3(-118, 0, 0), "upper_arm_r": Vector3(30, 0, 18), "upper_arm_l": Vector3(26, 0, -14), "forearm_r": Vector3(10, 0, 0)}


func _die(how: StringName, gone := false) -> void:
	if state == &"dead":
		return
	_attackers.erase(self)
	state = &"dead"
	_last_how = how
	collision_layer = 0
	for a in find_children("*", "Area3D", true, false):
		a.set_deferred("collision_layer", 0)
	velocity = Vector3.ZERO
	Sfx.play("enemy_death", center())
	if heart:
		heart.visible = false
	if guard_line:
		guard_line.visible = false
	remove_from_group(&"enemy")
	died.emit(how)
	Game.enemy_killed.emit(self, how)
	if gone:
		get_tree().create_timer(0.6).timeout.connect(queue_free)
	else:
		_drop_things()
		take_death_pose()
		_burning = 0.0


func _burn(delta: float) -> void:
	_burning += delta
	animator.walk_amount = 0.0
	animator.update(delta)
	var k := clampf((_burning - 0.7) / 1.9, 0.0, 1.0)
	skin.set_shader_parameter("burn", k * 1.1)
	if k > 0.0 and int(_burning * 60.0) % 14 == 0:
		Slicer.burst(&"light", global_position + Vector3(randf_range(-0.3, 0.3), randf_range(0.1, 0.8), randf_range(-0.3, 0.3)), Vector3.UP)
	if k >= 1.0:
		queue_free()


func _exit_tree() -> void:
	_attackers.erase(self)
