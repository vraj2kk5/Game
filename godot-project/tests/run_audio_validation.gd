extends SceneTree
const Audio = preload("res://scripts/vehicles/VehicleAudioController.gd")
var failures := 0
var checks := 0

func _init() -> void:
	call_deferred("_run")

func _check(pass_check: bool, label: String) -> void:
	checks += 1
	if not pass_check:
		failures += 1
		printerr("FAIL: ", label)

func _rms(samples: PackedVector2Array) -> float:
	var energy := 0.0
	for sample in samples:
		energy += sample.x * sample.x
	return sqrt(energy / maxf(float(samples.size()), 1.0))

func _state(a: Node, rpm: float, throttle: float, speed: float, ignition := true, horn := false, shifted := false, indicator := false) -> void:
	a.set_vehicle_state(rpm, throttle, speed, 2, ignition, indicator, false, horn, shifted)

func _run() -> void:
	var def := VehicleDefinition.new()
	def.engine_cylinders = 4
	var a := Audio.new()
	a.definition = def
	_state(a, 850, 0, 0)
	var idle := a.render_frames(4096)
	_check(idle.size() == 4096 and _rms(idle) > 0.01, "Audible idle")
	_state(a, 4500, 0.9, 0)
	a.render_frames(4096)
	var rev := a.render_frames(4096)
	_check(_rms(rev) > _rms(idle) * 1.6, "Throttle raises engine level")
	_state(a, 4500, 0.9, 0, true, false, true)
	_check(_rms(a.render_frames(512)) < _rms(rev) * 0.85, "Shift transient reduces powertrain volume")
	_state(a, 0, 0, 0, false)
	a.render_frames(4096)
	_check(_rms(a.render_frames(2048)) < 0.0001, "Ignition-off stationary silence")
	_state(a, 0, 0, 0, false, true)
	_check(_rms(a.render_frames(2048)) > 0.025, "Horn works with ignition off")
	_state(a, 0, 0, 0, false)
	a.render_frames(4096)
	_check(_rms(a.render_frames(2048)) < 0.0001, "Horn fades without stuck sound")
	_state(a, 0, 0, 25, false)
	a.render_frames(4096)
	_check(_rms(a.render_frames(4096)) > 0.003, "Rolling sound with engine off")
	a.set_surface_wetness(1.0)
	a.set_surface_and_skid(1, 1.0)
	var wet := a.render_frames(4096)
	_check(_rms(wet) > 0.02, "Gravel/wet/skid layers audible")
	var bounded := true
	for sample in wet:
		if not is_finite(sample.x) or absf(sample.x) > 0.92:
			bounded = false
	_check(bounded, "Samples finite and bounded")
	var b := Audio.new()
	var ev := VehicleDefinition.new()
	ev.electric_motor = true
	b.definition = ev
	_state(b, 0, 0, 0)
	_check(_rms(b.render_frames(4096)) < 0.0001, "EV parked and unloaded is quiet")
	_state(b, 5000, 0.8, 20)
	b.render_frames(4096)
	var motor := b.render_frames(4096)
	_check(_rms(motor) > 0.015, "EV motor under load")
	var initial_phase := b._motor_phase
	_state(b, 5000, 0.8, 20, true, true)
	b.render_frames(1024)
	var with_horn_phase := b._motor_phase
	var c := Audio.new()
	c.definition = ev
	_state(c, 0, 0, 0)
	c.render_frames(4096)
	_state(c, 5000, 0.8, 20)
	c.render_frames(4096)
	c.render_frames(4096)
	_check(absf(initial_phase - c._motor_phase) < 0.00001, "Deterministic audio-clock phase")
	c.render_frames(1024)
	_check(absf(with_horn_phase - c._motor_phase) < 0.00001, "Horn does not change EV motor phase")
	_check(b._shift_time >= 0.0 and b._startup_time >= 0.0, "Audio-clock envelopes bounded")
	a.free()
	b.free()
	c.free()
	print("AUDIO_VALIDATION: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
