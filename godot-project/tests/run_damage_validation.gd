extends SceneTree

var checks := 0
var failures := 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", message)

func _box(name: String, size: Vector3, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = name
	body.position = pos
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collision.shape = box
	body.add_child(collision)
	root.add_child(body)
	return body

func _run() -> void:
	var input := load("res://scripts/core/InputManager.gd").new() as Node
	root.add_child(input)
	var track := _box("FlatTestTrack", Vector3(50, 1, 100), Vector3(0, -0.5, 0))
	var wall := _box("ImpactWall", Vector3(12, 5, 1), Vector3(0, 2.5, -15))
	var car := VehicleController.new()
	root.add_child(car)
	car.position = Vector3(0, 0.6, 0)
	var def := VehicleRegistry.get_definition(&"breeze_hatch_gl")
	car.build(null, def)
	_check(car.initialized, "Actual catalog vehicle initialized")
	var hud := preload("res://scripts/ui/HUD.gd").new()
	root.add_child(hud)
	hud.bind(car)
	for i in range(75):
		await physics_frame
	_check(is_equal_approx(car.vehicle_health, 1.0) and car.get_damage_summary().is_empty(), "Ground settling does not damage car")
	car.linear_velocity = Vector3(0, 0, -18.0)
	for i in range(95):
		await physics_frame
	print("REAL_IMPACT health=", car.vehicle_health, " front=", car.damage_front, " rear=", car.damage_rear, " left=", car.damage_left, " right=", car.damage_right, " impact_kmh=", car.last_impact_kmh)
	_check(car.vehicle_health < 0.99, "Real collision creates damage")
	_check(car.damage_front > 0.10 and car.damage_front > car.damage_rear, "Real front collision classified in front zone")
	_check(car.last_impact_kmh > 8.0, "Impact severity measured")
	_check(car._effective_power_health() < 1.0, "Damage reduces power")
	_check(car._effective_brake_health() < 1.0, "Impact reduces braking ability")
	_check(not car.get_damage_summary().is_empty(), "Damage exposed to HUD")
	hud._process(0.0)
	_check(hud._damage_label.visible and hud._damage_label.text.contains("FRONT"), "Full HUD shows the frontal warning")
	hud._hud_mode = 1
	hud._process(0.0)
	_check(not hud._damage_label.visible, "Minimal HUD hides detailed damage")
	hud._hud_mode = 0
	var before := car.vehicle_health
	for i in range(60):
		await physics_frame
	_check(is_equal_approx(car.vehicle_health, before), "Resting against obstacle does not repeatedly damage car")
	car.freeze = true
	car.repair_vehicle(true)
	_check(is_equal_approx(car.vehicle_health, 1.0) and is_zero_approx(car.damage_front), "Repair restores body condition")
	_check(is_equal_approx(car._effective_power_health(), 1.0), "Repair restores full power")
	hud._process(0.0)
	_check(not hud._damage_label.visible and hud._damage_label.text.is_empty(), "Repair clears the HUD warning")
	var side_wall := _box("SideWall", Vector3(1, 5, 12), Vector3(7, 2.5, 0))
	car.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.6, 0))
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.freeze = false
	for i in range(60):
		await physics_frame
	car.linear_velocity = Vector3(16, 0, 0)
	for i in range(75):
		await physics_frame
	print("SIDE_IMPACT front=", car.damage_front, " rear=", car.damage_rear, " left=", car.damage_left, " right=", car.damage_right)
	_check(car.damage_right > 0.10 and car.damage_right > maxf(car.damage_front, car.damage_left), "Real side collision classified in right zone")
	_check(car._damage_grip_scale(1.0) < car._damage_grip_scale(-1.0), "Real side collision lowers affected-side grip")
	car.freeze = true
	car.repair_vehicle(true)
	side_wall.queue_free()
	_check(car._impact_zone(Vector3(-0.95, 0.5, 0.0)) == "left", "Left side classification")
	_check(car._impact_zone(Vector3(0.95, 0.5, 0.0)) == "right", "Right side classification")
	_check(car._impact_zone(Vector3(0, 0.5, 2.0)) == "rear", "Rear classification")
	_check(not car._apply_collision_damage("left", 1.0), "Minor bump below threshold ignored")
	_check(car._apply_collision_damage("left", 12.0), "Side impact damage accepted")
	_check(not car._apply_collision_damage("left", 12.0), "Impact cooldown avoids duplicate manifold hits")
	_check(car._damage_grip_scale(-1.0) < car._damage_grip_scale(1.0), "Asymmetric grip effect")
	car._impact_cooldown = 0.0
	_check(car._apply_collision_damage("rear", 13.0), "Rear damage recorded")
	var state := car.get_customization()
	_check(float(state["damage_left"]) > 0.0 and float(state["damage_rear"]) > 0.0, "Localized damage in persisted customization")
	var saved_left := car.damage_left
	var saved_health := car.vehicle_health
	car.fuel_level = 0.42
	car.repair_vehicle(true)
	_check(is_equal_approx(car.fuel_level, 0.42) and car.get_damage_summary().is_empty(), "Repair leaves fuel level unchanged")
	car.apply_customization(state)
	_check(is_equal_approx(car.damage_left, saved_left) and is_equal_approx(car.vehicle_health, saved_health), "Localized damage restored")
	car.repair_vehicle(true)
	car.damage_enabled = false
	_check(not car._apply_collision_damage("front", 20.0) and is_equal_approx(car.vehicle_health, 1.0), "Damage toggle respected")
	car.damage_enabled = true
	car.ownership_enabled = false
	_check(not car._apply_collision_damage("front", 20.0), "Ownership simulation toggle respected")
	car.ownership_enabled = true
	_check(car._apply_collision_damage("right", 1000.0) and car.damage_right <= 1.0 and car.vehicle_health >= 0.2, "Extreme impact remains bounded")
	car.repair_vehicle(true)
	car.apply_customization({"vehicle_health": 0.73})
	_check(is_equal_approx(car.vehicle_health, 0.73) and is_zero_approx(car.damage_right), "Old save remains compatible")
	hud.queue_free()
	car.cleanup()
	car.queue_free()
	track.queue_free()
	wall.queue_free()
	input.queue_free()
	await process_frame
	print("DAMAGE_VALIDATION: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
