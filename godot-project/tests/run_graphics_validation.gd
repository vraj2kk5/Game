extends SceneTree
var checks := 0
var failures := 0
func _init() -> void:
	call_deferred("_run")
func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", description)
func _sample(governor, fps: float, seconds: float) -> void:
	for i in range(int(fps * seconds)):
		governor.sample(1.0 / fps)
func _run() -> void:
	var governor := preload("res://scripts/core/AdaptiveResolution.gd").new()
	governor.configure(true, 0.90)
	_check(is_equal_approx(governor.scale, 0.90), "Starts at chosen preset scale")
	_sample(governor, 30, 2.1)
	_check(is_equal_approx(governor.scale, 0.90), "One slow window does not reduce scale")
	_sample(governor, 30, 2.1)
	_check(is_equal_approx(governor.scale, 0.85), "Sustained slow frames reduce scale")
	_sample(governor, 30, 30.0)
	_check(is_equal_approx(governor.scale, 0.70), "Minimum scale bound")
	_sample(governor, 60, 4.2)
	_check(is_equal_approx(governor.scale, 0.70), "Recovery uses longer hysteresis")
	_sample(governor, 60, 4.2)
	_check(is_equal_approx(governor.scale, 0.75), "Sustained headroom raises scale")
	_sample(governor, 60, 40.0)
	_check(is_equal_approx(governor.scale, 0.90), "Never exceed selected preset")
	_sample(governor, 46, 20.0)
	_check(is_equal_approx(governor.scale, 0.90), "Target band doesn't oscillate")
	governor.sample(5.0)
	_check(is_zero_approx(governor._elapsed), "Long suspension resets sampling")
	governor.configure(false, 1.0)
	_sample(governor, 25, 10.0)
	_check(is_equal_approx(governor.scale, 1.0), "Manual preset remains unchanged")
	governor.configure(true, 0.80)
	_check(is_equal_approx(governor.scale, 0.80), "Changing quality resets maximum")
	# The menu must remember all of the loaded preferences when unrelated
	# controls are touched; set_value_no_signal prevents spurious writes.
	var menu := preload("res://scripts/ui/MainMenu.gd").new()
	root.add_child(menu)
	menu.setup(VehicleRegistry.all_definitions(), 0)
	var emitted := [0]
	menu.graphics_changed.connect(func(_s: Dictionary): emitted[0] += 1)
	menu.set_graphics_state({"preset":"Low", "render_scale":0.8, "msaa":0, "ssao":false, "adaptive_resolution":true, "fov":76.0, "volume_pct":35.0, "traffic_density":0.35})
	_check(emitted[0] == 0, "Preference hydration does not emit UI updates")
	_check(menu._adaptive_toggle.button_pressed and menu._settings_state["preset"] == "Low", "Adaptive and manual settings hydrate")
	_check(is_equal_approx(menu._fov_slider.value, 76.0) and is_equal_approx(menu._volume_slider.value, 35.0), "Saved FOV and volume visible")
	_check(menu._density_label.text.contains("35%"), "Saved traffic density visible")
	menu._fov_slider.value = 78.0
	_check(emitted[0] == 1 and is_equal_approx(float(menu._settings_state["traffic_density"]), 0.35) and is_equal_approx(float(menu._settings_state["render_scale"]), 0.8), "Changing FOV preserves other quality options")
	menu.queue_free()
	await process_frame
	print("GRAPHICS_VALIDATION: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
