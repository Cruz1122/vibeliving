extends SceneTree
## Headless test for the design guide (ui_tokens.gd) and its use in the theme (#178).
## Run: godot --headless --path . -s res://game/presentation/theme/tests/test_ui_tokens.gd

const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const THEME_PATH := "res://game/presentation/theme/vibeliving_theme.tres"
const GALLERY_PATH := "res://game/presentation/theme/theme_gallery.tscn"

var _failures: int = 0


func _initialize() -> void:
	_check(UiTokens.SPACES == [4, 8, 12, 16, 24, 32], "spacing scale is 4/8/12/16/24/32")
	_check(UiTokens.RADIUS_S < UiTokens.RADIUS_M and UiTokens.RADIUS_M < UiTokens.RADIUS_L, "radii grow S < M < L")
	_check(UiTokens.TITLE > UiTokens.SUBTITLE and UiTokens.SUBTITLE > UiTokens.BODY and UiTokens.BODY > UiTokens.CAPTION, "text sizes form a hierarchy")
	_check(UiTokens.CAPTION >= 18, "caption is legible at 1920x1080")
	_check(UiTokens.BORDER_THIN == 1 and UiTokens.BORDER == 2, "borders are 1 and 2 px")

	var theme: Theme = load(THEME_PATH)
	_check(theme != null, "theme loads")
	if theme == null:
		quit(1)
		return
	_check(theme.default_font_size == UiTokens.BODY, "theme body size is BODY")
	_check(theme.get_font_size(&"font_size", &"TitleLabel") == UiTokens.TITLE, "TitleLabel uses TITLE")
	_check(theme.get_font_size(&"font_size", &"SubtitleLabel") == UiTokens.SUBTITLE, "SubtitleLabel uses SUBTITLE")
	_check(theme.get_font_size(&"font_size", &"CaptionLabel") == UiTokens.CAPTION, "CaptionLabel uses CAPTION")
	_check(theme.get_color(&"font_color", &"CaptionLabel").is_equal_approx(Palette.TEXT_MUTED), "CaptionLabel is TEXT_MUTED")

	var panel := theme.get_stylebox(&"panel", &"PanelContainer") as StyleBoxFlat
	_check(panel.corner_radius_top_left == UiTokens.RADIUS_L, "panel radius is RADIUS_L")
	_check(int(panel.content_margin_left) in UiTokens.SPACES, "panel padding is on the scale")
	_check(panel.border_width_left == UiTokens.BORDER, "panel border is BORDER")
	var row := theme.get_stylebox(&"panel", &"HudRow") as StyleBoxFlat
	_check(row.corner_radius_top_left == UiTokens.RADIUS_L, "HudRow radius is RADIUS_L")
	for side in [row.content_margin_left, row.content_margin_right, row.content_margin_top, row.content_margin_bottom]:
		_check(int(side) in UiTokens.SPACES, "HudRow padding %d on the scale" % int(side))
	var field := theme.get_stylebox(&"normal", &"LineEdit") as StyleBoxFlat
	_check(field.corner_radius_top_left == UiTokens.RADIUS_M and int(field.content_margin_left) in UiTokens.SPACES, "LineEdit radius M and padding on scale")

	for state in UiTokens.BUTTON_STATES:
		var b := theme.get_stylebox(state, &"Button") as StyleBoxFlat
		_check(b.corner_radius_top_left == UiTokens.BUTTON_RADIUS, "Button/%s radius" % state)
		_check(b.bg_color.is_equal_approx(UiTokens.BUTTON_STATES[state]), "Button/%s color" % state)
		_check(int(b.content_margin_left) == UiTokens.BUTTON_PAD_H and int(b.content_margin_top) == UiTokens.BUTTON_PAD_V, "Button/%s padding" % state)
	var disabled := theme.get_stylebox(&"disabled", &"Button") as StyleBoxFlat
	_check(is_equal_approx(disabled.bg_color.a, UiTokens.GLASS_ALPHA[&"disabled"]), "disabled button is faint glass")
	for state in UiTokens.BUTTON_STATES:
		var cut := theme.get_stylebox(state, &"Button") as StyleBoxFlat
		_check(cut.corner_detail == UiTokens.BUTTON_CORNER_DETAIL and cut.border_width_left == UiTokens.BORDER
			and cut.border_width_left == cut.border_width_right and cut.border_width_top == cut.border_width_bottom,
			"Button/%s is a rounded glass rectangle (smooth corners, even rim)" % state)
		_check(cut.bg_color.a <= 0.4, "Button/%s glass stays calm (alpha %.2f)" % [state, cut.bg_color.a])
		var built := UiTokens.glass_button(Palette.BUTTON, state)
		_check(_near(built.bg_color, cut.bg_color) and _near(built.border_color, cut.border_color),
			"Button/%s matches UiTokens.glass_button" % state)
	_check(theme.get_color(&"font_disabled_color", &"Button").is_equal_approx(Palette.TEXT_MUTED), "disabled text is TEXT_MUTED")
	var focus := theme.get_stylebox(&"focus", &"Button") as StyleBoxFlat
	_check(focus.border_width_left == UiTokens.BORDER and not focus.draw_center, "focus stays a single 2 px ring")

	var card := theme.get_stylebox(&"panel", &"CardPanel") as StyleBoxFlat
	_check(card.shadow_size == UiTokens.SHADOW_SIZE and card.shadow_color.is_equal_approx(UiTokens.SHADOW_COLOR), "CardPanel uses the one shadow")
	var chip := theme.get_stylebox(&"panel", &"Chip") as StyleBoxFlat
	_check(chip.corner_radius_top_left == UiTokens.RADIUS_S, "Chip radius is RADIUS_S")

	var built := UiTokens.panel_style()
	_check(built.bg_color.is_equal_approx(Palette.PANEL) and built.corner_radius_top_left == UiTokens.RADIUS_L, "panel_style helper")
	var m := MarginContainer.new()
	UiTokens.margin(m, UiTokens.SPACE_4)
	_check(m.get_theme_constant(&"margin_top") == 16, "margin helper")
	m.free()

	var gallery: Control = (load(GALLERY_PATH) as PackedScene).instantiate()
	root.add_child(gallery)
	await process_frame
	_check(gallery.has_node("Margin/Columns/Scale") and gallery.get_node("Margin/Columns/Scale").get_child_count() >= 6, "gallery shows the spacing scale")
	gallery.free()

	print("test_ui_tokens: %s (%d failures)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(1 if _failures else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		push_error("FAIL: " + what)


## The theme file stores colours with three decimals.
func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.003 and absf(a.g - b.g) < 0.003 and absf(a.b - b.b) < 0.003 and absf(a.a - b.a) < 0.003
