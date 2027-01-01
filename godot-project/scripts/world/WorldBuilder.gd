extends Node3D
class_name WorldBuilder

const ROUTE_LENGTH := 4000.0
const ROUTE_STEP := 20.0
const ROAD_TERRAIN_CLEARANCE := 0.85
const ROAD_HALF_WIDTH := 3.55
const SHOULDER_WIDTH := 1.8
const TERRAIN_HALF_WIDTH := 1120.0
const TERRAIN_HALF_LENGTH := 2300.0
const TERRAIN_STEP := 22.0
const ROAD_SAMPLE_STEP := 4.0

var route: Curve3D
var auxiliary_routes: Array[Curve3D] = []
var expansion_routes: Array[Dictionary] = []
var pois: Array[Dictionary] = []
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
var _night_lights: Array[Light3D] = []
var _stream_groups: Array[Dictionary] = []
var _road_wetness := 0.0
var _corridor_grid: Dictionary = {}
var _terrain_vertex_heights := PackedFloat32Array()
var time_hours := 9.5
var dynamic_time_enabled := false
var time_speed_hours_per_sec := 0.03
var dynamic_weather_enabled := false
var current_weather := WeatherType.CLEAR
var _target_wetness := 0.0
var _target_fog_density := 0.00048
var _target_fog_color := Color(0.64, 0.70, 0.74)
var _weather_cycle_timer := 0.0
var _thunder_timer := 9.0
var _thunder_flash := 0.0
var _base_sun_energy := 1.42
var exposure_override := -1.0

func build() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_build_environment()
	_build_route()
	_prepare_auxiliary_curves()
	_prepare_expansion_curves()
	_prepare_parking_access()
	_prepare_service_access()
	_cache_corridor_samples()
	_build_terrain()
	_build_road()
	_build_intersections()
	_build_expansion_roads()
	_build_settlement()
	_build_world_districts()
	_build_indian_landmarks()
	_build_roadside_foliage()
	_build_reflection_probe()

func get_total_network_length_m() -> float:
	var total := route.get_baked_length() if route != null else 0.0
	for aux in auxiliary_routes:
		total += aux.get_baked_length()
	for ex in expansion_routes:
		total += (ex["curve"] as Curve3D).get_baked_length()
	return total

func get_pois() -> Array[Dictionary]:
	return pois

func update_streaming(player_pos: Vector3) -> void:
	if _rain_particles != null and _rain_particles.emitting:
		_rain_particles.global_position = player_pos + Vector3.UP * 14.0
	for g in _stream_groups:
		var node := g["node"] as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var c: Vector3 = g["center"]
		node.visible = player_pos.distance_squared_to(c) <= 1350.0 * 1350.0

func get_start_position() -> Vector3:
	return route.sample_baked(ROUTE_LENGTH * 0.5, true)

func get_forward_at(distance: float) -> Vector3:
	return _curve_tangent(route, distance)

func _build_environment() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	day_sky = Sky.new()
	var panorama := PanoramaSkyMaterial.new()
	panorama.panorama = load("res://assets/environment/kloppenheim_06_puresky_1k.hdr")
	panorama.energy_multiplier = 0.72
	day_sky.sky_material = panorama
	night_sky = Sky.new()
	var night_material := ProceduralSkyMaterial.new()
	night_material.sky_top_color = Color(0.012, 0.022, 0.055)
	night_material.sky_horizon_color = Color(0.055, 0.075, 0.11)
	night_material.ground_bottom_color = Color(0.012, 0.018, 0.024)
	night_material.ground_horizon_color = Color(0.045, 0.06, 0.075)
	night_sky.sky_material = night_material
	environment.sky = day_sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.42
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 0.92
	environment.tonemap_white = 4.5
	environment.ssao_enabled = true
	environment.ssao_intensity = 1.25
	environment.ssr_enabled = false
	environment.sdfgi_enabled = false
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.64, 0.70, 0.74)
	environment.fog_density = 0.00048
	environment.fog_aerial_perspective = 0.28

	world_environment = WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)

	sun = DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.38
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 220.0
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-36.0, -34.0, 0.0)
	add_child(sun)

	_configure_terrain_noise()

func _configure_terrain_noise() -> void:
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

func is_night() -> bool:
	return world_environment != null and world_environment.environment != null and world_environment.environment.sky == night_sky

func _process(delta: float) -> void:
	if world_environment == null or world_environment.environment == null:
		return
	if dynamic_time_enabled:
		set_time_hours(time_hours + delta * time_speed_hours_per_sec)
	if dynamic_weather_enabled:
		_weather_cycle_timer += delta
		if _weather_cycle_timer >= 85.0:
			_weather_cycle_timer = 0.0
			var seq := [WeatherType.CLEAR, WeatherType.CLOUDY, WeatherType.LIGHT_RAIN, WeatherType.HEAVY_RAIN, WeatherType.THUNDERSTORM, WeatherType.FOG, WeatherType.CLOUDY]
			var idx := (seq.find(current_weather) + 1) % seq.size()
			set_weather(int(seq[idx]))
	# Smooth dynamic transition for fog & wet asphalt grip
	var env := world_environment.environment
	env.fog_density = move_toward(env.fog_density, _target_fog_density, delta * 0.0035)
	env.fog_light_color = env.fog_light_color.lerp(_target_fog_color, clampf(delta * 1.4, 0.0, 1.0))
	if absf(_road_wetness - _target_wetness) > 0.002:
		set_road_wetness(move_toward(_road_wetness, _target_wetness, delta * 1.35))
	# Thunderstorm lightning flashes
	if current_weather == WeatherType.THUNDERSTORM and sun != null:
		_thunder_timer -= delta
		if _thunder_timer <= 0.0:
			_thunder_timer = randf_range(6.5, 13.5)
			_thunder_flash = 1.0
		if _thunder_flash > 0.0:
			_thunder_flash = maxf(_thunder_flash - delta * 6.5, 0.0)
			sun.light_energy = _base_sun_energy + _thunder_flash * 2.8
		else:
			sun.light_energy = _base_sun_energy
	if exposure_override > 0.0:
		env.tonemap_exposure = exposure_override

func set_time_hours(h: float) -> void:
	time_hours = fposmod(h, 24.0)
	if world_environment == null or sun == null:
		return
	var is_nk := time_hours >= 18.4 or time_hours < 5.6
	set_night_mode(is_nk)
	if is_nk:
		_base_sun_energy = 0.08
		_target_fog_color = Color(0.045, 0.06, 0.09)
		return
	var day_frac := clampf((time_hours - 5.6) / 12.8, 0.0, 1.0)
	var pitch_deg := -lerpf(8.0, 68.0, sin(day_frac * PI))
	var yaw_deg := lerpf(-78.0, 78.0, day_frac)
	sun.rotation_degrees = Vector3(pitch_deg, yaw_deg, 0.0)
	if day_frac < 0.20:
		sun.light_color = Color(1.0, 0.68, 0.44).lerp(Color(1.0, 0.95, 0.86), day_frac / 0.20)
		_base_sun_energy = lerpf(0.95, 1.40, day_frac / 0.20)
		_target_fog_color = Color(0.72, 0.56, 0.48).lerp(Color(0.64, 0.70, 0.74), day_frac / 0.20)
	elif day_frac > 0.80:
		var sunset_t := (day_frac - 0.80) / 0.20
		sun.light_color = Color(1.0, 0.95, 0.86).lerp(Color(1.0, 0.52, 0.26), sunset_t)
		_base_sun_energy = lerpf(1.40, 0.92, sunset_t)
		_target_fog_color = Color(0.64, 0.70, 0.74).lerp(Color(0.68, 0.44, 0.36), sunset_t)
	else:
		sun.light_color = Color(1.0, 0.97, 0.90)
		_base_sun_energy = lerpf(1.38, 1.65, sin(day_frac * PI))
		_target_fog_color = Color(0.64, 0.70, 0.74)
	sun.light_energy = _base_sun_energy
	world_environment.environment.fog_light_color = _target_fog_color

