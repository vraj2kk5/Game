class_name ShowroomStage
extends SubViewportContainer

const Geometry = preload("res://scripts/vehicles/VehicleGeometry.gd")
const VehicleAudioControllerScript = preload("res://scripts/vehicles/VehicleAudioController.gd")

var _viewport: SubViewport
var _stage_root: Node3D
var _camera: Camera3D
var _preview_root: Node3D
var _preview_instance: Node3D
var _active_def: VehicleDefinition
var _legacy_model_rotated := false
var _yaw := -0.62
var _pitch := 0.22
var _distance := 5.4
var _target := Vector3(0.0, 0.72, 0.0)
var _cockpit_mode := false
var _dragging := false
var _doors_open := false
var _door_left: Node3D
var _door_right: Node3D
var _hood: Node3D
var _trunk: Node3D
var _audio_preview: Node
var _sound_preview_time := 0.0
var _plate_label: Label3D

func _ready() -> void:
	stretch = true
	custom_minimum_size = Vector2(540, 380)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.size = Vector2i(640, 440)
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	_viewport.msaa_3d = Viewport.MSAA_2X
	add_child(_viewport)

	_stage_root = Node3D.new()
	_viewport.add_child(_stage_root)

	# Studio Environment with subtle automotive gradient reflections
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var studio_sky := Sky.new()
	var studio_mat := ProceduralSkyMaterial.new()
	studio_mat.sky_top_color = Color(0.05, 0.08, 0.12)
	studio_mat.sky_horizon_color = Color(0.12, 0.17, 0.23)
	studio_mat.ground_bottom_color = Color(0.04, 0.05, 0.07)
	studio_mat.ground_horizon_color = Color(0.10, 0.14, 0.19)
	studio_sky.sky_material = studio_mat
	env.sky = studio_sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.92
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.environment = env
	_stage_root.add_child(we)

	# Three-point studio lighting
	var key := DirectionalLight3D.new()
	key.light_energy = 1.95
	key.light_color = Color(1.0, 0.97, 0.92)
	key.rotation_degrees = Vector3(-38, 36, 0)
	key.shadow_enabled = true
	_stage_root.add_child(key)

	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.72
	fill.light_color = Color(0.75, 0.86, 1.0)
	fill.rotation_degrees = Vector3(-24, -125, 0)
	_stage_root.add_child(fill)

	var rim := SpotLight3D.new()
	rim.light_energy = 3.2
	rim.light_color = Color(0.45, 0.78, 1.0)
	rim.spot_range = 16.0
	rim.spot_angle = 52.0
	_stage_root.add_child(rim)
	rim.look_at_from_position(Vector3(-3.8, 3.2, -3.5), Vector3.ZERO, Vector3.UP)

	# Turntable Pedestal
	var ped := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 3.2
	cyl.bottom_radius = 3.4
	cyl.height = 0.16
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.11, 0.13, 0.16)
	pmat.metallic = 0.45
	pmat.roughness = 0.24
	cyl.material = pmat
	ped.mesh = cyl
	ped.position = Vector3(0.0, -0.08, 0.0)
	_stage_root.add_child(ped)

	var ring := MeshInstance3D.new()
	var torus := CylinderMesh.new()
	torus.top_radius = 3.26
	torus.bottom_radius = 3.28
	torus.height = 0.06
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.24, 0.80, 0.92)
	rmat.emission_enabled = true
	rmat.emission = Color(0.24, 0.80, 0.92)
	rmat.emission_energy_multiplier = 1.4
	torus.material = rmat
	ring.mesh = torus
	ring.position = Vector3(0.0, -0.045, 0.0)
	_stage_root.add_child(ring)

	_preview_root = Node3D.new()
	_stage_root.add_child(_preview_root)

	_camera = Camera3D.new()
	_camera.fov = 50.0
	_camera.h_offset = -0.85
	_camera.current = true
	_stage_root.add_child(_camera)
	_update_camera()

