extends Node3D

func build() -> void:
	build_environment()
	build_road()
	build_structures()

func build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.18, 0.46, 0.78)
	sky_material.sky_horizon_color = Color(0.72, 0.82, 0.88)
	sky_material.ground_bottom_color = Color(0.22, 0.28, 0.20)
	sky_material.ground_horizon_color = Color(0.58, 0.64, 0.52)
	sky.sky_material = sky_material
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.15
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.94, 0.78)
	sun.light_energy = 2.2
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-42, -35, 0)
	add_child(sun)

	var terrain := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1200, 0.2, 1200)
	shape.shape = box
	shape.position.y = -0.1
	terrain.add_child(shape)
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1200, 0.2, 1200)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.31, 0.22)
	mat.roughness = 0.92
	mesh.material = mat
	mesh_instance.mesh = mesh
	terrain.add_child(mesh_instance)
	add_child(terrain)

func build_road() -> void:
	var curve := Curve3D.new()
	curve.bake_interval = 8.0
	var road_points := [
		Vector3(0, 0.08, 250),
		Vector3(-30, 0.08, 120),
		Vector3(25, 0.10, 20),
		Vector3(-20, 0.12, -100),
		Vector3(35, 0.16, -220),
	]
	for point in road_points:
		curve.add_point(point)
	curve.closed = false

	var vertices: PackedVector3Array = []
	var indices: PackedInt32Array = []
	var uv: PackedVector2Array = []
	var width := 7.0
	var point_count := 96
	for i in range(point_count):
		var t := float(i) / float(point_count - 1)
		var point := curve.sample_baked(t * curve.get_baked_length())
		var next := curve.sample_baked(minf((t + 0.01) * curve.get_baked_length(), curve.get_baked_length()))
		var tangent := (next - point).normalized()
		var side := Vector3(-tangent.z, 0, tangent.x).normalized()
		vertices.append(point - side * width)
		vertices.append(point + side * width)
		uv.append(Vector2(0, t * 40))
		uv.append(Vector2(1, t * 40))
		if i < point_count - 1:
			var base := i * 2
			indices.append(base)
			indices.append(base + 1)
			indices.append(base + 2)
			indices.append(base + 1)
			indices.append(base + 3)
			indices.append(base + 2)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.105, 0.11, 0.12)
	mat.roughness = 0.78
	mesh.surface_set_material(0, mat)

	var road := StaticBody3D.new()
	var road_mesh := MeshInstance3D.new()
	road_mesh.mesh = mesh
	road.add_child(road_mesh)
	var collider := CollisionShape3D.new()
	collider.shape = mesh.create_trimesh_shape()
	road.add_child(collider)
	add_child(road)

func build_structures() -> void:
	for z in [-180, -120, -60, 60, 120, 180]:
		load_asset("res://assets/environment/building-a.glb", Vector3(-18, 0, z), 1.8)
		load_asset("res://assets/environment/building-b.glb", Vector3(18, 0, z), 1.8)
	for z in [-210, -150, -90, -30, 30, 90, 150, 210]:
		load_asset("res://assets/environment/tree.glb", Vector3(-12, 0, z), 1.8)
		load_asset("res://assets/environment/tree.glb", Vector3(12, 0, z), 1.8)

func load_asset(path: String, position: Vector3, scale_value: float) -> void:
	if not ResourceLoader.exists(path):
		push_error("Missing world asset: " + path)
		return
	var resource := load(path)
	if not resource is PackedScene:
		push_error("World asset is not importable as PackedScene: " + path)
		return
	var instance := (resource as PackedScene).instantiate()
	instance.position = position
	instance.scale = Vector3.ONE * scale_value
	add_child(instance)