func set_time_of_day(tod: int) -> void:
	if world_environment == null or sun == null:
		return
	match tod:
		TimeOfDay.SUNRISE:
			set_time_hours(6.0)
		TimeOfDay.MORNING:
			set_time_hours(9.5)
		TimeOfDay.AFTERNOON:
			set_time_hours(13.5)
		TimeOfDay.SUNSET:
			set_time_hours(17.9)
		TimeOfDay.NIGHT:
			set_time_hours(22.5)

func set_weather(weather: int) -> float:
	if world_environment == null:
		return 0.0
	current_weather = weather
	var wetness := 0.0
	var fog_d := 0.00048
	var rain_amount := 0
	match weather:
		WeatherType.CLEAR:
			wetness = 0.0
			fog_d = 0.00048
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
	_target_wetness = wetness
	_target_fog_density = fog_d
	_update_rain_particles(rain_amount)
	if DisplayServer.get_name() == "headless":
		world_environment.environment.fog_density = fog_d
		set_road_wetness(wetness)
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
		drop.size = Vector3(0.025, 0.72, 0.025)
		var drop_mat := StandardMaterial3D.new()
		drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		drop_mat.albedo_color = Color(0.78, 0.85, 0.94, 0.72)
		drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		drop.material = drop_mat
		_rain_particles.draw_pass_1 = drop
		_rain_particles.position = get_start_position() + Vector3.UP * 14.0
		add_child(_rain_particles)
	_rain_particles.amount = amount
	_rain_particles.emitting = true

func set_night_mode(enabled: bool) -> void:
	if world_environment == null or sun == null:
		return
	world_environment.environment.sky = night_sky if enabled else day_sky
	sun.light_energy = 0.08 if enabled else 1.42
	sun.light_color = Color(0.32, 0.42, 0.65) if enabled else Color(1.0, 0.95, 0.86)
	world_environment.environment.ambient_light_energy = 0.22 if enabled else 0.42
	world_environment.environment.fog_light_color = Color(0.045, 0.06, 0.09) if enabled else Color(0.64, 0.70, 0.74)
	for nl in _night_lights:
		if nl != null and is_instance_valid(nl):
			nl.visible = enabled

func set_road_wetness(wetness: float) -> void:
	_road_wetness = clampf(wetness, 0.0, 1.0)
	for material in _asphalt_materials:
		material.albedo_color = Color.WHITE.lerp(Color(0.55, 0.59, 0.63), _road_wetness)
		material.roughness = lerpf(0.89, 0.3, _road_wetness)

func _terrain_height(x: float, z: float) -> float:
	return terrain_noise.get_noise_2d(x, z) * 32.0 + ridge_noise.get_noise_2d(x, z) * 10.0

func _prepare_auxiliary_curves() -> void:
	auxiliary_routes.clear()
	for station: float in [1100.0, 2920.0]:
		var center: Vector3 = route.sample_baked(station, true)
		var tangent := _curve_tangent(route, station)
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
	var connector := Curve3D.new()
	connector.bake_interval = 2.0
	var connector_points: Array[Vector3] = []
	var station := 1100.0
	while station < 2920.0:
		connector_points.append(_side_road_point(route, station, 180.0))
		station += 20.0
	connector_points.append(_side_road_point(route, 2920.0, 180.0))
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

func _prepare_expansion_curves() -> void:
	expansion_routes.clear()
	var specs := [
		{"name": "WesternCityLoop", "d0": 750.0, "d1": 3150.0, "lat_peak": -480.0, "elev": 4.0},
		{"name": "MountainHairpinPass", "d0": 620.0, "d1": 3450.0, "lat_peak": -880.0, "elev": 22.0},
		{"name": "IndustrialCargoLoop", "d0": 950.0, "d1": 3080.0, "lat_peak": 560.0, "elev": 0.0},
		{"name": "VillageCountrysideRing", "d0": 420.0, "d1": 3580.0, "lat_peak": 340.0, "elev": 3.0},
		{"name": "CoastalOuterBypass", "d0": 320.0, "d1": 3760.0, "lat_peak": 780.0, "elev": 4.0},
		{"name": "HighlandForestCircuit", "d0": 380.0, "d1": 3680.0, "lat_peak": -680.0, "elev": 14.0},
		{"name": "CityCommercialDistrictLoop", "d0": 540.0, "d1": 1300.0, "lat_peak": -340.0, "elev": 1.5},
		{"name": "AgriculturalVillageCircuit", "d0": 2660.0, "d1": 3620.0, "lat_peak": 410.0, "elev": 3.5},
		{"name": "ExpresswayServiceBypass", "d0": 1320.0, "d1": 2680.0, "lat_peak": -230.0, "elev": 0.0},
	]
	for spec in specs:
		var c := Curve3D.new()
		c.bake_interval = 4.0
		var d0: float = spec["d0"]
		var d1: float = spec["d1"]
		var lat_peak: float = spec["lat_peak"]
		var elev: float = spec["elev"]
		var pts: Array[Vector3] = []
		var steps := 64
		for s in range(steps + 1):
			var u := float(s) / float(steps)
			var d := lerpf(d0, d1, u)
			var pt := route.sample_baked(d, true)
			var tan := _route_tangent(d)
			var side := Vector3(-tan.z, 0.0, tan.x).normalized()
			var profile := sin(u * PI)
			var wiggle := sin(u * TAU * 2.5) * 80.0 * profile
			var lateral := lat_peak * profile + wiggle
			var pos := pt + side * lateral
			# Blend the district approach to the main carriageway grade. A
			# one-metre switch in height created overlapping, stepped road
			# surfaces at shallow endpoint merges.
			var terrain_grade := _terrain_height(pos.x, pos.z) + ROAD_TERRAIN_CLEARANCE + elev * profile
			pos.y = lerpf(pt.y, terrain_grade, smoothstep(8.0, 45.0, absf(lateral)))
			pts.append(pos)
		for i in range(pts.size()):
			var tv: Vector3
			if i == 0:
				tv = pts[1] - pts[0]
			elif i == pts.size() - 1:
				tv = pts[i] - pts[i - 1]
			else:
				tv = (pts[i + 1] - pts[i - 1]) * 0.5
			c.add_point(pts[i], -tv / 3.0, tv / 3.0)
		expansion_routes.append({"name": spec["name"], "curve": c})

# Two signed, paved pull-off areas with real spline access and GPS endpoints.
func _prepare_parking_access() -> void:
	var specs := {
		"CityCommercialDistrictLoop": "Modern City Plaza Parking",
		"IndustrialCargoLoop": "Industrial Cargo Yard"
	}
	var access: Array[Dictionary] = []
	for ex in expansion_routes:
		var route_name: String = ex["name"]
		if not specs.has(route_name):
			continue
		var parent_curve := ex["curve"] as Curve3D
		var selected: Dictionary = {}
		for fraction: float in [0.5, 0.35, 0.65, 0.45, 0.55, 0.25, 0.75]:
			var station := parent_curve.get_baked_length() * fraction
			var start := parent_curve.sample_baked(station)
			var tangent := _curve_tangent(parent_curve, station)
			var side := Vector3(-tangent.z, 0.0, tangent.x).normalized()
			for sign_value: float in [-1.0, 1.0]:
				var outward := side * sign_value
				var end := start + outward * 52.0
				end.y = _terrain_height(end.x, end.z) + ROAD_TERRAIN_CLEARANCE
				if absf(end.y - start.y) > 4.0:
					continue
				# Check the complete access and both edges of the parking pad.
				var clear := true
				for distance: float in [12.0, 22.0, 32.0, 42.0, 52.0, 60.0]:
					for across: float in [-6.5, 0.0, 6.5]:
						var probe := start + outward * distance + tangent * across
						probe.y = lerpf(start.y, end.y, clampf(distance / 30.0, 0.0, 1.0))
						if _road_clearance(probe, parent_curve) < 13.0:
							clear = false
						if distance >= 22.0 and _horizontal_curve_clearance(probe, parent_curve) < 13.0:
							clear = false
				if not clear:
					continue
				var spur := Curve3D.new()
				spur.bake_interval = 1.0
				var last := start + outward * 60.0
				last.y = end.y
				var middle := start + outward * 32.0
				middle.y = end.y
				spur.add_point(start, Vector3.ZERO, outward * 10.0)
				spur.add_point(middle, -outward * 10.0, outward * 9.0)
				spur.add_point(last, -outward * 9.0)
				selected = {"name": route_name + "ParkingAccess", "curve": spur, "parking": true, "label": specs[route_name]}
				break
			if not selected.is_empty():
				break
		if not selected.is_empty():
			access.append(selected)
	expansion_routes.append_array(access)

