## Atarax, all of it. The map's metres are the scene's metres, -Z is north. The wagon leaves the knight above Basetone; three wards
## hold the bridge to Indrel shut, one each in Basetone, the Altar Catacombs and Fristown. The green places are there for whoever looks.
extends LevelBase

const WARDS := [&"basetone", &"catacombs", &"fristown"]
const RED := Color(1.0, 0.16, 0.06)
const FIRE := Color(1.0, 0.55, 0.25)
const CAMP_NEAR := 210.0  # a camp's people are there from here on
const CAMP_FAR := 300.0
const AWAKE := 60.0  # and only think from here on
const EDGE := 2330.0

var land: Atarax
var under: Underfoot
var camps: Array[Dictionary] = []
var beams := {}  # ward id: MeshInstance3D
var here: StringName = &""  # the place the knight stands in
var _air: Node3D
var _rain: Rain
var _ash: Rain
var _zones: Image
var _sky := Vector3(1, 0, 0)  # how much grey, orange and red stands overhead
var _bolt := 0.0  # lightning
var _next_bolt := 20.0
var _wet := -1.0
var _beds := {}  # sound name: player
var _seen_at := {}
var _veil: Node3D
var _tick := 0.0
var _tune := 0.0
var _gpu := 0.0
var _indoors := 0.0
var _spawning := false
var _lights: Array[Light3D] = []
var _start: Vector3
var _warmers: Array = []
var _flame: ShaderMaterial
var _candles: Array[OmniLight3D] = []
var haunt: Haunt
var pillars: Array[Taint] = []
var serpent: GutteralSerpent
var _bound: Node3D  # what keeps the stake of Basetone from being cut
var _cold: Array[OmniLight3D] = []  # lights of the nearest black fires
var _scorch := 0.0
var _hum: AudioStreamPlayer3D
var _buzz: AudioStreamPlayer3D


func build() -> void:
	calm = "amb_field"
	kill_y = -9.0
	_air = Atmosphere.make(&"land")
	add_child(_air)
	_zones = (load("res://assets/textures/sky_zones.png") as Texture2D).get_image()
	_under_sky(Vector3.ZERO)
	RenderingServer.global_shader_parameter_set(&"mist_shape", Vector4(38.0, 22.0, 1.0, 0.0))
	land = Atarax.new(true)
	add_child(land)
	land.harden()
	land.stand_at(Vector3.ZERO, Vector2(0, -1), Vector3.ZERO)
	land.soak(0.55)
	under = Underfoot.new(land)
	add_child(under)
	under.soak(0.55)
	_rain = Rain.new()
	_rain.follow = true
	_rain.tint = Color(0.50, 0.47, 0.46)
	add_child(_rain)
	_ash = Rain.new()
	_ash.follow = true
	_ash.ash = true
	_ash.tint = Color(0.030, 0.016, 0.014)
	add_child(_ash)
	haunt = Haunt.new(land)
	add_child(haunt)
	_arrive()
	_basetone()
	_swamp()
	_catacombs()
	_fristown()
	_ironskeep()
	_indrel()
	_norelis()
	_port_dirac()
	_nomenia()
	_illenwood()
	_wild()
	for i in 3:
		_cold.append(lamp(Vector3(0, -50, 0), 0.0, Color(0.60, 0.52, 0.80), 9.0))
	for id: StringName in _spawns:
		haunt.quiet.append([_spawns[id].origin, 26.0])
	for i in 6:
		var c := lamp(Vector3(0, -50, 0), 0.0, Color(1.0, 0.70, 0.42), 11.0, i == 0)  # the nearest throws shadows
		_candles.append(c)
	for l: Node in find_children("*", "OmniLight3D", true, false):
		var o := l as OmniLight3D
		o.distance_fade_enabled = true
		o.distance_fade_begin = 70.0
		o.distance_fade_length = 40.0
		o.distance_fade_shadow = 24.0
	for kind in [&"acolyte", &"penitent", &"cantor", &"wretch", &"snake", &"naga"]:  # read from disk now, not when the first of them comes into view
		var e := EnemyBase.spawn(kind, self, Vector3(0, -40, 0), 0.0)
		e.process_mode = Node.PROCESS_MODE_DISABLED
		_warmers.append(e.get_script())
		remove_child(e)
		_warmers.append(e)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)


func _ready() -> void:
	super()
	for n in ["amb_heath", "amb_sea", "amb_woods"]:
		_beds[n] = Sfx.loop(n, -60.0)
	_beds["amb_rain"] = Sfx.loop("amb_rain", -60.0)
	_beds["amb_red"] = Sfx.loop("amb_red", -60.0)
	_beds["amb_rot"] = Sfx.loop("amb_rot", -60.0)
	_beds["amb_swamp"] = Sfx.loop("amb_swamp", -60.0)
	_ready_the_rest()
	_hum = _loop_at("black_fire", 26.0)
	_buzz = _loop_at("flies", 9.0)
	if Game.checkpoint == &"":
		teach("W A S D   Walk        Hold Shift   Run        M   Map", func() -> bool: return _went(14.0), 40.0)


## Everything that first shows itself in the middle of a fight stands under the ground for a moment while the screen is still
## dark, so that the graphics card has it ready and the game never catches on it.
func _ready_the_rest() -> void:
	var box := Node3D.new()
	box.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(box)
	box.global_position = _start - Vector3(0, 30, 0)
	for b: BloodBolt in [Venom.new(), BloodBolt.new()]:
		box.add_child(b)
	for poison in [false, true]:
		BloodPuddle.drop(box, box.global_position, poison)
	var wet := Splash.new()
	box.add_child(wet)
	get_tree().create_timer(1.5).timeout.connect(func() -> void:
		if is_instance_valid(box):
			box.queue_free())


func _exit_tree() -> void:
	for w: Variant in _warmers:
		if w is Node:
			w.free()
	_warmers.clear()
	for p: AudioStreamPlayer in _beds.values():
		if is_instance_valid(p):
			p.queue_free()


func past(stage: StringName) -> bool:  # there is no order out here, only where the vow was last remembered
	return Game.checkpoint == stage


func _went(metres: float) -> bool:
	return is_instance_valid(Game.player) and Game.player.global_position.distance_to(_start) > metres


# ---------------------------------------------------------------- placing things

func ground(x: float, z: float, up := 0.0) -> Vector3:
	return Vector3(x, land.height_at(x, z) + up, z)


## A point measured from the middle of a place.
func at(place: StringName, x: float, z: float, up := 0.0) -> Vector3:
	var c := land.place(place)
	return ground(c.x + x, c.z + z, up)


static func facing(from: Vector3, to: Vector3) -> float:
	return atan2(from.x - to.x, from.z - to.z)


