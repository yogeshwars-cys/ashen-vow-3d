## Drop on a prop root. Mesh children become cuttable; an angle can be required.
class_name Sliceable
extends Node3D

signal cut_done(pieces: Array)

@export var required_angle_deg: float = -1.0
@export var angle_tolerance: float = 25.0
@export var impulse: float = 1.6
@export var cap_kind: String = "stone"
@export var burst: StringName = &"dust"
@export var sfx_name: String = "debris_stone"
@export var soft: bool = false

var _guide: MeshInstance3D
var _phase := 0.0
var _middle := Vector3.ZERO
var _opened := false


func _ready() -> void:
	add_to_group(&"cuttable")
	_tag_colliders(self)
	_middle = _local_aabb().get_center()
	_build_guide()


func _process(delta: float) -> void:
	if _guide == null or not _guide.visible:
		return
	var step := delta
	var time_fx := get_node_or_null("/root/TimeFx")
	if time_fx != null and time_fx.has_method(&"real_delta"):
		step = time_fx.real_delta(delta)
	_phase += step
	var pulse := 1.0 + 0.06 * sin(_phase * 5.0)
	_guide.scale = Vector3(pulse, 1.0, pulse)


func center() -> Vector3:
	return global_transform * _middle


## Ordinary slashes open soft things and only spark on the rest.
func on_slash(cut: BladeCut) -> StringName:
	return on_blade_cut(cut) if soft and required_angle_deg < 0.0 else &"blocked"


func on_blade_cut(cut: BladeCut) -> StringName:
	if _opened:
		return &"ignored"
	if required_angle_deg >= 0.0:
		if cut.stroke.length_squared() < 0.0000001:
			return &"blocked"
		var ang := rad_to_deg(atan2(cut.stroke.y, cut.stroke.x))
		if _line_delta(ang, required_angle_deg) > angle_tolerance:
			return &"blocked"
	var host := get_node_or_null("/root/Slicer")
	if host == null or not host.has_method(&"slice_node"):
		return &"ignored"
	var made: Array = host.slice_node(self, cut, _opts())
	if made.is_empty():
		return &"ignored"
	if _guide != null:
		_guide.visible = false
	_opened = true
	cut_done.emit(made)
	return &"cut"


func _opts() -> Dictionary:
	var use_burst := burst
	var use_sfx := sfx_name
	if cap_kind == "flesh":
		if burst == &"dust":
			use_burst = &"blood"
		if sfx_name == "debris_stone":
			use_sfx = "slice_wet"
	return {
		"cap": _cap_material(),
		"impulse": impulse,
		"hide_source": true,
		"sfx": use_sfx,
		"burst": use_burst,
	}


func _cap_material() -> Material:
	match cap_kind:
		"flesh":
			return MeshSlicer.flesh_cap()
		"wood":
			return MeshSlicer.wood_cap()
		_:
			return MeshSlicer.stone_cap()


func _line_delta(a: float, b: float) -> float:
	var d := fposmod(absf(a - b), 180.0)
	if d > 90.0:
		d = 180.0 - d
	return d


func _tag_colliders(n: Node) -> void:
	if n is CollisionObject3D and not n.has_meta(&"owner_node"):
		n.set_meta(&"owner_node", self)
	for c in n.get_children():
		_tag_colliders(c)


func _build_guide() -> void:
	if required_angle_deg < 0.0:
		return
	var box := _local_aabb()
	var cyl := CylinderMesh.new()
	var reach := maxf(box.size.length() * 0.72, 0.35)
	cyl.top_radius = 0.012
	cyl.bottom_radius = 0.012
	cyl.height = reach
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.93, 0.78, 0.9)
	mat.emission_enabled = true
	mat.emission = Color(0.91, 0.76, 0.44)
	mat.emission_energy_multiplier = 2.6
	cyl.material = mat
	_guide = MeshInstance3D.new()
	_guide.name = "GuideLine"
	_guide.mesh = cyl
	_guide.position = box.get_center()
	_guide.rotation.z = deg_to_rad(required_angle_deg) - PI * 0.5
	_guide.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_guide.set_meta(&"no_slice", true)
	add_child(_guide)


func _local_aabb() -> AABB:
	var found := false
	var box := AABB()
	var inv := global_transform.affine_inverse()
	for c in find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.has_meta(&"no_slice") or mi.mesh == null:
			continue
		var ab: AABB = (inv * mi.global_transform) * mi.mesh.get_aabb()
		if not found:
			box = ab
			found = true
		else:
			box = box.merge(ab)
	if not found:
		return AABB(Vector3(-0.5, -0.5, -0.5), Vector3(1, 1, 1))
	return box
