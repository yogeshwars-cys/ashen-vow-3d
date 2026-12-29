extends Node
## Plays a chapter with the player's own controls: walks the level's route, fights with the real blade, reads, cuts, and
## must arrive at the next chapter. Run with --fixed-fps 60. -- --play=arrival|outskirts|nave|choir|altar [--end=keep|cut] [--from=checkpoint] [--until=checkpoint] [--flags=a,b] [--shots]

var fails := 0
var _fighting := false
var start: StringName = &"outskirts"
var ending := "keep"
var from: StringName = &""
var until: StringName = &""
var shots := false
var done: StringName = &""
var ended: StringName = &""
var used := {}
var n_shot := 0
var deaths := 0
var respawned := false


var _step := 0
var _beat := 0


## A line every ten seconds of play, so a stall can be read from the log.
func _physics_process(_d: float) -> void:
	_beat += 1
	if _beat % 600 == 0 and is_instance_valid(Game.player):
		var who := []
		for e in get_tree().get_nodes_in_group(&"enemy"):
			if e is EnemyBase:
				who.append("%s %s hp%d %s awake=%s" % [e.kind, e.state, e.health, e.global_position.snappedf(0.1), e.visible])
		print("... %d s step %d real %d s knight %s foes %s" % [_beat / 60, _step, Time.get_ticks_msec() / 1000, Game.player.global_position.snappedf(0.1), who])


func say(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--play="):
			start = StringName(a.trim_prefix("--play="))
		elif a.begins_with("--end="):
			ending = a.trim_prefix("--end=")
		elif a.begins_with("--from="):
			from = StringName(a.trim_prefix("--from="))
		elif a.begins_with("--until="):
			until = StringName(a.trim_prefix("--until="))
		elif a.begins_with("--flags="):
			for f in a.trim_prefix("--flags=").split(","):
				Game.set_flag(StringName(f))
		elif a == "--shots":
			shots = true
	run.call_deferred()


func run() -> void:
	Dev.skip_intro = true
	Game.save_path = "user://test_%d.save" % OS.get_process_id()
	Game.settings_path = Game.save_path + ".settings"
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.name = "Main"
	get_tree().root.add_child(main)
	Game.chapter_started.connect(func(id: StringName, _t: String) -> void:
		if id != start:
			done = id)
	Game.ending_started.connect(func(id: StringName) -> void: ended = id)
	Game.player_died.connect(func() -> void:
		deaths += 1
		print("DIED at %s on step %d, health %s" % [Game.player.global_position, _step, Game.player.health]))
	var t0 := Time.get_ticks_msec()
	Game.goto_chapter(start, from)
	while main.is_busy() or Game.player == null:
		await get_tree().process_frame
	print("built %s in %d ms" % [start, Time.get_ticks_msec() - t0])
	var level: LevelBase = Game.level
	check_spawns(level)
	while is_instance_valid(Game.player) and Game.player.locked and done == &"":
		await get_tree().physics_frame
	var i := 0
	if from != &"":  # start at the part of the road nearest the desk
		var close := INF
		for k in level.route.size():
			if level.route[k] is Vector3 and level.route[k].distance_to(Game.player.global_position) < close:
				close = level.route[k].distance_to(Game.player.global_position)
				i = k
	var clock := Time.get_ticks_msec()
	var frames := Engine.get_physics_frames()
	while is_instance_valid(level) and done == &"" and i < level.route.size() and not there():
		var step: Variant = level.route[i]
		i += 1
		_step = i
		var ok := true
		if step is Vector3:
			ok = await walk(step)
			if not ok and level.get("land"):
				ok = await reach_it(step, 1.6)
		elif step is StringName:
			ok = await wait_flag(step)
		elif step is Taint:
			ok = await cleanse(step)
		elif step is HangingChoir:
			ok = await kill_boss(step)
		elif is_instance_valid(step):
			ok = await act_on(step)
		if not ok:
			say(false, "%s step %d of %d: %s, knight at %s" % [start, i, level.route.size(), str(step), str(Game.player.global_position) if is_instance_valid(Game.player) else "gone"])
			break
		if deaths > 0:
			say(false, "%s: died on step %d" % [start, i])
			break
	if until != &"":
		say(there(), "%s: from '%s' to %s" % [start, from, until])
	elif start == &"altar" and fails == 0:
		await choose()
		say(ended != &"", "altar reaches an ending: %s" % ended)
	else:
		for k in 300:
			if done != &"":
				break
			await get_tree().physics_frame
		say(done != &"", "%s leads on to %s" % [start, done])
	print("took %.0f s of play, %.0f s real, notes %s, flags %s" % [(Engine.get_physics_frames() - frames) / 60.0, (Time.get_ticks_msec() - clock) / 1000.0, Game.notes, Game.flags.keys()])
	if FileAccess.file_exists(Game.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	print("DONE fails=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)


## `--until=` names a desk, or with an @ something that has to be done.
func there() -> bool:
	if String(until).begins_with("@"):
		return Game.has_flag(StringName(String(until).substr(1)))
	return until != &"" and Game.checkpoint == until


func check_spawns(level: LevelBase) -> void:
	for id in level._spawns:
		var at: Vector3 = level._spawns[id].origin
		var space := level.get_world_3d().direct_space_state
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 1, 0), at - Vector3(0, 0.6, 0), Layers.mask(Layers.WORLD)))
		var q := PhysicsShapeQueryParameters3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.34
		cap.height = 1.7
		q.shape = cap
		q.transform.origin = at + Vector3(0, 0.98, 0)
		q.collision_mask = Layers.mask(Layers.WORLD)
		var stuck := space.intersect_shape(q, 4)
		say(not down.is_empty() and stuck.is_empty(), "%s spawn '%s' stands on free ground" % [start, id])


