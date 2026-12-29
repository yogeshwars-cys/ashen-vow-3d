## Stand-in player. Root is the feet, forward is -Z, camera sits at eye height.
extends Node3D

const SPEED := 6.0
const EYE := 1.65

var _cam: Camera3D
var _yaw := 0.0
var _pitch := 0.0


func _ready() -> void:
	add_to_group(&"player")
	_cam = Camera3D.new()
	_cam.name = "Camera"
	_cam.position = Vector3(0.0, EYE, 0.0)
	_cam.fov = float(Game.settings.get("fov", 78.0))
	_cam.current = true
	add_child(_cam)
	if not _headless():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseMotion) or not _look_open():
		return
	var motion := event as InputEventMouseMotion
	var sens := float(Game.settings.get("sensitivity", 1.0)) * 0.0022
	var invert := -1.0 if bool(Game.settings.get("invert_y", false)) else 1.0
	_yaw -= motion.relative.x * sens
	_pitch = clampf(_pitch - motion.relative.y * sens * invert, deg_to_rad(-80.0), deg_to_rad(80.0))
	rotation.y = _yaw
	_cam.rotation.x = _pitch


func _process(delta: float) -> void:
	var real := TimeFx.real_delta(delta)
	var forward := -global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() > 0.0001:
		forward = forward.normalized()
	var right := global_transform.basis.x
	right.y = 0.0
	if right.length_squared() > 0.0001:
		right = right.normalized()
	var wish := Vector3.ZERO
	if Input.is_action_pressed(&"move_forward"):
		wish += forward
	if Input.is_action_pressed(&"move_back"):
		wish -= forward
	if Input.is_action_pressed(&"move_right"):
		wish += right
	if Input.is_action_pressed(&"move_left"):
		wish -= right
	if Input.is_action_pressed(&"jump"):
		wish.y += 1.0
	if Input.is_action_pressed(&"dodge"):
		wish.y -= 1.0
	if wish.length_squared() > 1.0:
		wish = wish.normalized()
	global_position += wish * SPEED * real


func _look_open() -> bool:
	return _headless() or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _headless() -> bool:
	return DisplayServer.get_name() == "headless" or OS.has_feature("headless")
