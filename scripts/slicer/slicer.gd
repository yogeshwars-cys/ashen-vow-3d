## Cuts MeshInstance3D nodes into pooled debris, with a burst on the fresh face.
extends Node

const MAX_PIECES := 48
const POOL := 12

var _pieces: Array[RigidBody3D] = []
var _pool: Array[GPUParticles3D] = []
var _pool_i := 0
var _phys: PhysicsMaterial
var _local_mats: Dictionary = {}
var _dirs := PackedVector3Array()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_phys = PhysicsMaterial.new()
	_phys.friction = 0.82
	_phys.bounce = 0.04
	for i in POOL:
		var p := _make_burst()
		add_child(p)
		_pool.append(p)


func piece_count() -> int:
	_prune()
	return _pieces.size()


func pieces() -> Array[RigidBody3D]:
	_prune()
	return _pieces.duplicate()


func slice_node(node: Node3D, cut: BladeCut, opts: Dictionary = {}) -> Array[RigidBody3D]:
	var made: Array[RigidBody3D] = []
	if node == null or cut == null:
		return made
	var world_plane := cut.plane.normalized()
	if world_plane.normal.length_squared() < 1e-8:
		return made
	var cap_mat := _resolve_cap(opts.get("cap", null))
	var stamped := _stamp_edge(cap_mat)
	var stored := opts.duplicate()
	if not stored.has("cap"):
		stored["cap"] = null
	var targets: Array[MeshInstance3D] = []
	if node is MeshInstance3D and not node.has_meta(&"no_slice"):
		targets.append(node)
	_collect_meshes(node, targets)
	var whole: Array = []
	var hit := false
	for mi in targets:
		if not is_instance_valid(mi) or mi.mesh == null:
			continue
		var src := _mesh_in_pose(mi)
		src = _apply_overrides(mi, src)
		var local_plane := _to_local(mi.global_transform, world_plane)
		var result: Dictionary = MeshSlicer.slice(src, local_plane, stamped)
		if result.is_empty():
			whole.append({"mi": mi, "mesh": src, "side": _dominant_side(src, local_plane)})
			continue
		hit = true
		var push := world_plane.normal
		var above := _spawn(mi, result["above"], push, stored, result["above_points"])
		var below := _spawn(mi, result["below"], -push, stored, result["below_points"])
		if above != null:
			made.append(above)
		if below != null:
			made.append(below)
		var center: Vector3 = mi.global_transform * (result["cap_center"] as Vector3)
		_fx(opts, center, push)
	if hit:
		for item in whole:
			var side := int(item["side"])
			var push := world_plane.normal if side >= 0 else -world_plane.normal
			var body := _spawn(item["mi"], item["mesh"], push, stored)
			if body != null:
				made.append(body)
	if made.is_empty():
		return made
	for body in made:
		_admit(body)
	if bool(opts.get("hide_source", true)):
		_retire(node)
	return made


func _collect_meshes(node: Node, into: Array[MeshInstance3D]) -> void:
	for c in node.get_children():
		if c is MeshInstance3D and not (c as Node).has_meta(&"no_slice") and not into.has(c):
			into.append(c)
		_collect_meshes(c, into)


func _resolve_cap(cap: Variant) -> Material:
	if cap is Material:
		return cap
	return MeshSlicer.stone_cap()


func _stamp_edge(mat: Material) -> Material:
	var stamped := mat.duplicate(true) as Material
	stamped.next_pass = MeshSlicer.edge_material(float(Time.get_ticks_msec()) * 0.001)
	return stamped


func _to_local(xf: Transform3D, plane: Plane) -> Plane:
	var inv := xf.affine_inverse()
	var point: Vector3 = inv * (plane.normal * plane.d)
	var n: Vector3 = (xf.basis.transposed() * plane.normal).normalized()
	if n.length_squared() < 1e-10:
		return plane
	return Plane(n, point)


func _dominant_side(mesh: Mesh, plane: Plane) -> int:
	var arrays: Array = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if verts == null or verts.is_empty():
		return 1
	return 1 if plane.distance_to(verts[0]) >= 0.0 else -1


func _mesh_in_pose(mi: MeshInstance3D) -> Mesh:
	if mi.skin == null or mi.mesh == null:
		return mi.mesh
	var skel := mi.get_node_or_null(mi.skeleton) as Skeleton3D
	if skel == null:
		return mi.mesh
	skel.register_skin(mi.skin)
	if skel.has_method(&"force_update_all_bone_transforms"):
		skel.force_update_all_bone_transforms()
	var baked: ArrayMesh = mi.bake_mesh_from_current_skeleton_pose()
	if _bake_ok(mi, skel, baked):
		_copy_materials(mi.mesh, baked)
		return baked
	return _cpu_skin(mi, skel)


