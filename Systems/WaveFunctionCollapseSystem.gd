class_name WaveFunctionCollapseSystem
extends RefCounted

## Generic Wave Function Collapse solver.
## Operates on a flat 1D grid of cells. Each cell has a domain (set of
## candidate IDs with weights). Collapse proceeds lowest-entropy-first.
## Propagation enforces adjacency constraints supplied by the caller.
##
## This system is fully game-agnostic. It does not know about biomes, tiles,
## or any game-specific IDs. All domain and constraint logic is passed in
## via configuration dictionaries matching the schema described below.
##
## USAGE
## -----
## 1. Call configure() with grid dimensions and optional RNG seed.
## 2. Call set_cell_domain() to pre-constrain individual cells (optional).
## 3. Call run() to collapse the grid.
## 4. Read results via get_collapsed_grid() or get_cell_result().
##
## CONSTRAINT FORMAT
## -----------------
## adjacency_rules: Dictionary keyed by candidate_id.
##   Each value: Dictionary keyed by direction ("N","S","E","W")
##   mapping to an Array of allowed neighbor candidate IDs.
##   Example:
##     { "A": { "N": ["A","B"], "E": ["A"] }, "B": { "N": ["A"], "E": ["B"] } }
##
## DOMAIN FORMAT
## -------------
## Domain: Dictionary keyed by candidate_id, value is float weight (> 0).
##   Example: { "A": 3.0, "B": 1.5 }
##
## RESULT
## ------
## After run(), each collapsed cell holds exactly one candidate_id.
## Cells that could not be collapsed hold FALLBACK_ID.


const FALLBACK_ID: String = "__fallback__"

## Maximum number of collapse-retry attempts before applying fallbacks.
var max_retries: int = 50

## Grid dimensions.
var _cols: int = 0
var _rows: int = 0

## Seeded RNG for deterministic results.
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

## Per-cell domain: Array of Dictionary (candidate_id -> weight).
var _domains: Array = []

## Final collapsed results: Array of String (one per cell).
var _results: Array = []

## Adjacency rules passed in by the caller.
var _adjacency_rules: Dictionary = {}

## Fallback candidate ID used when all retries are exhausted.
var _fallback_id: String = FALLBACK_ID

## Direction index helpers.
const DIR_N: String = "N"
const DIR_S: String = "S"
const DIR_E: String = "E"
const DIR_W: String = "W"

## Opposite direction map.
const _OPPOSITE: Dictionary = {"N": "S", "S": "N", "E": "W", "W": "E"}

## Neighbor offsets: direction -> (dx, dy).
const _DIR_OFFSET: Dictionary = {
	"N": Vector2i(0, -1),
	"S": Vector2i(0, 1),
	"E": Vector2i(1, 0),
	"W": Vector2i(-1, 0),
}


## Configures the solver. Must be called before run().
## Parameters:
##   cols: Grid width in cells.
##   rows: Grid height in cells.
##   adjacency_rules: Constraint dictionary (see class docs).
##   initial_domain: Default domain for all cells (candidate_id -> weight).
##   rng_seed: Integer seed for deterministic results; 0 = randomise.
##   fallback_id: Candidate ID to place when collapse fails; defaults to FALLBACK_ID.
##   p_max_retries: Max backtrack attempts.
## Returns: nothing
func configure(
		cols: int,
		rows: int,
		adjacency_rules: Dictionary,
		initial_domain: Dictionary,
		rng_seed: int,
		fallback_id: String,
		p_max_retries: int) -> void:
	if cols <= 0 or rows <= 0:
		push_error("WaveFunctionCollapseSystem: grid dimensions must be > 0.")
		return
	_cols = cols
	_rows = rows
	_adjacency_rules = adjacency_rules
	_fallback_id = fallback_id
	max_retries = p_max_retries

	if rng_seed != 0:
		_rng.seed = rng_seed
	else:
		_rng.randomize()

	_domains.clear()
	_results.clear()
	var cell_count: int = cols * rows
	var i: int = 0
	while i < cell_count:
		_domains.append(initial_domain.duplicate(true))
		_results.append("")
		i += 1


## Pre-constrains a cell to a specific domain before running.
## Useful for setting border constraints or forced cells.
## Parameters:
##   cell_index: Flat cell index.
##   domain: Dictionary (candidate_id -> weight); replaces existing domain.
## Returns: nothing
func set_cell_domain(cell_index: int, domain: Dictionary) -> void:
	if cell_index < 0 or cell_index >= _domains.size():
		push_error("WaveFunctionCollapseSystem: set_cell_domain index out of range: " + str(cell_index))
		return
	_domains[cell_index] = domain.duplicate(true)


## Runs the WFC algorithm.
## Parameters: none
## Returns: true on full success, false if any fallbacks were applied.
func run() -> bool:
	var attempt: int = 0
	var success: bool = false

	while attempt <= max_retries:
		var attempt_domains: Array = _deep_copy_domains(_domains)
		var attempt_results: Array = []
		var cell_count: int = _cols * _rows
		var j: int = 0
		while j < cell_count:
			attempt_results.append("")
			j += 1

		var failed_cells: Array = _run_attempt(attempt_domains, attempt_results)
		if failed_cells.is_empty():
			_results = attempt_results
			success = true
			break

		attempt += 1
		_rng.seed = (_rng.seed + 7919) & 0x7FFFFFFF

	if not success:
		push_warning("WaveFunctionCollapseSystem: max retries exceeded. Applying fallbacks.")
		var fallback_domains: Array = _deep_copy_domains(_domains)
		var fallback_results: Array = []
		var fc: int = _cols * _rows
		var k: int = 0
		while k < fc:
			fallback_results.append("")
			k += 1
		_run_attempt_with_fallback(fallback_domains, fallback_results)
		_results = fallback_results

	return success


