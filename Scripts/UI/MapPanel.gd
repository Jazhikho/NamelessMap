class_name MapPanel
extends Control

signal cell_clicked(coord: Vector2i)
signal cell_hovered(coord: Vector2i)

const CELL_PX := 40
const PAD := 1
const REVEAL_FLASH_DURATION := 0.35
const DISPATCH_PULSE_DURATION := 0.45

var _grid: GridSegmentSystem
var _world: WorldGenerator
var _map: WorldMapState
var _teams: Array = []
var _selected_team_id: int = -1
var _hq: Vector2i = Vector2i(-1, -1)
var _hq_path: Array = []
var _hq_progress: float = 0.0
var _hq_dest: Vector2i = Vector2i(-1, -1)
var _hover: Vector2i = Vector2i(-1, -1)
var _micro_px: int = 5
var _font: Font = ThemeDB.fallback_font

var _reveal_flashes: Dictionary = {}
var _dispatch_pulses: Dictionary = {}
var _preview_path: Array = []
var _preview_from: Vector2i = Vector2i(-1, -1)
var _wonder_cells: Dictionary = {}
var _pulse_time: float = 0.0


func _ready() -> void:
	mouse_exited.connect(_on_mouse_exited)


func _on_mouse_exited() -> void:
	if _hover.x >= 0:
		_hover = Vector2i(-1, -1)
		cell_hovered.emit(_hover)
		queue_redraw()


func bind(grid: GridSegmentSystem, world: WorldGenerator, map_state: WorldMapState) -> void:
	_grid = grid
	_world = world
	_map = map_state
	_micro_px = CELL_PX / maxi(grid.micro_cols, 1)
	_reveal_flashes.clear()
	_dispatch_pulses.clear()
	_preview_path.clear()
	custom_minimum_size = Vector2(grid.macro_cols * CELL_PX, grid.macro_rows * CELL_PX)
	set_process(not map_state.is_complete())
	queue_redraw()


## Plays a short dispatch confirmation ring on a frontier cell.
## Parameters:
##   cell: Macro cell coordinate.
## Returns: nothing
func pulse_dispatch(cell: Vector2i) -> void:
	_dispatch_pulses[_fkey(cell)] = 0.0
	set_process(true)
	queue_redraw()


func set_view(teams: Array, selected_team_id: int, hq: Vector2i, hq_path: Array = [], hq_progress: float = 0.0, hq_dest: Vector2i = Vector2i(-1, -1)) -> void:
	_teams = teams
	_selected_team_id = selected_team_id
	_hq = hq
	_hq_path = hq_path
	_hq_progress = hq_progress
	_hq_dest = hq_dest
	queue_redraw()


func set_preview(path: Array, from: Vector2i) -> void:
	_preview_path = path
	_preview_from = from
	queue_redraw()


## Marks charted cells that contain a living wonder for map markers.
## Parameters:
##   wonders: Dictionary keyed by "x,y" with summary strings.
## Returns: nothing
func set_wonders(wonders: Dictionary) -> void:
	_wonder_cells = wonders.duplicate()
	queue_redraw()


func flash_cells(cells: Array) -> void:
	for c: Variant in cells:
		if c is Vector2i:
			var cell: Vector2i = c as Vector2i
			_reveal_flashes[_fkey(cell)] = 0.0
	if not _reveal_flashes.is_empty():
		set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_pulse_time += delta
	var needs_process: bool = false
	if not _reveal_flashes.is_empty():
		needs_process = true
	if not _dispatch_pulses.is_empty():
		needs_process = true
	if _grid != null and _map != null and not _map.is_complete():
		needs_process = true
	var to_remove: Array = []
	for key: Variant in _reveal_flashes.keys():
		_reveal_flashes[key] = float(_reveal_flashes[key]) + delta / REVEAL_FLASH_DURATION
		if float(_reveal_flashes[key]) >= 1.0:
			to_remove.append(key)
	for k: Variant in to_remove:
		_reveal_flashes.erase(k)
	var to_remove_dispatch: Array = []
	for dkey: Variant in _dispatch_pulses.keys():
		_dispatch_pulses[dkey] = float(_dispatch_pulses[dkey]) + delta / DISPATCH_PULSE_DURATION
		if float(_dispatch_pulses[dkey]) >= 1.0:
			to_remove_dispatch.append(dkey)
	for dk: Variant in to_remove_dispatch:
		_dispatch_pulses.erase(dk)
	set_process(needs_process)
	if needs_process:
		queue_redraw()