func desk(id: StringName, pos: Vector3, yaw: float) -> void:
	var c := Vector3(0, 0, 1.6)
	pos.y = minf(pos.y, land.height_at((pos + Basis(Vector3.UP, yaw) * c).x, (pos + Basis(Vector3.UP, yaw) * c).z) + 0.02)
	checkpoint(id, pos, yaw, c, 6.0)
	var s := pos + Basis(Vector3.UP, yaw) * c
	_spawns[id].origin = ground(s.x, s.z, 0.05)


func fire(pos: Vector3, energy := 3.2, reach := 13.0) -> void:
	var b := land._stand(land.kit["brazier"], Transform3D(Basis.from_scale(Vector3.ONE * 1.1), pos), true)
	b.visibility_range_end = 220.0
	solid(self, Vector3(0.8, 1.1, 0.8), pos + Vector3(0, 0.55, 0))
	if _flame == null:
		_flame = Atarax._material("fire")
		_flame.set_shader_parameter("cloud", load("res://assets/textures/noise_smoke.png"))
	var f := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.center_offset = Vector3(0, 0.5, 0)
	f.mesh = q
	f.material_override = _flame
	f.position = pos + Vector3(0, 0.98, 0)
	f.custom_aabb = AABB(Vector3(-0.8, 0, -0.8), Vector3(1.6, 1.4, 1.6))
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(f)
	lamp(pos + Vector3(0, 1.9, 0), energy, FIRE, reach)


## A stake that holds one third of the bridge shut.
func ward(id: StringName, pos: Vector3, yaw: float, angle: float) -> void:
	var flag := StringName("ward_" + id)
	if Game.has_flag(flag):
		return
	var f := MeshForge.new()
	f.color = Color(0.55, 0.45, 0.4)
	f.add_cylinder(Vector3(0, -0.6, 0), Vector3(0, 2.9, 0), 0.18, 0.11, 8, 0.02, hash(id) % 50)
	f.add_stone(Vector3(0, 2.2, 0), Vector3(1.1, 0.13, 0.13), 3)
	for k in 9:
		var a := k * 1.9
		f.add_cylinder(Vector3(cos(a) * 0.17, 0.3 + k * 0.26, sin(a) * 0.17), Vector3(cos(a) * 0.42, 0.44 + k * 0.26, sin(a) * 0.42), 0.026, 0.003, 4)
	var stake := mesh(f, &"wood_old", pos, yaw)
	solid(stake, Vector3(0.42, 2.9, 0.42), Vector3(0, 1.45, 0))
	var s := prop(stake, "wood", angle)
	var red := lamp(pos + Vector3(0, 2.4, 0), 4.0, RED, 12.0)
	var beam := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.center_offset = Vector3(0, 0.5, 0)
	beam.mesh = q
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/beacon.gdshader")
	m.set_shader_parameter("strength", 1.0)
	beam.material_override = m
	beam.position = pos
	beam.custom_aabb = AABB(Vector3(-40, 0, -40), Vector3(80, 330, 80))
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	beams[id] = beam
	route.append(s)
	zone(pos, Vector3(15, 6, 15), func() -> void:
		if Game.has_flag(flag):
			return
		if id == &"basetone" and is_instance_valid(_bound):
			return
		Game.say(&"out_ward" if wards_left() == 3 else &"out_ward_more")
		Game.player.fervour = maxf(Game.player.fervour, 80.0)
		teach("Hold right mouse   Slow time and aim        Left mouse   Cut along the line", func() -> bool: return Game.has_flag(flag), 25.0))
	if id == &"basetone":
		_stake = s
	s.cut_done.connect(func(_p: Array) -> void:
		Game.set_flag(flag)
		Slicer.burst(&"light", s.center(), Vector3.UP)
		Sfx.play("absolution", s, -4.0, 0.95)
		Sfx.play("bell_toll", null, -9.0, 0.8)
		Game.player.fervour = minf(100.0, Game.player.fervour + 40.0)
		var tw := create_tween().set_parallel()
		tw.tween_property(m, "shader_parameter/strength", 0.0, 3.5).from(1.0)
		tw.tween_property(red, "light_energy", 0.0, 2.0)
		tw.chain().tween_callback(beam.queue_free)
		beams.erase(id)
		Game.save_game()
		var left := wards_left()
		after(1.6, func() -> void: Game.say([&"out_wards_done", &"out_wards_one", &"out_wards_two"][left]))
		Game.objective_changed.emit(goal())
		if left == 0:
			_open_bridge(false))


func wards_left() -> int:
	return WARDS.filter(func(w: StringName) -> bool: return not Game.has_flag(StringName("ward_" + w))).size()


func goal() -> String:
	var n := wards_left()
	if is_instance_valid(_bound) and here == &"basetone":
		var left := pillars.filter(func(t: Taint) -> bool: return not t.clean).size()
		return "Cleanse the pillars round Basetone. %d left." % left if left > 0 else "Something is rising in the swamp."
	if n == 0:
		return "The bridge behind Ironskeep is open. Cross it."
	return "Cut the %s under the red light%s." % [["", "last ward", "two wards", "three wards"][n], "" if n == 1 else "s"]


## People who are there when the knight comes near, and not before.  rows: [kind, position, yaw]
func camp(id: StringName, middle: Vector3, wide: float, rows: Array, done := Callable()) -> void:
	camps.append({"id": id, "at": middle, "wide": wide, "rows": rows, "done": done, "who": [], "loud": false, "there": false, "dead": 0})


## A cup on a stone. What it gives is kept for good.
func gift(id: StringName, pos: Vector3, text: String) -> void:
	var flag := StringName("gift_" + id)
	var f := MeshForge.new()
	f.color = Color(0.5, 0.47, 0.44)
	f.add_stone(Vector3(0, 0.3, 0), Vector3(0.8, 1.1, 0.7), 11)
	var stone := mesh(f, &"stone_wall", pos)
	solid(stone, Vector3(0.8, 0.86, 0.7), Vector3(0, 0.43, 0))
	add_child(stone)
	if Game.has_flag(flag):
		return
	var cup := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.10
	c.bottom_radius = 0.045
	c.height = 0.17
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.58, 0.30)
	m.metallic = 0.9
	m.roughness = 0.35
	c.material = m
	cup.mesh = c
	cup.position = pos + Vector3(0, 0.94, 0)
	add_child(cup)
	var glow := lamp(pos + Vector3(0, 1.5, 0), 2.0, Color(1.0, 0.78, 0.45), 5.0)
	var u := use(pos, "Drink", Callable(), Vector3(1.2, 1.6, 1.2))
	u.act = func() -> void:
		Game.set_flag(flag)
		Game.bless(Game.player)
		Game.player.health = Game.player.max_health
		Game.player.flasks = Game.player.max_flasks
		Sfx.play("absolution", null, -6.0, 1.2)
		teach(text, func() -> bool: return false, 5.0)
		Game.save_game()
		cup.queue_free()
		glow.queue_free()
		u.queue_free()


