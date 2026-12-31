extends SceneTree

var failures: Array[String] = []

func _init() -> void:
	call_deferred("_run_validation")

func _run_validation() -> void:
	print("SCENE_VALIDATION_START")
	check_file("res://scripts/vehicles/VehicleController.gd")
	check_file("res://scripts/vehicles/VehicleDefinition.gd")
	check_file("res://scripts/vehicles/VehicleRegistry.gd")
	check_file("res://scripts/vehicles/VehicleAudioController.gd")
	check_file("res://scripts/cameras/CameraRig.gd")
	check_file("res://scripts/world/WorldBuilder.gd")
	check_file("res://assets/vehicles/sports_uncompressed.glb")
	check_file("res://assets/vehicles/coupe72_sports.glb")
	check_file("res://assets/vehicles/suv90_cc0.glb")
	check_file("res://assets/vehicles/evsedan24_everyday.glb")
	check_file("res://resources/vehicles/sports_coupe72.tres")
	check_file("res://resources/vehicles/suv90.tres")
	check_file("res://resources/vehicles/everyday_evsedan24.tres")
	check_file("res://assets/environment/building-a.glb")
	check_file("res://assets/environment/tree.glb")
	check_file("res://assets/materials/asphalt/Asphalt013_1K-JPG_Color.jpg")
	check_file("res://assets/materials/terrain/Ground037_1K-JPG_Color.jpg")
	check_file("res://assets/materials/rock/Rock030_1K-JPG_Color.jpg")
	check_file("res://assets/environment/kloppenheim_06_puresky_1k.hdr")
	var input_manager = load("res://scripts/core/InputManager.gd").new()
	root.add_child(input_manager)
	await process_frame
	check(InputMap.has_action("capture_screenshot"), "Debug screenshot action was not registered.")
	check(InputMap.has_action("wet_road_toggle"), "Wet-road toggle action was not registered.")
	check(InputMap.has_action("toggle_performance"), "Debug performance overlay action was not registered.")
	await validate_performance_overlay()
	await validate_generated_world()
	await physics_frame
	await validate_vehicle_fleet(root.get_node("WorldBuilder"))
	await validate_vehicle()
	for child in root.get_children():
		child.queue_free()
	await process_frame
	await process_frame
	await validate_phase1_lifecycle()
	await validate_save_recovery()

	if failures.is_empty():
		print("SCENE_VALIDATION_PASS")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		print("SCENE_VALIDATION_FAIL")
		quit(1)

