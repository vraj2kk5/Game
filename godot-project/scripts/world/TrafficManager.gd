class_name TrafficManager
extends Node3D

const VEHICLE_PRESETS := [
	{"name": "Sedan", "scene": "res://assets/vehicles/evsedan24_everyday.glb", "prefix": "evsedan", "size": Vector3(1.95, 1.48, 4.26), "paint": Color(0.76, 0.80, 0.84), "speed": 16.0, "base_lane": 1.85},
	{"name": "SUV", "scene": "res://assets/vehicles/suv90_cc0.glb", "prefix": "suv", "size": Vector3(2.05, 1.72, 4.47), "paint": Color(0.16, 0.22, 0.30), "speed": 15.0, "base_lane": 1.85},
	{"name": "AutoRickshaw", "scene": "res://assets/traffic/traffic_autorickshaw.glb", "prefix": "", "size": Vector3(1.30, 1.65, 2.30), "paint": Color.WHITE, "speed": 10.5, "base_lane": 2.45},
	{"name": "CityBus", "scene": "res://assets/traffic/traffic_city_bus.glb", "prefix": "", "size": Vector3(2.42, 3.05, 9.20), "paint": Color.WHITE, "speed": 11.5, "base_lane": 2.15},
	{"name": "CargoTruck", "scene": "res://assets/traffic/traffic_cargo_truck.glb", "prefix": "", "size": Vector3(2.36, 2.95, 7.20), "paint": Color.WHITE, "speed": 12.0, "base_lane": 2.25},
	{"name": "Motorcycle", "scene": "res://assets/traffic/traffic_motorcycle.glb", "prefix": "", "size": Vector3(0.76, 1.15, 1.95), "paint": Color.WHITE, "speed": 14.2, "base_lane": 2.65},
]

const POOL_SIZE := 20
const VISIBILITY_RADIUS := 680.0
const SIGNAL_STATIONS := [1100.0, 2920.0]
const STOP_LINE_OFFSET := 7.0
const BRAKE_DECEL := 6.0
const ACCEL := 2.5
const STANDSTILL_GAP := 2.5
const FOLLOW_SECONDS := 1.3
const END_BUFFER := 8.0
const HIGHWAY_START := 1320.0
const HIGHWAY_END := 2680.0
const MERGE_DISTANCE := 100.0
const DISTRICT_VISIBILITY_RADIUS := 420.0
const DISTRICT_SCAN_STEP := 16.0
const NETWORK_ROUTE_SPECS := [{"name": "WesternCityLoop", "dir": -1.0}, {"name": "VillageCountrysideRing", "dir": 1.0}]
const NETWORK_MERGE_CLEARANCE := 45.0
const DISTRICT_ROAD_NAMES := ["WesternCityLoop", "IndustrialCargoLoop", "VillageCountrysideRing", "CoastalOuterBypass", "CityCommercialDistrictLoop", "ExpresswayServiceBypass"]

var _world: WorldBuilder
var _player: Node3D
var _density := 0.70
var _agents: Array[Dictionary] = []
var _district_agents: Array[Dictionary] = []
var _district_corridors: Array[Dictionary] = []
var _pedestrians: Array[Dictionary] = []
var _pedestrian_mm: MultiMesh = null
var _signal_time := 0.0
var _signal_lights: Array[Dictionary] = []
var _agent_head_mats: Array[StandardMaterial3D] = []
var _agent_tail_mats: Array[StandardMaterial3D] = []

func setup(world_builder: WorldBuilder, player_vehicle: Node3D) -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_world = world_builder
	_player = player_vehicle
	if _agents.is_empty():
		_build_traffic_signals()
		_spawn_pool(POOL_SIZE)
		_spawn_district_pool()
		_spawn_urban_pedestrians()
		if _world.has_node("SplineRoad"):
			call_deferred("_prepare_network_routes")

func _spawn_urban_pedestrians() -> void:
	if _world == null or _world.route == null:
		return
	var ped_mesh := CapsuleMesh.new()
	ped_mesh.radius = 0.22
	ped_mesh.height = 1.48
	var ped_mat := StandardMaterial3D.new()
	ped_mat.albedo_color = Color(0.84, 0.56, 0.36)
	ped_mat.roughness = 0.75
	ped_mesh.material = ped_mat
	var rng := RandomNumberGenerator.new()
	rng.seed = 7742
	for s in [760.0, 840.0, 920.0, 1020.0, 1180.0, 2720.0, 2860.0, 2980.0, 3120.0]:
		for side_sign in [-1.0, 1.0]:
			_pedestrians.append({
				"base_d": s + rng.randf_range(-18.0, 18.0),
				"d": s,
				"dir": 1.0 if rng.randf() > 0.5 else -1.0,
				"lat": side_sign * 9.8,
				"speed": rng.randf_range(1.1, 1.65),
			})
	_pedestrian_mm = MultiMesh.new()
	_pedestrian_mm.transform_format = MultiMesh.TRANSFORM_3D
	_pedestrian_mm.mesh = ped_mesh
	_pedestrian_mm.instance_count = _pedestrians.size()
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "UrbanSidewalkPedestrians"
	mmi.multimesh = _pedestrian_mm
	mmi.visibility_range_end = 420.0
	add_child(mmi)

func set_player(player_vehicle: Node3D) -> void:
	_player = player_vehicle

func set_density(density: float) -> void:
	_density = clampf(density, 0.0, 1.0)
	# A newly enabled body is positioned before it gets a collision layer.
	for i in range(_agents.size()):
		if i >= int(round(_agents.size() * _density)):
			_set_body_active(_agents[i]["body"], false)
	for i in range(_district_agents.size()):
		if i >= int(round(_district_agents.size() * _density)):
			_set_body_active(_district_agents[i]["body"], false)

