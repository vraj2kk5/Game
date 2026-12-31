extends RefCounted
## Pure, unit-explicit helpers shared by the vehicle controller and regression tests.

static func coupled_rpm(speed_mps: float, radius_m: float, total_ratio: float) -> float:
	return absf(speed_mps) * 60.0 * absf(total_ratio) / (TAU * maxf(radius_m, 0.01))

static func force_per_driven_wheel(torque_nm: float, total_ratio: float, efficiency: float, radius_m: float, driven_wheels: int) -> float:
	if driven_wheels <= 0:
		return 0.0
	return maxf(torque_nm, 0.0) * absf(total_ratio) * clampf(efficiency, 0.0, 1.0) / (maxf(radius_m, 0.01) * float(driven_wheels))

static func rpm_limiter(rpm: float, redline: float) -> float:
	# Smooth torque roll-off before a hard zero at the speed limit.
	return 1.0 - smoothstep(0.96, 1.0, maxf(rpm, 0.0) / maxf(redline, 1.0))

static func drag_newtons(speed_mps: float, drag_coefficient: float, area_m2: float) -> float:
	return 0.5 * 1.225 * maxf(drag_coefficient, 0.0) * maxf(area_m2, 0.0) * speed_mps * speed_mps

static func abs_pressure_scale(skid: float) -> float:
	# Godot's skidinfo is a friction saturation proxy, not wheel slip ratio.
	# Keep minimum pressure and restore full pressure when grip recovers.
	return lerpf(0.55, 1.0, smoothstep(0.15, 0.65, clampf(skid, 0.0, 1.0)))

static func boost_response(previous: float, throttle: float, rpm_fraction: float, delta: float, spool_seconds: float) -> float:
	var target := clampf(throttle, 0.0, 1.0) * smoothstep(0.12, 0.45, rpm_fraction)
	return move_toward(previous, target, maxf(delta, 0.0) / maxf(spool_seconds, 0.05))

static func coast_force_newtons(torque_nm: float, total_ratio: float, speed_mps: float, radius_m: float, efficiency: float) -> float:
	# Fade to zero at rest. This prevents reverse impulses and idle creep.
	return force_per_driven_wheel(torque_nm, total_ratio, efficiency, radius_m, 1) * smoothstep(0.0, 2.0, absf(speed_mps))

static func regenerated_kwh(force_newtons: float, speed_mps: float, delta: float, efficiency: float, max_charge_kw: float, headroom_kwh: float) -> float:
	var mechanical_watts := maxf(force_newtons, 0.0) * absf(speed_mps)
	var charge_watts := minf(mechanical_watts * clampf(efficiency, 0.0, 1.0), maxf(max_charge_kw, 0.0) * 1000.0)
	return minf(charge_watts * maxf(delta, 0.0) / 3600000.0, maxf(headroom_kwh, 0.0))

static func battery_draw_kwh(mechanical_watts: float, delta: float, efficiency: float, accessory_watts: float) -> float:
	var input_watts := maxf(mechanical_watts, 0.0) / clampf(efficiency, 0.1, 1.0) + maxf(accessory_watts, 0.0)
	return input_watts * maxf(delta, 0.0) / 3600000.0
