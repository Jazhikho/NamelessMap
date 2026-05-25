class_name UiTheme
extends RefCounted

# Palette 2 — primary UI surfaces and accents
const BG_DEEP := Color("#17130f")
const SURFACE := Color("#2a2118")
const TEXT_LIGHT := Color("#ead8b8")
const ACCENT := Color("#d68b3c")

# Palette 1 — background layers and secondary accent
const BG1 := Color("#201812")
const BG2 := Color("#efe0bd")
const ACCENT_DEEP := Color("#9c4f24")

const BG := BG_DEEP
const PANEL := SURFACE
const PANEL_INSET := BG1
const PANEL_BORDER := Color(ACCENT_DEEP.r, ACCENT_DEEP.g, ACCENT_DEEP.b, 0.85)
const TEXT := TEXT_LIGHT
const TEXT_BRIGHT := BG2
const TEXT_DIM := Color(TEXT_LIGHT.r, TEXT_LIGHT.g, TEXT_LIGHT.b, 0.62)
const TEXT_ON_DARK := TEXT_LIGHT
const TEXT_DIM_ON_DARK := TEXT_DIM
const GOOD := Color("#82c66a")
const WARN := Color("#d68b3c")
const BAD := Color("#d47762")
const FOG := Color(BG_DEEP.r, BG_DEEP.g, BG_DEEP.b, 1.0)
const FOG_FRONTIER := Color(BG1.r, BG1.g, BG1.b, 1.0)
const GRID_LINE := Color(0.0, 0.0, 0.0, 0.22)
const MAP_BORDER := ACCENT_DEEP
const PREVIEW_PATH := Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.42)
const BAR_TRACK := Color(BG1.r, BG1.g, BG1.b, 0.95)

const EVENT_TOAST_WIDTH := 720
const EVENT_TOAST_TEXT_INSET := 36
const EVENT_TOAST_BODY_HEIGHT_RATIO := 0.55
const EVENT_TOAST_BODY_HEIGHT_CAP := 440.0

const TEAM_PALETTE: Array[Color] = [
	Color("#d68b3c"),
	Color("#6d9a58"),
	Color("#7a8fa3"),
	Color("#a86a82"),
	Color("#c49a4a"),
	Color("#5a8a78"),
]

const BASE_FONT_SIZE := 15
const LARGE_FONT_SIZE := 20
const TOAST_BASE_FONT_SIZE := 17
const TOAST_LARGE_FONT_SIZE := 24

const GOOD_COLORBLIND := Color("#5eb0ff")
const BAD_COLORBLIND := Color("#ffb04a")
const WARN_COLORBLIND := Color("#ffe566")

const TEAM_PALETTE_COLORBLIND: Array[Color] = [
	Color("#e8a838"),
	Color("#5eb0ff"),
	Color("#c97bc9"),
	Color("#7ec8e3"),
	Color("#f0e68c"),
	Color("#b8a0d8"),
]

static var _high_contrast_enabled: bool = false
static var _large_text_enabled: bool = false
static var _colorblind_enabled: bool = false


## Applies persisted accessibility flags before building themes.
## Parameters:
##   high_contrast: Stronger contrast surfaces and borders.
##   large_text: Increases UI and toast font sizes.
##   colorblind: Blue/orange tone palette and extra log prefixes.
## Returns: nothing
static func configure_accessibility(
		high_contrast: bool,
		large_text: bool,
		colorblind: bool) -> void:
	_high_contrast_enabled = high_contrast
	_large_text_enabled = large_text
	_colorblind_enabled = colorblind


static func is_colorblind_enabled() -> bool:
	return _colorblind_enabled


## Returns true when running the HTML5 export in a browser.
## Returns: True on web builds.
static func is_web_build() -> bool:
	return OS.has_feature("web")


## Returns the budget currency suffix for the active platform.
## Returns: "c" on web, cedi sign on desktop.
static func budget_unit_suffix() -> String:
	if is_web_build():
		return "c"
	return "\u20b5"


## Formats a budget amount with the platform currency suffix.
## Parameters:
##   amount: Whole budget units.
## Returns: Formatted string such as "25c" or "25₵".
static func format_budget_amount(amount: int) -> String:
	return "%d%s" % [amount, budget_unit_suffix()]


## Formats a negative budget amount with platform-safe glyphs.
## Parameters:
##   amount: Positive budget units to negate.
## Returns: Formatted string such as "-25c" or "−25₵".
static func format_budget_cost(amount: int) -> String:
	if is_web_build():
		return "-%dc" % amount
	return "\u2212%d\u20b5" % amount


