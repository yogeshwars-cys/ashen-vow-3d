## The Hanging Choir: dead Light-touched sewn into one body and hung from gold wire. Origin is the middle of the arena floor.
## Verse (tendrils and blood) -> three severed tendrils drop the body -> cut the small heads -> refrain beams -> the last head.
class_name HangingChoir
extends Node3D

signal health_changed(ratio: float)
signal defeated()

const ARENA := 9.0
const HANG := 7.6
const LOW := 1.7
const HEADS := 6
const SEVER := 35.0  # degrees from square across the tendril

var state: StringName = &"sleep"
var heads_left := HEADS + 1
var ceiling_y := 15.0

var _body: Node3D
var _main: ChoirHead
var _heads: Array[ChoirHead] = []
var _necks: Array[Tendril] = []
var _wires: Array[MeshInstance3D] = []
var _y := HANG
var _y_to := HANG
var _t := 0.0
var _age := 0.0
var _severed := 0
var _stuck: Array = []  # active strikes
var _next := {}  # attack name -> seconds
var _beam: Node3D
var _beam_a := 0.0
var _beam_left := 0.0
var _beam_dir := 1.0
var _beam_wait := 0.0
var _lunge := 0
var _lunge_state: StringName = &""
var _lunge_t := 0.0
var _lunge_from := Vector3.ZERO
var _lunge_to := Vector3.ZERO
var _parries := 0
var _heart: MeshInstance3D
var _glow: OmniLight3D
var _rng := RandomNumberGenerator.new()


## One singing head. Small ones hang on necks a blade can take; the great one waits for the end.
class ChoirHead extends Node3D:
	var boss: HangingChoir
	var great := false
	var size := 0.9
	var model: Node3D
	var gone := false
	var home := Vector3.ZERO
	var phase := 0.0
	var area: Area3D

	func setup(b: HangingChoir, is_great: bool, scale_to: float) -> void:
		boss = b
		great = is_great
		size = scale_to
		model = Assets.model("choir_head")
		model.scale = Vector3.ONE * (scale_to / 2.2)
		model.position.y = -scale_to * 0.5
		add_child(model)
		area = Area3D.new()
		area.collision_layer = Layers.mask(Layers.ENEMY_HURT)
		area.collision_mask = 0
		area.monitoring = false
		area.set_meta(&"owner_node", self)
		var cs := CollisionShape3D.new()
		var s := SphereShape3D.new()
		s.radius = scale_to * 0.55
		cs.shape = s
		area.add_child(cs)
		add_child(area)
		add_to_group(&"bolt_target")

	func center() -> Vector3:
		return global_position

	func take_hit(hit: HitInfo) -> StringName:
		return boss.head_hit(self, hit)

	func on_blade_cut(cut: BladeCut) -> StringName:
		return boss.head_cut(self, cut)


## The stuck end of a tendril. Only a cut square across it goes through.
class TendrilStrike extends Node3D:
	var boss: HangingChoir
	var rope: Tendril
	var ring: MeshInstance3D
	var t := 0.0
	var stuck := false
	var cut_off := false
	var root := Vector3.ZERO
	var area: Area3D

	func center() -> Vector3:
		return global_position + (root - global_position).normalized() * 1.3

	func take_hit(hit: HitInfo) -> StringName:
		if stuck and not cut_off:
			Slicer.burst(&"sparks", hit.point, -hit.direction)
			Sfx.play("hit_armor", hit.point, -4.0)
			return &"blocked"
		return &"immune"

	func on_blade_cut(cut: BladeCut) -> StringName:
		if not stuck or cut_off:
			return &"ignored"
		var along := (root - global_position).normalized()
		if rad_to_deg(asin(clampf(absf(cut.plane.normal.dot(along)), 0.0, 1.0))) < 90.0 - HangingChoir.SEVER:
			Slicer.burst(&"sparks", center(), -cut.forward)
			return &"blocked"
		boss.sever(self)
		return &"cut"


