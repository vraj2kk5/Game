extends SceneTree
## Synthetic flat track and four-wheel fixture. No visual asset quality claims.

var failures: Array[String] = []
var count := 0

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var input_manager: Node = load("res://scripts/core/InputManager.gd").new()
	root.add_child(input_manager)
	var track := StaticBody3D.new()
	var track_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200.0, 1.0, 2000.0)
	track_shape.shape = box
	track.add_child(track_shape)
	track.position.y = -0.5
	root.add_child(track)
	var def := VehicleDefinition.new()
	def.identifier = &"physics_fixture"
	def.model_prefix = &"fixture"
	var model := Node3D.new()
	model.name = "fixture"
	for corner in ["front_left", "front_right", "rear_left", "rear_right"]:
		var x := -0.75 if corner.ends_with("left") else 0.75
		var z := -1.25 if corner.begins_with("front") else 1.25
		var parent := model
		if corner.begins_with("front"):
			var pivot := Node3D.new()
			pivot.name = "fixture_wheel_" + corner + "_steer"
			pivot.position = Vector3(x, 0.34, z)
			model.add_child(pivot)
			pivot.owner = model
			parent = pivot
		var mesh_node := Node3D.new()
		mesh_node.name = "fixture_wheel_" + corner
		if parent == model:
			mesh_node.position = Vector3(x, 0.34, z)
		parent.add_child(mesh_node)
		mesh_node.owner = model
	for label in ["fixture_steering", "fixture_needle_speed"]:
		var marker := Node3D.new()
		marker.name = label
		model.add_child(marker)
		marker.owner = model
	var packed := PackedScene.new()
	packed.pack(model)
	model.free()
	def.exterior_scene = packed
	var vehicle := VehicleController.new()
	root.add_child(vehicle)
	vehicle.position.y = 0.5
	vehicle.build(null, def)
	_check(vehicle.initialized and vehicle._vehicle_wheels.size() == 4, "Controller built four wheels")
	for i in range(120):
		await physics_frame
	var contacts := 0
	for wheel in vehicle._vehicle_wheels:
		if wheel.is_in_contact():
			contacts += 1
	_check(contacts == 4, "Four settled wheel contacts")
	vehicle.cruise_rpm = def.engine_idle_rpm
	_check(vehicle._calculate_engine_force(1.0, false) < 0.0, "Forward torque sign")
	_check(vehicle._calculate_engine_force(1.0, true) > 0.0, "Reverse torque sign")
	vehicle._final_drive_multiplier = 1.2
	_check(is_equal_approx(vehicle._total_drive_ratio(false), def.forward_gear_ratios[0] * def.final_drive_ratio * 1.2), "Tuned ratio used for RPM and torque")
	vehicle._final_drive_multiplier = 1.0
	vehicle.cruise_rpm = def.engine_redline_rpm
	_check(is_zero_approx(vehicle._calculate_engine_force(1.0, false)), "Controller cuts torque at redline")
	vehicle.cruise_rpm = def.engine_idle_rpm
	vehicle.fuel_level = 0.0
	_check(is_zero_approx(vehicle._calculate_engine_force(1.0, false)), "Empty tank cuts torque")
	vehicle.fuel_level = 1.0
	Input.action_press("accelerate")
	for i in range(120):
		await physics_frame
	Input.action_release("accelerate")
	var initial_speed := vehicle.speed_mps()
	print("FIXTURE_ACCEL_SPEED_MPS=%.3f" % initial_speed)
	_check(initial_speed > 2.0, "Vehicle accelerates on flat track")
	_check(vehicle.linear_velocity.dot(-vehicle.global_transform.basis.z) > 0.0, "Vehicle moves forward")
	Input.action_press("brake")
	for i in range(120):
		await physics_frame
	Input.action_release("brake")
	print("FIXTURE_BRAKED_SPEED_MPS=%.3f" % vehicle.speed_mps())
	_check(vehicle.speed_mps() < initial_speed, "Service brakes reduce speed")
	Input.action_press("handbrake")
	for i in range(5):
		await physics_frame
	_check(is_zero_approx(vehicle.brake), "Handbrake leaves service brake off")
	for wheel in vehicle._vehicle_wheels:
		_check(is_equal_approx(wheel.brake, 0.0 if wheel.use_as_steering else def.handbrake_force), "Handbrake applies only to rear, without accumulating")
	Input.action_release("handbrake")
	for i in range(5):
		await physics_frame
	for wheel in vehicle._vehicle_wheels:
		_check(is_zero_approx(wheel.brake), "Brake pressure resets")
	# Direction interlock and loaded reverse drive on the same fixture.
	vehicle.linear_velocity = -vehicle.global_transform.basis.z * 8.0
	Input.action_press("reverse")
	for i in range(2):
		await physics_frame
	_check(is_zero_approx(vehicle.engine_force), "Forward-to-reverse interlock cuts engine torque")
	for i in range(360):
		await physics_frame
		if vehicle.linear_velocity.dot(-vehicle.global_transform.basis.z) < -2.0:
			break
	_check(vehicle.linear_velocity.dot(-vehicle.global_transform.basis.z) < -2.0, "Reverse engages after deceleration")
	Input.action_release("reverse")
	vehicle.reset_to_route()
	vehicle.automatic_transmission = false
	vehicle.driving_profile = VehicleController.DrivingProfile.HARDCORE
	Input.action_press("clutch")
	for i in range(60):
		await physics_frame
	_check(vehicle.ignition_on, "Manual clutch prevents standstill stall")
	Input.action_release("clutch")
	for i in range(60):
		await physics_frame
	_check(not vehicle.ignition_on, "Simulation profile stalls when stationary in gear with clutch released")
	vehicle.driving_profile = VehicleController.DrivingProfile.REALISTIC
	vehicle.toggle_ignition()
	vehicle.definition.electric_motor = true
	vehicle.definition.forward_gear_ratios = PackedFloat32Array([8.5])
	vehicle.definition.final_drive_ratio = 1.0
	vehicle.definition.reverse_gear_ratio = 3.0
	_check(is_equal_approx(vehicle._total_drive_ratio(true), vehicle._total_drive_ratio(false)), "EV uses same reduction ratio in both directions")
	vehicle.automatic_transmission = true
	vehicle.reset_to_route()
	vehicle.fuel_level = 0.5
	vehicle.recovered_energy_kwh = 0.0
	for i in range(90):
		await physics_frame
	vehicle.linear_velocity = -vehicle.global_basis.z * 16.0
	var before_charge := vehicle.fuel_level
	for i in range(100):
		await physics_frame
	_check(vehicle.recovered_energy_kwh > 0.0, "EV coasting recovers braking work")
	_check(vehicle.fuel_level > before_charge and vehicle.fuel_level <= 1.0, "EV battery gains bounded net charge while coasting")
	vehicle.queue_free()
	await process_frame
	if failures.is_empty():
		print("POWERTRAIN_INTEGRATION_PASS: %d checks" % count)
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)

func _check(condition: bool, description: String) -> void:
	count += 1
	if not condition:
		failures.append(description)
