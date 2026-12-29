## Gothic builders. Each piece is a Node3D in metres, +Y up, with simple collision.
class_name Kit
extends RefCounted

static var _cache: Dictionary = {}

static func floor_slab(pos: Vector3, size: Vector3, yaw: float = 0.0, kind: StringName = &"stone") -> Node3D:
	var root := _node("Floor", pos, yaw)
	var mesh := _floor_mesh(size, kind)
	_visual(root, mesh, true)
	_collide(root, _box(Vector3(size.x, maxf(size.y, 0.2), size.z)), Vector3(0, -maxf(size.y, 0.2) * 0.5, 0))
	return root


static func wall(pos: Vector3, length: float, height: float, thickness: float = 0.8, yaw: float = 0.0, seed: int = 0) -> Node3D:
	var root := _node("Wall", pos, yaw)
	_visual(root, _wall_mesh(length, height, thickness, seed), true)
	_collide(root, _box(Vector3(length, height, thickness)), Vector3(0, height * 0.5, 0))
	return root


static func column_cluster(pos: Vector3, height: float = 6.5, yaw: float = 0.0, seed: int = 0) -> Node3D:
	var root := _node("Column", pos, yaw)
	_visual(root, _column_mesh(height, seed), true)
	var shape := CylinderShape3D.new()
	shape.radius = 0.5
	shape.height = height
	_collide(root, shape, Vector3(0, height * 0.5, 0))
	return root


static func pointed_arch(pos: Vector3, span: float, spring: float = 2.6, depth: float = 0.42, yaw: float = 0.0, seed: int = 0) -> Node3D:
	var root := _node("Arch", pos, yaw)
	_visual(root, _arch_mesh(span, spring, depth, seed), true)
	var jamb := _box(Vector3(0.42, spring, depth))
	_collide(root, jamb, Vector3(-span * 0.5 - 0.12, spring * 0.5, -depth * 0.35))
	_collide(root, jamb, Vector3(span * 0.5 + 0.12, spring * 0.5, -depth * 0.35))
	return root


static func rib_vault_bay(pos: Vector3, span_x: float, span_z: float, spring_h: float, crown_h: float, yaw: float = 0.0) -> Node3D:
	var root := _node("Vault", pos, yaw)
	_visual(root, _vault_mesh(span_x, span_z, spring_h, crown_h), true)
	var shape := SphereShape3D.new()
	shape.radius = 0.28
	_collide(root, shape, Vector3(0, crown_h - 0.35, 0))
	return root


static func stairs(pos: Vector3, width: float, steps: int = 8, rise: float = 0.16, tread: float = 0.32, yaw: float = 0.0) -> Node3D:
	var root := _node("Stairs", pos, yaw)
	_visual(root, _stair_mesh(width, steps, rise, tread), true)
	for i in steps:
		_collide(root, _box(Vector3(width, rise, tread)), Vector3(0, rise * (float(i) + 0.5), -tread * (float(i) + 0.5)))
	return root


static func lancet_window(pos: Vector3, width: float = 2.2, height: float = 5.2, yaw: float = 0.0, variant: int = 0, with_light: bool = false) -> Node3D:
	var root := _node("Window", pos, yaw)
	var parts: Array = _window_meshes(width, height, variant)
	_visual(root, parts[0], true)
	var glass := _visual(root, parts[1], false)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_collide(root, _box(Vector3(width * 0.96, height, 0.28)), Vector3(0, height * 0.5, 0))
	if with_light:
		var spot := SpotLight3D.new()
		spot.position = Vector3(0, height * 0.62, -0.7)
		spot.rotation_degrees = Vector3(-28, 0, 0)
		spot.light_color = Color(1.0, 0.58, 0.28)
		spot.light_energy = 5.0
		spot.spot_range = 14.0
		spot.spot_angle = 34.0
		spot.shadow_enabled = false
		spot.light_specular = 0.15
		spot.light_volumetric_fog_energy = 0.0
		root.add_child(spot)
	return root


## A wall with a stained window set in a real opening. The room is on local -Z.
static func window_wall(pos: Vector3, length: float, height: float, yaw: float = 0.0, seed: int = 0, sill: float = 1.8, win: Vector2 = Vector2(2.2, 5.2), with_light: bool = true) -> Node3D:
	var root := _node("WindowWall", pos, yaw)
	var side := (length - win.x) * 0.5
	for s in [-1.0, 1.0]:
		root.add_child(wall(Vector3(s * (win.x + side) * 0.5, 0, 0), side, height, 0.8, 0.0, seed + int(s)))
	root.add_child(wall(Vector3.ZERO, win.x, sill, 0.8, 0.0, seed + 2))
	root.add_child(wall(Vector3(0, sill + win.y, 0), win.x, height - sill - win.y, 0.8, 0.0, seed + 3))
	root.add_child(lancet_window(Vector3(0, sill, 0), win.x, win.y, 0.0, seed, with_light))
	return root


## Turns a prop into something the blade opens. Soft props also fall to ordinary slashes.
static func cuttable(prop: Node3D, cap: String, angle: float = -1.0, soft: bool = false) -> Sliceable:
	var s := Sliceable.new()
	s.name = prop.name if prop.name != &"" else &"Prop"
	s.transform = prop.transform
	s.cap_kind = cap
	s.required_angle_deg = angle
	s.soft = soft
	s.sfx_name = "debris_stone" if cap == "stone" else "chain_snap" if cap == "iron" else "hit_stone"
	for c in prop.get_children():
		prop.remove_child(c)
		s.add_child(c)
		if c is CollisionObject3D:
			c.collision_layer |= Layers.mask(Layers.SLICEABLE)
			c.set_meta(&"owner_node", s)
	prop.free()
	s.add_to_group(&"kit_nomerge")
	return s


static func balustrade(pos: Vector3, length: float, yaw: float = 0.0) -> Node3D:
	var root := _node("Balustrade", pos, yaw)
	_visual(root, _rail_mesh(length), true)
	var multi := _multi(_baluster_mesh(), _baluster_xf(length), true)
	multi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(multi)
	_collide(root, _box(Vector3(length, 0.95, 0.28)), Vector3(0, 0.48, 0))
	return root


static func buttress(pos: Vector3, height: float = 12.0, yaw: float = 0.0, seed: int = 0) -> Node3D:
	var root := _node("Buttress", pos, yaw)
	_visual(root, _buttress_mesh(height, seed), true)
	_collide(root, _box(Vector3(1.5, height * 0.45, 2.0)), Vector3(0, height * 0.22, 1.0))
	return root


static func candle_stand(pos: Vector3, yaw: float = 0.0) -> Node3D:
	var root := _node("CandleStand", pos, yaw)
	var parts: Array = _stand_meshes()
	_visual(root, parts[0], true)
	_visual(root, parts[1], false)
	_light(root, Vector3(0, 1.62, 0), 1.9, Color(1.0, 0.64, 0.32), 5.5, false)
	var shape := CylinderShape3D.new()
	shape.radius = 0.16
	shape.height = 1.35
	_collide(root, shape, Vector3(0, 0.67, 0))
	return root


static func candle_field(pos: Vector3, size: Vector2 = Vector2(2, 6), count: int = 24, yaw: float = 0.0, seed: int = 0) -> Node3D:
	var root := _node("Candles", pos, yaw)
	var xforms: Array[Transform3D] = []
	var colors: PackedColorArray = PackedColorArray()
	var rng_count := maxi(count, 1)
	for i in rng_count:
		var hx := MeshForge.hash01(seed * 17 + i * 3)
		var hz := MeshForge.hash01(seed * 29 + i * 5)
		var at := Vector3((hx - 0.5) * size.x, 0, (hz - 0.5) * size.y)
		var yaw_i := MeshForge.hash01(seed + i) * TAU
		var tilt := (MeshForge.hash01(seed * 3 + i) - 0.5) * 0.18
		var s := 0.75 + MeshForge.hash01(seed * 11 + i) * 0.7
		var basis := Basis(Vector3.UP, yaw_i) * Basis(Vector3(1, 0, 0.2).normalized(), tilt)
		basis = basis.scaled(Vector3(1, s, 1))
		xforms.append(Transform3D(basis, at))
		var wax := 0.75 + MeshForge.hash01(i * 13) * 0.3
		colors.append(Color(wax, wax * 0.92, wax * 0.75))
	for v in 3:
		var subset: Array[Transform3D] = []
		var cols := PackedColorArray()
		for i in xforms.size():
			if i % 3 == v:
				subset.append(xforms[i])
				cols.append(colors[i])
		if subset.is_empty():
			continue
		var pair: Array = _candle_meshes(v)
		var wax := _multi(pair[0], subset, true)
		for i in subset.size():
			wax.multimesh.set_instance_color(i, cols[i])
		wax.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(wax)
		var flame := _multi(pair[1], subset, false)
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(flame)
	_collide(root, _box(Vector3(size.x, 0.45, size.y)), Vector3(0, 0.22, 0))
	_light(root, Vector3(-size.x * 0.2, 1.0, 0), 2.0, Color(1.0, 0.62, 0.3), 7.0, false)
	if size.y > 4.0:
		_light(root, Vector3(size.x * 0.15, 0.95, size.y * 0.28), 1.5, Color(1.0, 0.55, 0.25), 6.0, false)
	return root


static func torch(pos: Vector3, yaw: float = 0.0, shadow: bool = false) -> Node3D:
	var root := _node("Torch", pos, yaw)
	var parts: Array = _torch_meshes()
	_visual(root, parts[0], true)
	_visual(root, parts[1], false)
	var light := _light(root, Vector3(0, 0.15, -0.28), 3.6, Color(1.0, 0.48, 0.16), 9.5, shadow)
	light.light_volumetric_fog_energy = 1.1 if shadow else 0.25
	_collide(root, _box(Vector3(0.25, 0.5, 0.45)), Vector3(0, 0.05, -0.12))
	return root


static func pew(pos: Vector3, length: float = 3.0, yaw: float = 0.0) -> Node3D:
	var root := _node("Pew", pos, yaw)
	_visual(root, _pew_mesh(length), true)
	_collide(root, _box(Vector3(length, 1.05, 0.55)), Vector3(0, 0.52, 0.05))
	return root