func _ready() -> void:
	_rng.randomize()
	_body = Node3D.new()
	add_child(_body)
	var flesh := Assets.model("choir_body")
	flesh.position.y = -0.6
	flesh.scale = Vector3.ONE * 1.25
	_body.add_child(flesh)
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.62, 0.28)
	_glow.light_energy = 5.0
	_glow.omni_range = 16.0
	_glow.position.y = -2.4
	_body.add_child(_glow)
	for i in 7:
		var w := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.02
		c.bottom_radius = 0.02
		c.height = 1.0
		c.radial_segments = 5
		c.material = Assets.mat("gold_leaf")
		w.mesh = c
		add_child(w)
		_wires.append(w)
	_main = ChoirHead.new()
	add_child(_main)
	_main.setup(self, true, 2.1)
	var face := OmniLight3D.new()
	face.light_color = Color(1.0, 0.66, 0.36)
	face.light_energy = 2.4
	face.omni_range = 5.0
	face.position = Vector3(0.5, 1.0, -2.2)
	_main.add_child(face)
	for i in HEADS:
		var h := ChoirHead.new()
		add_child(h)
		h.setup(self, false, 0.95)
		h.phase = i * TAU / HEADS
		_heads.append(h)
		var n := Tendril.new()
		n.thick = 0.17
		n.tip = 0.12
		add_child(n)
		_necks.append(n)
	_heart = MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.2
	hm.height = 0.44
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ember_heart.gdshader")
	mat.set_shader_parameter("power", 1.6)
	mat.render_priority = 20
	hm.material = mat
	_heart.mesh = hm
	_heart.set_meta(&"no_slice", true)
	_heart.visible = false
	_main.add_child(_heart)
	_place(0.0)


func start() -> void:
	if state != &"sleep":
		return
	state = &"verse"
	_next = {"tendril": 1.6, "blood": 4.5, "beam": 7.0}
	Sfx.play("boss_roar", global_position + Vector3(0, 5, 0), 2.0)
	TimeFx.shake(0.03, 1.4)
	Game.boss_started.emit("The Hanging Choir")
	_report()


func reset() -> void:
	for s: TendrilStrike in _stuck:
		s.queue_free()
	_stuck.clear()


func _report() -> void:
	var r := float(heads_left) / (HEADS + 1)
	health_changed.emit(r)
	Game.boss_health.emit(r)


func alive_heads() -> Array[ChoirHead]:
	return _heads.filter(func(h: ChoirHead) -> bool: return not h.gone)


func _player() -> Node3D:
	return Game.player if is_instance_valid(Game.player) and not Game.player.get(&"dead") else null


func _physics_process(delta: float) -> void:
	_t += delta
	_age += delta
	match state:
		&"verse":
			_verse(delta)
		&"fallen":
			if _t > 9.0:
				_rise()
		&"last":
			_last(delta)
	_strikes(delta)
	_beam_step(delta)
	_y = lerpf(_y, _y_to, 1.0 - exp(-delta * (7.0 if _y_to < _y else 1.3)))
	_place(delta)


# ---------------------------------------------------------------- body

