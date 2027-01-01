class_name MainMenu
extends CanvasLayer

signal resume_requested
signal new_session_requested
signal manual_save_requested
signal world_map_requested
signal vehicle_selected(identifier: StringName)
signal test_drive_requested(identifier: StringName)
signal buy_vehicle_requested(identifier: StringName, price: int)
signal sell_vehicle_requested(identifier: StringName, value: int)
signal repair_requested(cost: int)
signal refuel_requested(cost: int)
signal paint_selected(color: Color)
signal paint_finish_selected(metallic: float, roughness: float, clearcoat: float)
signal wheel_finish_selected(color: Color)
signal wheel_style_selected(style_idx: int)
signal interior_tint_selected(color: Color)
signal caliper_selected(color: Color)
signal window_tint_selected(tint_alpha: float)
signal license_plate_changed(plate: String)
signal tuning_changed(tuning: Dictionary)
signal reset_stock_requested
signal profile_selected(profile: int)
signal time_selected(tod: int)
signal weather_selected(weather: int)
signal traffic_density_selected(density: float)
signal graphics_changed(settings: Dictionary)
signal game_mode_selected(mode_name: String)
signal custom_session_started(cfg: Dictionary)
signal photo_mode_requested
signal simulation_options_changed(opts: Dictionary)
signal ownership_toggled(enabled: bool)
signal sandbox_toggled(enabled: bool)
signal keybind_changed(action_name: String, keycode: int)
signal reset_keybinds_requested
signal time_toggled
signal weather_toggled

const ShowroomStageScript = preload("res://scripts/ui/ShowroomStage.gd")

const PAINT_SWATCHES := [
	{"name": "Sunset Orange", "color": Color(0.88, 0.42, 0.12)},
	{"name": "Crimson Red", "color": Color(0.75, 0.12, 0.14)},
	{"name": "Midnight Blue", "color": Color(0.11, 0.24, 0.48)},
	{"name": "Pearl White", "color": Color(0.88, 0.89, 0.91)},
	{"name": "Emerald", "color": Color(0.10, 0.44, 0.28)},
	{"name": "Matte Slate", "color": Color(0.22, 0.24, 0.27)},
	{"name": "Racing Yellow", "color": Color(0.92, 0.74, 0.08)},
	{"name": "Obsidian Black", "color": Color(0.06, 0.07, 0.09)},
]

const WHEEL_STYLES := [
	{"name": "OEM Silver", "color": Color(0.84, 0.86, 0.88)},
	{"name": "Gunmetal", "color": Color(0.32, 0.35, 0.39)},
	{"name": "Forged Bronze", "color": Color(0.68, 0.54, 0.32)},
	{"name": "Satin Black", "color": Color(0.10, 0.11, 0.13)},
]

const CALIPER_SWATCHES := [
	{"name": "Brembo Red", "color": Color(0.85, 0.14, 0.12)},
	{"name": "Acid Lime", "color": Color(0.55, 0.92, 0.12)},
	{"name": "Racing Gold", "color": Color(0.88, 0.68, 0.14)},
	{"name": "Cobalt Blue", "color": Color(0.12, 0.46, 0.92)},
]

const INTERIOR_SWATCHES := [
	{"name": "Ivory Cream", "color": Color(0.84, 0.81, 0.74)},
	{"name": "Saddle Tan", "color": Color(0.62, 0.40, 0.24)},
	{"name": "Charcoal", "color": Color(0.18, 0.19, 0.21)},
	{"name": "Crimson Trim", "color": Color(0.46, 0.14, 0.16)},
]

const CATEGORIES := [
	"All", "Hatchback", "Sedan", "Compact SUV", "Full-Size SUV",
	"Pickup", "Luxury", "Sports", "Supercar", "Electric", "Commercial"
]

const REBINDABLE_ACTIONS := [
	["accelerate", "Accelerate"],
	["brake", "Brake"],
	["steer_left", "Steer Left"],
	["steer_right", "Steer Right"],
	["handbrake", "Handbrake"],
	["shift_up", "Shift Up"],
	["shift_down", "Shift Down"],
	["ignition", "Ignition"],
	["headlights", "Headlights"],
	["high_beam", "High Beam"],
	["cabin_light", "Cabin Light"],
	["wipers", "Wiper Mode"],
	["map", "World Map"],
]

var _panel: Control
var _showroom_stage: SubViewportContainer
var _tab_containers: Dictionary = {}
var _tab_buttons: Dictionary = {}
var _definitions: Array[VehicleDefinition] = []
var _current_idx := 0
var _showroom_preview_idx := 0
var _current_profile := 1
var _current_customization: Dictionary = {}
var _credits := 250000
var _sandbox_mode := true
var _owned_ids: Array[String] = ["sports_coupe72", "suv90", "everyday_evsedan24"]
var _input_manager: Node = null

var _credits_label: Label
var _mission_progress_label: Label
var _mission_buttons: Dictionary = {}
var _active_car_badge: Label
var _resume_btn: Button
var _save_status_label: Label

# Showroom widgets
var _search_edit: LineEdit
var _category_opt: OptionButton
var _sort_opt: OptionButton
var _showroom_list: ItemList
var _showroom_indices: Array[int] = []
var _showroom_specs_label: Label
var _showroom_compare_label: Label
var _compare_toggle: CheckButton
var _buy_btn: Button
var _drive_btn: Button

# Garage widgets
var _garage_list: ItemList
var _garage_indices: Array[int] = []
var _garage_summary_label: Label
var _health_bar: ProgressBar
var _tire_bar: ProgressBar
var _brake_bar: ProgressBar
var _fuel_bar: ProgressBar
var _repair_btn: Button
var _refuel_btn: Button
var _sell_btn: Button

# Upgrades widgets
var _upgrade_sliders: Dictionary = {}
var _ecu_opt: OptionButton
var _turbo_opt: OptionButton
var _weight_opt: OptionButton
var _tire_opt: OptionButton
var _tint_slider: HSlider
var _plate_edit: LineEdit
var _upgrades_compare_label: Label

# Settings widgets
var _profile_btn: Button
var _sandbox_cb: CheckButton
var _ownership_cb: CheckButton
var _controller_label: Label
var _keybind_buttons: Dictionary = {}
var _listening_action := ""
var _adaptive_toggle: CheckButton
var _quality_label: Label
var _fov_slider: HSlider
var _fov_label: Label
var _volume_slider: HSlider
var _volume_label: Label
var _density_label: Label
var _settings_state: Dictionary = {
	"preset": "Medium",
	"adaptive_resolution": false,
	"render_scale": 0.90,
	"msaa": 1,
	"ssao": true,
	"fov": 68.0,
	"traffic_density": 0.70,
	"volume_pct": 85.0,
}
var _sim_opts: Dictionary = {
	"units_imperial": false,
	"damage_enabled": true,
	"dynamic_time": false,
	"dynamic_weather": false,
	"input_sensitivity": 1.0,
	"steer_deadzone": 0.14,
	"mouse_steer": false,
	"abs": true,
	"tcs": true,
	"esc": true,
}

func setup(definitions: Array[VehicleDefinition], active_index: int) -> void:
	_definitions = definitions
	_current_idx = clampi(active_index, 0, maxi(0, definitions.size() - 1))
	_showroom_preview_idx = _current_idx
	if _panel == null:
		_build_ui()
	_refresh_all()
	visible = false

func set_input_manager(im: Node) -> void:
	_input_manager = im
	_refresh_keybind_labels()

func set_active_vehicle(active_index: int, customization: Dictionary = {}) -> void:
	_current_idx = clampi(active_index, 0, maxi(0, _definitions.size() - 1))
	_showroom_preview_idx = _current_idx
	_current_customization = customization.duplicate(true)
	_sync_upgrade_controls()
	_refresh_all()
	if _showroom_stage != null and not _definitions.is_empty():
		_showroom_stage.set_vehicle(_definitions[_current_idx], _current_customization)

func set_customization_preview(customization: Dictionary) -> void:
	_current_customization = customization.duplicate(true)
	_sync_upgrade_controls()
	_refresh_all()
	if _showroom_stage != null:
		_showroom_stage.apply_customization_preview(_current_customization)

