extends CanvasLayer

signal photo_fov_changed(fov: float)
signal photo_exposure_changed(exp_val: float)
signal photo_time_changed(hours: float)
signal photo_weather_selected(w: int)
signal photo_capture_requested
signal photo_exit_requested

var vehicle: VehicleController
var nav_map: Control
var mode_controller: Node
var _panel: PanelContainer
var _title: Label
var _speed_lbl: Label
var _limit_badge: Label
var _telemetry: Label
var _rpm_bar: ProgressBar
var _fuel_bar: ProgressBar
var _condition_label: Label
var _indicators_label: Label
var _damage_label: Label
var _mode_banner: Label
var _status: Label
var _performance_label: Label
var _performance_visible := false
var _performance_elapsed := 0.0
var _performance_frames := 0
var _performance_worst_frame_s := 0.0
var _fps_history: PackedFloat32Array = PackedFloat32Array()
var _hud_mode := 0 # 0 = Full Simulation, 1 = Minimal, 2 = Hidden
var _game_mode := "Unlimited Free Roam"
var _nearby_station_prompt := ""
var units_imperial := false
var camera_name := "Chase"

# Windshield rain droplet layer
var _rain_overlay: Control
var _droplets: Array[Dictionary] = []

# Photo mode studio overlay
var _photo_panel: PanelContainer
var _photo_fov_slider: HSlider
var _photo_exp_slider: HSlider
var _photo_time_slider: HSlider
var _photo_active := false

func bind(target: VehicleController) -> void:
	vehicle = target
	if _panel == null:
		_build_hud()
	if nav_map != null:
		nav_map.set_vehicle(target)
	if mode_controller != null:
		mode_controller.set_vehicle(target)

func setup_navigation(world_builder: WorldBuilder) -> void:
	if _panel == null:
		_build_hud()
	if nav_map == null:
		var nav_script := preload("res://scripts/ui/NavigationMap.gd")
		nav_map = nav_script.new()
		nav_map.name = "NavigationMap"
		add_child(nav_map)
		nav_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	nav_map.setup(world_builder, vehicle)

func set_mode_controller(ctrl: Node) -> void:
	mode_controller = ctrl

func set_game_mode(mode_name: String) -> void:
	_game_mode = mode_name

func set_station_prompt(msg: String) -> void:
	_nearby_station_prompt = msg

func set_units(imperial: bool) -> void:
	units_imperial = imperial

func set_camera_label(cam: String) -> void:
	camera_name = cam

func open_photo_mode(open: bool, cur_hours: float = 9.5, cur_exposure: float = 0.92, cur_fov: float = 62.0) -> void:
	_photo_active = open
	if _photo_panel != null:
		_photo_panel.visible = open
		if open:
			_photo_time_slider.set_value_no_signal(cur_hours)
			_photo_exp_slider.set_value_no_signal(cur_exposure)
			_photo_fov_slider.set_value_no_signal(cur_fov)
	if _panel != null:
		_panel.visible = (not open) and (_hud_mode != 2)
	if nav_map != null:
		nav_map.visible = (not open) and (_hud_mode != 2)

func set_hud_visible_for_capture(vis: bool) -> void:
	if _photo_panel != null and _photo_active:
		_photo_panel.visible = vis
	if _panel != null and not _photo_active:
		_panel.visible = vis and (_hud_mode != 2)
	if nav_map != null and not _photo_active:
		nav_map.visible = vis and (_hud_mode != 2)