func _place(delta: float) -> void:
	var sway := Vector3(sin(_age * 0.7) * 0.25, 0, cos(_age * 0.53) * 0.25) * (1.0 if state != &"fallen" else 0.2)
	_body.position = Vector3(0, _y, 0) + sway
	_body.rotation = Vector3(sin(_age * 0.6) * 0.03, _age * 0.09, cos(_age * 0.5) * 0.03)
	for i in _wires.size():
		var a := i * TAU / _wires.size()
		_wire(_wires[i], _body.position + Vector3(cos(a) * 0.3, 4.2, sin(a) * 0.3), Vector3(cos(a) * 2.4, ceiling_y, sin(a) * 2.4))
	var p := _player()
	for i in _heads.size():
		var h := _heads[i]
		if h.gone:
			continue
		var a := h.phase + sin(_age * 0.4 + i) * 0.25 + _age * 0.06
		var out := 2.9 + sin(_age * 0.8 + i * 2.0) * 0.35
		var y := _y - 0.6 + sin(_age * 1.1 + i * 1.7) * 0.5
		if state == &"fallen":
			out = 3.1
			y = 1.35 + sin(_age * 2.0 + i) * 0.12
		elif state == &"sleep":
			out = 2.0
			y = _y - 1.0
		var to := Vector3(cos(a) * out, y, sin(a) * out)
		h.position = h.position.lerp(to, 1.0 - exp(-delta * 4.0)) if delta > 0.0 else to
		var look: Vector3 = p.global_position + Vector3(0, 1.3, 0) if p else global_position + Vector3(0, 1, 20)
		_turn_head(h, look, delta)
		_necks[i].span(_body.position + Vector3(cos(a) * 0.7, 1.0, sin(a) * 0.7), h.position - h.basis.z * -0.18 + Vector3(0, 0.1, 0), -0.55, Vector3(-sin(a), 0, cos(a)) * sin(_age + i) * 0.25)
	if state != &"last" and state != &"dead" and state != &"open":
		_main.position = _body.position + Vector3(0, -0.5, 0) + (Vector3(0, 0, 1.6) if p == null else (p.global_position - global_position - _body.position) * Vector3(1, 0, 1)).limit_length(1.0).normalized() * 1.7
		_turn_head(_main, p.global_position + Vector3(0, 1.4, 0) if p else global_position + Vector3(0, 1, 20), delta)


func _wire(w: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var y := d.normalized()
	var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.FORWARD).normalized()
	w.transform = Transform3D(Basis(x, d, x.cross(y)), (a + b) * 0.5)


func _turn_head(h: Node3D, at: Vector3, delta: float) -> void:
	var d := at - h.global_position
	if d.length() < 0.2:
		return
	var want := Basis.looking_at(d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.96 else Vector3.RIGHT)
	h.basis = h.basis.orthonormalized().slerp(want, 1.0 - exp(-delta * 5.0)) if delta > 0.0 else want


# ---------------------------------------------------------------- verse

func _verse(delta: float) -> void:
	var p := _player()
	if p == null:
		return
	var left := alive_heads().size()
	var hurry := 1.0 + (HEADS - left) * 0.09
	for k: String in _next:
		_next[k] -= delta * hurry
	if _next.tendril <= 0.0 and _beam_left <= 0.0:
		_next.tendril = 2.7
		_strike_at(_floor_point(p.global_position + (p.get(&"velocity") as Vector3) * 0.45))
		if left <= 3:
			_strike_at(_floor_point(p.global_position + Vector3(_rng.randf_range(-3, 3), 0, _rng.randf_range(-3, 3))))
	if _next.blood <= 0.0 and _beam_left <= 0.0:
		_next.blood = 5.2
		_lob(p, mini(left, 3))
	if _next.beam <= 0.0:
		_next.beam = 13.0
		if left <= 4:
			_start_beam(p)


func _floor_point(at: Vector3) -> Vector3:
	var v := (at - global_position) * Vector3(1, 0, 1)
	return global_position + v.limit_length(ARENA - 0.6)


func _strike_at(at: Vector3) -> void:
	var s := TendrilStrike.new()
	s.boss = self
	add_child(s)
	s.global_position = at
	s.ring = MeshInstance3D.new()
	var disc := PlaneMesh.new()
	disc.size = Vector2(3.4, 3.4)
	var tm := ShaderMaterial.new()
	tm.shader = preload("res://shaders/strike_mark.gdshader")
	disc.material = tm
	s.ring.mesh = disc
	s.ring.position.y = 0.04
	s.add_child(s.ring)
	s.rope = Tendril.new()
	s.rope.top_level = true
	s.rope.visible = false
	s.add_child(s.rope)
	Sfx.play("chain_snap", at, -12.0, 0.7)
	_stuck.append(s)


