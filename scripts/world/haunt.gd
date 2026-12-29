## The dead that walk Atarax. The land is cut into squares, each with its own few, always the same ones; they are raised as the
## knight comes near and put away behind him. Those he has put down stay down until he leaves the chapter.
class_name Haunt
extends Node3D

const CELL := 44.0
const NEAR := 92.0
const FAR := 125.0
const AWAKE := 60.0
const MOST := 13

var land: Atarax
var quiet: Array = []  # [place, metres] where nothing walks: desks, and whatever the story keeps for itself
var bog := true  # the swamp still has its snakes
var _cells := {}  # Vector2i: Array of bodies
var _down := {}
var _queue: Array = []
var _tick := 0.0


func _init(on: Atarax) -> void:
	land = on


## Who lives in a square: [kind, mood, place, yaw]
func who(cell: Vector2i) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(cell) + 71
	var mid := Vector3((cell.x + 0.5) * CELL, 0, (cell.y + 0.5) * CELL)
	var s: Dictionary = land.swamp
	var wet := Vector2(mid.x - s.x, mid.z - s.z).length()
	var many := 0
	var town := false
	for id: String in land.places:
		var p: Dictionary = land.places[id]
		if id != "indrel" and Vector2(mid.x - p.at[0], mid.z - p.at[2]).length() < float(p.radius) + 20.0:
			town = true
	if wet < 100.0:
		many = rng.randi_range(2, 4) if bog else 0
	elif town:
		many = rng.randi_range(1, 3)
	else:
		many = [0, 0, 1, 1, 2, 3][rng.randi() % 6]
	var out: Array = []
	for i in many:
		var at := mid + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5)) * CELL
		var roll := rng.randf()
		var yaw := rng.randf() * TAU
		var free := absf(land.height_at(at.x + 2.0, at.z) - land.height_at(at.x - 2.0, at.z)) + absf(land.height_at(at.x, at.z + 2.0) - land.height_at(at.x, at.z - 2.0)) < 2.6 and land.depth_at(at.x, at.z) < 0.5
		for q: Array in quiet:
			if ((at - q[0]) * Vector3(1, 0, 1)).length() < q[1]:
				free = false
		for b in land.buildings:
			if Vector2(b.spot.x - at.x, b.spot.z - at.z).length() < 9.0:
				free = false
		if not free:
			continue
		at.y = land.height_at(at.x, at.z) + 0.1
		if wet < 100.0:
			out.append([&"snake", &"", at, yaw] if roll < 0.8 else [&"wretch", &"lie", at, yaw])
		else:
			out.append([&"wretch", &"roam" if roll < 0.42 else &"crawl" if roll < 0.66 else &"lie" if roll < 0.86 else &"feast", at, yaw])
	return out


func _physics_process(delta: float) -> void:
	_tick -= delta
	var p := Game.player
	if _tick > 0.0 or not is_instance_valid(p):
		return
	_tick = 0.12
	var eye := p.global_position
	var c := Vector2i(floori(eye.x / CELL), floori(eye.z / CELL))
	var reach := ceili(NEAR / CELL)
	for x in range(-reach, reach + 1):
		for z in range(-reach, reach + 1):
			var cell := c + Vector2i(x, z)
			if not _cells.has(cell) and _far(cell, eye) < NEAR:
				_cells[cell] = []
				var rows := who(cell)
				for i in rows.size():
					if not _down.has([cell, i]):
						_queue.append([cell, i, rows[i]])
	for cell: Vector2i in _cells.keys():
		if _far(cell, eye) > FAR:
			for e: Variant in _cells[cell]:
				if is_instance_valid(e):
					e.queue_free()
			_cells.erase(cell)
			_queue = _queue.filter(func(q: Array) -> bool: return q[0] != cell)
	var alive := 0
	for cell: Vector2i in _cells:
		for e: Variant in _cells[cell]:
			if is_instance_valid(e) and (e as EnemyBase).alive():
				alive += 1
				var near: bool = e.global_position.distance_to(eye) < AWAKE
				var want := Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED
				if e.process_mode != want:
					e.process_mode = want
	if not _queue.is_empty() and alive < MOST:  # one at a time, the nearest first
		_queue.sort_custom(func(a: Array, b: Array) -> bool: return a[2][2].distance_squared_to(eye) < b[2][2].distance_squared_to(eye))
		var q: Array = _queue.pop_front()
		var row: Array = q[2]
		if (row[2] as Vector3).distance_to(eye) > 24.0 or row[1] == &"lie":
			var e := EnemyBase.spawn(row[0], self, row[2], row[3], row[1])
			e.process_mode = Node.PROCESS_MODE_DISABLED
			e.died.connect(func(_how: StringName) -> void: _down[[q[0], q[1]]] = true)
			_cells[q[0]].append(e)


func _far(cell: Vector2i, eye: Vector3) -> float:
	return Vector2((cell.x + 0.5) * CELL - eye.x, (cell.y + 0.5) * CELL - eye.z).length() - CELL * 0.5
