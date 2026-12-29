## A covered Helnian army wagon. Its floor is y = 0 and it faces -Z. It rocks on its own; `jolt()` drops a wheel in a hole.
class_name Wagon
extends Node3D

const HALF := 1.12  # half the width
const LONG := 1.55  # half the length
const EDGE := 1.62  # where the cover ends on each side
const CROWN := 2.12
const DROP := 0.98  # floor above the ground

var speed := 1.5
var bed: Node3D  # everything that rocks
var lantern: Node3D
var _wheels: Array[Node3D] = []
var _time := 0.0
var _kick := Vector3.ZERO  # height, pitch, roll
var _kick_v := Vector3.ZERO
var _swing := Vector2.ZERO
var _swing_v := Vector2.ZERO
var _light: OmniLight3D


func _ready() -> void:
	bed = Node3D.new()
	add_child(bed)
	_frame()
	_cover()
	_cargo()
	_lantern()
	_running_gear()


func _show(f: MeshForge, m: Material, parent: Node3D = bed) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = f.commit(m)
	parent.add_child(mi)
	return mi


static func wood() -> Material:
	return KitMats.baked("planks", 1.1, Color(1.25, 1.10, 0.98), true)


static func iron() -> Material:
	var m := (KitMats.mat(&"iron_rust") as StandardMaterial3D).duplicate() as StandardMaterial3D
	m.uv1_world_triplanar = false
	m.uv1_scale = Vector3(1.4, 1.4, 1.4)
	return m


func _frame() -> void:
	var f := MeshForge.new()
	var shade := func(i: int) -> Color: return Color(0.62, 0.56, 0.50) * (0.62 + MeshForge.hash01(i * 7) * 0.5)
	for i in 11:  # floor
		f.color = shade.call(i)
		f.add_stone(Vector3(lerpf(-HALF + 0.09, HALF - 0.09, i / 10.0), -0.03 + MeshForge.hash01(i) * 0.008, 0), Vector3(0.196, 0.05, LONG * 2.0), i)
	for s: float in [-1.0, 1.0]:
		for k in 3:  # sides
			f.color = shade.call(20 + k + int(s) * 5)
			f.add_stone(Vector3(s * (HALF + 0.01), 0.11 + k * 0.185, 0), Vector3(0.036, 0.172, LONG * 2.0 + 0.06), 30 + k)
		for k in 5:  # posts
			f.color = shade.call(40 + k)
			f.add_stone(Vector3(s * (HALF + 0.05), 0.27, lerpf(-LONG + 0.05, LONG - 0.05, k / 4.0)), Vector3(0.06, 0.68, 0.07), 50 + k)
		f.color = shade.call(61)
		f.add_stone(Vector3(s * (HALF + 0.015), 0.62, 0), Vector3(0.085, 0.05, LONG * 2.0 + 0.1), 60)
		# benches
		for k in 2:
			f.color = shade.call(70 + k)
			f.add_stone(Vector3(s * (HALF - 0.12 - k * 0.19), 0.425, 0.0), Vector3(0.178, 0.04, LONG * 2.0 - 0.1), 72 + k)
		for k in 3:
			f.color = shade.call(80 + k)
			f.add_stone(Vector3(s * (HALF - 0.22), 0.2, lerpf(-LONG + 0.2, LONG - 0.2, k / 2.0)), Vector3(0.34, 0.41, 0.05), 80 + k)
	for k in 2:  # tail and front board
		f.color = shade.call(90 + k)
		f.add_stone(Vector3(0, 0.12 + k * 0.19, LONG), Vector3(HALF * 2.0, 0.18, 0.04), 90 + k)
		f.add_stone(Vector3(0, 0.12 + k * 0.19, -LONG), Vector3(HALF * 2.0, 0.18, 0.04), 95 + k)
	f.color = shade.call(99)
	f.add_stone(Vector3(0, 0.66, -LONG - 0.36), Vector3(HALF * 1.9, 0.05, 0.36), 99)  # driver's seat
	f.add_stone(Vector3(0, 0.20, -LONG - 0.75), Vector3(HALF * 1.9, 0.05, 0.6), 98)
	for s: float in [-1.0, 1.0]:
		f.add_stone(Vector3(s * 0.85, 0.42, -LONG - 0.36), Vector3(0.06, 0.45, 0.3), 97)
		f.add_cylinder(Vector3(s * 0.50, -0.25, -LONG - 0.2), Vector3(s * 0.42, 0.16, -LONG - 4.1), 0.045, 0.035, 8, 0.04, 3)  # shafts
	_show(f, wood())
	f = MeshForge.new()
	# hoops
	f.color = Color(0.50, 0.42, 0.34)
	for k in 5:
		var z := lerpf(-LONG + 0.05, LONG - 0.05, k / 4.0)
		var last := Vector3.ZERO
		for i in 33:
			var p := _arch(i / 32.0, 0.0) + Vector3(0, 0, z)
			if i > 0:
				f.add_cylinder(last, p, 0.017, 0.017, 6)
			last = p
		for s: float in [-1.0, 1.0]:
			f.add_cylinder(Vector3(s * (HALF + 0.05), 0.5, z), Vector3(s * (HALF + 0.05), EDGE, z), 0.019, 0.017, 6)
	f.add_cylinder(Vector3(0, CROWN - 0.03, -LONG), Vector3(0, CROWN - 0.03, LONG), 0.016, 0.016, 6)
	_show(f, KitMats.baked("bark", 2.2, Color(1.5, 1.3, 1.1)))
	var g := MeshForge.new()  # straps and nail heads
	g.color = Color(0.5, 0.48, 0.46)
	for s: float in [-1.0, 1.0]:
		for k in 5:
			var z := lerpf(-LONG + 0.05, LONG - 0.05, k / 4.0)
			for y in [0.11, 0.295, 0.48]:
				g.add_ellipsoid(Vector3(s * (HALF - 0.012), y, z), Vector3(0.006, 0.011, 0.011), 7, 4)
		g.add_box(Vector3(s * (HALF + 0.085), 0.3, 0), Vector3(0.006, 0.05, LONG * 2.0))
	_show(g, iron())


