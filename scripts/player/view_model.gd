## Hands and sword in front of the lens. Every pose is a grip point, a blade direction and an edge direction in camera
## space, so any slash angle can be played. The blade tip really travels the plane that does the hitting.
class_name ViewModel
extends Node3D

const LAYER := 2
const IDLE := {
	&"longsword": [Vector3(0.23, -0.27, -0.52), Vector3(-0.10, 0.80, -0.62), Vector3(0.9, 0.3, 0.1)],
	&"greatsword": [Vector3(0.27, -0.31, -0.50), Vector3(0.34, 0.90, -0.10), Vector3(0.95, -0.35, 0.2)],
	&"rapier": [Vector3(0.21, -0.23, -0.50), Vector3(-0.20, 0.34, -0.92), Vector3(0.3, 1.0, 0.2)],
}

var player: Player
var kind: StringName = &""

var _sword: Node3D
var _length := 1.0
var _arm_r: Node3D
var _arm_l: Node3D
var _vial: Node3D
var _mats: Array[ShaderMaterial] = []
var _sword_mats: Array[ShaderMaterial] = []
var _pos := Vector3(0.2, -0.9, -0.4)
var _dir := Vector3(0, 1, -0.2)
var _edge := Vector3(0, 0, -1)
var _act: StringName = &""
var _t := 0.0
var _data := {}
var _s := Vector3.RIGHT
var _from: Array = []
var _cut_t := 9.0
var _stance := Vector3.RIGHT
var _swap := 1.0
var _next: StringName = &""
var _lag := Vector2.ZERO
var _lag_v := Vector2.ZERO
var _kick := Vector3.ZERO
var _kick_v := Vector3.ZERO
var _bob := 0.0
var _bob_amt := 0.0
var _idle_t := 0.0
var _trail: MeshInstance3D
var _trail_mesh := ImmediateMesh.new()
var _trail_mat: ShaderMaterial
var _pts: Array = []  # [base, tip, age]


func setup(p: Player) -> void:
	player = p
	_arm_r = _hand()
	_arm_l = _hand()
	_vial = _make_vial()
	add_child(_vial)
	var light := OmniLight3D.new()
	light.position = Vector3(-0.35, 0.45, 0.1)
	light.omni_range = 3.0
	light.light_energy = 0.5
	light.light_color = Color(1.0, 0.9, 0.78)
	light.light_cull_mask = 1 << (LAYER - 1)
	add_child(light)
	_trail = MeshInstance3D.new()
	_trail.top_level = true
	_trail.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_trail.mesh = _trail_mesh
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail.extra_cull_margin = 100.0
	_trail_mat = ShaderMaterial.new()
	_trail_mat.shader = preload("res://shaders/blade_trail.gdshader")
	add_child(_trail)


func _hand() -> Node3D:
	var n := Assets.model("gauntlet_arm")
	add_child(n)
	_mats.append_array(_dress(n, 0.42, 0.75, 0.52, 0.0))
	return n


## Swaps imported materials for the depth-safe steel shader, keeping their painted textures.
func _dress(root: Node3D, rough: float, metal: float, burn_from: float, burn_to: float) -> Array[ShaderMaterial]:
	var made: Array[ShaderMaterial] = []
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		mi.layers = 1 << (LAYER - 1)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 2.0
		var old := mi.get_active_material(0)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/steel_blade.gdshader")
		if old is BaseMaterial3D:
			mat.set_shader_parameter("albedo_tex", old.albedo_texture)
			mat.set_shader_parameter("normal_tex", old.normal_texture)
		mat.set_shader_parameter("roughness", rough)
		mat.set_shader_parameter("metallic", metal)
		mat.set_shader_parameter("burn_from", burn_from)
		mat.set_shader_parameter("burn_to", burn_to)
		mi.material_override = mat
		made.append(mat)
	return made


func _make_vial() -> Node3D:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.012
	c.bottom_radius = 0.03
	c.height = 0.12
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.35, 0.02, 0.02)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.25, 0.08)
	m.emission_energy_multiplier = 1.6
	m.roughness = 0.1
	c.material = m
	mi.mesh = c
	mi.layers = 1 << (LAYER - 1)
	mi.position.y = 0.06
	root.add_child(mi)
	root.visible = false
	return root


