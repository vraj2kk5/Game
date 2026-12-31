extends SceneTree

var failures: Array[String] = []

func _init() -> void:
	check_file("res://scripts/vehicles/VehicleController.gd")
	check_file("res://scripts/cameras/CameraRig.gd")
	check_file("res://scripts/world/WorldBuilder.gd")
	check_file("res://assets/vehicles/sports_uncompressed.glb")
	check_file("res://assets/environment/building-a.glb")
	check_file("res://assets/environment/tree.glb")

	if failures.is_empty():
		print("SCENE_VALIDATION_PASS")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		print("SCENE_VALIDATION_FAIL")
		quit(1)

func check_file(path: String) -> void:
	if not ResourceLoader.exists(path):
		failures.append("Missing required resource: " + path)
