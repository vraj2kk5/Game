extends CanvasLayer

var vehicle: VehicleBody3D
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
	label.text = "APEX HORIZON  |  %0.0f km/h  |  RPM %0.0f  |  Gear %d" % [
		speed_text,
		vehicle.cruise_rpm,
		vehicle.gear
	]
