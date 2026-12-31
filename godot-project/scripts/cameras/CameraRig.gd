extends Node3D

const CAMERA_MODES := [&"chase", &"cockpit", &"bonnet", &"bumper", &"rear"]

var vehicle: VehicleController
var chase: Camera3D
var _cameras: Dictionary = {}
var _attached_cameras: Array[Camera3D] = []
var mode := "chase"
var _cockpit_yaw := 0.0
var _cockpit_pitch := 0.0
var _seat_offset := Vector3.ZERO
var _mouse_look_held := false
var _chase_fov := 65.0

func set_chase_fov(fov_deg: float) -> void:
	_chase_fov = clampf(fov_deg, 55.0, 95.0)
	if chase != null and is_instance_valid(chase):
		chase.fov = _chase_fov

func bind(target: VehicleController) -> void:
	_clear_cameras()
	vehicle = target
	if vehicle == null:
		return
	chase = Camera3D.new()
	chase.name = "ChaseCamera"
	chase.current = true
	chase.fov = _chase_fov
	add_child(chase)
	var chase_anchor := vehicle.get_camera_anchor(&"chase")
	if chase_anchor != null:
		chase.global_position = chase_anchor.global_position
		chase.look_at(vehicle.global_position + Vector3.UP * vehicle.definition.dimensions_m.y * 0.55, Vector3.UP)
	_cameras[&"chase"] = chase
	_add_attached_camera(&"cockpit", &"cockpit", "CockpitCamera", 68.0)
	_add_attached_camera(&"bonnet", &"bonnet", "BonnetCamera", 70.0)
	_add_attached_camera(&"bumper", &"bumper", "BumperCamera", 72.0)
	var rear := _add_attached_camera(&"rear", &"rear", "RearCamera", 70.0)
	if rear != null:
		rear.rotation.y = PI
	set_mode(mode if CAMERA_MODES.has(StringName(mode)) else "chase")

func _clear_cameras() -> void:
	if chase != null and is_instance_valid(chase):
		chase.queue_free()
	chase = null
	for cam in _attached_cameras:
		if cam != null and is_instance_valid(cam):
			cam.queue_free()
	_attached_cameras.clear()
	_cameras.clear()

func _add_attached_camera(anchor_name: StringName, mode_name: StringName, camera_name: String, camera_fov: float) -> Camera3D:
	var anchor := vehicle.get_camera_anchor(anchor_name)
	if anchor == null:
		push_error("Vehicle is missing its camera anchor: " + String(anchor_name))
		return null
	var camera := Camera3D.new()
	camera.name = camera_name
	camera.fov = camera_fov
	anchor.add_child(camera)
	_cameras[mode_name] = camera
	_attached_cameras.append(camera)
	return camera

func set_mode(next_mode: String) -> void:
	if not CAMERA_MODES.has(StringName(next_mode)):
		push_error("Unsupported vehicle camera mode: " + next_mode)
		return
	mode = next_mode
	if mode == "chase" and vehicle != null and chase != null:
		var chase_anchor := vehicle.get_camera_anchor(&"chase")
		if chase_anchor != null:
			chase.global_position = chase_anchor.global_position
			var look_target := vehicle.global_position + Vector3.UP * vehicle.definition.dimensions_m.y * 0.55
			chase.look_at(look_target, Vector3.UP)
	for camera_mode in _cameras:
		var cam := _cameras[camera_mode] as Camera3D
		if cam != null and is_instance_valid(cam):
			cam.current = String(camera_mode) == mode
	if vehicle != null:
		vehicle.set_cabin_audio_mode(mode == "cockpit")

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_mouse_look_held = event.pressed
	elif event is InputEventMouseMotion and _mouse_look_held and mode == "cockpit":
		_cockpit_yaw = clampf(_cockpit_yaw - event.relative.x * 0.004, deg_to_rad(-75.0), deg_to_rad(75.0))
		_cockpit_pitch = clampf(_cockpit_pitch - event.relative.y * 0.004, deg_to_rad(-35.0), deg_to_rad(35.0))
	elif event is InputEventKey and event.pressed and not event.echo and mode == "cockpit":
		if event.keycode == KEY_BRACKETLEFT:
			_seat_offset.z = clampf(_seat_offset.z - 0.03, -0.18, 0.18)
		elif event.keycode == KEY_BRACKETRIGHT:
			_seat_offset.z = clampf(_seat_offset.z + 0.03, -0.18, 0.18)
		elif event.keycode == KEY_PAGEUP:
			_seat_offset.y = clampf(_seat_offset.y + 0.025, -0.1, 0.12)
		elif event.keycode == KEY_PAGEDOWN:
			_seat_offset.y = clampf(_seat_offset.y - 0.025, -0.1, 0.12)
		elif event.keycode == KEY_HOME:
			_cockpit_yaw = 0.0
			_cockpit_pitch = 0.0
			_seat_offset = Vector3.ZERO
	if event.is_action_pressed("camera_next"):
		var next_index := (CAMERA_MODES.find(StringName(mode)) + 1) % CAMERA_MODES.size()
		set_mode(String(CAMERA_MODES[next_index]))

func _process(delta: float) -> void:
	if vehicle == null or not is_instance_valid(vehicle) or vehicle.definition == null:
		return
	if mode == "cockpit":
		# Support controller right-stick cockpit look
		var rx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
		var ry := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
		if absf(rx) > 0.18:
			_cockpit_yaw = clampf(_cockpit_yaw - rx * delta * 1.8, deg_to_rad(-75.0), deg_to_rad(75.0))
		if absf(ry) > 0.18:
			_cockpit_pitch = clampf(_cockpit_pitch - ry * delta * 1.4, deg_to_rad(-35.0), deg_to_rad(35.0))
		var cockpit_cam := _cameras.get(&"cockpit") as Camera3D
		if cockpit_cam != null and is_instance_valid(cockpit_cam):
			cockpit_cam.position = _seat_offset
			cockpit_cam.rotation = Vector3(_cockpit_pitch, _cockpit_yaw, 0.0)
		return
	if mode != "chase" or chase == null or not is_instance_valid(chase):
		return
	var chase_anchor := vehicle.get_camera_anchor(&"chase")
	if chase_anchor == null:
		return
	var desired := chase_anchor.global_position
	var look_target := vehicle.global_position + Vector3.UP * vehicle.definition.dimensions_m.y * 0.55
	var query := PhysicsRayQueryParameters3D.create(look_target, desired)
	query.exclude = [vehicle.get_rid()]
	var obstruction := vehicle.get_world_3d().direct_space_state.intersect_ray(query)
	if not obstruction.is_empty():
		desired = obstruction.position + obstruction.normal * 0.25
	chase.global_position = chase.global_position.lerp(desired, 1.0 - exp(-5.0 * delta))
	chase.look_at(look_target, Vector3.UP)
