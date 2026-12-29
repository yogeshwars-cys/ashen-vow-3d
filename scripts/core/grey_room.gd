## Grey stand-in used when a chapter has no level script yet. Feet spawn at y=0.
extends Node3D

var _spawns: Dictionary = {}


func build() -> void:
	if bool(get_meta(&"built", false)):
		return
	set_meta(&"built", true)
	var id := String(get_meta(&"chapter_id", &"grey"))
	_spawns = {
		&"": Transform3D.IDENTITY,
		&"start": Transform3D.IDENTITY,
		&"west": Transform3D(Basis.IDENTITY, Vector3(-4.0, 0.0, 2.0)),
		&"east": Transform3D(Basis.IDENTITY, Vector3(4.0, 0.0, 2.0)),
	}
	var body := StaticBody3D.new()
	body.name = "Floor"
	body.collision_layer = Layers.mask(Layers.WORLD)
	body.collision_mask = 0
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(40.0, 1.0, 40.0)
	shape_node.shape = shape
	shape_node.position.y = -0.5
	body.add_child(shape_node)
	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(40.0, 1.0, 40.0)
	mesh_inst.mesh = box
	mesh_inst.position.y = -0.5
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.42, 0.42, 0.44)
	mesh_inst.material_override = floor_mat
	body.add_child(mesh_inst)
	add_child(body)

	var cube := MeshInstance3D.new()
	cube.name = "Marker"
	var cube_mesh := BoxMesh.new()
	cube_mesh.size = Vector3(1.0, 1.0, 1.0)
	cube.mesh = cube_mesh
	cube.position = Vector3(0.0, 0.5, -3.0)
	var cube_mat := StandardMaterial3D.new()
	cube_mat.albedo_color = Color(0.62, 0.62, 0.66)
	cube.material_override = cube_mat
	add_child(cube)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
	sun.shadow_enabled = false
	add_child(sun)
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.52, 0.52, 0.55)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.55, 0.58)
	env.ambient_light_energy = 1.0
	env_node.environment = env
	add_child(env_node)

	for key in _spawns.keys():
		if String(key) == "":
			continue
		var marker := Marker3D.new()
		marker.name = String(key)
		marker.transform = _spawns[key]
		add_child(marker)

	var label := Label3D.new()
	label.text = id
	label.position = Vector3(0.0, 1.7, -3.0)
	label.font_size = 64
	label.modulate = Color(0.93, 0.93, 0.9)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)


func spawn_point(checkpoint_id: StringName) -> Transform3D:
	if _spawns.has(checkpoint_id):
		return _spawns[checkpoint_id]
	return _spawns.get(&"", Transform3D.IDENTITY)