func foe(reach: float) -> EnemyBase:
	var best: EnemyBase = null
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e is EnemyBase and e.alive() and e.visible and e.state != &"idle":
			var d: float = e.global_position.distance_to(Game.player.global_position)
			if d < reach:
				reach = d
				best = e
	return best


func look(at: Vector3) -> void:
	Game.player.look_toward(at)
	Game.player._follow()


func hold(action: StringName, on: bool) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)
		if action == &"move_forward":  # never still running at the next step
			Input.action_release(&"dodge")


func walk(to: Vector3) -> bool:
	var p := Game.player
	var best := INF
	var stale := 0
	for k in 3600:
		if not is_instance_valid(p) or done != &"" or ended != &"":
			hold(&"move_forward", false)
			return true
		if foe(20.0):
			hold(&"move_forward", false)
			hold(&"dodge", false)
			await fight()
			best = INF
			stale = 0
			continue
		var gap := (to - p.global_position) * Vector3(1, 0, 1)
		if gap.length() < 0.7:
			hold(&"move_forward", false)
			await grab()
			await shot("walk")
			return true
		if gap.length() < best - 0.05:
			best = gap.length()
			stale = 0
		else:
			stale += 1
			if stale > 240:
				hold(&"move_forward", false)
				return false
		look(p.global_position + gap.normalized() * 5.0 + Vector3(0, 1.5, 0))
		hold(&"move_forward", true)
		hold(&"dodge", gap.length() > 6.0 and p.stamina > 30.0)
		await get_tree().physics_frame
	return false


## Fights the way a player would: close in, slow down, cut along the seam or through the heart.
func fight() -> void:
	var p := Game.player
	var last := p.global_position
	var stood := 0
	for k in 1800:
		var e := foe(26.0)
		if e == null or not is_instance_valid(p) or p.dead:
			hold(&"move_forward", false)
			return
		p.fervour = 100.0
		p.health = maxf(p.health, 60.0)
		look(e.center())
		var d := p.global_position.distance_to(e.global_position)
		hold(&"move_forward", d > 1.9)
		stood = stood + 1 if d > 2.4 and p.global_position.distance_to(last) < 0.6 else 0
		if stood == 0:
			last = p.global_position
		if stood > 60 and Game.level.get("land"):  # something stands between
			stood = 0
			_fighting = true
			for q: Vector3 in way_round(e.global_position).slice(0, 5):
				if not is_instance_valid(e) or not await near(q, 1.0, 90):
					break
			_fighting = false
			continue
		if d < 2.5 and k % 14 == 0:
			var angle := 20.0
			if e.armoured and e.state != &"broken":
				angle = e.guard_angle
			await shot("fight")
			p._blade_cut(Vector2.from_angle(deg_to_rad(angle)))
		await get_tree().physics_frame