static func bone_wall(pos: Vector3, length: float, height: float, yaw: float = 0.0, seed: int = 0) -> Node3D:
	var root := _node("BoneWall", pos, yaw)
	_visual(root, _bone_backing(length, height), true)
	var skulls := _multi(_skull_mesh(), _bone_xf(length, height, seed, true), true)
	root.add_child(skulls)
	var bones := _multi(_femur_mesh(), _bone_xf(length, height, seed + 4, false), false)
	bones.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bones)
	_collide(root, _box(Vector3(length, height, 0.55)), Vector3(0, height * 0.5, 0))
	return root


static func bell_with_chains(pos: Vector3, drop: float = 4.5) -> Node3D:
	var root := _node("Bell", pos, 0.0)
	_visual(root, _bell_mesh(drop), true)
	var shape := CylinderShape3D.new()
	shape.radius = 0.78
	shape.height = 1.3
	_collide(root, shape, Vector3(0, -drop + 0.7, 0))
	return root


static func stake_with_body(pos: Vector3, yaw: float = 0.0, seed: int = 0) -> Node3D:
	var root := _node("Stake", pos, yaw)
	var parts: Array = _stake_meshes(seed)
	_visual(root, parts[0], true)
	_visual(root, parts[1], true)
	var shape := CylinderShape3D.new()
	shape.radius = 0.22
	shape.height = 2.4
	_collide(root, shape, Vector3(0, 1.2, 0))
	return root


static func wagon_wreck(pos: Vector3, yaw: float = 0.0, seed: int = 0) -> Node3D:
	var root := _node("Wagon", pos, yaw)
	var parts: Array = _wagon_meshes(seed)
	_visual(root, parts[0], true)
	_visual(root, parts[1], true)
	_collide(root, _box(Vector3(2.4, 1.1, 1.5)), Vector3(0, 0.55, 0))
	return root


static func iron_gate(pos: Vector3, width: float = 2.6, height: float = 3.8, yaw: float = 0.0) -> Node3D:
	var root := _node("Gate", pos, yaw)
	_visual(root, _gate_mesh(width, height), true)
	_collide(root, _box(Vector3(width, height, 0.18)), Vector3(0, height * 0.5, 0))
	return root


static func banner(pos: Vector3, yaw: float = 0.0, seed: int = 0) -> Node3D:
	var root := _node("Banner", pos, yaw)
	var parts: Array = _banner_meshes(seed)
	_visual(root, parts[0], true)
	var cloth := _visual(root, parts[1], false)
	cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shape := CylinderShape3D.new()
	shape.radius = 0.05
	shape.height = 3.6
	_collide(root, shape, Vector3(0, 1.8, 0))
	return root


static func rubble(pos: Vector3, radius: float = 1.3, yaw: float = 0.0, seed: int = 0) -> Node3D:
	var root := _node("Rubble", pos, yaw)
	_visual(root, _rubble_mesh(radius, seed), true)
	_collide(root, _box(Vector3(radius * 1.6, radius * 0.45, radius * 1.4)), Vector3(0, radius * 0.18, 0))
	return root


static func prie_dieu(pos: Vector3, yaw: float = 0.0) -> Node3D:
	var root := _node("PrieDieu", pos, yaw)
	_visual(root, _prie_mesh(), true)
	_collide(root, _box(Vector3(0.62, 1.15, 0.48)), Vector3(0, 0.55, 0))
	return root


static func statue(pos: Vector3, yaw: float = 0.0, seed: int = 0) -> Node3D:
	var root := _node("Statue", pos, yaw)
	_visual(root, _statue_mesh(seed), true)
	_collide(root, _box(Vector3(0.9, 3.3, 0.7)), Vector3(0, 1.65, 0))
	return root


