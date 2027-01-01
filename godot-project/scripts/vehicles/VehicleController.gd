extends VehicleBody3D
class_name VehicleController

const Geometry = preload("res://scripts/vehicles/VehicleGeometry.gd")
const Powertrain = preload("res://scripts/vehicles/PowertrainMath.gd")
const VehicleAudioControllerScript = preload("res://scripts/vehicles/VehicleAudioController.gd")
const WHEEL_CORNERS := ["front.left", "front.right", "rear.left", "rear.right"]
const DIRECTION_CHANGE_SPEED_MPS := 1.5
const PLAYER_RENDER_LAYER := 1 << 19
const IMPACT_THRESHOLD_MPS := 2.2
const IMPACT_COOLDOWN_SECONDS := 0.22

var model: Node3D
var route_world: WorldBuilder
var definition: VehicleDefinition
var cruise_rpm := 850.0
var gear := 1
var initialized := false
var ignition_on := true
var headlights_on := false
var high_beam_on := false
var cabin_light_on := true
var wiper_mode := 4 # off, intermittent, low, high, auto
var _cabin_camera_active := false
var automatic_transmission := true
var _throttle := 0.0
var _steering := 0.0
var _clutch_input := 0.0
var _indicator_time := 0.0
var _indicator_side := 0
var _shift_cooldown := 0.0
var _shift_event := false
var _boost := 0.0
var _stall_timer := 0.0
var _is_reversing := false
var _surface_wetness := 0.0
var _audio_controller: Node
var _vehicle_wheels: Array[VehicleWheel3D] = []
var _wheel_visual_nodes: Array[Node3D] = []
var _steering_wheel_node: Node3D
var _steering_wheel_base := Basis.IDENTITY
var _speed_needle_node: Node3D
var _speed_needle_base := Basis.IDENTITY
var _rpm_needle_node: Node3D
var _rpm_needle_base := Basis.IDENTITY
var _fuel_needle_node: Node3D
var _fuel_needle_base := Basis.IDENTITY
var _temp_needle_node: Node3D
var _temp_needle_base := Basis.IDENTITY
var _door_left_node: Node3D
var _door_left_base := Basis.IDENTITY
var _door_right_node: Node3D
var _door_right_base := Basis.IDENTITY
var _hood_node: Node3D
var _hood_base := Basis.IDENTITY
var _trunk_node: Node3D
var _trunk_base := Basis.IDENTITY
var _throttle_pedal_node: Node3D
var _throttle_pedal_base := Basis.IDENTITY
var _brake_pedal_node: Node3D
var _brake_pedal_base := Basis.IDENTITY
var _light_materials: Dictionary = {}
var _wiper_pivots: Array[Node3D] = []
var fuel_level := 0.92
var fuel_consumed_trip_units := 0.0
var recovered_energy_kwh := 0.0
var regeneration_active := false
var engine_temp_c := 86.0
var odometer_km := 0.0
var trip_km := 0.0
var abs_active := false
var tcs_active := false
var esc_active := false
var wipers_on := false
var doors_open := false
var ownership_enabled := true
var damage_enabled := true
var cruise_control_active := false
var cruise_target_kmh := 60.0
var speed_limiter_active := false
var speed_limiter_kmh := 80.0
var hazard_lights_on := false
var parking_brake_on := false
var mouse_steering_enabled := false
var input_sensitivity := 1.0
var assists_abs := true
var assists_tcs := true
var assists_esc := true
var current_surface_type := 0 # 0=Asphalt, 1=Gravel, 2=Grass
var _brake_input_live := 0.0
var _skid_intensity := 0.0
var _wiper_phase := 0.0
var _door_anim := 0.0
var _camera_anchors: Dictionary = {}
var _legacy_model_rotated := false
var _headlights: Array[SpotLight3D] = []
var _brake_lights: Array[OmniLight3D] = []
var _indicators: Array[OmniLight3D] = []
var _collision_shape: CollisionShape3D = null
var _cabin_light: OmniLight3D = null
var _infotainment: Label3D = null
var _infotainment_elapsed := 0.0
var _mirror_quad: MeshInstance3D = null
var _paint_color := Color(0.88, 0.42, 0.12)
var _paint_custom := false
var _paint_metallic := 0.35
var _paint_roughness := 0.22
var _paint_clearcoat := 0.88

func cleanup() -> void:
	initialized = false
	engine_force = 0.0
	brake = 0.0
	if _collision_shape != null and is_instance_valid(_collision_shape):
		_collision_shape.queue_free()
	_collision_shape = null
	for wheel in _vehicle_wheels:
		if wheel != null and is_instance_valid(wheel):
			wheel.queue_free()
	_vehicle_wheels.clear()
	_wheel_visual_nodes.clear()
	if model != null and is_instance_valid(model):
		model.queue_free()
	model = null
	_steering_wheel_node = null
	_speed_needle_node = null
	_rpm_needle_node = null
	_fuel_needle_node = null
	_temp_needle_node = null
	_door_left_node = null
	_door_right_node = null
	_hood_node = null
	_trunk_node = null
	_throttle_pedal_node = null
	_brake_pedal_node = null
	_light_materials.clear()
	for wp in _wiper_pivots:
		if wp != null and is_instance_valid(wp):
			wp.queue_free()
	_wiper_pivots.clear()
	for anchor in _camera_anchors.values():
		if is_instance_valid(anchor):
			anchor.queue_free()
	_camera_anchors.clear()
	for hl in _headlights:
		if hl != null and is_instance_valid(hl):
			hl.queue_free()
	_headlights.clear()
	for bl in _brake_lights:
		if bl != null and is_instance_valid(bl):
			bl.queue_free()
	_brake_lights.clear()
	for ind in _indicators:
		if ind != null and is_instance_valid(ind):
			ind.queue_free()
	_indicators.clear()
	if _audio_controller != null and is_instance_valid(_audio_controller):
		_audio_controller.queue_free()
	_audio_controller = null
	if _mirror_viewport != null and is_instance_valid(_mirror_viewport):
		_mirror_viewport.queue_free()
	_mirror_viewport = null
	_mirror_cam = null
	_mirror_material = null
	if _cabin_light != null and is_instance_valid(_cabin_light):
		_cabin_light.queue_free()
	_cabin_light = null
	if is_instance_valid(_infotainment):
		_infotainment.queue_free()
	_infotainment = null
	if _mirror_quad != null and is_instance_valid(_mirror_quad):
		_mirror_quad.queue_free()
	_mirror_quad = null

func build(world_builder: WorldBuilder = null, vehicle_definition: VehicleDefinition = null) -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	cleanup()
	route_world = world_builder
	definition = vehicle_definition if vehicle_definition != null else VehicleRegistry.get_definition(VehicleRegistry.DEFAULT_VEHICLE)
	if definition == null:
		push_error("Vehicle definition is missing from the registry.")
		return
	if definition.exterior_scene == null:
		push_error("Vehicle has no exterior scene: " + String(definition.identifier))
		return

	mass = definition.mass_kg
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, definition.dimensions_m.y * 0.36, 0.0)
	collision_layer = 1
	collision_mask = 1
	contact_monitor = true
	max_contacts_reported = 8
	linear_damp = 0.025
	angular_damp = 1.35
	automatic_transmission = definition.automatic_transmission or definition.electric_motor
	cruise_rpm = 0.0 if definition.electric_motor else definition.engine_idle_rpm
	_boost = 0.0
	_stall_timer = 0.0
	_impact_cooldown = 0.0

	var collision := CollisionShape3D.new()
	collision.name = "ChassisCollision"
	var box := BoxShape3D.new()
	box.size = Vector3(definition.dimensions_m.x * 0.92, definition.dimensions_m.y * 0.48, definition.dimensions_m.z * 0.84)
	collision.shape = box
	collision.position.y = definition.dimensions_m.y * 0.48
	add_child(collision)
	_collision_shape = collision

	model = definition.exterior_scene.instantiate() as Node3D
	if model == null:
		push_error("Vehicle exterior scene did not instantiate as Node3D: " + String(definition.identifier))
		return
	model.name = "VehicleModel"
	add_child(model)
	_legacy_model_rotated = Geometry.normalize_forward(model, definition.model_prefix)
	_prepare_paint_materials(model)
	if not _build_wheels():
		return
	_build_camera_anchors()
	_resolve_animated_model_nodes()
	_add_vehicle_lights()
	_audio_controller = VehicleAudioControllerScript.new()
	add_child(_audio_controller)
	_audio_controller.configure(definition)
	initialized = true

