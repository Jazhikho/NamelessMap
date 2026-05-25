class_name HqPanel
extends Control

signal end_day_pressed
signal restart_pressed
signal buy_supplies_pressed
signal buy_morale_pressed
signal buy_team_pressed
signal disband_team_pressed
signal hq_relocate_mode_toggled(enabled: bool)
signal return_to_hq_pressed

const BAR_TWEEN_SEC := 0.28
const HELP_FONT_SIZE := 10

var _day: Label
var _progress: Label
var _teams_label: Label
var _upkeep_label: Label
var _buy_supplies_btn: Button
var _buy_morale_btn: Button
var _buy_team_btn: Button
var _disband_btn: Button
var _relocate_btn: Button
var _return_hq_btn: Button
var _end_btn: Button
var _restart_btn: Button
var _bars: Dictionary = {}
var _bar_tweens: Dictionary = {}
var _delta_layer: Control
var _stats_initialized: bool = false


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var panel: PanelContainer = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(panel)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)

	var title: Label = Label.new()
	title.text = "EXPEDITION HQ"
	title.add_theme_color_override("font_color", UiTheme.TEXT_BRIGHT)
	v.add_child(title)

	_day = Label.new()
	v.add_child(_day)
	_progress = Label.new()
	v.add_child(_progress)
	_teams_label = Label.new()
	v.add_child(_teams_label)
	_upkeep_label = Label.new()
	_upkeep_label.add_theme_font_size_override("font_size", HELP_FONT_SIZE)
	_upkeep_label.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	v.add_child(_upkeep_label)

	v.add_child(HSeparator.new())
	_delta_layer = Control.new()
	_delta_layer.custom_minimum_size = Vector2(0, 0)
	_delta_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_delta_layer)
	_bars[GameContent.STAT_SUPPLIES] = _make_bar(v, "Supplies", GameContent.SUPPLIES_BAR_SOFT_MAX)
	_bars[GameContent.STAT_MORALE] = _make_bar(v, "Morale", GameContent.STAT_MAX["morale"])
	_bars[GameContent.STAT_BUDGET] = _make_bar(v, "Budget", 300.0)
	_set_bar_color(_bars[GameContent.STAT_BUDGET]["bar"], UiTheme.ACCENT)
	v.add_child(HSeparator.new())

	_buy_supplies_btn = Button.new()
	_buy_supplies_btn.text = "Buy Supplies (+%d / %s)" % [
		int(GameContent.SUPPLY_PURCHASE_AMOUNT),
		UiTheme.format_budget_cost(int(GameContent.SUPPLY_PURCHASE_COST)),
	]
	_buy_supplies_btn.pressed.connect(func() -> void: buy_supplies_pressed.emit())
	v.add_child(_buy_supplies_btn)

	_buy_morale_btn = Button.new()
	_buy_morale_btn.text = "Lift Morale (+%d / %s)" % [
		int(GameContent.MORALE_PURCHASE_AMOUNT),
		UiTheme.format_budget_cost(int(GameContent.MORALE_PURCHASE_COST)),
	]
	_buy_morale_btn.pressed.connect(func() -> void: buy_morale_pressed.emit())
	v.add_child(_buy_morale_btn)

	_buy_team_btn = Button.new()
	_buy_team_btn.pressed.connect(func() -> void: buy_team_pressed.emit())
	v.add_child(_buy_team_btn)

	_disband_btn = Button.new()
	_disband_btn.text = "Disband Team (%s)" % UiTheme.format_budget_cost(int(GameContent.TEAM_DISBAND_COST))
	_disband_btn.pressed.connect(func() -> void: disband_team_pressed.emit())
	v.add_child(_disband_btn)

	_relocate_btn = Button.new()
	_relocate_btn.text = "Move HQ"
	_relocate_btn.toggle_mode = true
	_relocate_btn.pressed.connect(_on_relocate_toggled)
	v.add_child(_relocate_btn)

	_return_hq_btn = Button.new()
	_return_hq_btn.text = "Return to HQ"
	_return_hq_btn.pressed.connect(func() -> void: return_to_hq_pressed.emit())
	v.add_child(_return_hq_btn)

	_end_btn = Button.new()
	_end_btn.text = UiTheme.end_day_button_label()
	UiTheme.style_end_day_button(_end_btn)
	_end_btn.pressed.connect(func() -> void: end_day_pressed.emit())
	v.add_child(_end_btn)

	_restart_btn = Button.new()
	_restart_btn.text = "Restart"
	_restart_btn.visible = false
	_restart_btn.pressed.connect(func() -> void: restart_pressed.emit())
	v.add_child(_restart_btn)


