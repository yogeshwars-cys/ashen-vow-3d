## The knight. First-person movement, directional slashes, blade mode, parry, and everything that can hurt him.
class_name Player
extends CharacterBody3D

signal died()
signal parried(attacker: Node)
signal cut_made(result: StringName)
signal hurt(amount: float, direction: Vector3)
signal weapon_changed(title: String)
signal absolved()

const WALK := 4.6
const RUN := 7.6
const GRAVITY := 19.0
const JUMP_V := 6.46  # 1.1 m
const GRACE := 0.1
const STEP_UP := 0.35
const DODGE_TIME := 0.22
const DODGE_SPEED := 18.2  # 4 m in 0.22 s
const IFRAMES := 0.2
const EYE := 1.64
const PARRY_WINDOW := 0.2
const PARRY_REST := 0.42
const BLADE_REACH := 3.2
const BLADE_SCALE := 0.12
const CUT_GAP := 0.13
const CUT_COST := 5.0
const DRAIN := 12.0
const LOOK := 0.0022

var max_health := 100.0
var health := 100.0
var max_stamina := 100.0
var stamina := 100.0
var max_fervour := 100.0
var fervour := 60.0
var max_flasks := 3
var flasks := 3
var weapon: StringName = &"longsword"
var weapons: Array[StringName] = [&"longsword", &"greatsword", &"rapier"]
var blade_mode := false
var blade_stroke := Vector2.RIGHT
var locked := false
var god := false
var dead := false
var camera: Camera3D
var view: ViewModel
var step_kind := "stone"
var can_run := true
var falls_hurt := false  # only where there is something high to fall from
var running := false
var yaw := 0.0
var pitch := 0.0
var ash := 0.0
var sink := 0.0  # metres the eyes are lowered, for lying and kneeling
var lean := 0.0
var seat: Node3D  # when set, the eyes ride on it and `yaw` and `pitch` are measured from it
var seat_zoom := 1.0  # share of the usual field of view while seated
var seat_free := true  # may the player look around from the seat
var seat_reach := Vector4(-1.4, 1.4, -0.95, 0.6)  # yaw from, to, pitch from, to

var _rig: Node3D
var _screen: ColorRect
var _line: MeshInstance3D
var _motion: Array = []  # [real time, Vector2 pixels]
var _clock := 0.0
var _drag := Vector2.ZERO
var _flick_open := true
var _cut_wait := 0.0
var _blade_toggle := false
var _blade_blend := 0.0
var _smear := 0.0
var _flash := 0.0
var _hurt := 0.0
var _coyote := 0.0
var _jump_wish := 0.0
var _dodge_left := 0.0
var _dodge_rest := 0.0
var _iframe := 0.0
var _dodge_dir := Vector3.ZERO
var _parry_left := 0.0
var _parry_rest := 0.0
var _stam_rest := 0.0
var _swing := {}
var _swing_t := 0.0
var _swing_hits := {}
var _swing_wall := false
var _queued := {}
var _combo := 0
var _combo_rest := 0.0
var _drinking := 0.0
var _step_len := 0.0
var _air_v := 0.0
var _punch := Vector3.ZERO
var _punch_v := Vector3.ZERO
var _dip := 0.0
var _dip_v := 0.0
var _turn_to: Variant = null
var _turn_left := 0.0
var _near: Node = null
var _blade_loop: AudioStreamPlayer
var _heartbeat: AudioStreamPlayer
var _slope_dead := 0.0


func _ready() -> void:
	add_to_group(&"player")
	collision_layer = Layers.mask(Layers.PLAYER) | Layers.mask(Layers.PLAYER_HURT)
	collision_mask = Layers.mask(Layers.WORLD) | Layers.mask(Layers.ENEMY)
	floor_snap_length = 0.3
	floor_max_angle = deg_to_rad(50)
	var shape := CapsuleShape3D.new()
	shape.radius = 0.34
	shape.height = 1.8
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = 0.9
	add_child(cs)
	yaw = rotation.y
	rotation = Vector3(0, yaw, 0)
	_rig = Node3D.new()
	_rig.top_level = true
	_rig.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_rig)
	camera = Camera3D.new()
	camera.near = 0.05
	camera.far = 400.0
	_rig.add_child(camera)
	camera.make_current()
	view = ViewModel.new()
	camera.add_child(view)
	view.setup(self)
	_build_line()
	_build_screen()
	_follow()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	view.equip(weapon, true)


func _exit_tree() -> void:
	TimeFx.release(&"blade")
	for p in [_blade_loop, _heartbeat]:
		if is_instance_valid(p):
			p.stop()


