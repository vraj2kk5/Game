class_name MainMenu
extends CanvasLayer

signal resume_requested
signal new_session_requested
signal manual_save_requested
signal vehicle_selected(identifier: StringName)
signal paint_selected(color: Color)
signal profile_selected(profile: int)
signal time_toggled
signal weather_toggled

var _backdrop: ColorRect
var _panel: PanelContainer
var _specs_label: Label
var _profile_btn: Button
var _resume_btn: Button
var _save_status_label: Label
var _definitions: Array[VehicleDefinition] = []
var _current_idx := 0
var _current_profile := 1

const PAINT_SWATCHES := [
	{"name": "Sunset Orange", "color": Color(0.88, 0.42, 0.12)},
	{"name": "Crimson Red", "color": Color(0.75, 0.12, 0.14)},
	{"name": "Midnight Blue", "color": Color(0.11, 0.24, 0.48)},
	{"name": "Pearl White", "color": Color(0.88, 0.89, 0.91)},
	{"name": "Emerald", "color": Color(0.10, 0.44, 0.28)},
	{"name": "Matte Slate", "color": Color(0.22, 0.24, 0.27)},
]

func setup(definitions: Array[VehicleDefinition], active_index: int) -> void:
	_definitions = definitions
	_current_idx = clampi(active_index, 0, maxi(0, definitions.size() - 1))
	if _panel == null:
		_build_ui()
	_refresh_specs()
	visible = false

func set_active_vehicle(active_index: int) -> void:
	_current_idx = clampi(active_index, 0, maxi(0, _definitions.size() - 1))
	_refresh_specs()

func set_profile_display(profile_idx: int) -> void:
	_current_profile = clampi(profile_idx, 0, 2)
	if _profile_btn != null:
		var names := ["ARCADE", "SIMULATION", "HARDCORE"]
		_profile_btn.text = "Driving Profile: " + names[_current_profile]

func set_save_feedback(message: String) -> void:
	if _save_status_label != null:
		_save_status_label.text = message

func toggle_menu() -> void:
	set_menu_open(not visible)

func set_menu_open(open: bool) -> void:
	visible = open
	if get_tree() != null:
		get_tree().paused = open
	if open and _resume_btn != null:
		_resume_btn.grab_focus()

func _build_ui() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.02, 0.03, 0.05, 0.72)
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(580, 490)
	_panel.position = Vector2(-290, -245)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.10, 0.95)
	style.border_color = Color(0.24, 0.74, 0.86, 0.9)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.content_margin_left = 24.0
	style.content_margin_right = 24.0
	style.content_margin_top = 20.0
	style.content_margin_bottom = 20.0
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_panel.add_child(vbox)

	var title := Label.new()
	title.text = "APEX HORIZON — SHOWROOM & MENU"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.45, 0.88, 0.95))
	vbox.add_child(title)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	vbox.add_child(top_row)

	_resume_btn = Button.new()
	_resume_btn.text = "Continue Driving (Esc)"
	_resume_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_resume_btn.pressed.connect(func() -> void:
		set_menu_open(false)
		resume_requested.emit()
	)
	top_row.add_child(_resume_btn)

	var new_btn := Button.new()
	new_btn.text = "New Free-Roam"
	new_btn.pressed.connect(func() -> void:
		set_menu_open(false)
		new_session_requested.emit()
	)
	top_row.add_child(new_btn)

	var veh_row := HBoxContainer.new()
	veh_row.add_theme_constant_override("separation", 8)
	vbox.add_child(veh_row)
	var prev_btn := Button.new()
	prev_btn.text = "< Prev Vehicle"
	prev_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prev_btn.pressed.connect(func() -> void: _cycle_vehicle(-1))
	veh_row.add_child(prev_btn)
	var next_btn := Button.new()
	next_btn.text = "Next Vehicle >"
	next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next_btn.pressed.connect(func() -> void: _cycle_vehicle(1))
	veh_row.add_child(next_btn)

	_specs_label = Label.new()
	_specs_label.add_theme_font_size_override("font_size", 14)
	_specs_label.add_theme_color_override("font_color", Color(0.84, 0.88, 0.92))
	vbox.add_child(_specs_label)

	var paint_row := HBoxContainer.new()
	paint_row.add_theme_constant_override("separation", 6)
	vbox.add_child(paint_row)
	for swatch in PAINT_SWATCHES:
		var sw_btn := Button.new()
		sw_btn.text = swatch["name"]
		var c: Color = swatch["color"]
		sw_btn.pressed.connect(func() -> void: paint_selected.emit(c))
		paint_row.add_child(sw_btn)

	_profile_btn = Button.new()
	_profile_btn.text = "Driving Profile: SIMULATION"
	_profile_btn.pressed.connect(func() -> void:
		_current_profile = (_current_profile + 1) % 3
		var names := ["ARCADE", "SIMULATION", "HARDCORE"]
		_profile_btn.text = "Driving Profile: " + names[_current_profile]
		profile_selected.emit(_current_profile)
	)
	vbox.add_child(_profile_btn)

	var env_row := HBoxContainer.new()
	env_row.add_theme_constant_override("separation", 8)
	vbox.add_child(env_row)
	var time_btn := Button.new()
	time_btn.text = "Toggle Day / Night"
	time_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	time_btn.pressed.connect(func() -> void: time_toggled.emit())
	env_row.add_child(time_btn)
	var wet_btn := Button.new()
	wet_btn.text = "Toggle Dry / Wet Road"
	wet_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wet_btn.pressed.connect(func() -> void: weather_toggled.emit())
	env_row.add_child(wet_btn)

	var save_row := HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 8)
	vbox.add_child(save_row)
	var save_btn := Button.new()
	save_btn.text = "Save Progress Now"
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.pressed.connect(func() -> void: manual_save_requested.emit())
	save_row.add_child(save_btn)

	_save_status_label = Label.new()
	_save_status_label.text = "Autosave active"
	_save_status_label.add_theme_font_size_override("font_size", 12)
	_save_status_label.add_theme_color_override("font_color", Color(0.62, 0.85, 0.72))
	vbox.add_child(_save_status_label)

	var exit_btn := Button.new()
	exit_btn.text = "Exit Game"
	exit_btn.pressed.connect(func() -> void:
		manual_save_requested.emit()
		get_tree().quit()
	)
	vbox.add_child(exit_btn)

func _cycle_vehicle(delta: int) -> void:
	if _definitions.is_empty():
		return
	_current_idx = posmod(_current_idx + delta, _definitions.size())
	_refresh_specs()
	vehicle_selected.emit(_definitions[_current_idx].identifier)

func _refresh_specs() -> void:
	if _specs_label == null or _definitions.is_empty():
		return
	var d := _definitions[_current_idx]
	_specs_label.text = "%s  |  Mass: %d kg  |  Peak Torque: %d Nm  |  Redline: %d RPM" % [
		d.display_name, int(d.mass_kg), int(d.peak_torque_nm), int(d.engine_redline_rpm)
	]
