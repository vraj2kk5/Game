extends Node3D
class_name WorldBuilder

const ROUTE_LENGTH := 4000.0
const ROUTE_STEP := 20.0
const ROAD_TERRAIN_CLEARANCE := 0.85
const ROAD_HALF_WIDTH := 3.55
const SHOULDER_WIDTH := 1.8
const TERRAIN_HALF_WIDTH := 420.0
const TERRAIN_HALF_LENGTH := 2200.0
const TERRAIN_STEP := 20.0
const ROAD_SAMPLE_STEP := 4.0

var route: Curve3D
var auxiliary_routes: Array[Curve3D] = []
var terrain_noise := FastNoiseLite.new()
var ridge_noise := FastNoiseLite.new()
enum TimeOfDay { SUNRISE, MORNING, AFTERNOON, SUNSET, NIGHT }
enum WeatherType { CLEAR, CLOUDY, LIGHT_RAIN, HEAVY_RAIN, THUNDERSTORM, FOG }

var world_environment: WorldEnvironment
var _rain_particles: GPUParticles3D
var sun: DirectionalLight3D
var day_sky: Sky
var night_sky: Sky
var _asphalt_materials: Array[StandardMaterial3D] = []
var _road_wetness := 0.0

func build() -> void:
	_build_environment()
	_build_terrain()
	_build_route()
	_build_road()
	_build_intersections()
	_build_settlement()
	_build_roadside()
	_build_indian_landmarks()
	_build_roadside_foliage()
	_build_reflection_probe()

func get_start_position() -> Vector3:
	return route.sample_baked(ROUTE_LENGTH * 0.5, true)

func get_forward_at(distance: float) -> Vector3:
	var current := route.sample_baked(distance, true)
	var next := route.sample_baked(minf(distance + 2.0, route.get_baked_length()), true)
	return (next - current).normalized()

func _build_environment() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	day_sky = Sky.new()
	var panorama := PanoramaSkyMaterial.new()
	panorama.panorama = load("res://assets/environment/kloppenheim_06_puresky_1k.hdr")
	panorama.energy_multiplier = 0.55
	day_sky.sky_material = panorama
	night_sky = Sky.new()
	var night_material := ProceduralSkyMaterial.new()
	night_material.sky_top_color = Color(0.012, 0.022, 0.055)
	night_material.sky_horizon_color = Color(0.055, 0.075, 0.1)
	night_material.ground_bottom_color = Color(0.012, 0.018, 0.024)
	night_material.ground_horizon_color = Color(0.045, 0.06, 0.07)
	night_sky.sky_material = night_material
	environment.sky = day_sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.35
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 0.85
	environment.tonemap_white = 4.0
	environment.ssao_enabled = true
	environment.ssao_intensity = 1.2
	environment.ssr_enabled = false
	environment.sdfgi_enabled = false
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.58, 0.65, 0.68)
	environment.fog_density = 0.0006
	environment.fog_aerial_perspective = 0.25

	world_environment = WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)

	sun = DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.95, 0.84)
	sun.light_energy = 1.15
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-39.0, -32.0, 0.0)
	add_child(sun)

	terrain_noise.seed = 481516
	terrain_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	terrain_noise.frequency = 0.0013
	terrain_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	terrain_noise.fractal_octaves = 4
	terrain_noise.fractal_lacunarity = 2.0
	terrain_noise.fractal_gain = 0.48
	ridge_noise.seed = 78231
	ridge_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ridge_noise.frequency = 0.0045
	ridge_noise.fractal_octaves = 3
	ridge_noise.fractal_gain = 0.45

func set_time_of_day(tod: int) -> void:
	if world_environment == null or sun == null:
		return
	match tod:
		TimeOfDay.SUNRISE:
			set_night_mode(false)
			sun.rotation_degrees = Vector3(-12.0, -68.0, 0.0)
			sun.light_color = Color(1.0, 0.72, 0.48)
			sun.light_energy = 1.05
			world_environment.environment.fog_light_color = Color(0.72, 0.58, 0.50)
		TimeOfDay.MORNING:
			set_night_mode(false)
			sun.rotation_degrees = Vector3(-39.0, -32.0, 0.0)
			sun.light_color = Color(1.0, 0.95, 0.84)
			sun.light_energy = 1.45
		TimeOfDay.AFTERNOON:
			set_night_mode(false)
			sun.rotation_degrees = Vector3(-62.0, 18.0, 0.0)
			sun.light_color = Color(1.0, 0.98, 0.92)
			sun.light_energy = 1.65
		TimeOfDay.SUNSET:
			set_night_mode(false)
			sun.rotation_degrees = Vector3(-10.0, 74.0, 0.0)
			sun.light_color = Color(1.0, 0.54, 0.28)
			sun.light_energy = 0.95
			world_environment.environment.fog_light_color = Color(0.68, 0.44, 0.36)
		TimeOfDay.NIGHT:
			set_night_mode(true)

