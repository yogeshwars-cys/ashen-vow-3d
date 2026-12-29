## Water struck by something heavy: a crown, rings, and drops that rain down again. On dry ground only the wet mud flies.
class_name Splash
extends Node3D

var size := 1.0
var wet := true
var _t := 0.0
var _mats: Array[ShaderMaterial] = []
static var _tube: CylinderMesh
static var _sheet: PlaneMesh
static var _drop: QuadMesh
static var _puff: QuadMesh
static var _proc := {}


static func up(parent: Node, at: Vector3, how_big := 1.0) -> void:
	var s := Splash.new()
	s.size = how_big
	var land: Variant = Game.level.get("land") if is_instance_valid(Game.level) else null
	if land is Atarax:
		at.y = (land as Atarax).surface_at(at.x, at.z) + 0.03
		s.wet = (land as Atarax).depth_at(at.x, at.z) > 0.02
	parent.add_child(s)
	s.global_position = at
	s.reset_physics_interpolation()


func _ready() -> void:
	if _tube == null:
		_tube = CylinderMesh.new()
		_tube.cap_top = false
		_tube.cap_bottom = false
		_tube.radial_segments = 72
		_tube.rings = 7
		_sheet = PlaneMesh.new()
		_sheet.size = Vector2(2, 2)
		_drop = QuadMesh.new()
		_drop.size = Vector2(0.045, 0.16)
		var m := StandardMaterial3D.new()
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = _round()
		m.roughness = 0.2
		m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		m.distance_fade_min_distance = 0.5
		m.distance_fade_max_distance = 1.6
		_drop.material = m
		_puff = QuadMesh.new()
		var f := m.duplicate() as StandardMaterial3D
		f.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		f.distance_fade_max_distance = 4.0
		f.roughness = 1.0
		_puff.material = f
	if wet:
		_layer(_tube, false, Vector3.ONE * size)
		_layer(_sheet, true, Vector3(3.0, 1.0, 3.0) * size)
	var p := GPUParticles3D.new()
	p.amount = clampi(int(170 * size), 50, 320)
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	p.lifetime = 1.25
	p.one_shot = true
	p.explosiveness = 0.94
	p.draw_pass_1 = _drop
	p.process_material = _throw(snappedf(size, 0.25))
	p.visibility_aabb = AABB(Vector3(-6, -2, -6), Vector3(12, 9, 12))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.emitting = true
	if size > 0.8:  # the spray that hangs after it
		var q := GPUParticles3D.new()
		q.amount = 14
		q.lifetime = 1.5
		q.one_shot = true
		q.explosiveness = 0.9
		q.draw_pass_1 = _puff
		q.process_material = _mist()
		q.scale = Vector3.ONE * size
		q.visibility_aabb = p.visibility_aabb
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(q)
		q.emitting = true


func _layer(mesh: Mesh, flat_: bool, by: Vector3) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/splash.gdshader")
	m.set_shader_parameter("flat_", flat_)
	m.set_shader_parameter("seed", randf())
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.scale = by
	mi.extra_cull_margin = 2.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_mats.append(m)


static func _throw(big: float) -> ParticleProcessMaterial:
	if not _proc.has(big):
		var m := ParticleProcessMaterial.new()
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		m.emission_sphere_radius = 0.35 * big
		m.direction = Vector3.UP
		m.spread = 42.0
		m.initial_velocity_min = 2.5 * sqrt(big)
		m.initial_velocity_max = 7.5 * sqrt(big)
		m.gravity = Vector3(0, -11, 0)
		m.scale_min = 0.5
		m.scale_max = 2.2
		m.color = Color(0.34, 0.34, 0.26, 0.95)
		_proc[big] = m
	return _proc[big]


static func _mist() -> ParticleProcessMaterial:
	if not _proc.has(&"mist"):
		var m := ParticleProcessMaterial.new()
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		m.emission_sphere_radius = 0.5
		m.direction = Vector3.UP
		m.spread = 50.0
		m.initial_velocity_min = 0.6
		m.initial_velocity_max = 2.2
		m.gravity = Vector3(0, -0.9, 0)
		m.damping_min = 0.8
		m.damping_max = 1.4
		m.scale_min = 0.9
		m.scale_max = 2.0
		var g := Gradient.new()
		g.set_color(0, Color(0.34, 0.34, 0.29, 0.34))
		g.set_color(1, Color(0.34, 0.34, 0.29, 0.0))
		var r := GradientTexture1D.new()
		r.gradient = g
		m.color_ramp = r
		_proc[&"mist"] = m
	return _proc[&"mist"]


static func _round() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color.WHITE)
	g.set_color(1, Color(1, 1, 1, 0))
	var x := GradientTexture2D.new()
	x.gradient = g
	x.width = 32
	x.height = 32
	x.fill = GradientTexture2D.FILL_RADIAL
	x.fill_from = Vector2(0.5, 0.5)
	x.fill_to = Vector2(1.0, 0.5)
	return x


func _process(delta: float) -> void:
	_t += delta
	for m in _mats:
		m.set_shader_parameter("t", minf(_t / (0.75 + 0.25 * size), 1.0))
	if _t > 1.8:
		queue_free()