func _build_wheels() -> bool:
	for corner: String in WHEEL_CORNERS:
		var node_name: String = String(definition.model_prefix) + ".wheel." + corner
		var wheel_visual := _find_model_node(node_name)
		if wheel_visual == null:
			push_error("Vehicle GLB is missing its declared wheel node: " + node_name)
			return false
		var is_front: bool = corner.begins_with("front.")
		var steering_name: String = node_name + ".steer"
		var steering_pivot := _find_model_node(steering_name) if is_front else null
		if is_front and steering_pivot == null:
			push_error("Vehicle GLB is missing its front steering pivot: " + steering_name)
			return false
		var visual_root := steering_pivot if steering_pivot != null else wheel_visual
		var visual_transform := global_transform.affine_inverse() * visual_root.global_transform
		var wheel_center := to_local(wheel_visual.global_position)
		var rest_length := definition.suspension_travel_m
		var wheel := VehicleWheel3D.new()
		wheel.name = "Wheel_" + corner.replace(".", "_")
		wheel.position = wheel_center + Vector3.UP * rest_length
		wheel.wheel_radius = definition.wheel_radius_m
		wheel.wheel_rest_length = rest_length
		wheel.suspension_travel = rest_length
		wheel.suspension_stiffness = definition.suspension_stiffness
		wheel.suspension_max_force = definition.mass_kg * 6.0
		wheel.damping_compression = definition.damping_compression
		wheel.damping_relaxation = definition.damping_relaxation
		wheel.wheel_friction_slip = definition.tire_friction_slip
		wheel.wheel_roll_influence = 0.12
		wheel.use_as_steering = is_front
		wheel.use_as_traction = _wheel_is_driven(is_front)

		visual_root.get_parent().remove_child(visual_root)
		add_child(wheel)
		wheel.add_child(visual_root)
		# VehicleWheel3D updates its transform to the suspension hub and already
		# includes wheel spin and steering. Its neutral wheel basis has -Z
		# handedness; compensate in the attached visual, not the physics body.
		var wheel_basis_correction := Basis(Vector3.RIGHT, Vector3.UP, Vector3.FORWARD)
		visual_root.transform = Transform3D(wheel_basis_correction * visual_transform.basis, Vector3.ZERO)
		_vehicle_wheels.append(wheel)
		_wheel_visual_nodes.append(wheel_visual)
	return true

func _wheel_is_driven(is_front: bool) -> bool:
	match definition.drivetrain:
		VehicleDefinition.Drivetrain.FRONT_WHEEL_DRIVE:
			return is_front
		VehicleDefinition.Drivetrain.REAR_WHEEL_DRIVE:
			return not is_front
		VehicleDefinition.Drivetrain.ALL_WHEEL_DRIVE:
			return true
	return false

func _build_camera_anchors() -> void:
	var anchor_root := self
	var half_length := definition.dimensions_m.z * 0.5
	_add_camera_anchor(anchor_root, &"cockpit", Geometry.driver_eye(definition, _legacy_model_rotated))
	_add_camera_anchor(anchor_root, &"chase", Vector3(0.0, maxf(1.85, definition.dimensions_m.y * 1.35), half_length + 3.6))
	_add_camera_anchor(anchor_root, &"bonnet", Vector3(0.0, definition.dimensions_m.y * 0.78, -half_length * 0.32))
	_add_camera_anchor(anchor_root, &"bumper", Vector3(0.0, definition.dimensions_m.y * 0.36, -half_length * 0.58))
	_add_camera_anchor(anchor_root, &"rear", Vector3(0.0, definition.dimensions_m.y * 0.65, half_length + 0.35))

func _add_camera_anchor(parent: Node3D, anchor_name: StringName, position: Vector3) -> void:
	var marker := Marker3D.new()
	marker.name = String(anchor_name).capitalize() + "CameraAnchor"
	marker.position = position
	parent.add_child(marker)
	_camera_anchors[anchor_name] = marker

func get_camera_anchor(anchor_name: StringName) -> Marker3D:
	return _camera_anchors.get(anchor_name)

func _resolve_animated_model_nodes() -> void:
	_steering_wheel_node = _find_model_node(String(definition.model_prefix) + "." + String(definition.steering_node_suffix))
	if _steering_wheel_node != null:
		_steering_wheel_base = _steering_wheel_node.basis
	_speed_needle_node = _find_model_node(String(definition.model_prefix) + "." + String(definition.speed_needle_suffix))
	if _speed_needle_node != null:
		_speed_needle_base = _speed_needle_node.basis
	if _steering_wheel_node == null:
		push_error("Vehicle interior is missing its steering wheel node: " + String(definition.identifier))
	if _speed_needle_node == null:
		push_error("Vehicle interior is missing its speedometer needle: " + String(definition.identifier))
	_fuel_needle_node = _find_model_node(String(definition.model_prefix) + ".needle.fuel")
	if _fuel_needle_node != null:
		_fuel_needle_base = _fuel_needle_node.basis
	_temp_needle_node = _find_model_node(String(definition.model_prefix) + ".needle.temperature")
	if _temp_needle_node != null:
		_temp_needle_base = _temp_needle_node.basis
	_door_left_node = _find_model_node(String(definition.model_prefix) + ".door.left")
	if _door_left_node != null:
		_door_left_base = _door_left_node.basis
	_door_right_node = _find_model_node(String(definition.model_prefix) + ".door.right")
	if _door_right_node != null:
		_door_right_base = _door_right_node.basis
	_rpm_needle_node = _find_model_node(String(definition.model_prefix) + ".needle.rpm")
	if _rpm_needle_node != null:
		_rpm_needle_base = _rpm_needle_node.basis
	_hood_node = _find_model_node(String(definition.model_prefix) + ".hood")
	if _hood_node != null:
		_hood_base = _hood_node.basis
	_trunk_node = _find_model_node(String(definition.model_prefix) + ".trunk")
	if _trunk_node != null:
		_trunk_base = _trunk_node.basis
	_throttle_pedal_node = _find_model_node(String(definition.model_prefix) + ".pedal.throttle")
	if _throttle_pedal_node != null:
		_throttle_pedal_base = _throttle_pedal_node.basis
	_brake_pedal_node = _find_model_node(String(definition.model_prefix) + ".pedal.brake")
	if _brake_pedal_node != null:
		_brake_pedal_base = _brake_pedal_node.basis
	_build_windshield_wipers()
	_build_infotainment()

func _build_infotainment() -> void:
	var screen := _find_model_node(String(definition.model_prefix) + ".infotainment")
	if screen == null:
		return
	_infotainment = Label3D.new()
	_infotainment.name = "LiveVehicleDisplay"
	_infotainment.font_size = 22
	_infotainment.pixel_size = 0.00125
	_infotainment.outline_size = 0
	_infotainment.modulate = Color(0.68, 0.91, 0.98)
	_infotainment.shaded = false
	_infotainment.layers = PLAYER_RENDER_LAYER
	_infotainment.position = to_local(screen.global_position) + Vector3(0, 0, 0.014)
	add_child(_infotainment)
	_infotainment_elapsed = 0.1

func _build_windshield_wipers() -> void:
	var wiper_mat := StandardMaterial3D.new()
	wiper_mat.albedo_color = Color(0.08, 0.09, 0.10)
	wiper_mat.roughness = 0.45
	var base_y := definition.driver_eye_position.y - 0.24
	var base_z := definition.driver_eye_position.z - 0.85
	for wx in [-0.36, 0.14]:
		var pivot := Node3D.new()
		pivot.name = "WiperPivot"
		pivot.position = Vector3(wx, base_y, base_z)
		var arm := MeshInstance3D.new()
		var abox := BoxMesh.new()
		abox.size = Vector3(0.46, 0.018, 0.022)
		abox.material = wiper_mat
		arm.mesh = abox
		arm.layers = PLAYER_RENDER_LAYER
		arm.position = Vector3(0.22, 0.04, -0.02)
		pivot.add_child(arm)
		add_child(pivot)
		_wiper_pivots.append(pivot)

func _find_model_node(target_name: String) -> Node3D:
	if model == null:
		return null
	return _find_model_node_recursive(model, target_name.replace(".", "_"))

func _find_model_node_recursive(parent: Node, target_name: String) -> Node3D:
	if String(parent.name).replace(".", "_") == target_name and parent is Node3D:
		return parent as Node3D
	for child in parent.get_children():
		var found := _find_model_node_recursive(child, target_name)
		if found != null:
			return found
	return null

func _add_vehicle_lights() -> void:
	var front_z := -definition.dimensions_m.z * 0.43
	var rear_z := definition.dimensions_m.z * 0.46
	for side in [-1.0, 1.0]:
		var headlight := SpotLight3D.new()
		headlight.name = "Headlight"
		headlight.position = Vector3(side * definition.dimensions_m.x * 0.34, definition.dimensions_m.y * 0.48, front_z)
		headlight.spot_range = 68.0
		headlight.spot_angle = 28.0
		headlight.light_energy = 1.6
		headlight.light_color = Color(0.87, 0.92, 1.0)
		headlight.visible = headlights_on
		add_child(headlight)
		_headlights.append(headlight)

		var brake_light := OmniLight3D.new()
		brake_light.name = "BrakeLight"
		brake_light.position = Vector3(side * definition.dimensions_m.x * 0.34, definition.dimensions_m.y * 0.55, rear_z)
		brake_light.omni_range = 4.0
		brake_light.light_color = Color(1.0, 0.025, 0.008)
		add_child(brake_light)
		_brake_lights.append(brake_light)

		var indicator := OmniLight3D.new()
		indicator.name = "Indicator"
		indicator.position = Vector3(side * definition.dimensions_m.x * 0.42, definition.dimensions_m.y * 0.47, rear_z * 0.94)
		indicator.omni_range = 3.0
		indicator.light_color = Color(1.0, 0.36, 0.04)
		add_child(indicator)
		_indicators.append(indicator)

func speed_mps() -> float:
	return Vector3(linear_velocity.x, 0.0, linear_velocity.z).length()

func speed_kmh() -> float:
	return speed_mps() * 3.6

