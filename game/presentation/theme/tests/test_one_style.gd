extends SceneTree
## Headless test for the style review (#178): every R4 screen uses one font family
## (Fredoka, from vibeliving_theme.tres) and one focus look (the theme ring: at most
## 2 px, FOCUS on dark surfaces or OUTLINE on light ones, never yellow or white), and
## every key is drawn with the one keycap (theme/scripts/key_cap.gd) in that font.
## Opens the theme gallery and every playground (and every phone app), then walks all
## their Controls.
## Documented exceptions: the El Aserrador pixel strip (Jersey 10, sawing/STRIP.md) and
## the terminal look of the level II computer (system monospace, computer_screen.gd).
## The WasteStation cabinets (Menu and Overlay of each game, R1 #264) draw their own
## arcade focus on purpose: the font is checked there, the focus look is not.
## Run: godot --headless --path . -s res://game/presentation/theme/tests/test_one_style.gd

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const FocusRing = preload("res://game/presentation/theme/scripts/focus_ring.gd")
const FAMILY := "Fredoka"
const STRIP_FONT := "res://game/presentation/sawing/assets/fonts/jersey10_regular.ttf"
const STRIP_SCENE := "res://game/presentation/sawing/sawing_strip.tscn"

const SCENES: Array[String] = [
	"res://game/presentation/theme/theme_gallery.tscn",
	"res://game/presentation/hud/hud_playground.tscn",
	"res://game/presentation/hud/hud_events_playground.tscn",
	"res://game/presentation/hud/waste_station_playground.tscn",
	"res://game/presentation/inventory/inventory_playground.tscn",
	"res://game/presentation/menus/menus_playground.tscn",
	"res://game/presentation/computer/computer_playground.tscn",
	"res://game/presentation/shop/shop_playground.tscn",
	"res://game/presentation/sawing/sawing_playground.tscn",
	"res://game/presentation/sawing/sawing_strip_playground.tscn",
	"res://game/presentation/cinematics/cinematics_playground.tscn",
	"res://game/presentation/tutorial/tutorial_playground.tscn",
	"res://game/presentation/audio/audio_playground.tscn",
]
const PHONE_PLAYGROUND := "res://game/presentation/phone/phone_playground.tscn"
const PHONE_APPS: Array[StringName] = [&"crews", &"chateo", &"linkedout", &"scrolltok", &"stopify", &"linterna"]

var _failures: int = 0
var _texts_checked: int = 0
var _focus_checked: int = 0
var _keycaps_checked: int = 0


func _initialize() -> void:
	_check_focus_ring()
	for path in SCENES:
		var scene := _open(path)
		await _frames(4)
		_walk(scene, path.get_file())
		scene.free()
		await _frames(1)
	await _check_phone()
	_check(_texts_checked > 300, "many text controls were checked (%d)" % _texts_checked)
	_check(_keycaps_checked >= 10, "the keycaps (key_cap.gd) were checked (%d)" % _keycaps_checked)
	_check(_focus_checked > 100, "many focusable buttons were checked (%d)" % _focus_checked)
	if _failures == 0:
		print("PASS test_one_style (%d texts, %d focus styles)" % [_texts_checked, _focus_checked])
	quit(1 if _failures > 0 else 0)


func _check_focus_ring() -> void:
	var dark := FocusRing.ring(16)
	_check(dark.border_color.is_equal_approx(Palette.FOCUS) and dark.border_width_top == 2 and not dark.draw_center, "the ring is the theme's thin FOCUS ring")
	var light := FocusRing.ring(16, true)
	_check(light.border_color.is_equal_approx(Palette.OUTLINE) and light.border_width_top == 2, "on light surfaces the ring uses the ink")
	_check(light.expand_margin_left > dark.expand_margin_left, "on light surfaces the ring sits apart from the card border")


