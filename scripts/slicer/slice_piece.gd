## A cut fragment. It can be cut again until it is smaller than 0.12 m.
class_name SlicePiece
extends RigidBody3D

const MIN_EXTENT := 0.12

var opts: Dictionary = {}


func _ready() -> void:
	add_to_group(&"cuttable")
	add_to_group(&"slicer_piece")
	if not has_meta(&"owner_node"):
		set_meta(&"owner_node", self)


func world_extent() -> float:
	var mi := find_mesh()
	if mi == null or mi.mesh == null:
		return 0.0
	var size := mi.mesh.get_aabb().size * global_basis.get_scale().abs()
	return maxf(size.x, maxf(size.y, size.z))


func on_blade_cut(cut: BladeCut) -> StringName:
	if world_extent() < MIN_EXTENT:
		return &"ignored"
	var host := get_node_or_null("/root/Slicer")
	if host == null or not host.has_method(&"slice_node"):
		return &"ignored"
	var made: Array = host.slice_node(self, cut, opts)
	if made.is_empty():
		return &"ignored"
	return &"cut"


func find_mesh() -> MeshInstance3D:
	for c in find_children("*", "MeshInstance3D", true, false):
		if c is MeshInstance3D and not (c as Node).has_meta(&"no_slice"):
			return c
	return null
