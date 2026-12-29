## Poses a rig in code. A pose is {bone: Vector3 degrees}, turned about the body's own axes: +X swings a hanging limb
## forward, +Z lifts the right arm out. Poses blend through damping, so nothing ever snaps.
class_name BodyAnimator
extends RefCounted

const BONES: Array[String] = ["hips", "spine", "chest", "neck", "head", "upper_arm_l", "forearm_l", "hand_l", "upper_arm_r", "forearm_r", "hand_r",
	"thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r"]

var skeleton: Skeleton3D
var target := {}
var speed := 12.0
var drop := 0.0  # metres the hips sink
var push := Vector3.ZERO  # hit reaction, degrees about X and Z
var stride := 1.5
var walk_amount := 0.0
var sway := 1.0

var _idx := {}
var _rest := {}
var _parent := {}
var _now := {}
var _hip_rest := Vector3.ZERO
var _hip_drop := 0.0
var _phase := 0.0
var _walk := 0.0
var _time := randf() * 10.0
var _push := Vector3.ZERO
var _push_v := Vector3.ZERO


func _init(sk: Skeleton3D) -> void:
	skeleton = sk
	if sk == null:  # a thing without bones: it moves itself
		return
	for b in BONES:
		var i := sk.find_bone(b)
		if i < 0:
			continue
		_idx[b] = i
		_rest[b] = sk.get_bone_global_rest(i).basis.orthonormalized()
		var p := sk.get_bone_parent(i)
		_parent[b] = sk.get_bone_global_rest(p).basis.orthonormalized() if p >= 0 else Basis.IDENTITY
		_now[b] = Vector3.ZERO
	_hip_rest = sk.get_bone_rest(_idx["hips"]).origin


func shove(local_dir: Vector3, amount: float) -> void:
	_push_v += Vector3(local_dir.z, 0, -local_dir.x) * amount


func step(distance: float) -> void:
	_phase = fposmod(_phase + distance / stride * TAU, TAU)


func update(delta: float) -> void:
	if skeleton == null:
		return
	_time += delta
	_walk = move_toward(_walk, walk_amount, delta * 5.0)
	_push_v += (-_push * 130.0 - _push_v * 13.0) * minf(delta, 0.033)
	_push += _push_v * minf(delta, 0.033)
	var k := 1.0 - exp(-speed * delta)
	_hip_drop = lerpf(_hip_drop, drop, k)
	for b: String in _idx:
		_now[b] = (_now[b] as Vector3).lerp(target.get(b, Vector3.ZERO), k)
		var add := _living(b)
		var d := Basis.from_euler((_now[b] + add) * (PI / 180.0), EULER_ORDER_YXZ)
		skeleton.set_bone_pose_rotation(_idx[b], ((_parent[b] as Basis).inverse() * d * (_rest[b] as Basis)).get_rotation_quaternion())
	var bounce := absf(sin(_phase)) * 0.035 * _walk
	skeleton.set_bone_pose_position(_idx["hips"], _hip_rest + (_parent["hips"] as Basis).inverse() * Vector3(sin(_phase) * 0.025 * _walk, bounce - _hip_drop, 0))


## Breathing, walking and being hit, added on top of the pose.
func _living(b: String) -> Vector3:
	var s := sin(_phase) * _walk
	var c := cos(_phase) * _walk
	match b:
		"thigh_r":
			return Vector3(s * 30.0, 0, 0)
		"thigh_l":
			return Vector3(-s * 30.0, 0, 0)
		"shin_r":
			return Vector3(-maxf(0.0, c) * 48.0 - 4.0 * _walk, 0, 0)
		"shin_l":
			return Vector3(-maxf(0.0, -c) * 48.0 - 4.0 * _walk, 0, 0)
		"foot_r":
			return Vector3(maxf(0.0, -s) * -14.0, 0, 0)
		"foot_l":
			return Vector3(maxf(0.0, s) * -14.0, 0, 0)
		"upper_arm_r":
			return Vector3(-s * 14.0, 0, 0)
		"upper_arm_l":
			return Vector3(s * 14.0, 0, 0)
		"hips":
			return Vector3(0, s * 6.0, 0)
		"spine":
			return Vector3(sin(_time * 1.6) * 1.2 * sway, -s * 7.0, 0) + _push * 0.45
		"chest":
			return Vector3(sin(_time * 1.6 + 0.5) * 1.4 * sway, 0, sin(_time * 0.7) * 1.2 * sway) + _push * 0.45
		"head":
			return Vector3(0, sin(_time * 0.6) * 4.0 * sway, sin(_time * 0.9) * 2.0 * sway) - _push * 0.5
	return Vector3.ZERO


func has_bone(b: String) -> bool:
	return _idx.has(b)


## Hangs a model from a bone. `along` and `edge` are the model's +Y and +X in body space while the rig is at rest.
func attach(bone: String, node: Node3D, along: Vector3, edge: Vector3, offset := Vector3.ZERO) -> BoneAttachment3D:
	var at := BoneAttachment3D.new()
	at.bone_name = bone
	skeleton.add_child(at)
	var rest := skeleton.get_bone_global_rest(_idx[bone])
	var y := along.normalized()
	var x := (edge - y * edge.dot(y)).normalized()
	node.transform = rest.affine_inverse() * Transform3D(Basis(x, y, x.cross(y)), rest.origin + offset)
	at.add_child(node)
	return at
