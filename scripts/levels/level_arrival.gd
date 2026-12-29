## The opening: a silent ride under a cliff, one question the knight can't answer, and then Atarax.
## The sky goes from orange grey to red grey as the rain comes; where the cliff ends, Castle Indrel is there.
## The knight stays seated. The land moves; the wagon does not.
extends LevelBase

const EYES := Vector3(-0.66, 1.17, 0.12)
const LEAN := Vector3(0.96, 1.14, -1.13)  # at the open side, between two hoops
const VISTA := 0.44  # where he looks: left of straight across, over the whole land

var wagon: Wagon
var land: PassingLand
var soldier: Figure
var beats: Tween
var clock := 0.0
var _black: ColorRect
var _horse: Node3D
var _air: Node3D
var _rain: Rain
var _rain_sound: AudioStreamPlayer
var atarax: Atarax
var clearing := 0.0  # how far the haze has drawn back
var flash := 0.0  # lightning
var _origin: Vector3
var _ahead: Vector2
var gloom := 0.0  # how far the sky has turned
var shower := 0.0  # how hard it rains
var _gait := 0.0
var _legs: Array = []
var _seat: Node3D
var _guide: Tween
var _bump := 3.0
var _creak := 5.0
var _snort := 13.0
var _hold := 0.0
var _asked := false
var _leaving := false
var _still := 0.0  # loudness of the road when nobody speaks


func build() -> void:
	calm = "amb_wagon"
	_air = Atmosphere.make(&"road")
	add_child(_air)
	land = PassingLand.new()
	land.position.y = -Wagon.DROP
	add_child(land)
	land.add_cliff()
	_rain = Rain.new()
	add_child(_rain)
	_rain_sound = Sfx.loop("amb_rain", -60.0)
	wagon = Wagon.new()
	add_child(wagon)
	solid(self, Vector3(3, 0.4, 4), Vector3(0, -0.2, 0))
	_people()
	_atarax()
	_helmets()
	_curtain()
	start_at(Vector3(EYES.x, 0, EYES.z), 0.0)
	_ride.call_deferred()


func _people() -> void:
	soldier = Figure.make("soldier")
	soldier.position = Vector3(Wagon.HALF - 0.36, 0, 0.06)
	soldier.rotation.y = PI / 2
	wagon.bed.add_child(soldier)
	var me := Figure.make("knight")
	me.position = Vector3(-Wagon.HALF + 0.34, 0, EYES.z)
	me.rotation.y = -PI / 2
	wagon.bed.add_child(me)
	# the sword stands between his boots
	var sword := Assets.model("sword_penitent")
	sword.transform = Transform3D(Basis(Vector3(1, 0, 0), -0.20) * Basis(Vector3(0, 0, 1), 0.16) * Basis(Vector3.UP, 0.2) * Basis(Vector3.RIGHT, PI), Vector3(-0.42, 0.86, EYES.z + 0.36))
	wagon.bed.add_child(sword)
	_seat = Node3D.new()
	_seat.position = EYES
	_seat.rotation.y = -PI / 2
	wagon.bed.add_child(_seat)
	var driver := Figure.make("driver")
	driver.position = Vector3(0.34, 0.24, -Wagon.LONG - 0.34)
	wagon.bed.add_child(driver)
	_horse = Figure.make("horse")
	_horse.position = Vector3(0, -Wagon.DROP, -Wagon.LONG - 2.75)
	add_child(_horse)
	for n in ["LegF", "LegB"]:
		var leg: Node3D = _horse.find_child(n, true, false)
		var z := -0.52 if n == "LegF" else 0.60
		for s: float in [-1.0, 1.0]:
			var l: Node3D = leg if s < 0 else leg.duplicate()
			if s > 0:
				leg.get_parent().add_child(l)
			l.position = Vector3(s * 0.17, 1.0, z)
			_legs.append([l, (0.0 if n == "LegB" else 0.25) + (0.5 if s > 0 else 0.0)])
	var reins := MeshForge.new()
	reins.color = Color(0.12, 0.08, 0.06)
	for s: float in [-1.0, 1.0]:
		var a := Vector3(0.34 + s * 0.07, 0.94, -Wagon.LONG - 0.86)
		var b := Vector3(s * 0.12, 0.62, -Wagon.LONG - 4.0)
		var last := a
		for i in range(1, 13):
			var t := i / 12.0
			var p := a.lerp(b, t) - Vector3(0, sin(t * PI) * 0.12, 0)
			reins.add_cylinder(last, p, 0.007, 0.007, 4)
			last = p
	var mi := MeshInstance3D.new()
	mi.mesh = reins.commit(Wagon.wood())
	add_child(mi)