func act_on(what: Node3D) -> bool:
	var p := Game.player
	if what is LevelBase.Use:
		if not await near(what.global_position, 1.35):
			return done != &""
		var was := Game.notes.size() + Game.flags.size()
		look(what.global_position)
		what.interact(p)
		await ticks(40)
		var ui: UiRoot = get_tree().root.find_children("*", "UiRoot", true, false)[0]
		if ui.screen == &"note":
			await shot("note")
			ui._close_note()
		used[what] = true
		return Game.notes.size() + Game.flags.size() > was
	var s: Sliceable = what
	if s._opened:
		return true
	if not await near(s.global_position, 1.9):
		return done != &""
	await ticks(6)
	if s._opened:  # already cut down in a fight beside it
		return true
	look(s.center())
	await shot("cut")
	if s.required_angle_deg < 0.0 and s.soft:
		p._start_swing(Vector2(1, -0.3).normalized())
		for k in 90:
			look(s.center())
			await get_tree().physics_frame
			if s._opened:
				break
	else:
		p.fervour = 100.0
		p._cut_wait = 0.0
		p._blade_cut(Vector2.from_angle(deg_to_rad(s.required_angle_deg + 90.0)))
		say(not s._opened, "a cut across the mark (%d deg) is refused" % s.required_angle_deg)
		await ticks(20)
		p._blade_cut(Vector2.from_angle(deg_to_rad(s.required_angle_deg)))
	await ticks(12)
	await shot("after")
	return s._opened


## The way round everything solid, over a net of points a metre apart.
func way_round(to: Vector3, wide := 0.42) -> Array:
	var a := Game.player.global_position
	var land: Atarax = Game.level.get("land")
	var o := Vector2i(floori(minf(a.x, to.x)) - 45, floori(minf(a.z, to.z)) - 45)
	var e := Vector2i(ceili(maxf(a.x, to.x)) + 45, ceili(maxf(a.z, to.z)) + 45)
	var net := AStarGrid2D.new()
	net.region = Rect2i(o, e - o)
	net.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	net.update()
	var cap := CapsuleShape3D.new()
	cap.radius = wide
	cap.height = 1.4
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = Layers.mask(Layers.WORLD)
	var space := Game.player.get_world_3d().direct_space_state
	for x in range(o.x, e.x):
		for z in range(o.y, e.y):
			var y := land.height_at(x, z)
			q.transform.origin = Vector3(x, y + 1.0, z)
			var steep := absf(land.height_at(x + 0.5, z) - land.height_at(x - 0.5, z)) + absf(land.height_at(x, z + 0.5) - land.height_at(x, z - 0.5))
			if steep > 0.9 or not space.intersect_shape(q, 1).is_empty():
				net.set_point_solid(Vector2i(x, z))
	var from := Vector2i(roundi(a.x), roundi(a.z))
	net.set_point_solid(from, false)
	var out: Array = []
	print("way round: %d solid under the goal %s" % [int(net.is_point_solid(Vector2i(roundi(to.x), roundi(to.z)))), to])
	var path := net.get_id_path(from, Vector2i(roundi(to.x), roundi(to.z)), true)
	for i in range(3, path.size(), 3):
		out.append(Vector3(path[i].x, a.y, path[i].y))
	if path.size() > 0:
		out.append(Vector3(path[-1].x, a.y, path[-1].y))
	return out


## `near`, but round whatever stands between.
func round_him() -> Array:
	var q := PhysicsShapeQueryParameters3D.new()
	var b := CylinderShape3D.new()
	b.radius = 0.9
	b.height = 1.2
	q.shape = b
	q.transform.origin = Game.player.global_position + Vector3(0, 1.0, 0)
	q.exclude = [Game.player.get_rid()]
	return Game.player.get_world_3d().direct_space_state.intersect_shape(q, 8).map(func(h: Dictionary) -> String: return "%s in %s" % [h.collider, h.collider.get_parent()])


func reach_it(at: Vector3, reach: float) -> bool:
	for k in 5:
		if (at - Game.player.global_position).slide(Vector3.UP).length() < reach:
			return true
		if k > 0:  # held up: a step back and to the side, then a wider way
			var p := Game.player
			var back := (p.global_position - at).slide(Vector3.UP).normalized().rotated(Vector3.UP, 0.9 if k % 2 else -0.9)
			await near(p.global_position + back * 2.0, 0.6, 60)
		for q: Vector3 in way_round(at, 0.62 if k % 2 else 0.42):
			if (at - Game.player.global_position).slide(Vector3.UP).length() < reach:
				hold(&"move_forward", false)
				return true
			if not await near(q, 1.0, 150):
				print("held up at %s on the way to %s by %s" % [Game.player.global_position.snappedf(0.1), q.snappedf(0.1), round_him()])
				break
	print("gave up %.1f m short, path %s" % [(at - Game.player.global_position).slide(Vector3.UP).length(), way_round(at)])
	return (at - Game.player.global_position).slide(Vector3.UP).length() < reach + 0.5


