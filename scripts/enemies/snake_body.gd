## The body of anything that crawls on its belly: a tube the graphics card bends along a chain of points.
## `drag()` pulls the chain after a neck; or set `points` and `girths` by hand and call `show_points()`.
class_name SnakeBody
extends MeshInstance3D

const MOST := 48

var points := PackedVector3Array()  # in the world, neck first
var girths := PackedFloat32Array()
var backs := PackedVector3Array()
var mat: ShaderMaterial
var gap := 0.1  # metres from point to point
var long := 3.0
var thick := 0.1
var followers: Array[ShaderMaterial] = []  # what is fixed to it and bends with it
var _time := randf() * 9.0


static var _tubes := {}  # all bodies of a kind share one mesh


static func make(length: float, girth: float, count := 24, sides := 12, rings := 70) -> SnakeBody:
	var s := SnakeBody.new()
	s.long = length
	s.thick = girth
	s.gap = length / (count - 1)
	var shape := Vector2i(sides, rings)
	if not _tubes.has(shape):
		_tubes[shape] = _tube(sides, rings)
	s.mesh = _tubes[shape]
	s.mat = ShaderMaterial.new()
	s.mat.shader = preload("res://shaders/snake.gdshader")
	s.mat.set_shader_parameter("bones", float(count))
	s.mat.set_shader_parameter("long", length)
	s.mat.set_shader_parameter("girth", girth)
	s.material_override = s.mat
	s.top_level = true
	s.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	s.custom_aabb = AABB(Vector3.ONE * -length, Vector3.ONE * length * 2.0)
	s.points.resize(count)
	s.girths.resize(count)
	s.backs.resize(count)
	for i in count:
		var t := float(i) / (count - 1)
		s.girths[i] = girth * snake_shape(t)
		s.backs[i] = Vector3.UP
	return s


## Thin neck, thick middle, whip of a tail.
static func snake_shape(t: float) -> float:
	return lerpf(0.62, 1.0, smoothstep(0.0, 0.32, t)) * pow(maxf(1.0 - pow(maxf(t - 0.30, 0.0) / 0.70, 2.2), 0.0), 0.8) + 0.02


static func _tube(sides: int, rings: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for j in rings + 1:
		for i in sides + 1:
			var a := TAU * i / sides
			v.append(Vector3(cos(a), sin(a), 0))
			uv.append(Vector2(float(i) / sides, float(j) / rings))
	for j in rings:
		for i in sides:
			var k := j * (sides + 1) + i
			for q in [k, k + 1, k + sides + 1, k + 1, k + sides + 2, k + sides + 1]:
				idx.append(q)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Lays it out straight behind `neck`.
func lay(neck: Vector3, behind: Vector3) -> void:
	for i in points.size():
		points[i] = neck + behind * gap * i
	show_points()


## The first `held` points are given by the caller; the rest are pulled after them over the ground.
func drag(delta: float, held: int, sway := 0.0) -> void:
	_time += delta
	for i in range(held, points.size()):
		var p := points[i]
		var before := points[i - 1]
		var d := p - before
		var side := Vector3(-d.z, 0, d.x).normalized()
		p += side * sin(_time * 5.0 - i * 0.75) * sway * delta
		d = p - before
		p = before + d.normalized() * gap if d.length() > 0.001 else before + Vector3(0, 0, gap)
		var floor_ := ground_under(p) + girths[i] * 0.75
		p.y = maxf(move_toward(p.y, floor_, delta * 5.0), floor_)
		points[i] = p
	show_points()


static func ground_under(p: Vector3) -> float:
	var land: Variant = Game.level.get("land") if is_instance_valid(Game.level) else null
	return (land as Atarax).surface_at(p.x, p.z) if land is Atarax else 0.0


func show_points() -> void:
	var n := points.size()
	if n < 2 or not is_inside_tree():
		return
	var o := points[0]
	global_position = o
	var a := PackedVector4Array()
	var b := PackedVector4Array()
	a.resize(MOST)
	b.resize(MOST)
	for i in n:
		var p := points[i] - o
		a[i] = Vector4(p.x, p.y, p.z, girths[i])
		b[i] = Vector4(backs[i].x, backs[i].y, backs[i].z, 0)
	for m: ShaderMaterial in [mat] + followers:
		m.set_shader_parameter("spine", a)
		m.set_shader_parameter("ups", b)


## Which way is up at each point, carried along so that it never flips. `first` is the back of the neck.
func carry_backs(first: Vector3, last := Vector3.UP, blend_from := 0.3) -> void:
	var up := first
	var n := points.size()
	for i in n:
		var d := (points[mini(i + 1, n - 1)] - points[maxi(i - 1, 0)]).normalized()
		up = (up - d * up.dot(d)).normalized()
		var t := float(i) / (n - 1)
		if t > blend_from:
			var flat := last - d * last.dot(d)
			if flat.length() > 0.2:
				up = up.slerp(flat.normalized(), 0.18) if up.dot(flat.normalized()) > -0.98 else flat.normalized()
		backs[i] = up


func at(t: float) -> Vector3:
	var f := clampf(t, 0.0, 1.0) * (points.size() - 1)
	var i := mini(int(f), points.size() - 2)
	return points[i].lerp(points[i + 1], f - i)


func back_at(t: float) -> Vector3:
	return backs[clampi(roundi(t * (points.size() - 1)), 0, points.size() - 1)]


## The bent body as an ordinary mesh, so that the blade can cut it.
func baked(sides := 10, per := 2) -> MeshInstance3D:
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var rings := (points.size() - 1) * per
	var back: Color = Color(0.05, 0.052, 0.028)
	for j in rings + 1:
		var t := float(j) / rings
		var p := at(t) - points[0]
		var d := (at(minf(t + 0.02, 1.0)) - at(maxf(t - 0.02, 0.0))).normalized()
		var up := back_at(t)
		up = (up - d * up.dot(d)).normalized()
		var side := up.cross(d)
		var r := lerpf(girths[int(t * (points.size() - 1))], girths[mini(int(t * (points.size() - 1)) + 1, points.size() - 1)], fposmod(t * (points.size() - 1), 1.0))
		for i in sides + 1:
			var a := TAU * i / sides
			var o := side * cos(a) + up * sin(a)
			v.append(p + o * r)
			nn.append(o)
			c.append(back.lerp(Color(0.19, 0.165, 0.095), smoothstep(-0.2, -0.6, sin(a))) * (0.6 + 0.6 * randf()))
	for j in rings:
		for i in sides:
			var k := j * (sides + 1) + i
			for q in [k, k + 1, k + sides + 1, k + 1, k + sides + 2, k + sides + 1]:
				idx.append(q)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = rot_skin()
	return mi


static func rot_skin(gain := 1.15) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/rot.gdshader")
	m.set_shader_parameter("gain", gain)
	return m