func set_weather(weather: int) -> float:
	if world_environment == null:
		return 0.0
	var wetness := 0.0
	var fog_d := 0.0006
	var rain_amount := 0
	match weather:
		WeatherType.CLEAR:
			wetness = 0.0
			fog_d = 0.0006
		WeatherType.CLOUDY:
			wetness = 0.15
			fog_d = 0.0014
		WeatherType.LIGHT_RAIN:
			wetness = 0.65
			fog_d = 0.0024
			rain_amount = 900
		WeatherType.HEAVY_RAIN, WeatherType.THUNDERSTORM:
			wetness = 1.0
			fog_d = 0.0038
			rain_amount = 2200
		WeatherType.FOG:
			wetness = 0.25
			fog_d = 0.0095
	world_environment.environment.fog_density = fog_d
	set_road_wetness(wetness)
	_update_rain_particles(rain_amount)
	return wetness

func _update_rain_particles(amount: int) -> void:
	if amount <= 0:
		if _rain_particles != null:
			_rain_particles.emitting = false
		return
	if _rain_particles == null:
		_rain_particles = GPUParticles3D.new()
		_rain_particles.name = "WeatherRainParticles"
		_rain_particles.amount = 2200
		_rain_particles.lifetime = 0.9
		var mat := ParticleProcessMaterial.new()
		mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		mat.emission_box_extents = Vector3(24.0, 1.0, 24.0)
		mat.direction = Vector3(0.0, -1.0, 0.0)
		mat.initial_velocity_min = 18.0
		mat.initial_velocity_max = 24.0
		_rain_particles.process_material = mat
		var drop := BoxMesh.new()
		drop.size = Vector3(0.02, 0.45, 0.02)
		_rain_particles.draw_pass_1 = drop
		_rain_particles.position = get_start_position() + Vector3.UP * 14.0
		add_child(_rain_particles)
	_rain_particles.amount = amount
	_rain_particles.emitting = true

func set_night_mode(enabled: bool) -> void:
	if world_environment == null or sun == null:
		return
	world_environment.environment.sky = night_sky if enabled else day_sky
	sun.light_energy = 0.0 if enabled else 1.45
	world_environment.environment.ambient_light_energy = 0.18 if enabled else 0.35
	world_environment.environment.fog_light_color = Color(0.045, 0.06, 0.08) if enabled else Color(0.58, 0.65, 0.68)

func set_road_wetness(wetness: float) -> void:
	_road_wetness = clampf(wetness, 0.0, 1.0)
	for material in _asphalt_materials:
		material.albedo_color = Color.WHITE.lerp(Color(0.55, 0.59, 0.63), _road_wetness)
		material.roughness = lerpf(0.89, 0.3, _road_wetness)

func _terrain_height(x: float, z: float) -> float:
	return terrain_noise.get_noise_2d(x, z) * 32.0 + ridge_noise.get_noise_2d(x, z) * 10.0

func _build_terrain() -> void:
	var columns := int(TERRAIN_HALF_WIDTH * 2.0 / TERRAIN_STEP) + 1
	var rows := int(TERRAIN_HALF_LENGTH * 2.0 / TERRAIN_STEP) + 1
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var ground_indices := PackedInt32Array()
	var rock_indices := PackedInt32Array()
	vertices.resize(columns * rows)
	normals.resize(columns * rows)
	uvs.resize(columns * rows)

	for z_index in range(rows):
		var z := -TERRAIN_HALF_LENGTH + float(z_index) * TERRAIN_STEP
		for x_index in range(columns):
			var x := -TERRAIN_HALF_WIDTH + float(x_index) * TERRAIN_STEP
			var index := z_index * columns + x_index
			var height := _terrain_height(x, z)
			var gradient_x := (_terrain_height(x + 1.0, z) - _terrain_height(x - 1.0, z)) * 0.5
			var gradient_z := (_terrain_height(x, z + 1.0) - _terrain_height(x, z - 1.0)) * 0.5
			vertices[index] = Vector3(x, height, z)
			normals[index] = Vector3(-gradient_x, 1.0, -gradient_z).normalized()
			uvs[index] = Vector2(x / 12.0, z / 12.0)

	for z_index in range(rows - 1):
		for x_index in range(columns - 1):
			var index := z_index * columns + x_index
			var next_row := index + columns
			_append_terrain_triangle(indices, index, index + 1, next_row)
			_append_terrain_triangle(indices, index + 1, next_row + 1, next_row)
			var first_slope := (normals[index].y + normals[next_row].y + normals[index + 1].y) / 3.0
			var second_slope := (normals[index + 1].y + normals[next_row].y + normals[next_row + 1].y) / 3.0
			var first_height := (vertices[index].y + vertices[next_row].y + vertices[index + 1].y) / 3.0
			var second_height := (vertices[index + 1].y + vertices[next_row].y + vertices[next_row + 1].y) / 3.0
			if first_slope < 0.92 or first_height > 26.0:
				_append_terrain_triangle(rock_indices, index, index + 1, next_row)
			else:
				_append_terrain_triangle(ground_indices, index, index + 1, next_row)
			if second_slope < 0.92 or second_height > 26.0:
				_append_terrain_triangle(rock_indices, index + 1, next_row + 1, next_row)
			else:
				_append_terrain_triangle(ground_indices, index + 1, next_row + 1, next_row)

	var terrain := StaticBody3D.new()
	terrain.name = "HeightfieldTerrain"
	var ground := MeshInstance3D.new()
	ground.name = "GrassAndSoil"
	ground.mesh = _build_surface_mesh(vertices, normals, uvs, ground_indices, _terrain_material())
	terrain.add_child(ground)
	var rock := MeshInstance3D.new()
	rock.name = "ExposedRock"
	rock.mesh = _build_surface_mesh(vertices, normals, uvs, rock_indices, _rock_material())
	terrain.add_child(rock)
	var collision := CollisionShape3D.new()
	collision.name = "TerrainCollision"
	var terrain_shape := _build_surface_mesh(vertices, normals, uvs, indices, null).create_trimesh_shape()
	terrain_shape.backface_collision = true
	collision.shape = terrain_shape
	terrain.add_child(collision)
	add_child(terrain)