# Service sites use genuine connected roads. Put all three along the service
# bypass, away from the tunnel, median and main expressway lanes.
func _prepare_service_access() -> void:
	var parent_curve: Curve3D
	for ex in expansion_routes:
		if ex["name"] == "ExpresswayServiceBypass":
			parent_curve = ex["curve"] as Curve3D
			break
	if parent_curve == null:
		return
	var specs := [
		{"name": "GarageAccess", "type": "garage", "label": "Highway Service Center", "fraction": 0.20},
		{"name": "FuelAccess", "type": "fuel", "label": "Indian Petrol Station", "fraction": 0.50},
		{"name": "ChargingAccess", "type": "ev", "label": "EV Fast-Charge Hub", "fraction": 0.80},
	]
	for spec in specs:
		var selected: Dictionary = {}
		for offset: float in [0.0, -0.04, 0.04, -0.08, 0.08, -0.12, 0.12]:
			var station := parent_curve.get_baked_length() * (float(spec["fraction"]) + offset)
			var start := parent_curve.sample_baked(station, true)
			var tangent := _curve_tangent(parent_curve, station)
			tangent.y = 0.0
			tangent = tangent.normalized()
			var side := Vector3(-tangent.z, 0.0, tangent.x)
			for sign_value: float in [-1.0, 1.0]:
				var outward := side * sign_value
				var end := start + outward * 74.0
				end.y = _terrain_height(end.x, end.z) + ROAD_TERRAIN_CLEARANCE
				if absf(end.y - start.y) > 5.0:
					continue
				# Verify the full corridor, apron and model foundation footprint.
				var clear := true
				for distance: float in [12.0, 24.0, 38.0, 52.0, 66.0, 78.0, 90.0, 102.0]:
					var half_width := 8.0 if distance < 70.0 else 14.0
					for across: float in [-half_width, 0.0, half_width]:
						var probe := start + outward * distance + tangent * across
						probe.y = lerpf(start.y, end.y, clampf(distance / 38.0, 0.0, 1.0))
						if _road_clearance(probe, parent_curve) < 13.0 or (distance >= 24.0 and _horizontal_curve_clearance(probe, parent_curve) < 13.0) or not _outside_service_sites(probe, 10.0):
							clear = false
				if not clear:
					continue
				var middle := start + outward * 38.0
				middle.y = end.y
				var spur := Curve3D.new()
				spur.bake_interval = 1.0
				spur.add_point(start, Vector3.ZERO, outward * 12.0)
				spur.add_point(middle, -outward * 12.0, outward * 11.0)
				spur.add_point(end, -outward * 11.0)
				var model_pos := end + outward * 15.0
				selected = {"name": spec["name"], "curve": spur, "service": spec["type"], "label": spec["label"], "model_pos": model_pos, "model_forward": -outward}
				break
			if not selected.is_empty():
				break
		if not selected.is_empty():
			expansion_routes.append(selected)
		else:
			push_warning("No safe service access site found for " + String(spec["label"]))

func _service_site(kind: String) -> Dictionary:
	for ex in expansion_routes:
		if ex.get("service", "") == kind:
			return ex
	return {}

func _outside_service_sites(pos: Vector3, margin: float = 0.0) -> bool:
	for ex in expansion_routes:
		if not ex.has("service"):
			continue
		var center: Vector3 = ex["model_pos"]
		if Vector2(pos.x - center.x, pos.z - center.z).length() < 19.0 + margin:
			return false
	return true

# A separate model foundation keeps station art above the terrain and out of
# the service bay. It is a static, collidable concrete block.
func _build_service_foundation(parent: Node3D, site: Dictionary, footprint: Vector2, height: float) -> Node3D:
	var center: Vector3 = site["model_pos"]
	var forward: Vector3 = site["model_forward"]
	var base := Node3D.new()
	base.name = String(site["name"]) + "_Facility"
	base.position = center + Vector3.UP * 0.025
	base.basis = Basis.looking_at(forward, Vector3.UP)
	parent.add_child(base)
	var depth := 2.0
	for x: float in [-footprint.x * 0.5, footprint.x * 0.5]:
		for z: float in [-footprint.y * 0.5, footprint.y * 0.5]:
			var p := base.transform * Vector3(x, 0, z)
			depth = maxf(depth, center.y - _terrain_surface_height(p.x, p.z) + 1.0)
	var concrete := StandardMaterial3D.new()
	concrete.albedo_color = Color(0.44, 0.45, 0.46)
	concrete.roughness = 0.94
	var slab := StaticBody3D.new()
	slab.name = "Foundation"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(footprint.x + 2.0, depth, footprint.y + 2.0)
	mesh.material = concrete
	var surface := MeshInstance3D.new()
	surface.mesh = mesh
	slab.add_child(surface)
	var slab_shape := CollisionShape3D.new()
	var slab_box := BoxShape3D.new()
	slab_box.size = mesh.size
	slab_shape.shape = slab_box
	slab.add_child(slab_shape)
	slab.position.y = -depth * 0.5
	base.add_child(slab)
	# Facility is deliberately outside the parking surface. Approximate solid
	# footprint prevents driving through the model (canopy interiors not modeled).
	var obstacle := StaticBody3D.new()
	obstacle.name = "FacilityCollision"
	var shape := CollisionShape3D.new()
	var hull := BoxShape3D.new()
	hull.size = Vector3(footprint.x, height, footprint.y)
	shape.shape = hull
	shape.position.y = height * 0.5
	obstacle.add_child(shape)
	base.add_child(obstacle)
	_register_stream_node(base, center)
	return base

func _horizontal_curve_clearance(point: Vector3, curve: Curve3D) -> float:
	var near := curve.get_closest_point(point)
	return Vector2(point.x - near.x, point.z - near.z).length()

func _road_clearance(point: Vector3, excluded: Curve3D = null) -> float:
	var best := INF
	if route != excluded:
		best = minf(best, _horizontal_curve_clearance(point, route))
	for aux in auxiliary_routes:
		if aux != excluded:
			best = minf(best, _horizontal_curve_clearance(point, aux))
	for ex in expansion_routes:
		var curve := ex["curve"] as Curve3D
		if curve != excluded:
			best = minf(best, _horizontal_curve_clearance(point, curve))
	return best

func _cache_corridor_samples() -> void:
	_corridor_grid.clear()
	var curves: Array[Curve3D] = []
	if route != null:
		curves.append(route)
	for aux in auxiliary_routes:
		curves.append(aux)
	for ex in expansion_routes:
		curves.append(ex["curve"] as Curve3D)
	for c in curves:
		var len := c.get_baked_length()
		var d := 0.0
		while true:
			var pt := c.sample_baked(minf(d, len), true)
			var cell := Vector2i(int(floor(pt.x / 64.0)), int(floor(pt.z / 64.0)))
			if not _corridor_grid.has(cell):
				_corridor_grid[cell] = PackedVector3Array()
			var arr: PackedVector3Array = _corridor_grid[cell]
			arr.append(pt)
			_corridor_grid[cell] = arr
			if d >= len:
				break
			d += 14.0