func _set_body_active(body: AnimatableBody3D, enabled: bool) -> void:
	body.visible = enabled
	body.collision_layer = 1 if enabled else 0
	body.collision_mask = 1 if enabled else 0

func get_signal_state() -> String:
	var phase := fmod(_signal_time, 24.0)
	if phase < 12.0:
		return "GREEN"
	elif phase < 15.0:
		return "AMBER"
	return "RED"

func _build_traffic_signals() -> void:
	if _world == null or _world.route == null:
		return
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.18, 0.20, 0.22)
	pole_mat.metallic = 0.7
	pole_mat.roughness = 0.35
	var line_mat := StandardMaterial3D.new()
	line_mat.albedo_color = Color(0.94, 0.94, 0.88)
	line_mat.roughness = 0.85
	for station: float in SIGNAL_STATIONS:
		var pt := _world.route.sample_baked(station, true)
		var tan := _world.get_forward_at(station)
		var side := Vector3(-tan.z, 0.0, tan.x).normalized()
		for dir_sign: float in [-1.0, 1.0]:
			var line_d := station - dir_sign * STOP_LINE_OFFSET
			var stop_line := MeshInstance3D.new()
			stop_line.name = "StopLine_%d_%d" % [int(station), int(dir_sign)]
			var line_mesh := BoxMesh.new()
			line_mesh.size = Vector3(3.25, 0.015, 0.30)
			line_mesh.material = line_mat
			stop_line.mesh = line_mesh
			stop_line.position = _position_at(line_d, -dir_sign * 1.80) + Vector3.UP * 0.065
			stop_line.basis = Basis.looking_at(_world.get_forward_at(line_d) * dir_sign, Vector3.UP)
			add_child(stop_line)
			var pole := Node3D.new()
			pole.name = "TrafficSignal_%d_%d" % [int(station), int(dir_sign)]
			pole.position = pt - side * (4.6 * dir_sign)
			pole.basis = Basis.looking_at(tan * dir_sign, Vector3.UP)
			add_child(pole)

			var post := MeshInstance3D.new()
			var pmesh := CylinderMesh.new()
			pmesh.top_radius = 0.09
			pmesh.bottom_radius = 0.11
			pmesh.height = 5.4
			pmesh.material = pole_mat
			post.mesh = pmesh
			post.position = Vector3(0.0, 2.7, 0.0)
			pole.add_child(post)

			var head := MeshInstance3D.new()
			var hmesh := BoxMesh.new()
			hmesh.size = Vector3(0.42, 1.15, 0.36)
			hmesh.material = pole_mat
			head.mesh = hmesh
			head.position = Vector3(0.0, 4.9, 0.0)
			pole.add_child(head)

			var mats: Dictionary = {}
			var y_offsets := {"RED": 5.24, "AMBER": 4.90, "GREEN": 4.56}
			var cols := {"RED": Color(0.95, 0.12, 0.08), "AMBER": Color(0.98, 0.70, 0.05), "GREEN": Color(0.10, 0.92, 0.28)}
			for lname in ["RED", "AMBER", "GREEN"]:
				var bulb := MeshInstance3D.new()
				var bmesh := SphereMesh.new()
				bmesh.radius = 0.11
				var bmat := StandardMaterial3D.new()
				bmat.albedo_color = cols[lname] * 0.35
				bmat.emission_enabled = true
				bmat.emission = cols[lname]
				bmat.emission_energy_multiplier = 0.0
				bmesh.material = bmat
				bulb.mesh = bmesh
				bulb.position = Vector3(0.0, y_offsets[lname], -0.20)
				pole.add_child(bulb)
				mats[lname] = bmat
			_signal_lights.append(mats)

func _spawn_pool(pool_size: int) -> void:
	if _world == null or _world.route == null:
		return
	var route_len := _world.route.get_baked_length()
	var rng := RandomNumberGenerator.new()
	rng.seed = 202612
	var start_d := route_len * 0.5
	for i in range(pool_size):
		var preset: Dictionary = VEHICLE_PRESETS[i % VEHICLE_PRESETS.size()]
		var model := _create_traffic_body(preset, "Traffic_%s_%d" % [preset["name"], i])
		var body := model["body"] as AnimatableBody3D
		var sz: Vector3 = preset["size"]
		_agent_head_mats.append(model["head"])
		_agent_tail_mats.append(model["tail"])

		var dir_sign := 1.0 if (i % 2 == 0) else -1.0
		# Place initial vehicles spaced realistically along the route around and beyond spawn
		var d_offset := 48.0 + float(i) * 44.0
		var dist := clampf(start_d + (d_offset if i % 3 != 0 else -d_offset), END_BUFFER, route_len - END_BUFFER)
		var base_lane := float(preset["base_lane"])
		var target_lane := (-base_lane) if dir_sign > 0.0 else base_lane
		var base_speed := float(preset["speed"]) * rng.randf_range(0.92, 1.10)
		_agents.append({
			"body": body,
			"dist": dist,
			"dir": dir_sign,
			"base_lane": base_lane,
			"lane": target_lane,
			"target_lane": target_lane,
			"base_speed": base_speed,
			"cur_speed": base_speed,
			"width": sz.x,
			"length": sz.z,
			"preset": String(preset["name"]),
		})
	set_density(_density)

