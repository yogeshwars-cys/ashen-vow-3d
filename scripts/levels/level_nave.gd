## Chapter two: the cathedral of bone. Parry, the brothers, the singer, the drowned aisle, Brother Osk, and the bell.
extends LevelBase

const BAY := 7.0
const HALF := 4.6      # middle of the nave to the columns
const SIDE := 9.2      # middle of the nave to the outer walls
const NAVE_Z := -10.0  # first bay
const CROSS := -73.0   # middle of the crossing
const WIDE := 12.0     # half width of the crossing
const HOLE := 2.7
const WARM := Color(1.0, 0.62, 0.32)
const COLD := Color(0.50, 0.60, 0.85)

var _chains := 3
var _bell: Node3D
var _lid: Node3D
var _way_aisle: Array = []
var _way_chains: Array = []


func build() -> void:
	calm = "amb_nave"
	kill_y = -80.0
	stages = [&"start", &"nave", &"crossing", &"bell"]
	add_child(Atmosphere.make(&"nave"))
	_narthex()
	_nave()
	_aisle()
	_crossing()
	_bell_and_chains()
	_people()


func _narthex() -> void:
	chunk()
	start_at(Vector3(0, 0, 8.0))
	put(Kit.floor_slab(Vector3(0, 0, 0), Vector3(12, 0.5, 20)))
	put(_roof(Vector3(0, 6.6, 0), Vector3(12, 0.5, 20)))
	for s in [-1.0, 1.0]:
		put(Kit.bone_wall(Vector3(s * 5.6, 0, 0), 20.0, 6.6, -s * PI / 2, 3 + int(s)))
		add_child(Kit.torch(Vector3(s * 5.1, 2.3, 3.0), s * PI / 2, s > 0))
		put(Kit.statue(Vector3(s * 4.2, 0, -5.0), 0.0 + PI, int(s) + 2))
		_portal(s, -9.6, 12.0, 6.6, 3.2)
	put(Kit.wall(Vector3(0, 0, 9.8), 12, 6.6, 0.8, 0.0, 2))
	put(Kit.iron_gate(Vector3(0, 0, 9.2), 3.0, 4.2))
	put(Kit.wall(Vector3(0, 4.4, -9.6), 3.2, 2.2, 0.9, 0.0, 1))
	put(Kit.pointed_arch(Vector3(0, 0, -9.1), 3.2, 2.2, 0.5, PI, 1))
	add_child(Kit.candle_field(Vector3(-3.6, 0, 1.0), Vector2(1.6, 4.4), 30, 0.0, 5))
	lamp(Vector3(0, 3.6, -4.5), 3.0, WARM, 11.0)
	zone(Vector3(0, 0, 5.0), Vector3(12, 4, 2), func() -> void: Game.say(&"nave_enter"))
	route.append(Vector3(0, 0, 4.0))
	route.append(Vector3(0, 0, -9.0))


## Half of a wall with a doorway in the middle.
func _portal(s: float, z: float, width: float, height: float, door: float) -> void:
	var w := (width - door) * 0.5
	put(Kit.wall(Vector3(s * (door + w) * 0.5, 0, z), w, height, 0.9, 0.0, int(s) + 3))


func _roof(pos: Vector3, size: Vector3) -> Node3D:
	var f := MeshForge.new()
	f.color = Color(0.4, 0.38, 0.37)
	f.add_box(Vector3(0, size.y * 0.5, 0), size)
	return mesh(f, &"stone_wall", pos)