func _graded_terrain_height(x: float, z: float) -> float:
	var base := _terrain_height(x, z)
	if _corridor_grid.is_empty():
		return base
	var cx := int(floor(x / 64.0))
	var cz := int(floor(z / 64.0))
	var best_d2 := 1e12
	var best_y := base
	for ox in [-1, 0, 1]:
		for oz in [-1, 0, 1]:
			var cell := Vector2i(cx + ox, cz + oz)
			if not _corridor_grid.has(cell):
				continue
			var pts: PackedVector3Array = _corridor_grid[cell]
			for pt in pts:
				var dx := pt.x - x
				var dz := pt.z - z
				var d2 := dx * dx + dz * dz
				if d2 < best_d2:
					best_d2 = d2
					best_y = pt.y
	if best_d2 > 42.0 * 42.0:
		return base
	var dist := sqrt(best_d2)
	var bed_y := minf(base, best_y - 1.45)
	if dist <= 22.0:
		return bed_y
	var t := smoothstep(22.0, 42.0, dist)
	return lerpf(bed_y, base, t)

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
	_terrain_vertex_heights.resize(columns * rows)
	normals.resize(columns * rows)
	uvs.resize(columns * rows)

	for z_index in range(rows):
		var z := -TERRAIN_HALF_LENGTH + float(z_index) * TERRAIN_STEP
		for x_index in range(columns):
			var x := -TERRAIN_HALF_WIDTH + float(x_index) * TERRAIN_STEP
			var index := z_index * columns + x_index
			var height := _graded_terrain_height(x, z)
			var gradient_x := (_graded_terrain_height(x + 2.0, z) - _graded_terrain_height(x - 2.0, z)) * 0.25
			var gradient_z := (_graded_terrain_height(x, z + 2.0) - _graded_terrain_height(x, z - 2.0)) * 0.25
			vertices[index] = Vector3(x, height, z)
			_terrain_vertex_heights[index] = height
			normals[index] = Vector3(-gradient_x, 1.0, -gradient_z).normalized()
			uvs[index] = Vector2(x / 9.0, z / 9.0)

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
			if first_slope < 0.92 or first_height > 25.0:
				_append_terrain_triangle(rock_indices, index, index + 1, next_row)
			else:
				_append_terrain_triangle(ground_indices, index, index + 1, next_row)
			if second_slope < 0.92 or second_height > 25.0:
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

# Use the same triangular interpolation as the rendered/collision terrain.
# Sampling procedural noise at arbitrary prop positions can float or bury props.
func _terrain_surface_height(x: float, z: float) -> float:
	if _terrain_vertex_heights.is_empty():
		return _graded_terrain_height(x, z)
	var columns := int(TERRAIN_HALF_WIDTH * 2.0 / TERRAIN_STEP) + 1
	var rows := int(TERRAIN_HALF_LENGTH * 2.0 / TERRAIN_STEP) + 1
	var gx := clampf((x + TERRAIN_HALF_WIDTH) / TERRAIN_STEP, 0.0, float(columns - 1))
	var gz := clampf((z + TERRAIN_HALF_LENGTH) / TERRAIN_STEP, 0.0, float(rows - 1))
	var ix := mini(int(floor(gx)), columns - 2)
	var iz := mini(int(floor(gz)), rows - 2)
	var u := gx - ix
	var v := gz - iz
	var i := iz * columns + ix
	var a := _terrain_vertex_heights[i]
	var b := _terrain_vertex_heights[i + 1]
	var c := _terrain_vertex_heights[i + columns]
	var d := _terrain_vertex_heights[i + columns + 1]
	if u + v <= 1.0:
		return a + (b - a) * u + (c - a) * v
	return d + (c - d) * (1.0 - u) + (b - d) * (1.0 - v)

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
	material.heightmap_scale = 0.03
	material.roughness = 0.96
	material.metallic = 0.0
	material.metallic_specular = 0.06
	material.uv1_scale = Vector3(1.0, 1.0, 1.0)
	material.albedo_color = Color(0.54, 0.56, 0.40)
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
	material.roughness = 0.89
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
		_add_road_surface(road_root, -(ROAD_HALF_WIDTH + SHOULDER_WIDTH), -ROAD_HALF_WIDTH, _shoulder_material(), "LeftShoulder", true, section[0], section[1])
		_add_road_surface(road_root, ROAD_HALF_WIDTH, ROAD_HALF_WIDTH + SHOULDER_WIDTH, _shoulder_material(), "RightShoulder", true, section[0], section[1])
		_add_road_line(road_root, -ROAD_HALF_WIDTH + 0.18, 0.075, Color(0.90, 0.90, 0.85), 0.0, section[1] - section[0], "LeftEdgeLine", section[0])
		_add_road_line(road_root, ROAD_HALF_WIDTH - 0.18, 0.075, Color(0.90, 0.90, 0.85), 0.0, section[1] - section[0], "RightEdgeLine", section[0])
	_add_road_line(road_root, -0.13, 0.055, Color(0.93, 0.72, 0.12), 0.0, length, "CenterlineLeft")
	_add_road_line(road_root, 0.13, 0.055, Color(0.93, 0.72, 0.12), 0.0, length, "CenterlineRight")
	_add_road_line(road_root, 0.0, 0.045, Color(0.92, 0.92, 0.89), 4.0, length, "LaneDashes")
	_build_highway_section(road_root)
	_build_road_skirts(road_root, length)
	_build_guardrails(road_root, length)
	_build_tunnel_and_bridge(road_root)

func _build_road_skirts(parent: Node3D, route_length: float) -> void:
	# Grounded sloped gravel/earth embankment along outer edges so road never shows a seam over terrain
	var skirt_mat := StandardMaterial3D.new()
	skirt_mat.albedo_texture = load("res://assets/materials/terrain/Ground037_1K-JPG_Color.jpg")
	skirt_mat.roughness = 0.96
	skirt_mat.albedo_color = Color(0.46, 0.45, 0.36)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for side_sign: float in [-1.0, 1.0]:
		var sample_count := int(ceil(route_length / 8.0)) + 1
		var start_v := vertices.size()
		for i in range(sample_count):
			var d := minf(float(i) * 8.0, route_length)
			var pt := route.sample_baked(d, true)
			var tan := _route_tangent(d)
			var side := Vector3(-tan.z, 0.0, tan.x).normalized()
			var inner_w: float = (8.9 if (d >= 1320.0 and d <= 2680.0) else (ROAD_HALF_WIDTH + SHOULDER_WIDTH)) * side_sign
			var outer_w: float = inner_w + 3.2 * side_sign
			vertices.append(pt + side * inner_w + Vector3.UP * 0.01)
			var outer := pt + side * outer_w
			outer.y = _terrain_surface_height(outer.x, outer.z) - 0.03
			vertices.append(outer)
			var n: Vector3 = (side * side_sign * 0.45 + Vector3.UP).normalized()
			normals.append(n)
			normals.append(n)
			uvs.append(Vector2(0.0, d / 6.0))
			uvs.append(Vector2(1.0, d / 6.0))
			if i < sample_count - 1:
				var base := start_v + i * 2
				if side_sign > 0.0:
					indices.append_array(PackedInt32Array([base, base + 2, base + 1, base + 1, base + 2, base + 3]))
				else:
					indices.append_array(PackedInt32Array([base, base + 1, base + 2, base + 1, base + 3, base + 2]))
	var skirt := MeshInstance3D.new()
	skirt.name = "RoadEmbankmentSkirts"
	skirt.mesh = _build_surface_mesh(vertices, normals, uvs, indices, skirt_mat)
	parent.add_child(skirt)

func _build_highway_section(parent: Node3D) -> void:
	var start_distance := 1320.0
	var end_distance := 2680.0
	for side_sign: float in [-1.0, 1.0]:
		var inner: float = 3.55 * side_sign
		var outer: float = 7.1 * side_sign
		_add_road_surface(parent, minf(inner, outer), maxf(inner, outer), _asphalt_material(), "HighwayLane", true, start_distance, end_distance)
		var shoulder_inner: float = 7.1 * side_sign
		var shoulder_outer: float = 8.9 * side_sign
		_add_road_surface(parent, minf(shoulder_inner, shoulder_outer), maxf(shoulder_inner, shoulder_outer), _shoulder_material(), "HighwayShoulder", true, start_distance, end_distance)
		_add_road_line(parent, side_sign * 3.55, 0.085, Color(0.94, 0.94, 0.90), 4.0, end_distance - start_distance, "HighwayLaneDivider", start_distance)
		_add_road_line(parent, side_sign * 7.0, 0.095, Color(0.92, 0.92, 0.87), 0.0, end_distance - start_distance, "HighwayEdgeLine", start_distance)

	# Continuous slope-aligned Jersey concrete median barrier
	var median := BoxMesh.new()
	median.size = Vector3(0.58, 0.68, 6.2)
	var median_material := StandardMaterial3D.new()
	median_material.albedo_color = Color(0.47, 0.48, 0.46)
	median_material.roughness = 0.90
	median.material = median_material
	var median_instances := MultiMeshInstance3D.new()
	median_instances.name = "HighwayConcreteMedian"
	median_instances.multimesh = _make_segment_multimesh(median, start_distance, end_distance, 6.0, 0.30)
	parent.add_child(median_instances)

	# Yellow reflective hazard strips atop median every 36m
	var hazard := BoxMesh.new()
	hazard.size = Vector3(0.62, 0.10, 1.4)
	var hazard_mat := StandardMaterial3D.new()
	hazard_mat.albedo_color = Color(0.92, 0.68, 0.06)
	hazard_mat.roughness = 0.42
	hazard.material = hazard_mat
	var hazard_mm := MultiMeshInstance3D.new()
	hazard_mm.name = "HighwayMedianReflectors"
	hazard_mm.multimesh = _make_segment_multimesh(hazard, start_distance, end_distance, 36.0, 0.66)
	parent.add_child(hazard_mm)