func _bake_ok(mi: MeshInstance3D, skel: Skeleton3D, baked: ArrayMesh) -> bool:
	if baked == null or baked.get_surface_count() == 0:
		return false
	var moved := _pose_travel(skel)
	if moved < 0.02:
		return true
	var raw := mi.mesh.get_aabb().get_center()
	var posed := baked.get_aabb().get_center()
	return raw.distance_to(posed) > moved * 0.25


func _pose_travel(skel: Skeleton3D) -> float:
	var moved := 0.0
	for i in skel.get_bone_count():
		var pose := skel.get_bone_global_pose(i)
		var rest := skel.get_bone_global_rest(i)
		moved = maxf(moved, pose.origin.distance_to(rest.origin))
	return moved


func _cpu_skin(mi: MeshInstance3D, skel: Skeleton3D) -> Mesh:
	var src := mi.mesh
	var skin := mi.skin
	var binds: Array[Transform3D] = []
	for b in skin.get_bind_count():
		var bone := -1
		var nm := str(skin.get_bind_name(b))
		if nm != "":
			bone = skel.find_bone(nm)
		if bone < 0:
			bone = skin.get_bind_bone(b)
		var pose := Transform3D.IDENTITY
		if bone >= 0:
			pose = skel.get_bone_global_pose(bone) * skin.get_bind_pose(b)
		binds.append(pose)
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		var arrays: Array = src.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var has_w := bones != null and weights != null and not bones.is_empty() and verts != null
		if not has_w:
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		else:
			var stride := 4
			if bones.size() >= verts.size() * 8:
				stride = 8
			var nv := PackedVector3Array()
			var nn := PackedVector3Array()
			nv.resize(verts.size())
			var has_n := normals != null and normals.size() == verts.size()
			if has_n:
				nn.resize(verts.size())
			for i in verts.size():
				var acc := Vector3.ZERO
				var an := Vector3.ZERO
				var wsum := 0.0
				for k in stride:
					var w := weights[i * stride + k]
					if w <= 0.0001:
						continue
					var bi := bones[i * stride + k]
					var xf := Transform3D.IDENTITY
					if bi >= 0 and bi < binds.size():
						xf = binds[bi]
					acc += (xf * verts[i]) * w
					if has_n:
						an += (xf.basis * normals[i]) * w
					wsum += w
				if wsum <= 0.0001:
					nv[i] = verts[i]
					if has_n:
						nn[i] = normals[i]
				else:
					nv[i] = acc / wsum
					if has_n:
						nn[i] = an.normalized() if an.length_squared() > 1e-12 else Vector3.UP
			arrays[Mesh.ARRAY_VERTEX] = nv
			if has_n:
				arrays[Mesh.ARRAY_NORMAL] = nn
			arrays[Mesh.ARRAY_BONES] = null
			arrays[Mesh.ARRAY_WEIGHTS] = null
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mat := src.surface_get_material(s)
		if mat != null:
			out.surface_set_material(out.get_surface_count() - 1, mat)
	return out


func _copy_materials(src: Mesh, dst: Mesh) -> void:
	var n := mini(src.get_surface_count(), dst.get_surface_count())
	for i in n:
		var mat := src.surface_get_material(i)
		if mat != null:
			dst.surface_set_material(i, mat)


func _apply_overrides(mi: MeshInstance3D, mesh: Mesh) -> Mesh:
	var over := mi.material_override
	var any := over != null
	for i in mesh.get_surface_count():
		if mi.get_surface_override_material(i) != null:
			any = true
			break
	if not any:
		return mesh
	var dup := ArrayMesh.new()
	for i in mesh.get_surface_count():
		dup.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(i))
		var mat := mi.get_surface_override_material(i)
		if mat == null:
			mat = over if over != null else mesh.surface_get_material(i)
		if mat != null:
			dup.surface_set_material(i, mat)
	return dup