func set_vehicle(def: VehicleDefinition, customization: Dictionary = {}) -> void:
	_active_def = def
	_sound_preview_time = 0.0
	if _audio_preview != null and is_instance_valid(_audio_preview):
		_audio_preview.queue_free()
	_audio_preview = null
	if _plate_label != null and is_instance_valid(_plate_label):
		_plate_label.queue_free()
	_plate_label = null
	if _preview_instance != null and is_instance_valid(_preview_instance):
		_preview_instance.queue_free()
	_preview_instance = null
	_door_left = null
	_door_right = null
	_hood = null
	_trunk = null
	if def == null or def.exterior_scene == null:
		return
	_preview_instance = def.exterior_scene.instantiate() as Node3D
	if _preview_instance == null:
		return
	_preview_root.add_child(_preview_instance)
	_legacy_model_rotated = Geometry.normalize_forward(_preview_instance, def.model_prefix)
	_hide_lod_duplicates(_preview_instance)
	_door_left = _find_node(_preview_instance, String(def.model_prefix) + "_door_left")
	_door_right = _find_node(_preview_instance, String(def.model_prefix) + "_door_right")
	_hood = _find_node(_preview_instance, String(def.model_prefix) + "_hood")
	_trunk = _find_node(_preview_instance, String(def.model_prefix) + "_trunk")

	_plate_label = Label3D.new()
	_plate_label.font_size = 24
	_plate_label.pixel_size = 0.0045
	_plate_label.modulate = Color(0.95, 0.96, 0.98)
	_plate_label.outline_modulate = Color(0.05, 0.06, 0.08)
	_plate_label.outline_size = 8
	_plate_label.position = Vector3(0.0, maxf(def.dimensions_m.y * 0.30, 0.38), def.dimensions_m.z * 0.495)
	_preview_root.add_child(_plate_label)

	_audio_preview = VehicleAudioControllerScript.new()
	_stage_root.add_child(_audio_preview)
	_audio_preview.configure(def)
	_audio_preview.set_cabin_mode(true)
	_audio_preview.set_vehicle_state(def.engine_idle_rpm, 0.0, 0.0, 1, false, false, false, false, false)

	apply_customization_preview(customization)
	if _cockpit_mode:
		set_preset("cockpit")
	else:
		_update_camera()

func play_sound_preview() -> void:
	if _audio_preview == null or _active_def == null:
		return
	_sound_preview_time = 1.65

func apply_customization_preview(data: Dictionary) -> void:
	if _preview_instance == null or _active_def == null:
		return
	var paint_col := Color(float(data.get("paint_r", 0.88)), float(data.get("paint_g", 0.42)), float(data.get("paint_b", 0.12))) if bool(data.get("paint_custom", false)) else Color(-1, 0, 0)
	var metallic := float(data.get("metallic", 0.35))
	var roughness := float(data.get("roughness", 0.22))
	var clearcoat := float(data.get("clearcoat", 0.88))
	var wheel_col := Color(float(data.get("wheel_r", 0.82)), float(data.get("wheel_g", 0.84)), float(data.get("wheel_b", 0.86))) if bool(data.get("wheel_custom", false)) else Color(-1, 0, 0)
	var int_col := Color(float(data.get("interior_r", 0.75)), float(data.get("interior_g", 0.72)), float(data.get("interior_b", 0.68))) if bool(data.get("interior_custom", false)) else Color(-1, 0, 0)
	var cal_col := Color(float(data.get("caliper_r", 0.85)), float(data.get("caliper_g", 0.14)), float(data.get("caliper_b", 0.12))) if bool(data.get("caliper_custom", false)) else Color(-1, 0, 0)
	var tint_alpha := clampf(float(data.get("window_tint", 0.22)), 0.14, 0.82)
	var tint_shade := clampf(0.75 - (tint_alpha - 0.22) * 0.85, 0.12, 0.80)
	_preview_instance.position.y = clampf(float(data.get("ride_height_offset", 0.0)), -0.04, 0.06)
	if _plate_label != null:
		_plate_label.text = String(data.get("license_plate", "MH 12 AX 2026"))

	var stack: Array[Node] = [_preview_instance]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null:
				for s in range(mi.mesh.get_surface_count()):
					var m := mi.get_active_material(s) as StandardMaterial3D
					if m == null:
						continue
					var nm := m.resource_name.to_lower()
					if _active_def.customizable_material_slots.has(m.resource_name):
						var p := m.duplicate() as StandardMaterial3D
						if paint_col.r >= 0.0:
							p.albedo_color = paint_col
						p.metallic = metallic
						p.roughness = roughness
						p.clearcoat_enabled = clearcoat > 0.05
						p.clearcoat = clearcoat
						mi.set_surface_override_material(s, p)
					elif "glass" in nm or "window" in nm or "windshield" in nm:
						var g := m.duplicate() as StandardMaterial3D
						g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
						g.albedo_color = Color(tint_shade * 0.88, tint_shade * 0.96, tint_shade, tint_alpha)
						g.roughness = 0.08
						mi.set_surface_override_material(s, g)
					elif wheel_col.r >= 0.0 and ("alloy" in nm or "steel" in nm or "wheel" in nm) and not "paint" in nm:
						var w := m.duplicate() as StandardMaterial3D
						w.albedo_color = wheel_col
						w.metallic = 0.88
						w.roughness = 0.22
						mi.set_surface_override_material(s, w)
					elif cal_col.r >= 0.0 and "caliper" in nm:
						var cp := m.duplicate() as StandardMaterial3D
						cp.albedo_color = cal_col
						cp.metallic = 0.45
						cp.roughness = 0.32
						mi.set_surface_override_material(s, cp)
					elif int_col.r >= 0.0 and ("seat" in nm or "interior" in nm):
						var it := m.duplicate() as StandardMaterial3D
						it.albedo_color = int_col
						mi.set_surface_override_material(s, it)
		for child in n.get_children():
			stack.append(child)

