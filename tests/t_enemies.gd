extends Node3D
## Every kind notices, closes in, hurts, breaks, opens and dies. -- --only=<group> runs one group.

var fails := 0
var p: Player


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
	Game.level = self
	p = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	Game.player = p
	add_child(p)
	for kind: StringName in [&"acolyte", &"penitent", &"cantor", &"wretch", &"snake", &"naga"]:
		await hunts(kind)
	await parry_and_heart()
	await armour()
	await hit_death()
	await crowd()
	await bolts()
	print("DONE fails=%d" % fails)
	Engine.time_scale = 1.0
	get_tree().quit(1 if fails > 0 else 0)


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func fresh() -> void:
	for e in get_tree().get_nodes_in_group(&"enemy"):
		e.queue_free()
	for b in find_children("*", "", true, false):  # nothing still in the air from the last one
		if b is BloodBolt:
			b.queue_free()
	await get_tree().physics_frame
	TimeFx.clear()
	p.teleport(Transform3D.IDENTITY)
	p.health = 100
	p.fervour = 100
	p._iframe = 0
	await ticks(3)


func cut_at(e: EnemyBase, at: Vector3, deg: float) -> BladeCut:
	p.look_toward(at)
	p._follow()
	return p.make_cut(Vector2.RIGHT.rotated(deg_to_rad(deg)))


func hunts(kind: StringName) -> void:
	await fresh()
	var e := EnemyBase.spawn(kind, self, Vector3(0, 0, -9), PI)
	var saw := false
	var wound := 0
	for i in 900:
		await ticks(1)
		saw = saw or e.state != &"idle"
		if e.state == &"windup":
			wound += 1
		if p.health < 100:
			break
	check("%s notices, winds up and hurts" % kind, saw and p.health < 100 and wound >= 26, "hp %.0f, wind-up frames %d" % [p.health, wound])


func parry_and_heart() -> void:
	await fresh()
	var e := EnemyBase.spawn(&"acolyte", self, Vector3(0, 0, -2), PI)
	e.alert_now()
	var turned := false
	for i in 900:
		await ticks(1)
		p.look_toward(e.center())
		if e.state == &"strike" and p._parry_rest <= 0.0:
			p._parry()
		if e.state == &"broken":
			turned = true
			break
	check("a parry breaks an acolyte open", turned, e.state)
	await ticks(20)
	check("the heart shows", e.heart.visible)
	var got := e.on_blade_cut(cut_at(e, e.heart_position(), 30))
	check("a cut through the heart is the core", got == &"core", got)
	check("death by cut leaves pieces", Slicer.piece_count() >= 2 and e.state == &"dead", str(Slicer.piece_count()))
	await get_tree().create_timer(0.9).timeout
	check("the enemy itself is gone", not is_instance_valid(e))


func armour() -> void:
	await fresh()
	var e := EnemyBase.spawn(&"penitent", self, Vector3(0, 0, -2), PI) as Penitent
	await ticks(5)
	var off := 0.0
	for a: float in Penitent.ANGLES:
		e.set_seam(a)
		await ticks(3)
		var eye := Transform3D(Basis.looking_at((e.center() - p.global_position) * Vector3(1, 0, 1)), Vector3.ZERO)
		var seen: Vector3 = eye.basis.inverse() * e.guard_line.global_basis.x
		var drawn := rad_to_deg(atan2(seen.y, seen.x))
		off = maxf(off, absf(rad_to_deg(angle_difference(deg_to_rad(drawn * 2.0), deg_to_rad(a * 2.0)))) * 0.5)
	check("the seam you see is the angle that opens him", off < 14.0, "worst %.1f deg off" % off)
	e.set_seam(35.0)
	var hit := HitInfo.new()
	hit.damage = 20
	hit.poise = 20
	hit.source = p
	hit.direction = Vector3.FORWARD
	check("plate turns an ordinary blow", e.take_hit(hit) == &"blocked" and e.health == e.max_health)
	check("the wrong angle only sparks", e.on_blade_cut(cut_at(e, e.center(), 125)) == &"blocked" and e.armoured)
	check("the seam opens the plate", e.on_blade_cut(cut_at(e, e.center(), 50)) == &"cut" and not e.armoured and e.alive())
	check("the second cut kills", e.on_blade_cut(cut_at(e, e.center() + Vector3(0, -0.6, 0), 0)) == &"cut" and not e.alive())
	await fresh()
	e = EnemyBase.spawn(&"penitent", self, Vector3(0, 0, -2), PI)
	await ticks(5)
	hit.kind = &"heavy"
	hit.poise = 70
	e.take_hit(hit)
	e.take_hit(hit)
	check("heavy blows break his stance", e.state == &"broken", e.state)


func hit_death() -> void:
	await fresh()
	var e := EnemyBase.spawn(&"acolyte", self, Vector3(0, 0, -2), PI)
	await ticks(5)
	var hows: Array = []
	e.died.connect(func(how: StringName) -> void: hows.append(how))
	var hit := HitInfo.new()
	hit.damage = 100
	hit.direction = Vector3.FORWARD
	check("steel kills", e.take_hit(hit) == &"dead" and hows == [&"hit"], str(hows))
	await get_tree().create_timer(3.0).timeout
	check("the body burns away", not is_instance_valid(e))


func crowd() -> void:
	await fresh()
	p.god = true
	for i in 6:
		var e := EnemyBase.spawn(&"acolyte", self, Vector3(cos(i * 1.05) * 6, 0, sin(i * 1.05) * 6), 0)
		e.alert_now()
	var most := 0
	var attacks := 0
	for i in 600:
		await ticks(1)
		var n := 0
		for e in get_tree().get_nodes_in_group(&"enemy"):
			if e.state == &"windup" or e.state == &"strike":
				n += 1
		most = maxi(most, n)
		attacks += n
	p.god = false
	check("never more than two attack at once", most <= 2 and attacks > 60, "most %d" % most)


func bolts() -> void:
	await fresh()
	var e := EnemyBase.spawn(&"cantor", self, Vector3(0, 0, -9), PI)
	await ticks(3)
	e.state = &"stagger"
	e.set_physics_process(false)
	var b := BloodBolt.fire(e, Vector3(0, 1.4, -6), p.global_position + Vector3(0, 1.4, 0))
	for i in 60:
		await ticks(1)
		if not is_instance_valid(b):
			break
		if b.global_position.z > -1.4 and not b.returned:
			p.look_toward(b.global_position)
			p._parry()
	for i in 60:
		await ticks(1)
	check("a parried bolt flies home", p.health == 100 and e.health < e.max_health, "hp %.0f cantor %.0f" % [p.health, e.health])
	b = BloodBolt.fire(e, Vector3(0, 1.4, -4), p.global_position)
	check("a bolt can be cut in the air", b.on_blade_cut(BladeCut.new()) == &"cut")
	await ticks(2)
	check("and is gone", not is_instance_valid(b))
