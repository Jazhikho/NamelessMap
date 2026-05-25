class_name GameBootstrap
extends Control

const MACRO_COLS := 16
const MACRO_ROWS := 16
const MICRO_COLS := 8
const MICRO_ROWS := 8
const REPORT_LINE_GAP := 0.22
const SIDE_PANEL_WIDTH := 290

var _phase_tick: PhaseTickSystem
var _stats: StatSimulationSystem.StatState
var _world: WorldGenerator
var _map: WorldMapState
var _grid: GridSegmentSystem
var _teams: TeamManager

var _catalog: CatalogLookupSystem
var _event_resolver: ExpeditionDayEventResolver
var _event_rng: RandomNumberGenerator
var _report_queue: TimedMessageQueueSystem
var _supplies_threshold: ThresholdStateSystem
var _morale_threshold: ThresholdStateSystem
var _audio: GameAudioController

var _hq: HqPanel
var _map_panel: MapPanel
var _roster: TeamRosterPanel
var _log: LogPanel
var _info: Label
var _info_panel: PanelContainer
var _onboard_hint: Label
var _saved_label: Label
var _legend_dock: BiomeLegendDockPanel
var _overlay: GameOverlayPanel
var _journal_toast: JournalToastPanel
var _choice_toast: ChoiceToastPanel
var _pause_menu: PauseMenuPanel
var _esc_hint: Label
var _restart_dialog: ConfirmationDialog
var _reset_data_dialog: ConfirmationDialog
var _ui_layer: CanvasLayer

var _day: int = 1
var _collapsed: bool = false
var _completed: bool = false
var _world_seed: int = 0
var _active_cols: int = MACRO_COLS
var _active_rows: int = MACRO_ROWS
var _selected_team_id: int = -1
var _day_arrivals: Array = []
var _resolving_day: bool = false
var _pending_victory_team_count: int = 0
var _day_choice_prompts: Array = []
var _wonder_at_cell: Dictionary = {}
var _chart_milestones_awarded: Dictionary = {}
var _entry_fade: ColorRect
var _hq_reloc: HqRelocationState
var _hq_relocate_mode: bool = false


func _ready() -> void:
	GameSettings.load_settings()
	_apply_accessibility_settings()
	UiTheme.add_background(self )
	_build_ui()
	_build_systems()
	_apply_ui_layer_theme()
	ExpeditionStats.load_stats()
	GameContent.apply_active_run_difficulty_from_settings()
	_load_or_new()
	call_deferred("_sync_info_panel_width")
	call_deferred("_apply_accessibility_to_ui")
	_begin_entry_fade()


func _apply_ui_layer_theme() -> void:
	var ui_theme: Theme = theme
	_journal_toast.theme = ui_theme
	_choice_toast.theme = ui_theme
	_overlay.theme = ui_theme
	_pause_menu.theme = ui_theme


## Rebuilds UI theme from persisted accessibility settings.
## Returns: nothing
func _apply_accessibility_settings() -> void:
	UiTheme.configure_accessibility(
		GameSettings.is_accessibility_high_contrast(),
		GameSettings.is_accessibility_large_text(),
		GameSettings.is_accessibility_colorblind())
	theme = UiTheme.build_theme()


func _on_accessibility_settings_changed() -> void:
	_apply_accessibility_settings()
	_apply_ui_layer_theme()
	_apply_accessibility_to_ui()
	_refresh_ui()


## Pushes accessibility theme overrides to widgets that do not inherit sizes from Theme alone.
## Returns: nothing
func _apply_accessibility_to_ui() -> void:
	if _journal_toast != null:
		_journal_toast.apply_accessibility_theme()
	if _choice_toast != null:
		_choice_toast.apply_accessibility_theme()
	if _log != null:
		_log.apply_accessibility_theme()
	if _overlay != null:
		_overlay.apply_accessibility_theme()
	if _pause_menu != null:
		_pause_menu.apply_accessibility_theme()
	if _info != null:
		_info.add_theme_color_override("font_color", UiTheme.resolved_text_dim_color())
	if _onboard_hint != null:
		_onboard_hint.add_theme_color_override("font_color", UiTheme.resolved_text_dim_color())
	if _saved_label != null:
		_saved_label.add_theme_color_override("font_color", UiTheme.resolved_good_color())
	if _esc_hint != null:
		_esc_hint.add_theme_color_override("font_color", UiTheme.resolved_text_dim_color())
	if _hq != null:
		_hq.apply_accessibility_theme()


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for s: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(s, 12)
	add_child(margin)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vbox.add_theme_constant_override("separation", 8)
	margin.add_child(root_vbox)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 12)
	root_vbox.add_child(hbox)

	_hq = HqPanel.new()
	_hq.custom_minimum_size = Vector2(SIDE_PANEL_WIDTH, 0)
	_hq.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_child(_hq)
	_hq.end_day_pressed.connect(_on_end_day)
	_hq.restart_pressed.connect(_on_restart_requested)
	_hq.buy_supplies_pressed.connect(_on_buy_supplies)
	_hq.buy_morale_pressed.connect(_on_buy_morale)
	_hq.buy_team_pressed.connect(_on_buy_team)
	_hq.disband_team_pressed.connect(_on_disband_team)
	_hq.hq_relocate_mode_toggled.connect(_on_hq_relocate_mode_toggled)
	_hq.return_to_hq_pressed.connect(_on_return_to_hq_pressed)

	var center: VBoxContainer = VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.add_theme_constant_override("separation", 8)
	hbox.add_child(center)

	var map_scroll: ScrollContainer = ScrollContainer.new()
	map_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	center.add_child(map_scroll)
	var map_stack: Control = Control.new()
	map_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_scroll.add_child(map_stack)
	var map_wrap: CenterContainer = CenterContainer.new()
	map_wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_stack.add_child(map_wrap)
	_map_panel = MapPanel.new()
	map_wrap.add_child(_map_panel)
	_map_panel.cell_clicked.connect(_on_cell_clicked)
	_map_panel.cell_hovered.connect(_on_cell_hovered)
	_legend_dock = BiomeLegendDockPanel.new()
	map_stack.add_child(_legend_dock)
	_legend_dock.set_anchor_parent(map_stack)

	_onboard_hint = Label.new()
	_onboard_hint.text = "Select a team, click a frontier tile to explore."
	_onboard_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_onboard_hint.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	_onboard_hint.visible = not GameSettings.is_dispatch_hint_seen()
	center.add_child(_onboard_hint)

	_saved_label = Label.new()
	_saved_label.text = "Saved"
	_saved_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_saved_label.add_theme_color_override("font_color", UiTheme.resolved_good_color())
	_saved_label.modulate.a = 0.0
	_saved_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_saved_label)

	var info_wrap: CenterContainer = CenterContainer.new()
	info_wrap.size_flags_vertical = Control.SIZE_SHRINK_END
	center.add_child(info_wrap)
	_info_panel = PanelContainer.new()
	_info_panel.add_theme_stylebox_override("panel", UiTheme.dock_panel_box())
	info_wrap.add_child(_info_panel)
	var info_margin: MarginContainer = MarginContainer.new()
	info_margin.add_theme_constant_override("margin_left", 10)
	info_margin.add_theme_constant_override("margin_right", 10)
	info_margin.add_theme_constant_override("margin_top", 8)
	info_margin.add_theme_constant_override("margin_bottom", 8)
	_info_panel.add_child(info_margin)
	_info = Label.new()
	_info.text = "Hover a map tile for details."
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	info_margin.add_child(_info)

	var right: VBoxContainer = VBoxContainer.new()
	right.custom_minimum_size = Vector2(SIDE_PANEL_WIDTH, 0)
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 12)
	hbox.add_child(right)

	_roster = TeamRosterPanel.new()
	_roster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(_roster)
	_roster.team_selected.connect(_on_team_selected)

	_log = LogPanel.new()
	_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_log)

	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 20
	add_child(_ui_layer)

	_overlay = GameOverlayPanel.new()
	_ui_layer.add_child(_overlay)
	_overlay.restart_pressed.connect(_on_restart_requested)
	_overlay.continue_pressed.connect(_on_overlay_continue)

	_journal_toast = JournalToastPanel.new()
	_ui_layer.add_child(_journal_toast)

	_choice_toast = ChoiceToastPanel.new()
	_ui_layer.add_child(_choice_toast)

	_entry_fade = ColorRect.new()
	_entry_fade.color = Color(UiTheme.BG_DEEP.r, UiTheme.BG_DEEP.g, UiTheme.BG_DEEP.b, 1.0)
	_entry_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_entry_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_entry_fade.modulate.a = 1.0
	_ui_layer.add_child(_entry_fade)

	_restart_dialog = ConfirmationDialog.new()
	_restart_dialog.title = "Restart expedition"
	_restart_dialog.dialog_text = "Start a new expedition? Current progress will be lost."
	_restart_dialog.ok_button_text = "Restart"
	_restart_dialog.cancel_button_text = "Cancel"
	add_child(_restart_dialog)
	_restart_dialog.confirmed.connect(_confirm_restart)

	_esc_hint = Label.new()
	_esc_hint.text = "Press Esc for menu"
	_esc_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_esc_hint.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_esc_hint.offset_left = -200.0
	_esc_hint.offset_top = 10.0
	_esc_hint.offset_right = -14.0
	_esc_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_esc_hint.add_theme_color_override("font_color", UiTheme.TEXT_DIM_ON_DARK)
	add_child(_esc_hint)

	_pause_menu = PauseMenuPanel.new()
	_ui_layer.add_child(_pause_menu)
	_pause_menu.resume_pressed.connect(_on_pause_resume)
	_pause_menu.quit_pressed.connect(_on_quit_game)
	_pause_menu.reset_data_requested.connect(_on_reset_data_requested)
	_pause_menu.difficulty_change_requested.connect(_on_difficulty_change_requested)
	_pause_menu.accessibility_settings_changed.connect(_on_accessibility_settings_changed)

	_reset_data_dialog = ConfirmationDialog.new()
	_reset_data_dialog.title = "Reset all data"
	_reset_data_dialog.dialog_text = (
		"Delete your saved expedition and all lifetime statistics? This cannot be undone.")
	_reset_data_dialog.ok_button_text = "Reset"
	_reset_data_dialog.cancel_button_text = "Cancel"
	add_child(_reset_data_dialog)
	_reset_data_dialog.confirmed.connect(_confirm_reset_all_data)


