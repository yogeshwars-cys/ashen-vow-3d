## The three blades. Times in seconds, reach in metres, arc in degrees.
class_name WeaponData
extends RefCounted

const ORDER: Array[StringName] = [&"longsword", &"greatsword", &"rapier"]

const TABLE := {
	&"longsword": {
		"title": "Penitent Longsword", "model": "sword_penitent", "damage": 24.0, "poise": 26.0, "reach": 2.5, "arc": 130.0,
		"startup": 0.13, "active": 0.11, "recovery": 0.25, "stamina": 13.0, "kind": &"light", "blade_damage": 60.0, "two_hands": true,
		"combo": [Vector2(-1, -0.45), Vector2(1, -0.35), Vector2(-0.15, -1)], "sound": "swing_light", "thrust": false, "length": 0.96,
	},
	&"greatsword": {
		"title": "Ossuary Greatsword", "model": "sword_ossuary", "damage": 52.0, "poise": 70.0, "reach": 3.0, "arc": 160.0,
		"startup": 0.34, "active": 0.17, "recovery": 0.46, "stamina": 26.0, "kind": &"heavy", "blade_damage": 90.0, "two_hands": true,
		"combo": [Vector2(-1, -0.2), Vector2(1, -0.7)], "sound": "swing_heavy", "thrust": false, "length": 1.35,
	},
	&"rapier": {
		"title": "Thorn Rapier", "model": "sword_thorn", "damage": 17.0, "poise": 14.0, "reach": 3.1, "arc": 60.0,
		"startup": 0.08, "active": 0.08, "recovery": 0.16, "stamina": 8.0, "kind": &"light", "blade_damage": 45.0, "two_hands": false,
		"combo": [Vector2(0.3, 1), Vector2(-0.3, 1), Vector2(-1, 0.1)], "sound": "swing_thrust", "thrust": true, "length": 1.12,
	},
}


static func of(id: StringName) -> Dictionary:
	return TABLE.get(id, TABLE[&"longsword"])