func validate_performance_overlay() -> void:
	var performance_hud = load("res://scripts/ui/HUD.gd").new()
	root.add_child(performance_hud)
	performance_hud._build_hud()
	performance_hud._update_performance_overlay(1.0 / 60.0)
	check(performance_hud._performance_label.text.contains("Draw calls / VRAM:"), "Performance overlay did not report renderer metrics.")
	performance_hud.queue_free()
	await process_frame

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
	var main_road_collision_samples := _validate_curve_road_collisions(world_builder, world_builder.route, "main route")
	check(main_road_collision_samples >= 100, "Main route collision was not sampled across its full length.")
	print("MAIN_ROAD_COLLISION_SAMPLES: ", main_road_collision_samples)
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
	world_builder.set_road_wetness(1.0)
	check(road_material != null and is_equal_approx(road_material.roughness, 0.3), "Wet-road visual state did not lower asphalt roughness.")
	world_builder.set_road_wetness(0.0)
	check(road_material != null and is_equal_approx(road_material.roughness, 0.89), "Wet-road visual state did not restore dry asphalt.")
	var reflections := world_builder.get_node_or_null("RoadsideReflectionProbe") as ReflectionProbe
	check(reflections != null, "Roadside reflection probe was not generated.")
	check(world_builder.get_node_or_null("SplineRoad/HighwayConcreteMedian") is MultiMeshInstance3D, "Divided highway section was not generated.")
	var intersection_count := 0
	var road_root: Node3D = world_builder.get_node("SplineRoad")
	for child in road_root.get_children():
		if child.name.ends_with("_Road") and child.name.begins_with("Intersection_"):
			intersection_count += 1
	check(intersection_count == 2, "Connected side-road intersections were not generated.")
	check(world_builder.auxiliary_routes.size() == 3, "Side-road curves are missing from the connected road network.")
	var auxiliary_collision_samples := 0
	var road_network_length := route_length
	for index in range(world_builder.auxiliary_routes.size()):
		var auxiliary_route: Curve3D = world_builder.auxiliary_routes[index]
		var collision_samples := _validate_curve_road_collisions(world_builder, auxiliary_route, "auxiliary route %d" % index)
		check(collision_samples > 0, "Auxiliary route collision was not validated.")
		auxiliary_collision_samples += collision_samples
		road_network_length += auxiliary_route.get_baked_length()
	print("AUXILIARY_ROAD_COLLISION_SAMPLES: ", auxiliary_collision_samples)
	print("DRIVABLE_NETWORK_LENGTH_M: ", road_network_length)
	check(road_network_length >= 5000.0, "Connected drivable road network is shorter than 5 km.")
	var expansion_samples := 0
	for ex in world_builder.expansion_routes:
		var ec := ex["curve"] as Curve3D
		var scount := _validate_curve_road_collisions(world_builder, ec, String(ex["name"]))
		check(scount > 0, "Expansion route collision missing: " + String(ex["name"]))
		expansion_samples += scount
	var total_expanded_m: float = world_builder.get_total_network_length_m()
	print("EXPANSION_ROAD_COLLISION_SAMPLES: ", expansion_samples, " TOTAL_EXPANDED_NETWORK_M: ", total_expanded_m)
	check(total_expanded_m >= 30000.0 and world_builder.pois.size() >= 10, "Open-world expansion network (<30km) or POIs missing.")
	var connector_path := road_root.get_node_or_null("SideRoadConnector_Path") as Path3D
	var first_junction_path := road_root.get_node_or_null("Intersection_1100_Path") as Path3D
	var second_junction_path := road_root.get_node_or_null("Intersection_2920_Path") as Path3D
	check(connector_path != null and first_junction_path != null and second_junction_path != null, "Connected side-road paths are missing.")
	if connector_path != null and first_junction_path != null and second_junction_path != null:
		var connector_start := connector_path.curve.sample_baked(0.0, true)
		var connector_end := connector_path.curve.sample_baked(connector_path.curve.get_baked_length(), true)
		var first_branch_end := first_junction_path.curve.get_point_position(first_junction_path.curve.get_point_count() - 1)
		var second_branch_end := second_junction_path.curve.get_point_position(second_junction_path.curve.get_point_count() - 1)
		check(connector_start.distance_to(first_branch_end) < 0.1, "Side-road connector does not meet the first junction.")
		check(connector_end.distance_to(second_branch_end) < 0.1, "Side-road connector does not meet the second junction.")
		check(connector_path.curve.get_baked_length() >= 1600.0, "Connected side-road loop is too short.")
	world_builder.set_night_mode(true)
	check(world_builder.world_environment.environment.sky == world_builder.night_sky, "Night lighting did not switch.")
	world_builder.set_night_mode(false)

func _validate_curve_road_collisions(world_builder: WorldBuilder, curve: Curve3D, route_name: String) -> int:
	var road_root: Node3D = world_builder.get_node("SplineRoad")
	var sample_count := int(ceil(curve.get_baked_length() / 32.0))
	var checked_samples := 0
	for sample_index in range(1, sample_count):
		var distance := curve.get_baked_length() * float(sample_index) / float(sample_count)
		var point := curve.sample_baked(distance, true)
		var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 8.0, point - Vector3.UP * 12.0)
		var hit := world_builder.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or not hit.collider is StaticBody3D or hit.collider.get_parent() != road_root:
			var hit_name := "no collider" if hit.is_empty() else String(hit.collider.name)
			var hit_y: float = float(hit.position.y) if not hit.is_empty() else 0.0
			check(false, "Road collision was missing along %s at %.1f m (ray hit %s at y=%.2f, curve y=%.2f)." % [route_name, distance, hit_name, hit_y, point.y])
			return 0
		checked_samples += 1
	return checked_samples

