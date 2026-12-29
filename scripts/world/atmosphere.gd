## The lighting presets. Volumetric fog and SSAO on, SDFGI off, at most a few shadowed lights.
class_name Atmosphere
extends RefCounted

static func make(preset: StringName) -> Node3D:
	var root := Node3D.new()
	root.name = "Atmosphere_%s" % preset
	var env := _base_env()
	var world := WorldEnvironment.new()
	world.environment = env
	root.add_child(world)
	match preset:
		&"choir":
			_choir(root, env)
		&"altar":
			_altar(root, env)
		&"morning":
			_morning(root, env)
		&"road":
			_road(root, env, road_light())
		&"land":
			_road(root, env, land_light())
			root.set_meta(&"lift", 3.0)  # one walks through its shadows, so they must be readable
		_:
			_nave(root, env)
	return root


static func _base_env() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.02, 0.02, 0.025)
	env.ambient_light_energy = 0.05
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.7
	env.ssao_power = 1.4
	env.ssao_detail = 0.4
	env.ssao_horizon = 0.12
	env.ssao_sharpness = 0.98
	env.ssao_light_affect = 0.5
	env.ssil_enabled = false
	env.sdfgi_enabled = false
	env.ssr_enabled = false
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_bloom = 0.1
	env.glow_hdr_threshold = 1.05
	env.glow_hdr_scale = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.012
	env.fog_aerial_perspective = 0.35
	env.fog_sky_affect = 0.4
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.012
	env.volumetric_fog_albedo = Color(0.25, 0.22, 0.2)
	env.volumetric_fog_emission = Color(0, 0, 0)
	env.volumetric_fog_gi_inject = 0.0
	env.volumetric_fog_ambient_inject = 0.2
	env.volumetric_fog_length = 48.0
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_anisotropy = 0.15
	env.adjustment_enabled = false
	return env


## Film-like response: bright things pale instead of turning into flat colour.
static func _agx(env: Environment, exposure: float) -> void:
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_agx_contrast = 1.45
	env.tonemap_agx_white = 8.0
	env.tonemap_exposure = exposure


static func _nave(root: Node3D, env: Environment) -> void:
	env.background_color = Color(0.16, 0.035, 0.02)
	env.ambient_light_color = Color(0.42, 0.48, 0.62)
	env.ambient_light_energy = 0.22
	_agx(env, 2.3)
	env.fog_light_color = Color(0.14, 0.15, 0.18)
	env.fog_density = 0.008
	env.volumetric_fog_density = 0.014
	env.volumetric_fog_albedo = Color(0.2, 0.18, 0.17)
	env.volumetric_fog_length = 36.0
	env.ssao_intensity = 2.15
	env.ssao_radius = 1.3
	env.ssao_power = 1.55
	env.glow_intensity = 0.38
	env.glow_hdr_threshold = 1.12
	var key := _sun(0.16, Color(0.58, 0.66, 0.82), Vector3(0.15, 0.86, -0.28), true)
	key.light_volumetric_fog_energy = 0.35
	key.light_specular = 0.08
	root.add_child(key)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 2.4, 0)
	fill.light_color = Color(0.55, 0.62, 0.78)
	fill.light_energy = 0.05
	fill.omni_range = 22.0
	fill.shadow_enabled = false
	fill.light_volumetric_fog_energy = 0.0
	fill.light_specular = 0.0
	root.add_child(fill)
	root.add_child(_mist(Vector3(20, 1.15, 34), 0.42, Color(0.32, 0.3, 0.28), 0.35))