func set_graphics_state(state: Dictionary) -> void:
	for key in state:
		if _settings_state.has(key):
			_settings_state[key] = state[key]
	if _ownership_cb != null and state.has("ownership"):
		_ownership_cb.set_pressed_no_signal(bool(state["ownership"]))
	if _quality_label != null:
		_quality_label.text = "Graphics Quality: %s" % String(_settings_state["preset"])
	if _adaptive_toggle != null:
		_adaptive_toggle.set_pressed_no_signal(bool(_settings_state["adaptive_resolution"]))
	if _fov_slider != null:
		_fov_slider.set_value_no_signal(float(_settings_state["fov"]))
		_fov_label.text = "Camera FOV: %d deg" % int(_settings_state["fov"])
	if _volume_slider != null:
		_volume_slider.set_value_no_signal(float(_settings_state["volume_pct"]))
		_volume_label.text = "Audio Volume: %d%%" % int(_settings_state["volume_pct"])
	if _density_label != null:
		_density_label.text = "Traffic Density: %d%%" % roundi(float(_settings_state["traffic_density"]) * 100.0)

func set_mission_records(records: Dictionary) -> void:
	var completions := 0
	for mode in _mission_buttons:
		var btn := _mission_buttons[mode] as Button
		var record: Dictionary = records.get(mode, {})
		var count := maxi(int(record.get("completed", 0)), 0)
		completions += count
		btn.tooltip_text = "Completed %d times | Last: %s" % [count, String(record.get("last_summary", ""))] if count > 0 else "Optional activity; free roam remains available"
	var custom_record: Dictionary = records.get("Custom Session", {})
	completions += maxi(int(custom_record.get("completed", 0)), 0)
	if _mission_progress_label != null:
		_mission_progress_label.text = "Missions completed: %d" % completions

func set_economy_state(credits: int, sandbox: bool, owned_ids: Array) -> void:
	_credits = credits
	_sandbox_mode = sandbox
	_owned_ids.clear()
	for idv in owned_ids:
		_owned_ids.append(String(idv))
	if _sandbox_cb != null:
		_sandbox_cb.set_pressed_no_signal(_sandbox_mode)
	_refresh_all()

func set_profile_display(profile_idx: int) -> void:
	_current_profile = clampi(profile_idx, 0, 3)
	if _profile_btn != null:
		var names := ["ARCADE", "BALANCED", "SIMULATION", "REALISTIC"]
		_profile_btn.text = "Driving Physics Profile: " + names[_current_profile]

func set_save_feedback(message: String) -> void:
	if _save_status_label != null:
		_save_status_label.text = message

func toggle_menu() -> void:
	set_menu_open(not visible)

func set_menu_open(open: bool, default_tab: String = "home") -> void:
	visible = open
	if get_tree() != null:
		get_tree().paused = open
	if open:
		_listening_action = ""
		_showroom_preview_idx = _current_idx
		_switch_tab(default_tab)
		_refresh_all()
		_refresh_controller_status()
		if _showroom_stage != null and not _definitions.is_empty():
			_showroom_stage.set_vehicle(_definitions[_current_idx], _current_customization)
		if _resume_btn != null and default_tab == "home":
			_resume_btn.grab_focus()

func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or _listening_action.is_empty():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		var code := ke.keycode if ke.keycode != 0 else ke.physical_keycode
		if code != KEY_ESCAPE and code > 0:
			keybind_changed.emit(_listening_action, code)
		_listening_action = ""
		_refresh_keybind_labels()
		get_viewport().set_input_as_handled()

func _build_ui() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = Control.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_panel)

	# Full-screen 3D Studio Showroom Layer behind glassmorphic game overlay
	_showroom_stage = ShowroomStageScript.new()
	_showroom_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(_showroom_stage)

	# Subtle left vignette gradient scrim for crisp legibility over 3D car
	var scrim := ColorRect.new()
	scrim.color = Color(0.02, 0.035, 0.055, 0.62)
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(scrim)

	var main_vbox := VBoxContainer.new()
	main_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	main_vbox.add_theme_constant_override("separation", 0)
	main_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(main_vbox)

	# Top Full-Width Header Bar
	var top_bar := PanelContainer.new()
	var top_style := StyleBoxFlat.new()
	top_style.bg_color = Color(0.025, 0.04, 0.065, 0.90)
	top_style.border_color = Color(0.18, 0.72, 0.88, 0.65)
	top_style.border_width_bottom = 2
	top_style.content_margin_left = 24.0
	top_style.content_margin_right = 24.0
	top_style.content_margin_top = 10.0
	top_style.content_margin_bottom = 10.0
	top_bar.add_theme_stylebox_override("panel", top_style)
	main_vbox.add_child(top_bar)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	top_bar.add_child(header)

	var brand_col := VBoxContainer.new()
	brand_col.add_theme_constant_override("separation", 0)
	header.add_child(brand_col)
	var title := Label.new()
	title.text = "APEX HORIZON"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.42, 0.90, 0.98))
	brand_col.add_child(title)
	var sub := Label.new()
	sub.text = "INDIAN OPEN-WORLD DRIVING SIMULATOR"
	sub.add_theme_font_size_override("font_size", 10)
	sub.add_theme_color_override("font_color", Color(0.62, 0.74, 0.82))
	brand_col.add_child(sub)

	var spacer_l := Control.new()
	spacer_l.custom_minimum_size = Vector2(20, 0)
	header.add_child(spacer_l)

	for tab_cfg in [
		["home", "Main Menu"],
		["showroom", "Showroom"],
		["garage", "My Garage"],
		["upgrades", "Upgrades"],
		["settings", "Settings"],
	]:
		var tbtn := Button.new()
		tbtn.text = tab_cfg[1]
		tbtn.custom_minimum_size = Vector2(108, 36)
		var tname: String = tab_cfg[0]
		tbtn.pressed.connect(func() -> void: _switch_tab(tname))
		header.add_child(tbtn)
		_tab_buttons[tname] = tbtn

	var map_btn := Button.new()
	map_btn.text = "World Map (M)"
	map_btn.custom_minimum_size = Vector2(124, 36)
	map_btn.pressed.connect(func() -> void:
		set_menu_open(false)
		world_map_requested.emit()
	)
	header.add_child(map_btn)

	var spacer_r := Control.new()
	spacer_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer_r)

	var econ_col := VBoxContainer.new()
	econ_col.alignment = BoxContainer.ALIGNMENT_END
	header.add_child(econ_col)
	_credits_label = Label.new()
	_credits_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_credits_label.add_theme_font_size_override("font_size", 14)
	_credits_label.add_theme_color_override("font_color", Color(0.55, 0.96, 0.68))
	econ_col.add_child(_credits_label)
	_active_car_badge = Label.new()
	_active_car_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_active_car_badge.add_theme_font_size_override("font_size", 11)
	_active_car_badge.add_theme_color_override("font_color", Color(0.82, 0.88, 0.94))
	econ_col.add_child(_active_car_badge)

	var save_hdr_btn := Button.new()
	save_hdr_btn.text = "Save"
	save_hdr_btn.custom_minimum_size = Vector2(70, 36)
	save_hdr_btn.pressed.connect(func() -> void: manual_save_requested.emit())
	header.add_child(save_hdr_btn)

	# Middle Row: Left Translucent Command Dock + Right Open 3D Stage Controls
	var body_hbox := HBoxContainer.new()
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body_hbox.add_theme_constant_override("separation", 0)
	main_vbox.add_child(body_hbox)

	var dock_panel := PanelContainer.new()
	dock_panel.custom_minimum_size = Vector2(490, 0)
	dock_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var dock_style := StyleBoxFlat.new()
	dock_style.bg_color = Color(0.03, 0.048, 0.075, 0.86)
	dock_style.border_color = Color(0.20, 0.70, 0.86, 0.45)
	dock_style.border_width_right = 1
	dock_style.content_margin_left = 18.0
	dock_style.content_margin_right = 14.0
	dock_style.content_margin_top = 14.0
	dock_style.content_margin_bottom = 14.0
	dock_panel.add_theme_stylebox_override("panel", dock_style)
	body_hbox.add_child(dock_panel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dock_panel.add_child(scroll)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 8)
	scroll.add_child(left_col)

	_build_home_tab(left_col)
	_build_showroom_tab(left_col)
	_build_garage_tab(left_col)
	_build_upgrades_tab(left_col)
	_build_settings_tab(left_col)

	# Right Side Open Viewport Overlay (Drag turntable + Camera Angles + Engine Rev)
	var right_overlay := VBoxContainer.new()
	right_overlay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_overlay.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body_hbox.add_child(right_overlay)

	var drag_spacer := Control.new()
	drag_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	drag_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_overlay.add_child(drag_spacer)

	var stage_bar := PanelContainer.new()
	var sb_style := StyleBoxFlat.new()
	sb_style.bg_color = Color(0.025, 0.04, 0.065, 0.78)
	sb_style.border_color = Color(0.22, 0.72, 0.86, 0.45)
	sb_style.border_width_top = 1
	sb_style.content_margin_left = 14.0
	sb_style.content_margin_right = 14.0
	sb_style.content_margin_top = 8.0
	sb_style.content_margin_bottom = 8.0
	stage_bar.add_theme_stylebox_override("panel", sb_style)
	right_overlay.add_child(stage_bar)

	var cam_row := HBoxContainer.new()
	cam_row.add_theme_constant_override("separation", 6)
	stage_bar.add_child(cam_row)
	for preset_cfg in [["studio", "3/4 Turntable"], ["front", "Front"], ["rear", "Rear"], ["side", "Profile"], ["cockpit", "Cockpit"]]:
		var pbtn := Button.new()
		pbtn.text = preset_cfg[1]
		pbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pkey: String = preset_cfg[0]
		pbtn.pressed.connect(func() -> void: _showroom_stage.set_preset(pkey))
		cam_row.add_child(pbtn)
	var doors_btn := Button.new()
	doors_btn.text = "Doors/Hood"
	doors_btn.toggle_mode = true
	doors_btn.toggled.connect(func(on: bool) -> void: _showroom_stage.set_doors_open(on))
	cam_row.add_child(doors_btn)
	var rev_btn := Button.new()
	rev_btn.text = "Rev Engine"
	rev_btn.pressed.connect(func() -> void: _showroom_stage.play_sound_preview())
	cam_row.add_child(rev_btn)

	# Bottom Status Bar
	var footer := PanelContainer.new()
	var ft_style := StyleBoxFlat.new()
	ft_style.bg_color = Color(0.02, 0.032, 0.05, 0.90)
	ft_style.content_margin_left = 24.0
	ft_style.content_margin_right = 24.0
	ft_style.content_margin_top = 6.0
	ft_style.content_margin_bottom = 6.0
	footer.add_theme_stylebox_override("panel", ft_style)
	main_vbox.add_child(footer)
	_save_status_label = Label.new()
	_save_status_label.text = "Drag 3D studio stage to orbit • Scroll to zoom • Press Esc to resume"
	_save_status_label.add_theme_font_size_override("font_size", 12)
	_save_status_label.add_theme_color_override("font_color", Color(0.68, 0.86, 0.78))
	footer.add_child(_save_status_label)

	_switch_tab("home")

