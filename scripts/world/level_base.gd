## Base for a chapter. Override build(). Forward is -Z, feet at y = 0.
## Still scenery goes in with put() and is merged per chunk; live things are added straight to the level.
class_name LevelBase
extends Node3D

var built := false
var stages: Array[StringName] = [&"start"]  # checkpoints in order
var kill_y := -14.0
var calm := "amb_field"
var route: Array = []  # Vector3 to walk to, or a Node to act on; the play test follows it
var _spawns := {}
var _chunk: Node3D
var _chunks: Array[Node3D] = []
var _sleepers: Array[EnemyBase] = []
var _look := 0.0
var _lesson := {}
var _falling := false
var _fights := 0
var _running := false


## A thing the player can press E on.
class Use extends Area3D:
	var text := "Look"
	var act: Callable

	func interact_text() -> String:
		return text if act.is_valid() else ""

	func interact(_p: Node) -> void:
		if act.is_valid():
			act.call()


## An iron gate that lifts into its arch.
class Gate extends Node3D:
	var tall := 4.0
	var is_open := false

	func open(now := false) -> void:
		if is_open:
			return
		is_open = true
		for b in find_children("*", "CollisionObject3D", true, false):
			b.set_deferred(&"collision_layer", 0)
		if now:
			position.y += tall
			return
		Sfx.play("gate_open", self)
		create_tween().tween_property(self, "position:y", position.y + tall, 2.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

	func shut() -> void:
		if not is_open:
			return
		is_open = false
		for b in find_children("*", "CollisionObject3D", true, false):
			b.set_deferred(&"collision_layer", Layers.mask(Layers.WORLD))
		Sfx.play("gate_open", self, 0.0, 1.3)
		create_tween().tween_property(self, "position:y", position.y - tall, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _ready() -> void:
	if built:
		return
	built = true
	build()
	for i in _chunks.size():
		Kit.merge(_chunks[i], "%s:%d" % [get_script().resource_path, i])
	Sfx.music(calm)
	_running = true


func build() -> void:
	pass


func spawn_point(id: StringName) -> Transform3D:
	return _spawns.get(id, _spawns.get(&"start", global_transform))


## True when the player starts at or after this checkpoint, so what led up to it is already done.
func past(stage: StringName) -> bool:
	return stages.find(Game.checkpoint) >= stages.find(stage)


# ---------------------------------------------------------------- scenery

func chunk() -> Node3D:
	_chunk = Node3D.new()
	_chunk.name = "Still%d" % _chunks.size()
	_chunks.append(_chunk)
	add_child(_chunk)
	return _chunk


func put(n: Node3D) -> Node3D:
	if _chunk == null:
		chunk()
	_chunk.add_child(n)
	return n


func mesh(forge: MeshForge, mat: StringName, pos := Vector3.ZERO, yaw := 0.0) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = yaw
	var mi := MeshInstance3D.new()
	mi.mesh = forge.commit(KitMats.mat(mat))
	n.add_child(mi)
	return n


func solid(parent: Node3D, size: Vector3, at: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = Layers.mask(Layers.WORLD)
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	b.add_child(cs)
	b.position = at
	parent.add_child(b)
	return b


func lamp(pos: Vector3, energy: float, color: Color, reach: float, shadow := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_energy = energy
	l.light_color = color
	l.omni_range = reach
	l.shadow_enabled = shadow
	l.light_specular = 0.2
	l.light_volumetric_fog_energy = 1.0 if shadow else 0.3
	add_child(l)
	return l


## Props the blade opens: candle stands, pews, banners, posts.
func prop(n: Node3D, cap: String, angle := -1.0, soft := false) -> Sliceable:
	var s := Kit.cuttable(n, cap, angle, soft)
	add_child(s)
	return s


func gate(pos: Vector3, width: float, height: float, yaw := 0.0) -> Gate:
	var kit := Kit.iron_gate(Vector3.ZERO, width, height, 0.0)
	var g := Gate.new()
	g.tall = height * 0.96
	g.position = pos
	g.rotation.y = yaw
	g.add_child(kit)
	add_child(g)
	return g


func stain(pos: Vector3, size: float, which := 1, yaw := 0.0) -> void:
	var d := Decal.new()
	d.texture_albedo = Assets.tex("decal_blood_%d" % which)
	d.size = Vector3(size, 1.0, size)
	d.position = pos
	d.rotation.y = yaw
	add_child(d)


# ---------------------------------------------------------------- happenings

func zone(pos: Vector3, size: Vector3, act: Callable, once := true) -> Area3D:
	var a := Area3D.new()
	a.collision_layer = 0
	a.collision_mask = Layers.mask(Layers.PLAYER)
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	cs.position.y = size.y * 0.5
	a.add_child(cs)
	a.position = pos
	add_child(a)
	var open := [true]
	a.body_entered.connect(func(body: Node) -> void:
		if open[0] and body == Game.player:
			open[0] = not once
			act.call())
	return a


func floor_sound(pos: Vector3, size: Vector3, kind: String, outside: String) -> void:
	var a := zone(pos, size, func() -> void: Game.player.step_kind = kind, false)
	a.body_exited.connect(func(body: Node) -> void:
		if body == Game.player:
			body.step_kind = outside)


## The kneeling desk. Walking up to it heals, fills the flasks and saves.
func checkpoint(id: StringName, pos: Vector3, yaw := 0.0, stand := Vector3(0, 0, 1.6), wide := 5.0) -> void:
	var desk := Kit.prie_dieu(pos, yaw)
	add_child(desk)
	var basis := Basis(Vector3.UP, yaw)
	add_child(Kit.candle_field(pos + basis * Vector3(0, 0, -0.75), Vector2(1.7, 0.6), 14, yaw, hash(id) % 90))
	_spawns[id] = Transform3D(basis, pos + basis * stand)
	zone(pos + basis * stand * 0.6, Vector3(wide, 2.6, 3.0), func() -> void:
		var p := Game.player
		if _fights > 0:
			return
		p.health = p.max_health
		p.flasks = p.max_flasks
		if Game.checkpoint != id and not past(id):
			Game.reach_checkpoint(id), false)


func start_at(pos: Vector3, yaw := 0.0) -> void:
	_spawns[&"start"] = Transform3D(Basis(Vector3.UP, yaw), pos)


func use(pos: Vector3, text: String, act: Callable, size := Vector3(0.9, 1.4, 0.9)) -> Use:
	var u := Use.new()
	u.text = text
	u.act = act
	u.collision_layer = Layers.mask(Layers.INTERACT)
	u.collision_mask = 0
	u.monitoring = false
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	u.add_child(cs)
	u.position = pos + Vector3(0, size.y * 0.5, 0)
	add_child(u)
	return u


## A page on a small stone, lit so it can be found.
func note(id: StringName, pos: Vector3, yaw := 0.0) -> Use:
	var f := MeshForge.new()
	f.color = Color(0.5, 0.47, 0.44)
	f.add_stone(Vector3(0, 0.36, 0), Vector3(0.5, 0.72, 0.42), 4)
	var stone := mesh(f, &"stone_wall", pos, yaw)
	solid(stone, Vector3(0.5, 0.75, 0.42), Vector3(0, 0.37, 0))
	add_child(stone)
	var page := MeshInstance3D.new()
	var q := BoxMesh.new()
	q.size = Vector3(0.26, 0.006, 0.34)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.86, 0.80, 0.66)
	m.emission_enabled = true
	m.emission = Color(0.5, 0.40, 0.24)
	m.emission_energy_multiplier = 0.35
	q.material = m
	page.mesh = q
	page.position = Vector3(0, 0.735, 0)
	page.rotation.y = 0.25
	stone.add_child(page)
	lamp(pos + Vector3(0, 1.3, 0), 0.9, Color(1.0, 0.8, 0.5), 2.6)
	return use(pos, "Read", func() -> void: Game.found_note(id), Vector3(1.0, 1.5, 1.0))


## A blade left standing for whoever comes next.
func blade(id: StringName, model: String, pos: Vector3, tilt := Vector3(0.12, 0.4, 0.1)) -> Use:
	var flag := StringName("has_" + id)
	if Game.has_flag(flag):
		return null
	var n := Assets.model(model)
	var len := float(WeaponData.of(id).length)
	n.transform = Transform3D(Basis.from_euler(tilt) * Basis(Vector3.RIGHT, PI), pos + Vector3(0, len * 0.86, 0))
	add_child(n)
	var glow := lamp(pos + Vector3(0, 1.4, 0.4), 1.6, Color(1.0, 0.78, 0.45), 3.4)
	var u := use(pos, "Take the " + str(WeaponData.of(id).title).to_lower(), Callable(), Vector3(1.1, 1.8, 1.1))
	u.act = func() -> void:
		Game.set_flag(flag)
		Game.player.weapons = Game.armoury()
		Game.player.equip(id)
		Sfx.play("parry", null, -8.0, 0.7)
		teach("Mouse wheel or Tab   Change blade", func() -> bool: return false, 5.0)
		n.queue_free()
		glow.queue_free()
		u.queue_free()
	return u


## Enemies wait where they stand until the player walks into the zone or is seen.
func fight(pos: Vector3, size: Vector3, list: Array, done: Callable, music := true) -> void:
	var group: Array[EnemyBase] = []
	var left := [list.size()]
	var loud := [false]
	var begin := func() -> void:
		if not loud[0] and music:
			loud[0] = true
			_fights += 1
			Sfx.music("mus_combat", 0.8)
	for row: Array in list:
		if _running:  # a wave called up mid-play arrives one by one, so no frame carries them all
			await get_tree().create_timer(0.15).timeout
		var e := EnemyBase.spawn(row[0], self, row[1], row[2] if row.size() > 2 else 0.0)
		e.process_mode = Node.PROCESS_MODE_DISABLED
		e.visible = false
		_sleepers.append(e)
		group.append(e)
		e.died.connect(func(_how: StringName) -> void:
			begin.call()
			left[0] -= 1
			if left[0] == 0:
				if loud[0]:
					_fights -= 1
				if _fights <= 0:
					Sfx.music(calm, 3.0)
				done.call())
	zone(pos, size, func() -> void:
		if left[0] <= 0:
			return
		begin.call()
		for e in group:
			if is_instance_valid(e) and e.alive():
				_wake(e)
				e.alert_now())


func _wake(e: EnemyBase) -> void:
	_sleepers.erase(e)
	e.process_mode = Node.PROCESS_MODE_INHERIT
	e.visible = true


## Shows a key prompt until `until` says it has been done, or for `most` seconds.
func teach(text: String, until: Callable, most := 60.0) -> void:
	_lesson = {"until": until, "left": most, "text": text}
	Game.prompt.emit(text)


func after(seconds: float, act: Callable) -> void:
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = seconds
	add_child(t)
	t.timeout.connect(func() -> void:
		act.call()
		t.queue_free())
	t.start()


func _physics_process(delta: float) -> void:
	var p := Game.player
	if not is_instance_valid(p):
		return
	if not _lesson.is_empty():
		_lesson.left -= delta
		if _lesson.left <= 0.0 or _lesson.until.call():
			_lesson = {}
			Game.prompt.emit("")
	if p.global_position.y < kill_y and not _falling:
		_falling = true
		Game.player_died.emit()
		after(1.2, Game.respawn)
	_look -= delta
	if _look <= 0.0:
		_look = 0.25
		for e in _sleepers.duplicate():
			if not is_instance_valid(e):
				_sleepers.erase(e)
			elif e.global_position.distance_to(p.global_position) < 34.0:
				_wake(e)
