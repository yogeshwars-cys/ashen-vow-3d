## Grass, dead fern and loose stones round the player's feet. A few thousand of each serve the whole land: see underfoot.gdshaderinc.
class_name Underfoot
extends Node3D

var _all: Array = []  # [MultiMesh, how many at full detail, material]
var thick := 1.0:  # share of them that is drawn
	set(v):
		thick = v
		for a: Array in _all:
			(a[0] as MultiMesh).visible_instance_count = mini(int(a[1] * (v + 0.125)), a[1])
			(a[2] as ShaderMaterial).set_shader_parameter("share", v)


func _init(land: Atarax) -> void:
	var tuft := _tuft(7, 3, 0.011)
	var wisp := _tuft(6, 2, 0.022)
	_lay(land, "heath_grass", tuft, 15000, 42.0, Vector2(1.0, 1.0), {"tall": 0.46}, ["heath"])
	_lay(land, "heath_grass", wisp, 17000, 130.0, Vector2(1.7, 2.4), {"tall": 0.50}, ["heath"])
	_lay(land, "strewn_stone", _pebble(), 2600, 54.0, Vector2(0.03, 0.17), {}, ["rock"])
	_lay(land, "fern", _fern(), 2600, 90.0, Vector2(0.6, 1.35), {"spray": load("res://assets/textures/land/leafy_a.png")}, [])


func _lay(land: Atarax, shader: String, mesh: Mesh, many: int, span: float, sizes: Vector2, own: Dictionary, worn: Array) -> void:
	var m := Atarax._material(shader)
	for n in ["heights", "slopes", "ground"]:
		m.set_shader_parameter(n, land.land.get_shader_parameter(n))
	KitMats.land(m, worn)
	m.set_shader_parameter("span", span)
	for k: String in own:
		m.set_shader_parameter(k, own[k])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(shader) + many
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = many
	var raw := PackedFloat32Array()
	raw.resize(many * 16)
	for i in many:
		var a := rng.randf() * TAU
		var s := lerpf(sizes.x, sizes.y, pow(rng.randf(), 2.2) if shader == "strewn_stone" else rng.randf())
		var row := [cos(a) * s, 0.0, sin(a) * s, rng.randf() * span, 0.0, s, 0.0, 0.0, -sin(a) * s, 0.0, cos(a) * s, rng.randf() * span, rng.randf(), rng.randf(), float(i) / many, 1.0]
		for k in 16:
			raw[i * 16 + k] = row[k]
	mm.buffer = raw
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-4000, -200, -4000), Vector3(8000, 1200, 8000))
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mi)
	_all.append([mm, many, m])


func soak(wet: float) -> void:
	for a: Array in _all:
		(a[2] as ShaderMaterial).set_shader_parameter("wet", wet)


## Bent blades one metre tall, before the shader gives them their size.
static func _tuft(blades: int, parts: int, wide: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var k := 0
	for b in blades:
		var a := TAU * b / blades + MeshForge.hash01(b * 3)
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x) * wide
		var root := out * 0.07 * MeshForge.hash01(b * 7)
		var tall := 0.6 + 0.4 * MeshForge.hash01(b * 5)
		var lean := 0.12 + MeshForge.hash01(b * 11) * 0.22
		for i in parts:
			var t := float(i) / parts
			var p := root + out * lean * t * t + Vector3(0, tall * t, 0)
			for s: float in [-1.0, 1.0]:
				st.set_normal(out)
				st.set_uv(Vector2(0, t))
				st.add_vertex(p + side * s * (1.0 - t * 0.6))
		st.set_normal(out)
		st.set_uv(Vector2(0, 1))
		st.add_vertex(root + out * lean + Vector3(0, tall, 0))
		for i in parts - 1:
			for q in [0, 1, 2, 1, 3, 2]:
				st.add_index(k + i * 2 + q)
		for q in [parts * 2 - 2, parts * 2 - 1, parts * 2]:
			st.add_index(k + q)
		k += parts * 2 + 1
	return st.commit()


static func _pebble() -> ArrayMesh:
	var ball := SphereMesh.new()
	ball.radial_segments = 9
	ball.rings = 4
	var a := ball.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in v.size():
		var p := v[i]
		var bump := 1.0 + 0.22 * sin(p.x * 7.0 + 1.0) * sin(p.z * 6.0 + 2.0) + 0.16 * sin(p.y * 11.0 + p.x * 5.0)
		v[i] = p * bump * Vector3(1.0, 0.62, 0.80) + Vector3(0, 0.12, 0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in a[Mesh.ARRAY_INDEX]:
		st.add_vertex(v[i])
	st.index()
	st.generate_normals()
	return st.commit()


## Five drooping fronds, each a card with a photographed spray on it.
static func _fern() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in 5:
		var a := TAU * b / 5.0 + MeshForge.hash01(b * 13) * 0.8
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x) * (0.26 + 0.1 * MeshForge.hash01(b))
		var tall := 0.45 + 0.35 * MeshForge.hash01(b * 5)
		var pts := [Vector3.ZERO, out * 0.32 + Vector3(0, tall, 0), out * 0.85 + Vector3(0, tall * 0.8, 0)]
		for i in 2:
			for q: Array in [[i, -1.0], [i, 1.0], [i + 1, -1.0], [i, 1.0], [i + 1, 1.0], [i + 1, -1.0]]:
				st.set_normal((Vector3.UP + out * 0.4).normalized())
				st.set_uv(Vector2(0.5 + 0.5 * q[1], 1.0 - q[0] / 2.0))
				st.add_vertex(pts[q[0]] + side * q[1])
	return st.commit()
