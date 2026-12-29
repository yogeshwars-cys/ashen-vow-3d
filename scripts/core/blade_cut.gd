## A camera cut. The plane is in world space; stroke is screen-space, x right, y up.
class_name BladeCut
extends RefCounted

var plane: Plane = Plane(0.0, 1.0, 0.0, 0.0)
var origin: Vector3 = Vector3.ZERO
var forward: Vector3 = Vector3(0.0, 0.0, -1.0)
var damage: float = 0.0
var source: Node = null

var _stroke: Vector2 = Vector2.ZERO
var stroke: Vector2:
	get:
		return _stroke
	set(value):
		if value.length_squared() > 0.0000001:
			_stroke = value.normalized()
		else:
			_stroke = Vector2.ZERO