func _build_systems() -> void:
	_phase_tick = PhaseTickSystem.new()
	add_child(_phase_tick)
	_phase_tick.register_callback(PhaseTickSystem.PHASE_PRE_SIM, _phase_pre_sim)
	_phase_tick.register_callback(PhaseTickSystem.PHASE_SIM, _phase_sim)
	_phase_tick.register_callback(PhaseTickSystem.PHASE_POST_SIM, _phase_post_sim)
	_phase_tick.register_callback(PhaseTickSystem.PHASE_PRESENTATION, _phase_presentation)

	_teams = TeamManager.new()
	_hq_reloc = HqRelocationState.new()
	_report_queue = TimedMessageQueueSystem.new()
	_report_queue.set_default_duration(REPORT_LINE_GAP)
	_event_rng = RandomNumberGenerator.new()
	_event_rng.randomize()

	_catalog = CatalogLookupSystem.new()
	_catalog.register_entries(GameContent.reveal_events())
	_event_resolver = ExpeditionDayEventResolver.new()
	_event_resolver.setup(_catalog.get_entries_by_category("reveal_event"))

	_supplies_threshold = ThresholdStateSystem.new()
	_morale_threshold = ThresholdStateSystem.new()

	_audio = GameAudioController.new()
	add_child(_audio)
	_journal_toast.bind_audio(_audio)


func _load_or_new() -> void:
	var payload: OfflineSaveSystem.SavePayload = SaveSchema.read()
	if SaveSchema.is_valid_world(payload):
		_restore_from_payload(payload)
		_log.append_line("Expedition resumed (day %d)." % _day, UiTheme.ACCENT)
		_hq.set_status("Welcome back — assign teams and End Day when ready.")
	else:
		_start_new_world(false, 1)
		_log.append_line(
			"A nameless world opens. Chart it before HQ collapses.",
			UiTheme.ACCENT)


func _start_new_world(carry_stats: bool, team_count: int) -> void:
	_collapsed = false
	_completed = false
	_wonder_at_cell.clear()
	_chart_milestones_awarded.clear()
	_overlay.hide_overlay()
	GameContent.apply_active_run_difficulty_from_settings()
	_world_seed = randi()
	if _world_seed == 0:
		_world_seed = 1
	_active_cols = MACRO_COLS
	_active_rows = MACRO_ROWS

	if not carry_stats:
		_day = 1
		_stats = StatSimulationSystem.StatState.new()
		_stats.max_values = GameContent.STAT_MAX.duplicate()
		_stats.values = GameContent.STAT_START.duplicate()
		ExpeditionStats.record_expedition_started()

	_world = WorldGenerator.new()
	_world.generate(_world_seed, _active_cols, _active_rows, MICRO_COLS, MICRO_ROWS)
	_grid = _world.grid

	_map = WorldMapState.new()
	_map.setup(_grid)
	_map.reveal_macro(_world.hq_cell.x, _world.hq_cell.y)

	_teams.reset_at(_world.hq_cell)
	_hq_reloc = HqRelocationState.new()
	var extra: int = 1
	while extra < maxi(team_count, 1):
		_teams.add_team(_world.hq_cell)
		extra += 1
	_selected_team_id = (_teams.teams[0] as ExpeditionTeam).id

	_hq.set_collapsed(false)
	_prime_thresholds()
	_map_panel.bind(_grid, _world, _map)
	_refresh_all()
	_hq.set_stats(
		_stat(GameContent.STAT_SUPPLIES),
		_stat(GameContent.STAT_MORALE),
		_stat(GameContent.STAT_BUDGET),
		true)
	_hq.set_status("Select a team, then click a glowing frontier tile.")
	_autosave()


