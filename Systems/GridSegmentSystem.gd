class_name GridSegmentSystem
extends RefCounted

## Reusable two-scale grid math helper.
## Converts between world tile addresses, macro cell coordinates, and micro
## tile coordinates within a macro cell. All calculations are pure integer
## math with no dependency on game-specific content.
##
## Scale definitions passed at construction:
##   macro_cols, macro_rows    — number of macro cells in each axis
##   micro_cols, micro_rows    — number of micro tiles per macro cell per axis
##
## Coordinate conventions:
##   macro:  (mx, my)  — column-major, 0-indexed
##   micro:  (lx, ly)  — local within macro, 0-indexed
##   global: (gx, gy)  — full world tile address


## Configuration set once at construction.
var macro_cols: int = 16
var macro_rows: int = 8
var micro_cols: int = 16
var micro_rows: int = 16


## Constructs the system with explicit grid dimensions.
## Parameters:
##   p_macro_cols: Number of macro columns.
##   p_macro_rows: Number of macro rows.
##   p_micro_cols: Number of micro columns per macro cell.
##   p_micro_rows: Number of micro rows per macro cell.
func _init(
		p_macro_cols: int,
		p_macro_rows: int,
		p_micro_cols: int,
		p_micro_rows: int) -> void:
	if p_macro_cols <= 0 or p_macro_rows <= 0 or p_micro_cols <= 0 or p_micro_rows <= 0:
		push_error("GridSegmentSystem: all dimensions must be > 0.")
		return
	macro_cols = p_macro_cols
	macro_rows = p_macro_rows
	micro_cols = p_micro_cols
	micro_rows = p_micro_rows


## Returns total macro cells in the world.
## Returns: int
func total_macro_cells() -> int:
	return macro_cols * macro_rows


## Returns total micro tiles per macro cell.
## Returns: int
func micro_tiles_per_cell() -> int:
	return micro_cols * micro_rows


## Returns total micro tiles in the entire world.
## Returns: int
func total_world_tiles() -> int:
	return macro_cols * macro_rows * micro_cols * micro_rows


## Converts a macro (mx, my) coordinate to a flat macro index.
## Parameters:
##   mx: Macro column (0..macro_cols-1).
##   my: Macro row (0..macro_rows-1).
## Returns: Flat macro index, or -1 if out of range.
func macro_to_index(mx: int, my: int) -> int:
	if not is_macro_valid(mx, my):
		return -1
	return my * macro_cols + mx


## Converts a flat macro index back to (mx, my) in a Vector2i.
## Parameters:
##   index: Flat macro index.
## Returns: Vector2i(mx, my), or Vector2i(-1, -1) if out of range.
func index_to_macro(index: int) -> Vector2i:
	if index < 0 or index >= total_macro_cells():
		return Vector2i(-1, -1)
	return Vector2i(index % macro_cols, index / macro_cols)


## Converts a local (lx, ly) within a macro cell to a flat local index.
## Parameters:
##   lx: Local column (0..micro_cols-1).
##   ly: Local row (0..micro_rows-1).
## Returns: Flat local index, or -1 if out of range.
func local_to_index(lx: int, ly: int) -> int:
	if not is_local_valid(lx, ly):
		return -1
	return ly * micro_cols + lx


## Converts a flat local index back to (lx, ly) in a Vector2i.
## Parameters:
##   local_idx: Flat local index (0..micro_tiles_per_cell()-1).
## Returns: Vector2i(lx, ly), or Vector2i(-1, -1) if out of range.
func index_to_local(local_idx: int) -> Vector2i:
	if local_idx < 0 or local_idx >= micro_tiles_per_cell():
		return Vector2i(-1, -1)
	return Vector2i(local_idx % micro_cols, local_idx / micro_cols)


## Converts a global tile address (gx, gy) to macro coordinates and local
## coordinates. Returns a Dictionary with keys: mx, my, lx, ly.
## Parameters:
##   gx: Global tile column.
##   gy: Global tile row.
## Returns: Dictionary { mx, my, lx, ly }, or empty dict if out of range.
func global_to_coords(gx: int, gy: int) -> Dictionary:
	var world_w: int = macro_cols * micro_cols
	var world_h: int = macro_rows * micro_rows
	if gx < 0 or gx >= world_w or gy < 0 or gy >= world_h:
		return {}
	return {
		"mx": gx / micro_cols,
		"my": gy / micro_rows,
		"lx": gx % micro_cols,
		"ly": gy % micro_rows,
	}