func is_road_wet() -> bool:
	return _surface_wetness > 0.0

func get_surface_name() -> String:
	match current_surface_type:
		1:
			return "GRAVEL"
		2:
			return "GRASS"
	return "ASPHALT"

func get_transmission_mode() -> String:
	return "AUTO" if automatic_transmission else "MANUAL"

func get_gear_display() -> String:
	if _is_reversing:
		return "R"
	if definition != null and definition.electric_motor:
		return "D"
	return str(gear)

func set_cabin_audio_mode(enabled: bool) -> void:
	_cabin_camera_active = enabled
	if is_instance_valid(_mirror_viewport):
		_mirror_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if enabled else SubViewport.UPDATE_DISABLED
	if is_instance_valid(_mirror_quad):
		_mirror_quad.visible = enabled
	if is_instance_valid(_cabin_light):
		_cabin_light.visible = enabled and cabin_light_on
	if _audio_controller != null:
		_audio_controller.set_cabin_mode(enabled)

func set_surface_wetness(wetness: float) -> void:
	_surface_wetness = clampf(wetness, 0.0, 1.0)
	if _audio_controller != null and _audio_controller.has_method("set_surface_wetness"):
		_audio_controller.set_surface_wetness(_surface_wetness)
	if definition == null:
		return
	var grip_scale := lerpf(1.0, definition.wet_grip_multiplier, _surface_wetness) * _grip_multiplier * _get_tire_compound_multiplier(current_surface_type) * (1.0 - maxf(tire_wear - 0.25, 0.0) * 0.38)
	for wheel in _vehicle_wheels:
		wheel.wheel_friction_slip = definition.tire_friction_slip * grip_scale * _damage_grip_scale(wheel.position.x)

func refuel_or_recharge(amount: float = 1.0) -> void:
	fuel_level = clampf(fuel_level + amount, 0.0, 1.0)

func toggle_doors() -> void:
	doors_open = not doors_open

func toggle_ignition() -> void:
	ignition_on = not ignition_on
	_stall_timer = 0.0
	if not ignition_on:
		engine_force = 0.0

func toggle_transmission_mode() -> void:
	if definition == null or not definition.manual_transmission_available:
		automatic_transmission = true
		return
	automatic_transmission = not automatic_transmission
	_shift_cooldown = 0.35

func shift_up() -> void:
	if automatic_transmission or definition == null or definition.electric_motor:
		return
	if gear < definition.forward_gear_ratios.size():
		gear += 1
		_shift_cooldown = 0.45
		_shift_event = true

func shift_down() -> void:
	if automatic_transmission or definition == null or definition.electric_motor:
		return
	if gear > 1:
		gear -= 1
		_shift_cooldown = 0.45
		_shift_event = true

func _physics_process(delta: float) -> void:
	if not initialized or definition == null:
		return
	if _mirror_cam != null:
		_mirror_cam.global_transform = global_transform * Transform3D(Basis.from_euler(Vector3(0.0, PI, 0.0)), Vector3(0.0, definition.dimensions_m.y * 0.78, 0.25))
	if Input.is_action_just_pressed("ignition"):
		toggle_ignition()
	if Input.is_action_just_pressed("transmission_mode"):
		toggle_transmission_mode()
	if Input.is_action_just_pressed("shift_up"):
		shift_up()
	if Input.is_action_just_pressed("shift_down"):
		shift_down()
	if Input.is_action_just_pressed("headlights"):
		headlights_on = not headlights_on
		if not headlights_on:
			high_beam_on = false
	if Input.is_action_just_pressed("high_beam"):
		toggle_high_beam()
	if Input.is_action_just_pressed("cabin_light"):
		toggle_cabin_light()
	if Input.is_action_just_pressed("wipers"):
		cycle_wipers()
	if Input.is_action_just_pressed("doors_toggle"):
		toggle_doors()
	if Input.is_action_just_pressed("cruise_toggle"):
		toggle_cruise_control()
	if Input.is_action_just_pressed("speed_limiter_toggle"):
		toggle_speed_limiter()
	if Input.is_action_just_pressed("hazard_lights"):
		toggle_hazard_lights()
	if Input.is_action_just_pressed("parking_brake"):
		parking_brake_on = not parking_brake_on
		if parking_brake_on:
			cruise_control_active = false
	if Input.is_action_just_pressed("speed_up_limit"):
		adjust_speed_setpoint(10.0)
	if Input.is_action_just_pressed("speed_down_limit"):
		adjust_speed_setpoint(-10.0)

	var steer_input := Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right")
	if mouse_steering_enabled and is_zero_approx(steer_input) and get_viewport() != null:
		var vp_rect := get_viewport().get_visible_rect()
		if vp_rect.size.x > 10.0:
			var norm_x := clampf((get_viewport().get_mouse_position().x / vp_rect.size.x) * 2.0 - 1.0, -1.0, 1.0)
			if absf(norm_x) > 0.05:
				steer_input = -norm_x
	var brake_input := Input.get_action_strength("brake")
	var reverse_input := Input.get_action_strength("reverse")
	var handbrake_input := Input.get_action_strength("handbrake")
	_clutch_input = Input.get_action_strength("clutch") if not automatic_transmission else 0.0
	var throttle_input := Input.get_action_strength("accelerate") if ignition_on else 0.0
	if reverse_input > 0.0 or brake_input > 0.05 or handbrake_input > 0.1 or parking_brake_on or not ignition_on:
		if reverse_input > 0.0 or brake_input > 0.05 or handbrake_input > 0.1 or not ignition_on:
			cruise_control_active = false
		if reverse_input > 0.0:
			throttle_input = 0.0
	if cruise_control_active and ignition_on and not _is_reversing and throttle_input < 0.05:
		var speed_err := cruise_target_kmh - speed_kmh()
		if speed_err > 0.5:
			throttle_input = clampf(speed_err * 0.055, 0.08, 0.72)
	if speed_limiter_active and speed_kmh() > speed_limiter_kmh and not _is_reversing:
		var excess := speed_kmh() - speed_limiter_kmh
		throttle_input = clampf(throttle_input - excess * 0.15, 0.0, 0.20)
	_throttle = move_toward(_throttle, throttle_input, delta * 2.4)
	var speed_ratio := clampf(speed_mps() / 55.0, 0.0, 1.0)
	var sens_mult := clampf(input_sensitivity, 0.45, 2.0) * _steer_sens_multiplier
	if driving_profile == DrivingProfile.REALISTIC:
		sens_mult *= 0.85
	var maximum_steer := minf(lerpf(definition.maximum_steer_angle, definition.steering_at_speed, speed_ratio) * sens_mult, definition.maximum_steer_angle)
	_steering = move_toward(_steering, clampf(steer_input, -1.0, 1.0) * maximum_steer, delta * definition.steering_response * sens_mult)
	steering = clampf(_steering + _damage_steering_bias(speed_ratio), -maximum_steer, maximum_steer)

	var forward_speed := linear_velocity.dot(-global_transform.basis.z)
	var braking := brake_input
	if reverse_input > 0.0:
		if forward_speed > DIRECTION_CHANGE_SPEED_MPS:
			braking = maxf(braking, reverse_input)
		else:
			_is_reversing = true
	elif _is_reversing:
		if forward_speed < -DIRECTION_CHANGE_SPEED_MPS:
			braking = maxf(braking, throttle_input)
		else:
			_is_reversing = false
	var handbrake := maxf(handbrake_input, 1.0 if parking_brake_on else 0.0)
	_brake_input_live = braking
	var wet_grip := lerpf(1.0, definition.wet_grip_multiplier, _surface_wetness)
	_detect_road_surface(wet_grip)
	var effective_brake_health := _effective_brake_health()
	brake = braking * definition.service_brake_force * wet_grip * _brake_multiplier * effective_brake_health
	for wheel in _vehicle_wheels:
		var rear_handbrake := handbrake * definition.handbrake_force * wet_grip * _brake_multiplier * effective_brake_health if not wheel.use_as_steering else 0.0
		wheel.brake = brake + rear_handbrake

	_shift_cooldown = maxf(_shift_cooldown - delta, 0.0)
	_update_transmission(delta, throttle_input)
	_boost = Powertrain.boost_response(_boost, maxf(_throttle, reverse_input), cruise_rpm / maxf(definition.engine_redline_rpm, 1.0), delta, definition.turbo_spool_seconds)
	if braking > 0.01 or handbrake > 0.1 or not ignition_on or (ownership_enabled and fuel_level <= 0.0):
		engine_force = 0.0
	elif _is_reversing:
		engine_force = _calculate_engine_force(reverse_input, true) if reverse_input > 0.0 else 0.0
	else:
		engine_force = _calculate_engine_force(_throttle * (1.0 - _clutch_input), false)
	# Explicitly reset wheel torque before per-wheel traction control.
	for wheel in _vehicle_wheels:
		if wheel.use_as_traction:
			wheel.engine_force = engine_force
	_apply_driving_assists(braking, handbrake)
	_apply_road_loads()
	_apply_engine_braking(braking, handbrake, delta)
	_update_vehicle_lights(delta, braking)