## Point on the cover's arch, t from one edge to the other.
func _arch(t: float, out: float) -> Vector3:
	var a := lerpf(PI, 0.0, t)
	return Vector3(cos(a) * (HALF + 0.05 + out), EDGE + sin(a) * (CROWN - EDGE + out), 0)


func _cover() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu := 40
	var nv := 64
	for j in nv + 1:
		var v := j / float(nv)
		var bay := absf(sin(v * 4.0 * PI))  # slack between hoops
		for i in nu + 1:
			var u := i / float(nu)
			var sag := bay * (0.020 + 0.045 * pow(sin(u * TAU), 2.0)) + (MeshForge.hash01(i * 91 + j) - 0.5) * 0.003
			var fold := sin(u * 46.0 + v * 5.0) * 0.006 * bay
			var p := _arch(u, 0.040 - sag + fold)
			p.z = lerpf(-LONG - 0.16, LONG + 0.12, v)
			st.set_color(Color(bay, 0, 0))
			st.set_uv(Vector2(u, v))
			st.add_vertex(p)
	for j in nv:
		for i in nu:
			var a := j * (nu + 1) + i
			for k in [a, a + 1, a + nu + 1, a + 1, a + nu + 2, a + nu + 1]:
				st.add_index(k)
	st.generate_normals()
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/canvas_cover.gdshader")
	m.set_shader_parameter("grime", KitMats.tex(&"noise_smoke"))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	bed.add_child(mi)
	# the sides are rolled up and tied
	var f := MeshForge.new()
	for s: float in [-1.0, 1.0]:
		for k in 24:
			f.color = Color(1, 0, 0)
			var z0 := lerpf(-LONG - 0.14, LONG + 0.10, k / 24.0)
			var z1 := lerpf(-LONG - 0.14, LONG + 0.10, (k + 1) / 24.0)
			var r := func(z: float) -> float: return 0.052 + 0.012 * absf(sin(z * 4.2)) - (0.018 if absf(fposmod(z + LONG, 0.775) - 0.387) < 0.05 else 0.0)
			var y := func(z: float) -> float: return EDGE - 0.015 - 0.022 * absf(sin((z + LONG) / 0.725 * PI))
			f.add_cylinder(Vector3(s * (HALF + 0.05), y.call(z0), z0), Vector3(s * (HALF + 0.05), y.call(z1), z1), r.call(z0), r.call(z1), 10, 0.06, k)
	var still := m.duplicate() as ShaderMaterial
	still.set_shader_parameter("wind", 0.0)
	still.set_shader_parameter("through", 0.0)
	_show(f, still)
	var rope := MeshForge.new()
	rope.color = Color(0.52, 0.44, 0.33)
	for s: float in [-1.0, 1.0]:
		for k in 4:
			var z := -LONG + 0.387 + k * 0.775
			rope.add_cylinder(Vector3(s * (HALF + 0.05), EDGE + 0.04, z), Vector3(s * (HALF + 0.045), EDGE - 0.07, z), 0.068, 0.066, 11)
			rope.add_cylinder(Vector3(s * (HALF + 0.02), EDGE - 0.06, z), Vector3(s * (HALF + 0.03), EDGE - 0.23 - MeshForge.hash01(k) * 0.08, z + 0.015), 0.006, 0.005, 5)
	_show(rope, KitMats.baked("bark", 0.5, Color(1.6, 1.4, 1.1)))