## Converts macro + local coordinates back to a global tile address.
## Parameters:
##   mx: Macro column.
##   my: Macro row.
##   lx: Local column.
##   ly: Local row.
## Returns: Vector2i(gx, gy), or Vector2i(-1, -1) if any coordinate is invalid.
func coords_to_global(mx: int, my: int, lx: int, ly: int) -> Vector2i:
	if not is_macro_valid(mx, my) or not is_local_valid(lx, ly):
		return Vector2i(-1, -1)
	return Vector2i(mx * micro_cols + lx, my * micro_rows + ly)


## Returns the unique string cache key for a macro cell.
## Deterministic. Used as dictionary key in WorldMapState and save metadata.
## Parameters:
##   mx: Macro column.
##   my: Macro row.
## Returns: String key e.g. "4_2".
func macro_chunk_key(mx: int, my: int) -> String:
	return str(mx) + "_" + str(my)


## Parses a chunk key string back into a Vector2i macro coordinate.
## Parameters:
##   key: String in format "mx_my".
## Returns: Vector2i(mx, my), or Vector2i(-1, -1) on parse failure.
func chunk_key_to_macro(key: String) -> Vector2i:
	var parts: PackedStringArray = key.split("_")
	if parts.size() != 2:
		return Vector2i(-1, -1)
	if not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return Vector2i(-1, -1)
	return Vector2i(parts[0].to_int(), parts[1].to_int())


## Computes the flat bit address for a tile within the full-world reveal bitmask.
## Layout: macro cells in row-major order; within each macro cell, local tiles
## in row-major order.
## Parameters:
##   mx: Macro column.
##   my: Macro row.
##   lx: Local column.
##   ly: Local row.
## Returns: Bit index into reveal bitmask, or -1 if coordinates invalid.
func reveal_bit_address(mx: int, my: int, lx: int, ly: int) -> int:
	if not is_macro_valid(mx, my) or not is_local_valid(lx, ly):
		return -1
	var macro_idx: int = my * macro_cols + mx
	var local_idx: int = ly * micro_cols + lx
	return macro_idx * micro_tiles_per_cell() + local_idx


## Returns true if (mx, my) is within macro grid bounds.
## Parameters:
##   mx: Macro column.
##   my: Macro row.
## Returns: bool
func is_macro_valid(mx: int, my: int) -> bool:
	return mx >= 0 and mx < macro_cols and my >= 0 and my < macro_rows


## Returns true if (lx, ly) is within local micro grid bounds.
## Parameters:
##   lx: Local column.
##   ly: Local row.
## Returns: bool
func is_local_valid(lx: int, ly: int) -> bool:
	return lx >= 0 and lx < micro_cols and ly >= 0 and ly < micro_rows


## Returns all valid (mx, my) Vector2i neighbors of a macro cell.
## Cardinal directions only (no diagonals).
## Parameters:
##   mx: Macro column.
##   my: Macro row.
## Returns: Array[Vector2i]
func macro_neighbors(mx: int, my: int) -> Array:
	var result: Array = []
	var offsets: Array = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]
	for offset: Vector2i in offsets:
		var nx: int = mx + offset.x
		var ny: int = my + offset.y
		if is_macro_valid(nx, ny):
			result.append(Vector2i(nx, ny))
	return result


## Returns all valid (lx, ly) Vector2i neighbors of a local tile within a micro cell.
## Cardinal directions only.
## Parameters:
##   lx: Local column.
##   ly: Local row.
## Returns: Array[Vector2i]
func local_neighbors(lx: int, ly: int) -> Array:
	var result: Array = []
	var offsets: Array = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]
	for offset: Vector2i in offsets:
		var nx: int = lx + offset.x
		var ny: int = ly + offset.y
		if is_local_valid(nx, ny):
			result.append(Vector2i(nx, ny))
	return result
