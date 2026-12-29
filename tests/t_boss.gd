extends Node3D
## Plays the Choir with a scripted knight: sever rule, falling, every head, the last lunges and the heart.
## -- --look saves pictures of each phase (windowed)

var fails := 0
var p: Player
var boss: HangingChoir
var look := false


func check(what: String, ok: bool, info: String = "") -> void:
	print(("PASS " if ok else "FAIL ") + what + ("  " + info if info != "" else ""))
	if not ok:
		fails += 1


func _ready() -> void:
	look = OS.get_cmdline_user_args().has("--look")
	if look:
		add_child(Atmosphere.make(&"choir"))
		add_child(Kit.floor_slab(Vector3.ZERO, Vector3(24, 0.4, 24), 0.0, &"stone"))
		for i in 8:
			var a := i * TAU / 8
			add_child(Kit.wall(Vector3(cos(a) * 11.5, 0, sin(a) * 11.5), 10, 15, 0.8, -a + PI / 2, i))
	else:
		var floor_body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = WorldBoundaryShape3D.new()
		floor_body.add_child(cs)
		add_child(floor_body)
	Game.level = self
	p = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	p.position = Vector3(0, 0.05, 7)
	p.god = true
	Game.player = p
	add_child(p)
	boss = HangingChoir.new()
	add_child(boss)
	var over := [false]
	boss.defeated.connect(func() -> void: over[0] = true)
	await ticks(10)
	boss.start()
	p.look_toward(Vector3(0, 5, 0))
	await ticks(80)
	await shot("start")
	# wrong angle, then right angle
	var s := await stuck()
	check("a tendril marks the floor, then sticks", s != null)
	p.look_toward(s.center())
	p._follow()
	var along: Vector3 = p.camera.global_basis.inverse() * (s.root - s.global_position).normalized()
	var flat := Vector2(along.x, along.y).normalized()
	check("a cut along the tendril is refused", s.on_blade_cut(p.make_cut(flat)) == &"blocked")
	await shot("tendril")
	check("a cut across it severs", s.on_blade_cut(p.make_cut(flat.orthogonal())) == &"cut")
	var rounds := 0
	while boss.state == &"verse" or boss.state == &"fallen":
		rounds += 1
		if rounds > 14:
			break
		if boss.state == &"verse":
			var t := await stuck()
			if t == null:
				break
			boss.sever(t)
			await ticks(5)
			if rounds == 2:
				await shot("verse")
		else:
			await ticks(70)
			if boss.heads_left == 7:
				await shot("fallen")
			var alive := boss.alive_heads()
			alive.shuffle()
			for h in alive.slice(0, 2):
				p.teleport(Transform3D(Basis.IDENTITY, (h.global_position * Vector3(1, 0, 1)).normalized() * 5.0))
				p.look_toward(h.global_position)
				p._follow()
				h.on_blade_cut(p.make_cut(Vector2(1, 0.3)))
				await ticks(20)
			if boss.heads_left == 5:
				await shot("heads")
			if boss.state == &"fallen":
				boss._t = 8.95
				await ticks(30)
				if boss.heads_left <= 5:
					boss._next.beam = 0.0
					await ticks(100)
					await shot("beam")
	check("all six small heads can be taken in any order", boss.alive_heads().is_empty() and boss.state == &"last", "%s heads %d" % [boss.state, boss.alive_heads().size()])
	p.god = false
	p.teleport(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 5)))
	var guard := 0
	while boss.state == &"last" and guard < 2400:
		guard += 1
		await ticks(1)
		p.health = 100
		p.look_toward(boss._main.global_position)
		if boss._lunge_state == &"dash" and p._parry_rest <= 0.0 and boss._main.global_position.distance_to(p.global_position + Vector3(0, 1.35, 0)) < 2.6:
			p._parry()
			if boss._parries == 1:
				await shot("lunge")
	check("three parries open the mouth", boss.state == &"open", "%s parries %d" % [boss.state, boss._parries])
	await ticks(60)
	p.look_toward(boss._heart.global_position)
	p._follow()
	await shot("open")
	var d := p.global_position.distance_to(boss._heart.global_position)
	check("the heart is within reach", d < 3.2, "%.2f m" % d)
	check("one cut through the heart ends it", boss.head_cut(boss._main, p.make_cut(Vector2(1, 0.2))) == &"core" and over[0])
	await ticks(40)
	await shot("end")
	print("DONE fails=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func stuck() -> HangingChoir.TendrilStrike:
	for i in 600:
		await ticks(1)
		for s in boss._stuck:
			if s.stuck and not s.cut_off and s.t > 1.3 and s.t < 3.5:
				return s
	return null


func shot(id: String) -> void:
	if not look:
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://logs/shots/boss_%s.png" % id)
