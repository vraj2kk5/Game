extends Node3D

var vehicle: VehicleBody3D
var third_camera: Camera3D
var cockpit_camera: Camera3D
var cockpit_mode := false
var hud: Label

func _ready() -> void:
	create_world()
	create_vehicle()
	create_cameras()
	create_hud()
	capture_visual_frames()

func capture_visual_frames() -> void:
	if DisplayServer.get_name() == "headless":
		return
	await get_tree().create_timer(1.5).timeout
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	var viewport_texture := get_viewport().get_texture()
	var image: Image = null
	if viewport_texture != null:
		image = viewport_texture.get_image()
	if image != null:
		image.save_png("res://screenshots/third_person.png")

	cockpit_mode = true
	third_camera.current = false
	cockpit_camera.current = true
	await get_tree().create_timer(0.8).timeout
	viewport_texture = get_viewport().get_texture()
	if viewport_texture != null:
		image = viewport_texture.get_image()
	if image != null:
		image.save_png("res://screenshots/cockpit.png")

func _process(delta: float) -> void:
	if not cockpit_mode:
		update_third_person(delta)
	if vehicle:
		var speed_kmh := absf(vehicle.linear_velocity.length() * 3.6)
		var gear_text := "P"
		if speed_kmh > 1.0:
			gear_text = "R" if Input.is_action_pressed("ui_down") else "D"
		hud.text = "APEX HORIZON  |  %.0f km/h  |  Gear %s" % [
			speed_kmh,
			gear_text
		]

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_C:
		cockpit_mode = not cockpit_mode
		third_camera.current = not cockpit_mode
		cockpit_camera.current = cockpit_mode

func create_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.18, 0.46, 0.78)
	sky_material.sky_horizon_color = Color(0.72, 0.82, 0.88)
	sky_material.ground_bottom_color = Color(0.22, 0.28, 0.20)
	sky_material.ground_horizon_color = Color(0.58, 0.64, 0.52)
	sky_material.sun_angle_max = 32.0
	sky.sky_material = sky_material
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.15
	env.tonemap_white = 1.2
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.74, 0.82)
	env.fog_density = 0.0005
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.94, 0.78)
	sun.light_energy = 2.2
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-42, -35, 0)
	add_child(sun)

	var ground := StaticBody3D.new()
	var ground_shape := CollisionShape3D.new()
	ground_shape.shape = BoxShape3D.new()
	ground_shape.shape.size = Vector3(1200, 0.2, 1200)
	ground_shape.position.y = -0.1
	ground.add_child(ground_shape)
	var ground_mesh := MeshInstance3D.new()
	var ground_box := BoxMesh.new()
	ground_box.size = Vector3(1200, 0.2, 1200)
	ground_mesh.mesh = ground_box
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.24, 0.31, 0.22)
	ground_mat.roughness = 0.92
	ground_box.material = ground_mat
	ground.add_child(ground_mesh)
	add_child(ground)

	create_box(Vector3(0, 0.025, 0), Vector3(14.0, 0.05, 500), Color(0.12, 0.13, 0.14), false)
	for z in range(-250, 251, 12):
		if z % 48 == 0:
			create_asset("res://assets/environment/streetlight.glb", Vector3(-8, 0, z), 1.0)
			create_asset("res://assets/environment/streetlight.glb", Vector3(8, 0, z), 1.0)
		if z % 24 == 0:
			create_box(Vector3(-3.5, 0.045, z), Vector3(0.12, 0.02, 5.5), Color(0.92, 0.92, 0.86), false)
			create_box(Vector3(3.5, 0.045, z), Vector3(0.12, 0.02, 5.5), Color(0.92, 0.92, 0.86), false)

	create_box(Vector3(-8.0, 0.055, 0), Vector3(2.0, 0.12, 500), Color(0.72, 0.72, 0.68), false)
	create_box(Vector3(8.0, 0.055, 0), Vector3(2.0, 0.12, 500), Color(0.72, 0.72, 0.68), false)

	for z in [-180, -120, -60, 60, 120, 180]:
		create_asset("res://assets/environment/building-a.glb", Vector3(-18, 0, z), 1.8)
		create_asset("res://assets/environment/building-b.glb", Vector3(18, 0, z), 1.8)

	for z in [-210, -150, -90, -30, 30, 90, 150, 210]:
		create_asset("res://assets/environment/tree.glb", Vector3(-12, 0, z), 1.8)
		create_asset("res://assets/environment/tree.glb", Vector3(12, 0, z), 1.8)

	var crossing := create_asset("res://assets/environment/road-crossroad.glb", Vector3(0, 0.04, 0), 1.0)
	crossing.visible = true

func create_asset(path: String, position: Vector3, scale_value: float) -> Node3D:
	var scene_resource: Resource = load(path)
	var node: Node3D
	if scene_resource is PackedScene:
		node = (scene_resource as PackedScene).instantiate()
	else:
		return create_placeholder(position)
	node.position = position
	node.scale = Vector3.ONE * scale_value
	add_child(node)
	return node