func _build_line() -> void:
	_line = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/blade_line.gdshader")
	mat.render_priority = 100
	quad.material = mat
	_line.mesh = quad
	_line.extra_cull_margin = 16000.0
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.visible = false
	camera.add_child(_line)


func _build_screen() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	_screen = ColorRect.new()
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/blade_mode_screen.gdshader")
	_screen.material = mat
	_screen.visible = false
	layer.add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if dead:
		return
	if event is InputEventMouseMotion:
		var px: Vector2 = event.screen_relative if event.screen_relative != Vector2.ZERO else event.relative
		_mouse_moved(px)
		return
	if locked or event.is_echo():
		return
	if event.is_action_pressed(&"attack"):
		if blade_mode:
			_blade_cut(blade_stroke)
		else:
			_ask_swing()
	elif event.is_action_pressed(&"blade_mode"):
		if not Game.settings.get("hold_blade", true):
			_blade_toggle = not _blade_toggle
	elif event.is_action_pressed(&"parry"):
		_parry()
	elif event.is_action_pressed(&"dodge"):
		_dodge()
	elif event.is_action_pressed(&"jump"):
		_jump_wish = GRACE
	elif event.is_action_pressed(&"interact"):
		if is_instance_valid(_near):
			_near.interact(self)
	elif event.is_action_pressed(&"flask"):
		_drink()
	elif event.is_action_pressed(&"weapon_next"):
		_cycle(1)
	elif event.is_action_pressed(&"weapon_prev"):
		_cycle(-1)
	else:
		for i in 3:
			if event.is_action_pressed(StringName("weapon_%d" % (i + 1))) and i < weapons.size():
				equip(weapons[i])


func _mouse_moved(px: Vector2) -> void:
	_motion.append([_clock, px])
	var sens := LOOK * float(Game.settings.get("sensitivity", 1.0))
	if blade_mode:
		_aim_blade(px)
		sens *= 0.3
	if seat and seat_free:
		_turn(px * sens)
		yaw = clampf(yaw, seat_reach.x, seat_reach.y)
		pitch = clampf(pitch, seat_reach.z, seat_reach.w)
		return
	if locked:
		return
	_turn(px * sens)


func _turn(rad: Vector2) -> void:
	yaw = wrapf(yaw - rad.x, -PI, PI)
	pitch = clampf(pitch - rad.y * (-1.0 if Game.settings.get("invert_y", false) else 1.0), -1.5, 1.5)
	view.looked(rad)


## Mouse travel over the last `window` real seconds, in screen pixels.
func _recent(window: float) -> Vector2:
	var sum := Vector2.ZERO
	for m: Array in _motion:
		if _clock - m[0] <= window:
			sum += m[1]
	return sum


## The line follows the drag. A quick flick cuts at once, along the flick itself.
func _aim_blade(px: Vector2) -> void:
	_drag = _drag * exp(-px.length() / 55.0) + px
	if _drag.length() > 7.0:
		blade_stroke = Vector2(_drag.x, -_drag.y).normalized()
	var quick := _recent(0.06)
	var speed := quick.length() / 0.06
	if not _flick_open and speed < 700.0:
		_flick_open = true
	if _flick_open and speed > 2100.0 and quick.length() > 110.0:
		_flick_open = false
		_drag = quick
		_blade_cut(Vector2(quick.x, -quick.y).normalized())


# ---------------------------------------------------------------- frame

func _process(delta: float) -> void:
	var real := TimeFx.real_delta(delta)
	_clock += real
	while _motion.size() > 0 and _clock - _motion[0][0] > 0.25:
		_motion.pop_front()
	_cut_wait = maxf(0.0, _cut_wait - real)
	if _clock - (_motion[-1][0] if _motion.size() > 0 else -1.0) > 0.05:
		_flick_open = true
	_stick(real)
	_blade_update(real)
	if _turn_to is Vector3:
		_turn_step(real)
	_spring(real)
	_follow()
	_find_use()
	_paint(real)


func _stick(real: float) -> void:
	var v := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	if locked or dead or v == Vector2.ZERO:
		return
	if blade_mode:
		if v.length() > 0.5:
			blade_stroke = Vector2(v.x, -v.y).normalized()
		_turn(v * 0.5 * real)
	else:
		_turn(v * v.length() * 3.0 * real * float(Game.settings.get("sensitivity", 1.0)))


