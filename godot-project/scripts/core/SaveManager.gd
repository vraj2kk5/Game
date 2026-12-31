class_name SaveManager
extends Node

const SAVE_PATH := "user://apex_horizon_save.json"
const TEMP_PATH := "user://apex_horizon_save.tmp.json"
const BACKUP_PATH := "user://apex_horizon_save.bak.json"
const SAVE_VERSION := 4

static func save_state(data: Dictionary) -> bool:
	var payload := data.duplicate(true)
	payload["version"] = SAVE_VERSION
	payload["saved_at"] = Time.get_datetime_string_from_system(true)
	var serialized := JSON.stringify(payload, "\t")
	var tmp := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if tmp == null:
		return false
	tmp.store_string(serialized)
	tmp.close()

	# Only back up the existing save if it currently parses cleanly
	if FileAccess.file_exists(SAVE_PATH):
		var prev := FileAccess.get_file_as_string(SAVE_PATH)
		var prev_parsed := _parse_json_dict(prev)
		if not prev_parsed.is_empty():
			var bak := FileAccess.open(BACKUP_PATH, FileAccess.WRITE)
			if bak != null:
				bak.store_string(prev)
				bak.close()

	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(serialized)
	f.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_PATH))
	return true

static func load_state() -> Dictionary:
	for path in [SAVE_PATH, BACKUP_PATH]:
		if not FileAccess.file_exists(path):
			continue
		var raw := FileAccess.get_file_as_string(path)
		if raw.strip_edges().is_empty():
			continue
		var parsed := _parse_json_dict(raw)
		if not parsed.is_empty():
			var migrated := _migrate(parsed)
			if path == BACKUP_PATH:
				save_state(migrated)
			return migrated
	return {}

static func has_save() -> bool:
	return not load_state().is_empty()

static func clear_save() -> void:
	for path in [SAVE_PATH, TEMP_PATH, BACKUP_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

static func _parse_json_dict(raw: String) -> Dictionary:
	var parser := JSON.new()
	if parser.parse(raw) == OK and parser.data is Dictionary:
		return parser.data as Dictionary
	return {}

static func _migrate(data: Dictionary) -> Dictionary:
	var out := data.duplicate(true)
	var ver := int(out.get("version", 1))
	if ver < 2:
		if not out.has("customizations") or not (out["customizations"] is Dictionary):
			out["customizations"] = {}
		if not out.has("settings") or not (out["settings"] is Dictionary):
			out["settings"] = {}
	if ver < 3:
		if not out.has("credits"):
			out["credits"] = 250000
		if not out.has("sandbox_mode"):
			out["sandbox_mode"] = true
		if not out.has("owned_vehicles") or not (out["owned_vehicles"] is Array):
			out["owned_vehicles"] = ["sports_coupe72", "suv90", "everyday_evsedan24"]
		if not out.has("keybinds") or not (out["keybinds"] is Dictionary):
			out["keybinds"] = {}
		if not out.has("discovered_pois") or not (out["discovered_pois"] is Dictionary):
			out["discovered_pois"] = {}
	if ver < 4:
		if not out.has("sim_options") or not (out["sim_options"] is Dictionary):
			out["sim_options"] = {}
		if not out.has("best_times") or not (out["best_times"] is Dictionary):
			out["best_times"] = {}
	out["version"] = SAVE_VERSION
	return out
