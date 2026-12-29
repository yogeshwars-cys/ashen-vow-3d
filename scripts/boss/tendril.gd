## A bent tube through a list of points, rebuilt when it moves. Used for the Choir's tendrils and necks.
class_name Tendril
extends MeshInstance3D

const SIDES := 8

var points: Array[Vector3] = []
var thick := 0.16
var tip := 0.05
var mat: ShaderMaterial

var _im := ArrayMesh.new()


func _init() -> void:
	mat = ShaderMaterial.new()
	mat.shader = preload("res://shaders/tendril.gdshader")
	mesh = _im
	extra_cull_margin = 4.0


## Hangs a curve from a to b with some slack and side sway.
func span(a: Vector3, b: Vector3, slack: float, sway: Vector3 = Vector3.ZERO, count := 12) -> void:
	points.clear()
	for i in count + 1:
		var t := float(i) / count
		points.append(a.lerp(b, t) + Vector3.DOWN * slack * sin(t * PI) + sway * sin(t * PI))
	rebuild()


func rebuild() -> void:
	_im.clear_surfaces()
	if points.size() < 2:
		return
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var along := 0.0
	for i in points.size():
		var d := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var x := d.cross(Vector3.FORWARD if absf(d.z) < 0.9 else Vector3.RIGHT).normalized()
		var y := d.cross(x)
		var t := float(i) / (points.size() - 1)
		var r := lerpf(thick, tip, t) * (1.0 + 0.12 * sin(t * 40.0))
		if i > 0:
			along += points[i].distance_to(points[i - 1])
		for k in SIDES + 1:
			var a := TAU * k / SIDES
			var o := x * cos(a) + y * sin(a)
			v.push_back(points[i] + o * r)
			n.push_back(o)
			uv.push_back(Vector2(float(k) / SIDES, along * 0.35))
		if i > 0:
			for k in SIDES:
				var b := i * (SIDES + 1) + k
				var c := b - SIDES - 1
				idx.append_array([c, b, c + 1, c + 1, b, b + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	_im.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_im.surface_set_material(0, mat)