func _append_terrain_triangle(indices: PackedInt32Array, first: int, second: int, third: int) -> void:
	indices.append(first)
	indices.append(second)
	indices.append(third)

func _terrain_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = load("res://assets/materials/terrain/Ground037_1K-JPG_Color.jpg")
	material.normal_enabled = true
	material.normal_texture = load("res://assets/materials/terrain/Ground037_1K-JPG_NormalGL.jpg")
	material.roughness_texture = load("res://assets/materials/terrain/Ground037_1K-JPG_Roughness.jpg")
	material.ao_enabled = true
	material.ao_texture = load("res://assets/materials/terrain/Ground037_1K-JPG_AmbientOcclusion.jpg")
	material.heightmap_enabled = true
	material.heightmap_texture = load("res://assets/materials/terrain/Ground037_1K-JPG_Displacement.jpg")
	material.heightmap_scale = 0.035
	material.roughness = 0.94
	material.uv1_scale = Vector3(1.0, 1.0, 1.0)
	material.albedo_color = Color(0.42, 0.50, 0.30)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return material

func _rock_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = load("res://assets/materials/rock/Rock030_1K-JPG_Color.jpg")
	material.normal_enabled = true
	material.normal_texture = load("res://assets/materials/rock/Rock030_1K-JPG_NormalGL.jpg")
	material.roughness_texture = load("res://assets/materials/rock/Rock030_1K-JPG_Roughness.jpg")
	material.ao_enabled = true
	material.ao_texture = load("res://assets/materials/rock/Rock030_1K-JPG_AmbientOcclusion.jpg")
	material.heightmap_enabled = true
	material.heightmap_texture = load("res://assets/materials/rock/Rock030_1K-JPG_Displacement.jpg")
	material.heightmap_scale = 0.025
	material.roughness = 0.88
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return material

func _build_route() -> void:
	route = Curve3D.new()
	route.bake_interval = 2.0
	var stations := int(ROUTE_LENGTH / ROUTE_STEP)
	var points: Array[Vector3] = []
	for index in range(stations + 1):
		var station := float(index) * ROUTE_STEP
		var x := 42.0 * sin(station * 0.0018) + 14.0 * sin(station * 0.005)
		var z := ROUTE_LENGTH * 0.5 - station
		points.append(Vector3(x, _terrain_height(x, z) + ROAD_TERRAIN_CLEARANCE, z))

	for index in range(points.size()):
		var tangent: Vector3
		if index == 0:
			tangent = points[1] - points[0]
		elif index == points.size() - 1:
			tangent = points[index] - points[index - 1]
		else:
			tangent = (points[index + 1] - points[index - 1]) * 0.5
		var handle := tangent / 3.0
		route.add_point(points[index], -handle, handle)
	var path := Path3D.new()
	path.name = "DrivableRoute"
	path.curve = route
	add_child(path)