## The whole of Atarax, where the map says it is. It slides past with the road.
func _atarax() -> void:
	atarax = Atarax.new()
	add_child(atarax)
	var r := atarax.ride
	var turn := deg_to_rad(r.heading)
	_ahead = Vector2(sin(turn), -cos(turn))
	_origin = Vector3(r.origin[0], r.lip, r.origin[1])
	atarax.land.set_shader_parameter("bare", Vector4(_origin.x, _origin.z, _ahead.x, _ahead.y))


## The sky turns, the rain comes down and the haze draws back, each 0..1.
func _weather() -> void:
	# near the cliff the haze is close; where the rock ends the land lies open
	Atmosphere.weather(_air, gloom, lerpf(120.0, 2700.0, clearing * clearing), flash)
	var low := (Atmosphere.ROAD.low[0] as Color).lerp(Atmosphere.ROAD.low[1], gloom)
	RenderingServer.global_shader_parameter_set(&"mist_shape", Vector4(-Wagon.DROP - 62.0, 22.0, 1.0, 0.0))
	atarax.stand_at(_origin + Vector3(_ahead.x, 0, _ahead.y) * land.gone, _ahead, Vector3(0, -Wagon.DROP, 0))
	atarax.land.set_shader_parameter("bare_size", Vector4(-PassingLand.REACH, 58.0, maxf(land.gone - 144.0, -86.0), 200.0))
	atarax.soak(shower)
	atarax.castle.set_shader_parameter("sky_light", Vector3(low.r, low.g, low.b))
	_rain.amount = shower
	_rain.gone = land.gone
	_rain.tint = low.lightened(0.22)
	_rain_sound.volume_db = lerpf(-32.0, 2.0, pow(shower, 0.5)) if shower > 0.001 else -80.0
	land.road.set_shader_parameter("rain", shower)
	land.rock.set_shader_parameter("wet", shower)
	land.soil.set_shader_parameter("wet", shower)


## Lightning far behind the castle, and its thunder after `later` seconds.
func _lightning(strength: float, later: float, volume: float, pitch: float) -> void:
	var tw := create_tween()
	for step: Array in [[strength, 0.05], [0.15, 0.09], [strength * 0.8, 0.05], [0.25, 0.16], [strength * 0.45, 0.05], [0.0, 0.7]]:
		tw.tween_property(self, "flash", step[0], step[1])
	after(later, func() -> void: Sfx.play("thunder", null, volume, pitch))


func _exit_tree() -> void:
	if is_instance_valid(_rain_sound):
		_rain_sound.queue_free()


## Helnian helmets on stakes, all facing the way back. Nobody mentions them.
func _helmets() -> void:
	var steel := Wagon.iron()
	var bark := PassingLand._bark()
	for i in 9:
		var n := Node3D.new()
		var f := MeshForge.new()
		f.color = Color(0.4, 0.36, 0.33)
		var tall := 1.25 + MeshForge.hash01(i * 3) * 0.5
		var tip := Vector3((MeshForge.hash01(i) - 0.5) * 0.3, tall, (MeshForge.hash01(i * 7) - 0.5) * 0.3)
		f.add_cylinder(Vector3(0, -0.3, 0), tip, 0.045, 0.030, 7, 0.1, i)
		var a := MeshInstance3D.new()
		a.mesh = f.commit(bark)
		n.add_child(a)
		var h := MeshForge.new()
		h.color = Color(0.62, 0.60, 0.58)
		h.add_lathe(PackedVector2Array([Vector2(0.002, 0.115), Vector2(0.05, 0.105), Vector2(0.092, 0.070), Vector2(0.108, 0.020), Vector2(0.110, 0.0), Vector2(0.185, -0.035), Vector2(0.182, -0.042), Vector2(0.10, -0.012)]), 20)
		var b := MeshInstance3D.new()
		b.mesh = h.commit(steel)
		b.position = tip - Vector3(0, 0.02, 0)
		b.rotation = Vector3(0.25 * MeshForge.hash01(i * 5), 0, 0.3 * (MeshForge.hash01(i * 11) - 0.5))
		n.add_child(b)
		n.set_meta(&"ahead", 47.0 + i * 1.9 + MeshForge.hash01(i * 13))
		n.set_meta(&"side", 6.0 + MeshForge.hash01(i * 17) * 0.9)
		_stakes.append(n)


var _stakes: Array[Node3D] = []
var _mouths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/vo_ride.json"))


func _curtain() -> void:
	var c := CanvasLayer.new()
	c.layer = 5  # under the subtitles
	add_child(c)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(_black)
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


# ---------------------------------------------------------------- the scene

