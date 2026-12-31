extends Node3D

var vehicle: VehicleBody3D
var chase: Camera3D
var cockpit: Camera3D
var mode := "chase"

func bind(target: VehicleBody3D) -> void:
	vehicle = target
	chase = Camera3D.new()
	chase.current = true
	chase.fov = 65.0
	add_child(chase)
	var initial_forward := -vehicle.global_transform.basis.z
	initial_forward.y = 0.0
	initial_forward = initial_forward.normalized()
	chase.global_position = vehicle.global_position - initial_forward * 7.5 + Vector3.UP * 3.2
	chase.look_at(vehicle.global_position + Vector3(0.0, 0.7, 0.0), Vector3.UP)

	cockpit = Camera3D.new()
	cockpit.position = Vector3(-0.35, 1.05, -0.25)
	cockpit.fov = 68.0
	vehicle.add_child(cockpit)

func set_mode(next_mode: String) -> void:
	mode = next_mode
	chase.current = mode == "chase"
	cockpit.current = mode == "cockpit"

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("camera_next"):
		set_mode("cockpit" if mode == "chase" else "chase")

func _process(delta: float) -> void:
	if vehicle == null or mode != "chase":
		return
	var forward := -vehicle.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var desired := vehicle.global_position - forward * 7.5
	desired.y = vehicle.global_position.y + 3.2
	chase.global_position = chase.global_position.lerp(desired, 1.0 - exp(-5.0 * delta))
	chase.look_at(vehicle.global_position + Vector3(0, 0.7, 0), Vector3.UP)