func _spring(real: float) -> void:
	var dt := minf(real, 0.033)
	_punch_v += (-_punch * 210.0 - _punch_v * 21.0) * dt
	_punch += _punch_v * dt
	_dip_v += (-_dip * 190.0 - _dip_v * 19.0) * dt
	_dip += _dip_v * dt


func _follow() -> void:
	var body := get_global_transform_interpolated().origin if is_inside_tree() else position
	var eye := EYE + _dip - sink
	var roll := lean
	if dead:
		_slope_dead = minf(1.0, _slope_dead + get_process_delta_time() * 1.6)
		var k := _slope_dead * _slope_dead
		eye = lerpf(EYE, 0.28, k)
		roll = -1.1 * k
	_rig.position = body + Vector3(0, eye, 0)
	var shake := TimeFx.shake_offset() * float(Game.settings.get("shake", 1.0))
	_rig.basis = Basis.from_euler(Vector3(pitch + _punch.x + shake.x, yaw + _punch.y + shake.y, _punch.z + shake.z + roll))
	if is_instance_valid(seat) and seat.is_inside_tree():
		_rig.transform = seat.global_transform * Transform3D(_rig.basis, Vector3.ZERO)
	var wide := deg_to_rad(float(Game.settings.get("fov", 96.0))) * (seat_zoom if seat else 1.0) * lerpf(1.0, 0.77, _ease(_blade_blend))
	camera.fov = rad_to_deg(2.0 * atan(tan(wide * 0.5) * 9.0 / 16.0))


func _ease(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)


func _paint(real: float) -> void:
	_smear = maxf(0.0, _smear - real * 6.0)
	_flash = maxf(0.0, _flash - real * 1.6)
	_hurt = maxf(0.0, _hurt - real * 1.8)
	var low := clampf(1.0 - health / 30.0, 0.0, 1.0) if not dead else 1.0
	var on := _blade_blend > 0.001 or _smear > 0.001 or _flash > 0.001 or _hurt > 0.001 or low > 0.001
	_screen.visible = on
	if on:
		var m: ShaderMaterial = _screen.material
		m.set_shader_parameter("amount", _ease(_blade_blend))
		m.set_shader_parameter("smear", _smear)
		m.set_shader_parameter("stroke", blade_stroke)
		m.set_shader_parameter("flash", _flash)
		m.set_shader_parameter("hurt", _hurt)
		m.set_shader_parameter("low", low)
	_line.visible = _blade_blend > 0.01
	if _line.visible:
		var lm: ShaderMaterial = (_line.mesh as QuadMesh).material
		lm.set_shader_parameter("stroke", blade_stroke)
		lm.set_shader_parameter("amount", _ease(_blade_blend))
		lm.set_shader_parameter("reach", BLADE_REACH)
		lm.set_shader_parameter("slash", _smear)
	if low > 0.001 and not is_instance_valid(_heartbeat) and not dead:
		_heartbeat = Sfx.loop("heartbeat", -8.0)
	elif (low <= 0.001 or dead) and is_instance_valid(_heartbeat):
		_heartbeat.stop()
		_heartbeat = null


# ---------------------------------------------------------------- blade mode

func _blade_wanted() -> bool:
	if locked or dead or _dodge_left > 0.0:
		return false
	return Input.is_action_pressed(&"blade_mode") if Game.settings.get("hold_blade", true) else _blade_toggle


func _blade_update(real: float) -> void:
	var want := _blade_wanted()
	if blade_mode:
		if not god:
			fervour = maxf(0.0, fervour - DRAIN * real)
		if not want or fervour <= 0.0:
			_blade_end()
	elif want and fervour > 8.0:
		_blade_begin()
	_blade_blend = move_toward(_blade_blend, 1.0 if blade_mode else 0.0, real / 0.12)


func _blade_begin() -> void:
	blade_mode = true
	_drag = Vector2.ZERO
	_flick_open = false
	_swing = {}
	_queued = {}
	var recent := _recent(0.12)
	if recent.length() > 12.0:
		blade_stroke = Vector2(recent.x, -recent.y).normalized()
	TimeFx.slow(&"blade", BLADE_SCALE)
	Sfx.play("blade_enter")
	_blade_loop = Sfx.loop("blade_loop", -10.0)


func _blade_end() -> void:
	blade_mode = false
	_blade_toggle = false
	TimeFx.release(&"blade")
	Sfx.play("blade_exit", null, -4.0)
	if is_instance_valid(_blade_loop):
		_blade_loop.stop()


