extends Node
## Mappa unica degli input (tastiera, gamepad, touch) e qualche aiuto di alto livello:
## "sto correndo?" dipende dal dispositivo (Shift, stick spinto a fondo, dito tenuto).

signal device_changed(device: String)

const DEADZONE := 0.25

var last_device := "keyboard"
var _touch_hold := 0.0
var _cfg: Dictionary


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cfg = Data.config("movement")
	_register_actions()


func move_axis() -> float:
	return Input.get_axis("move_left", "move_right")


func vertical_axis() -> float:
	return Input.get_axis("move_up", "move_down")


func is_running() -> bool:
	if Input.is_action_pressed("run"):
		return true
	match last_device:
		"pad":
			return absf(Input.get_joy_axis(0, JOY_AXIS_LEFT_X)) >= float(_cfg.get("stick_run_threshold", 0.85))
		"touch":
			return _touch_hold >= float(_cfg.get("touch_run_delay", 0.6))
	return false


func _process(delta: float) -> void:
	if last_device == "touch" and absf(move_axis()) > 0.1:
		_touch_hold += delta
	else:
		_touch_hold = 0.0


func _input(event: InputEvent) -> void:
	var device := last_device
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		device = "touch"
	elif event is InputEventKey or event is InputEventMouseButton:
		device = "keyboard"
	elif event is InputEventJoypadButton:
		device = "pad"
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		device = "pad"
	if device != last_device:
		last_device = device
		device_changed.emit(device)


func _register_actions() -> void:
	var map := {
		"move_left": [KEY_LEFT, KEY_A, [JOY_BUTTON_DPAD_LEFT], [JOY_AXIS_LEFT_X, -1.0]],
		"move_right": [KEY_RIGHT, KEY_D, [JOY_BUTTON_DPAD_RIGHT], [JOY_AXIS_LEFT_X, 1.0]],
		"move_up": [KEY_UP, KEY_W, [JOY_BUTTON_DPAD_UP], [JOY_AXIS_LEFT_Y, -1.0]],
		"move_down": [KEY_DOWN, KEY_S, [JOY_BUTTON_DPAD_DOWN], [JOY_AXIS_LEFT_Y, 1.0]],
		"jump": [KEY_SPACE, KEY_Z, KEY_K, [JOY_BUTTON_A]],
		"run": [KEY_SHIFT, KEY_X, KEY_J, [JOY_BUTTON_X], [JOY_BUTTON_RIGHT_SHOULDER]],
		"pause": [KEY_ESCAPE, KEY_P, [JOY_BUTTON_START]],
		"interact": [KEY_E, KEY_F, [JOY_BUTTON_Y]],
		"companion": [KEY_Q, [JOY_BUTTON_LEFT_SHOULDER]],
		"song": [KEY_R, [JOY_BUTTON_B]],
	}
	for action in map:
		if InputMap.has_action(action):
			InputMap.erase_action(action)
		InputMap.add_action(action, DEADZONE)
		for spec in map[action]:
			InputMap.action_add_event(action, _event_from(spec))


func _event_from(spec: Variant) -> InputEvent:
	if spec is int:
		var k := InputEventKey.new()
		k.physical_keycode = spec
		return k
	if spec.size() == 1:
		var b := InputEventJoypadButton.new()
		b.button_index = spec[0]
		return b
	var m := InputEventJoypadMotion.new()
	m.axis = spec[0]
	m.axis_value = spec[1]
	return m
