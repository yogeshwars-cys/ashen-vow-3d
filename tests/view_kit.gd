extends Node3D
## A line-up of pieces of the kit. -- --only=heap,tall_oak_a --out=file.jpg


func _ready() -> void:
	var opt := {"only": "", "out": "logs/shots/kit.jpg"}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2:
			opt[kv[0]] = kv[1]
	add_child(Atmosphere.make(&"land"))
	RenderingServer.global_shader_parameter_set(&"mist", Vector4(0, 0, 0, 0))
	var kit := Atarax._pieces("kit")
	var m := Atarax._material("town")
	KitMats.land(m, ["rock", "planks"])
	m.set_shader_parameter("wet", 0.55)
	var floor_ := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.10, 0.085, 0.06)
	pm.material = gm
	floor_.mesh = pm
	add_child(floor_)
	var mi := MeshInstance3D.new()
	mi.material_override = m
	add_child(mi)
	var cam := Camera3D.new()
	cam.fov = 40
	add_child(cam)
	var names: PackedStringArray = opt.only.split(",")
	var cols := 4
	get_window().size = Vector2i(640, 560)
	var sheet := Image.create(640 * cols, 560 * ceili(names.size() / float(cols)), false, Image.FORMAT_RGB8)
	for i in names.size():
		mi.mesh = kit[names[i]]
		var box: AABB = mi.mesh.get_aabb()
		var top := box.end.y
		var mid := Vector3(box.get_center().x, top * 0.45, box.get_center().z)
		var far: float = maxf(maxf(box.size.x, box.size.z), top) * 1.45 + 0.6
		cam.look_at_from_position(mid + Vector3(0.55, 0.38, 1.0).normalized() * far, mid)
		RenderingServer.global_shader_parameter_set(&"eye_at", Vector4(cam.position.x, cam.position.y, cam.position.z, 0))
		for k in 14:
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.resize(640, 560)
		sheet.blit_rect(img, Rect2i(0, 0, 640, 560), Vector2i((i % cols) * 640, (i / cols) * 560))
	sheet.save_jpg(opt.out, 0.88)
	get_tree().quit()
