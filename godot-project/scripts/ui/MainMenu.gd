class_name MainMenu
extends CanvasLayer

signal resume_requested
signal new_session_requested
signal manual_save_requested
signal vehicle_selected(identifier: StringName)
signal paint_selected(color: Color)
signal paint_finish_selected(metallic: float, roughness: float, clearcoat: float)
signal wheel_finish_selected(color: Color)
signal interior_tint_selected(color: Color)
signal tuning_changed(tuning: Dictionary)
signal reset_stock_requested
signal profile_selected(profile: int)
signal time_selected(tod: int)
signal weather_selected(weather: int)
signal traffic_density_selected(density: float)
signal graphics_changed(settings: Dictionary)
signal game_mode_selected(mode_name: String)
signal ownership_toggled(enabled: bool)
signal time_toggled
signal weather_toggled

var _backdrop: ColorRect
var _panel: PanelContainer
var _specs_label: Label
var _garage_compare_label: Label
var _profile_btn: Button
var _resume_btn: Button
var _save_status_label: Label
const ShowroomStageScript = preload("res://scripts/ui/ShowroomStage.gd")
var _showroom_stage: SubViewportContainer
var _tab_containers: Dictionary = {}
var _tab_buttons: Dictionary = {}
var _right_stage_holder: VBoxContainer
var _definitions: Array[VehicleDefinition] = []
var _current_idx := 0
var _current_profile := 1
var _current_customization: Dictionary = {}
var _garage_sliders: Dictionary = {}
var _settings_state: Dictionary = {
	"preset": "Medium",
	"render_scale": 1.0,
	"msaa": 1,
	"ssao": true,
	"fov": 68.0,
	"traffic_density": 0.70,
}

const PAINT_SWATCHES := [
	{"name": "Sunset Orange", "color": Color(0.88, 0.42, 0.12)},
	{"name": "Crimson Red", "color": Color(0.75, 0.12, 0.14)},
	{"name": "Midnight Blue", "color": Color(0.11, 0.24, 0.48)},
	{"name": "Pearl White", "color": Color(0.88, 0.89, 0.91)},
	{"name": "Emerald", "color": Color(0.10, 0.44, 0.28)},
	{"name": "Matte Slate", "color": Color(0.22, 0.24, 0.27)},
]

const WHEEL_SWATCHES := [
	{"name": "Alloy Silver", "color": Color(0.82, 0.84, 0.86)},
	{"name": "Gunmetal", "color": Color(0.26, 0.28, 0.31)},
	{"name": "Bronze Gold", "color": Color(0.72, 0.56, 0.26)},
	{"name": "Gloss Black", "color": Color(0.08, 0.09, 0.10)},
]

const INTERIOR_SWATCHES := [
	{"name": "Ivory Cream", "color": Color(0.84, 0.81, 0.74)},
	{"name": "Saddle Tan", "color": Color(0.62, 0.40, 0.24)},
	{"name": "Charcoal", "color": Color(0.18, 0.19, 0.21)},
]

func setup(definitions: Array[VehicleDefinition], active_index: int) -> void:
	_definitions = definitions
	_current_idx = clampi(active_index, 0, maxi(0, definitions.size() - 1))
	if _panel == null:
		_build_ui()
	_refresh_specs()
	visible = false

func set_active_vehicle(active_index: int, customization: Dictionary = {}) -> void:
	_current_idx = clampi(active_index, 0, maxi(0, _definitions.size() - 1))
	_current_customization = customization.duplicate(true)
	_sync_garage_sliders()
	_refresh_specs()
	if _showroom_stage != null and not _definitions.is_empty():
		_showroom_stage.set_vehicle(_definitions[_current_idx], _current_customization)

func set_customization_preview(customization: Dictionary) -> void:
	_current_customization = customization.duplicate(true)
	_sync_garage_sliders()
	_refresh_specs()
	if _showroom_stage != null:
		_showroom_stage.apply_customization_preview(_current_customization)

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