func _strikes(delta: float) -> void:
	for s: TendrilStrike in _stuck.duplicate():
		s.t += delta
		var from := global_position + _body.position + Vector3(0, -0.2, 0)
		if s.cut_off:
			if s.t > 1.2:
				_stuck.erase(s)
				s.queue_free()
			continue
		if not s.stuck:
			((s.ring.mesh as PlaneMesh).material as ShaderMaterial).set_shader_parameter("close", clampf(s.t / 0.9, 0.0, 1.0))
			if s.t > 0.68:
				var k := clampf((s.t - 0.68) / 0.22, 0.0, 1.0)
				s.rope.visible = true
				s.rope.global_transform = Transform3D.IDENTITY
				s.rope.span(from, from.lerp(s.global_position, k * k), 0.0, Vector3(sin(_age * 9.0), 0, cos(_age * 9.0)) * (1.0 - k))
			if s.t >= 0.9:
				_land(s)
		else:
			s.root = from
			s.rope.global_transform = Transform3D.IDENTITY
			var give := clampf((s.t - 4.4) / 0.5, 0.0, 1.0)
			s.rope.span(from, s.global_position.lerp(from, give), 0.25 * (1.0 - give), Vector3(sin(_age * 3.0), 0, cos(_age * 2.6)) * 0.12)
			s.rope.mat.set_shader_parameter("heat", 0.25 + 0.2 * sin(_age * 6.0))
			if give >= 1.0:
				_stuck.erase(s)
				s.queue_free()


func _land(s: TendrilStrike) -> void:
	s.stuck = true
	s.ring.visible = false
	s.root = global_position + _body.position
	s.rope.tip = 0.13
	Sfx.play("boss_tendril", s.global_position)
	Slicer.burst(&"dust", s.global_position + Vector3(0, 0.1, 0), Vector3.UP)
	TimeFx.shake(0.02, 0.2)
	var p := _player()
	if p and ((p.global_position - s.global_position) * Vector3(1, 0, 1)).length() < 1.05 and p.global_position.y - global_position.y < 1.5:
		var hit := HitInfo.new()
		hit.damage = 30.0
		hit.kind = &"slam"
		hit.parryable = false
		hit.source = _main
		hit.direction = (p.global_position - s.global_position).normalized()
		p.take_hit(hit)
	s.area = Area3D.new()
	s.area.collision_layer = Layers.mask(Layers.ENEMY_HURT)
	s.area.collision_mask = 0
	s.area.monitoring = false
	s.area.set_meta(&"owner_node", s)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 3.4
	cs.shape = cap
	var d := (s.root - s.global_position).normalized()
	var x := d.cross(Vector3.FORWARD).normalized()
	cs.transform = Transform3D(Basis(x, d, x.cross(d)), d * 1.6)
	s.area.add_child(cs)
	s.add_child(s.area)


func sever(s: TendrilStrike) -> void:
	s.cut_off = true
	s.t = 0.0
	s.area.queue_free()
	var cut_at := s.center()
	Slicer.burst(&"blood", cut_at, Vector3.UP)
	Slicer.burst(&"light", cut_at, Vector3.UP)
	Sfx.play("slice_wet", cut_at)
	Sfx.play("chain_snap", cut_at, -3.0)
	s.rope.span(cut_at, s.global_position, 0.0)
	s.rope.mat.set_shader_parameter("wither", 1.0)
	var up := Tendril.new()
	add_child(up)
	up.top_level = true
	up.span(s.root, cut_at, 0.3)
	var tw := up.create_tween()
	tw.tween_method(func(k: float) -> void: up.span(s.root if is_instance_valid(s) else global_position + _body.position, cut_at.lerp(global_position + _body.position, k), 0.3 + k, Vector3(sin(k * 20.0), 0, cos(k * 17.0)) * 0.8), 0.0, 1.0, 0.6)
	tw.tween_callback(up.queue_free)
	_severed += 1
	TimeFx.shake(0.015, 0.2)
	if _severed >= 3 and state == &"verse":
		_fall()