static func _choir(root: Node3D, env: Environment) -> void:
	env.background_color = Color(0, 0, 0)
	env.ambient_light_color = Color(0.36, 0.40, 0.52)  # a little cold in the shadows, against the candles
	env.ambient_light_energy = 0.26
	_agx(env, 2.3)
	env.fog_light_color = Color(0.06, 0.0, 0.0)
	env.fog_density = 0.02
	env.volumetric_fog_density = 0.03
	env.volumetric_fog_albedo = Color(0.17, 0.10, 0.09)
	env.volumetric_fog_ambient_inject = 0.08
	env.volumetric_fog_anisotropy = 0.4
	env.glow_intensity = 0.8
	env.glow_bloom = 0.18
	env.glow_hdr_threshold = 0.82
	env.ssao_intensity = 1.4
	var red := _sun(0.42, Color(0.72, 0.02, 0.015), Vector3.DOWN, true)
	red.light_volumetric_fog_energy = 0.55
	red.light_specular = 0.05
	root.add_child(red)
	var spot := SpotLight3D.new()
	spot.name = "GoldBeam"
	spot.position = Vector3(0, 13.5, 0)
	spot.rotation_degrees = Vector3(-90, 0, 0)
	spot.light_color = Color(1.0, 0.84, 0.5)
	spot.light_energy = 16.0
	spot.spot_range = 20.0
	spot.spot_angle = 11.0
	spot.spot_angle_attenuation = 0.45
	spot.shadow_enabled = true
	spot.light_volumetric_fog_energy = 7.0
	spot.light_specular = 0.4
	root.add_child(spot)
	var shaft := _beam_mesh(14.0, 0.35, 1.15, Color(1.0, 0.6, 0.22), 0.34, true)
	root.add_child(shaft)


static func _altar(root: Node3D, env: Environment) -> void:
	env.background_color = Color(0, 0, 0)
	env.ambient_light_color = Color(0.36, 0.40, 0.50)
	env.ambient_light_energy = 0.16
	_agx(env, 1.7)
	env.fog_density = 0.022
	env.fog_light_color = Color(0.015, 0.01, 0.008)
	env.volumetric_fog_density = 0.038
	env.volumetric_fog_albedo = Color(0.60, 0.53, 0.42)
	env.volumetric_fog_ambient_inject = 0.015
	env.volumetric_fog_anisotropy = 0.55
	env.glow_intensity = 1.2
	env.glow_bloom = 0.42
	env.glow_hdr_threshold = 0.62
	env.ssao_intensity = 0.9
	var spot := SpotLight3D.new()
	spot.name = "AltarColumn"
	spot.position = Vector3(0, 15.0, 0)
	spot.rotation_degrees = Vector3(-90, 0, 0)
	spot.light_color = Color(1.0, 0.95, 0.84)
	spot.light_energy = 28.0
	spot.spot_range = 24.0
	spot.spot_angle = 13.5
	spot.spot_angle_attenuation = 0.35
	spot.shadow_enabled = true
	spot.light_volumetric_fog_energy = 9.0
	spot.light_specular = 0.55
	root.add_child(spot)


static func _morning(root: Node3D, env: Environment) -> void:
	env.background_mode = Environment.BG_SKY
	env.sky = _sky(1.0, 0.0, 0.22, 0.02, Color(0.7, 0.71, 0.72), Color(0.45, 0.46, 0.48))
	env.ambient_light_color = Color(0.66, 0.67, 0.69)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.05
	env.glow_enabled = false
	env.ssao_intensity = 0.28
	env.ssao_radius = 0.8
	env.fog_light_color = Color(0.74, 0.75, 0.76)
	env.fog_density = 0.005
	env.fog_aerial_perspective = 0.85
	env.volumetric_fog_density = 0.003
	env.volumetric_fog_albedo = Color(0.8, 0.81, 0.82)
	env.volumetric_fog_ambient_inject = 0.65
	env.volumetric_fog_anisotropy = 0.0
	env.adjustment_enabled = false
	var sun := _sun(0.72, Color(0.88, 0.89, 0.9), Vector3(0.25, 0.92, 0.18), true)
	sun.shadow_blur = 2.6
	sun.light_specular = 0.08
	sun.light_volumetric_fog_energy = 0.25
	root.add_child(sun)


## The road into Atarax. The sky is torn open low behind Castle Indrel, and all the light comes from there.
## Every value runs from the first to the second as `k` goes 0 to 1: orange grey, then red grey.
const ROAD := {
	glow = [Color(1.15, 0.80, 0.52), Color(0.68, 0.49, 0.42)],
	low = [Color(0.330, 0.278, 0.232), Color(0.128, 0.112, 0.112)],
	high = [Color(0.135, 0.128, 0.126), Color(0.044, 0.038, 0.041)],
	dark = [Color(0.058, 0.053, 0.052), Color(0.016, 0.0135, 0.015)],
	ground = [Color(0.050, 0.045, 0.040), Color(0.022, 0.018, 0.017)],
	sun = [Color(1.0, 0.83, 0.66), Color(1.0, 0.73, 0.61)],
}
const LIGHT_YAW := 0.27  # toward Indrel: this far ahead of straight right
const LIGHT_RISE := 0.30


