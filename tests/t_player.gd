extends Node3D
## Plays the knight through real input events and checks movement, slashes, parry and blade mode.

var p: Player
var fails := 0
var dummy: Dummy


class Dummy extends StaticBody3D:
	var hits: Array[HitInfo] = []
	var cuts: Array[BladeCut] = []
	var answer: StringName = &"hit"
	var cut_answer: StringName = &"cut"

	func _init() -> void:
		collision_layer = Layers.mask(Layers.ENEMY_HURT)
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.height = 1.8
		cap.radius = 0.35
		cs.shape = cap
		cs.position.y = 0.9
		add_child(cs)

	func center() -> Vector3:
		return global_position + Vector3(0, 1.2, 0)

	func take_hit(h: HitInfo) -> StringName:
		hits.append(h)
		return answer

	func on_blade_cut(c: BladeCut) -> StringName:
		cuts.append(c)
		return cut_answer


func check(what: String, ok: bool, info: String = "") -> void:
	print(("PASS " if ok else "FAIL ") + what + ("  " + info if info != "" else ""))
	if not ok:
		fails += 1


func _ready() -> void:
	var floor_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(cs)
	add_child(floor_body)
	var ledge := StaticBody3D.new()
	var ls := CollisionShape3D.new()
	var lb := BoxShape3D.new()
	lb.size = Vector3(4, 0.3, 4)
	ls.shape = lb
	ledge.add_child(ls)
	ledge.position = Vector3(20, 0.15, -4)
	add_child(ledge)
	Game.level = self
	p = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	Game.player = p
	add_child(p)
	dummy = Dummy.new()
	add_child(dummy)
	dummy.position = Vector3(0, 0, -200)
	await ticks(20)
	await moving()
	await slashes()
	await parrying()
	await blade()
	Engine.time_scale = 1.0
	print("DONE fails=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func act(a: StringName, on: bool) -> void:
	Dev._set_action(a, on)


func tap(a: StringName) -> void:
	act(a, true)
	act(a, false)


func real(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func at(pos: Vector3) -> void:
	p.teleport(Transform3D(Basis.IDENTITY, pos))
	p.stamina = 100
	p.fervour = 100
	p.health = 100
	await ticks(8)


func moving() -> void:
	await at(Vector3.ZERO)
	act(&"move_forward", true)
	await ticks(15)
	var z := p.global_position.z
	await ticks(60)
	act(&"move_forward", false)
	check("walks 4.6 m/s", absf(z - p.global_position.z - 4.6) < 0.15, "%.2f" % (z - p.global_position.z))
	await at(Vector3(5, 0, 0))
	tap(&"jump")
	var top := 0.0
	for i in 50:
		await ticks(1)
		top = maxf(top, p.global_position.y)
	check("jumps 1.1 m", absf(top - 1.1) < 0.12, "%.2f" % top)
	await at(Vector3(5, 0, 0))
	act(&"move_right", true)
	await ticks(1)
	p.velocity = Vector3.ZERO
	var x := p.global_position.x
	tap(&"dodge")
	await ticks(1)
	check("dodge gives a moment of safety", p.take_hit(HitInfo.new()) == &"immune")
	await ticks(13)
	act(&"move_right", false)
	check("dodges about 4 m", absf(p.global_position.x - x - 4.0) < 0.5, "%.2f" % (p.global_position.x - x))
	await at(Vector3(20, 0, 0))
	act(&"move_forward", true)
	await ticks(50)
	act(&"move_forward", false)
	check("steps onto a 0.3 m ledge", p.global_position.y > 0.25 and p.global_position.z < -2.3, str(p.global_position))


func slashes() -> void:
	dummy.position = Vector3(0, 0, -1.9)
	var worst := 0.0
	var missed := 0
	var twice := 0
	for i in 8:
		await at(Vector3.ZERO)
		p.look_toward(dummy.center())
		await ticks(30)
		dummy.hits.clear()
		var want := Vector2.RIGHT.rotated(i * TAU / 8.0)
		for k in 5:
			Dev._emit_look(want.x * 9.0, -want.y * 9.0)
			await get_tree().process_frame
		tap(&"attack")
		await ticks(2)
		worst = maxf(worst, absf(rad_to_deg(want.angle_to(p.last_stroke()))))
		await ticks(40)
		if dummy.hits.is_empty():
			missed += 1
		elif dummy.hits.size() > 1:
			twice += 1
	check("slashes follow the mouse in 8 directions", worst < 20.0, "worst %.1f deg" % worst)
	check("every slash lands, once", missed == 0 and twice == 0, "missed %d doubled %d" % [missed, twice])
	check("time runs normally after hitstop", is_equal_approx(Engine.time_scale, 1.0), str(Engine.time_scale))


func parrying() -> void:
	await at(Vector3.ZERO)
	p.look_toward(dummy.center())
	await ticks(30)
	var hit := HitInfo.new()
	hit.damage = 10
	hit.source = dummy
	hit.direction = Vector3.BACK
	p.fervour = 10
	tap(&"parry")
	await ticks(3)
	check("a parry in time turns the blow", p.take_hit(hit) == &"parried" and p.health == 100 and p.fervour >= 34.0, "fervour %.0f" % p.fervour)
	await real(0.3)
	await ticks(40)
	check("no parry, the blow lands", p.take_hit(hit) == &"hit" and p.health == 90)
	await ticks(40)
	tap(&"parry")
	await ticks(18)
	check("a late parry fails", p.take_hit(hit) == &"hit")


func blade() -> void:
	await at(Vector3.ZERO)
	p.look_toward(dummy.center())
	await real(0.3)
	act(&"blade_mode", true)
	await real(0.2)
	check("blade mode slows the world", p.blade_mode and is_equal_approx(Engine.time_scale, 0.12), str(Engine.time_scale))
	var worst := 0.0
	var worst_hit := 0.0
	var count := 0
	for i in 8:
		p.fervour = 100
		p.look_toward(dummy.center())
		await real(0.2)
		dummy.cuts.clear()
		var want := Vector2.RIGHT.rotated(i * TAU / 8.0 + 0.2)
		var before := p.fervour
		for k in 5:
			Dev._emit_look(want.x * 48.0, -want.y * 48.0)
			await get_tree().process_frame
		await real(0.05)
		if dummy.cuts.size() >= 1:
			count += 1
			worst = maxf(worst, absf(rad_to_deg(want.angle_to(dummy.cuts[0].stroke))))
			worst_hit = maxf(worst_hit, absf(dummy.cuts[0].plane.distance_to(p.camera.global_position)))
		if i == 0:
			check("a cut costs 5 fervour plus the drain", before - p.fervour > 4.9 and before - p.fervour < 12.0, "%.1f" % (before - p.fervour))
	check("a flick cuts along the flick", count == 8 and worst < 12.0, "%d of 8, worst %.1f deg" % [count, worst])
	check("the cut passes through the crosshair", worst_hit < 0.01, "%.4f m" % worst_hit)
	p.look_toward(dummy.center())
	p.fervour = 100
	await real(0.3)
	dummy.cuts.clear()
	for k in 14:
		Dev._emit_look(3.0, 3.0)
		await real(0.016)
	var shown := p.blade_stroke
	check("a slow drag only turns the line", dummy.cuts.is_empty() and absf(rad_to_deg(shown.angle_to(Vector2(1, -1)))) < 8.0, str(shown))
	tap(&"attack")
	await real(0.05)
	check("a click cuts along the shown line", dummy.cuts.size() == 1 and dummy.cuts[0].stroke.dot(shown) > 0.999)
	await real(0.2)
	dummy.cut_answer = &"core"
	p.health = 30
	p.fervour = 40
	tap(&"attack")
	await real(0.05)
	check("cutting a heart gives absolution", p.health == 70 and p.fervour > 90, "hp %.0f fervour %.0f" % [p.health, p.fervour])
	act(&"blade_mode", false)
	await real(0.6)
	check("letting go restores time even across hitstop", is_equal_approx(Engine.time_scale, 1.0) and not p.blade_mode)
	act(&"blade_mode", true)
	await real(0.2)
	p.fervour = 1.0
	await real(0.3)
	check("an empty thread ends blade mode", not p.blade_mode and is_equal_approx(Engine.time_scale, 1.0))
	act(&"blade_mode", false)
	p.fervour = 100
	act(&"blade_mode", true)
	await real(0.2)
	var kill := HitInfo.new()
	kill.damage = 500
	p._iframe = 0.0
	p.take_hit(kill)
	await real(0.1)
	check("dying in blade mode restores time", p.dead and is_equal_approx(Engine.time_scale, 1.0))
	act(&"blade_mode", false)
