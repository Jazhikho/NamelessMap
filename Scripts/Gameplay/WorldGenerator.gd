class_name WorldGenerator
extends RefCounted

var grid: GridSegmentSystem
var hq_cell: Vector2i = Vector2i(-1, -1)
var _biome_by_macro: Array = []
var _micro_cache: Dictionary = {}
var _world_seed: int = 1


## Generates macro grid and picks HQ cell.
## Parameters:
##   world_seed: RNG seed for macro WFC.
##   macro_cols, macro_rows: Macro dimensions.
##   micro_cols, micro_rows: Micro tiles per macro cell.
## Returns: nothing
func generate(
		world_seed: int,
		macro_cols: int,
		macro_rows: int,
		micro_cols: int,
		micro_rows: int) -> void:
	_world_seed = world_seed
	if _world_seed == 0:
		_world_seed = 1
	_micro_cache.clear()
	grid = GridSegmentSystem.new(macro_cols, macro_rows, micro_cols, micro_rows)
	var wfc: WaveFunctionCollapseSystem = WaveFunctionCollapseSystem.new()
	wfc.configure(
		macro_cols,
		macro_rows,
		GameContent.macro_adjacency_rules(),
		GameContent.MACRO_DOMAIN,
		_world_seed,
		"plains",
		50)
	wfc.run()
	_biome_by_macro = wfc.get_collapsed_grid()
	hq_cell = _pick_hq_cell()


func biome_at_index(idx: int) -> String:
	if idx < 0 or idx >= _biome_by_macro.size():
		return ""
	return _biome_by_macro[idx]


func biome_at(mx: int, my: int) -> String:
	return biome_at_index(grid.macro_to_index(mx, my))


## Returns flat micro tile id array for a macro cell (lazy, cached, seed-deterministic).
## Parameters:
##   mx, my: Macro coordinates.
## Returns: Array of tile id strings.
func generate_micro(mx: int, my: int) -> Array:
	var key: String = grid.macro_chunk_key(mx, my)
	if _micro_cache.has(key):
		return _micro_cache[key]
	var biome: String = biome_at(mx, my)
	var macro_idx: int = grid.macro_to_index(mx, my)
	var cell_seed: int = ((_world_seed * 31337 + macro_idx * 7919 + 1) & 0x7FFFFFFF)
	if cell_seed == 0:
		cell_seed = 1
	var adjacency: Dictionary = _micro_adjacency_for_cell(mx, my, biome)
	var wfc: WaveFunctionCollapseSystem = WaveFunctionCollapseSystem.new()
	wfc.configure(
		grid.micro_cols,
		grid.micro_rows,
		adjacency,
		GameContent.micro_domain(biome),
		cell_seed,
		GameContent.micro_fallback(biome),
		20)
	_apply_micro_border_domains(wfc, mx, my, biome)
	wfc.run()
	var result: Array = wfc.get_collapsed_grid()
	_micro_cache[key] = result
	return result


func _macro_neighbor_biome(mx: int, my: int, dx: int, dy: int, local_biome: String) -> String:
	var nx: int = mx + dx
	var ny: int = my + dy
	if not grid.is_macro_valid(nx, ny):
		return local_biome
	var neighbor: String = biome_at(nx, ny)
	if neighbor == local_biome:
		return local_biome
	return neighbor


func _micro_adjacency_for_cell(mx: int, my: int, local_biome: String) -> Dictionary:
	var adjacency: Dictionary = GameContent.micro_adjacency(local_biome)
	var dirs: Array = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]
	for dir: Vector2i in dirs:
		var nb: String = _macro_neighbor_biome(mx, my, dir.x, dir.y, local_biome)
		if nb == local_biome:
			continue
		adjacency = GameContent.merge_adjacency_rules(adjacency, GameContent.micro_adjacency(nb))
	return adjacency


