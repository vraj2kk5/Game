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
var _sim_options: Dictionary = {}
var game_modes: Node
var _credits := 250000
var _sandbox_mode := true
var _owned_vehicles: Array[String] = ["sports_coupe72", "suv90", "everyday_evsedan24"]
var _last_reward_odo := 0.0
var _autosave_accum := 0.0
var _scene_load_ms := 0.0
var _station_feedback_until_msec := 0
var _adaptive_resolution := preload("res://scripts/core/AdaptiveResolution.gd").new()
var _diagnostic_session := false

func _ready() -> void:
	var t0 := Time.get_ticks_usec()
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

	var uargs := OS.get_cmdline_user_args()
	_diagnostic_session = uargs.has("--capture-screenshot") or uargs.has("--capture-screenshots") or uargs.has("--capture-suite") or uargs.has("--benchmark")
	var saved := {} if _diagnostic_session else SaveManager.load_state()
	if saved.has("customizations") and saved["customizations"] is Dictionary:
		_saved_customizations = (saved["customizations"] as Dictionary).duplicate(true)
	if saved.has("credits"):
		_credits = int(saved["credits"])
	if saved.has("sandbox_mode"):
		_sandbox_mode = bool(saved["sandbox_mode"])
	if saved.has("owned_vehicles") and saved["owned_vehicles"] is Array:
		_owned_vehicles.clear()
		for oid in saved["owned_vehicles"]:
			_owned_vehicles.append(String(oid))
		if _owned_vehicles.is_empty():
			_owned_vehicles = ["sports_coupe72"]
	if saved.has("keybinds") and saved["keybinds"] is Dictionary and input_manager != null and input_manager.has_method("apply_keybinds"):
		input_manager.apply_keybinds(saved["keybinds"] as Dictionary)

	var initial_id: StringName = VehicleRegistry.DEFAULT_VEHICLE
	if not _diagnostic_session:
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
	if not _diagnostic_session:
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
	if saved.has("discovered_pois") and saved["discovered_pois"] is Dictionary and hud.nav_map != null:
		hud.nav_map.set_discovered_map(saved["discovered_pois"] as Dictionary)

	game_modes = load("res://scripts/core/GameModeManager.gd").new()
	game_modes.name = "GameModeManager"
	add_child(game_modes)
	game_modes.setup(world, vehicle, hud.nav_map)
	if saved.has("best_times") and saved["best_times"] is Dictionary:
		game_modes.best_times = (saved["best_times"] as Dictionary).duplicate(true)
	if saved.has("mission_records") and saved["mission_records"] is Dictionary:
		game_modes.mission_records = (saved["mission_records"] as Dictionary).duplicate(true)
	hud.set_mode_controller(game_modes)
	game_modes.mission_completed.connect(func(_m: String, cr: int, _s: String, _pb: bool) -> void:
		_credits += cr
		if main_menu != null:
			main_menu.set_economy_state(_credits, _sandbox_mode, _owned_vehicles)
			main_menu.set_mission_records(game_modes.mission_records)
		save_progress("Completed " + _m)
	)
	_connect_photo_signals()

	main_menu = load("res://scripts/ui/MainMenu.gd").new()
	main_menu.name = "MainMenu"
	add_child(main_menu)
	main_menu.setup(_vehicle_definitions, _vehicle_index)
	main_menu.set_input_manager(input_manager)
	main_menu.set_economy_state(_credits, _sandbox_mode, _owned_vehicles)
	main_menu.set_mission_records(game_modes.mission_records)
	main_menu.set_active_vehicle(_vehicle_index, vehicle.get_customization())
	main_menu.set_profile_display(vehicle.driving_profile)
	_last_reward_odo = vehicle.odometer_km
	_connect_menu_signals()
	if saved.has("sim_options") and saved["sim_options"] is Dictionary:
		_apply_sim_options(saved["sim_options"] as Dictionary)
	if saved.has("settings") and saved["settings"] is Dictionary:
		_apply_graphics_settings(saved["settings"] as Dictionary)
	else:
		_apply_graphics_settings({"preset": "Medium", "render_scale": 0.90, "msaa": 1, "ssao": true, "fov": 68.0, "traffic_density": 0.70})

	_scene_load_ms = float(Time.get_ticks_usec() - t0) / 1000.0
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
				float(t.get("exhaust_mult", 1.0)),
				float(t.get("ecu_mult", 1.0)),
				float(t.get("turbo_mult", 1.0)),
				float(t.get("weight_mult", 1.0)),
				String(t.get("tire_compound", "Street"))
			)
			_store_current_customization()
			save_progress("Updated performance package")
	)
	main_menu.caliper_selected.connect(func(cc: Color) -> void:
		if vehicle != null:
			vehicle.set_caliper_color(cc)
			_store_current_customization()
			main_menu.set_customization_preview(vehicle.get_customization())
			save_progress("Saved caliper finish")
	)
	main_menu.wheel_style_selected.connect(func(style_idx: int) -> void:
		if vehicle != null:
			vehicle.set_wheel_style(style_idx)
			_store_current_customization()
			main_menu.set_customization_preview(vehicle.get_customization())
			save_progress("Saved wheel style")
	)
	main_menu.window_tint_selected.connect(func(alpha: float) -> void:
		if vehicle != null:
			vehicle.set_window_tint(alpha)
			_store_current_customization()
			main_menu.set_customization_preview(vehicle.get_customization())
			save_progress("Saved window tint")
	)
	main_menu.license_plate_changed.connect(func(plate: String) -> void:
		if vehicle != null:
			vehicle.set_license_plate(plate)
			_store_current_customization()
			main_menu.set_customization_preview(vehicle.get_customization())
			save_progress("Updated license plate")
	)
	main_menu.world_map_requested.connect(func() -> void:
		if hud != null and hud.nav_map != null and not hud.nav_map.is_full_map_open():
			hud.nav_map.toggle_full_map()
	)
	main_menu.test_drive_requested.connect(func(_id: StringName) -> void:
		if hud != null:
			hud.set_station_prompt("Test Driving " + (vehicle.definition.display_name if vehicle != null else ""))
	)
	main_menu.buy_vehicle_requested.connect(func(id: StringName, price: int) -> void:
		var id_s := String(id)
		if not _owned_vehicles.has(id_s):
			if not _sandbox_mode and _credits < price:
				main_menu.set_save_feedback("Insufficient credits (Need CR %d)" % price)
				return
			if not _sandbox_mode:
				_credits -= price
			_owned_vehicles.append(id_s)
		select_vehicle_by_id(id)
		main_menu.set_economy_state(_credits, _sandbox_mode, _owned_vehicles)
		save_progress("Purchased " + id_s)
	)
	main_menu.sell_vehicle_requested.connect(func(id: StringName, value: int) -> void:
		var id_s := String(id)
		if _sandbox_mode or _owned_vehicles.size() <= 1 or not _owned_vehicles.has(id_s):
			return
		_owned_vehicles.erase(id_s)
		_credits += value
		select_vehicle_by_id(StringName(_owned_vehicles[0]))
		main_menu.set_economy_state(_credits, _sandbox_mode, _owned_vehicles)
		save_progress("Sold vehicle (+CR %d)" % value)
	)
	main_menu.repair_requested.connect(func(_cost: int) -> void:
		_perform_service("garage")
	)
	main_menu.refuel_requested.connect(func(_cost: int) -> void:
		_perform_service(_energy_service_type())
	)
	main_menu.sandbox_toggled.connect(func(enabled: bool) -> void:
		_sandbox_mode = enabled
		main_menu.set_economy_state(_credits, _sandbox_mode, _owned_vehicles)
		save_progress("Sandbox Mode " + ("enabled" if enabled else "disabled (Career active)"))
	)
	main_menu.keybind_changed.connect(func(act: String, kc: int) -> void:
		if input_manager != null and input_manager.has_method("rebind_action"):
			input_manager.rebind_action(act, kc)
			save_progress("Updated control: " + act)
	)
	main_menu.reset_keybinds_requested.connect(func() -> void:
		if input_manager != null and input_manager.has_method("reset_default_keybinds"):
			input_manager.reset_default_keybinds()
			main_menu.set_input_manager(input_manager)
			save_progress("Reset default keyboard controls")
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
		if game_modes != null:
			game_modes.start_mode(gm)
	)
	main_menu.custom_session_started.connect(func(cfg: Dictionary) -> void:
		if hud != null:
			hud.set_game_mode("Custom Session")
		if game_modes != null:
			game_modes.start_mode("Custom Session", cfg)
	)
	main_menu.photo_mode_requested.connect(func() -> void:
		_toggle_photo_mode(true)
	)
	main_menu.simulation_options_changed.connect(func(opts: Dictionary) -> void:
		_apply_sim_options(opts)
		save_progress("Saved simulation settings")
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
		if game_modes != null:
			game_modes.start_mode("Unlimited Free Roam")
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
	_last_reward_odo = vehicle.odometer_km
	if not _sim_options.is_empty():
		_apply_sim_options(_sim_options)
	vehicle.ownership_enabled = bool(_saved_settings.get("ownership", true))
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
	if _diagnostic_session:
		return true
	if vehicle == null or not is_instance_valid(vehicle) or vehicle.definition == null:
		return false
	_store_current_customization()
	var ok := SaveManager.save_state({
		"vehicle_id": String(vehicle.definition.identifier),
		"player_pos": [vehicle.global_position.x, vehicle.global_position.y, vehicle.global_position.z],
		"player_rot_y": vehicle.rotation.y,
		"road_wetness": _road_wetness,
		"night_mode": world_environment_is_night(),
		"credits": _credits,
		"sandbox_mode": _sandbox_mode,
		"owned_vehicles": _owned_vehicles,
		"keybinds": input_manager.get_keybinds() if (input_manager != null and input_manager.has_method("get_keybinds")) else {},
		"customizations": _saved_customizations,
		"settings": _saved_settings,
		"sim_options": _sim_options,
		"best_times": game_modes.best_times if game_modes != null else {},
		"mission_records": game_modes.mission_records if game_modes != null else {},
		"discovered_pois": hud.nav_map.get_discovered_map() if (hud != null and hud.nav_map != null) else {},
	})
	if main_menu != null and not feedback.is_empty():
		main_menu.set_save_feedback(feedback if ok else "Save failed")
	return ok

func _apply_graphics_settings(s: Dictionary) -> void:
	for k in s:
		_saved_settings[k] = s[k]
	var settings := _saved_settings
	var manual_scale := clampf(float(settings.get("render_scale", 0.90)), 0.7, 1.0)
	_adaptive_resolution.configure(bool(settings.get("adaptive_resolution", false)) and not _diagnostic_session, manual_scale)
	var vp := get_viewport()
	if vp != null:
		vp.scaling_3d_scale = _adaptive_resolution.scale
		var msaa_idx := int(settings.get("msaa", 1))
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][clampi(msaa_idx, 0, 2)]
	if world != null and world.world_environment != null and world.world_environment.environment != null:
		world.world_environment.environment.ssao_enabled = bool(settings.get("ssao", true))
	if camera_rig != null and settings.has("fov"):
		camera_rig.set_chase_fov(float(settings["fov"]))
	if traffic != null and settings.has("traffic_density"):
		traffic.set_density(float(settings["traffic_density"]))
	if settings.has("volume_pct"):
		var lin := clampf(float(settings["volume_pct"]) / 100.0, 0.001, 1.0)
		AudioServer.set_bus_volume_db(0, linear_to_db(lin))
		AudioServer.set_bus_mute(0, float(settings["volume_pct"]) <= 0.5)
	if vehicle != null and settings.has("ownership"):
		vehicle.ownership_enabled = bool(settings["ownership"])
	if main_menu != null:
		main_menu.set_graphics_state(settings)