static func blood_pool(pos: Vector3, radius: float = 0.85, yaw: float = 0.0, seed: int = 0) -> Node3D:
	var root := _node("Blood", pos, yaw)
	var mi := _visual(root, _pool_mesh(radius, seed), false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shape := CylinderShape3D.new()
	shape.radius = radius * 0.8
	shape.height = 0.06
	_collide(root, shape, Vector3(0, -0.08, 0))
	return root


static var _merged: Dictionary = {}


## Joins every still mesh under root into one per material. With a key the result is kept for the next build of the same place.
static func merge(root: Node3D, key: String = "") -> void:
	var buckets: Dictionary = {}
	var known := key != "" and _merged.has(key)
	var doomed: Array[MeshInstance3D] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node != root and node.is_in_group("kit_nomerge"):
			continue
		for child in node.get_children():
			stack.append(child)
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			if mi.mesh == null or mi.mesh.get_surface_count() == 0:
				continue
			doomed.append(mi)
			if not known:
				_pour(buckets, mi, _accum(mi, root))
	for mi in doomed:
		_rescue(mi)
		mi.queue_free()
	var sealed: Array = _merged[key] if known else []
	for b in buckets.keys():
		var data: Dictionary = buckets[b]
		var verts: PackedVector3Array = data["v"]
		if verts.is_empty():
			continue
		sealed.append([_seal(data), data["shadow"]])
	if key != "":
		_merged[key] = sealed
	for part in sealed:
		var inst := MeshInstance3D.new()
		inst.name = "Merged"
		inst.mesh = part[0]
		inst.cast_shadow = part[1]
		inst.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		root.add_child(inst)


static func _floor_mesh(size: Vector3, kind: StringName) -> ArrayMesh:
	var key := "floor:%s:%0.2f:%0.2f" % [kind, size.x, size.z]
	if _cache.has(key):
		return _cache[key]
	var forge := MeshForge.new()
	if kind == &"ash":
		_ash_ground(forge, size, 2)
		var mesh := forge.commit(KitMats.mat(&"ash_ground"))
		_cache[key] = mesh
		return mesh
	var mat := KitMats.wet_stone() if kind == &"wet" else KitMats.mat(&"stone_floor")
	forge.color = Color(0.42, 0.4, 0.38)
	forge.add_box(Vector3(0, -size.y * 0.55, 0), Vector3(size.x, size.y * 0.45, size.z))
	var mortar := 0.02
	var y_top := -0.01
	var row := 0
	var z := -size.z * 0.5
	while z < size.z * 0.5 - 0.05 and row < 80:
		var d := 0.72 + MeshForge.hash01(row * 19 + 3) * 0.55
		if z + d > size.z * 0.5:
			d = size.z * 0.5 - z
		var x := -size.x * 0.5 + (0.33 if row % 2 == 1 else 0.0)
		var guard := 0
		while x < size.x * 0.5 - 0.05 and guard < 80:
			guard += 1
			var w := 0.85 + MeshForge.hash01(row * 97 + guard * 13) * 0.7
			if x + w > size.x * 0.5:
				w = size.x * 0.5 - x
			if w < 0.15:
				break
			var sink := 0.0 if MeshForge.hash01(row + guard * 5) > 0.18 else 0.018
			var tint := 0.82 + MeshForge.hash01(row * 11 + guard) * 0.22
			forge.color = Color(tint, tint * 0.97, tint * 0.93)
			forge.add_stone(Vector3(x + w * 0.5, y_top - 0.07 - sink, z + d * 0.5), Vector3(w - mortar, 0.12, d - mortar), row * 100 + guard)
			x += w
		z += d
		row += 1
	var mesh2 := forge.commit(mat)
	_cache[key] = mesh2
	return mesh2


static func _ash_ground(forge: MeshForge, size: Vector3, seed: int) -> void:
	var nx := clampi(int(size.x / 0.9), 6, 40)
	var nz := clampi(int(size.z / 0.9), 6, 48)
	var grid: Array = []
	for iz in nz + 1:
		var row: Array[Vector3] = []
		for ix in nx + 1:
			var fx := float(ix) / float(nx) - 0.5
			var fz := float(iz) / float(nz) - 0.5
			var x := fx * size.x
			var z := fz * size.z
			var h := sin(x * 0.31 + float(seed)) * cos(z * 0.27) * 0.05
			h += sin(x * 0.9 + z * 0.6) * 0.02
			row.append(Vector3(x, h, z))
		grid.append(row)
	forge.color = Color(0.9, 0.88, 0.84)
	for iz in nz:
		for ix in nx:
			var row0: Array = grid[iz]
			var row1: Array = grid[iz + 1]
			var a: Vector3 = row0[ix]
			var b: Vector3 = row0[ix + 1]
			var c: Vector3 = row1[ix + 1]
			var d: Vector3 = row1[ix]
			forge.color = Color(0.85, 0.83, 0.8).lerp(Color(1, 0.98, 0.94), MeshForge.hash01(ix * 7 + iz * 13))
			forge.add_tri(a, d, b)
			forge.add_tri(b, d, c)
	var y0 := -size.y
	forge.color = Color(0.55, 0.52, 0.5)
	for ix in nx:
		var row0: Array = grid[0]
		var row1: Array = grid[nz]
		var a: Vector3 = row0[ix]
		var b: Vector3 = row0[ix + 1]
		forge.add_tri(a, b, Vector3(b.x, y0, b.z))
		forge.add_tri(a, Vector3(b.x, y0, b.z), Vector3(a.x, y0, a.z))
		var c: Vector3 = row1[ix]
		var d: Vector3 = row1[ix + 1]
		forge.add_tri(d, c, Vector3(c.x, y0, c.z))
		forge.add_tri(d, Vector3(c.x, y0, c.z), Vector3(d.x, y0, d.z))


static func _wall_mesh(length: float, height: float, thickness: float, seed: int) -> ArrayMesh:
	var key := "wall:%0.2f:%0.2f:%0.2f:%d" % [length, height, thickness, seed % 4]
	if _cache.has(key):
		return _cache[key]
	var forge := MeshForge.new()
	forge.color = Color(0.38, 0.36, 0.35)
	forge.add_box(Vector3(0, height * 0.5, 0), Vector3(length, height, thickness * 0.72))
	var mortar := 0.016
	var y := 0.0
	var row := 0
	while y < height - 0.03 and row < 60:
		var h := 0.34 + MeshForge.hash01(seed * 19 + row * 7) * 0.16
		if row % 5 == 4:
			h *= 0.72
		if y + h > height:
			h = height - y
		if h < 0.07:
			break
		var along := -length * 0.5
		var guard := 0
		while along < length * 0.5 - 0.04 and guard < 80:
			guard += 1
			var w := 0.58 + MeshForge.hash01(seed * 53 + row * 97 + guard * 13) * 0.85
			if row % 2 == 1 and guard == 1:
				w *= 0.55
			if along + w > length * 0.5:
				w = length * 0.5 - along
			if w < 0.12:
				break
			var proud := 0.03 if row % 5 == 4 else 0.0
			var zjit := (MeshForge.hash01(seed + row * 3 + guard) - 0.5) * 0.02
			var tint := 0.72 + MeshForge.hash01(seed * 11 + row * 17 + guard) * 0.32
			forge.color = Color(tint, tint * 0.96, tint * 0.9)
			forge.add_stone(Vector3(along + w * 0.5, y + h * 0.5, zjit), Vector3(maxf(w - mortar, 0.08), maxf(h - mortar, 0.06), thickness * (0.98 + proud)), seed + row * 131 + guard)
			along += w
		y += h
		row += 1
	var mesh := forge.commit(KitMats.mat(&"stone_wall"))
	_cache[key] = mesh
	return mesh


static func _column_mesh(height: float, seed: int) -> ArrayMesh:
	var key := "col:%0.2f:%d" % [height, seed % 4]
	if _cache.has(key):
		return _cache[key]
	var forge := MeshForge.new()
	var base_h := minf(0.58, height * 0.11)
	var cap_h := minf(0.88, height * 0.14)
	var r := 0.32
	forge.color = Color(0.7, 0.67, 0.63)
	forge.add_stone(Vector3(0, 0.1, 0), Vector3(1.32, 0.2, 1.32), seed + 1)
	var base := PackedVector2Array([
		Vector2(0.6, 0.18), Vector2(0.6, 0.24), Vector2(0.46, 0.3), Vector2(0.54, 0.38),
		Vector2(0.4, 0.48), Vector2(0.46, 0.54), Vector2(r, base_h),
	])
	forge.color = Color(0.82, 0.78, 0.74)
	forge.add_lathe(base, 14, 0.012, seed)
	var shaft := PackedVector2Array()
	var y := base_h
	var guard := 0
	var span := maxf(height - cap_h - base_h, 0.4)
	while y < height - cap_h - 0.02 and guard < 14:
		var nxt := minf(y + 1.02, height - cap_h)
		var t0 := clampf((y - base_h) / span, 0.0, 1.0)
		var t1 := clampf((nxt - base_h) / span, 0.0, 1.0)
		var e0 := 1.0 + 0.04 * sin(t0 * PI)
		var e1 := 1.0 + 0.04 * sin(t1 * PI)
		var r0 := r * lerpf(1.02, 0.92, t0) * e0
		var r1 := r * lerpf(1.02, 0.92, t1) * e1
		shaft.append(Vector2(r0, y))
		shaft.append(Vector2(r0 * 0.985, nxt - 0.035))
		shaft.append(Vector2(r1 * 0.93, nxt - 0.012))
		shaft.append(Vector2(r1, nxt))
		y = nxt
		guard += 1
	forge.color = Color(0.86, 0.82, 0.76)
	forge.add_lathe(shaft, 12, 0.015, seed + 2)
	for i in 4:
		var ang := float(i) * TAU / 4.0
		var o := Vector3(cos(ang), 0, sin(ang)) * 0.48
		forge.add_cylinder(o + Vector3(0, base_h + 0.02, 0), o + Vector3(0, height - cap_h - 0.05, 0), 0.115, 0.095, 8, 0.025, seed + i)
		forge.add_cylinder(o + Vector3(0, base_h - 0.02, 0), o + Vector3(0, base_h + 0.1, 0), 0.16, 0.11, 8)
	for i in 4:
		var ang2 := TAU * (float(i) + 0.5) / 4.0
		var o2 := Vector3(cos(ang2), 0, sin(ang2)) * 0.4
		forge.add_cylinder(o2 + Vector3(0, base_h + 0.25, 0), o2 + Vector3(0, height - cap_h - 0.2, 0), 0.07, 0.055, 6, 0.03, seed + 8 + i)
	var cap := PackedVector2Array([
		Vector2(r * 0.95, height - cap_h),
		Vector2(r * 1.08, height - cap_h + 0.1),
		Vector2(r * 1.45, height - cap_h * 0.45),
		Vector2(r * 1.7, height - cap_h * 0.28),
		Vector2(r * 1.35, height - cap_h * 0.18),
	])
	forge.color = Color(0.8, 0.76, 0.7)
	forge.add_lathe(cap, 14, 0.01, seed + 3)
	forge.add_stone(Vector3(0, height - 0.09, 0), Vector3(1.34, 0.18, 1.34), seed + 6)
	for i in 8:
		var ang3 := float(i) * TAU / 8.0 + 0.2
		var leaf := Vector3(cos(ang3), 0.45, sin(ang3)).normalized()
		var p := Vector3(cos(ang3) * r * 1.55, height - cap_h * 0.5, sin(ang3) * r * 1.55)
		forge.add_cylinder(p, p + leaf * 0.2, 0.07, 0.015, 5)
	var mesh := forge.commit(KitMats.mat(&"stone_wall"))
	_cache[key] = mesh
	return mesh


static func _arch_mesh(span: float, spring: float, depth: float, seed: int) -> ArrayMesh:
	var key := "arch:%0.2f:%0.2f:%0.2f:%d" % [span, spring, depth, seed % 3]
	if _cache.has(key):
		return _cache[key]
	var forge := MeshForge.new()
	var rise := span * 0.96
	var p0 := Vector3(-span * 0.5, spring, 0.0)
	var p1 := Vector3(span * 0.5, spring, 0.0)
	var pts := MeshForge.arch_between(p0, p1, rise, 11)
	var frames := MeshForge.mould_frames(pts, Vector3(0, 0, -1))
	forge.color = Color(0.88, 0.84, 0.78)
	forge.add_sweep(MeshForge.profile_mould(0.72), frames, Vector3(0, spring * 0.45, -1.6))
	forge.color = Color(0.74, 0.7, 0.66)
	var jw := 0.38
	forge.add_stone(Vector3(-span * 0.5 - jw * 0.15, spring * 0.5, -depth * 0.32), Vector3(jw, spring, depth), seed)
	forge.add_stone(Vector3(span * 0.5 + jw * 0.15, spring * 0.5, -depth * 0.32), Vector3(jw, spring, depth), seed + 2)
	var mesh := forge.commit(KitMats.mat(&"stone_wall"))
	_cache[key] = mesh
	return mesh


static func _vault_mesh(span_x: float, span_z: float, spring_h: float, crown_h: float) -> ArrayMesh:
	var key := "vault:%0.2f:%0.2f:%0.2f:%0.2f" % [span_x, span_z, spring_h, crown_h]
	if _cache.has(key):
		return _cache[key]
	var hx := span_x * 0.5
	var hz := span_z * 0.5
	var spring := spring_h
	var crown := maxf(crown_h, spring + 1.0)
	var trans_rise := minf(crown - spring, span_x * 0.86)
	var wall_rise := minf(crown - spring, span_z * 0.82)
	crown = maxf(crown, spring + trans_rise + 0.35)
	var a := Vector3(-hx, spring, -hz)
	var b := Vector3(hx, spring, -hz)
	var c := Vector3(hx, spring, hz)
	var d := Vector3(-hx, spring, hz)
	var k := Vector3(0, crown, 0)
	var stone := MeshForge.new()
	stone.color = Color(0.84, 0.8, 0.75)
	_web(stone, MeshForge.arch_between(a, b, trans_rise, 8), MeshForge.arch_half_to(a, k, 7), MeshForge.arch_half_to(b, k, 7), a, b, k)
	_web(stone, MeshForge.arch_between(b, c, wall_rise, 6), MeshForge.arch_half_to(b, k, 7), MeshForge.arch_half_to(c, k, 7), b, c, k)
	_web(stone, MeshForge.arch_between(c, d, trans_rise, 8), MeshForge.arch_half_to(c, k, 7), MeshForge.arch_half_to(d, k, 7), c, d, k)
	_web(stone, MeshForge.arch_between(d, a, wall_rise, 6), MeshForge.arch_half_to(d, k, 7), MeshForge.arch_half_to(a, k, 7), d, a, k)
	var ribs := MeshForge.new()
	ribs.color = Color(0.7, 0.66, 0.62)
	var heavy := MeshForge.profile_rib(0.13, 0.2)
	var light := MeshForge.profile_rib(0.1, 0.16)
	_rib(ribs, MeshForge.arch_between(a, b, trans_rise, 8), heavy, Vector3(0, 0, 1))
	_rib(ribs, MeshForge.arch_between(d, c, trans_rise, 8), heavy, Vector3(0, 0, 1))
	_rib(ribs, MeshForge.arch_between(a, d, wall_rise, 6), light, Vector3(1, 0, 0))
	_rib(ribs, MeshForge.arch_between(b, c, wall_rise, 6), light, Vector3(1, 0, 0))
	_rib(ribs, _diag(a, k, c), light, Vector3(-span_z, 0, span_x))
	_rib(ribs, _diag(b, k, d), light, Vector3(span_z, 0, span_x))
	var boss := MeshForge.new()
	boss.color = Color(0.95, 0.86, 0.6)
	boss.add_lathe(PackedVector2Array([
		Vector2(0.2, crown - 0.02), Vector2(0.28, crown - 0.12), Vector2(0.14, crown - 0.3),
		Vector2(0.07, crown - 0.48), Vector2(0.015, crown - 0.56),
	]), 10, 0.0, 1)
	var mesh := ArrayMesh.new()
	_push(mesh, stone, KitMats.mat(&"stone_wall"))
	_push(mesh, ribs, KitMats.mat(&"stone_wall"))
	_push(mesh, boss, KitMats.mat(&"gold_leaf"))
	_cache[key] = mesh
	return mesh


static func _web(forge: MeshForge, arch: PackedVector3Array, left: PackedVector3Array, right: PackedVector3Array, a: Vector3, b: Vector3, k: Vector3) -> void:
	var n := 9
	var m := 7
	var grid: Array = []
	for j in m + 1:
		var row: Array[Vector3] = []
		var t := float(j) / float(m)
		for i in n + 1:
			var s := float(i) / float(n)
			var p_arch := MeshForge.sample_curve(arch, s)
			var p_left := MeshForge.sample_curve(left, t)
			var p_right := MeshForge.sample_curve(right, t)
			var delta: Vector3 = (p_left - a.lerp(k, t)).lerp(p_right - b.lerp(k, t), s)
			var p := p_arch.lerp(k, t) + delta
			p.y += sin(s * PI) * sin(t * PI) * 0.06
			row.append(p)
		grid.append(row)
	for j in m:
		var row0: Array = grid[j]
		var row1: Array = grid[j + 1]
		for i in n:
			var a0: Vector3 = row0[i]
			var b0: Vector3 = row0[i + 1]
			var c0: Vector3 = row1[i + 1]
			var d0: Vector3 = row1[i]
			var mid := (a0 + b0 + c0 + d0) * 0.25
			var want := k - mid
			want.y -= 1.4
			var face := (b0 - a0).cross(d0 - a0)
			if face.dot(want) < 0.0:
				forge.add_tri(a0, d0, b0)
				forge.add_tri(b0, d0, c0)
			else:
				forge.add_tri(a0, b0, d0)
				forge.add_tri(b0, c0, d0)


static func _rib(forge: MeshForge, pts: PackedVector3Array, profile: PackedVector2Array, plane_n: Vector3) -> void:
	if pts.size() < 3:
		return
	var frames := MeshForge.rib_frames(pts, plane_n)
	for i in frames.size():
		frames[i].origin += frames[i].basis.y * 0.025
	var mid := frames[frames.size() / 2]
	forge.add_sweep(profile, frames, mid.origin + mid.basis.y * 0.4)


static func _diag(a: Vector3, k: Vector3, c: Vector3) -> PackedVector3Array:
	var left := MeshForge.arch_half_to(a, k, 7)
	var right := MeshForge.arch_half_to(c, k, 7)
	var out := PackedVector3Array()
	for p in left:
		out.append(p)
	for i in range(right.size() - 2, -1, -1):
		out.append(right[i])
	return out


static func _window_meshes(width: float, height: float, variant: int) -> Array:
	var key := "win:%0.2f:%0.2f:%d" % [width, height, variant % 2]
	if _cache.has(key):
		return _cache[key]
	var thick := 1.15
	var span := width - 0.56
	var rise := span * 1.05
	var spring := maxf(height - rise - 0.05, height * 0.42)
	var stone := MeshForge.new()
	stone.color = Color(0.8, 0.76, 0.7)
	var y := 0.0
	var row := 0
	while y < height - 0.04 and row < 80:
		var h := 0.17 + MeshForge.hash01(row * 5 + variant) * 0.05
		if y + h > height:
			h = height - y
		var x := -width * 0.5
		var guard := 0
		while x < width * 0.5 - 0.04 and guard < 40:
			guard += 1
			var w := 0.15 + MeshForge.hash01(row * 9 + guard) * 0.10
			if x + w > width * 0.5:
				w = width * 0.5 - x
			var cx := x + w * 0.5
			var cy := y + h * 0.5
			if not _in_opening(cx, cy, span, spring, rise):
				var tint := 0.75 + MeshForge.hash01(row * 3 + guard * 8) * 0.25
				stone.color = Color(tint, tint * 0.96, tint * 0.9)
				stone.add_stone(Vector3(cx, cy, 0), Vector3(maxf(w - 0.02, 0.08), maxf(h - 0.015, 0.06), thick), row * 20 + guard + variant)
			x += w
		y += h
		row += 1
	var p0 := Vector3(-span * 0.5, spring, -thick * 0.42)
	var p1 := Vector3(span * 0.5, spring, -thick * 0.42)
	var arch := MeshForge.arch_between(p0, p1, rise, 10)
	stone.color = Color(0.9, 0.86, 0.8)
	stone.add_sweep(MeshForge.profile_mould(0.42), MeshForge.mould_frames(arch, Vector3(0, 0, -1)), Vector3(0, spring, -2))
	_tracery(stone, span, spring, rise, thick)
	var glass := MeshForge.new()
	_glass_fan(glass, span * 0.92, spring, rise * 0.96, variant, -0.05)
	var shaft := MeshForge.new()
	shaft.color = Color.WHITE
	_shaft_ribbon(shaft, Vector3(0, spring + rise * 0.35, -thick * 0.55), 8.5, span * 0.42, span * 1.15)
	var surround := ArrayMesh.new()
	_push(surround, stone, KitMats.mat(&"stone_wall"))
	var glass_mesh := glass.commit(KitMats.glass(variant))
	var shaft_mesh := shaft.commit(KitMats.shaft(Color(1.0, 0.42, 0.22), 0.10))
	var built: Array = [surround, glass_mesh, shaft_mesh]
	_cache[key] = built
	return built


static func _in_opening(x: float, y: float, span: float, spring: float, rise: float) -> bool:
	var half := span * 0.5
	if absf(x) > half - 0.02:
		return false
	if y < spring - 0.02:
		return y > 0.12
	var radius := (rise * rise) / span + span * 0.25
	var left := Vector2(-half + radius, spring)
	var right := Vector2(half - radius, spring)
	var p := Vector2(x, y)
	return p.distance_to(left) < radius - 0.08 and p.distance_to(right) < radius - 0.08 and y < spring + rise


static func _tracery(forge: MeshForge, span: float, spring: float, rise: float, thick: float) -> void:
	var z := -thick * 0.48
	forge.color = Color(0.78, 0.74, 0.68)
	forge.add_cylinder(Vector3(0, 0.18, z), Vector3(0, spring + rise * 0.62, z), 0.055, 0.04, 6)
	var half := span * 0.46
	var inner_rise := half * 1.15
	var left0 := Vector3(-half, 0.2, z)
	var left1 := Vector3(-0.06, 0.2, z)
	var right0 := Vector3(0.06, 0.2, z)
	var right1 := Vector3(half, 0.2, z)
	var slim := PackedVector2Array([Vector2(0, 0), Vector2(0.02, 0.05), Vector2(0.07, 0.07), Vector2(0.11, 0.02), Vector2(0.11, 0)])
	forge.add_sweep(slim, MeshForge.mould_frames(MeshForge.arch_between(left0, left1, inner_rise, 6), Vector3(0, 0, -1)), Vector3(-0.2, 1, -2))
	forge.add_sweep(slim, MeshForge.mould_frames(MeshForge.arch_between(right0, right1, inner_rise, 6), Vector3(0, 0, -1)), Vector3(0.2, 1, -2))
	var oculus_y := spring + rise * 0.72
	var frames: Array[Transform3D] = []
	var ring := 0.22
	for i in 16:
		var a := TAU * float(i) / 15.0
		var p := Vector3(cos(a) * ring, oculus_y + sin(a) * ring, z)
		var tangent := Vector3(-sin(a), cos(a), 0).normalized()
		var radial := Vector3(cos(a), sin(a), 0)
		frames.append(Transform3D(Basis(radial, Vector3(0, 0, -1), tangent).orthonormalized(), p))
	frames.append(frames[0])
	forge.add_sweep(MeshForge.profile_circle(0.035, 5), frames, Vector3(0, oculus_y, -2))


static func _glass_fan(forge: MeshForge, span: float, spring: float, rise: float, variant: int, z: float) -> void:
	var cols := 6
	var rows := 10
	for j in rows:
		for i in cols:
			var u0 := float(i) / float(cols)
			var u1 := float(i + 1) / float(cols)
			var v0 := float(j) / float(rows)
			var v1 := float(j + 1) / float(rows)
			var p00 := _glass_point(u0, v0, span, spring, rise, z)
			var p10 := _glass_point(u1, v0, span, spring, rise, z)
			var p11 := _glass_point(u1, v1, span, spring, rise, z)
			var p01 := _glass_point(u0, v1, span, spring, rise, z)
			if Vector3.INF in [p00, p10, p11, p01]:
				continue
			forge.color = _glass_tint((u0 + u1) * 0.5, (v0 + v1) * 0.5, variant)
			forge.add_quad_uv(p00, p10, p11, p01, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1))