func validate_vehicle_fleet(world_builder: WorldBuilder) -> void:
	var definitions := VehicleRegistry.all_definitions()
	check(definitions.size() >= 33, "Vehicle registry must expose at least 33 distinct vehicles including commercial class (found %d)." % definitions.size())
	const BRAKE_AUDIT_IDS := ["sports_coupe72", "suv90", "everyday_evsedan24", "breeze_hatch_gl", "thar_trail_4x4", "stratos_v10", "city_bus_commercial"]
	for definition in definitions:
		var candidate := load("res://scripts/vehicles/VehicleController.gd").new() as VehicleController
		root.add_child(candidate)
		candidate.build(world_builder, definition)
		check(candidate.initialized, "Vehicle failed to initialize: " + String(definition.identifier))
		if candidate.initialized:
			check(definition.torque_curve.sample_baked(0.5) > 0.0, "Vehicle torque curve is empty: " + String(definition.identifier))
			check(definition.service_brake_force > 0.0, "Vehicle service brake tuning is invalid: " + String(definition.identifier))
			check(definition.wet_grip_multiplier > 0.0 and definition.wet_grip_multiplier < 1.0, "Vehicle wet-grip tuning is invalid: " + String(definition.identifier))
			var wheel_count := 0
			for child in candidate.get_children():
				if child is VehicleWheel3D:
					wheel_count += 1
			check(wheel_count == 4, "Vehicle does not have four physics wheels: " + String(definition.identifier))
			for anchor_name in [&"cockpit", &"chase", &"bonnet", &"bumper", &"rear"]:
				check(candidate.get_camera_anchor(anchor_name) != null, "Vehicle camera anchor is missing: " + String(anchor_name))
			check(candidate._steering_wheel_node != null, "Vehicle steering wheel is missing: " + String(definition.identifier))
			check(candidate._speed_needle_node != null, "Vehicle speedometer needle is missing: " + String(definition.identifier))
			candidate.set_paint_color(Color(0.8, 0.12, 0.08))
			check(_has_paint_override(candidate.model, Color(0.8, 0.12, 0.08)), "Vehicle paint slot did not accept a custom color: " + String(definition.identifier))
			check(candidate._calculate_engine_force(1.0, false) < 0.0, "Vehicle forward drivetrain is not producing force: " + String(definition.identifier))
			check(candidate._calculate_engine_force(1.0, true) > 0.0, "Vehicle reverse drivetrain is not producing force: " + String(definition.identifier))
			candidate.ignition_on = false
			check(is_zero_approx(candidate._calculate_engine_force(1.0, false)), "Ignition-off forward torque was not gated.")
			check(is_zero_approx(candidate._calculate_engine_force(1.0, true)), "Ignition-off reverse torque was not gated.")
			candidate.ignition_on = true
			candidate.set_cabin_audio_mode(true)
			candidate.set_cabin_audio_mode(false)
			if definition.manual_transmission_available:
				candidate.automatic_transmission = false
				var gear_before_shift := candidate.gear
				candidate.shift_up()
				check(candidate.gear == mini(gear_before_shift + 1, definition.forward_gear_ratios.size()), "Manual upshift did not change gear.")
			if String(definition.identifier) in BRAKE_AUDIT_IDS:
				await validate_vehicle_braking(candidate)
		candidate.queue_free()
		await process_frame
	print("PHASE7_CATALOG_PASS: verified %d distinct vehicles" % definitions.size())

func validate_vehicle_braking(vehicle: VehicleController) -> void:
	vehicle.set_surface_wetness(0.0)
	var stop_100 := await _run_braking_test(vehicle, 100.0, "brake", 1.0)
	var stop_60 := await _run_braking_test(vehicle, 60.0, "brake", 1.0)
	var wet_stop_60 := await _run_braking_test(vehicle, 60.0, "brake", 1.0, 1.0)
	var progressive_stop := await _run_braking_test(vehicle, 100.0, "brake", 0.35, 0.0, 0.5)
	var handbrake_test := await _run_braking_test(vehicle, 60.0, "handbrake", 1.0, 0.0, 0.0, 1.5)
	var vehicle_id := String(vehicle.definition.identifier)
	print("BRAKING_PROFILE ", vehicle_id, " 100-0 m=", stop_100.distance_m, " s=", stop_100.time_s, " 60-0 m=", stop_60.distance_m, " s=", stop_60.time_s, " wet60-0 m=", wet_stop_60.distance_m, " progressive100-0 m=", progressive_stop.distance_m, " handbrake60kmh_delta=", handbrake_test.speed_loss_mps)
	check(stop_100.final_speed_mps <= 1.0, vehicle_id + " did not stop from 100 km/h with service braking.")
	check(stop_100.distance_m >= 35.0 and stop_100.distance_m <= 70.0 and stop_100.time_s <= 6.0, vehicle_id + " 100–0 km/h emergency braking was outside the tested stopping envelope.")
	check(stop_60.final_speed_mps <= 1.0, vehicle_id + " did not stop from 60 km/h with service braking.")
	check(stop_60.distance_m >= 10.0 and stop_60.distance_m <= 30.0 and stop_60.time_s <= 4.0, vehicle_id + " 60–0 km/h braking was outside the tested stopping envelope.")
	check(wet_stop_60.final_speed_mps <= 1.0, vehicle_id + " did not stop from 60 km/h on the reduced-grip surface.")
	check(wet_stop_60.distance_m > stop_60.distance_m and wet_stop_60.distance_m <= 45.0, vehicle_id + " wet braking did not produce a longer, bounded stopping distance.")
	check(progressive_stop.final_speed_mps <= 1.0, vehicle_id + " progressive braking did not complete the stop.")
	check(progressive_stop.distance_m > stop_100.distance_m and progressive_stop.distance_m <= 75.0, vehicle_id + " progressive braking did not lengthen the stop as expected.")
	check(handbrake_test.speed_loss_mps > 2.0, vehicle_id + " handbrake did not decelerate the vehicle.")