func _process(delta: float) -> void:
	if _adaptive_resolution.enabled and DisplayServer.get_name() != "headless" and not get_tree().paused and (camera_rig == null or not camera_rig.photo_mode_active):
		if _adaptive_resolution.sample(delta):
			get_viewport().scaling_3d_scale = _adaptive_resolution.scale
	else:
		_adaptive_resolution.reset_sampling()
	if get_tree() != null and not get_tree().paused:
		_autosave_accum += delta
		if _autosave_accum >= 30.0:
			_autosave_accum = 0.0
			save_progress()
		if world != null and vehicle != null and is_instance_valid(vehicle):
			world.update_streaming(vehicle.global_position)
			if absf(vehicle._surface_wetness - world._road_wetness) > 0.02:
				_road_wetness = world._road_wetness
				vehicle.set_surface_wetness(_road_wetness)
			_update_station_proximity()
			if vehicle.odometer_km - _last_reward_odo >= 1.0:
				var whole_km := int(floor(vehicle.odometer_km - _last_reward_odo))
				_last_reward_odo += float(whole_km)
				_credits += whole_km * 150
				if main_menu != null:
					main_menu.set_economy_state(_credits, _sandbox_mode, _owned_vehicles)
	if hud != null and camera_rig != null and camera_rig.has_method("get_display_mode_name"):
		hud.set_camera_label(camera_rig.get_display_mode_name())

