extends SceneTree

const Network = preload("res://scripts/world/RoadNetwork.gd")
var failures: Array[String] = []
var count := 0

# The routing/road construction test is independent of optional imported art.
class MaterialFixture extends WorldBuilder:
	func _asphalt_material() -> StandardMaterial3D:
		return StandardMaterial3D.new()
	func _shoulder_material() -> StandardMaterial3D:
		return StandardMaterial3D.new()
	func _terrain_material() -> StandardMaterial3D:
		return StandardMaterial3D.new()
	func _rock_material() -> StandardMaterial3D:
		return StandardMaterial3D.new()

func _init() -> void:
	call_deferred("_run")

func _curve(points: Array[Vector3]) -> Curve3D:
	var c := Curve3D.new()
	c.bake_interval = 1.0
	for p in points:
		c.add_point(p)
	return c

func _check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		failures.append(label)
		printerr("FAIL: ", label)

func _run() -> void:
	var net := Network.new()
	var main := _curve([Vector3.ZERO, Vector3(103, 0, 0)])
	var branch := _curve([Vector3(103, 0, 0), Vector3(103, 0, 75)])
	net.build([main, branch])
	var path := net.find_route(Vector3(3, 0, 0), Vector3(103, 0, 72))
	_check(path.size() >= 3, "Non-multiple endpoint joins branch")
	_check(absf(net.distance_m(path) - 172.0) < 0.25, "Distance follows road instead of crow flight")
	_check(path[-1].distance_to(Vector3(103, 0, 72)) < 0.1, "Exact goal projection")
	path = net.find_route(Vector3(4, 0, 0), Vector3(9, 0, 0))
	_check(absf(net.distance_m(path) - 5.0) < 0.1, "Same-segment route does not detour")
	_check(net.find_route(Vector3.ZERO, Vector3(500, 0, 0)).is_empty(), "Reject distant off-road pin")
	var parallel := _curve([Vector3(0, 0, 12), Vector3(103, 0, 12)])
	net.build([main, parallel])
	_check(net.find_route(Vector3(3, 0, 0), Vector3(100, 0, 12)).is_empty(), "Parallel roads do not form false connections")
	var upper := _curve([Vector3(50, 8, -70), Vector3(50, 8, 70)])
	net.build([main, upper], [{"a": 0, "b": 1, "station": 50.0}])
	_check(net.find_route(Vector3(3, 0, 0), Vector3(50, 8, 60)).is_empty(), "Different bridge elevations remain separate")
	var crossing := _curve([Vector3(50, 0, -70), Vector3(50, 0, 70)])
	net.build([main, crossing])
	_check(net.find_route(Vector3(3, 0, 0), Vector3(50, 0, 60)).is_empty(), "Unspecified interior crossing remains disconnected")
	net.build([main, crossing], [{"a": 0, "b": 1, "station": 50.0}])
	path = net.find_route(Vector3(3, 0, 0), Vector3(50, 0, 60))
	_check(absf(net.distance_m(path) - 107.0) < 0.25, "Declared at-grade crossing connects")
	_check(net.find_route(Vector3(3, 0, 0), Vector3(50, 150, 60), true).size() >= 2, "2D map pin ignores altitude")
	for i in range(8):
		_check(net.find_route(Vector3(3, 0, 0), Vector3(50, 0, 60)).size() >= 2, "Repeated routing cleans temporary points %d" % i)
	var world := MaterialFixture.new()
	root.add_child(world)
	world._configure_terrain_noise()
	world._build_route()
	world._prepare_auxiliary_curves()
	world._prepare_expansion_curves()
	world._prepare_parking_access()
	var parking_count := 0
	for ex in world.expansion_routes:
		if ex.get("parking", false):
			parking_count += 1
	_check(parking_count == 2, "Both parking approaches are placed")
	var curves: Array[Curve3D] = [world.route]
	curves.append_array(world.auxiliary_routes)
	for ex in world.expansion_routes:
		curves.append(ex["curve"])
	net.build(curves, [{"a": 0, "b": 1, "station": 1100.0}, {"a": 0, "b": 2, "station": 2920.0}])
	var spawn := world.get_start_position()
	for i in range(1, curves.size()):
		var goal := curves[i].sample_baked(curves[i].get_baked_length() * 0.5)
		_check(not net.find_route(spawn, goal).is_empty(), "World route %d connected to spawn" % i)
	# Verify the actual generated physics surfaces, not only the navigation graph.
	world._cache_corridor_samples()
	world._build_terrain()
	var road_root := Node3D.new()
	road_root.name = "SplineRoad"
	world.add_child(road_root)
	world._build_expansion_roads()
	world._build_world_districts()
	world._build_expansion_foliage(BoxMesh.new(), BoxMesh.new(), BoxMesh.new())
	await physics_frame
	await physics_frame
	for ex in world.expansion_routes:
		if not ex.get("parking", false):
			continue
		var c: Curve3D = ex["curve"]
		var nm: String = ex["name"]
		var d := c.get_baked_length() - 10.0
		var center := c.sample_baked(d)
		var side := world._curve_tangent(c, d).cross(Vector3.UP).normalized()
		for lateral: float in [-5.5, 0.0, 5.5]:
			var p := center + side * lateral
			var hit := world.get_world_3d().direct_space_state.intersect_ray(
				PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.0, p - Vector3.UP * 4.0))
			_check(not hit.is_empty() and String(hit["collider"].name).begins_with(nm), "Parking collision surface %s at %.1fm" % [nm, lateral])
		_check(not net.find_route(spawn, center).is_empty(), "Navigable parking bay " + nm)
	for location: Vector2 in [Vector2(1000.5, 1800.2), Vector2(-1002.8, -1804.3), Vector2(990.3, 1902.1)]:
		var surface := world._terrain_surface_height(location.x, location.y)
		var ground_hit := world.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(Vector3(location.x, surface + 5.0, location.y), Vector3(location.x, surface - 5.0, location.y)))
		_check(not ground_hit.is_empty() and absf(ground_hit["position"].y - surface) < 0.03, "Prop anchor matches terrain collision")
	# Exercise the integration layer with generated-world data and a real vehicle node.
	var player := Node3D.new()
	root.add_child(player)
	player.global_position = spawn
	var nav := NavigationMap.new()
	root.add_child(nav)
	nav.setup(world, player)
	nav.set_waypoint(curves[-1].sample_baked(curves[-1].get_baked_length() - 10.0), "Parking")
	_check(nav._active_path_world.size() > 2 and nav._route_distance > 0.0, "HUD displays connected parking route")
	nav.set_waypoint(Vector3(9000, 0, 9000), "Unreachable")
	nav._update_turn_guidance()
	_check(nav._active_path_world.is_empty() and "No connected road" in nav._route_hint_label.text, "HUD does not draw phantom route")
	nav.free()
	player.free()
	var district := world.get_node("WorldDistrictProps")
	var signs := 0
	for child in district.get_children():
		if String(child.name).begins_with("DistrictSign") or child.get_child_count() == 4:
			signs += 1
		_check(not String(child.name).begins_with("RoundaboutIsland"), "No decorative island across junction")
	_check(signs >= 6, "Readable signs distributed in districts")
	_check(world._stream_groups.size() >= 25, "Vegetation is divided into visibility chunks")
	world.free()
	print("ROAD_NETWORK_%s: %d checks, %d failures" % ["PASS" if failures.is_empty() else "FAIL", count, failures.size()])
	quit(0 if failures.is_empty() else 1)