func _restore_from_payload(payload: OfflineSaveSystem.SavePayload) -> void:
	var meta: Dictionary = payload.metadata
	_world_seed = int(meta.get("world_seed", 1))
	_day = int(meta.get("day", 1))
	_active_cols = int(meta.get("macro_cols", MACRO_COLS))
	_active_rows = int(meta.get("macro_rows", MACRO_ROWS))
	_collapsed = false
	_completed = false
	_wonder_at_cell = SaveSchema.import_wonders(meta.get("wonders", []))
	_chart_milestones_awarded = SaveSchema.import_chart_milestones(meta.get("chart_milestones_awarded", []))
	_overlay.hide_overlay()

	_stats = StatSimulationSystem.StatState.new()
	_stats.values = payload.stats.duplicate(true)
	_stats.max_values = payload.max_stats.duplicate(true)
	if _stats.max_values.is_empty():
		_stats.max_values = GameContent.STAT_MAX.duplicate()

	_world = WorldGenerator.new()
	_world.generate(_world_seed, _active_cols, _active_rows, MICRO_COLS, MICRO_ROWS)
	var hq_arr: Array = meta.get("hq", [_world.hq_cell.x, _world.hq_cell.y])
	_world.hq_cell = Vector2i(int(hq_arr[0]), int(hq_arr[1]))
	_grid = _world.grid

	_map = WorldMapState.new()
	_map.setup(_grid)
	_map.import_revealed(meta.get("revealed", []))
	_map.reveal_macro(_world.hq_cell.x, _world.hq_cell.y)

	_teams.import_state(meta.get("teams", []))
	if _teams.count() == 0:
		_teams.reset_at(_world.hq_cell)
	_hq_reloc = HqRelocationState.new()
	var hq_reloc_raw: Variant = meta.get("hq_reloc", {})
	if hq_reloc_raw is Dictionary:
		_hq_reloc = HqRelocationState.from_dict(hq_reloc_raw as Dictionary)
	_selected_team_id = (_teams.teams[0] as ExpeditionTeam).id

	_hq.set_collapsed(false)
	_prime_thresholds()
	_map_panel.bind(_grid, _world, _map)
	_refresh_all()
	_hq.set_stats(
		_stat(GameContent.STAT_SUPPLIES),
		_stat(GameContent.STAT_MORALE),
		_stat(GameContent.STAT_BUDGET),
		true)
	_hq.set_status("Expedition resumed. Assign your teams.")
	var run_diff_raw: String = String(meta.get("run_difficulty", GameSettings.get_difficulty()))
	if run_diff_raw == GameContent.DIFFICULTY_NORMAL:
		GameContent.active_run_difficulty = GameContent.DIFFICULTY_NORMAL
	elif run_diff_raw == GameContent.DIFFICULTY_HARD:
		GameContent.active_run_difficulty = GameContent.DIFFICULTY_HARD
	else:
		GameContent.active_run_difficulty = GameContent.DIFFICULTY_EASY


func _prime_thresholds() -> void:
	_supplies_threshold.configure_thresholds(GameContent.STAT_THRESHOLDS)
	_morale_threshold.configure_thresholds(GameContent.STAT_THRESHOLDS)
	_supplies_threshold.evaluate(_stat(GameContent.STAT_SUPPLIES))
	_morale_threshold.evaluate(_stat(GameContent.STAT_MORALE))


func _play_blocked() -> bool:
	if _resolving_day:
		return true
	if _journal_toast.is_presenting():
		return true
	if _choice_toast.is_presenting():
		return true
	if _overlay.visible:
		return true
	if _pause_menu.is_open():
		return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event: InputEventKey = event as InputEventKey
		if _journal_toast.is_presenting():
			if key_event.keycode == KEY_ENTER or key_event.keycode == KEY_KP_ENTER or key_event.keycode == KEY_SPACE:
				_journal_toast.acknowledge()
				get_viewport().set_input_as_handled()
				return
		if key_event.keycode == KEY_ESCAPE:
			if _pause_menu.is_open():
				_pause_menu.close_menu()
				_esc_hint.visible = true
			else:
				if not _resolving_day:
					_pause_menu.open_menu()
					_esc_hint.visible = false
			get_viewport().set_input_as_handled()
			return
	if _play_blocked():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.keycode == KEY_ENTER or key_event.keycode == KEY_KP_ENTER:
			_on_end_day()
			get_viewport().set_input_as_handled()
			return
		var team_slot: int = _team_hotkey_slot(key_event.keycode)
		if team_slot > 0:
			_select_team_by_slot(team_slot)
			get_viewport().set_input_as_handled()


func _team_hotkey_slot(keycode: Key) -> int:
	if keycode == KEY_1:
		return 1
	if keycode == KEY_2:
		return 2
	if keycode == KEY_3:
		return 3
	if keycode == KEY_4:
		return 4
	if keycode == KEY_5:
		return 5
	if keycode == KEY_6:
		return 6
	return 0


func _select_team_by_slot(slot: int) -> void:
	if slot > _teams.count():
		return
	var t: ExpeditionTeam = _teams.teams[slot - 1] as ExpeditionTeam
	_selected_team_id = t.id
	_hq.set_status("Selected Team %d." % t.id)
	_refresh_map()
	_refresh_roster()


func _on_team_selected(id: int) -> void:
	_selected_team_id = id
	_refresh_map()
	_refresh_roster()


func _on_cell_clicked(coord: Vector2i) -> void:
	if _collapsed or _play_blocked():
		return
	if _map.is_macro_revealed(coord.x, coord.y):
		var selected: ExpeditionTeam = _teams.get_team(_selected_team_id)
		if _hq_relocate_mode and coord != _world.hq_cell:
			if not _hq_reloc.is_idle():
				_hq.set_status("HQ is already en route.")
				return
			if HqRelocationSystem.assign(_hq_reloc, _world.hq_cell, coord, _grid, _world, _map):
				_hq_relocate_mode = false
				_hq.set_relocate_mode(false)
				var tile_cost: float = GameContent.hq_relocate_tile_cost()
				_hq.set_status(
					"HQ relocating toward %d,%d (~%s per tile marched). End Day to march." % [
						coord.x,
						coord.y,
						UiTheme.format_budget_amount(int(round(tile_cost))),
					])
				_refresh_map()
				return
			_hq.set_status("No charted route to that tile for HQ.")
			return
		if (
				selected != null
				and selected.pos == coord
				and selected.is_in_transit()):
			_teams.cancel_route(selected, _world)
			_hq.set_status("Team %d route cancelled — holding position." % selected.id)
			_refresh_map()
			_refresh_roster()
			return
		if selected != null and coord == _world.hq_cell and selected.pos != coord:
			_route_team_to_hq(selected)
			return
		var t: ExpeditionTeam = _teams.team_at(coord)
		if t != null:
			_selected_team_id = t.id
			_hq.set_status("Selected Team %d." % t.id)
			_refresh_map()
			_refresh_roster()
		return
	if _map.is_frontier(coord.x, coord.y):
		var team: ExpeditionTeam = _teams.get_team(_selected_team_id)
		if team == null:
			_hq.set_status("No team selected.")
			return
		if not team.can_dispatch_to(coord, _world.hq_cell):
			if team.health <= 0.0:
				_hq.set_status(
					"Team %d is incapacitated (0 HP) — select them and click HQ to return." % team.id)
			else:
				_hq.set_status("Team %d cannot be dispatched there." % team.id)
			return
		if _teams.assign(team, coord, _world.hq_cell, _grid, _world, _map):
			_dismiss_onboard_hint()
			_map_panel.pulse_dispatch(coord)
			_audio.play_scout()
			if team.stamina <= 0.0:
				_hq.set_status(
					"Team %d dispatched on empty stamina — they will lose health each march day." % team.id)
			elif team.stamina < GameContent.TEAM_STAMINA_DISPATCH_MIN:
				_hq.set_status("Team %d dispatched while weary — watch their stamina." % team.id)
			else:
				_hq.set_status("Team %d dispatched toward %d,%d." % [team.id, coord.x, coord.y])
		else:
			_hq.set_status("No route to that tile.")
		_refresh_map()
		_refresh_roster()
		return
	_hq.set_status("That tile is out of reach — explore the frontier first.")


func _on_buy_supplies() -> void:
	if _collapsed or _play_blocked():
		return
	if _stat(GameContent.STAT_BUDGET) < GameContent.SUPPLY_PURCHASE_COST:
		return
	StatSimulationSystem.apply_stat_delta(_stats, GameContent.STAT_BUDGET, -GameContent.SUPPLY_PURCHASE_COST)
	StatSimulationSystem.apply_stat_delta(_stats, GameContent.STAT_SUPPLIES, GameContent.SUPPLY_PURCHASE_AMOUNT)
	_audio.play_buy()
	_hq.show_stat_delta(GameContent.STAT_SUPPLIES, GameContent.SUPPLY_PURCHASE_AMOUNT)
	_hq.show_stat_delta(GameContent.STAT_BUDGET, -GameContent.SUPPLY_PURCHASE_COST)
	ExpeditionStats.record_supplies_purchased()
	_hq.set_status("Bought supplies (+%d)." % int(GameContent.SUPPLY_PURCHASE_AMOUNT))
	_refresh_ui()


