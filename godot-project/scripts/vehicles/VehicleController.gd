extends VehicleBody3D

var model: Node3D
var cruise_rpm := 850.0
var max_rpm := 7200.0
var gear_ratios := [3.8, 2.5, 1.8, 1.35, 1.05, 0.82]
var gear := 1
var initialized := false

func build() -> void:
	mass = 1450.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.15, 0)
	collision_layer = 1
	collision_mask = 1

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.9, 0.55, 4.6)
	shape.shape = box
	shape.position.y = 0.45
	add_child(shape)

	model = load_vehicle("res://assets/vehicles/sports_uncompressed.glb")
	model.scale = Vector3.ONE
	model.position = Vector3(0, -0.05, 0)
	add_child(model)

	var wheel_positions := [
		Vector3(-0.95, 0.15, -1.45),
		Vector3(0.95, 0.15, -1.45),
		Vector3(-0.95, 0.15, 1.45),
		Vector3(0.95, 0.15, 1.45)
	]
	for i in range(4):
		var wheel := VehicleWheel3D.new()
		wheel.position = wheel_positions[i]
		wheel.wheel_radius = 0.34
		wheel.wheel_rest_length = 0.20
		wheel.suspension_stiffness = 52.0
		wheel.suspension_travel = 0.16
		wheel.damping_compression = 1.8
		wheel.damping_relaxation = 2.2
		wheel.use_as_traction = i >= 2
		wheel.use_as_steering = i < 2
		add_child(wheel)
	initialized = true

func load_vehicle(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		push_error("Required vehicle asset missing: " + path)
		return Node3D.new()
	var resource := load(path)
	if not resource is PackedScene:
		push_error("Vehicle asset is not an imported PackedScene: " + path)
		return Node3D.new()
	var instance := (resource as PackedScene).instantiate()
	if not instance is Node3D:
		push_error("Vehicle asset root is not Node3D: " + path)
		return Node3D.new()
	return instance

func speed_mps() -> float:
	return absf(linear_velocity.length())

func speed_kmh() -> float:
	return speed_mps() * 3.6

func _physics_process(delta: float) -> void:
	if not initialized:
		return
	var throttle := Input.get_action_strength("accelerate")
	var brake := Input.get_action_strength("brake")
	var reverse := Input.get_action_strength("reverse")
	var steer_input := Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right")
	var speed_ratio := clampf(speed_mps() / 55.0, 0.0, 1.0)
	var smoothed_steer := steer_input * lerpf(0.42, 0.18, speed_ratio)

	engine_force = throttle * 5200.0 - reverse * 2600.0
	if brake > 0.0:
		engine_force = 0.0
		self.brake = brake * 90.0
	else:
		self.brake = 0.0

	for child in get_children():
		if child is VehicleWheel3D:
			var wheel := child as VehicleWheel3D
			if wheel.use_as_steering:
				wheel.steering = move_toward(wheel.steering, smoothed_steer, delta * 1.8)

	var wheel_rpm := speed_mps() / (2.0 * PI * 0.34) * 60.0
	cruise_rpm = clampf(wheel_rpm * gear_ratios[clamp(gear - 1, 0, gear_ratios.size() - 1)] * 3.15, 850.0, max_rpm)
