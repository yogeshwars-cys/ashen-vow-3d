extends Node3D
## Pictures of the sculpted dead. -- --fig=wretch --out=file.png [--pose=crawl]

const POSES := {
	"crawl": {"spine": Vector3(-34, 0, 0), "chest": Vector3(-36, 8, 0), "neck": Vector3(30, 0, 0), "head": Vector3(44, 0, 10), "upper_arm_r": Vector3(120, 0, 20), "forearm_r": Vector3(30, 0, 0), "upper_arm_l": Vector3(70, 0, -30), "forearm_l": Vector3(70, 0, 0), "thigh_r": Vector3(40, 0, 20), "shin_r": Vector3(-90, 0, 0)},
	"stand": {"spine": Vector3(-14, 0, 6), "chest": Vector3(-14, 0, 6), "neck": Vector3(-4, 0, 0), "head": Vector3(10, 0, 16), "upper_arm_r": Vector3(34, 0, 10), "forearm_r": Vector3(34, 0, 0), "upper_arm_l": Vector3(12, 0, -10), "forearm_l": Vector3(20, 0, 0), "thigh_r": Vector3(14, 0, 0), "shin_r": Vector3(-20, 0, 0)},
	"coil": {"spine": Vector3(-8, 0, 0), "chest": Vector3(-14, 0, 0), "head": Vector3(12, 0, 0), "upper_arm_r": Vector3(40, 0, 34), "forearm_r": Vector3(70, 0, 0), "upper_arm_l": Vector3(40, 0, -34), "forearm_l": Vector3(70, 0, 0)},
}


func _ready() -> void:
	var opt := {"fig": "wretch", "out": "logs/shots/dead.png", "pose": ""}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2:
			opt[kv[0]] = kv[1]
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.30, 0.33, 0.36)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.8, 0.9)
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 145, 0)
	sun.light_energy = 1.8
	sun.shadow_enabled = true
	add_child(sun)
	var n := Assets.model(opt.fig)
	add_child(n)
	var box := AABB()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/rot.gdshader")
		mi.material_override = m
		box = box.merge(mi.transform * mi.get_aabb())
	var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false).pop_front()
	if sk and POSES.has(opt.pose):
		var b := BodyAnimator.new(sk)
		b.target = POSES[opt.pose]
		for k in 90:
			b.update(0.03)
	var cam := Camera3D.new()
	add_child(cam)
	cam.near = 0.02
	cam.fov = 40
	var mid := box.get_center()
	var far := box.size.length() * 1.25
	var views := [Vector3(0.25, 0.1, -1), Vector3(-1, 0.25, -0.6), Vector3(0.8, 0.5, 0.9) if opt.fig in ["wretch", "naga"] else Vector3(0.3, 1.0, -0.4)]
	get_window().size = Vector2i(800, 900)
	var sheet := Image.create(800 * 4, 900, false, Image.FORMAT_RGB8)
	for i in 4:
		if i < 3:
			cam.look_at_from_position(mid + views[i].normalized() * far, mid)
		else:
			var h := Vector3(0, 1.62, -0.03) if sk else mid
			if sk:
				h = sk.to_global(sk.get_bone_global_pose(sk.find_bone("head")).origin) + Vector3(0, 0.07, 0)
			cam.look_at_from_position(h + Vector3(0.18, 0.03, -0.55) * (1.3 if sk else 2.6), h)
		for k in 30:
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.resize(800, 900)
		sheet.blit_rect(img, Rect2i(0, 0, 800, 900), Vector2i(i * 800, 0))
	sheet.save_jpg(opt.out, 0.88)
	get_tree().quit()
