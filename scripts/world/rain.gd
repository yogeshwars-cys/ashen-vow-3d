## Rain round the wagon and drops off the edge of its cover. `amount` 0..1.
class_name Rain
extends Node3D

const DROPS := 24000

var amount := 0.0
var tint := Color(0.5, 0.45, 0.42)
var gone := 0.0
var follow := false  # falls round whoever looks, not round the wagon
var ash := false  # burnt flakes instead of water
var _mats: Array[ShaderMaterial] = []


func _ready() -> void:
	for d in 2:
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/rain.gdshader")
		m.set_shader_parameter("drip", float(d))
		m.set_shader_parameter("edge", Wagon.EDGE - 0.07)
		q.material = m
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = q
		mm.instance_count = 130 if d else 5200 if ash else DROPS
		for i in mm.instance_count:
			mm.set_instance_transform(i, Transform3D.IDENTITY)
		m.set_shader_parameter("follow", follow)
		m.set_shader_parameter("ash", float(ash))
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.visible = not (follow and d)
		n.custom_aabb = AABB(Vector3(-20, -3, -20), Vector3(40, 18, 40)) if not follow else AABB(Vector3.ONE * -4000, Vector3.ONE * 8000)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		_mats.append(m)


func _process(_delta: float) -> void:
	visible = amount > 0.002
	_mats[0].set_shader_parameter("amount", amount)
	_mats[0].set_shader_parameter("gone", gone)
	_mats[1].set_shader_parameter("amount", clampf(amount * 1.6 - 0.25, 0.0, 1.0))
	for m in _mats:
		m.set_shader_parameter("tint", tint)