func _fall() -> void:
	state = &"fallen"
	_t = 0.0
	_severed = 0
	_y_to = LOW
	_stop_beam()
	for s: TendrilStrike in _stuck.duplicate():
		if not s.cut_off:
			_stuck.erase(s)
			s.queue_free()
	Sfx.play("boss_roar", global_position + Vector3(0, 3, 0))
	get_tree().create_timer(0.55, false).timeout.connect(func() -> void:
		TimeFx.shake(0.06, 0.7)
		Sfx.play("penitent_slam", global_position)
		for i in 6:
			Slicer.burst(&"dust", global_position + Vector3(cos(i) * 2.5, 0.2, sin(i) * 2.5), Vector3.UP))


func _rise() -> void:
	if state == &"dead":
		return
	_t = 0.0
	_y_to = HANG
	_next = {"tendril": 1.6, "blood": 3.4, "beam": 4.6}
	state = &"verse"
	Sfx.play("boss_roar", global_position + Vector3(0, 5, 0), -4.0, 1.1)


func head_hit(h: ChoirHead, hit: HitInfo) -> StringName:
	if state == &"dead":
		return &"immune"
	if h.great and state == &"last" and hit.kind == &"bolt":
		return &"blocked"
	Slicer.burst(&"blood", hit.point, -hit.direction)
	Sfx.play("hit_flesh", hit.point)
	return &"hit"


func head_cut(h: ChoirHead, cut: BladeCut) -> StringName:
	if h.gone or state == &"dead" or state == &"sleep":
		return &"ignored"
	if h.great:
		if state == &"open" and absf(cut.plane.distance_to(_heart.global_position)) < 0.3:
			_end(cut)
			return &"core"
		Slicer.burst(&"sparks", h.global_position, -cut.forward)
		return &"blocked"
	_take_head(h, cut)
	return &"cut"


func _take_head(h: ChoirHead, cut: BladeCut) -> void:
	h.gone = true
	heads_left -= 1
	h.remove_from_group(&"bolt_target")
	h.area.queue_free()
	Slicer.slice_node(h.model, cut, {"cap": MeshSlicer.flesh_cap(), "burst": &"blood", "sfx": "slice_wet", "impulse": 2.0})
	Slicer.burst(&"light", h.global_position, Vector3.UP)
	Sfx.play("boss_head_die", h.global_position)
	var i := _heads.find(h)
	var neck := _necks[i]
	neck.mat.set_shader_parameter("wither", 1.0)
	var from: Vector3 = neck.points[0]
	var end: Vector3 = neck.points[-1]
	var tw := neck.create_tween()
	tw.tween_method(func(k: float) -> void: neck.span(_body.position + (from - _body.position), end.lerp(_body.position + Vector3(0, -1.6, 0), k), 0.2), 0.0, 1.0, 0.9)
	Game.say(StringName("choir_head_%d" % (HEADS - alive_heads().size())))
	_report()
	if alive_heads().is_empty():
		_begin_last()


func _lob(p: Node3D, count: int) -> void:
	var from := alive_heads()
	from.shuffle()
	for i in mini(count, from.size()):
		var h := from[i]
		get_tree().create_timer(i * 0.35, false).timeout.connect(func() -> void:
			if not is_instance_valid(h) or h.gone or not is_instance_valid(p) or state != &"verse":
				return
			var at := h.global_position - h.global_basis.z * 0.5
			var to := _floor_point(p.global_position + Vector3(_rng.randf_range(-1.4, 1.4), 0, _rng.randf_range(-1.4, 1.4)))
			var b := BloodBolt.fire(h, at, to)
			var time := 1.25
			b.gravity = 7.0
			b.puddle = true
			b.velocity = (to - at) / time + Vector3(0, 0.5 * b.gravity * time, 0))


# ---------------------------------------------------------------- refrain

