## Hitstop, keyed slow motion, and camera shake. Engine.time_scale is the lowest live request.
extends Node

var _slows: Dictionary = {}
var _hitstop_left: float = 0.0
var _hitstop_scale: float = 1.0
var _shake_left: float = 0.0
var _shake_dur: float = 0.0
var _shake_amount: float = 0.0
var _shake_rot: Vector3 = Vector3.ZERO


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	var real := real_delta(delta)
	if _hitstop_left > 0.0:
		_hitstop_left = maxf(0.0, _hitstop_left - real)
		if _hitstop_left <= 0.0:
			_hitstop_scale = 1.0
			_apply()
	if _shake_left > 0.0:
		_shake_left = maxf(0.0, _shake_left - real)
		if _shake_left <= 0.0 or _shake_dur <= 0.0:
			_shake_rot = Vector3.ZERO
		else:
			var phase := _shake_dur - _shake_left
			var amp := _shake_amount * (_shake_left / _shake_dur)
			_shake_rot = Vector3(sin(phase * 47.0), cos(phase * 33.0), sin(phase * 21.0) * 0.35) * amp
	elif _shake_rot != Vector3.ZERO:
		_shake_rot = Vector3.ZERO


func hitstop(seconds: float, scale: float = 0.02) -> void:
	if seconds <= 0.0:
		return
	if _hitstop_left <= 0.0:
		_hitstop_left = seconds
		_hitstop_scale = scale
	else:
		_hitstop_left = maxf(_hitstop_left, seconds)
		_hitstop_scale = minf(_hitstop_scale, scale)
	_apply()


func slow(key: StringName, scale: float) -> void:
	_slows[key] = scale
	_apply()


func release(key: StringName) -> void:
	_slows.erase(key)
	_apply()


func clear() -> void:
	_slows.clear()
	_hitstop_left = 0.0
	_hitstop_scale = 1.0
	_shake_left = 0.0
	_shake_dur = 0.0
	_shake_amount = 0.0
	_shake_rot = Vector3.ZERO
	Engine.time_scale = 1.0


func shake(amount: float, seconds: float) -> void:
	_shake_amount = amount
	_shake_dur = maxf(seconds, 0.0001)
	_shake_left = seconds
	if seconds <= 0.0 or is_zero_approx(amount):
		_shake_rot = Vector3.ZERO
		_shake_left = 0.0


func shake_offset() -> Vector3:
	return _shake_rot


func real_delta(delta: float) -> float:
	var scale := Engine.time_scale
	if scale <= 0.00001:
		return delta
	return delta / scale


func _apply() -> void:
	var has := false
	var scale := 1.0
	if _hitstop_left > 0.0:
		scale = _hitstop_scale
		has = true
	for key in _slows:
		var sample := float(_slows[key])
		if not has or sample < scale:
			scale = sample
			has = true
	Engine.time_scale = maxf(scale, 0.0) if has else 1.0