## Formats a positive budget gain with platform-safe glyphs.
## Parameters:
##   amount: Budget units gained.
## Returns: Formatted string such as "+25c" or "+25₵".
static func format_budget_gain(amount: int) -> String:
	if is_web_build():
		return "+%dc" % amount
	return "+%d\u20b5" % amount


## Formats a negative supply amount with platform-safe glyphs.
## Parameters:
##   amount: Positive supply units to negate.
## Returns: Formatted string such as "-3" or "−3".
static func format_supply_cost(amount: int) -> String:
	if is_web_build():
		return "-%d" % amount
	return "\u2212%d" % amount


## Returns the End Day button label for the active platform.
## Returns: Button text without resolving-state suffix.
static func end_day_button_label() -> String:
	if is_web_build():
		return "END DAY >>"
	return "END DAY  \u25b6"


## Returns a collapse/minus glyph safe on the active platform.
## Returns: "-" on web, typographic minus elsewhere.
static func collapse_glyph() -> String:
	if is_web_build():
		return "-"
	return "\u2212"


static func resolved_text_color() -> Color:
	if _high_contrast_enabled:
		return Color("#ffffff")
	return TEXT


static func resolved_text_bright_color() -> Color:
	if _high_contrast_enabled:
		return Color("#ffffff")
	return TEXT_BRIGHT


static func resolved_text_dim_color() -> Color:
	if _high_contrast_enabled:
		return Color("#d8d0c4")
	return TEXT_DIM


static func resolved_panel_bg() -> Color:
	if _high_contrast_enabled:
		return Color("#0a0908")
	return PANEL


static func resolved_panel_inset_bg() -> Color:
	if _high_contrast_enabled:
		return Color("#14110e")
	return PANEL_INSET


static func resolved_good_color() -> Color:
	if _colorblind_enabled:
		return GOOD_COLORBLIND
	if _high_contrast_enabled:
		return Color("#9ae878")
	return GOOD


static func resolved_bad_color() -> Color:
	if _colorblind_enabled:
		return BAD_COLORBLIND
	if _high_contrast_enabled:
		return Color("#ff9a7a")
	return BAD


static func resolved_warn_color() -> Color:
	if _colorblind_enabled:
		return WARN_COLORBLIND
	if _high_contrast_enabled:
		return Color("#ffc857")
	return WARN


static func ui_font_size() -> int:
	if _large_text_enabled:
		return LARGE_FONT_SIZE
	return BASE_FONT_SIZE


static func toast_font_size() -> int:
	if _large_text_enabled:
		return TOAST_LARGE_FONT_SIZE
	return TOAST_BASE_FONT_SIZE


static func resolved_font_size() -> int:
	return ui_font_size()


## Returns a log/journal prefix that does not rely on color alone.
## Parameters:
##   tone: Channel tone (good, bad, warn, info).
## Returns: Prefix string including trailing space when non-empty.
static func tone_log_prefix(tone: String) -> String:
	if is_web_build():
		if tone == "good":
			return "[+] "
		if tone == "bad":
			return "[!] "
		if tone == "warn":
			return "[?] "
		return ""
	if tone == "good":
		if _colorblind_enabled:
			return "[+] \u25b2 "
		return "\u25b2 "
	if tone == "bad":
		if _colorblind_enabled:
			return "[!] \u25bc "
		return "\u25bc "
	if tone == "warn":
		if _colorblind_enabled:
			return "[?] \u25c6 "
		return "\u25c6 "
	return ""


static func team_color(id: int) -> Color:
	var palette: Array[Color] = TEAM_PALETTE
	if _colorblind_enabled:
		palette = TEAM_PALETTE_COLORBLIND
	return palette[(maxi(id, 1) - 1) % palette.size()]


static func is_high_contrast_enabled() -> bool:
	return _high_contrast_enabled


static func event_toast_text_width() -> float:
	return float(EVENT_TOAST_WIDTH - EVENT_TOAST_TEXT_INSET)


## Returns the maximum scroll height for event toast body text.
## Parameters:
##   viewport_height: Visible viewport height in pixels.
## Returns: Max body height before vertical scrolling.
static func event_toast_body_max_height(viewport_height: float) -> float:
	return minf(viewport_height * EVENT_TOAST_BODY_HEIGHT_RATIO, EVENT_TOAST_BODY_HEIGHT_CAP)


## Applies accessibility font and color to a toast RichTextLabel.
## Parameters:
##   rich: Toast message label.
## Returns: nothing
static func apply_toast_rich_text(rich: RichTextLabel) -> void:
	rich.add_theme_color_override("default_color", resolved_text_color())
	rich.add_theme_font_size_override("normal_font_size", toast_font_size())