func _build_home_tab(parent: Control) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	parent.add_child(box)
	_tab_containers["home"] = box

	_resume_btn = Button.new()
	_resume_btn.text = "Continue Driving"
	_resume_btn.custom_minimum_size = Vector2(0, 44)
	_resume_btn.pressed.connect(func() -> void:
		set_menu_open(false)
		resume_requested.emit()
	)
	box.add_child(_resume_btn)

	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 8)
	box.add_child(r1)
	var new_btn := Button.new()
	new_btn.text = "New Game"
	new_btn.custom_minimum_size = Vector2(0, 38)
	new_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	new_btn.pressed.connect(func() -> void:
		set_menu_open(false)
		game_mode_selected.emit("Free Roam")
		new_session_requested.emit()
	)
	r1.add_child(new_btn)

	var fr_btn := Button.new()
	fr_btn.text = "Free Roam"
	fr_btn.custom_minimum_size = Vector2(0, 38)
	fr_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fr_btn.pressed.connect(func() -> void:
		set_menu_open(false)
		game_mode_selected.emit("Free Roam")
		resume_requested.emit()
	)
	r1.add_child(fr_btn)

	for nav_cfg in [
		["Vehicle Showroom (33 Cars)", "showroom"],
		["My Garage & Condition", "garage"],
		["Performance Upgrades & Paint", "upgrades"],
		["Settings & Controls", "settings"],
	]:
		var btn := Button.new()
		btn.text = nav_cfg[0]
		btn.custom_minimum_size = Vector2(0, 38)
		var target_tab: String = nav_cfg[1]
		btn.pressed.connect(func() -> void: _switch_tab(target_tab))
		box.add_child(btn)

	var map_nav := Button.new()
	map_nav.text = "World Map & GPS Navigation"
	map_nav.custom_minimum_size = Vector2(0, 38)
	map_nav.pressed.connect(func() -> void:
		set_menu_open(false)
		world_map_requested.emit()
	)
	box.add_child(map_nav)

	var gm_lbl := Label.new()
	gm_lbl.text = "Game Modes & Missions (Unlimited Free Roam Always Open):"
	gm_lbl.add_theme_font_size_override("font_size", 12)
	box.add_child(gm_lbl)
	_mission_progress_label = Label.new()
	_mission_progress_label.text = "Missions completed: 0"
	_mission_progress_label.add_theme_font_size_override("font_size", 12)
	box.add_child(_mission_progress_label)
	var gm_grid := GridContainer.new()
	gm_grid.columns = 2
	gm_grid.add_theme_constant_override("h_separation", 6)
	gm_grid.add_theme_constant_override("v_separation", 5)
	box.add_child(gm_grid)
	for gm in [
		"Unlimited Free Roam", "Highway Driving",
		"City Driving", "Time Trial",
		"Parking Challenge", "Precision Driving",
		"Fuel Economy Challenge", "Delivery Mission",
		"Taxi Mission", "Long-Distance Road Trip",
	]:
		var gb := Button.new()
		gb.text = gm
		gb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var mode_val: String = gm
		gb.pressed.connect(func() -> void:
			set_menu_open(false)
			game_mode_selected.emit(mode_val)
		)
		gm_grid.add_child(gb)
		_mission_buttons[gm] = gb

	var cust_row := HBoxContainer.new()
	cust_row.add_theme_constant_override("separation", 6)
	box.add_child(cust_row)
	var dist_opt := OptionButton.new()
	for dname in ["Highway", "City", "Village", "Countryside"]:
		dist_opt.add_item(dname)
	dist_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cust_row.add_child(dist_opt)
	var km_spin := SpinBox.new()
	km_spin.min_value = 0.0
	km_spin.max_value = 15.0
	km_spin.step = 0.5
	km_spin.value = 2.5
	km_spin.suffix = " km"
	cust_row.add_child(km_spin)
	var cust_btn := Button.new()
	cust_btn.text = "Custom Session"
	cust_btn.pressed.connect(func() -> void:
		var district_lbl := dist_opt.get_item_text(maxi(dist_opt.selected, 0))
		set_menu_open(false)
		custom_session_started.emit({
			"district": district_lbl,
			"target_km": km_spin.value,
			"damage_enabled": bool(_sim_opts["damage_enabled"]),
		})
	)
	cust_row.add_child(cust_btn)

	var util_row := HBoxContainer.new()
	util_row.add_theme_constant_override("separation", 6)
	box.add_child(util_row)
	var photo_btn := Button.new()
	photo_btn.text = "Photo Mode (F4)"
	photo_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	photo_btn.pressed.connect(func() -> void:
		set_menu_open(false)
		photo_mode_requested.emit()
	)
	util_row.add_child(photo_btn)
	var tod_btn := Button.new()
	tod_btn.text = "Day / Night"
	tod_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tod_btn.pressed.connect(func() -> void: time_toggled.emit())
	util_row.add_child(tod_btn)
	var w_btn := Button.new()
	w_btn.text = "Dry / Rain"
	w_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w_btn.pressed.connect(func() -> void: weather_toggled.emit())
	util_row.add_child(w_btn)

	var exit_btn := Button.new()
	exit_btn.text = "Exit Game"
	exit_btn.custom_minimum_size = Vector2(0, 38)
	exit_btn.modulate = Color(1.0, 0.72, 0.72)
	exit_btn.pressed.connect(func() -> void:
		manual_save_requested.emit()
		if get_tree() != null:
			get_tree().quit()
	)
	box.add_child(exit_btn)

