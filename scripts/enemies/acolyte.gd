## Quick, twitchy and wrong. A hooked knife, two swipes and a long lunge.
class_name Acolyte
extends EnemyBase


func _setup() -> void:
	kind = &"acolyte"
	max_health = 48.0
	max_poise = 45.0
	height = 1.75
	width = 0.32
	walk_speed = 2.9
	keep = 3.3
	voice = "acolyte_voice"
	idle_pose = {"spine": Vector3(-8, 0, 0), "chest": Vector3(-14, 0, 5), "head": Vector3(12, 18, 12), "upper_arm_r": Vector3(16, 0, 8), "forearm_r": Vector3(36, 0, 0),
		"upper_arm_l": Vector3(10, 0, -5), "forearm_l": Vector3(24, 0, 0)}
	ready_pose = {"hips": Vector3(0, -16, 0), "spine": Vector3(-14, 0, 0), "chest": Vector3(-12, 10, 0), "head": Vector3(18, 6, 10), "upper_arm_r": Vector3(38, 0, 22), "forearm_r": Vector3(58, 0, 0),
		"upper_arm_l": Vector3(48, 0, -14), "forearm_l": Vector3(44, 0, 0), "thigh_r": Vector3(10, 0, 0), "shin_r": Vector3(-20, 0, 0), "thigh_l": Vector3(18, 0, 0), "shin_l": Vector3(-26, 0, 0)}
	attacks = [
		attack_defaults({"range": 2.1, "windup": 0.52, "damage": 11.0, "reach": 2.35, "lunge": 2.4, "recover": 0.62,
			"wind_pose": {"hips": Vector3(0, -34, 0), "spine": Vector3(-4, -26, 0), "chest": Vector3(6, -30, 0), "head": Vector3(8, 46, 0), "upper_arm_r": Vector3(24, 0, 92), "forearm_r": Vector3(38, 0, 30),
				"upper_arm_l": Vector3(64, 0, -10), "forearm_l": Vector3(30, 0, 0), "thigh_l": Vector3(26, 0, 0), "shin_l": Vector3(-34, 0, 0)},
			"hit_pose": {"hips": Vector3(0, 30, 0), "spine": Vector3(-22, 28, 0), "chest": Vector3(-16, 40, 0), "head": Vector3(14, -40, 0), "upper_arm_r": Vector3(88, 40, 20), "forearm_r": Vector3(16, 0, 0),
				"upper_arm_l": Vector3(-20, 0, -20), "thigh_r": Vector3(34, 0, 0), "shin_r": Vector3(-26, 0, 0), "thigh_l": Vector3(-16, 0, 0)}}),
		attack_defaults({"range": 2.1, "windup": 0.46, "damage": 10.0, "reach": 2.3, "lunge": 2.0, "recover": 0.5,
			"wind_pose": {"hips": Vector3(0, 26, 0), "spine": Vector3(-8, 24, 0), "chest": Vector3(-4, 36, 0), "head": Vector3(12, -44, 0), "upper_arm_r": Vector3(92, 62, 0), "forearm_r": Vector3(50, 0, 0), "upper_arm_l": Vector3(-14, 0, -26)},
			"hit_pose": {"hips": Vector3(0, -26, 0), "spine": Vector3(-16, -24, 0), "chest": Vector3(-12, -36, 0), "head": Vector3(10, 40, 0), "upper_arm_r": Vector3(74, -30, 60), "forearm_r": Vector3(6, 0, 0), "upper_arm_l": Vector3(40, 0, -20)}}),
		attack_defaults({"range": 4.6, "min_range": 2.6, "windup": 0.68, "damage": 16.0, "reach": 2.2, "lunge": 8.6, "strike": 0.36, "recover": 0.95, "weight": 0.8, "hit_at": 0.12,
			"wind_pose": {"spine": Vector3(-26, 0, 0), "chest": Vector3(-22, 0, 0), "head": Vector3(38, 0, 0), "upper_arm_r": Vector3(-52, 0, 26), "forearm_r": Vector3(64, 0, 0), "upper_arm_l": Vector3(78, 0, -8),
				"thigh_r": Vector3(46, 0, 0), "thigh_l": Vector3(20, 0, 0), "shin_r": Vector3(-74, 0, 0), "shin_l": Vector3(-58, 0, 0)},
			"hit_pose": {"spine": Vector3(-34, 0, 0), "chest": Vector3(-20, -18, 0), "head": Vector3(46, 0, 0), "upper_arm_r": Vector3(112, 0, 6), "forearm_r": Vector3(4, 0, 0), "upper_arm_l": Vector3(-46, 0, -30),
				"thigh_r": Vector3(58, 0, 0), "shin_r": Vector3(-30, 0, 0), "thigh_l": Vector3(-34, 0, 0)}}),
	]


func _equip() -> void:
	var knife := Assets.model("hook_knife")
	knife.set_meta(&"drops", true)
	animator.attach("hand_r", knife, Vector3(0, -0.15, -1), Vector3(0, 1, 0), Vector3(0.0, -0.07, 0))