func set_menu_open(open: bool, default_tab: String = "home") -> void:
	visible = open
	if get_tree() != null:
		get_tree().paused = open
	if open:
		_switch_tab(default_tab)
		if _showroom_stage != null and not _definitions.is_empty():
			_showroom_stage.set_vehicle(_definitions[_current_idx], _current_customization)
		if _resume_btn != null:
			_resume_btn.grab_focus()

func _build_ui() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.015, 0.025, 0.04, 0.80)
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(1060, 620)
	_panel.position = Vector2(-530, -310)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.065, 0.095, 0.96)
	style.border_color = Color(0.24, 0.74, 0.86, 0.9)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.content_margin_left = 20.0
	style.content_margin_right = 20.0
	style.content_margin_top = 16.0
	style.content_margin_bottom = 16.0
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	_panel.add_child(root_vbox)

	# Header + Navigation Tabs
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	root_vbox.add_child(header)

	var title := Label.new()
	title.text = "APEX HORIZON"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.45, 0.88, 0.95))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	for tab_cfg in [["home", "Menu"], ["showroom", "3D Showroom"], ["garage", "Garage"], ["settings", "Settings"]]:
		var tbtn := Button.new()
		tbtn.text = tab_cfg[1]
		tbtn.custom_minimum_size = Vector2(120, 34)
		var tname: String = tab_cfg[0]
		tbtn.pressed.connect(func() -> void: _switch_tab(tname))
		header.add_child(tbtn)
		_tab_buttons[tname] = tbtn

	# Main split: Left controls, Right live 3D studio stage
	var body_hbox := HBoxContainer.new()
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 16)
	root_vbox.add_child(body_hbox)

	var left_col := VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(440, 0)
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_child(left_col)

	_build_home_tab(left_col)
	_build_showroom_tab(left_col)
	_build_garage_tab(left_col)
	_build_settings_tab(left_col)

	_right_stage_holder = VBoxContainer.new()
	_right_stage_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_stage_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_stage_holder.add_theme_constant_override("separation", 8)
	body_hbox.add_child(_right_stage_holder)

	_showroom_stage = ShowroomStageScript.new()
	_showroom_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_stage_holder.add_child(_showroom_stage)

	var cam_row := HBoxContainer.new()
	cam_row.add_theme_constant_override("separation", 6)
	_right_stage_holder.add_child(cam_row)
	for preset_cfg in [["studio", "3/4 View"], ["front", "Front"], ["rear", "Rear"], ["side", "Side"], ["cockpit", "Cockpit"]]:
		var pbtn := Button.new()
		pbtn.text = preset_cfg[1]
		pbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pkey: String = preset_cfg[0]
		pbtn.pressed.connect(func() -> void: _showroom_stage.set_preset(pkey))
		cam_row.add_child(pbtn)
	var doors_btn := Button.new()
	doors_btn.text = "Open Doors"
	doors_btn.toggle_mode = true
	doors_btn.toggled.connect(func(on: bool) -> void: _showroom_stage.set_doors_open(on))
	cam_row.add_child(doors_btn)

	# Footer save status
	_save_status_label = Label.new()
	_save_status_label.text = "Offline Free-Roam Ready | Autosave active"
	_save_status_label.add_theme_font_size_override("font_size", 12)
	_save_status_label.add_theme_color_override("font_color", Color(0.62, 0.85, 0.72))
	root_vbox.add_child(_save_status_label)

	_switch_tab("home")