func _nave() -> void:
	for i in 7:
		chunk()
		var z := NAVE_Z - BAY * (i + 0.5)
		put(Kit.floor_slab(Vector3(0, 0, z), Vector3(SIDE * 2.0, 0.5, BAY)))
		put(Kit.rib_vault_bay(Vector3(0, 0, z), HALF * 2.0, BAY, 7.0, 11.4))
		put(_roof(Vector3(0, 12.2, z), Vector3(SIDE * 2.0 + 1.0, 0.5, BAY)))
		for s in [-1.0, 1.0]:
			put(Kit.column_cluster(Vector3(s * HALF, 0, z - BAY * 0.5), 7.0, 0.0, i))
			put(Kit.rib_vault_bay(Vector3(s * (HALF + SIDE) * 0.5, 0, z), SIDE - HALF, BAY, 5.0, 7.2))
			put(Kit.wall(Vector3(s * HALF, 7.0, z), BAY, 5.2, 0.5, PI / 2, i + 1))
		put(Kit.bone_wall(Vector3(-SIDE, 0, z), BAY, 8.0, PI / 2, i))
		if i == 4:  # the way into the drowned aisle
			for k in [-1.0, 1.0]:
				put(Kit.wall(Vector3(SIDE, 0, z + k * 2.5), 2.0, 8.0, 0.8, PI / 2, i + int(k)))
			put(Kit.wall(Vector3(SIDE, 3.8, z), 3.0, 4.2, 0.8, PI / 2, i))
			put(Kit.pointed_arch(Vector3(SIDE - 0.4, 0, z), 3.0, 1.9, 0.5, -PI / 2, 1))
		else:
			put(Kit.window_wall(Vector3(SIDE, 0, z), BAY, 8.0, PI / 2, i, 1.3, Vector2(2.6, 5.6)))
		# life inside: candles, pews to cut, banners
		add_child(Kit.candle_field(Vector3(-7.3, 0, z), Vector2(2.2, 4.6), 34, 0.0, i))
		if i % 2 == 0:
			lamp(Vector3(-1.5, 5.4, z), 2.2, COLD, 12.0)
		else:
			lamp(Vector3(4.5, 3.2, z), 2.4, Color(1.0, 0.36, 0.2), 10.0)
		if i in [0, 2, 5]:
			for s in [-1.0, 1.0]:
				for k in 2:
					prop(Kit.pew(Vector3(s * 2.75, 0, z + 1.4 - k * 2.2), 2.3, 0.0), "wood", -1.0, true)
		for s in [-1.0, 1.0]:
			if i % 2 == 1:
				prop(Kit.candle_stand(Vector3(s * 3.5, 0, z), 0.0), "stone", -1.0, true)
			else:
				prop(Kit.banner(Vector3(s * 3.9, 0, z - 3.0), -s * 0.4, i), "wood", -1.0, true)
	for k in [Vector3(-2, 0, -29), Vector3(1.6, 0, -41), Vector3(-0.6, 0, -53)]:
		stain(k, 2.8, 1 + int(-k.z) % 3, k.z)


func _aisle() -> void:
	chunk()
	var z := NAVE_Z - BAY * 4.5
	var x := SIDE + 4.4
	put(Kit.floor_slab(Vector3(x, 0, z), Vector3(8.0, 0.5, 22.0), 0.0, &"wet"))
	put(_roof(Vector3(x, 5.6, z), Vector3(9.0, 0.5, 22.0)))
	put(Kit.bone_wall(Vector3(x + 4.0, 0, z), 22.0, 5.6, -PI / 2, 5))
	for s in [-1.0, 1.0]:
		put(Kit.wall(Vector3(x, 0, z + s * 11.0), 9.0, 5.6, 0.8, 0.0, 3 + int(s)))
		put(Kit.wall(Vector3(SIDE + 0.45, 0, z + s * 6.4), 9.4, 5.6, 0.5, PI / 2, 5 + int(s)))
		add_child(Kit.candle_field(Vector3(x + 2.6, 0, z + s * 7.4), Vector2(1.8, 4.0), 26, 0.0, 9 + int(s)))
		put(Kit.column_cluster(Vector3(x, 0, z + s * 4.0), 5.6, 0.0, 2))
	lamp(Vector3(x, 3.6, z), 2.4, COLD, 11.0)
	lamp(Vector3(x, 1.4, z - 9.0), 1.6, WARM, 6.0)
	floor_sound(Vector3(x, 0, z), Vector3(8.0, 3.0, 22.0), "water", "stone")
	zone(Vector3(SIDE + 1.6, 0, z), Vector3(2, 3, 3), func() -> void: Game.say(&"nave_aisle"))
	var a := note(&"tally", Vector3(x + 0.4, 0, z + 9.4), 0.3)
	var b := note(&"masks", Vector3(x - 1.5, 0, z - 9.0), -0.2)
	var c := blade(&"rapier", "sword_thorn", Vector3(x + 1.2, 0, z - 9.2))
	if not past(&"crossing"):
		_way_aisle = ([Vector3(3.0, 0, z), Vector3(SIDE + 1.8, 0, z), Vector3(x - 1.8, 0, z + 7.0), a, Vector3(x - 1.8, 0, z + 4.0), Vector3(x - 1.8, 0, z - 6.0), b, c, Vector3(x - 1.8, 0, z), Vector3(SIDE - 2.0, 0, z)])