func _build_showroom_tab(parent: Control) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	parent.add_child(box)
	_tab_containers["showroom"] = box

	var search_row := HBoxContainer.new()
	search_row.add_theme_constant_override("separation", 6)
	box.add_child(search_row)
	_search_edit = LineEdit.new()
	_search_edit.placeholder_text = "Search model (e.g. Thar, Stratos, EV)..."
	_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_edit.text_changed.connect(func(_t: String) -> void: _populate_showroom_list())
	search_row.add_child(_search_edit)

	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 6)
	box.add_child(filter_row)
	_category_opt = OptionButton.new()
	_category_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for cat in CATEGORIES:
		_category_opt.add_item(cat)
	_category_opt.item_selected.connect(func(_idx: int) -> void: _populate_showroom_list())
	filter_row.add_child(_category_opt)

	_sort_opt = OptionButton.new()
	_sort_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for s_name in ["Sort: Catalog", "Sort: Top Speed", "Sort: Power (HP)", "Sort: Torque (Nm)", "Sort: Weight", "Sort: Price"]:
		_sort_opt.add_item(s_name)
	_sort_opt.item_selected.connect(func(_idx: int) -> void: _populate_showroom_list())
	filter_row.add_child(_sort_opt)

	_showroom_list = ItemList.new()
	_showroom_list.custom_minimum_size = Vector2(0, 148)
	_showroom_list.item_selected.connect(func(list_idx: int) -> void:
		if list_idx >= 0 and list_idx < _showroom_indices.size():
			_showroom_preview_idx = _showroom_indices[list_idx]
			_preview_showroom_vehicle(_showroom_preview_idx)
	)
	box.add_child(_showroom_list)

	_showroom_specs_label = Label.new()
	_showroom_specs_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_showroom_specs_label.add_theme_font_size_override("font_size", 12)
	box.add_child(_showroom_specs_label)

	var paint_lbl := Label.new()
	paint_lbl.text = "Factory Paint Preview:"
	paint_lbl.add_theme_font_size_override("font_size", 12)
	box.add_child(paint_lbl)
	var sw_grid := GridContainer.new()
	sw_grid.columns = 4
	sw_grid.add_theme_constant_override("h_separation", 4)
	sw_grid.add_theme_constant_override("v_separation", 4)
	box.add_child(sw_grid)
	for sw in PAINT_SWATCHES:
		var sb := _make_swatch_button(sw["name"].split(" ")[0], sw["color"] as Color)
		var col: Color = sw["color"]
		sb.pressed.connect(func() -> void:
			if _showroom_preview_idx == _current_idx:
				paint_selected.emit(col)
			elif _showroom_stage != null:
				_showroom_stage.apply_customization_preview({"paint_custom": true, "paint_r": col.r, "paint_g": col.g, "paint_b": col.b})
		)
		sw_grid.add_child(sb)

	_compare_toggle = CheckButton.new()
	_compare_toggle.text = "Compare vs. Currently Active Vehicle"
	_compare_toggle.toggled.connect(func(_on: bool) -> void: _refresh_showroom_specs())
	box.add_child(_compare_toggle)

	_showroom_compare_label = Label.new()
	_showroom_compare_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_showroom_compare_label.add_theme_font_size_override("font_size", 11)
	_showroom_compare_label.add_theme_color_override("font_color", Color(0.55, 0.90, 0.96))
	box.add_child(_showroom_compare_label)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 6)
	box.add_child(act_row)
	var sound_btn := Button.new()
	sound_btn.text = "Engine Sound"
	sound_btn.pressed.connect(func() -> void: _showroom_stage.play_sound_preview())
	act_row.add_child(sound_btn)

	_buy_btn = Button.new()
	_buy_btn.text = "Buy Vehicle"
	_buy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_buy_btn.pressed.connect(func() -> void:
		if _definitions.is_empty():
			return
		var d := _definitions[_showroom_preview_idx]
		var price: int = int(_classify_vehicle(d)["price_cr"])
		buy_vehicle_requested.emit(d.identifier, price)
	)
	act_row.add_child(_buy_btn)

	_drive_btn = Button.new()
	_drive_btn.text = "Test Drive / Select"
	_drive_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drive_btn.pressed.connect(func() -> void:
		if _definitions.is_empty():
			return
		var d := _definitions[_showroom_preview_idx]
		_current_idx = _showroom_preview_idx
		vehicle_selected.emit(d.identifier)
		test_drive_requested.emit(d.identifier)
		set_menu_open(false)
	)
	act_row.add_child(_drive_btn)

func _build_garage_tab(parent: Control) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	parent.add_child(box)
	_tab_containers["garage"] = box

	var g_hdr := Label.new()
	g_hdr.text = "My Owned Fleet (Select to Drive or Service)"
	g_hdr.add_theme_font_size_override("font_size", 13)
	box.add_child(g_hdr)

	_garage_list = ItemList.new()
	_garage_list.custom_minimum_size = Vector2(0, 140)
	_garage_list.item_selected.connect(func(list_idx: int) -> void:
		if list_idx >= 0 and list_idx < _garage_indices.size():
			_current_idx = _garage_indices[list_idx]
			vehicle_selected.emit(_definitions[_current_idx].identifier)
	)
	box.add_child(_garage_list)

	_garage_summary_label = Label.new()
	_garage_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_garage_summary_label.add_theme_font_size_override("font_size", 12)
	box.add_child(_garage_summary_label)

	for bar_cfg in [
		["_health_bar", "Chassis & Mechanical Health"],
		["_tire_bar", "Tire Tread Remaining"],
		["_brake_bar", "Brake Pad Life"],
		["_fuel_bar", "Fuel / Battery Reserve"],
	]:
		var lbl := Label.new()
		lbl.text = bar_cfg[1]
		lbl.add_theme_font_size_override("font_size", 11)
		box.add_child(lbl)
		var pb := ProgressBar.new()
		pb.min_value = 0.0
		pb.max_value = 100.0
		pb.value = 100.0
		pb.custom_minimum_size = Vector2(0, 18)
		box.add_child(pb)
		set(bar_cfg[0], pb)

	var srv_row := HBoxContainer.new()
	srv_row.add_theme_constant_override("separation", 6)
	box.add_child(srv_row)
	_repair_btn = Button.new()
	_repair_btn.text = "Repair & Service"
	_repair_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_repair_btn.pressed.connect(func() -> void: repair_requested.emit(1200))
	srv_row.add_child(_repair_btn)

	_refuel_btn = Button.new()
	_refuel_btn.text = "Refuel / Recharge"
	_refuel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_refuel_btn.pressed.connect(func() -> void: refuel_requested.emit(350))
	srv_row.add_child(_refuel_btn)

	var g_act_row := HBoxContainer.new()
	g_act_row.add_theme_constant_override("separation", 6)
	box.add_child(g_act_row)
	var go_upg := Button.new()
	go_upg.text = "Customize & Upgrade"
	go_upg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go_upg.pressed.connect(func() -> void: _switch_tab("upgrades"))
	g_act_row.add_child(go_upg)

	_sell_btn = Button.new()
	_sell_btn.text = "Sell Vehicle"
	_sell_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sell_btn.pressed.connect(func() -> void:
		if _definitions.is_empty():
			return
		var d := _definitions[_current_idx]
		var resale := int(_classify_vehicle(d)["price_cr"] * 0.65)
		sell_vehicle_requested.emit(d.identifier, resale)
	)
	g_act_row.add_child(_sell_btn)