func create_placeholder(position: Vector3) -> Node3D:
	var placeholder := Node3D.new()
	placeholder.position = position
	add_child(placeholder)
	return placeholder

func create_box(position: Vector3, size: Vector3, color: Color, is_static: bool) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.82
	box.material = mat
	mesh_instance.mesh = box
	mesh_instance.position = position
	add_child(mesh_instance)
	return mesh_instance

func create_vehicle() -> void:
	vehicle = VehicleBody3D.new()
	vehicle.name = "PlayerVehicle"
	vehicle.mass = 1450.0
	vehicle.position = Vector3(0, 1.2, 20)
	vehicle.collision_layer = 1
	vehicle.collision_mask = 1
	add_child(vehicle)

	var body_shape := CollisionShape3D.new()
	body_shape.shape = BoxShape3D.new()
	body_shape.shape.size = Vector3(1.9, 0.55, 4.6)
	body_shape.position.y = 0.45
	vehicle.add_child(body_shape)

	var model := create_asset_instance("res://assets/vehicles/sports_uncompressed.glb")
	model.scale = Vector3.ONE * 1.0
	model.position = Vector3(0, -0.05, 0)
	vehicle.add_child(model)

	var dashboard := MeshInstance3D.new()
	var dash_mesh := BoxMesh.new()
	dash_mesh.size = Vector3(1.55, 0.22, 0.38)
	var dash_mat := StandardMaterial3D.new()
	dash_mat.albedo_color = Color(0.08, 0.09, 0.11)
	dash_mat.roughness = 0.55
	dash_mesh.material = dash_mat
	dashboard.mesh = dash_mesh
	dashboard.position = Vector3(0, 0.82, -0.75)
	vehicle.add_child(dashboard)

	var wheel_mesh_instance := MeshInstance3D.new()
	var wheel_ring := TorusMesh.new()
	wheel_ring.inner_radius = 0.15
	wheel_ring.outer_radius = 0.19
	var wheel_mat := StandardMaterial3D.new()
	wheel_mat.albedo_color = Color(0.035, 0.04, 0.045)
	wheel_mat.roughness = 0.45
	wheel_ring.material = wheel_mat
	wheel_mesh_instance.mesh = wheel_ring
	wheel_mesh_instance.position = Vector3(-0.35, 0.92, -0.62)
	wheel_mesh_instance.rotation_degrees = Vector3(70, 0, 0)
	vehicle.add_child(wheel_mesh_instance)

	var wheel_positions := [
		Vector3(-0.95, 0.15, -1.45),
		Vector3(0.95, 0.15, -1.45),
		Vector3(-0.95, 0.15, 1.45),
		Vector3(0.95, 0.15, 1.45)
	]
	for i in range(4):
		var wheel := VehicleWheel3D.new()
		wheel.position = wheel_positions[i]
		wheel.wheel_radius = 0.34
		wheel.wheel_rest_length = 0.20
		wheel.suspension_stiffness = 55.0
		wheel.suspension_travel = 0.16
		wheel.damping_compression = 1.8
		wheel.damping_relaxation = 2.2
		wheel.use_as_traction = i >= 2
		wheel.use_as_steering = i < 2
		vehicle.add_child(wheel)

func create_asset_instance(path: String) -> Node3D:
	var scene_resource := load(path)
	if scene_resource is PackedScene:
		return (scene_resource as PackedScene).instantiate()
	return Node3D.new()

func create_cameras() -> void:
	third_camera = Camera3D.new()
	third_camera.current = true
	third_camera.fov = 65
	add_child(third_camera)

	cockpit_camera = Camera3D.new()
	cockpit_camera.position = Vector3(-0.35, 1.05, -0.25)
	cockpit_camera.rotation_degrees = Vector3(0, 0, 0)
	cockpit_camera.fov = 68
	vehicle.add_child(cockpit_camera)

func update_third_person(delta: float) -> void:
	var target_position := vehicle.global_position
	var desired := target_position - vehicle.global_transform.basis.z * 7.5
	desired.y = target_position.y + 3.2
	third_camera.global_position = third_camera.global_position.lerp(desired, 1.0 - exp(-5.0 * delta))
	third_camera.look_at(target_position + Vector3(0, 0.7, 0), Vector3.UP)

func create_hud() -> void:
	hud = Label.new()
	hud.position = Vector2(24, 24)
	hud.add_theme_font_size_override("font_size", 24)
	hud.text = "APEX HORIZON"
	add_child(hud)

func _physics_process(_delta: float) -> void:
	if not vehicle:
		return
	var throttle := Input.get_action_strength("ui_up") - Input.get_action_strength("ui_down")
	var steer := Input.get_action_strength("ui_left") - Input.get_action_strength("ui_right")
	vehicle.engine_force = throttle * 5200.0
	vehicle.brake = 0.0 if absf(throttle) > 0.05 else 50.0
	for child in vehicle.get_children():
		if child is VehicleWheel3D:
			var wheel := child as VehicleWheel3D
			if wheel.use_as_steering:
				wheel.steering = steer * 0.42

