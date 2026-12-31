extends RefCounted
## Route topology is explicit: roads join at matching endpoints or declared
## intersections, not merely because their map projections are nearby.
const SAMPLE_STEP := 20.0
const JOIN_HORIZONTAL := 2.0
const JOIN_VERTICAL := 1.0
const MAX_SNAP_DISTANCE := 65.0
var _astar := AStar3D.new()
var _roads: Array[Dictionary] = []
var _next_id := 0

func build(curves: Array[Curve3D], junctions: Array[Dictionary] = []) -> void:
	_astar.clear()
	_roads.clear()
	_next_id = 0
	var stations: Array[Array] = []
	var links: Array[Dictionary] = []
	for c in curves:
		var length := c.get_baked_length()
		var offsets: Array[float] = [0.0]
		var d := SAMPLE_STEP
		while d < length - 0.01:
			offsets.append(d)
			d += SAMPLE_STEP
		offsets.append(length)
		stations.append(offsets)
	# Check only endpoints, preserving separation for parallel roads and bridges.
	for a in range(curves.size()):
		var c := curves[a]
		for sa: float in [0.0, c.get_baked_length()]:
			var p := c.sample_baked(sa)
			for b in range(curves.size()):
				if a == b:
					continue
				var sb := curves[b].get_closest_offset(p)
				_add_link(curves, stations, links, a, sa, b, sb)
	# A crossroad with two interior stations is not an endpoint connection.
	for j in junctions:
		var a: int = j["a"]
		var b: int = j["b"]
		if a < 0 or b < 0 or a >= curves.size() or b >= curves.size() or a == b:
			continue
		var sa := clampf(float(j["station"]), 0.0, curves[a].get_baked_length())
		var sb := curves[b].get_closest_offset(curves[a].sample_baked(sa))
		_add_link(curves, stations, links, a, sa, b, sb)
	for i in range(curves.size()):
		var offsets := stations[i]
		offsets.sort()
		var ids := PackedInt64Array()
		var ds := PackedFloat32Array()
		for s: float in offsets:
			if not ds.is_empty() and absf(s - ds[-1]) < 0.001:
				continue
			var id := _next_id
			_next_id += 1
			_astar.add_point(id, curves[i].sample_baked(s))
			if not ids.is_empty():
				_astar.connect_points(ids[-1], id)
			ids.append(id)
			ds.append(s)
		_roads.append({"ids": ids, "stations": ds, "curve": curves[i]})
	for link in links:
		var a := _station_id(link["a"], link["sa"])
		var b := _station_id(link["b"], link["sb"])
		if a != -1 and b != -1 and a != b and not _astar.are_points_connected(a, b):
			_astar.connect_points(a, b)

func _add_link(curves: Array[Curve3D], stations: Array[Array], links: Array[Dictionary], a: int, sa: float, b: int, sb: float) -> void:
	var p := curves[a].sample_baked(sa)
	var q := curves[b].sample_baked(sb)
	if absf(p.y - q.y) > JOIN_VERTICAL or Vector2(p.x - q.x, p.z - q.z).length() > JOIN_HORIZONTAL:
		return
	stations[a].append(sa)
	stations[b].append(sb)
	links.append({"a": a, "sa": sa, "b": b, "sb": sb})

func _station_id(road: int, station: float) -> int:
	var ds: PackedFloat32Array = _roads[road]["stations"]
	var ids: PackedInt64Array = _roads[road]["ids"]
	for i in range(ds.size()):
		if absf(ds[i] - station) < 0.002:
			return ids[i]
	return -1

func _snap(pos: Vector3, ignore_height: bool) -> Dictionary:
	var best := {}
	var best_d2 := INF
	for road in _roads:
		var ids: PackedInt64Array = road["ids"]
		for i in range(ids.size() - 1):
			var a := _astar.get_point_position(ids[i])
			var b := _astar.get_point_position(ids[i + 1])
			var delta := b - a
			var offset := pos - a
			if ignore_height:
				delta.y = 0.0
				offset.y = 0.0
			var t := clampf(offset.dot(delta) / maxf(delta.length_squared(), 0.000001), 0.0, 1.0)
			var p := a.lerp(b, t)
			var diff := p - pos
			if ignore_height:
				diff.y = 0.0
			var d2 := diff.length_squared()
			if d2 < best_d2:
				best_d2 = d2
				best = {"point": p, "a": ids[i], "b": ids[i + 1]}
	return best if best_d2 <= MAX_SNAP_DISTANCE * MAX_SNAP_DISTANCE else {}

func find_route(start: Vector3, goal: Vector3, map_pin: bool = false) -> PackedVector3Array:
	var from := _snap(start, false)
	var to := _snap(goal, map_pin)
	if from.is_empty() or to.is_empty():
		return PackedVector3Array()
	var start_id := _next_id
	var goal_id := _next_id + 1
	_astar.add_point(start_id, from["point"])
	_astar.add_point(goal_id, to["point"])
	for pair in [[start_id, from], [goal_id, to]]:
		_astar.connect_points(pair[0], pair[1]["a"])
		_astar.connect_points(pair[0], pair[1]["b"])
	if from["a"] == to["a"] and from["b"] == to["b"]:
		_astar.connect_points(start_id, goal_id)
	var path := _astar.get_point_path(start_id, goal_id)
	_astar.remove_point(start_id)
	_astar.remove_point(goal_id)
	return path

func distance_m(path: PackedVector3Array) -> float:
	var result := 0.0
	for i in range(1, path.size()):
		result += path[i - 1].distance_to(path[i])
	return result
