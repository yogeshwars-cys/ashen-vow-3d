## Chapter three: down the stair, and the thing that hangs over the pit.
extends LevelBase

const R := 11.8
const DROP := 10.24  # four flights of sixteen steps

var _lights: Array[Light3D] = []
var _boss: HangingChoir
var _in: Gate
var _out: Gate


func build() -> void:
	calm = "amb_nave"
	stages = [&"start", &"arena"]
	add_child(Atmosphere.make(&"choir"))
	_stair()
	_pit()


func _stair() -> void:
	# a square well: centre (0, 24), flights run round it, landings 3 m square in the corners
	chunk()
	var c := Vector3(0, 0, 25.0)
	var h := 4.06  # centre to the middle of a flight
	var corner := [Vector3(-h, DROP, h), Vector3(h, DROP * 0.75, h), Vector3(h, DROP * 0.5, -h), Vector3(-h, DROP * 0.25, -h), Vector3(-h, 0, h)]
	for i in 4:
		var a: Vector3 = c + corner[i]
		var b: Vector3 = c + corner[i + 1]
		put(Kit.floor_slab(a, Vector3(3.0, 0.4, 3.0)))
		var flat := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		# stairs climb toward local -Z, so stand them at the bottom looking back up
		put(Kit.stairs(b - flat * 1.5, 3.0, 16, 0.16, (h * 2.0 - 3.0) / 16.0, atan2(flat.x, flat.z)))
		var mid := (a + b) * 0.5
		var out := Vector3(mid.x - c.x, 0, mid.z - c.z).normalized()
		_lights.append(_find_light(Kit.torch(mid + out * 1.35 + Vector3(0, 2.4, 0), atan2(out.x, out.z), i == 0)))
	put(Kit.floor_slab(c, Vector3(12.6, 0.4, 12.6)))
	for k in 4:
		var yaw := k * PI / 2
		var dir := Basis(Vector3.UP, yaw) * Vector3(0, 0, 1)
		if k == 2:  # the side toward the pit, with its doorway
			for s in [-1.0, 1.0]:
				put(Kit.wall(c + dir * 6.0 + Vector3(s * 3.9, 0, 0), 4.8, DROP + 6.0, 0.8, 0.0, 3))
			put(Kit.wall(c + dir * 6.0 + Vector3(0, 4.2, 0), 3.0, DROP + 1.8, 0.8, 0.0, 2))
		else:
			put(Kit.bone_wall(c + dir * 6.0, 12.6, DROP + 6.0, yaw + PI, k))
	# the middle of the well is a pier of bone, so the stair shows itself a turn at a time
	for k in 4:
		var yaw := k * PI / 2
		put(Kit.wall(c + Basis(Vector3.UP, yaw) * Vector3(0, 0, 2.1), 5.0, DROP + 6.0, 0.6, yaw, k + 2))
	var top := MeshForge.new()
	top.color = Color(0.3, 0.28, 0.27)
	top.add_box(Vector3(0, DROP + 6.2, 0), Vector3(13, 0.5, 13))
	put(mesh(top, &"stone_wall", c))
	lamp(c + Vector3(-1.0, 2.3, h + 1.0), 2.6, Color(1.0, 0.45, 0.22), 7.0)
	lamp(c + Vector3(h, 2.6, 0), 2.6, Color(1.0, 0.45, 0.22), 7.0)
	add_child(Kit.candle_field(c + Vector3(h + 1.0, 0, -h - 0.6), Vector2(1.4, 1.6), 16, 0.0, 3))
	add_child(Kit.candle_field(c + Vector3(h + 1.0, 0, h + 1.0), Vector2(1.4, 1.4), 16, 0.0, 4))
	lamp(c + Vector3(-h, DROP + 4.5, h), 5.0, Color(1.0, 0.72, 0.4), 8.0)
	start_at(c + corner[0] + Vector3(0, 0.05, 0), -PI / 2)
	zone(c + corner[0], Vector3(3, 3, 3), func() -> void: Game.say(&"choir_enter"))
	var a := note(&"abbess", c + corner[1] + Vector3(0.9, 0, 0.9), 0.6)
	var b := note(&"wire", c + corner[3] + Vector3(-0.9, 0, -0.9), 0.6)
	route.append_array([c + corner[1] + Vector3(-0.3, 0, 0), a, c + corner[1], c + corner[2], c + corner[3], b, c + corner[3], c + corner[4], c + Vector3(0, 0, h), c + Vector3(h, 0, h), c + Vector3(h, 0, -h), c + Vector3(0, 0, -h)])
	# out of the well: under the last flight's corner and round to the door
	checkpoint(&"arena", Vector3(-1.9, 0, 16.6), 0.0, Vector3(1.9, 0, 0.6), 4.0)