## Returns the fully collapsed grid as an Array of String candidate IDs.
## Index matches flat cell index (row-major: index = y * cols + x).
## Returns: Array[String]
func get_collapsed_grid() -> Array:
	return _results.duplicate()


## Returns the collapsed candidate ID for a single cell.
## Parameters:
##   cell_index: Flat cell index.
## Returns: String candidate ID, or empty string if not collapsed.
func get_cell_result(cell_index: int) -> String:
	if cell_index < 0 or cell_index >= _results.size():
		return ""
	return _results[cell_index]


## Returns true if the grid is fully collapsed (no empty results).
## Returns: bool
func is_fully_collapsed() -> bool:
	for res: String in _results:
		if res.is_empty():
			return false
	return true


## Runs one collapse attempt on cloned domains/results arrays.
## Returns: Array of cell indices that failed (empty = full success).
func _run_attempt(domains: Array, results: Array) -> Array:
	var total: int = _cols * _rows
	var collapsed_count: int = 0

	while collapsed_count < total:
		var target: int = _lowest_entropy_cell(domains, results)
		if target == -1:
			break

		var chosen: String = _weighted_pick(domains[target])
		if chosen.is_empty():
			return [target]

		results[target] = chosen
		domains[target] = {chosen: 1.0}
		collapsed_count += 1

		var contradiction: bool = _propagate(target, domains, results)
		if contradiction:
			return [target]

	return []


## Runs collapse with forced fallback on any domain-empty cell.
func _run_attempt_with_fallback(domains: Array, results: Array) -> void:
	var total: int = _cols * _rows
	var collapsed_count: int = 0

	while collapsed_count < total:
		var target: int = _lowest_entropy_cell(domains, results)
		if target == -1:
			break

		var chosen: String = _weighted_pick(domains[target])
		if chosen.is_empty():
			chosen = _fallback_id
		results[target] = chosen
		domains[target] = {chosen: 1.0}
		collapsed_count += 1
		_propagate(target, domains, results)


## Propagates constraints from a collapsed cell using BFS.
## Returns: true if a contradiction (empty domain) was encountered.
func _propagate(start: int, domains: Array, results: Array) -> bool:
	var queue: Array = [start]
	var in_queue: Dictionary = {start: true}

	while not queue.is_empty():
		var current: int = queue.pop_front()
		in_queue.erase(current)

		var cx: int = current % _cols
		var cy: int = floori(float(current) / float(_cols))
		var current_domain: Dictionary = domains[current]

		for dir: String in _DIR_OFFSET.keys():
			var offset: Vector2i = _DIR_OFFSET[dir]
			var nx: int = cx + offset.x
			var ny: int = cy + offset.y
			if nx < 0 or nx >= _cols or ny < 0 or ny >= _rows:
				continue

			var neighbor_idx: int = ny * _cols + nx
			if not results[neighbor_idx].is_empty():
				continue

			var allowed_set: Dictionary = {}
			for candidate: String in current_domain.keys():
				var candidate_rules: Dictionary = _adjacency_rules.get(candidate, {})
				var allowed_neighbors: Array = candidate_rules.get(dir, [])
				for nb: String in allowed_neighbors:
					allowed_set[nb] = true

			var neighbor_domain: Dictionary = domains[neighbor_idx]
			var new_domain: Dictionary = {}
			for nb_candidate: String in neighbor_domain.keys():
				if allowed_set.has(nb_candidate):
					new_domain[nb_candidate] = neighbor_domain[nb_candidate]

			if new_domain.size() < neighbor_domain.size():
				if new_domain.is_empty():
					return true
				domains[neighbor_idx] = new_domain
				if not in_queue.has(neighbor_idx):
					queue.append(neighbor_idx)
					in_queue[neighbor_idx] = true

	return false


## Finds the uncollapsed cell with the lowest Shannon entropy.
## Returns -1 if all cells are collapsed.
func _lowest_entropy_cell(domains: Array, results: Array) -> int:
	var best_idx: int = -1
	var best_entropy: float = INF

	var total: int = _cols * _rows
	var i: int = 0
	while i < total:
		if results[i].is_empty():
			var e: float = _entropy(domains[i])
			if e < best_entropy or (e == best_entropy and _rng.randf() < 0.5):
				best_entropy = e
				best_idx = i
		i += 1

	return best_idx


## Computes Shannon entropy of a domain dictionary.
## H = -sum(p * log(p)) where p = w / total_w.
## Returns: float
func _entropy(domain: Dictionary) -> float:
	var total_w: float = 0.0
	for w: float in domain.values():
		total_w += w
	if total_w <= 0.0:
		return 0.0
	var h: float = 0.0
	for w: float in domain.values():
		var p: float = w / total_w
		if p > 0.0:
			h -= p * log(p)
	return h


## Picks one candidate from a domain dictionary using weighted random selection.
## Returns: String candidate_id, or empty string if domain is empty.
func _weighted_pick(domain: Dictionary) -> String:
	if domain.is_empty():
		return ""
	var total_w: float = 0.0
	for w: float in domain.values():
		total_w += w
	if total_w <= 0.0:
		return domain.keys()[0]

	var roll: float = _rng.randf() * total_w
	var cumulative: float = 0.0
	for candidate: String in domain.keys():
		cumulative += domain[candidate]
		if roll <= cumulative:
			return candidate

	return domain.keys()[domain.size() - 1]


## Deep-copies the domains array (array of dictionaries).
## Returns: Array
func _deep_copy_domains(source: Array) -> Array:
	var copy: Array = []
	for d: Dictionary in source:
		copy.append(d.duplicate(true))
	return copy