static func _glass_point(u: float, v: float, span: float, spring: float, rise: float, z: float) -> Vector3:
	var x := lerpf(-span * 0.5, span * 0.5, u)
	var y := lerpf(0.08, spring + rise - 0.04, v)
	if not _in_opening(x, y, span, spring, rise) and y > spring:
		return Vector3.INF
	return Vector3(x, y, z)


static func _glass_tint(u: float, v: float, variant: int) -> Color:
	var d := Vector2(u - 0.5, (v - 0.74) * 0.85).length()
	if d < 0.07:
		return Color(1.35, 1.15, 0.7)
	if d < 0.12:
		return Color(0.95, 0.86, 0.62)
	if absf(u - 0.5) < 0.045:
		return Color(0.9, 0.82, 0.6)
	if variant % 2 == 1 and absf(v - 0.4) < 0.035:
		return Color(1.1, 0.85, 0.4)
	if MeshForge.hash01(int(u * 40.0) + int(v * 30.0) + variant) > 0.82:
		return Color(0.55, 0.14, 0.1)
	return Color(0.72, 0.1, 0.07)


static func _shaft_ribbon(forge: MeshForge, origin: Vector3, length: float, w0: float, w1: float) -> void:
	var steps := 5
	for k in 2:
		for i in steps:
			var t0 := float(i) / float(steps)
			var t1 := float(i + 1) / float(steps)
			var p0 := origin + Vector3(0, -t0 * t0 * length * 0.34, -t0 * length)
			var p1 := origin + Vector3(0, -t1 * t1 * length * 0.34, -t1 * length)
			var a0 := lerpf(w0, w1, t0)
			var a1 := lerpf(w0, w1, t1)
			var uv0 := Vector2(0, t0)
			var uv1 := Vector2(1, t0)
			var uv2 := Vector2(1, t1)
			var uv3 := Vector2(0, t1)
			if k == 0:
				forge.add_quad_uv(p0 + Vector3(-a0, 0, 0), p0 + Vector3(a0, 0, 0), p1 + Vector3(a1, 0, 0), p1 + Vector3(-a1, 0, 0), uv0, uv1, uv2, uv3)
			else:
				forge.add_quad_uv(p0 + Vector3(0, -a0 * 0.45, 0), p0 + Vector3(0, a0 * 0.45, 0), p1 + Vector3(0, a1 * 0.45, 0), p1 + Vector3(0, -a1 * 0.45, 0), uv0, uv1, uv2, uv3)