func _build_tunnel_and_bridge(parent: Node3D) -> void:
	var arch_mat := StandardMaterial3D.new()
	arch_mat.albedo_color = Color(0.40, 0.41, 0.39)
	arch_mat.roughness = 0.88
	var tile_mat := StandardMaterial3D.new()
	tile_mat.albedo_color = Color(0.74, 0.72, 0.66)
	tile_mat.roughness = 0.62

	# Concrete Highway Arch Tunnel with earthen/rock portal berms (d = 2160..2260)
	var rock_mat := _rock_material()
	var d := 2160.0
	while d <= 2256.0:
		var pt := route.sample_baked(d, true)
		var tan := _route_tangent(d)
		var seg := Node3D.new()
		seg.name = "TunnelSeg_%d" % int(d)
		seg.position = pt
		seg.basis = Basis.looking_at(tan, Vector3.UP)
		parent.add_child(seg)

		for side_x in [-9.2, 9.2]:
			var wall := MeshInstance3D.new()
			var wbox := BoxMesh.new()
			wbox.size = Vector3(0.75, 5.4, 8.2)
			wbox.material = tile_mat
			wall.mesh = wbox
			wall.position = Vector3(side_x, 2.6, 0.0)
			seg.add_child(wall)

			# Flanking rock hillside berm outside carriageway so tunnel blends into mountains
			var berm := MeshInstance3D.new()
			var bbox := BoxMesh.new()
			bbox.size = Vector3(11.0, 7.2, 8.6)
			bbox.material = rock_mat
			berm.mesh = bbox
			berm.position = Vector3(side_x + (5.2 if side_x > 0.0 else -5.2), 2.5, 0.0)
			berm.rotation_degrees = Vector3(0.0, 0.0, -18.0 if side_x > 0.0 else 18.0)
			seg.add_child(berm)

		var roof := MeshInstance3D.new()
		var rbox := BoxMesh.new()
		rbox.size = Vector3(19.2, 1.1, 8.2)
		rbox.material = arch_mat
		roof.mesh = rbox
		roof.position = Vector3(0.0, 5.6, 0.0)
		seg.add_child(roof)

		var top_berm := MeshInstance3D.new()
		var tbox := BoxMesh.new()
		tbox.size = Vector3(23.5, 1.2, 8.4)
		tbox.material = rock_mat
		top_berm.mesh = tbox
		top_berm.position = Vector3(0.0, 6.45, 0.0)
		seg.add_child(top_berm)

		if int(d) % 24 == 0:
			var lamp := OmniLight3D.new()
			lamp.light_color = Color(1.0, 0.82, 0.52)
			lamp.light_energy = 1.6
			lamp.omni_range = 18.0
			lamp.position = Vector3(0.0, 4.9, 0.0)
			seg.add_child(lamp)
		d += 8.0

	# Highway Bridge Parapets & Piers (d = 1520..1620)
	var bd := 1520.0
	while bd <= 1620.0:
		var pt := route.sample_baked(bd, true)
		var tan := _route_tangent(bd)
		var seg := Node3D.new()
		seg.name = "BridgePier_%d" % int(bd)
		seg.position = pt
		seg.basis = Basis.looking_at(tan, Vector3.UP)
		parent.add_child(seg)
		for sx in [-8.2, 8.2]:
			var pier := MeshInstance3D.new()
			var pbox := BoxMesh.new()
			pbox.size = Vector3(1.1, 10.0, 2.2)
			pbox.material = arch_mat
			pier.mesh = pbox
			pier.position = Vector3(sx, -5.0, 0.0)
			seg.add_child(pier)
		bd += 25.0

func _build_intersections() -> void:
	var road_root := get_node("SplineRoad")
	var main_route := route
	var stations := [1100.0, 2920.0]
	for idx in range(stations.size()):
		var branch := auxiliary_routes[idx]
		route = branch
		var junction_name := "Intersection_%d" % int(stations[idx])
		var branch_path := Path3D.new()
		branch_path.name = junction_name + "_Path"
		branch_path.curve = branch
		road_root.add_child(branch_path)
		_add_road_surface(road_root, -ROAD_HALF_WIDTH, ROAD_HALF_WIDTH, _asphalt_material(), junction_name + "_Road", true)
		_add_road_surface(road_root, -(ROAD_HALF_WIDTH + SHOULDER_WIDTH), -ROAD_HALF_WIDTH, _shoulder_material(), junction_name + "_ShoulderLeft", true)
		_add_road_surface(road_root, ROAD_HALF_WIDTH, ROAD_HALF_WIDTH + SHOULDER_WIDTH, _shoulder_material(), junction_name + "_ShoulderRight", true)
		_add_road_line(road_root, -ROAD_HALF_WIDTH + 0.18, 0.075, Color(0.90, 0.90, 0.85), 0.0, branch.get_baked_length(), junction_name + "_EdgeLeft")
		_add_road_line(road_root, ROAD_HALF_WIDTH - 0.18, 0.075, Color(0.90, 0.90, 0.85), 0.0, branch.get_baked_length(), junction_name + "_EdgeRight")

	var connector := auxiliary_routes[2]
	var connector_path := Path3D.new()
	connector_path.name = "SideRoadConnector_Path"
	connector_path.curve = connector
	road_root.add_child(connector_path)
	route = connector
	var connector_length := connector.get_baked_length()
	_add_road_surface(road_root, -ROAD_HALF_WIDTH, ROAD_HALF_WIDTH, _asphalt_material(), "SideRoadConnector", true)
	_add_road_surface(road_root, -(ROAD_HALF_WIDTH + SHOULDER_WIDTH), -ROAD_HALF_WIDTH, _shoulder_material(), "SideRoadShoulderLeft", true)
	_add_road_surface(road_root, ROAD_HALF_WIDTH, ROAD_HALF_WIDTH + SHOULDER_WIDTH, _shoulder_material(), "SideRoadShoulderRight", true)
	_add_road_line(road_root, -ROAD_HALF_WIDTH + 0.18, 0.075, Color(0.90, 0.90, 0.85), 0.0, connector_length, "SideRoadEdgeLeft")
	_add_road_line(road_root, ROAD_HALF_WIDTH - 0.18, 0.075, Color(0.90, 0.90, 0.85), 0.0, connector_length, "SideRoadEdgeRight")
	_add_road_line(road_root, 0.0, 0.055, Color(0.92, 0.92, 0.89), 4.0, connector_length, "SideRoadCenterline")
	route = main_route

