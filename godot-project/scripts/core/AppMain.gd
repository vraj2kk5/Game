extends Node3D

var world: WorldBuilder
var vehicle: VehicleController
var camera_rig
var hud
var main_menu: MainMenu
var traffic: TrafficManager
var input_manager
var _vehicle_definitions: Array[VehicleDefinition] = []
var _vehicle_index := 0
var _capture_in_progress := false
var _road_wetness := 0.0
var _saved_customizations: Dictionary = {}
var _saved_settings: Dictionary = {}
var _autosave_accum := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	input_manager = load("res://scripts/core/InputManager.gd").new()
	input_manager.name = "InputManager"
	add_child(input_manager)

	world = load("res://scripts/world/WorldBuilder.gd").new()
	world.name = "WorldBuilder"
	add_child(world)
	world.build()

	_vehicle_definitions = VehicleRegistry.all_definitions()
	if _vehicle_definitions.is_empty():
		push_error("Vehicle registry is empty; cannot start the driving scene.")
		return

	var saved := SaveManager.load_state()
	if saved.has("customizations") and saved["customizations"] is Dictionary:
		_saved_customizations = (saved["customizations"] as Dictionary).duplicate(true)

	var initial_id: StringName = VehicleRegistry.DEFAULT_VEHICLE
	if not OS.has_feature("debug") or (not OS.get_cmdline_user_args().has("--capture-screenshot") and not OS.get_cmdline_user_args().has("--capture-screenshots")):
		if saved.has("vehicle_id"):
			initial_id = StringName(String(saved["vehicle_id"]))
	_vehicle_index = _find_vehicle_index(initial_id)

	vehicle = _spawn_vehicle(_vehicle_definitions[_vehicle_index], false)
	if vehicle == null:
		return

	if saved.has("road_wetness"):
		_road_wetness = clampf(float(saved["road_wetness"]), 0.0, 1.0)
		world.set_road_wetness(_road_wetness)
		vehicle.set_surface_wetness(_road_wetness)
	if saved.has("night_mode") and bool(saved["night_mode"]):
		world.set_night_mode(true)

	var restored_pos := false
	if not OS.get_cmdline_user_args().has("--capture-screenshot") and not OS.get_cmdline_user_args().has("--capture-screenshots"):
		if saved.has("player_pos") and saved["player_pos"] is Array and (saved["player_pos"] as Array).size() == 3:
			var arr: Array = saved["player_pos"]
			vehicle.global_position = Vector3(float(arr[0]), float(arr[1]) + 0.15, float(arr[2]))
			if saved.has("player_rot_y"):
				vehicle.rotation = Vector3(0.0, float(saved["player_rot_y"]), 0.0)
			restored_pos = true
	if not restored_pos:
		vehicle.reset_to_route()

	camera_rig = load("res://scripts/cameras/CameraRig.gd").new()
	camera_rig.name = "CameraRig"
	add_child(camera_rig)
	camera_rig.bind(vehicle)

	traffic = load("res://scripts/world/TrafficManager.gd").new()
	traffic.name = "TrafficManager"
	add_child(traffic)
	traffic.setup(world, vehicle)

	hud = load("res://scripts/ui/HUD.gd").new()
	hud.name = "HUD"
	add_child(hud)
	hud.bind(vehicle)
	hud.setup_navigation(world)

	main_menu = load("res://scripts/ui/MainMenu.gd").new()
	main_menu.name = "MainMenu"
	add_child(main_menu)
	main_menu.setup(_vehicle_definitions, _vehicle_index)
	main_menu.set_active_vehicle(_vehicle_index, vehicle.get_customization())
	main_menu.set_profile_display(vehicle.driving_profile)
	_connect_menu_signals()
	if saved.has("settings") and saved["settings"] is Dictionary:
		_apply_graphics_settings(saved["settings"] as Dictionary)

	if OS.has_feature("debug"):
		call_deferred("_apply_debug_capture_arguments")

