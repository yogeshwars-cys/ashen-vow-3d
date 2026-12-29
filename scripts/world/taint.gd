## A pillar of corruption. What it gives off runs on to the next one, and one that is still being fed cannot be cleansed:
## the knight has to follow the flow back to where it begins.
class_name Taint
extends Node3D

signal cleansed()
signal refused(why: StringName)

const TALL := 6.6
const CLEANSE := 2.6

var clean := false
var fed_by: Taint
var use: LevelBase.Use
var guarded := Callable()  # says whether its brood still lives

var _aura: ShaderMaterial
var _flow: ShaderMaterial
var _stream: MeshInstance3D
var _light: OmniLight3D
var _busy := false


static func _card_material(shader: String) -> ShaderMaterial:
	return Atarax._material(shader)


func _init(place: Vector3) -> void:
	position = place


func _ready() -> void:
	_aura = _card_material("taint")
	_aura.set_shader_parameter("anger", 0.0)
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 1.0
	c.bottom_radius = 1.0
	c.height = 1.0
	c.radial_segments = 56
	c.rings = 48
	c.cap_top = false
	c.cap_bottom = false
	mi.mesh = c
	mi.material_override = _aura
	mi.position.y = TALL * 0.5
	mi.scale = Vector3(1.9, TALL + 2.0, 1.9)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var level := get_parent() as LevelBase
	var land: Atarax = level.get("land")
	if land:
		var stone := MeshInstance3D.new()
		stone.mesh = land.kit["tall_pillar"]
		stone.material_override = land.town
		stone.transform = Transform3D(Basis(Vector3.UP, position.x), Vector3(0, -0.15, 0))
		add_child(stone)
	level.solid(self, Vector3(1.7, TALL, 1.7), Vector3(0, TALL * 0.5, 0))
	_light = OmniLight3D.new()
	_light.light_color = Color(0.75, 0.10, 0.12)
	_light.light_energy = 3.4
	_light.omni_range = 12.0
	_light.position.y = 3.2
	add_child(_light)
	if clean:
		_set_clean(1.0)


func top() -> Vector3:
	return global_position + Vector3(0, TALL + 0.4, 0)


## The stream that runs from here to `to`, high over the roofs.
func feed(to: Taint) -> void:
	to.fed_by = self
	if clean:
		return
	var b := to.position + Vector3(0, TALL + 0.4, 0) - position
	var a := Vector3(0, TALL + 0.4, 0)
	var lift := 7.0 + a.distance_to(b) * 0.10
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var many := 60
	var pts: Array[Vector3] = []
	for i in many + 1:
		var t := float(i) / many
		pts.append(a.lerp(b, t) + Vector3(0, lift * 4.0 * t * (1.0 - t), 0))
	for i in many:
		for q: Array in [[i, -1.0], [i, 1.0], [i + 1, 1.0], [i, -1.0], [i + 1, 1.0], [i + 1, -1.0]]:
			var k: int = q[0]
			var d := (pts[mini(k + 1, many)] - pts[maxi(k - 1, 0)]).normalized()
			st.set_normal(d)
			st.set_uv(Vector2(q[1], float(k) / many))
			st.add_vertex(pts[k])
	_flow = _card_material("taint_flow")
	_flow.set_shader_parameter("long", a.distance_to(b))
	_stream = MeshInstance3D.new()
	_stream.mesh = st.commit()
	_stream.material_override = _flow
	_stream.extra_cull_margin = 4.0
	_stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_stream)


func _process(_delta: float) -> void:
	if not clean:
		_light.light_energy = 3.0 + sin(Time.get_ticks_msec() * 0.004) * 0.8 + randf() * 0.3


## The knight lays his hand on it.
func touch() -> void:
	if clean or _busy:
		return
	var p := Game.player
	if guarded.is_valid() and guarded.call():
		refused.emit(&"guarded")
		return
	if is_instance_valid(fed_by) and not fed_by.clean:
		_flare(p)
		refused.emit(&"fed")
		return
	_busy = true
	p.lock(true)
	p.look_toward(global_position + Vector3(0, 2.6, 0), 0.5)
	Sfx.play("purify", global_position, 3.0)
	var hand := OmniLight3D.new()
	hand.light_color = Color(1.0, 0.80, 0.46)
	hand.light_energy = 0.0
	hand.omni_range = 9.0
	add_child(hand)
	hand.global_position = p.global_position.lerp(global_position, 0.45) + Vector3(0, 1.4, 0)
	var tw := create_tween()
	tw.set_parallel()
	tw.tween_property(hand, "light_energy", 9.0, CLEANSE)
	tw.tween_method(_set_clean, 0.0, 1.0, CLEANSE)
	for i in 6:
		tw.tween_callback(func() -> void: Slicer.burst(&"light", hand.global_position + Vector3(randf_range(-0.4, 0.4), randf_range(-0.6, 0.9), randf_range(-0.4, 0.4)), Vector3.UP)).set_delay(i * CLEANSE / 6.0)
	tw.chain().tween_callback(func() -> void:
		clean = true
		_busy = false
		p.lock(false)
		TimeFx.shake(0.03, 0.6)
		Sfx.play("absolution", global_position, 2.0, 0.8)
		if use:
			use.act = Callable()
		cleansed.emit())
	tw.chain().tween_property(hand, "light_energy", 0.0, 1.4)
	tw.chain().tween_callback(hand.queue_free)


func _set_clean(k: float) -> void:
	_aura.set_shader_parameter("clean", k)
	if _flow:
		_flow.set_shader_parameter("gone", k)
	_light.light_color = Color(0.75, 0.10, 0.12).lerp(Color(1.0, 0.74, 0.40), k)
	_light.light_energy = lerpf(3.0, 1.6, k)


## What still runs into it strikes back.
func _flare(p: Node3D) -> void:
	Sfx.play("taint_flare", global_position, 3.0)
	Slicer.burst(&"blood", global_position + Vector3(0, 1.6, 0), Vector3.UP)
	var tw := create_tween()
	tw.tween_property(_aura, "shader_parameter/anger", 1.0, 0.1)
	tw.tween_property(_aura, "shader_parameter/anger", 0.0, 1.2)
	var hit := HitInfo.new()
	hit.damage = 9.0
	hit.kind = &"slam"
	hit.parryable = false
	hit.direction = ((p.global_position - global_position) * Vector3(1, 0, 1)).normalized()
	hit.point = p.global_position + Vector3(0, 1.2, 0)
	p.take_hit(hit)
	p.velocity += hit.direction * 7.0