func _create_traffic_body(preset: Dictionary, node_name: String) -> Dictionary:
	var scene := load(String(preset["scene"])) as PackedScene
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.name = node_name
	_set_body_active(body, false)

	var sz: Vector3 = preset["size"]
	var col := CollisionShape3D.new()
	var hull := BoxShape3D.new()
	hull.size = Vector3(sz.x * 0.92, sz.y * 0.78, sz.z * 0.92)
	col.shape = hull
	col.position = Vector3(0.0, sz.y * 0.45, 0.0)
	body.add_child(col)

	if scene != null:
		var model_node := scene.instantiate()
		_clean_traffic_model(model_node, String(preset["prefix"]), preset["paint"])
		body.add_child(model_node)
	# Night headlight & taillight emissive lamp pods (minimal draw impact)
	var hl_mat := StandardMaterial3D.new()
	hl_mat.albedo_color = Color(0.95, 0.96, 1.0)
	hl_mat.emission_enabled = true
	hl_mat.emission = Color(1.0, 0.96, 0.86)
	hl_mat.emission_energy_multiplier = 0.0
	var tl_mat := StandardMaterial3D.new()
	tl_mat.albedo_color = Color(0.85, 0.08, 0.05)
	tl_mat.emission_enabled = true
	tl_mat.emission = Color(1.0, 0.12, 0.04)
	tl_mat.emission_energy_multiplier = 0.0
	for sx in [-sz.x * 0.34, sz.x * 0.34]:
		var hpod := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(0.18, 0.10, 0.05)
		hm.material = hl_mat
		hpod.mesh = hm
		hpod.position = Vector3(sx, sz.y * 0.38, -sz.z * 0.49)
		body.add_child(hpod)
		var tpod := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(0.20, 0.10, 0.05)
		tm.material = tl_mat
		tpod.mesh = tm
		tpod.position = Vector3(sx, sz.y * 0.42, sz.z * 0.49)
		body.add_child(tpod)
	add_child(body)
	return {"body": body, "head": hl_mat, "tail": tl_mat}

# District traffic uses separate, bounded road corridors rather than forcing
# vehicles across unmodeled crossings. Choose a long conflict-free stretch
# away from main-road junctions, intersections and service access mouths.
func _find_district_corridor(curve: Curve3D) -> Vector2:
	var length := curve.get_baked_length()
	var start := 52.0
	var best := Vector2.ZERO
	var current_start := -1.0
	var d := start
	while d <= length - 52.0:
		var p := curve.sample_baked(d, true)
		var clear := _world._road_clearance(p, curve) > 18.0
		if clear and current_start < 0.0:
			current_start = d
		if not clear and current_start >= 0.0:
			if d - DISTRICT_SCAN_STEP - current_start > best.y - best.x:
				best = Vector2(current_start, d - DISTRICT_SCAN_STEP)
			current_start = -1.0
		d += DISTRICT_SCAN_STEP
	if current_start >= 0.0 and d - DISTRICT_SCAN_STEP - current_start > best.y - best.x:
		best = Vector2(current_start, d - DISTRICT_SCAN_STEP)
	# Additional clearance from every sampled conflict boundary.
	if best.y - best.x < 330.0:
		return Vector2.ZERO
	return Vector2(best.x + 24.0, best.y - 24.0)

func _spawn_district_pool() -> void:
	for name: String in DISTRICT_ROAD_NAMES:
		for ex in _world.expansion_routes:
			if ex["name"] != name:
				continue
			var c := ex["curve"] as Curve3D
			var interval := _find_district_corridor(c)
			if interval.y > interval.x:
				_district_corridors.append({"name": name, "curve": c, "start": interval.x, "end": interval.y})
			break
	# One car per district is activated before any district gets its second.
	for pass_index in range(2):
		for i in range(_district_corridors.size()):
			var road := _district_corridors[i]
			var preset: Dictionary = VEHICLE_PRESETS[(i + pass_index * 3) % VEHICLE_PRESETS.size()]
			var model := _create_traffic_body(preset, "District_%s_%d" % [road["name"], pass_index])
			var direction := 1.0 if pass_index == 0 else -1.0
			var size: Vector3 = preset["size"]
			var base_speed := minf(float(preset["speed"]), 12.0)
			_district_agents.append({"body": model["body"], "head": model["head"], "tail": model["tail"], "road": i,
				"dist": lerpf(float(road["start"]), float(road["end"]), 0.32 if direction > 0.0 else 0.68),
				"dir": direction, "lane": -direction * 1.9, "length": size.z, "width": size.x,
				"cur_speed": base_speed, "base_speed": base_speed})
	set_density(_density)

# The full world exposes collision meshes only after entering the physics
# space. Route candidates are rejected if either lane leaves a real road.
func _prepare_network_routes() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_instance_valid(_world) or not is_inside_tree():
		return
	var planner := preload("res://scripts/world/TrafficRoutePlanner.gd").new()
	for spec in NETWORK_ROUTE_SPECS:
		for agent in _district_agents:
			var road := _district_corridors[int(agent["road"])]
			if road["name"] != spec["name"] or not is_equal_approx(float(agent["dir"]), float(spec["dir"])):
				continue
			var plan: Dictionary = planner.create(_world, road["curve"], float(agent["dir"]))
			if not plan.is_empty() and _conform_network_plan(plan) and _network_path_supported(plan["curve"]):
				var c := plan["curve"] as Curve3D
				var previous := _district_position(road["curve"], float(agent["dist"]), float(agent["lane"]))
				var station := c.get_closest_offset(previous)
				# Never change an already visible vehicle's position abruptly.
				if previous.distance_to(c.sample_baked(station, true)) < 2.0:
					agent["network"] = plan
					agent["network_d"] = station
					agent["merge_reserved"] = station > float(plan["hold_d"])
					agent["on_district"] = true
			break

func _network_ray(pos: Vector3, excluded: Array[RID]) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 1.6, pos - Vector3.UP * 1.6)
	query.exclude = excluded
	return _world.get_world_3d().direct_space_state.intersect_ray(query)

