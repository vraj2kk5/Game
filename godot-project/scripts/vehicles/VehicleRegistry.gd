extends RefCounted
class_name VehicleRegistry

const DEFAULT_VEHICLE := &"sports_coupe72"
const _DEFINITIONS := {
	&"sports_coupe72": preload("res://resources/vehicles/sports_coupe72.tres"),
	&"suv90": preload("res://resources/vehicles/suv90.tres"),
	&"everyday_evsedan24": preload("res://resources/vehicles/everyday_evsedan24.tres"),
}
const _ORDERED_IDENTIFIERS := [&"sports_coupe72", &"suv90", &"everyday_evsedan24"]

static func get_definition(identifier: StringName) -> VehicleDefinition:
	return _DEFINITIONS.get(identifier) as VehicleDefinition

static func all_definitions() -> Array[VehicleDefinition]:
	var definitions: Array[VehicleDefinition] = []
	for identifier in _ORDERED_IDENTIFIERS:
		definitions.append(_DEFINITIONS[identifier] as VehicleDefinition)
	return definitions
