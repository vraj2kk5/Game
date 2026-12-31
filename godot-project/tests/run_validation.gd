extends SceneTree

var failures: Array[String] = []

func _init() -> void:
	call_deferred("_run_validation")

func _run_validation() -> void:
	check_file("res://scripts/vehicles/VehicleController.gd")
	check_file("res://scripts/cameras/CameraRig.gd")
	check_file("res://scripts/world/WorldBuilder.gd")
	check_file("res://assets/vehicles/sports_uncompressed.glb")
	check_file("res://assets/environment/building-a.glb")
	check_file("res://assets/environment/tree.glb")
	check_file("res://assets/materials/asphalt/Asphalt013_1K-JPG_Color.jpg")
	check_file("res://assets/materials/terrain/Ground037_1K-JPG_Color.jpg")
	check_file("res://assets/materials/rock/Rock030_1K-JPG_Color.jpg")
	check_file("res://assets/environment/kloppenheim_06_puresky_1k.hdr")
	var input_manager = load("res://scripts/core/InputManager.gd").new()
	root.add_child(input_manager)
	await process_frame
	await validate_generated_world()
	await physics_frame
	await validate_vehicle()
	for child in root.get_children():
		child.queue_free()
	await process_frame

	if failures.is_empty():
		print("SCENE_VALIDATION_PASS")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		print("SCENE_VALIDATION_FAIL")
		quit(1)

func validate_generated_world() -> void:
	var world_builder = load("res://scripts/world/WorldBuilder.gd").new()
	world_builder.name = "WorldBuilder"
	root.add_child(world_builder)
	world_builder.build()
	await physics_frame

	var route_length: float = world_builder.route.get_baked_length()
	print("ROUTE_LENGTH_M: ", route_length)
	check(route_length >= 3000.0 and route_length <= 5000.0, "Spline route is outside the 3-5 km requirement.")
	check(world_builder.get_node_or_null("DrivableRoute") is Path3D, "Curve3D is not attached to a Path3D.")
	var asphalt := world_builder.get_node_or_null("SplineRoad/Asphalt/RoadCollision") as CollisionShape3D
	check(asphalt != null and asphalt.shape != null, "Spline road mesh has no matching collision.")
	var asphalt_body: StaticBody3D = world_builder.get_node("SplineRoad/Asphalt")
	var ray_origin: Vector3 = world_builder.get_start_position() + Vector3.UP * 8.0
	var ray_query := PhysicsRayQueryParameters3D.create(ray_origin, ray_origin - Vector3.UP * 16.0)
	var road_hit: Dictionary = world_builder.get_world_3d().direct_space_state.intersect_ray(ray_query)
	check(not road_hit.is_empty() and road_hit.collider == asphalt_body, "Road collision was not raycastable at the spawn point.")
	var terrain := world_builder.get_node_or_null("HeightfieldTerrain") as StaticBody3D
	var terrain_collision := terrain.get_node_or_null("TerrainCollision") as CollisionShape3D if terrain != null else null
	check(terrain_collision != null and terrain_collision.shape != null, "Heightfield terrain has no collision.")
	var terrain_ray_start := Vector3(350.0, 100.0, 0.0)
	var terrain_query := PhysicsRayQueryParameters3D.create(terrain_ray_start, terrain_ray_start - Vector3.UP * 200.0)
	var terrain_hit: Dictionary = world_builder.get_world_3d().direct_space_state.intersect_ray(terrain_query)
	check(not terrain_hit.is_empty() and terrain_hit.collider == terrain, "Heightfield collision was not raycastable.")
	var ground := world_builder.get_node_or_null("HeightfieldTerrain/GrassAndSoil") as MeshInstance3D
	check(ground != null and ground.mesh != null and ground.mesh.get_aabb().size.y > 15.0, "Terrain is flat or its heightfield mesh is missing.")
	var ground_material := ground.mesh.surface_get_material(0) as StandardMaterial3D if ground != null and ground.mesh.get_surface_count() > 0 else null
	check(ground_material != null and ground_material.albedo_texture != null and ground_material.normal_enabled and ground_material.ao_enabled and ground_material.heightmap_enabled, "Terrain is missing its PBR maps.")
	var road_mesh := (asphalt.get_parent().get_child(0) as MeshInstance3D).mesh if asphalt != null else null
	var road_material := road_mesh.surface_get_material(0) as StandardMaterial3D if road_mesh != null else null
	check(road_material != null and road_material.albedo_texture != null and road_material.normal_enabled and road_material.roughness_texture != null and road_material.heightmap_enabled, "Road is missing its PBR maps.")
	var reflections := world_builder.get_node_or_null("RoadsideReflectionProbe") as ReflectionProbe
	check(reflections != null, "Roadside reflection probe was not generated.")
	check(world_builder.get_node_or_null("SplineRoad/HighwayConcreteMedian") is MultiMeshInstance3D, "Divided highway section was not generated.")
	var intersection_count := 0
	for child in world_builder.get_node("SplineRoad").get_children():
		if child.name.ends_with("_Road") and child.name.begins_with("Intersection_"):
			intersection_count += 1
	check(intersection_count == 2, "Connected side-road intersections were not generated.")
	world_builder.set_night_mode(true)
	check(world_builder.world_environment.environment.sky == world_builder.night_sky, "Night lighting did not switch.")
	world_builder.set_night_mode(false)