func _build_hud() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rain_overlay = Control.new()
	_rain_overlay.name = "WindshieldRainOverlay"
	_rain_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rain_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rain_overlay.draw.connect(_draw_windshield_rain)
	add_child(_rain_overlay)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4041
	for _i in range(42):
		_droplets.append({
			"nx": rng.randf(),
			"ny": rng.randf(),
			"r": rng.randf_range(2.2, 5.5),
			"spd": rng.randf_range(0.08, 0.24),
		})

	_panel = PanelContainer.new()
	_panel.position = Vector2(22, 22)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.025, 0.04, 0.06, 0.88)
	panel_style.border_color = Color(0.20, 0.74, 0.86, 0.85)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(8)
	panel_style.content_margin_left = 14.0
	panel_style.content_margin_right = 14.0
	panel_style.content_margin_top = 10.0
	panel_style.content_margin_bottom = 10.0
	_panel.add_theme_stylebox_override("panel", panel_style)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 4)
	_panel.add_child(layout)

	var top_r := HBoxContainer.new()
	top_r.add_theme_constant_override("separation", 10)
	layout.add_child(top_r)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 17)
	_title.add_theme_color_override("font_color", Color(0.44, 0.88, 0.96))
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_r.add_child(_title)

	_limit_badge = Label.new()
	_limit_badge.add_theme_font_size_override("font_size", 13)
	top_r.add_child(_limit_badge)

	var digi_r := HBoxContainer.new()
	digi_r.add_theme_constant_override("separation", 12)
	layout.add_child(digi_r)
	_speed_lbl = Label.new()
	_speed_lbl.add_theme_font_size_override("font_size", 24)
	_speed_lbl.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	digi_r.add_child(_speed_lbl)
	_telemetry = Label.new()
	_telemetry.add_theme_font_size_override("font_size", 14)
	_telemetry.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	digi_r.add_child(_telemetry)

	var bars_r := HBoxContainer.new()
	bars_r.add_theme_constant_override("separation", 8)
	layout.add_child(bars_r)
	_rpm_bar = ProgressBar.new()
	_rpm_bar.custom_minimum_size = Vector2(180, 12)
	_rpm_bar.show_percentage = false
	bars_r.add_child(_rpm_bar)
	_fuel_bar = ProgressBar.new()
	_fuel_bar.custom_minimum_size = Vector2(150, 12)
	_fuel_bar.show_percentage = false
	bars_r.add_child(_fuel_bar)

	_condition_label = Label.new()
	_condition_label.add_theme_font_size_override("font_size", 12)
	_condition_label.add_theme_color_override("font_color", Color(0.76, 0.88, 0.92))
	layout.add_child(_condition_label)

	_indicators_label = Label.new()
	_indicators_label.add_theme_font_size_override("font_size", 12)
	_indicators_label.add_theme_color_override("font_color", Color(0.94, 0.84, 0.42))
	layout.add_child(_indicators_label)

	_damage_label = Label.new()
	_damage_label.add_theme_font_size_override("font_size", 12)
	_damage_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.33))
	_damage_label.visible = false
	layout.add_child(_damage_label)

	_mode_banner = Label.new()
	_mode_banner.add_theme_font_size_override("font_size", 13)
	_mode_banner.add_theme_color_override("font_color", Color(0.55, 0.94, 0.72))
	layout.add_child(_mode_banner)

	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 11)
	_status.add_theme_color_override("font_color", Color(0.70, 0.78, 0.82))
	layout.add_child(_status)

	_performance_label = Label.new()
	_performance_label.add_theme_font_size_override("font_size", 13)
	_performance_label.add_theme_color_override("font_color", Color(0.82, 0.9, 0.84))
	_performance_label.visible = false
	layout.add_child(_performance_label)
	add_child(_panel)

	_build_photo_panel()

