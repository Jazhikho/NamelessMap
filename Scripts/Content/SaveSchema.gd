class_name SaveSchema
extends RefCounted

## Maps Expedition HQ runtime state <-> OfflineSaveSystem.SavePayload.

const SAVE_PATH := "user://expedition_hq_save.json"
const VERSION := 3


static func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


static func read() -> OfflineSaveSystem.SavePayload:
	var fallback: OfflineSaveSystem.SavePayload = OfflineSaveSystem.SavePayload.new()
	return OfflineSaveSystem.load_or_fallback(SAVE_PATH, fallback)


static func is_valid_world(payload: OfflineSaveSystem.SavePayload) -> bool:
	return payload.metadata.has("world_seed") and payload.metadata.has("hq")


## Serializes charted living-wonder summaries keyed by cell.
## Parameters:
##   wonder_at_cell: Dictionary keyed by "x,y" with summary strings.
## Returns: Array of { cell, summary } dictionaries for save metadata.
static func export_wonders(wonder_at_cell: Dictionary) -> Array:
	var out: Array = []
	for key_variant: Variant in wonder_at_cell.keys():
		var key: String = String(key_variant)
		var parts: PackedStringArray = key.split(",")
		if parts.size() != 2:
			continue
		out.append({
			"cell": [int(parts[0]), int(parts[1])],
			"summary": String(wonder_at_cell[key_variant]),
		})
	return out


## Restores wonder summaries from save metadata.
## Parameters:
##   raw: Saved wonders array from metadata.
## Returns: Dictionary keyed by "x,y" with summary strings.
static func import_wonders(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not raw is Array:
		return out
	for entry_variant: Variant in raw as Array:
		if not entry_variant is Dictionary:
			continue
		var entry: Dictionary = entry_variant as Dictionary
		var cell_raw: Variant = entry.get("cell", [])
		if not cell_raw is Array:
			continue
		var cell_arr: Array = cell_raw as Array
		if cell_arr.size() < 2:
			continue
		var key: String = "%d,%d" % [int(cell_arr[0]), int(cell_arr[1])]
		out[key] = String(entry.get("summary", ""))
	return out


## Serializes awarded chart milestone percents for save metadata.
## Parameters:
##   awarded: Dictionary of milestone percent -> true.
## Returns: Array of integer milestone percents already granted.
static func export_chart_milestones(awarded: Dictionary) -> Array:
	var out: Array = []
	for key_variant: Variant in awarded.keys():
		out.append(int(key_variant))
	return out


## Restores awarded chart milestones from save metadata.
## Parameters:
##   raw: Saved milestone array from metadata.
## Returns: Dictionary of milestone percent -> true.
static func import_chart_milestones(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not raw is Array:
		return out
	for entry_variant: Variant in raw as Array:
		out[int(entry_variant)] = true
	return out


static func write(
		world_seed: int,
		day: int,
		macro_cols: int,
		macro_rows: int,
		hq: Vector2i,
		revealed: Array,
		teams: Array,
		stats: StatSimulationSystem.StatState,
		hq_reloc: Dictionary = {},
		wonders: Dictionary = {},
		chart_milestones_awarded: Dictionary = {}) -> bool:
	var payload: OfflineSaveSystem.SavePayload = OfflineSaveSystem.SavePayload.new()
	payload.version = VERSION
	payload.stats = stats.values.duplicate(true)
	payload.max_stats = stats.max_values.duplicate(true)
	payload.metadata = {
		"world_seed": world_seed,
		"day": day,
		"macro_cols": macro_cols,
		"macro_rows": macro_rows,
		"hq": [hq.x, hq.y],
		"revealed": revealed,
		"teams": teams,
		"hq_reloc": hq_reloc,
		"run_difficulty": GameContent.get_active_run_difficulty(),
		"wonders": export_wonders(wonders),
		"chart_milestones_awarded": export_chart_milestones(chart_milestones_awarded),
	}
	return OfflineSaveSystem.write_payload(SAVE_PATH, payload)


static func delete() -> void:
	OfflineSaveSystem.delete_save(SAVE_PATH)