func _check_phone() -> void:
	var playground := _open(PHONE_PLAYGROUND)
	var phone: Control = playground.get_node("%Phone")
	await _frames(4)
	for button_name: String in ["NewMessage", "NewChat", "NewOffer"]:
		(playground.get_node("%" + button_name) as Button).pressed.emit()
	await _frames(4)
	_walk(playground, "phone home")
	for app in PHONE_APPS:
		phone.call(&"open_app", app)
		await _frames(4)
		_walk(playground, "phone app %s" % app)
	for opener: StringName in [&"open_team", &"open_meetings", &"open_contracts"]:
		phone.call(&"go_home")
		phone.call(opener)
		await _frames(4)
		_walk(playground, "phone %s" % opener)
	playground.free()


func _open(path: String) -> Control:
	var scene: Control = (load(path) as PackedScene).instantiate()
	root.add_child(scene)
	return scene


func _walk(node: Node, where: String, exception := false, arcade := false) -> void:
	if node.scene_file_path == STRIP_SCENE:
		exception = true   # pixel-art strip: its own pixel font (approved art style)
	if node.get_parent() != null and node.get_parent().name == &"WasteStation" and node.name in [&"Menu", &"Overlay"]:
		arcade = true   # arcade cabinet menus: their own focus (R1 #264)
	if node is Control:
		_check_control(node as Control, where, exception, arcade)
	for child in node.get_children():
		_walk(child, where, exception, arcade)


func _check_control(control: Control, where: String, exception: bool, arcade := false) -> void:
	var has_text: bool = control is Label or control is Button or control is LineEdit or control is RichTextLabel or control is TextEdit
	if has_text and not exception:
		var font_item: StringName = &"normal_font" if control is RichTextLabel else &"font"
		var font: Font = control.get_theme_font(font_item)
		_texts_checked += 1
		if not _is_terminal(font):
			_check(font != null and font.get_font_name().begins_with(FAMILY), "%s: %s uses %s, not %s" % [where, control.get_path(), font.get_font_name() if font != null else "no font", FAMILY])
	elif has_text and exception:
		var strip_font: Font = control.get_theme_font(&"font")
		_check(strip_font == null or strip_font.resource_path == STRIP_FONT or strip_font.get_font_name().begins_with(FAMILY), "%s: %s in the strip uses its pixel font or the theme font" % [where, control.get_path()])
	if control.has_method(&"get_glyph_font"):
		_keycaps_checked += 1
		var cap_font: Font = control.call(&"get_glyph_font")
		_check(cap_font != null and cap_font.get_font_name().begins_with(FAMILY), "%s: keycap %s uses %s" % [where, control.get_path(), FAMILY])
	if control is BaseButton and control.focus_mode != Control.FOCUS_NONE and not arcade:
		_focus_checked += 1
		var focus: StyleBox = control.get_theme_stylebox(&"focus")
		_check(_is_one_focus(focus), "%s: %s has its own focus look" % [where, control.get_path()])


## The computer's level II terminal look swaps the monitor to system monospace fonts.
func _is_terminal(font: Font) -> bool:
	var base: Font = font
	while base is FontVariation and (base as FontVariation).base_font != null:
		base = (base as FontVariation).base_font
	return base is SystemFont


## The theme ring (FOCUS or OUTLINE, at most 2 px, no fill) or nothing (the control
## draws the same ring itself, as the phone icons and the mute button do).
func _is_one_focus(box: StyleBox) -> bool:
	if box == null or box is StyleBoxEmpty:
		return true
	var flat := box as StyleBoxFlat
	if flat == null:
		return false
	var widths: Array[int] = [flat.border_width_left, flat.border_width_top, flat.border_width_right, flat.border_width_bottom]
	var color_ok: bool = flat.border_color.is_equal_approx(Palette.FOCUS) or flat.border_color.is_equal_approx(Palette.OUTLINE)
	return color_ok and widths.max() <= 2 and widths.max() > 0


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
