extends VehicleBody3D

var model: Node3D
var route_world
var cruise_rpm := 850.0
var max_rpm := 7200.0
var gear_ratios := [3.8, 2.5, 1.8, 1.35, 1.05, 0.82]
var gear := 1
var initialized := false
var ignition_on := true
var headlights_on := false
var automatic_transmission := true
var _throttle := 0.0
var _steering := 0.0
var _indicator_time := 0.0
var _indicator_side := 0
var _engine_phase := 0.0
var _engine_playback: AudioStreamGeneratorPlayback

func build(world_builder = null) -> void:
	route_world = world_builder
	mass = 1450.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, -0.24, 0.0)
	collision_layer = 1
	collision_mask = 1
	contact_monitor = true
	max_contacts_reported = 8
	linear_damp = 0.025
	angular_damp = 1.4

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.9, 0.55, 4.6)
	shape.shape = box
	shape.position.y = 0.48
	add_child(shape)

	model = load_vehicle("res://assets/vehicles/sports_uncompressed.glb")
	model.scale = Vector3.ONE
	model.position = Vector3(0.0, -0.04, 0.0)
	add_child(model)

	var wheel_positions := [
		Vector3(-0.91, 0.15, -1.42),
		Vector3(0.91, 0.15, -1.42),
		Vector3(-0.91, 0.15, 1.42),
		Vector3(0.91, 0.15, 1.42)
	]
	for i in range(4):
		var wheel := VehicleWheel3D.new()
		wheel.position = wheel_positions[i]
		wheel.wheel_radius = 0.34
		wheel.wheel_rest_length = 0.22
		wheel.suspension_stiffness = 42.0
		wheel.suspension_travel = 0.19
		wheel.damping_compression = 2.8
		wheel.damping_relaxation = 3.2
		wheel.wheel_friction_slip = 1.35 if i < 2 else 1.5
		wheel.use_as_traction = i >= 2
		wheel.use_as_steering = i < 2
		add_child(wheel)
	_add_vehicle_lights()
	_start_engine_audio()
	initialized = true

func _start_engine_audio() -> void:
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = 22050.0
	stream.buffer_length = 0.2
	var player := AudioStreamPlayer.new()
	player.name = "EngineAudio"
	player.stream = stream
	player.volume_db = -10.0
	add_child(player)
	player.play()
	_engine_playback = player.get_stream_playback() as AudioStreamGeneratorPlayback

func _add_vehicle_lights() -> void:
	for side in [-1.0, 1.0]:
		var headlight := SpotLight3D.new()
		headlight.name = "Headlight"
		headlight.position = Vector3(side * 0.63, 0.48, -2.18)
		headlight.rotation_degrees.x = -3.0
		headlight.spot_range = 68.0
		headlight.spot_angle = 28.0
		headlight.light_energy = 1.6
		headlight.light_color = Color(0.87, 0.92, 1.0)
		headlight.visible = headlights_on
		add_child(headlight)
		var brake_light := OmniLight3D.new()
		brake_light.name = "BrakeLight"
		brake_light.position = Vector3(side * 0.64, 0.54, 2.22)
		brake_light.omni_range = 4.0
		brake_light.light_energy = 0.0
		brake_light.light_color = Color(1.0, 0.025, 0.008)
		add_child(brake_light)
		var indicator := OmniLight3D.new()
		indicator.name = "IndicatorLeft" if side < 0.0 else "IndicatorRight"
		indicator.position = Vector3(side * 0.84, 0.48, 2.08)
		indicator.omni_range = 3.0
		indicator.light_energy = 0.0
		indicator.light_color = Color(1.0, 0.36, 0.04)
		add_child(indicator)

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
	return Vector3(linear_velocity.x, 0.0, linear_velocity.z).length()

func speed_kmh() -> float:
	return speed_mps() * 3.6