func _build_road() -> void:
	var length := route.get_baked_length()
	var road_root := Node3D.new()
	road_root.name = "SplineRoad"
	add_child(road_root)

	_add_road_surface(road_root, -ROAD_HALF_WIDTH, ROAD_HALF_WIDTH, _asphalt_material(), "Asphalt", true)
	for section in [[0.0, 1320.0], [2680.0, length]]:
		_add_road_surface(road_root, -(ROAD_HALF_WIDTH + SHOULDER_WIDTH), -ROAD_HALF_WIDTH, _asphalt_material(), "LeftShoulder", true, section[0], section[1])
		_add_road_surface(road_root, ROAD_HALF_WIDTH, ROAD_HALF_WIDTH + SHOULDER_WIDTH, _asphalt_material(), "RightShoulder", true, section[0], section[1])
		_add_road_line(road_root, -ROAD_HALF_WIDTH + 0.18, 0.075, Color(0.88, 0.88, 0.83), 0.0, section[1] - section[0], "LeftEdgeLine", section[0])
		_add_road_line(road_root, ROAD_HALF_WIDTH - 0.18, 0.075, Color(0.88, 0.88, 0.83), 0.0, section[1] - section[0], "RightEdgeLine", section[0])
	_add_road_line(road_root, -0.13, 0.055, Color(0.91, 0.69, 0.12), 0.0, length, "CenterlineLeft")
	_add_road_line(road_root, 0.13, 0.055, Color(0.91, 0.69, 0.12), 0.0, length, "CenterlineRight")
	_add_road_line(road_root, 0.0, 0.045, Color(0.91, 0.91, 0.88), 4.0, length, "LaneDashes")
	_build_highway_section(road_root)
	_build_guardrails(road_root, length)

func _build_highway_section(parent: Node3D) -> void:
	var start_distance := 1320.0
	var end_distance := 2680.0
	for side_sign: float in [-1.0, 1.0]:
		var inner: float = 3.55 * side_sign
		var outer: float = 7.1 * side_sign
		_add_road_surface(parent, minf(inner, outer), maxf(inner, outer), _asphalt_material(), "HighwayLane", true, start_distance, end_distance)
		var shoulder_inner: float = 7.1 * side_sign
		var shoulder_outer: float = 8.9 * side_sign
		_add_road_surface(parent, minf(shoulder_inner, shoulder_outer), maxf(shoulder_inner, shoulder_outer), _asphalt_material(), "HighwayShoulder", true, start_distance, end_distance)
		_add_road_line(parent, side_sign * 3.55, 0.055, Color(0.91, 0.91, 0.88), 4.0, end_distance - start_distance, "HighwayLaneDivider", start_distance)
		_add_road_line(parent, side_sign * 7.0, 0.075, Color(0.88, 0.88, 0.83), 0.0, end_distance - start_distance, "HighwayEdgeLine", start_distance)

	var median := BoxMesh.new()
	median.size = Vector3(0.65, 0.55, 8.35)
	var median_material := StandardMaterial3D.new()
	median_material.albedo_color = Color(0.56, 0.57, 0.55)
	median_material.roughness = 0.88
	median.material = median_material
	var median_instances := MultiMeshInstance3D.new()
	median_instances.name = "HighwayConcreteMedian"
	median_instances.multimesh = _make_segment_multimesh(median, start_distance, end_distance, 8.0, 0.38)
	parent.add_child(median_instances)