func _cargo() -> void:
	var sack := MeshForge.new()
	for d: Array in [[-0.28, 0.17, 1.12, 0.26, 0.19, 0.2], [0.30, 0.16, 1.18, 0.24, 0.17, 0.2], [0.02, 0.42, 1.18, 0.25, 0.15, 0.18]]:
		sack.color = Color(0, 0, 0)
		sack.add_ellipsoid(Vector3(d[0], d[1], d[2]), Vector3(d[3], d[4], d[5]), 18, 12)
		sack.add_ellipsoid(Vector3(d[0] + d[3] * 0.9, d[1] + 0.05, d[2]), Vector3(0.07, 0.05, 0.05), 8, 6)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/canvas_cover.gdshader")
	m.set_shader_parameter("grime", KitMats.tex(&"noise_smoke"))
	m.set_shader_parameter("wind", 0.0)
	m.set_shader_parameter("through", 0.0)
	_show(sack, m)
	var f := MeshForge.new()
	f.color = Color(0.5, 0.45, 0.4)
	f.add_stone(Vector3(0.05, 0.13, -1.18), Vector3(0.62, 0.26, 0.42), 5)  # crate behind the driver
	f.add_stone(Vector3(0.05, 0.27, -1.18), Vector3(0.66, 0.03, 0.46), 6)
	_show(f, wood())


func _lantern() -> void:
	lantern = Node3D.new()
	lantern.position = Vector3(0.0, CROWN - 0.05, -0.76)
	bed.add_child(lantern)
	var f := MeshForge.new()
	f.color = Color(0.42, 0.38, 0.34)
	f.add_cylinder(Vector3.ZERO, Vector3(0, -0.24, 0), 0.004, 0.004, 5)
	f.add_cylinder(Vector3(0, -0.24, 0), Vector3(0, -0.30, 0), 0.012, 0.062, 10)
	f.add_cylinder(Vector3(0, -0.445, 0), Vector3(0, -0.47, 0), 0.062, 0.066, 10)
	for i in 5:
		var a := TAU * i / 5.0
		f.add_cylinder(Vector3(cos(a) * 0.055, -0.30, sin(a) * 0.055), Vector3(cos(a) * 0.055, -0.45, sin(a) * 0.055), 0.004, 0.004, 5)
	var cage := _show(f, iron(), lantern)
	cage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var flame := MeshInstance3D.new()
	var q := SphereMesh.new()
	q.radius = 0.013
	q.height = 0.060
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(3.4, 1.7, 0.6)
	q.material = fm
	flame.mesh = q
	flame.position.y = -0.40
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lantern.add_child(flame)
	_light = OmniLight3D.new()
	_light.position.y = -0.39
	_light.light_color = Color(1.0, 0.68, 0.40)
	_light.light_energy = 0.6
	_light.omni_range = 4.2
	_light.omni_attenuation = 1.4
	_light.shadow_enabled = true
	_light.shadow_blur = 1.6
	_light.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	_light.light_volumetric_fog_energy = 0.4
	lantern.add_child(_light)


