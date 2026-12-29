## Moorland sliding past the wagon: one tile of land, shown three times and moved along, so the road never ends.
## The tile stops at the right-hand verge; what lies beyond (the cliff, then the valley) passes only once.
## Ground is y = 0 at the road; the wagon goes toward -Z.
class_name PassingLand
extends Node3D

const TILE := 96.0
const REACH := 95.0  # metres to the left
const VERGE := 7.2  # metres to the right

var road: ShaderMaterial
var rock: ShaderMaterial
var soil: ShaderMaterial
var _blades: Mesh
var gone := 0.0  # metres travelled
var _tiles: Array[Node3D] = []


func _ready() -> void:
	var ground := _ground()
	var grass := _grass()
	var things := Node3D.new()
	_plant(things)
	Kit.merge(things, "passing_land")
	for i in 3:
		var t := Node3D.new()
		add_child(t)
		var g := MeshInstance3D.new()
		g.mesh = ground
		t.add_child(g)
		var mm := MultiMeshInstance3D.new()
		mm.multimesh = grass
		mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		t.add_child(mm)
		t.add_child(things if i == 0 else things.duplicate())
		_tiles.append(t)
	travel(0.0)


## The sculpted cliff and the valley behind it, laid out by metres travelled.
func add_cliff() -> void:
	rock = ShaderMaterial.new()
	rock.shader = preload("res://shaders/wet_rock.gdshader")
	KitMats.land(rock, ["rock", "heath", "track"])
	rock.set_shader_parameter("cloud", KitMats.tex(&"noise_smoke"))
	for name_ in ["cliff", "valley"]:
		var n := Assets.model(name_)
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = rock
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if name_ == "cliff" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if name_ == "valley":
			var ground: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
			ground.material_override = rock.duplicate()
			soil = ground.material_override
			_tufts(ground.mesh, n)
		n.set_meta(&"at", 0.0)
		add_child(n)
		n.add_to_group(&"passing")


## Tufts on the slope below the cliff and along the lip of the valley, rooted on the sculpted ground itself.
func _tufts(ground: Mesh, on: Node3D) -> void:
	var a := ground.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var spots: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for i in v.size():
		var p := v[i]
		if p.x < 6.8 or p.x > 21.0 or p.y < -9.0 or p.z < -150.0 or p.z > 24.0 or rng.randf() > 0.17 * (1.0 - (p.x - 6.8) / 17.0):
			continue
		var d := Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.3, 0.3))
		d.y = -(d.x * n[i].x + d.z * n[i].z) / maxf(n[i].y, 0.3)
		spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.2, rng.randf_range(0.25, 0.75), 1.2)), p + d - Vector3(0, 0.04, 0)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _blades
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
		mm.set_instance_color(i, Color(0.27, 0.215, 0.115).lerp(Color(0.10, 0.105, 0.045), rng.randf()))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(mi)


## Something that passes once: `ahead` metres from now it is level with the wagon.
func pass_by(n: Node3D, ahead: float, side: float) -> void:
	n.position = Vector3(side, height(side, 0.0), -gone - ahead)
	n.set_meta(&"at", gone + ahead)
	add_child(n)
	n.add_to_group(&"passing")


func travel(metres: float) -> void:
	gone += metres
	for i in 3:
		_tiles[i].position.z = fposmod(gone, TILE) + (i - 2) * TILE + TILE * 0.5
	for n: Node3D in get_tree().get_nodes_in_group(&"passing"):
		n.position.z = gone - float(n.get_meta(&"at"))


static func _wave(x: float, z: float, k: int, fx: float, ph: float) -> float:
	return sin(TAU * k * z / TILE + ph + sin(x * fx + ph * 2.0) * 1.3) * cos(x * fx * 1.4 + ph)