func _start_beam(p: Node3D) -> void:
	Sfx.play("cantor_song", global_position + Vector3(0, 3, 0), 3.0, 0.7)
	_beam_wait = 1.1
	_beam_left = 5.2
	_beam_dir = 1.0 if _rng.randf() < 0.5 else -1.0
	var d := p.global_position - global_position
	_beam_a = atan2(d.z, d.x) - _beam_dir * 1.9
	_beam = Node3D.new()
	add_child(_beam)
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.09
	c.bottom_radius = 0.09
	c.height = ARENA + 1.5
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(4.0, 2.6, 1.0)
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	c.material = m
	mi.mesh = c
	mi.rotation.z = PI * 0.5
	mi.position.x = (ARENA + 1.5) * 0.5
	_beam.add_child(mi)
	for i in 3:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.75, 0.4)
		l.light_energy = 1.6
		l.omni_range = 4.5
		l.position.x = 2.0 + i * 3.0
		_beam.add_child(l)


func _beam_step(delta: float) -> void:
	if _beam == null:
		return
	if state != &"verse":
		_stop_beam()
		return
	var warm := _beam_wait > 0.0
	_beam_wait -= delta
	_beam_left -= delta
	if not warm:
		_beam_a += _beam_dir * delta * 1.15
	_beam.position = Vector3(0, 0.62, 0)
	_beam.rotation.y = -_beam_a
	_beam.scale = Vector3(1, 0.15, 0.15) if warm else Vector3.ONE
	var p := _player()
	if p and not warm:
		var local := p.global_position - _beam.global_position
		var dir := Vector3(cos(_beam_a), 0, sin(_beam_a))
		var along := local.dot(dir)
		var off := absf(local.dot(Vector3(-dir.z, 0, dir.x)))
		if along > 0.5 and off < 0.36 and p.global_position.y - global_position.y < 0.55:
			var hit := HitInfo.new()
			hit.damage = 22.0
			hit.kind = &"slam"
			hit.parryable = false
			hit.source = _main
			hit.direction = Vector3(-dir.z, 0, dir.x) * _beam_dir
			if p.take_hit(hit) == &"hit":
				p.set(&"_iframe", 0.8)
	if _beam_left <= 0.0:
		_stop_beam()


func _stop_beam() -> void:
	_beam_left = 0.0
	if is_instance_valid(_beam):
		_beam.queue_free()
	_beam = null


# ---------------------------------------------------------------- the last head

func _begin_last() -> void:
	state = &"last"
	_t = 0.0
	_y_to = HANG + 1.0
	_parries = 0
	_lunge_state = &"rest"
	_lunge_t = -1.8
	_stop_beam()
	for s: TendrilStrike in _stuck.duplicate():
		_stuck.erase(s)
		s.queue_free()
	Game.say(&"choir_break")