func _running_gear() -> void:
	var m := wood()
	for d: Array in [[-1.02, 0.60], [1.0, 0.70]]:
		for s: float in [-1.0, 1.0]:
			var w := Node3D.new()
			w.position = Vector3(s * (HALF + 0.24), d[1] - DROP, d[0])
			var f := MeshForge.new()
			f.color = Color(0.5, 0.44, 0.38)
			Kit._wheel(f, Vector3.ZERO, d[1], Vector3.RIGHT, 3)
			f.add_cylinder(Vector3(-0.11, 0, 0), Vector3(0.11, 0, 0), 0.085, 0.07, 10)
			for k in 12:
				var a := TAU * k / 12.0
				f.add_cylinder(Vector3.ZERO, Vector3(0, cos(a), sin(a)) * (d[1] - 0.03), 0.022, 0.017, 5)
			_show(f, m, w)
			w.set_meta(&"r", d[1])
			add_child(w)
			_wheels.append(w)
		var ax := MeshForge.new()
		ax.color = Color(0.4, 0.36, 0.32)
		ax.add_cylinder(Vector3(-HALF - 0.2, d[1] - DROP, d[0]), Vector3(HALF + 0.2, d[1] - DROP, d[0]), 0.05, 0.05, 7)
		_show(ax, m, self)


func jolt(size := 1.0) -> void:
	_kick_v += Vector3(-0.55, randf_range(-0.35, 0.35), (1.0 if randf() < 0.5 else -1.0) * 0.55) * size
	_swing_v += Vector2(randf_range(-1.6, 1.6), randf_range(-1.6, 1.6)) * size


func _process(delta: float) -> void:
	_time += delta
	for w in _wheels:
		w.rotate_x(-speed * delta / float(w.get_meta(&"r")))
	var dt := minf(delta, 0.033)
	_kick_v += (-_kick * 150.0 - _kick_v * 9.0) * dt
	_kick += _kick_v * dt
	var go := clampf(speed / 1.5, 0.0, 1.0)
	var y := (sin(_time * 5.1) * 0.004 + sin(_time * 8.7 + 1.0) * 0.0025 + sin(_time * 1.7) * 0.007) * go + _kick.x
	var tip := (sin(_time * 1.27) * 0.007 + sin(_time * 4.3) * 0.0022) * go + _kick.y * 0.5
	var roll := (sin(_time * 0.93 + 0.6) * 0.012 + sin(_time * 3.6) * 0.003) * go + _kick.z * 0.5
	bed.transform = Transform3D(Basis.from_euler(Vector3(tip, sin(_time * 0.41) * 0.004, roll)), Vector3(sin(_time * 1.1) * 0.006 * go, y, 0))
	_swing_v += (-_swing * 26.0 - _swing_v * 0.9 - Vector2(tip, roll) * 70.0) * dt
	_swing += _swing_v * dt
	lantern.rotation = Vector3(_swing.x, 0, _swing.y)
	_light.light_energy = 0.6 * (0.86 + 0.10 * sin(_time * 11.0) * sin(_time * 7.3) + 0.08 * sin(_time * 3.1))