func _crossing() -> void:
	var top := CROSS + 14.0
	var end := CROSS - 14.0
	chunk()
	# floor in four parts around the hole
	var deep := 14.0 - HOLE
	put(Kit.floor_slab(Vector3(0, 0, CROSS + HOLE + deep * 0.5), Vector3(WIDE * 2, 0.5, deep)))
	put(Kit.floor_slab(Vector3(0, 0, CROSS - HOLE - deep * 0.5), Vector3(WIDE * 2, 0.5, deep)))
	for s in [-1.0, 1.0]:
		put(Kit.floor_slab(Vector3(s * (WIDE + HOLE) * 0.5, 0, CROSS), Vector3(WIDE - HOLE, 0.5, HOLE * 2)))
	# the shaft below
	for k in 4:
		var yaw := k * PI / 2
		put(Kit.wall(Vector3(0, -12.0, CROSS) + Basis(Vector3.UP, yaw) * Vector3(0, 0, HOLE + 0.4), HOLE * 2 + 1.6, 11.6, 0.8, yaw, k))
	lamp(Vector3(0, -7.0, CROSS), 5.0, Color(1.0, 0.7, 0.35), 9.0)
	chunk()
	for s in [-1.0, 1.0]:
		put(Kit.window_wall(Vector3(s * WIDE, 0, CROSS + 7.0), 14.0, 13.0, s * PI / 2, 4 + int(s), 2.0, Vector2(4.0, 8.4)))
		put(Kit.window_wall(Vector3(s * WIDE, 0, CROSS - 7.0), 14.0, 13.0, s * PI / 2, 5 + int(s), 2.0, Vector2(4.0, 8.4)))
		put(Kit.wall(Vector3(s * (WIDE + SIDE) * 0.5, 0, top), WIDE - SIDE + 0.6, 13.0, 0.8, 0.0, 2))
		put(Kit.bone_wall(Vector3(s * 6.9, 0, end), 10.4, 13.0, 0.0, 6 + int(s)))
		for z in [CROSS + 8.0, CROSS - 8.0]:
			put(Kit.column_cluster(Vector3(s * 8.4, 0, z), 9.0, 0.0, 3))
		add_child(Kit.candle_field(Vector3(s * 10.4, 0, CROSS), Vector2(1.8, 7.0), 44, 0.0, 14 + int(s)))
		prop(Kit.candle_stand(Vector3(s * 5.6, 0, CROSS + 10.0)), "stone", -1.0, true)
		prop(Kit.statue(Vector3(s * 4.6, 0, end + 1.6), PI, 4 + int(s)), "stone")
	put(Kit.wall(Vector3(0, 8.0, top), SIDE * 2.0, 5.0, 0.8, 0.0, 5))
	put(_roof(Vector3(0, 13.2, CROSS), Vector3(WIDE * 2 + 2.0, 0.5, 30.0)))
	put(Kit.window_wall(Vector3(0, 0, end - 0.2), 4.6, 13.0, PI, 1, 1.4, Vector2(3.6, 8.0)))
	var key := lamp(Vector3(0, 9.5, CROSS + 2.0), 6.0, Color(1.0, 0.74, 0.45), 20.0, true)
	key.omni_attenuation = 0.8
	lamp(Vector3(-7, 4.5, CROSS - 7), 2.6, COLD, 12.0)
	lamp(Vector3(7, 4.5, CROSS + 7), 2.6, Color(1.0, 0.36, 0.2), 12.0)