func _network_exclusions() -> Array[RID]:
	var excluded: Array[RID] = []
	for group in [_agents, _district_agents]:
		for agent in group:
			excluded.append((agent["body"] as AnimatableBody3D).get_rid())
	if _player is CollisionObject3D:
		excluded.append((_player as CollisionObject3D).get_rid())
	return excluded

func _conform_network_plan(plan: Dictionary) -> bool:
	var source := plan["curve"] as Curve3D
	var roads := _world.get_node_or_null("SplineRoad")
	var excluded := _network_exclusions()
	var conformed := Curve3D.new()
	conformed.bake_interval = 1.0
	var steps := ceili(source.get_baked_length() / 3.0)
	var previous := Vector3.ZERO
	for i in range(steps + 1):
		var p := source.sample_baked(source.get_baked_length() * float(i) / steps, true)
		var hit := _network_ray(p, excluded)
		if hit.is_empty() or not roads.is_ancestor_of(hit["collider"]) or absf(float(hit["position"].y) - p.y) > 1.4:
			return false
		p.y = float(hit["position"].y) + 0.025
		if i > 0 and absf(p.y - previous.y) > 1.6:
			return false
		conformed.add_point(p)
		previous = p
	for key in ["entry_d", "merge_d", "hold_d"]:
		plan[key] = conformed.get_closest_offset(source.sample_baked(float(plan[key]), true))
	plan["curve"] = conformed
	return true

func _network_path_supported(path: Curve3D) -> bool:
	var roads := _world.get_node_or_null("SplineRoad")
	if roads == null:
		return false
	var excluded := _network_exclusions()
	for station in range(0, ceili(path.get_baked_length()), 6):
		var pos := path.sample_baked(float(station), true)
		var hit := _network_ray(pos, excluded)
		if hit.is_empty() or not roads.is_ancestor_of(hit["collider"]) or absf(float(hit["position"].y) - pos.y) > 0.55:
			return false
	return true

func _district_agent_pos(agent: Dictionary) -> Vector3:
	if agent.has("network"):
		var c := agent["network"]["curve"] as Curve3D
		return c.sample_baked(float(agent["network_d"]), true)
	var road := _district_corridors[int(agent["road"])]
	return _district_position(road["curve"], float(agent["dist"]), float(agent["lane"]))

func _network_obstacles(agent: Dictionary, active_count: int, has_player: bool, player_pos: Vector3) -> Array[Dictionary]:
	var obstacles: Array[Dictionary] = []
	var pos := _district_agent_pos(agent)
	for j in range(int(round(_agents.size() * _density))):
		var other := _agents[j]
		var p := _position_at(float(other["dist"]), float(other["lane"]))
		if p.distance_squared_to(pos) < 70.0 * 70.0:
			obstacles.append({"pos": p, "width": other["width"], "length": other["length"], "velocity": _world.get_forward_at(float(other["dist"])) * float(other["dir"]) * float(other["cur_speed"])})
	for j in range(active_count):
		var other := _district_agents[j]
		if other["body"] == agent["body"]:
			continue
		var p := _district_agent_pos(other)
		if p.distance_squared_to(pos) >= 70.0 * 70.0:
			continue
		var forward := _world._curve_tangent(other["network"]["curve"], float(other["network_d"])) if other.has("network") else _world._curve_tangent(_district_corridors[int(other["road"])]["curve"], float(other["dist"])) * float(other["dir"])
		obstacles.append({"pos": p, "width": other["width"], "length": other["length"], "velocity": forward * float(other["cur_speed"])})
	if has_player and player_pos.distance_squared_to(pos) < 75.0 * 75.0:
		var velocity := (_player as RigidBody3D).linear_velocity if _player is RigidBody3D else Vector3.ZERO
		obstacles.append({"pos": player_pos, "width": 2.2, "length": 5.2, "velocity": velocity})
	return obstacles

func _merge_clear(main_station: float, has_player: bool, player_pos: Vector3) -> bool:
	for i in range(int(round(_agents.size() * _density))):
		if absf(float(_agents[i]["dist"]) - main_station) < NETWORK_MERGE_CLEARANCE:
			return false
	if has_player:
		var player_d := _world.route.get_closest_offset(player_pos)
		if absf(player_d - main_station) < NETWORK_MERGE_CLEARANCE and _world.route.sample_baked(player_d).distance_to(player_pos) < 8.0:
			return false
	return true