func equip(id: StringName, instant := false) -> void:
	_next = id
	if instant:
		_load_sword()
		_swap = 0.5
	else:
		_swap = 0.0
		_act = &""


func _load_sword() -> void:
	if is_instance_valid(_sword):
		_sword.queue_free()
	kind = _next
	var data := WeaponData.of(kind)
	_length = data.length
	_sword = Assets.model(data.model)
	add_child(_sword)
	_sword_mats = _dress(_sword, 0.3, 0.85, -0.2, _length)
	_pts.clear()
	set_ash(player.ash)


func set_ash(amount: float) -> void:
	for m in _mats:
		m.set_shader_parameter("ash", amount)
	for m in _sword_mats:
		m.set_shader_parameter("ash", maxf(0.0, amount * 1.15 - 0.35))


# ---------------------------------------------------------------- called by the player

func swing(stroke: Vector2, data: Dictionary) -> void:
	_act = &"swing"
	_t = 0.0
	_data = data
	_s = Vector3(stroke.x, stroke.y, 0.0)
	_from = [_pos, _dir, _edge]


func blade_cut(stroke: Vector2) -> void:
	_s = Vector3(stroke.x, stroke.y, 0.0)
	_stance = _s
	_cut_t = 0.0


func parry() -> void:
	_act = &"parry"
	_t = 0.0


func drink() -> void:
	_act = &"drink"
	_t = 0.0


func drop() -> void:
	_act = &"drop"
	_t = 0.0


func clash() -> void:
	_kick_v += Vector3(0.6, 0.5, 2.6)


func recoil(amount: float) -> void:
	_kick_v += Vector3(-_s.x, -_s.y, 1.4) * 1.6 * amount


func looked(rad: Vector2) -> void:
	_lag_v += Vector2(-rad.x, rad.y) * 3.2


func landed(force: float) -> void:
	_kick_v += Vector3(0, -1.5 * force, 0)


func walk(speed: float, delta: float) -> void:
	_bob += speed * delta * 3.06
	_bob_amt = move_toward(_bob_amt, clampf(speed / 4.6, 0.0, 1.0), delta * 5.0)


# ---------------------------------------------------------------- poses

## Where the grip, blade and edge are when the blade has turned `a` radians past the crosshair along stroke `s`.
func _arc(s: Vector3, a: float) -> Array:
	var fwd := Vector3.FORWARD
	var on_plane := fwd * cos(a) + s * sin(a)
	var grip := Vector3(0.05, -0.15, -0.42) + s * sin(a) * 0.27 + fwd * cos(a) * 0.12
	grip.x += 0.15 * absf(s.y) * (1.0 - cos(a))
	grip.y -= 0.12 * maxf(0.0, s.y * sin(a))
	if absf(a) > 1.2:
		grip += Vector3(0, 0, 0.05)
	return [grip, (on_plane * 1.7 - grip).normalized(), (s * cos(a) - fwd * sin(a)).normalized()]


func _swing_pose(t: float) -> Array:
	var a: float = _data.startup
	var b: float = a + _data.active
	var c: float = b + _data.recovery
	if _data.thrust:
		var back := [Vector3(0.20, -0.17, -0.27) - _s * 0.07, Vector3(-0.09, 0.09, -1).normalized(), Vector3(0.3, 1, 0)]
		var out := [Vector3(0.05, -0.11, -0.92) + _s * 0.03, Vector3(-0.02, 0.05, -1).normalized(), Vector3(0.3, 1, 0)]
		if t < a:
			return _mix(_from, back, _out(t / a))
		if t < b:
			return _mix(back, out, _out((t - a) / (b - a)))
		return _mix(out, _idle(), smoothstep(0.15, 1.0, (t - b) / (c - b)))
	var start := deg_to_rad(-92.0)
	var stop := deg_to_rad(74.0)
	if t < a:
		return _mix(_from, _arc(_s, start), _out(t / a))
	if t < b:
		var k := (t - a) / (b - a)
		return _arc(_s, lerpf(start, stop, k * k * (3.0 - 2.0 * k) * 0.6 + k * 0.4))
	var k2 := (t - b) / (c - b)
	var follow := _arc(_s, stop + 0.32 * _out(minf(k2 * 2.0, 1.0)))
	return _mix(follow, _idle(), smoothstep(0.3, 1.0, k2))