func _run_braking_test(
	vehicle: VehicleController,
	initial_speed_kmh: float,
	action: StringName,
	initial_brake_strength: float,
	wetness: float = 0.0,
	progressive_duration_s: float = 0.0,
	max_duration_s: float = 12.0
) -> Dictionary:
	vehicle.reset_to_route()
	vehicle.set_surface_wetness(wetness)
	for _frame in range(4):
		await physics_frame
	var initial_speed_mps := initial_speed_kmh / 3.6
	var route_forward := -vehicle.global_transform.basis.z
	vehicle.linear_velocity = route_forward * initial_speed_mps
	vehicle.angular_velocity = Vector3.ZERO
	vehicle.sleeping = false
	var start_position := vehicle.global_position
	Input.action_press(action, initial_brake_strength)
	await physics_frame
	await physics_frame
	var frame_count := 2
	if action == &"brake":
		var expected_body_brake := initial_brake_strength * vehicle.definition.service_brake_force * lerpf(1.0, vehicle.definition.wet_grip_multiplier, wetness)
		check(is_equal_approx(vehicle.brake, expected_body_brake), String(vehicle.definition.identifier) + " body brake output did not retain the service brake force.")
	elif action == &"handbrake":
		check(is_zero_approx(vehicle.brake), String(vehicle.definition.identifier) + " handbrake unexpectedly applied front service braking.")
		for wheel in vehicle._vehicle_wheels:
			var expected_wheel_brake := vehicle.definition.handbrake_force if not wheel.use_as_steering else 0.0
			check(is_equal_approx(wheel.brake, expected_wheel_brake), String(vehicle.definition.identifier) + " handbrake was not limited to the rear wheels.")
	if progressive_duration_s > 0.0:
		var progressive_frames := roundi(progressive_duration_s * Engine.physics_ticks_per_second)
		for _frame in range(maxi(progressive_frames - frame_count, 0)):
			await physics_frame
			frame_count += 1
		Input.action_press(action, 1.0)

	var max_frames := roundi(max_duration_s * Engine.physics_ticks_per_second)
	while frame_count < max_frames:
		await physics_frame
		frame_count += 1
		if vehicle.speed_mps() <= 0.5:
			break
	Input.action_release(action)
	var elapsed_seconds := float(frame_count) / float(Engine.physics_ticks_per_second)
	var final_speed := vehicle.speed_mps()
	var stopping_distance := start_position.distance_to(vehicle.global_position)
	return {
		"distance_m": stopping_distance,
		"time_s": elapsed_seconds,
		"final_speed_mps": final_speed,
		"speed_loss_mps": initial_speed_mps - final_speed,
	}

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
	var engine_audio := vehicle.find_child("ProceduralVehicleAudio", true, false) as AudioStreamPlayer3D
	check(engine_audio != null and engine_audio.stream is AudioStreamGenerator, "RPM engine audio generator is missing.")
	check(vehicle.global_position.distance_to(world_builder.get_start_position()) < 2.0, "Vehicle reset did not return it to the route.")
	for _frame in range(4):
		await physics_frame
	var initial_contacts := _contacted_wheels(vehicle)
	check(initial_contacts > 0, "Vehicle wheels did not contact the road after reset.")
	Input.action_press("accelerate")
	var max_speed := 0.0
	for _frame in range(240):
		await physics_frame
		max_speed = maxf(max_speed, vehicle.speed_mps())
	Input.action_release("accelerate")
	var speed_before_braking: float = vehicle.speed_mps()
	var forward_speed_after_acceleration := _forward_speed(vehicle)
	Input.action_press("brake")
	for _frame in range(60):
		await physics_frame
	Input.action_release("brake")
	var speed_after_braking: float = vehicle.speed_mps()
	print("DRIVE_TEST_MAX_SPEED_MPS: ", max_speed)
	print("DRIVE_TEST_BRAKE_SPEED_MPS: ", speed_before_braking, " -> ", speed_after_braking)
	check(max_speed > 3.0, "Vehicle did not accelerate during the physics drive test.")
	check(forward_speed_after_acceleration > 3.0, "Forward throttle moved the vehicle in reverse.")
	check(speed_after_braking < speed_before_braking, "Vehicle brakes did not reduce speed.")
	await validate_direction_change_interlock(vehicle)
	await validate_auxiliary_road_driving(vehicle, world_builder)
	vehicle.reset_to_route()
	check(vehicle.global_position.distance_to(world_builder.get_start_position()) < 2.0, "Vehicle reset did not return it to the route.")
	var camera_rig = load("res://scripts/cameras/CameraRig.gd").new()
	root.add_child(camera_rig)
	camera_rig.bind(vehicle)
	camera_rig.set_mode("cockpit")
	check(camera_rig.mode == "cockpit", "Cockpit camera mode could not be selected.")
	camera_rig.set_mode("chase")
	var forward: Vector3 = -vehicle.global_transform.basis.z
	var camera_offset: Vector3 = camera_rig.chase.global_position - vehicle.global_position
	check(camera_offset.dot(forward) < 0.0, "Chase camera was placed in front of the vehicle.")

