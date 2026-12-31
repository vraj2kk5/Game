extends CanvasLayer

var vehicle
var label: Label

func bind(target: VehicleBody3D) -> void:
	vehicle = target
	label = Label.new()
	label.position = Vector2(24, 24)
	label.add_theme_font_size_override("font_size", 24)
	add_child(label)

func _process(_delta: float) -> void:
	if vehicle == null:
		return
	if label == null:
		return
	var speed_text: float = vehicle.speed_kmh()
	var transmission_mode := "AUTO" if vehicle.automatic_transmission else "MANUAL"
	label.text = "APEX HORIZON  |  %0.0f km/h  |  RPM %0.0f  |  Gear %d  |  %s" % [
		speed_text,
		vehicle.cruise_rpm,
		vehicle.gear,
		transmission_mode
	]