func _ride() -> void:
	while Game.player == null:
		await get_tree().process_frame
	if not is_inside_tree():
		return
	for n in _stakes:
		land.pass_by(n, n.get_meta(&"ahead"), n.get_meta(&"side"))
	var p := Game.player
	p.lock(true)
	p.camera.far = 24000.0
	p.view.visible = false
	p.seat = _seat
	p.seat_zoom = 0.76
	p.yaw = 1.02  # up the road, past the driver
	p.pitch = 0.05
	p.seat_free = false
	soldier.rest(-24, 10, Vector2(-8, 0))
	beats = create_tween()
	var at := func(gap: float, act: Callable) -> void:
		beats.tween_interval(gap)
		beats.tween_callback(act)
	# sound first, then a slow light
	at.call(2.6, func() -> void: create_tween().tween_property(_black, "color:a", 0.0, 5.5).set_trans(Tween.TRANS_SINE))
	at.call(5.0, func() -> void: _face(Vector2(0.05, -0.02), 5.2))
	at.call(2.8, func() -> void: soldier.rest(-6, -38, Vector2(0, -10)))
	at.call(3.4, func() -> void: soldier.watch(_eyes()))
	at.call(1.8, func() -> void: soldier.rest(-20, 4, Vector2(-6, 0)))
	at.call(3.6, func() -> void: soldier.watch(_eyes(), 0.55))
	at.call(1.7, func() -> void: _speak(&"sure"))
	# the nod
	at.call(5.0, _nod)
	at.call(3.2, func() -> void: soldier.rest(-19, 14, Vector2(-9, 4)))
	at.call(1.8, func() -> void: _speak(&"none"))
	at.call(1.4, func() -> void: soldier.watch(_eyes(), 0.6))
	at.call(3.3, func() -> void: soldier.rest(-4, -50, Vector2(0, -12)))
	at.call(1.3, func() -> void: _speak(&"piece"))
	# nobody says anything; the helmets go by
	at.call(5.0, func() -> void: Sfx.play("crow", Vector3(11, 3, -9), -10.0, 0.8))
	at.call(4.2, func() -> void: soldier.rest(-23, 0, Vector2(-8, 0)))
	at.call(1.8, func() -> void: soldier.watch(_eyes(), 0.6))
	at.call(1.3, func() -> void: _speak(&"name"))
	# the knight looks at him
	at.call(3.9, func() -> void: _face(_toward(soldier.head.global_position + Vector3(0, 0.14, 0)), 1.5))
	at.call(1.9, func() -> void:
		Game.say(&"ride_pause")
		Sfx.duck(-7.0, 0.4)  # and stays low until he has answered
		Sfx.voice("vo_ride_breath", null, 0.0))
	at.call(3.3, func() -> void: _speak(&"nameless", false))
	at.call(2.6, func() -> void: soldier.rest(-9, 0, Vector2(-4, 0)))
	# the cliff ends
	at.call(1.4, func() -> void:
		soldier.rest(-4, -56, Vector2(2, -16))
		_look_out(4.6))
	at.call(3.4, func() -> void: _lightning(1.0, 1.7, -7.0, 0.92))
	at.call(2.6, _halt)
	at.call(5.6, func() -> void: _speak(&"here"))
	at.call(2.2, func() -> void: _sit_back(2.2))
	at.call(0.6, func() -> void: soldier.watch(_seat.get_parent().to_global(EYES.lerp(LEAN, 0.12)), 1.0))
	at.call(2.6, func() -> void: _speak(&"luck"))
	at.call(3.4, func() -> void: _speak(&"debt"))
	at.call(2.6, func() -> void: soldier.rest(-26, 0, Vector2(-14, 0)))  # he bows his head
	at.call(2.4, _leave)
	# the weather has a clock of its own
	var sky := create_tween().set_parallel()
	sky.tween_property(self, "gloom", 1.0, 34.0).set_delay(31.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	sky.tween_property(self, "shower", 0.12, 7.0).set_delay(38.0)
	sky.tween_property(self, "shower", 1.0, 20.0).set_delay(45.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	sky.tween_property(self, "clearing", 1.0, 13.0).set_delay(58.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	sky.tween_callback(func() -> void: _lightning(0.35, 1.4, -13.0, 1.0)).set_delay(38.1)


## The knight leans toward the open side and looks for the castle.
func _look_out(seconds: float) -> void:
	_face(Vector2(VISTA, 0.035), seconds)
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_seat, "position", LEAN, seconds)
	tw.tween_property(Game.player, "seat_zoom", 0.70, seconds * 1.7)


func _sit_back(seconds: float) -> void:
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_seat, "position", EYES.lerp(LEAN, 0.12), seconds)
	tw.tween_property(Game.player, "seat_zoom", 0.72, seconds)
	_face(Vector2(0.20, 0.03), seconds)


## The wagon rolls to a stop and only the rain goes on.
func _halt() -> void:
	var tw := create_tween()
	tw.tween_property(wagon, "speed", 0.0, 4.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_callback(func() -> void:
		_still = -60.0
		Sfx.duck(_still, 2.2)).set_delay(2.6)
	tw.tween_callback(func() -> void:
		wagon.jolt(0.8)
		Sfx.play("wagon_jolt", null, -12.0, 0.9)
		Sfx.play("wagon_creak", null, -10.0, 0.85))
	tw.tween_interval(1.0)
	tw.tween_callback(func() -> void: Sfx.play("horse_snort", _horse.global_position + Vector3(0, 1.4, 0), -5.0, 0.9))


func _eyes() -> Vector3:
	return _seat.global_position


## Plays a recorded line with its subtitle; his mouth follows the recording.
func _speak(line: StringName, his := true) -> void:
	Game.say(StringName("ride_" + line))
	Sfx.duck(minf(_still, -7.0), 0.4)
	Sfx.voice("vo_ride_" + line, soldier.head if his else null, 1.0)
	if his:
		soldier.say(_mouths.get(String(line), []))
	after(_mouths.get(String(line), []).size() / 50.0 + 0.5, func() -> void: Sfx.duck(_still, 1.6))


## Where the eyes must turn, measured from the seat, to look at a point.
func _toward(point: Vector3) -> Vector2:
	var d := _seat.global_basis.inverse() * (point - _seat.global_position)
	return Vector2(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))


## Turns the knight's head for him, then gives it back unless `keep`.
func _face(to: Vector2, seconds: float) -> void:
	var p := Game.player
	if not is_instance_valid(p):
		return
	p.seat_free = false
	if _guide:
		_guide.kill()
	_guide = create_tween().set_parallel()
	_guide.tween_property(p, "yaw", to.x, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_guide.tween_property(p, "pitch", to.y, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if beats.is_running() and clock < 20.0:
		_guide.chain().tween_callback(func() -> void: p.seat_free = true)


func _nod() -> void:
	var p := Game.player
	var face := _toward(soldier.head.global_position + Vector3(0, 0.14, 0))
	_face(face, 0.7)
	_guide.chain().tween_callback(func() -> void: Sfx.play("armour_shift", null, -15.0))
	for d: Array in [[-0.21, 0.42], [0.02, 0.40], [-0.10, 0.34], [0.0, 0.46]]:
		_guide.chain().tween_property(p, "pitch", face.y + d[0], d[1]).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_guide.chain().tween_callback(func() -> void: p.seat_free = true)


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	beats.kill()
	Game.clear_say()
	Game.prompt.emit("")
	var tw := create_tween()
	tw.tween_property(_black, "color:a", 1.0, 3.6 if _hold < 1.0 else 0.8).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(1.8 if _hold < 1.0 else 0.1)
	tw.tween_callback(func() -> void: Game.goto_chapter(&"outskirts"))


func _unhandled_input(event: InputEvent) -> void:
	if (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) and event.pressed and not _asked and clock > 1.0:
		_asked = true
		teach("Hold E   Skip", func() -> bool: return false, 3.0)


func _process(delta: float) -> void:
	clock += delta
	land.travel(wagon.speed * delta)
	_weather()
	var going := wagon.speed / 1.5
	_gait += delta * going
	_hold = _hold + delta if Input.is_action_pressed(&"interact") else 0.0
	if _hold > 1.0 and not _leaving and is_instance_valid(Game.player):
		_leave()
	_bump -= delta * going
	if _bump <= 0.0:
		_bump = randf_range(2.6, 6.5)
		var size := randf_range(0.35, 1.0)
		wagon.jolt(size)
		Sfx.play("wagon_jolt", null, lerpf(-20.0, -10.0, size), randf_range(0.9, 1.1))
	_creak -= delta * going
	if _creak <= 0.0:
		_creak = randf_range(2.2, 7.0)
		Sfx.play("wagon_creak", Vector3(randf_range(-1, 1), 0.2, randf_range(-1.5, 1.5)), randf_range(-19.0, -12.0), randf_range(0.85, 1.12))
	_snort -= delta
	if _snort <= 0.0:
		_snort = randf_range(14.0, 26.0)
		Sfx.play("horse_snort", _horse.global_position + Vector3(0, 1.4, 0), -7.0, randf_range(0.85, 1.0))
	var step := fposmod(_gait / 1.22, 1.0)
	for l: Array in _legs:
		var t := fposmod(step + l[1], 1.0)
		var swing := smoothstep(0.0, 0.5, going)
		l[0].rotation.x = swing * (lerpf(0.36, -0.36, t / 0.62) if t < 0.62 else lerpf(-0.36, 0.36, smoothstep(0.0, 1.0, (t - 0.62) / 0.38)))
		l[0].position.y = 1.0 + swing * (0.0 if t < 0.62 else sin((t - 0.62) / 0.38 * PI) * 0.09)
	_horse.position.y = -Wagon.DROP + sin(step * TAU * 2.0) * 0.014
	_horse.rotation.x = sin(step * TAU * 2.0 + 0.8) * 0.012