static func _stair_mesh(width: float, steps: int, rise: float, tread: float) -> ArrayMesh:
	var key := "stair:%0.2f:%d:%0.2f:%0.2f" % [width, steps, rise, tread]
	if _cache.has(key):
		return _cache[key]
	var forge := MeshForge.new()
	for i in steps:
		var sag := 0.008 * sin(float(i) * 1.3)
		forge.color = Color(0.8, 0.76, 0.72).lerp(Color(0.95, 0.9, 0.84), MeshForge.hash01(i * 9))
		var c := Vector3(0, rise * (float(i) + 0.5) - sag, -tread * (float(i) + 0.5))
		forge.add_stone(c, Vector3(width, rise * 0.92, tread * 0.98), 20 + i)
		forge.color = Color(0.7, 0.66, 0.62)
		forge.add_stone(c + Vector3(0, rise * 0.15, -tread * 0.42), Vector3(width * 0.98, rise * 0.35, tread * 0.12), 40 + i)
	var mesh := forge.commit(KitMats.mat(&"stone_floor"))
	_cache[key] = mesh
	return mesh


static func _rail_mesh(length: float) -> ArrayMesh:
	var key := "rail:%0.2f" % length
	if _cache.has(key):
		return _cache[key]
	var forge := MeshForge.new()
	forge.color = Color(0.78, 0.74, 0.7)
	forge.add_stone(Vector3(0, 0.08, 0), Vector3(length, 0.16, 0.22), 3)
	forge.add_stone(Vector3(0, 0.9, 0), Vector3(length, 0.1, 0.2), 4)
	forge.add_stone(Vector3(-length * 0.5 + 0.08, 0.48, 0), Vector3(0.16, 0.96, 0.24), 5)
	forge.add_stone(Vector3(length * 0.5 - 0.08, 0.48, 0), Vector3(0.16, 0.96, 0.24), 6)
	var mesh := forge.commit(KitMats.mat(&"stone_wall"))
	_cache[key] = mesh
	return mesh


static func _baluster_mesh() -> ArrayMesh:
	if _cache.has("baluster"):
		return _cache["baluster"]
	var forge := MeshForge.new()
	forge.color = Color(0.84, 0.8, 0.74)
	forge.add_lathe(PackedVector2Array([
		Vector2(0.055, 0.16), Vector2(0.07, 0.22), Vector2(0.04, 0.34), Vector2(0.055, 0.5),
		Vector2(0.032, 0.66), Vector2(0.05, 0.78), Vector2(0.04, 0.84),
	]), 6, 0.02, 2)
	var mesh := forge.commit(KitMats.mat(&"stone_wall"))
	_cache["baluster"] = mesh
	return mesh


static func _baluster_xf(length: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var n := maxi(int(length / 0.28) - 1, 1)
	for i in n:
		var x := lerpf(-length * 0.5 + 0.24, length * 0.5 - 0.24, float(i) / float(max(n - 1, 1)))
		var s := 0.92 + MeshForge.hash01(i * 5) * 0.12
		out.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1, s, 1)), Vector3(x, 0, 0)))
	return out


static func _buttress_mesh(height: float, seed: int) -> ArrayMesh:
	var key := "butt:%0.2f:%d" % [height, seed % 3]
	if _cache.has(key):
		return _cache[key]
	var forge := MeshForge.new()
	var stages: Array = [[0.0, 0.42, 1.6, 2.2], [0.48, 0.74, 1.2, 1.45], [0.8, 0.95, 0.85, 0.85]]
	for s in stages.size():
		var st: Array = stages[s]
		var y0 := float(st[0]) * height
		var y1 := float(st[1]) * height
		var w := float(st[2])
		var d := float(st[3])
		forge.color = Color(0.72, 0.68, 0.64).lerp(Color(0.9, 0.86, 0.8), float(s) * 0.15)
		forge.add_stone(Vector3(0, (y0 + y1) * 0.5, d * 0.5), Vector3(w, y1 - y0, d), seed + s * 9)
		if s + 1 < stages.size():
			var nxt: Array = stages[s + 1]
			_slope(forge, y1, float(nxt[0]) * height, d, float(nxt[3]), w * 0.92)
	var cap_y := height * 0.95
	_slope(forge, cap_y, height, 0.85, 0.05, 0.7)
	var mesh := forge.commit(KitMats.mat(&"stone_wall"))
	_cache[key] = mesh
	return mesh


static func _slope(forge: MeshForge, y0: float, y1: float, depth0: float, depth1: float, width: float) -> void:
	var x0 := -width * 0.5
	var x1 := width * 0.5
	var a := Vector3(x0, y0, 0)
	var b := Vector3(x1, y0, 0)
	var c := Vector3(x1, y0, depth0)
	var d := Vector3(x0, y0, depth0)
	var e := Vector3(x0, y1, 0)
	var f := Vector3(x1, y1, 0)
	var g := Vector3(x1, y1, depth1)
	var h := Vector3(x0, y1, depth1)
	forge.add_tri(e, f, g)
	forge.add_tri(e, g, h)
	forge.add_tri(d, h, g)
	forge.add_tri(d, g, c)
	forge.add_tri(a, e, h)
	forge.add_tri(a, h, d)
	forge.add_tri(b, c, g)
	forge.add_tri(b, g, f)


static func _stand_meshes() -> Array:
	if _cache.has("stand"):
		return _cache["stand"]
	var iron := MeshForge.new()
	iron.color = Color(0.85, 0.8, 0.75)
	iron.add_cylinder(Vector3(0, 0.02, 0), Vector3(0, 0.06, 0), 0.16, 0.14, 8)
	iron.add_lathe(PackedVector2Array([
		Vector2(0.045, 0.06), Vector2(0.06, 0.2), Vector2(0.035, 0.45), Vector2(0.07, 0.62),
		Vector2(0.03, 0.9), Vector2(0.055, 1.05), Vector2(0.08, 1.12), Vector2(0.04, 1.18),
	]), 8, 0.01, 1)
	var pair: Array = _candle_meshes(1)
	var wax: ArrayMesh = pair[0]
	var flame: ArrayMesh = pair[1]
	var stand := ArrayMesh.new()
	_push(stand, iron, KitMats.mat(&"iron_rust"))
	var lifted := _offset_mesh(wax, Vector3(0, 1.16, 0))
	_append_mesh(stand, lifted)
	var flame_up := _offset_mesh(flame, Vector3(0, 1.16, 0))
	var built: Array = [stand, flame_up]
	_cache["stand"] = built
	return built


static func _candle_meshes(variant: int) -> Array:
	var key := "candle%d" % variant
	if _cache.has(key):
		return _cache[key]
	var h := 0.42 + float(variant) * 0.16
	var sag := (float(variant) - 1.0) * 0.035
	var wax := MeshForge.new()
	wax.color = Color(0.95, 0.9, 0.75)
	var rings := 7
	var prev := Vector3.ZERO
	var prev_r := 0.046
	for i in rings:
		var t := float(i) / float(rings - 1)
		var p := Vector3(sag * t * t, t * h, sag * 0.2 * t)
		var rad := lerpf(0.046, 0.03, t)
		if t > 0.4 and t < 0.72:
			rad += 0.008
		if i > 0:
			wax.add_cylinder(prev, p, prev_r, rad, 6, 0.015, variant + i)
		prev = p
		prev_r = rad
	wax.add_cylinder(prev + Vector3(0.03, -0.02, 0), prev + Vector3(0.045, -0.1, 0.01), 0.012, 0.004, 5)
	wax.add_cylinder(prev + Vector3(-0.02, -0.04, 0.02), prev + Vector3(-0.03, -0.12, 0.03), 0.01, 0.003, 4)
	wax.add_disc(Vector3(0, 0.005, 0), Vector3.UP, 0.09, 8)
	wax.color = Color(0.15, 0.12, 0.1)
	wax.add_cylinder(prev, prev + Vector3(0, 0.02, 0), 0.004, 0.003, 4)
	var flame := MeshForge.new()
	flame.color = Color.WHITE
	var tip := prev.y
	var fw := 0.028
	var fh := 0.09
	flame.add_quad_uv(Vector3(-fw, tip, 0), Vector3(fw, tip, 0), Vector3(fw * 0.35, tip + fh, 0), Vector3(-fw * 0.35, tip + fh, 0), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	flame.add_quad_uv(Vector3(0, tip, -fw), Vector3(0, tip, fw), Vector3(0, tip + fh, fw * 0.35), Vector3(0, tip + fh, -fw * 0.35), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	var built: Array = [wax.commit(KitMats.mat(&"wax")), flame.commit(KitMats.flame())]
	_cache[key] = built
	return built


static func _torch_meshes() -> Array:
	if _cache.has("torch"):
		return _cache["torch"]
	var iron := MeshForge.new()
	iron.color = Color(0.8, 0.75, 0.7)
	iron.add_cylinder(Vector3(0, 0, 0.05), Vector3(0, 0, -0.22), 0.04, 0.025, 6)
	iron.add_cylinder(Vector3(0, -0.08, -0.18), Vector3(0, 0.12, -0.28), 0.07, 0.09, 7)
	var wood := MeshForge.new()
	wood.color = Color(0.7, 0.64, 0.55)
	wood.add_cylinder(Vector3(0, -0.02, -0.2), Vector3(0.02, 0.16, -0.32), 0.045, 0.03, 5, 0.08, 3)
	var holder := ArrayMesh.new()
	_push(holder, iron, KitMats.mat(&"iron_rust"))
	_push(holder, wood, KitMats.mat(&"wood_old"))
	var flame := MeshForge.new()
	flame.color = Color.WHITE
	var tip := Vector3(0.02, 0.18, -0.34)
	flame.add_quad_uv(tip + Vector3(-0.07, 0, 0), tip + Vector3(0.07, 0, 0), tip + Vector3(0.03, 0.22, -0.02), tip + Vector3(-0.03, 0.22, -0.02), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	flame.add_quad_uv(tip + Vector3(0, 0, -0.07), tip + Vector3(0, 0, 0.07), tip + Vector3(-0.02, 0.22, 0.03), tip + Vector3(-0.02, 0.22, -0.03), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	var built: Array = [holder, flame.commit(KitMats.flame())]
	_cache["torch"] = built
	return built


static func _pew_mesh(length: float) -> ArrayMesh:
	var key := "pew:%0.2f" % length
	if _cache.has(key):
		return _cache[key]
	var forge := MeshForge.new()
	forge.color = Color(0.78, 0.7, 0.58)
	var end := PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.46, 0.0), Vector2(0.5, 0.12), Vector2(0.34, 0.16),
		Vector2(0.52, 0.42), Vector2(0.52, 0.5), Vector2(0.18, 0.5), Vector2(0.16, 1.02),
		Vector2(0.06, 1.12), Vector2(-0.02, 1.0), Vector2(0.02, 0.5), Vector2(-0.02, 0.0),
	])
	_extrude_yz(forge, end, -length * 0.5, -length * 0.5 + 0.07)
	_extrude_yz(forge, end, length * 0.5 - 0.07, length * 0.5)
	forge.add_stone(Vector3(0, 0.47, 0.16), Vector3(length - 0.12, 0.06, 0.34), 3)
	forge.add_stone(Vector3(0, 0.78, -0.02), Vector3(length - 0.12, 0.42, 0.06), 4)
	forge.add_stone(Vector3(0, 0.16, 0.36), Vector3(length - 0.16, 0.08, 0.1), 5)
	var mesh := forge.commit(KitMats.mat(&"wood_old"))
	_cache[key] = mesh
	return mesh


static func _extrude_yz(forge: MeshForge, poly: PackedVector2Array, x0: float, x1: float) -> void:
	var n := poly.size()
	for i in n:
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n]
		var a0 := Vector3(x0, a.y, a.x)
		var b0 := Vector3(x0, b.y, b.x)
		var a1 := Vector3(x1, a.y, a.x)
		var b1 := Vector3(x1, b.y, b.x)
		forge.add_tri(a0, b0, b1)
		forge.add_tri(a0, b1, a1)
	for i in range(1, n - 1):
		var o := Vector3(x0, poly[0].y, poly[0].x)
		var p := Vector3(x0, poly[i].y, poly[i].x)
		var q := Vector3(x0, poly[i + 1].y, poly[i + 1].x)
		forge.add_tri(o, q, p)
		var o2 := Vector3(x1, poly[0].y, poly[0].x)
		var p2 := Vector3(x1, poly[i].y, poly[i].x)
		var q2 := Vector3(x1, poly[i + 1].y, poly[i + 1].x)
		forge.add_tri(o2, p2, q2)