func _build_intersections() -> void:
	var road_root := get_node("SplineRoad")
	var main_route := route
	auxiliary_routes.clear()
	for station: float in [1100.0, 2920.0]:
		var center: Vector3 = main_route.sample_baked(station, true)
		var tangent := _curve_tangent(main_route, station)
		var side := Vector3(-tangent.z, 0.0, tangent.x).normalized()
		var branch := Curve3D.new()
		branch.bake_interval = 2.0
		var branch_points: Array[Vector3] = []
		var lateral := -180.0
		while lateral <= 180.0:
			var position: Vector3 = center + side * lateral
			position.y = center.y if is_zero_approx(lateral) else _terrain_height(position.x, position.z) + ROAD_TERRAIN_CLEARANCE
			branch_points.append(position)
			lateral += 20.0
		for index in range(branch_points.size()):
			var tangent_vector: Vector3
			if index == 0:
				tangent_vector = branch_points[1] - branch_points[0]
			elif index == branch_points.size() - 1:
				tangent_vector = branch_points[index] - branch_points[index - 1]
			else:
				tangent_vector = (branch_points[index + 1] - branch_points[index - 1]) * 0.5
			branch.add_point(branch_points[index], -tangent_vector / 3.0, tangent_vector / 3.0)
		auxiliary_routes.append(branch)
		route = branch
		var junction_name := "Intersection_%d" % int(station)
		var branch_path := Path3D.new()
		branch_path.name = junction_name + "_Path"
		branch_path.curve = branch
		road_root.add_child(branch_path)
		_add_road_surface(road_root, -ROAD_HALF_WIDTH, ROAD_HALF_WIDTH, _asphalt_material(), junction_name + "_Road", true)
		_add_road_surface(road_root, -(ROAD_HALF_WIDTH + SHOULDER_WIDTH), -ROAD_HALF_WIDTH, _asphalt_material(), junction_name + "_ShoulderLeft", true)
		_add_road_surface(road_root, ROAD_HALF_WIDTH, ROAD_HALF_WIDTH + SHOULDER_WIDTH, _asphalt_material(), junction_name + "_ShoulderRight", true)
		_add_road_line(road_root, -ROAD_HALF_WIDTH + 0.18, 0.075, Color(0.88, 0.88, 0.83), 0.0, branch.get_baked_length(), junction_name + "_EdgeLeft")
		_add_road_line(road_root, ROAD_HALF_WIDTH - 0.18, 0.075, Color(0.88, 0.88, 0.83), 0.0, branch.get_baked_length(), junction_name + "_EdgeRight")

	var connector := Curve3D.new()
	connector.bake_interval = 2.0
	var connector_points: Array[Vector3] = []
	var station := 1100.0
	while station < 2920.0:
		connector_points.append(_side_road_point(main_route, station, 180.0))
		station += 20.0
	connector_points.append(_side_road_point(main_route, 2920.0, 180.0))
	for index in range(connector_points.size()):
		var tangent_vector: Vector3
		if index == 0:
			tangent_vector = connector_points[1] - connector_points[0]
		elif index == connector_points.size() - 1:
			tangent_vector = connector_points[index] - connector_points[index - 1]
		else:
			tangent_vector = (connector_points[index + 1] - connector_points[index - 1]) * 0.5
		connector.add_point(connector_points[index], -tangent_vector / 3.0, tangent_vector / 3.0)

	auxiliary_routes.append(connector)
	var connector_path := Path3D.new()
	connector_path.name = "SideRoadConnector_Path"
	connector_path.curve = connector
	road_root.add_child(connector_path)
	route = connector
	var connector_length := connector.get_baked_length()
	_add_road_surface(road_root, -ROAD_HALF_WIDTH, ROAD_HALF_WIDTH, _asphalt_material(), "SideRoadConnector", true)
	_add_road_surface(road_root, -(ROAD_HALF_WIDTH + SHOULDER_WIDTH), -ROAD_HALF_WIDTH, _asphalt_material(), "SideRoadShoulderLeft", true)
	_add_road_surface(road_root, ROAD_HALF_WIDTH, ROAD_HALF_WIDTH + SHOULDER_WIDTH, _asphalt_material(), "SideRoadShoulderRight", true)
	_add_road_line(road_root, -ROAD_HALF_WIDTH + 0.18, 0.075, Color(0.88, 0.88, 0.83), 0.0, connector_length, "SideRoadEdgeLeft")
	_add_road_line(road_root, ROAD_HALF_WIDTH - 0.18, 0.075, Color(0.88, 0.88, 0.83), 0.0, connector_length, "SideRoadEdgeRight")
	_add_road_line(road_root, 0.0, 0.055, Color(0.91, 0.91, 0.88), 4.0, connector_length, "SideRoadCenterline")
	route = main_route

func _side_road_point(main_route: Curve3D, distance: float, lateral_offset: float) -> Vector3:
	var center := main_route.sample_baked(distance, true)
	var tangent := _curve_tangent(main_route, distance)
	var side := Vector3(-tangent.z, 0.0, tangent.x).normalized()
	var point := center + side * lateral_offset
	point.y = _terrain_height(point.x, point.z) + ROAD_TERRAIN_CLEARANCE
	return point

func _build_settlement() -> void:
	var paths := [
		"res://assets/environment/building-a.glb",
		"res://assets/environment/building-b.glb",
		"res://assets/environment/building-c.glb"
	]
	var scenes: Array[PackedScene] = []
	for path in paths:
		var scene := load(path) as PackedScene
		if scene == null:
			push_error("Required settlement building could not be loaded: " + path)
			continue
		scenes.append(scene)
	if scenes.is_empty():
		return

	var route_length := route.get_baked_length()
	var building_index := 0
	for station: float in [760.0, 900.0, 1250.0, 1380.0, 2640.0, 2780.0, 3150.0, 3290.0]:
		if station > route_length - 60.0:
			continue
		var point := route.sample_baked(station, true)
		var tangent := _route_tangent(station)
		var side := Vector3(-tangent.z, 0.0, tangent.x).normalized()
		for side_sign: float in [-1.0, 1.0]:
			var lateral := 26.0 + float((building_index % 3) * 12)
			var position := point + side * side_sign * lateral
			var scene := scenes[building_index % scenes.size()]
			var building := scene.instantiate()
			building.name = "CountrysideBuilding"
			building.position = position
			building.position.y = _terrain_height(position.x, position.z)
			building.rotation.y = atan2(-tangent.x, -tangent.z) + (PI * 0.5 if side_sign > 0.0 else -PI * 0.5)
			building.scale = Vector3.ONE * 1.45
			add_child(building)
			building_index += 1