func _last(delta: float) -> void:
	var p := _player()
	_lunge_t += delta
	_neck_to_main()
	if p == null:
		return
	var eye := p.global_position + Vector3(0, 1.35, 0)
	var flat := (_main.global_position - p.global_position) * Vector3(1, 0, 1)
	match _lunge_state:
		&"rest":
			var side := flat.normalized() if flat.length() > 0.5 else Vector3.BACK
			var hover := _floor_point(p.global_position + side.rotated(Vector3.UP, delta * 0.7) * 5.2) + Vector3(0, 2.4 + sin(_age * 1.6) * 0.25, 0)
			_main.global_position = _main.global_position.lerp(hover, 1.0 - exp(-delta * 2.6))
			_turn_head(_main, eye, delta)
			if _lunge_t > 1.3:
				_lunge_state = &"wind"
				_lunge_t = 0.0
				_lunge_from = _main.global_position
				Sfx.play("enemy_windup", _main.global_position, 4.0, 0.6)
		&"wind":
			_turn_head(_main, eye, delta * 2.0)
			_main.global_position = _lunge_from + _main.global_basis.z * smoothstep(0.0, 0.75, _lunge_t) * 1.2
			if _lunge_t > 0.55 and _lunge_t - delta <= 0.55:
				Slicer.burst(&"glint", _main.global_position - _main.global_basis.z * 1.0, Vector3.UP)
			if _lunge_t > 0.8:
				_lunge_state = &"dash"
				_lunge_t = 0.0
				_lunge_from = _main.global_position
				_lunge_to = eye - _main.global_basis.z * 2.4
				Sfx.play("swing_heavy", _main.global_position, 2.0, 0.7)
		&"dash":
			var k := clampf(_lunge_t / 0.42, 0.0, 1.0)
			_main.global_position = _lunge_from.lerp(_lunge_to, k)
			if _main.global_position.distance_to(eye) < 1.35:
				var hit := HitInfo.new()
				hit.damage = 26.0
				hit.kind = &"heavy"
				hit.source = _main
				hit.direction = -_main.global_basis.z
				var got: StringName = p.take_hit(hit)
				if got == &"parried":
					_parried()
					return
				if got != &"immune":
					_lunge_state = &"rest"
					_lunge_t = -0.6
			if k >= 1.0 and _lunge_state == &"dash":
				_lunge_state = &"rest"
				_lunge_t = -0.5
		&"reel":
			_main.global_position = _main.global_position.lerp(_lunge_to, 1.0 - exp(-delta * 7.0))
			if _lunge_t > 0.55:
				_lunge_state = &"rest"
				_lunge_t = 0.55


func _parried() -> void:
	_parries += 1
	var back := _main.global_basis.z * Vector3(1, 0, 1)
	_lunge_to = _floor_point(_main.global_position + back.normalized() * 2.2) + Vector3(0, 1.9, 0)
	_lunge_state = &"reel"
	_lunge_t = 0.0
	Sfx.play("enemy_hurt", _main.global_position, 4.0, 0.6)
	if _parries >= 3:
		_open()


func _open() -> void:
	state = &"open"
	_heart.visible = true
	_heart.position = Vector3(0, -0.18, -0.52)
	var tw := create_tween()
	var p := _player()
	var at := _floor_point(_main.global_position) + Vector3(0, 1.35, 0)
	if p:
		at = _floor_point(p.global_position + ((_main.global_position - p.global_position) * Vector3(1, 0, 1)).normalized() * 2.1) + Vector3(0, 1.35, 0)
	tw.tween_property(_main, "global_position", at, 0.7).set_trans(Tween.TRANS_BACK)
	Game.say(&"choir_open")
	get_tree().create_timer(8.0, false).timeout.connect(func() -> void:
		if state == &"open":
			state = &"last"
			_heart.visible = false
			_parries = 2
			_lunge_state = &"rest"
			_lunge_t = 0.0)


func _neck_to_main() -> void:
	var n := _necks[0]
	n.mat.set_shader_parameter("wither", 0.0)
	n.thick = 0.4
	n.tip = 0.3
	n.span(_body.position + Vector3(0, -0.2, 0), _main.position + _main.basis.z * 0.3, 0.6)


func _process(_delta: float) -> void:
	if state == &"open":
		_neck_to_main()


func _end(cut: BladeCut) -> void:
	state = &"dead"
	heads_left = 0
	_heart.visible = false
	_necks[0].visible = false
	_main.area.queue_free()
	Slicer.slice_node(_main.model, cut, {"cap": MeshSlicer.flesh_cap(), "burst": &"light", "sfx": "slice_wet", "impulse": 1.2})
	for i in 4:
		Slicer.burst(&"light", _main.global_position, Vector3.UP.rotated(Vector3.RIGHT, i))
	Sfx.play("boss_head_die", _main.global_position, 4.0, 0.7)
	_report()
	Game.boss_ended.emit()
	Game.enemy_killed.emit(self, &"cut")
	_y_to = HANG + 2.0
	create_tween().tween_property(_glow, "light_energy", 0.0, 5.0)
	defeated.emit()
