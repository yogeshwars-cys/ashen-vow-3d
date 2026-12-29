## Chapter four: no one left to fight. Forty hooks and one more, Mother Vesna, and the Light.
extends LevelBase

const FAR := 66.0
const NEAR := 21.0
const DOOR := 12.0

var _column := LightColumn.new()
var _door: Gate
var _said := false
var _ended := false


func build() -> void:
	calm = "mus_altar"
	stages = [&"start", &"vesna"]
	add_child(Atmosphere.make(&"altar"))
	_corridor()
	_vesna()
	_chamber()


func _corridor() -> void:
	start_at(Vector3(0, 0, FAR - 1.5))
	var n := 0
	for i in 8:
		chunk()
		var z := FAR - 2.9 - i * 5.8
		put(Kit.floor_slab(Vector3(0, 0, z), Vector3(6.0, 0.5, 5.8)))
		put(Kit.rib_vault_bay(Vector3(0, 0, z), 5.4, 5.8, 3.6, 5.8))
		var f := MeshForge.new()
		f.color = Color(0.3, 0.28, 0.27)
		f.add_box(Vector3(0, 6.7, z), Vector3(7.0, 0.4, 5.8))
		put(mesh(f, &"stone_wall"))
		for s in [-1.0, 1.0]:
			put(Kit.wall(Vector3(s * 3.1, 0, z), 5.8, 6.6, 0.6, PI / 2, i))
		lamp(Vector3(0, 3.0, z), 1.5, Color(1.0, 0.70, 0.42), 6.5)
		add_child(Kit.candle_field(Vector3(-2.3 if i % 2 == 0 else 2.3, 0, z), Vector2(0.7, 2.4), 12, 0.0, i))
	put(Kit.wall(Vector3(0, 0, FAR + 0.2), 7, 6.6, 0.8, 0.0, 1))
	for i in 20:
		for s in [-1.0, 1.0]:
			n += 1
			_hook(Vector3(s * 2.05, 0, FAR - 5.0 - i * 1.95), n, s)
	_hook(Vector3(0.0, 0, NEAR + 1.4), 41, 0.0)
	lamp(Vector3(0, 3.4, NEAR + 2.6), 2.0, Color(1.0, 0.78, 0.5), 5.0)
	zone(Vector3(0, 0, FAR - 12.0), Vector3(6, 4, 2), func() -> void: Game.say(&"altar_hooks"))
	zone(Vector3(0, 0, NEAR + 4.0), Vector3(6, 4, 2), func() -> void: Game.say(&"altar_last_hook"))
	route.append_array([Vector3(0, 0, FAR - 12.0), Vector3(0, 0, NEAR + 4.0), Vector3(1.3, 0, NEAR + 1.0)])


## A chain, an iron hook, and a plate with a number. The last plate is blank.
func _hook(pos: Vector3, number: int, side: float) -> void:
	var f := MeshForge.new()
	f.color = Color(0.5, 0.46, 0.43)
	var low := 2.25 if number < 41 else 2.0
	f.add_cylinder(Vector3(0, 6.4, 0), Vector3(0, low + 0.38, 0), 0.022, 0.022, 5)
	for k in 8:
		var a := -0.4 + k * 0.52
		var b := a + 0.52
		f.add_cylinder(Vector3(sin(a) * 0.23, low + cos(a) * 0.23, 0), Vector3(sin(b) * 0.23, low + cos(b) * 0.23, 0), 0.036 - k * 0.0036, 0.0325 - k * 0.0036, 6)
	var hook := mesh(f, &"iron_rust", pos, side * 0.6)
	add_child(hook)
	var plate := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.34, 0.17, 0.02)
	box.material = KitMats.mat(&"gold_leaf")
	plate.mesh = box
	plate.position = Vector3(pos.x + side * 0.7, 1.55, pos.z) if number < 41 else pos + Vector3(0, 1.62, 0)
	plate.rotation.y = -side * PI / 2
	add_child(plate)
	if number < 41:
		var l := Label3D.new()
		l.text = str(number)
		l.font_size = 56
		l.pixel_size = 0.002
		l.position.z = 0.013
		l.modulate = Color(0.07, 0.05, 0.03)
		l.outline_size = 0
		l.shaded = true
		plate.add_child(l)


func _vesna() -> void:
	chunk()
	var mid := (NEAR + DOOR) * 0.5
	put(Kit.floor_slab(Vector3(0, 0, mid), Vector3(10.0, 0.5, NEAR - DOOR)))
	for s in [-1.0, 1.0]:
		put(Kit.wall(Vector3(s * 5.2, 0, mid), NEAR - DOOR + 0.8, 7.0, 0.7, PI / 2, 3))
		put(Kit.wall(Vector3(s * 4.0, 0, NEAR - 0.3), 2.4, 7.0, 0.6, 0.0, 4))
		put(Kit.wall(Vector3(s * 3.6, 0, DOOR), 4.0, 7.0, 1.0, 0.0, 5))
		add_child(Kit.candle_field(Vector3(s * 3.7, 0, mid - 1.0), Vector2(1.7, 4.6), 34, 0.0, 6 + int(s)))
		put(Kit.statue(Vector3(s * 2.9, 0, DOOR + 1.3), PI, int(s) + 3))
	put(Kit.wall(Vector3(0, 4.4, DOOR), 3.2, 2.6, 1.0, 0.0, 6))
	put(Kit.wall(Vector3(0, 6.0, NEAR - 0.3), 6.0, 1.0, 0.6, 0.0, 6))
	put(Kit.pointed_arch(Vector3(0, 0, DOOR + 0.6), 3.2, 2.1, 0.5, PI, 1))
	var f := MeshForge.new()
	f.color = Color(0.3, 0.28, 0.27)
	f.add_box(Vector3(0, 7.2, mid), Vector3(11, 0.4, NEAR - DOOR + 1.0))
	put(mesh(f, &"stone_wall"))
	_door = gate(Vector3(0, 0, DOOR), 3.2, 4.4)
	var her := Assets.model("vesna")
	her.position = Vector3(-0.75, 0, DOOR + 2.3)
	her.rotation.y = PI
	add_child(her)
	solid(self, Vector3(0.8, 1.1, 0.8), her.position + Vector3(0, 0.55, 0))
	var key := lamp(Vector3(-2.0, 2.6, DOOR + 4.4), 3.4, Color(1.0, 0.76, 0.5), 7.0, true)
	key.light_specular = 0.3
	checkpoint(&"vesna", Vector3(3.0, 0, NEAR - 2.2), 0.0, Vector3(-2.4, 0, 1.0), 6.0)
	zone(Vector3(0, 0, DOOR + 5.6), Vector3(10, 4, 1.4), _talk)
	route.append_array([Vector3(0.6, 0, NEAR - 1.5), Vector3(0.6, 0, DOOR + 5.4), Vector3(0.8, 0, DOOR + 1.6), &"door_open"])


