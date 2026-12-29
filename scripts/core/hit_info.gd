## One weapon or spell contact. Stroke is screen-space, x right, y up.
class_name HitInfo
extends RefCounted

var damage: float = 0.0
var poise: float = 0.0
var direction: Vector3 = Vector3.ZERO
var point: Vector3 = Vector3.ZERO
var kind: StringName = &"light"
var source: Node = null
var parryable: bool = true

var _stroke: Vector2 = Vector2.ZERO
var stroke: Vector2:
	get:
		return _stroke
	set(value):
		if value.length_squared() > 0.0000001:
			_stroke = value.normalized()
		else:
			_stroke = Vector2.ZERO
