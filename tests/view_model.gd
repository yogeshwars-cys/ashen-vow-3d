extends Node3D
## A plain look at one far-off model. -- --model=indrel --from=x,y,z --to=x,y,z --fov=30 --out=logs/shots/x.png


func _ready() -> void:
	var o := {"model": "indrel", "from": "-70,40,420", "to": "0,62,0", "fov": "24", "out": "logs/shots/model.png"}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		o[kv[0]] = kv[1]
	var v := func(s: String) -> Vector3:
		var p := s.split(",")
		return Vector3(float(p[0]), float(p[1]), float(p[2]))
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.36, 0.30, 0.26)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.5, 0.45, 0.42)
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, -0.9, 0)
	add_child(sun)
	var m: Node3D = (load("res://assets/models/%s.glb" % o.model) as PackedScene).instantiate()
	add_child(m)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/%s.gdshader" % ("far_castle" if o.model == "indrel" else "wet_rock"))
	KitMats.land(mat, ["masonry"] if o.model == "indrel" else ["rock", "heath"])
	mat.set_shader_parameter("cloud", KitMats.tex(&"noise_smoke"))
	for n: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		n.material_override = mat
	var c := Camera3D.new()
	add_child(c)
	c.fov = float(o.fov)
	c.far = 2000.0
	c.look_at_from_position(v.call(o.from), v.call(o.to))
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(o.out)
	get_tree().quit()
