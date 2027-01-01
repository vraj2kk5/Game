extends RefCounted
## A continuous lane-center path from the main road onto a district bypass and
## back to the main road. These paths deliberately use shallow endpoint merges,
## not arbitrary AStar center lines or perpendicular, unsignalized turns.
const SAMPLE_STEP := 4.0
const LANE_OFFSET := 1.9
const APPROACH_LENGTH := 90.0

func _lane_point(world: WorldBuilder, c: Curve3D, d: float, direction: float) -> Vector3:
	var t := world._curve_tangent(c, d)
	var side := Vector3(-t.z, 0.0, t.x).normalized()
	return c.sample_baked(d, true) - direction * LANE_OFFSET * side

func _append_segment(points: Array[Vector3], world: WorldBuilder, c: Curve3D, begin: float, finish: float, direction: float) -> void:
	var steps := maxi(1, ceili(absf(finish - begin) / SAMPLE_STEP))
	for i in range(steps + 1):
		var p := _lane_point(world, c, lerpf(begin, finish, float(i) / steps), direction)
		if points.is_empty() or points[-1].distance_to(p) > 0.20:
			points.append(p)

func create(world: WorldBuilder, district: Curve3D, direction: float) -> Dictionary:
	var main := world.route
	var total := district.get_baked_length()
	var d0 := main.get_closest_offset(district.sample_baked(0.0))
	var d1 := main.get_closest_offset(district.sample_baked(total))
	# Only non-divided main road joins. The divided highway's median and
	# multi-lane merge require separate intersection modeling.
	if d1 <= d0 + 200.0 or d0 < 110.0 or d1 > main.get_baked_length() - 110.0:
		return {}
	for d in [d0, d1]:
		if d >= 1280.0 and d <= 2720.0:
			return {}
	if district.sample_baked(0.0).distance_to(main.sample_baked(d0)) > 2.0 or district.sample_baked(total).distance_to(main.sample_baked(d1)) > 2.0:
		return {}
	var entry_main := d0 if direction > 0.0 else d1
	var exit_main := d1 if direction > 0.0 else d0
	var entry_district := 0.0 if direction > 0.0 else total
	var exit_district := total if direction > 0.0 else 0.0
	for pair in [[entry_main, entry_district], [exit_main, exit_district]]:
		var a := world._curve_tangent(main, pair[0])
		var b := world._curve_tangent(district, pair[1])
		if a.angle_to(b) > 0.95:
			return {}
	var points: Array[Vector3] = []
	_append_segment(points, world, main, entry_main - direction * APPROACH_LENGTH, entry_main, direction)
	var entry_joint := points[-1]
	_append_segment(points, world, district, entry_district, exit_district, direction)
	var exit_joint := points[-1]
	_append_segment(points, world, main, exit_main, exit_main + direction * APPROACH_LENGTH, direction)
	var path := Curve3D.new()
	path.bake_interval = 1.0
	for i in range(points.size()):
		# Short, bounded tangents preserve the road surface and smooth the
		# small change of lane orientation at the junction mouth.
		var prev := points[maxi(i - 1, 0)]
		var next := points[mini(i + 1, points.size() - 1)]
		var handle := (next - prev).normalized() * minf(points[i].distance_to(prev), points[i].distance_to(next)) / 3.0
		path.add_point(points[i], -handle, handle)
	var merge_d := path.get_closest_offset(exit_joint)
	var hold_d := -1.0
	var d := merge_d - 6.0
	while d >= maxf(merge_d - 100.0, 0.0):
		var pos := path.sample_baked(d, true)
		var nearest := main.get_closest_point(pos)
		if Vector2(pos.x - nearest.x, pos.z - nearest.z).length() >= 5.0:
			hold_d = d
			break
		d -= 2.0
	if hold_d < 0.0:
		return {}
	# Analytic conservatism; physical ray validation is performed after the
	# terrain/road collision bodies are in the active physics space.
	for sample in range(0, ceili(path.get_baked_length()), 6):
		var p := path.sample_baked(float(sample), true)
		var on_main := main.get_closest_point(p)
		var on_district := district.get_closest_point(p)
		var separation := minf(p.distance_to(on_main), p.distance_to(on_district))
		if separation > 3.4:
			return {}
	return {"curve": path, "entry_d": path.get_closest_offset(entry_joint), "merge_d": merge_d,
		"hold_d": hold_d, "main_entry": entry_main, "main_exit": exit_main, "direction": direction}