## The plane through the lens that shows on screen as a straight line along `stroke`.
func make_cut(stroke: Vector2) -> BladeCut:
	var cut := BladeCut.new()
	var b := camera.global_basis
	var along := (b.x * stroke.x + b.y * stroke.y).normalized()
	cut.origin = camera.global_position
	cut.forward = -b.z.normalized()
	cut.stroke = stroke
	cut.plane = Plane(cut.forward.cross(along).normalized(), cut.origin)
	cut.damage = float(WeaponData.of(weapon).blade_damage)
	cut.source = self
	return cut


func _blade_cut(stroke: Vector2) -> void:
	if _cut_wait > 0.0 or fervour < 1.0 or stroke == Vector2.ZERO:
		return
	_cut_wait = CUT_GAP
	blade_stroke = stroke.normalized()
	if not god:
		fervour = maxf(0.0, fervour - CUT_COST)
	_smear = 1.0
	_punch_v += Vector3(-stroke.y * -0.5, -stroke.x * 0.5, -stroke.x * 0.35) * 0.9
	view.blade_cut(blade_stroke)
	Sfx.play("blade_cut")
	var cut := make_cut(blade_stroke)
	var best: StringName = &"ignored"
	var rank := {&"ignored": 0, &"blocked": 1, &"cut": 2, &"core": 3}
	for target in _in_plane(cut):
		if not is_instance_valid(target):
			continue
		var got: StringName = target.on_blade_cut(cut)
		if rank.get(got, 0) > rank[best]:
			best = got
	_scar(cut)
	if best == &"core":
		_absolution()
	elif best == &"cut":
		TimeFx.shake(0.012, 0.14)
	elif best == &"blocked":
		Sfx.play("hit_armor")
	cut_made.emit(best)
	Game.hit_landed.emit(best, &"blade")


## Everything cuttable that the flat of the cut passes through, nearest first.
func _in_plane(cut: BladeCut) -> Array:
	var along := (camera.global_basis.x * cut.stroke.x + camera.global_basis.y * cut.stroke.y).normalized()
	var box := BoxShape3D.new()
	box.size = Vector3(BLADE_REACH * 1.9, 0.05, BLADE_REACH)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = Transform3D(Basis(along, cut.plane.normal, along.cross(cut.plane.normal)), cut.origin + cut.forward * BLADE_REACH * 0.5)
	q.collision_mask = Layers.mask(Layers.ENEMY_HURT) | Layers.mask(Layers.SLICEABLE)
	q.collide_with_areas = true
	q.exclude = [get_rid()]
	var found: Array = []
	for hit in get_world_3d().direct_space_state.intersect_shape(q, 48):
		var who := Layers.owner_of(hit.collider)
		if who == null or found.has(who) or not who.has_method(&"on_blade_cut") or not _sees(hit.collider, who):
			continue
		found.append(who)
	found.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(cut.origin) < b.global_position.distance_squared_to(cut.origin))
	return found


func _sees(body: Node3D, who: Node) -> bool:
	var at: Vector3 = who.center() if who.has_method(&"center") else body.global_position
	var q := PhysicsRayQueryParameters3D.create(camera.global_position, at, Layers.mask(Layers.WORLD), [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return true
	return Layers.owner_of(hit.collider) == who or Layers.cuttable(hit.collider) or hit.position.distance_to(at) < 0.6


## A glowing scratch on stone where the cut met the world.
func _scar(cut: BladeCut) -> void:
	var along := (camera.global_basis.x * cut.stroke.x + camera.global_basis.y * cut.stroke.y).normalized()
	var space := get_world_3d().direct_space_state
	var pts := PackedVector3Array()
	var norms := PackedVector3Array()
	for i in 33:
		var a := lerpf(-0.75, 0.75, i / 32.0)
		var d := cut.forward * cos(a) + along * sin(a)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(cut.origin, cut.origin + d * BLADE_REACH, Layers.mask(Layers.WORLD), [get_rid()]))
		if hit.is_empty() or Layers.cuttable(hit.collider):
			_draw_scar(pts, norms, cut.plane.normal)
			pts.clear()
			norms.clear()
			continue
		pts.push_back(hit.position + hit.normal * 0.006)
		norms.push_back(hit.normal)
		if i % 6 == 3:
			Slicer.burst(&"sparks", hit.position, hit.normal)
	_draw_scar(pts, norms, cut.plane.normal)


func _draw_scar(pts: PackedVector3Array, norms: PackedVector3Array, side: Vector3) -> void:
	if pts.size() < 2:
		return
	var host: Node = Game.level if is_instance_valid(Game.level) else get_parent()
	var im := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(3.0, 1.5, 0.5)
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, mat)
	for i in pts.size():
		var w := 0.009 * sin(PI * (i + 0.5) / pts.size())
		var s := (side - norms[i] * side.dot(norms[i])).normalized() * w
		im.surface_add_vertex(pts[i] - s)
		im.surface_add_vertex(pts[i] + s)
	im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mat, "albedo_color", Color(0.5, 0.06, 0.0), 0.7)
	tw.tween_property(mat, "albedo_color", Color(0, 0, 0), 1.4)
	tw.tween_callback(mi.queue_free)


