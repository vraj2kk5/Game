class_name GameModeManager
extends Node

signal mission_completed(mode_name: String, reward_credits: int, summary: String, is_new_record: bool)
signal mission_failed(mode_name: String, reason: String)

const MODES := [
	"Unlimited Free Roam",
	"Highway Driving",
	"City Driving",
	"Time Trial",
	"Parking Challenge",
	"Precision Driving",
	"Fuel Economy Challenge",
	"Delivery Mission",
	"Taxi Mission",
	"Long-Distance Road Trip",
	"Custom Session",
]

var world: WorldBuilder
var vehicle: VehicleController
var nav_map: Control

var active_mode := "Unlimited Free Roam"
var mission_active := false
var mission_stage := 0
var elapsed_s := 0.0
var distance_m := 0.0
var target_distance_m := 0.0
var _start_odo_km := 0.0
var _start_fuel_units := 0.0
var _target_pos := Vector3.ZERO
var _target_label := ""
var _hold_timer := 0.0
var _offroad_accum := 0.0
var _comfort_pct := 100.0
var _last_health := 1.0
var _last_result_banner := ""
var _result_banner_timer := 0.0
var _checkpoints: Array[Dictionary] = []
var best_times: Dictionary = {}
var custom_config: Dictionary = {
	"district": "Highway",
	"time_of_day": 1,
	"weather": 0,
	"traffic_density": 0.70,
	"damage_enabled": true,
	"target_km": 2.5,
}
var _beacon: MeshInstance3D

func setup(world_builder: WorldBuilder, player_vehicle: VehicleController, navigation_map: Control) -> void:
	world = world_builder
	vehicle = player_vehicle
	nav_map = navigation_map
	if _beacon == null:
		_beacon = MeshInstance3D.new()
		_beacon.name = "MissionBeacon"
		var cyl := CylinderMesh.new()
		cyl.top_radius = 4.6
		cyl.bottom_radius = 4.8
		cyl.height = 3.2
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.18, 0.90, 0.98, 0.34)
		cyl.material = mat
		_beacon.mesh = cyl
		_beacon.visible = false
		add_child(_beacon)

func set_vehicle(player_vehicle: VehicleController) -> void:
	vehicle = player_vehicle
	if vehicle != null:
		_start_odo_km = vehicle.odometer_km
		_start_fuel_units = vehicle.fuel_consumed_trip_units
		_last_health = vehicle.vehicle_health

func get_current_speed_limit_kmh() -> int:
	if world == null or world.route == null or vehicle == null or not is_instance_valid(vehicle):
		return 80
	var d := world.route.get_closest_offset(vehicle.global_position)
	if d >= 1320.0 and d <= 2680.0:
		return 100
	if (d >= 660.0 and d < 1320.0) or (d > 2680.0 and d <= 3360.0):
		return 50
	return 80