func near(at: Vector3, reach: float, most := 900) -> bool:
	var p := Game.player
	for k in most:
		if done != &"" or not is_instance_valid(p):  # the chapter ended on the way there
			hold(&"move_forward", false)
			print("left before reaching %s" % at)
			return false
		var gap := (at - p.global_position) * Vector3(1, 0, 1)
		if gap.length() < reach:
			hold(&"move_forward", false)
			await ticks(8)
			return true
		if not _fighting and foe(20.0):
			await fight()
		look(p.global_position + gap.normalized() * 5.0 + Vector3(0, 1.5, 0))
		hold(&"move_forward", true)
		await get_tree().physics_frame
	hold(&"move_forward", false)
	return false


## Picks up whatever is in reach on the way.
func grab() -> void:
	for u in Game.level.find_children("*", "Area3D", true, false):
		if u is LevelBase.Use and not used.has(u) and u.global_position.distance_to(Game.player.global_position) < 2.2 and not Game.level.route.has(u):
			await act_on(u)


## Clears the brood round a pillar, then lays hands on it.
func cleanse(t: Taint) -> bool:
	for k in 20:
		if t.clean:
			return true
		if not await reach_it(t.global_position, 2.9):
			return done != &""
		if t.guarded.call():
			for e in get_tree().get_nodes_in_group(&"enemy"):
				if e is EnemyBase and e.alive() and e.global_position.distance_to(t.global_position) < 26.0:
					e.alert_now()
			await ticks(10)
			await fight()
			continue
		look(t.global_position + Vector3(0, 2, 0))
		await ticks(5)
		await shot("pillar")
		t.use.interact(Game.player)
		await ticks(200)
	return t.clean


## The whole fight is played in t_serpent; here it is only brought to its end.
func kill_serpent(s: GutteralSerpent) -> bool:
	var p := Game.player
	p.god = true
	for k in 1500:
		if s.state == &"coil":
			break
		await get_tree().physics_frame
	await shot("serpent")
	s._hurt(99999.0)  # the fight itself is played in t_serpent; here only the way on matters
	for round_ in 2:
		for k in 900:
			if s.state == &"venom":
				break
			await get_tree().physics_frame
		s._begin_choke()
		await ticks(120)
		s.cut(s.belly, _through(s.belly.global_position))
		await ticks(20)
	for k in 1200:
		if Game.has_flag(&"serpent_dead"):
			break
		await get_tree().physics_frame
	p.god = false
	return Game.has_flag(&"serpent_dead")


func _through(at: Vector3) -> BladeCut:
	var c: BladeCut = Game.player.make_cut(Vector2(0, 1))
	c.plane = Plane(c.plane.normal, at)
	return c


func wait_flag(id: StringName) -> bool:
	if id == &"serpent_dead":
		return await kill_serpent(Game.level.serpent)
	for k in 60 * 100:
		if Game.has_flag(id):
			return true
		if foe(40.0):
			await fight()
		await get_tree().physics_frame
	return false


func kill_boss(boss: HangingChoir) -> bool:
	await ticks(200)
	if boss.state != &"verse":
		return false
	await shot("boss")
	var p := Game.player
	p.god = true
	for h in boss.alive_heads():
		p.fervour = 100.0
		look(h.global_position)
		boss._take_head(h, p.make_cut(Vector2(1, 0.3)))
		await ticks(30)
	await ticks(60)
	print("boss ", boss.state, " heads ", boss.heads_left)
	boss._open()
	await ticks(60)
	look(boss._heart.global_position)
	await shot("heart")
	boss.head_cut(boss._main, Game.player.make_cut(Vector2(1, 0.2)))
	return boss.state == &"dead"


func choose() -> void:
	var column: LightColumn = Game.level._column
	await shot("light")
	if ending == "keep":
		await walk(Vector3.ZERO)
	else:
		await walk(Vector3(0, 0, 2.6))
		for a in [10.0, -35.0, 70.0]:
			look(column.center())
			Game.player._cut_wait = 0.0
			Game.player._blade_cut(Vector2.from_angle(deg_to_rad(a)))
			await ticks(100)
			await shot("ash")
		say(column.count == 3, "three cuts put out the light")
	for k in 900:
		if ended != &"":
			return
		await get_tree().physics_frame


func ticks(n: int) -> void:
	for k in n:
		await get_tree().physics_frame


func shot(id: String) -> void:
	if not shots:
		return
	await RenderingServer.frame_post_draw
	n_shot += 1
	get_viewport().get_texture().get_image().save_jpg("res://logs/shots/play_%s_%02d_%s.jpg" % [start, n_shot, id], 0.85)