func _absolution() -> void:
	health = minf(max_health, health + 40.0)
	stamina = max_stamina
	fervour = max_fervour
	_flash = 1.0
	TimeFx.hitstop(0.35, 0.02)
	TimeFx.shake(0.02, 0.4)
	Sfx.play("absolution")
	absolved.emit()


# ---------------------------------------------------------------- slashes

func _ask_swing() -> void:
	if _drinking > 0.0:
		return
	var data := WeaponData.of(weapon)
	var move := _recent(0.12)
	var stroke: Vector2
	if move.length() >= 14.0:
		stroke = Vector2(move.x, -move.y).normalized()
	else:
		var combo: Array = data.combo
		stroke = (combo[_combo % combo.size()] as Vector2).normalized()
	if _swing.is_empty() and _dodge_left <= 0.0:
		_start_swing(stroke)
	else:
		_queued = {"stroke": stroke, "until": _clock + 0.35}


func _start_swing(stroke: Vector2) -> void:
	var data := WeaponData.of(weapon)
	if stamina <= 0.0:
		return
	stamina -= float(data.stamina)
	_stam_rest = 0.55
	_swing = data.duplicate()
	_swing["stroke"] = stroke
	_swing_t = 0.0
	_swing_hits = {}
	_swing_wall = false
	_combo += 1
	_combo_rest = 1.0
	view.swing(stroke, data)


func last_stroke() -> Vector2:
	return _swing.get("stroke", Vector2.ZERO)


func swinging() -> bool:
	return not _swing.is_empty()


func _swing_tick(delta: float) -> void:
	_combo_rest -= delta
	if _combo_rest <= 0.0:
		_combo = 0
	if _swing.is_empty():
		if not _queued.is_empty() and _dodge_left <= 0.0:
			var q := _queued
			_queued = {}
			if _clock <= q.until:
				_start_swing(q.stroke)
		return
	var before := _swing_t
	_swing_t += delta
	var a: float = _swing.startup
	var b: float = a + _swing.active
	if before < a and _swing_t >= a:
		Sfx.play(_swing.sound, null, -3.0)
		var s: Vector2 = _swing.stroke
		_punch_v += Vector3(s.y * 0.35, -s.x * 0.4, -s.x * 0.22) * (1.6 if _swing.kind == &"heavy" else 0.8)
	if _swing_t >= a and before < b:
		_sweep(clampf((before - a) / _swing.active, 0.0, 1.0), clampf((_swing_t - a) / _swing.active, 0.0, 1.0))
	if _swing_t >= b + _swing.recovery or (_swing_t >= b + _swing.recovery * 0.55 and not _queued.is_empty()):
		_swing = {}


## Sweeps the blade from one part of its arc to the next. A thrust stays in the middle and reaches out.
func _sweep(from: float, to: float) -> void:
	var s: Vector2 = _swing.stroke
	var b := camera.global_basis
	var along := (b.x * s.x + b.y * s.y).normalized()
	var fwd := -b.z
	var eye := camera.global_position
	var half := deg_to_rad(_swing.arc * 0.5)
	var steps := maxi(2, ceili((to - from) * half * 2.0 / 0.09))
	var space := get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.14
	cap.height = _swing.reach
	for i in steps + 1:
		var t := lerpf(from, to, float(i) / steps)
		var a := lerpf(-half, half, t)
		if _swing.thrust:
			a *= 0.2
		var dir := (fwd * cos(a) + along * sin(a)).normalized()
		var side := dir.cross(along if absf(dir.dot(along)) < 0.95 else fwd).normalized()
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = cap
		q.transform = Transform3D(Basis(side, dir, side.cross(dir)), eye + dir * float(_swing.reach) * 0.5)
		q.collision_mask = Layers.mask(Layers.ENEMY_HURT) | Layers.mask(Layers.SLICEABLE)
		q.collide_with_areas = true
		q.exclude = [get_rid()]
		for hit in space.intersect_shape(q, 16):
			_touch(hit.collider, dir, along)
		if _swing_hits.is_empty() and not _swing_wall and absf(a) < 0.5:
			var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + dir * float(_swing.reach) * 0.8, Layers.mask(Layers.WORLD), [get_rid()]))
			if not wall.is_empty() and not Layers.cuttable(wall.collider):
				_swing_wall = true
				Slicer.burst(&"sparks", wall.position, wall.normal)
				Sfx.play("hit_stone", wall.position, -6.0)