func _detect_road_surface(wet_grip: float) -> void:
	var gravel_hits := 0
	var grass_hits := 0
	var contacts := 0
	for wheel in _vehicle_wheels:
		if not is_instance_valid(wheel) or not wheel.is_in_contact():
			continue
		contacts += 1
		var body := wheel.get_contact_body()
		if body == null:
			continue
		var bn := String(body.name)
		if "Terrain" in bn or "Grass" in bn:
			grass_hits += 1
		elif "Shoulder" in bn:
			gravel_hits += 1
	if grass_hits > contacts / 2 and contacts > 0:
		current_surface_type = 2
	elif gravel_hits > contacts / 2 and contacts > 0:
		current_surface_type = 1
	else:
		current_surface_type = 0
	var surf_mult := 0.60 if current_surface_type == 2 else (0.78 if current_surface_type == 1 else 1.0)
	var compound_mult := _get_tire_compound_multiplier(current_surface_type)
	var wear_mult := 1.0 - maxf(tire_wear - 0.25, 0.0) * 0.38
	for wheel in _vehicle_wheels:
		if is_instance_valid(wheel):
			wheel.wheel_friction_slip = definition.tire_friction_slip * wet_grip * _grip_multiplier * surf_mult * compound_mult * wear_mult * _damage_grip_scale(wheel.position.x)

func _apply_driving_assists(braking: float, handbrake: float) -> void:
	abs_active = false
	tcs_active = false
	esc_active = false
	var min_skid := 1.0
	for wheel in _vehicle_wheels:
		if is_instance_valid(wheel) and wheel.is_in_contact():
			min_skid = minf(min_skid, wheel.get_skidinfo())
	var raw_slip := clampf((0.88 - min_skid) * 2.2, 0.0, 1.0)
	if handbrake > 0.25 and speed_mps() > 3.0:
		raw_slip = maxf(raw_slip, 0.75)
	_skid_intensity = move_toward(_skid_intensity, raw_slip, 0.25)

	if driving_profile == DrivingProfile.HARDCORE:
		return
	# Modulate only driven wheels with poor grip. Keep non-driven wheels out of TCS.
	if assists_tcs and absf(engine_force) > 1.0:
		for wheel in _vehicle_wheels:
			if wheel.use_as_traction and wheel.is_in_contact() and wheel.get_skidinfo() < 0.72:
				tcs_active = true
				wheel.engine_force = engine_force * lerpf(0.35, 1.0, clampf(wheel.get_skidinfo() / 0.72, 0.0, 1.0))
	# ABS must actually reduce brake pressure; never release an intentional handbrake.
	if assists_abs and braking > 0.40 and speed_mps() > 5.0:
		for wheel in _vehicle_wheels:
			if wheel.is_in_contact() and wheel.get_skidinfo() < 0.65 and (wheel.use_as_steering or handbrake < 0.1):
				abs_active = true
				wheel.brake *= Powertrain.abs_pressure_scale(wheel.get_skidinfo())
	# ESC: oppose excessive yaw only while sliding, not ordinary cornering.
	var local_velocity := global_transform.basis.inverse() * linear_velocity
	var slip_angle := atan2(absf(local_velocity.x), maxf(absf(local_velocity.z), 0.1))
	if assists_esc and slip_angle > 0.22 and absf(angular_velocity.y) > 0.65 and speed_mps() > 8.0:
		esc_active = true
		var esc_gain := 0.42 if driving_profile == DrivingProfile.ARCADE else (0.14 if driving_profile == DrivingProfile.REALISTIC else 0.22)
		var yaw_damp := -angular_velocity.y * mass * esc_gain
		apply_torque(Vector3(0.0, yaw_damp, 0.0))

func _total_drive_ratio(reversing: bool) -> float:
	if definition == null or definition.forward_gear_ratios.is_empty():
		return 0.0
	var ratio := definition.reverse_gear_ratio if reversing and not definition.electric_motor else definition.forward_gear_ratios[clampi(gear - 1, 0, definition.forward_gear_ratios.size() - 1)]
	return ratio * definition.final_drive_ratio * _final_drive_multiplier

func _calculate_engine_force(throttle: float, reversing: bool) -> float:
	if definition == null or not ignition_on or throttle <= 0.0 or (ownership_enabled and fuel_level <= 0.0):
		return 0.0
	var ratio := _total_drive_ratio(reversing)
	var rpm_fraction := clampf(cruise_rpm / maxf(definition.engine_redline_rpm, 1.0), 0.0, 1.0)
	var torque_multiplier := definition.torque_curve.sample_baked(rpm_fraction) if definition.torque_curve != null else 1.0
	var driven_wheel_count := 0
	for wheel in _vehicle_wheels:
		if wheel.use_as_traction:
			driven_wheel_count += 1
	var health_scale := _effective_power_health()
	var boost_scale := lerpf(definition.off_boost_torque_fraction, 1.0, _boost)
	var crank_torque := definition.peak_torque_nm * _power_multiplier * _ecu_multiplier * _turbo_multiplier * _exhaust_multiplier * health_scale * torque_multiplier * boost_scale
	var output_force := Powertrain.force_per_driven_wheel(crank_torque, ratio, definition.drivetrain_efficiency, definition.wheel_radius_m, driven_wheel_count)
	var shaft_rpm := Powertrain.coupled_rpm(linear_velocity.dot(-global_transform.basis.z), definition.wheel_radius_m, ratio)
	var rev_limit := Powertrain.rpm_limiter(maxf(cruise_rpm, shaft_rpm), definition.engine_redline_rpm)
	var shift_scale := 0.15 if _shift_cooldown > 0.30 and not definition.electric_motor else 1.0
	output_force *= clampf(throttle, 0.0, 1.0) * rev_limit * shift_scale
	return output_force if reversing else -output_force

func _update_transmission(delta: float, throttle_input: float) -> void:
	if definition == null:
		return
	if not ignition_on:
		cruise_rpm = move_toward(cruise_rpm, 0.0, delta * 4000.0)
		return
	var forward_speed := linear_velocity.dot(-global_transform.basis.z)
	var coupled := Powertrain.coupled_rpm(forward_speed, definition.wheel_radius_m, _total_drive_ratio(_is_reversing))
	if definition.electric_motor:
		cruise_rpm = move_toward(cruise_rpm, clampf(coupled, 0.0, definition.engine_redline_rpm), delta * 4800.0)
		gear = 1
		return
	var idle := definition.engine_idle_rpm
	var free_rpm := lerpf(idle, definition.engine_redline_rpm * 0.97, throttle_input)
	var coupled_target := maxf(idle + throttle_input * 950.0, coupled)
	var target := lerpf(coupled_target, free_rpm, _clutch_input) if not automatic_transmission else coupled_target
	cruise_rpm = move_toward(cruise_rpm, clampf(target, idle, definition.engine_redline_rpm), delta * 4200.0)
	# Stall behavior is opt-in via the hardcore profile; normal keyboard driving remains forgiving.
	if driving_profile == DrivingProfile.HARDCORE and not automatic_transmission and _clutch_input < 0.15 and absf(forward_speed) < 0.7 and throttle_input < 0.08:
		_stall_timer += delta
		if _stall_timer > 0.6:
			ignition_on = false
	else:
		_stall_timer = 0.0
	if not ignition_on or not automatic_transmission or _is_reversing or _shift_cooldown > 0.0:
		return
	var upshift_rpm := definition.engine_redline_rpm * (0.83 if throttle_input > 0.65 else 0.72)
	var downshift_rpm := definition.engine_redline_rpm * 0.31
	if throttle_input > 0.18 and cruise_rpm > upshift_rpm and gear < definition.forward_gear_ratios.size():
		gear += 1
		_shift_cooldown = 0.55
		_shift_event = true
	elif gear > 1 and cruise_rpm < downshift_rpm:
		gear -= 1
		_shift_cooldown = 0.45
		_shift_event = true

func _apply_road_loads() -> void:
	var horizontal_velocity := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	var speed := horizontal_velocity.length()
	if speed < 0.25:
		return
	var aerodynamic_force := Powertrain.drag_newtons(speed, definition.drag_coefficient, definition.frontal_area_m2)
	var extra_surf_drag := 0.045 if current_surface_type == 2 else (0.018 if current_surface_type == 1 else 0.0)
	var rolling_force := 0.0
	for wheel in _vehicle_wheels:
		if wheel.is_in_contact():
			rolling_force += (definition.rolling_resistance + extra_surf_drag) * mass * 9.81 / maxf(float(_vehicle_wheels.size()), 1.0)
	apply_central_force(-horizontal_velocity.normalized() * (aerodynamic_force + rolling_force))

func _apply_engine_braking(braking: float, handbrake: float, delta: float) -> void:
	regeneration_active = false
	if not ignition_on or _throttle > 0.05 or _clutch_input > 0.15 or braking > 0.05 or handbrake > 0.05 or _shift_cooldown > 0.30:
		return
	if engine_force != 0.0:
		return
	var forward := -global_transform.basis.z
	var longitudinal_speed := linear_velocity.dot(forward)
	var contacts := 0
	var driven := 0
	for wheel in _vehicle_wheels:
		if wheel.use_as_traction:
			driven += 1
			if wheel.is_in_contact():
				contacts += 1
	if contacts == 0:
		return
	var crank_drag := definition.peak_torque_nm * definition.engine_braking_fraction
	var force := Powertrain.coast_force_newtons(crank_drag, _total_drive_ratio(_is_reversing), longitudinal_speed, definition.wheel_radius_m, definition.drivetrain_efficiency)
	force *= float(contacts) / maxf(float(driven), 1.0)
	# Never exceed the force needed to stop in one physics tick.
	force = minf(force, mass * absf(longitudinal_speed) / maxf(delta, 0.001))
	apply_central_force(-forward * signf(longitudinal_speed) * force)
	if definition.electric_motor and ownership_enabled:
		var capacity := maxf(definition.battery_capacity_kwh, 1.0)
		var recovered := Powertrain.regenerated_kwh(force, longitudinal_speed, delta, definition.regenerative_efficiency, definition.regenerative_power_kw, (1.0 - fuel_level) * capacity)
		fuel_level = clampf(fuel_level + recovered / capacity, 0.0, 1.0)
		recovered_energy_kwh += recovered
		regeneration_active = recovered > 0.0

