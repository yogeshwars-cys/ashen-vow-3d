## The wagon from the ride, seen from outside: it rolls away along a line on the map and is gone in the haze.
class_name Carriage
extends Node3D

var wagon: Wagon
var line: Array[Vector3] = []
var gone := 0.0
var speed := 0.0
var _horse: Node3D
var _legs: Array = []
var _gait := 0.0
var _creak := 1.0
var _long := 0.0


func _init(along: Array[Vector3]) -> void:
	line = along
	for i in line.size() - 1:
		_long += line[i].distance_to(line[i + 1])


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	wagon = Wagon.new()
	wagon.position.y = Wagon.DROP
	add_child(wagon)
	wagon.speed = 0.0
	var soldier := Figure.make("soldier")
	soldier.position = Vector3(Wagon.HALF - 0.36, 0, 0.06)
	soldier.rotation.y = PI / 2
	wagon.bed.add_child(soldier)
	var driver := Figure.make("driver")
	driver.position = Vector3(0.34, 0.24, -Wagon.LONG - 0.34)
	wagon.bed.add_child(driver)
	_horse = Figure.make("horse")
	_horse.position = Vector3(0, 0, -Wagon.LONG - 2.75)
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
	_put()


func _at(d: float) -> Vector3:
	for i in line.size() - 1:
		var l := line[i].distance_to(line[i + 1])
		if d <= l or i == line.size() - 2:
			return line[i].lerp(line[i + 1], d / l)
		d -= l
	return line[-1]


func _put() -> void:
	var a := _at(gone)
	var b := _at(gone + 4.5)
	look_at_from_position(a, b)


func _process(delta: float) -> void:
	speed = move_toward(speed, 1.9, delta * 0.5)
	wagon.speed = speed
	gone += speed * delta
	if gone > _long - 6.0:
		queue_free()
		return
	_put()
	_gait += delta * speed / 1.5
	_creak -= delta
	if _creak <= 0.0:
		_creak = randf_range(1.6, 4.0)
		Sfx.play(["wagon_creak", "wagon_jolt"].pick_random(), global_position + Vector3(0, 1, 0), -7.0, randf_range(0.85, 1.1))
	var step := fposmod(_gait / 1.22, 1.0)
	for l: Array in _legs:
		var t := fposmod(step + l[1], 1.0)
		l[0].rotation.x = lerpf(0.36, -0.36, t / 0.62) if t < 0.62 else lerpf(-0.36, 0.36, smoothstep(0.0, 1.0, (t - 0.62) / 0.38))
		l[0].position.y = 1.0 + (0.0 if t < 0.62 else sin((t - 0.62) / 0.38 * PI) * 0.09)