func _talk() -> void:
	if _said:
		return
	_said = true
	Game.say(&"altar_door")
	Game.say(&"altar_truth")
	Game.say(&"altar_choice")
	var turn := [0]
	Game.said.connect(func(who: StringName, text: String, _s: float) -> void:
		if not is_inside_tree() or turn[0] > 0:
			return
		if who == &"vesna" and text.begins_with("I can't hold it"):
			turn[0] = 1
			_let_in())


func _let_in() -> void:
	_door.open()
	Game.set_flag(&"door_open")
	_column.armed = true
	Game.player.fervour = 100.0


func _chamber() -> void:
	chunk()
	put(Kit.floor_slab(Vector3.ZERO, Vector3(26, 0.5, 24)))
	for i in 16:
		var a := i * TAU / 16
		if i == 4:
			continue
		put(Kit.wall(Vector3(cos(a) * 12.4, 0, sin(a) * 12.4), 5.1, 20.0, 0.8, -a + PI / 2, i))
		if i % 2 == 1:
			put(Kit.column_cluster(Vector3(cos(a) * 11.6, 0, sin(a) * 11.6), 12.0, -a, i))
		add_child(Kit.candle_field(Vector3(cos(a) * 10.6, 0, sin(a) * 10.6), Vector2(3.4, 0.9), 16, -a + PI / 2, i))
	put(Kit.wall(Vector3(0, 7.0, DOOR), 5.4, 13.0, 0.8, 0.0, 6))
	# three round steps with the Light standing on them
	var f := MeshForge.new()
	f.color = Color(0.75, 0.68, 0.58)
	for k in 3:
		var r := 3.0 - k * 0.55
		f.add_lathe(PackedVector2Array([Vector2(0.01, 0.12 * (k + 1)), Vector2(r, 0.12 * (k + 1)), Vector2(r + 0.03, 0.12 * k)]), 40)
		var body := StaticBody3D.new()
		body.collision_layer = Layers.mask(Layers.WORLD)
		var cs := CollisionShape3D.new()
		var c := CylinderShape3D.new()
		c.radius = r
		c.height = 0.12
		cs.shape = c
		cs.position.y = 0.12 * (k + 0.5)
		body.add_child(cs)
		add_child(body)
	put(mesh(f, &"stone_floor"))
	add_child(_column)
	_column.cut_made.connect(_on_cut)
	zone(Vector3(0, 0.3, 7.5), Vector3(20, 4, 2), func() -> void:
		teach("Walk into the light        or hold right mouse and cut it, three times", func() -> bool: return _ended or _column.count > 0, 90.0))
	zone(Vector3(0, 0.3, 0), Vector3(1.1, 3, 1.1), _keep, false)
	route.append_array([Vector3(0.8, 0, DOOR), Vector3(0, 0, 6.0)])


func _keep() -> void:
	if _ended or _column.count > 0:
		return
	_ended = true
	Game.player.lock(true)
	Sfx.play("light_hum", null, 4.0, 1.4)
	var l := lamp(Vector3(0, 1.7, 0), 0.0, Color(1.0, 0.8, 0.5), 8.0)
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 40.0, 1.6)
	tw.tween_callback(func() -> void: Game.start_ending(&"forty_first"))


func _on_cut(count: int) -> void:
	var p := Game.player
	var burn := create_tween().set_ignore_time_scale(true)
	burn.tween_method(p.set_ash, (count - 1) / 3.0, count / 3.0, 1.4)
	p.fervour = 100.0
	if count < 3:
		Game.clear_say()
		Game.say(StringName("altar_cut_%d" % count))
		return
	_ended = true
	for sp in find_children("*", "SpotLight3D", true, false):
		create_tween().tween_property(sp, "light_energy", 0.0, 1.1)
	Sfx.play("light_hum", null, 2.0, 0.4)
	Sfx.music("", 1.0)
	for o in find_children("*", "OmniLight3D", true, false):
		if o.get_parent() is LightColumn:
			continue
		var t := create_tween()
		t.tween_interval(randf_range(0.8, 2.6))
		t.tween_property(o, "visible", false, 0.0)
	await get_tree().create_timer(1.2, true, false, true).timeout
	if is_instance_valid(p):
		p.lock(true)
		p.view.drop()
	await get_tree().create_timer(2.6, true, false, true).timeout
	if is_inside_tree():
		Game.start_ending(&"ashen")
