extends SceneTree

const Powertrain = preload("res://scripts/vehicles/PowertrainMath.gd")
var failures: Array[String] = []
var count := 0

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	_check(is_zero_approx(Powertrain.coupled_rpm(0.0, 0.32, 10.0)), "Stationary shaft RPM")
	_check(is_equal_approx(Powertrain.coupled_rpm(-12.0, 0.32, 10.0), Powertrain.coupled_rpm(12.0, 0.32, 10.0)), "Reverse RPM magnitude")
	_check(is_equal_approx(Powertrain.coupled_rpm(10.0, 0.32, 20.0), Powertrain.coupled_rpm(10.0, 0.32, 10.0) * 2.0), "Final drive affects shaft RPM")
	var two := Powertrain.force_per_driven_wheel(300.0, 10.0, 0.9, 0.3, 2)
	var four := Powertrain.force_per_driven_wheel(300.0, 10.0, 0.9, 0.3, 4)
	_check(is_equal_approx(two, 4500.0), "Torque, ratio and radius conversion")
	_check(is_equal_approx(two * 2.0, four * 4.0), "AWD does not multiply available engine torque")
	_check(is_zero_approx(Powertrain.force_per_driven_wheel(300.0, 10.0, 0.9, 0.3, 0)), "No driven wheels")
	_check(is_equal_approx(Powertrain.rpm_limiter(4000.0, 6000.0), 1.0), "Unrestricted midrange")
	_check(Powertrain.rpm_limiter(5900.0, 6000.0) < 1.0 and Powertrain.rpm_limiter(5900.0, 6000.0) > 0.0, "Progressive limiter")
	_check(is_zero_approx(Powertrain.rpm_limiter(6500.0, 6000.0)), "No torque above redline")
	_check(is_equal_approx(Powertrain.drag_newtons(20.0, 0.3, 2.2), Powertrain.drag_newtons(10.0, 0.3, 2.2) * 4.0), "Quadratic drag")
	_check(is_equal_approx(Powertrain.abs_pressure_scale(1.0), 1.0), "ABS restores pressure")
	_check(Powertrain.abs_pressure_scale(0.2) < 0.75 and Powertrain.abs_pressure_scale(0.0) > 0.0, "ABS reduces but retains pressure")
	var boost := Powertrain.boost_response(0.0, 1.0, 0.6, 0.05, 0.7)
	_check(boost > 0.0 and boost < 0.2, "Turbo boost spools gradually")
	_check(Powertrain.boost_response(boost, 0.0, 0.6, 0.025, 0.7) < boost, "Turbo boost decays off throttle")
	_check(is_zero_approx(Powertrain.coast_force_newtons(50.0, 8.0, 0.0, 0.32, 0.9)), "No engine braking at rest")
	_check(Powertrain.coast_force_newtons(50.0, 8.0, 10.0, 0.32, 0.9) > Powertrain.coast_force_newtons(50.0, 4.0, 10.0, 0.32, 0.9), "Lower gear increases engine braking")
	_check(is_equal_approx(Powertrain.regenerated_kwh(1000.0, 10.0, 360.0, 0.8, 100.0, 10.0), 0.8), "Recovery uses mechanical work and efficiency")
	_check(is_equal_approx(Powertrain.regenerated_kwh(10000.0, 20.0, 360.0, 1.0, 20.0, 10.0), 2.0), "Recovery obeys charge-power cap")
	_check(is_zero_approx(Powertrain.regenerated_kwh(1000.0, 10.0, 60.0, 0.8, 100.0, 0.0)), "Full battery cannot recover energy")
	_check(is_zero_approx(Powertrain.regenerated_kwh(1000.0, 0.0, 60.0, 0.8, 100.0, 10.0)), "No recovery at rest")
	_check(is_equal_approx(Powertrain.battery_draw_kwh(8000.0, 360.0, 0.8, 0.0), 1.0), "EV input work accounts for losses")
	if failures.is_empty():
		print("POWERTRAIN_VALIDATION_PASS: %d checks" % count)
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)

func _check(condition: bool, label: String) -> void:
	count += 1
	if not condition:
		failures.append(label)