func _build_upgrades_tab(parent: Control) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	parent.add_child(box)
	_tab_containers["upgrades"] = box

	var plbl := Label.new()
	plbl.text = "Paint Finish & Exterior:"
	plbl.add_theme_font_size_override("font_size", 12)
	box.add_child(plbl)

	var p_grid := GridContainer.new()
	p_grid.columns = 4
	p_grid.add_theme_constant_override("h_separation", 4)
	p_grid.add_theme_constant_override("v_separation", 4)
	box.add_child(p_grid)
	for sw in PAINT_SWATCHES:
		var pb := _make_swatch_button(sw["name"].split(" ")[0], sw["color"] as Color)
		var col: Color = sw["color"]
		pb.pressed.connect(func() -> void: paint_selected.emit(col))
		p_grid.add_child(pb)

	var fin_row := HBoxContainer.new()
	fin_row.add_theme_constant_override("separation", 4)
	box.add_child(fin_row)
	for fcfg in [["Gloss Clearcoat", 0.15, 0.14, 0.92], ["Metallic", 0.68, 0.18, 0.90], ["Matte Satin", 0.12, 0.64, 0.05]]:
		var fb := Button.new()
		fb.text = fcfg[0]
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var m_v: float = fcfg[1]
		var r_v: float = fcfg[2]
		var cc_v: float = fcfg[3]
		fb.pressed.connect(func() -> void: paint_finish_selected.emit(m_v, r_v, cc_v))
		fin_row.add_child(fb)

	var wlbl := Label.new()
	wlbl.text = "Wheel Style & Brake Calipers:"
	wlbl.add_theme_font_size_override("font_size", 12)
	box.add_child(wlbl)
	var w_row := HBoxContainer.new()
	w_row.add_theme_constant_override("separation", 4)
	box.add_child(w_row)
	for wi in range(WHEEL_STYLES.size()):
		var wb := Button.new()
		wb.text = WHEEL_STYLES[wi]["name"].split(" ")[0]
		wb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var style_idx := wi
		var wcol: Color = WHEEL_STYLES[wi]["color"]
		wb.pressed.connect(func() -> void:
			wheel_finish_selected.emit(wcol)
			wheel_style_selected.emit(style_idx)
		)
		w_row.add_child(wb)

	var cal_row := HBoxContainer.new()
	cal_row.add_theme_constant_override("separation", 4)
	box.add_child(cal_row)
	for cs in CALIPER_SWATCHES:
		var cb := _make_swatch_button(cs["name"].split(" ")[0], cs["color"] as Color)
		var ccol: Color = cs["color"]
		cb.pressed.connect(func() -> void: caliper_selected.emit(ccol))
		cal_row.add_child(cb)

	var int_row := HBoxContainer.new()
	int_row.add_theme_constant_override("separation", 4)
	box.add_child(int_row)
	for ins in INTERIOR_SWATCHES:
		var ib := Button.new()
		ib.text = "Trim:" + ins["name"].split(" ")[0]
		ib.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var icol: Color = ins["color"]
		ib.pressed.connect(func() -> void: interior_tint_selected.emit(icol))
		int_row.add_child(ib)

	var tint_row := HBoxContainer.new()
	box.add_child(tint_row)
	var tint_lbl := Label.new()
	tint_lbl.text = "Window Tint"
	tint_lbl.custom_minimum_size = Vector2(110, 0)
	tint_row.add_child(tint_lbl)
	_tint_slider = HSlider.new()
	_tint_slider.min_value = 0.16
	_tint_slider.max_value = 0.78
	_tint_slider.step = 0.04
	_tint_slider.value = 0.22
	_tint_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tint_slider.value_changed.connect(func(v: float) -> void: window_tint_selected.emit(v))
	tint_row.add_child(_tint_slider)

	var plate_row := HBoxContainer.new()
	box.add_child(plate_row)
	_plate_edit = LineEdit.new()
	_plate_edit.placeholder_text = "License Plate (MH 12 AX 2026)"
	_plate_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plate_row.add_child(_plate_edit)
	var plate_btn := Button.new()
	plate_btn.text = "Set Plate"
	plate_btn.pressed.connect(func() -> void: license_plate_changed.emit(_plate_edit.text))
	plate_row.add_child(plate_btn)

	# Stage & Component Packages (real physics multipliers)
	var stage_grid := GridContainer.new()
	stage_grid.columns = 2
	stage_grid.add_theme_constant_override("h_separation", 6)
	stage_grid.add_theme_constant_override("v_separation", 4)
	box.add_child(stage_grid)

	_ecu_opt = OptionButton.new()
	for e_lbl in ["ECU: Stock (1.00x)", "ECU: Stage 1 (+10%)", "ECU: Stage 2 (+20%)", "ECU: Race Map (+30%)"]:
		_ecu_opt.add_item(e_lbl)
	_ecu_opt.item_selected.connect(func(_i: int) -> void: _emit_tuning())
	stage_grid.add_child(_ecu_opt)

	_turbo_opt = OptionButton.new()
	for t_lbl in ["Turbo: Stock (1.00x)", "Turbo: Sport (+15%)", "Turbo: Twin-Scroll (+30%)"]:
		_turbo_opt.add_item(t_lbl)
	_turbo_opt.item_selected.connect(func(_i: int) -> void: _emit_tuning())
	stage_grid.add_child(_turbo_opt)

	_weight_opt = OptionButton.new()
	for w_lbl in ["Weight: Stock (100%)", "Weight: Stage 1 (-8%)", "Weight: Carbon (-15%)"]:
		_weight_opt.add_item(w_lbl)
	_weight_opt.item_selected.connect(func(_i: int) -> void: _emit_tuning())
	stage_grid.add_child(_weight_opt)

	_tire_opt = OptionButton.new()
	for tr_lbl in ["Tires: Street Touring", "Tires: Semi-Slick Track", "Tires: All-Terrain Mud"]:
		_tire_opt.add_item(tr_lbl)
	_tire_opt.item_selected.connect(func(_i: int) -> void: _emit_tuning())
	stage_grid.add_child(_tire_opt)

	for s_cfg in [
		["power_mult", "Engine Tuning", 0.90, 1.40, 0.05, 1.0],
		["brake_mult", "Brake Caliper Force", 0.90, 1.45, 0.05, 1.0],
		["grip_mult", "Tire Compound Grip", 0.90, 1.35, 0.05, 1.0],
		["susp_stiff_mult", "Suspension Stiffness", 0.75, 1.40, 0.05, 1.0],
		["ride_height_offset", "Ride Height (m)", -0.04, 0.05, 0.01, 0.0],
		["final_drive_mult", "Final Drive Ratio", 0.85, 1.25, 0.05, 1.0],
		["steer_sens_mult", "Steering Response", 0.75, 1.35, 0.05, 1.0],
		["exhaust_mult", "Sport Exhaust Flow", 1.00, 1.15, 0.03, 1.0],
	]:
		var sl_lbl := Label.new()
		sl_lbl.text = "%s: %.2f" % [s_cfg[1], s_cfg[5]]
		sl_lbl.add_theme_font_size_override("font_size", 11)
		box.add_child(sl_lbl)
		var sl := HSlider.new()
		sl.min_value = s_cfg[2]
		sl.max_value = s_cfg[3]
		sl.step = s_cfg[4]
		sl.value = s_cfg[5]
		var key: String = s_cfg[0]
		var title_txt: String = s_cfg[1]
		sl.value_changed.connect(func(v: float) -> void:
			sl_lbl.text = "%s: %.2f" % [title_txt, v]
			_emit_tuning()
		)
		box.add_child(sl)
		_upgrade_sliders[key] = {"slider": sl, "label": sl_lbl, "title": title_txt, "default": s_cfg[5]}

	_upgrades_compare_label = Label.new()
	_upgrades_compare_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_upgrades_compare_label.add_theme_font_size_override("font_size", 12)
	_upgrades_compare_label.add_theme_color_override("font_color", Color(0.54, 0.94, 0.74))
	box.add_child(_upgrades_compare_label)

	var rst_row := HBoxContainer.new()
	rst_row.add_theme_constant_override("separation", 8)
	box.add_child(rst_row)
	var rst_btn := Button.new()
	rst_btn.text = "Reset Stock Spec"
	rst_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rst_btn.pressed.connect(func() -> void: reset_stock_requested.emit())
	rst_row.add_child(rst_btn)
	var sv_btn := Button.new()
	sv_btn.text = "Save Vehicle Config"
	sv_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv_btn.pressed.connect(func() -> void: manual_save_requested.emit())
	rst_row.add_child(sv_btn)

