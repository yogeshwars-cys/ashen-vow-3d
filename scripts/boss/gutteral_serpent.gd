## The Gutteral Serpent: what lay under the swamp of Basetone, and everything it has taken into itself.
## Origin: the middle of the swamp, at the level of the water. It keeps to the deep pool; the knight walks the shallows round it.
## Whatever of it the blade can reach bleeds, at any time: the coil that lies along the shore, the tail, and the head when it comes down.
## It comes in flurries of tail and bite, a few hard blows close together, and then it is spent and lies breathing in reach for some
## seconds; a parry makes it reel and costs it one of them. Below 40 % it also spits, between the blows. Only when every drop
## of one spit has been cut out of the air (blade mode, which the player enters himself) does it choke, and its belly lies open for a while.
## Each opening costs it OPENED of its life, so two are always enough.
class_name GutteralSerpent
extends Node3D

signal woke()
signal defeated()
signal spitting()  # it draws the poison up
signal choking()

const NAME := "The Gutteral Serpent"
const POOL := 8.2  # nobody walks inside this
const RING := 29.0  # black fire closes the shallows here
const FULL := 1200.0
const OPENED := 0.22  # share of its life that the opened belly costs
const TORN := 110.0  # a belly also gives way to this much of common blows
const TURN := 0.4  # share of its life at which the venom starts
const RISE := 9.0
const CUE := 0.34  # the glint comes this long before the blow, however long it was drawn out
const SWEEP := 0.80
const BIG := 4.5  # its head is this many metres long

var state: StringName = &"sleep"  # sleep, rise, coil, rage, venom, choke, dying, dead
var life := FULL
var round_ := 0  # how often the belly has been cut
var splits := 0
var neck: SnakeBody
var tail: SnakeBody
var head: Node3D
var belly: Part
var tail_part: Part
var head_part: Part
var body_part: Part

var _coils: Array[SnakeBody] = []
var _jaw: Node3D
var _skin: ShaderMaterial
var _limbs: Array[ShaderMaterial] = []
var _t := 0.0
var _age := 0.0
var _up := 0.0  # 0 under the water, 1 risen
var _toward := Vector3.BACK  # flat, from the pool to the knight
var _h := Vector3(0, -6, 0)  # head, from the origin
var _open := 0.0
var _flash := 0.0
var _gulp := -1.0
var _swell := 0.0
var _slit := 0.0
var _aside := 0.0
var _throw := 0.0  # spitting: the head thrown forward
var _move: StringName = &"idle"  # what the tail does
var _mt := 0.0
var _wait := 1.0  # until the next blow, once nothing is being struck
var _reel := 0.0  # parried: for so long nothing comes
var _blows := 0  # since it last spat
var _due := 0  # blows before it spits again
var _last: StringName = &""
var _aim := 0.0  # angle the blow is meant for
var _side := 1.0
var _tip := Vector3(0, -4, 0)
var _low := 0.0
var _struck := false
var _lie_r := 14.0
var _tricks: Array = []
var _left := 3  # blows left in this flurry
var _fresh := true  # none of them struck yet
var _rest := 0.0  # spent: for so long it only breathes
var _pant := 0.0
var _told := false
var _drag := 0.0
var _hold := 1.0  # how long this one is drawn out
var _bite: StringName = &"idle"  # what the head does: idle, loom (stretched out over him, it may yet draw back), wind, snap, low
var _bt := 0.0
var _bite_aim := 0.0
var _bite_r := 12.0
var _bite_y := 0.0
var _bite_low := 1.0
var _bit := false
var _spew: StringName = &""  # draw, fly
var _st := 0.0
var _spat: Array = []
var _to_come := 0
var _need := 2  # drops in this spit
var _tear := 0.0
var _closed := false  # the belly has just been cut and gives back what it held
var _hit_at := -1.0
var _hit_part: Part
var _last_cut: BladeCut
var _called := false
var _fire: ShaderMaterial
var _burn_t := 0.0
var _glow: OmniLight3D
var _rng := RandomNumberGenerator.new()
static var _kit := {}


## A place on it that a blade can find.
class Part extends Node3D:
	var boss: GutteralSerpent
	var what: StringName
	var area: Area3D
	var shapes: Array[CollisionShape3D] = []

	static func on(b: GutteralSerpent, name_: StringName, many: int, wide: float) -> Part:
		var p := Part.new()
		p.boss = b
		p.what = name_
		p.area = Area3D.new()
		p.area.collision_layer = 0
		p.area.collision_mask = 0
		p.area.monitoring = false
		p.area.set_meta(&"owner_node", p)
		for i in many:
			var cs := CollisionShape3D.new()
			var s := SphereShape3D.new()
			s.radius = wide
			cs.shape = s
			p.area.add_child(cs)
			p.shapes.append(cs)
		p.add_child(p.area)
		b.add_child(p)
		return p

	func on_offer(yes: bool) -> void:
		var on_ := Layers.mask(Layers.ENEMY_HURT) if yes else 0
		if area.collision_layer != on_:
			area.collision_layer = on_

	func center() -> Vector3:
		var best := global_position
		var eye: Vector3 = Game.player.global_position + Vector3(0, 1.0, 0) if is_instance_valid(Game.player) else best
		var near := INF
		for cs in shapes:
			var d := cs.global_position.distance_to(eye)
			if d < near:
				near = d
				best = cs.global_position
		return best

	func take_hit(hit: HitInfo) -> StringName:
		return boss.struck(self, hit)

	func on_blade_cut(cut: BladeCut) -> StringName:
		return boss.cut(self, cut)


