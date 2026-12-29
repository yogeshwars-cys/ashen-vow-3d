## Sine flicker for candles and torches. No textures.
class_name Flicker
extends Node

var amount: float = 0.18
var _base: float = 1.0
var _t: float = 0.0


func _ready() -> void:
	var light := get_parent() as Light3D
	if light != null:
		_base = light.light_energy
	_t = randf() * 17.0


func _process(delta: float) -> void:
	var light := get_parent() as Light3D
	if light == null:
		return
	var step := delta
	if (TimeFx != null):
		step = float(TimeFx.real_delta(delta))
	_t += step
	var sway := sin(_t * 13.1) * 0.52 + sin(_t * 31.7 + 1.7) * 0.33 + sin(_t * 6.2) * 0.15
	var dip := 1.0
	var w := fmod(_t + float(get_instance_id() % 5), 4.8)
	if w < 0.06:
		dip = 0.42
	elif w < 0.1:
		dip = 0.72
	light.light_energy = maxf(_base * (1.0 + amount * sway) * dip, 0.0)