func _connect_menu_signals() -> void:
	main_menu.vehicle_selected.connect(func(id: StringName) -> void:
		select_vehicle_by_id(id)
	)
	main_menu.paint_selected.connect(func(c: Color) -> void:
		if vehicle != null:
			vehicle.set_paint_color(c)
			_store_current_customization()
			main_menu.set_customization_preview(vehicle.get_customization())
			save_progress("Saved paint")
	)
	main_menu.paint_finish_selected.connect(func(m: float, r: float, cc: float) -> void:
		if vehicle != null:
			vehicle.set_paint_finish(m, r, cc)
			_store_current_customization()
			main_menu.set_customization_preview(vehicle.get_customization())
			save_progress("Saved paint finish")
	)
	main_menu.wheel_finish_selected.connect(func(wc: Color) -> void:
		if vehicle != null:
			vehicle.set_wheel_finish(wc)
			_store_current_customization()
			main_menu.set_customization_preview(vehicle.get_customization())
			save_progress("Saved wheel finish")
	)
	main_menu.interior_tint_selected.connect(func(ic: Color) -> void:
		if vehicle != null:
			vehicle.set_interior_tint(ic)
			_store_current_customization()
			main_menu.set_customization_preview(vehicle.get_customization())
			save_progress("Saved interior trim")
	)
	main_menu.tuning_changed.connect(func(t: Dictionary) -> void:
		if vehicle != null:
			vehicle.apply_extended_tuning(
				float(t.get("power_mult", 1.0)),
				float(t.get("brake_mult", 1.0)),
				float(t.get("grip_mult", 1.0)),
				float(t.get("susp_stiff_mult", 1.0)),
				float(t.get("ride_height_offset", 0.0)),
				float(t.get("final_drive_mult", 1.0)),
				float(t.get("steer_sens_mult", 1.0)),
				float(t.get("exhaust_mult", 1.0))
			)
			_store_current_customization()
	)
	main_menu.reset_stock_requested.connect(func() -> void:
		if vehicle != null:
			vehicle.reset_to_stock_tuning()
			_store_current_customization()
			main_menu.set_customization_preview(vehicle.get_customization())
			save_progress("Reset vehicle to stock specs")
	)
	main_menu.time_selected.connect(func(tod: int) -> void:
		if world != null:
			world.set_time_of_day(tod)
			save_progress("Updated time of day")
	)
	main_menu.weather_selected.connect(func(w: int) -> void:
		if world != null:
			_road_wetness = world.set_weather(w)
			if vehicle != null:
				vehicle.set_surface_wetness(_road_wetness)
			save_progress("Updated weather")
	)
	main_menu.traffic_density_selected.connect(func(d: float) -> void:
		if traffic != null:
			traffic.set_density(d)
			_saved_settings["traffic_density"] = d
			save_progress("Updated traffic density")
	)
	main_menu.graphics_changed.connect(func(s: Dictionary) -> void:
		_apply_graphics_settings(s)
		save_progress("Saved graphics settings")
	)
	main_menu.game_mode_selected.connect(func(gm: String) -> void:
		if hud != null:
			hud.set_game_mode(gm)
		if gm == "Time Trial" and vehicle != null:
			vehicle.reset_to_route()
			if hud != null and hud.nav_map != null:
				hud.nav_map.set_waypoint(world.route.sample_baked(3050.0, true), "Time Trial Finish")
		elif gm == "Parking Challenge" and vehicle != null and not world.get_pois().is_empty():
			var hub_pos: Vector3 = world.get_pois()[0]["position"]
			if hud != null and hud.nav_map != null:
				hud.nav_map.set_waypoint(hub_pos, "Parking Zone")
	)
	main_menu.ownership_toggled.connect(func(on: bool) -> void:
		_saved_settings["ownership"] = on
		if vehicle != null:
			vehicle.ownership_enabled = on
		save_progress("Saved ownership setting")
	)
	main_menu.profile_selected.connect(func(p: int) -> void:
		if vehicle != null:
			vehicle.driving_profile = p
			_store_current_customization()
			save_progress("Saved profile")
	)
	main_menu.time_toggled.connect(func() -> void:
		if world != null:
			world.set_night_mode(not world_environment_is_night())
			save_progress("Saved lighting")
	)
	main_menu.weather_toggled.connect(func() -> void:
		if world != null:
			_road_wetness = 1.0 - _road_wetness
			world.set_road_wetness(_road_wetness)
			if vehicle != null:
				vehicle.set_surface_wetness(_road_wetness)
			save_progress("Saved weather")
	)
	main_menu.new_session_requested.connect(func() -> void:
		if vehicle != null:
			vehicle.reset_to_route()
			camera_rig.set_mode("chase")
			save_progress("Started new free-roam")
	)
	main_menu.manual_save_requested.connect(func() -> void:
		save_progress("Progress saved cleanly")
	)

