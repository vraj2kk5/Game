class_name TrafficManager
extends Node3D

const VEHICLE_PRESETS := [
	{"name": "Sedan", "size": Vector3(1.85, 1.42, 4.35), "color": Color(0.78, 0.80, 0.83), "speed": 15.5},
	{"name": "SUV", "size": Vector3(1.98, 1.72, 4.65), "color": Color(0.18, 0.22, 0.28), "speed": 14.5},
	{"name": "AutoRickshaw", "size": Vector3(1.32, 1.65, 2.65), "color": Color(0.92, 0.72, 0.08), "speed": 10.5},
	{"name": "CityBus", "size": Vector3(2.45, 2.95, 9.50), "color": Color(0.76, 0.14, 0.14), "speed": 11.5},
	{"name": "CargoTruck", "size": Vector3(2.40, 2.85, 7.80), "color": Color(0.24, 0.36, 0.48), "speed": 12.0},
]

var _world: WorldBuilder
var _player: Node3D
var _density := 0.65
var _agents: Array[Dictionary] = []

func setup(world_builder: WorldBuilder, player_vehicle: Node3D) -> void:
	_world = world_builder
	_player = player_vehicle
	if _agents.is_empty():
		_spawn_pool(16)

func set_player(player_vehicle: Node3D) -> void:
	_player = player_vehicle

func set_density(density: float) -> void:
	_density = clampf(density, 0.0, 1.0)
	var active_count := int(round(_agents.size() * _density))
	for i in range(_agents.size()):
		(_agents[i]["node"] as Node3D).visible = i < active_count

func _spawn_pool(pool_size: int) -> void:
	if _world == null or _world.route == null:
		return
	var route_len := _world.route.get_baked_length()
	var rng := RandomNumberGenerator.new()
	rng.seed = 202612
	for i in range(pool_size):
		var preset: Dictionary = VEHICLE_PRESETS[i % VEHICLE_PRESETS.size()]
		var node := Node3D.new()
		node.name = "Traffic_%s_%d" % [preset["name"], i]
		var mesh_inst := MeshInstance3D.new()
		var box := BoxMesh.new()
		var sz: Vector3 = preset["size"]
		box.size = sz
		var mat := StandardMaterial3D.new()
		mat.albedo_color = preset["color"]
		mat.roughness = 0.35
		mat.metallic = 0.25
		box.material = mat
		mesh_inst.mesh = box
		mesh_inst.position = Vector3(0.0, sz.y * 0.5 + 0.12, 0.0)
		node.add_child(mesh_inst)
		add_child(node)

		var dir_sign := -1.0 if (i % 2 == 0) else 1.0
		var dist := fmod(float(i) * (route_len / float(pool_size)) + 75.0, route_len)
		_agents.append({
			"node": node,
			"dist": dist,
			"dir": dir_sign,
			"lane_offset": -2.6 if dir_sign > 0.0 else 2.6,
			"speed": float(preset["speed"]) * rng.randf_range(0.9, 1.12),
			"length": sz.z,
		})
	set_density(_density)

func _physics_process(delta: float) -> void:
	if _world == null or _world.route == null:
		return
	var route_len := _world.route.get_baked_length()
	var player_pos := _player.global_position if _player != null else Vector3.ZERO
	for agent in _agents:
		var node := agent["node"] as Node3D
		if not node.visible:
			continue
		var d: float = fmod(float(agent["dist"]) + float(agent["dir"]) * float(agent["speed"]) * delta + route_len, route_len)
		agent["dist"] = d
		var pt := _world.route.sample_baked(d, true)
		var tan := _world.get_forward_at(d)
		var side := Vector3(-tan.z, 0.0, tan.x).normalized()
		var target_pos := pt + side * float(agent["lane_offset"])
		if _player != null and target_pos.distance_to(player_pos) < 8.0:
			continue
		node.global_position = target_pos
		var look_dir := tan * float(agent["dir"])
		if look_dir.length_squared() > 0.001:
			node.global_basis = Basis.looking_at(look_dir, Vector3.UP)