func _build_photo_panel() -> void:
	_photo_panel = PanelContainer.new()
	_photo_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_photo_panel.offset_top = -125
	_photo_panel.offset_left = 40
	_photo_panel.offset_right = -40
	_photo_panel.offset_bottom = -16
	_photo_panel.visible = false
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.025, 0.04, 0.065, 0.90)
	ps.border_color = Color(0.24, 0.76, 0.90, 0.8)
	ps.set_border_width_all(1)
	ps.set_corner_radius_all(8)
	ps.content_margin_left = 16.0
	ps.content_margin_right = 16.0
	ps.content_margin_top = 10.0
	ps.content_margin_bottom = 10.0
	_photo_panel.add_theme_stylebox_override("panel", ps)
	add_child(_photo_panel)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	_photo_panel.add_child(pv)

	var hdr := HBoxContainer.new()
	pv.add_child(hdr)
	var ph_title := Label.new()
	ph_title.text = "PHOTO MODE  (WASD Move | Q/E Up/Down | Right-Drag Orbit | Wheel Zoom)"
	ph_title.add_theme_font_size_override("font_size", 13)
	ph_title.add_theme_color_override("font_color", Color(0.45, 0.92, 1.0))
	ph_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(ph_title)

	var snap_btn := Button.new()
	snap_btn.text = "Capture Screenshot"
	snap_btn.pressed.connect(func() -> void: photo_capture_requested.emit())
	hdr.add_child(snap_btn)

	var exit_btn := Button.new()
	exit_btn.text = "Exit Photo Mode (F4)"
	exit_btn.pressed.connect(func() -> void: photo_exit_requested.emit())
	hdr.add_child(exit_btn)

	var ctrl_r := HBoxContainer.new()
	ctrl_r.add_theme_constant_override("separation", 14)
	pv.add_child(ctrl_r)

	var fov_l := Label.new()
	fov_l.text = "FOV"
	ctrl_r.add_child(fov_l)
	_photo_fov_slider = HSlider.new()
	_photo_fov_slider.min_value = 24.0
	_photo_fov_slider.max_value = 95.0
	_photo_fov_slider.value = 62.0
	_photo_fov_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_photo_fov_slider.value_changed.connect(func(v: float) -> void: photo_fov_changed.emit(v))
	ctrl_r.add_child(_photo_fov_slider)

	var exp_l := Label.new()
	exp_l.text = "Exposure"
	ctrl_r.add_child(exp_l)
	_photo_exp_slider = HSlider.new()
	_photo_exp_slider.min_value = 0.40
	_photo_exp_slider.max_value = 1.80
	_photo_exp_slider.step = 0.05
	_photo_exp_slider.value = 0.92
	_photo_exp_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_photo_exp_slider.value_changed.connect(func(v: float) -> void: photo_exposure_changed.emit(v))
	ctrl_r.add_child(_photo_exp_slider)

	var tim_l := Label.new()
	tim_l.text = "Time (h)"
	ctrl_r.add_child(tim_l)
	_photo_time_slider = HSlider.new()
	_photo_time_slider.min_value = 0.0
	_photo_time_slider.max_value = 23.9
	_photo_time_slider.step = 0.2
	_photo_time_slider.value = 9.5
	_photo_time_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_photo_time_slider.value_changed.connect(func(v: float) -> void: photo_time_changed.emit(v))
	ctrl_r.add_child(_photo_time_slider)

	for wcfg in [["Clear", 0], ["Rain", 3], ["Storm", 4], ["Fog", 5]]:
		var wb := Button.new()
		wb.text = wcfg[0]
		var wv: int = wcfg[1]
		wb.pressed.connect(func() -> void: photo_weather_selected.emit(wv))
		ctrl_r.add_child(wb)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_H:
		if _photo_active and _photo_panel != null:
			_photo_panel.visible = not _photo_panel.visible
			return
		_hud_mode = (_hud_mode + 1) % 3
		if _panel != null:
			_panel.visible = _hud_mode != 2
		if nav_map != null:
			nav_map.visible = _hud_mode != 2
		var full := _hud_mode == 0
		if _status != null: _status.visible = full
		if _condition_label != null: _condition_label.visible = full
		if _indicators_label != null: _indicators_label.visible = full
		if _damage_label != null: _damage_label.visible = full and not _damage_label.text.is_empty()
		if _rpm_bar != null: _rpm_bar.visible = full
		if _fuel_bar != null: _fuel_bar.visible = full

