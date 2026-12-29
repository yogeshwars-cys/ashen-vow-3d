## The land of Atarax, whole and to scale: 5 km of it, from the owner's map, with everything that stands on it.
## Its own space is the map's: x east, z south, metres, y above the sea. `stand_at()` puts a place of the map at a place of the scene.
## Made by tools/build_atarax.py and tools/dress_atarax.py.
class_name Atarax
extends Node3D

const DIR := "res://assets/map/"
const N := 2048
const CELL := 2.5
const SIDE := N * CELL
const FINEST := 5  # halvings from the whole land to squares of 160 m
const CARE := 1.25  # a square is split when nearer than this many times its size
const TREES := Vector2(110.0, 140.0)  # metres over which a tree turns into its picture
const TOWN := Vector2(330.0, 420.0)  # and a building into its own
const OPEN := Vector2(36.0, 48.0)  # metres over which a building's open doors and rooms give way to a shut shell
const SMALL := Vector2(66.0, 84.0)  # and the small things to nothing
const ROTTEN := ["swamp", "black_fire", "pall", "miasma", "taint", "taint_flow", "venom"]  # shaders that want noise with its whole range
const TALL := 240.0  # but gallows, trees and burnt houses are seen from this far

var places: Dictionary
var ride: Dictionary
var land: ShaderMaterial
var town: ShaderMaterial
var castle: ShaderMaterial
var town_far: ShaderMaterial  # shells turning into pictures
var town_near: ShaderMaterial  # shells taking over from the opened building
var town_open: ShaderMaterial  # the opened building on its way out
var small: ShaderMaterial
var pictures: ShaderMaterial
var woods: Array[ShaderMaterial] = []
var walked := false  # the player goes about in it: finer ground, small things, bodies to walk on and into
var detail := 1.0:  # how far near things stay near; Quality turns it up and down
	set(v):
		detail = v
		_tell_reach()
var kit: Dictionary
var small_at: Dictionary  # piece: [Transform3D]
var buildings: Array[Dictionary] = []  # piece, place, at (Transform3D), shut, open
var roads: Dictionary
var waters: Array = []  # [x, y, z, half width, half depth, how foul]
var fires: Array = []  # [x, y, z, size] of the black fires
var swarms: Array = []  # [x, y, z, size] of the flies
var bog: ShaderMaterial
var pillars: Array = []
var swamp: Dictionary
var _dress: Dictionary
var _ground: PackedByteArray
var _bridge: Transform3D
var _heights: PackedFloat32Array
var _bounds: PackedFloat32Array
var _grid: ArrayMesh
var _pool: Array[MeshInstance3D] = []
var _seen := Vector3.INF


