extends SceneTree

const Network = preload("res://scripts/world/RoadNetwork.gd")
const App = preload("res://scripts/core/AppMain.gd")
class AppFixture extends App:
	func _ready() -> void:
		pass
var count := 0
var failures := 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	count += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", message)

func _run() -> void:
	var world := WorldBuilder.new()
	root.add_child(world)
	world.build()
	await physics_frame
	await physics_frame
	var sites := {}
	for ex in world.expansion_routes:
		if ex.has("service"):
			sites[ex["service"]] = ex
	_check(sites.size() == 3, "Three physical service approaches generated")
	var network := Network.new()
	var curves: Array[Curve3D] = [world.route]
	curves.append_array(world.auxiliary_routes)
	for ex in world.expansion_routes:
		curves.append(ex["curve"])
	network.build(curves, [{"a": 0, "b": 1, "station": 1100.0}, {"a": 0, "b": 2, "station": 2920.0}])
	var app := AppFixture.new()
	root.add_child(app)
	app.world = world
	app.vehicle = VehicleController.new()
	app.add_child(app.vehicle)
	app.vehicle.freeze = true
	app.vehicle.process_mode = Node.PROCESS_MODE_DISABLED
	var found := {}
	for poi in world.pois:
		if poi["type"] in ["fuel", "ev", "garage"]:
			found[poi["type"]] = poi
	for kind: String in ["fuel", "ev", "garage"]:
		_check(found.has(kind) and sites.has(kind), "Matching GPS pin and access: " + kind)
		if not found.has(kind) or not sites.has(kind):
			continue
		var poi: Dictionary = found[kind]
		var site: Dictionary = sites[kind]
		var c: Curve3D = site["curve"]
		var center: Vector3 = poi["position"]
		var route := network.find_route(world.get_start_position(), center)
		_check(route.size() > 2 and route[-1].distance_to(center) < 2.0, "Connected GPS destination: " + kind)
		_check(c.get_closest_point(center).distance_to(center) < 0.05, "GPS destination exactly on terminal approach")
		_check(center.distance_to(site["model_pos"]) > 25.0, "Facility away from service point")
		_check(float(poi["service_radius"]) <= 7.0, "Interaction confined to bay")
		# Actual terrain and road colliders: raycast across approach and wide lot.
		for fraction: float in [0.18, 0.35, 0.55, 0.80]:
			var d := c.get_baked_length() * fraction
			var point := c.sample_baked(d, true)
			var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point + Vector3.UP * 3.0, point - Vector3.UP * 4.0))
			_check(not hit.is_empty() and String(hit["collider"].name).begins_with(String(site["name"])), "Approach collider " + kind + " " + str(fraction))
		var side := world._curve_tangent(c, c.get_baked_length() - 14.0).cross(Vector3.UP).normalized()
		for lateral: float in [-7.0, 0.0, 7.0]:
			var point := center + side * lateral
			var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point + Vector3.UP * 3.0, point - Vector3.UP * 4.0))
			_check(not hit.is_empty() and String(hit["collider"].name).begins_with(String(site["name"])), "Paved terminal lot " + kind + " " + str(lateral))
		app.vehicle.position = center + Vector3.UP * 0.8
		_check(app._nearest_service().get("type", "") == kind, "Parked car can interact: " + kind)
		app.vehicle.position = c.sample_baked(3.0, true) + Vector3.UP * 0.8
		_check(app._nearest_service().is_empty(), "Through-road cannot trigger station: " + kind)
		var model_pos: Vector3 = site["model_pos"]
		var obstacle := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(model_pos + Vector3.UP * 12.0, model_pos - Vector3.UP * 2.0))
		_check(not obstacle.is_empty() and String(obstacle["collider"].name) == "FacilityCollision", "Facility collision present: " + kind)
		# No planted street props in the station footprint.
		_check(not world._outside_service_sites(model_pos), "Facility foliage exclusion: " + kind)
	_check(found.size() == 3, "Only one POI per service type")
	app.free()
	world.free()
	print("SERVICE_ACCESS_VALIDATION: %d checks, %d failures" % [count, failures])
	quit(0 if failures == 0 else 1)