func validate_auxiliary_road_driving(vehicle: VehicleController, world_builder: WorldBuilder) -> void:
	if world_builder.auxiliary_routes.size() < 3:
		check(false, "Connected side-road loop is not available for the vehicle drive test.")
		return
	var connector: Curve3D = world_builder.auxiliary_routes[2]
	var test_distance := connector.get_baked_length() * 0.5
	var road_position := connector.sample_baked(test_distance, true)
	var tangent := (connector.sample_baked(test_distance + 2.0, true) - connector.sample_baked(test_distance - 2.0, true)).normalized()
	vehicle.global_position = road_position + Vector3.UP * 0.025
	vehicle.global_basis = Basis.looking_at(tangent, Vector3.UP)
	vehicle.linear_velocity = Vector3.ZERO
	vehicle.angular_velocity = Vector3.ZERO
	vehicle.sleeping = false
	for _frame in range(8):
		await physics_frame
	check(_contacted_wheels(vehicle) >= 2, "Vehicle did not make wheel contact on the connected side road.")
	Input.action_press("accelerate")
	for _frame in range(60):
		await physics_frame
	Input.action_release("accelerate")
	var connector_speed := _forward_speed(vehicle)
	var contact_count := _contacted_wheels(vehicle)
	print("CONNECTOR_DRIVE_SPEED_MPS: ", connector_speed, " WHEELS_IN_CONTACT: ", contact_count)
	check(connector_speed > 3.0, "Vehicle could not drive on the connected side road.")
	check(contact_count >= 2 and vehicle.global_position.y > road_position.y - 3.0, "Vehicle lost road contact on the connected side road.")

func validate_direction_change_interlock(vehicle: VehicleController) -> void:
	vehicle.reset_to_route()
	for _frame in range(4):
		await physics_frame
	Input.action_press("accelerate")
	for _frame in range(240):
		await physics_frame
	Input.action_release("accelerate")
	var forward_speed := _forward_speed(vehicle)
	check(forward_speed > 3.0, "Direction-change test could not establish forward motion.")

	Input.action_press("reverse")
	await physics_frame
	await physics_frame
	var reverse_requested_speed := _forward_speed(vehicle)
	check(reverse_requested_speed > VehicleController.DIRECTION_CHANGE_SPEED_MPS, "Reverse changed direction before the vehicle slowed.")
	check(is_zero_approx(vehicle.engine_force), "Reverse torque was applied before forward motion stopped.")

	var reached_reverse_speed := false
	for _frame in range(900):
		await physics_frame
		if _forward_speed(vehicle) < -VehicleController.DIRECTION_CHANGE_SPEED_MPS:
			reached_reverse_speed = true
			break
	Input.action_release("reverse")
	check(reached_reverse_speed, "Vehicle did not reach reverse motion during the test.")
	if reached_reverse_speed:
		Input.action_press("accelerate")
		await physics_frame
		await physics_frame
		var forward_requested_speed := _forward_speed(vehicle)
		check(forward_requested_speed < 0.0, "Forward changed direction before the vehicle slowed.")
		check(is_zero_approx(vehicle.engine_force), "Forward torque was applied before reverse motion stopped.")
		Input.action_release("accelerate")
	Input.action_release("reverse")