func _build_home_tab(parent: Control) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	parent.add_child(box)
	_tab_containers["home"] = box

	_resume_btn = Button.new()
	_resume_btn.text = "Continue Driving (Esc)"
	_resume_btn.custom_minimum_size = Vector2(0, 42)
	_resume_btn.pressed.connect(func() -> void:
		set_menu_open(false)
		resume_requested.emit()
	)
	box.add_child(_resume_btn)

	var new_btn := Button.new()
	new_btn.text = "New Free-Roam Session"
	new_btn.custom_minimum_size = Vector2(0, 38)
	new_btn.pressed.connect(func() -> void:
		set_menu_open(false)
		new_session_requested.emit()
	)
	box.add_child(new_btn)

	var sr_btn := Button.new()
	sr_btn.text = "Vehicle Showroom (30+ Catalog)"
	sr_btn.custom_minimum_size = Vector2(0, 38)
	sr_btn.pressed.connect(func() -> void: _switch_tab("showroom"))
	box.add_child(sr_btn)

	var gar_btn := Button.new()
	gar_btn.text = "Performance & Paint Garage"
	gar_btn.custom_minimum_size = Vector2(0, 38)
	gar_btn.pressed.connect(func() -> void: _switch_tab("garage"))
	box.add_child(gar_btn)

	var gm_lbl := Label.new()
	gm_lbl.text = "Game Mode (Open World Offline):"
	gm_lbl.add_theme_font_size_override("font_size", 12)
	box.add_child(gm_lbl)
	var gm_row := GridContainer.new()
	gm_row.columns = 2
	gm_row.add_theme_constant_override("h_separation", 6)
	gm_row.add_theme_constant_override("v_separation", 6)
	box.add_child(gm_row)
	for gm in ["Free Roam", "Highway Cruise", "Time Trial", "Parking Challenge"]:
		var gmb := Button.new()
		gmb.text = gm
		gmb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var gm_name: String = gm
		gmb.pressed.connect(func() -> void:
			game_mode_selected.emit(gm_name)
			set_menu_open(false)
		)
		gm_row.add_child(gmb)

	var set_btn := Button.new()
	set_btn.text = "Graphics, Weather & Assists Settings"
	set_btn.custom_minimum_size = Vector2(0, 38)
	set_btn.pressed.connect(func() -> void: _switch_tab("settings"))
	box.add_child(set_btn)

	var save_btn := Button.new()
	save_btn.text = "Save Progress Now"
	save_btn.custom_minimum_size = Vector2(0, 36)
	save_btn.pressed.connect(func() -> void: manual_save_requested.emit())
	box.add_child(save_btn)

	var exit_btn := Button.new()
	exit_btn.text = "Exit Game"
	exit_btn.custom_minimum_size = Vector2(0, 36)
	exit_btn.pressed.connect(func() -> void:
		manual_save_requested.emit()
		get_tree().quit()
	)
	box.add_child(exit_btn)

func _build_showroom_tab(parent: Control) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	parent.add_child(box)
	_tab_containers["showroom"] = box

	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 8)
	box.add_child(nav)
	var prev_btn := Button.new()
	prev_btn.text = "< Prev Vehicle"
	prev_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prev_btn.pressed.connect(func() -> void: _cycle_vehicle(-1))
	nav.add_child(prev_btn)
	var next_btn := Button.new()
	next_btn.text = "Next Vehicle >"
	next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next_btn.pressed.connect(func() -> void: _cycle_vehicle(1))
	nav.add_child(next_btn)

	_specs_label = Label.new()
	_specs_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_specs_label.add_theme_font_size_override("font_size", 13)
	_specs_label.add_theme_color_override("font_color", Color(0.86, 0.90, 0.94))
	box.add_child(_specs_label)

	var ptitle := Label.new()
	ptitle.text = "Body Paint Color:"
	box.add_child(ptitle)
	var paint_grid := GridContainer.new()
	paint_grid.columns = 3
	paint_grid.add_theme_constant_override("h_separation", 6)
	paint_grid.add_theme_constant_override("v_separation", 6)
	box.add_child(paint_grid)
	for swatch in PAINT_SWATCHES:
		var sw_btn := Button.new()
		sw_btn.text = swatch["name"]
		var c: Color = swatch["color"]
		sw_btn.pressed.connect(func() -> void: paint_selected.emit(c))
		paint_grid.add_child(sw_btn)

	var finish_row := HBoxContainer.new()
	finish_row.add_theme_constant_override("separation", 6)
	box.add_child(finish_row)
	for fin in [["Gloss Clearcoat", 0.35, 0.20, 0.90], ["Metallic", 0.85, 0.22, 0.85], ["Matte Stealth", 0.15, 0.72, 0.0]]:
		var fbtn := Button.new()
		fbtn.text = fin[0]
		fbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var m_val: float = fin[1]
		var r_val: float = fin[2]
		var cc_val: float = fin[3]
		fbtn.pressed.connect(func() -> void: paint_finish_selected.emit(m_val, r_val, cc_val))
		finish_row.add_child(fbtn)

	var drive_btn := Button.new()
	drive_btn.text = "Drive Selected Vehicle"
	drive_btn.custom_minimum_size = Vector2(0, 40)
	drive_btn.pressed.connect(func() -> void:
		set_menu_open(false)
		resume_requested.emit()
	)
	box.add_child(drive_btn)

