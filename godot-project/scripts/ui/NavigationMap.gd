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
var _network := preload("res://scripts/world/RoadNetwork.gd").new()
var _route_distance := 0.0
var _route_destination := Vector3.ZERO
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
	for old_name in ["South Roundabout", "North Roundabout"]:
		if _discovered.has(old_name):
			_discovered[old_name.replace("Roundabout", "Connector Junction")] = _discovered[old_name]
			_discovered.erase(old_name)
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
	if _world == null or _world.route == null:
		return
	var curves: Array[Curve3D] = [_world.route]
	curves.append_array(_world.auxiliary_routes)
	for ex in _world.expansion_routes:
		curves.append(ex["curve"] as Curve3D)
	var junctions: Array[Dictionary] = []
	if _world.auxiliary_routes.size() >= 2:
		junctions = [{"a": 0, "b": 1, "station": 1100.0}, {"a": 0, "b": 2, "station": 2920.0}]
	_network.build(curves, junctions)

func _recompute_route_now() -> void:
	_active_path_world = PackedVector2Array()
	_route_distance = 0.0
	if not _has_waypoint or not is_instance_valid(_vehicle):
		return
	var path := _network.find_route(_vehicle.global_position, _waypoint, _waypoint_label == "Custom Pin")
	if path.is_empty():
		return
	_route_destination = path[-1]
	_route_distance = _network.distance_m(path)
	for point in path:
		_active_path_world.append(Vector2(point.x, point.z))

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
	if _active_path_world.is_empty():
		_route_hint_label.text = "No connected road route to %s" % _waypoint_label
		return
	var ppos := Vector2(_vehicle.global_position.x, _vehicle.global_position.z)
	var dist_m := _route_distance
	if _vehicle.global_position.distance_to(_route_destination) < 12.0 and dist_m < 18.0:
		var off_road := _waypoint_label != "Custom Pin" and _waypoint.distance_to(_route_destination) > 12.0
		_route_hint_label.text = ("Road access near %s" if off_road else "Arrived at %s!") % _waypoint_label
		return
	var steer_target := _active_path_world[-1]
	for point in _active_path_world:
		if ppos.distance_to(point) > 15.0:
			steer_target = point
			break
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
	var driving_speed := (_vehicle as VehicleController).speed_mps() if _vehicle is VehicleController else 0.0
	var eta_s := int(dist_m / clampf(driving_speed, 8.0, 35.0))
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
