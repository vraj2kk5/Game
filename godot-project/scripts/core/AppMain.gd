extends Node3D

var world
var vehicle
var camera_rig
var hud
var _vehicle_definitions: Array[VehicleDefinition] = []
var _vehicle_index := 0

func _ready() -> void:
	var input_manager = load("res://scripts/core/InputManager.gd").new()
	add_child(input_manager)
	world = load("res://scripts/world/WorldBuilder.gd").new()
	add_child(world)
	world.build()

	_vehicle_definitions = VehicleRegistry.all_definitions()
	if _vehicle_definitions.is_empty():
		push_error("Vehicle registry is empty; cannot start the driving scene.")
		return
	vehicle = load("res://scripts/vehicles/VehicleController.gd").new()
	add_child(vehicle)
	_vehicle_index = _find_vehicle_index(VehicleRegistry.DEFAULT_VEHICLE)
	vehicle.build(world, _vehicle_definitions[_vehicle_index])
	var start_position: Vector3 = world.get_start_position()
	var route_forward: Vector3 = world.get_forward_at(world.route.get_baked_length() * 0.5)
	vehicle.position = start_position + Vector3.UP * 1.0
	vehicle.rotation.y = atan2(-route_forward.x, -route_forward.z)

	camera_rig = load("res://scripts/cameras/CameraRig.gd").new()
	add_child(camera_rig)
	camera_rig.bind(vehicle)

	hud = load("res://scripts/ui/HUD.gd").new()
	add_child(hud)
	hud.bind(vehicle)
	vehicle.reset_to_route()
	if OS.has_feature("debug"):
		_apply_debug_capture_arguments()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("reset_vehicle") and vehicle != null:
		vehicle.reset_to_route()
	if event.is_action_pressed("day_night") and world != null:
		world.set_night_mode(not world_environment_is_night())
	if event.is_action_pressed("vehicle_next"):
		_switch_vehicle()

func _find_vehicle_index(identifier: StringName) -> int:
	for index in range(_vehicle_definitions.size()):
		if _vehicle_definitions[index].identifier == identifier:
			return index
	return 0

func _switch_vehicle() -> void:
	if _vehicle_definitions.size() < 2:
		return
	_vehicle_index = (_vehicle_index + 1) % _vehicle_definitions.size()
	var next_vehicle := load("res://scripts/vehicles/VehicleController.gd").new() as VehicleController
	add_child(next_vehicle)
	next_vehicle.build(world, _vehicle_definitions[_vehicle_index])
	if not next_vehicle.initialized:
		next_vehicle.queue_free()
		_vehicle_index = (_vehicle_index - 1 + _vehicle_definitions.size()) % _vehicle_definitions.size()
		return
	var previous_vehicle: VehicleController = vehicle
	previous_vehicle.freeze = true
	previous_vehicle.collision_layer = 0
	previous_vehicle.collision_mask = 0
	next_vehicle.reset_to_route()
	next_vehicle.global_transform = previous_vehicle.global_transform
	next_vehicle.linear_velocity = previous_vehicle.linear_velocity
	next_vehicle.angular_velocity = previous_vehicle.angular_velocity
	vehicle = next_vehicle
	if camera_rig != null:
		camera_rig.queue_free()
	camera_rig = load("res://scripts/cameras/CameraRig.gd").new()
	add_child(camera_rig)
	camera_rig.bind(vehicle)
	hud.bind(vehicle)
	previous_vehicle.queue_free()

func world_environment_is_night() -> bool:
	return world.world_environment.environment.sky == world.night_sky

func _apply_debug_capture_arguments() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument == "--capture-screenshots":
			await get_tree().create_timer(1.0).timeout
			var dir := ProjectSettings.globalize_path("user://diagnostics")
			DirAccess.make_dir_recursive_absolute(dir)
			await get_tree().process_frame
			var image := get_viewport().get_texture().get_image()
			if image != null:
				image.save_png(dir + "/third_person.png")
			camera_rig.set_mode("cockpit")
			await get_tree().process_frame
			image = get_viewport().get_texture().get_image()
			if image != null:
				image.save_png(dir + "/cockpit.png")