func _touch(body: Node3D, dir: Vector3, along: Vector3) -> void:
	var who := Layers.owner_of(body)
	if who == null or _swing_hits.has(who) or not _sees(body, who):
		return
	_swing_hits[who] = true
	var s: Vector2 = _swing.stroke
	if who.has_method(&"take_hit"):
		var hit := HitInfo.new()
		hit.damage = _swing.damage
		hit.poise = _swing.poise
		hit.kind = _swing.kind
		hit.stroke = s
		hit.source = self
		hit.direction = (along * 0.8 - camera.global_basis.z).normalized()
		var mid: Vector3 = who.center() if who.has_method(&"center") else body.global_position
		hit.point = camera.global_position + dir * minf(camera.global_position.distance_to(mid), _swing.reach)
		hit.point = mid + (hit.point - mid).limit_length(0.45)
		var got: StringName = who.take_hit(hit)
		_landed(got, hit)
	elif who.has_method(&"on_slash"):
		var cut := make_cut(s)
		if who.on_slash(cut) == &"cut":
			TimeFx.hitstop(0.04)


func _landed(got: StringName, hit: HitInfo) -> void:
	Game.hit_landed.emit(got, hit.kind)
	if got == &"immune" or got == &"ignored":
		return
	var heavy: bool = _swing.get("kind", &"light") == &"heavy"
	if got == &"blocked":
		TimeFx.hitstop(0.06)
		TimeFx.shake(0.012, 0.12)
		view.recoil(0.6)
		return
	TimeFx.hitstop(0.11 if heavy else 0.05)
	TimeFx.shake(0.018 if heavy else 0.008, 0.12)
	fervour = minf(max_fervour, fervour + (16.0 if got == &"dead" else 4.0))


# ---------------------------------------------------------------- defence

func _parry() -> void:
	if _parry_rest > 0.0 or blade_mode or _drinking > 0.0:
		return
	_parry_left = PARRY_WINDOW
	_parry_rest = PARRY_REST
	_swing = {}
	view.parry()
	Sfx.play("swing_light", null, -12.0, 1.4)


func _dodge() -> void:
	if _dodge_rest > 0.0 or stamina <= 0.0 or _drinking > 0.0:
		return
	stamina -= 22.0
	_stam_rest = 0.55
	var v := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	_dodge_dir = Basis(Vector3.UP, yaw) * (Vector3(v.x, 0, v.y).normalized() if v.length() > 0.2 else Vector3.BACK)
	_dodge_left = DODGE_TIME
	_dodge_rest = 0.45
	_iframe = IFRAMES
	_swing = {}
	if blade_mode:
		_blade_end()
	var local := Basis(Vector3.UP, -yaw) * _dodge_dir
	_punch_v += Vector3(local.z * 0.25, 0, -local.x * 0.9)
	Sfx.play("dodge")


func take_hit(hit: HitInfo) -> StringName:
	if dead:
		return &"dead"
	if _iframe > 0.0 or locked:
		return &"immune"
	var to_source := -hit.direction
	if is_instance_valid(hit.source) and hit.source is Node3D:
		to_source = (hit.source as Node3D).global_position - global_position
	to_source.y = 0.0
	var front := to_source.normalized().dot(Basis(Vector3.UP, yaw) * Vector3.FORWARD) > 0.1
	if _parry_left > 0.0 and hit.parryable and front:
		_parry_left = 0.0
		_parry_rest = 0.0
		_iframe = 0.25
		fervour = minf(max_fervour, fervour + 25.0)
		TimeFx.hitstop(0.12)
		TimeFx.shake(0.02, 0.18)
		view.clash()
		Sfx.play("parry")
		Slicer.burst(&"sparks", camera.global_position - camera.global_basis.z * 0.9, camera.global_basis.z)
		parried.emit(hit.source)
		return &"parried"
	if god:
		return &"immune"
	health -= hit.damage
	_hurt = clampf(0.35 + hit.damage / 60.0, 0.0, 1.0)
	_drinking = 0.0
	var side := Basis(Vector3.UP, -yaw) * (-to_source.normalized())
	_punch_v += Vector3(0.7 + side.z * 0.3, side.x * 0.8, side.x * 1.2) * clampf(hit.damage / 22.0, 0.4, 1.8)
	velocity += hit.direction * Vector3(1, 0, 1) * clampf(hit.damage * 0.12, 0.0, 6.0)
	TimeFx.shake(0.03, 0.22)
	Sfx.play("hurt")
	hurt.emit(hit.damage, to_source.normalized())
	if health <= 0.0:
		_die()
		return &"dead"
	return &"hit"