func _make_bar(parent: Control, bar_name: String, maxv: float) -> Dictionary:
	var row: HBoxContainer = HBoxContainer.new()
	var nl: Label = Label.new()
	nl.text = bar_name
	nl.custom_minimum_size = Vector2(64, 0)
	row.add_child(nl)
	var bar: ProgressBar = ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = maxv
	bar.custom_minimum_size = Vector2(80, 16)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg: StyleBoxFlat = UiTheme.progress_bar_background()
	bar.add_theme_stylebox_override("background", bg)
	row.add_child(bar)
	var vl: Label = Label.new()
	vl.custom_minimum_size = Vector2(42, 0)
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(vl)
	parent.add_child(row)
	return {"bar": bar, "value": vl, "row": row}


func _set_bar_color(bar: ProgressBar, c: Color) -> void:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", sb)


func _band_color(value: float) -> Color:
	if value < 30.0:
		return UiTheme.resolved_bad_color()
	if value < 60.0:
		return UiTheme.resolved_warn_color()
	return UiTheme.resolved_good_color()


## Refreshes HQ panel controls after accessibility settings change.
## Returns: nothing
func apply_accessibility_theme() -> void:
	if _end_btn != null:
		UiTheme.style_end_day_button(_end_btn)


## Updates stat bars with optional tween.
## Parameters:
##   s: Supplies value.
##   m: Morale value.
##   b: Budget value.
##   instant: When true, skip tweening.
## Returns: nothing
func set_stats(s: float, m: float, b: float, instant: bool = false) -> void:
	var use_instant: bool = instant
	if not _stats_initialized:
		use_instant = true
		_stats_initialized = true
	_update_bar(GameContent.STAT_SUPPLIES, s, true, use_instant)
	_update_bar(GameContent.STAT_MORALE, m, true, use_instant)
	_update_bar(GameContent.STAT_BUDGET, b, false, use_instant)


