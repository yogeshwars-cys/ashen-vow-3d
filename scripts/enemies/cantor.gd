## Keeps its distance and sings blood. Screams when anyone comes close.
class_name Cantor
extends EnemyBase

var _sing := 2.0
var _count := 0


func _setup() -> void:
	kind = &"cantor"
	max_health = 58.0
	max_poise = 40.0
	height = 2.0
	width = 0.34
	walk_speed = 2.0
	keep = 8.0
	sight = 24.0
	voice = "cantor_song"
	idle_pose = {"chest": Vector3(6, 0, 0), "head": Vector3(16, 0, 0), "upper_arm_r": Vector3(0, 0, -14), "upper_arm_l": Vector3(0, 0, 14)}
	ready_pose = {"chest": Vector3(10, 0, 0), "head": Vector3(14, 0, 0), "upper_arm_r": Vector3(26, 0, 4), "upper_arm_l": Vector3(26, 0, -4), "forearm_r": Vector3(20, 0, 0), "forearm_l": Vector3(20, 0, 0)}
	attacks = [
		attack_defaults({"range": 16.0, "min_range": 3.6, "windup": 0.95, "strike": 0.7, "hit_at": 0.0, "recover": 0.9, "sound": "cantor_song", "sing": true, "speed": 8.0,
			"wind_pose": {"spine": Vector3(8, 0, 0), "chest": Vector3(16, 0, 0), "head": Vector3(30, 0, 0), "upper_arm_r": Vector3(30, 0, 60), "upper_arm_l": Vector3(30, 0, -60), "forearm_r": Vector3(20, 0, 30), "forearm_l": Vector3(20, 0, -30)},
			"hit_pose": {"spine": Vector3(-14, 0, 0), "chest": Vector3(-16, 0, 0), "head": Vector3(10, 0, 0), "upper_arm_r": Vector3(84, 0, 10), "upper_arm_l": Vector3(84, 0, -10)}}),
		attack_defaults({"range": 3.5, "windup": 0.62, "strike": 0.3, "damage": 9.0, "reach": 3.8, "arc": -1.0, "recover": 0.8, "sound": "cantor_scream", "parryable": false, "kind": &"slam",
			"wind_pose": {"spine": Vector3(16, 0, 0), "chest": Vector3(22, 0, 0), "head": Vector3(34, 0, 0), "upper_arm_r": Vector3(-20, 0, 40), "upper_arm_l": Vector3(-20, 0, -40)},
			"hit_pose": {"spine": Vector3(-26, 0, 0), "chest": Vector3(-24, 0, 0), "head": Vector3(30, 0, 0), "upper_arm_r": Vector3(-40, 0, 60), "upper_arm_l": Vector3(-40, 0, -60)}}),
	]


func _enter(next: StringName) -> void:
	if next == &"strike":
		_count = 0
	super._enter(next)


func _strike(delta: float, gap: Vector3) -> void:
	if not _attack.get("sing", false):
		super._strike(delta, gap)
		return
	_go(Vector3.ZERO, 0)
	_face(gap, delta, turn_rate)
	if _count < 3 and _t >= _count * 0.24:
		_count += 1
		var at := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("head")).origin) - global_basis.z * 0.3
		var lead := Vector3.ZERO
		if target is CharacterBody3D:
			lead = (target as CharacterBody3D).velocity * Vector3(1, 0, 1) * 0.25
		BloodBolt.fire(self, at, target.global_position + Vector3(0, 1.25, 0) + lead)
	if _t >= _attack.strike:
		_enter(&"recover")


func _try_hit() -> bool:
	var got := super._try_hit()
	if got and is_instance_valid(target):
		target.set(&"velocity", to_target().normalized() * 9.0 + Vector3(0, 2.5, 0))
	return got