func _spawn_vehicle(def: VehicleDefinition, transfer_transform: bool, previous_vehicle: VehicleController = null) -> VehicleController:
	var next_vehicle := load("res://scripts/vehicles/VehicleController.gd").new() as VehicleController
	next_vehicle.name = "PlayerVehicle_" + String(def.identifier)
	add_child(next_vehicle)
	next_vehicle.build(world, def)
	if not next_vehicle.initialized:
		next_vehicle.queue_free()
		return null
	next_vehicle.set_surface_wetness(_road_wetness)
	var id_key := String(def.identifier)
	if _saved_customizations.has(id_key) and _saved_customizations[id_key] is Dictionary:
		next_vehicle.apply_customization(_saved_customizations[id_key] as Dictionary)
	if transfer_transform and previous_vehicle != null and is_instance_valid(previous_vehicle):
		next_vehicle.global_transform = previous_vehicle.global_transform
		next_vehicle.linear_velocity = previous_vehicle.linear_velocity
		next_vehicle.angular_velocity = previous_vehicle.angular_velocity
	else:
		next_vehicle.reset_to_route()
	return next_vehicle

func _store_current_customization() -> void:
	if vehicle != null and is_instance_valid(vehicle) and vehicle.definition != null:
		_saved_customizations[String(vehicle.definition.identifier)] = vehicle.get_customization()

func select_vehicle_by_id(identifier: StringName) -> bool:
	return _switch_to_index(_find_vehicle_index(identifier), true)

func _switch_vehicle() -> bool:
	if _vehicle_definitions.size() < 2:
		return false
	return _switch_to_index((_vehicle_index + 1) % _vehicle_definitions.size(), true)

func _switch_to_index(target_index: int, preserve_transform: bool) -> bool:
	if _vehicle_definitions.is_empty():
		return false
	var clamped_idx := posmod(target_index, _vehicle_definitions.size())
	_store_current_customization()
	var previous_vehicle := vehicle
	if previous_vehicle != null and is_instance_valid(previous_vehicle):
		previous_vehicle.freeze = true
		previous_vehicle.collision_layer = 0
		previous_vehicle.collision_mask = 0
	var next_vehicle := _spawn_vehicle(_vehicle_definitions[clamped_idx], preserve_transform, previous_vehicle)
	if next_vehicle == null:
		if previous_vehicle != null and is_instance_valid(previous_vehicle):
			previous_vehicle.freeze = false
			previous_vehicle.collision_layer = 1
			previous_vehicle.collision_mask = 1
		return false
	_vehicle_index = clamped_idx
	vehicle = next_vehicle
	if camera_rig != null:
		camera_rig.bind(vehicle)
	if hud != null:
		hud.bind(vehicle)
	if traffic != null:
		traffic.set_player(vehicle)
	if main_menu != null:
		main_menu.set_active_vehicle(_vehicle_index, vehicle.get_customization())
		main_menu.set_profile_display(vehicle.driving_profile)
	if previous_vehicle != null and is_instance_valid(previous_vehicle):
		previous_vehicle.cleanup()
		previous_vehicle.queue_free()
	return true