func _update_network_agent(agent: Dictionary, active_count: int, delta: float, has_player: bool, player_pos: Vector3, night_on: bool) -> void:
	var plan: Dictionary = agent["network"]
	var path := plan["curve"] as Curve3D
	var d := float(agent["network_d"])
	var speed := float(agent["cur_speed"])
	var end := path.get_baked_length()
	var body := agent["body"] as AnimatableBody3D
	var length := float(agent["length"])
	if end - d <= 0.1 and speed < 0.2:
		var entry := path.sample_baked(0.0)
		var old := path.sample_baked(end)
		var entry_clear := true
		for j in range(int(round(_agents.size() * _density))):
			if _position_at(_agents[j]["dist"], _agents[j]["lane"]).distance_to(entry) < 28.0:
				entry_clear = false
		for j in range(active_count):
			if _district_agents[j]["body"] != body and _district_agent_pos(_district_agents[j]).distance_to(entry) < 28.0:
				entry_clear = false
		if entry_clear and (not has_player or (old.distance_to(player_pos) > DISTRICT_VISIBILITY_RADIUS and entry.distance_to(player_pos) > DISTRICT_VISIBILITY_RADIUS)):
			d = 0.0
			agent["network_d"] = d
			agent["merge_reserved"] = false
	var travel_limit := maxf(end - d, 0.0)
	var desired := minf(float(agent["base_speed"]), _braking_speed(travel_limit))
	# Reserve the gap from a holding location outside the main travel lanes;
	# once the merge begins the main-road agents see this car in their snapshot.
	var hold := float(plan["hold_d"])
	if not bool(agent["merge_reserved"]) and d >= hold - 50.0:
		if _merge_clear(float(plan["main_exit"]), has_player, player_pos):
			agent["merge_reserved"] = true
		else:
			var gap := maxf(hold - d, 0.0)
			desired = minf(desired, _braking_speed(gap))
			travel_limit = minf(travel_limit, gap)
	if absf(d - float(plan["entry_d"])) < 30.0 or absf(d - float(plan["merge_d"])) < 30.0:
		desired = minf(desired, 7.0)
	var tangent := _world._curve_tangent(path, d)
	var bend := tangent.angle_to(_world._curve_tangent(path, minf(end, d + 12.0)))
	desired = minf(desired, lerpf(12.0, 5.0, clampf(bend / 0.65, 0.0, 1.0)))
	for obstacle in _network_obstacles(agent, active_count, has_player, player_pos):
		var p: Vector3 = obstacle["pos"]
		var station := path.get_closest_offset(p)
		var near := path.sample_baked(station, true)
		var lateral := Vector2(p.x - near.x, p.z - near.z).length()
		if absf(p.y - near.y) > 3.0 or lateral > (float(agent["width"]) + float(obstacle["width"])) * 0.5 + 0.4:
			continue
		var ahead := station - d
		if ahead <= 0.0 or ahead > 60.0:
			continue
		var gap := maxf(ahead - (length + float(obstacle["length"])) * 0.5 - STANDSTILL_GAP, 0.0)
		var velocity: Vector3 = obstacle["velocity"]
		desired = minf(desired, _following_speed(gap, maxf(velocity.dot(_world._curve_tangent(path, station)), 0.0), speed))
		travel_limit = minf(travel_limit, gap)
	var next_speed := move_toward(speed, desired, delta * (BRAKE_DECEL if desired < speed else ACCEL))
	var step := minf(next_speed * delta, travel_limit)
	next_speed = minf(next_speed, step / maxf(delta, 0.00001))
	d = clampf(d + step, 0.0, end)
	agent["network_d"] = d
	agent["cur_speed"] = next_speed
	var pos := path.sample_baked(d, true)
	var district := _district_corridors[int(agent["road"])]["curve"] as Curve3D
	agent["dist"] = district.get_closest_offset(pos)
	agent["on_district"] = district.sample_baked(float(agent["dist"])).distance_to(pos) < 4.0
	var in_range := not has_player or pos.distance_to(player_pos) <= DISTRICT_VISIBILITY_RADIUS
	if not body.visible and has_player and pos.distance_to(player_pos) < length * 0.5 + 5.0:
		in_range = false
	if in_range:
		body.global_position = pos
		body.global_basis = Basis.looking_at(_world._curve_tangent(path, d), Vector3.UP)
	_set_body_active(body, in_range)
	var head := agent["head"] as StandardMaterial3D
	var tail := agent["tail"] as StandardMaterial3D
	head.emission_energy_multiplier = 3.2 if night_on else 0.0
	tail.emission_energy_multiplier = 4.5 if next_speed < speed - 0.015 or desired < 0.2 else (1.3 if night_on else 0.0)

func _network_main_snapshots() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i in range(int(round(_district_agents.size() * _density))):
		var agent := _district_agents[i]
		if not agent.has("network"):
			continue
		var pos := _district_agent_pos(agent)
		var main_d := _world.route.get_closest_offset(pos)
		var center := _world.route.sample_baked(main_d, true)
		var lane := (pos - center).dot(_side_at(main_d))
		if absf(pos.y - center.y) > 2.2 or absf(lane) > 5.0 or center.distance_to(pos) > 6.0:
			continue
		var forward := _world._curve_tangent(agent["network"]["curve"], float(agent["network_d"]))
		var alignment := forward.dot(_world.get_forward_at(main_d))
		result.append({"dist": main_d, "lane": lane, "width": agent["width"], "length": agent["length"], "dir": 1.0 if alignment > 0.0 else -1.0, "cur_speed": absf(alignment) * float(agent["cur_speed"])})
	return result

func _district_side(c: Curve3D, station: float) -> Vector3:
	var tangent := _world._curve_tangent(c, station)
	return Vector3(-tangent.z, 0, tangent.x).normalized()

func _district_position(c: Curve3D, station: float, lane: float) -> Vector3:
	return c.sample_baked(station, true) + _district_side(c, station) * lane