func _process(_delta: float) -> void:
	if not initialized:
		return
	var dist_km := speed_mps() * _delta * 0.001
	odometer_km += dist_km
	trip_km += dist_km
	if ownership_enabled:
		if ignition_on and fuel_level > 0.0:
			var total_force := 0.0
			for wheel in _vehicle_wheels:
				if wheel.use_as_traction:
					total_force += absf(wheel.engine_force)
			var load_fraction := clampf(total_force * maxf(definition.wheel_radius_m, 0.01) / maxf(definition.peak_torque_nm * absf(_total_drive_ratio(_is_reversing)) * definition.drivetrain_efficiency, 1.0), 0.0, 1.0)
			var burn := 0.00032 * maxf(load_fraction, 0.025) * _delta * _ecu_multiplier
			if definition.electric_motor:
				var mechanical_watts := 0.0
				for wheel in _vehicle_wheels:
					if wheel.use_as_traction:
						var wheel_mps := absf(wheel.get_rpm()) * TAU * definition.wheel_radius_m / 60.0
						mechanical_watts += absf(wheel.engine_force) * maxf(speed_mps(), wheel_mps)
				var draw := Powertrain.battery_draw_kwh(mechanical_watts, _delta, definition.electric_system_efficiency, 350.0)
				burn = draw / maxf(definition.battery_capacity_kwh, 1.0)
			burn = minf(burn, fuel_level)
			fuel_level -= burn
			fuel_consumed_trip_units += burn * (definition.battery_capacity_kwh if definition.electric_motor else 65.0)
		if dist_km > 0.0:
			tire_wear = clampf(tire_wear + dist_km * (0.0045 if current_surface_type != 0 else 0.0018), 0.0, 1.0)
		if _brake_input_live > 0.15 and speed_mps() > 2.0:
			brake_wear = clampf(brake_wear + _brake_input_live * speed_mps() * _delta * 0.000018, 0.0, 1.0)
	var cooling_damage := damage_front * 18.0
	var target_temp := 90.0 + _throttle * (7.0 + cooling_damage) if ignition_on else 35.0
	engine_temp_c = move_toward(engine_temp_c, target_temp, _delta * 2.5)
	_update_visual_animation(_delta)
	if _audio_controller != null and _audio_controller.has_method("set_surface_and_skid"):
		_audio_controller.set_surface_and_skid(current_surface_type, _skid_intensity)
	_audio_controller.set_vehicle_state(
		cruise_rpm,
		_throttle,
		speed_mps(),
		gear,
		ignition_on,
		(_indicator_side != 0 or hazard_lights_on),
		_is_reversing,
		Input.is_action_pressed("horn"),
		_shift_event
	)
	_shift_event = false

func _update_visual_animation(delta: float) -> void:
	if is_instance_valid(_infotainment):
		_infotainment_elapsed += delta
		if _infotainment_elapsed >= 0.1:
			_infotainment_elapsed = 0.0
			_infotainment.text = ("%d km/h\n%s   %d%%" % [roundi(speed_kmh()), get_gear_display(), roundi(fuel_level * 100.0)]) if ignition_on else ""
	if _steering_wheel_node != null:
		var lock_angle := definition.steering_turns_lock_to_lock * TAU * 0.5
		var steering_fraction := _steering / maxf(definition.maximum_steer_angle, 0.001)
		_steering_wheel_node.basis = _steering_wheel_base * Basis(definition.steering_axis.normalized(), steering_fraction * lock_angle)
	if _speed_needle_node != null:
		var needle_fraction := clampf(speed_kmh() / definition.speedometer_max_kmh, 0.0, 1.0)
		var sweep := deg_to_rad(-270.0) * needle_fraction
		_speed_needle_node.basis = _speed_needle_base * Basis(definition.needle_axis.normalized(), sweep)
	if _rpm_needle_node != null:
		var rpm_frac := clampf(cruise_rpm / maxf(definition.engine_redline_rpm, 1.0), 0.0, 1.0)
		_rpm_needle_node.basis = _rpm_needle_base * Basis(definition.needle_axis.normalized(), deg_to_rad(-240.0) * rpm_frac)
	if _fuel_needle_node != null:
		var fuel_sweep := deg_to_rad(-90.0) * clampf(fuel_level, 0.0, 1.0)
		_fuel_needle_node.basis = _fuel_needle_base * Basis(definition.needle_axis.normalized(), fuel_sweep)
	if _temp_needle_node != null:
		var temp_frac := clampf((engine_temp_c - 40.0) / 80.0, 0.0, 1.0)
		var temp_sweep := deg_to_rad(-90.0) * temp_frac
		_temp_needle_node.basis = _temp_needle_base * Basis(definition.needle_axis.normalized(), temp_sweep)
	if _throttle_pedal_node != null:
		_throttle_pedal_node.basis = _throttle_pedal_base * Basis(Vector3.RIGHT, deg_to_rad(-18.0 * _throttle))
	if _brake_pedal_node != null:
		_brake_pedal_node.basis = _brake_pedal_base * Basis(Vector3.RIGHT, deg_to_rad(-18.0 * _brake_input_live))
	var effective_wiper_mode := wiper_mode
	if wiper_mode == 4:
		effective_wiper_mode = 3 if _surface_wetness > 0.7 else (2 if _surface_wetness > 0.35 else (1 if _surface_wetness > 0.12 else 0))
	wipers_on = effective_wiper_mode > 0
	var sweep := 0.0
	if effective_wiper_mode > 0:
		var period := 3.0 if effective_wiper_mode == 1 else (1.35 if effective_wiper_mode == 2 else 0.82)
		_wiper_phase = fposmod(_wiper_phase + delta, period)
		var active_duration := minf(1.15, period)
		if _wiper_phase < active_duration:
			sweep = sin(PI * _wiper_phase / active_duration) * 0.85
	else:
		_wiper_phase = 0.0
	for wp in _wiper_pivots:
		if is_instance_valid(wp):
			wp.rotation.z = move_toward(wp.rotation.z, sweep, delta * 6.0)
	_door_anim = move_toward(_door_anim, 1.0 if doors_open else 0.0, delta * 2.8)
	if _door_left_node != null:
		_door_left_node.basis = _door_left_base * Basis(Vector3.UP, deg_to_rad(-55.0 * _door_anim - 4.0 * damage_left * (1.0 - _door_anim)))
	if _door_right_node != null:
		_door_right_node.basis = _door_right_base * Basis(Vector3.UP, deg_to_rad(55.0 * _door_anim + 4.0 * damage_right * (1.0 - _door_anim)))
	if _hood_node != null:
		_hood_node.basis = _hood_base * Basis(Vector3.RIGHT, deg_to_rad(44.0 * _door_anim + 7.0 * damage_front * (1.0 - _door_anim)))
	if _trunk_node != null:
		_trunk_node.basis = _trunk_base * Basis(Vector3.RIGHT, deg_to_rad(-48.0 * _door_anim - 5.0 * damage_rear * (1.0 - _door_anim)))

func _update_vehicle_lights(delta: float, brake_input: float) -> void:
	_indicator_time += delta
	if Input.is_action_just_pressed("indicator_left"):
		_indicator_side = -1 if _indicator_side != -1 else 0
	if Input.is_action_just_pressed("indicator_right"):
		_indicator_side = 1 if _indicator_side != 1 else 0
	var indicator_on := fmod(_indicator_time, 0.9) < 0.45
	for headlight in _headlights:
		headlight.visible = headlights_on
		headlight.spot_range = 115.0 if high_beam_on else 68.0
		headlight.light_energy = 2.5 if high_beam_on else 1.6
		headlight.spot_angle = 19.0 if high_beam_on else 28.0
	for brake_light in _brake_lights:
		brake_light.light_energy = 1.0 if brake_input > 0.02 else 0.0
	for index in range(_indicators.size()):
		var side := -1 if index == 0 else 1
		var lit := indicator_on and (hazard_lights_on or _indicator_side == side)
		_indicators[index].light_energy = 0.8 if lit else 0.0
	_set_lens_emission("headlamp", headlights_on, Color(0.95, 0.98, 1.0), 3.0)
	_set_lens_emission("tail", brake_input > 0.02 or headlights_on, Color(1.0, 0.06, 0.02), 3.2 if brake_input > 0.02 else 1.0)
	_set_lens_emission("reverse", _is_reversing, Color(0.96, 0.98, 1.0), 2.5)
	var left_sig := indicator_on and (hazard_lights_on or _indicator_side == (-1 if not _legacy_model_rotated else 1))
	var right_sig := indicator_on and (hazard_lights_on or _indicator_side == (1 if not _legacy_model_rotated else -1))
	_set_lens_emission("turn.front.left", left_sig, Color(1.0, 0.45, 0.02), 2.8)
	_set_lens_emission("turn.rear.left", left_sig, Color(1.0, 0.45, 0.02), 2.8)
	_set_lens_emission("turn.front.right", right_sig, Color(1.0, 0.45, 0.02), 2.8)
	_set_lens_emission("turn.rear.right", right_sig, Color(1.0, 0.45, 0.02), 2.8)