func _spawn(mi: MeshInstance3D, part: Mesh, push: Vector3, stored: Dictionary, points := PackedVector3Array()) -> RigidBody3D:
	if part == null or part.get_surface_count() == 0:
		return null
	var body := RigidBody3D.new()
	body.set_script(preload("res://scripts/slicer/slice_piece.gd"))
	body.collision_layer = Layers.mask(Layers.DEBRIS) | Layers.mask(Layers.SLICEABLE)
	body.collision_mask = Layers.mask(Layers.WORLD) | Layers.mask(Layers.DEBRIS) | Layers.mask(Layers.SLICEABLE)
	body.physics_material_override = _phys
	var ext := part.get_aabb().size
	body.mass = clampf(ext.x * ext.y * ext.z * 350.0, 0.2, 60.0)
	var visual := MeshInstance3D.new()
	visual.name = "Mesh"
	visual.mesh = part
	for i in part.get_surface_count():
		part.surface_set_material(i, _ground_material(part.surface_get_material(i)))
	body.add_child(visual)
	var col := CollisionShape3D.new()
	col.shape = _hull(part, points)
	body.add_child(col)
	node_host(stored).add_child(body)
	body.global_transform = mi.global_transform
	if push.length_squared() > 0.0:
		body.global_position += push.normalized() * 0.006
		body.apply_central_impulse(push.normalized() * float(stored.get("impulse", 1.6)))
	if body is SlicePiece:
		(body as SlicePiece).opts = stored.duplicate()
	body.set_meta(&"owner_node", body)
	return body


## Pieces outlive the thing they came from, so they belong to the level.
func node_host(opts: Dictionary) -> Node:
	var asked: Variant = opts.get("host", null)
	if asked is Node and is_instance_valid(asked):
		return asked
	if is_instance_valid(Game.level) and Game.level.is_inside_tree():
		return Game.level
	return get_tree().current_scene if get_tree().current_scene != null else get_tree().root


## World-space triplanar would swim over a falling piece, so pieces carry it in their own space.
func _ground_material(mat: Material) -> Material:
	if not (mat is StandardMaterial3D) or not (mat as StandardMaterial3D).uv1_world_triplanar:
		return mat
	if not _local_mats.has(mat):
		var copy := mat.duplicate() as StandardMaterial3D
		copy.uv1_world_triplanar = false
		_local_mats[mat] = copy
	return _local_mats[mat]


## The outermost points in 42 directions make a hull that is close enough for a tumbling piece.
func _hull(part: Mesh, points: PackedVector3Array) -> Shape3D:
	if points.is_empty():
		points = part.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var ab := part.get_aabb()
	if points.size() >= 8 and minf(ab.size.x, minf(ab.size.y, ab.size.z)) > 0.02:
		var picked := {}
		for d in _directions():
			var best := -INF
			var at := 0
			for i in points.size():
				var h := d.dot(points[i])
				if h > best:
					best = h
					at = i
			picked[at] = points[at]
		if picked.size() >= 5:
			var hull := ConvexPolygonShape3D.new()
			hull.points = PackedVector3Array(picked.values())
			return hull
	var box := BoxShape3D.new()
	box.size = Vector3(maxf(ab.size.x, 0.02), maxf(ab.size.y, 0.02), maxf(ab.size.z, 0.02))
	return box


func _directions() -> PackedVector3Array:
	if _dirs.is_empty():
		for i in 42:
			var y := 1.0 - 2.0 * (i + 0.5) / 42.0
			var a := i * 2.399963
			_dirs.push_back(Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)))
	return _dirs


func _fx(opts: Dictionary, at: Vector3, normal: Vector3) -> void:
	var sfx_name := str(opts.get("sfx", ""))
	if sfx_name != "":
		var sfx := get_node_or_null("/root/Sfx")
		if sfx != null and sfx.has_method(&"play"):
			sfx.play(sfx_name, at)
	var burst: StringName = opts.get("burst", &"dust")
	if String(burst) != "":
		_play_burst(burst, at, normal)


func _admit(body: RigidBody3D) -> void:
	_prune()
	_pieces.append(body)
	while _pieces.size() > MAX_PIECES:
		_fade(_pieces.pop_front())


func _retire(node: Node) -> void:
	if not is_instance_valid(node):
		return
	if node is RigidBody3D:
		_pieces.erase(node)
	if node.is_in_group(&"slicer_piece"):
		_fade(node)
	else:
		_silence(node)


func _silence(node: Node) -> void:
	if node is CollisionObject3D:
		var co := node as CollisionObject3D
		co.collision_layer = 0
		co.collision_mask = 0
	if node is Node3D:
		(node as Node3D).visible = false
	for c in node.get_children():
		if c.has_meta(&"no_slice") and c is MeshInstance3D:
			(c as Node3D).visible = false
			continue
		_silence(c)


