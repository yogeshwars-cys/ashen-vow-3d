extends Node3D
## Checks the mesh slicer: volumes, closed caps, loops, skinned poses, re-cutting, the piece cap and speed.

var fails := 0


func check(what: String, ok: bool, info: String = "") -> void:
	print(("PASS " if ok else "FAIL ") + what + ("  " + info if info != "" else ""))
	if not ok:
		fails += 1


func _ready() -> void:
	shapes()
	await models()
	await many()
	print("DONE fails=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)


func shapes() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(1, 2, 1)
	var sphere := SphereMesh.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.5
	torus.outer_radius = 1.0
	var cases := [["box", box, Plane(Vector3(0.3, 1, 0.2).normalized(), 0.1), 1], ["sphere", sphere, Plane(Vector3(1, 0.4, 0).normalized(), 0.12), 1],
		["torus two loops", torus, Plane(Vector3.RIGHT, 0.05), 2], ["torus ring cap", torus, Plane(Vector3.UP, 0.03), 2]]
	for c: Array in cases:
		var out := MeshSlicer.slice(c[1], c[2], MeshSlicer.stone_cap())
		if out.is_empty():
			check(c[0] + " cuts", false)
			continue
		var whole := volume(c[1])
		var a := volume(out.above)
		var b := volume(out.below)
		check("%s keeps its volume" % c[0], absf(a + b - whole) < whole * 0.01 and a > 0.01 * whole and b > 0.01 * whole, "%.3f = %.3f + %.3f" % [whole, a, b])
		check("%s halves are closed" % c[0], open_edges(out.above) == 0 and open_edges(out.below) == 0, "%d %d open" % [open_edges(out.above), open_edges(out.below)])
	check("a miss returns nothing", MeshSlicer.slice(box, Plane(Vector3.UP, 5.0), MeshSlicer.stone_cap()).is_empty())


func models() -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP body slicing: it needs a window")
		return
	for kind in ["acolyte", "penitent", "cantor"]:
		var root := Assets.model(kind)
		add_child(root)
		root.position = Vector3(3, 0, -2)
		var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
		var arm := sk.find_bone("upper_arm_r")
		sk.set_bone_pose_rotation(arm, sk.get_bone_pose_rotation(arm) * Quaternion(Vector3.RIGHT, 1.2))
		await get_tree().process_frame
		var cut := BladeCut.new()
		cut.plane = Plane(Vector3(0.4, 1, 0).normalized(), root.position + Vector3(0, 1.1, 0))
		var mi: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
		var baked: ArrayMesh = mi.bake_mesh_from_current_skeleton_pose()
		var worst := 0.0
		var total := 0.0
		MeshSlicer.slice(baked, Plane(Vector3.UP, 1.0), MeshSlicer.flesh_cap())  # warm up
		for i in 5:
			var p := Plane(Vector3(0.4 - i * 0.2, 1, 0).normalized(), Vector3(0, 1.0, 0))
			var t := Time.get_ticks_usec()
			MeshSlicer.slice(baked, p, MeshSlicer.flesh_cap())
			var ms := (Time.get_ticks_usec() - t) / 1000.0
			worst = maxf(worst, ms)
			total += ms
		check("%s slices fast" % kind, total / 5.0 < 25.0, "avg %.1f ms worst %.1f ms, %d tris" % [total / 5.0, worst, baked.get_faces().size() / 3])
		var t0 := Time.get_ticks_usec()
		var made := Slicer.slice_node(root, cut, {"cap": MeshSlicer.flesh_cap(), "burst": &"blood"})
		print("  whole slice_node %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
		check("%s falls in two" % kind, made.size() == 2, str(made.size()))
		if made.size() == 2:
			check("%s pieces stay visible when the body hides" % kind, made[0].is_visible_in_tree() and not root.is_visible_in_tree())
			var box := AABB()
			for m in made:
				var part: MeshInstance3D = m.find_mesh()
				var world := part.global_transform * part.mesh.get_aabb()
				box = world if box.size == Vector3.ZERO else box.merge(world)
			check("%s pieces sit where the body stood" % kind, box.get_center().distance_to(root.position + Vector3(0, 1.0, 0)) < 0.5, str(box.get_center()))
			var again: StringName = made[0].on_blade_cut(vertical(made[0]))
			await get_tree().physics_frame
			check("%s piece cuts again" % kind, again == &"cut", again)
		root.queue_free()


func vertical(piece: Node3D) -> BladeCut:
	var cut := BladeCut.new()
	var mi: MeshInstance3D = piece.find_mesh()
	cut.plane = Plane(Vector3.RIGHT, mi.global_transform * mi.mesh.get_aabb().get_center())
	return cut


func many() -> void:
	for i in 40:
		var prop := Sliceable.new()
		var mi := MeshInstance3D.new()
		mi.mesh = BoxMesh.new()
		prop.add_child(mi)
		add_child(prop)
		prop.position = Vector3(i * 2.0, 5, 10)
		var cut := BladeCut.new()
		cut.plane = Plane(Vector3.UP, prop.position)
		cut.stroke = Vector2.RIGHT
		prop.on_blade_cut(cut)
	check("never more than 48 pieces", Slicer.piece_count() <= 48, str(Slicer.piece_count()))
	# a turned, tilted, stretched box must still be cut along the world plane
	var worst := 0.0
	var seen := 0
	for i in 12:
		var prop := MeshInstance3D.new()
		prop.mesh = BoxMesh.new()
		add_child(prop)
		prop.basis = Basis.from_euler(Vector3(i * 0.31, i * 0.77, i * 0.13)).scaled_local(Vector3(1, 1.6, 0.7))
		prop.position = Vector3(i * 3.0, 0, 30)
		var cut := BladeCut.new()
		cut.plane = Plane(Vector3(0.3, 1, 0.5).normalized(), prop.position)
		for piece in Slicer.slice_node(prop, cut, {}):
			var mi: MeshInstance3D = piece.find_mesh() if is_instance_valid(piece) else null
			if mi == null or mi.mesh == null:
				continue  # recycled by the 48-piece limit
			seen += 1
			var up := cut.plane.distance_to(mi.global_transform * mi.mesh.get_aabb().get_center()) > 0.0
			for v in mi.mesh.get_faces():
				var d := cut.plane.distance_to(mi.global_transform * v)
				worst = maxf(worst, -d if up else d)
	check("turned bodies are cut along the world plane", worst < 0.02 and seen >= 12, "worst stray %.3f m over %d pieces" % [worst, seen])
	var marked := Sliceable.new()
	marked.required_angle_deg = 45.0
	var m2 := MeshInstance3D.new()
	m2.mesh = BoxMesh.new()
	marked.add_child(m2)
	add_child(marked)
	var wrong := BladeCut.new()
	wrong.plane = Plane(Vector3.UP, 0.0)
	wrong.stroke = Vector2.RIGHT.rotated(deg_to_rad(-45))
	check("a marked prop refuses the wrong angle", marked.on_blade_cut(wrong) == &"blocked")
	wrong.stroke = Vector2.LEFT.rotated(deg_to_rad(40))
	check("a marked prop opens along its mark", marked.on_blade_cut(wrong) == &"cut")
	await get_tree().process_frame


func volume(mesh: Mesh) -> float:
	var v := 0.0
	var f := mesh.get_faces()
	for i in range(0, f.size(), 3):
		v += f[i].dot(f[i + 1].cross(f[i + 2])) / 6.0
	return absf(v)


## Counts directed edges with no opposite edge at the same place.
func open_edges(mesh: Mesh) -> int:
	var seen := {}
	var f := mesh.get_faces()
	for i in range(0, f.size(), 3):
		for k in 3:
			var a := Vector3i((f[i + k] * 4000.0).round())
			var b := Vector3i((f[i + (k + 1) % 3] * 4000.0).round())
			if a == b:
				continue
			if seen.get([b, a], 0) > 0:
				seen[[b, a]] -= 1
			else:
				seen[[a, b]] = seen.get([a, b], 0) + 1
	var n := 0
	for k in seen:
		n += seen[k]
	return n