func _build_garage_tab(parent: Control) -> void:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	_tab_containers["garage"] = scroll

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	scroll.add_child(box)

	_garage_compare_label = Label.new()
	_garage_compare_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_garage_compare_label.add_theme_font_size_override("font_size", 13)
	_garage_compare_label.add_theme_color_override("font_color", Color(0.45, 0.90, 0.78))
	box.add_child(_garage_compare_label)

	var slider_defs := [
		["power_mult", "Engine Power Multiplier", 0.85, 1.45, 0.05, 1.0],
		["brake_mult", "Brake Force Multiplier", 0.90, 1.40, 0.05, 1.0],
		["grip_mult", "Tire Compound Grip", 0.90, 1.35, 0.05, 1.0],
		["susp_stiff_mult", "Suspension Stiffness", 0.80, 1.35, 0.05, 1.0],
		["ride_height_offset", "Ride Height Trim (m)", -0.04, 0.05, 0.01, 0.0],
		["final_drive_mult", "Final Drive Ratio", 0.85, 1.20, 0.05, 1.0],
		["steer_sens_mult", "Steering Sensitivity", 0.75, 1.35, 0.05, 1.0],
		["exhaust_mult", "Exhaust Performance", 1.00, 1.12, 0.02, 1.0],
	]
	for sd in slider_defs:
		var lbl := Label.new()
		lbl.text = "%s: %.2f" % [sd[1], sd[5]]
		lbl.add_theme_font_size_override("font_size", 12)
		box.add_child(lbl)
		var sl := HSlider.new()
		sl.min_value = sd[2]
		sl.max_value = sd[3]
		sl.step = sd[4]
		sl.value = sd[5]
		var key: String = sd[0]
		var title_s: String = sd[1]
		sl.value_changed.connect(func(v: float) -> void:
			lbl.text = "%s: %.2f" % [title_s, v]
			_emit_tuning()
		)
		box.add_child(sl)
		_garage_sliders[key] = {"slider": sl, "label": lbl, "title": title_s, "default": sd[5]}

	var wlbl := Label.new()
	wlbl.text = "Alloy Wheels:"
	wlbl.add_theme_font_size_override("font_size", 12)
	box.add_child(wlbl)
	var wrow := HBoxContainer.new()
	box.add_child(wrow)
	for ws in WHEEL_SWATCHES:
		var b := Button.new()
		b.text = ws["name"]
		var wc: Color = ws["color"]
		b.pressed.connect(func() -> void: wheel_finish_selected.emit(wc))
		wrow.add_child(b)

	var ilbl := Label.new()
	ilbl.text = "Interior Upholstery:"
	ilbl.add_theme_font_size_override("font_size", 12)
	box.add_child(ilbl)
	var irow := HBoxContainer.new()
	box.add_child(irow)
	for ins in INTERIOR_SWATCHES:
		var b := Button.new()
		b.text = ins["name"]
		var ic: Color = ins["color"]
		b.pressed.connect(func() -> void: interior_tint_selected.emit(ic))
		irow.add_child(b)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	box.add_child(btn_row)
	var reset_btn := Button.new()
	reset_btn.text = "Reset Stock"
	reset_btn.pressed.connect(func() -> void: reset_stock_requested.emit())
	btn_row.add_child(reset_btn)
	var apply_btn := Button.new()
	apply_btn.text = "Save & Drive"
	apply_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	apply_btn.pressed.connect(func() -> void:
		manual_save_requested.emit()
		set_menu_open(false)
		resume_requested.emit()
	)
	btn_row.add_child(apply_btn)

