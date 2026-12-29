## Builds the keyboard, mouse, and gamepad action map.
extends Node

func _init() -> void:
	_bind_all()


func _bind_all() -> void:
	_action(&"move_forward", 0.25)
	_key(&"move_forward", KEY_W)
	_axis(&"move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_joy(&"move_forward", JOY_BUTTON_DPAD_UP)

	_action(&"move_back", 0.25)
	_key(&"move_back", KEY_S)
	_axis(&"move_back", JOY_AXIS_LEFT_Y, 1.0)
	_joy(&"move_back", JOY_BUTTON_DPAD_DOWN)

	_action(&"move_left", 0.25)
	_key(&"move_left", KEY_A)
	_axis(&"move_left", JOY_AXIS_LEFT_X, -1.0)
	_joy(&"move_left", JOY_BUTTON_DPAD_LEFT)

	_action(&"move_right", 0.25)
	_key(&"move_right", KEY_D)
	_axis(&"move_right", JOY_AXIS_LEFT_X, 1.0)
	_joy(&"move_right", JOY_BUTTON_DPAD_RIGHT)

	_action(&"jump")
	_key(&"jump", KEY_SPACE)
	_joy(&"jump", JOY_BUTTON_A)

	_action(&"dodge")
	_key(&"dodge", KEY_SHIFT)
	_joy(&"dodge", JOY_BUTTON_B)

	_action(&"attack")
	_mouse(&"attack", MOUSE_BUTTON_LEFT)
	_joy(&"attack", JOY_BUTTON_X)

	_action(&"blade_mode", 0.3)
	_mouse(&"blade_mode", MOUSE_BUTTON_RIGHT)
	_axis(&"blade_mode", JOY_AXIS_TRIGGER_LEFT, 1.0)

	_action(&"parry")
	_key(&"parry", KEY_Q)
	_mouse(&"parry", MOUSE_BUTTON_XBUTTON1)
	_mouse(&"parry", MOUSE_BUTTON_XBUTTON2)
	_joy(&"parry", JOY_BUTTON_LEFT_SHOULDER)

	_action(&"interact")
	_key(&"interact", KEY_E)
	_joy(&"interact", JOY_BUTTON_Y)

	_action(&"map")
	_key(&"map", KEY_M)
	_joy(&"map", JOY_BUTTON_BACK)

	_action(&"flask")
	_key(&"flask", KEY_R)
	_joy(&"flask", JOY_BUTTON_RIGHT_SHOULDER)

	_action(&"weapon_next")
	_mouse(&"weapon_next", MOUSE_BUTTON_WHEEL_DOWN)
	_key(&"weapon_next", KEY_TAB)

	_action(&"weapon_prev")
	_mouse(&"weapon_prev", MOUSE_BUTTON_WHEEL_UP)

	_action(&"weapon_1")
	_key(&"weapon_1", KEY_1)
	_action(&"weapon_2")
	_key(&"weapon_2", KEY_2)
	_action(&"weapon_3")
	_key(&"weapon_3", KEY_3)

	_action(&"pause")
	_key(&"pause", KEY_ESCAPE)
	_joy(&"pause", JOY_BUTTON_START)

	_action(&"skip")
	_key(&"skip", KEY_ENTER)
	_key(&"skip", KEY_KP_ENTER)

	_action(&"look_right", 0.12)
	_axis(&"look_right", JOY_AXIS_RIGHT_X, 1.0)
	_action(&"look_left", 0.12)
	_axis(&"look_left", JOY_AXIS_RIGHT_X, -1.0)
	_action(&"look_up", 0.12)
	_axis(&"look_up", JOY_AXIS_RIGHT_Y, -1.0)
	_action(&"look_down", 0.12)
	_axis(&"look_down", JOY_AXIS_RIGHT_Y, 1.0)


func _action(action_name: StringName, deadzone: float = 0.2) -> void:
	if InputMap.has_action(action_name):
		InputMap.action_erase_events(action_name)
	else:
		InputMap.add_action(action_name, deadzone)
	InputMap.action_set_deadzone(action_name, deadzone)


func _key(action_name: StringName, key: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.physical_keycode = key
	InputMap.action_add_event(action_name, ev)


func _mouse(action_name: StringName, button: MouseButton) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action_name, ev)


func _joy(action_name: StringName, button: JoyButton) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	InputMap.action_add_event(action_name, ev)


func _axis(action_name: StringName, axis: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action_name, ev)