func _bell_and_chains() -> void:
	chunk()
	_lid = Kit.floor_slab(Vector3(0, 0, CROSS), Vector3(HOLE * 2, 0.4, HOLE * 2))
	add_child(_lid)
	var ring := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 1.9
	t.outer_radius = 2.15
	t.material = KitMats.mat(&"gold_leaf")
	ring.mesh = t
	ring.scale.y = 0.12
	_lid.add_child(ring)
	_bell = Node3D.new()
	_bell.position = Vector3(0, 13.0, CROSS)
	var kit := Kit.bell_with_chains(Vector3.ZERO, 3.6)
	kit.scale = Vector3.ONE * 2.1
	for b in kit.find_children("*", "CollisionObject3D", true, false):
		b.collision_layer = 0
	_bell.add_child(kit)
	add_child(_bell)
	var spots := [[Vector3(-5.2, 0, CROSS + 4.0), 0.0, 1.35, 0.6], [Vector3(5.2, 0, CROSS + 2.0), 45.0, 1.75, -0.7], [Vector3(-3.6, 0, CROSS - 6.4), 135.0, 1.0, 2.6]]
	for i in 3:
		var at: Vector3 = spots[i][0]
		var mark: float = spots[i][2]
		var anchor := MeshForge.new()
		anchor.color = Color(0.5, 0.45, 0.42)
		anchor.add_stone(Vector3(0, 0.16, 0), Vector3(0.9, 0.32, 0.9), i)
		put(mesh(anchor, &"iron_rust", at))
		var up := MeshForge.new()
		_links(up, Vector3(0, mark + 0.75, 0), Vector3(0, 11.5, 0))
		_links(up, Vector3(0, 11.5, 0), Vector3(-at.x, 11.2, CROSS - at.z) * 0.93)
		var rest := mesh(up, &"iron_rust", at)
		add_child(rest)
		var low := MeshForge.new()
		_links(low, Vector3(0, 0.3, 0), Vector3(0, mark + 0.75, 0))
		var piece := mesh(low, &"iron_rust", at, spots[i][3])
		solid(piece, Vector3(0.4, mark + 0.75, 0.4), Vector3(0, (mark + 0.75) * 0.5, 0))
		var s := prop(piece, "stone", spots[i][1])
		s.burst = &"sparks"
		s.sfx_name = "chain_snap"
		lamp(at + Vector3(0, mark + 0.6, 0.8), 1.4, WARM, 3.5)
		s.cut_done.connect(func(_p: Array) -> void: _chain_cut(rest))
		_way_chains.append(s)


func _links(f: MeshForge, a: Vector3, b: Vector3) -> void:
	var n := int(a.distance_to(b) / 0.2)
	var d := (b - a).normalized()
	var side := d.cross(Vector3.FORWARD if absf(d.z) < 0.9 else Vector3.UP).normalized()
	var other := d.cross(side)
	f.color = Color(0.62, 0.55, 0.5)
	for i in n:
		var c := a.lerp(b, (i + 0.5) / n)
		var w := (side if i % 2 == 0 else other) * 0.055
		for k: Vector3 in [w, -w]:
			f.add_cylinder(c + k - d * 0.11, c + k + d * 0.11, 0.022, 0.022, 5)
		for k: Vector3 in [d * 0.12, -d * 0.12]:
			f.add_cylinder(c + k - w * 1.3, c + k + w * 1.3, 0.022, 0.022, 5)