func _find_light(torch: Node3D) -> Light3D:
	add_child(torch)
	return torch.find_children("*", "OmniLight3D", true, false)[0]


func _pit() -> void:
	chunk()
	put(Kit.floor_slab(Vector3.ZERO, Vector3(26, 0.5, 26)))
	put(Kit.floor_slab(Vector3(0, 0, 16.0), Vector3(3.4, 0.5, 7.0)))
	for s in [-1.0, 1.0]:
		put(Kit.wall(Vector3(s * 2.0, 0, 15.6), 7.4, 4.6, 0.6, PI / 2, 2))
		put(Kit.wall(Vector3(s * 2.0, 0, -15.6), 7.4, 4.6, 0.6, PI / 2, 2))
	put(Kit.floor_slab(Vector3(0, 0, -16.0), Vector3(3.4, 0.5, 7.0)))
	var lid := MeshForge.new()
	lid.color = Color(0.25, 0.22, 0.21)
	lid.add_box(Vector3(0, 4.7, 15.6), Vector3(4.6, 0.3, 7.4))
	lid.add_box(Vector3(0, 4.7, -15.6), Vector3(4.6, 0.3, 7.4))
	lid.add_box(Vector3(0, 17.2, 0), Vector3(27, 0.6, 27))
	put(mesh(lid, &"stone_wall"))
	for i in 16:
		if i % 4 == 0:
			chunk()
		var a := i * TAU / 16
		var at := Vector3(cos(a) * R, 0, sin(a) * R)
		var yaw := -a + PI / 2
		if i == 4 or i == 12:
			for s in [-1.0, 1.0]:
				put(Kit.wall(at + Vector3(s * 1.95, 0, 0), 1.1, 17.0, 0.8, 0.0, i))
			put(Kit.wall(at + Vector3(0, 4.2, 0), 2.8, 12.8, 0.8, 0.0, i))
			put(Kit.pointed_arch(at - Vector3(0, 0, signf(at.z) * 0.5), 2.8, 1.9, 0.5, 0.0 if at.z > 0 else PI, 1))
			continue
		put(Kit.wall(at, 4.85, 17.0, 0.8, yaw, i))
		if i % 2 == 1:
			var inside := at * 0.93
			_lights.append(_find_light(Kit.torch(inside + Vector3(0, 2.7, 0), -a - PI / 2 + PI, false)))
			put(Kit.column_cluster(at * 0.985 + Vector3(0, 0, 0), 13.0, yaw, i))
		else:
			_lights.append(_find_light(Kit.candle_field(at * 0.9, Vector2(3.0, 0.9), 20, yaw, i)))
	_in = gate(Vector3(0, 0, R), 2.8, 4.2)
	_out = gate(Vector3(0, 0, -R), 2.8, 4.2)
	_in.open(true)
	_boss = HangingChoir.new()
	add_child(_boss)
	_boss.defeated.connect(_after)
	zone(Vector3(0, 0, 8.6), Vector3(12, 4, 2), func() -> void:
		_in.shut()
		_boss.start()
		Sfx.music("mus_choir", 0.6)
		after(2.0, func() -> void: Game.say(&"choir_fight")))
	zone(Vector3(0, 0, -16.5), Vector3(4, 4, 2), func() -> void: Game.goto_chapter(&"altar"))
	route.append_array([Vector3(0, 0, 16.8), Vector3(0, 0, 8.0), _boss, Vector3(0, 0, -9.0), &"choir_done", Vector3(0, 0, -16.5)])


## The lights in the castle go out one by one, and the last door opens.
func _after() -> void:
	Sfx.music("mus_altar", 4.0)
	after(3.0, func() -> void: Game.say(&"choir_end"))
	var i := 0
	for l in _lights:
		if not is_instance_valid(l):
			continue
		after(4.0 + i * 0.32, func() -> void:
			Sfx.play("candle_out", l.global_position, -2.0, 0.9 + randf() * 0.2)
			var root := l.get_parent()
			for m in root.find_children("*", "MultiMeshInstance3D", true, false):
				if m.get_index() % 2 == 1:
					m.visible = false
			if root.name.begins_with("Torch"):
				root.get_child(1).visible = false
			for o in root.find_children("*", "OmniLight3D", true, false):
				o.visible = false)
		i += 1
	after(4.4 + i * 0.32, func() -> void:
		_out.open()
		Game.set_flag(&"choir_done")
		lamp(Vector3(0, 2.4, -15.0), 5.0, Color(1.0, 0.74, 0.42), 11.0))
