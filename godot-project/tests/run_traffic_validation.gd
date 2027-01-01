extends SceneTree

var checks := 0
var failures := 0
var tm: TrafficManager
var world: WorldBuilder
var player: Node3D

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func _tick(seconds: float) -> void:
	for i in range(int(seconds * 60.0)):
		tm._physics_process(1.0 / 60.0)

func _place(i: int, d: float, direction: float, lane: float, speed: float) -> void:
	var a := tm._agents[i]
	a["dist"] = d
	a["dir"] = direction
	a["lane"] = lane
	a["cur_speed"] = speed
	a["target_lane"] = lane

func _run() -> void:
	world = WorldBuilder.new()
	root.add_child(world)
	world.route = Curve3D.new()
	world.route.add_point(Vector3.ZERO)
	world.route.add_point(Vector3(0.0, 0.0, -4000.0))
	player = Node3D.new()
	root.add_child(player)
	player.position = Vector3(0.0, 12.0, -1100.0)
	tm = TrafficManager.new()
	root.add_child(tm)
	tm.set_physics_process(false)
	tm.setup(world, player)
	_check(tm._agents.size() == 20, "Real asset traffic pool")
	_check(tm._signal_lights.size() == 4, "Four signal heads")
	_check(world.get_forward_at(0.0).length() > 0.99 and world.get_forward_at(4000.0).length() > 0.99, "Nonzero endpoint tangents")
	tm.set_density(0.10)
	_place(0, 1060.0, 1.0, -1.85, 16.0)
	_place(1, 1039.0, 1.0, -1.85, 15.0)
	tm._signal_time = 15.1
	_tick(7.0)
	var stop := 1100.0 - tm.STOP_LINE_OFFSET - float(tm._agents[0]["length"]) * 0.5
	_check(float(tm._agents[0]["dist"]) <= stop + 0.02, "Red stops front bumper before line")
	_check(float(tm._agents[0]["cur_speed"]) < 0.1, "Lead vehicle comes to rest")
	var separation := float(tm._agents[0]["dist"]) - float(tm._agents[1]["dist"])
	_check(separation >= (float(tm._agents[0]["length"]) + float(tm._agents[1]["length"])) * 0.5 + tm.STANDSTILL_GAP - 0.1, "Queue preserves bumper clearance")
	_check(tm._agent_tail_mats[0].emission_energy_multiplier > 3.0, "Brake light visible in daytime")
	tm._signal_time = 0.0
	_tick(4.0)
	_check(float(tm._agents[0]["dist"]) > 1100.0, "Traffic resumes on green")

	tm.set_density(0.05)
	tm._signal_time = 15.0
	_place(0, 1140.0, -1.0, 1.85, 16.0)
	_tick(5.0)
	_check(float(tm._agents[0]["dist"]) >= 1100.0 + tm.STOP_LINE_OFFSET + float(tm._agents[0]["length"]) * 0.5 - 0.02, "Opposite approach stops at its own line")

	tm._signal_time = 0.0
	player.position = Vector3(-1.85, 0.0, -700.0)
	_place(0, 670.0, 1.0, -1.85, 16.0)
	_tick(4.0)
	_check(float(tm._agents[0]["dist"]) <= 700.0 - float(tm._agents[0]["length"]) * 0.5 - 2.6 - tm.STANDSTILL_GAP + 0.1, "Stationary player protected")
	player.position.y = 12.0
	_tick(5.0)
	_check(float(tm._agents[0]["dist"]) > 700.0, "Elevated player does not obstruct road")

	player.position = Vector3(0.0, 0.0, -2100.0)
	_place(0, 1800.0, 1.0, -1.85, 10.0)
	_tick(3.0)
	_check(is_equal_approx(float(tm._agents[0]["lane"]), -5.25), "Highway cruises in left outer lane")
	_place(0, 2600.0, 1.0, -5.25, 12.0)
	_tick(3.0)
	_check(is_equal_approx(float(tm._agents[0]["lane"]), -1.85), "Highway merges before taper")
	tm.set_density(0.10)
	_place(0, 2635.0, 1.0, -5.25, 9.0)
	_place(1, 2635.0, 1.0, -1.85, 0.0)
	tm._agents[1]["base_speed"] = 0.0
	_tick(4.0)
	_check(float(tm._agents[0]["dist"]) <= 2668.1, "Blocked merge waits instead of leaving pavement")
	_check(absf(float(tm._agents[0]["lane"])) > 3.5, "No forced lane change into neighbor")

	tm.set_density(0.05)
	player.position = Vector3(0.0, 12.0, -3990.0)
	_place(0, 3985.0, 1.0, -1.85, 10.0)
	_tick(3.0)
	_check(float(tm._agents[0]["dist"]) > 3980.0, "Visible road endpoint does not teleport to other end")
	player.position = Vector3(0.0, 0.0, -2000.0)
	_tick(3.0)
	_check(float(tm._agents[0]["dist"]) < 25.0, "Offscreen endpoint safely recycles")
	tm.set_density(0.0)
	_check(not tm._agents[0]["body"].visible and tm._agents[0]["body"].collision_layer == 0 and tm._agents[0]["body"].collision_mask == 0, "Density disables visuals and collision")
	tm.set_density(0.05)
	_check(tm._agents[0]["body"].collision_layer == 0, "No origin collision before next update")
	player.position = Vector3(0.0, 0.0, -100.0)
	_place(0, 100.0, 1.0, -1.85, 0.0)
	_tick(0.1)
	_check(tm._agents[0]["body"].collision_layer == 0, "Density activation near player stays noncolliding")
	player.position = Vector3(0.0, 0.0, -200.0)
	_tick(0.1)
	_check(tm._agents[0]["body"].collision_layer == 1 and tm._agents[0]["body"].visible, "Traffic collision restored when clear")
	tm.free()
	world.free()
	player.free()
	print("TRAFFIC_VALIDATION: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
