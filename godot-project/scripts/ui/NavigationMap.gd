class_name NavigationMap
extends Control

signal waypoint_changed(target_pos: Vector3, label: String)
signal full_map_toggled(opened: bool)
signal poi_discovered(poi_name: String, total_discovered: int, total_pois: int)

var _world: WorldBuilder
var _vehicle: Node3D
var _minimap_control: Control
var _fullscreen_panel: PanelContainer
var _full_canvas: Control
var _route_hint_label: Label
var _discovery_label: Label
var _poi_list: VBoxContainer
var _map_zoom := 0.14
var _map_pan := Vector2.ZERO
var _dragging := false
var _waypoint := Vector3.ZERO
var _waypoint_label := ""
var _has_waypoint := false
var _cached_polylines: Array[PackedVector2Array] = []
var _graph_nodes: PackedVector2Array = PackedVector2Array()
var _graph_adj: Array[Array] = []
var _active_path_world: PackedVector2Array = PackedVector2Array()
var _recalc_cooldown := 0.0
var _discovered: Dictionary = {}

func setup(world_builder: WorldBuilder, player_vehicle: Node3D) -> void:
	_world = world_builder
	_vehicle = player_vehicle
	_cache_road_geometry()
	_build_road_graph()
	if _minimap_control == null:
		_build_ui()
	_populate_poi_buttons()

func set_vehicle(player_vehicle: Node3D) -> void:
	_vehicle = player_vehicle

func set_discovered_map(saved_discovered: Dictionary) -> void:
	_discovered = saved_discovered.duplicate()
	_refresh_discovery_label()

func get_discovered_map() -> Dictionary:
	return _discovered.duplicate()

func get_discovered_count() -> int:
	return _discovered.size()

func get_total_pois() -> int:
	return _world.get_pois().size() if _world != null else 0

func set_waypoint(world_pos: Vector3, label: String = "Waypoint") -> void:
	_waypoint = world_pos
	_waypoint_label = label
	_has_waypoint = true
	_recompute_route_now()
	waypoint_changed.emit(_waypoint, _waypoint_label)

func clear_waypoint() -> void:
	_has_waypoint = false
	_waypoint_label = ""
	_active_path_world = PackedVector2Array()
	if _route_hint_label != null:
		_route_hint_label.text = ""

func toggle_full_map() -> void:
	if _fullscreen_panel == null:
		return
	_fullscreen_panel.visible = not _fullscreen_panel.visible
	if _fullscreen_panel.visible and _vehicle != null:
		_map_pan = Vector2(_vehicle.global_position.x, _vehicle.global_position.z)
	full_map_toggled.emit(_fullscreen_panel.visible)

func is_full_map_open() -> bool:
	return _fullscreen_panel != null and _fullscreen_panel.visible

func _cache_road_geometry() -> void:
	_cached_polylines.clear()
	if _world == null:
		return
	var all_curves: Array[Curve3D] = []
	if _world.route != null:
		all_curves.append(_world.route)
	for aux in _world.auxiliary_routes:
		all_curves.append(aux)
	for ex in _world.expansion_routes:
		all_curves.append(ex["curve"] as Curve3D)
	for c in all_curves:
		var poly := PackedVector2Array()
		var len := c.get_baked_length()
		var d := 0.0
		while d <= len:
			var p := c.sample_baked(d, true)
			poly.append(Vector2(p.x, p.z))
			d += 32.0
		var end_p := c.sample_baked(len, true)
		poly.append(Vector2(end_p.x, end_p.z))
		_cached_polylines.append(poly)