func _ready() -> void:
	_rng.randomize()
	_skin = SnakeBody.rot_skin(1.1)
	head = Assets.model("gutteral")
	head.scale = Vector3.ONE * BIG
	add_child(head)
	for mi: MeshInstance3D in head.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = _skin
		mi.extra_cull_margin = 3.0
	_jaw = head.find_child("Lower", true, false)
	neck = _body(21.0, 1.35, 34, 40, 200)
	for i in neck.girths.size():
		var t := float(i) / (neck.girths.size() - 1)
		neck.girths[i] = lerpf(0.86, 1.42, smoothstep(0.0, 0.42, t))
	tail = _body(19.0, 0.8, 32, 28, 140)
	for i in tail.girths.size():
		var t := float(i) / (tail.girths.size() - 1)
		tail.girths[i] = lerpf(1.10, 0.06, pow(t, 0.85)) * lerpf(0.15, 1.0, smoothstep(0.0, 0.16, t))  # no open end above the water
	for k in 3:
		var c := _body(16.0, 1.25, 18, 30, 80)
		for i in c.girths.size():
			var u := absf(2.0 * i / (c.girths.size() - 1) - 1.0)
			c.girths[i] = (1.30 - 0.14 * k) * lerpf(1.0, 0.25, smoothstep(0.62, 1.0, u))
		_coils.append(c)
	_stud(neck, 132, 0.05, 0.86)
	_stud(tail, 40, 0.04, 0.62)
	for c in _coils:
		_stud(c, 30, 0.12, 0.88)
	belly = Part.on(self, &"belly", 1, 1.25)
	tail_part = Part.on(self, &"tail", 10, 0.8)
	head_part = Part.on(self, &"head", 3, 1.15)
	body_part = Part.on(self, &"body", 11, 1.5)
	var wall := StaticBody3D.new()  # the deep water
	wall.collision_layer = Layers.mask(Layers.WORLD)
	wall.collision_mask = 0
	wall.set_meta(&"clear", true)  # it hides nothing from the blade
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = POOL
	cyl.height = 14.0
	cs.shape = cyl
	wall.add_child(cs)
	add_child(wall)
	_glow = OmniLight3D.new()
	_glow.light_color = Color(0.80, 0.68, 0.42)
	_glow.light_energy = 0.0
	_glow.omni_range = 17.0
	_glow.position.y = 2.6
	add_child(_glow)
	_ring_of_fire()
	_show(false)


func _body(long: float, thick: float, count: int, sides: int, rings: int) -> SnakeBody:
	var b := SnakeBody.make(long, thick, count, sides, rings)
	b.mat.set_shader_parameter("gore", 1.0)
	b.mat.set_shader_parameter("shy", 1.7)
	b.mat.set_shader_parameter("back", Vector3(0.040, 0.040, 0.024))
	add_child(b)
	return b