func _forward_speed(vehicle: VehicleController) -> float:
	return vehicle.linear_velocity.dot(-vehicle.global_transform.basis.z)

func _contacted_wheels(vehicle: VehicleController) -> int:
	var count := 0
	for child in vehicle.get_children():
		if child is VehicleWheel3D and child.is_in_contact():
			count += 1
	return count

func _has_paint_override(parent: Node, color: Color) -> bool:
	if parent is MeshInstance3D:
		var mesh_instance := parent as MeshInstance3D
		if mesh_instance.mesh != null:
			for surface in range(mesh_instance.mesh.get_surface_count()):
				var material := mesh_instance.get_surface_override_material(surface) as StandardMaterial3D
				if material != null and material.albedo_color.is_equal_approx(color) and material.clearcoat_enabled and material.clearcoat > 0.0:
					return true
	for child in parent.get_children():
		if _has_paint_override(child, color):
			return true
	return false

func validate_phase1_lifecycle() -> void:
	SaveManager.clear_save()
	var app = load("res://scripts/core/AppMain.gd").new()
	app.name = "AppMain"
	root.add_child(app)
	await process_frame
	await physics_frame

	for i in range(52):
		var ok: bool = app._switch_vehicle()
		check(ok, "Vehicle switch #%d failed." % i)
		if i % 5 == 0:
			await process_frame
	await process_frame
	await process_frame

	var traffic_count := 0
	var menu_count := 0
	var camera_rig_count := 0
	var vehicle_count := 0
	for c in app.get_children():
		if c is TrafficManager:
			traffic_count += 1
		elif c is MainMenu:
			menu_count += 1
		elif c.name.begins_with("CameraRig"):
			camera_rig_count += 1
		elif c is VehicleController:
			vehicle_count += 1
	check(traffic_count == 1, "Duplicate TrafficManager after 52 switches: %d" % traffic_count)
	check(menu_count == 1, "Duplicate MainMenu after 52 switches: %d" % menu_count)
	check(camera_rig_count == 1, "Duplicate CameraRig after 52 switches: %d" % camera_rig_count)
	check(vehicle_count == 1, "Duplicate VehicleController after 52 switches: %d" % vehicle_count)

	var v_wheels := 0
	var v_cols := 0
	for c in app.vehicle.get_children():
		if c is VehicleWheel3D:
			v_wheels += 1
		elif c is CollisionShape3D:
			v_cols += 1
	check(v_wheels == 4, "Unexpected wheel count after vehicle switches: %d" % v_wheels)
	check(v_cols == 1, "Unexpected collision count after vehicle switches: %d" % v_cols)

	app.main_menu.toggle_menu()
	check(app.main_menu.visible and paused, "Pause menu did not pause the SceneTree.")
	app.main_menu._switch_tab("showroom")
	check(app.main_menu._showroom_stage != null and app.main_menu._showroom_stage._preview_instance != null, "3D Showroom preview instance missing.")
	app.main_menu._search_edit.text = "Thar"
	app.main_menu._populate_showroom_list()
	check(app.main_menu._showroom_list.item_count >= 1, "Showroom search filter failed for Thar.")
	app.main_menu._search_edit.text = ""
	app.main_menu._populate_showroom_list()
	app.main_menu._switch_tab("garage")
	app.main_menu._switch_tab("upgrades")
	app.main_menu._switch_tab("settings")
	app.main_menu._switch_tab("home")

	# Ownership, Economy, Physics Upgrades, Keybinds & v3 Save-Restart Verification
	app.main_menu.sandbox_toggled.emit(false)
	var credits_before: int = app._credits
	app.main_menu.buy_vehicle_requested.emit(&"breeze_hatch_gl", 22000)
	check(app._credits == credits_before - 22000 and app._owned_vehicles.has("breeze_hatch_gl"), "Vehicle purchase did not update credits/owned list.")
	app.vehicle.vehicle_health = 0.45
	app.vehicle.tire_wear = 0.60
	app.vehicle.brake_wear = 0.50
	app.main_menu.repair_requested.emit(1200)
	check(is_equal_approx(app.vehicle.vehicle_health, 1.0) and is_zero_approx(app.vehicle.tire_wear), "Garage repair did not restore vehicle condition.")
	app.vehicle.apply_extended_tuning(1.25, 1.15, 1.2, 1.1, 0.02, 1.05, 1.1, 1.06, 1.20, 1.15, 0.85, "SemiSlick")
	check(is_equal_approx(app.vehicle.mass, app.vehicle.definition.mass_kg * 0.85), "Weight reduction upgrade did not update physics mass.")
	app.vehicle.set_caliper_color(Color(0.55, 0.92, 0.12))
	app.vehicle.set_window_tint(0.60)
	app.vehicle.set_license_plate("DL 01 AX 9999")
	app.main_menu.keybind_changed.emit("horn", KEY_H)
	check(app.input_manager.get_action_key_label("horn") == "H", "Keybind rebind failed.")
	app.main_menu.toggle_menu()
	check(not app.main_menu.visible and not paused, "Closing pause menu did not unpause the SceneTree.")
	check(app.save_progress("test"), "Manual save failed.")

	# Restart persistence simulation (free AppMain, spawn fresh AppMain from v3 save)
	app.queue_free()
	await process_frame
	await process_frame

	var app2 = load("res://scripts/core/AppMain.gd").new()
	app2.name = "AppMainRestart"
	root.add_child(app2)
	await process_frame
	await physics_frame
	check(String(app2.vehicle.definition.identifier) == "breeze_hatch_gl", "Restart did not restore active purchased vehicle.")
	check(is_equal_approx(app2.vehicle.mass, app2.vehicle.definition.mass_kg * 0.85), "Restart did not restore physics weight upgrade.")
	check(app2.vehicle.license_plate == "DL 01 AX 9999", "Restart did not restore custom license plate.")
	check(app2.input_manager.get_action_key_label("horn") == "H", "Restart did not restore rebound key.")
	app2.input_manager.reset_default_keybinds()
	check(app2.input_manager.get_action_key_label("horn") == "G", "Reset default keybinds failed.")
	app2.main_menu.sandbox_toggled.emit(true)
	check(app2._sandbox_mode == true, "Sandbox toggle restoration failed.")
	print("PHASE10_UI_ECONOMY_PERSISTENCE_PASS")

	# Re-use app2 for remaining traffic/navigation checks
	app = app2

	# Phase 4 traffic verification
	var tm: TrafficManager = app.traffic
	check(tm != null and tm._agents.size() >= 16, "TrafficManager pool missing.")
	check(tm._signal_lights.size() == 4, "Traffic signals missing at intersections.")
	for ag in tm._agents:
		var b: AnimatableBody3D = ag["body"]
		check(b.get_child_count() >= 2, "Traffic vehicle missing 3D model or collision shape.")
		var lane_val := float(ag["lane"])
		if float(ag["dir"]) > 0.0:
			check(lane_val < 0.0, "Left-hand traffic rule violated for forward lane.")
		else:
			check(lane_val > 0.0, "Left-hand traffic rule violated for opposite lane.")
	print("PHASE4_TRAFFIC_PASS: agents=%d signals=%d" % [tm._agents.size(), tm._signal_lights.size()])

	# Phase 8 GPS Navigation, Connected Road Routing, Fuel & Game Modes verification
	check(app.hud != null and app.hud.nav_map != null, "HUD GPS NavigationMap missing.")
	app.hud.nav_map.set_waypoint(app.world.get_pois()[0]["position"], "Fuel Test")
	check(app.hud.nav_map._active_path_world.size() >= 2, "Connected road pathfinding returned empty route.")
	app.hud.nav_map.toggle_full_map()
	check(app.hud.nav_map.is_full_map_open(), "Full GPS map failed to toggle open.")
	app.hud.nav_map.toggle_full_map()
	app.vehicle.fuel_level = 0.45
	app.vehicle.refuel_or_recharge(0.55)
	check(is_equal_approx(app.vehicle.fuel_level, 1.0), "Refuel / recharge did not restore fuel/battery level.")
	app.hud.set_game_mode("Time Trial")
	app.hud.set_game_mode("Free Roam")
	print("PHASE8_GAMEPLAY_PASS: Connected road pathfinding (%d nodes), POIs, refueling & modes verified" % app.hud.nav_map._active_path_world.size())

	# Advanced Open-World Simulation, All 11 Modes, 24h/Weather, 7 Cameras & Photo Mode Verification
	check(app.game_modes != null, "GameModeManager missing.")
	for gm in app.game_modes.MODES:
		if gm == "Custom Session":
			app.game_modes.start_mode(gm, {"district": "City", "target_km": 1.5, "damage_enabled": false})
		else:
			app.game_modes.start_mode(gm)
		check(app.game_modes.active_mode == gm, "Failed to enter game mode: " + gm)
	app.game_modes.start_mode("Unlimited Free Roam")
	check(not app.game_modes.mission_active, "Unlimited Free Roam should not enforce a mandatory mission.")
	app.world.set_time_hours(22.5)
	check(app.world.is_night(), "24h cycle at 22.5h did not activate night lighting.")
	app.world.set_time_hours(10.0)
	check(not app.world.is_night(), "24h cycle at 10.0h did not restore daytime.")
	var storm_w: float = float(app.world.set_weather(WorldBuilder.WeatherType.THUNDERSTORM))
	check(is_equal_approx(storm_w, 1.0), "Thunderstorm weather did not set full wet road.")
	app.world.set_weather(WorldBuilder.WeatherType.CLEAR)
	app.vehicle.toggle_cruise_control()
	check(app.vehicle.cruise_control_active, "Cruise control toggle failed.")
	app.vehicle.toggle_speed_limiter()
	check(app.vehicle.speed_limiter_active, "Speed limiter toggle failed.")
	app.vehicle.toggle_hazard_lights()
	check(app.vehicle.hazard_lights_on, "Hazard lights toggle failed.")
	for cm in app.camera_rig.CAMERA_MODES:
		app.camera_rig.set_mode(String(cm))
		check(app.camera_rig.mode == String(cm), "Failed switching camera mode: " + String(cm))
	app._toggle_photo_mode(true)
	check(app.camera_rig.photo_mode_active and paused, "Photo mode did not activate and pause sim.")
	app.hud.photo_fov_changed.emit(42.0)
	check(is_equal_approx(app.camera_rig._free_fov, 42.0), "Photo mode FOV adjustment failed.")
	app._toggle_photo_mode(false)
	check(not app.camera_rig.photo_mode_active and not paused, "Exiting photo mode failed.")
	app.main_menu.simulation_options_changed.emit({"units_imperial": true, "damage_enabled": false})
	check(app.hud.units_imperial and not app.vehicle.damage_enabled, "Simulation options did not propagate to HUD/Vehicle.")
	print("ADVANCED_SIM_MODES_PHOTO_PASS: 11 modes, 24h cycle, thunderstorm, cruise/limiter/hazard, 7 cameras & photo mode verified")

	# Vehicle sim stability & surface/pedal/audio check
	app.vehicle.toggle_doors()
	check(app.vehicle.doors_open, "Vehicle openable doors/hood/trunk toggle failed.")
	app.vehicle.toggle_doors()
	app.vehicle.set_surface_wetness(0.5)
	check(app.vehicle.get_surface_name() == "ASPHALT", "Unexpected surface detection on road.")

	app.queue_free()
	await process_frame
	await process_frame
	print("PHASE1_SWITCH_AND_PAUSE_PASS: 52 switches verified")

func validate_save_recovery() -> void:
	SaveManager.clear_save()
	check(SaveManager.save_state({"vehicle_id": "suv90", "customizations": {"suv90": {"power_mult": 1.25}}}), "Save v1 write failed.")
	check(SaveManager.save_state({"vehicle_id": "sports_coupe72", "customizations": {"suv90": {"power_mult": 1.25}}}), "Save v2 write failed.")
	var corrupt := FileAccess.open(SaveManager.SAVE_PATH, FileAccess.WRITE)
	corrupt.store_string("{corrupted-json-payload")
	corrupt.close()
	var recovered := SaveManager.load_state()
	check(not recovered.is_empty() and String(recovered.get("vehicle_id", "")) == "suv90", "Corrupted save did not recover from backup.")
	SaveManager.clear_save()
	print("PHASE1_SAVE_RECOVERY_PASS")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func check_file(path: String) -> void:
	if not ResourceLoader.exists(path):
		failures.append("Missing required resource: " + path)