func _init(on_foot := false) -> void:
	walked = on_foot
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # nothing here moves by itself, and it costs 1.2 ms for every group of trees while loading
	var p: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "places.json"))
	places = p.places
	ride = p.ride
	roads = p.roads
	var raw := FileAccess.get_file_as_bytes(DIR + "height.bin")
	_heights = raw.to_float32_array()
	_bounds = FileAccess.get_file_as_bytes(DIR + "bounds.bin").to_float32_array()
	_grid = _make_grid()
	land = _material("atarax_land")
	land.set_shader_parameter("heights", _picture(raw, N, Image.FORMAT_RF))
	land.set_shader_parameter("slopes", _picture(FileAccess.get_file_as_bytes(DIR + "normal.bin"), N, Image.FORMAT_RG8, true))
	_ground = FileAccess.get_file_as_bytes(DIR + "ground.bin")
	land.set_shader_parameter("ground", _picture(_ground, N, Image.FORMAT_RGBA8, true))
	land.set_shader_parameter("across", SIDE)
	KitMats.land(land, ["heath", "litter", "track", "rock"])
	town = _material("town")
	town_far = _material("town_fading")
	town_near = _material("town_fading")
	town_open = _material("town_fading")
	small = _material("town_fading")
	for m in [town, town_far, town_near, town_open, small]:
		KitMats.land(m, ["rock", "planks"])
	pictures = _material("far_kit")
	pictures.set_shader_parameter("look", load("res://assets/textures/land/far_kit_a.png"))
	pictures.set_shader_parameter("form", load("res://assets/textures/land/far_kit_n.png"))
	castle = _material("far_castle")
	KitMats.land(castle, ["masonry"])
	for far in ["", "far_"]:  # far trees are pictures of the near ones on crossed cards
		for c: Array in [[Color(0.25, 0.23, 0.20), Color(0.19, 0.135, 0.105), "leafy", "leafy"], [Color(0.44, 0.47, 0.43), Color(0.52, 0.42, 0.31), "fir", "fir"], [Color(0.7, 0.7, 0.7), Color(0.6, 0.55, 0.5), "leafy", "dead"]]:
			var m := _material("forest")
			m.set_shader_parameter("young", Vector3(c[0].r, c[0].g, c[0].b))
			m.set_shader_parameter("old", Vector3(c[1].r, c[1].g, c[1].b))
			m.set_shader_parameter("spray", load("res://assets/textures/land/%s%s_a.png" % [far, c[2] if far == "" else c[3]]))
			m.set_shader_parameter("bark", load("res://assets/textures/land/bark_a.png"))
			m.set_shader_parameter("picture", far != "")
			woods.append(m)
	_tell_reach()


func _ready() -> void:
	_beyond()
	_dress = JSON.parse_string(FileAccess.get_file_as_string(DIR + "dress.json"))
	kit = _pieces("kit")
	_bridge = _place(_dress.props["ironskeep/causeway"][0])
	_build(_dress.props)
	_plant(_dress.trees, _dress.near_trees)
	_indrel(_dress.indrel)
	pillars = _dress.pillars
	swamp = _dress.swamp
	_flood(_dress.waters)
	_rot()
	_breathe()
	if walked:
		_strew(_dress.small)


