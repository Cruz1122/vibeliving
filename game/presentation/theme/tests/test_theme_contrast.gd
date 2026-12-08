extends SceneTree
## Headless test for the calm theme (team feedback of 2/12: "spam de colores", too much contrast).
## Checks WCAG reading contrast, that the approved palette values did not change, that the theme
## uses them, a thin light focus instead of yellow, no thick dark outlines, and that HUD bars and
## brand colors were left untouched.
## Run: godot --headless --path . -s res://game/presentation/theme/tests/test_theme_contrast.gd

const THEME_PATH := "res://game/presentation/theme/vibeliving_theme.tres"
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")

const MIN_TEXT_CONTRAST := 4.5
const BUTTON_STATES: Array[StringName] = [&"normal", &"hover", &"pressed", &"disabled"]

var _failures: int = 0


func _initialize() -> void:
	var theme: Theme = load(THEME_PATH)
	_check(theme != null, "theme loads")
	if theme == null:
		quit(1)
		return

	_check_palette_contrast()
	_check_theme_uses_palette(theme)
	_check_calm_shapes(theme)
	_check_untouched_colors()

	if _failures == 0:
		print("PASS test_theme_contrast")
	quit(1 if _failures > 0 else 0)


func _check_palette_contrast() -> void:
	var panel_on_background: Color = Palette.BACKGROUND.blend(Palette.PANEL)
	for pair in [["TEXT", Palette.TEXT], ["TEXT_MUTED", Palette.TEXT_MUTED]]:
		_check_contrast(pair[1], Palette.BACKGROUND, "%s on BACKGROUND" % pair[0])
		_check_contrast(pair[1], panel_on_background, "%s on PANEL" % pair[0])
	_check(Palette.FOCUS.s < 0.2 and _luminance(Palette.FOCUS) > 0.4, "FOCUS is a light neutral, not yellow")
	# The approved interface values stay as they are (decision of 2/12): every screen already
	# uses them, so the calm look comes from the shapes, not from new colors.
	var approved: Dictionary = {
		"BACKGROUND": [Palette.BACKGROUND, "2e2340"], "PANEL_BORDER": [Palette.PANEL_BORDER, "3c344d"],
		"TEXT": [Palette.TEXT, "ffffff"], "TEXT_MUTED": [Palette.TEXT_MUTED, "cac3d9"],
		"BUTTON": [Palette.BUTTON, "4cc35a"], "BUTTON_HOVER": [Palette.BUTTON_HOVER, "68d575"],
		"BUTTON_PRESSED": [Palette.BUTTON_PRESSED, "349b41"],
	}
	for name in approved:
		_check(approved[name][0].to_html(false) == approved[name][1], "%s keeps #%s" % [name, approved[name][1]])