## Follows a road of the map from the point nearest `from` to the point nearest `to`.
func along(road: String, from: Vector3, to: Vector3, every := 24.0) -> void:
	var pts := road_points(road)
	var a := _nearest(pts, from)
	var b := _nearest(pts, to)
	var last := Vector3.INF
	for i in range(a, b + signi(b - a), signi(b - a)) if a != b else [a]:
		if last.distance_to(pts[i]) >= every or i == b:
			route.append(pts[i])
			last = pts[i]


func road_points(road: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p: Array in land.roads[road].line:
		out.append(ground(p[0], p[1], 0.1))
	return out


static func _nearest(pts: Array[Vector3], to: Vector3) -> int:
	var best := 0
	for i in pts.size():
		if pts[i].distance_squared_to(to) < pts[best].distance_squared_to(to):
			best = i
	return best


# ---------------------------------------------------------------- the places of the story

func _arrive() -> void:
	var road := road_points("way_in")
	var stop := _nearest(road, ground(-344.0, 808.0))
	var a := road[stop]
	var ahead := (road[mini(stop + 1, road.size() - 1)] - a) * Vector3(1, 0, 1)
	_start = a + ahead.normalized().rotated(Vector3.UP, 0.0) * 2.0
	_start = ground(_start.x, _start.z, 0.05)
	start_at(_start, facing(Vector3.ZERO, ahead))
	if Game.checkpoint == &"":
		var back: Array[Vector3] = []
		for i in range(stop - 1, maxi(stop - 26, 0), -1):
			back.append(road[i])
		add_child(Carriage.new(back))
		after(2.4, func() -> void: Game.say(&"out_start"))
	var half := road[_nearest(road, a.lerp(land.place(&"basetone"), 0.35))]
	zone(half, Vector3(26, 8, 26), func() -> void:
		Sfx.play("crow", half + Vector3(8, 9, -12))
		Game.say(&"out_walk"))
	# three charms the dead of Basetone hung out against the voice: something to try the blade on
	var posts := road[_nearest(road, a.lerp(land.place(&"basetone"), 0.62))]
	var side := (road[_nearest(road, posts) + 1] - posts).normalized().cross(Vector3.UP)
	for i in 3:
		var pf := MeshForge.new()
		pf.color = Color(0.82, 0.7, 0.58)
		pf.add_cylinder(Vector3(0, -0.5, 0), Vector3(0, 2.2, 0), 0.13, 0.10, 9, 0.012, i)
		pf.add_cylinder(Vector3(-0.42, 1.8, 0), Vector3(0.42, 1.86, 0), 0.05, 0.05, 6)
		var p := posts + side * (3.4 if i % 2 else -3.4) + (road[_nearest(road, posts) + 1] - posts).normalized() * (i * 2.4)
		var post := mesh(pf, &"wood_old", ground(p.x, p.z), i * 0.4)
		solid(post, Vector3(0.32, 2.2, 0.32), Vector3(0, 1.1, 0))
		var s := prop(post, "wood", -1.0, true)
		if i == 0:
			route.append(s)
	zone(posts, Vector3(18, 6, 18), func() -> void:
		if Game.checkpoint == &"":
			teach("Left mouse   Slash. Move the mouse as you strike to choose the line.", func() -> bool: return Game.player.swinging(), 14.0))
	if route.is_empty() == false:
		var first: Variant = route.pop_back()
		along("way_in", a, posts)
		route.append(first)
	along("way_in", posts, land.place(&"basetone") + Vector3(0, 0, 18))


func _basetone() -> void:
	var p := &"basetone"
	desk(p, at(p, -7.0, 9.0), 0.0)
	fire(at(p, -10.0, 8.0))
	fire(at(p, 9.0, -9.0))
	route.append(_spawns[p].origin)
	_pillar_route(p)
	ward(p, at(p, 1.0, -7.0), 0.0, 0.0)
	if not Game.has_flag(&"serpent_dead") and not Game.has_flag(&"ward_basetone"):
		_bind(at(p, 1.0, -7.0))
	camp(&"forty_one", at(p, -2.0, -18.0), 15.0, [[&"acolyte", at(p, -4.0, -20.0, 0.1), PI]], func() -> void: Game.say(&"out_forty_one"))
	zone(at(p, -2.0, -8.0), Vector3(22, 5, 8), func() -> void:
		if not Game.has_flag(&"camp_forty_one"):
			Game.say(&"out_acolyte")
			teach("Q   Parry just before the blow lands        R   Drink a flask", func() -> bool: return false, 9.0))
	note(&"soldier", at(p, 12.0, 4.0), 0.5)
	_bodies(p, [[4.0, 2.0], [-9.0, -4.0], [10.0, -14.0]])
	camp(&"basetone_dead", at(p, 10.0, 24.0), 9.0, [[&"wretch", at(p, 16.0, 26.0, 0.1), 2.0, &"feast"], [&"wretch", at(p, 11.0, 31.0, 0.1), 0.4, &"crawl"]])
	along("catacombs", land.place(p), land.place(&"catacombs"))


func _catacombs() -> void:
	var p := &"catacombs"
	desk(p, at(p, 10.0, 9.0), facing(Vector3.ZERO, Vector3(-1, 0, 0)))
	fire(at(p, -3.0, 9.0))
	fire(at(p, -3.0, -6.0))
	route.append(_spawns[p].origin)
	var door := Vector3(-994.0, 64.4, 538.0)
	for i in 4:
		add_child(Kit.candle_field(door + Vector3([-9.0, -9.0, 5.0, 5.0][i], 0, [-9.0, 9.0, -9.0, 9.0][i]), Vector2(2.4, 3.2), 26, 0.0, i + 3))
		lamp(door + Vector3([-8.0, -8.0, 4.0, 4.0][i], 2.6, [-8.0, 8.0, -8.0, 8.0][i]), 3.0, Color(1.0, 0.62, 0.3), 11.0)
	for z: float in [-10.5, 10.5]:
		add_child(Kit.bone_wall(door + Vector3(-2.0, 0, z), 12.0, 4.6, 0.0 if z < 0 else PI, 5))
	camp(&"crypt", door + Vector3(3, 0, 0), 13.0, [
		[&"acolyte", door + Vector3(-4, 0.1, -6), -PI / 2], [&"acolyte", door + Vector3(-4, 0.1, 6), -PI / 2], [&"acolyte", door + Vector3(-7.5, 0.1, 2.5), -PI / 2],
	], func() -> void: Game.say(&"out_crypt"))
	camp(&"mourners", at(p, 14.0, -14.0), 13.0, [[&"acolyte", at(p, 13.0, -15.0, 0.1), 0.6]])
	for q in [Vector3(-14.0, 1.2, 0), Vector3(-20, 3.2, 0)]:
		route.append(land.place(p) + q)
	route.append(door + Vector3(2, 0.1, 0))
	ward(p, door + Vector3(-7.6, 0, 0), PI / 2, 40.0)
	note(&"tally", door + Vector3(-9.6, 0, 5.0), 0.8)
	for q in [Vector3(2, 0.1, 0), Vector3(12, -0.4, 0)]:
		route.append(door + q)
	zone(door + Vector3(6, 0, 0), Vector3(3, 5, 12), func() -> void: Game.say(&"out_catacombs"))
	along("catacombs", land.place(p), land.place(&"basetone"))
	along("crossing", land.place(&"basetone"), road_points("crossing")[-1])
	along("fristown", road_points("fristown")[0], land.place(&"fristown"))


func _fristown() -> void:
	var p := &"fristown"
	desk(p, at(p, 9.0, 8.0), 0.3)
	for q: Array in [[-10.0, 6.0], [8.0, -11.0], [-12.0, -12.0], [15.0, 15.0]]:
		fire(at(p, q[0], q[1]))
	route.append(_spawns[p].origin)
	route.append(at(p, 0.0, 11.0, 0.1))  # round the well
	ward(p, at(p, -4.0, -8.0), 0.0, 140.0)
	camp(&"town_gate", ground(-500.0, -106.0), 20.0, [[&"acolyte", ground(-506.0, -108.0, 0.1), -PI / 2], [&"acolyte", ground(-509.0, -114.0, 0.1), -PI / 2]])
	camp(&"square", at(p, -4.0, -6.0), 15.0, [
		[&"acolyte", at(p, -7.0, -12.0, 0.1), PI], [&"acolyte", at(p, 1.0, -13.0, 0.1), PI], [&"acolyte", at(p, -12.0, -3.0, 0.1), -PI / 2], [&"cantor", at(p, -4.0, -17.0, 0.1), PI],
	], func() -> void: Game.say(&"out_square"))
	camp(&"mills", ground(-570.0, -262.0), 18.0, [[&"penitent", ground(-568.0, -266.0, 0.1), PI]])
	note(&"masks", at(p, 12.0, -4.0), -0.4)
	_bodies(p, [[3.0, 5.0], [-8.0, 2.0], [6.0, -5.0], [-2.0, 11.0]])
	zone(at(p, 0, 0), Vector3(44, 14, 44), func() -> void: Game.say(&"out_fristown"))
	along("north", land.place(p), road_points("north")[-1])
	along("ironskeep", road_points("ironskeep")[0], land.place(&"ironskeep"))


func _ironskeep() -> void:
	var p := &"ironskeep"
	desk(p, at(p, -8.0, 10.0), -0.6)
	for q: Array in [[-13.0, 6.0], [6.0, 12.0], [10.0, -10.0], [22.0, 2.0]]:
		fire(at(p, q[0], q[1]))
	route.append(_spawns[p].origin)
	camp(&"keep_yard", at(p, 2.0, -4.0), 17.0, [
		[&"penitent", at(p, 6.0, -8.0, 0.1), PI / 2], [&"acolyte", at(p, 0.0, -13.0, 0.1), PI], [&"acolyte", at(p, 13.0, 3.0, 0.1), PI / 2],
		[&"acolyte", at(p, 10.0, 8.0, 0.1), PI / 2], [&"cantor", at(p, 15.0, -9.0, 0.1), PI / 2],
	], func() -> void: Game.say(&"out_yard"))
	note(&"wire", at(p, -12.0, -10.0), 0.9)
	zone(at(p, 0, 0), Vector3(50, 14, 50), func() -> void: Game.say(&"out_ironskeep"))
	_bridge_gate()


var bridge := Vector3(24.0, 0, -774.5)  # where the stone leaves the hill


func _bridge_gate() -> void:
	if wards_left() == 0:
		return
	_veil = Node3D.new()
	_veil.position = land.bridge_at(0.10)
	_veil.rotation.y = land.bridge_yaw()
	add_child(_veil)
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(15.0, 9.0)
	q.material = KitMats.shaft(Color(0.75, 0.05, 0.02), 0.62)
	mi.mesh = q
	mi.position.y = 4.0
	_veil.add_child(mi)
	solid(_veil, Vector3(16.0, 24.0, 0.8), Vector3(0, 6.0, 0))
	var l := lamp(_veil.position + Vector3(0, 3, 0), 5.0, RED, 18.0)
	l.reparent.call_deferred(_veil)
	zone(_veil.position, Vector3(16, 8, 16), func() -> void:
		if wards_left() > 0:
			Game.say(&"out_shut"), false)


func _open_bridge(quiet: bool) -> void:
	if is_instance_valid(_veil):
		if not quiet:
			Sfx.play("light_hum", null, -4.0, 0.6)
		_veil.queue_free()


func _indrel() -> void:
	for t: float in [0.03, 0.2, 0.4, 0.6, 0.8, 0.94]:
		route.append(land.bridge_at(t, 0.1))
	for t: float in [0.3, 0.55, 0.8]:
		for s: float in [-1.0, 1.0]:
			var side := Basis(Vector3.UP, land.bridge_yaw()) * Vector3(s * 3.6, 0, 0)
			fire(land.bridge_at(t) + side, 2.6, 10.0)
	camp(&"bridge_a", land.bridge_at(0.42), 14.0, [[&"acolyte", land.bridge_at(0.46, 0.2), land.bridge_yaw() + PI], [&"acolyte", land.bridge_at(0.48, 0.2), land.bridge_yaw() + PI]])
	camp(&"bridge_b", land.bridge_at(0.74), 15.0, [
		[&"penitent", land.bridge_at(0.78, 0.2), land.bridge_yaw() + PI], [&"cantor", land.bridge_at(0.86, 0.2), land.bridge_yaw() + PI], [&"acolyte", land.bridge_at(0.82, 0.2), land.bridge_yaw() + PI],
	], func() -> void:
		Sfx.play("bell_toll", null, -5.0)
		Game.say(&"out_gate"))
	var g := Node3D.new()
	g.position = land.bridge_at(1.0)
	g.rotation.y = land.bridge_yaw()
	add_child(g)
	for s: float in [-1.0, 1.0]:
		g.add_child(Kit.wall(Vector3(s * 5.4, -1, -1), 6.6, 13.0, 2.4, 0.0, 4 + int(s)))
		g.add_child(Kit.buttress(Vector3(s * 3.0, 0, 0.6), 11.0, 0.0, int(s) + 2))
		g.add_child(Kit.banner(Vector3(s * 5.2, 0, 0.8), 0.0, 3 + int(s)))
		g.add_child(Kit.torch(Vector3(s * 2.6, 2.4, 0.9), PI, false))
		g.add_child(Kit.wall(Vector3(s * 2.6, 0, -6.0), 9.0, 7.0, 1.0, PI / 2, 7))
	g.add_child(Kit.wall(Vector3(0, 5.0, -1), 4.6, 7.0, 2.4, 0.0, 9))
	g.add_child(Kit.pointed_arch(Vector3(0, 0, 0.2), 4.0, 2.8, 0.5, PI, 1))
	g.add_child(Kit.floor_slab(Vector3(0, 0, -5.0), Vector3(6.0, 0.5, 11.0)))
	g.add_child(Kit.wall(Vector3(0, 0, -10.4), 6.0, 7.0, 1.0, 0.0, 3))
	lamp(g.to_global(Vector3(0, 3.0, 2.6)) if g.is_inside_tree() else g.position + Vector3(0, 3, 0), 2.4, FIRE, 13.0)
	var way := Basis(Vector3.UP, land.bridge_yaw())
	zone(g.position + way * Vector3(0, 0, -5.5), Vector3(7, 5, 7), func() -> void: Game.goto_chapter(&"nave"))
	route.append(g.position + way * Vector3(0, 0.1, 1.5))
	route.append(g.position + way * Vector3(0, 0.1, -6.0))


# ---------------------------------------------------------------- the places one may leave out

func _norelis() -> void:
	var p := &"norelis"
	desk(p, at(p, -6.0, 8.0), 0.4)
	fire(at(p, 6.0, 7.0))
	camp(p, at(p, 2.0, -4.0), 15.0, [[&"acolyte", at(p, 4.0, -8.0, 0.1), PI], [&"acolyte", at(p, -5.0, -9.0, 0.1), PI], [&"acolyte", at(p, 10.0, -2.0, 0.1), PI / 2]])
	gift(p, at(p, 3.0, -11.0), "A fourth flask")
	note(&"norelis", at(p, -10.0, -2.0), 0.3)


func _port_dirac() -> void:
	var p := &"port_dirac"
	desk(p, at(p, 7.0, 6.0), 0.0)
	fire(at(p, -5.0, 8.0))
	fire(at(p, 8.0, -8.0))
	camp(p, at(p, 0.0, -4.0), 16.0, [[&"penitent", at(p, 2.0, -9.0, 0.1), PI], [&"acolyte", at(p, -7.0, -7.0, 0.1), PI], [&"acolyte", at(p, -9.0, 2.0, 0.1), -PI / 2]])
	gift(p, at(p, 0.0, -13.0), "Stronger   20 more health")
	note(&"port_dirac", at(p, 11.0, -3.0), -0.3)


func _nomenia() -> void:
	var p := &"nomenia"
	desk(p, at(p, -7.0, 8.0), 0.0)
	fire(at(p, 7.0, 6.0))
	camp(p, at(p, 1.0, -4.0), 15.0, [[&"cantor", at(p, 5.0, -12.0, 0.1), PI], [&"acolyte", at(p, -4.0, -8.0, 0.1), PI], [&"acolyte", at(p, 9.0, -5.0, 0.1), PI]])
	gift(p, at(p, -4.0, -12.0), "A fifth flask")
	note(&"nomenia", at(p, 10.0, 1.0), 0.6)


func _illenwood() -> void:
	var p := &"illenwood"
	desk(p, at(p, 6.0, 7.0), 0.2)
	fire(at(p, -6.0, 6.0), 2.0)
	camp(p, at(p, 0.0, -3.0), 15.0, [[&"penitent", at(p, -3.0, -9.0, 0.1), PI], [&"penitent", at(p, 6.0, -8.0, 0.1), PI], [&"cantor", at(p, 1.0, -13.0, 0.1), PI]])
	gift(p, at(p, 9.0, -11.0), "Stronger   20 more health")
	note(&"illenwood", at(p, -10.0, 0.0), -0.5)


## Those one meets between places: one here, two there, nearer the castle more.
func _wild() -> void:
	for row: Array in [["catacombs", 0.55, 1], ["crossing", 0.6, 1], ["fristown", 0.45, 2], ["north", 0.5, 2], ["ironskeep", 0.45, 3], ["norelis", 0.5, 2], ["port_dirac", 0.35, 2], ["port_dirac", 0.7, 2], ["nomenia", 0.4, 3], ["illenwood", 0.5, 3]]:
		var pts := road_points(row[0])
		var i := int(pts.size() * row[1])
		var rows: Array = []
		for k: int in row[2]:
			var q: Vector3 = pts[i] + Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * (1.0 + k * 1.6)
			rows.append([&"cantor" if k == 2 else &"acolyte", ground(q.x, q.z, 0.1), k * 2.1])
		camp(StringName("%s_%d" % [row[0], int(row[1] * 100)]), pts[i], 13.0, rows)


func _bodies(p: StringName, spots: Array) -> void:
	for d: Array in spots:
		var turn: float = d[0] * 1.7
		var q := at(p, d[0], d[1])
		land._stand(land.kit[["dead_a", "dead_b", "dead_c", "dead_e"][int(absf(turn) * 3.0) % 4]], Transform3D(Basis(Vector3.UP, turn), q), true).visibility_range_end = 120.0
		stain(q, 2.6, 1 + int(absf(turn)) % 3, turn)


# ---------------------------------------------------------------- the swamp

const FLOW := [1, 2, 0, 3]  # the pillars in the order in which the corruption runs through them; the last stands by the swamp
var _stake: Sliceable


func _pillar_done(i: int) -> bool:
	return Game.has_flag(StringName("pillar_%d" % i)) or Game.has_flag(&"serpent_dead") or Game.has_flag(&"ward_basetone")


func _pillar_spot(i: int) -> Vector3:
	var q: Array = land.pillars[i]
	return ground(q[0], q[2])


## Where the bot and the knight stand to reach a pillar: on the side of the town's middle.
func _pillar_route(p: StringName) -> void:
	if Game.has_flag(&"ward_basetone"):
		return
	for i: int in FLOW:
		var t := Taint.new(_pillar_spot(i))
		t.clean = _pillar_done(i)
		pillars.append(t)
		add_child(t)
	var swamp_side := ground(-258.0, 640.0)
	desk(&"swamp", swamp_side, facing(swamp_side, Vector3(land.swamp.x, 0, land.swamp.z)) + PI)
	for k in FLOW.size():
		var i: int = FLOW[k]
		var t := pillars[k]
		var spot := t.position
		haunt.quiet.append([spot, 24.0])
		if k + 1 < FLOW.size():
			t.feed(pillars[k + 1])
		if t.clean:
			continue
		var id := StringName("brood_%d" % i)
		var rows: Array = []
		var kinds: Array = [[&"snake", &"snake", &"wretch"], [&"naga", &"snake", &"snake"], [&"snake", &"naga", &"snake", &"wretch"], [&"naga", &"naga", &"snake", &"snake", &"snake"]][k]
		for n in kinds.size():
			var a := 0.9 + n * TAU / kinds.size() + k
			var q := spot + Vector3(cos(a), 0, sin(a)) * (4.6 + 1.3 * (n % 2))
			rows.append([kinds[n], ground(q.x, q.z, 0.1), facing(q, spot) + PI])
		camp(id, spot, 14.0, rows)
		t.guarded = func() -> bool: return not Game.has_flag(StringName("camp_" + id))
		var u := use(spot, "Cleanse the pillar", t.touch, Vector3(3.6, 3.0, 3.6))
		t.use = u
		t.refused.connect(func(why: StringName) -> void:
			Game.clear_say()
			Game.say(&"pillar_guarded" if why == &"guarded" else &"pillar_fed"))
		t.cleansed.connect(_one_clean.bind(i))
		if k == 3:
			route.append(_spawns[&"swamp"].origin)
		route.append(t)
	zone(at(p, 0, 6.0), Vector3(40, 9, 34), func() -> void:
		if is_instance_valid(_bound) and pillars.any(func(t: Taint) -> bool: return not t.clean):
			after(1.5, func() -> void: Game.say(&"pillars_seen")))
	if not Game.has_flag(&"serpent_dead"):
		route.append(&"serpent_dead")
		route.append(at(p, 14.0, 10.0, 0.1))


func _one_clean(i: int) -> void:
	Game.set_flag(StringName("pillar_%d" % i))
	Game.save_game()
	var left := pillars.filter(func(t: Taint) -> bool: return not t.clean).size()
	Game.clear_say()
	Game.say(StringName("pillar_%d" % (4 - left)))
	Game.objective_changed.emit(goal())
	if left == 0:
		after(4.4, _wake_serpent)


func _swamp() -> void:
	var c := Vector3(land.swamp.x, land.swamp.y, land.swamp.z)
	if Game.has_flag(&"serpent_dead") or Game.has_flag(&"ward_basetone"):
		haunt.bog = false
		if Game.has_flag(&"serpent_dead"):
			_spoils()
		return
	serpent = GutteralSerpent.new()
	serpent.position = c
	add_child(serpent)
	serpent.woke.connect(func() -> void:
		_fights += 1
		Sfx.music("mus_serpent", 0.4)
		after(1.2, func() -> void: Game.say(&"serpent_up"))
		after(5.0, func() -> void:
			Game.say(&"serpent_tail")
			teach("Q   Parry tail and bite as they land        Shift   Dodge them", func() -> bool: return false, 9.0)))
	serpent.spitting.connect(func() -> void:
		if serpent.round_ == 0:
			teach("%s right mouse   Blade mode        Flick the mouse   Cut all the venom in the air" % ("Hold" if Game.settings.get("hold_blade", true) else "Press"), func() -> bool: return serpent.state != &"venom" or serpent._spew == &"", 9.0))
	serpent.choking.connect(func() -> void:
		teach("Its belly is open. Go close and cut it.", func() -> bool: return serpent.state != &"choke" or serpent._closed, 13.0))
	serpent.defeated.connect(func() -> void:
		_fights -= 1
		Game.set_flag(&"serpent_dead")
		Game.save_game()
		haunt.bog = false
		Sfx.music(calm, 5.0)
		Game.say(&"serpent_end")
		_spoils()
		_unbind()
		Game.objective_changed.emit(goal()))
	# whoever comes back to the water after falling to it
	zone(c, Vector3(46, 14, 46), func() -> void:
		if pillars.all(func(t: Taint) -> bool: return t.clean):
			_wake_serpent(), false)


func _wake_serpent() -> void:
	if serpent and serpent.state == &"sleep" and Game.player and not Game.player.dead:
		haunt.bog = false
		serpent.start()


## Black fire holds the stake until what feeds it is dead.
func _bind(pos: Vector3) -> void:
	_bound = Node3D.new()
	add_child(_bound)
	_stake.process_mode = Node.PROCESS_MODE_DISABLED
	_stake.visible = true
	for b: Node in _stake.find_children("*", "CollisionObject3D", true, false):
		b.set_meta(&"was", b.collision_layer)
		b.collision_layer = Layers.mask(Layers.WORLD)
	var rows: Array = []
	for i in 9:
		var a := i * TAU / 9.0
		rows.append([pos.x + cos(a) * 0.6, pos.y - 0.1, pos.z + sin(a) * 0.6, i * 0.111, 1.5 + 0.5 * (i % 3)])
	var mi := land._many(_card(), Atarax._material("black_fire"), rows)
	mi.reparent.call_deferred(_bound)
	zone(pos, Vector3(5, 4, 5), func() -> void:
		if is_instance_valid(_bound):
			Game.say(&"pillar_fed" if pillars.is_empty() else &"pillars_seen"))


func _unbind() -> void:
	if not is_instance_valid(_bound):
		return
	_bound.queue_free()
	_stake.process_mode = Node.PROCESS_MODE_INHERIT
	for b: Node in _stake.find_children("*", "CollisionObject3D", true, false):
		if b.has_meta(&"was"):
			b.collision_layer = b.get_meta(&"was")


static func _card() -> QuadMesh:
	var q := QuadMesh.new()
	q.center_offset = Vector3(0, 0.5, 0)
	return q


## What the serpent leaves: three things on the shore, kept for good.
func _spoils() -> void:
	var c := Vector3(land.swamp.x, 0, land.swamp.z)
	var from := c + ((Vector3(-258.0, 0, 640.0) - c).normalized()) * 12.5
	if is_instance_valid(Game.player) and serpent:
		var d := (Game.player.global_position - c) * Vector3(1, 0, 1)
		from = c + d.normalized() * 11.5
	for i in Game.SPOILS.size():
		var row: Array = Game.SPOILS[i]
		var flag := StringName("item_" + row[0])
		if Game.has_flag(flag):
			continue
		var pos := from + (from - c).normalized().cross(Vector3.UP) * (i - 1) * 2.1
		pos.y = maxf(land.surface_at(pos.x, pos.z), land.swamp.y) + 0.12
		var thing := Spoils.make(row[0])
		thing.position = pos + Vector3(0, 0.25, 0)
		add_child(thing)
		var glow := lamp(pos + Vector3(0, 0.9, 0), 2.2, Color(1.0, 0.80, 0.48), 4.0)
		var u := use(pos, "Take the " + String(row[1]).to_lower(), Callable(), Vector3(1.6, 1.8, 1.6))
		u.act = func() -> void:
			Game.set_flag(flag)
			Game.save_game()
			Sfx.play("absolution", null, -10.0, 1.3)
			teach("%s.   %s" % [row[1], row[2]], func() -> bool: return false, 6.0)
			thing.queue_free()
			glow.queue_free()
			u.queue_free()


func _loop_at(sound: String, reach: float) -> AudioStreamPlayer3D:
	var s := AudioStreamPlayer3D.new()
	s.stream = Sfx._resolve(sound)
	Sfx._enable_loop(s.stream)
	s.unit_size = 3.0
	s.max_distance = reach
	s.bus = Sfx.BUS_SFX
	s.position = Vector3(0, -50, 0)
	add_child(s)
	s.play()
	return s


## The nearest black fires throw a cold light, hum, and hurt whoever stands in them. The nearest swarm is heard.
func _black_fires(p: Node3D) -> void:
	var at_ := p.global_position
	var near: Array = []
	for f: Array in land.fires:
		var dx: float = f[0] - at_.x
		var dz: float = f[2] - at_.z
		if absf(dx) < 45.0 and absf(dz) < 45.0:
			near.append([dx * dx + dz * dz, f])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in _cold.size():
		var l := _cold[i]
		if i >= near.size():
			l.light_energy = 0.0
			continue
		var f: Array = near[i][1]
		var spot := Vector3(f[0], f[1] + 0.9 * f[3], f[2])
		if not l.position.is_equal_approx(spot):
			l.position = spot
			l.light_energy = 0.0
		l.omni_range = 5.0 + 3.0 * f[3]
		l.light_energy = lerpf(l.light_energy, 0.75 * f[3] * randf_range(0.8, 1.2), 0.4)
	_scorch -= 0.2
	if not near.is_empty():
		var f: Array = near[0][1]
		_hum.position = Vector3(f[0], f[1] + 1.0, f[2])
		if _scorch <= 0.0 and near[0][0] < f[3] * f[3] * 0.30 and absf(at_.y - f[1]) < 1.6:
			_scorch = 0.6
			var hit := HitInfo.new()
			hit.damage = 5.0
			hit.kind = &"bolt"
			hit.parryable = false
			p.take_hit(hit)
	var best := 144.0
	for s: Array in land.swarms:
		var d := (s[0] - at_.x) * (s[0] - at_.x) + (s[2] - at_.z) * (s[2] - at_.z) as float
		if d < best:
			best = d
			_buzz.position = Vector3(s[0], s[1] + 0.6, s[2])


# ---------------------------------------------------------------- while it is played

func _physics_process(delta: float) -> void:
	super(delta)
	var p := Game.player
	if not is_instance_valid(p):
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.2
		_look_round(p)


func _process(delta: float) -> void:
	var p := Game.player
	if is_instance_valid(p):
		var out := 0.0 if _indoors > 0.5 else 1.0
		_rain.amount = move_toward(_rain.amount, out * 0.62 * smoothstep(0.30, 0.95, _sky.x), delta * 0.7)
		_ash.amount = move_toward(_ash.amount, out * smoothstep(0.35, 0.9, _sky.z), delta * 0.5)
		_storm(delta)
	_spare(delta)


## The houses nearest the knight have a light left burning. Six lights serve all of them.
func _light_rooms(eye: Vector3) -> void:
	var near: Array = []
	for i in land.buildings.size():
		var b := land.buildings[i]
		if b.open != null and b.piece != "crypt" and i % 5 != 3:
			var d: float = eye.distance_to(b.spot)
			if d < 58.0:
				near.append([d, i])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in _candles.size():
		var c := _candles[i]
		if i >= near.size():
			c.light_energy = 0.0
			continue
		var b := land.buildings[near[i][1]]
		var at_: Vector3 = (b.at as Transform3D) * (Vector3(-3.0, 3.4, 0) if b.piece == "chapel" else Vector3(0.6, 1.9, 0.2))
		var full := 3.6 * (1.0 - smoothstep(34.0, 56.0, near[i][0]))
		c.omni_range = 17.0 if b.piece == "chapel" else 10.0
		if not c.position.is_equal_approx(at_):
			c.position = at_
			c.light_energy = 0.0
		c.light_energy = lerpf(c.light_energy, full * randf_range(0.86, 1.1), 0.35)


func _look_round(p: Node3D) -> void:
	_light_rooms(p.global_position)
	_black_fires(p)
	var at_ := p.global_position
	for c in camps:
		_mind(c, at_)
	var now: StringName = &""
	for id: String in land.places:
		var pl: Dictionary = land.places[id]
		if id != "indrel" and Vector2(at_.x - pl.at[0], at_.z - pl.at[2]).length() < float(pl.radius) * 0.62:
			now = StringName(id)
	if now != here:
		here = now
		if here != &"" and Time.get_ticks_msec() - int(_seen_at.get(here, -200000)) > 150000:
			Game.place_entered.emit(str(land.places[String(here)].name))
			Game.set_flag(StringName("been_" + here))
		if here != &"":
			_seen_at[here] = Time.get_ticks_msec()
	# underfoot, overhead, all round
	_indoors = 1.0 if land.roof_over(at_) else 0.0
	var g := land.ground_at(at_.x, at_.z)
	var up := at_.y - land.height_at(at_.x, at_.z)
	p.step_kind = "water" if land.depth_at(at_.x, at_.z) > 0.03 and up < 1.0 else "wood" if _indoors > 0.5 and up < 1.5 and here != &"catacombs" else "stone" if up > 1.0 or _indoors > 0.5 else "ash" if g.r > 0.35 else "grass"
	var shore := clampf(1.0 - (at_.y - 4.0) / 60.0, 0.0, 1.0) * clampf(1.0 - land.to_sea(at_) / 420.0, 0.0, 1.0)
	var quiet := -9.0 if _indoors > 0.5 else 0.0
	for row: Array in [["amb_heath", lerpf(0.35, 1.0, clampf(at_.y / 190.0, 0.0, 1.0))], ["amb_sea", shore], ["amb_woods", g.g], ["amb_rain", 0.42 * smoothstep(0.30, 0.95, _sky.x)], ["amb_red", 1.1 * smoothstep(0.35, 0.95, _sky.z)], ["amb_rot", 0.85], ["amb_swamp", 1.3 * (1.0 - smoothstep(60.0, 150.0, Vector2(at_.x - land.swamp.x, at_.z - land.swamp.z).length()))]]:
		var b: AudioStreamPlayer = _beds.get(row[0])
		if b:
			b.volume_db = lerpf(b.volume_db, linear_to_db(maxf(row[1], 0.001)) - 6.0 + quiet, 0.12)
	# the map ends in haze; whoever walks into it is turned about
	var far := maxf(absf(at_.x), absf(at_.z))
	_under_sky(at_)
	if _sky.y > 0.6 and not Game.has_flag(&"sky_orange"):
		Game.set_flag(&"sky_orange")
		Game.say(&"sky_orange")
	elif _sky.z > 0.7 and not Game.has_flag(&"sky_red"):
		Game.set_flag(&"sky_red")
		Game.say(&"sky_red")
	if far > EDGE + 6.0:
		Game.say(&"out_edge")
		p.yaw = facing(at_, Vector3.ZERO)
		p.velocity = Vector3.ZERO
		p.global_position = ground(clampf(at_.x, -EDGE + 14.0, EDGE - 14.0), clampf(at_.z, -EDGE + 14.0, EDGE - 14.0), 0.1)
		p.reset_physics_interpolation()
	if at_.y < -1.3 and not _falling:
		_falling = true
		Game.player_died.emit()
		after(1.2, Game.respawn)


func _zone_at(x: float, z: float) -> Vector3:
	var n := _zones.get_width()
	var u := (Vector2(x, z) / 5120.0 + Vector2(0.5, 0.5)) * n - Vector2(0.5, 0.5)
	var a := Vector2i(u.floor()).clampi(0, n - 2)
	var f := (u - Vector2(a)).clampf(0.0, 1.0)
	var px := func(i: int, j: int) -> Vector3:
		var c := _zones.get_pixel(a.x + i, a.y + j)
		return Vector3(c.r, c.g, c.b)
	var v: Vector3 = (px.call(0, 0) as Vector3).lerp(px.call(1, 0), f.x).lerp((px.call(0, 1) as Vector3).lerp(px.call(1, 1), f.x), f.y)
	return v / maxf(v.x + v.y + v.z, 0.001)


## Rain, light and haze as the owner's sky map has them for this place.
func _under_sky(at_: Vector3) -> void:
	_sky = _zone_at(at_.x, at_.z)
	var l := Atmosphere.land_light()
	var ahead := _zone_at(at_.x + l.x * 900.0, at_.z + l.z * 900.0)
	var far := maxf(absf(at_.x), absf(at_.z))
	var reach := lerpf(lerpf(2500.0, 1500.0, _sky.x), 60.0, smoothstep(EDGE - 320.0, EDGE, far))
	Atmosphere.under(_air, _sky, ahead, Vector2(at_.x, at_.z), reach, _bolt)
	var wet := lerpf(0.10, 0.62, smoothstep(0.2, 0.9, _sky.x))
	if land and under and absf(wet - _wet) > 0.01:
		_wet = wet
		land.soak(wet)
		under.soak(wet)


## Lightning, only where it rains.
func _storm(delta: float) -> void:
	_next_bolt -= delta
	if _next_bolt < 0.0:
		_next_bolt = randf_range(24.0, 60.0)
		if _sky.x > 0.7:
			_bolt = randf_range(0.5, 1.0)
			after(randf_range(1.2, 3.4), func() -> void: Sfx.play("thunder", null, randf_range(-15.0, -8.0), randf_range(0.8, 1.05)))
	if _bolt > 0.0:
		_bolt = maxf(_bolt - delta * (1.2 if randf() < 0.8 else -4.0), 0.0)
		_under_sky(Game.player.global_position)


func _mind(c: Dictionary, at_: Vector3) -> void:
	if Game.has_flag(StringName("camp_" + c.id)):
		return
	var d := at_.distance_to(c.at)
	if not c.there:
		if d < CAMP_NEAR and not _spawning:
			c.there = true
			_raise(c)
		return
	if d > CAMP_FAR and not c.loud:
		for e: Variant in c.who:
			if is_instance_valid(e):
				e.queue_free()
		c.who.clear()
		c.dead = 0
		c.there = false
		return
	for i in c.who.size():
		var e: Variant = c.who[i]
		if not is_instance_valid(e) or not (e as EnemyBase).alive():
			continue
		var gap: float = e.global_position.distance_to(at_)
		var home: Vector3 = c.rows[i][1]
		if e.process_mode == Node.PROCESS_MODE_DISABLED:
			if gap < AWAKE:
				e.process_mode = Node.PROCESS_MODE_INHERIT
		elif gap > AWAKE + 15.0 and home.distance_to(at_) > AWAKE + 15.0:
			e.global_position = home  # they give up and go back to their post
			e.rotation.y = c.rows[i][2]
			e._enter(&"idle")
			e.reset_physics_interpolation()
			e.process_mode = Node.PROCESS_MODE_DISABLED
			_hush(c)
		if d < c.wide and e.state == &"idle":
			e.alert_now()
		if e.state != &"idle":
			_rouse(c)


func _raise(c: Dictionary) -> void:
	_spawning = true
	for row: Array in c.rows:
		var e := EnemyBase.spawn(row[0], self, row[1], row[2], row[3] if row.size() > 3 else &"")
		e.process_mode = Node.PROCESS_MODE_DISABLED
		c.who.append(e)
		e.died.connect(func(_how: StringName) -> void:
			c.dead += 1
			if c.dead >= c.rows.size():
				Game.set_flag(StringName("camp_" + c.id))
				_hush(c)
				if c.done.is_valid():
					c.done.call())
		if _running:
			await get_tree().create_timer(0.15).timeout
	_spawning = false


func _rouse(c: Dictionary) -> void:
	if not c.loud:
		c.loud = true
		_fights += 1
		Sfx.music("mus_combat", 0.8)


func _hush(c: Dictionary) -> void:
	if c.loud:
		c.loud = false
		_fights -= 1
		if _fights <= 0:
			Sfx.music(calm, 3.0)


## Gives up a little of the near view when the graphics card can't keep up, and takes it back when it can.
func _spare(delta: float) -> void:
	_gpu = lerpf(_gpu, RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), 0.05)
	_tune -= delta
	if _tune > 0.0 or DisplayServer.get_name() == "headless" or _gpu <= 0.0:
		return
	_tune = 0.4
	var q := int(Game.settings.get("quality", 1))
	var most: float = [0.7, 1.0, 1.15][q]
	var want := land.detail
	if _gpu > 15.2:
		want -= 0.02
	elif _gpu < 12.8:
		want += 0.02
	want = clampf(want, 0.45, most)
	if not is_equal_approx(want, land.detail):
		land.detail = want
		under.thick = clampf(remap(want, 0.45, 1.0, 0.35, 1.0), 0.35, 1.0)