func _connect_photo_signals() -> void:
	if hud == null:
		return
	hud.photo_fov_changed.connect(func(fv: float) -> void:
		if camera_rig != null:
			camera_rig.set_free_fov(fv)
	)
	hud.photo_exposure_changed.connect(func(ex: float) -> void:
		if world != null:
			world.exposure_override = ex
			if world.world_environment != null and world.world_environment.environment != null:
				world.world_environment.environment.tonemap_exposure = ex
	)
	hud.photo_time_changed.connect(func(hrs: float) -> void:
		if world != null:
			world.set_time_hours(hrs)
	)
	hud.photo_weather_selected.connect(func(wv: int) -> void:
		if world != null:
			_road_wetness = world.set_weather(wv)
	)
	hud.photo_capture_requested.connect(func() -> void:
		hud.set_hud_visible_for_capture(false)
		await _capture_viewport_screenshot("photo")
		hud.set_hud_visible_for_capture(true)
	)
	hud.photo_exit_requested.connect(func() -> void:
		_toggle_photo_mode(false)
	)

func _toggle_photo_mode(enter: bool) -> void:
	if camera_rig == null or hud == null:
		return
	if enter:
		camera_rig.enter_photo_mode()
		var cur_h := world.time_hours if world != null else 9.5
		var cur_exp := world.world_environment.environment.tonemap_exposure if (world != null and world.world_environment != null) else 0.92
		hud.open_photo_mode(true, cur_h, cur_exp, camera_rig._free_fov)
	else:
		if world != null:
			world.exposure_override = -1.0
		camera_rig.exit_photo_mode()
		hud.open_photo_mode(false)