func start_mode(mode_name: String, cfg: Dictionary = {}) -> void:
	var canonical := "Time Trial" if mode_name == "Time Trials" else mode_name
	if canonical == "Free Roam":
		canonical = "Unlimited Free Roam"
	active_mode = canonical
	mission_stage = 0
	elapsed_s = 0.0
	distance_m = 0.0
	target_distance_m = 0.0
	_hold_timer = 0.0
	_offroad_accum = 0.0
	_comfort_pct = 100.0
	_last_result_banner = ""
	_result_banner_timer = 0.0
	_checkpoints.clear()
	if not cfg.is_empty():
		custom_config = cfg.duplicate(true)
	if _beacon != null:
		_beacon.visible = false
	if vehicle == null or world == null:
		return
	vehicle.trip_km = 0.0
	vehicle.fuel_consumed_trip_units = 0.0
	_start_odo_km = vehicle.odometer_km
	_start_fuel_units = vehicle.fuel_consumed_trip_units
	_last_health = vehicle.vehicle_health

	match canonical:
		"Unlimited Free Roam":
			mission_active = false
			if nav_map != null:
				nav_map.clear_waypoint()
		"Highway Driving":
			mission_active = true
			target_distance_m = 2400.0
			_place_at_station(1380.0)
			if nav_map != null:
				nav_map.set_waypoint(world.route.sample_baked(2640.0, true), "Expressway Exit")
		"City Driving":
			mission_active = true
			target_distance_m = 1400.0
			_place_at_station(2720.0)
			_set_beacon_target(_poi_pos("city", 3120.0), "Northern City Terminal")
		"Time Trial":
			mission_active = true
			target_distance_m = 1650.0
			_place_at_station(1400.0)
			_set_beacon_target(world.route.sample_baked(3050.0, true), "Time Trial Finish")
		"Parking Challenge":
			mission_active = true
			_place_at_station(1220.0)
			_set_beacon_target(_poi_pos("garage", 1310.0) + Vector3(8.0, 0.0, 0.0), "Designated Service Bay")
		"Precision Driving":
			mission_active = true
			target_distance_m = 1200.0
			_place_at_station(320.0)
			_set_beacon_target(world.route.sample_baked(1520.0, true), "Precision Finish Gate")
		"Fuel Economy Challenge":
			mission_active = true
			target_distance_m = 1800.0
			_place_at_station(1350.0)
			_set_beacon_target(world.route.sample_baked(3150.0, true), "Eco Run Finish")
		"Delivery Mission":
			mission_active = true
			_place_at_station(980.0)
			var pickup := _poi_pos("parking", 1100.0)
			var dropoff := _poi_pos("garage", 1310.0)
			_checkpoints = [
				{"pos": pickup, "label": "Pickup: Cargo Depot"},
				{"pos": dropoff, "label": "Deliver: Service Hub"},
			]
			_set_beacon_target(pickup, "Pickup: Cargo Depot")
		"Taxi Mission":
			mission_active = true
			_place_at_station(760.0)
			var rider := _poi_pos("village", 840.0)
			var dest := _poi_pos("city", 3080.0)
			_checkpoints = [
				{"pos": rider, "label": "Pickup Passenger"},
				{"pos": dest, "label": "Drop-off: City Terminal"},
			]
			_set_beacon_target(rider, "Pickup Passenger")
		"Long-Distance Road Trip":
			mission_active = true
			target_distance_m = 6000.0
			_place_at_station(420.0)
			_checkpoints = [
				{"pos": world.route.sample_baked(1580.0, true), "label": "Leg 1: Expressway Viaduct"},
				{"pos": world.route.sample_baked(3080.0, true), "label": "Leg 2: City Terminal"},
				{"pos": _poi_pos("fuel", 2104.0), "label": "Leg 3: Highway Fuel Stop"},
			]
			_set_beacon_target(_checkpoints[0]["pos"] as Vector3, String(_checkpoints[0]["label"]))
		"Custom Session":
			mission_active = float(custom_config.get("target_km", 2.0)) > 0.0
			target_distance_m = float(custom_config.get("target_km", 2.0)) * 1000.0
			var d_choice := String(custom_config.get("district", "Highway"))
			var spawn_d := 1420.0 if d_choice == "Highway" else (2840.0 if d_choice == "City" else (820.0 if d_choice == "Village" else 380.0))
			_place_at_station(spawn_d)
			var goal_d := clampf(spawn_d + minf(target_distance_m, 2200.0), 100.0, world.route.get_baked_length() - 80.0)
			if mission_active:
				_set_beacon_target(world.route.sample_baked(goal_d, true), "Custom Finish")
			else:
				if nav_map != null:
					nav_map.clear_waypoint()

func _process(delta: float) -> void:
	if _result_banner_timer > 0.0:
		_result_banner_timer = maxf(_result_banner_timer - delta, 0.0)
		if _result_banner_timer <= 0.0:
			_last_result_banner = ""
	if not mission_active or vehicle == null or not is_instance_valid(vehicle):
		return
	if vehicle.speed_mps() > 0.8 or elapsed_s > 0.1:
		elapsed_s += delta
	distance_m = (vehicle.odometer_km - _start_odo_km) * 1000.0

	if vehicle.current_surface_type != 0 and vehicle.speed_mps() > 2.0:
		_offroad_accum += delta
	if vehicle.vehicle_health < _last_health:
		var drop := _last_health - vehicle.vehicle_health
		_comfort_pct = maxf(_comfort_pct - drop * 160.0, 0.0)
		_last_health = vehicle.vehicle_health

	match active_mode:
		"Highway Driving", "City Driving", "Custom Session":
			if distance_m >= target_distance_m:
				_complete_mission(1100, "%.2f km completed cleanly!" % (distance_m / 1000.0))
		"Time Trial":
			if vehicle.global_position.distance_to(_target_pos) < 18.0:
				var prev_best := float(best_times.get("Time Trial", 0.0))
				var is_pb := prev_best <= 0.0 or elapsed_s < prev_best
				if is_pb:
					best_times["Time Trial"] = elapsed_s
				_complete_mission(1600, "Finish in %.1fs!" % elapsed_s, is_pb)
		"Parking Challenge":
			var d_bay := vehicle.global_position.distance_to(_target_pos)
			if d_bay <= 5.0 and vehicle.speed_kmh() < 3.5:
				_hold_timer += delta
				if _hold_timer >= 1.2:
					_complete_mission(950, "Parked cleanly in %.1fs!" % elapsed_s)
			else:
				_hold_timer = 0.0
		"Precision Driving":
			if _offroad_accum > 3.5:
				_fail_mission("Too much off-road deviation")
			elif vehicle.global_position.distance_to(_target_pos) < 20.0 or distance_m >= target_distance_m:
				_complete_mission(1450, "Precision corridor cleared (%.1fs off-road)" % _offroad_accum)
		"Fuel Economy Challenge":
			var used := maxf(vehicle.fuel_consumed_trip_units - _start_fuel_units, 0.0)
			if vehicle.global_position.distance_to(_target_pos) < 20.0 or distance_m >= target_distance_m:
				if used <= 1.35:
					_complete_mission(1500, "Eco target beat (%.2f L/kWh used)!" % used)
				else:
					_fail_mission("Exceeded eco fuel budget (%.2f > 1.35)" % used)
		"Delivery Mission", "Taxi Mission", "Long-Distance Road Trip":
			if vehicle.global_position.distance_to(_target_pos) < 22.0:
				mission_stage += 1
				if mission_stage < _checkpoints.size():
					var next_cp := _checkpoints[mission_stage]
					_set_beacon_target(next_cp["pos"] as Vector3, String(next_cp["label"]))
				else:
					var reward := 1800 if active_mode == "Delivery Mission" else (1500 if active_mode == "Taxi Mission" else 3200)
					_complete_mission(reward, "%s complete! Integrity %d%%" % [active_mode, int(_comfort_pct)])