func toggle_high_beam() -> void:
	high_beam_on = not high_beam_on
	if high_beam_on:
		headlights_on = true

func toggle_cabin_light() -> void:
	cabin_light_on = not cabin_light_on
	if is_instance_valid(_cabin_light):
		_cabin_light.visible = _cabin_camera_active and cabin_light_on

func cycle_wipers() -> void:
	wiper_mode = (wiper_mode + 1) % 5
	_wiper_phase = 0.0
	wipers_on = wiper_mode in [1, 2, 3] or (wiper_mode == 4 and _surface_wetness > 0.12)

func get_wiper_mode_name() -> String:
	return ["OFF", "INT", "LOW", "HIGH", "AUTO"][clampi(wiper_mode, 0, 4)]

func toggle_cruise_control() -> void:
	if not ignition_on or _is_reversing or parking_brake_on:
		cruise_control_active = false
		return
	if cruise_control_active:
		cruise_control_active = false
	else:
		cruise_target_kmh = clampf(maxf(speed_kmh(), 30.0), 20.0, 180.0)
		cruise_control_active = true

func toggle_speed_limiter() -> void:
	speed_limiter_active = not speed_limiter_active
	if speed_limiter_active and speed_kmh() > 25.0:
		speed_limiter_kmh = clampf(roundf(speed_kmh() / 10.0) * 10.0, 30.0, 180.0)

func toggle_hazard_lights() -> void:
	hazard_lights_on = not hazard_lights_on

func adjust_speed_setpoint(delta_kmh: float) -> void:
	if cruise_control_active:
		cruise_target_kmh = clampf(cruise_target_kmh + delta_kmh, 20.0, 180.0)
	elif speed_limiter_active:
		speed_limiter_kmh = clampf(speed_limiter_kmh + delta_kmh, 20.0, 180.0)

func _set_lens_emission(key_substr: String, active: bool, col: Color, energy: float) -> void:
	for mat_name in _light_materials:
		if key_substr in String(mat_name).to_lower():
			var mat := _light_materials[mat_name] as StandardMaterial3D
			if mat != null:
				mat.emission_enabled = active
				mat.emission = col
				mat.emission_energy_multiplier = energy if active else 0.0

func apply_garage_tuning(power_mult: float, brake_mult: float, grip_mult: float) -> void:
	apply_extended_tuning(power_mult, brake_mult, grip_mult, _suspension_stiff_mult, _ride_height_offset, _final_drive_multiplier, _steer_sens_multiplier, _exhaust_multiplier)

func apply_extended_tuning(
	power_mult: float,
	brake_mult: float,
	grip_mult: float,
	susp_stiff_mult: float = 1.0,
	ride_height_delta: float = 0.0,
	final_drive_mult: float = 1.0,
	steer_sens_mult: float = 1.0,
	exhaust_mult: float = 1.0,
	ecu_mult: float = 1.0,
	turbo_mult: float = 1.0,
	weight_mult: float = 1.0,
	tire_compound: String = "Street"
) -> void:
	_power_multiplier = clampf(power_mult, 0.8, 1.6)
	_brake_multiplier = clampf(brake_mult, 0.8, 1.5)
	_grip_multiplier = clampf(grip_mult, 0.8, 1.4)
	_suspension_stiff_mult = clampf(susp_stiff_mult, 0.75, 1.45)
	_ride_height_offset = clampf(ride_height_delta, -0.04, 0.06)
	_final_drive_multiplier = clampf(final_drive_mult, 0.85, 1.25)
	_steer_sens_multiplier = clampf(steer_sens_mult, 0.75, 1.4)
	_exhaust_multiplier = clampf(exhaust_mult, 0.95, 1.15)
	_ecu_multiplier = clampf(ecu_mult, 0.90, 1.35)
	_turbo_multiplier = clampf(turbo_mult, 1.00, 1.45)
	_weight_multiplier = clampf(weight_mult, 0.80, 1.15)
	_tire_compound = tire_compound
	if definition == null:
		return
	mass = definition.mass_kg * _weight_multiplier
	var grip_scale := lerpf(1.0, definition.wet_grip_multiplier, _surface_wetness) * _grip_multiplier * _get_tire_compound_multiplier(current_surface_type) * (1.0 - maxf(tire_wear - 0.25, 0.0) * 0.38)
	for wheel in _vehicle_wheels:
		if is_instance_valid(wheel):
			wheel.wheel_friction_slip = definition.tire_friction_slip * grip_scale
			wheel.suspension_stiffness = definition.suspension_stiffness * _suspension_stiff_mult
			wheel.wheel_rest_length = maxf(0.08, definition.suspension_travel_m + _ride_height_offset)

func _get_tire_compound_multiplier(surf_type: int) -> float:
	match _tire_compound:
		"SemiSlick":
			return 0.76 if surf_type != 0 else 1.12
		"OffRoad":
			return 1.25 if surf_type != 0 else 0.94
	return 1.0

func set_caliper_color(color: Color) -> void:
	_caliper_color = color
	_caliper_custom = true
	if model == null:
		return
	_apply_slot_tint_recursive(model, ["caliper"], color, 0.45, 0.32)

func set_window_tint(tint_alpha: float) -> void:
	_window_tint = clampf(tint_alpha, 0.14, 0.82)
	if model == null:
		return
	_apply_glass_tint_recursive(model, _window_tint)

func _apply_glass_tint_recursive(parent: Node, tint_alpha: float) -> void:
	if parent is MeshInstance3D:
		var mi := parent as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var m := mi.get_active_material(s) as StandardMaterial3D
				if m == null:
					continue
				var nm := m.resource_name.to_lower()
				if "glass" in nm or "window" in nm or "windshield" in nm:
					var dup := m.duplicate() as StandardMaterial3D
					dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					var shade := clampf(0.75 - (tint_alpha - 0.22) * 0.85, 0.12, 0.80)
					dup.albedo_color = Color(shade * 0.88, shade * 0.96, shade, tint_alpha)
					mi.set_surface_override_material(s, dup)
	for c in parent.get_children():
		_apply_glass_tint_recursive(c, tint_alpha)

func set_license_plate(plate_text: String) -> void:
	var cleaned := plate_text.strip_edges().to_upper().substr(0, 14)
	if not cleaned.is_empty():
		license_plate = cleaned

# Damage is based on actual chassis contacts in the physics tick, not a
# render-frame speed difference (which also mistakes braking for an impact).
func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	_impact_cooldown = maxf(_impact_cooldown - state.step, 0.0)
	if not initialized or not ownership_enabled or not damage_enabled or _impact_cooldown > 0.0 or definition == null:
		return
	var impulses := {"front": 0.0, "rear": 0.0, "left": 0.0, "right": 0.0}
	var local_transform := state.transform.affine_inverse()
	for i in range(state.get_contact_count()):
		var normal := local_transform.basis * state.get_contact_local_normal(i)
		# Road support, bottoming-out and ordinary vertical suspension contacts
		# must not count as a crash.
		if absf(normal.normalized().y) > 0.72:
			continue
		var impulse := state.get_contact_impulse(i).length()
		if not is_finite(impulse) or impulse <= 0.0:
			continue
		var local_pos := local_transform * state.get_contact_local_position(i)
		var zone := _impact_zone(local_pos, normal)
		impulses[zone] = float(impulses[zone]) + impulse
	var best_zone := ""
	var best_impulse := 0.0
	for zone in impulses:
		if float(impulses[zone]) > best_impulse:
			best_impulse = float(impulses[zone])
			best_zone = zone
	if best_zone != "":
		_apply_collision_damage(best_zone, best_impulse / maxf(mass, 1.0))

func _impact_zone(local_pos: Vector3, local_normal: Vector3 = Vector3.ZERO) -> String:
	# Face normals distinguish a frontal corner contact from a side impact.
	# For glancing/diagonal faces, fall back to the point on the chassis.
	if absf(local_normal.z) > absf(local_normal.x) * 1.25:
		return "front" if local_pos.z < 0.0 else "rear"
	if absf(local_normal.x) > absf(local_normal.z) * 1.25:
		return "left" if local_pos.x < 0.0 else "right"
	var lateral := local_pos.x / maxf(definition.dimensions_m.x * 0.5, 0.1)
	var longitudinal := local_pos.z / maxf(definition.dimensions_m.z * 0.5, 0.1)
	if absf(longitudinal) >= absf(lateral):
		return "front" if longitudinal < 0.0 else "rear"
	return "left" if lateral < 0.0 else "right"

