extends CanvasLayer

var vehicle: VehicleController
var _panel: PanelContainer
var _title: Label
var _telemetry: Label
var _status: Label

func bind(target: VehicleController) -> void:
	vehicle = target
	if _panel == null:
		_build_hud()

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
	layout.add_theme_constant_override("separation", 5)
	_panel.add_child(layout)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 20)
	_title.add_theme_color_override("font_color", Color(0.44, 0.88, 0.94))
	layout.add_child(_title)
	_telemetry = Label.new()
	_telemetry.add_theme_font_size_override("font_size", 17)
	layout.add_child(_telemetry)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 13)
	_status.add_theme_color_override("font_color", Color(0.72, 0.8, 0.83))
	layout.add_child(_status)
	add_child(_panel)

func _process(_delta: float) -> void:
	if vehicle == null or _panel == null or vehicle.definition == null:
		return
	_title.text = "APEX HORIZON  /  " + vehicle.definition.display_name.to_upper()
	_telemetry.text = "%03.0f km/h     %04.0f RPM     %s     %s" % [
		vehicle.speed_kmh(),
		vehicle.cruise_rpm,
		vehicle.get_gear_display(),
		vehicle.get_transmission_mode()
	]
	var capture_hint := "  [F12] SCREENSHOT" if OS.has_feature("debug") else ""
	_status.text = "IGNITION %s   HEADLIGHTS %s   ROAD %s   [C] CAMERA  [V] VEHICLE  [Y] LIGHTING  [O] WET ROAD%s  [BACKSPACE] RESET" % [
		"ON" if vehicle.ignition_on else "OFF",
		"ON" if vehicle.headlights_on else "OFF",
		"WET" if vehicle.is_road_wet() else "DRY",
		capture_hint
	]