func _build_indian_landmarks() -> void:
	var landmarks := Node3D.new()
	landmarks.name = "IndianLandmarks"
	add_child(landmarks)

	# Petrol Pump near highway start (left shoulder)
	var pump_dist := route.get_baked_length() * 0.5 + 85.0
	var p_pos := route.sample_baked(pump_dist, true)
	var p_tan := _route_tangent(pump_dist)
	var p_side := Vector3(-p_tan.z, 0.0, p_tan.x).normalized()
	var pump_root := Node3D.new()
	pump_root.name = "IndianPetrolPump"
	pump_root.position = p_pos - p_side * 14.5
	pump_root.basis = Basis.looking_at(p_tan, Vector3.UP)
	landmarks.add_child(pump_root)

	var canopy := MeshInstance3D.new()
	var canopy_mesh := BoxMesh.new()
	canopy_mesh.size = Vector3(11.0, 0.45, 16.0)
	var canopy_mat := StandardMaterial3D.new()
	canopy_mat.albedo_color = Color(0.82, 0.14, 0.14)
	canopy_mat.roughness = 0.4
	canopy_mesh.material = canopy_mat
	canopy.mesh = canopy_mesh
	canopy.position = Vector3(0.0, 4.4, 0.0)
	pump_root.add_child(canopy)

	for px in [-4.2, 4.2]:
		for pz in [-5.5, 5.5]:
			var pillar := MeshInstance3D.new()
			var p_mesh := BoxMesh.new()
			p_mesh.size = Vector3(0.45, 4.4, 0.45)
			var p_mat := StandardMaterial3D.new()
			p_mat.albedo_color = Color(0.9, 0.9, 0.92)
			p_mesh.material = p_mat
			pillar.mesh = p_mesh
			pillar.position = Vector3(px, 2.2, pz)
			pump_root.add_child(pillar)

	# EV Charging Station further along route
	var ev_dist := route.get_baked_length() * 0.5 + 220.0
	var e_pos := route.sample_baked(ev_dist, true)
	var e_tan := _route_tangent(ev_dist)
	var e_side := Vector3(-e_tan.z, 0.0, e_tan.x).normalized()
	var ev_root := Node3D.new()
	ev_root.name = "EVChargingStation"
	ev_root.position = e_pos - e_side * 13.5
	ev_root.basis = Basis.looking_at(e_tan, Vector3.UP)
	landmarks.add_child(ev_root)

	var ev_canopy := MeshInstance3D.new()
	var ev_mesh := BoxMesh.new()
	ev_mesh.size = Vector3(8.5, 0.35, 12.0)
	var ev_mat := StandardMaterial3D.new()
	ev_mat.albedo_color = Color(0.08, 0.58, 0.48)
	ev_mat.roughness = 0.35
	ev_mesh.material = ev_mat
	ev_canopy.mesh = ev_mesh
	ev_canopy.position = Vector3(0.0, 3.8, 0.0)
	ev_root.add_child(ev_canopy)

func _build_roadside_foliage() -> void:
	var tree_scene := load("res://assets/environment/tree.glb") as PackedScene
	if tree_scene == null:
		return
	var sample_tree := tree_scene.instantiate()
	var tree_mesh: Mesh = null
	var queue: Array[Node] = [sample_tree]
	while not queue.is_empty():
		var n: Node = queue.pop_front()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			tree_mesh = (n as MeshInstance3D).mesh
			break
		for c in n.get_children():
			queue.append(c)
	sample_tree.queue_free()
	if tree_mesh == null:
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	var transforms: Array[Transform3D] = []
	var total_len := route.get_baked_length()
	var d := 20.0
	while d < total_len - 20.0:
		var pt := route.sample_baked(d, true)
		var tan := _route_tangent(d)
		var side := Vector3(-tan.z, 0.0, tan.x).normalized()
		for s in [-1.0, 1.0]:
			var offset: float = float(s) * rng.randf_range(15.0, 34.0)
			var pos: Vector3 = pt + side * offset
			pos.y = _terrain_height(pos.x, pos.z) - 0.15
			var sc := rng.randf_range(1.25, 2.25)
			var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc)
			transforms.append(Transform3D(b, pos))
		d += 28.0

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = tree_mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "InstancedRoadsideTrees"
	mmi.multimesh = mm
	add_child(mmi)

func _build_reflection_probe() -> void:
	var probe := ReflectionProbe.new()
	probe.name = "RoadsideReflectionProbe"
	probe.position = route.sample_baked(ROUTE_LENGTH * 0.5, true)
	probe.position.y += 4.0
	probe.size = Vector3(64.0, 24.0, 64.0)
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.origin_offset = Vector3(0.0, 1.5, 0.0)
	add_child(probe)

func _asphalt_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = load("res://assets/materials/asphalt/Asphalt013_1K-JPG_Color.jpg")
	material.normal_enabled = true
	material.normal_texture = load("res://assets/materials/asphalt/Asphalt013_1K-JPG_NormalGL.jpg")
	material.normal_scale = 1.25
	material.roughness_texture = load("res://assets/materials/asphalt/Asphalt013_1K-JPG_Roughness.jpg")
	material.heightmap_enabled = true
	material.heightmap_texture = load("res://assets/materials/asphalt/Asphalt013_1K-JPG_Displacement.jpg")
	material.heightmap_scale = 0.012
	material.roughness = 0.89
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.albedo_color = Color(0.62, 0.64, 0.66).lerp(Color(0.32, 0.35, 0.38), _road_wetness)
	_asphalt_materials.append(material)
	return material