## Sews arms, legs, heads and trunks to a body.
func _stud(b: SnakeBody, many: int, from: float, to: float) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/snake_limb.gdshader")
	m.set_shader_parameter("bones", float(b.points.size()))
	_limbs.append(m)
	b.followers.append(m)
	var kinds := ["part_arm", "part_arm", "part_leg", "part_head", "part_hand", "part_trunk"]
	for k in kinds.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _part(kinds[k])
		mm.instance_count = many / kinds.size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, Transform3D.IDENTITY)
			mm.set_instance_custom_data(i, Color(_rng.randf_range(from, to), _rng.randf_range(-2.0, 2.0), _rng.randf(), _rng.randf_range(1.2, 2.0)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = m
		mi.custom_aabb = AABB(Vector3.ONE * -40.0, Vector3.ONE * 80.0)
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		b.add_child(mi)


static func _part(name_: String) -> Mesh:
	if _kit.is_empty():
		_kit = Atarax._pieces("kit")
	return _kit[name_]


func _ring_of_fire() -> void:
	_fire = Atarax._material("black_fire")
	_fire.set_shader_parameter("strength", 0.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.center_offset = Vector3(0, 0.5, 0)
	mm.mesh = q
	mm.instance_count = 130
	for i in 130:
		var a := TAU * i / 130.0
		var p := Vector3(cos(a), 0, sin(a)) * (RING + _rng.randf_range(-0.4, 0.8))
		var w := global_position + p
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(p.x, (get_parent().get("land") as Atarax).height_at(w.x, w.z) - global_position.y - 0.1, p.z)))
		mm.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf_range(1.2, 2.2), 0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _fire
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _show(on: bool) -> void:
	head.visible = on
	for b: SnakeBody in [neck, tail] + _coils:
		b.visible = on


func center() -> Vector3:
	return to_global(_h)


func _knight() -> Node3D:
	return Game.player if is_instance_valid(Game.player) and not Game.player.get(&"dead") else null


# ---------------------------------------------------------------- it comes up

func start() -> void:
	if state != &"sleep":
		return
	_go(&"rise")
	_show(true)
	Sfx.play("swamp_boil", global_position, 4.0)
	_swallow()


## Whatever crawls near the water is dragged in and becomes part of it.
func _swallow() -> void:
	for e: Node in get_tree().get_nodes_in_group(&"enemy"):
		if e is EnemyBase and e.global_position.distance_to(global_position) < 75.0:
			e.process_mode = Node.PROCESS_MODE_DISABLED
			e.remove_from_group(&"enemy")
			var tw := create_tween()
			tw.tween_interval(_rng.randf_range(0.2, 1.4))
			tw.tween_property(e, "global_position", global_position + Vector3(_rng.randf_range(-3, 3), -2.5, _rng.randf_range(-3, 3)), 2.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			tw.tween_callback(e.queue_free)


func _go(next: StringName) -> void:
	state = next
	_t = 0.0


func _boil(k: float) -> void:
	var land: Variant = Game.level.get("land") if is_instance_valid(Game.level) else null
	if land is Atarax and land.bog:
		land.bog.set_shader_parameter("boil", k)


func _rise(delta: float) -> void:
	var before := _t - delta
	_boil(smoothstep(0.0, 2.0, _t) * (1.0 - 0.75 * smoothstep(7.0, 9.0, _t)))
	_fire.set_shader_parameter("strength", smoothstep(1.0, 4.0, _t))
	_up = smoothstep(3.2, 6.2, _t)
	for m in _limbs:
		m.set_shader_parameter("grow", clampf((_t - 1.6) / 5.2, 0.0, 1.0))
		m.set_shader_parameter("pool", -neck.global_position + global_position)
	_glow.light_energy = _up * 1.4
	if before < 3.2 and _t >= 3.2:
		Sfx.play("serpent_slam", global_position, 6.0, 0.6)
		TimeFx.shake(0.05, 3.0)
		for i in 8:
			_thud(global_position + Vector3(cos(i * 0.8), 0, sin(i * 0.8)) * (2.0 + 1.5 * (i % 3)), 1.6 + 0.4 * (i % 2), 0.0, i % 4 == 0)
		_jolt(0.06, 3.0)
	if int(before * 1.6) != int(_t * 1.6) and _t < 7.0:
		Sfx.play("squelch_big", global_position + Vector3(_rng.randf_range(-5, 5), 1, _rng.randf_range(-5, 5)), 2.0)
	if before < 6.6 and _t >= 6.6:
		Sfx.play("serpent_roar", global_position + Vector3(0, 6, 0), 8.0)
		TimeFx.shake(0.06, 2.2)
		_open = 1.2
		Game.boss_started.emit(NAME)
		_report()
		woke.emit()
	if _t >= RISE:
		_go(&"coil")
		_wait = 0.4


# ---------------------------------------------------------------- frame

func _process(delta: float) -> void:
	if state == &"sleep" or state == &"dead":
		return
	delta = minf(delta, 0.05)
	_t += delta
	_age += delta
	_mt += delta
	_flash = maxf(0.0, _flash - delta * 6.0)
	var p := _knight()
	if p:
		var d := (p.global_position - global_position) * Vector3(1, 0, 1)
		var rate := 0.0 if state == &"choke" or state == &"dying" else 1.6 if state != &"rise" else 3.0
		if d.length() > 0.5:
			var a := atan2(_toward.x, _toward.z)
			a = lerp_angle(a, atan2(d.x, d.z), 1.0 - exp(-delta * rate))
			_toward = Vector3(sin(a), 0, cos(a))
	match state:
		&"rise":
			_rise(delta)
		&"coil":
			_mind(delta, p)
		&"rage":
			_look_up(delta, 1.0 if _t > 0.2 and _t < 1.4 else 0.2)
			if _t > 1.7:
				_go(&"venom")
		&"venom":
			_venom(delta, p)
		&"choke":
			_choke(delta)
		&"dying":
			_dying(delta)
	_burn_edge(delta, p)
	_pose(delta)
	var out := bare()
	for part: Part in [tail_part, head_part, body_part]:
		part.on_offer(out)


## Whether its hide can be cut now. Only while it rises, gives back what it ate, or dies, it can not.
func bare() -> bool:
	return state == &"coil" or state == &"rage" or state == &"venom"


func _look_up(delta: float, gape: float) -> void:
	_open = lerpf(_open, gape + 0.06 * sin(_age * 2.0), 1.0 - exp(-delta * 5.0))


## The black fire round the shallows bites whoever leans on it.
func _burn_edge(delta: float, p: Node3D) -> void:
	_burn_t -= delta
	if p == null or _burn_t > 0.0 or state == &"dying" or state == &"rise":
		return
	var out := (p.global_position - global_position) * Vector3(1, 0, 1)
	if out.length() > RING - 0.9 and out.length() < RING + 4.0:
		_burn_t = 0.5
		_blow(p, 7.0, &"slam", -out.normalized(), false)


func _blow(p: Node3D, hurt: float, kind: StringName, way: Vector3, parry := true) -> StringName:
	var hit := HitInfo.new()
	hit.damage = hurt
	hit.kind = kind
	hit.parryable = parry
	hit.direction = way
	hit.point = p.global_position + Vector3(0, 1.1, 0)
	hit.source = null
	return p.take_hit(hit)


# ---------------------------------------------------------------- how it holds itself

static func _curve(a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: float) -> Vector3:
	var u := 1.0 - t
	return a * u * u * u + b * 3.0 * u * u * t + c * 3.0 * u * t * t + d * t * t * t


func _pose(delta: float) -> void:
	var o := global_position
	var under := lerpf(-9.0, 0.0, _up)
	var w := Vector3(sin(_age * 0.9), 0, cos(_age * 0.7))
	var side := Vector3(-_toward.z, 0, _toward.x)
	var p := _knight()
	var eye: Vector3 = p.global_position + Vector3(0, 1.3, 0) - o if p else _toward * 14.0
	# the head
	var want := _toward * 1.0 + Vector3(0, 5.3 + 0.35 * sin(_age * 1.1), 0) + side * 0.9 * sin(_age * 0.6)
	var up1 := Vector3(0, 8.6, 0) - _toward * 4.4
	var back := 3.6
	var quick := 2.4
	match state:
		&"rise":
			want = _toward * lerpf(-1.0, 3.0, smoothstep(5.0, 7.0, _t)) + Vector3(0, 9.0, 0) + side * sin(_t * 2.0) * 1.2
		&"rage":
			want = -_toward * 1.6 + Vector3(0, 11.0, 0) + side * sin(_age * 9.0) * 0.35
		&"venom":
			if _spew != &"":
				want = _toward * (-0.6 + 3.0 * _throw) + Vector3(0, 6.2 - 1.2 * _throw, 0) + side * 0.5 * sin(_age * 0.8)
			quick = 9.0 if _throw > 0.5 else 3.0
		&"choke":
			want = _toward * 2.6 + Vector3(0, 8.6 + 0.25 * sin(_age * 13.0), 0) + side * 0.5 * sin(_age * 7.0)
			up1 = _toward * 10.5 + Vector3(0, 0.6, 0)
			back = 1.0
		&"dying":
			var k := smoothstep(3.4, 5.0, _t)
			var fall := side * 13.0 + _toward * 9.0
			fall.y = SnakeBody.ground_under(o + fall) - o.y + 0.9
			want = (_toward * 2.6 + Vector3(0, 8.6, 0) + side * sin(_age * 8.0) * 0.8).lerp(fall, k * k)
			up1 = (_toward * 10.5 + Vector3(0, 0.6, 0)).lerp(_toward * 11.0 + Vector3(0, 1.2, 0), k)
			back = 1.0
			quick = 12.0
	var dir := _ang(_bite_aim, 1.0, 0.0)
	var turn := 6.0
	if _rest > 0.0 and bare() and _spew == &"" and _bite == &"idle":  # its chin on the water before him, its sides going
		want = _toward * 3.4 + Vector3(0, 1.75 + 0.22 * sin(_age * 4.4), 0) + side * 0.5 * sin(_age * 0.8)
		quick = 2.6
	match _bite:
		&"loom":  # out of the pool and over the shore, until its breath is on him
			want = dir * (_bite_r - 5.8) + Vector3(0, _bite_y + 3.5 + 0.25 * sin(_age * 1.9), 0) + side * 0.9 * sin(_age * 1.3)
			quick = 2.6
			turn = 8.0
		&"wind":  # drawn back, still low before him
			want = dir * (_bite_r - 9.4) + Vector3(0, _bite_y + 4.0, 0) + side * sin(_age * 21.0) * 0.10
			quick = 5.0
			turn = 10.0
		&"snap":
			want = dir * (_bite_r - 5.2) + Vector3(0, _bite_y + 1.25, 0)
			quick = 26.0
			turn = 24.0
		&"low":
			want = dir * (_bite_r - 5.0) + Vector3(0, _bite_y + 1.0 + 0.15 * sin(_age * 3.0), 0)
			quick = 7.0
			turn = 10.0
	want.y += under * 1.35
	_h = _h.lerp(want, 1.0 - exp(-delta * quick))
	var look := (eye - _h).normalized()
	if _bite == &"snap" or _bite == &"low":
		look = (dir - Vector3(0, 0.06, 0) + side * (0.22 * sin(_age * 5.0) if _bite_low > 2.0 and _bite == &"low" else 0.0)).normalized()
	elif state == &"rise" or state == &"rage":
		look = (_toward + Vector3(0, 0.35, 0)).normalized()
	elif state == &"choke":
		look = (_toward * 0.5 + Vector3(0, 0.9, 0) + side * 0.3 * sin(_age * 6.0)).normalized()
	elif state == &"dying":
		look = (_toward * 0.5 + Vector3(0, 0.9, 0)).lerp(side + _toward * 0.4 - Vector3(0, 0.06, 0), smoothstep(3.6, 5.0, _t)).normalized()
	var basis_ := Basis.looking_at(look, Vector3.UP if absf(look.y) < 0.97 else -_toward)
	head.basis = head.basis.orthonormalized().slerp(basis_, 1.0 - exp(-delta * turn)).scaled(Vector3.ONE * BIG)
	head.position = _h
	if _jaw:
		_jaw.rotation.x = -_open * 0.8
	var hb := head.basis.orthonormalized()
	# the neck, from the head down into the pool
	var root := Vector3(0, -4.0, 0) - _toward * 1.2 + w * 0.3 + Vector3(0, under, 0)
	var n := neck.points.size()
	var c2 := _h + hb.z * back
	for i in n:
		var t := float(i) / (n - 1)
		neck.points[i] = o + _curve(_h + hb.z * 0.15, c2, up1 + Vector3(0, under, 0) + w * 0.4, root, t)
	neck.carry_backs(hb.y, Vector3.UP, 2.0)
	neck.show_points()
	var gut_at := 0.66 if state == &"choke" or state == &"dying" else 0.5
	neck.mat.set_shader_parameter("gut", Vector4(gut_at, 0.13, _swell, _slit))
	neck.mat.set_shader_parameter("gulp", Vector4(_gulp, 0.045, 0.55 if _gulp >= 0.0 else 0.0, 0))
	neck.mat.set_shader_parameter("inner", 1.0 if state == &"choke" else 0.0)
	belly.global_position = neck.at(gut_at) + _toward * 1.3
	for i in 3:
		head_part.shapes[i].global_position = o + _h - hb.z * (0.7 + 1.35 * i)
	# the tail
	_tail_pose(delta)
	# coils that turn in the water
	_aside = move_toward(_aside, 1.0 if state == &"choke" or state == &"dying" else 0.0, delta * 1.2)
	var facing := atan2(_toward.z, _toward.x)
	for k in _coils.size():
		var c := _coils[k]
		var a := facing + k * TAU / 3.0 + 0.14 * sin(_age * 0.6 + k)  # the first always lies along the shore where the knight stands
		var flat := Vector3(cos(a), 0, sin(a))
		var across := Vector3(-flat.z, 0, flat.x)
		var tall := (2.0 + 0.5 * sin(_age * 0.7 + k * 2.0)) * smoothstep(0.0, 1.0, _up * 1.6 - k * 0.3)
		if state == &"dying":
			tall *= 1.0 - 0.45 * smoothstep(3.0, 7.0, _t)
		if k == 0:
			tall = minf(tall, -0.15 + 0.1 * sin(_age * 0.7))  # low where the knight stands: he must see over it what is coming
		var hide := clampf(flat.dot(_toward) * 2.0 + 0.6, 0.0, 1.0) * _aside  # out of the way of the belly
		tall -= hide * 5.0
		var m := c.points.size()
		for i in m:
			var t := float(i) / (m - 1)
			var u := (t - 0.5) * 2.0
			c.points[i] = o + flat * (6.1 + 0.2 * sin(_age * 0.5 + k)) + across * u * 4.8 + flat * sin(u * 2.6 + _age * 0.5) * 0.7 + Vector3(0, -3.6 + (tall + 3.4) * (1.0 - u * u), 0)
		c.carry_backs(Vector3.UP, Vector3.UP, 0.0)
		c.show_points()
		for i in (5 if k == 0 else 3):
			body_part.shapes[i if k == 0 else 2 + 3 * k + i].global_position = c.at(0.5 + (0.11 * (i - 2) if k == 0 else 0.14 * (i - 1))) + Vector3(0, 1.0 if k == 0 else 0.0, 0)  # so that a level slash finds it too
	for m: ShaderMaterial in [_skin, neck.mat, tail.mat] + _limbs:
		m.set_shader_parameter("flash", _flash * (0.16 if m == _skin else 1.0))


func _ang(a: float, r: float, y: float) -> Vector3:
	return Vector3(cos(a) * r, y, sin(a) * r)


func _tail_pose(delta: float) -> void:
	var o := global_position
	var p := _knight()
	var at := (p.global_position - o) if p else _toward * 14.0
	var a := atan2(at.z, at.x)
	var r := clampf((at * Vector3(1, 0, 1)).length(), POOL + 1.0, 27.5)
	var want := _ang(a + 1.9 * _side, 11.0, 5.6 + sin(_age * 1.3)) + Vector3(sin(_age * 2.1), 0, cos(_age * 1.7)) * 0.8
	var quick := 2.2
	var low := 0.0
	match _move:
		&"wind_sweep":
			want = _ang(_aim - 1.2 * _side, r + 2.0, 2.6 + 0.5 * sin(_mt * 5.0))
			quick = 3.4
		&"sweep":
			var k := clampf(_mt / SWEEP, 0.0, 1.0)
			want = _ang(_aim + lerpf(-1.2, 1.35, k * k * (3.0 - 2.0 * k)) * _side, r + 2.4, 0.9)
			quick = 60.0
			low = 1.0
		&"wind_slam":
			want = _ang(_aim, r - 3.6, 6.6 + 0.3 * sin(_mt * 7.0))
			quick = 3.8
		&"slam":
			want = _ang(_aim, r + 3.0, 0.2)
			quick = 24.0
			low = smoothstep(0.0, 0.2, _mt)
		&"wind_stab":
			want = _ang(_aim, POOL + 1.0, 4.6)
			quick = 5.0
		&"stab":
			want = _ang(_aim, r + 0.8, 0.9)
			quick = 26.0
		&"lie":
			want = _ang(_aim, _lie_r, 0.0) + Vector3(sin(_age * 5.0), 0, cos(_age * 4.0)) * 0.25  # it stays where it fell
			quick = 6.0
			low = 1.0
		&"gone":
			want = _ang(_aim, 4.0, -6.0)
			quick = 1.6
	want.y += lerpf(-9.0, 0.0, _up)
	_low = lerpf(_low, low, 1.0 - exp(-delta * 16.0))
	_tip = _tip.lerp(want, 1.0 - exp(-delta * quick))
	var flat := _tip * Vector3(1, 0, 1)
	var out := flat.normalized() if flat.length() > 0.5 else _toward
	var root := out * 1.5 + Vector3(0, -3.4, 0)
	var c1 := out * 5.5 + Vector3(0, lerpf(6.0, 2.6, _low), 0)
	var c2 := flat * 0.72 + Vector3(0, lerpf(_tip.y + 3.4, 0.4, _low), 0)
	if _up < 0.05:
		c1.y = -5.0
		c2.y = -6.0
	var n := tail.points.size()
	for i in n:
		var q := o + _curve(root, c1, c2, _tip, float(i) / (n - 1))
		if _low > 0.4 and (q - o).length() > POOL:
			q.y = maxf(q.y, SnakeBody.ground_under(q) + tail.girths[i] * 0.55)
		tail.points[i] = q
	tail.carry_backs(Vector3.UP, Vector3.UP, 0.0)
	tail.show_points()
	for i in tail_part.shapes.size():
		tail_part.shapes[i].global_position = tail.at(0.42 + 0.54 * i / (tail_part.shapes.size() - 1.0))


# ---------------------------------------------------------------- the tail

func _tail_go(next: StringName) -> void:
	_move = next
	_mt = 0.0


## One blow after another, now the tail, now the teeth. While one of the two still lies there the other may already strike.
func _mind(delta: float, p: Node3D) -> void:
	_look_up(delta, smoothstep(0.2, 1.0, _bt) * 0.95 if _bite == &"loom" else 1.25 if _bite == &"wind" or _bite == &"snap" and _bt < 0.16 else 0.35 if _bite == &"low" else 0.45 + 0.2 * sin(_age * 4.4) if _rest > 0.0 else 0.15)
	if p == null:
		return
	_tail_mind(delta, p)
	_bite_mind(delta, p)
	_reel = maxf(0.0, _reel - delta)
	if _reel > 0.0:
		return
	if _rest > 0.0:
		_breathe(delta)
		return
	if striking():
		return
	_wait -= delta
	if _wait > 0.0:
		return
	if _left <= 0:
		_spend(p)
		return
	var at := p.global_position - global_position
	var near := (at * Vector3(1, 0, 1)).length() < 11.0
	if _fresh and _last != &"loom" and _rng.randf() < 0.65:  # it leans out over him before it begins
		_last = &"loom"
		_bite = &"loom"
		_bt = 0.0
		_bite_aim = atan2(at.z, at.x)
		_hold = _rng.randf_range(0.9, 1.6)
		Sfx.play("serpent_hiss", center(), 5.0, _rng.randf_range(0.62, 0.8))
		return
	if _bite == &"idle" and _last != &"bite" and _rng.randf() < (0.32 if near else 0.2):
		_bite_aim = atan2(at.z, at.x)
		_snap_back(_rng.randf_range(0.62, 0.85))
		return
	if _move != &"idle" and _move != &"gone":
		return
	if _tricks.is_empty():  # all three in turn, in a new order each time
		_tricks = [&"wind_sweep", &"wind_slam", &"wind_stab"]
		for i in 3:
			_tricks.append(_tricks.pop_at(_rng.randi() % (3 - i)))
	_last = _tricks.pop_front()
	_blows += 1
	_left -= 1
	_struck = false
	_side = 1.0 if _rng.randf() < 0.5 else -1.0
	_aim = atan2(at.z, at.x)
	# the first of a flurry is drawn out, the others follow hard on it; the sweep always leaves a little more time
	_hold = (_rng.randf_range(1.1, 1.6) if _fresh else _rng.randf_range(0.60, 0.95)) + (0.30 if _last == &"wind_sweep" else 0.0)
	_fresh = false
	_wait = _rng.randf_range(0.0, 0.2)
	Sfx.play("serpent_hiss", tail.at(0.9), 1.0, {&"wind_sweep": 0.8, &"wind_slam": 1.0, &"wind_stab": 1.3}[_last])
	Splash.up(get_parent(), tail.at(0.9), 0.5)
	_tail_go(_last)


func _snap_back(seconds: float) -> void:
	_last = &"bite"
	_blows += 1
	_left -= 1
	_fresh = false
	_bit = false
	_bite = &"wind"
	_bt = 0.0
	_hold = seconds
	_wait = _rng.randf_range(0.0, 0.2)


## The flurry is over and so is its breath: it sinks down before him, and until it has rested nothing comes. This is the knight's time.
func _spend(p: Node3D) -> void:
	_rest = _rng.randf_range(3.6, 5.0) * (1.0 if state == &"coil" else 0.8)
	_pant = 0.0
	_bite = &"idle"
	var at := p.global_position - global_position
	_aim = atan2(at.z, at.x) + 0.55 * _side
	_tail_lies(_rest)
	if not _told:
		_told = true
		Game.say(&"serpent_spent")


func _breathe(delta: float) -> void:
	_rest -= delta
	_pant -= delta
	if _pant <= 0.0:
		_pant = _rng.randf_range(1.0, 1.4)
		Sfx.play("serpent_hiss", center(), -4.0, _rng.randf_range(0.48, 0.56))
	if _rest <= 0.0:
		_gather()


## Ready again: how many blows this time.
func _gather() -> void:
	_rest = 0.0
	_left = _rng.randi_range(3, 4) if state == &"coil" else _rng.randi_range(3, 5)
	_fresh = true
	_wait = 0.25
	if _move == &"lie":
		_tail_go(&"idle")


func striking() -> bool:
	return _bite == &"loom" or _bite == &"wind" or _bite == &"snap" or not (_move in [&"idle", &"gone", &"lie"])


func _bite_mind(delta: float, p: Node3D) -> void:
	_bt += delta
	var at := p.global_position - global_position
	match _bite:
		&"loom":
			_bite_aim = lerp_angle(_bite_aim, atan2(at.z, at.x), 1.0 - exp(-delta * 4.0))
			_bite_r = clampf((at * Vector3(1, 0, 1)).length(), POOL, 28.0)
			_bite_y = at.y
			if _bt >= _hold:
				if _rng.randf() < (0.62 if _bite_r < 11.0 else 0.5):
					_snap_back(_rng.randf_range(0.62, 1.1))
				else:  # only a threat
					_bite = &"idle"
					_wait = _rng.randf_range(0.0, 0.4)  # and while he watches it go, the tail
					Sfx.play("serpent_hurt", center(), 0.0, 0.7)
					_bt = 0.0
		&"wind":
			if _bt < _hold - CUE:
				_bite_aim = lerp_angle(_bite_aim, atan2(at.z, at.x), 1.0 - exp(-delta * 12.0))
				_bite_r = clampf((at * Vector3(1, 0, 1)).length(), POOL, 28.0)
				_bite_y = at.y
			elif _bt - delta < _hold - CUE:
				Slicer.burst(&"glint", center() - head.global_basis.z.normalized() * 3.0, Vector3.UP)
				Sfx.play("enemy_windup", center(), 4.0, 0.6)
			if _bt >= _hold:
				_bite = &"snap"
				_bt = 0.0
				Sfx.play("serpent_tail", center(), 4.0, 1.25)
		&"snap":
			if not _bit and _bt > 0.08 and _bt < 0.30 and at.y < _bite_y + 2.0:
				var dir := _ang(_bite_aim, 1.0, 0.0)
				var along := (at * Vector3(1, 0, 1)).dot(dir)
				var off := ((at * Vector3(1, 0, 1)) - dir * along).length()
				if off < 1.45 and along < _bite_r + 1.2:
					_bit = true
					if _blow(p, 24.0, &"heavy", dir) == &"parried":
						_bite_low = 3.2
						_stagger(center())
					else:
						_jolt(0.095, 0.5)
			if _bt >= 0.17 and _bt - delta < 0.17:
				Sfx.play("serpent_slam", center(), 2.0, 1.25)
				_thud(center() + _ang(_bite_aim, 4.2, 0.0), 1.15, 0.050)
			if _bt >= 0.36:
				if _bite_low < 3.0:
					_bite_low = 0.55
				_bite = &"low"
				_bt = 0.0
		&"low":
			if _bt > _bite_low:
				_bite = &"idle"
				_bite_low = 1.0


func _tail_mind(delta: float, p: Node3D) -> void:
	var at := p.global_position - global_position
	var a := atan2(at.z, at.x)
	var r := (at * Vector3(1, 0, 1)).length()
	match _move:
		&"wind_sweep", &"wind_slam", &"wind_stab":
			if _mt < _hold - CUE:
				_aim = lerp_angle(_aim, a, 1.0 - exp(-delta * 9.0))
			elif _mt - delta < _hold - CUE:
				Slicer.burst(&"glint", tail.at(0.97), Vector3.UP)
				Sfx.play("enemy_windup", tail.at(0.97), 4.0, 0.7)
			if _mt >= _hold:
				Sfx.play("serpent_tail", tail.at(0.8), 4.0)
				_tail_go(StringName(String(_move).trim_prefix("wind_")))
		&"sweep":
			if not _struck and absf(angle_difference(atan2(_tip.z, _tip.x), a)) < 0.16 and r > POOL and at.y < 0.8:
				_tail_hits(p, 20.0, Vector3(-sin(a), 0, cos(a)) * _side)
			_drag -= delta
			if _drag <= 0.0 and _mt < SWEEP:  # it ploughs the water all the way
				_drag = 0.085
				_thud(tail.at(0.93), 0.65, 0.016, false)
			if _mt - delta < 0.2 and _mt >= 0.2:
				Sfx.play("water_crash", tail.at(0.85), 3.0, 0.85)
			if _move == &"sweep" and _mt > SWEEP + 0.12:
				_tail_lies(0.3)
		&"slam":
			if _mt > 0.17 and _mt - delta <= 0.17:
				Sfx.play("serpent_slam", tail.at(0.85), 6.0, 0.9)
				for i in 2:
					_thud(tail.at(0.62 + i * 0.15), 0.9 + 0.2 * i, 0.0, false)
				_thud(tail.at(0.93), 1.5, 0.080)
				if absf(angle_difference(_aim, a)) * r < 1.35:
					_tail_hits(p, 28.0, _ang(_aim, 1.0, 0.0))
			if _move == &"slam" and _mt > 0.5:
				_tail_lies(0.4)
		&"stab":
			if _mt >= 0.15 and _mt - delta < 0.15:
				Sfx.play("serpent_slam", tail.at(0.95), 2.0, 1.15)
				_thud(tail.at(0.97), 1.0, 0.045)
			if not _struck and _mt > 0.10 and _mt < 0.34 and _tip.distance_to(at + Vector3(0, 0.9, 0)) < 1.5:
				_tail_hits(p, 22.0, _ang(_aim, 1.0, 0.0))
			if _move == &"stab" and _mt > 0.5:
				_tail_lies(0.3)
		&"lie":
			if _mt > _lies:
				_tail_go(&"idle")


var _lies := 1.4


func _tail_lies(seconds: float) -> void:
	_tail_go(&"lie")
	_lies = seconds
	var p := _knight()
	_lie_r = clampf(((p.global_position - global_position) * Vector3(1, 0, 1)).length() + 3.0, 13.0, 27.0) if p else 14.0


## Something of its weight comes down: the water leaps, the ground jumps, and the pad in his hands with it.
func _thud(at: Vector3, size: float, jolt: float, loud := true) -> void:
	Splash.up(get_parent(), at, size)
	if loud:
		Sfx.play("water_crash", at, 3.0 * size, 1.3 - 0.25 * size)
	if jolt <= 0.0 or not is_instance_valid(Game.player):
		return
	var near := clampf(1.3 - Game.player.global_position.distance_to(at) / 24.0, 0.3, 1.0)
	_jolt(jolt * near, 0.16 if not loud else 0.3 + 0.2 * size)


func _jolt(much: float, seconds: float) -> void:
	TimeFx.shake(much, seconds)
	var k := clampf(float(Game.settings.get("shake", 1.0)), 0.0, 1.0)
	if k > 0.0:
		Input.start_joy_vibration(0, clampf(much * 6.0, 0.1, 0.8) * k, clampf(much * 12.0, 0.1, 1.0) * k, seconds)


func _tail_hits(p: Node3D, hurt: float, way: Vector3) -> void:
	_struck = true
	if _blow(p, hurt, &"heavy", way) == &"parried":
		_tail_stunned()
	else:
		_jolt(0.095, 0.5)


func _tail_stunned() -> void:
	_tail_lies(3.2)
	_stagger(tail.at(0.8))


## A parried blow: for a moment nothing comes, and what lies there takes nearly double.
func _stagger(at: Vector3) -> void:
	_reel = 1.5
	_left -= 1  # it loses a blow of its flurry
	_wait = 0.0
	_flash = 1.0
	Sfx.play("serpent_hurt", center(), 5.0)
	Slicer.burst(&"blood", at, Vector3.UP)
	Game.player.fervour = minf(Game.player.max_fervour, Game.player.fervour + 30.0)


func stunned() -> bool:
	return _move == &"lie" and _lies > 3.0 or _bite == &"low" and _bite_low > 3.0


# ---------------------------------------------------------------- being hurt

func struck(part: Part, hit: HitInfo) -> StringName:
	if part == belly:
		if state != &"choke" or _closed:
			return &"immune"
		_tear += hit.damage
		_flash = 1.0
		Slicer.burst(&"blood", hit.point, -hit.direction)
		Sfx.play("slice_wet", hit.point)
		if _tear >= TORN:
			_cut_open()
		return &"hit"
	if not bare() or part != _hit_part and _age - _hit_at < 0.12:  # one swing, one wound
		return &"immune"
	_hit_part = part
	_hit_at = _age
	Slicer.burst(&"blood", hit.point, -hit.direction)
	Sfx.play("hit_flesh", hit.point)
	_hurt(hit.damage * (1.7 if stunned() else 1.25 if _rest > 0.0 else 1.0))
	return &"hit"


func cut(part: Part, c: BladeCut) -> StringName:
	if part == belly:
		if state != &"choke" or _closed:
			return &"ignored"
		_last_cut = c
		_cut_open()
		return &"core"
	if not bare() or c == _last_cut:
		return &"ignored"
	_last_cut = c
	Slicer.burst(&"blood", part.center(), -c.forward)
	Slicer.burst(&"light", part.center(), Vector3.UP)
	Sfx.play("slice_wet", part.center())
	_shed(part.center(), Vector3.UP * 3.0, 1)
	_hurt(c.damage * (1.0 if stunned() else 0.5))
	return &"cut"


func _hurt(much: float) -> void:
	_flash = 1.0
	var least := FULL * TURN if state == &"coil" else FULL * 0.01  # the last of it is in the belly
	life = maxf(life - much, least)
	_report()
	if state == &"coil" and not _called and life < FULL * 0.8:
		_called = true
		Game.say(&"serpent_brood")
		for i in 3:
			var a := _aim + PI * 0.5 + i * 0.7
			var at := global_position + _ang(a, 17.0, 0.0)
			at.y = SnakeBody.ground_under(at) + 0.1
			var e := EnemyBase.spawn(&"snake", get_parent(), at, a)
			e.alert_now()
	if state == &"coil" and life <= least:
		_bite = &"idle"
		_gather()
		_tail_go(&"idle")
		_go(&"rage")
		_blows = 0
		_due = 0
		Sfx.play("serpent_roar", center(), 8.0, 0.9)
		TimeFx.shake(0.05, 1.4)
		Game.say(&"serpent_venom")
	elif life <= least:
		life = least  # nothing is left but the belly: from now on it spits after every blow


func _report() -> void:
	Game.boss_health.emit(life / FULL)


# ---------------------------------------------------------------- venom

func _venom(delta: float, p: Node3D) -> void:
	_spat = _spat.filter(func(v: Variant) -> bool: return is_instance_valid(v) and not v.is_queued_for_deletion())
	_throw = move_toward(_throw, 0.0, delta * 1.8)
	_st += delta
	match _spew:
		&"":
			if not (_fresh and _rest <= 0.0 and (_blows >= _due or life <= FULL * 0.01) and _bite == &"idle"):
				_mind(delta, p)
			elif p:  # rested, and instead of a flurry
				_spew = &"draw"
				_st = 0.0
				splits = 0
				_need = 2 if round_ == 0 else 3
				p.fervour = maxf(p.fervour, 60.0)  # nobody stands before it with empty hands
				Sfx.play("serpent_hiss", center(), 5.0, 0.7)
				spitting.emit()
		&"draw":  # it draws the poison up, then throws it
			var k := _st / 1.3
			_gulp = lerpf(0.66, 0.0, minf(k, 1.0))
			_look_up(delta, smoothstep(0.55, 1.0, k) * 1.25)
			if k >= 1.0:
				_gulp = -1.0
				_throw = 1.0
				_spew = &"fly"
				_to_come = _need
				for i in _need:
					_spit_one(i, _need)
		&"fly":
			_look_up(delta, 0.5)
			if _to_come > 0 or not _spat.is_empty():
				return
			_spew = &""
			if splits >= _need:
				_begin_choke()
			else:  # a drop got past him: it goes on striking, and tries again
				_blows = 0
				_due = 2
				_rest = 1.6


func _spit_one(i: int, many: int) -> void:
	if i > 0:
		await get_tree().create_timer(0.30 * i, false).timeout
	var p := _knight()
	_to_come -= 1
	if p == null or state != &"venom":
		return
	var hb := head.global_basis.orthonormalized()
	var mouth := head.global_position - hb.z * BIG * 0.82
	var v := Venom.spit(self, mouth, p.global_position + Vector3(0, 1.35, 0) + hb.x * (i - (many - 1) * 0.5) * 0.5, 11.0, 17.0, 2.3)
	v.split.connect(func() -> void:
		splits += 1
		Game.player.fervour = minf(Game.player.max_fervour, Game.player.fervour + 15.0))
	_spat.append(v)


func _begin_choke() -> void:
	_go(&"choke")
	_gulp = -1.0
	_throw = 0.0
	_tear = 0.0
	_closed = false
	_bite = &"idle"
	_rest = 0.0
	_tail_go(&"gone")
	Sfx.play("serpent_choke", center(), 7.0)
	Game.say(&"serpent_choke" if round_ == 0 else &"serpent_choke_again")
	choking.emit()


func _choke(delta: float) -> void:
	_look_up(delta, 0.9 + 0.3 * sin(_age * 11.0))
	_swell = lerpf(_swell, 0.75 + 0.08 * sin(_age * 7.0), 1.0 - exp(-delta * 2.5))
	belly.on_offer(_t > 0.9 and not _closed)
	if _closed:
		return
	if _t > 13.0:  # it has got it down again
		belly.on_offer(false)
		_go(&"venom")
		_blows = 0
		_due = 2
		_gather()
	elif int(_t * 1.4) != int((_t - delta) * 1.4):
		Sfx.play("squelch_big", belly.global_position, 1.0)


func _cut_open() -> void:
	round_ += 1
	_closed = true
	_flash = 1.0
	belly.on_offer(false)
	life = maxf(0.0, life - FULL * OPENED)
	_report()
	Slicer.burst(&"light", belly.global_position, _toward)
	for i in 5:
		Slicer.burst(&"blood", belly.global_position + Vector3(0, 0.3 * i - 0.6, 0), _toward)
	Sfx.play("gut_open", belly.global_position, 6.0)
	Sfx.play("serpent_hurt", center(), 7.0, 0.8)
	TimeFx.shake(0.05, 1.0)
	if life > 0.0:
		create_tween().tween_property(self, "_slit", 0.45, 0.5)
		_pour(9, 0.10)
		await get_tree().create_timer(1.6, false).timeout
		_go(&"rage")
		_gather()
		_tail_go(&"idle")
		_blows = 0
		_due = 2
		Sfx.play("serpent_roar", center(), 8.0, 0.85)
		create_tween().tween_property(self, "_swell", 0.2, 1.0)
	else:
		_go(&"dying")
		Game.boss_ended.emit()
		Game.enemy_killed.emit(self, &"cut")
		create_tween().tween_property(self, "_slit", 1.0, 0.9)
		_pour(34, 0.085)
		Sfx.play("gut_pour", belly.global_position, 6.0)


## Everyone it ate.
func _pour(many: int, every: float) -> void:
	for i in many:
		_shed(belly.global_position + Vector3(0, _rng.randf_range(-0.8, 0.5), 0), _toward * _rng.randf_range(2.0, 5.0) + Vector3(_rng.randf_range(-2, 2), _rng.randf_range(-0.5, 2.0), _rng.randf_range(-2, 2)), 1)
		if i % 3 == 0:
			Slicer.burst(&"blood", belly.global_position, _toward)
		if i % 5 == 2:
			Sfx.play("squelch_big", belly.global_position, 0.0)
		await get_tree().create_timer(every, false).timeout


func _shed(at: Vector3, speed: Vector3, many: int) -> void:
	for i in many:
		var kind: String = ["part_arm", "part_leg", "part_arm", "part_head", "part_trunk", "part_hand", "part_leg"][_rng.randi() % 7]
		var rb := RigidBody3D.new()
		rb.collision_layer = Layers.mask(Layers.DEBRIS)
		rb.collision_mask = Layers.mask(Layers.WORLD)
		rb.linear_damp = 0.6
		rb.angular_damp = 1.4
		var mesh := _part(kind)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = _loose_skin()
		var box := mesh.get_aabb()
		var bs := BoxShape3D.new()
		bs.size = box.size * Vector3(0.8, 0.95, 0.6)
		var cs := CollisionShape3D.new()
		cs.shape = bs
		cs.position = box.get_center()
		rb.add_child(mi)
		rb.add_child(cs)
		get_parent().add_child(rb)
		rb.global_transform = Transform3D(Basis.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, 0)), at)
		rb.reset_physics_interpolation()
		rb.linear_velocity = speed
		rb.angular_velocity = Vector3(_rng.randf_range(-5, 5), _rng.randf_range(-5, 5), _rng.randf_range(-5, 5))


