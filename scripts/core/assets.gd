## Models and triplanar materials. A missing file becomes a labelled grey stand-in.
extends Node

const MODEL_DIR := "res://assets/models/"
const TEX_DIR := "res://assets/textures/"

const COLOURS: Dictionary = {
	&"stone_wall": Color(0.45, 0.43, 0.40),
	&"stone_floor": Color(0.32, 0.31, 0.30),
	&"bone_wall": Color(0.78, 0.74, 0.66),
	&"wood_old": Color(0.28, 0.18, 0.11),
	&"iron_rust": Color(0.35, 0.16, 0.10),
	&"cloth_red": Color(0.35, 0.05, 0.06),
	&"flesh": Color(0.32, 0.12, 0.11),
	&"ash_ground": Color(0.25, 0.24, 0.23),
	&"gold_leaf": Color(0.72, 0.58, 0.28),
	&"wax": Color(0.85, 0.78, 0.62),
}

var _mats: Dictionary = {}
var _tex: Dictionary = {}


func has_model(model_name: String) -> bool:
	return ResourceLoader.exists(MODEL_DIR + model_name + ".glb")


func model(model_name: String) -> Node3D:
	var path := MODEL_DIR + model_name + ".glb"
	if ResourceLoader.exists(path):
		var packed := load(path) as PackedScene
		if packed != null:
			var inst := packed.instantiate()
			if inst is Node3D:
				return inst
			var wrap := Node3D.new()
			wrap.name = model_name
			if inst is Node:
				wrap.add_child(inst)
			return wrap
	return _fallback(model_name)


func mat(mat_name: String) -> Material:
	var key := StringName(mat_name)
	if _mats.has(key):
		return _mats[key]
	var material := StandardMaterial3D.new()
	var tint: Color = COLOURS.get(key, Color(0.5, 0.5, 0.52))
	material.albedo_color = tint
	material.roughness = 0.86
	var albedo := _load_tex(TEX_DIR + mat_name + "_albedo.png")
	var normal := _load_tex(TEX_DIR + mat_name + "_normal.png")
	var orm := _load_tex(TEX_DIR + mat_name + "_orm.png")
	if albedo != null:
		material.albedo_texture = albedo
		material.albedo_color = Color.WHITE
	if normal != null:
		material.normal_enabled = true
		material.normal_texture = normal
	if orm != null:
		material.ao_enabled = true
		material.ao_texture = orm
		material.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		material.roughness_texture = orm
		material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		material.metallic_texture = orm
		material.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		material.metallic = 1.0
	if albedo != null or normal != null or orm != null:
		material.uv1_triplanar = true
		material.uv1_world_triplanar = true
		material.uv1_scale = Vector3(0.45, 0.45, 0.45)
	_mats[key] = material
	return material


func tex(tex_name: String) -> Texture2D:
	var key := StringName(tex_name)
	if _tex.has(key):
		var cached: Variant = _tex[key]
		return cached as Texture2D
	var found := _load_tex(TEX_DIR + tex_name + "_albedo.png")
	if found == null:
		found = _load_tex(TEX_DIR + tex_name + ".png")
	_tex[key] = found
	return found


func _load_tex(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _fallback(model_name: String) -> Node3D:
	var root := Node3D.new()
	root.name = model_name
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "Mesh"
	var box := BoxMesh.new()
	box.size = Vector3(0.6, 1.2, 0.3)
	mesh_inst.mesh = box
	mesh_inst.position.y = 0.6
	var stand_in := StandardMaterial3D.new()
	stand_in.albedo_color = Color(0.48, 0.48, 0.50)
	mesh_inst.material_override = stand_in
	root.add_child(mesh_inst)
	var label := Label3D.new()
	label.name = "Label"
	label.text = model_name
	label.font_size = 48
	label.position = Vector3(0.0, 1.45, 0.0)
	label.modulate = Color(0.92, 0.90, 0.84)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	root.add_child(label)
	return root
