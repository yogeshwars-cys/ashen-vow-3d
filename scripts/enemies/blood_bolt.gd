## A sung bolt of blood. Slash or parry sends it back; a blade cut opens it in the air.
class_name BloodBolt
extends Node3D

var shooter: Node3D
var velocity := Vector3.ZERO
var gravity := 0.0
var damage := 13.0
var returned := false
var puddle := false
var _life := 6.0


static func fire(by: Node3D, from: Vector3, to: Vector3, speed := 11.0) -> BloodBolt:
	var b := BloodBolt.new()
	b.shooter = by
	(Game.level if is_instance_valid(Game.level) else by.get_parent()).add_child(b)
	b.global_position = from
	b.velocity = (to - from).normalized() * speed
	Sfx.play("bolt_fire", from)
	return b


func _ready() -> void:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = 0.13
	m.height = 0.34
	m.radial_segments = 14
	m.rings = 8
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.0, 0.0)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.09, 0.03)
	mat.emission_energy_multiplier = 2.6
	mat.roughness = 0.15
	m.material = mat
	mi.mesh = m
	mi.rotation.x = PI * 0.5
	add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.16, 0.06)
	l.light_energy = 1.4
	l.omni_range = 3.2
	add_child(l)
	var a := Area3D.new()
	a.collision_layer = Layers.mask(Layers.ENEMY_HURT)
	a.collision_mask = 0
	a.monitoring = false
	a.set_meta(&"owner_node", self)
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.3
	cs.shape = s
	a.add_child(cs)
	add_child(a)


func center() -> Vector3:
	return global_position


func _physics_process(delta: float) -> void:
	_life -= delta
	velocity.y -= gravity * delta
	var next := global_position + velocity * delta
	if velocity.length() > 0.1:
		look_at(next, Vector3.UP if absf(velocity.normalized().y) < 0.95 else Vector3.RIGHT)
	var q := PhysicsRayQueryParameters3D.create(global_position, next, Layers.mask(Layers.WORLD))
	var wall := get_world_3d().direct_space_state.intersect_ray(q)
	if not wall.is_empty() and not Layers.cuttable(wall.collider):
		_splash(wall.position, wall.normal)
		return
	global_position = next
	if returned:
		for e: Node3D in get_tree().get_nodes_in_group(&"enemy") + get_tree().get_nodes_in_group(&"bolt_target"):
			if e.center().distance_to(global_position) < 0.85:
				var hit := _hit()
				hit.damage = 40.0
				hit.poise = 60.0
				hit.source = Game.player
				e.take_hit(hit)
				_splash(global_position, -velocity.normalized())
				return
	elif is_instance_valid(Game.player):
		var p: Node3D = Game.player
		var near := p.global_position + Vector3(0, clampf(global_position.y - p.global_position.y, 0.3, 1.6), 0)
		if near.distance_to(global_position) < 0.5:
			var got: StringName = p.take_hit(_hit())
			if got == &"parried":
				send_back()
			elif got != &"immune":
				_splash(global_position, -velocity.normalized())
			return
	if _life <= 0.0:
		_splash(global_position, Vector3.UP)


func _hit() -> HitInfo:
	var hit := HitInfo.new()
	hit.damage = damage
	hit.kind = &"bolt"
	hit.direction = velocity.normalized()
	hit.point = global_position
	hit.source = shooter if is_instance_valid(shooter) else null
	return hit


func send_back() -> void:
	returned = true
	gravity = 0.0
	_life = 4.0
	var to := velocity * -1.0
	if is_instance_valid(shooter) and shooter.has_method(&"center"):
		to = shooter.center() - global_position
	velocity = to.normalized() * 19.0


func take_hit(_h: HitInfo) -> StringName:
	if returned:
		return &"immune"
	send_back()
	Slicer.burst(&"sparks", global_position, -velocity.normalized())
	Sfx.play("parry", global_position, -8.0, 1.3)
	return &"hit"


func on_blade_cut(_cut: BladeCut) -> StringName:
	Slicer.burst(&"light", global_position, Vector3.UP)
	_splash(global_position, Vector3.UP, true)
	return &"cut"


func _splash(at: Vector3, normal: Vector3, clean := false) -> void:
	Slicer.burst(&"blood", at, normal)
	Sfx.play("bolt_hit", at, -3.0)
	if puddle and not clean and normal.y > 0.6:
		BloodPuddle.drop(get_parent(), at)
	queue_free()