func _build_settings_tab(parent: Control) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	parent.add_child(box)
	_tab_containers["settings"] = box

	_sandbox_cb = CheckButton.new()
	_sandbox_cb.text = "Sandbox Mode (All 33 Cars & Upgrades Free)"
	_sandbox_cb.button_pressed = _sandbox_mode
	_sandbox_cb.toggled.connect(func(on: bool) -> void: sandbox_toggled.emit(on))
	box.add_child(_sandbox_cb)

	_ownership_cb = CheckButton.new()
	_ownership_cb.text = "Realistic Fuel, Wear & Maintenance"
	_ownership_cb.button_pressed = true
	_ownership_cb.toggled.connect(func(on: bool) -> void: ownership_toggled.emit(on))
	box.add_child(_ownership_cb)

	var dmg_cb := CheckButton.new()
	dmg_cb.text = "Mechanical Collision Damage"
	dmg_cb.button_pressed = true
	dmg_cb.toggled.connect(func(on: bool) -> void:
		_sim_opts["damage_enabled"] = on
		simulation_options_changed.emit(_sim_opts.duplicate())
	)
	box.add_child(dmg_cb)

	var dyn_t_cb := CheckButton.new()
	dyn_t_cb.text = "Continuous 24h Day/Night Cycle"
	dyn_t_cb.button_pressed = false
	dyn_t_cb.toggled.connect(func(on: bool) -> void:
		_sim_opts["dynamic_time"] = on
		simulation_options_changed.emit(_sim_opts.duplicate())
	)
	box.add_child(dyn_t_cb)

	var dyn_w_cb := CheckButton.new()
	dyn_w_cb.text = "Dynamic Weather Transitions"
	dyn_w_cb.button_pressed = false
	dyn_w_cb.toggled.connect(func(on: bool) -> void:
		_sim_opts["dynamic_weather"] = on
		simulation_options_changed.emit(_sim_opts.duplicate())
	)
	box.add_child(dyn_w_cb)

	var unit_btn := Button.new()
	unit_btn.text = "Units: Metric (km/h, km)"
	unit_btn.pressed.connect(func() -> void:
		_sim_opts["units_imperial"] = not bool(_sim_opts["units_imperial"])
		unit_btn.text = "Units: Imperial (mph, mi)" if bool(_sim_opts["units_imperial"]) else "Units: Metric (km/h, km)"
		simulation_options_changed.emit(_sim_opts.duplicate())
	)
	box.add_child(unit_btn)

	var sens_lbl := Label.new()
	sens_lbl.text = "Input / Steering Sensitivity: 1.00x"
	box.add_child(sens_lbl)
	var sens_s := HSlider.new()
	sens_s.min_value = 0.50
	sens_s.max_value = 1.80
	sens_s.step = 0.05
	sens_s.value = 1.0
	sens_s.value_changed.connect(func(v: float) -> void:
		sens_lbl.text = "Input / Steering Sensitivity: %.2fx" % v
		_sim_opts["input_sensitivity"] = v
		simulation_options_changed.emit(_sim_opts.duplicate())
	)
	box.add_child(sens_s)

	var msteer_cb := CheckButton.new()
	msteer_cb.text = "Mouse Analog Steering"
	msteer_cb.button_pressed = false
	msteer_cb.toggled.connect(func(on: bool) -> void:
		_sim_opts["mouse_steer"] = on
		simulation_options_changed.emit(_sim_opts.duplicate())
	)
	box.add_child(msteer_cb)

	var assist_row := HBoxContainer.new()
	assist_row.add_theme_constant_override("separation", 4)
	box.add_child(assist_row)
	for ak in [["abs", "ABS"], ["tcs", "TCS"], ["esc", "ESC"]]:
		var ab := CheckButton.new()
		ab.text = ak[1]
		ab.button_pressed = true
		ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var key_a: String = ak[0]
		ab.toggled.connect(func(on: bool) -> void:
			_sim_opts[key_a] = on
			simulation_options_changed.emit(_sim_opts.duplicate())
		)
		assist_row.add_child(ab)

	_profile_btn = Button.new()
	_profile_btn.text = "Driving Physics Profile: BALANCED"
	_profile_btn.pressed.connect(func() -> void:
		set_profile_display((_current_profile + 1) % 4)
		profile_selected.emit(_current_profile)
	)
	box.add_child(_profile_btn)

	var gfx_lbl := Label.new()
	gfx_lbl.text = "Graphics Quality: Medium"
	_quality_label = gfx_lbl
	gfx_lbl.add_theme_font_size_override("font_size", 12)
	box.add_child(gfx_lbl)
	var g_row := HBoxContainer.new()
	g_row.add_theme_constant_override("separation", 6)
	box.add_child(g_row)
	for gcfg in [["Low", 0.80, 0, false], ["Medium", 0.90, 1, true], ["High", 1.00, 2, true]]:
		var gb := Button.new()
		gb.text = gcfg[0]
		gb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pname: String = gcfg[0]
		var rscale: float = gcfg[1]
		var msaa_v: int = gcfg[2]
		var ssao_v: bool = gcfg[3]
		gb.pressed.connect(func() -> void:
			_settings_state["preset"] = pname
			_settings_state["render_scale"] = rscale
			_settings_state["msaa"] = msaa_v
			_settings_state["ssao"] = ssao_v
			graphics_changed.emit(_settings_state.duplicate())
		)
		g_row.add_child(gb)

	_adaptive_toggle = CheckButton.new()
	_adaptive_toggle.text = "Adaptive resolution (45 FPS target)"
	_adaptive_toggle.tooltip_text = "When sustained FPS is low, lower 3D scale only; never change traffic or driving physics."
	_adaptive_toggle.toggled.connect(func(on: bool) -> void:
		_settings_state["adaptive_resolution"] = on
		graphics_changed.emit(_settings_state.duplicate())
	)
	box.add_child(_adaptive_toggle)
	var fov_lbl := Label.new()
	fov_lbl.text = "Camera FOV: 68 deg"
	_fov_label = fov_lbl
	box.add_child(fov_lbl)
	var fov_s := HSlider.new()
	_fov_slider = fov_s
	fov_s.min_value = 54.0
	fov_s.max_value = 88.0
	fov_s.step = 2.0
	fov_s.value = 68.0
	fov_s.value_changed.connect(func(v: float) -> void:
		fov_lbl.text = "Camera FOV: %d deg" % int(v)
		_settings_state["fov"] = v
		graphics_changed.emit(_settings_state.duplicate())
	)
	box.add_child(fov_s)

	var vol_lbl := Label.new()
	vol_lbl.text = "Audio Volume: 85%"
	_volume_label = vol_lbl
	box.add_child(vol_lbl)
	var vol_s := HSlider.new()
	_volume_slider = vol_s
	vol_s.min_value = 0.0
	vol_s.max_value = 100.0
	vol_s.step = 5.0
	vol_s.value = 85.0
	vol_s.value_changed.connect(func(v: float) -> void:
		vol_lbl.text = "Audio Volume: %d%%" % int(v)
		_settings_state["volume_pct"] = v
		graphics_changed.emit(_settings_state.duplicate())
	)
	box.add_child(vol_s)

	var d_lbl := Label.new()
	d_lbl.text = "Traffic Density: 70%"
	_density_label = d_lbl
	box.add_child(d_lbl)
	var drow := HBoxContainer.new()
	box.add_child(drow)
	for dcfg in [["Empty", 0.0], ["Low", 0.35], ["Normal", 0.70], ["Dense", 1.0]]:
		var db := Button.new()
		db.text = dcfg[0]
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var dval: float = dcfg[1]
		db.pressed.connect(func() -> void:
			d_lbl.text = "Traffic Density: %d%%" % int(dval * 100.0)
			_settings_state["traffic_density"] = dval
			traffic_density_selected.emit(dval)
		)
		drow.add_child(db)

	var env_lbl := Label.new()
	env_lbl.text = "Time & Weather:"
	env_lbl.add_theme_font_size_override("font_size", 12)
	box.add_child(env_lbl)
	var trow := HBoxContainer.new()
	box.add_child(trow)
	for tcfg in [["Sunrise", 0], ["Morning", 1], ["Afternoon", 2], ["Sunset", 3], ["Night", 4]]:
		var tb := Button.new()
		tb.text = tcfg[0]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tval: int = tcfg[1]
		tb.pressed.connect(func() -> void: time_selected.emit(tval))
		trow.add_child(tb)

	var wrow := HBoxContainer.new()
	box.add_child(wrow)
	for wcfg in [["Clear", 0], ["Cloudy", 1], ["Lt Rain", 2], ["Rain", 3], ["Storm", 4], ["Fog", 5]]:
		var wb := Button.new()
		wb.text = wcfg[0]
		wb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var wval: int = wcfg[1]
		wb.pressed.connect(func() -> void: weather_selected.emit(wval))
		wrow.add_child(wb)

	_controller_label = Label.new()
	_controller_label.text = "Controller: Detecting..."
	_controller_label.add_theme_font_size_override("font_size", 12)
	_controller_label.add_theme_color_override("font_color", Color(0.55, 0.88, 0.96))
	box.add_child(_controller_label)

	var kb_lbl := Label.new()
	kb_lbl.text = "Keyboard Controls (Click key to rebind):"
	kb_lbl.add_theme_font_size_override("font_size", 12)
	box.add_child(kb_lbl)

	var kb_grid := GridContainer.new()
	kb_grid.columns = 2
	kb_grid.add_theme_constant_override("h_separation", 6)
	kb_grid.add_theme_constant_override("v_separation", 4)
	box.add_child(kb_grid)
	for pair in REBINDABLE_ACTIONS:
		var act_id: String = pair[0]
		var act_name: String = pair[1]
		var kb_btn := Button.new()
		kb_btn.text = act_name + ": ?"
		kb_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kb_btn.pressed.connect(func() -> void:
			_listening_action = act_id
			kb_btn.text = act_name + ": [PRESS KEY]"
		)
		kb_grid.add_child(kb_btn)
		_keybind_buttons[act_id] = [kb_btn, act_name]

	var reset_kb := Button.new()
	reset_kb.text = "Reset Default Keybinds"
	reset_kb.pressed.connect(func() -> void: reset_keybinds_requested.emit())
	box.add_child(reset_kb)

func _switch_tab(tab_name: String) -> void:
	for k in _tab_containers:
		(_tab_containers[k] as Control).visible = (k == tab_name)
	for k in _tab_buttons:
		var btn := _tab_buttons[k] as Button
		btn.modulate = Color(0.45, 0.95, 1.0) if k == tab_name else Color.WHITE
	if tab_name == "showroom" and _showroom_stage != null and not _definitions.is_empty():
		_preview_showroom_vehicle(_showroom_preview_idx)
	elif (tab_name == "garage" or tab_name == "upgrades") and _showroom_stage != null and not _definitions.is_empty():
		_showroom_stage.set_vehicle(_definitions[_current_idx], _current_customization)

func _preview_showroom_vehicle(idx: int) -> void:
	if _definitions.is_empty():
		return
	var clamped := clampi(idx, 0, _definitions.size() - 1)
	_showroom_preview_idx = clamped
	if _showroom_stage != null:
		var cust := _current_customization if clamped == _current_idx else {}
		_showroom_stage.set_vehicle(_definitions[clamped], cust)
	_refresh_showroom_specs()