static func _bone_backing(length: float, height: float) -> ArrayMesh:
	var key := "boneb:%0.2f:%0.2f" % [length, height]
	if _cache.has(key):
		return _cache[key]
	var forge := MeshForge.new()
	forge.color = Color(0.62, 0.58, 0.52)
	forge.add_stone(Vector3(0, height * 0.5, 0.08), Vector3(length, height, 0.28), 2)
	var mesh := forge.commit(KitMats.mat(&"bone_wall"))
	_cache[key] = mesh
	return mesh


static func _skull_mesh() -> ArrayMesh:
	if _cache.has("skull"):
		return _cache["skull"]
	var forge := MeshForge.new()
	forge.color = Color(0.95, 0.9, 0.8)
	forge.add_ellipsoid(Vector3(0, 0.02, 0), Vector3(0.11, 0.125, 0.12), 8, 6)
	forge.color = Color(0.35, 0.28, 0.24)
	forge.add_ellipsoid(Vector3(-0.038, 0.02, -0.09), Vector3(0.026, 0.032, 0.02), 6, 4)
	forge.add_ellipsoid(Vector3(0.038, 0.02, -0.09), Vector3(0.026, 0.032, 0.02), 6, 4)
	forge.add_ellipsoid(Vector3(0, -0.02, -0.1), Vector3(0.018, 0.028, 0.018), 5, 4)
	forge.color = Color(0.98, 0.95, 0.88)
	forge.add_box(Vector3(0, -0.075, -0.09), Vector3(0.09, 0.02, 0.025))
	var mesh := forge.commit(KitMats.mat(&"bone_wall"))
	_cache["skull"] = mesh
	return mesh


static func _femur_mesh() -> ArrayMesh:
	if _cache.has("femur"):
		return _cache["femur"]
	var forge := MeshForge.new()
	forge.color = Color(0.9, 0.86, 0.76)
	forge.add_cylinder(Vector3(-0.16, -0.03, 0), Vector3(0.16, 0.03, 0), 0.028, 0.02, 5)
	forge.add_cylinder(Vector3(-0.14, 0.05, 0.01), Vector3(0.15, -0.04, 0), 0.024, 0.018, 5)
	var mesh := forge.commit(KitMats.mat(&"bone_wall"))
	_cache["femur"] = mesh
	return mesh


static func _bone_xf(length: float, height: float, seed: int, skulls: bool) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var cols := maxi(int(length / (0.32 if skulls else 0.36)), 1)
	var rows := maxi(int(height / (0.36 if skulls else 0.32)), 1)
	for r in rows:
		if skulls and r % 2 == 1:
			continue
		if not skulls and r % 2 == 0:
			continue
		for c in cols:
			var u := (float(c) + 0.5) / float(cols) - 0.5
			var v := (float(r) + 0.5) / float(rows)
			var x := u * length * 0.92
			var y := 0.12 + v * (height - 0.2)
			var yaw := (MeshForge.hash01(seed + r * 5 + c) - 0.5) * 0.4
			var s := 0.85 + MeshForge.hash01(seed * 3 + r + c * 7) * 0.35
			out.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3(x, y, -0.18)))
	return out


static func _bell_mesh(drop: float) -> ArrayMesh:
	var key := "bell:%0.2f" % drop
	if _cache.has(key):
		return _cache[key]
	var forge := MeshForge.new()
	var lip := -drop
	forge.color = Color(0.75, 0.7, 0.62)
	forge.add_lathe(PackedVector2Array([
		Vector2(0.06, lip + 1.42), Vector2(0.14, lip + 1.32), Vector2(0.1, lip + 1.2),
		Vector2(0.22, lip + 1.08), Vector2(0.38, lip + 0.82), Vector2(0.55, lip + 0.4),
		Vector2(0.72, lip + 0.12), Vector2(0.8, lip + 0.03), Vector2(0.7, lip + 0.01),
		Vector2(0.55, lip + 0.16), Vector2(0.36, lip + 0.55), Vector2(0.2, lip + 0.95), Vector2(0.08, lip + 1.25),
	]), 16, 0.008, 2)
	forge.color = Color(0.55, 0.5, 0.45)
	forge.add_cylinder(Vector3(0, lip + 0.9, 0), Vector3(0, lip + 0.15, 0), 0.03, 0.07, 6)
	var crown := Vector3(0, lip + 1.32, 0)
	for k in 3:
		var ang := float(k) * TAU / 3.0
		var at := crown + Vector3(cos(ang) * 0.18, 0.05, sin(ang) * 0.18)
		_chain(forge, Vector3.ZERO, at, 0.18 + 0.04 * float(k))
	var mesh := forge.commit(KitMats.mat(&"iron_rust"))
	_cache[key] = mesh
	return mesh


static func _chain(forge: MeshForge, a: Vector3, b: Vector3, sag: float) -> void:
	var links := 14
	for i in links:
		var t0 := float(i) / float(links)
		var t1 := float(i + 1) / float(links)
		var p0 := _catenary(a, b, sag, t0)
		var p1 := _catenary(a, b, sag, t1)
		var mid := (p0 + p1) * 0.5
		var dir := (p1 - p0).normalized()
		var axis := dir.cross(Vector3.UP)
		if axis.length_squared() < 1e-6:
			axis = Vector3.RIGHT
		axis = axis.normalized()
		if i % 2 == 0:
			axis = dir.cross(axis).normalized()
		var side := dir.cross(axis).normalized()
		var reach := 0.035
		var thick := 0.008
		forge.add_cylinder(mid - axis * reach, mid + axis * reach, thick, thick, 4)
		forge.add_cylinder(mid - side * reach * 0.65, mid + side * reach * 0.65, thick, thick, 4)


static func _catenary(a: Vector3, b: Vector3, sag: float, t: float) -> Vector3:
	var p := a.lerp(b, t)
	p.y -= sin(t * PI) * sag
	return p


static func _stake_meshes(seed: int) -> Array:
	var key := "stake%d" % (seed % 4)
	if _cache.has(key):
		return _cache[key]
	var lean := (MeshForge.hash01(seed) - 0.5) * 0.25
	var wood := MeshForge.new()
	wood.color = Color(0.72, 0.66, 0.56)
	wood.add_cylinder(Vector3(0, 0, 0), Vector3(lean, 2.45, 0.04), 0.09, 0.04, 6, 0.06, seed)
	wood.add_cylinder(Vector3(lean, 2.45, 0.04), Vector3(lean * 1.05, 2.85, 0.02), 0.04, 0.0, 5)
	var body := MeshForge.new()
	var side := -1.0 if seed % 2 == 0 else 1.0
	body.color = Color(0.7, 0.62, 0.58)
	body.add_cylinder(Vector3(0.02, 1.12, -0.02), Vector3(0.08 * side, 1.55, -0.18), 0.15, 0.11, 7, 0.06, seed)
	body.add_ellipsoid(Vector3(0.12 * side, 1.5, -0.28), Vector3(0.11, 0.13, 0.12), 7, 5)
	body.add_cylinder(Vector3(-0.08, 1.48, -0.08), Vector3(-0.2, 1.15, 0.08), 0.045, 0.035, 5)
	body.add_cylinder(Vector3(0.1, 1.42, -0.1), Vector3(0.22, 1.05, 0.02), 0.045, 0.032, 5)
	body.add_cylinder(Vector3(-0.05, 1.05, -0.02), Vector3(-0.1, 0.62, -0.16), 0.07, 0.05, 5)
	body.add_cylinder(Vector3(-0.1, 0.62, -0.16), Vector3(-0.06, 0.12, -0.08), 0.05, 0.04, 5)
	body.add_cylinder(Vector3(0.06, 1.02, -0.04), Vector3(0.14, 0.55, -0.2), 0.07, 0.05, 5)
	body.add_cylinder(Vector3(0.14, 0.55, -0.2), Vector3(0.08, 0.08, -0.1), 0.05, 0.038, 5)
	var cloth := MeshForge.new()
	cloth.color = Color(0.65, 0.6, 0.58)
	cloth.add_ellipsoid(Vector3(0.1 * side, 1.62, -0.22), Vector3(0.16, 0.1, 0.16), 7, 5)
	cloth.add_cylinder(Vector3(0, 1.15, -0.04), Vector3(0.04 * side, 0.85, -0.1), 0.2, 0.16, 7, 0.04, seed)
	var iron := MeshForge.new()
	iron.color = Color(0.8, 0.78, 0.74)
	for i in 8:
		var a0 := TAU * float(i) / 8.0
		var a1 := TAU * float(i + 1) / 8.0
		iron.add_cylinder(Vector3(cos(a0) * 0.18, 1.4, sin(a0) * 0.12), Vector3(cos(a1) * 0.18, 1.4, sin(a1) * 0.12), 0.008, 0.008, 4)
	var flesh_mesh := ArrayMesh.new()
	_push(flesh_mesh, body, KitMats.mat(&"flesh"))
	_push(flesh_mesh, cloth, KitMats.mat(&"cloth_red"))
	var wood_mesh := ArrayMesh.new()
	_push(wood_mesh, wood, KitMats.mat(&"wood_old"))
	_push(wood_mesh, iron, KitMats.mat(&"iron_rust"))
	var built: Array = [wood_mesh, flesh_mesh]
	_cache[key] = built
	return built


