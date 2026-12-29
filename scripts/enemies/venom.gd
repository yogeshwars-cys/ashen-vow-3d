## Spat poison. It cannot be parried; it can be dodged, or split in the air with the blade.
class_name Venom
extends BloodBolt

signal split
signal landed

var size := 1.0


static func spit(by: Node3D, from: Vector3, to: Vector3, speed := 12.0, hurt := 12.0, big := 1.0) -> Venom:
	var b := Venom.new()
	b.shooter = by
	b.damage = hurt
	b.size = big
	b.puddle = true
	(Game.level if is_instance_valid(Game.level) else by.get_parent()).add_child(b)
	b.global_position = from
	b.velocity = (to - from).normalized() * speed
	Sfx.play("venom_spit", from)
	return b


func _ready() -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/venom.gdshader")
	m.set_shader_parameter("cloud", KitMats.tex(&"noise_rot"))
	var ball := SphereMesh.new()
	ball.radius = 0.19 * size
	ball.height = 0.38 * size
	ball.radial_segments = 28
	ball.rings = 16
	ball.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = ball
	mi.extra_cull_margin = 2.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = Color(0.62, 0.85, 0.16)
	l.light_energy = 0.9 * size
	l.omni_range = 3.4 * size
	add_child(l)
	var a := Area3D.new()
	a.collision_layer = Layers.mask(Layers.ENEMY_HURT)
	a.collision_mask = 0
	a.monitoring = false
	a.set_meta(&"owner_node", self)
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.34 * size
	cs.shape = s
	a.add_child(cs)
	add_child(a)


func _hit() -> HitInfo:
	var h := super()
	h.kind = &"venom"
	h.parryable = false
	return h


func take_hit(_h: HitInfo) -> StringName:  # a common blow only wets the blade
	return &"immune"


func on_blade_cut(_cut: BladeCut) -> StringName:
	split.emit()
	Slicer.burst(&"venom", global_position, Vector3.UP)
	Slicer.burst(&"light", global_position, Vector3.UP)
	Sfx.play("venom_split", global_position)
	queue_free()
	return &"cut"


func _splash(at: Vector3, normal: Vector3, _clean := false) -> void:
	landed.emit()
	Slicer.burst(&"venom", at, normal)
	Sfx.play("venom_hit", at, -3.0)
	if normal.y > 0.6:
		BloodPuddle.drop(get_parent(), at, true)
	queue_free()
