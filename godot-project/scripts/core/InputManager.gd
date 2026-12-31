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
	"indicator_left": [KEY_Q],
	"indicator_right": [KEY_E],
	"wipers": [KEY_P],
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
}

func _ready() -> void:
	for action in action_keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for keycode in action_keys[action]:
			var event := InputEventKey.new()
			event.keycode = keycode
			event.physical_keycode = keycode
			InputMap.action_add_event(action, event)