func _build_expansion_roads() -> void:
	if expansion_routes.is_empty():
		return
	var road_root := get_node("SplineRoad")
	var main_route := route
	for ex in expansion_routes:
		var nm: String = ex["name"]
		var c := ex["curve"] as Curve3D
		route = c
		var pnode := Path3D.new()
		pnode.name = nm + "_Path"
		pnode.curve = c
		road_root.add_child(pnode)
		var rlen := c.get_baked_length()
		var service := String(ex.get("service", ""))
		var is_apron: bool = bool(ex.get("parking", false)) or not service.is_empty()
		var pad_length := 32.0 if not service.is_empty() else 26.0
		var shoulder_end := rlen - pad_length if is_apron else rlen
		_add_road_surface(road_root, -ROAD_HALF_WIDTH, ROAD_HALF_WIDTH, _asphalt_material(), nm + "_Road", true)
		_add_road_surface(road_root, -(ROAD_HALF_WIDTH + SHOULDER_WIDTH), -ROAD_HALF_WIDTH, _shoulder_material(), nm + "_ShoulderL", true, 0.0, shoulder_end)
		_add_road_surface(road_root, ROAD_HALF_WIDTH, ROAD_HALF_WIDTH + SHOULDER_WIDTH, _shoulder_material(), nm + "_ShoulderR", true, 0.0, shoulder_end)
		if is_apron:
			var pad_start := rlen - pad_length
			var pad_width := 8.0 if not service.is_empty() else 6.3
			_add_road_surface(road_root, -pad_width, -ROAD_HALF_WIDTH, _asphalt_material(), nm + "_ParkingL", true, pad_start, rlen)
			_add_road_surface(road_root, ROAD_HALF_WIDTH, pad_width, _asphalt_material(), nm + "_ParkingR", true, pad_start, rlen)
			for lane: float in [-5.8, -2.9, 2.9, 5.8]:
				_add_road_line(road_root, lane, 0.06, Color(0.93, 0.92, 0.85), 0.0, 12.0, nm + "_BayLine", rlen - 20.0)
			if service.is_empty():
				pois.append({"name": ex["label"], "type": "parking", "position": c.sample_baked(rlen - 10.0, true)})
			else:
				# Interaction radius is confined to the marked service apron.
				pois.append({"name": ex["label"], "type": service, "position": c.sample_baked(rlen - 14.0, true), "service_radius": 7.0})
		else:
			# Leave clear approach markings where the loop merges onto the main road.
			var marked_length := maxf(rlen - 40.0, 0.0)
			_add_road_line(road_root, 0.0, 0.055, Color(0.92, 0.92, 0.89), 4.0, marked_length, nm + "_Center", 20.0)
			_add_road_line(road_root, -ROAD_HALF_WIDTH + 0.18, 0.065, Color(0.9, 0.9, 0.86), 0.0, marked_length, nm + "_EdgeL", 20.0)
			_add_road_line(road_root, ROAD_HALF_WIDTH - 0.18, 0.065, Color(0.9, 0.9, 0.86), 0.0, marked_length, nm + "_EdgeR", 20.0)
			pois.append({"name": nm.replace("_", " "), "type": "route", "position": c.sample_baked(rlen * 0.5, true)})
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
		"res://assets/environment/generated/indian_dhaba_building.glb",
		"res://assets/environment/building-a.glb",
		"res://assets/environment/building-b.glb",
		"res://assets/environment/building-c.glb"
	]
	var scenes: Array[PackedScene] = []
	for path in paths:
		var scene := load(path) as PackedScene
		if scene != null:
			scenes.append(scene)
	if scenes.is_empty():
		return

	var route_length := route.get_baked_length()
	var building_index := 0
	for station: float in [680.0, 760.0, 840.0, 920.0, 1020.0, 1180.0, 1250.0, 2720.0, 2790.0, 2860.0, 2980.0, 3120.0, 3220.0, 3310.0]:
		if station > route_length - 60.0:
			continue
		var point := route.sample_baked(station, true)
		var tangent := _route_tangent(station)
		var side := Vector3(-tangent.z, 0.0, tangent.x).normalized()
		for side_sign: float in [-1.0, 1.0]:
			var lateral := 20.0 + float((building_index % 3) * 8)
			var position := point + side * side_sign * lateral
			if _road_clearance(position) < 14.0 or not _outside_service_sites(position, 7.0):
				continue
			var scene := scenes[building_index % scenes.size()]
			var building := scene.instantiate()
			building.name = "SettlementBuilding_%d" % building_index
			building.position = position
			building.position.y = _graded_terrain_height(position.x, position.z)
			building.rotation.y = atan2(-tangent.x, -tangent.z) + (PI * 0.5 if side_sign > 0.0 else -PI * 0.5)
			if building_index % scenes.size() != 0:
				building.scale = Vector3.ONE * 1.45
			add_child(building)
			_register_stream_node(building, position)
			if building_index % 3 == 0:
				var porch_light := OmniLight3D.new()
				porch_light.light_color = Color(1.0, 0.84, 0.58)
				porch_light.light_energy = 1.5
				porch_light.omni_range = 16.0
				porch_light.position = position + Vector3.UP * 3.8
				porch_light.visible = false
				add_child(porch_light)
				_night_lights.append(porch_light)
			building_index += 1


func _register_stream_node(node: Node3D, center_pos: Vector3) -> void:
	_stream_groups.append({"node": node, "center": center_pos})

func _build_world_districts() -> void:
	var district_root := Node3D.new()
	district_root.name = "WorldDistrictProps"
	add_child(district_root)

	# The connector is an ordinary junction; no solid decoration in the lane.
	for station: float in [1100.0, 2920.0]:
		var rpt := _side_road_point(route, station, 180.0)
		pois.append({"name": ("South Connector Junction" if station < 2000.0 else "North Connector Junction"), "type": "junction", "position": rpt})

	var garage_site := _service_site("garage")
	if not garage_site.is_empty():
		var garage_node := _build_service_foundation(district_root, garage_site, Vector2(11.0, 15.0), 4.8)
		garage_node.name = "HighwayServiceGarage"
		var gbay := MeshInstance3D.new()
		var gbox := BoxMesh.new()
		gbox.size = Vector3(11.0, 4.8, 15.0)
		var gmat := StandardMaterial3D.new()
		gmat.albedo_color = Color(0.16, 0.34, 0.56)
		gmat.roughness = 0.52
		gbay.mesh = gbox
		gbay.position = Vector3(0.0, 2.4, 0.0)
		garage_node.add_child(gbay)
		var sign := Label3D.new()
		sign.text = "SERVICE & REPAIR"
		sign.font_size = 72
		sign.pixel_size = 0.009
		sign.position = Vector3(0, 3.8, -7.55)
		sign.rotation.y = PI
		garage_node.add_child(sign)

	# Readable physical road signs and region-specific vegetation.
	for ex in expansion_routes:
		var c := ex["curve"] as Curve3D
		if ex.has("service"):
			_add_district_sign(district_root, c, c.get_baked_length() - 34.0, String(ex["label"]), 1.0)
			continue
		if ex.get("parking", false):
			_add_district_sign(district_root, c, c.get_baked_length() - 22.0, ("City Parking" if "City" in String(ex["name"]) else "Cargo Parking"), 1.0)
			continue
		var label := _district_label(ex["name"])
		_add_district_sign(district_root, c, c.get_baked_length() * 0.25, label, 1.0)
		_add_district_sign(district_root, c, c.get_baked_length() * 0.75, label, -1.0)

func _district_label(route_name: String) -> String:
	return {
		"WesternCityLoop": "Western City",
		"MountainHairpinPass": "Mountain Pass",
		"IndustrialCargoLoop": "Industrial Estate",
		"VillageCountrysideRing": "Village Ring Road",
		"CoastalOuterBypass": "Coastal Bypass",
		"HighlandForestCircuit": "Highland Forest",
		"CityCommercialDistrictLoop": "Commercial District",
		"AgriculturalVillageCircuit": "Farmland Circuit",
		"ExpresswayServiceBypass": "Service Bypass"
	}.get(route_name, route_name)