func _apply_sim_options(opts: Dictionary) -> void:
	for k in opts:
		_sim_options[k] = opts[k]
	if hud != null and opts.has("units_imperial"):
		hud.set_units(bool(opts["units_imperial"]))
	if world != null:
		if opts.has("dynamic_time"):
			world.dynamic_time_enabled = bool(opts["dynamic_time"])
		if opts.has("dynamic_weather"):
			world.dynamic_weather_enabled = bool(opts["dynamic_weather"])
	if vehicle != null:
		if opts.has("damage_enabled"):
			vehicle.damage_enabled = bool(opts["damage_enabled"])
		if opts.has("input_sensitivity"):
			vehicle.input_sensitivity = float(opts["input_sensitivity"])
		if opts.has("mouse_steer"):
			vehicle.mouse_steering_enabled = bool(opts["mouse_steer"])
		if opts.has("abs"):
			vehicle.assists_abs = bool(opts["abs"])
		if opts.has("tcs"):
			vehicle.assists_tcs = bool(opts["tcs"])
		if opts.has("esc"):
			vehicle.assists_esc = bool(opts["esc"])
	if input_manager != null and input_manager.has_method("set_steering_deadzone") and opts.has("steer_deadzone"):
		input_manager.set_steering_deadzone(float(opts["steer_deadzone"]))