func _on_buy_morale() -> void:
	if _collapsed or _play_blocked():
		return
	if _stat(GameContent.STAT_MORALE) >= GameContent.STAT_MAX["morale"]:
		return
	if _stat(GameContent.STAT_BUDGET) < GameContent.MORALE_PURCHASE_COST:
		return
	StatSimulationSystem.apply_stat_delta(_stats, GameContent.STAT_BUDGET, -GameContent.MORALE_PURCHASE_COST)
	StatSimulationSystem.apply_stat_delta(_stats, GameContent.STAT_MORALE, GameContent.MORALE_PURCHASE_AMOUNT)
	_audio.play_buy()
	_hq.show_stat_delta(GameContent.STAT_MORALE, GameContent.MORALE_PURCHASE_AMOUNT)
	_hq.show_stat_delta(GameContent.STAT_BUDGET, -GameContent.MORALE_PURCHASE_COST)
	_hq.set_status("Morale lifted (+%d)." % int(GameContent.MORALE_PURCHASE_AMOUNT))
	_refresh_ui()


func _on_buy_team() -> void:
	if _collapsed or _play_blocked():
		return
	if _teams.count() >= GameContent.MAX_TEAMS:
		return
	if _stat(GameContent.STAT_BUDGET) < GameContent.TEAM_COST:
		return
	StatSimulationSystem.apply_stat_delta(_stats, GameContent.STAT_BUDGET, -GameContent.TEAM_COST)
	var t: ExpeditionTeam = _teams.add_team(_world.hq_cell)
	_selected_team_id = t.id
	_audio.play_buy()
	ExpeditionStats.record_team_hired()
	_hq.show_stat_delta(GameContent.STAT_BUDGET, -GameContent.TEAM_COST)
	var upkeep: Dictionary = _current_daily_upkeep()
	_hq.set_status(
		"Hired Team %d (%s). Daily upkeep is now %s supplies, %s." % [
			t.id,
			UiTheme.format_budget_cost(int(GameContent.TEAM_COST)),
			UiTheme.format_supply_cost(int(round(float(upkeep["supply"])))),
			UiTheme.format_budget_cost(int(round(float(upkeep["budget"])))),
		])
	_refresh_all()


func _on_hq_relocate_mode_toggled(enabled: bool) -> void:
	_hq_relocate_mode = enabled
	_hq.set_relocate_mode(enabled)
	if enabled:
		_hq.set_status("Move HQ: click a charted tile, then End Day to march (budget per tile).")
	else:
		_hq.set_status("HQ relocation cancelled.")


func _on_return_to_hq_pressed() -> void:
	if _collapsed or _play_blocked():
		return
	var selected: ExpeditionTeam = _teams.get_team(_selected_team_id)
	if selected == null:
		_hq.set_status("Select a team to route to HQ.")
		return
	_route_team_to_hq(selected)


## Routes the given team back to HQ through charted tiles.
## Parameters:
##   team: Team to send home.
## Returns: nothing
func _route_team_to_hq(team: ExpeditionTeam) -> void:
	var hq: Vector2i = _world.hq_cell
	if team.pos == hq:
		_hq.set_status("Team %d is already at HQ." % team.id)
		return
		if not team.can_dispatch_to(hq, hq):
			_hq.set_status("Team %d cannot leave its current position." % team.id)
			return
	if _teams.assign(team, hq, hq, _grid, _world, _map):
		_map_panel.pulse_dispatch(hq)
		_audio.play_scout()
		if team.health <= 0.0:
			_hq.set_status("Team %d returning to HQ for reconstitution." % team.id)
		else:
			_hq.set_status("Team %d dispatched toward HQ." % team.id)
	else:
		_hq.set_status("No charted route to HQ from Team %d." % team.id)
	_refresh_map()
	_refresh_roster()


func _on_disband_team() -> void:
	if _collapsed or _play_blocked():
		return
	if _selected_team_id < 0:
		_hq.set_status("Select a team to disband.")
		return
	if _teams.count() <= GameContent.MIN_TEAMS:
		_hq.set_status("At least one team must remain.")
		return
	if _stat(GameContent.STAT_BUDGET) < GameContent.TEAM_DISBAND_COST:
		_hq.set_status(
			"Need %s to pay disband severance."
			% UiTheme.format_budget_amount(int(GameContent.TEAM_DISBAND_COST)))
		return
	var removed_id: int = _selected_team_id
	if not _teams.disband_team(removed_id):
		_hq.set_status("Team %d could not be disbanded." % removed_id)
		return
	StatSimulationSystem.apply_stat_delta(_stats, GameContent.STAT_BUDGET, -GameContent.TEAM_DISBAND_COST)
	_audio.play_buy()
	_hq.show_stat_delta(GameContent.STAT_BUDGET, -GameContent.TEAM_DISBAND_COST)
	if _teams.teams.size() > 0:
		var first: ExpeditionTeam = _teams.teams[0] as ExpeditionTeam
		_selected_team_id = first.id
	else:
		_selected_team_id = -1
	var upkeep: Dictionary = _current_daily_upkeep()
	_hq.set_status(
		"Team %d disbanded (%s). Daily upkeep is now %s supplies, %s." % [
			removed_id,
			UiTheme.format_budget_cost(int(GameContent.TEAM_DISBAND_COST)),
			UiTheme.format_supply_cost(int(round(float(upkeep["supply"])))),
			UiTheme.format_budget_cost(int(round(float(upkeep["budget"])))),
		])
	_refresh_all()


func _on_end_day() -> void:
	if _collapsed or _play_blocked():
		return
	_run_end_day_async()


func _run_end_day_async() -> void:
	_resolving_day = true
	_hq.set_end_day_resolving(true)
	_hq.set_status("Resolving day…")
	_report_queue.clear()
	_day_arrivals.clear()
	_day_choice_prompts.clear()
	_audio.play_end_day()
	_phase_pre_sim(1.0)
	await _resolve_exhaustion_prompts_async()
	_run_day_simulation(1.0)
	_phase_post_sim(1.0)
	_phase_presentation(1.0)
	await _resolve_day_choices_async()
	_apply_deferred_choice_outcomes()
	_record_day_stats()
	await _present_journal_toasts_async()
	_log.append_line("Day %d resolved." % (_day - 1), UiTheme.TEXT_DIM, "info")
	_day_arrivals.clear()
	_day_choice_prompts.clear()
	_post_day()
	_hq.set_end_day_resolving(false)
	_resolving_day = false
	_refresh_all()


func _on_restart_requested() -> void:
	_restart_dialog.popup_centered()


func _confirm_restart() -> void:
	SaveSchema.delete()
	_overlay.hide_overlay()
	_pause_menu.close_menu()
	_esc_hint.visible = true
	_log.append_separator()
	_start_new_world(false, 1)
	_log.append_line("New expedition begins.", UiTheme.ACCENT)


func _on_pause_resume() -> void:
	_pause_menu.close_menu()
	_esc_hint.visible = true


func _on_quit_game() -> void:
	get_tree().quit()


func _on_reset_data_requested() -> void:
	_reset_data_dialog.popup_centered()


func _on_difficulty_change_requested(new_difficulty: String) -> void:
	_run_difficulty_change_async(new_difficulty)