func _check_theme_uses_palette(theme: Theme) -> void:
	for type in [&"Label", &"Button", &"LineEdit", &"ProgressBar"]:
		_check(theme.get_color(&"font_color", type).is_equal_approx(Palette.TEXT), "%s font_color is TEXT" % type)
	for state in [&"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
		_check(theme.get_color(state, &"Button").is_equal_approx(Palette.TEXT), "Button %s is TEXT" % state)
	var fills: Dictionary = {&"normal": Palette.BUTTON, &"hover": Palette.BUTTON_HOVER, &"pressed": Palette.BUTTON_PRESSED}
	for state in fills:
		var box := theme.get_stylebox(state, &"Button") as StyleBoxFlat
		# Calm glass buttons (8/12): the palette colour pulled toward TEXT_MUTED by
		# UiTokens.GLASS_CALM, at the glass alpha (UiTokens.GLASS_ALPHA).
		var calm: Color = (fills[state] as Color).lerp(Palette.TEXT_MUTED, UiTokens.GLASS_CALM)
		_check(box != null and _near(Color(box.bg_color, 1.0), calm) and box.bg_color.a < 1.0, "Button/%s fill is the calm palette colour as glass" % state)
	for type in [&"Panel", &"PanelContainer"]:
		var panel := theme.get_stylebox(&"panel", type) as StyleBoxFlat
		_check(panel != null and panel.border_color.is_equal_approx(Palette.PANEL_BORDER), "%s border is PANEL_BORDER" % type)
		_check(panel != null and _max_border(panel) >= 1 and _max_border(panel) <= 2, "%s border is 1-2 px" % type)
	var focus := theme.get_stylebox(&"focus", &"Button") as StyleBoxFlat
	_check(focus != null and focus.border_color.is_equal_approx(Palette.FOCUS), "Button focus border is FOCUS, not yellow")
	_check(focus != null and _max_border(focus) <= 2, "Button focus border is at most 2 px")
	var edit_focus := theme.get_stylebox(&"focus", &"LineEdit") as StyleBoxFlat
	_check(edit_focus != null and edit_focus.border_color.is_equal_approx(Palette.ACCENT) and _max_border(edit_focus) <= 2, "LineEdit focus is a thin ACCENT border")
	# White text on the bright green reads through a thin dark outline instead of a thick box border.
	var outline := theme.get_constant(&"outline_size", &"Button")
	_check(outline >= 1 and outline <= 3, "Button text has a thin outline (%d px)" % outline)
	_check(theme.get_color(&"font_outline_color", &"Button").is_equal_approx(Palette.OUTLINE), "Button text outline is OUTLINE")


func _check_calm_shapes(theme: Theme) -> void:
	for state in BUTTON_STATES:
		var box := theme.get_stylebox(state, &"Button") as StyleBoxFlat
		if box == null:
			_check(false, "Button/%s is a StyleBoxFlat" % state)
			continue
		var dark_thick: bool = _max_border(box) > 2 or (_max_border(box) > 0 and _luminance(box.border_color) < 0.05)
		_check(not dark_thick, "Button/%s has no thick dark outline" % state)
		_check(box.shadow_size == 0, "Button/%s has no hard shadow" % state)
		# Sizes unchanged: other screens' layouts depend on these margins.
		_check(is_equal_approx(box.content_margin_left, 28.0) and is_equal_approx(box.content_margin_top, 12.0), "Button/%s keeps its content margins" % state)
	_check(theme.get_constant(&"outline_size", &"HeaderLabel") <= 4, "HeaderLabel outline is thin")
	_check(theme.get_font_size(&"font_size", &"Button") == 30, "Button font size unchanged")
	_check(theme.default_font_size == 24, "default font size unchanged")


func _check_untouched_colors() -> void:
	# HUD bars (decision of 1/12) and the brand yellow keep their colors.
	var expected: Dictionary = {
		&"dopamine": "ff6fae", &"sleep": "2f80ed", &"stress": "f5a20a", &"rumination": "a259f7",
	}
	for id in expected:
		_check(Palette.BAR_COLORS[id].to_html(false) == expected[id], "bar %s keeps #%s" % [id, expected[id]])
	_check(Palette.STRESS_CRITICAL.to_html(false) == "f03a3a", "STRESS_CRITICAL unchanged")
	_check(Palette.BRAND_YELLOW.to_html(false) == "ffc629", "BRAND_YELLOW unchanged")
	_check(Palette.ACCENT == Palette.BUTTON, "ACCENT is still the single green")


func _check_contrast(fg: Color, bg: Color, label: String) -> void:
	var ratio := _contrast(fg, bg)
	_check(ratio >= MIN_TEXT_CONTRAST, "%s contrast %.2f >= %.1f" % [label, ratio, MIN_TEXT_CONTRAST])


## WCAG 2.x contrast ratio between two opaque sRGB colors.
func _contrast(a: Color, b: Color) -> float:
	var la := _luminance(a)
	var lb := _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


## WCAG relative luminance.
func _luminance(c: Color) -> float:
	return 0.2126 * _channel(c.r) + 0.7152 * _channel(c.g) + 0.0722 * _channel(c.b)


func _channel(v: float) -> float:
	return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)


func _max_border(box: StyleBoxFlat) -> int:
	return maxi(maxi(box.border_width_left, box.border_width_right), maxi(box.border_width_top, box.border_width_bottom))


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)


func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.003 and absf(a.g - b.g) < 0.003 and absf(a.b - b.b) < 0.003