const SERVICE_RADIUS := 26.0
const SERVICE_STOP_KMH := 2.0
const REPAIR_PRICE := 1200
const ENERGY_PRICE := 350

func _energy_service_type() -> String:
	return "ev" if vehicle != null and vehicle.definition != null and vehicle.definition.electric_motor else "fuel"

func _nearest_service() -> Dictionary:
	if vehicle == null or world == null:
		return {}
	var nearest: Dictionary = {}
	var min_dist := SERVICE_RADIUS
	for poi in world.get_pois():
		var kind := String(poi.get("type", ""))
		if kind not in ["garage", "fuel", "ev"]:
			continue
		var distance := vehicle.global_position.distance_to(poi["position"] as Vector3)
		if distance < min_dist and distance <= float(poi.get("service_radius", SERVICE_RADIUS)):
			nearest = poi
			min_dist = distance
	return nearest

func _service_cost(kind: String) -> int:
	if _sandbox_mode:
		return 0
	return REPAIR_PRICE if kind == "garage" else ceili(ENERGY_PRICE * clampf(1.0 - vehicle.fuel_level, 0.0, 1.0))

func _service_feedback(message: String) -> void:
	_station_feedback_until_msec = Time.get_ticks_msec() + 2600
	if main_menu != null:
		main_menu.set_save_feedback(message)
	if hud != null:
		hud.set_station_prompt(message)

# Both menu and roadside actions use one transaction. Quick service in the
# garage menu remains available as before; the physical F action requires
# a nearby compatible station and a stopped car.
func _perform_service(kind: String, at_station: bool = false) -> bool:
	if vehicle == null or vehicle.definition == null:
		return false
	if kind != "garage" and kind != _energy_service_type():
		_service_feedback("Use a charging station" if _energy_service_type() == "ev" else "Use a fuel station")
		return false
	if at_station:
		if vehicle.speed_kmh() > SERVICE_STOP_KMH:
			_service_feedback("Stop the vehicle before servicing")
			return false
		var poi := _nearest_service()
		if poi.is_empty() or String(poi["type"]) != kind:
			_service_feedback("No compatible service station nearby")
			return false
	if kind == "garage":
		if vehicle.vehicle_health >= 0.999 and vehicle.tire_wear <= 0.001 and vehicle.brake_wear <= 0.001:
			_service_feedback("Vehicle is already serviced")
			return false
	elif vehicle.fuel_level >= 0.999:
		_service_feedback("Battery already full" if kind == "ev" else "Tank already full")
		return false
	var cost := _service_cost(kind)
	if _credits < cost and not _sandbox_mode:
		_service_feedback("Need CR %d" % cost)
		return false
	_credits -= cost
	if kind == "garage":
		vehicle.repair_vehicle(true)
		vehicle.engine_temp_c = 86.0
	else:
		vehicle.refuel_or_recharge(1.0)
	_store_current_customization()
	if main_menu != null:
		main_menu.set_economy_state(_credits, _sandbox_mode, _owned_vehicles)
		main_menu.set_customization_preview(vehicle.get_customization())
	var message := ("Vehicle serviced" if kind == "garage" else ("Battery charged" if kind == "ev" else "Tank refilled")) + (" (free)" if _sandbox_mode else " (CR %d)" % cost)
	var saved := save_progress(message)
	_service_feedback(message if saved else message + " — save failed")
	return true

