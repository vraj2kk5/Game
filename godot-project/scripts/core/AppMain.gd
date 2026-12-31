extends Node3D

var world
var vehicle
var camera_rig
var hud
var main_menu
var _vehicle_definitions: Array[VehicleDefinition] = []
var _vehicle_index := 0
var _capture_in_progress := false
var _road_wetness := 0.0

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
	var traffic = load("res://scripts/world/TrafficManager.gd").new()
	add_child(traffic)
	traffic.setup(world, vehicle)
	main_menu = load("res://scripts/ui/MainMenu.gd").new()
	add_child(main_menu)
	main_menu.setup(_vehicle_definitions, _vehicle_index)
	main_menu.vehicle_selected.connect(func(id: StringName) -> void:
		_vehicle_index = _find_vehicle_index(id)
		vehicle.build(world, _vehicle_definitions[_vehicle_index])
		vehicle.reset_to_route()
		camera_rig.bind(vehicle)
		hud.bind(vehicle)
	)
	main_menu.paint_selected.connect(func(c: Color) -> void:
		if vehicle != null:
			vehicle.set_paint_color(c)
	)
	main_menu.profile_selected.connect(func(p: int) -> void:
		if vehicle != null:
			vehicle.driving_profile = p
	)
	main_menu.time_toggled.connect(func() -> void:
		if world != null:
			world.set_night_mode(not world_environment_is_night())
	)
	main_menu.weather_toggled.connect(func() -> void:
		if world != null:
			_road_wetness = 1.0 - _road_wetness
			world.set_road_wetness(_road_wetness)
			if vehicle != null:
				vehicle.set_surface_wetness(_road_wetness)
	)

	hud = load("res://scripts/ui/HUD.gd").new()
	add_child(hud)
	hud.bind(vehicle)
	vehicle.reset_to_route()
	if OS.has_feature("debug"):
		call_deferred("_apply_debug_capture_arguments")

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and main_menu != null:
		main_menu.toggle_menu()
		return
	if event.is_action_pressed("reset_vehicle") and vehicle != null:
		vehicle.reset_to_route()
	if event.is_action_pressed("capture_screenshot", false) and OS.has_feature("debug"):
		_capture_viewport_screenshot("manual")
	if event.is_action_pressed("wet_road_toggle") and world != null:
		_road_wetness = 1.0 - _road_wetness
		world.set_road_wetness(_road_wetness)
		if vehicle != null:
			vehicle.set_surface_wetness(_road_wetness)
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
	next_vehicle.set_surface_wetness(_road_wetness)
	next_vehicle.global_transform = previous_vehicle.global_transform
	next_vehicle.linear_velocity = previous_vehicle.linear_velocity
	next_vehicle.angular_velocity = previous_vehicle.angular_velocity
	vehicle = next_vehicle
	if camera_rig != null:
		camera_rig.queue_free()
	camera_rig = load("res://scripts/cameras/CameraRig.gd").new()
	add_child(camera_rig)
	camera_rig.bind(vehicle)
	var traffic = load("res://scripts/world/TrafficManager.gd").new()
	add_child(traffic)
	traffic.setup(world, vehicle)
	main_menu = load("res://scripts/ui/MainMenu.gd").new()
	add_child(main_menu)
	main_menu.setup(_vehicle_definitions, _vehicle_index)
	main_menu.vehicle_selected.connect(func(id: StringName) -> void:
		_vehicle_index = _find_vehicle_index(id)
		vehicle.build(world, _vehicle_definitions[_vehicle_index])
		vehicle.reset_to_route()
		camera_rig.bind(vehicle)
		hud.bind(vehicle)
	)
	main_menu.paint_selected.connect(func(c: Color) -> void:
		if vehicle != null:
			vehicle.set_paint_color(c)
	)
	main_menu.profile_selected.connect(func(p: int) -> void:
		if vehicle != null:
			vehicle.driving_profile = p
	)
	main_menu.time_toggled.connect(func() -> void:
		if world != null:
			world.set_night_mode(not world_environment_is_night())
	)
	main_menu.weather_toggled.connect(func() -> void:
		if world != null:
			_road_wetness = 1.0 - _road_wetness
			world.set_road_wetness(_road_wetness)
			if vehicle != null:
				vehicle.set_surface_wetness(_road_wetness)
	)
	hud.bind(vehicle)
	previous_vehicle.queue_free()

func world_environment_is_night() -> bool:
	return world.world_environment.environment.sky == world.night_sky

func _apply_debug_capture_arguments() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.has("--capture-screenshot"):
		await get_tree().create_timer(1.0).timeout
		if not await _capture_viewport_screenshot("launch"):
			get_tree().quit(1)
			return
		get_tree().quit()
	elif arguments.has("--capture-screenshots"):
		await get_tree().create_timer(1.0).timeout
		if not await _capture_viewport_screenshot("third_person"):
			get_tree().quit(1)
			return
		camera_rig.set_mode("cockpit")
		if not await _capture_viewport_screenshot("cockpit"):
			get_tree().quit(1)
			return
		get_tree().quit()

func _capture_viewport_screenshot(label: String) -> bool:
	if DisplayServer.get_name() == "headless":
		push_error("Gameplay screenshots require a graphical Godot run; headless captures are disabled.")
		return false
	if _capture_in_progress:
		push_warning("A gameplay screenshot is already being written.")
		return false
	_capture_in_progress = true
	await RenderingServer.frame_post_draw

	var directory := ProjectSettings.globalize_path("user://diagnostics")
	if not DirAccess.dir_exists_absolute(directory):
		var directory_error := DirAccess.make_dir_recursive_absolute(directory)
		if directory_error != OK:
			push_error("Cannot create screenshot directory %s (error %d)." % [directory, directory_error])
			_capture_in_progress = false
			return false

	var viewport_texture := get_viewport().get_texture()
	if viewport_texture == null:
		push_error("Cannot capture a gameplay screenshot: the main viewport has no texture.")
		_capture_in_progress = false
		return false
	var image := viewport_texture.get_image()
	if image == null or image.is_empty():
		push_error("Cannot capture a gameplay screenshot: the rendered viewport image is empty.")
		_capture_in_progress = false
		return false

	var filename := "gameplay_%s_%d.png" % [label, Time.get_ticks_usec()]
	var output_path := directory.path_join(filename)
	var save_error := image.save_png(output_path)
	_capture_in_progress = false
	if save_error != OK:
		push_error("Cannot save gameplay screenshot %s (error %d)." % [output_path, save_error])
		return false
	print("GAMEPLAY_SCREENSHOT_SAVED: ", output_path)
	return true