func _refresh_all() -> void:
	if _credits_label != null:
		_credits_label.text = "SANDBOX (ALL UNLOCKED)  |  CR %d" % _credits if _sandbox_mode else "CR %d  |  OWNED %d/%d" % [_credits, _owned_ids.size(), _definitions.size()]
	if _active_car_badge != null and not _definitions.is_empty():
		var ad := _definitions[_current_idx]
		var hp_pct := int(roundf(float(_current_customization.get("vehicle_health", 1.0)) * 100.0))
		_active_car_badge.text = "Active: %s  |  Condition %d%%" % [ad.display_name, hp_pct]
	_populate_showroom_list()
	_populate_garage_list()
	_refresh_showroom_specs()
	_refresh_garage_details()
	_refresh_upgrades_comparison()
	_refresh_keybind_labels()

func _populate_showroom_list() -> void:
	if _showroom_list == null or _definitions.is_empty():
		return
	var q := _search_edit.text.strip_edges().to_lower() if _search_edit != null else ""
	var cat_filter: String = String(CATEGORIES[_category_opt.selected]) if (_category_opt != null and _category_opt.selected >= 0) else "All"
	var sort_idx := _sort_opt.selected if _sort_opt != null else 0

	var entries: Array[Dictionary] = []
	for i in range(_definitions.size()):
		var d := _definitions[i]
		var meta := _classify_vehicle(d)
		if cat_filter != "All" and String(meta["category"]) != cat_filter:
			continue
		if not q.is_empty() and not (q in d.display_name.to_lower() or q in String(meta["category"]).to_lower() or q in String(d.identifier).to_lower()):
			continue
		entries.append({"idx": i, "def": d, "meta": meta})

	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ma: Dictionary = a["meta"]
		var mb: Dictionary = b["meta"]
		match sort_idx:
			1: return int(ma["top_speed_kmh"]) > int(mb["top_speed_kmh"])
			2: return int(ma["power_hp"]) > int(mb["power_hp"])
			3: return a["def"].peak_torque_nm > b["def"].peak_torque_nm
			4: return a["def"].mass_kg < b["def"].mass_kg
			5: return int(ma["price_cr"]) < int(mb["price_cr"])
		return int(a["idx"]) < int(b["idx"])
	)

	_showroom_list.clear()
	_showroom_indices.clear()
	var selected_row := -1
	for row_i in range(entries.size()):
		var idx: int = entries[row_i]["idx"]
		var d: VehicleDefinition = entries[row_i]["def"]
		var meta: Dictionary = entries[row_i]["meta"]
		var owned := _sandbox_mode or _owned_ids.has(String(d.identifier))
		var tag := "OWNED" if owned else "CR %d" % int(meta["price_cr"])
		_showroom_list.add_item("%s  [%s | %s]" % [d.display_name, meta["category"], tag])
		_showroom_indices.append(idx)
		if idx == _showroom_preview_idx:
			selected_row = row_i
	if selected_row >= 0:
		_showroom_list.select(selected_row)
	elif not _showroom_indices.is_empty():
		_showroom_list.select(0)

func _populate_garage_list() -> void:
	if _garage_list == null or _definitions.is_empty():
		return
	_garage_list.clear()
	_garage_indices.clear()
	var selected_row := -1
	for i in range(_definitions.size()):
		var d := _definitions[i]
		if not _sandbox_mode and not _owned_ids.has(String(d.identifier)):
			continue
		var marker := " [ACTIVE]" if i == _current_idx else ""
		_garage_list.add_item("%s%s" % [d.display_name, marker])
		_garage_indices.append(i)
		if i == _current_idx:
			selected_row = _garage_indices.size() - 1
	if selected_row >= 0:
		_garage_list.select(selected_row)

func _refresh_showroom_specs() -> void:
	if _showroom_specs_label == null or _definitions.is_empty():
		return
	var d := _definitions[clampi(_showroom_preview_idx, 0, _definitions.size() - 1)]
	var meta := _classify_vehicle(d)
	var owned := _sandbox_mode or _owned_ids.has(String(d.identifier))
	_showroom_specs_label.text = (
		"%s  (%s)\n" +
		"Power: %d HP  |  Torque: %d Nm  |  Weight: %d kg\n" +
		"0-100 km/h: %.1f s  |  Top Speed: %d km/h  |  Drivetrain: %s\n" +
		"Transmission: %s  |  Fuel: %s  |  Seats: %d  |  Price: CR %d"
	) % [
		d.display_name, meta["category"],
		int(meta["power_hp"]), int(d.peak_torque_nm), int(d.mass_kg),
		float(meta["zero_to_hundred"]), int(meta["top_speed_kmh"]), meta["drivetrain"],
		meta["transmission"], meta["fuel"], int(meta["seats"]), int(meta["price_cr"])
	]
	if _buy_btn != null:
		_buy_btn.disabled = owned or _credits < int(meta["price_cr"])
		_buy_btn.text = "Owned" if owned else "Buy (CR %d)" % int(meta["price_cr"])
	if _drive_btn != null:
		_drive_btn.text = "Drive Now" if owned else "Test Drive"
	if _showroom_compare_label != null and _compare_toggle != null:
		if not _compare_toggle.button_pressed or _showroom_preview_idx == _current_idx:
			_showroom_compare_label.text = ""
		else:
			var ad := _definitions[_current_idx]
			var am := _classify_vehicle(ad)
			var dhp: int = int(meta["power_hp"]) - int(am["power_hp"])
			var dmass: int = int(d.mass_kg) - int(ad.mass_kg)
			var dspd: int = int(meta["top_speed_kmh"]) - int(am["top_speed_kmh"])
			var dzero: float = float(meta["zero_to_hundred"]) - float(am["zero_to_hundred"])
			_showroom_compare_label.text = "vs. %s:  %+d HP  |  %+d Nm  |  %+d kg  |  %+.1fs (0-100)  |  %+d km/h Top" % [
				ad.display_name, dhp, int(d.peak_torque_nm - ad.peak_torque_nm), dmass, dzero, dspd
			]

func _refresh_garage_details() -> void:
	if _definitions.is_empty():
		return
	var d := _definitions[_current_idx]
	var hp := float(_current_customization.get("vehicle_health", 1.0)) * 100.0
	var tw := (1.0 - float(_current_customization.get("tire_wear", 0.0))) * 100.0
	var bw := (1.0 - float(_current_customization.get("brake_wear", 0.0))) * 100.0
	var fl := float(_current_customization.get("fuel_level", 0.92)) * 100.0
	var odo := float(_current_customization.get("odometer_km", 0.0))
	var plate := String(_current_customization.get("license_plate", "MH 12 AX 2026"))
	if _garage_summary_label != null:
		_garage_summary_label.text = "%s  |  Plate: %s  |  Odometer: %.1f km" % [d.display_name, plate, odo]
	if _health_bar != null: _health_bar.value = hp
	if _tire_bar != null: _tire_bar.value = tw
	if _brake_bar != null: _brake_bar.value = bw
	if _fuel_bar != null: _fuel_bar.value = fl
	if _repair_btn != null:
		_repair_btn.text = "Repair & Service • Free" if _sandbox_mode else "Repair & Service • CR 1,200"
		_repair_btn.disabled = hp >= 99.9 and tw >= 99.9 and bw >= 99.9
	if _refuel_btn != null:
		var action := "Recharge" if d.electric_motor else "Refuel"
		var energy_cost := ceili(350.0 * clampf(1.0 - fl / 100.0, 0.0, 1.0))
		_refuel_btn.text = action + (" • Free" if _sandbox_mode else " • CR %d" % energy_cost)
		_refuel_btn.disabled = fl >= 99.9
	if _sell_btn != null:
		var resale := int(_classify_vehicle(d)["price_cr"] * 0.65)
		_sell_btn.disabled = _sandbox_mode or _owned_ids.size() <= 1
		_sell_btn.text = "Sandbox Fleet" if _sandbox_mode else "Sell (+CR %d)" % resale

