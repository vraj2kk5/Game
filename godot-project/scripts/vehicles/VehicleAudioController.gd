extends Node

const SAMPLE_RATE := 22050.0

var definition: VehicleDefinition
var _playback: AudioStreamGeneratorPlayback
var _engine_phase := 0.0
var _rolling_phase := 0.0
var _motor_phase := 0.0
var _indicator_click_phase := 0.0
var _indicator_time := 0.0
var _shift_time := 0.0
var _engine_rpm := 850.0
var _throttle := 0.0
var _speed_mps := 0.0
var _gear := 1
var _ignition_on := true
var _indicator_active := false
var _reversing := false
var _horn_pressed := false
var _cabin_mode := false
var _filtered_sample := 0.0
var _player: AudioStreamPlayer

func configure(vehicle_definition: VehicleDefinition) -> void:
	definition = vehicle_definition
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = SAMPLE_RATE
	stream.buffer_length = 0.16
	_player = AudioStreamPlayer.new()
	var player := _player
	player.name = "ProceduralVehicleAudio"
	player.stream = stream
	player.volume_db = -8.0
	add_child(player)
	if DisplayServer.get_name() == "headless":
		return
	player.play()
	_playback = player.get_stream_playback() as AudioStreamGeneratorPlayback

func _exit_tree() -> void:
	if _player != null:
		_player.stop()
	_playback = null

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
	_ignition_on = ignition_on
	_indicator_active = indicator_active
	_reversing = reversing
	_horn_pressed = horn_pressed
	if gear_shifted:
		_shift_time = 0.18

func set_cabin_mode(enabled: bool) -> void:
	_cabin_mode = enabled

func _process(delta: float) -> void:
	if definition == null or _playback == null:
		return
	_indicator_time = fmod(_indicator_time + delta, 0.9)
	_shift_time = maxf(_shift_time - delta, 0.0)
	var frames_available := _playback.get_frames_available()
	if frames_available <= 0:
		return
	var samples := PackedVector2Array()
	samples.resize(frames_available)
	var engine_frequency := _engine_rpm / 120.0 * float(maxi(definition.engine_cylinders, 1))
	if definition.electric_motor:
		engine_frequency = maxf(_engine_rpm / 60.0, 1.0)
	for frame in range(frames_available):
		var engine := _synthesize_engine(engine_frequency)
		var rolling := _synthesize_road_noise()
		var horn := (sin(_motor_phase * 0.5) + sin(_motor_phase * 0.66)) * 0.065 if _horn_pressed else 0.0
		var click := _synthesize_indicator_click()
		var shift_envelope := clampf(_shift_time / 0.18, 0.0, 1.0)
		if shift_envelope > 0.0 and not definition.electric_motor:
			engine *= 1.0 - shift_envelope * 0.55
		var sample := engine + rolling + horn + click
		if _cabin_mode:
			_filtered_sample = lerpf(_filtered_sample, sample, 0.28)
			sample = _filtered_sample
		samples[frame] = Vector2(sample, sample)
		_advance_phases(engine_frequency)
	_playback.push_buffer(samples)

func _synthesize_engine(frequency: float) -> float:
	if not _ignition_on:
		return 0.0
	var amplitude := 0.08 + _throttle * 0.16
	if definition.electric_motor:
		var whine := sin(_motor_phase) * 0.55 + sin(_motor_phase * 2.0) * 0.22 + sin(_motor_phase * 3.0) * 0.1
		return whine * (0.035 + clampf(_speed_mps / 45.0, 0.0, 1.0) * 0.065)
	var phase_position := _engine_phase / TAU
	var saw := phase_position * 2.0 - 1.0
	var harmonics := sin(_engine_phase) * 0.52 + sin(_engine_phase * 2.0) * 0.25
	harmonics += sin(_engine_phase * 3.0) * 0.13 + sin(_engine_phase * 4.0) * 0.07
	var exhaust_pulse := saw * 0.12 + sin(_engine_phase * 0.5) * 0.08
	return (harmonics + exhaust_pulse) * amplitude * definition.engine_audio_frequency_scale

func _synthesize_road_noise() -> float:
	var speed_ratio := clampf(_speed_mps / 65.0, 0.0, 1.0)
	var tire_noise := (sin(_rolling_phase * 1.7) + sin(_rolling_phase * 2.3) * 0.45) * speed_ratio * 0.018
	var wind_noise := sin(_rolling_phase * 0.23) * speed_ratio * speed_ratio * 0.024
	return tire_noise + wind_noise

func _synthesize_indicator_click() -> float:
	if not _indicator_active or _indicator_time >= 0.075:
		return 0.0
	var envelope := 1.0 - _indicator_time / 0.075
	var click := sin(_indicator_click_phase) * envelope * 0.06
	_indicator_click_phase = fmod(_indicator_click_phase + TAU * 1550.0 / SAMPLE_RATE, TAU)
	return click

func _advance_phases(engine_frequency: float) -> void:
	_engine_phase = fmod(_engine_phase + TAU * maxf(engine_frequency, 1.0) / SAMPLE_RATE, TAU)
	var road_frequency := 35.0 + _speed_mps * 5.0
	_rolling_phase = fmod(_rolling_phase + TAU * road_frequency / SAMPLE_RATE, TAU)
	var motor_frequency := 175.0 if _horn_pressed else 1.0
	_motor_phase = fmod(_motor_phase + TAU * motor_frequency / SAMPLE_RATE, TAU)
