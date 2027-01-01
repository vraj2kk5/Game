extends RefCounted
## Opt-in GPU render scale governor. Does not alter physics, input, AI density,
## recording, camera FOV or the persisted manual quality preset.
const MIN_SCALE := 0.70
const WINDOW_SECONDS := 2.0
const DOWN_FPS := 42.0
const UP_FPS := 54.0
const LOW_WINDOWS := 2
const HIGH_WINDOWS := 4
var enabled := false
var ceiling := 0.90
var scale := 0.90
var _elapsed := 0.0
var _frames := 0
var _low := 0
var _high := 0

func configure(on: bool, max_scale: float) -> void:
	var next := clampf(max_scale, MIN_SCALE, 1.0)
	if enabled == on and is_equal_approx(next, ceiling):
		return
	enabled = on
	ceiling = next
	scale = next
	reset_sampling()

func reset_sampling() -> void:
	_elapsed = 0.0
	_frames = 0
	_low = 0
	_high = 0

func sample(delta: float) -> bool:
	if not enabled or not is_finite(delta) or delta <= 0.0:
		return false
	# Ignore window interruptions as single-frame spikes rather than treating
	# a system suspend as ordinary continuous low FPS.
	if delta > 0.5:
		reset_sampling()
		return false
	_elapsed += delta
	_frames += 1
	if _elapsed < WINDOW_SECONDS:
		return false
	var fps := float(_frames) / _elapsed
	_frames = 0
	_elapsed = 0.0
	if fps < DOWN_FPS:
		_low += 1
		_high = 0
	elif fps > UP_FPS:
		_high += 1
		_low = 0
	else:
		_low = 0
		_high = 0
	var previous := scale
	if _low >= LOW_WINDOWS:
		scale = maxf(MIN_SCALE, snappedf(scale - 0.05, 0.01))
		_low = 0
	elif _high >= HIGH_WINDOWS:
		scale = minf(ceiling, snappedf(scale + 0.05, 0.01))
		_high = 0
	return not is_equal_approx(previous, scale)