func _update_district_traffic(delta: float, has_player: bool, player_pos: Vector3, night_on: bool) -> void:
	var active_count := int(round(_district_agents.size() * _density))
	var snapshot: Array[Dictionary] = []
	for i in range(active_count):
		snapshot.append(_district_agents[i].duplicate())
	var projections: Array[Dictionary] = []
	for road in _district_corridors:
		var c := road["curve"] as Curve3D
		var player_d := c.get_closest_offset(player_pos) if has_player else -1.0
		var player_lane := 0.0
		if player_d >= 0.0:
			var center := c.sample_baked(player_d, true)
			player_lane = (player_pos - center).dot(_district_side(c, player_d))
			if absf(player_pos.y - center.y) > 3.0 or absf(player_lane) > 5.0 or center.distance_to(player_pos) > 8.0:
				player_d = -1.0
		projections.append({"d": player_d, "lane": player_lane})
	for i in range(_district_agents.size()):
		var agent := _district_agents[i]
		var body := agent["body"] as AnimatableBody3D
		if i >= active_count:
			_set_body_active(body, false)
			continue
		if agent.has("network"):
			_update_network_agent(agent, active_count, delta, has_player, player_pos, night_on)
			continue
		var road_index := int(agent["road"])
		var road := _district_corridors[road_index]
		var c := road["curve"] as Curve3D
		var direction := float(agent["dir"])
		var lane := float(agent["lane"])
		var d := float(agent["dist"])
		var speed := float(agent["cur_speed"])
		var length := float(agent["length"])
		var goal := float(road["end"]) if direction > 0.0 else float(road["start"])
		var entry := float(road["start"]) if direction > 0.0 else float(road["end"])
		var travel_limit := maxf((goal - d) * direction, 0.0)
		if travel_limit < 0.10 and speed < 0.2:
			var old_pos := _district_position(c, d, lane)
			var entry_pos := _district_position(c, entry, lane)
			var entry_clear := true
			for j in range(active_count):
				if i != j and bool(_district_agents[j].get("on_district", true)) and int(_district_agents[j]["road"]) == road_index and absf(float(_district_agents[j]["dist"]) - entry) < 24.0 and _lanes_overlap(lane, lane, float(_district_agents[j]["lane"]), float(agent["width"]), float(_district_agents[j]["width"])):
					entry_clear = false
			if entry_clear and (not has_player or (old_pos.distance_to(player_pos) > DISTRICT_VISIBILITY_RADIUS and entry_pos.distance_to(player_pos) > DISTRICT_VISIBILITY_RADIUS)):
				d = entry
				speed = 0.0
				travel_limit = absf(goal - entry)
		var desired := minf(float(agent["base_speed"]), _braking_speed(travel_limit))
		# Limit speed on tight hairpins using the change in road direction.
		var bend := _world._curve_tangent(c, d).angle_to(_world._curve_tangent(c, clampf(d + direction * 12.0, 0.0, c.get_baked_length())))
		desired = minf(desired, lerpf(12.0, 5.0, clampf(bend / 0.65, 0.0, 1.0)))
		for j in range(snapshot.size()):
			if i == j:
				continue
			var other := snapshot[j]
			if other.has("network") and not bool(other.get("on_district", false)):
				continue
			if int(other["road"]) != road_index or not _lanes_overlap(lane, lane, float(other["lane"]), float(agent["width"]), float(other["width"])):
				continue
			var ahead := (float(other["dist"]) - d) * direction
			if ahead > 0.0:
				var gap := maxf(ahead - (length + float(other["length"])) * 0.5 - STANDSTILL_GAP, 0.0)
				var leader_speed := float(other["cur_speed"]) if float(other["dir"]) == direction else 0.0
				desired = minf(desired, _following_speed(gap, leader_speed, speed))
				travel_limit = minf(travel_limit, gap)
		var projection := projections[road_index]
		var p_d := float(projection["d"])
		if p_d >= 0.0 and _lanes_overlap(lane, lane, float(projection["lane"]), float(agent["width"]), 2.2):
			var ahead := (p_d - d) * direction
			if ahead > 0.0:
				var gap := maxf(ahead - length * 0.5 - 2.6 - STANDSTILL_GAP, 0.0)
				var leader_speed := 0.0
				if _player is RigidBody3D:
					leader_speed = maxf((_player as RigidBody3D).linear_velocity.dot(_world._curve_tangent(c, p_d) * direction), 0.0)
				desired = minf(desired, _following_speed(gap, leader_speed, speed))
				travel_limit = minf(travel_limit, gap)
		var next_speed := move_toward(speed, desired, delta * (BRAKE_DECEL if desired < speed else ACCEL))
		var step := minf(next_speed * delta, travel_limit)
		next_speed = minf(next_speed, step / maxf(delta, 0.00001))
		d = clampf(d + direction * step, float(road["start"]), float(road["end"]))
		agent["dist"] = d
		agent["cur_speed"] = next_speed
		var pos := _district_position(c, d, lane)
		var visible_now := not has_player or pos.distance_to(player_pos) <= DISTRICT_VISIBILITY_RADIUS
		if not body.visible and has_player and pos.distance_to(player_pos) < length * 0.5 + 5.0:
			visible_now = false
		if visible_now:
			body.global_position = pos
			body.global_basis = Basis.looking_at(_world._curve_tangent(c, d) * direction, Vector3.UP)
		_set_body_active(body, visible_now)
		var head := agent["head"] as StandardMaterial3D
		var tail := agent["tail"] as StandardMaterial3D
		head.emission_energy_multiplier = 3.2 if night_on else 0.0
		tail.emission_energy_multiplier = 4.5 if next_speed < speed - 0.015 or desired < 0.2 else (1.3 if night_on else 0.0)

func _clean_traffic_model(root_node: Node, prefix: String, paint_tint: Color) -> void:
	# Hide high-index LOD duplicates (.L1/.L2/.L3) so full exterior car glTFs render crisply without overlapping shells
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var nm := String(n.name)
		if nm.ends_with("_L1") or nm.ends_with("_L2") or nm.ends_with("_L3") or nm.ends_with(".L1") or nm.ends_with(".L2") or nm.ends_with(".L3"):
			if n is Node3D:
				(n as Node3D).visible = false
				continue
		if n is MeshInstance3D and not prefix.is_empty():
			var mi := n as MeshInstance3D
			if mi.mesh != null:
				for s in range(mi.mesh.get_surface_count()):
					var m := mi.get_active_material(s) as StandardMaterial3D
					if m != null and (m.resource_name == prefix + ".paint"):
						var dup := m.duplicate() as StandardMaterial3D
						dup.albedo_color = paint_tint
						dup.roughness = 0.24
						dup.clearcoat_enabled = true
						mi.set_surface_override_material(s, dup)
		for child in n.get_children():
			stack.append(child)