func _draw_windshield_rain() -> void:
	if vehicle == null or camera_name != "Cockpit" or vehicle._surface_wetness < 0.35 or _photo_active:
		return
	var sz := _rain_overlay.size
	var col := Color(0.75, 0.86, 0.96, 0.28 * vehicle._surface_wetness)
	for drop in _droplets:
		var pt := Vector2(float(drop["nx"]) * sz.x, float(drop["ny"]) * sz.y)
		if vehicle.wipers_on and absf(sin(vehicle._wiper_phase)) > 0.35 and pt.y > sz.y * 0.42:
			continue
		var r: float = float(drop["r"])
		_rain_overlay.draw_circle(pt, r, col)
		_rain_overlay.draw_line(pt, pt + Vector2(-1.5, 8.0), col, 1.2)

func _process(delta: float) -> void:
	if vehicle == null or _panel == null or vehicle.definition == null:
		return
	if _rain_overlay != null:
		if camera_name == "Cockpit" and vehicle._surface_wetness >= 0.35:
			for drop in _droplets:
				drop["ny"] = fmod(float(drop["ny"]) + float(drop["spd"]) * delta, 1.0)
		_rain_overlay.queue_redraw()

	if OS.has_feature("debug") and Input.is_action_just_pressed("toggle_performance"):
		_performance_visible = not _performance_visible
		_performance_label.visible = _performance_visible
		_performance_elapsed = 0.0
		_performance_frames = 0
		_performance_worst_frame_s = 0.0
		_fps_history.clear()
	if _performance_visible:
		_update_performance_overlay(delta)

	var spd_kmh := vehicle.speed_kmh()
	var spd_disp := spd_kmh * 0.621371 if units_imperial else spd_kmh
	var spd_unit := "MPH" if units_imperial else "KM/H"
	var dist_disp := vehicle.trip_km * 0.621371 if units_imperial else vehicle.trip_km
	var odo_disp := vehicle.odometer_km * 0.621371 if units_imperial else vehicle.odometer_km
	var dist_unit := "mi" if units_imperial else "km"

	var limit_kmh: int = int(mode_controller.get_current_speed_limit_kmh()) if mode_controller != null else 80
	var limit_disp := int(round(limit_kmh * (0.621371 if units_imperial else 1.0)))
	var fuel_word := "BAT" if vehicle.definition.electric_motor else "FUEL"
	var fuel_pct := int(round(vehicle.fuel_level * 100.0))

	_title.text = "APEX HORIZON  /  %s  (%s)" % [vehicle.definition.display_name.to_upper(), camera_name.to_upper()]
	_limit_badge.text = "LIMIT %d %s" % [limit_disp, spd_unit]
	_limit_badge.modulate = Color(1.0, 0.35, 0.25) if spd_kmh > float(limit_kmh) + 8.0 else Color(0.68, 0.92, 0.78)

	_speed_lbl.text = "%03.0f %s" % [spd_disp, spd_unit]
	_telemetry.text = "GEAR %s (%s)  |  %04.0f RPM  |  %s %d%%" % [
		vehicle.get_gear_display(), vehicle.get_transmission_mode(),
		vehicle.cruise_rpm, fuel_word, fuel_pct
	]
	_rpm_bar.max_value = maxf(vehicle.definition.engine_redline_rpm, 1000.0)
	_rpm_bar.value = vehicle.cruise_rpm
	_fuel_bar.value = fuel_pct

	var hp_pct := int(round(vehicle.vehicle_health * 100.0))
	var tire_pct := int(round((1.0 - vehicle.tire_wear) * 100.0))
	var brake_pct := int(round((1.0 - vehicle.brake_wear) * 100.0))
	_condition_label.text = "TRIP %.1f %s (ODO %.1f)  |  TEMP %.0fC  |  HP %d%%  TIRES %d%%  BRAKES %d%%" % [
		dist_disp, dist_unit, odo_disp, vehicle.engine_temp_c, hp_pct, tire_pct, brake_pct
	]

	var ind_l := "<<" if (vehicle._indicator_side == -1 or vehicle.hazard_lights_on) else "--"
	var ind_r := ">>" if (vehicle._indicator_side == 1 or vehicle.hazard_lights_on) else "--"
	var warns := []
	if not vehicle.ignition_on: warns.append("ENG OFF")
	if fuel_pct < 20: warns.append("LOW " + fuel_word)
	if hp_pct < 60: warns.append("MECH DMG")
	var damage_summary := vehicle.get_damage_summary()
	_damage_label.text = "DAMAGE  " + damage_summary if not damage_summary.is_empty() else ""
	_damage_label.visible = _hud_mode == 0 and not damage_summary.is_empty()
	if tire_pct < 40: warns.append("WORN TIRES")
	if vehicle.engine_temp_c > 98.0: warns.append("HIGH TEMP")
	if vehicle.cruise_control_active: warns.append("CRUISE %d" % int(vehicle.cruise_target_kmh))
	if vehicle.speed_limiter_active: warns.append("LIM %d" % int(vehicle.speed_limiter_kmh))
	if vehicle.parking_brake_on: warns.append("PARK BRK")
	if vehicle.hazard_lights_on: warns.append("HAZARD")
	if vehicle.regeneration_active: warns.append("REGEN")
	if vehicle.abs_active: warns.append("ABS")
	if vehicle.tcs_active: warns.append("TCS")
	if vehicle.esc_active: warns.append("ESC")
	var warn_str := "  |  " + ", ".join(warns) if not warns.is_empty() else ""
	_indicators_label.text = "[Q]%s [E]%s  LIGHTS:%s  WIPERS:%s  %s%s" % [
		ind_l, ind_r,
		("HIGH" if vehicle.high_beam_on else "LOW") if vehicle.headlights_on else "OFF",
		vehicle.get_wiper_mode_name(),
		vehicle.get_surface_name(),
		warn_str
	]

	var mode_str: String = String(mode_controller.get_status_text()) if mode_controller != null else ("MODE: " + _game_mode.to_upper())
	if not _nearby_station_prompt.is_empty():
		mode_str += "  |  " + _nearby_station_prompt
	_mode_banner.text = mode_str

	var dbg_hints := "  [F3] PERF  [F12] SHOT" if OS.has_feature("debug") else ""
	_status.text = "[ESC] MENU  [M] MAP  [C] CAM  [F4] PHOTO  [H] HUD  [U] CRUISE  [Z] LIMIT  [X] HAZARD  [J] PARK  [Y/O] ENV%s" % dbg_hints

func _update_performance_overlay(delta: float) -> void:
	_performance_elapsed += delta
	_performance_frames += 1
	_performance_worst_frame_s = maxf(_performance_worst_frame_s, delta)
	_fps_history.append(1.0 / maxf(delta, 0.0001))
	var average_fps := float(_performance_frames) / maxf(_performance_elapsed, 0.000001)
	var minimum_fps := 1.0 / maxf(_performance_worst_frame_s, 0.000001)
	var average_frame_ms := _performance_elapsed * 1000.0 / float(_performance_frames)
	var worst_frame_ms := _performance_worst_frame_s * 1000.0
	var draw_calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var video_memory_bytes := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
	var video_memory_text := "%.1f MiB" % (video_memory_bytes / 1048576.0) if video_memory_bytes > 0.0 else "unavailable"
	_performance_label.text = "DEBUG PERFORMANCE\nFPS avg/min: %.1f / %.1f  |  Frame ms: %.2f / %.2f\nDraw calls / VRAM: %d / %s" % [
		average_fps, minimum_fps, average_frame_ms, worst_frame_ms, draw_calls, video_memory_text
	]
