extends Node

const SAMPLE_RATE := 22050.0
const HARMONIC_WEIGHTS := [1.0, 0.366, 0.203, 0.134, 0.097]

var definition: VehicleDefinition
var _playback: AudioStreamGeneratorPlayback
var _engine_phase := 0.0
var _crank_phase := 0.0
var _horn_phase := 0.0
var _horn_high_phase := 0.0
var _road_high_phase := 0.0
var _road_low_phase := 0.0
var _skid_high_phase := 0.0
var _smoothed_rpm := 850.0
var _smoothed_throttle := 0.0
var _smoothed_speed := 0.0
var _ignition_gain := 1.0
var _horn_gain := 0.0
var _indicator_gain := 0.0
var _road_noise_low := 0.0
var _turbo_load := 0.0
var _tick_on := false
var _tick_age := 0.1
var _rolling_phase := 0.0
var _motor_phase := 0.0
var _turbo_phase := 0.0
var _skid_phase := 0.0
var _indicator_click_phase := 0.0
var _indicator_time := 0.0
var _shift_time := 0.0
var _startup_time := 0.0
var _engine_rpm := 850.0
var _throttle := 0.0
var _speed_mps := 0.0
var _gear := 1
var _ignition_on := true
var _prev_ignition := true
var _indicator_active := false
var _reversing := false
var _horn_pressed := false
var _cabin_mode := false
var _wetness := 0.0
var _surface_type := 0 # 0=Asphalt, 1=Gravel, 2=Grass
var _skid_amount := 0.0
var _filtered_sample := 0.0
var _noise_seed := 1337
var _volume_db := -7.0
var _player: AudioStreamPlayer3D

func configure(vehicle_definition: VehicleDefinition) -> void:
	definition = vehicle_definition
	_prev_ignition = _ignition_on
	_smoothed_rpm = maxf(vehicle_definition.engine_idle_rpm, 1.0)
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = SAMPLE_RATE
	stream.buffer_length = 0.16
	_player = AudioStreamPlayer3D.new()
	_player.name = "ProceduralVehicleAudio"
	_player.stream = stream
	_player.volume_db = _volume_db
	_player.unit_size = 18.0
	_player.max_distance = 160.0
	_player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED if _cabin_mode else AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(_player)
	if DisplayServer.get_name() == "headless":
		return
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback

func _exit_tree() -> void:
	if _player != null:
		_player.stop()
	_playback = null

func set_volume_db(db: float) -> void:
	_volume_db = clampf(db, -36.0, 3.0)
	if _player != null and is_instance_valid(_player):
		_player.volume_db = _volume_db

func set_surface_wetness(wetness: float) -> void:
	_wetness = clampf(wetness, 0.0, 1.0)

func set_surface_and_skid(surface_type: int, skid_amount: float) -> void:
	_surface_type = clampi(surface_type, 0, 2)
	_skid_amount = clampf(skid_amount, 0.0, 1.0)

func set_vehicle_state(
	engine_rpm: float,
	throttle: float,
	speed_mps: float,
	gear: int,
	ignition_on: bool,
	indicator_active: bool,
	reversing: bool,
	horn_pressed: bool,
	gear_shifted: bool
) -> void:
	_engine_rpm = maxf(engine_rpm, 0.0)
	_throttle = clampf(throttle, 0.0, 1.0)
	_speed_mps = maxf(speed_mps, 0.0)
	_gear = gear
	if ignition_on and not _prev_ignition:
		_startup_time = 0.42
	_prev_ignition = ignition_on
	_ignition_on = ignition_on
	if indicator_active and not _indicator_active:
		_indicator_time = 0.0
		_tick_on = false
	_indicator_active = indicator_active
	_reversing = reversing
	_horn_pressed = horn_pressed
	if gear_shifted:
		_shift_time = 0.18

func set_cabin_mode(enabled: bool) -> void:
	_cabin_mode = enabled
	if _player != null and is_instance_valid(_player):
		_player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED if enabled else AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE

func _next_white_noise() -> float:
	_noise_seed = (_noise_seed * 1664525 + 1013904223) & 0x7fffffff
	return float(_noise_seed) / 1073741824.0 - 1.0

func _process(_delta: float) -> void:
	if definition == null or _playback == null:
		return
	var frames_available := _playback.get_frames_available()
	if frames_available <= 0:
		return
	_playback.push_buffer(render_frames(frames_available))

# Audio-clock envelopes and oscillator phases are independent of render FPS.
# Kept separate from playback so the exact synth can be exercised headlessly.
func render_frames(frame_count: int) -> PackedVector2Array:
	var samples := PackedVector2Array()
	if definition == null or frame_count <= 0:
		return samples
	samples.resize(frame_count)
	var dt := 1.0 / SAMPLE_RATE
	for frame in range(frame_count):
		_smoothed_rpm = lerpf(_smoothed_rpm, _engine_rpm, 0.0035)
		_smoothed_throttle = lerpf(_smoothed_throttle, _throttle, 0.0025)
		_smoothed_speed = lerpf(_smoothed_speed, _speed_mps, 0.0025)
		_ignition_gain = move_toward(_ignition_gain, 1.0 if _ignition_on else 0.0, dt * 18.0)
		_horn_gain = move_toward(_horn_gain, 1.0 if _horn_pressed else 0.0, dt * 30.0)
		_indicator_gain = move_toward(_indicator_gain, 1.0 if _indicator_active else 0.0, dt * 45.0)
		_shift_time = maxf(_shift_time - dt, 0.0)
		_startup_time = maxf(_startup_time - dt, 0.0)
		_indicator_time = fposmod(_indicator_time + dt, 0.9)
		var active_tick := _indicator_time < 0.04 or (_indicator_time >= 0.45 and _indicator_time < 0.49)
		if active_tick and not _tick_on and _indicator_active:
			_tick_age = 0.0
		_tick_on = active_tick
		_tick_age += dt
		var is_turbo := definition.off_boost_torque_fraction < 0.98
		var target_boost := _smoothed_throttle * clampf((_smoothed_rpm - 1300.0) / 3000.0, 0.0, 1.0) if is_turbo and _ignition_on else 0.0
		_turbo_load = move_toward(_turbo_load, target_boost, dt / maxf(definition.turbo_spool_seconds, 0.05))
		var engine_frequency := _smoothed_rpm / 120.0 * float(maxi(definition.engine_cylinders, 1)) * clampf(definition.engine_audio_frequency_scale, 0.6, 1.5)
		var engine := _synthesize_engine(engine_frequency) * _ignition_gain
		var rolling := _synthesize_road_noise()
		var skid := _synthesize_tire_skid()
		var horn := (sin(_horn_phase) * 0.66 + sin(_horn_high_phase) * 0.34) * 0.13 * _horn_gain
		var click := _synthesize_indicator_click()
		if _shift_time > 0.0 and not definition.electric_motor:
			engine *= 1.0 - clampf(_shift_time / 0.18, 0.0, 1.0) * 0.48
		var sample := engine + rolling + skid
		# Low-pass external sounds inside the cabin, but leave the relay click audible.
		_filtered_sample = lerpf(_filtered_sample, sample + horn, 0.19)
		if _cabin_mode:
			sample = _filtered_sample * 0.86 + click
		else:
			sample += horn + click * 0.25
		# Soft limiting avoids hard clipping as layers combine.
		sample = tanh(sample * 1.1) * 0.91
		samples[frame] = Vector2(sample, sample)
		_advance_phases(engine_frequency, dt)
	return samples