func _physics_process(delta: float) -> void:
	if _world == null or _world.route == null:
		return
	_signal_time += delta
	var sig_state := get_signal_state()
	for mats in _signal_lights:
		for k in ["RED", "AMBER", "GREEN"]:
			var mat := mats[k] as StandardMaterial3D
			if mat != null:
				mat.emission_energy_multiplier = 2.6 if k == sig_state else 0.0
	var night_on := _world.is_night()
	var route_len := _world.route.get_baked_length()
	var has_player := is_instance_valid(_player)
	var player_pos := _player.global_position if has_player else Vector3.ZERO
	var player_dist := _world.route.get_closest_offset(player_pos) if has_player else -1.0
	var player_lane := 0.0
	if player_dist >= 0.0:
		var pt_p := _world.route.sample_baked(player_dist, true)
		var side_p := _side_at(player_dist)
		player_lane = (player_pos - pt_p).dot(side_p)
		# Bridges, off-road players and unrelated roads should not halt traffic.
		if absf(player_pos.y - pt_p.y) > 3.0 or absf(player_lane) > 9.0 or player_pos.distance_to(pt_p) > 12.0:
			player_dist = -1.0
	var active_count := int(round(_agents.size() * _density))
	# All drivers read the same tick's state. An update cannot depend on pool order.
	var snapshot: Array[Dictionary] = []
	for i in range(active_count):
		snapshot.append(_agents[i].duplicate())
	snapshot.append_array(_network_main_snapshots())
	var reserved_lanes: Array[Dictionary] = []
	for i in range(_agents.size()):
		var agent := _agents[i]
		var body := agent["body"] as AnimatableBody3D
		if i >= active_count:
			_set_body_active(body, false)
			continue

		var d := float(agent["dist"])
		var direction := float(agent["dir"])
		var lane := float(agent["lane"])
		var inner_lane := -direction * float(agent["base_lane"])
		var outer_lane := -direction * 5.25
		var length_m := float(agent["length"])
		var width_m := float(agent["width"])
		var speed := float(agent["cur_speed"])
		var base_speed := float(agent["base_speed"])
		var desired_speed := base_speed
		var travel_limit := INF
		var end_d := route_len - END_BUFFER if direction > 0.0 else END_BUFFER
		var end_gap := maxf((end_d - d) * direction, 0.0)
		if end_gap <= 0.1 and speed < 0.2:
			# The main road is not a loop. Only reinsert a car at the other end
			# when both endpoints are out of view and the entry lane is clear.
			var entry := END_BUFFER if direction > 0.0 else route_len - END_BUFFER
			var old_pos := _position_at(d, lane)
			var entry_pos := _position_at(entry, inner_lane)
			if (not has_player or (old_pos.distance_to(player_pos) > VISIBILITY_RADIUS and entry_pos.distance_to(player_pos) > VISIBILITY_RADIUS)) and _lane_clear(i, snapshot, reserved_lanes, entry, inner_lane, width_m, player_dist, player_lane):
				d = entry
				lane = inner_lane
				speed = 0.0
				end_gap = absf(end_d - entry)
				reserved_lanes.append({"i": i, "d": d, "lane": lane, "width": width_m})
		travel_limit = minf(travel_limit, end_gap)
		desired_speed = minf(desired_speed, _braking_speed(end_gap))

		# A red/amber signal must actually stop the front bumper at its line.
		for sig_d: float in SIGNAL_STATIONS:
			if absf(sig_d - d) < 45.0:
				desired_speed = minf(desired_speed, 9.5)
			var stop_gap := (sig_d - d) * direction - STOP_LINE_OFFSET - length_m * 0.5
			if sig_state != "GREEN" and stop_gap >= -0.05:
				var stopping_distance := maxf(stop_gap, 0.0)
				desired_speed = minf(desired_speed, _braking_speed(stopping_distance))
				travel_limit = minf(travel_limit, stopping_distance)

		# On the expressway the outer lane is the normal left-hand lane.
		# Only change lanes when both front and rear gaps are clear; merge
		# well before the narrower road. Unsafe forced overtaking is removed.
		var highway := d >= HIGHWAY_START and d <= HIGHWAY_END
		var exit_gap := (HIGHWAY_END - d) if direction > 0.0 else (d - HIGHWAY_START)
		var desired_lane := inner_lane
		if highway and exit_gap > MERGE_DISTANCE:
			desired_lane = outer_lane
		var next_lane := lane
		if absf(desired_lane - lane) <= 0.02:
			next_lane = desired_lane
		elif absf(desired_lane - lane) > 0.02 and _lane_clear(i, snapshot, reserved_lanes, d, desired_lane, width_m, player_dist, player_lane):
			next_lane = move_toward(lane, desired_lane, delta * 1.6)
			reserved_lanes.append({"i": i, "d": d, "lane": desired_lane, "width": width_m})
		if highway and exit_gap <= MERGE_DISTANCE and absf(next_lane - inner_lane) > 0.1:
			var merge_gap := maxf(exit_gap - 12.0, 0.0)
			desired_speed = minf(desired_speed, _braking_speed(merge_gap))
			travel_limit = minf(travel_limit, merge_gap)

		# Check the entire lateral sweep, not just the destination lane.
		for j in range(snapshot.size()):
			if i == j:
				continue
			var other := snapshot[j]
			var other_lane := float(other["lane"])
			if not _lanes_overlap(lane, next_lane, other_lane, width_m, float(other["width"])):
				continue
			var center_gap := (float(other["dist"]) - d) * direction
			if center_gap <= 0.0:
				continue
			var free_gap := maxf(center_gap - (length_m + float(other["length"])) * 0.5 - STANDSTILL_GAP, 0.0)
			var leader_speed := float(other["cur_speed"]) if float(other["dir"]) == direction else 0.0
			desired_speed = minf(desired_speed, _following_speed(free_gap, leader_speed, speed))
			travel_limit = minf(travel_limit, free_gap)
		if player_dist >= 0.0 and _lanes_overlap(lane, next_lane, player_lane, width_m, 2.2):
			var player_gap := (player_dist - d) * direction
			if player_gap > 0.0:
				var free_gap := maxf(player_gap - length_m * 0.5 - 2.6 - STANDSTILL_GAP, 0.0)
				var leader_speed := 0.0
				if _player is RigidBody3D:
					leader_speed = maxf((_player as RigidBody3D).linear_velocity.dot(_world.get_forward_at(player_dist) * direction), 0.0)
				desired_speed = minf(desired_speed, _following_speed(free_gap, leader_speed, speed))
				travel_limit = minf(travel_limit, free_gap)

		var next_speed := move_toward(speed, desired_speed, delta * (BRAKE_DECEL if desired_speed < speed else ACCEL))
		var step := minf(next_speed * delta, travel_limit)
		next_speed = minf(next_speed, step / maxf(delta, 0.00001))
		d = clampf(d + direction * step, END_BUFFER, route_len - END_BUFFER)
		agent["dist"] = d
		agent["lane"] = next_lane
		agent["target_lane"] = desired_lane
		agent["cur_speed"] = next_speed

		var target_pos := _position_at(d, next_lane)
		var in_range := not has_player or target_pos.distance_to(player_pos) <= VISIBILITY_RADIUS
		# Never activate collision bodies overlapping the player after a density change.
		if not body.visible and has_player and target_pos.distance_to(player_pos) < length_m * 0.5 + 5.0:
			in_range = false
		if in_range:
			body.global_position = target_pos
			var look_dir := _world.get_forward_at(d) * direction
			if look_dir.length_squared() > 0.001:
				body.global_basis = Basis.looking_at(look_dir, Vector3.UP)
		_set_body_active(body, in_range)
		_agent_head_mats[i].emission_energy_multiplier = 3.2 if night_on else 0.0
		var braking := next_speed < speed - 0.015 or desired_speed < 0.2
		_agent_tail_mats[i].emission_energy_multiplier = 4.5 if braking else (1.3 if night_on else 0.0)

	_update_district_traffic(delta, has_player, player_pos, night_on)

	# Advance lightweight urban sidewalk pedestrians
	if _pedestrian_mm != null and not _pedestrians.is_empty():
		for p_i in range(_pedestrians.size()):
			var ped := _pedestrians[p_i]
			var pd := float(ped["d"]) + float(ped["dir"]) * float(ped["speed"]) * delta
			if absf(pd - float(ped["base_d"])) > 28.0:
				ped["dir"] = -float(ped["dir"])
			ped["d"] = pd
			var ppt := _world.route.sample_baked(clampf(pd, 10.0, route_len - 10.0), true)
			var ptan := _world.get_forward_at(clampf(pd, 10.0, route_len - 10.0))
			var pside := Vector3(-ptan.z, 0.0, ptan.x).normalized()
			var ppos := ppt + pside * float(ped["lat"]) + Vector3.UP * 0.78
			_pedestrian_mm.set_instance_transform(p_i, Transform3D(Basis.IDENTITY, ppos))