## The three skies of the owner's map: grey rain that hides what lies beyond, orange once the rain has stopped, and blood red.
const SKIES := {
	glow = [Color(0.58, 0.50, 0.48), Color(1.55, 0.62, 0.17), Color(1.50, 0.13, 0.05)],
	low = [Color(0.122, 0.114, 0.117), Color(0.330, 0.158, 0.060), Color(0.250, 0.026, 0.017)],
	high = [Color(0.046, 0.044, 0.048), Color(0.150, 0.074, 0.036), Color(0.105, 0.012, 0.010)],
	dark = [Color(0.017, 0.016, 0.018), Color(0.044, 0.024, 0.016), Color(0.026, 0.005, 0.005)],
	ground = [Color(0.022, 0.019, 0.019), Color(0.045, 0.028, 0.018), Color(0.026, 0.008, 0.007)],
	sun = [Color(0.96, 0.84, 0.77), Color(1.0, 0.66, 0.36), Color(1.0, 0.36, 0.24)],
}
const SUN_POWER := Vector3(0.72, 1.05, 0.95)
const AMBIENT := Vector3(1.45, 1.70, 2.20)
const FILL := [Color(0.105, 0.102, 0.108), Color(0.22, 0.155, 0.105), Color(0.40, 0.185, 0.150)]  # light in the shadows that the sky alone would leave black


static func road_light() -> Vector3:
	return Vector3(cos(LIGHT_YAW), LIGHT_RISE, -sin(LIGHT_YAW)).normalized()


## The same light on the map itself, where -Z is north and the ride went north-west.
static func land_light() -> Vector3:
	return road_light().rotated(Vector3.UP, PI / 4.0)


## `reach`: metres of haze at which two thirds of a thing is lost.
static func weather(root: Node3D, k: float, reach := 110.0, flash := 0.0) -> void:
	var at := func(n: StringName) -> Color: return (ROAD[n][0] as Color).lerp(ROAD[n][1], k)
	var c := {}
	for n: StringName in [&"glow", &"low", &"high", &"dark", &"ground", &"sun"]:
		c[n] = at.call(n)
	_air(root, c, lerpf(0.40, 0.22, k), lerpf(1.05, 1.25, k), lerpf(1.0, 0.72, k), reach, flash)


## The weather at a place on the map. `here`: how much of each sky stands over it; `ahead`: over the land toward the light.
static func under(root: Node3D, here: Vector3, ahead: Vector3, stand: Vector2, reach: float, flash := 0.0) -> void:
	ahead = ahead.lerp(here, 0.92 * here.x)
	var c := {}
	for n: StringName in SKIES:
		var z := ahead if n == &"glow" else here
		var s: Array = SKIES[n]
		c[n] = (s[0] as Color) * z.x + (s[1] as Color) * z.y + (s[2] as Color) * z.z
	var sky := (root.get_child(0) as WorldEnvironment).environment.sky.sky_material as ShaderMaterial
	sky.set_shader_parameter("zoned", 1.0)
	sky.set_shader_parameter("stand", stand)
	sky.set_shader_parameter("here", here)
	if not root.has_meta(&"zoned"):
		root.set_meta(&"zoned", true)
		sky.set_shader_parameter("zones", load("res://assets/textures/sky_zones.png"))
		for n: String in ["glow", "low", "high", "dark"]:
			var v := (SKIES[n] as Array).map(func(q: Color) -> Vector3: return Vector3(q.r, q.g, q.b))
			sky.set_shader_parameter(n + "s", Basis(v[0], v[1], v[2]))
	var env := (root.get_child(0) as WorldEnvironment).environment
	var fill: Color = (FILL[0] as Color) * here.x + (FILL[1] as Color) * here.y + (FILL[2] as Color) * here.z
	env.ambient_light_sky_contribution = 0.5
	env.ambient_light_color = (fill * (2.0 / (AMBIENT.dot(here) * float(root.get_meta(&"lift", 1.0))))).linear_to_srgb()
	_air(root, c, 0.22, AMBIENT.dot(here), SUN_POWER.dot(here), reach, flash)