static func height(x: float, z: float) -> float:
	var a := absf(x)
	var off := smoothstep(2.2, 7.0, a)
	var h := off * (0.28 * _wave(x, z, 3, 0.11, 0.7) + 0.14 * _wave(x, z, 7, 0.23, 2.1) + 0.16)
	h -= 0.22 * exp(-pow((a - 3.3) / 0.7, 2.0))  # ditch
	h += smoothstep(14.0, 95.0, a) * (4.5 + 3.8 * _wave(x, z, 1, 0.031, 1.3) + 1.6 * _wave(x, z, 2, 0.05, 4.0))
	h += (1.0 - off) * (0.018 * _wave(x, z, 19, 0.9, 0.3) + 0.012 * _wave(x, z, 41, 1.6, 1.9))
	h -= 0.075 * (exp(-pow((a - 1.36) / 0.17, 2.0)))  # ruts
	h += 0.035 * (exp(-pow((a - 1.72) / 0.18, 2.0)) + exp(-pow(a / 0.5, 2.0)))
	return h


func _ground() -> ArrayMesh:
	var xs := PackedFloat32Array()
	for i in 41:
		xs.append(lerpf(-4.6, 4.6, i / 40.0))
	var step := 0.5
	var x := 4.6
	while x < REACH:
		x += step
		step *= 1.13
		xs.append(-x)
		if x < VERGE:
			xs.append(x)
	xs.append(VERGE)
	xs.sort()
	var nz := 192
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in nz + 1:
		var z := TILE * (j / float(nz) - 0.5)
		for gx in xs:
			var a := absf(gx)
			var h := height(gx, z)
			var e := 0.25
			st.set_normal(Vector3(height(gx - e, z) - height(gx + e, z), 2.0 * e, height(gx, z - e) - height(gx, z + e)).normalized())
			st.set_tangent(Plane(1, 0, 0, 1))
			var mud := 1.0 - smoothstep(1.9, 3.0, a)
			var wet := exp(-pow((a - 1.36) / 0.24, 2.0)) * (0.55 + 0.45 * _wave(gx, z, 5, 0.4, 0.9)) + 0.75 * exp(-pow((a - 3.3) / 0.42, 2.0)) * (0.5 + 0.5 * _wave(gx, z, 2, 0.2, 2.9))
			st.set_color(Color(mud, wet, 1.0 - 0.25 * exp(-pow((a - 3.3) / 0.8, 2.0))))
			st.set_uv(Vector2(gx, z) / 3.0)
			st.add_vertex(Vector3(gx, h, z))
	var w := xs.size()
	for j in nz:
		for i in w - 1:
			var a := j * w + i
			for k in [a, a + 1, a + w, a + 1, a + w + 1, a + w]:
				st.add_index(k)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/wet_road.gdshader")
	KitMats.land(m, ["heath", "track"])
	m.set_shader_parameter("cloud", KitMats.tex(&"noise_smoke"))
	m.set_shader_parameter("tile", TILE)
	st.set_material(m)
	road = m
	return st.commit()


func _grass() -> MultiMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in 9:
		var a := TAU * b / 9.0 + MeshForge.hash01(b * 3)
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x) * 0.011
		var tall := 0.55 + MeshForge.hash01(b * 5) * 0.45
		var root := out * 0.05 * MeshForge.hash01(b * 7)
		var lean := out * (0.12 + MeshForge.hash01(b * 11) * 0.25)
		var pts := [root, root + lean * 0.3 + Vector3(0, tall * 0.55, 0), root + lean + Vector3(0, tall, 0)]
		for v: Array in [[pts[0] - side, 0.0], [pts[0] + side, 0.0], [pts[1] - side * 0.7, 0.55], [pts[0] + side, 0.0], [pts[1] + side * 0.7, 0.55], [pts[1] - side * 0.7, 0.55], [pts[1] - side * 0.7, 0.55], [pts[1] + side * 0.7, 0.55], [pts[2], 1.0]]:
			st.set_normal(out)
			st.set_uv(Vector2(0, v[1]))
			st.add_vertex(v[0])
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/dead_grass.gdshader")
	st.set_material(m)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	_blades = st.commit()
	mm.mesh = _blades
	mm.instance_count = 26000
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in mm.instance_count:
		var x := (2.5 + 38.0 * pow(rng.randf(), 2.0)) * (1.0 if i % 2 == 0 else -1.0)
		var z := rng.randf_range(-0.5, 0.5) * TILE
		if x > 0.0:
			x = 2.5 + (x - 2.5) / 38.0 * (VERGE - 2.4)
			if i % 4 == 0:
				x = -2.5 - 30.0 * rng.randf()
		var big := rng.randf_range(0.22, 0.62) * (1.0 + 0.6 * maxf(0.0, _wave(x, z, 4, 0.3, 1.1)))
		if absf(x) < 4.2:
			big *= 0.6
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.2, big, 1.2)), Vector3(x, height(x, z) - 0.03, z)))
		mm.set_instance_color(i, Color(0.27, 0.215, 0.115).lerp(Color(0.10, 0.105, 0.045), rng.randf()))
	return mm