func _synthesize_engine(firing_frequency: float) -> float:
	if definition.electric_motor:
		var load_gain := _smoothed_throttle * 0.040 + clampf(_smoothed_speed / 55.0, 0.0, 1.0) * 0.045
		return (sin(_motor_phase) * 0.70 + sin(_motor_phase * 2.0) * 0.24) * load_gain
	var amplitude := 0.075 + _smoothed_throttle * 0.19
	var harmonic_sum := 0.0
	# Only include harmonics comfortably below Nyquist, avoiding aliased
	# saw-wave buzz at high engine RPM.
	for h in range(1, 6):
		if firing_frequency * float(h) < SAMPLE_RATE * 0.43:
			harmonic_sum += sin(_engine_phase * float(h)) * HARMONIC_WEIGHTS[h - 1]
	var mechanical := sin(_crank_phase) * 0.18
	var turbo := sin(_turbo_phase) * _turbo_load * 0.032
	var starter := sin(_crank_phase * 2.0) * clampf(_startup_time / 0.42, 0.0, 1.0) * 0.065
	return (harmonic_sum * 0.68 + mechanical) * amplitude + turbo + starter

func _synthesize_road_noise() -> float:
	var speed_ratio := clampf(_smoothed_speed / 60.0, 0.0, 1.0)
	var white := _next_white_noise()
	_road_noise_low = lerpf(_road_noise_low, white, 0.11)
	var tire_noise := (sin(_rolling_phase) + sin(_road_high_phase) * 0.45) * speed_ratio * 0.016
	var wind_noise := white * speed_ratio * speed_ratio * 0.026
	var wet_spray := (white * 0.55 + _road_noise_low * 0.45) * speed_ratio * _wetness * 0.04
	var surface_rumble := 0.0
	if _surface_type == 1:
		surface_rumble = (_road_noise_low * 0.7 + white * 0.3) * speed_ratio * 0.085
	elif _surface_type == 2:
		surface_rumble = (_road_noise_low * 0.65 + sin(_road_low_phase) * 0.35) * speed_ratio * 0.065
	return tire_noise + wind_noise + wet_spray + surface_rumble

func _synthesize_tire_skid() -> float:
	if _skid_amount <= 0.05 or _smoothed_speed < 2.0:
		return 0.0
	var squeal := (sin(_skid_phase) * 0.65 + sin(_skid_high_phase) * 0.35) * (1.0 - _wetness * 0.55)
	return squeal * _skid_amount * 0.095

func _synthesize_indicator_click() -> float:
	if _tick_age >= 0.065:
		return 0.0
	var envelope := exp(-_tick_age * 85.0)
	return sin(_indicator_click_phase) * envelope * 0.06 * _indicator_gain

func _phase(phase: float, frequency: float, dt: float) -> float:
	return fposmod(phase + TAU * clampf(frequency, 0.0, SAMPLE_RATE * 0.43) * dt, TAU)

func _advance_phases(engine_frequency: float, dt: float) -> void:
	_engine_phase = _phase(_engine_phase, engine_frequency, dt)
	_crank_phase = _phase(_crank_phase, _smoothed_rpm / 60.0, dt)
	var road_frequency := 35.0 + _smoothed_speed * 5.0
	_rolling_phase = _phase(_rolling_phase, road_frequency, dt)
	_road_high_phase = _phase(_road_high_phase, road_frequency * 2.3, dt)
	_road_low_phase = _phase(_road_low_phase, road_frequency * 0.5, dt)
	_motor_phase = _phase(_motor_phase, 160.0 + _smoothed_rpm / 60.0 * 5.0, dt)
	_horn_phase = _phase(_horn_phase, 390.0, dt)
	_horn_high_phase = _phase(_horn_high_phase, 470.0, dt)
	_turbo_phase = _phase(_turbo_phase, 1400.0 + _smoothed_rpm * 0.35, dt)
	_skid_phase = _phase(_skid_phase, 920.0, dt)
	_skid_high_phase = _phase(_skid_high_phase, 1269.6, dt)
	_indicator_click_phase = _phase(_indicator_click_phase, 1550.0, dt)