func get_status_text() -> String:
	if not _last_result_banner.is_empty():
		return _last_result_banner
	if not mission_active:
		return "MODE: UNLIMITED FREE ROAM"
	var extra := ""
	match active_mode:
		"Highway Driving", "City Driving", "Custom Session":
			extra = "%.2f / %.2f km" % [distance_m / 1000.0, target_distance_m / 1000.0]
		"Time Trial":
			var pb := float(best_times.get("Time Trial", 0.0))
			extra = "Split: %.1fs%s" % [elapsed_s, (" (Best %.1fs)" % pb) if pb > 0.0 else ""]
		"Parking Challenge":
			var rem := vehicle.global_position.distance_to(_target_pos) if vehicle != null else 0.0
			extra = "Bay: %.0fm  Hold: %.1f/1.2s" % [rem, _hold_timer]
		"Precision Driving":
			extra = "Precision Dist %.0f/%.0fm | Off-road %.1f/3.5s" % [distance_m, target_distance_m, _offroad_accum]
		"Fuel Economy Challenge":
			var used := maxf(vehicle.fuel_consumed_trip_units - _start_fuel_units, 0.0) if vehicle != null else 0.0
			extra = "Eco Used: %.2f / 1.35 | %.0fm left" % [used, maxf(0.0, target_distance_m - distance_m)]
		"Delivery Mission", "Taxi Mission", "Long-Distance Road Trip":
			var rem_cp := vehicle.global_position.distance_to(_target_pos) if vehicle != null else 0.0
			extra = "%s (%.0fm) | Condition %d%%" % [_target_label, rem_cp, int(_comfort_pct)]
	return "MODE: %s  |  %s" % [active_mode.to_upper(), extra]

func _complete_mission(reward_cr: int, summary: String, is_pb: bool = false) -> void:
	var mode_done := active_mode
	mission_active = false
	if _beacon != null:
		_beacon.visible = false
	if nav_map != null:
		nav_map.clear_waypoint()
	_last_result_banner = "COMPLETED: %s (+CR %d)" % [summary, reward_cr]
	_result_banner_timer = 7.0
	mission_completed.emit(mode_done, reward_cr, summary, is_pb)

func _fail_mission(reason: String) -> void:
	var mode_failed := active_mode
	mission_active = false
	if _beacon != null:
		_beacon.visible = false
	if nav_map != null:
		nav_map.clear_waypoint()
	_last_result_banner = "MISSION FAILED: %s" % reason
	_result_banner_timer = 7.0
	mission_failed.emit(mode_failed, reason)

func _set_beacon_target(pos: Vector3, label: String) -> void:
	_target_pos = pos
	_target_label = label
	if _beacon != null:
		_beacon.global_position = pos + Vector3.UP * 1.4
		_beacon.visible = true
	if nav_map != null:
		nav_map.set_waypoint(pos, label)

func _poi_pos(poi_type: String, fallback_station: float) -> Vector3:
	if world != null:
		for p in world.get_pois():
			if String(p["type"]) == poi_type:
				return p["position"] as Vector3
		if world.route != null:
			return world.route.sample_baked(clampf(fallback_station, 20.0, world.route.get_baked_length() - 20.0), true)
	return Vector3.ZERO

func _place_at_station(station_m: float) -> void:
	if world == null or world.route == null or vehicle == null:
		return
	var d := clampf(station_m, 20.0, world.route.get_baked_length() - 40.0)
	var pt := world.route.sample_baked(d, true)
	var fwd := world.get_forward_at(d)
	var side := Vector3(-fwd.z, 0.0, fwd.x).normalized()
	vehicle.freeze = true
	vehicle.linear_velocity = Vector3.ZERO
	vehicle.angular_velocity = Vector3.ZERO
	vehicle.engine_force = 0.0
	vehicle.brake = 0.0
	vehicle.global_position = pt - side * 1.85 + Vector3.UP * 0.45
	vehicle.global_basis = Basis.looking_at(fwd, Vector3.UP)
	vehicle.sleeping = false
	vehicle.freeze = false