func _fkey(c: Vector2i) -> String:
	return "%d_%d" % [c.x, c.y]


func _cell_origin(c: Vector2i) -> Vector2:
	return Vector2(float(c.x * CELL_PX), float(c.y * CELL_PX))


func _cell_rect(c: Vector2i) -> Rect2:
	var origin: Vector2 = _cell_origin(c)
	return Rect2(origin.x, origin.y, float(CELL_PX), float(CELL_PX))


func _cell_at(p: Vector2) -> Vector2i:
	var mx: int = int(p.x) / CELL_PX
	var my: int = int(p.y) / CELL_PX
	if _grid != null and _grid.is_macro_valid(mx, my):
		return Vector2i(mx, my)
	return Vector2i(-1, -1)


func _center(c: Vector2i) -> Vector2:
	return Vector2(
		float(c.x * CELL_PX) + CELL_PX * 0.5,
		float(c.y * CELL_PX) + CELL_PX * 0.5)


func _gui_input(event: InputEvent) -> void:
	if _grid == null:
		return
	if event is InputEventMouseMotion:
		var c: Vector2i = _cell_at(event.position)
		if c != _hover:
			_hover = c
			cell_hovered.emit(c)
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var c2: Vector2i = _cell_at(event.position)
		if c2.x >= 0:
			cell_clicked.emit(c2)


static func _tile_noise(gx: int, gy: int) -> float:
	var h: int = ((gx * 374761393 + gy * 668265263) & 0x7FFFFFFF) % 1000
	return (float(h) / 1000.0 - 0.5) * 0.06