func _build_settings_tab(parent: Control) -> void:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	_tab_containers["settings"] = scroll

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	scroll.add_child(box)

	var glbl := Label.new()
	glbl.text = "Graphics Preset (GTX 1650 Optimized):"
	box.add_child(glbl)
	var grow := HBoxContainer.new()
	grow.add_theme_constant_override("separation", 6)
	box.add_child(grow)
	for pname in ["Low", "Medium", "High"]:
		var gb := Button.new()
		gb.text = pname
		gb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pkey: String = pname
		gb.pressed.connect(func() -> void:
			_settings_state["preset"] = pkey
			match pkey:
				"Low":
					_settings_state["render_scale"] = 0.80
					_settings_state["msaa"] = 0
					_settings_state["ssao"] = false
				"Medium":
					_settings_state["render_scale"] = 0.90
					_settings_state["msaa"] = 1
					_settings_state["ssao"] = true
				"High":
					_settings_state["render_scale"] = 1.00
					_settings_state["msaa"] = 2
					_settings_state["ssao"] = true
			graphics_changed.emit(_settings_state.duplicate())
		)
		grow.add_child(gb)

	var fov_lbl := Label.new()
	fov_lbl.text = "Chase Camera FOV: 68°"
	box.add_child(fov_lbl)
	var fov_sl := HSlider.new()
	fov_sl.min_value = 58.0
	fov_sl.max_value = 88.0
	fov_sl.step = 2.0
	fov_sl.value = 68.0
	fov_sl.value_changed.connect(func(v: float) -> void:
		fov_lbl.text = "Chase Camera FOV: %d°" % int(v)
		_settings_state["fov"] = v
		graphics_changed.emit(_settings_state.duplicate())
	)
	box.add_child(fov_sl)

	var vol_lbl := Label.new()
	vol_lbl.text = "Master Audio Volume: 80%"
	box.add_child(vol_lbl)
	var vol_sl := HSlider.new()
	vol_sl.min_value = 0.0
	vol_sl.max_value = 100.0
	vol_sl.step = 5.0
	vol_sl.value = 80.0
	vol_sl.value_changed.connect(func(v: float) -> void:
		vol_lbl.text = "Master Audio Volume: %d%%" % int(v)
		_settings_state["volume_pct"] = v
		graphics_changed.emit(_settings_state.duplicate())
	)
	box.add_child(vol_sl)

	_profile_btn = Button.new()
	_profile_btn.text = "Driving Profile: SIMULATION"
	_profile_btn.pressed.connect(func() -> void:
		_current_profile = (_current_profile + 1) % 3
		var names := ["ARCADE", "SIMULATION", "HARDCORE"]
		_profile_btn.text = "Driving Profile: " + names[_current_profile]
		profile_selected.emit(_current_profile)
	)
	box.add_child(_profile_btn)

	var tlbl := Label.new()
	tlbl.text = "Time of Day:"
	box.add_child(tlbl)
	var trow := HBoxContainer.new()
	box.add_child(trow)
	for tcfg in [["Sunrise", 0], ["Morning", 1], ["Afternoon", 2], ["Sunset", 3], ["Night", 4]]:
		var tb := Button.new()
		tb.text = tcfg[0]
		var tval: int = tcfg[1]
		tb.pressed.connect(func() -> void: time_selected.emit(tval))
		trow.add_child(tb)

	var wlbl := Label.new()
	wlbl.text = "Weather Conditions:"
	box.add_child(wlbl)
	var wrow := HBoxContainer.new()
	box.add_child(wrow)
	for wcfg in [["Clear", 0], ["Cloudy", 1], ["Rain", 2], ["Storm", 3], ["Fog", 5]]:
		var wb := Button.new()
		wb.text = wcfg[0]
		var wval: int = wcfg[1]
		wb.pressed.connect(func() -> void: weather_selected.emit(wval))
		wrow.add_child(wb)

	var d_lbl := Label.new()
	d_lbl.text = "Traffic Density: 70%"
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
			traffic_density_selected.emit(dval)
		)
		drow.add_child(db)

	var own_cb := CheckButton.new()
	own_cb.text = "Realistic Fuel / Battery Consumption"
	own_cb.button_pressed = true
	own_cb.toggled.connect(func(on: bool) -> void: ownership_toggled.emit(on))
	box.add_child(own_cb)