func _side_at(d: float) -> Vector3:
	var tangent := _world.get_forward_at(d)
	return Vector3(-tangent.z, 0.0, tangent.x).normalized()

func _position_at(d: float, lane: float) -> Vector3:
	return _world.route.sample_baked(d, true) + _side_at(d) * lane

func _braking_speed(gap: float) -> float:
	return sqrt(2.0 * BRAKE_DECEL * maxf(gap, 0.0))

func _following_speed(gap: float, leader_speed: float, own_speed: float) -> float:
	# Stop cleanly instead of endlessly creeping toward a stationary bumper.
	if leader_speed < 0.15 and gap < 0.75:
		return 0.0
	# Smooth time-headway control with a physically bounded emergency envelope.
	var headway_speed := maxf(0.0, leader_speed + (gap - own_speed * FOLLOW_SECONDS) / FOLLOW_SECONDS)
	return minf(headway_speed, sqrt(leader_speed * leader_speed + 2.0 * BRAKE_DECEL * maxf(gap, 0.0)))

func _lanes_overlap(from_lane: float, to_lane: float, other_lane: float, width: float, other_width: float) -> bool:
	var nearest := clampf(other_lane, minf(from_lane, to_lane), maxf(from_lane, to_lane))
	return absf(nearest - other_lane) < (width + other_width) * 0.5 + 0.25

func _lane_clear(self_idx: int, snapshot: Array[Dictionary], reservations: Array[Dictionary], d: float, check_lane: float, width: float, player_dist: float, player_lane: float) -> bool:
	for j in range(snapshot.size()):
		if j == self_idx:
			continue
		var other := snapshot[j]
		if absf(float(other["dist"]) - d) < 32.0 and _lanes_overlap(check_lane, check_lane, float(other["lane"]), width, float(other["width"])):
			return false
	for reservation in reservations:
		if int(reservation["i"]) != self_idx and absf(float(reservation["d"]) - d) < 32.0 and _lanes_overlap(check_lane, check_lane, float(reservation["lane"]), width, float(reservation["width"])):
			return false
	return player_dist < 0.0 or absf(player_dist - d) >= 32.0 or not _lanes_overlap(check_lane, check_lane, player_lane, width, 2.2)