func _add_road_surface(parent: Node3D, left: float, right: float, material: Material, surface_name: String, collision: bool, start_distance: float = 0.0, end_distance: float = -1.0) -> void:
	var actual_end := route.get_baked_length() if end_distance < 0.0 else minf(end_distance, route.get_baked_length())
	var mesh := _ribbon_mesh(left, right, start_distance, actual_end, material)
	var body := StaticBody3D.new()
	body.name = surface_name
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	body.add_child(instance)
	if collision:
		var collider := CollisionShape3D.new()
		collider.name = "RoadCollision"
		var road_shape := mesh.create_trimesh_shape()
		road_shape.backface_collision = true
		collider.shape = road_shape
		body.add_child(collider)
	parent.add_child(body)

func _ribbon_mesh(left: float, right: float, start_distance: float, end_distance: float, material: Material) -> ArrayMesh:
	var sample_count := maxi(2, int(ceil((end_distance - start_distance) / ROAD_SAMPLE_STEP)) + 1)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for index in range(sample_count):
		var distance := minf(start_distance + float(index) * ROAD_SAMPLE_STEP, end_distance)
		var point := route.sample_baked(distance, true)
		var tangent := _route_tangent(distance)
		var side := Vector3(-tangent.z, 0.0, tangent.x).normalized()
		var normal := side.cross(tangent).normalized()
		vertices.append(point + side * left + normal * 0.035)
		vertices.append(point + side * right + normal * 0.035)
		normals.append(normal)
		normals.append(normal)
		uvs.append(Vector2(0.0, distance / 4.0))
		uvs.append(Vector2((right - left) / 4.0, distance / 4.0))
		if index < sample_count - 1:
			var base := index * 2
			indices.append_array(PackedInt32Array([
				base, base + 2, base + 1,
				base + 1, base + 2, base + 3
			]))
	return _mesh_from_arrays(vertices, normals, uvs, indices, material)

func _add_road_line(parent: Node3D, lateral_offset: float, half_width: float, color: Color, dash_length: float, end_distance: float, line_name: String, start_distance: float = 0.0) -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var interval := dash_length + 7.0 if dash_length > 0.0 else ROAD_SAMPLE_STEP
	var section_end := minf(start_distance + end_distance, route.get_baked_length()) if start_distance > 0.0 else minf(end_distance, route.get_baked_length())
	var cursor := start_distance
	while cursor < section_end:
		var segment_length := dash_length if dash_length > 0.0 else ROAD_SAMPLE_STEP
		var segment_end := minf(cursor + segment_length, section_end)
		_append_line_quad(vertices, normals, uvs, indices, cursor, segment_end, lateral_offset, half_width)
		cursor += interval

	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	var mesh := _mesh_from_arrays(vertices, normals, uvs, indices, material)
	var instance := MeshInstance3D.new()
	instance.name = line_name
	instance.mesh = mesh
	parent.add_child(instance)

func _append_line_quad(vertices: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array, start_distance: float, end_distance: float, offset: float, half_width: float) -> void:
	var start_point := route.sample_baked(start_distance, true)
	var end_point := route.sample_baked(end_distance, true)
	var start_tangent := _route_tangent(start_distance)
	var end_tangent := _route_tangent(end_distance)
	var start_side := Vector3(-start_tangent.z, 0.0, start_tangent.x).normalized()
	var end_side := Vector3(-end_tangent.z, 0.0, end_tangent.x).normalized()
	var start_normal := start_side.cross(start_tangent).normalized()
	var end_normal := end_side.cross(end_tangent).normalized()
	var base := vertices.size()
	vertices.append(start_point + start_side * (offset - half_width) + start_normal * 0.075)
	vertices.append(start_point + start_side * (offset + half_width) + start_normal * 0.075)
	vertices.append(end_point + end_side * (offset - half_width) + end_normal * 0.075)
	vertices.append(end_point + end_side * (offset + half_width) + end_normal * 0.075)
	for unused in range(4):
		normals.append(Vector3.UP)
	uvs.append(Vector2(0.0, start_distance))
	uvs.append(Vector2(1.0, start_distance))
	uvs.append(Vector2(0.0, end_distance))
	uvs.append(Vector2(1.0, end_distance))
	indices.append_array(PackedInt32Array([base, base + 1, base + 2, base + 1, base + 3, base + 2]))