func _run_difficulty_change_async(new_difficulty: String) -> void:
	if new_difficulty == GameSettings.get_difficulty():
		return
	var label: String = GameContent.difficulty_label(new_difficulty)
	_pause_menu.close_menu()
	_esc_hint.visible = true
	var prompt: String = (
		"Apply %s difficulty how?\n\n"
		% label)
	prompt += "A new map starts fresh with the new settings. "
	prompt += "Continuing keeps this expedition on the current difficulty until you finish or restart."
	var options: Array = [
		{"label": "New map now (restart expedition)", "result": ""},
		{"label": "After this map (finish or reset first)", "result": ""},
	]
	var picked: int = await _choice_toast.present_choice(prompt, options)
	if picked < 0:
		return
	GameSettings.set_difficulty(new_difficulty)
	if picked == 0:
		GameContent.apply_active_run_difficulty_from_settings()
		_log.append_separator()
		_log.append_line("Difficulty set to %s — new expedition." % label, UiTheme.ACCENT)
		_start_new_world(false, maxi(_teams.count(), 1))
		_hq.set_status("New map with %s difficulty." % label)
	else:
		_hq.set_status(
			"%s difficulty saved — applies after you finish or restart this map." % label)
	_refresh_all()


func _confirm_reset_all_data() -> void:
	SaveSchema.delete()
	ExpeditionStats.reset_all()
	_pause_menu.close_menu()
	get_tree().change_scene_to_file("res://Scenes/Main.tscn")


func _record_day_stats() -> void:
	ExpeditionStats.record_day_completed()
	ExpeditionStats.record_tiles_charted(_day_arrivals.size())
	var chart_pct: int = int(round(_map.completion_ratio() * 100.0))
	ExpeditionStats.record_chart_progress(chart_pct)
	ExpeditionStats.record_run_length(_day)


func _on_overlay_continue() -> void:
	if _completed:
		_apply_victory_new_world()
		return
	if _collapsed:
		_overlay.hide_overlay()


func _apply_victory_new_world() -> void:
	var prev_count: int = _pending_victory_team_count
	_completed = false
	_wonder_at_cell.clear()
	_chart_milestones_awarded.clear()
	_overlay.hide_overlay()
	StatSimulationSystem.apply_stat_delta(_stats, GameContent.STAT_MORALE, GameContent.COMPLETION_MORALE_REWARD)
	_hq.show_stat_delta(GameContent.STAT_MORALE, GameContent.COMPLETION_MORALE_REWARD)
	_log.append_separator()
	_log.append_line("NEW WORLD — expedition continues.", UiTheme.resolved_good_color())
	_start_new_world(true, prev_count)
	_log.append_line("Teams regroup at the new HQ.", UiTheme.resolved_good_color())
	_hq.set_status("A new nameless world awaits.")


func _phase_pre_sim(_delta: float) -> void:
	if GameContent.DAILY_BUDGET_STIPEND > 0.0:
		StatSimulationSystem.apply_stat_delta(_stats, GameContent.STAT_BUDGET, GameContent.DAILY_BUDGET_STIPEND)


func _begin_entry_fade() -> void:
	if _entry_fade == null:
		return
	if GameSettings.is_accessibility_reduce_motion():
		_entry_fade.modulate.a = 0.0
		return
	_entry_fade.modulate.a = 1.0
	var tw: Tween = create_tween()
	tw.tween_property(_entry_fade, "modulate:a", 0.0, 0.85)


func _phase_sim(_delta: float) -> void:
	_run_day_simulation(_delta)


func _run_day_simulation(_delta: float) -> void:
	var supply_drain: float = GameContent.daily_supply_drain_for_teams(_teams.teams, _world.hq_cell)
	var budget_drain: float = GameContent.daily_budget_drain_for_teams(_teams.teams, _world.hq_cell)
	StatSimulationSystem.apply_stat_delta(_stats, GameContent.STAT_SUPPLIES, -supply_drain)
	StatSimulationSystem.apply_stat_delta(_stats, GameContent.STAT_BUDGET, -budget_drain)

	var old_hq: Vector2i = _world.hq_cell
	var hq_wrap: Dictionary = {"cell": _world.hq_cell}
	var hq_budget_spent: float = HqRelocationSystem.advance_day(
		_hq_reloc,
		hq_wrap,
		_world,
		GameContent.TEAM_MOVE_SPEED)
	_world.hq_cell = hq_wrap["cell"] as Vector2i
	if hq_budget_spent > 0.0:
		StatSimulationSystem.apply_stat_delta(_stats, GameContent.STAT_BUDGET, -hq_budget_spent)
		_hq.show_stat_delta(GameContent.STAT_BUDGET, -hq_budget_spent)
	if _world.hq_cell != old_hq:
		for t_move: ExpeditionTeam in _teams.teams:
			if t_move.pos == old_hq:
				t_move.pos = _world.hq_cell
		_map.reveal_macro(_world.hq_cell.x, _world.hq_cell.y)

	var move_result: Dictionary = _teams.advance_day(_world, _map, GameContent.TEAM_MOVE_SPEED)
	_day_arrivals = move_result.get("arrivals", []) as Array
	var moved_ids: Array = move_result.get("moved_ids", []) as Array
	_teams.process_daily_vitals(_world.hq_cell, moved_ids)
	for a: Dictionary in _day_arrivals:
		var biome: String = String(a["biome"])
		var cell: Vector2i = a["cell"]
		var team_id: int = int(a["team_id"])
		_enqueue(
			"Team %d charts %s at %d,%d." % [
				team_id,
				GameContent.biome_name(biome),
				cell.x,
				cell.y,
			],
			"info",
			"reveal",
			{"cell": cell})
		var ev: Dictionary = _event_resolver.roll(_event_rng, biome, GameContent.CONTEXT_REVEAL)
		_handle_team_event(team_id, cell, biome, ev, true)
	_queue_team_day_events()
	_queue_hq_day_event()


func _queue_team_day_events() -> void:
	for t: ExpeditionTeam in _teams.teams:
		var context: String = _team_day_event_context(t)
		if context == "":
			continue
		var biome: String = _team_event_biome(t)
		var ev: Dictionary = _event_resolver.roll(_event_rng, biome, context)
		_handle_team_event(t.id, t.pos, biome, ev, false)


func _queue_hq_day_event() -> void:
	var ev: Dictionary = _event_resolver.roll(
		_event_rng,
		GameContent.HQ_EVENT_BIOME,
		GameContent.CONTEXT_HQ)
	_handle_team_event(
		GameContent.HQ_EVENT_TEAM_ID,
		_world.hq_cell,
		GameContent.HQ_EVENT_BIOME,
		ev,
		false)


func _team_day_event_context(team: ExpeditionTeam) -> String:
	if team.is_in_transit() or team.is_backtracking():
		return GameContent.CONTEXT_TRANSIT
	if team.is_idle():
		return GameContent.CONTEXT_IDLE
	return ""


func _team_event_biome(team: ExpeditionTeam) -> String:
	return _world.biome_at(team.pos.x, team.pos.y)