func _update_bar(key: String, value: float, banded: bool, instant: bool) -> void:
	if GameSettings.is_accessibility_reduce_motion():
		instant = true
	var entry: Dictionary = _bars[key]
	var bar: ProgressBar = entry["bar"] as ProgressBar
	var target: float = value
	if key == GameContent.STAT_SUPPLIES:
		if target < 0.0:
			target = 0.0
		var bar_max: float = maxf(GameContent.SUPPLIES_BAR_SOFT_MAX, target)
		bar.max_value = bar_max
	else:
		target = clampf(value, 0.0, bar.max_value)
	entry["value"].text = "%d" % int(round(value))
	if banded:
		_set_bar_color(bar, _band_color(value))
	if instant:
		if _bar_tweens.has(key):
			var old_tw: Tween = _bar_tweens[key] as Tween
			old_tw.kill()
			_bar_tweens.erase(key)
		bar.value = target
		return
	if absf(bar.value - target) < 0.01:
		bar.value = target
		return
	if _bar_tweens.has(key):
		var existing: Tween = _bar_tweens[key] as Tween
		existing.kill()
	var tw: Tween = create_tween()
	_bar_tweens[key] = tw
	tw.tween_property(bar, "value", target, BAR_TWEEN_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Briefly highlights a stat bar after a threshold warning.
## Parameters:
##   stat_key: Stat id matching GameContent stat keys.
## Returns: nothing
func pulse_bar(stat_key: String) -> void:
	if GameSettings.is_accessibility_reduce_motion():
		return
	if not _bars.has(stat_key):
		return
	var bar: ProgressBar = _bars[stat_key]["bar"] as ProgressBar
	var tw: Tween = create_tween()
	tw.tween_property(bar, "modulate", Color(1.35, 1.35, 1.35), 0.08)
	tw.tween_property(bar, "modulate", Color.WHITE, 0.22)


## Shows a short floating delta label over the stat bars.
## Parameters:
##   stat_key: Stat id.
##   delta: Change amount.
## Returns: nothing
func show_stat_delta(stat_key: String, delta: float) -> void:
	if GameSettings.is_accessibility_reduce_motion():
		return
	if not _bars.has(stat_key):
		return
	if absf(delta) < 0.01:
		return
	var entry: Dictionary = _bars[stat_key]
	var row: Control = entry["row"] as Control
	var lbl: Label = Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sign_prefix: String = "+"
	if delta < 0.0:
		sign_prefix = ""
	lbl.text = "%s%d" % [sign_prefix, int(round(delta))]
	if delta > 0.0:
		lbl.add_theme_color_override("font_color", UiTheme.resolved_good_color())
	else:
		lbl.add_theme_color_override("font_color", UiTheme.resolved_bad_color())
	_delta_layer.add_child(lbl)
	var start_pos: Vector2 = row.position + Vector2(row.size.x - 36.0, -4.0)
	lbl.position = start_pos
	var tw: Tween = create_tween()
	tw.tween_property(lbl, "position:y", start_pos.y - 22.0, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.65)
	tw.tween_callback(lbl.queue_free)


func set_day(d: int) -> void:
	_day.text = "Day %d" % d


func set_progress(r: float) -> void:
	_progress.text = "Charted: %d%%" % int(round(r * 100.0))


func set_team_info(count: int, idle: int) -> void:
	_teams_label.text = "Teams: %d  (idle %d)" % [count, idle]


## Shows projected End Day supply and budget drain for the current roster.
## Parameters:
##   supply_drain: Supplies lost per End Day.
##   budget_drain: Budget lost per End Day.
## Returns: nothing
func set_daily_upkeep(supply_drain: float, budget_drain: float) -> void:
	if _upkeep_label == null:
		return
	_upkeep_label.text = (
		"Daily upkeep: %s supplies, %s budget per End Day"
		% [
			UiTheme.format_supply_cost(int(round(supply_drain))),
			UiTheme.format_budget_cost(int(round(budget_drain))),
		])


func set_status(_t: String) -> void:
	pass


func set_buy_states(
		can_supplies: bool,
		can_morale: bool,
		can_team: bool,
		team_count: int,
		max_teams: int,
		budget: float,
		morale: float) -> void:
	_buy_supplies_btn.disabled = not can_supplies
	_buy_morale_btn.disabled = not can_morale
	_buy_team_btn.disabled = not can_team
	if can_supplies:
		_buy_supplies_btn.tooltip_text = ""
	else:
		_buy_supplies_btn.tooltip_text = "Need %s budget (have %d)." % [
			UiTheme.format_budget_amount(int(GameContent.SUPPLY_PURCHASE_COST)),
			int(round(budget)),
		]
	if can_morale:
		_buy_morale_btn.tooltip_text = ""
	else:
		if morale >= GameContent.STAT_MAX["morale"]:
			_buy_morale_btn.tooltip_text = "Morale is already full."
		else:
			_buy_morale_btn.tooltip_text = "Need %s budget (have %d)." % [
				UiTheme.format_budget_amount(int(GameContent.MORALE_PURCHASE_COST)),
				int(round(budget)),
			]
	if team_count >= max_teams:
		_buy_team_btn.text = "Max Teams (%d)" % max_teams
		_buy_team_btn.tooltip_text = "Maximum expedition teams reached."
	elif can_team:
		_buy_team_btn.text = "Hire Team (%s)" % UiTheme.format_budget_cost(int(GameContent.TEAM_COST))
		var sample_supply: float = GameContent.team_daily_supply_cost(Vector2i.ZERO, Vector2i.ZERO)
		_buy_team_btn.tooltip_text = (
			"Costs %s budget. Adds a team (~%d supplies/day at HQ)."
			% [UiTheme.format_budget_amount(int(GameContent.TEAM_COST)), int(round(sample_supply))]
		)
	else:
		_buy_team_btn.text = "Hire Team (%s)" % UiTheme.format_budget_cost(int(GameContent.TEAM_COST))
		_buy_team_btn.tooltip_text = "Need %s budget (have %d)." % [
			UiTheme.format_budget_amount(int(GameContent.TEAM_COST)),
			int(round(budget)),
		]


func set_return_hq_state(can_return: bool, team_id: int) -> void:
	if _return_hq_btn == null:
		return
	_return_hq_btn.disabled = not can_return
	if can_return:
		_return_hq_btn.text = "Return to HQ (Team %d)" % team_id
		_return_hq_btn.tooltip_text = "Route the selected team back to HQ through charted tiles."
	elif team_id > 0:
		_return_hq_btn.text = "Return to HQ"
		_return_hq_btn.tooltip_text = "Selected team cannot return to HQ from here."
	else:
		_return_hq_btn.text = "Return to HQ"
		_return_hq_btn.tooltip_text = "Select a team first."


func set_disband_state(can_disband: bool, budget: float, team_count: int) -> void:
	_disband_btn.disabled = not can_disband
	if team_count <= GameContent.MIN_TEAMS:
		_disband_btn.text = "Disband Team (min %d)" % GameContent.MIN_TEAMS
		_disband_btn.tooltip_text = "At least one team must remain."
	elif can_disband:
		_disband_btn.text = "Disband Team (%s)" % UiTheme.format_budget_cost(int(GameContent.TEAM_DISBAND_COST))
		_disband_btn.tooltip_text = "Dismiss the selected team and pay severance."
	else:
		_disband_btn.text = "Disband Team (%s)" % UiTheme.format_budget_cost(int(GameContent.TEAM_DISBAND_COST))
		_disband_btn.tooltip_text = "Need %s budget (have %d)." % [
			UiTheme.format_budget_amount(int(GameContent.TEAM_DISBAND_COST)),
			int(round(budget)),
		]


func set_end_day_resolving(resolving: bool) -> void:
	if resolving:
		if UiTheme.is_web_build():
			_end_btn.text = "RESOLVING..."
		else:
			_end_btn.text = "RESOLVING\u2026"
		_end_btn.disabled = true
		_buy_supplies_btn.disabled = true
		_buy_morale_btn.disabled = true
		_buy_team_btn.disabled = true
		_disband_btn.disabled = true
		_relocate_btn.disabled = true
		_return_hq_btn.disabled = true
	else:
		_end_btn.text = UiTheme.end_day_button_label()
		_end_btn.disabled = false
		_buy_supplies_btn.disabled = false
		_buy_morale_btn.disabled = false
		_buy_team_btn.disabled = false
		_disband_btn.disabled = false
		_relocate_btn.disabled = false
		_return_hq_btn.disabled = false


func _on_relocate_toggled() -> void:
	hq_relocate_mode_toggled.emit(_relocate_btn.button_pressed)


func set_relocate_mode(active: bool) -> void:
	if _relocate_btn == null:
		return
	_relocate_btn.button_pressed = active
	if active:
		_relocate_btn.text = "Move HQ (pick tile)"
	else:
		_relocate_btn.text = "Move HQ"


func set_collapsed(c: bool) -> void:
	if c:
		_end_btn.disabled = true
	else:
		_end_btn.disabled = false
	_restart_btn.visible = c