func _plant(root: Node3D) -> void:
	var trees: Array[ArrayMesh] = []
	for v in 5:
		trees.append(dead_tree(v))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 22:
		var side := -1.0
		var x := side * (8.0 + 52.0 * pow(rng.randf(), 1.4))
		var z := (i / 22.0 - 0.5) * TILE + rng.randf_range(-1.5, 1.5)
		var mi := MeshInstance3D.new()
		mi.mesh = trees[i % 5]
		mi.transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.35)), Vector3(x, height(x, z) - 0.1, z))
		root.add_child(mi)
	# what is left of a field fence, on the soldier's side
	var f := MeshForge.new()
	var last := Vector3.INF
	for i in 32:
		var z := (i / 32.0 - 0.5) * TILE
		var x := 5.4 + 0.5 * _wave(5.0, z, 2, 0.1, 0.0)
		var base := Vector3(x, height(x, z), z)
		if MeshForge.hash01(i * 17) < 0.22:
			last = Vector3.INF
			continue
		var tip := base + Vector3((MeshForge.hash01(i) - 0.5) * 0.35, 1.0 + MeshForge.hash01(i * 3) * 0.25, (MeshForge.hash01(i * 5) - 0.5) * 0.3)
		f.color = Color(0.42, 0.38, 0.34) * (0.7 + 0.4 * MeshForge.hash01(i * 9))
		f.add_cylinder(base - Vector3(0, 0.2, 0), tip, 0.055, 0.045, 7, 0.1, i)
		if last != Vector3.INF:
			for k in 2:
				if MeshForge.hash01(i * 23 + k) > 0.3:
					var up := 0.42 + k * 0.42
					var fallen := 0.55 if MeshForge.hash01(i * 31 + k) < 0.2 else 0.0
					f.add_cylinder(last + Vector3(0, up, 0), base + Vector3(0, up - fallen, 0), 0.028, 0.024, 5, 0.1, i + k)
		last = base
	var mi := MeshInstance3D.new()
	mi.mesh = f.commit(_bark())
	root.add_child(mi)


static func _bark() -> Material:
	return KitMats.baked("bark", 0.9, Color(2.0, 1.95, 1.9))


static func dead_tree(v: int) -> ArrayMesh:
	var f := MeshForge.new()
	f.color = Color(0.30, 0.27, 0.25)
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + v
	_limb(f, rng, Vector3(0, -0.3, 0), Vector3(rng.randf_range(-0.2, 0.2), 1, rng.randf_range(-0.2, 0.2)).normalized(), rng.randf_range(1.5, 2.2), 0.17, 0)
	return f.commit(_bark())


static func _limb(f: MeshForge, rng: RandomNumberGenerator, from: Vector3, dir: Vector3, long: float, thick: float, depth: int) -> void:
	var p := from
	var d := dir
	var r := thick
	for i in 3:
		var q := p + d * long / 3.0
		f.add_cylinder(p, q, r, r * 0.86, maxi(4, 8 - depth), 0.10, depth * 5 + i)
		p = q
		r *= 0.86
		d = (d + Vector3(rng.randf_range(-0.22, 0.22), rng.randf_range(-0.10, 0.14), rng.randf_range(-0.22, 0.22))).normalized()
	if depth >= 5:
		return
	for i in 2 + int(rng.randf() < 0.45):
		var side := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.15, 0.7), rng.randf_range(-1, 1)).normalized()
		_limb(f, rng, p, (d + side * rng.randf_range(0.6, 1.1)).normalized(), long * rng.randf_range(0.58, 0.82), r * rng.randf_range(0.5, 0.74), depth + 1)