func _build_guardrails(parent: Node3D, route_length: float) -> void:
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.13, 0.85, 0.13)
	var rail_mesh := BoxMesh.new()
	rail_mesh.size = Vector3(0.14, 0.22, 8.0)
	var rail_material := StandardMaterial3D.new()
	rail_material.albedo_color = Color(0.43, 0.46, 0.45)
	rail_material.metallic = 0.72
	rail_material.roughness = 0.36
	rail_mesh.material = rail_material
	post_mesh.material = rail_material
	for side_sign: float in [-1.0, 1.0]:
		var posts := MultiMeshInstance3D.new()
		posts.name = "GuardrailPosts"
		posts.multimesh = _make_guardrail_multimesh(post_mesh, side_sign, 8.0, route_length, 0.48)
		parent.add_child(posts)
		for height: float in [0.72, 1.02]:
			var rail := MultiMeshInstance3D.new()
			rail.name = "GuardrailBeam"
			rail.multimesh = _make_guardrail_multimesh(rail_mesh, side_sign, 8.0, route_length, height)
			parent.add_child(rail)

func _make_guardrail_multimesh(mesh: Mesh, side_sign: float, spacing: float, route_length: float, height: float) -> MultiMesh:
	var count := int(floor(route_length / spacing)) + 1
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = count
	for index in range(count):
		var distance := minf(float(index) * spacing, route_length)
		var point := route.sample_baked(distance, true)
		var tangent := _route_tangent(distance)
		var side := Vector3(-tangent.z, 0.0, tangent.x).normalized()
		var outer_road_width := 9.55 if distance >= 1320.0 and distance <= 2680.0 else ROAD_HALF_WIDTH + SHOULDER_WIDTH + 0.65
		var position := point + side * side_sign * outer_road_width
		position.y += height
		var yaw := atan2(-tangent.x, -tangent.z)
		var basis := Basis(Vector3.UP, yaw)
		multimesh.set_instance_transform(index, Transform3D(basis, position))
	return multimesh

func _make_segment_multimesh(mesh: Mesh, start_distance: float, end_distance: float, spacing: float, height: float) -> MultiMesh:
	var count := int(floor((end_distance - start_distance) / spacing)) + 1
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = count
	for index in range(count):
		var distance := start_distance + float(index) * spacing
		var point := route.sample_baked(distance, true)
		var tangent := _route_tangent(distance)
		var yaw := atan2(-tangent.x, -tangent.z)
		var position := point + Vector3.UP * height
		multimesh.set_instance_transform(index, Transform3D(Basis(Vector3.UP, yaw), position))
	return multimesh

func _route_tangent(distance: float) -> Vector3:
	return _curve_tangent(route, distance)

func _curve_tangent(curve: Curve3D, distance: float) -> Vector3:
	var before := curve.sample_baked(maxf(distance - 1.0, 0.0), true)
	var after := curve.sample_baked(minf(distance + 1.0, curve.get_baked_length()), true)
	return (after - before).normalized()

func _mesh_from_arrays(vertices: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array, material: Material) -> ArrayMesh:
	return _build_surface_mesh(vertices, normals, uvs, indices, material)

func _build_surface_mesh(vertices: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array, material: Material) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	if indices.is_empty():
		return mesh
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var surface_tool := SurfaceTool.new()
	surface_tool.create_from(mesh, 0)
	surface_tool.generate_tangents()
	var tangent_mesh := surface_tool.commit()
	if material != null:
		tangent_mesh.surface_set_material(0, material)
	return tangent_mesh

func _build_roadside() -> void:
	var tree_scene := load("res://assets/environment/tree.glb") as PackedScene
	if tree_scene == null:
		push_error("Required roadside tree asset could not be loaded.")
		return
	var prototype := tree_scene.instantiate()
	var mesh_nodes := prototype.find_children("*", "MeshInstance3D", true, false)
	var source_meshes: Array[Mesh] = []
	for node in mesh_nodes:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh != null:
			source_meshes.append(mesh_instance.mesh)
	if source_meshes.is_empty():
		push_error("Roadside tree asset contains no mesh instances.")
		prototype.free()
		return

	var placements: Array[Transform3D] = []
	for distance in range(30, int(route.get_baked_length()) - 30, 38):
		var point := route.sample_baked(float(distance), true)
		var tangent := _route_tangent(float(distance))
		var side := Vector3(-tangent.z, 0.0, tangent.x).normalized()
		for side_sign: float in [-1.0, 1.0]:
			var lateral := ROAD_HALF_WIDTH + SHOULDER_WIDTH + 12.0 + float((distance / 38) % 4) * 5.0
			var position := point + side * side_sign * lateral
			position.y = _terrain_height(position.x, position.z)
			var yaw := float((distance * 11) % 628) / 100.0
			placements.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * 1.8), position))

	for mesh in source_meshes:
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = mesh
		multimesh.instance_count = placements.size()
		for index in range(placements.size()):
			multimesh.set_instance_transform(index, placements[index])
		var trees := MultiMeshInstance3D.new()
		trees.name = "InstancedRoadsideTrees"
		trees.multimesh = multimesh
		add_child(trees)
	prototype.free()