func _handle_team_event(
		team_id: int,
		cell: Vector2i,
		biome: String,
		ev: Dictionary,
		is_reveal: bool) -> void:
	if is_reveal:
		var is_wonder: bool = GameContent.is_wonder_event(ev)
		var budget_gain: float = GameContent.macro_reveal_budget(biome, is_wonder)
		if budget_gain > 0.0:
			StatSimulationSystem.apply_stat_delta(_stats, GameContent.STAT_BUDGET, budget_gain)
			_hq.show_stat_delta(GameContent.STAT_BUDGET, budget_gain)
	if ev.is_empty():
		return
	if GameContent.is_choice_event(ev):
		_day_choice_prompts.append({
			"ev": ev,
			"team_id": team_id,
			"cell": cell,
			"biome": biome,
		})
		return
	var hit_team: ExpeditionTeam = _teams.get_team(team_id)
	if GameContent.is_wonder_event(ev):
		_register_wonder(cell, ev)
	_apply_event_payload(hit_team, ev, false)
	var ev_tone: String = _event_tone(ev)
	var ev_sfx: String = _sfx_for_event_tone(ev_tone)
	var ev_text: String = String(ev.get("text", ""))
	_enqueue_for_team(team_id, ev_text, ev_tone, ev_sfx, {})


func _enqueue_for_team(
		team_id: int,
		text: String,
		tone: String,
		sfx_key: String = "",
		meta: Dictionary = {}) -> void:
	var prefix: String = "%s: %s" % [_event_actor_label(team_id), text]
	_enqueue(prefix, tone, sfx_key, meta)


func _event_actor_label(team_id: int) -> String:
	if team_id == GameContent.HQ_EVENT_TEAM_ID:
		return "HQ"
	return "Team %d" % team_id


func _resolve_exhaustion_prompts_async() -> void:
	var pending: Array = []
	for t: ExpeditionTeam in _teams.teams:
		if t.is_idle():
			continue
		if t.halt_march_today:
			continue
		if t.health <= 0.0:
			continue
		if t.stamina <= 0.0:
			pending.append(t)
			continue
		if t.stamina > GameContent.team_move_stamina_drain():
			continue
		pending.append(t)
	var i: int = 0
	while i < pending.size():
		var team: ExpeditionTeam = pending[i] as ExpeditionTeam
		var prompt_text: String = ""
		if team.stamina <= 0.0:
			prompt_text = (
				"Team %d has no stamina left (stamina %d).\n"
				% [team.id, int(round(team.stamina))])
			prompt_text += "Rest for the day, or push on and risk injury."
		else:
			prompt_text = (
				"Team %d will exhaust themselves on today's march (stamina %d).\n"
				% [team.id, int(round(team.stamina))])
			prompt_text += "Rest for the day, or push on and risk injury."
		var options: Array = [
			{"label": "Rest for the day (halt march)", "result": ""},
			{"label": "Push on (risk injury from exhaustion)", "result": ""},
		]
		var picked: int = await _choice_toast.present_choice(prompt_text, options)
		if picked == 0:
			team.halt_march_today = true
			team.exhaustion_march = false
		else:
			team.exhaustion_march = true
		i += 1


func _wonder_cell_key(cell: Vector2i) -> String:
	return "%d,%d" % [cell.x, cell.y]


func _register_wonder(cell: Vector2i, ev: Dictionary) -> void:
	_wonder_at_cell[_wonder_cell_key(cell)] = GameContent.wonder_tile_summary(ev)


## Grants budget bonuses for newly reached charting milestones (10–90%) and map completion.
## Returns: nothing
func _apply_chart_milestone_rewards() -> void:
	var chart_pct: int = int(floor(_map.completion_ratio() * 100.0))
	var pending: Array = GameContent.pending_chart_budget_rewards(
		chart_pct,
		_map.is_complete(),
		_chart_milestones_awarded)
	for entry_variant: Variant in pending:
		if not entry_variant is Dictionary:
			continue
		var entry: Dictionary = entry_variant as Dictionary
		var milestone_pct: int = int(entry.get("milestone_pct", 0))
		var budget_gain: float = float(entry.get("budget", 0.0))
		var is_completion: bool = bool(entry.get("is_completion", false))
		if milestone_pct <= 0 or budget_gain <= 0.0:
			continue
		_chart_milestones_awarded[milestone_pct] = true
		StatSimulationSystem.apply_stat_delta(_stats, GameContent.STAT_BUDGET, budget_gain)
		var message: String = ""
		if is_completion:
			message = (
				"World fully charted — sponsors release a %s completion bonus."
				% UiTheme.format_budget_amount(int(budget_gain)))
		else:
			message = (
				"Charting milestone: %d%% mapped (%s budget)."
				% [milestone_pct, UiTheme.format_budget_gain(int(budget_gain))])
		_enqueue(message, "good", "discovery", {})
		if _hq != null:
			_hq.show_stat_delta(GameContent.STAT_BUDGET, budget_gain)


func _phase_post_sim(_delta: float) -> void:
	_apply_chart_milestone_rewards()
	_warn_band(_supplies_threshold, GameContent.STAT_SUPPLIES, "Supplies", _stat(GameContent.STAT_SUPPLIES))
	_warn_band(_morale_threshold, GameContent.STAT_MORALE, "Morale", _stat(GameContent.STAT_MORALE))
	if StatSimulationSystem.any_empty(
			_stats,
			PackedStringArray([GameContent.STAT_SUPPLIES, GameContent.STAT_MORALE])):
		_collapsed = true
	elif _map.is_complete():
		_completed = true


func _phase_presentation(_delta: float) -> void:
	_enqueue(
		"Day %d complete. Charted %d%%." % [_day, int(round(_map.completion_ratio() * 100.0))],
		"info",
		"",
		{})
	if _collapsed:
		_enqueue("HQ has COLLAPSED. The expedition is over.", "bad", "warning", {})
	elif _completed:
		_enqueue("World fully charted! A fresh frontier awaits.", "good", "victory", {})
	_day += 1


func _post_day() -> void:
	if _collapsed:
		SaveSchema.delete()
		_hq.set_collapsed(true)
		var collapse_day: int = _day - 1
		var chart_pct: int = int(round(_map.completion_ratio() * 100.0))
		ExpeditionStats.record_collapse(collapse_day, chart_pct)
		_hq.set_status("HQ collapsed on day %d. Press Restart." % collapse_day)
		_overlay.show_collapsed(collapse_day)
	elif _completed:
		_pending_victory_team_count = _teams.count()
		var chart_pct: int = 100
		ExpeditionStats.record_world_completed(_day - 1, chart_pct)
		_overlay.show_victory(chart_pct)
		_hq.set_status("World charted! Press Continue on the overlay.")
	else:
		_autosave()
		_hq.set_status("Day %d: plan and End Day." % _day)


func _enqueue(text: String, tone: String, sfx_key: String = "", meta: Dictionary = {}) -> void:
	_report_queue.enqueue(text, 0.0, false, tone, sfx_key, meta)


func _present_journal_toasts_async() -> void:
	_log.append_day_header(_day - 1)
	while true:
		var m: Dictionary = _report_queue.advance()
		if m.is_empty():
			break
		var tone: String = String(m.get("channel", "info"))
		var text: String = String(m.get("text", ""))
		var sfx_key: String = String(m.get("sfx_key", ""))
		if sfx_key == "":
			sfx_key = _infer_sfx_key(text, tone)
		await _journal_toast.present(text, _tone_color(tone), tone, sfx_key)
		_log.append_line(text, _tone_color(tone), tone)
		var meta: Variant = m.get("meta", {})
		if meta is Dictionary:
			var cell: Variant = (meta as Dictionary).get("cell", null)
			if cell is Vector2i:
				_map_panel.flash_cells([cell])


func _infer_sfx_key(text: String, tone: String) -> String:
	if tone == "good":
		if text.contains("fully charted"):
			return "victory"
		return "discovery"
	if tone == "bad":
		if text.contains("Supplies"):
			return "low_supply"
		if text.contains("Morale"):
			return "low_morale"
		return "low_morale"
	if tone == "warn":
		if text.contains("Supplies"):
			return "low_supply"
		if text.contains("Morale"):
			return "low_morale"
		return "low_supply"
	if text.contains("charts"):
		return "reveal"
	return ""


