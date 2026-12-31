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
	vehicle.position = Vector3(0, 1.2, 20)
	add_child(vehicle)
	vehicle.build()

	camera_rig = load("res://scripts/cameras/CameraRig.gd").new()
	add_child(camera_rig)
	camera_rig.bind(vehicle)

	hud = load("res://scripts/ui/HUD.gd").new()
	add_child(hud)
	hud.bind(vehicle)

	if OS.has_feature("debug"):
		_apply_debug_capture_arguments()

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