func _update_station_proximity() -> void:
	if hud == null or world == null or vehicle == null or Time.get_ticks_msec() < _station_feedback_until_msec:
		return
	var prompt := ""
	var service := _nearest_service()
	if not service.is_empty():
		var kind := String(service["type"])
		if kind != "garage" and kind != _energy_service_type():
			prompt = "EV charging only" if kind == "ev" else "Fuel vehicles only"
		elif vehicle.speed_kmh() > SERVICE_STOP_KMH:
			prompt = "Stop to use " + String(service["name"])
		else:
			var cost := _service_cost(kind)
			var action := "Repair & service" if kind == "garage" else ("Charge battery" if kind == "ev" else "Refuel")
			prompt = "[F] %s • %s" % [action, "Free" if _sandbox_mode else "CR %d" % cost]
	else:
		for poi in world.get_pois():
			if String(poi["type"]) == "parking" and vehicle.global_position.distance_to(poi["position"] as Vector3) < 24.0:
				prompt = "Parked in %s" % String(poi["name"])
				break
	hud.set_station_prompt(prompt)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_progress()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("photo_mode", false) and camera_rig != null:
		if main_menu != null and main_menu.visible:
			main_menu.set_menu_open(false)
		_toggle_photo_mode(not camera_rig.photo_mode_active)
		return
	if event.is_action_pressed("pause", false) and main_menu != null:
		if camera_rig != null and camera_rig.photo_mode_active:
			_toggle_photo_mode(false)
			return
		if hud != null and hud.nav_map != null and hud.nav_map.is_full_map_open():
			hud.nav_map.toggle_full_map()
		else:
			if not main_menu.visible and is_instance_valid(vehicle):
				main_menu.set_customization_preview(vehicle.get_customization())
			main_menu.toggle_menu()
		return
	if get_tree() != null and get_tree().paused:
		return
	if event.is_action_pressed("map", false) and hud != null and hud.nav_map != null:
		hud.nav_map.toggle_full_map()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F and vehicle != null:
		var service := _nearest_service()
		if not service.is_empty():
			_perform_service(String(service["type"]), true)
			return

	if event.is_action_pressed("reset_vehicle") and vehicle != null:
		if game_modes != null:
			game_modes.cancel_mission("Vehicle reset to road")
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
	elif arguments.has("--capture-suite"):
		if DisplayServer.get_name() == "headless":
			push_error("The screenshot suite requires a graphical run, not headless.")
			get_tree().quit(2)
			return
		var output := ""
		for argument in arguments:
			if argument.begins_with("--qa-output="):
				output = argument.trim_prefix("--qa-output=")
		var ok := await _run_full_screenshot_suite(output)
		get_tree().quit(0 if ok else 1)
	elif arguments.has("--benchmark"):
		if DisplayServer.get_name() == "headless":
			push_error("The GPU benchmark requires a graphical run, not headless.")
			get_tree().quit(2)
			return
		await _run_gtx1650_benchmark()
		get_tree().quit()

func _place_vehicle_on_route(station_m: float, lane_offset: float = -1.85) -> void:
	if world == null or world.route == null or vehicle == null:
		return
	var d := clampf(station_m, 20.0, world.route.get_baked_length() - 20.0)
	var pt := world.route.sample_baked(d, true)
	var fwd := world.get_forward_at(d)
	var side := Vector3(-fwd.z, 0.0, fwd.x).normalized()
	vehicle.freeze = true
	vehicle.linear_velocity = Vector3.ZERO
	vehicle.angular_velocity = Vector3.ZERO
	vehicle.engine_force = 0.0
	vehicle.brake = 0.0
	vehicle.global_position = pt + side * lane_offset + Vector3.UP * 0.45
	vehicle.global_basis = Basis.looking_at(fwd, Vector3.UP)
	vehicle.sleeping = false
	vehicle.freeze = false