static func _material(shader: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	m.set_shader_parameter("cloud", KitMats.tex(&"noise_rot" if shader in ROTTEN else &"noise_smoke"))
	m.set_shader_parameter("blight", KitMats.tex(&"noise_rot"))
	return m


static func _picture(raw: PackedByteArray, n: int, format: Image.Format, small := false) -> ImageTexture:
	var i := Image.create_from_data(n, n, false, format, raw)
	if small:
		i.generate_mipmaps()
	return ImageTexture.create_from_image(i)


## Height of the ground above the sea at a place on the map.
func height_at(x: float, z: float) -> float:
	var u := clampf(x / CELL + N * 0.5 - 0.5, 0.0, N - 1.001)
	var v := clampf(z / CELL + N * 0.5 - 0.5, 0.0, N - 1.001)
	var i := int(v) * N + int(u)
	return lerpf(lerpf(_heights[i], _heights[i + 1], fposmod(u, 1.0)), lerpf(_heights[i + N], _heights[i + N + 1], fposmod(u, 1.0)), fposmod(v, 1.0))


## What lies there: r road, g wood, b and a how much of the sky reaches it.
func ground_at(x: float, z: float) -> Color:
	var i := (clampi(int(z / CELL + N * 0.5), 0, N - 1) * N + clampi(int(x / CELL + N * 0.5), 0, N - 1)) * 4
	return Color8(_ground[i], _ground[i + 1], _ground[i + 2], _ground[i + 3])


## Metres to open water, roughly, or 900.
func to_sea(p: Vector3) -> float:
	var best := 900.0
	for j in range(-6, 7):
		for i in range(-6, 7):
			var q := Vector2(i, j) * 75.0
			if q.length() < best and height_at(clampf(p.x + q.x, -2500, 2500), clampf(p.z + q.y, -2500, 2500)) < -0.5:
				best = q.length()
	return best


func roof_over(p: Vector3) -> bool:
	for b in buildings:
		if b.open == null or not b.open.visible or p.distance_squared_to(b.spot) > 1600.0:
			continue
		var q: Vector3 = (b.at as Transform3D).affine_inverse() * p
		var box := AABB(Vector3(-9, -1, -8), Vector3(18, 10, 14)) if b.piece == "crypt" else ((b.open as MeshInstance3D).mesh.get_aabb() as AABB).grow(-0.35)
		if box.has_point(q + Vector3(0, 0.6, 0)):
			return true
	return false


## A point on the bridge to Indrel, 0 at Ironskeep, 1 at the gate.
func bridge_at(t: float, up := 0.0) -> Vector3:
	return _bridge * Vector3(297.0 * t, 0, 0) + Vector3(0, up, 0)


func bridge_yaw() -> float:
	var d := _bridge.basis.x
	return atan2(-d.x, -d.z)


func place(id: StringName) -> Vector3:
	var a: Array = places[String(id)].at
	return Vector3(a[0], a[1], a[2])


## Moves the land so that map place `at` lies on `here`, with map direction `ahead` pointing to -Z.
func stand_at(at: Vector3, ahead: Vector2, here: Vector3) -> void:
	var b := Basis(Vector3.UP, atan2(ahead.x, -ahead.y))
	transform = Transform3D(b, here - b * at)
	var to_map := Projection(transform.affine_inverse())
	for m: ShaderMaterial in woods + ([castle, pictures] as Array[ShaderMaterial]) + towns():
		m.set_shader_parameter("to_map", to_map)


func towns() -> Array[ShaderMaterial]:
	return [town, town_far, town_near, town_open, small]


func _tell_reach() -> void:
	RenderingServer.global_shader_parameter_set(&"reach_big", Vector4(TREES.x, TREES.y, TOWN.x, TOWN.y) * detail)
	RenderingServer.global_shader_parameter_set(&"reach_small", Vector4(OPEN.x, OPEN.y, SMALL.x * detail, SMALL.y * detail))
	town_far.set_shader_parameter("goes", TOWN * detail)
	town_near.set_shader_parameter("comes", OPEN)
	town_open.set_shader_parameter("goes", OPEN)
	small.set_shader_parameter("goes", SMALL * detail)


## Tells every material how wet the world is.
func soak(wet: float) -> void:
	for m: ShaderMaterial in woods + ([land, pictures] as Array[ShaderMaterial]) + towns():
		m.set_shader_parameter("wet", wet)


# ---------------------------------------------------------------- the ground

## A square of 64 x 64 cells with an apron that hides the step to a coarser neighbour.
func _make_grid() -> ArrayMesh:
	var v := PackedVector3Array()
	var lift := PackedVector2Array()
	var idx := PackedInt32Array()
	for j in 67:
		for i in 67:
			var a := clampi(i - 1, 0, 64)
			var b := clampi(j - 1, 0, 64)
			v.append(Vector3(a / 64.0, 0, b / 64.0))
			lift.append(Vector2(1.0 if a == i - 1 and b == j - 1 else 0.0, 0))
	for j in 66:
		for i in 66:
			var k := j * 67 + i
			for q in [k, k + 1, k + 67, k + 1, k + 68, k + 67]:
				idx.append(q)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_TEX_UV2] = lift
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


