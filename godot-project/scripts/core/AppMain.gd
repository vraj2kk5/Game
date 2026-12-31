extends Node3D

var world
var vehicle
var camera_rig
var hud

func _ready() -> void:
	var input_manager = load("res://scripts/core/InputManager.gd").new()
	add_child(input_manager)
	world = load("res://scripts/world/WorldBuilder.gd").new()
	add_child(world)
	world.build()

	vehicle = load("res://scripts/vehicles/VehicleController.gd").new()
	add_child(vehicle)
	vehicle.build(world)
	var start_position: Vector3 = world.get_start_position()
	var route_forward: Vector3 = world.get_forward_at(2000.0)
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