func _idle() -> Array:
	return IDLE.get(kind, IDLE[&"longsword"])


func _out(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)


func _mix(a: Array, b: Array, k: float) -> Array:
	var d: Vector3 = a[1].normalized()
	var e: Vector3 = b[1].normalized()
	var dir := d.slerp(e, k) if d.dot(e) > -0.98 else d.lerp(e, k).normalized()
	return [a[0].lerp(b[0], k), dir, a[2].lerp(b[2], k)]


# ---------------------------------------------------------------- frame

func _process(delta: float) -> void:
	if player == null or _sword == null and _next == &"":
		return
	var real := TimeFx.real_delta(delta)
	_idle_t += delta
	_swap_step(delta)
	for p in _pts:
		p[2] += (real if player.blade_mode else delta) / (0.16 if player.blade_mode else 0.13)
	while _pts.size() > 0 and _pts[0][2] >= 1.0:
		_pts.pop_front()
	var pose := _idle()
	var direct := false
	var before := _t
	_t += delta
	if player.blade_mode or _cut_t < 0.2:
		_cut_t += real
		_stance = _stance.lerp(Vector3(player.blade_stroke.x, player.blade_stroke.y, 0), 1.0 - exp(-real * 16.0))
		if _stance.length() < 0.2:
			_stance = Vector3(player.blade_stroke.x, player.blade_stroke.y, 0)
		if _cut_t < 0.085:
			for i in 7:
				_sample(_arc(_s, lerpf(-1.35, 1.3, clampf((_cut_t - real * (1.0 - i / 6.0)) / 0.085, 0.0, 1.0))))
			pose = _arc(_s, lerpf(-1.35, 1.3, _cut_t / 0.085))
		else:
			pose = _mix(_arc(_s, 1.35), _arc(_stance.normalized(), -1.18), smoothstep(0.12, 0.34, _cut_t) if _cut_t < 5.0 else 1.0)
		direct = _cut_t < 0.34
	else:
		_cut_t = 9.0
		match _act:
			&"swing":
				var end: float = _data.startup + _data.active + _data.recovery
				if _t >= end or not player.swinging():
					_act = &""
				else:
					pose = _swing_pose(_t)
					direct = true
					if _t > _data.startup and before < _data.startup + _data.active:
						for i in 7:
							var ts := clampf(lerpf(before, _t, i / 6.0), _data.startup, _data.startup + _data.active)
							_sample(_swing_pose(ts))
			&"parry":
				var up := _out(_t / 0.07) * (1.0 - smoothstep(0.24, 0.42, _t))
				pose = _mix(pose, [Vector3(0.20, -0.15, -0.50), Vector3(-0.93, 0.34, -0.16), Vector3(0.1, 0.2, -1)], up)
				direct = true
				if _t > 0.42:
					_act = &""
			&"drink":
				if _t > 0.95:
					_act = &""
				pose = _mix(pose, [Vector3(0.34, -0.62, -0.42), Vector3(0.2, 0.7, -0.6), Vector3(0, 0, -1)], smoothstep(0.0, 0.2, _t) * (1.0 - smoothstep(0.7, 0.95, _t)))
			&"drop":
				pose = [Vector3(0.4, -0.5 - _t * 0.8, -0.6), Vector3(-0.9, 0.1, -0.5), Vector3(0, 1, 0)]
	var k := 1.0 if direct else 1.0 - exp(-(real if player.blade_mode else delta) * 15.0)
	_pos = _pos.lerp(pose[0], k)
	_dir = _dir.slerp(pose[1].normalized(), k).normalized() if _dir.dot(pose[1]) > -0.98 else pose[1]
	_edge = _edge.lerp(pose[2], k)
	_springs(minf(real, 0.033))
	_place()
	_draw_trail()


func _swap_step(delta: float) -> void:
	if _swap >= 1.0:
		return
	var before := _swap
	_swap = minf(1.0, _swap + delta / 0.42)
	if before < 0.5 and _swap >= 0.5:
		_load_sword()


func _springs(dt: float) -> void:
	_lag_v += (-_lag * 130.0 - _lag_v * 17.0) * dt
	_lag = (_lag + _lag_v * dt).limit_length(0.16)
	_kick_v += (-_kick * 170.0 - _kick_v * 16.0) * dt
	_kick = (_kick + _kick_v * dt).limit_length(0.3)