static func _wagon_meshes(seed: int) -> Array:
	var key := "wagon%d" % (seed % 2)
	if _cache.has(key):
		return _cache[key]
	var wood := MeshForge.new()
	wood.color = Color(0.7, 0.64, 0.54)
	var tilt := Basis(Vector3(1, 0, 0), -0.22 if seed % 2 == 0 else 0.18)
	for i in 5:
		var x := lerpf(-0.7, 0.7, float(i) / 4.0)
		var gap := 0.02 * float(i % 2)
		_box_xf(wood, Transform3D(tilt, Vector3(x, 0.72 + gap, 0.05 * float(seed % 2))), Vector3(0.16, 0.05, 1.35))
	wood.add_cylinder(Vector3(-0.85, 0.55, 0.15), Vector3(0.9, 0.42, -0.05), 0.06, 0.06, 6)
	wood.add_cylinder(Vector3(0, 0.5, 0.7), Vector3(0.3, 0.15, 1.55), 0.05, 0.04, 5, 0.05, seed)
	_wheel(wood, Vector3(-0.95, 0.62, 0.15), 0.62, Vector3(1, 0.1, 0.1), seed)
	_wheel(wood, Vector3(1.15, 0.28, -0.35), 0.62, Vector3(0.3, 1, 0.2), seed + 1)
	var iron := MeshForge.new()
	iron.color = Color(0.8, 0.75, 0.7)
	iron.add_cylinder(Vector3(-0.95, 0.62, 0.15), Vector3(1.05, 0.4, -0.05), 0.035, 0.035, 5)
	var wood_mesh := wood.commit(KitMats.mat(&"wood_old"))
	var iron_mesh := iron.commit(KitMats.mat(&"iron_rust"))
	var built: Array = [wood_mesh, iron_mesh]
	_cache[key] = built
	return built


static func _wheel(forge: MeshForge, center: Vector3, radius: float, axis: Vector3, seed: int) -> void:
	var axle := axis.normalized()
	var up := Vector3.UP if absf(axle.dot(Vector3.UP)) < 0.85 else Vector3.FORWARD
	var u := axle.cross(up).normalized()
	var v := axle.cross(u).normalized()
	var frames: Array[Transform3D] = []
	var n := 12
	for i in n + 1:
		var a := TAU * float(i % n) / float(n)
		var radial := u * cos(a) + v * sin(a)
		var p := center + radial * radius
		var tangent := (-u * sin(a) + v * cos(a)).normalized()
		frames.append(Transform3D(Basis(radial, axle, tangent).orthonormalized(), p))
	forge.add_sweep(MeshForge.profile_circle(0.04, 5), frames, center + axle)
	for s in 6:
		var a2 := TAU * float(s) / 6.0 + float(seed) * 0.01
		var dir := u * cos(a2) + v * sin(a2)
		forge.add_cylinder(center, center + dir * (radius - 0.05), 0.018, 0.014, 4)


static func _gate_mesh(width: float, height: float) -> ArrayMesh:
	var key := "gate:%0.2f:%0.2f" % [width, height]
	if _cache.has(key):
		return _cache[key]
	var forge := MeshForge.new()
	forge.color = Color(0.78, 0.74, 0.68)
	var bars := maxi(int(width / 0.16), 4)
	for i in bars:
		var t := float(i) / float(bars - 1)
		var x := lerpf(-width * 0.5 + 0.06, width * 0.5 - 0.06, t)
		var lean := (MeshForge.hash01(i * 11) - 0.5) * 0.03
		forge.add_cylinder(Vector3(x, 0.02, lean), Vector3(x + lean, height * 0.86, 0), 0.018, 0.014, 4)
		forge.add_cylinder(Vector3(x + lean, height * 0.86, 0), Vector3(x + lean, height * 0.98, 0), 0.028, 0.0, 4)
	forge.add_cylinder(Vector3(-width * 0.5, 0, 0), Vector3(-width * 0.5, height * 0.9, 0), 0.045, 0.035, 6)
	forge.add_cylinder(Vector3(width * 0.5, 0, 0), Vector3(width * 0.5, height * 0.9, 0), 0.045, 0.035, 6)
	forge.add_cylinder(Vector3(-width * 0.5, height * 0.28, 0), Vector3(width * 0.5, height * 0.28, 0), 0.022, 0.022, 4)
	forge.add_cylinder(Vector3(-width * 0.5, height * 0.66, 0), Vector3(width * 0.5, height * 0.66, 0), 0.022, 0.022, 4)
	var arch := MeshForge.arch_between(Vector3(-width * 0.5, height * 0.62, 0), Vector3(width * 0.5, height * 0.62, 0), width * 0.48, 6)
	var sq := PackedVector2Array([Vector2(-0.03, -0.025), Vector2(0.03, -0.025), Vector2(0.03, 0.025), Vector2(-0.03, 0.025), Vector2(-0.03, -0.025)])
	forge.add_sweep(sq, MeshForge.mould_frames(arch, Vector3(0, 0, -1)), Vector3(0, height, -1))
	var mesh := forge.commit(KitMats.mat(&"iron_rust"))
	_cache[key] = mesh
	return mesh


static func _banner_meshes(seed: int) -> Array:
	var key := "banner%d" % (seed % 2)
	if _cache.has(key):
		return _cache[key]
	var pole := MeshForge.new()
	pole.color = Color(0.7, 0.64, 0.55)
	pole.add_cylinder(Vector3(0, 0, 0), Vector3(0, 3.55, 0), 0.05, 0.03, 6, 0.04, seed)
	var cloth := MeshForge.new()
	var nx := 7
	var ny := 12
	var w := 1.15
	var h := 2.25
	var top := 3.3
	for y in ny:
		for x in nx:
			var u0 := float(x) / float(nx)
			var u1 := float(x + 1) / float(nx)
			var v0 := float(y) / float(ny)
			var v1 := float(y + 1) / float(ny)
			if v0 > 0.68 and MeshForge.hash01(seed + x * 17 + y * 3) < (v0 - 0.62) * 1.1:
				continue
			var a := _cloth_point(u0, v0, w, h, top)
			var b := _cloth_point(u1, v0, w, h, top)
			var c := _cloth_point(u1, v1, w, h, top)
			var d := _cloth_point(u0, v1, w, h, top)
			var stripe := absf((u0 + u1) * 0.5 - 0.5) < 0.07
			cloth.color = Color(1.15, 0.95, 0.55) if stripe else Color(0.72, 0.64, 0.6)
			cloth.add_tri(a, d, b)
			cloth.add_tri(b, d, c)
	var cloth_mesh := ArrayMesh.new()
	var band := MeshForge.new()
	# gold lives in the vertex colour of the red cloth; a separate thin hem uses gold_leaf
	band.color = Color(0.9, 0.84, 0.6)
	band.add_box(Vector3(0, top - 0.04, 0.02), Vector3(w, 0.06, 0.02))
	_push(cloth_mesh, cloth, KitMats.mat(&"cloth_red"))
	_push(cloth_mesh, band, KitMats.mat(&"gold_leaf"))
	var built: Array = [pole.commit(KitMats.mat(&"wood_old")), cloth_mesh]
	_cache[key] = built
	return built


static func _cloth_point(u: float, v: float, w: float, h: float, top: float) -> Vector3:
	var droop := v * v * 0.7
	var fold := sin(v * 14.0 + u * 5.0) * 0.04 * v
	return Vector3((u - 0.5) * w, top - v * h - droop, fold)


static func _rubble_mesh(radius: float, seed: int) -> ArrayMesh:
	var key := "rub:%0.2f:%d" % [radius, seed % 3]
	if _cache.has(key):
		return _cache[key]
	var forge := MeshForge.new()
	var n := 9
	for i in n:
		var ang := MeshForge.hash01(seed + i) * TAU
		var dist := MeshForge.hash01(seed * 2 + i) * radius * 0.75
		var sx := 0.18 + MeshForge.hash01(i * 3) * radius * 0.35
		var sy := 0.1 + MeshForge.hash01(i * 5) * radius * 0.22
		var sz := 0.16 + MeshForge.hash01(i * 7) * radius * 0.3
		var tint := 0.7 + MeshForge.hash01(i * 11) * 0.3
		forge.color = Color(tint, tint * 0.95, tint * 0.88)
		forge.add_stone(Vector3(cos(ang) * dist, sy * 0.45, sin(ang) * dist), Vector3(sx, sy, sz), seed + i * 13)
	var mesh := forge.commit(KitMats.mat(&"stone_wall"))
	_cache[key] = mesh
	return mesh