func validate_vehicle() -> void:
	var vehicle = load("res://scripts/vehicles/VehicleController.gd").new()
	root.add_child(vehicle)
	var world_builder = root.get_node_or_null("WorldBuilder")
	if world_builder == null:
		return
	vehicle.build(world_builder)
	vehicle.reset_to_route()
	var wheel_count := 0
	for child in vehicle.get_children():
		if child is VehicleWheel3D:
			wheel_count += 1
	check(wheel_count == 4, "Vehicle is missing one or more physics wheels.")
	var engine_audio := vehicle.get_node_or_null("EngineAudio") as AudioStreamPlayer
	check(engine_audio != null and engine_audio.stream is AudioStreamGenerator, "RPM engine audio generator is missing.")
	check(vehicle.global_position.distance_to(world_builder.get_start_position()) < 2.0, "Vehicle reset did not return it to the route.")
	Input.action_press("accelerate")
	var max_speed := 0.0
	for _frame in range(240):
		await physics_frame
		max_speed = maxf(max_speed, vehicle.speed_mps())
	Input.action_release("accelerate")
	var speed_before_braking: float = vehicle.speed_mps()
	Input.action_press("brake")
	for _frame in range(60):
		await physics_frame
	Input.action_release("brake")
	var speed_after_braking: float = vehicle.speed_mps()
	print("DRIVE_TEST_MAX_SPEED_MPS: ", max_speed)
	print("DRIVE_TEST_BRAKE_SPEED_MPS: ", speed_before_braking, " -> ", speed_after_braking)
	check(max_speed > 3.0, "Vehicle did not accelerate during the physics drive test.")
	check(speed_after_braking < speed_before_braking, "Vehicle brakes did not reduce speed.")
	var contacted_wheels := 0
	for child in vehicle.get_children():
		if child is VehicleWheel3D and child.is_in_contact():
			contacted_wheels += 1
	check(contacted_wheels > 0, "Vehicle wheels did not make physical contact with the road.")
	vehicle.reset_to_route()
	check(vehicle.global_position.distance_to(world_builder.get_start_position()) < 2.0, "Vehicle reset did not return it to the route.")
	var camera_rig = load("res://scripts/cameras/CameraRig.gd").new()
	root.add_child(camera_rig)
	camera_rig.bind(vehicle)
	var forward: Vector3 = -vehicle.global_transform.basis.z
	var camera_offset: Vector3 = camera_rig.chase.global_position - vehicle.global_position
	check(camera_offset.dot(forward) < 0.0, "Chase camera was placed in front of the vehicle.")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func check_file(path: String) -> void:
	if not ResourceLoader.exists(path):
		failures.append("Missing required resource: " + path)