func _add_district_sign(parent: Node3D, curve: Curve3D, station: float, label: String, direction: float) -> void:
	var point := curve.sample_baked(station, true)
	var tangent := _curve_tangent(curve, station)
	tangent.y = 0.0
	tangent = tangent.normalized()
	var side := Vector3(-tangent.z, 0.0, tangent.x)
	var loc := point - side * direction * 12.0
	if _road_clearance(loc, curve) < 11.0 or _horizontal_curve_clearance(loc, curve) < 9.0:
		return
	loc.y = _terrain_surface_height(loc.x, loc.z)
	var sign_node := Node3D.new()
	sign_node.name = "DistrictSign"
	sign_node.position = loc
	sign_node.basis = Basis.looking_at(tangent * direction, Vector3.UP)
	parent.add_child(sign_node)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.55, 0.58, 0.59)
	metal.metallic = 0.5
	metal.roughness = 0.6
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.035, 0.25, 0.16)
	green.roughness = 0.82
	for x: float in [-1.65, 1.65]:
		var pole := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.055
		mesh.bottom_radius = 0.055
		mesh.height = 3.0
		mesh.material = metal
		pole.mesh = mesh
		pole.position = Vector3(x, 1.5, 0.0)
		sign_node.add_child(pole)
	var panel := MeshInstance3D.new()
	var board := BoxMesh.new()
	board.size = Vector3(4.25, 1.03, 0.1)
	board.material = green
	panel.mesh = board
	panel.position.y = 2.85
	sign_node.add_child(panel)
	var words := Label3D.new()
	words.text = label
	words.font_size = 62
	words.pixel_size = 0.006
	words.outline_size = 0
	words.modulate = Color(0.97, 0.97, 0.92)
	words.position = Vector3(0, 2.85, 0.058)
	sign_node.add_child(words)
	_register_stream_node(sign_node, loc)

func _build_indian_landmarks() -> void:
	var landmarks := Node3D.new()
	landmarks.name = "IndianLandmarks"
	add_child(landmarks)

	# Station art is placed beyond the paved interaction area.
	for spec in [
		{"kind": "fuel", "asset": "res://assets/environment/generated/indian_petrol_station.glb", "name": "IndianPetrolPump", "footprint": Vector2(20, 22), "height": 6.2, "light": Color(1.0, 0.94, 0.85)},
		{"kind": "ev", "asset": "res://assets/environment/generated/indian_ev_hub.glb", "name": "EVChargingStation", "footprint": Vector2(11, 15), "height": 5.0, "light": Color(0.55, 1.0, 0.88)},
	]:
		var site := _service_site(String(spec["kind"]))
		if site.is_empty():
			continue
		var facility := _build_service_foundation(landmarks, site, spec["footprint"], float(spec["height"]))
		facility.name = String(spec["name"])
		var scene := load(String(spec["asset"])) as PackedScene
		if scene != null:
			facility.add_child(scene.instantiate())
		var light := OmniLight3D.new()
		light.light_color = spec["light"]
		light.light_energy = 2.2
		light.omni_range = 24.0
		light.position = site["model_pos"] + Vector3.UP * 4.5
		light.visible = false
		landmarks.add_child(light)
		_night_lights.append(light)

	# 3. Overhead Indian Expressway Gantries (including one prominently ahead of spawn)
	var gantry_scene := load("res://assets/environment/generated/indian_highway_gantry.glb") as PackedScene
	if gantry_scene != null:
		for g_dist in [1380.0, 2048.0, 2580.0]:
			var gp := route.sample_baked(g_dist, true)
			var gt := _route_tangent(g_dist)
			var gantry := gantry_scene.instantiate()
			gantry.name = "HighwayGantry_%d" % int(g_dist)
			gantry.position = gp
			gantry.basis = Basis.looking_at(gt, Vector3.UP)
			landmarks.add_child(gantry)

	# 3b. Register major navigation & service POIs across world
	pois.append({"name": "Southern Village Plaza", "type": "village", "position": route.sample_baked(840.0, true)})
	pois.append({"name": "Northern City Terminal", "type": "city", "position": route.sample_baked(3080.0, true)})

	# 4. Expressway & Urban Streetlights with Night Illumination
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.07
	pole_mesh.bottom_radius = 0.11
	pole_mesh.height = 7.4
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.45, 0.48, 0.50)
	pole_mat.metallic = 0.75
	pole_mat.roughness = 0.35
	pole_mesh.material = pole_mat
	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(2.8, 0.12, 0.12)
	arm_mesh.material = pole_mat
	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color(1.0, 0.9, 0.7)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color(1.0, 0.78, 0.44)
	bulb_mat.emission_energy_multiplier = 2.0

	var pole_transforms: Array[Transform3D] = []
	var arm_transforms: Array[Transform3D] = []
	var light_index := 0
	var d := 1340.0
	while d <= 2660.0:
		var pt := route.sample_baked(d, true)
		var tan := _route_tangent(d)
		var b := Basis.looking_at(tan, Vector3.UP)
		pole_transforms.append(Transform3D(b, pt + Vector3.UP * 3.7))
		arm_transforms.append(Transform3D(b, pt + Vector3.UP * 7.35))
		if light_index % 2 == 0:
			var sl := OmniLight3D.new()
			sl.light_color = Color(1.0, 0.80, 0.48)
			sl.light_energy = 2.2
			sl.omni_range = 24.0
			sl.position = pt + Vector3.UP * 6.9
			sl.visible = false
			landmarks.add_child(sl)
			_night_lights.append(sl)
		light_index += 1
		d += 45.0

	for cfg in [[pole_mesh, pole_transforms, "StreetlightPoles"], [arm_mesh, arm_transforms, "StreetlightArms"]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = cfg[0]
		var arr: Array[Transform3D] = cfg[1]
		mm.instance_count = arr.size()
		for i in range(arr.size()):
			mm.set_instance_transform(i, arr[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = cfg[2]
		mmi.multimesh = mm
		landmarks.add_child(mmi)

func _extract_first_mesh(scene_path: String) -> Mesh:
	var scene := load(scene_path) as PackedScene
	if scene == null:
		return null
	var root_node := scene.instantiate()
	var queue: Array[Node] = [root_node]
	var found: Mesh = null
	while not queue.is_empty():
		var n: Node = queue.pop_front()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			found = (n as MeshInstance3D).mesh
			break
		for c in n.get_children():
			queue.append(c)
	root_node.free()
	return found

func _build_roadside_foliage() -> void:
	var canopy_mesh := _extract_first_mesh("res://assets/environment/generated/indian_tree_canopy.glb")
	if canopy_mesh == null:
		canopy_mesh = _extract_first_mesh("res://assets/environment/tree.glb")
	var palm_mesh := _extract_first_mesh("res://assets/environment/generated/indian_palm_tree.glb")
	var grass_mesh := _extract_first_mesh("res://assets/environment/generated/grass_tuft.glb")

	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	var canopy_xforms: Array[Transform3D] = []
	var palm_xforms: Array[Transform3D] = []
	var grass_xforms: Array[Transform3D] = []

	var total_len := route.get_baked_length()
	var d := 20.0
	while d < total_len - 20.0:
		var pt := route.sample_baked(d, true)
		var tan := _route_tangent(d)
		var side := Vector3(-tan.z, 0.0, tan.x).normalized()
		for s in [-1.0, 1.0]:
			var base_lat := 12.5 if (d >= 1320.0 and d <= 2680.0) else 9.5
			# Canopy trees & scattered woodland depth
			var offset := float(s) * (base_lat + rng.randf_range(4.0, 32.0))
			var pos := pt + side * offset
			pos.y = _terrain_surface_height(pos.x, pos.z) - 0.15
			var sc := rng.randf_range(0.92, 1.55)
			var canopy_transform := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc), pos)
			if _road_clearance(pos) > 10.0 and _outside_service_sites(pos, 6.0):
				canopy_xforms.append(canopy_transform)

			# Second row deeper trees
			if rng.randf() < 0.72:
				var deep_pos := pt + side * (float(s) * (base_lat + rng.randf_range(34.0, 75.0)))
				deep_pos.y = _terrain_surface_height(deep_pos.x, deep_pos.z) - 0.2
				var deep_transform := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * rng.randf_range(1.0, 1.8)), deep_pos)
				if _road_clearance(deep_pos) > 10.0 and _outside_service_sites(deep_pos, 6.0):
					canopy_xforms.append(deep_transform)

			# Grass tufts near road embankment
			for _g in range(2):
				var g_pos := pt + side * (float(s) * (base_lat + rng.randf_range(0.6, 8.5))) + tan * rng.randf_range(-8.0, 8.0)
				g_pos.y = _terrain_surface_height(g_pos.x, g_pos.z) - 0.05
				var grass_transform := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.85, 1.5)), g_pos)
				if _road_clearance(g_pos) > 7.5 and _outside_service_sites(g_pos, 2.0):
					grass_xforms.append(grass_transform)

		# Highway median & urban avenue palms
		if palm_mesh != null and int(d) % 36 == 0:
			if d >= 1340.0 and d <= 2640.0 and (d < 2140.0 or d > 2280.0):
				palm_xforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * 0.95), pt + Vector3.UP * 0.45))
			else:
				var palm_pos := pt - side * rng.randf_range(10.5, 14.0)
				palm_pos.y = _terrain_surface_height(palm_pos.x, palm_pos.z) - 0.1
				palm_xforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * 1.05), palm_pos))
		d += 18.0

	_add_multimesh("InstancedRoadsideTrees", canopy_mesh, canopy_xforms)
	_add_multimesh("InstancedPalmTrees", palm_mesh, palm_xforms)
	_add_multimesh("InstancedGrassTufts", grass_mesh, grass_xforms)
	_build_expansion_foliage(canopy_mesh, palm_mesh, grass_mesh)