func _fade(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node.has_meta(&"slicer_fading"):
		return
	node.set_meta(&"slicer_fading", true)
	node.remove_from_group(&"slicer_piece")
	node.remove_from_group(&"cuttable")
	if node is RigidBody3D:
		var body := node as RigidBody3D
		body.collision_layer = 0
		body.collision_mask = 0
		body.freeze = true
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	var meshes := _mesh_nodes(node)
	for mi in meshes:
		tw.parallel().tween_property(mi, "transparency", 1.0, 0.45)
	if meshes.is_empty():
		tw.tween_interval(0.45)
	tw.chain().tween_callback(node.queue_free)


func _mesh_nodes(node: Node) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	if node is MeshInstance3D:
		found.append(node)
	for c in node.find_children("*", "MeshInstance3D", true, false):
		found.append(c)
	return found


func _prune() -> void:
	var i := 0
	while i < _pieces.size():
		if not is_instance_valid(_pieces[i]) or _pieces[i].has_meta(&"slicer_fading"):
			_pieces.remove_at(i)
		else:
			i += 1


func _make_burst() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "CutBurst"
	p.one_shot = true
	p.explosiveness = 0.94
	p.amount = 40
	p.lifetime = 0.65
	p.local_coords = true
	p.top_level = true
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-2.2, -2.2, -2.2), Vector3(4.4, 4.4, 4.4))
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = 0.05
	proc.direction = Vector3.UP
	proc.spread = 58.0
	proc.initial_velocity_min = 0.6
	proc.initial_velocity_max = 2.2
	proc.gravity = Vector3(0, -4.0, 0)
	proc.scale_min = 0.25
	proc.scale_max = 1.0
	proc.damping_min = 0.3
	proc.damping_max = 1.1
	p.process_material = proc
	var quad := QuadMesh.new()
	quad.size = Vector2(0.07, 0.07)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.vertex_color_use_as_albedo = true
	sm.albedo_color = Color.WHITE
	sm.albedo_texture = Atmosphere.soft_dot()
	quad.material = sm
	p.draw_pass_1 = quad
	return p


## One puff of blood, sparks, dust or light, for anything that wants it.
func burst(kind: StringName, at: Vector3, normal: Vector3) -> void:
	_play_burst(kind, at, normal)


func _play_burst(kind: StringName, at: Vector3, normal: Vector3) -> void:
	if _pool.is_empty():
		return
	var p := _pool[_pool_i]
	_pool_i = (_pool_i + 1) % _pool.size()
	var proc := p.process_material as ParticleProcessMaterial
	var quad := p.draw_pass_1 as QuadMesh
	var sm := quad.material as StandardMaterial3D
	var n := normal.normalized() if normal.length_squared() > 1e-6 else Vector3.UP
	proc.direction = n
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	match String(kind):
		"blood":
			proc.color = Color(0.30, 0.012, 0.01, 0.95)
			proc.gravity = Vector3(0, -6.5, 0)
			proc.initial_velocity_min = 0.8
			proc.initial_velocity_max = 3.2
			proc.scale_min = 0.12
			proc.scale_max = 0.9
			p.amount = 90
			p.lifetime = 0.55
		"venom":
			proc.color = Color(0.36, 0.46, 0.06, 0.95)
			proc.gravity = Vector3(0, -7.5, 0)
			proc.initial_velocity_min = 1.0
			proc.initial_velocity_max = 5.0
			proc.scale_min = 0.2
			proc.scale_max = 1.2
			p.amount = 80
			p.lifetime = 0.6
		"sparks":
			proc.color = Color(1.0, 0.86, 0.55, 1.0)
			proc.gravity = Vector3(0, -3.2, 0)
			proc.initial_velocity_min = 1.5
			proc.initial_velocity_max = 5.5
			proc.scale_min = 0.12
			proc.scale_max = 0.4
			p.amount = 28
			p.lifetime = 0.38
			sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		"glint":
			proc.color = Color(1.0, 0.95, 0.8, 1.0)
			proc.gravity = Vector3.ZERO
			proc.initial_velocity_min = 0.0
			proc.initial_velocity_max = 0.15
			proc.scale_min = 2.0
			proc.scale_max = 4.5
			p.amount = 3
			p.lifetime = 0.2
			sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		"light":
			proc.color = Color(1.0, 0.72, 0.38, 0.9)
			proc.gravity = Vector3(0, 0.55, 0)
			proc.initial_velocity_min = 0.25
			proc.initial_velocity_max = 1.15
			proc.scale_min = 0.3
			proc.scale_max = 0.9
			p.amount = 22
			p.lifetime = 0.95
			sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_:
			proc.color = Color(0.48, 0.42, 0.38, 0.7)
			proc.gravity = Vector3(0, -0.35, 0)
			proc.initial_velocity_min = 0.35
			proc.initial_velocity_max = 1.5
			proc.scale_min = 0.4
			proc.scale_max = 1.15
			p.amount = 34
			p.lifetime = 0.85
	p.global_position = at
	p.speed_scale = 1.0 / maxf(Engine.time_scale, 0.5)
	p.emitting = false
	p.restart()
	p.emitting = true