func _chain_cut(rest: Node3D) -> void:
	_chains -= 1
	Sfx.play("bell_toll", _bell, 2.0, 0.8 + _chains * 0.08)
	TimeFx.shake(0.03, 0.6)
	var whip := create_tween()
	whip.tween_property(rest, "position:y", 9.0, 0.7).set_trans(Tween.TRANS_BACK)
	whip.tween_callback(rest.queue_free)
	var tw := create_tween()
	tw.tween_property(_bell, "position:y", _bell.position.y - 0.45, 0.25).set_trans(Tween.TRANS_BOUNCE)
	tw.parallel().tween_property(_bell, "rotation:z", 0.16 if _chains % 2 == 0 else -0.16, 0.5).set_trans(Tween.TRANS_ELASTIC)
	Game.player.fervour = minf(100.0, Game.player.fervour + 20.0)
	if _chains == 0:
		tw.tween_interval(0.5)
		tw.tween_property(_bell, "position:y", 6.2, 0.62).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(_crash)
		tw.tween_property(_bell, "position:y", -14.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _crash() -> void:
	Sfx.play("bell_fall", Vector3(0, 0, CROSS), 6.0)
	Sfx.play("bell_toll", null, 0.0, 0.55)
	TimeFx.shake(0.11, 1.4)
	_lid.queue_free()
	Game.set_flag(&"bell_down")
	for i in 12:
		var r := RigidBody3D.new()
		r.collision_layer = Layers.mask(Layers.DEBRIS)
		r.collision_mask = 0
		var f := MeshForge.new()
		f.color = Color(0.6, 0.57, 0.54)
		f.add_stone(Vector3.ZERO, Vector3(1.3, 0.36, 1.1), i)
		r.add_child(mesh(f, &"stone_floor"))
		var cs := CollisionShape3D.new()
		cs.shape = BoxShape3D.new()
		r.add_child(cs)
		r.position = Vector3(-1.9 + (i % 4) * 1.27, -0.2, CROSS - 1.8 + (i / 4) * 1.6)
		add_child(r)
		r.linear_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 3), randf_range(-1, 1))
		r.angular_velocity = Vector3(randf_range(-5, 5), randf_range(-3, 3), randf_range(-5, 5))
	for i in 14:
		var a := i * TAU / 14
		Slicer.burst(&"dust", Vector3(cos(a) * 2.8, 0.2, CROSS + sin(a) * 2.8), Vector3.UP)
	zone(Vector3(0, -7.0, CROSS), Vector3(6, 2, 6), func() -> void: Game.goto_chapter(&"choir"))
	Game.say(&"nave_fall")


