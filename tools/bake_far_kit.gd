extends SceneTree
## Photographs every building from twelve sides, for the cards that stand in for it far away.
## Godot --path . -s tools/bake_far_kit.gd  ->  logs/tmp/far_kit_{look,mask,form}.png, assets/map/far_kit.json  (tools/far_kit.sh does the rest)

const ROWS := ["house_a", "house_b", "house_c", "house_d", "house_e", "house_f", "tower_a", "tower_b", "wall_a", "wall_b", "windmill", "chapel", "crypt", "arches_a", "arches_b", "keep"]
const SIDES := 12
const CELL := 384  # points a picture, twice the finished size


func _initialize() -> void:
	go.call_deferred()


func go() -> void:
	var code := FileAccess.get_file_as_string("res://shaders/town.gdshaderinc")
	code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, fog_disabled;\ninstance uniform float turned;\ninstance uniform float foot;\nuniform int want = 0;\n" + code
	var last := code.rfind("	FOG = air(")
	assert(last > 0)
	code = code.substr(0, last) + "	if (at.y < foot) discard;\n	ALBEDO *= mix(1.0, sn.a, 0.6);\n	vec3 seen = FRONT_FACING ? b : -b;\n	seen = vec3(seen.x * cos(turned) - seen.z * sin(turned), seen.y, seen.x * sin(turned) + seen.z * cos(turned));\n	if (want == 1) ALBEDO = vec3(1.0);\n	if (want == 2) ALBEDO = vec3(seen.xy * 0.5 + 0.5, a > 0.95 && lit > 0.5 ? 1.0 : 0.0);\n	EMISSION = vec3(0.0);\n	ROUGHNESS = 1.0;\n}\n"
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = code
	m.set_shader_parameter("cloud", load("res://assets/textures/noise_smoke.png") if ResourceLoader.exists("res://assets/textures/noise_smoke.png") else null)
	for n in ["rock", "planks"]:
		m.set_shader_parameter(n + "_a", load("res://assets/textures/land/%s_a.png" % n))
		m.set_shader_parameter(n + "_n", load("res://assets/textures/land/%s_n.png" % n))
	var kit: Node = (load("res://assets/models/kit.glb") as PackedScene).instantiate()
	var vp := SubViewport.new()
	vp.size = Vector2i(SIDES * CELL, ROWS.size() * CELL)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color.BLACK
	vp.add_child(env)
	var out := {}
	for r in ROWS.size():
		var mesh: Mesh = null
		for mi: MeshInstance3D in kit.find_children("*", "MeshInstance3D", true, false):
			if mi.name == ROWS[r]:
				mesh = mi.mesh
		var box := mesh.get_aabb()
		var half := 0.0
		for v: Vector3 in (mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			half = maxf(half, Vector2(v.x, v.z).length())
		half *= 1.02
		var foot := maxf(box.position.y, -4.0)
		var high := (box.end.y - foot) * 1.02
		out[ROWS[r]] = [r, half, foot, high]
		for k in SIDES:
			var holder := Node3D.new()
			holder.position = Vector3(k + 0.5, -r - 1.0, -0.5)
			holder.scale = Vector3(0.5 / half, 1.0 / high, 0.5 / half)
			vp.add_child(holder)
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = m
			mi.rotation.y = -TAU * k / SIDES
			mi.position.y = -foot
			mi.lod_bias = 100.0
			mi.set_instance_shader_parameter("turned", TAU * k / SIDES)
			mi.set_instance_shader_parameter("foot", foot)
			holder.add_child(mi)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = ROWS.size()
	cam.position = Vector3(SIDES / 2.0, -ROWS.size() / 2.0, 4.0)
	cam.far = 10.0
	vp.add_child(cam)
	for want in 3:
		m.set_shader_parameter("want", want)
		for i in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("res://logs/tmp/far_kit_%s.png" % ["look", "mask", "form"][want])
	FileAccess.open("res://assets/map/far_kit.json", FileAccess.WRITE).store_string(JSON.stringify(out))
	print("KIT pictures %s" % vp.size)
	kit.free()
	quit()