func _build_road_graph() -> void:
	_graph_nodes = PackedVector2Array()
	_graph_adj.clear()
	if _world == null:
		return
	var all_curves: Array[Curve3D] = []
	if _world.route != null:
		all_curves.append(_world.route)
	for aux in _world.auxiliary_routes:
		all_curves.append(aux)
	for ex in _world.expansion_routes:
		all_curves.append(ex["curve"] as Curve3D)

	for c in all_curves:
		var len := c.get_baked_length()
		var prev_idx := -1
		var d := 0.0
		while d <= len + 1.0:
			var dist := minf(d, len)
			var pt3 := c.sample_baked(dist, true)
			var idx := _get_or_add_graph_node(Vector2(pt3.x, pt3.z))
			if prev_idx >= 0 and prev_idx != idx:
				var w := _graph_nodes[prev_idx].distance_to(_graph_nodes[idx])
				_graph_adj[prev_idx].append([idx, w])
				_graph_adj[idx].append([prev_idx, w])
			prev_idx = idx
			if dist >= len:
				break
			d += 85.0

func _get_or_add_graph_node(pt: Vector2) -> int:
	# Snap close junction vertices within 26m so routes interconnect cleanly
	for i in range(_graph_nodes.size()):
		if _graph_nodes[i].distance_squared_to(pt) <= 26.0 * 26.0:
			return i
	var new_idx := _graph_nodes.size()
	_graph_nodes.append(pt)
	_graph_adj.append([])
	return new_idx

func _nearest_graph_node(pt: Vector2) -> int:
	var best_i := -1
	var best_d2 := 1e18
	for i in range(_graph_nodes.size()):
		var d2 := _graph_nodes[i].distance_squared_to(pt)
		if d2 < best_d2:
			best_d2 = d2
			best_i = i
	return best_i