static func _air(root: Node3D, c: Dictionary, spill: float, ambient: float, power: float, reach: float, flash: float) -> void:
	var env := (root.get_child(0) as WorldEnvironment).environment
	var sky := env.sky.sky_material as ShaderMaterial
	var open := clampf(reach / 1500.0, 0.18, 1.0)  # close haze also hides the tear in the sky
	for pair: Array in [["glow_color", &"glow"], ["low_color", &"low"], ["high_color", &"high"], ["dark_color", &"dark"], ["ground_color", &"ground"]]:
		var q: Color = c[pair[1]]
		sky.set_shader_parameter(pair[0], Vector3(q.r, q.g, q.b))
	sky.set_shader_parameter("open", open)
	sky.set_shader_parameter("haze", lerpf(1.0, 0.45, open))
	sky.set_shader_parameter("flash", flash)
	var low: Color = c[&"low"]
	var glow: Color = c[&"glow"]
	var away := low * 0.62
	var toward := low * 0.42 + glow * spill * open
	var l: Vector3 = root.get_meta(&"light")
	var flat := Vector2(l.x, l.z).normalized()
	var put := func(n: StringName, q: Color, a: float) -> void: RenderingServer.global_shader_parameter_set(n, Vector4(q.r, q.g, q.b, a))
	put.call(&"air_near", away, reach)
	put.call(&"air_far", toward, 3.2)
	put.call(&"mist", low * 0.85 + glow * 0.06, 0.0012)
	RenderingServer.global_shader_parameter_set(&"air_light", Vector4(flat.x, 0.0, flat.y, 45.0))
	env.fog_light_color = away.lerp(toward, 0.35)
	env.fog_density = 1.0 / reach
	env.ambient_light_energy = ambient * float(root.get_meta(&"lift", 1.0))
	var sun := root.get_node("Sun") as DirectionalLight3D
	sun.light_color = c[&"sun"]
	sun.light_energy = lerpf(0.75, 1.9, open) * power + flash * 1.2


static func _road(root: Node3D, env: Environment, l: Vector3) -> void:
	root.set_meta(&"light", l)
	var sky := Sky.new()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/sky_atarax.gdshader")
	mat.set_shader_parameter("cloud", KitMats.tex(&"noise_smoke"))
	mat.set_shader_parameter("toward", Vector3(l.x, 0.10, l.z).normalized())
	sky.sky_material = mat
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL  # reflections of the sky a little at a time
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_agx_contrast = 1.45
	env.tonemap_agx_white = 8.0
	env.tonemap_exposure = 1.75
	env.fog_aerial_perspective = 0.0
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.12
	env.volumetric_fog_density = 0.004
	env.volumetric_fog_albedo = Color(0.6, 0.55, 0.52)
	env.volumetric_fog_length = 60.0
	env.volumetric_fog_ambient_inject = 0.0
	env.volumetric_fog_sky_affect = 0.0
	env.ssao_intensity = 2.0
	env.ssao_radius = 0.8
	env.ssil_enabled = false
	env.glow_intensity = 0.55
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 0.95
	var sun := _sun(1.0, Color.WHITE, l, true)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 190.0
	sun.directional_shadow_split_1 = 0.03
	sun.directional_shadow_split_2 = 0.10
	sun.directional_shadow_split_3 = 0.35
	sun.shadow_blur = 1.8
	sun.light_angular_distance = 0.0
	sun.light_volumetric_fog_energy = 1.6
	sun.light_specular = 0.6
	sun.name = "Sun"
	root.add_child(sun)
	weather(root, 0.0)


static func _sky(grey: float, smoke: float, cloud: float, sun_size: float, horizon: Color, zenith: Color) -> Sky:
	var sky := Sky.new()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/sky_crimson.gdshader")
	mat.set_shader_parameter("grey", grey)
	mat.set_shader_parameter("smoke", smoke)
	mat.set_shader_parameter("cloud", cloud)
	mat.set_shader_parameter("sun_angular", sun_size)
	mat.set_shader_parameter("horizon_color", Vector3(horizon.r, horizon.g, horizon.b))
	mat.set_shader_parameter("zenith_color", Vector3(zenith.r, zenith.g, zenith.b))
	sky.sky_material = mat
	return sky