func _sfx_for_event_tone(tone: String) -> String:
	if tone == "good":
		return "discovery"
	if tone == "bad":
		return "low_supply"
	return ""


func _sfx_for_warning_stat(stat_key: String) -> String:
	if stat_key == GameContent.STAT_SUPPLIES:
		return "low_supply"
	if stat_key == GameContent.STAT_MORALE:
		return "low_morale"
	return "warning"


func _tone_color(ch: String) -> Color:
	if ch == "good":
		return UiTheme.resolved_good_color()
	if ch == "bad":
		return UiTheme.resolved_bad_color()
	if ch == "warn":
		return UiTheme.resolved_warn_color()
	return UiTheme.resolved_text_color()


func _event_tone(ev: Dictionary) -> String:
	if String(ev.get("kind", "")) == "wonder":
		return "good"
	var net: float = (
		float(ev.get("supplies", 0.0))
		+ float(ev.get("morale", 0.0))
		+ float(ev.get("budget", 0.0)) * 0.1
		+ float(ev.get("health", 0.0)) * 0.05)
	if net > 0.5:
		return "good"
	if net < -0.5:
		return "bad"
	return "info"


func _apply_event_payload(team: ExpeditionTeam, payload: Dictionary, show_deltas: bool) -> void:
	var scaled: Dictionary = GameContent.scale_good_event_rewards(payload)
	var d_sup: float = float(scaled.get("supplies", 0.0))
	var d_mor: float = float(scaled.get("morale", 0.0))
	var d_bud: float = float(scaled.get("budget", 0.0))
	var d_health: float = float(scaled.get("health", 0.0))
	StatSimulationSystem.apply_stat_delta(_stats, GameContent.STAT_SUPPLIES, d_sup)
	StatSimulationSystem.apply_stat_delta(_stats, GameContent.STAT_MORALE, d_mor)
	StatSimulationSystem.apply_stat_delta(_stats, GameContent.STAT_BUDGET, d_bud)
	if team != null and absf(d_health) >= 0.01:
		team.apply_health_delta(d_health)
	if not show_deltas:
		return
	if absf(d_sup) >= 0.01:
		_hq.show_stat_delta(GameContent.STAT_SUPPLIES, d_sup)
	if absf(d_mor) >= 0.01:
		_hq.show_stat_delta(GameContent.STAT_MORALE, d_mor)
	if absf(d_bud) >= 0.01:
		_hq.show_stat_delta(GameContent.STAT_BUDGET, d_bud)


func _resolve_day_choices_async() -> void:
	var i: int = 0
	while i < _day_choice_prompts.size():
		var prompt: Dictionary = _day_choice_prompts[i] as Dictionary
		var ev: Dictionary = prompt.get("ev", {}) as Dictionary
		var options: Array = GameContent.choice_options(ev)
		if options.is_empty():
			i += 1
			continue
		var team_id: int = int(prompt.get("team_id", 0))
		var cell: Vector2i = prompt.get("cell", Vector2i.ZERO)
		var prompt_text: String = String(ev.get("text", "A decision awaits."))
		prompt_text = "%s: %s" % [_event_actor_label(team_id), prompt_text]
		prompt_text += "\n(at %d,%d)" % [cell.x, cell.y]
		var picked: int = await _choice_toast.present_choice(prompt_text, options)
		prompt["choice_index"] = picked
		i += 1


func _apply_deferred_choice_outcomes() -> void:
	var i: int = 0
	while i < _day_choice_prompts.size():
		var prompt: Dictionary = _day_choice_prompts[i] as Dictionary
		var ev: Dictionary = prompt.get("ev", {}) as Dictionary
		var options: Array = GameContent.choice_options(ev)
		var picked: int = int(prompt.get("choice_index", -1))
		if picked < 0 or picked >= options.size():
			i += 1
			continue
		var choice: Dictionary = options[picked] as Dictionary
		var team: ExpeditionTeam = _teams.get_team(int(prompt.get("team_id", 0)))
		var resolved: Dictionary = ChoiceOutcomeResolver.resolve(_event_rng, choice)
		_apply_event_payload(team, resolved, true)
		var result_text: String = String(resolved.get("text", ""))
		if result_text == "":
			result_text = "Chose: %s" % String(choice.get("label", ""))
		var team_id: int = int(prompt.get("team_id", 0))
		var tone: String = _event_tone(resolved)
		var sfx_key: String = _sfx_for_event_tone(tone)
		_enqueue_for_team(team_id, result_text, tone, sfx_key, {})
		i += 1


func _warn_band(ts: ThresholdStateSystem, stat_key: String, label: String, value: float) -> void:
	var ev: Dictionary = ts.evaluate(value)
	if not bool(ev.get("crossed_down", false)):
		return
	var band: String = String(ev.get("new_band", ""))
	if band == "below_low":
		_enqueue("\u26a0 %s CRITICAL!" % label, "bad", _sfx_for_warning_stat(stat_key), {})
		_hq.pulse_bar(stat_key)
	elif band == "low":
		_enqueue("%s is running low." % label, "warn", _sfx_for_warning_stat(stat_key), {})
		_hq.pulse_bar(stat_key)


func _refresh_all() -> void:
	_refresh_ui()
	_refresh_map()
	_refresh_roster()


func _current_daily_upkeep() -> Dictionary:
	var supply_drain: float = GameContent.daily_supply_drain_for_teams(_teams.teams, _world.hq_cell)
	var budget_drain: float = GameContent.daily_budget_drain_for_teams(_teams.teams, _world.hq_cell)
	return {"supply": supply_drain, "budget": budget_drain}


func _refresh_ui() -> void:
	_hq.set_stats(
		_stat(GameContent.STAT_SUPPLIES),
		_stat(GameContent.STAT_MORALE),
		_stat(GameContent.STAT_BUDGET))
	_hq.set_day(_day)
	_hq.set_progress(_map.completion_ratio())
	_hq.set_team_info(_teams.count(), _teams.idle_count())
	var upkeep: Dictionary = _current_daily_upkeep()
	_hq.set_daily_upkeep(float(upkeep["supply"]), float(upkeep["budget"]))
	var budget: float = _stat(GameContent.STAT_BUDGET)
	var morale: float = _stat(GameContent.STAT_MORALE)
	var can_morale: bool = false
	if not _collapsed and not _resolving_day:
		if budget >= GameContent.MORALE_PURCHASE_COST:
			if morale < GameContent.STAT_MAX["morale"]:
				can_morale = true
	_hq.set_buy_states(
		not _collapsed and not _resolving_day and budget >= GameContent.SUPPLY_PURCHASE_COST,
		can_morale,
		not _collapsed
		and not _resolving_day
		and budget >= GameContent.TEAM_COST
		and _teams.count() < GameContent.MAX_TEAMS,
		_teams.count(),
		GameContent.MAX_TEAMS,
		budget,
		morale)
	var can_disband: bool = false
	if not _collapsed and not _resolving_day:
		if _selected_team_id > 0:
			if _teams.count() > GameContent.MIN_TEAMS:
				if budget >= GameContent.TEAM_DISBAND_COST:
					can_disband = true
	_hq.set_disband_state(can_disband, budget, _teams.count())
	var can_return: bool = false
	if not _collapsed and not _resolving_day:
		if _selected_team_id > 0:
			var selected: ExpeditionTeam = _teams.get_team(_selected_team_id)
			if selected != null:
				if selected.pos != _world.hq_cell:
					if selected.can_dispatch_to(_world.hq_cell, _world.hq_cell):
						can_return = true
	_hq.set_return_hq_state(can_return, _selected_team_id)


