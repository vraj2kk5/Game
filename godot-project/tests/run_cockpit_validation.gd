extends SceneTree
## Catalog asset orientation, camera anchors, and working cockpit-control regression.
## Run on a normal imported project; no temporary geometry is used for this car.
const Geometry = preload("res://scripts/vehicles/VehicleGeometry.gd")
var failures: Array[String] = []
var count := 0

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var input_manager: Node = load("res://scripts/core/InputManager.gd").new()
	root.add_child(input_manager)
	var track := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(120.0, 1.0, 500.0)
	collider.shape = box
	track.add_child(collider)
	track.position.y = -0.5
	root.add_child(track)
	var def := VehicleRegistry.get_definition(&"breeze_hatch_gl")
	if def == null or def.exterior_scene == null:
		push_error("Catalog pilot asset not imported")
		quit(1)
		return
	var vehicle := VehicleController.new()
	root.add_child(vehicle)
	vehicle.position.y = 0.6
	vehicle.build(null, def)
	_check(vehicle.initialized, "Imported catalog vehicle builds")
	if not vehicle.initialized:
		quit(1)
		return
	var front := vehicle._vehicle_wheels[0]
	var rear := vehicle._vehicle_wheels[2]
	_check(front.position.z < rear.position.z, "Steering axle is physically ahead of the rear axle")
	_check(is_equal_approx(absf(front.position.z - rear.position.z), def.wheelbase_m), "Wheelbase matches the vehicle definition")
	_check(front.use_as_steering and not rear.use_as_steering, "Front axle steers")
	var cockpit := vehicle.get_camera_anchor(&"cockpit")
	var chase := vehicle.get_camera_anchor(&"chase")
	_check(cockpit.get_parent() == vehicle and chase.get_parent() == vehicle, "Camera anchors are independent of model rotation")
	_check(cockpit.position.z > -def.dimensions_m.z * 0.5 and cockpit.position.z < def.dimensions_m.z * 0.5, "Cockpit anchor stays within car length")
	_check(chase.position.z > def.dimensions_m.z * 0.5, "Chase anchor is behind car")
	_check(is_equal_approx(cockpit.position.x, Geometry.driver_eye(def, vehicle._legacy_model_rotated).x), "Driver eye follows oriented vehicle")
	_check(vehicle._mirror_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED, "Mirror starts inactive")
	vehicle.set_cabin_audio_mode(true)
	_check(vehicle._mirror_viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS and vehicle._mirror_quad.visible, "Cockpit enables mirror")
	_check((vehicle._mirror_cam.cull_mask & VehicleController.PLAYER_RENDER_LAYER) == 0, "Mirror excludes player meshes and itself")
	vehicle.toggle_cabin_light()
	_check(not vehicle._cabin_light.visible, "Cabin lamp switches off")
	vehicle.toggle_cabin_light()
	_check(vehicle._cabin_light.visible, "Cabin lamp switches on")
	vehicle.set_cabin_audio_mode(false)
	_check(vehicle._mirror_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED and not vehicle._mirror_quad.visible, "Chase disables mirror GPU work")
	vehicle.toggle_high_beam()
	_check(vehicle.headlights_on and vehicle.high_beam_on, "High beam turns headlamp on")
	vehicle._update_vehicle_lights(0.016, 0.0)
	_check(vehicle._headlights[0].spot_range > 100.0, "High beam changes light distance")
	vehicle.toggle_high_beam()
	vehicle._update_vehicle_lights(0.016, 0.0)
	_check(vehicle._headlights[0].spot_range < 100.0, "Low beam restored")
	vehicle.wiper_mode = 0
	for expected in ["INT", "LOW", "HIGH", "AUTO", "OFF"]:
		vehicle.cycle_wipers()
		_check(vehicle.get_wiper_mode_name() == expected, "Wiper mode: " + expected)
	vehicle.wiper_mode = 4
	vehicle.set_surface_wetness(0.9)
	vehicle._update_visual_animation(0.2)
	_check(vehicle.wipers_on, "Automatic wipers respond to wet conditions")
	vehicle.set_surface_wetness(0.0)
	vehicle._update_visual_animation(0.2)
	_check(not vehicle.wipers_on, "Auto wipers park when dry")
	_check(is_instance_valid(vehicle._infotainment), "Pilot car includes a functional in-world instrument screen")
	if is_instance_valid(vehicle._infotainment):
		_check("km/h" in vehicle._infotainment.text, "Screen displays live vehicle speed")
		vehicle.toggle_ignition()
		vehicle._update_visual_animation(0.2)
		_check(vehicle._infotainment.text.is_empty(), "Screen switches off with ignition")
		vehicle.toggle_ignition()
	for i in range(100):
		await physics_frame
	var contacts := 0
	for i in range(vehicle._vehicle_wheels.size()):
		var wheel := vehicle._vehicle_wheels[i]
		if wheel.is_in_contact():
			contacts += 1
		_check(vehicle._wheel_visual_nodes[i].global_position.distance_to(wheel.global_position) < 0.015, "Wheel visual sits at native suspension hub: " + str(i))
	_check(contacts == 4, "All four wheels contact flat track")
	Input.action_press("accelerate")
	for i in range(120):
		await physics_frame
	Input.action_release("accelerate")
	_check(vehicle.linear_velocity.dot(-vehicle.global_basis.z) > 2.0, "Actual imported car drives forward")
	print("CATALOG_FIXTURE_SPEED_KMH=%.2f" % vehicle.speed_kmh())
	vehicle.queue_free()
	await process_frame
	if failures.is_empty():
		print("COCKPIT_VALIDATION_PASS: %d checks" % count)
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)

func _check(condition: bool, label: String) -> void:
	count += 1
	if not condition:
		failures.append(label)