func _apply_collision_damage(zone: String, impact_mps: float) -> bool:
	if not damage_enabled or not ownership_enabled or _impact_cooldown > 0.0 or not is_finite(impact_mps) or impact_mps <= IMPACT_THRESHOLD_MPS:
		return false
	if zone not in ["front", "rear", "left", "right"]:
		return false
	# A mass-normalized impulse estimates the impact velocity change.
	var severity := clampf((impact_mps - IMPACT_THRESHOLD_MPS) / 28.0, 0.0, 0.65)
	match zone:
		"front": damage_front = clampf(damage_front + severity, 0.0, 1.0)
		"rear": damage_rear = clampf(damage_rear + severity, 0.0, 1.0)
		"left": damage_left = clampf(damage_left + severity, 0.0, 1.0)
		"right": damage_right = clampf(damage_right + severity, 0.0, 1.0)
	vehicle_health = clampf(vehicle_health - severity * 0.37, 0.20, 1.0)
	last_impact_zone = zone
	last_impact_kmh = impact_mps * 3.6
	_impact_cooldown = IMPACT_COOLDOWN_SECONDS
	return true

func _effective_power_health() -> float:
	return maxf(0.45, (0.72 + 0.28 * vehicle_health) * (1.0 - 0.35 * damage_front))

func _effective_brake_health() -> float:
	return maxf(0.45, (1.0 - maxf(brake_wear - 0.25, 0.0) * 0.40) * (1.0 - 0.24 * maxf(damage_front, damage_rear)))

func _damage_grip_scale(wheel_x: float) -> float:
	return 1.0 - 0.20 * (damage_left if wheel_x < 0.0 else damage_right)

func _damage_steering_bias(speed_ratio: float) -> float:
	# Limited bias instead of removing control. Fade it at low/very high speed.
	return (damage_left - damage_right) * 0.035 * clampf(speed_mps() / 2.0, 0.0, 1.0) * lerpf(1.0, 0.45, clampf(speed_ratio, 0.0, 1.0))

func get_damage_summary() -> String:
	var zones: Array[String] = []
	for pair in [["FRONT", damage_front], ["REAR", damage_rear], ["LEFT", damage_left], ["RIGHT", damage_right]]:
		if float(pair[1]) >= 0.10:
			zones.append("%s %d%%" % [pair[0], roundi(float(pair[1]) * 100.0)])
	return " / ".join(zones)

func repair_vehicle(full_service: bool = true) -> void:
	vehicle_health = 1.0
	damage_front = 0.0
	damage_rear = 0.0
	damage_left = 0.0
	damage_right = 0.0
	last_impact_kmh = 0.0
	last_impact_zone = ""
	_impact_cooldown = 0.0
	if full_service:
		tire_wear = 0.0
		brake_wear = 0.0
	if definition != null:
		set_surface_wetness(_surface_wetness)

func set_wheel_style(style_idx: int) -> void:
	_wheel_style = clampi(style_idx, 0, 3)
	match _wheel_style:
		0:
			set_wheel_finish(Color(0.84, 0.86, 0.88), 0.88, 0.20)
		1:
			set_wheel_finish(Color(0.32, 0.35, 0.39), 0.92, 0.18)
		2:
			set_wheel_finish(Color(0.68, 0.54, 0.32), 0.90, 0.22)
		3:
			set_wheel_finish(Color(0.10, 0.11, 0.13), 0.35, 0.42)

func set_wheel_finish(color: Color, metallic: float = 0.88, roughness: float = 0.22) -> void:
	_wheel_color = color
	_wheel_custom = true
	if model == null:
		return
	_apply_slot_tint_recursive(model, ["alloy", "steel", "wheel"], color, metallic, roughness)

func set_interior_tint(color: Color) -> void:
	_interior_color = color
	_interior_custom = true
	if model == null:
		return
	_apply_slot_tint_recursive(model, ["seat", "interior", "carpet"], color, 0.05, 0.72)

func _apply_slot_tint_recursive(parent: Node, keywords: Array[String], color: Color, metallic: float, roughness: float) -> void:
	if parent is MeshInstance3D:
		var mi := parent as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var m := mi.get_active_material(s) as StandardMaterial3D
				if m == null:
					continue
				var nm := m.resource_name.to_lower()
				var hit := false
				for kw in keywords:
					if kw in nm and not "paint" in nm:
						hit = true
						break
				if hit:
					var dup := m.duplicate() as StandardMaterial3D
					dup.albedo_color = color
					dup.metallic = metallic
					dup.roughness = roughness
					mi.set_surface_override_material(s, dup)
	for c in parent.get_children():
		_apply_slot_tint_recursive(c, keywords, color, metallic, roughness)

func reset_to_stock_tuning() -> void:
	_paint_custom = false
	_wheel_custom = false
	_interior_custom = false
	_caliper_custom = false
	_paint_metallic = 0.35
	_paint_roughness = 0.22
	_paint_clearcoat = 0.88
	_window_tint = 0.22
	_wheel_style = 0
	apply_extended_tuning(1.0, 1.0, 1.0, 1.0, 0.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, "Street")
	if model != null and route_world != null and definition != null:
		build(route_world, definition)

func get_customization() -> Dictionary:
	return {
		"paint_custom": _paint_custom,
		"paint_r": _paint_color.r,
		"paint_g": _paint_color.g,
		"paint_b": _paint_color.b,
		"metallic": _paint_metallic,
		"roughness": _paint_roughness,
		"clearcoat": _paint_clearcoat,
		"wheel_custom": _wheel_custom,
		"wheel_r": _wheel_color.r,
		"wheel_g": _wheel_color.g,
		"wheel_b": _wheel_color.b,
		"wheel_style": _wheel_style,
		"interior_custom": _interior_custom,
		"interior_r": _interior_color.r,
		"interior_g": _interior_color.g,
		"interior_b": _interior_color.b,
		"caliper_custom": _caliper_custom,
		"caliper_r": _caliper_color.r,
		"caliper_g": _caliper_color.g,
		"caliper_b": _caliper_color.b,
		"window_tint": _window_tint,
		"license_plate": license_plate,
		"power_mult": _power_multiplier,
		"brake_mult": _brake_multiplier,
		"grip_mult": _grip_multiplier,
		"susp_stiff_mult": _suspension_stiff_mult,
		"ride_height_offset": _ride_height_offset,
		"final_drive_mult": _final_drive_multiplier,
		"steer_sens_mult": _steer_sens_multiplier,
		"exhaust_mult": _exhaust_multiplier,
		"ecu_mult": _ecu_multiplier,
		"turbo_mult": _turbo_multiplier,
		"weight_mult": _weight_multiplier,
		"tire_compound": _tire_compound,
		"driving_profile": driving_profile,
		"vehicle_health": vehicle_health,
		"damage_front": damage_front,
		"damage_rear": damage_rear,
		"damage_left": damage_left,
		"damage_right": damage_right,
		"tire_wear": tire_wear,
		"brake_wear": brake_wear,
		"fuel_level": fuel_level,
		"odometer_km": odometer_km,
	}

func apply_customization(data: Dictionary) -> void:
	if data.is_empty():
		return
	driving_profile = clampi(int(data.get("driving_profile", DrivingProfile.SIMULATION)), 0, 3)
	vehicle_health = clampf(float(data.get("vehicle_health", 1.0)), 0.2, 1.0)
	damage_front = clampf(float(data.get("damage_front", 0.0)), 0.0, 1.0)
	damage_rear = clampf(float(data.get("damage_rear", 0.0)), 0.0, 1.0)
	damage_left = clampf(float(data.get("damage_left", 0.0)), 0.0, 1.0)
	damage_right = clampf(float(data.get("damage_right", 0.0)), 0.0, 1.0)
	tire_wear = clampf(float(data.get("tire_wear", 0.0)), 0.0, 1.0)
	brake_wear = clampf(float(data.get("brake_wear", 0.0)), 0.0, 1.0)
	fuel_level = clampf(float(data.get("fuel_level", fuel_level)), 0.0, 1.0)
	odometer_km = maxf(float(data.get("odometer_km", odometer_km)), 0.0)
	set_license_plate(String(data.get("license_plate", license_plate)))
	apply_extended_tuning(
		float(data.get("power_mult", 1.0)),
		float(data.get("brake_mult", 1.0)),
		float(data.get("grip_mult", 1.0)),
		float(data.get("susp_stiff_mult", 1.0)),
		float(data.get("ride_height_offset", 0.0)),
		float(data.get("final_drive_mult", 1.0)),
		float(data.get("steer_sens_mult", 1.0)),
		float(data.get("exhaust_mult", 1.0)),
		float(data.get("ecu_mult", 1.0)),
		float(data.get("turbo_mult", 1.0)),
		float(data.get("weight_mult", 1.0)),
		String(data.get("tire_compound", "Street"))
	)
	_paint_metallic = float(data.get("metallic", _paint_metallic))
	_paint_roughness = float(data.get("roughness", _paint_roughness))
	_paint_clearcoat = float(data.get("clearcoat", _paint_clearcoat))
	set_paint_finish(_paint_metallic, _paint_roughness, _paint_clearcoat)
	if bool(data.get("paint_custom", false)):
		set_paint_color(Color(float(data.get("paint_r", 0.88)), float(data.get("paint_g", 0.42)), float(data.get("paint_b", 0.12))))
	if bool(data.get("wheel_custom", false)):
		set_wheel_finish(Color(float(data.get("wheel_r", 0.82)), float(data.get("wheel_g", 0.84)), float(data.get("wheel_b", 0.86))))
	elif data.has("wheel_style"):
		_wheel_style = int(data.get("wheel_style", 0))
	if bool(data.get("interior_custom", false)):
		set_interior_tint(Color(float(data.get("interior_r", 0.25)), float(data.get("interior_g", 0.23)), float(data.get("interior_b", 0.22))))
	if bool(data.get("caliper_custom", false)):
		set_caliper_color(Color(float(data.get("caliper_r", 0.85)), float(data.get("caliper_g", 0.14)), float(data.get("caliper_b", 0.12))))
	if data.has("window_tint"):
		set_window_tint(float(data.get("window_tint", 0.22)))

