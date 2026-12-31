extends Resource
class_name VehicleDefinition

enum Drivetrain {
	FRONT_WHEEL_DRIVE,
	REAR_WHEEL_DRIVE,
	ALL_WHEEL_DRIVE,
}

@export_group("Identity")
@export var identifier: StringName
@export var display_name: String
@export var exterior_scene: PackedScene
@export var interior_scene: PackedScene
@export var model_prefix: StringName
@export var dimensions_m := Vector3(1.9, 1.4, 4.2)
@export var right_hand_drive := false

@export_group("Chassis")
@export var mass_kg := 1450.0
@export var wheelbase_m := 2.5
@export var track_width_m := 1.55
@export var wheel_radius_m := 0.34
@export var drivetrain := Drivetrain.REAR_WHEEL_DRIVE
@export var suspension_stiffness := 34.0
@export var suspension_travel_m := 0.19
@export var damping_compression := 0.36
@export var damping_relaxation := 0.52
@export var tire_friction_slip := 1.35
@export var wet_grip_multiplier := 0.68
@export var service_brake_force := 36.0
@export var handbrake_force := 46.0
@export var maximum_steer_angle := 0.48
@export var steering_at_speed := 0.14
@export var steering_response := 2.0
@export var rolling_resistance := 0.015
@export var drag_coefficient := 0.32
@export var frontal_area_m2 := 2.15

@export_group("Powertrain")
@export var engine_idle_rpm := 850.0
@export var engine_redline_rpm := 7200.0
@export var peak_torque_nm := 320.0
@export var forward_gear_ratios := PackedFloat32Array([3.4, 2.1, 1.45, 1.0, 0.82])
@export var reverse_gear_ratio := 3.1
@export var final_drive_ratio := 3.6
@export var drivetrain_efficiency := 0.88
@export var torque_curve: Curve
@export var automatic_transmission := true
@export var manual_transmission_available := true
## Fraction of nominal peak torque available before turbo spool (1 = naturally aspirated).
@export_range(0.4, 1.0) var off_boost_torque_fraction := 1.0
@export_range(0.05, 3.0) var turbo_spool_seconds := 0.65
## Approximate closed-throttle crankshaft drag, as fraction of peak torque.
@export_range(0.0, 0.3) var engine_braking_fraction := 0.07
@export_group("Battery and energy recovery")
@export_range(10.0, 150.0) var battery_capacity_kwh := 60.0
@export_range(0.0, 250.0) var regenerative_power_kw := 60.0
@export_range(0.0, 1.0) var regenerative_efficiency := 0.72
@export_range(0.1, 1.0) var electric_system_efficiency := 0.88

@export_group("Cockpit and animation")
@export var driver_eye_position := Vector3(-0.38, 1.2, 0.4)
@export var steering_node_suffix: StringName = &"steering"
@export var steering_axis := Vector3.UP
@export var steering_turns_lock_to_lock := 3.5
@export var speed_needle_suffix: StringName = &"needle.speed"
@export var needle_axis := Vector3.UP
@export var speedometer_max_kmh := 200.0
@export var interior_node_suffix: StringName = &"interior"
@export var engine_cylinders := 6
@export var electric_motor := false
@export var engine_audio_frequency_scale := 1.0
@export var customizable_material_slots := PackedStringArray()