func _square(x: float, z: float, size: float, low: float, high: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _grid
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = m
	add_child(mi)
	_lay(mi, x, z, size, low, high)
	return mi


func _lay(mi: MeshInstance3D, x: float, z: float, size: float, low: float, high: float) -> void:
	var skirt := size * 0.03
	mi.set_instance_shader_parameter("patch_at", Vector4(x, z, size, skirt))
	mi.custom_aabb = AABB(Vector3(x, low - skirt, z), Vector3(size, high - low + skirt, size))
	mi.visible = true


func _beyond() -> void:
	var m := _material("atarax_land")
	var raw := FileAccess.get_file_as_bytes(DIR + "far.bin")
	m.set_shader_parameter("heights", _picture(raw, 512, Image.FORMAT_RF))
	m.set_shader_parameter("slopes", _picture(FileAccess.get_file_as_bytes(DIR + "far_normal.bin"), 512, Image.FORMAT_RG8, true))
	m.set_shader_parameter("across", 40960.0)
	m.set_shader_parameter("beyond", true)
	KitMats.land(m, ["heath", "litter", "track", "rock"])
	for j in 6:
		for i in 6:
			_square((i - 3) * 5120.0, (j - 3) * 5120.0, 5120.0, -150.0, 1300.0, m)
	var sea := MeshInstance3D.new()
	var flat := PlaneMesh.new()
	flat.size = Vector2(40960, 40960)
	sea.mesh = flat
	sea.material_override = _material("sea")
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_visible_in_tree():
		return
	var now := cam.global_position
	RenderingServer.global_shader_parameter_set(&"eye_at", Vector4(now.x, now.y, now.z, 0.0))
	var eye := global_transform.affine_inverse() * now
	_show_buildings(eye)
	if eye.distance_squared_to(_seen) < (16.0 if walked else 144.0):
		return
	_seen = eye
	var want: Array = []
	_split(0, 0, 0, eye, want)
	for i in maxi(want.size(), _pool.size()):
		if i >= want.size():
			_pool[i].visible = false
		elif i >= _pool.size():
			_pool.append(_square(want[i][0], want[i][1], want[i][2], want[i][3], want[i][4], land))
		else:
			_lay(_pool[i], want[i][0], want[i][1], want[i][2], want[i][3], want[i][4])


func _split(level: int, i: int, j: int, eye: Vector3, want: Array) -> void:
	var size := SIDE / (1 << level)
	var x := i * size - SIDE * 0.5
	var z := j * size - SIDE * 0.5
	var known := mini(level, FINEST)  # the smallest squares go by the height of the one they lie in
	var k := ((1 << (2 * known)) - 1) / 3 * 2 + ((j >> (level - known)) * (1 << known) + (i >> (level - known))) * 2
	var low := _bounds[k]
	var high := _bounds[k + 1]
	var d := Vector3(maxf(absf(eye.x - x - size * 0.5) - size * 0.5, 0.0), maxf(maxf(low - eye.y, eye.y - high), 0.0), maxf(absf(eye.z - z - size * 0.5) - size * 0.5, 0.0)).length()
	if level < (FINEST + 2 if walked else FINEST) and d < size * CARE:
		for q in 4:
			_split(level + 1, i * 2 + q % 2, j * 2 + q / 2, eye, want)
	else:
		want.append([x, z, size, low, high])


# ---------------------------------------------------------------- what stands on it

static func _pieces(model: String) -> Dictionary:
	var out := {}
	var n := Assets.model(model)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		out[String(mi.name)] = mi.mesh
	n.free()
	return out


static func _place(t: Array) -> Transform3D:
	return Transform3D(Vector3(t[0], t[4], t[8]), Vector3(t[1], t[5], t[9]), Vector3(t[2], t[6], t[10]), Vector3(t[3], t[7], t[11]))


## Every building three times: opened up for close by, its shell, and its photograph.
func _build(props: Dictionary) -> void:
	var rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "far_kit.json"))
	var many := 0
	var far: Array = []
	for key: String in props:
		var piece := key.get_slice("/", 1)
		for t: Array in props[key]:
			var b := {"piece": piece, "place": StringName(key.get_slice("/", 0)), "at": _place(t), "pictured": rows.has(piece), "open": null, "room": 1.0}
			b.shut = _stand(kit[piece], b.at, b.place != &"plain" or walked)
			b.spot = b.at.origin
			b.lit = town
			if walked and kit.has(piece + "_in"):
				b.open = _stand(kit[piece + "_in"], b.at, true)
				b.open.visible = false
			if rows.has(piece):
				far.append([t, rows[piece]])
			buildings.append(b)
	var card := QuadMesh.new()
	card.center_offset = Vector3(0, 0.5, 0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = card
	mm.instance_count = far.size()
	var raw := PackedFloat32Array()
	for f: Array in far:
		raw.append_array(PackedFloat32Array(f[0]))
		raw.append_array(PackedFloat32Array(f[1]))
	mm.buffer = raw
	pictures.set_shader_parameter("rows", float(rows.size()))
	var mi := _show_many(mm, pictures)
	mi.custom_aabb = AABB(Vector3(-2560, -20, -2560), Vector3(5120, 500, 5120))


func _stand(mesh: Mesh, at: Transform3D, shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = at
	mi.material_override = town
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Which version of each building is drawn, and whether it is on its way in or out.
func _show_buildings(eye: Vector3) -> void:
	var far := TOWN * detail
	for b in buildings:
		var d: float = eye.distance_to(b.spot)
		var m := town
		var shut := true
		if b.pictured and d > far.x - 2.0:
			m = town_far
			shut = d < far.y + 2.0
		elif b.open != null:
			var inside := d < OPEN.y + 2.0
			if b.open.visible != inside:
				b.open.visible = inside
			if inside:
				m = town_near
				shut = d > OPEN.x - 2.0
				var o := town_open if shut else town
				if b.open.material_override != o:
					b.open.material_override = o
		if b.shut.visible != shut:
			b.shut.visible = shut
		if b.lit != m:
			b.lit = m
			b.shut.material_override = m


func _show_many(mm: MultiMesh, m: Material, shadow := false) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _plant(groups: Array, close: Array) -> void:
	var trees := _pieces("trees")
	var all := FileAccess.get_file_as_bytes(DIR + "trees.bin").to_float32_array()
	for near in [true, false]:
		for g: Array in (close if near and walked else groups):
			var name_: String = ["leafy", "fir", "dead"][int(g[0])]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = trees[name_ if near else name_ + "_far"]
			mm.instance_count = int(g[2])
			mm.buffer = all.slice(int(g[1]) * 16, (int(g[1]) + int(g[2])) * 16)
			var mi := _show_many(mm, woods[int(g[0]) + (0 if near else 3)], near)
			if near:
				mi.visibility_range_end = TREES.y + (70.0 if walked else 200.0)
	if walked:
		_trunks(all)


## Small things by squares of 64 m, so that only those near the player are looked at at all.
func _strew(list: Dictionary) -> void:
	for piece: String in list:
		var by := {}
		small_at[piece] = []
		for t: Array in list[piece]:
			var cell := Vector2i(floori(t[3] / 64.0), floori(t[11] / 64.0))
			if not by.has(cell):
				by[cell] = PackedFloat32Array()
			by[cell].append_array(PackedFloat32Array(t))
			small_at[piece].append(_place(t))
		for cell: Vector2i in by:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = kit[piece]
			mm.instance_count = by[cell].size() / 12
			mm.buffer = by[cell]
			var boulder := piece.begins_with("boulder") or piece.begins_with("tall_")
			var mi := _show_many(mm, small if not boulder else town, piece != "reeds")
			mi.visibility_range_end = SMALL.y + 60.0 if not boulder else TALL
			if boulder:
				mi.visibility_range_end_margin = 50.0
				mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


## Ponds and the swamp: a sheet each, cut to shape by the height map.
func _flood(list: Array) -> void:
	waters = list
	for w: Array in list:
		var m := _material("swamp")
		m.set_shader_parameter("heights", land.get_shader_parameter("heights"))
		m.set_shader_parameter("across", SIDE)
		m.set_shader_parameter("foul", w[5])
		m.set_shader_parameter("heart", Vector2(w[0], w[2]))
		m.set_shader_parameter("reach", Vector2(w[3], w[4]))
		if w[5] > 0.5:
			bog = m
		var mi := MeshInstance3D.new()
		var p := PlaneMesh.new()
		p.size = Vector2(w[3], w[4]) * 2.0
		mi.mesh = p
		mi.material_override = m
		mi.position = Vector3(w[0], w[1], w[2])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 900.0
		add_child(mi)


## Sheets of mist over the swamp.
func _breathe() -> void:
	var m := _material("miasma")
	for i in 2:
		var mi := MeshInstance3D.new()
		var p := PlaneMesh.new()
		p.size = Vector2(250.0, 180.0)
		mi.mesh = p
		mi.material_override = m
		mi.position = Vector3(swamp.x, swamp.y + 0.5 + i * 0.9, swamp.z)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 420.0
		mi.sorting_offset = 4.0 + i
		add_child(mi)


## How deep the water stands at a place, 0 on dry ground.
func depth_at(x: float, z: float) -> float:
	for w: Array in waters:
		if Vector2((x - w[0]) / w[3], (z - w[2]) / w[4]).length_squared() < 1.0:
			return maxf(0.0, w[1] - height_at(x, z))
	return 0.0


## Where a creature's belly lies: on the ground, or on the water over it.
func surface_at(x: float, z: float) -> float:
	var h := height_at(x, z)
	return h + maxf(0.0, depth_at(x, z) - 0.12)


## Black fires and the smoke over them, flies, crows.
func _rot() -> void:
	fires = _dress.fires
	swarms = _dress.flies
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var flames: Array = []
	var palls: Array = []
	for f: Array in fires:
		for k in 5:
			var a := rng.randf() * TAU
			var r: float = f[3] * 0.55 * (0.0 if k == 0 else sqrt(rng.randf()))
			flames.append([f[0] + cos(a) * r, f[1] - 0.05, f[2] + sin(a) * r, rng.randf(), f[3] * (0.85 if k == 0 else rng.randf_range(0.35, 0.7))])
		if f[3] > 1.45:
			palls.append([f[0], f[1] + 0.8, f[2], rng.randf(), f[3] * rng.randf_range(0.45, 0.75)])
	var card := QuadMesh.new()
	card.center_offset = Vector3(0, 0.5, 0)
	_many(card, _material("black_fire"), flames)
	_many(card, _material("pall"), palls)
	if walked:
		_many(_specks(26), _material("flies"), swarms.map(func(s: Array) -> Array: return [s[0], s[1], s[2], fposmod(s[0] * 0.37, 1.0), s[3]]))
	_many(_flock(15), _material("crows"), _dress.crows.map(func(s: Array) -> Array: return [s[0], s[1], s[2], fposmod(s[0] * 0.37, 1.0), s[3]]))


## rows: [x, y, z, seed, size]
func _many(mesh: Mesh, m: Material, rows: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = rows.size()
	for i in rows.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(rows[i][0], rows[i][1], rows[i][2])))
		mm.set_instance_custom_data(i, Color(rows[i][3], rows[i][4], 0, 0))
	var mi := _show_many(mm, m)
	mi.custom_aabb = AABB(Vector3(-2560, -20, -2560), Vector3(5120, 500, 5120))
	return mi


static func _specks(many: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in many:
		for c: Vector3 in [Vector3(-1, -1, 0), Vector3(1, -1, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)]:
			v.append(c)
		for q in [0, 1, 2, 0, 2, 3]:
			idx.append(i * 4 + q)
	return _plain(v, PackedColorArray(), idx)


static func _flock(many: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var c := PackedColorArray()
	for i in many:
		for t: Array in [[Vector3(0, 0, -0.35), 0.0, Vector3(0, 0, 0.38), 0.0, Vector3(-0.42, 0, -0.02), 0.6], [Vector3(-0.42, 0, -0.12), 0.6, Vector3(-0.38, 0, 0.18), 0.6, Vector3(-0.92, 0, 0.16), 1.0],
				[Vector3(0, 0, -0.35), 0.0, Vector3(0, 0, 0.38), 0.0, Vector3(0.42, 0, -0.02), 0.6], [Vector3(0.42, 0, -0.12), 0.6, Vector3(0.38, 0, 0.18), 0.6, Vector3(0.92, 0, 0.16), 1.0], [Vector3(0, 0, 0.2), 0.0, Vector3(-0.12, 0, 0.62), 0.0, Vector3(0.12, 0, 0.62), 0.0]]:
			for k in 3:
				v.append(t[k * 2])
				c.append(Color(float(i) / many, t[k * 2 + 1], 0))
	return _plain(v, c, PackedInt32Array())


static func _plain(v: PackedVector3Array, c: PackedColorArray, idx: PackedInt32Array) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	if c.size() > 0:
		a[Mesh.ARRAY_COLOR] = c
	if idx.size() > 0:
		a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


# ---------------------------------------------------------------- bodies

var _rids: Array[RID] = []
var _shapes: Array = []


## The whole land and everything on it, made solid once, so nothing has to be made while the player walks.
func harden() -> void:
	var field := HeightMapShape3D.new()
	field.map_width = N
	field.map_depth = N
	field.map_data = _heights
	_body(Transform3D(Basis.from_scale(Vector3(CELL, 1.0, CELL)), Vector3.ZERO), [field])
	var solids: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "solids.json"))
	for b in buildings:
		_solid(solids[b.piece], b.at)
	var by := {}
	for piece: String in small_at:
		if solids[piece].size() > 0:
			for t: Transform3D in small_at[piece]:
				var cell := Vector2i(floori(t.origin.x / 96.0), floori(t.origin.z / 96.0))
				if not by.has(cell):
					by[cell] = []
				by[cell].append([solids[piece], t])
	for cell: Vector2i in by:  # one body for all the small things of a square
		var b := PhysicsServer3D.body_create()
		for row: Array in by[cell]:
			for h: Array in row[0]:
				var s := _hull(h, row[1].basis)
				_shapes.append(s)
				PhysicsServer3D.body_add_shape(b, s.get_rid(), Transform3D(Basis.IDENTITY, row[1].origin))
		_fix(b)


func _solid(hulls: Array, at: Transform3D) -> void:
	var made: Array = []
	for h: Array in hulls:
		made.append(_hull(h, at.basis))
	if made.size() > 0:
		_body(Transform3D(Basis.IDENTITY, at.origin), made)


static func _hull(h: Array, turn: Basis) -> ConvexPolygonShape3D:
	var pts := PackedVector3Array()
	for p: Array in h:
		pts.append(turn * Vector3(p[0], p[1], p[2]))
	var s := ConvexPolygonShape3D.new()
	s.points = pts
	return s


func _fix(b: RID) -> void:
	PhysicsServer3D.body_set_mode(b, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_collision_layer(b, Layers.mask(Layers.WORLD))
	PhysicsServer3D.body_set_collision_mask(b, 0)
	PhysicsServer3D.body_attach_object_instance_id(b, get_instance_id())
	PhysicsServer3D.body_set_space(b, get_world_3d().space)  # last: each shape added in the world would have it built anew
	_rids.append(b)


## Trunks to walk round, by squares of 64 m.
func _trunks(all: PackedFloat32Array) -> void:
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.30
	trunk.height = 6.0
	for g: Array in _dress.near_trees:
		var b := PhysicsServer3D.body_create()
		for i in range(int(g[1]) * 16, (int(g[1]) + int(g[2])) * 16, 16):
			PhysicsServer3D.body_add_shape(b, trunk.get_rid(), Transform3D(Basis.IDENTITY, Vector3(all[i + 3], all[i + 7] + 2.6, all[i + 11])))
		_fix(b)
	_shapes.append(trunk)


func _body(at: Transform3D, shapes: Array) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = Layers.mask(Layers.WORLD)
	b.collision_mask = 0
	b.transform = at
	for s: Shape3D in shapes:
		var cs := CollisionShape3D.new()
		cs.shape = s
		b.add_child(cs)
	add_child(b)


func _exit_tree() -> void:
	for r in _rids:
		PhysicsServer3D.free_rid(r)
	_rids.clear()


func _indrel(at: Array) -> void:
	var n := Assets.model("indrel")
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = castle
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = Vector3(at[0], at[2], at[1])
	n.scale = Vector3.ONE * float(at[3])
	add_child(n)
