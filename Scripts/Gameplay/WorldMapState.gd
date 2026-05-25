class_name WorldMapState
extends RefCounted

var _revealed: Dictionary = {}
var _total_units: int = 0
var _grid: GridSegmentSystem


func setup(grid: GridSegmentSystem) -> void:
	_grid = grid
	_revealed.clear()
	_total_units = grid.total_macro_cells()


func reveal_macro(mx: int, my: int) -> bool:
	var bit: int = _grid.reveal_bit_address(mx, my, 0, 0)
	if bit < 0 or _revealed.has(bit):
		return false
	_revealed[bit] = true
	return true


func is_macro_revealed(mx: int, my: int) -> bool:
	return _revealed.has(_grid.reveal_bit_address(mx, my, 0, 0))


## Frontier = uncharted cell orthogonally adjacent to charted land.
## Parameters:
##   mx, my: Macro coordinates.
## Returns: True if explorable frontier.
func is_frontier(mx: int, my: int) -> bool:
	if not _grid.is_macro_valid(mx, my):
		return false
	if is_macro_revealed(mx, my):
		return false
	for n: Vector2i in _grid.macro_neighbors(mx, my):
		if is_macro_revealed(n.x, n.y):
			return true
	return false


func completion_ratio() -> float:
	if _total_units <= 0:
		return 0.0
	return float(_revealed.size()) / float(_total_units)


func is_complete() -> bool:
	return _revealed.size() >= _total_units


func export_revealed() -> Array:
	var out: Array = []
	for bit: int in _revealed.keys():
		out.append(bit)
	return out


func import_revealed(arr: Array) -> void:
	_revealed.clear()
	for v: Variant in arr:
		_revealed[int(v)] = true