func _recompute_route_now() -> void:
	_active_path_world = PackedVector2Array()
	if not _has_waypoint or _vehicle == null or _graph_nodes.is_empty():
		return
	var p2 := Vector2(_vehicle.global_position.x, _vehicle.global_position.z)
	var t2 := Vector2(_waypoint.x, _waypoint.z)
	var start_idx := _nearest_graph_node(p2)
	var goal_idx := _nearest_graph_node(t2)
	if start_idx < 0 or goal_idx < 0:
		return
	var n_count := _graph_nodes.size()
	var dist_arr: PackedFloat32Array = PackedFloat32Array()
	var prev_arr: PackedInt32Array = PackedInt32Array()
	var visited: Array[bool] = []
	dist_arr.resize(n_count)
	prev_arr.resize(n_count)
	visited.resize(n_count)
	for i in range(n_count):
		dist_arr[i] = 1e15
		prev_arr[i] = -1
		visited[i] = false
	dist_arr[start_idx] = 0.0

	var open: Array[int] = [start_idx]
	while not open.is_empty():
		var best_pos := 0
		var best_d := dist_arr[open[0]]
		for k in range(1, open.size()):
			if dist_arr[open[k]] < best_d:
				best_d = dist_arr[open[k]]
				best_pos = k
		var u: int = open[best_pos]
		open.remove_at(best_pos)
		if visited[u]:
			continue
		visited[u] = true
		if u == goal_idx:
			break
		for edge in _graph_adj[u]:
			var v: int = int(edge[0])
			var w: float = float(edge[1])
			if not visited[v] and dist_arr[u] + w < dist_arr[v]:
				dist_arr[v] = dist_arr[u] + w
				prev_arr[v] = u
				open.append(v)

	var rev: Array[Vector2] = [t2]
	var cur := goal_idx
	if prev_arr[cur] != -1 or cur == start_idx:
		while cur != -1:
			rev.append(_graph_nodes[cur])
			cur = prev_arr[cur]
	rev.append(p2)
	rev.reverse()
	_active_path_world = PackedVector2Array(rev)

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var mini_frame := PanelContainer.new()
	mini_frame.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	mini_frame.offset_left = -224.0
	mini_frame.offset_top = -244.0
	mini_frame.offset_right = -20.0
	mini_frame.offset_bottom = -20.0
	mini_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.04, 0.06, 0.88)
	style.border_color = Color(0.24, 0.74, 0.86, 0.88)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	mini_frame.add_theme_stylebox_override("panel", style)
	add_child(mini_frame)

	var mvbox := VBoxContainer.new()
	mvbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini_frame.add_child(mvbox)

	_minimap_control = Control.new()
	_minimap_control.custom_minimum_size = Vector2(196, 182)
	_minimap_control.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_minimap_control.clip_contents = true
	_minimap_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap_control.draw.connect(_draw_minimap)
	mvbox.add_child(_minimap_control)

	_route_hint_label = Label.new()
	_route_hint_label.text = "[M] Full GPS Map"
	_route_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_route_hint_label.add_theme_font_size_override("font_size", 11)
	_route_hint_label.add_theme_color_override("font_color", Color(0.75, 0.90, 0.95))
	mvbox.add_child(_route_hint_label)

	_fullscreen_panel = PanelContainer.new()
	_fullscreen_panel.set_anchors_preset(Control.PRESET_CENTER)
	_fullscreen_panel.custom_minimum_size = Vector2(960, 600)
	_fullscreen_panel.position = Vector2(-480, -300)
	_fullscreen_panel.visible = false
	var fstyle := style.duplicate() as StyleBoxFlat
	fstyle.bg_color = Color(0.03, 0.05, 0.075, 0.96)
	fstyle.content_margin_left = 14.0
	fstyle.content_margin_right = 14.0
	fstyle.content_margin_top = 14.0
	fstyle.content_margin_bottom = 14.0
	_fullscreen_panel.add_theme_stylebox_override("panel", fstyle)
	add_child(_fullscreen_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	_fullscreen_panel.add_child(hbox)

	var side_col := VBoxContainer.new()
	side_col.custom_minimum_size = Vector2(250, 0)
	side_col.add_theme_constant_override("separation", 8)
	hbox.add_child(side_col)

	var map_title := Label.new()
	map_title.text = "OFFLINE GPS NAVIGATION"
	map_title.add_theme_font_size_override("font_size", 16)
	map_title.add_theme_color_override("font_color", Color(0.45, 0.88, 0.95))
	side_col.add_child(map_title)

	_discovery_label = Label.new()
	_discovery_label.add_theme_font_size_override("font_size", 12)
	_discovery_label.add_theme_color_override("font_color", Color(0.55, 0.94, 0.72))
	side_col.add_child(_discovery_label)
	_refresh_discovery_label()

	var zoom_row := HBoxContainer.new()
	side_col.add_child(zoom_row)
	var zin := Button.new()
	zin.text = "Zoom +"
	zin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zin.pressed.connect(func() -> void: _map_zoom = clampf(_map_zoom * 1.25, 0.05, 0.6))
	zoom_row.add_child(zin)
	var zout := Button.new()
	zout.text = "Zoom -"
	zout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zout.pressed.connect(func() -> void: _map_zoom = clampf(_map_zoom / 1.25, 0.05, 0.6))
	zoom_row.add_child(zout)

	var clear_btn := Button.new()
	clear_btn.text = "Clear Waypoint"
	clear_btn.pressed.connect(clear_waypoint)
	side_col.add_child(clear_btn)

	var poi_scroll := ScrollContainer.new()
	poi_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_col.add_child(poi_scroll)
	_poi_list = VBoxContainer.new()
	_poi_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_poi_list.add_theme_constant_override("separation", 5)
	poi_scroll.add_child(_poi_list)

	var close_btn := Button.new()
	close_btn.text = "Close Map [M]"
	close_btn.pressed.connect(toggle_full_map)
	side_col.add_child(close_btn)

	_full_canvas = Control.new()
	_full_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_full_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_full_canvas.clip_contents = true
	_full_canvas.draw.connect(_draw_full_map)
	_full_canvas.gui_input.connect(_on_full_map_input)
	hbox.add_child(_full_canvas)

func _refresh_discovery_label() -> void:
	if _discovery_label != null:
		var tot := get_total_pois()
		var cnt := mini(_discovered.size(), tot)
		_discovery_label.text = "Explored: %d / %d Locations" % [cnt, tot]

func _populate_poi_buttons() -> void:
	if _poi_list == null or _world == null:
		return
	for c in _poi_list.get_children():
		c.queue_free()
	for poi in _world.get_pois():
		var btn := Button.new()
		var nm := String(poi["name"])
		btn.text = ("[Discovered] " if _discovered.has(nm) else "") + nm
		var pos: Vector3 = poi["position"]
		btn.pressed.connect(func() -> void: set_waypoint(pos, nm))
		_poi_list.add_child(btn)

func _on_full_map_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			var center := _full_canvas.size * 0.5
			var rel := (mb.position - center) / _map_zoom
			set_waypoint(Vector3(_map_pan.x + rel.x, 0.0, _map_pan.y + rel.y), "Custom Pin")
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_map_zoom = clampf(_map_zoom * 1.15, 0.05, 0.6)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_map_zoom = clampf(_map_zoom / 1.15, 0.05, 0.6)
	elif event is InputEventMouseMotion and _dragging:
		_map_pan -= (event as InputEventMouseMotion).relative / _map_zoom

func _process(delta: float) -> void:
	if _vehicle != null and is_instance_valid(_vehicle) and _world != null:
		_check_poi_discovery()
	_recalc_cooldown = maxf(_recalc_cooldown - delta, 0.0)
	if _has_waypoint and _recalc_cooldown <= 0.0:
		_recalc_cooldown = 1.5
		_recompute_route_now()
	if _minimap_control != null and visible:
		_minimap_control.queue_redraw()
	if _full_canvas != null and _fullscreen_panel != null and _fullscreen_panel.visible:
		_full_canvas.queue_redraw()
	_update_turn_guidance()

func _check_poi_discovery() -> void:
	var ppos := _vehicle.global_position
	var found_new := false
	for poi in _world.get_pois():
		var nm := String(poi["name"])
		if _discovered.has(nm):
			continue
		if ppos.distance_squared_to(poi["position"] as Vector3) <= 55.0 * 55.0:
			_discovered[nm] = true
			found_new = true
			poi_discovered.emit(nm, _discovered.size(), _world.get_pois().size())
	if found_new:
		_refresh_discovery_label()
		_populate_poi_buttons()

func _update_turn_guidance() -> void:
	if _route_hint_label == null or _vehicle == null or not is_instance_valid(_vehicle):
		return
	var total_km := (_world.get_total_network_length_m() / 1000.0) if _world != null else 33.0
	if not _has_waypoint:
		_route_hint_label.text = "[M] GPS Map | %.1f km | %d/%d POIs" % [total_km, get_discovered_count(), get_total_pois()]
		return
	var ppos := Vector2(_vehicle.global_position.x, _vehicle.global_position.z)
	var tpos := Vector2(_waypoint.x, _waypoint.z)
	var dist_m := ppos.distance_to(tpos)
	if dist_m < 24.0:
		_route_hint_label.text = "Arrived at %s!" % _waypoint_label
		return
	var steer_target := _active_path_world[1] if _active_path_world.size() >= 2 else tpos
	if _active_path_world.size() >= 3 and ppos.distance_to(_active_path_world[1]) < 30.0:
		steer_target = _active_path_world[2]
	var to_next := (steer_target - ppos).normalized()
	var fwd := Vector2(-_vehicle.global_transform.basis.z.x, -_vehicle.global_transform.basis.z.z).normalized()
	var cross_y := fwd.x * to_next.y - fwd.y * to_next.x
	var dir_word := "STRAIGHT"
	if fwd.dot(to_next) < -0.25:
		dir_word = "U-TURN"
	elif cross_y > 0.35:
		dir_word = "TURN RIGHT"
	elif cross_y < -0.35:
		dir_word = "TURN LEFT"
	var eta_s := int(dist_m / maxf(8.0, (_vehicle as VehicleController).speed_mps()))
	_route_hint_label.text = "%s  %.0fm  ETA %d:%02d (%s)" % [dir_word, dist_m, eta_s / 60, eta_s % 60, _waypoint_label]

func _draw_minimap() -> void:
	if _vehicle == null or not is_instance_valid(_vehicle):
		return
	var c := _minimap_control.size * 0.5
	var scale := 0.22
	var p2 := Vector2(_vehicle.global_position.x, _vehicle.global_position.z)
	for poly in _cached_polylines:
		var pts := PackedVector2Array()
		for pt in poly:
			pts.append(c + (pt - p2) * scale)
		if pts.size() >= 2:
			_minimap_control.draw_polyline(pts, Color(0.45, 0.52, 0.58, 0.9), 2.5)
	if _has_waypoint and _active_path_world.size() >= 2:
		var rpts := PackedVector2Array()
		for rp in _active_path_world:
			rpts.append(c + (rp - p2) * scale)
		_minimap_control.draw_polyline(rpts, Color(0.20, 0.92, 1.0, 0.95), 3.6)
	if _world != null:
		for poi in _world.get_pois():
			var wp: Vector3 = poi["position"]
			var sp := c + (Vector2(wp.x, wp.z) - p2) * scale
			if Rect2(Vector2.ZERO, _minimap_control.size).has_point(sp):
				var pcol := Color(0.2, 0.9, 0.5) if String(poi["type"]) == "ev" else (Color(0.95, 0.35, 0.25) if String(poi["type"]) == "fuel" else Color(0.9, 0.8, 0.3))
				_minimap_control.draw_circle(sp, 3.5, pcol)
	var fwd := Vector2(-_vehicle.global_transform.basis.z.x, -_vehicle.global_transform.basis.z.z).normalized()
	var right := Vector2(-fwd.y, fwd.x)
	_minimap_control.draw_colored_polygon(PackedVector2Array([c + fwd * 8.0, c - fwd * 5.0 + right * 5.0, c - fwd * 5.0 - right * 5.0]), Color(0.95, 0.72, 0.14))

func _draw_full_map() -> void:
	var c := _full_canvas.size * 0.5
	_full_canvas.draw_rect(Rect2(Vector2.ZERO, _full_canvas.size), Color(0.04, 0.06, 0.085))
	for poly in _cached_polylines:
		var pts := PackedVector2Array()
		for pt in poly:
			pts.append(c + (pt - _map_pan) * _map_zoom)
		if pts.size() >= 2:
			_full_canvas.draw_polyline(pts, Color(0.55, 0.64, 0.72), 3.0)
	if _has_waypoint and _active_path_world.size() >= 2:
		var rpts := PackedVector2Array()
		for rp in _active_path_world:
			rpts.append(c + (rp - _map_pan) * _map_zoom)
		_full_canvas.draw_polyline(rpts, Color(0.18, 0.92, 1.0, 0.95), 4.5)
	if _world != null:
		for poi in _world.get_pois():
			var wp: Vector3 = poi["position"]
			var sp := c + (Vector2(wp.x, wp.z) - _map_pan) * _map_zoom
			_full_canvas.draw_circle(sp, 5.5, Color(0.96, 0.65, 0.18))
	if _has_waypoint:
		var wp2 := c + (Vector2(_waypoint.x, _waypoint.z) - _map_pan) * _map_zoom
		_full_canvas.draw_circle(wp2, 7.5, Color(0.20, 0.90, 1.0))
	if _vehicle != null and is_instance_valid(_vehicle):
		var vp := c + (Vector2(_vehicle.global_position.x, _vehicle.global_position.z) - _map_pan) * _map_zoom
		_full_canvas.draw_circle(vp, 6.5, Color(0.20, 0.96, 0.42))
