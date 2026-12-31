extends CanvasLayer

var vehicle: VehicleController
var nav_map: Control
var _panel: PanelContainer
var _title: Label
var _telemetry: Label
var _indicators_label: Label
var _mode_banner: Label
var _status: Label
var _performance_label: Label
var _performance_visible := false
var _performance_elapsed := 0.0
var _performance_frames := 0
var _performance_worst_frame_s := 0.0
var _fps_history: PackedFloat32Array = PackedFloat32Array()
var _hud_mode := 0 # 0 = Detailed, 1 = Minimal, 2 = Hidden
var _game_mode := "Free Roam"
var _mode_timer := 0.0
var _best_trial_s := 0.0
var _nearby_station_prompt := ""

func bind(target: VehicleController) -> void:
	vehicle = target
	if _panel == null:
		_build_hud()
	if nav_map != null:
		nav_map.set_vehicle(target)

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

func set_game_mode(mode_name: String) -> void:
	_game_mode = mode_name
	_mode_timer = 0.0

func set_station_prompt(msg: String) -> void:
	_nearby_station_prompt = msg

func _build_hud() -> void:
	_panel = PanelContainer.new()
	_panel.position = Vector2(24, 24)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.025, 0.04, 0.055, 0.88)
	panel_style.border_color = Color(0.2, 0.72, 0.83, 0.9)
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
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 20)
	_title.add_theme_color_override("font_color", Color(0.44, 0.88, 0.94))
	layout.add_child(_title)
	_telemetry = Label.new()
	_telemetry.add_theme_font_size_override("font_size", 17)
	layout.add_child(_telemetry)
	_indicators_label = Label.new()
	_indicators_label.add_theme_font_size_override("font_size", 13)
	_indicators_label.add_theme_color_override("font_color", Color(0.92, 0.84, 0.42))
	layout.add_child(_indicators_label)
	_mode_banner = Label.new()
	_mode_banner.add_theme_font_size_override("font_size", 13)
	_mode_banner.add_theme_color_override("font_color", Color(0.55, 0.94, 0.72))
	layout.add_child(_mode_banner)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 12)
	_status.add_theme_color_override("font_color", Color(0.72, 0.8, 0.83))
	layout.add_child(_status)
	_performance_label = Label.new()
	_performance_label.add_theme_font_size_override("font_size", 13)
	_performance_label.add_theme_color_override("font_color", Color(0.82, 0.9, 0.84))
	_performance_label.visible = false
	layout.add_child(_performance_label)
	add_child(_panel)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_H:
		_hud_mode = (_hud_mode + 1) % 3
		if _panel != null:
			_panel.visible = _hud_mode != 2
		if nav_map != null:
			nav_map.visible = _hud_mode != 2
		if _status != null:
			_status.visible = _hud_mode == 0

func _process(delta: float) -> void:
	if vehicle == null or _panel == null or vehicle.definition == null:
		return
	if _game_mode == "Time Trial" and vehicle.speed_mps() > 1.0:
		_mode_timer += delta
	if OS.has_feature("debug") and Input.is_action_just_pressed("toggle_performance"):
		_performance_visible = not _performance_visible
		_performance_label.visible = _performance_visible
		_performance_elapsed = 0.0
		_performance_frames = 0
		_performance_worst_frame_s = 0.0
		_fps_history.clear()
	if _performance_visible:
		_update_performance_overlay(delta)

	var fuel_word := "BAT" if vehicle.definition.electric_motor else "FUEL"
	var fuel_pct := int(round(vehicle.fuel_level * 100.0))
	_title.text = "APEX HORIZON  /  " + vehicle.definition.display_name.to_upper()
	_telemetry.text = "%03.0f km/h   %04.0f RPM   %s   %s   |  %s %d%%  |  %.1f km" % [
		vehicle.speed_kmh(),
		vehicle.cruise_rpm,
		vehicle.get_gear_display(),
		vehicle.get_transmission_mode(),
		fuel_word,
		fuel_pct,
		vehicle.trip_km
	]
	var ind_l := "<==" if vehicle._indicator_side == -1 else "---"
	var ind_r := "==>" if vehicle._indicator_side == 1 else "---"
	var warns := []
	if fuel_pct < 20:
		warns.append("LOW " + fuel_word)
	if vehicle.engine_temp_c > 98.0:
		warns.append("HIGH TEMP")
	if vehicle.abs_active:
		warns.append("ABS")
	if vehicle.tcs_active:
		warns.append("TCS")
	if vehicle.esc_active:
		warns.append("ESC")
	var warn_str := "  ! " + ", ".join(warns) if not warns.is_empty() else ""
	_indicators_label.text = "[Q] %s  [E] %s   LIGHTS: %s   WIPERS: %s   SURF: %s%s" % [
		ind_l, ind_r,
		"ON" if vehicle.headlights_on else "OFF",
		"ON" if (vehicle.wipers_on or vehicle.is_road_wet()) else "OFF",
		vehicle.get_surface_name(),
		warn_str
	]
	var mode_extra := "  (Best: %.1fs)" % _best_trial_s if _best_trial_s > 0.0 and _game_mode == "Time Trial" else ""
	if _game_mode == "Time Trial":
		mode_extra = "  |  Split: %.1fs%s" % [_mode_timer, mode_extra]
	if not _nearby_station_prompt.is_empty():
		mode_extra += "  |  " + _nearby_station_prompt
	_mode_banner.text = "MODE: %s%s" % [_game_mode.to_upper(), mode_extra]

	var capture_hint := "  [F12] SCREENSHOT" if OS.has_feature("debug") else ""
	var performance_hint := "  [F3] PERF" if OS.has_feature("debug") else ""
	_status.text = "[ESC] MENU  [M] MAP  [C] CAMERA  [V] VEHICLE  [H] HUD  [P] WIPERS  [K] DOORS  [Y] LIGHTING  [O] WET%s%s" % [
		capture_hint,
		performance_hint
	]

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
	_performance_label.text = "DEBUG PERFORMANCE  /  since F3 reset\nFPS avg / min observed: %.1f / %.1f\nFrame ms avg / worst: %.2f / %.2f\nDraw calls / VRAM: %d / %s" % [
		average_fps,
		minimum_fps,
		average_frame_ms,
		worst_frame_ms,
		draw_calls,
		video_memory_text
	]