func _refresh_upgrades_comparison() -> void:
	if _upgrades_compare_label == null or _definitions.is_empty():
		return
	var d := _definitions[_current_idx]
	var base := _classify_vehicle(d)
	var pw := _get_slider_val("power_mult", 1.0) * _get_ecu_mult() * _get_turbo_mult() * _get_slider_val("exhaust_mult", 1.0)
	var wt := _get_weight_mult()
	var br := _get_slider_val("brake_mult", 1.0)
	var gr := _get_slider_val("grip_mult", 1.0)
	var upg_hp := roundi(float(base["power_hp"]) * pw)
	var upg_tq := roundi(d.peak_torque_nm * pw)
	var upg_mass := roundi(d.mass_kg * wt)
	var upg_zero := maxf(1.9, float(base["zero_to_hundred"]) * sqrt(wt / maxf(pw * gr, 0.5)))
	_upgrades_compare_label.text = "Before -> After (%s)\nPower: %d -> %d HP  |  Torque: %d -> %d Nm\nMass: %d -> %d kg  |  0-100: %.1f -> %.1fs  |  Brake x%.2f  Grip x%.2f" % [
		d.display_name, int(base["power_hp"]), upg_hp, int(d.peak_torque_nm), upg_tq,
		int(d.mass_kg), upg_mass, float(base["zero_to_hundred"]), upg_zero, br, gr
	]

func _get_slider_val(key: String, def_v: float) -> float:
	if _upgrade_sliders.has(key):
		return (_upgrade_sliders[key]["slider"] as HSlider).value
	return def_v

func _get_ecu_mult() -> float:
	if _ecu_opt == null: return 1.0
	return [1.0, 1.10, 1.20, 1.30][clampi(_ecu_opt.selected, 0, 3)]

func _get_turbo_mult() -> float:
	if _turbo_opt == null: return 1.0
	return [1.0, 1.15, 1.30][clampi(_turbo_opt.selected, 0, 2)]

func _get_weight_mult() -> float:
	if _weight_opt == null: return 1.0
	return [1.0, 0.92, 0.85][clampi(_weight_opt.selected, 0, 2)]

func _get_tire_compound_name() -> String:
	if _tire_opt == null: return "Street"
	return ["Street", "SemiSlick", "OffRoad"][clampi(_tire_opt.selected, 0, 2)]

func _emit_tuning() -> void:
	var out: Dictionary = {
		"ecu_mult": _get_ecu_mult(),
		"turbo_mult": _get_turbo_mult(),
		"weight_mult": _get_weight_mult(),
		"tire_compound": _get_tire_compound_name(),
	}
	for k in _upgrade_sliders:
		out[k] = (_upgrade_sliders[k]["slider"] as HSlider).value
	tuning_changed.emit(out)
	_refresh_upgrades_comparison()

func _sync_upgrade_controls() -> void:
	for k in _upgrade_sliders:
		var entry: Dictionary = _upgrade_sliders[k]
		var val := float(_current_customization.get(k, entry["default"]))
		(entry["slider"] as HSlider).set_value_no_signal(val)
		(entry["label"] as Label).text = "%s: %.2f" % [entry["title"], val]
	if _ecu_opt != null:
		var em := float(_current_customization.get("ecu_mult", 1.0))
		_ecu_opt.select(3 if em > 1.24 else (2 if em > 1.14 else (1 if em > 1.04 else 0)))
	if _turbo_opt != null:
		var tm := float(_current_customization.get("turbo_mult", 1.0))
		_turbo_opt.select(2 if tm > 1.22 else (1 if tm > 1.07 else 0))
	if _weight_opt != null:
		var wm := float(_current_customization.get("weight_mult", 1.0))
		_weight_opt.select(2 if wm < 0.89 else (1 if wm < 0.96 else 0))
	if _tire_opt != null:
		var tc := String(_current_customization.get("tire_compound", "Street"))
		_tire_opt.select(1 if tc == "SemiSlick" else (2 if tc == "OffRoad" else 0))
	if _tint_slider != null:
		_tint_slider.set_value_no_signal(float(_current_customization.get("window_tint", 0.22)))
	if _plate_edit != null:
		_plate_edit.text = String(_current_customization.get("license_plate", "MH 12 AX 2026"))

func _refresh_controller_status() -> void:
	if _controller_label == null:
		return
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		_controller_label.text = "Controller: None detected (Keyboard + Mouse active)"
	else:
		_controller_label.text = "Controller: %s (Analog Steering & Triggers Active)" % Input.get_joy_name(pads[0])

func _refresh_keybind_labels() -> void:
	if _input_manager == null or not _input_manager.has_method("get_action_key_label"):
		return
	for act_id in _keybind_buttons:
		var pair: Array = _keybind_buttons[act_id]
		var btn: Button = pair[0]
		var act_name: String = pair[1]
		btn.text = "%s: [%s]" % [act_name, _input_manager.get_action_key_label(act_id)]

func _make_swatch_button(label_txt: String, col: Color) -> Button:
	var btn := Button.new()
	btn.text = label_txt
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st := StyleBoxFlat.new()
	st.bg_color = col
	st.border_color = Color(0.72, 0.80, 0.88, 0.65)
	st.set_border_width_all(1)
	st.set_corner_radius_all(4)
	btn.add_theme_stylebox_override("normal", st)
	var hov := st.duplicate() as StyleBoxFlat
	hov.border_color = Color(0.45, 0.92, 1.0)
	hov.set_border_width_all(2)
	btn.add_theme_stylebox_override("hover", hov)
	var lum := col.r * 0.299 + col.g * 0.587 + col.b * 0.114
	var txt_col := Color(0.06, 0.08, 0.10) if lum > 0.52 else Color(0.95, 0.97, 1.0)
	btn.add_theme_color_override("font_color", txt_col)
	btn.add_theme_color_override("font_hover_color", txt_col)
	return btn

func _classify_vehicle(d: VehicleDefinition) -> Dictionary:
	var id := String(d.identifier)
	var cat := "Sedan"
	var seats := 5
	var price := 42000
	if "commercial" in id:
		cat = "Commercial"
		seats = 36 if "bus" in id else 3
		price = 95000 if "bus" in id else (82000 if "truck" in id else 54000)
	elif "hyperion" in id or "stratos" in id or "valkyrie" in id:
		cat = "Supercar"
		seats = 2
		price = 285000
	elif "coupe" in id or "boxer" in id or "gt" in id:
		cat = "Sports"
		seats = 2 if "coupe" in id or "boxer" in id else 4
		price = 128000
	elif d.electric_motor:
		cat = "Electric"
		seats = 4 if "micro" in id else 5
		price = 24000 if "micro" in id else 56000
	elif "limo" in id or "mayfair" in id or "e_class" in id or "executive" in id:
		cat = "Luxury"
		seats = 5
		price = 148000 if "mayfair" in id or "limo" in id else 92000
	elif "hilux" in id or "raptor" in id:
		cat = "Pickup"
		seats = 5
		price = 74000
	elif "nexa" in id or "cretos" in id or "kush" in id:
		cat = "Compact SUV"
		seats = 5
		price = 46000
	elif "suv" in id or "thar" in id or "safari" in id or "fortuno" in id or "monolith" in id or "scorpio" in id:
		cat = "Full-Size SUV"
		seats = 4 if "thar" in id else 7
		price = 165000 if "monolith" in id else 68000
	elif "hatch" in id or "swift" in id or "altria" in id:
		cat = "Hatchback"
		seats = 5
		price = 22000
	var dt := "AWD" if d.drivetrain == VehicleDefinition.Drivetrain.ALL_WHEEL_DRIVE else ("FWD" if d.drivetrain == VehicleDefinition.Drivetrain.FRONT_WHEEL_DRIVE else "RWD")
	var trans := "EV 1-Spd Direct" if d.electric_motor else ("%d-Spd Auto/Manual" % d.forward_gear_ratios.size())
	var fuel := "Electric (Lithium-Ion)" if d.electric_motor else ("Diesel" if ("diesel" in id or "truck" in id or "bus" in id or "thar" in id or "safari" in id or "scorpio" in id or "hilux" in id) else ("Hybrid Petrol" if "hybrid" in id else "Petrol"))
	var power_hp := maxi(65, roundi(d.peak_torque_nm * (d.engine_redline_rpm * 0.80) / 7127.0))
	var top_gear := d.forward_gear_ratios[d.forward_gear_ratios.size() - 1] * d.final_drive_ratio
	var raw_top := (d.engine_redline_rpm / maxf(top_gear, 0.25)) / 60.0 * TAU * d.wheel_radius_m * 3.6
	var top_spd := clampi(roundi(minf(raw_top, d.speedometer_max_kmh * 0.94)), 95, 340)
	var trac := 1.15 if d.drivetrain == VehicleDefinition.Drivetrain.ALL_WHEEL_DRIVE else 1.0
	var zero_100 := clampf(2.05 * (d.mass_kg / maxf(d.peak_torque_nm * trac, 80.0)), 2.6, 19.5)
	return {
		"category": cat, "seats": seats, "price_cr": price,
		"drivetrain": dt, "transmission": trans, "fuel": fuel,
		"power_hp": power_hp, "top_speed_kmh": top_spd, "zero_to_hundred": zero_100,
	}