func _people() -> void:
	checkpoint(&"nave", Vector3(-3.0, 0, -12.6), 0.0, Vector3(3.0, 0, 1.0), 9.0)
	checkpoint(&"crossing", Vector3(3.2, 0, -62.4), 0.0, Vector3(-3.2, 0, 1.0), 9.0)
	var hall := Vector3(SIDE * 2, 4, 2)
	var g := gate(Vector3(0, 0, -59.0), 3.6, 4.6)
	chunk()
	for s in [-1.0, 1.0]:
		_portal(s, -59.0, SIDE * 2.0, 8.0, 3.6)
	put(Kit.wall(Vector3(0, 4.6, -59.0), 3.6, 3.4, 0.9, 0.0, 1))
	put(Kit.pointed_arch(Vector3(0, 0, -58.5), 3.6, 2.4, 0.5, PI, 2))
	if past(&"crossing"):
		g.open(true)
	else:
		fight(Vector3(0, 0, -16.0), hall, [[&"acolyte", Vector3(0, 0, -23), PI]], Callable(self, "_nothing"))
		zone(Vector3(0, 0, -15.0), hall, func() -> void:
			Game.say(&"nave_parry")
			teach("Q   Parry        then hold right mouse and cut through the heart", func() -> bool: return false, 10.0))
		zone(Vector3(0, 0, -27.0), hall, func() -> void: Game.say(&"nave_three"))
		fight(Vector3(0, 0, -29.0), hall, [[&"acolyte", Vector3(-2, 0, -36), PI], [&"acolyte", Vector3(1.8, 0, -37.5), PI], [&"acolyte", Vector3(0, 0, -40), PI]], func() -> void: Game.set_flag(&"brothers_done"))
		# the singer stands on a stone in front of the gate
		var f := MeshForge.new()
		f.color = Color(0.7, 0.66, 0.6)
		f.add_stone(Vector3(0, 0.3, 0), Vector3(3.2, 0.6, 2.4), 3)
		var stone := mesh(f, &"stone_wall", Vector3(0, 0, -55.0))
		solid(stone, Vector3(3.2, 0.6, 2.4), Vector3(0, 0.3, 0))
		add_child(stone)
		zone(Vector3(0, 0, -44.0), hall, func() -> void: Game.say(&"nave_cantor"))
		fight(Vector3(0, 0, -45.5), hall, [[&"cantor", Vector3(0, 0.65, -55), PI], [&"acolyte", Vector3(-2.4, 0, -51), PI]], func() -> void: g.open())
		route.append_array([Vector3(0, 0, -11.5), Vector3(0, 0, -16), Vector3(0, 0, -23), Vector3(0, 0, -29), Vector3(0, 0, -36), &"brothers_done"])
		route.append_array(_way_aisle)
		route.append_array([Vector3(0, 0, -45), Vector3(0, 0, -51), Vector3(-3.0, 0, -54), Vector3(-2.6, 0, -57.4), Vector3(0, 0, -57.8)])
	route.append(Vector3(0, 0, -61.0))
	var inner := Vector3(WIDE * 2, 4, 2)
	if past(&"bell"):
		_bell_talk()
		_last_way()
		return
	var osk := func() -> void:
		Game.say(&"nave_osk")
		var b := blade(&"greatsword", "sword_ossuary", Vector3(0, 0, CROSS + 6.0))
		if b:
			route.append(b)
		after(5.0, _second)
	fight(Vector3(0, 0, CROSS + 7.6), inner, [[&"penitent", Vector3(0, 0, CROSS - 6.5), PI]], osk)
	zone(Vector3(0, 0, CROSS + 9.0), inner, func() -> void:
		Game.say(&"nave_penitent")
		Game.player.fervour = maxf(60.0, Game.player.fervour))
	route.append(Vector3(0, 0, CROSS + 7.0))
	route.append(Vector3(0, 0, CROSS + 4.5))
	_last_way()


func _last_way() -> void:
	route.append(&"osk_done")
	route.append_array(_way_chains)
	route.append(Vector3(0, 0, CROSS + 4.6))
	route.append(&"bell_down")
	route.append(Vector3(0, 0, CROSS))


func _nothing() -> void:
	pass


## After a breath the rest of the house comes out of the side doors.
func _second() -> void:
	var list := [[&"acolyte", Vector3(-9.5, 0, CROSS - 4), 0.0], [&"acolyte", Vector3(9.5, 0, CROSS - 5), 0.0], [&"cantor", Vector3(0, 0, CROSS - 11), PI], [&"acolyte", Vector3(-6.5, 0, CROSS + 10), 0.0]]
	Sfx.play("bell_toll", null, -4.0)
	fight(Vector3(0, 0, CROSS), Vector3(WIDE * 2, 4, 28), list, _bell_talk)


func _bell_talk() -> void:
	Game.set_flag(&"osk_done")
	checkpoint(&"bell", Vector3(9.4, 0, CROSS + 11.0), 0.0, Vector3(-1.4, 0, 0.8), 4.0)
	if not past(&"bell"):
		Game.reach_checkpoint(&"bell")
	after(1.5, func() -> void: Game.say(&"nave_bell"))
	teach("Three chains hold the bell. Hold right mouse and cut each along its line.", func() -> bool: return _chains <= 0, 40.0)
