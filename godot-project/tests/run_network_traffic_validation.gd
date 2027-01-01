extends SceneTree
var checks := 0
var failures := 0
var _traffic: TrafficManager
var _player: Node3D
var _world: WorldBuilder

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", description)

func _tick(agent: Dictionary, seconds: float) -> void:
	for i in range(int(seconds * 60.0)):
		_traffic._update_network_agent(agent, _traffic._district_agents.size(), 1.0 / 60.0, true, _player.global_position, false)

func _run() -> void:
	_world = WorldBuilder.new()
	root.add_child(_world)
	_world.build()
	_player = Node3D.new()
	root.add_child(_player)
	_player.position = Vector3(10000, 0, 10000)
	_traffic = TrafficManager.new()
	root.add_child(_traffic)
	_traffic.set_physics_process(false)
	_traffic.setup(_world, _player)
	_traffic.set_density(1.0)
	for i in range(6):
		await physics_frame
	var agents: Array[Dictionary] = []

	for agent in _traffic._district_agents:
		if agent.has("network"):
			agents.append(agent)
	_check(agents.size() == 2, "Two routes installed only after real road-collision checks")
	_check(_traffic._district_agents.size() + _traffic._agents.size() <= 30, "Traffic pool cap retained")
	if agents.is_empty():
		for child in root.get_children(): child.queue_free()
		await process_frame
		quit(1)
		return
	for agent in agents:
		var plan: Dictionary = agent["network"]
		var path: Curve3D = plan["curve"]
		print("NETWORK_ROUTE ", _traffic._district_corridors[int(agent["road"])]["name"], " direction=", agent["dir"], " length=", path.get_baked_length())
		_check(_traffic._network_path_supported(path), "Every sampled lane point has a real road surface")
		_check(float(plan["entry_d"]) > 60 and float(plan["merge_d"]) > float(plan["entry_d"]) + 1000.0, "Path covers main-road entry and distinct district exit")
		_check(float(plan["hold_d"]) < float(plan["merge_d"]), "Merge reservation has a holding point")
		_check(path.get_baked_length() - float(plan["merge_d"]) > 60.0, "Path continues on main road after merging")
	# Put the rest of the traffic outside the chosen merge fixture.
	for other in _traffic._agents:
		other["dist"] = 50.0
		other["cur_speed"] = 0.0
	var a: Dictionary = agents[0]
	var plan: Dictionary = a["network"]
	var path: Curve3D = plan["curve"]
	# Crossing the first entry must be continuous, not the old corridor stop.
	a["network_d"] = float(plan["entry_d"]) - 20.0
	a["cur_speed"] = 7.0
	_tick(a, 5.0)
	_check(float(a["network_d"]) > float(plan["entry_d"]) + 2.0, "Vehicle can drive from main road onto district")
	var hold := float(plan["hold_d"])
	var merge := float(plan["merge_d"])
	a["network_d"] = hold - 22.0
	a["cur_speed"] = 10.0
	a["merge_reserved"] = false
	var blocker := _traffic._agents[0]
	blocker["dist"] = float(plan["main_exit"])
	blocker["cur_speed"] = 0.0
	blocker["lane"] = 1.85 if float(a["dir"]) < 0.0 else -1.85
	_tick(a, 8.0)
	_check(float(a["network_d"]) <= hold + 0.1, "Yield stops before occupied junction merge")
	_check(float(a["cur_speed"]) < 0.2 and not a["merge_reserved"], "No forced merge into occupied slot")
	blocker["dist"] = 50.0
	_tick(a, 12.0)
	_check(float(a["network_d"]) > merge + 10.0, "Clear merge resumes and returns to main road")
	_check(_traffic._network_main_snapshots().size() > 0, "Main traffic sees through vehicle after merge")
	# Follow the stationary player on the continuous lane path.
	var d := minf(float(a["network_d"]), path.get_baked_length() - 70.0)
	a["network_d"] = d
	a["cur_speed"] = 8.0
	_player.position = path.sample_baked(d + 24.0, true) + Vector3.UP * 0.7
	_tick(a, 10.0)
	_check(float(a["network_d"]) < d + 23.0 and float(a["cur_speed"]) < 0.2, "Network traffic stops for player")
	_player.position.y += 15.0
	_tick(a, 4.0)
	_check(float(a["network_d"]) > d + 20.0, "Elevated player does not halt lane")
	# No visible recycling; wait for offscreen conditions.
	var end := path.get_baked_length()
	a["network_d"] = end - 1.0
	a["cur_speed"] = 1.0
	_player.position = path.sample_baked(end, true) + Vector3.UP * 15.0
	_tick(a, 4.0)
	_check(float(a["network_d"]) > end - 0.2, "Visible end never teleports")
	_player.position = Vector3(10000, 0, 10000)
	_tick(a, 3.0)
	_check(float(a["network_d"]) < 30.0, "Offscreen endpoint recycles cleanly")
	_traffic.set_density(0.0)
	_check(a["body"].collision_layer == 0, "Density zero disables network collision")
	for child in root.get_children():
		child.queue_free()
	await process_frame
	print("NETWORK_TRAFFIC_VALIDATION: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
