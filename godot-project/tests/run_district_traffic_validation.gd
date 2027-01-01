extends SceneTree

var checks := 0
var failures := 0
var world: WorldBuilder
var tm: TrafficManager
var player: Node3D

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", message)

func _tick(seconds: float) -> void:
	for i in range(int(seconds * 60.0)):
		tm._physics_process(1.0 / 60.0)

func _run() -> void:
	world = WorldBuilder.new()
	root.add_child(world)
	world._configure_terrain_noise()
	world._build_route()
	world._prepare_auxiliary_curves()
	world._prepare_expansion_curves()
	world._prepare_parking_access()
	world._prepare_service_access()
	player = Node3D.new()
	root.add_child(player)
	tm = TrafficManager.new()
	root.add_child(tm)
	tm.set_physics_process(false)
	tm.setup(world, player)
	print("DISTRICT_CORRIDORS=", tm._district_corridors.size(), " AGENTS=", tm._district_agents.size())
	_check(tm._district_corridors.size() >= 4, "Multiple actual district roads populated")
	_check(tm._district_agents.size() == tm._district_corridors.size() * 2 and tm._district_agents.size() <= 12, "Bounded two-way pool")
	_check(tm._agents.size() == 20, "Existing expressway pool preserved")
	for corridor in tm._district_corridors:
		var c := corridor["curve"] as Curve3D
		var clear := true
		var d := float(corridor["start"])
		while d <= float(corridor["end"]):
			if world._road_clearance(c.sample_baked(d, true), c) <= 9.0:
				clear = false
			d += 8.0
		_check(clear, "Corridor stays clear of unrelated roads: " + String(corridor["name"]))
	if tm._district_agents.is_empty():
		tm.free()
		player.free()
		world.free()
		quit(1)
		return
	tm.set_density(1.0)
	var a := tm._district_agents[0]
	var road := tm._district_corridors[int(a["road"])]
	var curve := road["curve"] as Curve3D
	var mid := (float(road["start"]) + float(road["end"])) * 0.5
	var lane := float(a["lane"])
	a["dist"] = mid - 45.0
	a["cur_speed"] = 12.0
	player.position = tm._district_position(curve, mid, lane) + Vector3.UP * 0.8
	_tick(12.0)
	_check(float(a["dist"]) > mid - 45.0, "Vehicle travels along district road")
	_check(float(a["dist"]) <= mid - 2.6 - float(a["length"]) * 0.5 - tm.STANDSTILL_GAP + 0.2, "District vehicle stops for parked player")
	_check(float(a["cur_speed"]) < 0.2, "District vehicle comes to rest")
	player.position.y += 15.0
	_tick(5.0)
	_check(float(a["dist"]) > mid, "Elevated player does not block district traffic")
	_check(float(a["lane"]) < 0.0, "Forward driver keeps left")
	var opposite := tm._district_agents[tm._district_corridors.size()]
	_check(float(opposite["lane"]) > 0.0 and int(opposite["road"]) == int(a["road"]), "Reverse driver keeps left on same road")
	# Visible boundary is stopped at; only out-of-view recycling returns car.
	a["dist"] = float(road["end"]) - 3.0
	a["cur_speed"] = 8.0
	player.position = tm._district_position(curve, float(road["end"]), lane) + Vector3.UP * 15.0
	_tick(3.0)
	_check(float(a["dist"]) >= float(road["end"]) - 0.2, "No visible endpoint teleport")
	player.position = Vector3(10000, 10000, 10000)
	_tick(2.0)
	_check(float(a["dist"]) < float(road["start"]) + 10.0, "Safe out-of-view recycling")
	# Disabled pool has no phantom collision and safe activation near player.
	tm.set_density(0.0)
	_check(not a["body"].visible and a["body"].collision_layer == 0, "Zero density disables district collision")
	a["dist"] = mid
	a["cur_speed"] = 0.0
	player.position = tm._district_position(curve, mid, lane) + Vector3.UP * 0.5
	tm.set_density(1.0)
	_tick(0.1)
	_check(a["body"].collision_layer == 0, "No district spawn on player")
	player.position = tm._district_position(curve, mid + 50, lane) + Vector3.UP * 0.5
	_tick(0.3)
	_check(a["body"].collision_layer != 0 and a["body"].visible, "Collision restored once clear")
	_check(a["body"].global_position.distance_to(tm._district_position(curve, float(a["dist"]), lane)) < 0.05, "Real vehicle body follows generated road")
	tm.free()
	player.free()
	world.free()
	print("DISTRICT_TRAFFIC_VALIDATION: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
