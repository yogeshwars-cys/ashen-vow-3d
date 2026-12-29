## Materials for the kit. Uses Assets when it is loaded, and plain colours until textures exist.
class_name KitMats
extends RefCounted

static var _cache: Dictionary = {}

## Kit surfaces that wear a baked material: which one, how many metres it covers, how bright and what tint.
const WORN := {
	&"stone_wall": ["hewn", 2.4, Color(0.62, 0.60, 0.58)],
	&"stone_floor": ["hewn", 2.1, Color(0.80, 0.78, 0.76)],
	&"wood_old": ["planks", 1.5, Color(0.42, 0.34, 0.28)],
	&"ash_ground": ["ash", 3.0, Color(1.0, 0.96, 0.92)],
}


static func mat(name: StringName) -> Material:
	if _cache.has(name):
		return _cache[name]
	var source: Material = null
	if (Assets != null):
		var assets: Object = Assets
		if assets.has_method("mat"):
			source = assets.mat(String(name))
	var result: Material = _prepare(name, source)
	_cache[name] = result
	return result


static func tex(name: StringName) -> Texture2D:
	if (Assets != null):
		var assets: Object = Assets
		if assets.has_method("tex"):
			var found: Variant = assets.tex(String(name))
			if found is Texture2D:
				return found
	return null


## Gives a shader the baked materials it asks for: `rock` fills `rock_a` and `rock_n`.
static func land(m: ShaderMaterial, names: Array) -> void:
	for n: String in names:
		m.set_shader_parameter(n + "_a", load("res://assets/textures/land/%s_a.png" % n))
		m.set_shader_parameter(n + "_n", load("res://assets/textures/land/%s_n.png" % n))


## A baked material laid on from three sides, in the piece's own space.
static func baked(n: String, tile: float, tint := Color.WHITE, lying := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/baked.gdshader")
	m.set_shader_parameter("look", load("res://assets/textures/land/%s_a.png" % n))
	m.set_shader_parameter("form", load("res://assets/textures/land/%s_n.png" % n))
	m.set_shader_parameter("tile", tile)
	m.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	m.set_shader_parameter("lying", lying)
	return m


static func wet_stone() -> Material:
	if _cache.has(&"__wet"):
		return _cache[&"__wet"]
	var shader := load("res://shaders/stone_wet.gdshader") as Shader
	var material := ShaderMaterial.new()
	material.shader = shader
	land(material, ["hewn"])
	material.set_shader_parameter("cloud", tex(&"noise_smoke"))
	material.set_shader_parameter("wet", 0.8)
	_cache[&"__wet"] = material
	return material


static func flame() -> Material:
	if _cache.has(&"__flame"):
		return _cache[&"__flame"]
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/candle_flame.gdshader")
	material.render_priority = 2
	_cache[&"__flame"] = material
	return material


static func shaft(tint: Color, density: float) -> Material:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/light_shaft.gdshader")
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("density", density)
	material.render_priority = 3
	var noise := tex(&"noise_smoke")
	if noise != null:
		material.set_shader_parameter("noise_tex", noise)
		material.set_shader_parameter("use_noise", 1.0)
	return material


static func blood() -> Material:
	if _cache.has(&"__blood"):
		return _cache[&"__blood"]
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/blood_pool.gdshader")
	_cache[&"__blood"] = material
	return material


static func glass(variant: int) -> Material:
	var key := StringName("glass_%d" % variant)
	if _cache.has(key):
		return _cache[key]
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.28
	material.metallic_specular = 0.35
	material.albedo_color = Color(0.55, 0.16, 0.08, 0.78)
	material.emission_enabled = true
	material.emission = Color(0.85, 0.32, 0.12)
	material.emission_energy_multiplier = 2.6
	var picture := tex(StringName("glass_%d" % (1 if variant % 2 == 0 else 2)))
	if picture != null:
		material.albedo_texture = picture
		material.emission_texture = picture
		material.albedo_color = Color(0.35, 0.3, 0.3, 0.96)
		material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		material.emission = Color(1.0, 0.86, 0.74)
		material.emission_energy_multiplier = 1.5
	else:
		material.vertex_color_use_as_albedo = true
	_cache[key] = material
	return material


static func _prepare(name: StringName, source: Material) -> Material:
	if WORN.has(name):
		return _worn(name)
	var sm: StandardMaterial3D = null
	if source is StandardMaterial3D:
		sm = (source as StandardMaterial3D).duplicate() as StandardMaterial3D
	else:
		sm = StandardMaterial3D.new()
		sm.albedo_color = _plain(name)
		sm.roughness = 0.92
	sm.vertex_color_use_as_albedo = true
	if sm.albedo_texture == null:
		sm.roughness = 0.92
		sm.metallic = 0.0
		sm.metallic_specular = 0.16
		if name == &"gold_leaf":
			sm.metallic = 0.82
			sm.roughness = 0.38
			sm.metallic_specular = 0.5
		elif name == &"iron_rust":
			sm.metallic = 0.28
			sm.roughness = 0.74
		elif name == &"wax":
			sm.roughness = 0.48
			sm.metallic_specular = 0.28
		elif name == &"flesh":
			sm.roughness = 0.72
	else:
		sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return sm


## Kept a StandardMaterial3D in world space, because the slicer turns those into the piece's own space when it cuts.
static func _worn(name: StringName) -> Material:
	var w: Array = WORN[name]
	var sm := StandardMaterial3D.new()
	var form: Texture2D = load("res://assets/textures/land/%s_n.png" % w[0])
	sm.albedo_texture = load("res://assets/textures/land/%s_a.png" % w[0])
	sm.albedo_color = w[2]
	sm.vertex_color_use_as_albedo = true
	sm.normal_enabled = true
	sm.normal_texture = form
	sm.normal_scale = 1.15
	sm.roughness_texture = form
	sm.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	sm.ao_enabled = true
	sm.ao_texture = form
	sm.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
	sm.ao_light_affect = 0.3
	sm.metallic_specular = 0.35
	sm.uv1_triplanar = true
	sm.uv1_world_triplanar = true
	sm.uv1_triplanar_sharpness = 4.0
	sm.uv1_scale = Vector3.ONE / float(w[1])
	sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return sm


static func _plain(name: StringName) -> Color:
	match name:
		&"stone_wall":
			return Color(0.40, 0.37, 0.35)
		&"stone_floor":
			return Color(0.34, 0.32, 0.30)
		&"bone_wall":
			return Color(0.72, 0.67, 0.58)
		&"wood_old":
			return Color(0.30, 0.20, 0.13)
		&"iron_rust":
			return Color(0.36, 0.18, 0.12)
		&"cloth_red":
			return Color(0.32, 0.045, 0.04)
		&"flesh":
			return Color(0.34, 0.16, 0.13)
		&"ash_ground":
			return Color(0.28, 0.26, 0.24)
		&"gold_leaf":
			return Color(0.62, 0.48, 0.22)
		&"wax":
			return Color(0.78, 0.70, 0.54)
		_:
			return Color(0.45, 0.43, 0.42)