func _place() -> void:
	if not is_instance_valid(_sword):
		return
	var calm := 0.35 if _act == &"swing" or player.blade_mode else 1.0
	var bob := Vector3(cos(_bob * 0.5) * 0.013, -absf(sin(_bob * 0.5)) * 0.017, 0) * _bob_amt * calm
	var breath := Vector3(0, sin(_idle_t * 1.7) * 0.004, 0) * calm
	var hide := sin(_swap * PI) if _swap < 1.0 else 0.0
	var grip := _pos + bob + breath + Vector3(_lag.x * 0.35, _lag.y * 0.3, 0) * calm + _kick * 0.35 + Vector3(0.05, -0.55, 0.1) * hide
	var dir := (_dir + Vector3(_lag.x * 1.1, _lag.y * 0.8, 0) * calm + _kick * 0.6).normalized()
	_sword.transform = _frame(grip, dir, _edge)
	_vial.visible = _act == &"drink"
	_place_arm(_arm_r, grip, dir, Vector3(0.40, -0.78, 0.16), false)
	if _act == &"drink":
		var lift := smoothstep(0.05, 0.3, _t) * (1.0 - smoothstep(0.75, 0.95, _t))
		var at := Vector3(-0.30, -0.62, -0.42).lerp(Vector3(-0.07, -0.13, -0.33), lift)
		var tip := Vector3(0.1, 1.0, 0.1).lerp(Vector3(0.55, 0.35, 0.75), smoothstep(0.25, 0.5, _t)).normalized()
		_vial.transform = _frame(at, tip, Vector3.RIGHT)
		_place_arm(_arm_l, at, tip, Vector3(-0.46, -0.8, 0.1), true)
	elif WeaponData.of(kind).two_hands:
		_place_arm(_arm_l, grip - dir * 0.135, dir, Vector3(-0.40, -0.80, 0.14), true)
	else:
		_place_arm(_arm_l, Vector3(-0.36, -0.60, -0.36) + bob, Vector3(0.2, 0.3, -1), Vector3(-0.5, -0.95, 0.1), true)


## The fist's hollow runs along the arm's own Z, so the grip goes through the fingers.
func _place_arm(arm: Node3D, grip: Vector3, along: Vector3, elbow: Vector3, left: bool) -> void:
	var y := (grip - elbow).normalized()
	var z := (along - y * along.dot(y))
	z = z.normalized() if z.length() > 0.05 else Vector3.FORWARD
	var x := y.cross(z).normalized()
	var size := 0.92
	arm.transform = Transform3D(Basis(x * (-size if left else size), y * size * 1.12, z * size), grip - y * 0.435 * size * 1.12)


func _frame(at: Vector3, dir: Vector3, edge: Vector3) -> Transform3D:
	var y := dir.normalized()
	var x := edge - y * edge.dot(y)
	x = x.normalized() if x.length() > 0.02 else y.cross(Vector3.RIGHT).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), at)


## Direction the blade tip points in, for tests.
func blade_direction() -> Vector3:
	return _dir


func _sample(pose: Array) -> void:
	var cam := get_parent() as Node3D
	var g := cam.global_transform
	_pts.append([g * (pose[0] + pose[1] * _length * 0.18), g * (pose[0] + pose[1] * _length), 0.0])


func _draw_trail() -> void:
	_trail.global_transform = Transform3D.IDENTITY
	_trail_mesh.clear_surfaces()
	if _pts.size() < 2:
		return
	var gold := player.blade_mode or _cut_t < 0.3
	_trail_mat.set_shader_parameter("color", Color(1.0, 0.78, 0.42) if gold else Color(0.86, 0.84, 0.80))
	_trail_mat.set_shader_parameter("strength", 1.5 if gold else 0.55)
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _trail_mat)
	for p: Array in _pts:
		_trail_mesh.surface_set_uv(Vector2(0, p[2]))
		_trail_mesh.surface_add_vertex(p[0])
		_trail_mesh.surface_set_uv(Vector2(1, p[2]))
		_trail_mesh.surface_add_vertex(p[1])
	_trail_mesh.surface_end()
