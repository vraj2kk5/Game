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

var _world: WorldBuilder
var _player: Node3D
var _density := 0.70
var _agents: Array[Dictionary] = []
var _pedestrians: Array[Dictionary] = []
var _pedestrian_mm: MultiMesh = null
var _signal_time := 0.0
var _signal_lights: Array[Dictionary] = []
var _agent_head_mats: Array[StandardMaterial3D] = []
var _agent_tail_mats: Array[StandardMaterial3D] = []

func setup(world_builder: WorldBuilder, player_vehicle: Node3D) -> void:
	_world = world_builder
	_player = player_vehicle
	if _agents.is_empty():
		_build_traffic_signals()
		_spawn_pool(POOL_SIZE)
		_spawn_urban_pedestrians()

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
	var active_count := int(round(_agents.size() * _density))
	for i in range(_agents.size()):
		var body := _agents[i]["body"] as AnimatableBody3D
		var enabled := i < active_count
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
	for station: float in SIGNAL_STATIONS:
		var pt := _world.route.sample_baked(station, true)
		var tan := _world.get_forward_at(station)
		var side := Vector3(-tan.z, 0.0, tan.x).normalized()
		for dir_sign in [-1.0, 1.0]:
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
		var scene := load(String(preset["scene"])) as PackedScene
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		body.name = "Traffic_%s_%d" % [preset["name"], i]
		body.collision_layer = 1
		body.collision_mask = 1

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
		_agent_head_mats.append(hl_mat)
		var tl_mat := StandardMaterial3D.new()
		tl_mat.albedo_color = Color(0.85, 0.08, 0.05)
		tl_mat.emission_enabled = true
		tl_mat.emission = Color(1.0, 0.12, 0.04)
		tl_mat.emission_energy_multiplier = 0.0
		_agent_tail_mats.append(tl_mat)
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

		var dir_sign := 1.0 if (i % 2 == 0) else -1.0
		# Place initial vehicles spaced realistically along the route around and beyond spawn
		var d_offset := 48.0 + float(i) * 44.0
		var dist := fmod(start_d + (d_offset if i % 3 != 0 else -d_offset) + route_len, route_len)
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
			"stalled_time": 0.0,
			"length": sz.z,
			"preset": String(preset["name"]),
		})
	set_density(_density)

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
	var night_on := _world.is_night() if _world.has_method("is_night") else false
	for hm in _agent_head_mats:
		hm.emission_energy_multiplier = 3.2 if night_on else 0.0
	for tm in _agent_tail_mats:
		tm.emission_energy_multiplier = 2.2 if night_on else 0.0

	var route_len := _world.route.get_baked_length()
	var player_pos := _player.global_position if _player != null and is_instance_valid(_player) else Vector3(0.0, 9999.0, 0.0)
	var player_dist := _world.route.get_closest_offset(player_pos) if _player != null and is_instance_valid(_player) else -1.0
	var active_count := int(round(_agents.size() * _density))

	for i in range(_agents.size()):
		var agent := _agents[i]
		var body := agent["body"] as AnimatableBody3D
		if i >= active_count:
			body.visible = false
			body.collision_layer = 0
			continue

		var d: float = float(agent["dist"])
		var dir_sign: float = float(agent["dir"])
		var cur_lane: float = float(agent["lane"])
		var length_m: float = float(agent["length"])
		var base_spd: float = float(agent["base_speed"])
		var desired_speed := base_spd
		var is_highway := (d >= 1320.0 and d <= 2680.0)
		var base_lane_mag: float = float(agent["base_lane"])
		var desired_lane: float = (-base_lane_mag) if dir_sign > 0.0 else base_lane_mag

		# 1. Check traffic signal stopping ahead & roundabout yield slowdowns
		var at_signal := false
		for sig_d: float in SIGNAL_STATIONS:
			var dist_j := absf(sig_d - d)
			if dist_j < 40.0:
				desired_speed = minf(desired_speed, 9.5)
			var ahead_sig := (sig_d - d) * dir_sign
			if sig_state != "GREEN" and ahead_sig > 4.0 and ahead_sig < 26.0:
				desired_speed = 0.0
				at_signal = true

		# 2. Check closest vehicle ahead in same direction & lane
		var blocked_ahead := false
		for j in range(active_count):
			if i == j:
				continue
			var other := _agents[j]
			if float(other["dir"]) != dir_sign:
				continue
			if absf(float(other["lane"]) - cur_lane) > 1.75:
				continue
			var gap := _signed_along(float(other["dist"]) - d, route_len) * dir_sign
			var min_safe := 10.0 + (length_m + float(other["length"])) * 0.5 + float(agent["cur_speed"]) * 0.55
			if gap > 0.0 and gap < min_safe:
				desired_speed = minf(desired_speed, maxf(0.0, float(other["cur_speed"]) * 0.85))
				if gap < min_safe * 0.68:
					desired_speed = 0.0
				blocked_ahead = true

		# 3. Never overtake or collide into player's vehicle in same lane
		if player_dist >= 0.0:
			var pt_p := _world.route.sample_baked(player_dist, true)
			var tan_p := _world.get_forward_at(player_dist)
			var side_p := Vector3(-tan_p.z, 0.0, tan_p.x).normalized()
			var player_lane := (player_pos - pt_p).dot(side_p)
			var player_gap := _signed_along(player_dist - d, route_len) * dir_sign
			if absf(player_lane - cur_lane) < 2.25 and player_gap > 0.0 and player_gap < 15.0 + length_m * 0.5:
				desired_speed = 0.0
				blocked_ahead = true

		# 4. Smooth overtaking on 4-lane expressway & blocked traffic recovery
		if blocked_ahead and is_highway:
			var fast_lane: float = (-5.25) if dir_sign > 0.0 else 5.25
			if _lane_clear(i, active_count, d, dir_sign, fast_lane, route_len, player_dist, player_pos):
				desired_lane = fast_lane
				desired_speed = base_spd * 1.15
		if not at_signal and float(agent["cur_speed"]) < 0.8 and desired_speed <= 0.1:
			agent["stalled_time"] = float(agent["stalled_time"]) + delta
			if float(agent["stalled_time"]) > 7.0 and is_highway:
				agent["stalled_time"] = 0.0
				desired_lane = (-5.25 if absf(cur_lane) < 3.5 else -base_lane_mag) if dir_sign > 0.0 else (5.25 if absf(cur_lane) < 3.5 else base_lane_mag)
				desired_speed = 8.0
		else:
			agent["stalled_time"] = 0.0
		agent["target_lane"] = desired_lane
		agent["lane"] = move_toward(cur_lane, desired_lane, delta * 1.8)

		var spd: float = move_toward(float(agent["cur_speed"]), desired_speed, delta * (9.5 if desired_speed < float(agent["cur_speed"]) else 4.2))
		agent["cur_speed"] = spd

		d = fmod(d + dir_sign * spd * delta + route_len, route_len)
		agent["dist"] = d

		var pt := _world.route.sample_baked(d, true)
		var tan := _world.get_forward_at(d)
		var side := Vector3(-tan.z, 0.0, tan.x).normalized()
		var target_pos := pt + side * float(agent["lane"])

		# Player proximity culling / background recycling without popping in view
		var dist_to_player := target_pos.distance_to(player_pos)
		var in_range := dist_to_player <= VISIBILITY_RADIUS or player_dist < 0.0
		body.visible = in_range
		body.collision_layer = 1 if in_range else 0
		if in_range:
			body.global_position = target_pos
			var look_dir := tan * dir_sign
			if look_dir.length_squared() > 0.001:
				body.global_basis = Basis.looking_at(look_dir, Vector3.UP)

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

func _lane_clear(self_idx: int, active_count: int, d: float, dir_sign: float, check_lane: float, route_len: float, player_dist: float, player_pos: Vector3) -> bool:
	for j in range(active_count):
		if j == self_idx:
			continue
		var other := _agents[j]
		if absf(float(other["lane"]) - check_lane) > 1.8:
			continue
		var gap := absf(_signed_along(float(other["dist"]) - d, route_len))
		if gap < 26.0:
			return false
	if player_dist >= 0.0 and absf(_signed_along(player_dist - d, route_len)) < 26.0:
		var pt_p := _world.route.sample_baked(player_dist, true)
		var tan_p := _world.get_forward_at(player_dist)
		var side_p := Vector3(-tan_p.z, 0.0, tan_p.x).normalized()
		if absf((player_pos - pt_p).dot(side_p) - check_lane) < 2.4:
			return false
	return true

func _signed_along(diff: float, total: float) -> float:
	var h := total * 0.5
	var v := fposmod(diff + h, total) - h
	return v