func _apply_micro_border_domains(
		wfc: WaveFunctionCollapseSystem,
		mx: int,
		my: int,
		local_biome: String) -> void:
	var cols: int = grid.micro_cols
	var rows: int = grid.micro_rows
	var depth: int = GameContent.MICRO_BORDER_DEPTH
	var ly: int = 0
	while ly < rows:
		var lx: int = 0
		while lx < cols:
			var blend: float = _micro_border_blend(mx, my, lx, ly, cols, rows, local_biome)
			var idx: int = ly * cols + lx
			if blend <= 0.0:
				lx += 1
				continue
			var neighbor_biome: String = _strongest_neighbor_biome(mx, my, lx, ly, cols, rows, local_biome)
			if neighbor_biome == local_biome:
				lx += 1
				continue
			var domain: Dictionary = GameContent.micro_blended_domain(local_biome, neighbor_biome, blend)
			wfc.set_cell_domain(idx, domain)
			lx += 1
		ly += 1


func _strongest_neighbor_biome(
		mx: int,
		my: int,
		lx: int,
		ly: int,
		cols: int,
		rows: int,
		local_biome: String) -> String:
	var best_biome: String = local_biome
	var best_blend: float = 0.0
	var depth: int = GameContent.MICRO_BORDER_DEPTH
	var north_blend: float = 0.0
	if ly < depth:
		north_blend = float(depth - ly) / float(depth)
	var south_blend: float = 0.0
	var south_dist: int = rows - 1 - ly
	if south_dist < depth:
		south_blend = float(depth - south_dist) / float(depth)
	var west_blend: float = 0.0
	if lx < depth:
		west_blend = float(depth - lx) / float(depth)
	var east_blend: float = 0.0
	var east_dist: int = cols - 1 - lx
	if east_dist < depth:
		east_blend = float(depth - east_dist) / float(depth)
	if north_blend > best_blend:
		best_blend = north_blend
		best_biome = _macro_neighbor_biome(mx, my, 0, -1, local_biome)
	if south_blend > best_blend:
		best_blend = south_blend
		best_biome = _macro_neighbor_biome(mx, my, 0, 1, local_biome)
	if west_blend > best_blend:
		best_blend = west_blend
		best_biome = _macro_neighbor_biome(mx, my, -1, 0, local_biome)
	if east_blend > best_blend:
		best_blend = east_blend
		best_biome = _macro_neighbor_biome(mx, my, 1, 0, local_biome)
	return best_biome


func _micro_border_blend(
		mx: int,
		my: int,
		lx: int,
		ly: int,
		cols: int,
		rows: int,
		local_biome: String) -> float:
	var depth: int = GameContent.MICRO_BORDER_DEPTH
	var best: float = 0.0
	if ly < depth:
		var nb: String = _macro_neighbor_biome(mx, my, 0, -1, local_biome)
		if nb != local_biome:
			best = maxf(best, float(depth - ly) / float(depth))
	if rows - 1 - ly < depth:
		var nb_s: String = _macro_neighbor_biome(mx, my, 0, 1, local_biome)
		if nb_s != local_biome:
			var dist_s: int = rows - 1 - ly
			best = maxf(best, float(depth - dist_s) / float(depth))
	if lx < depth:
		var nb_w: String = _macro_neighbor_biome(mx, my, -1, 0, local_biome)
		if nb_w != local_biome:
			best = maxf(best, float(depth - lx) / float(depth))
	if cols - 1 - lx < depth:
		var nb_e: String = _macro_neighbor_biome(mx, my, 1, 0, local_biome)
		if nb_e != local_biome:
			var dist_e: int = cols - 1 - lx
			best = maxf(best, float(depth - dist_e) / float(depth))
	return best


func _pick_hq_cell() -> Vector2i:
	var cx: float = float(grid.macro_cols - 1) / 2.0
	var cy: float = float(grid.macro_rows - 1) / 2.0
	var best: Vector2i = Vector2i(0, 0)
	var best_score: float = INF
	for my in grid.macro_rows:
		for mx in grid.macro_cols:
			var biome: String = biome_at(mx, my)
			var dist: float = absf(float(mx) - cx) + absf(float(my) - cy)
			var score: float = dist + GameContent.biome_move_cost(biome) * 0.5
			if score < best_score:
				best_score = score
				best = Vector2i(mx, my)
	return best
