extends SceneTree

const AppScript = preload("res://scripts/core/AppMain.gd")
class ServiceFixture extends AppScript:
	var save_count := 0
	func _ready() -> void:
		pass
	func save_progress(_feedback: String = "") -> bool:
		save_count += 1
		return true

var count := 0
var failures := 0
func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	count += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", message)

func _run() -> void:
	var app := ServiceFixture.new()
	root.add_child(app)
	app.world = WorldBuilder.new()
	app.add_child(app.world)
	app.world.pois = [
		{"name": "Fuel", "type": "fuel", "position": Vector3(10, 0, 0)},
		{"name": "Charge", "type": "ev", "position": Vector3(40, 0, 0)},
		{"name": "Garage", "type": "garage", "position": Vector3(80, 0, 0)},
	]
	app.vehicle = VehicleController.new()
	app.vehicle.definition = VehicleDefinition.new()
	app.vehicle.definition.identifier = &"service_test"
	app.add_child(app.vehicle)
	app.vehicle.freeze = true
	app._sandbox_mode = false
	app._credits = 2000
	app.vehicle.position = Vector3(10, 0, 0)
	app.vehicle.fuel_level = 0.5
	_check(app._nearest_service()["type"] == "fuel", "Nearest service selected")
	_check(app._service_cost("fuel") == 175, "Partial refill quote")
	_check(app._perform_service("fuel", true), "Station refill accepted")
	_check(is_equal_approx(app.vehicle.fuel_level, 1.0) and app._credits == 1825, "Correct charge and energy")
	_check(app.save_count == 1 and app._saved_customizations["service_test"]["fuel_level"] == 1.0, "Successful service persisted")
	_check(not app._perform_service("fuel", true) and app._credits == 1825 and app.save_count == 1, "Already full is not charged")
	app.vehicle.fuel_level = 0.25
	app.vehicle.definition.electric_motor = true
	_check(not app._perform_service("fuel", true), "EV rejects fuel")
	_check(not app._perform_service("ev", true), "EV requires nearby charger")
	app.vehicle.position = Vector3(40, 0, 0)
	app.vehicle.linear_velocity = Vector3(4.0, 0, 0)
	_check(not app._perform_service("ev", true), "Cannot charge while moving")
	app.vehicle.linear_velocity = Vector3.ZERO
	_check(app._perform_service("ev", true), "Stopped EV accepts charger")
	_check(app._credits == 1562 and is_equal_approx(app.vehicle.fuel_level, 1.0), "EV charge costs only energy added")
	app.vehicle.position = Vector3(80, 0, 0)
	app.vehicle.fuel_level = 0.4
	app.vehicle.vehicle_health = 0.55
	app.vehicle.tire_wear = 0.5
	app.vehicle.brake_wear = 0.3
	_check(app._perform_service("garage", true), "Roadside garage uses paid service")
	_check(app._credits == 362 and is_equal_approx(app.vehicle.vehicle_health, 1.0) and is_zero_approx(app.vehicle.tire_wear) and is_zero_approx(app.vehicle.brake_wear), "Repair restores mechanical condition once")
	_check(is_equal_approx(app.vehicle.fuel_level, 0.4), "Repair no longer grants free energy")
	app.vehicle.vehicle_health = 0.6
	app._credits = 50
	_check(not app._perform_service("garage", true) and app._credits == 50 and is_equal_approx(app.vehicle.vehicle_health, 0.6), "Insufficient balance does not mutate vehicle")
	app._sandbox_mode = true
	app.vehicle.position = Vector3(400, 0, 0)
	_check(app._perform_service("garage") and app._credits == 50, "Sandbox quick repair remains free")
	_check(app._perform_service("ev") and app._credits == 50, "Sandbox quick charge remains free")
	_check(not app._perform_service("garage") and app.save_count == 5, "No-op service does not persist or charge")
	app.free()
	print("SERVICE_VALIDATION: %d checks, %d failures" % [count, failures])
	quit(0 if failures == 0 else 1)
