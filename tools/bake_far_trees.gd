extends SceneTree
## Photographs each near tree from two sides for the crossed cards that stand in for it far away.
## Godot --path . -s tools/bake_far_trees.gd  ->  logs/tmp/tree_<name>.png  (tools/trees.sh does the rest)

const SHADER := "shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D spray : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bark : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float mask = 0.0;
void fragment() {
	if (COLOR.a > 0.5) { vec4 s = texture(spray, UV); ALBEDO = s.rgb * COLOR.rgb * 1.2; ALPHA = s.a; ALPHA_SCISSOR_THRESHOLD = 0.4; }
	else ALBEDO = texture(bark, UV).rgb * COLOR.rgb * 1.2;
	ALBEDO = mix(ALBEDO, vec3(1.0), mask);
}"


func _initialize() -> void:
	go.call_deferred()


func go() -> void:
	var trees: Node = (load("res://assets/models/trees.glb") as PackedScene).instantiate()
	for pair: Array in [["fir", "fir"], ["leafy", "leafy"], ["dead", "fir"]]:
		var mesh: Mesh = null
		for mi: MeshInstance3D in trees.find_children("*", "MeshInstance3D", true, false):
			if mi.name == pair[0]:
				mesh = mi.mesh
		var box := mesh.get_aabb()
		var half := maxf(maxf(-box.position.x, box.end.x), maxf(-box.position.z, box.end.z))
		var vp := SubViewport.new()
		vp.size = Vector2i(2048, 2048)
		vp.transparent_bg = true
		vp.own_world_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = SHADER
		m.set_shader_parameter("spray", load("res://assets/textures/land/%s_a.png" % pair[1]))
		m.set_shader_parameter("bark", load("res://assets/textures/land/bark_a.png"))
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = m
		mi.scale = Vector3(box.end.y / (2.0 * half), 1, box.end.y / (2.0 * half))  # fill the square
		var stand := Node3D.new()
		vp.add_child(stand)
		var turn := Node3D.new()
		stand.add_child(turn)
		turn.add_child(mi)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = box.end.y
		cam.far = 200.0
		vp.add_child(cam)
		cam.position = Vector3(0, box.end.y / 2.0, 100)
		for mask in 2:
			var out := Image.create(4096, 2048, false, Image.FORMAT_RGB8)
			m.set_shader_parameter("mask", float(mask))
			for side in 2:
				turn.rotation.y = -PI / 2.0 * side
				for i in 4:
					await process_frame
				await RenderingServer.frame_post_draw
				var img := vp.get_texture().get_image()
				img.convert(Image.FORMAT_RGB8)
				out.blit_rect(img, Rect2i(0, 0, 2048, 2048), Vector2i(2048 * side, 0))
			out.save_png("res://logs/tmp/tree_%s%s.png" % [pair[0], ["", "_mask"][mask]])
		print("TREE %s half %.2f top %.2f" % [pair[0], half, box.end.y])
		vp.queue_free()
	trees.free()
	quit()