func _die() -> void:
	dead = true
	health = 0.0
	if blade_mode:
		_blade_end()
	TimeFx.clear()
	Game.prompt.emit("")
	Sfx.play("death")
	view.drop()
	died.emit()
	Game.player_died.emit()
	get_tree().create_timer(3.2, true, false, true).timeout.connect(func() -> void:
		if is_inside_tree():
			Game.respawn())


func _drink() -> void:
	if flasks <= 0 or _drinking > 0.0 or health >= max_health or not _swing.is_empty() or blade_mode:
		return
	_drinking = 0.95
	view.drink()
	Sfx.play("flask")


# ---------------------------------------------------------------- moving

func _physics_process(delta: float) -> void:
	if seat:
		return
	_iframe = maxf(0.0, _iframe - delta)
	_parry_left = maxf(0.0, _parry_left - delta)
	_parry_rest = maxf(0.0, _parry_rest - delta)
	_dodge_rest = maxf(0.0, _dodge_rest - delta)
	_jump_wish = maxf(0.0, _jump_wish - delta)
	_stam_rest = maxf(0.0, _stam_rest - delta)
	if _stam_rest <= 0.0:
		stamina = minf(max_stamina, stamina + 42.0 * delta)
	if _drinking > 0.0:
		_drinking -= delta
		if _drinking <= 0.35 and _drinking + delta > 0.35:
			flasks -= 1
			health = minf(max_health, health + 45.0)
	if not dead and not blade_mode:
		_swing_tick(delta)
	rotation = Vector3(0, yaw, 0)
	_move(delta)


func _move(delta: float) -> void:
	var grounded := is_on_floor()
	_coyote = GRACE if grounded else maxf(0.0, _coyote - delta)
	var v := Vector2.ZERO
	if not locked and not dead:
		v = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var wish := Basis(Vector3.UP, yaw) * Vector3(v.x, 0, v.y)
	var speed := WALK
	running = can_run and grounded and _dodge_left <= 0.0 and v.y < -0.4 and _swing.is_empty() and _drinking <= 0.0 and not blade_mode and Input.is_action_pressed(&"dodge") and stamina > 1.0
	if running:
		speed = RUN
		if Game.level is LevelBase and Game.level._fights > 0:  # free on the road, not in a fight
			stamina = maxf(0.0, stamina - 16.0 * delta)
			_stam_rest = 0.5
	elif not grounded:
		speed = maxf(WALK, minf(RUN, Vector2(velocity.x, velocity.z).length()))
	if not _swing.is_empty():
		speed *= 0.72 if _swing.kind != &"heavy" else 0.5
	if _drinking > 0.0:
		speed *= 0.45
	var flat := Vector3(velocity.x, 0, velocity.z)
	if _dodge_left > 0.0:
		_dodge_left -= delta
		flat = _dodge_dir * DODGE_SPEED
		if _dodge_left <= 0.0:
			flat = _dodge_dir * WALK * 0.6
	else:
		var rate := 52.0 if grounded else 14.0
		flat = flat.move_toward(wish * speed, rate * delta)
	velocity.x = flat.x
	velocity.z = flat.z
	if grounded:
		velocity.y = -0.5
	else:
		velocity.y -= GRAVITY * delta
	if _jump_wish > 0.0 and _coyote > 0.0 and not locked:
		_jump_wish = 0.0
		_coyote = 0.0
		velocity.y = JUMP_V
		Sfx.play("jump", null, -8.0)
	_air_v = velocity.y
	var start := global_position
	if grounded and flat.length() > 0.5:
		_step_up(flat * delta)
	move_and_slide()
	if is_on_floor() and not grounded and _air_v < -2.0:
		_dip_v -= clampf(-_air_v * 0.16, 0.0, 2.2)
		view.landed(clampf(-_air_v / 10.0, 0.0, 1.0))
		Sfx.play("land", null, -6.0)
		if falls_hurt and _air_v < -14.0 and not god and not dead:  # five metres; seventeen kill
			health = maxf(0.0, health - (-_air_v - 14.0) * 9.0)
			hurt.emit((-_air_v - 14.0) * 9.0, Vector3.DOWN)
			if health <= 0.0:
				_die()
	var went := global_position - start
	went.y = 0
	if is_on_floor() and _dodge_left <= 0.0:
		_step_len += went.length()
		if _step_len > (2.75 if running else 2.05):
			_step_len = 0.0
			Sfx.play("step_" + step_kind, null, -11.0)
	view.walk(went.length() / maxf(delta, 0.0001) if is_on_floor() else 0.0, delta)


