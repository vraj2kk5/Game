extends RefCounted
## Normalize legacy Blender Y-forward catalog imports to Godot's -Z forward.
## Detection uses semantic axle nodes rather than a hard-coded list of car IDs.

static func find_node(parent: Node, semantic_name: String) -> Node3D:
	if parent == null:
		return null
	var normalized := semantic_name.replace(".", "_")
	if parent is Node3D and String(parent.name).replace(".", "_") == normalized:
		return parent as Node3D
	for child in parent.get_children():
		var found := find_node(child, semantic_name)
		if found != null:
			return found
	return null

static func normalize_forward(model: Node3D, prefix: StringName) -> bool:
	# Call after attaching the imported scene. Axle positions are compared in
	# its parent's (vehicle/showroom/traffic) coordinate system.
	if model == null or not model.is_inside_tree() or not model.get_parent() is Node3D:
		return false
	var front := find_node(model, String(prefix) + ".wheel.front.left")
	var rear := find_node(model, String(prefix) + ".wheel.rear.left")
	if front == null or rear == null:
		return false
	var parent := model.get_parent() as Node3D
	if parent.to_local(front.global_position).z <= parent.to_local(rear.global_position).z:
		return false
	model.rotate_y(PI)
	return true

static func driver_eye(definition: VehicleDefinition, rotated_legacy_asset: bool) -> Vector3:
	var eye := definition.driver_eye_position
	# Catalog definitions already stored the intended -Z-forward longitudinal
	# camera position. A half-turn relocates their driver to the right side.
	if rotated_legacy_asset:
		eye.x = -eye.x
	return eye