func set_paint_finish(metallic: float, roughness: float, clearcoat: float) -> void:
	_paint_metallic = metallic
	_paint_roughness = roughness
	_paint_clearcoat = clearcoat
	if model == null:
		return
	_apply_paint_finish_recursive(model, metallic, roughness, clearcoat)

func _apply_paint_finish_recursive(parent: Node, metallic: float, roughness: float, clearcoat: float) -> void:
	if parent is MeshInstance3D:
		var mesh_instance := parent as MeshInstance3D
		if mesh_instance.mesh != null:
			for surface in range(mesh_instance.mesh.get_surface_count()):
				var material := mesh_instance.get_active_material(surface) as StandardMaterial3D
				if material != null and definition.customizable_material_slots.has(material.resource_name):
					var paint := material.duplicate() as StandardMaterial3D
					paint.metallic = metallic
					paint.roughness = roughness
					paint.clearcoat_enabled = clearcoat > 0.05
					paint.clearcoat = clearcoat
					mesh_instance.set_surface_override_material(surface, paint)
	for child in parent.get_children():
		_apply_paint_finish_recursive(child, metallic, roughness, clearcoat)

func set_paint_color(color: Color) -> void:
	if model == null or definition == null:
		push_error("Cannot apply vehicle paint before the vehicle model is initialized.")
		return
	if _apply_paint_color_recursive(model, color):
		_paint_color = color
		_paint_custom = true
	else:
		push_error("Vehicle has no matching customizable paint material: " + String(definition.identifier))

enum DrivingProfile { ARCADE, SIMULATION, HARDCORE, REALISTIC }

var driving_profile: int = DrivingProfile.SIMULATION
var _power_multiplier := 1.0
var _brake_multiplier := 1.0
var _grip_multiplier := 1.0
var _suspension_stiff_mult := 1.0
var _ride_height_offset := 0.0
var _final_drive_multiplier := 1.0
var _steer_sens_multiplier := 1.0
var _exhaust_multiplier := 1.0
var _ecu_multiplier := 1.0
var _turbo_multiplier := 1.0
var _weight_multiplier := 1.0
var _tire_compound := "Street"
var _wheel_style := 0
var _wheel_color := Color(0.82, 0.84, 0.86)
var _wheel_custom := false
var _interior_color := Color(0.75, 0.72, 0.68)
var _interior_custom := false
var _caliper_color := Color(0.85, 0.14, 0.12)
var _caliper_custom := false
var _window_tint := 0.22
var vehicle_health := 1.0
var tire_wear := 0.0
var brake_wear := 0.0
var license_plate := "MH 12 AX 2026"
var damage_front := 0.0
var damage_rear := 0.0
var damage_left := 0.0
var damage_right := 0.0
var last_impact_kmh := 0.0
var last_impact_zone := ""
var _impact_cooldown := 0.0
var _mirror_viewport: SubViewport = null
var _mirror_cam: Camera3D = null
var _mirror_material: StandardMaterial3D = null

func _ensure_mirror_rig() -> void:
	if _mirror_viewport != null:
		return
	_mirror_viewport = SubViewport.new()
	_mirror_viewport.name = "RearMirrorViewport"
	_mirror_viewport.size = Vector2i(320, 144)
	_mirror_viewport.own_world_3d = false
	_mirror_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_mirror_cam = Camera3D.new()
	_mirror_cam.name = "RearMirrorCamera"
	_mirror_cam.fov = 58.0
	_mirror_cam.cull_mask = _mirror_cam.cull_mask & ~PLAYER_RENDER_LAYER
	_mirror_cam.current = true
	_mirror_viewport.add_child(_mirror_cam)
	add_child(_mirror_viewport)

	_mirror_material = StandardMaterial3D.new()
	_mirror_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mirror_material.albedo_texture = _mirror_viewport.get_texture()
	_mirror_material.uv1_scale = Vector3(-1.0, 1.0, 1.0)
	_mirror_material.uv1_offset = Vector3(1.0, 0.0, 0.0)

	var cabin_light := OmniLight3D.new()
	cabin_light.name = "CockpitAmbientLight"
	cabin_light.light_color = Color(1.0, 0.88, 0.72)
	cabin_light.light_energy = 0.28
	cabin_light.visible = false
	cabin_light.omni_range = 1.4
	cabin_light.position = Vector3(0.0, definition.dimensions_m.y * 0.76, -0.1)
	add_child(cabin_light)
	_cabin_light = cabin_light

	var mirror_quad := MeshInstance3D.new()
	mirror_quad.name = "RearMirrorGlass"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.22, 0.065)
	quad.material = _mirror_material
	mirror_quad.mesh = quad
	mirror_quad.layers = PLAYER_RENDER_LAYER
	mirror_quad.visible = false
	# Center inside the windshield top-center interior mirror housing
	var eye := Geometry.driver_eye(definition, _legacy_model_rotated)
	mirror_quad.position = Vector3(0.0, eye.y + 0.066, eye.z - 0.48)
	mirror_quad.rotation_degrees = Vector3(-10.0, -8.0, 0.0)
	add_child(mirror_quad)
	_mirror_quad = mirror_quad

func _prepare_paint_materials(parent: Node) -> void:
	_ensure_mirror_rig()
	if parent is MeshInstance3D:
		var mesh_instance := parent as MeshInstance3D
		mesh_instance.layers = PLAYER_RENDER_LAYER
		if mesh_instance.mesh != null:
			for surface in range(mesh_instance.mesh.get_surface_count()):
				var material := mesh_instance.get_active_material(surface) as StandardMaterial3D
				if material == null:
					continue
				var mat_name := material.resource_name.to_lower()
				if "mirror" in mat_name and _mirror_material != null:
					# Mirror textures are only applied to the dedicated cockpit display.
					pass
				elif ".light." in mat_name:
					var lmat := material.duplicate() as StandardMaterial3D
					mesh_instance.set_surface_override_material(surface, lmat)
					_light_materials[material.resource_name] = lmat
				elif "reflector" in mat_name or "chrome" in mat_name:
					var chrome := material.duplicate() as StandardMaterial3D
					chrome.metallic = 0.96
					chrome.roughness = 0.06
					mesh_instance.set_surface_override_material(surface, chrome)
				elif "glass" in mat_name or "window" in mat_name or "windshield" in mat_name:
					var glass := material.duplicate() as StandardMaterial3D
					glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					glass.albedo_color = Color(0.72, 0.84, 0.92, 0.22)
					glass.roughness = 0.06
					glass.metallic = 0.15
					glass.cull_mode = BaseMaterial3D.CULL_DISABLED
					mesh_instance.set_surface_override_material(surface, glass)
				elif definition.customizable_material_slots.has(material.resource_name):
					var paint := material.duplicate() as StandardMaterial3D
					paint.clearcoat_enabled = true
					paint.clearcoat = 0.88
					paint.clearcoat_roughness = 0.08
					paint.metallic = 0.35
					paint.roughness = 0.22
					mesh_instance.set_surface_override_material(surface, paint)
	for child in parent.get_children():
		_prepare_paint_materials(child)

func _apply_paint_color_recursive(parent: Node, color: Color) -> bool:
	var applied := false
	if parent is MeshInstance3D:
		var mesh_instance := parent as MeshInstance3D
		if mesh_instance.mesh != null:
			for surface in range(mesh_instance.mesh.get_surface_count()):
				var material := mesh_instance.get_active_material(surface) as StandardMaterial3D
				if material == null or not definition.customizable_material_slots.has(material.resource_name):
					continue
				var paint := material.duplicate() as StandardMaterial3D
				paint.albedo_color = color
				mesh_instance.set_surface_override_material(surface, paint)
				applied = true
	for child in parent.get_children():
		applied = _apply_paint_color_recursive(child, color) or applied
	return applied

func reset_to_route() -> void:
	if route_world == null:
		global_position = Vector3(0.0, 1.2, 20.0)
		global_rotation = Vector3.ZERO
	else:
		var start: Vector3 = route_world.get_start_position()
		var route_length: float = route_world.route.get_baked_length()
		var forward: Vector3 = route_world.get_forward_at(route_length * 0.5)
		var side := Vector3(-forward.z, 0.0, forward.x).normalized()
		global_position = start - side * 1.85 + Vector3.UP * 0.05
		global_basis = Basis.looking_at(forward, Vector3.UP)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	sleeping = false
	engine_force = 0.0
	brake = 0.0
	_throttle = 0.0
	_steering = 0.0
	_is_reversing = false
	gear = 1
	_boost = 0.0
	_stall_timer = 0.0
	_shift_cooldown = 0.0
	cruise_rpm = (0.0 if definition.electric_motor else definition.engine_idle_rpm) if definition != null else 850.0
