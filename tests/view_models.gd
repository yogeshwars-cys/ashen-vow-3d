extends Node3D
## Renders every model from the front, side and back, and the rigged ones in a bent pose.
## -- --set=chars|props

const SETS := {
	"chars": ["acolyte", "penitent", "cantor", "vesna"],
	"props": ["statue_saint", "choir_head", "choir_body", "gauntlet_arm", "sword_penitent", "sword_ossuary", "sword_thorn", "hook_knife", "maul"],
}


func _ready() -> void:
	var which := "chars"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--set="):
			which = a.trim_prefix("--set=")
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.2, 0.2, 0.22)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 145, 0)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	add_child(sun)
	var names: Array = SETS[which]
	var views := [0.0, 90.0, 180.0, 35.0]
	var cell := 3.0
	for i in names.size():
		var scene: PackedScene = load("res://assets/models/%s.glb" % names[i])
		if scene == null:
			print("MISSING ", names[i])
			continue
		for v in views.size():
			var n: Node3D = scene.instantiate()
			add_child(n)
			var box := _box(n)
			var s := 2.6 / maxf(box.size.y, 0.01)
			if v == 0:
				print("%s size %s from %s" % [names[i], box.size, box.position])
			n.scale = Vector3.ONE * s
			n.rotation_degrees.y = views[v]
			n.position = Vector3(-(i * 4 + v) * cell * 0.62, -box.position.y * s, 0)
			var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false).pop_front()
			if sk and v == 3:
				_bend(sk)
	var total := names.size() * views.size() * cell * 0.62
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(cam)
	cam.make_current()
	var per := 3 if which == "chars" else 8
	var pages := ceili(names.size() * 4.0 / per)
	for p in pages:
		cam.size = 3.0 if which == "chars" else 8.4
		cam.position = Vector3(-(p * per + (per - 1) * 0.5) * cell * 0.62, 1.3, -20)
		cam.rotation_degrees = Vector3(0, 180, 0)
		for f in 12:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("res://logs/shots/models_%s_%d.png" % [which, p])
	print("DONE ", total)
	get_tree().quit()


func _box(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var b := m.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


func _bend(sk: Skeleton3D) -> void:
	for e: Array in [["upper_arm_r", Vector3.RIGHT, 80.0], ["forearm_r", Vector3.RIGHT, 50.0], ["upper_arm_l", Vector3.RIGHT, 25.0], ["thigh_l", Vector3.RIGHT, 45.0],
			["shin_l", Vector3.RIGHT, -50.0], ["spine", Vector3.UP, 20.0], ["head", Vector3.UP, 30.0]]:
		var b := sk.find_bone(e[0])
		if b < 0:
			print("NO BONE ", e[0])
			continue
		var parent := sk.get_bone_parent(b)
		var pg := sk.get_bone_global_pose(parent)
		var g := sk.get_bone_global_pose(b)
		g.basis = Basis(e[1], deg_to_rad(e[2])) * g.basis
		sk.set_bone_pose_rotation(b, (pg.basis.inverse() * g.basis).get_rotation_quaternion())