func _run_full_screenshot_suite(output: String = "") -> bool:
	var suite_dir := ProjectSettings.globalize_path("user://diagnostics/suite_%d" % int(Time.get_unix_time_from_system())) if output.is_empty() else output
	if not suite_dir.is_absolute_path() or (not DirAccess.dir_exists_absolute(suite_dir) and DirAccess.make_dir_recursive_absolute(suite_dir) != OK):
		push_error("Cannot create QA screenshot directory: " + suite_dir)
		return false
	var saved_count := 0
	await get_tree().create_timer(0.8).timeout
	camera_rig.set_mode("chase")
	await get_tree().process_frame
	if not await _save_png_to(suite_dir.path_join("07_highway.png")):
		return false
	saved_count += 1
	camera_rig.set_mode("cockpit")
	await get_tree().create_timer(0.45).timeout
	if not await _save_png_to(suite_dir.path_join("04_cockpit.png")):
		return false
	saved_count += 1
	camera_rig.set_mode("chase")
	select_vehicle_by_id(&"everyday_evsedan24")
	_place_vehicle_on_route(1680.0, -1.85)
	camera_rig.bind(vehicle)
	await get_tree().create_timer(0.55).timeout
	if not await _save_png_to(suite_dir.path_join("05_third_person.png")):
		return false
	saved_count += 1
	select_vehicle_by_id(&"suv90")
	_place_vehicle_on_route(2980.0, -1.85)
	camera_rig.bind(vehicle)
	await get_tree().create_timer(0.55).timeout
	if not await _save_png_to(suite_dir.path_join("06_city.png")):
		return false
	saved_count += 1
	select_vehicle_by_id(&"sports_coupe72")
	_place_vehicle_on_route(890.0, -1.85)
	camera_rig.bind(vehicle)
	await get_tree().create_timer(0.55).timeout
	if not await _save_png_to(suite_dir.path_join("08_countryside.png")):
		return false
	saved_count += 1
	_place_vehicle_on_route(2020.0, -1.85)
	vehicle.headlights_on = true
	world.set_time_of_day(WorldBuilder.TimeOfDay.NIGHT)
	camera_rig.bind(vehicle)
	await get_tree().create_timer(0.55).timeout
	if not await _save_png_to(suite_dir.path_join("09_night.png")):
		return false
	saved_count += 1
	world.set_time_of_day(WorldBuilder.TimeOfDay.AFTERNOON)
	_road_wetness = world.set_weather(WorldBuilder.WeatherType.HEAVY_RAIN)
	vehicle.set_surface_wetness(_road_wetness)
	vehicle.wiper_mode = 3
	world.update_streaming(vehicle.global_position)
	await get_tree().create_timer(0.8).timeout
	if not await _save_png_to(suite_dir.path_join("10_rain.png")):
		return false
	saved_count += 1
	world.set_weather(WorldBuilder.WeatherType.CLEAR)
	vehicle.wiper_mode = 4
	_toggle_photo_mode(true)
	hud.photo_time_changed.emit(17.8)
	hud.photo_fov_changed.emit(48.0)
	await get_tree().create_timer(0.4, true).timeout
	if not await _save_png_to(suite_dir.path_join("03d_photo_mode.png")):
		return false
	saved_count += 1
	_toggle_photo_mode(false)
	main_menu.set_menu_open(true, "home")
	await get_tree().create_timer(0.35, true).timeout
	if not await _save_png_to(suite_dir.path_join("01_main_menu.png")):
		return false
	saved_count += 1
	main_menu.set_menu_open(true, "showroom")
	await get_tree().create_timer(0.45, true).timeout
	if not await _save_png_to(suite_dir.path_join("02_showroom.png")):
		return false
	saved_count += 1
	main_menu.set_menu_open(true, "garage")
	await get_tree().create_timer(0.45, true).timeout
	if not await _save_png_to(suite_dir.path_join("03_garage.png")):
		return false
	saved_count += 1
	main_menu.set_menu_open(true, "upgrades")
	await get_tree().create_timer(0.45, true).timeout
	if not await _save_png_to(suite_dir.path_join("03b_upgrades.png")):
		return false
	saved_count += 1
	main_menu.set_menu_open(true, "settings")
	await get_tree().create_timer(0.45, true).timeout
	if not await _save_png_to(suite_dir.path_join("03c_settings.png")):
		return false
	saved_count += 1
	print("PHASE10_SCREENSHOT_SUITE_SAVED: ", saved_count, " screenshots in ", suite_dir)
	return saved_count == 13