static func _sun(energy: float, color: Color, from_dir: Vector3, shadows: bool) -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.shadow_enabled = shadows
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	light.directional_shadow_max_distance = 60.0
	light.directional_shadow_blend_splits = true
	light.shadow_bias = 0.04
	light.shadow_normal_bias = 1.1
	light.light_specular = 0.22
	light.light_volumetric_fog_energy = 1.0
	var z := from_dir.normalized()
	var x := Vector3.UP.cross(z)
	if x.length_squared() < 1e-6:
		x = Vector3.RIGHT
	x = x.normalized()
	var y := z.cross(x).normalized()
	light.transform.basis = Basis(x, y, z)
	return light


static func _mist(size: Vector3, density: float, albedo: Color, y: float) -> FogVolume:
	var fog := FogVolume.new()
	fog.size = size
	fog.position = Vector3(0, y, 0)
	var mat := FogMaterial.new()
	mat.density = density
	mat.albedo = albedo
	mat.emission = Color(0, 0, 0)
	fog.material = mat
	return fog


static func _particles(smoke: bool) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.name = "Smoke" if smoke else "Ash"
	particles.amount = 40 if smoke else 640
	particles.lifetime = 10.0 if smoke else 8.0
	particles.preprocess = 8.0
	particles.explosiveness = 0.0
	particles.fixed_fps = 0
	particles.interpolate = true
	particles.local_coords = true
	particles.visibility_aabb = AABB(Vector3(-28, -3, -28), Vector3(56, 22, 56))
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/ash_fall.gdshader")
	if smoke:
		material.set_shader_parameter("smoke", 1.0)
		material.set_shader_parameter("span", 26.0)
		material.set_shader_parameter("height", 6.5)
		material.set_shader_parameter("drift", 1.6)
		material.set_shader_parameter("size_min", 1.6)
		material.set_shader_parameter("size_max", 3.4)
		material.set_shader_parameter("ash_color", Vector3(0.28, 0.09, 0.05))
	else:
		material.set_shader_parameter("span", 42.0)
		material.set_shader_parameter("height", 13.0)
		material.set_shader_parameter("drift", 0.85)
		material.set_shader_parameter("size_min", 0.02)
		material.set_shader_parameter("size_max", 0.07)
	particles.process_material = material
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	var draw := StandardMaterial3D.new()
	draw.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	draw.billboard_keep_scale = true
	draw.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	draw.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	draw.vertex_color_use_as_albedo = true
	draw.albedo_color = Color.WHITE
	draw.cull_mode = BaseMaterial3D.CULL_DISABLED
	draw.disable_receive_shadows = true
	draw.albedo_texture = soft_dot()
	quad.material = draw
	particles.draw_pass_1 = quad
	return particles


static func _beam_mesh(height: float, radius0: float, radius1: float, tint: Color, density: float, from_above: bool) -> MeshInstance3D:
	var forge := MeshForge.new()
	forge.color = Color.WHITE
	var steps := 8
	for k in 3:
		var ang := float(k) * PI / 3.0
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		for i in steps:
			var t0 := float(i) / float(steps)
			var t1 := float(i + 1) / float(steps)
			var y0 := lerpf(height, 0.15, t0) if from_above else lerpf(0.15, height, t0)
			var y1 := lerpf(height, 0.15, t1) if from_above else lerpf(0.15, height, t1)
			var r0 := lerpf(radius0, radius1, t0)
			var r1 := lerpf(radius0, radius1, t1)
			var a := Vector3(0, y0, 0) - dir * r0
			var b := Vector3(0, y0, 0) + dir * r0
			var c := Vector3(0, y1, 0) + dir * r1
			var d := Vector3(0, y1, 0) - dir * r1
			var u0 := 0.15 + t0 * 0.55
			var u1 := 0.15 + t1 * 0.55
			forge.add_quad_uv(a, b, c, d, Vector2(0, u0), Vector2(1, u0), Vector2(1, u1), Vector2(0, u1))
	var mesh := forge.commit(KitMats.shaft(tint, density))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return mi


static var _dot: GradientTexture2D


static func soft_dot() -> GradientTexture2D:
	if _dot == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.4), Color(1, 1, 1, 0)])
		_dot = GradientTexture2D.new()
		_dot.gradient = g
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(0.5, 0.5)
		_dot.fill_to = Vector2(1.0, 0.5)
		_dot.width = 128
		_dot.height = 128
	return _dot