var _loose: ShaderMaterial


func _loose_skin() -> ShaderMaterial:
	if _loose == null:
		_loose = SnakeBody.rot_skin(1.1)
		_loose.set_shader_parameter("wet", 1.0)
	return _loose


# ---------------------------------------------------------------- the end of it

func _dying(delta: float) -> void:
	_look_up(delta, 1.1 if _t < 3.6 else 0.45)
	_swell = lerpf(_swell, 0.1, 1.0 - exp(-delta * 0.5))
	_tail_go(&"gone") if _move != &"gone" else null
	_fire.set_shader_parameter("strength", 1.0 - smoothstep(2.0, 6.0, _t))
	_glow.light_energy = 1.4 * (1.0 - smoothstep(3.0, 7.0, _t))
	_boil(0.35 * (1.0 - smoothstep(4.0, 7.5, _t)))
	if _t - delta < 0.2 and _t >= 0.2:
		Sfx.play("serpent_roar", center(), 8.0, 0.75)
	if _t - delta < 4.9 and _t >= 4.9:
		TimeFx.shake(0.07, 0.9)
		Sfx.play("serpent_slam", center(), 8.0, 0.7)
		for i in 5:
			_thud(center() + Vector3(cos(i * 1.3), 0, sin(i * 1.3)) * 1.8, 1.8, 0.0, i == 0)
	if _t > 8.0:
		state = &"dead"  # it stays where it fell
		defeated.emit()


func _exit_tree() -> void:
	_boil(0.0)
