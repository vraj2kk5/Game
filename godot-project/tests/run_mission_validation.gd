extends SceneTree
var _checks := 0
var _failures := 0
var _rewards: Array[int] = []
var _reasons: Array[String] = []
var _mode: GameModeManager
var _car: VehicleController

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, description: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: ", description)

# Fixture advances one mission update at a real world checkpoint. The
# physics and navigation integration are separately audited by run_validation.
func _arrive(pos: Vector3, speed: float = 0.0, dt: float = 0.25) -> void:
	_car.global_position = pos
	_car.linear_velocity = Vector3(0, 0, -speed)
	_mode._process(dt)

func _run() -> void:
	var input := preload("res://scripts/core/InputManager.gd").new()
	root.add_child(input)
	var world := WorldBuilder.new()
	root.add_child(world)
	world.build()
	_car = VehicleController.new()
	root.add_child(_car)
	_car.build(world, VehicleRegistry.get_definition(&"breeze_hatch_gl"))
	_car.set_process(false)
	_car.set_physics_process(false)
	_car.freeze = true
	var nav := preload("res://scripts/ui/NavigationMap.gd").new()
	root.add_child(nav)
	nav.setup(world, _car)
	_mode = GameModeManager.new()
	root.add_child(_mode)
	_mode.setup(world, _car, nav)
	_mode.set_process(false)
	_mode.mission_completed.connect(func(_n: String, reward: int, _summary: String, _pb: bool) -> void: _rewards.append(reward))
	_mode.mission_failed.connect(func(_n: String, reason: String) -> void: _reasons.append(reason))
	_mode.start_mode("Time Trial")
	_check(_mode._checkpoints.size() == 4 and nav._has_waypoint, "Time trial has ordered gates and GPS")
	var finish := _mode._checkpoints[-1]["pos"] as Vector3
	_arrive(finish, 12.0)
	_check(_mode.mission_stage == 0 and _rewards.is_empty(), "Cannot skip to finish")
	for cp in _mode._checkpoints:
		_arrive(cp["pos"], 10.0, 2.0)
	_check(not _mode.mission_active and _rewards.size() == 1, "Ordered checkpoint completion rewards once")
	_check(_mode.best_times.has("Time Trial"), "Time trial PB recorded")
	_check(int(_mode.mission_records["Time Trial"]["completed"]) == 1, "Mission completion tracked")
	_mode._process(1.0)
	_check(_rewards.size() == 1, "No duplicate reward after completion")
	_mode.start_mode("Delivery Mission")
	_check(_mode._target_label.contains("Industrial Yard"), "Cargo starts at industrial yard")
	_check(not nav._active_path_world.is_empty(), "Cargo pickup is reachable via GPS")
	var target := _mode._target_pos
	_arrive(target, 12.0, 3.0)
	_check(_mode.mission_stage == 0, "Fast drive-through does not load freight")
	_arrive(target, 0.0, 1.0)
	_check(_mode.mission_stage == 0, "Loading requires continuous dwell")
	_arrive(target + Vector3(30, 0, 0), 0.0, 0.25)
	_check(is_zero_approx(_mode._hold_timer), "Leaving area resets hold")
	_arrive(target, 0.0, 2.1)
	_check(_mode.mission_stage == 1 and _mode._target_label.contains("Unload"), "Cargo loaded after stop")
	_check(not nav._active_path_world.is_empty(), "Service drop-off route connected")
	_car.vehicle_health = 0.5
	_arrive(_mode._target_pos, 0.0, 2.1)
	_check(not _mode.mission_active and _rewards[-1] < 1800 and _rewards[-1] >= 900, "Damaged cargo affects reward")
	_mode.start_mode("Taxi Mission")
	_arrive(_mode._target_pos, 0.0, 2.1)
	_check(_mode.mission_stage == 1, "Passenger pickup requires stop")
	_arrive(_mode._target_pos, 0.0, 2.1)
	_check(not _mode.mission_active and _rewards.size() == 3, "Passenger dropoff completes")
	_mode.start_mode("Parking Challenge")
	var garage: Vector3 = _mode._poi_pos("garage", 1310.0)
	_check(_mode._target_pos.is_equal_approx(garage), "Parking uses exact paved service position")
	_arrive(garage, 0.0, 1.3)
	_check(not _mode.mission_active, "Parking hold completes")
	_mode.start_mode("Precision Driving")
	_car.current_surface_type = 2
	_arrive(_mode._target_pos, 10.0, 3.6)
	_check(not _mode.mission_active and _reasons[-1].contains("off-road"), "Precision fails excessive off-road travel")
	_car.current_surface_type = 0
	_mode.start_mode("Fuel Economy Challenge")
	_check(_mode.mission_active and _mode._energy_unit() == "L", "ICE fuel units")
	_car.fuel_consumed_trip_units = _mode._eco_budget + 0.1
	_mode._process(0.1)
	_check(not _mode.mission_active and _reasons[-1].contains("economy budget"), "Economy budget enforced immediately")
	_mode.start_mode("Long-Distance Road Trip")
	_check(_mode._checkpoints.size() == 5, "Five road-trip destinations")
	_mode.cancel_mission("Vehicle reset to road")
	_check(not _mode.mission_active and not nav._has_waypoint, "Reset cancels mission and clears GPS")
	_mode.start_mode("Highway Driving")
	_check(_mode._checkpoints.size() == 3, "Highway mode has ordered exits")
	_mode.set_vehicle(null)
	_check(not _mode.mission_active, "Vehicle switching cancels mission")
	_mode.set_vehicle(_car)
	_mode.start_mode("invalid")
	_check(_mode.active_mode == "Unlimited Free Roam" and not _mode.mission_active, "Unknown mode safely falls back to free roam")
	_mode.start_mode("City Driving")
	_check(_mode._checkpoints.size() == 3, "City route gates are initialized")
	_check(_mode.process_mode == Node.PROCESS_MODE_PAUSABLE and _car.process_mode == Node.PROCESS_MODE_PAUSABLE and world.process_mode == Node.PROCESS_MODE_PAUSABLE, "Mission, vehicle and weather are pausable children")
	_mode.set_process(true)
	_car.set_process(true)
	_mode.elapsed_s = 1.0
	_car.linear_velocity = Vector3(0, 0, -10.0)
	var before_odo := _car.odometer_km
	var before_fuel := _car.fuel_level
	paused = true
	for i in range(5):
		await process_frame
	_check(is_equal_approx(_mode.elapsed_s, 1.0) and is_equal_approx(_car.odometer_km, before_odo) and is_equal_approx(_car.fuel_level, before_fuel), "Pause does not advance time, odometer or fuel")
	paused = false
	_mode.set_process(false)
	_car.set_process(false)
	_mode.start_mode("Unlimited Free Roam")
	_check(not _mode.mission_active, "Free roam remains unrestricted")
	_car.global_position = garage + Vector3.UP
	_mode._speed_limit_position = Vector3(INF, INF, INF)
	_check(_mode.get_current_speed_limit_kmh() == 20, "Service forecourt speed limit")
	_car.global_position = world.route.sample_baked(2000.0) + Vector3.UP
	_mode._speed_limit_position = Vector3(INF, INF, INF)
	_check(_mode.get_current_speed_limit_kmh() == 100, "Main expressway limit")
	_check(SaveManager.save_state({"mission_records": _mode.mission_records}), "Mission records write to local save")
	var saved := SaveManager.load_state()
	_check(int(saved["mission_records"]["Time Trial"]["completed"]) == 1, "Progress records survive reload")
	SaveManager.clear_save()
	_car.cleanup()
	for child in root.get_children():
		child.queue_free()
	await process_frame
	print("MISSION_VALIDATION: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
