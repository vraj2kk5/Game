extends Node

const SAMPLE_RATE := 22050.0

var definition: VehicleDefinition
var _playback: AudioStreamGeneratorPlayback
var _engine_phase := 0.0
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
	_engine_rpm = engine_rpm
	_throttle = throttle
	_speed_mps = speed_mps
	_gear = gear
	if ignition_on and not _prev_ignition:
		_startup_time = 0.42
	_prev_ignition = ignition_on
	_ignition_on = ignition_on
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

func _process(delta: float) -> void:
	if definition == null or _playback == null:
		return
	_indicator_time = fmod(_indicator_time + delta, 0.9)
	_shift_time = maxf(_shift_time - delta, 0.0)
	_startup_time = maxf(_startup_time - delta, 0.0)
	var frames_available := _playback.get_frames_available()
	if frames_available <= 0:
		return
	var samples := PackedVector2Array()
	samples.resize(frames_available)
	var engine_frequency := _engine_rpm / 120.0 * float(maxi(definition.engine_cylinders, 1))
	if definition.electric_motor:
		engine_frequency = maxf(_engine_rpm / 60.0, 1.0)
	for frame in range(frames_available):
		var engine := _synthesize_engine()
		var rolling := _synthesize_road_noise()
		var skid := _synthesize_tire_skid()
		var horn := (sin(_motor_phase * 0.5) + sin(_motor_phase * 0.63) + sin(_motor_phase * 1.25) * 0.2) * 0.055 if _horn_pressed else 0.0
		var click := _synthesize_indicator_click()
		var shift_envelope := clampf(_shift_time / 0.18, 0.0, 1.0)
		if shift_envelope > 0.0 and not definition.electric_motor:
			engine *= 1.0 - shift_envelope * 0.52
		var sample := clampf(engine + rolling + skid + horn + click, -0.92, 0.92)
		if _cabin_mode:
			_filtered_sample = lerpf(_filtered_sample, sample, 0.30)
			sample = _filtered_sample
		samples[frame] = Vector2(sample, sample)
		_advance_phases(engine_frequency)
	_playback.push_buffer(samples)

func _synthesize_engine() -> float:
	if not _ignition_on:
		return 0.0
	var amplitude := 0.075 + _throttle * 0.165
	if _startup_time > 0.0 and not definition.electric_motor:
		return sin(_engine_phase * 0.75) * (_startup_time / 0.42) * 0.14
	if definition.electric_motor:
		var whine := sin(_motor_phase) * 0.52 + sin(_motor_phase * 2.0) * 0.24 + sin(_motor_phase * 4.0) * 0.08
		return whine * (0.025 + clampf(_speed_mps / 45.0, 0.0, 1.0) * 0.065)
	var phase_position := _engine_phase / TAU
	var saw := phase_position * 2.0 - 1.0
	var harmonics := sin(_engine_phase) * 0.50 + sin(_engine_phase * 2.0) * 0.26
	harmonics += sin(_engine_phase * 3.0) * 0.14 + sin(_engine_phase * 4.0) * 0.08
	var exhaust_pulse := saw * 0.14 + sin(_engine_phase * 0.5) * 0.10
	var rpm_frac := clampf((_engine_rpm - 2600.0) / 4000.0, 0.0, 1.0)
	var turbo_whine := sin(_turbo_phase) * rpm_frac * _throttle * 0.028
	return (harmonics + exhaust_pulse) * amplitude * definition.engine_audio_frequency_scale + turbo_whine

func _synthesize_road_noise() -> float:
	var speed_ratio := clampf(_speed_mps / 60.0, 0.0, 1.0)
	var white := _next_white_noise()
	var tire_noise := (sin(_rolling_phase * 1.7) + sin(_rolling_phase * 2.3) * 0.45) * speed_ratio * 0.020
	var wind_noise := white * speed_ratio * speed_ratio * 0.024
	var wet_spray := white * speed_ratio * _wetness * 0.028
	var surface_rumble := 0.0
	if _surface_type == 1: # Gravel
		surface_rumble = white * speed_ratio * 0.055
	elif _surface_type == 2: # Grass / Off-road
		surface_rumble = (white * 0.65 + sin(_rolling_phase * 0.5) * 0.35) * speed_ratio * 0.045
	return tire_noise + wind_noise + wet_spray + surface_rumble

func _synthesize_tire_skid() -> float:
	if _skid_amount <= 0.05 or _speed_mps < 2.0:
		return 0.0
	var squeal := (sin(_skid_phase) * 0.65 + sin(_skid_phase * 1.38) * 0.35) * (1.0 - _wetness * 0.55)
	return squeal * _skid_amount * 0.095

func _synthesize_indicator_click() -> float:
	if not _indicator_active or _indicator_time >= 0.075:
		return 0.0
	var envelope := 1.0 - _indicator_time / 0.075
	var click := sin(_indicator_click_phase) * envelope * 0.055
	_indicator_click_phase = fmod(_indicator_click_phase + TAU * 1550.0 / SAMPLE_RATE, TAU)
	return click

func _advance_phases(engine_frequency: float) -> void:
	_engine_phase = fmod(_engine_phase + TAU * maxf(engine_frequency, 1.0) / SAMPLE_RATE, TAU)
	var road_frequency := 35.0 + _speed_mps * 5.0
	_rolling_phase = fmod(_rolling_phase + TAU * road_frequency / SAMPLE_RATE, TAU)
	var motor_frequency := 185.0 if _horn_pressed else maxf(240.0 + _speed_mps * 22.0, 120.0)
	_motor_phase = fmod(_motor_phase + TAU * motor_frequency / SAMPLE_RATE, TAU)
	var turbo_freq := 1400.0 + _engine_rpm * 0.35
	_turbo_phase = fmod(_turbo_phase + TAU * turbo_freq / SAMPLE_RATE, TAU)
	_skid_phase = fmod(_skid_phase + TAU * 920.0 / SAMPLE_RATE, TAU)
