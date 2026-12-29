## A boiling patch that burns whoever stands in it, then dries.
class_name BloodPuddle
extends Node3D

var poison := false
var _t := 0.0
var _bite := 0.0
var _mat: ShaderMaterial


static func drop(parent: Node, at: Vector3, poison := false) -> void:
	var p := BloodPuddle.new()
	p.poison = poison
	parent.add_child(p)
	# what bursts on a man runs down to the floor, or lies on the water
	var hit := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.3, 0), at - Vector3(0, 6, 0), Layers.mask(Layers.WORLD)))
	if not hit.is_empty():
		at.y = hit.position.y
		if is_instance_valid(Game.level) and Game.level.get("land") is Atarax:
			at.y = maxf(at.y, (Game.level.get("land") as Atarax).surface_at(at.x, at.z))
	p.global_position = at + Vector3(0, 0.02, 0)


func _ready() -> void:
	var mi := MeshInstance3D.new()
	var m := PlaneMesh.new()
	m.size = Vector2(2.3, 2.3)
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/boiling_blood.gdshader")
	if poison:
		_mat.set_shader_parameter("body", Vector3(0.05, 0.065, 0.008))
		_mat.set_shader_parameter("hot", Vector3(0.42, 0.62, 0.05))
	m.material = _mat
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	scale = Vector3(0.1, 1, 0.1)


func _physics_process(delta: float) -> void:
	_t += delta
	_bite -= delta
	var s := minf(1.0, _t * 5.0)
	scale = Vector3(s, 1, s)
	_mat.set_shader_parameter("life", clampf(4.0 - _t, 0.0, 1.0))
	var p := Game.player
	if _bite <= 0.0 and _t < 3.8 and is_instance_valid(p) and absf(p.global_position.y - global_position.y) < 0.4 and ((p.global_position - global_position) * Vector3(1, 0, 1)).length() < 1.0:
		_bite = 0.6
		var hit := HitInfo.new()
		hit.damage = 6.0
		hit.kind = &"bolt"
		hit.parryable = false
		p.take_hit(hit)
	if _t > 4.0:
		queue_free()