static func _prie_mesh() -> ArrayMesh:
	if _cache.has("prie"):
		return _cache["prie"]
	var wood := MeshForge.new()
	wood.color = Color(0.75, 0.68, 0.56)
	wood.add_stone(Vector3(0, 0.18, 0.12), Vector3(0.58, 0.08, 0.28), 2)
	wood.add_stone(Vector3(0, 0.1, 0.12), Vector3(0.5, 0.1, 0.22), 3)
	wood.add_stone(Vector3(0, 0.72, -0.02), Vector3(0.52, 0.04, 0.28), 4)
	wood.add_stone(Vector3(0, 0.55, -0.14), Vector3(0.5, 0.55, 0.05), 5)
	wood.add_cylinder(Vector3(-0.22, 0, -0.12), Vector3(-0.22, 0.78, -0.16), 0.035, 0.028, 5)
	wood.add_cylinder(Vector3(0.22, 0, -0.12), Vector3(0.22, 0.78, -0.16), 0.035, 0.028, 5)
	var cloth := MeshForge.new()
	cloth.color = Color(0.7, 0.62, 0.58)
	cloth.add_stone(Vector3(0, 0.2, 0.12), Vector3(0.42, 0.06, 0.2), 6)
	var mesh := ArrayMesh.new()
	_push(mesh, wood, KitMats.mat(&"wood_old"))
	_push(mesh, cloth, KitMats.mat(&"cloth_red"))
	_cache["prie"] = mesh
	return mesh


static func _statue_mesh(seed: int) -> ArrayMesh:
	var key := "statue%d" % (seed % 2)
	if _cache.has(key):
		return _cache[key]
	var forge := MeshForge.new()
	forge.color = Color(0.72, 0.68, 0.64)
	forge.add_stone(Vector3(0, 0.16, 0), Vector3(1.05, 0.32, 0.78), seed)
	forge.add_stone(Vector3(0, 0.46, 0), Vector3(0.82, 0.28, 0.6), seed + 1)
	forge.add_stone(Vector3(0, 0.68, 0), Vector3(0.7, 0.16, 0.52), seed + 2)
	forge.color = Color(0.84, 0.8, 0.74)
	forge.add_lathe(PackedVector2Array([
		Vector2(0.4, 0.78), Vector2(0.48, 0.9), Vector2(0.36, 1.35), Vector2(0.3, 1.9),
		Vector2(0.34, 2.2), Vector2(0.22, 2.42), Vector2(0.1, 2.55), Vector2(0.0, 2.6),
	]), 12, 0.07, seed)
	forge.add_ellipsoid(Vector3(0, 2.48, -0.08), Vector3(0.16, 0.14, 0.18), 8, 5)
	forge.add_ellipsoid(Vector3(0, 2.62, -0.02), Vector3(0.22, 0.16, 0.2), 8, 5)
	forge.add_cylinder(Vector3(-0.22, 2.15, -0.02), Vector3(-0.05, 1.78, -0.16), 0.07, 0.05, 6)
	forge.add_cylinder(Vector3(0.22, 2.15, -0.02), Vector3(0.05, 1.78, -0.16), 0.07, 0.05, 6)
	forge.add_ellipsoid(Vector3(0, 1.74, -0.18), Vector3(0.1, 0.07, 0.08), 6, 4)
	var mesh := forge.commit(KitMats.mat(&"stone_wall"))
	_cache[key] = mesh
	return mesh


static func _pool_mesh(radius: float, seed: int) -> ArrayMesh:
	var key := "pool:%0.2f:%d" % [radius, seed % 2]
	if _cache.has(key):
		return _cache[key]
	var forge := MeshForge.new()
	forge.color = Color(1, 1, 1)
	var n := 14
	var center := Vector3(0, 0.02, 0)
	for i in n:
		var a0 := TAU * float(i) / float(n)
		var a1 := TAU * float(i + 1) / float(n)
		var r0 := radius * (0.78 + MeshForge.hash01(seed + i) * 0.28)
		var r1 := radius * (0.78 + MeshForge.hash01(seed + i + 1) * 0.28)
		var p0 := Vector3(cos(a0) * r0, 0.015 + MeshForge.hash01(i) * 0.01, sin(a0) * r0)
		var p1 := Vector3(cos(a1) * r1, 0.015, sin(a1) * r1)
		forge.add_tri(center, p0, p1)
	var mesh := forge.commit(KitMats.blood())
	_cache[key] = mesh
	return mesh


static func _box_xf(forge: MeshForge, xf: Transform3D, size: Vector3) -> void:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var c: Array[Vector3] = [
		xf * Vector3(-hx, -hy, -hz), xf * Vector3(hx, -hy, -hz), xf * Vector3(hx, -hy, hz), xf * Vector3(-hx, -hy, hz),
		xf * Vector3(-hx, hy, -hz), xf * Vector3(hx, hy, -hz), xf * Vector3(hx, hy, hz), xf * Vector3(-hx, hy, hz),
	]
	forge.add_tri(c[4], c[5], c[6])
	forge.add_tri(c[4], c[6], c[7])
	forge.add_tri(c[0], c[2], c[1])
	forge.add_tri(c[0], c[3], c[2])
	forge.add_tri(c[1], c[2], c[6])
	forge.add_tri(c[1], c[6], c[5])
	forge.add_tri(c[0], c[4], c[7])
	forge.add_tri(c[0], c[7], c[3])
	forge.add_tri(c[3], c[7], c[6])
	forge.add_tri(c[3], c[6], c[2])
	forge.add_tri(c[0], c[1], c[5])
	forge.add_tri(c[0], c[5], c[4])


static func _push(mesh: ArrayMesh, forge: MeshForge, material: Material) -> void:
	if forge.vertex_count() == 0:
		return
	var tmp := forge.commit(material)
	_append_mesh(mesh, tmp)


static func _append_mesh(dest: ArrayMesh, src: ArrayMesh) -> void:
	for s in src.get_surface_count():
		dest.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(s))
		dest.surface_set_material(dest.get_surface_count() - 1, src.surface_get_material(s))


static func _offset_mesh(src: ArrayMesh, offset: Vector3) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		var arrays := src.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var moved := PackedVector3Array()
		moved.resize(verts.size())
		for i in verts.size():
			moved[i] = verts[i] + offset
		arrays[Mesh.ARRAY_VERTEX] = moved
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(out.get_surface_count() - 1, src.surface_get_material(s))
	return out


static func _node(node_name: String, pos: Vector3, yaw: float) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	n.position = pos
	n.rotation.y = yaw
	return n


static func _visual(parent: Node3D, mesh: Mesh, shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mi)
	return mi


static func _box(size: Vector3) -> BoxShape3D:
	var shape := BoxShape3D.new()
	shape.size = Vector3(maxf(size.x, 0.05), maxf(size.y, 0.05), maxf(size.z, 0.05))
	return shape


static func _collide(parent: Node3D, shape: Shape3D, at: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.mask(Layers.WORLD)
	body.collision_mask = 0
	body.set_meta(&"owner_node", parent)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = at
	cs.set_meta(&"owner_node", parent)
	body.add_child(cs)
	parent.add_child(body)


static func _light(parent: Node3D, at: Vector3, energy: float, color: Color, reach: float, shadow: bool) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 1.45
	light.shadow_enabled = shadow
	light.light_specular = 0.18
	light.light_indirect_energy = 0.3
	light.light_volumetric_fog_energy = 0.85 if shadow else 0.0
	parent.add_child(light)
	var flick := Flicker.new()
	flick.amount = 0.2
	light.add_child(flick)
	return light


static func _multi(mesh: Mesh, xforms: Array[Transform3D], colors: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		if colors:
			mm.set_instance_color(i, Color.WHITE)
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return node


static func _pour(buckets: Dictionary, mi: MeshInstance3D, xf: Transform3D) -> void:
	for s in mi.mesh.get_surface_count():
		var mat: Material = mi.get_surface_override_material(s)
		if mat == null:
			mat = mi.mesh.surface_get_material(s)
		if mat == null:
			continue
		var shadow: int = mi.cast_shadow
		var key := "%d:%d" % [mat.get_instance_id(), shadow]
		if not buckets.has(key):
			buckets[key] = {
				"mat": mat,
				"shadow": shadow,
				"v": PackedVector3Array(),
				"n": PackedVector3Array(),
				"uv": PackedVector2Array(),
				"c": PackedColorArray(),
			}
		var data: Dictionary = buckets[key]
		_append_xf(data, mi.mesh.surface_get_arrays(s), xf)


static func _append_xf(data: Dictionary, arrays: Array, xf: Transform3D) -> void:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] if arrays[Mesh.ARRAY_VERTEX] != null else PackedVector3Array()
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var count := idx.size() if not idx.is_empty() else verts.size()
	if idx.is_empty() and norms.size() == count and uvs.size() == count and cols.size() == count:
		data["v"].append_array(xf * verts)
		data["n"].append_array(Transform3D(xf.basis.orthonormalized(), Vector3.ZERO) * norms)
		data["uv"].append_array(uvs)
		data["c"].append_array(cols)
		return
	var dv: PackedVector3Array = data["v"]
	var dn: PackedVector3Array = data["n"]
	var du: PackedVector2Array = data["uv"]
	var dc: PackedColorArray = data["c"]
	var basis := xf.basis
	for i in count:
		var k := idx[i] if not idx.is_empty() else i
		dv.append(xf * verts[k])
		dn.append((basis * (norms[k] if k < norms.size() else Vector3.UP)).normalized())
		du.append(uvs[k] if k < uvs.size() else Vector2.ZERO)
		dc.append(cols[k] if k < cols.size() else Color.WHITE)
	data["v"] = dv
	data["n"] = dn
	data["uv"] = du
	data["c"] = dc


static func _seal(data: Dictionary) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = data["v"]
	arrays[Mesh.ARRAY_NORMAL] = data["n"]
	arrays[Mesh.ARRAY_TEX_UV] = data["uv"]
	arrays[Mesh.ARRAY_COLOR] = data["c"]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var tool := SurfaceTool.new()
	tool.create_from(mesh, 0)
	tool.generate_tangents()
	var out := tool.commit()
	out.surface_set_material(0, data["mat"])
	return out


static func _accum(mi: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = mi
	while n is Node3D and n != root:
		xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf


static func _rescue(mi: MeshInstance3D) -> void:
	var parent := mi.get_parent()
	if parent == null:
		return
	var kids: Array[Node] = []
	for c in mi.get_children():
		kids.append(c)
	for c in kids:
		var xform := Transform3D.IDENTITY
		if c is Node3D:
			xform = mi.transform * (c as Node3D).transform
		mi.remove_child(c)
		parent.add_child(c)
		if c is Node3D:
			(c as Node3D).transform = xform