func _refresh_map() -> void:
	_map_panel.set_view(
		_teams.teams,
		_selected_team_id,
		_world.hq_cell,
		_hq_reloc.path,
		_hq_reloc.progress,
		_hq_reloc.dest)
	_map_panel.set_wonders(_wonder_at_cell)
	_sync_info_panel_width()
	_sync_saved_label_position()


func _sync_saved_label_position() -> void:
	if _saved_label == null:
		return
	_saved_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_saved_label.offset_left = -120.0
	_saved_label.offset_top = 8.0
	_saved_label.offset_right = -8.0


## Hides the first-run dispatch hint after the player's first frontier assignment.
## Returns: nothing
func _dismiss_onboard_hint() -> void:
	if _onboard_hint == null:
		return
	if not _onboard_hint.visible:
		return
	_onboard_hint.visible = false
	GameSettings.set_dispatch_hint_seen(true)


## Briefly flashes a saved indicator after autosave completes.
## Returns: nothing
func _flash_saved_indicator() -> void:
	if _saved_label == null:
		return
	if GameSettings.is_accessibility_reduce_motion():
		_saved_label.modulate.a = 1.0
		var hide_tw: Tween = create_tween()
		hide_tw.tween_property(_saved_label, "modulate:a", 0.0, 0.35).set_delay(0.8)
		return
	_saved_label.modulate.a = 0.0
	var tw: Tween = create_tween()
	tw.tween_property(_saved_label, "modulate:a", 1.0, 0.12)
	tw.tween_property(_saved_label, "modulate:a", 0.0, 0.65).set_delay(0.75)


func _sync_info_panel_width() -> void:
	if _info_panel == null or _map_panel == null:
		return
	var map_w: float = _map_panel.custom_minimum_size.x
	if map_w < 1.0:
		map_w = float(_active_cols * 40)
	_info_panel.custom_minimum_size = Vector2(map_w, 0.0)


func _refresh_roster() -> void:
	var rows: Array = []
	var slot: int = 1
	for t: ExpeditionTeam in _teams.teams:
		rows.append({
			"id": t.id,
			"hotkey": slot,
			"text": _team_status_text(t),
			"selected": t.id == _selected_team_id,
			"color": UiTheme.team_color(t.id),
		})
		slot += 1
	_roster.refresh(rows)


func _team_status_text(t: ExpeditionTeam) -> String:
	var vitals: String = "HP %d  ST %d" % [int(round(t.health)), int(round(t.stamina))]
	if t.is_idle():
		if t.hq_recovery_days_remaining > 0 and t.pos == _world.hq_cell:
			return "Team %d \u2022 HQ recovery (%dd left)\n%s" % [
				t.id, t.hq_recovery_days_remaining, vitals]
		if t.health <= 0.0:
			return "Team %d \u2022 Incapacitated @ %d,%d\n%s" % [t.id, t.pos.x, t.pos.y, vitals]
		if t.pos == _world.hq_cell and t.health < GameContent.TEAM_HEALTH_MAX:
			return "Team %d \u2022 Resting @ HQ\n%s" % [t.id, vitals]
		if t.stamina < GameContent.TEAM_STAMINA_DISPATCH_MIN:
			return "Team %d \u2022 Weary @ %d,%d\n%s" % [t.id, t.pos.x, t.pos.y, vitals]
		return "Team %d \u2022 Idle @ %d,%d\n%s" % [t.id, t.pos.x, t.pos.y, vitals]
	if t.halt_march_today:
		return "Team %d \u2022 Resting en route \u2192 %d,%d\n%s" % [t.id, t.dest.x, t.dest.y, vitals]
	if t.is_backtracking():
		return "Team %d \u2022 Backtracking before \u2192 %d,%d\n%s" % [t.id, t.dest.x, t.dest.y, vitals]
	return "Team %d \u2192 %d,%d (%dd)\n%s" % [t.id, t.dest.x, t.dest.y, _eta_days(t), vitals]


func _eta_days(t: ExpeditionTeam) -> int:
	var total: float = t.backtrack_remaining
	for c: Vector2i in t.path:
		total += GameContent.biome_move_cost(_world.biome_at(c.x, c.y))
	total -= t.progress
	return int(ceil(maxf(total, 0.0) / GameContent.TEAM_MOVE_SPEED))


func _compute_preview_path(team: ExpeditionTeam, goal: Vector2i) -> Array:
	if team == null:
		return []
	if not team.is_idle():
		return []
	if not _map.is_frontier(goal.x, goal.y):
		return []
	var is_passable: Callable = func(c: Vector2i) -> bool:
		return _map.is_macro_revealed(c.x, c.y) or c == goal
	var enter_cost: Callable = func(c: Vector2i) -> float:
		return GameContent.biome_move_cost(_world.biome_at(c.x, c.y))
	return ExpeditionPathfinder.find_path(team.pos, goal, _grid, is_passable, enter_cost)


func _path_eta_days(route: Array) -> int:
	var total: float = 0.0
	for c: Vector2i in route:
		total += GameContent.biome_move_cost(_world.biome_at(c.x, c.y))
	return int(ceil(maxf(total, 0.0) / GameContent.TEAM_MOVE_SPEED))


func _on_cell_hovered(c: Vector2i) -> void:
	_map_panel.set_preview([], Vector2i(-1, -1))
	if c.x < 0:
		_info.text = "Hover a map tile for details."
		return

	var here: String = ""
	for t: ExpeditionTeam in _teams.teams:
		if t.pos == c:
			here += "  [Team %d]" % t.id

	var base_text: String = ""
	if c == _world.hq_cell:
		base_text = "HQ \u2014 %s (move cost %d)%s" % [
			GameContent.biome_name(_world.biome_at(c.x, c.y)),
			int(GameContent.biome_move_cost(_world.biome_at(c.x, c.y))),
			here,
		]
	elif _map.is_macro_revealed(c.x, c.y):
		base_text = "%s \u2014 charted (move cost %d)%s" % [
			GameContent.biome_name(_world.biome_at(c.x, c.y)),
			int(GameContent.biome_move_cost(_world.biome_at(c.x, c.y))),
			here,
		]
	elif _map.is_frontier(c.x, c.y):
		base_text = "Frontier \u2014 unknown terrain, explorable"
	else:
		base_text = "Uncharted \u2014 out of reach"

	var wonder_key: String = _wonder_cell_key(c)
	if _wonder_at_cell.has(wonder_key):
		base_text += "\n\n\u2605 Living wonder: %s" % String(_wonder_at_cell[wonder_key])

	var team: ExpeditionTeam = _teams.get_team(_selected_team_id)
	if _map.is_frontier(c.x, c.y) and team != null and team.is_idle():
		var route: Array = _compute_preview_path(team, c)
		if not route.is_empty():
			_map_panel.set_preview(route, team.pos)
			var eta: int = _path_eta_days(route)
			var eta_suffix: String = "days"
			if eta == 1:
				eta_suffix = "day"
			base_text += "  |  ETA ~%d %s" % [eta, eta_suffix]

	_info.text = base_text


func _autosave() -> void:
	var ok: bool = SaveSchema.write(
		_world_seed,
		_day,
		_active_cols,
		_active_rows,
		_world.hq_cell,
		_map.export_revealed(),
		_teams.export_state(),
		_stats,
		_hq_reloc.to_dict(),
		_wonder_at_cell,
		_chart_milestones_awarded)
	if ok:
		_flash_saved_indicator()


func _stat(key: String) -> float:
	return StatSimulationSystem.get_stat_value(_stats, key)