func _draw() -> void:
	if _grid == null:
		return
	var mc: int = _grid.micro_cols
	var mr: int = _grid.micro_rows
	var map_w: float = float(_grid.macro_cols * CELL_PX)
	var map_h: float = float(_grid.macro_rows * CELL_PX)

	for my in _grid.macro_rows:
		for mx in _grid.macro_cols:
			var ox: int = mx * CELL_PX
			var oy: int = my * CELL_PX
			if _map.is_macro_revealed(mx, my):
				var micro: Array = _world.generate_micro(mx, my)
				for ly in mr:
					for lx in mc:
						var tid: String = String(micro[ly * mc + lx])
						var base_c: Color = GameContent.micro_tile_color(tid)
						var n: float = _tile_noise(mx * mc + lx, my * mr + ly)
						var fc: Color = Color(
							clampf(base_c.r + n, 0.0, 1.0),
							clampf(base_c.g + n, 0.0, 1.0),
							clampf(base_c.b + n, 0.0, 1.0))
						draw_rect(
							Rect2(ox + lx * _micro_px, oy + ly * _micro_px, _micro_px, _micro_px),
							fc)
				var fk: String = _fkey(Vector2i(mx, my))
				if _reveal_flashes.has(fk):
					var alpha: float = (1.0 - float(_reveal_flashes[fk])) * 0.55
					draw_rect(Rect2(ox, oy, CELL_PX, CELL_PX), Color(1, 1, 1, alpha))
			elif _map.is_frontier(mx, my):
				var pulse: float = 0.5 + 0.5 * sin(_pulse_time * 3.2)
				var fog_c: Color = UiTheme.FOG_FRONTIER.lerp(UiTheme.ACCENT, pulse * 0.12)
				draw_rect(
					Rect2(ox + PAD, oy + PAD, CELL_PX - PAD * 2, CELL_PX - PAD * 2),
					fog_c)
			else:
				draw_rect(
					Rect2(ox + PAD, oy + PAD, CELL_PX - PAD * 2, CELL_PX - PAD * 2),
					UiTheme.FOG)

	for gx in _grid.macro_cols + 1:
		draw_line(
			Vector2(gx * CELL_PX, 0),
			Vector2(gx * CELL_PX, map_h),
			UiTheme.GRID_LINE,
			1.0)
	for gy in _grid.macro_rows + 1:
		draw_line(
			Vector2(0, gy * CELL_PX),
			Vector2(map_w, gy * CELL_PX),
			UiTheme.GRID_LINE,
			1.0)

	for my2 in _grid.macro_rows:
		for mx2 in _grid.macro_cols:
			if _map.is_frontier(mx2, my2):
				var pulse_b: float = 0.5 + 0.5 * sin(_pulse_time * 3.2 + float(mx2 + my2) * 0.4)
				var border_a: Color = UiTheme.ACCENT
				border_a.a = lerpf(0.55, 1.0, pulse_b)
				var fr: Rect2 = Rect2(
					mx2 * CELL_PX + 1,
					my2 * CELL_PX + 1,
					CELL_PX - 2,
					CELL_PX - 2)
				draw_rect(fr, border_a, false, lerpf(1.2, 2.0, pulse_b))

	for dkey: Variant in _dispatch_pulses.keys():
		var parts: PackedStringArray = String(dkey).split("_")
		if parts.size() != 2:
			continue
		var dx: int = int(parts[0])
		var dy: int = int(parts[1])
		var prog: float = float(_dispatch_pulses[dkey])
		var ring_c: Color = UiTheme.ACCENT
		ring_c.a = (1.0 - prog) * 0.85
		var inset: float = prog * 6.0
		var dr: Rect2 = Rect2(
			dx * CELL_PX + 1.0 + inset,
			dy * CELL_PX + 1.0 + inset,
			CELL_PX - 2.0 - inset * 2.0,
			CELL_PX - 2.0 - inset * 2.0)
		draw_rect(dr, ring_c, false, 2.0)

	draw_rect(Rect2(0, 0, map_w, map_h), UiTheme.MAP_BORDER, false, 2.0)

	for wkey: Variant in _wonder_cells.keys():
		var wparts: PackedStringArray = String(wkey).split(",")
		if wparts.size() != 2:
			continue
		var wx: int = int(wparts[0])
		var wy: int = int(wparts[1])
		if not _map.is_macro_revealed(wx, wy):
			continue
		var star_x: float = float(wx * CELL_PX) + float(CELL_PX) - 12.0
		var star_y: float = float(wy * CELL_PX) + 14.0
		var star_col: Color = UiTheme.TEXT_BRIGHT
		draw_string(_font, Vector2(star_x, star_y), "\u2605", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, star_col)

	if _hq.x >= 0:
		var hq_draw_pos: Vector2 = _center(_hq)
		if not _hq_path.is_empty():
			var hq_next: Vector2i = _hq_path[0]
			var hq_cost: float = GameContent.biome_move_cost(_world.biome_at(hq_next.x, hq_next.y))
			var hq_frac: float = clampf(_hq_progress / maxf(hq_cost, 0.001), 0.0, 1.0)
			hq_draw_pos = _center(_hq).lerp(_center(hq_next), hq_frac)
		var hq_rect: Rect2 = _cell_rect(_hq)
		var hq_size: int = 13
		var hq_col: Color = Color.WHITE
		var str_size: Vector2 = _font.get_string_size("HQ", HORIZONTAL_ALIGNMENT_LEFT, -1, hq_size)
		var lx: float = hq_draw_pos.x - str_size.x * 0.5
		var ly: float = hq_draw_pos.y + str_size.y * 0.35
		var label_pos: Vector2 = Vector2(lx, ly)
		draw_string(_font, label_pos + Vector2(-1.0, 0.0), "HQ", HORIZONTAL_ALIGNMENT_LEFT, -1, hq_size, hq_col)
		draw_string(_font, label_pos + Vector2(1.0, 0.0), "HQ", HORIZONTAL_ALIGNMENT_LEFT, -1, hq_size, hq_col)
		draw_string(_font, label_pos, "HQ", HORIZONTAL_ALIGNMENT_LEFT, -1, hq_size, hq_col)
		draw_rect(
			Rect2(hq_rect.position.x + 1, hq_rect.position.y + 1, hq_rect.size.x - 2, hq_rect.size.y - 2),
			Color(1, 1, 1, 0.7),
			false,
			2.0)

	if not _hq_path.is_empty():
		var hq_pts: PackedVector2Array = [_center(_hq)]
		for hc: Vector2i in _hq_path:
			hq_pts.append(_center(hc))
		if hq_pts.size() >= 2:
			draw_polyline(hq_pts, Color(0.95, 0.92, 0.55, 0.9), 2.5, true)
		if _hq_dest.x >= 0:
			_draw_circle_outline(_center(_hq_dest), CELL_PX * 0.34, Color(0.95, 0.92, 0.55, 0.95))

	for t: ExpeditionTeam in _teams:
		if t.is_idle():
			continue
		var col: Color = UiTheme.team_color(t.id)
		col.a = 0.85
		var line_w: float = 2.0
		if t.id == _selected_team_id:
			line_w = 3.5
			col.a = 1.0
		var pts: PackedVector2Array = [_center(t.pos)]
		for c: Vector2i in t.path:
			pts.append(_center(c))
		if pts.size() >= 2:
			draw_polyline(pts, col, line_w, true)
		if t.dest.x >= 0:
			var dest_r: float = CELL_PX * 0.32
			if t.id == _selected_team_id:
				dest_r = CELL_PX * 0.36
			_draw_circle_outline(_center(t.dest), dest_r, col)

	if not _preview_path.is_empty() and _preview_from.x >= 0:
		var prev_pts: Array = [_center(_preview_from)]
		for c2: Vector2i in _preview_path:
			prev_pts.append(_center(c2))
		var seg_i: int = 0
		while seg_i < prev_pts.size() - 1:
			_draw_dashed_line(
				prev_pts[seg_i],
				prev_pts[seg_i + 1],
				UiTheme.PREVIEW_PATH,
				2.0,
				6.0,
				4.0)
			seg_i += 1

	for t2: ExpeditionTeam in _teams:
		var mpos: Vector2 = _center(t2.pos)
		if not t2.is_idle() and not t2.path.is_empty():
			if t2.is_backtracking():
				var back_cost: float = GameContent.biome_move_cost(
					_world.biome_at(t2.backtrack_from_tile.x, t2.backtrack_from_tile.y))
				var back_frac: float = clampf(t2.backtrack_remaining / maxf(back_cost, 0.001), 0.0, 1.0)
				mpos = _center(t2.pos).lerp(_center(t2.backtrack_from_tile), back_frac)
			else:
				var nxt: Vector2i = t2.path[0]
				var cost: float = GameContent.biome_move_cost(_world.biome_at(nxt.x, nxt.y))
				var frac: float = clampf(t2.progress / maxf(cost, 0.001), 0.0, 1.0)
				mpos = _center(t2.pos).lerp(_center(nxt), frac)
		var tc: Color = UiTheme.team_color(t2.id)
		draw_circle(mpos, 10.0, tc)
		_draw_circle_outline(mpos, 10.0, Color.WHITE)
		if t2.id == _selected_team_id:
			_draw_circle_outline(mpos, 13.0, UiTheme.ACCENT)
		draw_string(
			_font,
			mpos + Vector2(-8, 4),
			str(t2.id),
			HORIZONTAL_ALIGNMENT_CENTER,
			16,
			11,
			Color(0, 0, 0))

	if _hover.x >= 0:
		var hov: Rect2 = _cell_rect(_hover)
		draw_rect(
			Rect2(hov.position.x + 1, hov.position.y + 1, hov.size.x - 2, hov.size.y - 2),
			Color(1, 1, 1, 0.45),
			false,
			1.5)


func _draw_circle_outline(center_pos: Vector2, radius: float, color: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	var seg: int = 20
	var i: int = 0
	while i <= seg:
		var a: float = TAU * float(i) / float(seg)
		pts.append(center_pos + Vector2(cos(a), sin(a)) * radius)
		i += 1
	draw_polyline(pts, color, 1.5, true)


func _draw_dashed_line(
		from: Vector2,
		to: Vector2,
		color: Color,
		width: float,
		dash: float,
		gap: float) -> void:
	var dir: Vector2 = to - from
	var length: float = dir.length()
	if length < 0.001:
		return
	dir = dir / length
	var pos: float = 0.0
	while pos < length:
		var seg_end: float = minf(pos + dash, length)
		draw_line(from + dir * pos, from + dir * seg_end, color, width)
		pos = seg_end + gap