## Lifts the body onto low ledges instead of stopping dead at them.
func _step_up(motion: Vector3) -> void:
	var ahead := motion + motion.normalized() * 0.06
	if not test_move(global_transform, ahead):
		return
	var up := global_transform.translated(Vector3.UP * STEP_UP)
	var over := motion.normalized() * 0.37  # far enough that the round foot of the capsule rests on the ledge, not its corner
	if test_move(global_transform, Vector3.UP * STEP_UP) or test_move(up, over):
		return
	var hit := KinematicCollision3D.new()
	if test_move(up.translated(over), Vector3.DOWN * STEP_UP, hit) and hit.get_normal().y > 0.7:
		var rise := STEP_UP + hit.get_travel().y
		if rise > 0.02:
			global_position.y += rise
			_dip = clampf(_dip - rise, -0.4, 0.2)


# ---------------------------------------------------------------- the rest

func _find_use() -> void:
	var best: Node = null
	if not locked and not dead and not blade_mode:
		var ball := SphereShape3D.new()
		ball.radius = 1.0
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = ball
		q.transform = Transform3D(Basis.IDENTITY, camera.global_position - camera.global_basis.z * 1.1 - Vector3(0, 0.35, 0))
		q.collision_mask = Layers.mask(Layers.INTERACT)
		q.collide_with_areas = true
		var near := INF
		for hit in get_world_3d().direct_space_state.intersect_shape(q, 8):
			var who := Layers.owner_of(hit.collider)
			if who and who.has_method(&"interact") and who.interact_text() != "":
				var d: float = hit.collider.global_position.distance_to(global_position)
				if d < near:
					near = d
					best = who
	if best != _near:
		_near = best
		Game.prompt.emit("E   " + best.interact_text() if best else "")


func _cycle(by: int) -> void:
	if weapons.size() > 1:
		equip(weapons[posmod(weapons.find(weapon) + by, weapons.size())])


func equip(id: StringName) -> void:
	if id == weapon or not weapons.has(id) or not _swing.is_empty() or blade_mode:
		return
	weapon = id
	_combo = 0
	_queued = {}
	view.equip(id)
	weapon_changed.emit(str(WeaponData.of(id).title))


func center() -> Vector3:
	return global_position + Vector3(0, 1.2, 0)


## Hands and sword burn to ash from the fingers, 0 to 1.
func set_ash(amount: float) -> void:
	ash = clampf(amount, 0.0, 1.0)
	view.set_ash(ash)


func lock(on: bool) -> void:
	locked = on
	if on:
		if blade_mode:
			_blade_end()
		_swing = {}
		_queued = {}


func look_toward(point: Vector3, seconds: float = 0.0) -> void:
	_turn_to = point
	_turn_left = seconds
	if seconds <= 0.0:
		_turn_step(1.0)


func _turn_step(real: float) -> void:
	var d: Vector3 = _turn_to - (global_position + Vector3(0, EYE, 0))
	var ty := atan2(-d.x, -d.z)
	var tp := atan2(d.y, Vector2(d.x, d.z).length())
	var k := 1.0 if _turn_left <= real else real / _turn_left * 2.0
	yaw = lerp_angle(yaw, ty, minf(k, 1.0))
	pitch = lerpf(pitch, tp, minf(k, 1.0))
	_turn_left -= real
	if _turn_left <= 0.0:
		_turn_to = null


## Shows every effect once behind a black screen, so their shaders are ready.
func warm_up(on: bool) -> void:
	_flash = 0.02 if on else 0.0
	_smear = 0.4 if on else 0.0
	_blade_blend = 0.3 if on else 0.0
	if on:
		view._cut_t = 0.0
		view._s = Vector3.RIGHT


func teleport(xform: Transform3D) -> void:
	global_position = xform.origin
	yaw = xform.basis.get_euler().y
	pitch = 0.0
	velocity = Vector3.ZERO
	rotation = Vector3(0, yaw, 0)
	reset_physics_interpolation()