func _physics_process(delta: float) -> void:
	if not initialized:
		return
	if Input.is_action_just_pressed("transmission_mode"):
		automatic_transmission = not automatic_transmission
	if Input.is_action_just_pressed("shift_up"):
		gear = mini(gear + 1, gear_ratios.size())
	if Input.is_action_just_pressed("shift_down"):
		gear = maxi(gear - 1, 1)
	var throttle_input := Input.get_action_strength("accelerate") if ignition_on else 0.0
	var brake_input := Input.get_action_strength("brake")
	var reverse_input := Input.get_action_strength("reverse")
	var handbrake_input := Input.get_action_strength("handbrake")
	var steer_input := Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right")
	if reverse_input > 0.0:
		throttle_input = 0.0
	_throttle = move_toward(_throttle, throttle_input, delta * 2.4)
	var speed_ratio := clampf(speed_mps() / 55.0, 0.0, 1.0)
	var max_steer := lerpf(0.48, 0.14, speed_ratio)
	_steering = move_toward(_steering, steer_input * max_steer, delta * 2.0)

	for child in get_children():
		if child is VehicleWheel3D:
			var wheel := child as VehicleWheel3D
			if wheel.use_as_steering:
				wheel.steering = _steering

	var forward_speed := linear_velocity.dot(-global_transform.basis.z)
	if brake_input > 0.0:
		engine_force = 0.0
		self.brake = brake_input * 45.0
	elif reverse_input > 0.0 and forward_speed > 1.0:
		engine_force = 0.0
		self.brake = reverse_input * 45.0
	elif reverse_input > 0.0:
		engine_force = -reverse_input * 2600.0
		self.brake = 0.0
	else:
		engine_force = _throttle * 5600.0 * _current_gear_force_factor()
		self.brake = 0.0
	for child in get_children():
		if child is VehicleWheel3D and not child.use_as_steering:
			child.brake = handbrake_input * 32.0
	_update_transmission(delta)
	_update_vehicle_lights(delta, brake_input)
	if Input.is_action_just_pressed("ignition"):
		ignition_on = not ignition_on
	if Input.is_action_just_pressed("headlights"):
		headlights_on = not headlights_on

func _current_gear_force_factor() -> float:
	var index := clampi(gear - 1, 0, gear_ratios.size() - 1)
	return lerpf(1.0, 0.72, float(index) / float(gear_ratios.size() - 1))

func _update_transmission(delta: float) -> void:
	var wheel_rpm := speed_mps() / (2.0 * PI * 0.34) * 60.0
	var ratio_index := clampi(gear - 1, 0, gear_ratios.size() - 1)
	var target_rpm := clampf(wheel_rpm * gear_ratios[ratio_index] * 3.15, 850.0, max_rpm)
	if _throttle < 0.05 and speed_mps() < 1.0:
		target_rpm = 850.0
	cruise_rpm = move_toward(cruise_rpm, target_rpm, delta * 3200.0)
	if automatic_transmission and _throttle > 0.2 and cruise_rpm > 6500.0 and gear < gear_ratios.size():
		gear += 1
	elif automatic_transmission and gear > 1 and cruise_rpm < 2300.0:
		gear -= 1

func _process(_delta: float) -> void:
	if _engine_playback == null:
		return
	var frames_available := _engine_playback.get_frames_available()
	if frames_available <= 0:
		return
	var sample_rate := 22050.0
	var base_frequency := maxf(cruise_rpm / 30.0, 1.0)
	var amplitude := (0.035 + _throttle * 0.11) if ignition_on else 0.0
	var samples := PackedVector2Array()
	samples.resize(frames_available)
	for frame in range(frames_available):
		var fundamental := sin(_engine_phase)
		var overtone := sin(_engine_phase * 2.0) * 0.32 + sin(_engine_phase * 3.0) * 0.14
		var value := (fundamental + overtone) * amplitude
		samples[frame] = Vector2(value, value)
		_engine_phase = fmod(_engine_phase + TAU * base_frequency / sample_rate, TAU)
	_engine_playback.push_buffer(samples)

func _update_vehicle_lights(delta: float, brake_input: float) -> void:
	_indicator_time += delta
	if Input.is_action_just_pressed("indicator_left"):
		_indicator_side = -1 if _indicator_side != -1 else 0
	if Input.is_action_just_pressed("indicator_right"):
		_indicator_side = 1 if _indicator_side != 1 else 0
	var indicator_on := fmod(_indicator_time, 0.9) < 0.45
	for child in get_children():
		if child is SpotLight3D and child.name == "Headlight":
			child.visible = headlights_on
		elif child is OmniLight3D and child.name == "BrakeLight":
			child.light_energy = 1.0 if brake_input > 0.02 else 0.0
		elif child is OmniLight3D and child.name == "IndicatorLeft":
			child.light_energy = 0.8 if _indicator_side == -1 and indicator_on else 0.0
		elif child is OmniLight3D and child.name == "IndicatorRight":
			child.light_energy = 0.8 if _indicator_side == 1 and indicator_on else 0.0

func reset_to_route() -> void:
	if route_world == null:
		global_position = Vector3(0.0, 1.2, 20.0)
		global_rotation = Vector3.ZERO
	else:
		var start: Vector3 = route_world.get_start_position()
		var forward: Vector3 = route_world.get_forward_at(2000.0)
		global_position = start + Vector3.UP * 0.42
		global_basis = Basis.looking_at(forward, Vector3.UP)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	sleeping = false
	engine_force = 0.0
	self.brake = 0.0
	_throttle = 0.0
	_steering = 0.0
	gear = 1
	cruise_rpm = 850.0
