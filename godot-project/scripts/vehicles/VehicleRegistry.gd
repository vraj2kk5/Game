extends RefCounted
class_name VehicleRegistry

const DEFAULT_VEHICLE := &"sports_coupe72"
const _DEFINITIONS := {
	&"sports_coupe72": preload("res://resources/vehicles/sports_coupe72.tres"),
	&"suv90": preload("res://resources/vehicles/suv90.tres"),
	&"everyday_evsedan24": preload("res://resources/vehicles/everyday_evsedan24.tres"),
	&"breeze_hatch_gl": preload("res://resources/vehicles/breeze_hatch_gl.tres"),
	&"swiftline_rs": preload("res://resources/vehicles/swiftline_rs.tres"),
	&"altria_turbo": preload("res://resources/vehicles/altria_turbo.tres"),
	&"micro_ev_city": preload("res://resources/vehicles/micro_ev_city.tres"),
	&"desh_sedan": preload("res://resources/vehicles/desh_sedan.tres"),
	&"civic_cruiser": preload("res://resources/vehicles/civic_cruiser.tres"),
	&"executive_v6": preload("res://resources/vehicles/executive_v6.tres"),
	&"nexa_cross": preload("res://resources/vehicles/nexa_cross.tres"),
	&"cretos_tourer": preload("res://resources/vehicles/cretos_tourer.tres"),
	&"kush_gt": preload("res://resources/vehicles/kush_gt.tres"),
	&"ev_compact_suv": preload("res://resources/vehicles/ev_compact_suv.tres"),
	&"thar_trail_4x4": preload("res://resources/vehicles/thar_trail_4x4.tres"),
	&"safari_overland": preload("res://resources/vehicles/safari_overland.tres"),
	&"fortuno_diesel": preload("res://resources/vehicles/fortuno_diesel.tres"),
	&"g_wagon_monolith": preload("res://resources/vehicles/g_wagon_monolith.tres"),
	&"hilux_expedition": preload("res://resources/vehicles/hilux_expedition.tres"),
	&"scorpio_workhorse": preload("res://resources/vehicles/scorpio_workhorse.tres"),
	&"ranger_raptor_x": preload("res://resources/vehicles/ranger_raptor_x.tres"),
	&"apex_gt_coupe": preload("res://resources/vehicles/apex_gt_coupe.tres"),
	&"track_boxer_s": preload("res://resources/vehicles/track_boxer_s.tres"),
	&"hybrid_gt_tourer": preload("res://resources/vehicles/hybrid_gt_tourer.tres"),
	&"zenith_limo_v8": preload("res://resources/vehicles/zenith_limo_v8.tres"),
	&"e_class_hybrid": preload("res://resources/vehicles/e_class_hybrid.tres"),
	&"mayfair_v12": preload("res://resources/vehicles/mayfair_v12.tres"),
	&"stratos_v10": preload("res://resources/vehicles/stratos_v10.tres"),
	&"valkyrie_track_r": preload("res://resources/vehicles/valkyrie_track_r.tres"),
	&"hyperion_ev_x": preload("res://resources/vehicles/hyperion_ev_x.tres"),
	&"delivery_van_commercial": preload("res://resources/vehicles/delivery_van_commercial.tres"),
	&"cargo_truck_commercial": preload("res://resources/vehicles/cargo_truck_commercial.tres"),
	&"city_bus_commercial": preload("res://resources/vehicles/city_bus_commercial.tres"),
}
const _ORDERED_IDENTIFIERS := [
	&"sports_coupe72", &"suv90", &"everyday_evsedan24",
	&"breeze_hatch_gl", &"swiftline_rs", &"altria_turbo", &"micro_ev_city",
	&"desh_sedan", &"civic_cruiser", &"executive_v6",
	&"nexa_cross", &"cretos_tourer", &"kush_gt", &"ev_compact_suv",
	&"thar_trail_4x4", &"safari_overland", &"fortuno_diesel", &"g_wagon_monolith",
	&"hilux_expedition", &"scorpio_workhorse", &"ranger_raptor_x",
	&"apex_gt_coupe", &"track_boxer_s", &"hybrid_gt_tourer",
	&"zenith_limo_v8", &"e_class_hybrid", &"mayfair_v12",
	&"stratos_v10", &"valkyrie_track_r", &"hyperion_ev_x",
	&"delivery_van_commercial", &"cargo_truck_commercial", &"city_bus_commercial"
]

static func get_definition(identifier: StringName) -> VehicleDefinition:
	return _DEFINITIONS.get(identifier) as VehicleDefinition

static func all_definitions() -> Array[VehicleDefinition]:
	var definitions: Array[VehicleDefinition] = []
	for identifier in _ORDERED_IDENTIFIERS:
		definitions.append(_DEFINITIONS[identifier] as VehicleDefinition)
	return definitions
