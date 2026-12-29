## The column of light on the altar. Three cuts put it out.
class_name LightColumn
extends Node3D

signal cut_made(count: int)

const HEIGHT := 22.0

var count := 0
var armed := false
var _mat := ShaderMaterial.new()
var _gaps := [0.0, 0.0, 0.0]
var _planes := [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
var _power := 1.0
var _hunger := 0.0
var _lamp := OmniLight3D.new()
var _hum: AudioStreamPlayer


func _ready() -> void:
	_mat.shader = preload("res://shaders/light_column.gdshader")
	for r in [1.05, 0.62]:
		var c := CylinderMesh.new()
		c.top_radius = r * 0.7
		c.bottom_radius = r
		c.height = HEIGHT
		c.radial_segments = 40
		c.rings = 40
		c.cap_top = false
		c.cap_bottom = false
		c.material = _mat
		var mi := MeshInstance3D.new()
		mi.mesh = c
		mi.position.y = HEIGHT * 0.5
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	var area := Area3D.new()
	area.collision_layer = Layers.mask(Layers.SLICEABLE)
	area.collision_mask = 0
	area.set_meta(&"owner_node", self)
	var cs := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = 1.0
	s.height = 6.0
	cs.shape = s
	cs.position.y = 3.0
	area.add_child(cs)
	add_child(area)
	_lamp.light_color = Color(1.0, 0.72, 0.38)
	_lamp.light_energy = 7.0
	_lamp.omni_range = 20.0
	_lamp.omni_attenuation = 1.2
	_lamp.position.y = 2.4
	add_child(_lamp)
	_hum = Sfx.loop("light_hum", -10.0)


func _exit_tree() -> void:
	if is_instance_valid(_hum):
		_hum.stop()


func center() -> Vector3:
	return global_position + Vector3(0, 1.6, 0)


func on_blade_cut(cut: BladeCut) -> StringName:
	if not armed or count >= 3:
		return &"ignored"
	_planes[count] = Vector4(cut.plane.normal.x, cut.plane.normal.y, cut.plane.normal.z, cut.plane.d)
	_gaps[count] = 0.03
	count += 1
	_hunger = 1.0
	var at := global_position + Vector3(0, 1.6, 0)
	for i in 5:
		Slicer.burst(&"light", at + Vector3(randf_range(-0.8, 0.8), randf_range(-0.8, 1.4), randf_range(-0.8, 0.8)), cut.plane.normal)
	Sfx.play("cantor_scream", null, -2.0, 0.55 - count * 0.06)
	Sfx.play("absolution", null, -4.0, 0.7)
	TimeFx.shake(0.05 + count * 0.02, 0.9)
	cut_made.emit(count)
	return &"cut"


func _process(delta: float) -> void:
	var real := TimeFx.real_delta(delta)
	for i in count:
		_gaps[i] = minf(0.24 + 0.1 * i if count < 3 else 14.0, _gaps[i] + real * (0.35 if count < 3 else 2.0 + _gaps[i] * 3.0))
	_hunger = move_toward(_hunger, 0.22 * count, real * 0.5)
	_power = move_toward(_power, 0.0 if count >= 3 else 1.0 - 0.2 * count, real * 0.45)
	_mat.set_shader_parameter("cuts", _planes)
	_mat.set_shader_parameter("gaps", _gaps)
	_mat.set_shader_parameter("power", _power)
	_mat.set_shader_parameter("hunger", _hunger)
	_lamp.light_energy = 7.0 * _power * (1.0 - _hunger * 0.35 * absf(sin(Time.get_ticks_msec() * 0.031)))
	if is_instance_valid(_hum):
		_hum.pitch_scale = 1.0 + 0.18 * _hunger
		_hum.volume_db = -10.0 + linear_to_db(maxf(_power, 0.001))