## Applies accessibility styling to a toast modal panel shell.
## Parameters:
##   panel: Toast panel container.
## Returns: nothing
static func apply_toast_panel(panel: PanelContainer) -> void:
	panel.add_theme_stylebox_override("panel", modal_panel_box())


## Applies accessibility font size to expedition log rich text.
## Parameters:
##   rich: Log rich text label.
## Returns: nothing
static func apply_log_rich_text(rich: RichTextLabel) -> void:
	rich.add_theme_font_size_override("normal_font_size", ui_font_size())


static func _panel_box() -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = resolved_panel_bg()
	if _high_contrast_enabled:
		sb.border_color = Color("#ffffff")
		sb.set_border_width_all(2)
	else:
		sb.border_color = PANEL_BORDER
		sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


static func focus_ring_stylebox() -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.14)
	sb.border_color = ACCENT
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(5)
	sb.expand_margin_left = 2
	sb.expand_margin_right = 2
	sb.expand_margin_top = 2
	sb.expand_margin_bottom = 2
	return sb


static func scroll_track_stylebox() -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(BG_DEEP.r, BG_DEEP.g, BG_DEEP.b, 0.85)
	sb.set_corner_radius_all(4)
	return sb


static func scroll_grabber_stylebox(highlighted: bool) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	if highlighted:
		sb.bg_color = ACCENT
	else:
		sb.bg_color = ACCENT_DEEP
	sb.set_corner_radius_all(4)
	return sb


## Applies visible focus ring styling to a button.
## Parameters:
##   button: Target button control.
## Returns: nothing
static func apply_focus_ring(button: Button) -> void:
	button.add_theme_stylebox_override("focus", focus_ring_stylebox())


## Applies dark-theme scrollbar styling to a scroll container's bars.
## Parameters:
##   scroll: Scroll container to style.
## Returns: nothing
static func apply_scroll_container_theme(scroll: ScrollContainer) -> void:
	var track: StyleBoxFlat = scroll_track_stylebox()
	var grab: StyleBoxFlat = scroll_grabber_stylebox(false)
	var grab_hi: StyleBoxFlat = scroll_grabber_stylebox(true)
	scroll.add_theme_stylebox_override("scroll", track)
	scroll.add_theme_stylebox_override("grabber", grab)
	scroll.add_theme_stylebox_override("grabber_highlight", grab_hi)
	scroll.add_theme_stylebox_override("scroll_focus", track)
	var hbar: HScrollBar = scroll.get_h_scroll_bar()
	if hbar != null:
		hbar.add_theme_stylebox_override("scroll", track)
		hbar.add_theme_stylebox_override("grabber", grab)
		hbar.add_theme_stylebox_override("grabber_highlight", grab_hi)
	var vbar: VScrollBar = scroll.get_v_scroll_bar()
	if vbar != null:
		vbar.add_theme_stylebox_override("scroll", track)
		vbar.add_theme_stylebox_override("grabber", grab)
		vbar.add_theme_stylebox_override("grabber_highlight", grab_hi)


static func modal_panel_box() -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = resolved_panel_bg()
	if _high_contrast_enabled:
		sb.border_color = Color("#ffffff")
		sb.set_border_width_all(3)
	else:
		sb.border_color = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.75)
		sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	sb.shadow_size = 10
	return sb


static func modal_dim() -> Color:
	if _high_contrast_enabled:
		return Color(0.0, 0.0, 0.0, 0.92)
	return Color(BG_DEEP.r, BG_DEEP.g, BG_DEEP.b, 0.88)


static func _surface_button_base() -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = resolved_panel_inset_bg()
	sb.border_color = ACCENT_DEEP
	if _high_contrast_enabled:
		sb.border_color = Color("#ffffff")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


static func dock_panel_box() -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	var panel_bg: Color = resolved_panel_bg()
	sb.bg_color = Color(panel_bg.r, panel_bg.g, panel_bg.b, 0.94)
	if _high_contrast_enabled:
		sb.border_color = Color("#ffffff")
	else:
		sb.border_color = PANEL_BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


static func progress_bar_background() -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = BAR_TRACK
	sb.set_corner_radius_all(3)
	return sb


## Style boxes for standard buttons on dark panels (subtle surface, accent on interaction).
## Returns: Dictionary with normal, hover, pressed, and disabled style boxes.
static func accent_button_styles() -> Dictionary:
	var normal: StyleBoxFlat = _surface_button_base()
	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = ACCENT_DEEP
	hover.border_color = ACCENT
	var pressed: StyleBoxFlat = normal.duplicate()
	pressed.bg_color = Color(ACCENT_DEEP.r * 0.82, ACCENT_DEEP.g * 0.82, ACCENT_DEEP.b * 0.82, 1.0)
	pressed.border_color = ACCENT
	var disabled: StyleBoxFlat = normal.duplicate()
	disabled.bg_color = Color(PANEL_INSET.r, PANEL_INSET.g, PANEL_INSET.b, 0.45)
	disabled.border_color = Color(ACCENT_DEEP.r, ACCENT_DEEP.g, ACCENT_DEEP.b, 0.35)
	return {
		"normal": normal,
		"hover": hover,
		"pressed": pressed,
		"disabled": disabled,
	}


