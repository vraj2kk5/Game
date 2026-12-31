extends Node

var action_keys := {
	"accelerate": [KEY_W, KEY_UP],
	"brake": [KEY_S, KEY_DOWN],
	"reverse": [KEY_R],
	"steer_left": [KEY_A, KEY_LEFT],
	"steer_right": [KEY_D, KEY_RIGHT],
	"handbrake": [KEY_SPACE],
	"shift_up": [KEY_N],
	"shift_down": [KEY_B],
	"clutch": [KEY_SHIFT],
	"ignition": [KEY_I],
	"horn": [KEY_G],
	"headlights": [KEY_L],
	"high_beam": [KEY_F7],
	"cabin_light": [KEY_F6],
	"indicator_left": [KEY_Q],
	"indicator_right": [KEY_E],
	"wipers": [KEY_P],
	"doors_toggle": [KEY_K],
	"camera_next": [KEY_C],
	"pause": [KEY_ESCAPE],
	"map": [KEY_M],
	"reset_vehicle": [KEY_BACKSPACE],
	"transmission_mode": [KEY_T],
	"day_night": [KEY_Y],
	"vehicle_next": [KEY_V],
	"capture_screenshot": [KEY_F12],
	"wet_road_toggle": [KEY_O],
	"toggle_performance": [KEY_F3],
	"cruise_toggle": [KEY_U],
	"speed_limiter_toggle": [KEY_Z],
	"speed_up_limit": [KEY_EQUAL],
	"speed_down_limit": [KEY_MINUS],
	"hazard_lights": [KEY_X],
	"parking_brake": [KEY_J],
	"photo_mode": [KEY_F4],
}

var joypad_buttons := {
	"handbrake": [JOY_BUTTON_A],
	"reverse": [JOY_BUTTON_X],
	"camera_next": [JOY_BUTTON_Y],
	"horn": [JOY_BUTTON_B],
	"shift_up": [JOY_BUTTON_RIGHT_SHOULDER],
	"shift_down": [JOY_BUTTON_LEFT_SHOULDER],
	"pause": [JOY_BUTTON_START],
	"headlights": [JOY_BUTTON_DPAD_UP],
	"indicator_left": [JOY_BUTTON_DPAD_LEFT],
	"indicator_right": [JOY_BUTTON_DPAD_RIGHT],
	"reset_vehicle": [JOY_BUTTON_BACK],
}

var joypad_axes := {
	"accelerate": {"axis": JOY_AXIS_TRIGGER_RIGHT, "value": 1.0, "deadzone": 0.08},
	"brake": {"axis": JOY_AXIS_TRIGGER_LEFT, "value": 1.0, "deadzone": 0.08},
	"steer_left": {"axis": JOY_AXIS_LEFT_X, "value": -1.0, "deadzone": 0.14},
	"steer_right": {"axis": JOY_AXIS_LEFT_X, "value": 1.0, "deadzone": 0.14},
}

var _default_keys := {}

func _ready() -> void:
	_default_keys = action_keys.duplicate(true)
	for action in action_keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		if InputMap.action_get_events(action).is_empty():
			for keycode in action_keys[action]:
				var event := InputEventKey.new()
				event.keycode = keycode
				event.physical_keycode = keycode
				InputMap.action_add_event(action, event)
			if joypad_buttons.has(action):
				for btn in joypad_buttons[action]:
					var jb := InputEventJoypadButton.new()
					jb.button_index = btn
					InputMap.action_add_event(action, jb)
			if joypad_axes.has(action):
				var cfg: Dictionary = joypad_axes[action]
				InputMap.action_set_deadzone(action, float(cfg["deadzone"]))
				var ja := InputEventJoypadMotion.new()
				ja.axis = int(cfg["axis"])
				ja.axis_value = float(cfg["value"])
				InputMap.action_add_event(action, ja)

func rebind_action(action_name: String, keycode: int) -> void:
	if not InputMap.has_action(action_name) or keycode <= 0:
		return
	var preserved_joypad: Array[InputEvent] = []
	for ev in InputMap.action_get_events(action_name):
		if not (ev is InputEventKey):
			preserved_joypad.append(ev)
	InputMap.action_erase_events(action_name)
	var ke := InputEventKey.new()
	ke.keycode = keycode
	ke.physical_keycode = keycode
	InputMap.action_add_event(action_name, ke)
	action_keys[action_name] = [keycode]
	for jev in preserved_joypad:
		InputMap.action_add_event(action_name, jev)

func reset_default_keybinds() -> void:
	for action in _default_keys:
		var keys: Array = _default_keys[action]
		if keys.is_empty():
			continue
		var preserved_joypad: Array[InputEvent] = []
		for ev in InputMap.action_get_events(action):
			if not (ev is InputEventKey):
				preserved_joypad.append(ev)
		InputMap.action_erase_events(action)
		action_keys[action] = keys.duplicate()
		for kc in keys:
			var ke := InputEventKey.new()
			ke.keycode = int(kc)
			ke.physical_keycode = int(kc)
			InputMap.action_add_event(action, ke)
		for jev in preserved_joypad:
			InputMap.action_add_event(action, jev)

func get_action_key_label(action_name: String) -> String:
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventKey:
			var k := ev as InputEventKey
			var code := k.keycode if k.keycode != 0 else k.physical_keycode
			return OS.get_keycode_string(code)
	return "UNBOUND"

func get_keybinds() -> Dictionary:
	var out := {}
	for action in action_keys:
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey:
				var k := ev as InputEventKey
				out[action] = int(k.keycode if k.keycode != 0 else k.physical_keycode)
				break
	return out

func set_steering_deadzone(deadzone: float) -> void:
	var dz := clampf(deadzone, 0.01, 0.35)
	for act in ["steer_left", "steer_right"]:
		if InputMap.has_action(act):
			InputMap.action_set_deadzone(act, dz)

func apply_keybinds(binds: Dictionary) -> void:
	for action in binds:
		var kc := int(binds[action])
		if kc > 0:
			rebind_action(String(action), kc)