func set_preset(preset_name: String) -> void:
	_cockpit_mode = preset_name == "cockpit"
	match preset_name:
		"studio":
			_yaw = -0.62
			_pitch = 0.22
			_distance = 5.4
			_target = Vector3(0.0, 0.72, 0.0)
		"front":
			_yaw = 0.0
			_pitch = 0.14
			_distance = 5.0
			_target = Vector3(0.0, 0.72, 0.0)
		"rear":
			_yaw = PI
			_pitch = 0.16
			_distance = 5.0
			_target = Vector3(0.0, 0.72, 0.0)
		"side":
			_yaw = -PI * 0.5
			_pitch = 0.12
			_distance = 5.4
			_target = Vector3(0.0, 0.72, 0.0)
		"cockpit":
			if _active_def != null:
				_camera.h_offset = 0.0
				_camera.position = Geometry.driver_eye(_active_def, _legacy_model_rotated) + Vector3.UP * _preview_instance.position.y
				_camera.rotation = Vector3(-0.08, 0.0, 0.0)
			return
	_camera.h_offset = -0.85
	_update_camera()

func set_doors_open(open: bool) -> void:
	_doors_open = open
	if _door_left != null:
		_door_left.rotation.y = deg_to_rad(-55.0 if open else 0.0)
	if _door_right != null:
		_door_right.rotation.y = deg_to_rad(55.0 if open else 0.0)
	if _hood != null:
		_hood.rotation.x = deg_to_rad(44.0 if open else 0.0)
	if _trunk != null:
		_trunk.rotation.x = deg_to_rad(-48.0 if open else 0.0)

func zoom_by(delta_dist: float) -> void:
	_distance = clampf(_distance + delta_dist, 2.8, 9.0)
	_cockpit_mode = false
	_update_camera()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_by(-0.35)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_by(0.35)
	elif event is InputEventMouseMotion and _dragging:
		_cockpit_mode = false
		var mm := event as InputEventMouseMotion
		_yaw -= mm.relative.x * 0.01
		_pitch = clampf(_pitch + mm.relative.y * 0.008, -0.05, 0.85)
		_update_camera()

func _process(delta: float) -> void:
	if visible and not _cockpit_mode and not _dragging and _preview_root != null:
		_yaw += delta * 0.16
		_update_camera()
	if _audio_preview != null and _active_def != null:
		if _sound_preview_time > 0.0:
			_sound_preview_time = maxf(_sound_preview_time - delta, 0.0)
			var norm := 1.0 - (_sound_preview_time / 1.65)
			var rev_frac := sin(norm * PI)
			var target_rpm := lerpf(_active_def.engine_idle_rpm, _active_def.engine_redline_rpm * 0.88, rev_frac)
			_audio_preview.set_vehicle_state(target_rpm, 0.85 if norm < 0.72 else 0.1, rev_frac * 28.0 if _active_def.electric_motor else 0.0, 1, true, false, false, false, false)
		else:
			_audio_preview.set_vehicle_state(_active_def.engine_idle_rpm, 0.0, 0.0, 1, false, false, false, false, false)

func _update_camera() -> void:
	if _camera == null or _cockpit_mode or not _camera.is_inside_tree():
		return
	var offset := Vector3(
		sin(_yaw) * cos(_pitch) * _distance,
		sin(_pitch) * _distance,
		-cos(_yaw) * cos(_pitch) * _distance
	)
	_camera.look_at_from_position(_target + offset, _target, Vector3.UP)

func _hide_lod_duplicates(root_node: Node) -> void:
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var nm := String(n.name)
		if nm.ends_with("_L1") or nm.ends_with("_L2") or nm.ends_with("_L3"):
			if n is Node3D:
				(n as Node3D).visible = false
				continue
		for c in n.get_children():
			stack.append(c)

func _find_node(root_node: Node, nm: String) -> Node3D:
	if root_node.name == nm and root_node is Node3D:
		return root_node as Node3D
	for c in root_node.get_children():
		var f := _find_node(c, nm)
		if f != null:
			return f
	return null
