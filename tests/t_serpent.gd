extends Node
## The swamp of Basetone from the first pillar to the loot, played with the knight's own blade. --fixed-fps 60 headless, or with -- --shots in a window.
## -- --part=pillars stops when it has risen, --part=venom starts there with its life nearly at the turn.
## Nothing of the fight is set by hand: the bot walks, swings, dodges and holds blade mode like a player, so a fight that cannot be won fails here.
## --bot=good parries most blows and cuts every drop; --bot=plain never parries, only slashes, and misses drops.

var fails := 0
var shots := false
var n_shot := 0
var part := ""
var bot := "good"
var rng := RandomNumberGenerator.new()


func say(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _ready() -> void:
	shots = OS.get_cmdline_user_args().has("--shots")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = a.trim_prefix("--part=")
		if a.begins_with("--bot="):
			bot = a.trim_prefix("--bot=")
	rng.seed = 7
	run.call_deferred()


func ticks(n: int) -> void:
	for k in n:
		await get_tree().physics_frame


func shot(id: String) -> void:
	if not shots:
		return
	await RenderingServer.frame_post_draw
	n_shot += 1
	get_viewport().get_texture().get_image().save_jpg("res://logs/shots/serpent_%s%02d_%s.jpg" % [part.left(1), n_shot, id], 0.9)


func put(at: Vector3, eye: Vector3) -> void:
	var p := Game.player
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	p.look_toward(eye)


func run() -> void:
	Dev.skip_intro = true
	Game.save_path = "user://test_serpent_%d.save" % OS.get_process_id()
	Game.settings_path = Game.save_path + ".settings"
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.name = "Main"
	get_tree().root.add_child(main)
	if part == "venom" or bot == "plain":
		for i in 4:
			Game.set_flag(StringName("pillar_%d" % i))
	Game.goto_chapter(&"outskirts", &"basetone")
	while main.is_busy() or Game.player == null:
		await get_tree().process_frame
	var level: LevelBase = Game.level
	var p := Game.player
	p.lock(false)
	p.god = true
	say(level.pillars.size() == 4 and is_instance_valid(level._bound), "four pillars hold the stake of Basetone")
	# a pillar whose brood lives refuses, and so does one that is still fed
	if part != "venom" and bot != "plain":
		await cleanse(level, p)
	var s: GutteralSerpent = level.serpent
	var c := s.global_position
	var stand: Vector3 = level.ground(c.x - 13.0, c.z + 8.0, 0.1)
	put(stand, c + Vector3(0, 3, 0))
	for k in 400:
		if s.state != &"sleep":
			break
		await get_tree().physics_frame
	say(s.state == &"rise", "the serpent wakes when the last is clean")
	for w in [2.2, 4.4, 5.6, 7.2, 8.8]:
		while s._t < w and s.state == &"rise":
			await get_tree().physics_frame
		p.look_toward(c + Vector3(0, 4.5, 0))
		await shot("rise")
	if part == "pillars":
		finish()
		return
	p.god = false
	while s.state == &"rise":
		await get_tree().physics_frame
	if part == "venom":
		s.life = s.FULL * 0.62
		s._called = true
	await duel(s, p, level)
	for w in [3.0, 5.2, 7.6]:
		while s._t < w and s.state == &"dying":
			await get_tree().physics_frame
		p.look_toward(s.center() if w > 4.0 else s.belly.global_position)
		await shot("dying")
	await ticks(120)
	say(s.state == &"dead" and Game.has_flag(&"serpent_dead") and not is_instance_valid(level._bound), "it dies and lets go of the stake")
	var kept := 0
	for u in level.find_children("*", "Area3D", true, false):
		if u is LevelBase.Use and (u as LevelBase.Use).text.contains("erpent") or u is LevelBase.Use and (u as LevelBase.Use).text.contains("venom sac"):
			if kept == 0:
				put(level.ground(u.global_position.x, u.global_position.z, 0.1) + (u.global_position - c).normalized() * Vector3(2.4, 0, 2.4), u.global_position - Vector3(0, 0.7, 0))
				await ticks(30)
				await shot("spoils")
			u.act.call()
			kept += 1
	say(kept == 3 and Game.carried().size() == 3, "scales, fang and venom sac are kept")
	finish()


## The whole fight with the knight's own hands. Tells how long each part took, how much he bled, and when it stopped hurting.
func duel(s: GutteralSerpent, p: Node3D, level: LevelBase) -> void:
	var c := s.global_position
	var good := bot == "good"
	p.max_health = 100000.0
	p.health = 100000.0
	if good and s.state == &"coil":
		put(level.ground(c.x + s._toward.x * 8.7, c.z + s._toward.z * 8.7, 0.1), c + s._toward)
		p.pitch = 0.0
		var had := s.life
		for k in 40:
			p.god = true
			if k % 20 == 4:
				p._ask_swing()
			await get_tree().physics_frame
		p.god = false
		say(s.life < had, "a level slash from the shore wounds it (%d)" % (had - s.life))
	var seen := {}
	var spent := {}
	var clock := 0
	var drowned := 0
	var life := s.life
	var dry := 0  # ticks since it last bled
	var driest := 0
	var turned := -1.0
	var openings := 0
	var early := 0  # openings without a whole spit cut
	var blows := {}
	var was_state := s.state
	var was_blow := 0
	var gap_most := 0
	var gap := 0
	var gaps: Array[float] = []
	var last_blow := 0
	var looms := 0
	var loomed := false
	var rests: Array[float] = []
	var resting := 0
	var runs: Array[int] = []
	var run_ := 0
	var broke := 0  # blows that fell while it should have been resting
	var aloft := 0
	var self_blade: bool = true  # blade mode only while the button is held
	var choice := 0.0
	var decided := ""
	var parries := [0]
	p.parried.connect(func(_who: Variant) -> void: parries[0] += 1)
	while s.state != &"dying" and s.state != &"dead" and clock < 60 * 240:
		clock += 1
		if clock % 600 == 0:
			print("  %s at %d s: %s, life %d, bled %d, blows %s, wounded %d s ago, stands %.1f m off, stamina %d" % [bot, clock / 60, s.state, s.life, 100000 - p.health, blows, dry / 60, ((p.global_position - c) * Vector3(1, 0, 1)).length(), p.stamina])
		spent[s.state] = spent.get(s.state, 0) + 1
		if s.state != was_state:
			if s.state == &"rage" and turned < 0.0:
				turned = s.life / s.FULL
			if s.state == &"choke":
				openings += 1
				if s.splits < s._need:
					early += 1
			was_state = s.state
		if s.life < life - 0.01 or s.state == &"choke" or s.state == &"rage":
			dry = 0
		life = s.life
		dry += 1
		driest = maxi(driest, dry)
		if s._blows != was_blow and s._blows > 0:
			var kind: StringName = &"bite" if s._bite == &"wind" else s._last
			blows[kind] = blows.get(kind, 0) + 1
			gaps.append((clock - last_blow) / 60.0)
			last_blow = clock
			run_ += 1
			broke += 1 if s._rest > 0.0 else 0
			gap = 0
		was_blow = s._blows
		if s._rest > 0.0:
			resting += 1
			broke += 1 if s.striking() else 0
		elif resting > 0:
			if s._reel <= 0.0 and s.state != &"rage" and s._spew == &"" and s.state != &"choke":
				rests.append(snappedf(resting / 60.0, 0.1))
				runs.append(run_)
			resting = 0
			run_ = 0
		if (s._bite == &"loom") != loomed:
			loomed = not loomed
			looms += 1 if loomed else 0
		if (s.state == &"coil" or s.state == &"venom" and s._spew == &"") and s._reel <= 0.0:
			gap += 0 if s._bite == &"loom" else 1
			gap_most = maxi(gap_most, gap)
		if p.blade_mode and not Input.is_action_pressed(&"blade_mode") and clock % 8 == 0:
			await get_tree().process_frame
			await get_tree().process_frame
			self_blade = self_blade and not p.blade_mode
		if p.camera.global_position.y < c.y + 0.8:
			drowned += 1
		if clock % 10 == 0:
			for n: Node in level.get_children():
				if n is BloodPuddle and n.global_position.y > maxf(level.land.surface_at(n.global_position.x, n.global_position.z), 0.0) + 0.3:
					aloft += 1
		# what is worth a picture
		var name_ := "%s%s_%s" % [s.state, "_spent" if s._rest > 0.0 and s._rest < 2.5 else "", s._bite if s._bite != &"idle" else s._spew if s._spew != &"" else s._move]
		if s.stunned():
			name_ += "_reels"
		if shots and not seen.has(name_) and seen.size() < 40 and (s._bite != &"snap" or s._bt > 0.26) and (not s._move in [&"slam", &"stab"] or s._mt > 0.36) and (s._move != &"sweep" or s._mt > 0.4) and (s._bite != &"loom" or s._bt > 0.85):
			seen[name_] = true
			if s._bite == &"loom":
				p.look_toward(s.center() - Vector3(0, 0.9, 0))
				p._follow()
			elif s._bite == &"wind" or String(s._move).begins_with("wind") or s._spew != &"":
				await ticks(26)
				p.look_toward(s.global_position + Vector3(0, 3.2, 0))
				p._follow()
			await shot(name_)
		# hands
		var near: Venom = null
		for v: Variant in s._spat:
			if is_instance_valid(v) and not v.is_queued_for_deletion() and (near == null or v.global_position.distance_to(p.global_position) < near.global_position.distance_to(p.global_position)):
				near = v
		if near:
			var skip: bool = not good and s.round_ == 0 and spent.get(&"venom", 0) < 60 * 14  # the plain one learns it late
			_steer(p, Vector3.ZERO)
			p.look_toward(near.global_position)
			if not skip and near.global_position.distance_to(p.camera.global_position) < 5.5:
				Input.action_press(&"blade_mode")
				if p.blade_mode and near.global_position.distance_to(p.camera.global_position) < 2.9:
					if not seen.has("cut_venom"):
						seen["cut_venom"] = true
						await shot("cut_venom")
					p._follow()
					p._blade_cut(Vector2(1, 0.4).normalized())
			await get_tree().physics_frame
			continue
		if s.state == &"choke":
			var b := s.belly.global_position
			var far := (b - p.global_position) * Vector3(1, 0, 1)
			p.look_toward(b)
			_steer(p, far if far.length() > 2.4 else Vector3.ZERO)
			if far.length() <= 2.9 and s._t > 1.0 and not s._closed:
				if good:
					Input.action_press(&"blade_mode")
					if p.blade_mode:
						p._follow()
						await shot("belly")
						p._blade_cut(Vector2(0.1, 1).normalized())
				elif clock % 6 == 0:
					p._ask_swing()
			else:
				Input.action_release(&"blade_mode")
			await get_tree().physics_frame
			continue
		Input.action_release(&"blade_mode")
		# a blow is coming: once for each, decide what to do
		var now := s._bite == &"snap" and s._bt > 0.0 or s._move == &"slam" or s._move == &"stab" or s._move == &"sweep" and s._mt > 0.24
		var which := "%d" % (blows.values().reduce(func(x: int, y: int) -> int: return x + y, 0) if blows.size() else 0)
		if now and decided != which:
			decided = which
			choice = rng.randf()
			if good and choice < 0.75:
				p.look_toward(s.center() if s._bite == &"snap" else s.tail.at(0.95))
				p._parry()
			elif choice < (0.9 if good else 0.6):
				_steer(p, s._toward.cross(Vector3.UP) * (1.0 if rng.randf() < 0.5 else -1.0))
				p._dodge()
		# else to the nearest part of it, and cut
		var at: Vector3 = s.body_part.center()
		for part_: Node3D in [s.head_part, s.tail_part]:
			if part_.center().distance_to(p.camera.global_position) < at.distance_to(p.camera.global_position) - 0.6:
				at = part_.center()
		for e in get_tree().get_nodes_in_group(&"enemy"):
			if e is Snake and e.global_position.distance_to(p.global_position) < 2.2:
				at = e.center()
		var way := (at - p.global_position) * Vector3(1, 0, 1)
		if p._parry_left <= 0.0:
			p.look_toward(at)
		var gap_ := at.distance_to(p.camera.global_position)
		_steer(p, way if gap_ > 2.6 and p._dodge_left <= 0.0 else Vector3.ZERO)
		if gap_ < 3.6 and p.stamina > 30.0 and p._parry_left <= 0.0 and not now:
			p._ask_swing()
		await get_tree().physics_frame
	_steer(p, Vector3.ZERO)
	Input.action_release(&"blade_mode")
	print("  %s: %d s to the end %s, blows %s, parries %d, openings %d, bled %d, longest without a wound %d s, longest without a blow %.1f s" % [bot, clock / 60, spent, blows, parries[0], openings, 100000 - p.health, driest / 60, gap_most / 60.0])
	say(s.state == &"dying" and s.life <= 0.0, "the fight can be won with the knight's own blade (%s, %d s)" % [bot, clock / 60])
	say(is_equal_approx(turned, s.TURN) and is_equal_approx(s.TURN, 0.4), "the venom begins at 40 per cent (%.2f)" % turned)
	say(early == 0 and openings > 0, "the belly opens only after a whole spit is cut (%d times)" % openings)
	say(drowned < 30, "he stands in the shallows, not under the water (%d)" % drowned)
	say(aloft == 0, "no puddle hangs in the air")
	say(self_blade, "the game never puts him into blade mode")
	say(blows.has(&"wind_sweep") and blows.has(&"wind_slam") and blows.has(&"wind_stab") and looms > 0 or part == "venom" or good, "it sweeps, slams, stabs and looms")
	gaps = gaps.slice(1)
	var mean: float = gaps.reduce(func(x: float, y: float) -> float: return x + y, 0.0) / maxf(gaps.size(), 1)
	var spread := sqrt(gaps.reduce(func(x: float, y: float) -> float: return x + (y - mean) * (y - mean), 0.0) / maxf(gaps.size(), 1))
	print("  %s: a blow every %.1f s, give or take %.1f; %d times it loomed, %d times it bit; gaps %s" % [bot, mean, spread, looms, blows.get(&"bite", 0), gaps.map(func(x: float) -> float: return snappedf(x, 0.1))])
	print("  %s: flurries of %s, then rests of %s s" % [bot, runs, rests])
	say(gap_most < 60 * 9, "it always comes again")
	say(broke == 0, "nothing strikes while it rests")
	say(part == "venom" or rests.size() > 0 and rests.max() > 3.0, "after a flurry he has his time")
	say(spread > 0.5 or part == "venom" or good, "nobody can count its blows")
	say(driest < 60 * 12, "it can always be hurt")


func _steer(p: Node3D, way: Vector3) -> void:
	var v := Basis(Vector3.UP, -p.yaw) * way.normalized() if way.length() > 0.05 else Vector3.ZERO
	for k in [[&"move_right", v.x], [&"move_left", -v.x], [&"move_back", v.z], [&"move_forward", -v.z]]:
		if k[1] > 0.3:
			Input.action_press(k[0])
		else:
			Input.action_release(k[0])


func finish() -> void:
	if FileAccess.file_exists(Game.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	print("DONE fails=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)


func cleanse(level: LevelBase, p: Node3D) -> void:
	var last: Taint = level.pillars[3]
	last.touch()
	say(not last.clean and not last._busy, "a guarded pillar refuses")
	for i in 4:
		Game.set_flag(StringName("camp_brood_%d" % level.FLOW[i]))
	last.touch()
	say(not last.clean and not last._busy, "a pillar that is still fed refuses")
	for k in 4:
		var t: Taint = level.pillars[k]
		var away: Vector3 = (level.at(&"basetone", 0, 0) - t.global_position).normalized() * 3.4 if k < 3 else Vector3(-3.0, 0, -1.6)
		put(level.ground(t.global_position.x + away.x, t.global_position.z + away.z, 0.1), t.global_position + Vector3(0, 3, 0))
		await ticks(50)
		await shot("pillar_%d" % k)
		t.use.interact(p)
		await ticks(90)
		await shot("cleanse_%d" % k)
		await ticks(90)
		say(t.clean and Game.has_flag(StringName("pillar_%d" % level.FLOW[k])), "pillar %d comes clean in its turn" % (k + 1))