func _save_png_to(abs_path: String) -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	await RenderingServer.frame_post_draw
	var tex := get_viewport().get_texture()
	if tex == null:
		return false
	var img := tex.get_image()
	if img == null or img.is_empty():
		return false
	var result := img.save_png(abs_path)
	if result != OK:
		push_error("Screenshot write failed: " + abs_path)
		return false
	print("SUITE_SCREENSHOT_SAVED: ", abs_path)
	return true

func _run_gtx1650_benchmark() -> void:
	print("BENCHMARK_START gpu=", RenderingServer.get_video_adapter_name(), " resolution=", get_window().size, " scene_load_ms=", snappedf(_scene_load_ms, 0.1))
	var configs := [
		{"name": "Low_1080p", "render_scale": 0.80, "msaa": 0, "ssao": false, "weather": WorldBuilder.WeatherType.CLEAR, "tod": WorldBuilder.TimeOfDay.MORNING},
		{"name": "Medium_1080p_Recommended", "render_scale": 0.90, "msaa": 1, "ssao": true, "weather": WorldBuilder.WeatherType.CLEAR, "tod": WorldBuilder.TimeOfDay.MORNING},
		{"name": "High_1080p", "render_scale": 1.00, "msaa": 2, "ssao": true, "weather": WorldBuilder.WeatherType.CLEAR, "tod": WorldBuilder.TimeOfDay.MORNING},
		{"name": "City_Cockpit_Medium", "render_scale": 0.90, "msaa": 1, "ssao": true, "weather": WorldBuilder.WeatherType.CLEAR, "tod": WorldBuilder.TimeOfDay.MORNING, "station": 3020.0, "camera": "cockpit"},
		{"name": "Night_HeavyRain_Medium", "render_scale": 0.90, "msaa": 1, "ssao": true, "weather": WorldBuilder.WeatherType.HEAVY_RAIN, "tod": WorldBuilder.TimeOfDay.NIGHT, "station": 3020.0, "camera": "cockpit"},
	]
	for cfg in configs:
		var station := float(cfg.get("station", 2000.0))
		var fwd := world.get_forward_at(station)
		var side := Vector3(-fwd.z, 0.0, fwd.x).normalized()
		vehicle.freeze = true
		vehicle.linear_velocity = Vector3.ZERO
		vehicle.angular_velocity = Vector3.ZERO
		vehicle.global_position = world.route.sample_baked(station, true) - side * 1.85 + Vector3.UP * 0.15
		vehicle.global_basis = Basis.looking_at(fwd, Vector3.UP)
		camera_rig.set_mode(String(cfg.get("camera", "chase")))
		_apply_graphics_settings(cfg)
		world.set_time_of_day(int(cfg["tod"]))
		_road_wetness = world.set_weather(int(cfg["weather"]))
		vehicle.set_surface_wetness(_road_wetness)
		vehicle.headlights_on = (int(cfg["tod"]) == WorldBuilder.TimeOfDay.NIGHT)
		world.update_streaming(vehicle.global_position)
		for _w in range(90):
			await get_tree().process_frame
		var frame_ms_list: Array[float] = []
		var t_prev := Time.get_ticks_usec()
		for _f in range(300):
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			frame_ms_list.append(float(now - t_prev) / 1000.0)
			t_prev = now
		frame_ms_list.sort()
		var sum_ms := 0.0
		for v in frame_ms_list:
			sum_ms += v
		var avg_ms := sum_ms / float(frame_ms_list.size())
		var p99_ms: float = frame_ms_list[mini(int(floor(frame_ms_list.size() * 0.99)), frame_ms_list.size() - 1)]
		var avg_fps := 1000.0 / maxf(avg_ms, 0.001)
		var low1_fps := 1000.0 / maxf(p99_ms, 0.001)
		var draw_calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var vram_mb := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
		var ram_mb := OS.get_static_memory_usage() / 1048576.0
		print("BENCHMARK_RESULT profile=%s avg_fps=%.1f low1_fps=%.1f avg_ms=%.2f p99_ms=%.2f draw_calls=%d vram_mib=%.1f ram_mib=%.1f" % [
			cfg["name"], avg_fps, low1_fps, avg_ms, p99_ms, draw_calls, vram_mb, ram_mb
		])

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