func save_progress(feedback: String = "") -> bool:
	if vehicle == null or not is_instance_valid(vehicle) or vehicle.definition == null:
		return false
	_store_current_customization()
	var ok := SaveManager.save_state({
		"vehicle_id": String(vehicle.definition.identifier),
		"player_pos": [vehicle.global_position.x, vehicle.global_position.y, vehicle.global_position.z],
		"player_rot_y": vehicle.rotation.y,
		"road_wetness": _road_wetness,
		"night_mode": world_environment_is_night(),
		"customizations": _saved_customizations,
		"settings": _saved_settings,
	})
	if main_menu != null and not feedback.is_empty():
		main_menu.set_save_feedback(feedback if ok else "Save failed")
	return ok

func _apply_graphics_settings(s: Dictionary) -> void:
	for k in s:
		_saved_settings[k] = s[k]
	var vp := get_viewport()
	if vp != null:
		vp.scaling_3d_scale = clampf(float(s.get("render_scale", 1.0)), 0.7, 1.0)
		var msaa_idx := int(s.get("msaa", 1))
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][clampi(msaa_idx, 0, 2)]
	if world != null and world.world_environment != null and world.world_environment.environment != null:
		world.world_environment.environment.ssao_enabled = bool(s.get("ssao", true))
	if camera_rig != null and s.has("fov"):
		camera_rig.set_chase_fov(float(s["fov"]))
	if traffic != null and s.has("traffic_density"):
		traffic.set_density(float(s["traffic_density"]))

func _process(delta: float) -> void:
	if get_tree() != null and not get_tree().paused:
		_autosave_accum += delta
		if _autosave_accum >= 30.0:
			_autosave_accum = 0.0
			save_progress()
		if world != null and vehicle != null and is_instance_valid(vehicle):
			world.update_streaming(vehicle.global_position)
			_update_station_proximity()

func _update_station_proximity() -> void:
	if hud == null or world == null or vehicle == null:
		return
	var prompt := ""
	for poi in world.get_pois():
		var t := String(poi["type"])
		if t in ["fuel", "ev", "garage"]:
			var d := vehicle.global_position.distance_to(poi["position"] as Vector3)
			if d < 26.0:
				prompt = "[F] Service / Refuel (%s)" % String(poi["name"])
				break
	hud.set_station_prompt(prompt)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_progress()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause", false) and main_menu != null:
		if hud != null and hud.nav_map != null and hud.nav_map.is_full_map_open():
			hud.nav_map.toggle_full_map()
		else:
			main_menu.toggle_menu()
		return
	if get_tree() != null and get_tree().paused:
		return
	if event.is_action_pressed("map", false) and hud != null and hud.nav_map != null:
		hud.nav_map.toggle_full_map()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F and vehicle != null:
		for poi in world.get_pois():
			if String(poi["type"]) in ["fuel", "ev", "garage"] and vehicle.global_position.distance_to(poi["position"] as Vector3) < 28.0:
				vehicle.refuel_or_recharge(1.0)
				hud.set_station_prompt("Tank / Battery Full!")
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

func world_environment_is_night() -> bool:
	return world != null and world.world_environment != null and world.world_environment.environment != null and world.world_environment.environment.sky == world.night_sky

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
		main_menu.set_menu_open(true, "showroom")
		await get_tree().create_timer(0.4, true).timeout
		if not await _capture_viewport_screenshot("showroom"):
			get_tree().quit(1)
			return
		main_menu.set_menu_open(true, "garage")
		await get_tree().create_timer(0.4, true).timeout
		if not await _capture_viewport_screenshot("garage"):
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