func _switch_tab(tab_name: String) -> void:
	for k in _tab_containers:
		(_tab_containers[k] as Control).visible = (k == tab_name)
	for k in _tab_buttons:
		var btn := _tab_buttons[k] as Button
		btn.modulate = Color(0.55, 0.95, 1.0) if k == tab_name else Color.WHITE

func _emit_tuning() -> void:
	var out: Dictionary = {}
	for k in _garage_sliders:
		out[k] = (_garage_sliders[k]["slider"] as HSlider).value
	tuning_changed.emit(out)
	_refresh_specs()

func _sync_garage_sliders() -> void:
	for k in _garage_sliders:
		var entry: Dictionary = _garage_sliders[k]
		var val := float(_current_customization.get(k, entry["default"]))
		(entry["slider"] as HSlider).set_value_no_signal(val)
		(entry["label"] as Label).text = "%s: %.2f" % [entry["title"], val]

func _cycle_vehicle(delta: int) -> void:
	if _definitions.is_empty():
		return
	_current_idx = posmod(_current_idx + delta, _definitions.size())
	_refresh_specs()
	vehicle_selected.emit(_definitions[_current_idx].identifier)

func _refresh_specs() -> void:
	if _definitions.is_empty():
		return
	var d := _definitions[_current_idx]
	var dt := "AWD" if d.drivetrain == VehicleDefinition.Drivetrain.ALL_WHEEL_DRIVE else ("FWD" if d.drivetrain == VehicleDefinition.Drivetrain.FRONT_WHEEL_DRIVE else "RWD")
	var power_m := float((_garage_sliders["power_mult"]["slider"] as HSlider).value) if _garage_sliders.has("power_mult") else 1.0
	var brake_m := float((_garage_sliders["brake_mult"]["slider"] as HSlider).value) if _garage_sliders.has("brake_mult") else 1.0
	var grip_m := float((_garage_sliders["grip_mult"]["slider"] as HSlider).value) if _garage_sliders.has("grip_mult") else 1.0
	if _specs_label != null:
		_specs_label.text = "%s (%d/%d)\nDrivetrain: %s | Mass: %d kg | Wheelbase: %.2f m\nPeak Torque: %d Nm | Redline: %d RPM | Gears: %s" % [
			d.display_name, _current_idx + 1, _definitions.size(), dt, int(d.mass_kg), d.wheelbase_m,
			int(d.peak_torque_nm * power_m), int(d.engine_redline_rpm), "EV 1-Spd" if d.electric_motor else str(d.forward_gear_ratios.size()) + "-Spd"
		]
	if _garage_compare_label != null:
		_garage_compare_label.text = "Stock -> Tuned (%s)\nTorque: %d Nm -> %d Nm  |  Brake Force: %.0f -> %.0f  |  Tire Grip: %.2f -> %.2f" % [
			d.display_name,
			int(d.peak_torque_nm), int(d.peak_torque_nm * power_m),
			d.service_brake_force, d.service_brake_force * brake_m,
			d.tire_friction_slip, d.tire_friction_slip * grip_m
		]