func _build_expansion_foliage(canopy: Mesh, palm: Mesh, grass: Mesh) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 70123
	for ex in expansion_routes:
		if ex.get("parking", false) or ex.has("service"):
			continue
		var c := ex["curve"] as Curve3D
		var nm: String = ex["name"]
		var forest := "Forest" in nm or "Mountain" in nm
		var coastal := "Coastal" in nm
		var urban := "City" in nm or "Industrial" in nm
		var spacing := 24.0 if forest else (65.0 if urban else 42.0)
		var chunk_start := 35.0
		while chunk_start < c.get_baked_length() - 35.0:
			var chunk_end := minf(chunk_start + 350.0, c.get_baked_length() - 35.0)
			var center := c.sample_baked((chunk_start + chunk_end) * 0.5)
			var chunk := Node3D.new()
			chunk.name = nm + "_Vegetation"
			chunk.position = center
			add_child(chunk)
			var trees: Array[Transform3D] = []
			var palms: Array[Transform3D] = []
			var grasses: Array[Transform3D] = []
			var d := chunk_start
			while d < chunk_end:
				var point := c.sample_baked(d, true)
				var tangent := _curve_tangent(c, d)
				var side := Vector3(-tangent.z, 0.0, tangent.x).normalized()
				for side_sign: float in [-1.0, 1.0]:
					var pos := point + side * side_sign * rng.randf_range(23.0, 48.0)
					if _road_clearance(pos) > 17.0 and _outside_service_sites(pos, 6.0):
						pos.y = _terrain_surface_height(pos.x, pos.z) - 0.12
						var transform := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.85, 1.3)), pos - center)
						if coastal and palm != null:
							palms.append(transform)
						else:
							trees.append(transform)
					var tuft := point + side * side_sign * rng.randf_range(10.0, 16.0)
					if _road_clearance(tuft) > 8.5 and _outside_service_sites(tuft, 2.0):
						tuft.y = _terrain_surface_height(tuft.x, tuft.z)
						grasses.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)), tuft - center))
				d += spacing
			_add_multimesh("Trees", canopy, trees, chunk)
			_add_multimesh("Palms", palm, palms, chunk)
			_add_multimesh("Grasses", grass, grasses, chunk)
			_register_stream_node(chunk, center)
			chunk_start = chunk_end

func _add_multimesh(node_name: String, mesh: Mesh, transforms: Array[Transform3D], parent: Node3D = null) -> void:
	if mesh == null or transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.visibility_range_end = 920.0
	if parent == null:
		add_child(mmi)
	else:
		parent.add_child(mmi)

func _build_reflection_probe() -> void:
	var probe := ReflectionProbe.new()
	probe.name = "RoadsideReflectionProbe"
	probe.position = route.sample_baked(ROUTE_LENGTH * 0.5, true)
	probe.position.y += 4.0
	probe.size = Vector3(84.0, 28.0, 84.0)
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.origin_offset = Vector3(0.0, 1.5, 0.0)
	add_child(probe)

func _asphalt_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = load("res://assets/materials/asphalt/Asphalt013_1K-JPG_Color.jpg")
	material.normal_enabled = true
	material.normal_texture = load("res://assets/materials/asphalt/Asphalt013_1K-JPG_NormalGL.jpg")
	material.normal_scale = 1.35
	material.roughness_texture = load("res://assets/materials/asphalt/Asphalt013_1K-JPG_Roughness.jpg")
	material.heightmap_enabled = true
	material.heightmap_texture = load("res://assets/materials/asphalt/Asphalt013_1K-JPG_Displacement.jpg")
	material.heightmap_scale = 0.012
	material.roughness = 0.89
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.albedo_color = Color(0.76, 0.78, 0.80).lerp(Color(0.36, 0.39, 0.43), _road_wetness)
	_asphalt_materials.append(material)
	return material

func _shoulder_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = load("res://assets/materials/asphalt/Asphalt013_1K-JPG_Color.jpg")
	material.normal_enabled = true
	material.normal_texture = load("res://assets/materials/asphalt/Asphalt013_1K-JPG_NormalGL.jpg")
	material.roughness = 0.94
	material.albedo_color = Color(0.55, 0.54, 0.50)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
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
	rail_mesh.size = Vector3(0.14, 0.22, 8.2)
	var rail_material := StandardMaterial3D.new()
	rail_material.albedo_color = Color(0.55, 0.58, 0.60)
	rail_material.metallic = 0.78
	rail_material.roughness = 0.34
	rail_mesh.material = rail_material
	post_mesh.material = rail_material
	for side_sign: float in [-1.0, 1.0]:
		var posts := MultiMeshInstance3D.new()
		posts.name = "GuardrailPosts"
		posts.multimesh = _make_guardrail_multimesh(post_mesh, side_sign, 8.0, route_length, 0.44, false)
		parent.add_child(posts)
		for height: float in [0.68, 0.96]:
			var rail := MultiMeshInstance3D.new()
			rail.name = "GuardrailBeam"
			rail.multimesh = _make_guardrail_multimesh(rail_mesh, side_sign, 8.0, route_length, height, true)
			parent.add_child(rail)

func _make_guardrail_multimesh(mesh: Mesh, side_sign: float, spacing: float, route_length: float, height: float, follow_slope: bool) -> MultiMesh:
	var junctions: Array[float] = []
	var connecting: Array[Curve3D] = []
	connecting.append_array(auxiliary_routes)
	for ex in expansion_routes:
		if not ex.has("service") and not ex.get("parking", false):
			connecting.append(ex["curve"])
	for curve in connecting:
		for endpoint in [curve.sample_baked(0.0), curve.sample_baked(curve.get_baked_length())]:
			var station := route.get_closest_offset(endpoint)
			if route.sample_baked(station).distance_to(endpoint) <= 2.0:
				junctions.append(station)
	var stations: Array[float] = []
	for i in range(int(floor(route_length / spacing)) + 1):
		var d := minf(float(i) * spacing, route_length)
		var clear := true
		for station in junctions:
			if absf(d - station) < 40.0:
				clear = false
				break
		if clear:
			stations.append(d)
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = stations.size()
	for index in range(stations.size()):
		var distance := stations[index]
		var point := route.sample_baked(distance, true)
		var tangent := _route_tangent(distance)
		var side := Vector3(-tangent.z, 0.0, tangent.x).normalized()
		var outer_road_width := 9.45 if distance >= 1320.0 and distance <= 2680.0 else ROAD_HALF_WIDTH + SHOULDER_WIDTH + 0.55
		var position := point + side * side_sign * outer_road_width
		position.y += height
		var basis: Basis
		if follow_slope:
			basis = Basis.looking_at(tangent, Vector3.UP)
		else:
			basis = Basis(Vector3.UP, atan2(-tangent.x, -tangent.z))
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
		var basis := Basis.looking_at(tangent, Vector3.UP)
		var position := point + Vector3.UP * height
		multimesh.set_instance_transform(index, Transform3D(basis, position))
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
