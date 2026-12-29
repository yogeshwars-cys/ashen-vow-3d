## Plate, chain and patience. Ordinary steel only sparks; the seam in the plate shows which way he opens.
class_name Penitent
extends EnemyBase

const ANGLES: Array[float] = [35.0, 145.0, 90.0, 0.0]


func _setup() -> void:
	kind = &"penitent"
	max_health = 165.0
	max_poise = 130.0
	height = 2.2
	width = 0.46
	walk_speed = 1.55
	keep = 3.6
	turn_rate = 2.7
	broken_time = 4.0
	armoured = true
	voice = "penitent_voice"
	idle_pose = {"chest": Vector3(-6, 0, 0), "head": Vector3(-14, 0, 0), "upper_arm_r": Vector3(10, 0, 8), "forearm_r": Vector3(24, 0, 0), "upper_arm_l": Vector3(8, 0, -8), "forearm_l": Vector3(20, 0, 0)}
	ready_pose = {"spine": Vector3(-6, -8, 0), "chest": Vector3(-6, -8, 0), "head": Vector3(4, 14, 0), "upper_arm_r": Vector3(30, 0, 18), "forearm_r": Vector3(62, 0, 0), "upper_arm_l": Vector3(26, 0, -14), "forearm_l": Vector3(48, 0, 0)}
	attacks = [
		attack_defaults({"range": 2.8, "windup": 0.98, "strike": 0.34, "hit_at": 0.12, "damage": 34.0, "reach": 3.1, "arc": 0.55, "recover": 1.25, "kind": &"slam", "sound": "swing_heavy", "speed": 20.0, "slam": true,
			"wind_pose": {"hips": Vector3(8, 0, 0), "spine": Vector3(20, 0, 0), "chest": Vector3(22, 0, 0), "head": Vector3(-24, 0, 0), "upper_arm_r": Vector3(178, 0, 12), "forearm_r": Vector3(48, 0, 0), "upper_arm_l": Vector3(166, 0, -14), "forearm_l": Vector3(56, 0, 0)},
			"hit_pose": {"hips": Vector3(-14, 0, 0), "spine": Vector3(-34, 0, 0), "chest": Vector3(-30, 0, 0), "head": Vector3(38, 0, 0), "upper_arm_r": Vector3(62, 0, -6), "forearm_r": Vector3(8, 0, 0), "upper_arm_l": Vector3(58, 0, 6), "forearm_l": Vector3(12, 0, 0), "thigh_r": Vector3(40, 0, 0), "shin_r": Vector3(-44, 0, 0)}}),
		attack_defaults({"range": 2.9, "windup": 0.82, "strike": 0.36, "hit_at": 0.13, "damage": 24.0, "reach": 3.1, "arc": -0.1, "recover": 1.0, "kind": &"heavy", "sound": "swing_heavy", "speed": 15.0, "lunge": 1.4,
			"wind_pose": {"hips": Vector3(0, -30, 0), "spine": Vector3(0, -34, 0), "chest": Vector3(0, -40, 0), "head": Vector3(0, 60, 0), "upper_arm_r": Vector3(20, 0, 86), "forearm_r": Vector3(20, 0, 20), "upper_arm_l": Vector3(70, 40, 0), "forearm_l": Vector3(40, 0, 0)},
			"hit_pose": {"hips": Vector3(0, 34, 0), "spine": Vector3(-10, 36, 0), "chest": Vector3(-8, 50, 0), "head": Vector3(0, -50, 0), "upper_arm_r": Vector3(84, 34, 14), "forearm_r": Vector3(8, 0, 0), "upper_arm_l": Vector3(10, 0, -60)}}),
		attack_defaults({"range": 7.5, "min_range": 4.0, "windup": 0.85, "strike": 0.75, "hit_at": 0.12, "damage": 28.0, "reach": 1.9, "arc": 0.4, "recover": 1.3, "kind": &"heavy", "sound": "penitent_voice", "speed": 12.0, "lunge": 7.6, "weight": 0.8,
			"wind_pose": {"spine": Vector3(-22, 0, 0), "chest": Vector3(-20, 0, 0), "head": Vector3(-6, 0, 0), "upper_arm_r": Vector3(-30, 0, 20), "upper_arm_l": Vector3(-24, 0, -24), "thigh_r": Vector3(30, 0, 0), "shin_r": Vector3(-50, 0, 0)},
			"hit_pose": {"spine": Vector3(-36, 0, 0), "chest": Vector3(-24, 0, 0), "head": Vector3(-20, 0, 0), "upper_arm_r": Vector3(40, 0, 10), "upper_arm_l": Vector3(40, 0, -10), "forearm_r": Vector3(70, 0, 0), "forearm_l": Vector3(70, 0, 0)}}),
	]


func _equip() -> void:
	var maul := Assets.model("maul")
	maul.set_meta(&"drops", true)
	animator.attach("hand_r", maul, Vector3(0.1, 0.12, -1), Vector3(1, 0, 0), Vector3(0, -0.06, 0.42))
	guard_angle = ANGLES[randi() % ANGLES.size()]
	_draw_seam()


func set_seam(angle: float) -> void:
	guard_angle = angle
	guard_line.queue_free()
	_draw_seam()


## The seam lies on the chest plate at the angle the player must cut, as seen from in front.
func _draw_seam() -> void:
	guard_line = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.50, 0.012, 0.012)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(2.6, 1.5, 0.55)
	box.material = m
	guard_line.mesh = box
	guard_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	guard_line.set_meta(&"no_slice", true)
	var a := deg_to_rad(guard_angle)
	var x := Vector3(-cos(a), sin(a), 0)
	animator.attach("chest", guard_line, Vector3(-sin(a), -cos(a), 0), x, Vector3(0, 0.12, -0.30))


func _try_hit() -> bool:
	var got := super._try_hit()
	if _attack.get("slam", false) and not _attack_shook:
		_attack_shook = true
		var at := global_position - global_basis.z * 1.7
		Slicer.burst(&"dust", at + Vector3(0, 0.1, 0), Vector3.UP)
		Sfx.play("penitent_slam", at)
		TimeFx.shake(0.035 * clampf(1.3 - to_target().length() / 9.0, 0.2, 1.0), 0.3)
	return got


var _attack_shook := false


func _enter(next: StringName) -> void:
	if next == &"windup":
		_attack_shook = false
	super._enter(next)


func _split_armour(cut: BladeCut) -> void:
	super._split_armour(cut)
	Slicer.burst(&"sparks", center() - global_basis.z * 0.4, -global_basis.z)
	Slicer.burst(&"light", center() - global_basis.z * 0.3, -global_basis.z)
	Sfx.play("chain_snap", center())
	poise = 0.0
	_knock = global_basis.z * 2.0
	_flash = 1.0
	_enter(&"broken")