## Style boxes for choice-option buttons on modal panels.
## Returns: Dictionary with normal, hover, and pressed style boxes.
static func choice_button_styles() -> Dictionary:
	var normal: StyleBoxFlat = _surface_button_base()
	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = SURFACE
	hover.border_color = ACCENT
	var pressed: StyleBoxFlat = normal.duplicate()
	pressed.bg_color = ACCENT_DEEP
	pressed.border_color = ACCENT
	return {
		"normal": normal,
		"hover": hover,
		"pressed": pressed,
	}


## Applies choice-button styling to a button used on modal panels.
## Parameters:
##   button: Target button control.
## Returns: nothing
static func style_choice_button(button: Button) -> void:
	var styles: Dictionary = choice_button_styles()
	button.add_theme_stylebox_override("normal", styles["normal"] as StyleBoxFlat)
	button.add_theme_stylebox_override("hover", styles["hover"] as StyleBoxFlat)
	button.add_theme_stylebox_override("pressed", styles["pressed"] as StyleBoxFlat)
	button.add_theme_color_override("font_color", resolved_text_color())
	button.add_theme_color_override("font_hover_color", resolved_text_bright_color())
	button.add_theme_color_override("font_pressed_color", resolved_text_bright_color())
	button.add_theme_font_size_override("font_size", toast_font_size())
	apply_focus_ring(button)


## Applies END DAY emphasis styling on dark surfaces.
## Parameters:
##   button: End Day button.
## Returns: nothing
static func style_end_day_button(button: Button) -> void:
	var good: Color = resolved_good_color()
	var normal: StyleBoxFlat = _surface_button_base()
	normal.border_color = good
	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = Color(good.r, good.g, good.b, 0.18)
	hover.border_color = good
	var pressed: StyleBoxFlat = normal.duplicate()
	pressed.bg_color = Color(good.r, good.g, good.b, 0.28)
	pressed.border_color = good
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_color_override("font_color", good)
	button.add_theme_color_override("font_hover_color", Color(good.r * 1.12, good.g * 1.12, good.b * 1.12, 1.0))
	button.add_theme_color_override("font_pressed_color", resolved_text_bright_color())


static func build_theme() -> Theme:
	var t: Theme = Theme.new()
	t.set_stylebox("panel", "PanelContainer", _panel_box())

	var accent_styles: Dictionary = accent_button_styles()
	t.set_stylebox("normal", "Button", accent_styles["normal"] as StyleBoxFlat)
	t.set_stylebox("hover", "Button", accent_styles["hover"] as StyleBoxFlat)
	t.set_stylebox("pressed", "Button", accent_styles["pressed"] as StyleBoxFlat)
	t.set_stylebox("disabled", "Button", accent_styles["disabled"] as StyleBoxFlat)
	var text_color: Color = resolved_text_color()
	var text_bright: Color = resolved_text_bright_color()
	var text_dim: Color = resolved_text_dim_color()
	var font_size: int = resolved_font_size()
	t.set_color("font_color", "Button", text_color)
	t.set_color("font_hover_color", "Button", text_bright)
	t.set_color("font_pressed_color", "Button", text_bright)
	t.set_color("font_disabled_color", "Button", text_dim)
	t.set_color("font_color", "Label", text_color)
	t.set_color("default_color", "RichTextLabel", text_color)
	t.set_font_size("font_size", "Label", font_size)
	t.set_font_size("normal_font_size", "RichTextLabel", font_size)
	t.set_font_size("font_size", "Button", font_size)
	var scroll_track: StyleBoxFlat = scroll_track_stylebox()
	var scroll_grab: StyleBoxFlat = scroll_grabber_stylebox(false)
	var scroll_grab_hi: StyleBoxFlat = scroll_grabber_stylebox(true)
	t.set_stylebox("scroll", "ScrollBar", scroll_track)
	t.set_stylebox("grabber", "ScrollBar", scroll_grab)
	t.set_stylebox("grabber_highlight", "ScrollBar", scroll_grab_hi)
	t.set_stylebox("focus", "Button", focus_ring_stylebox())
	return t


static func add_background(root: Control) -> void:
	var bg: ColorRect = ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	root.move_child(bg, 0)
