extends SceneTree
## Headless test for the shared theme and its gallery.
## Run: godot --headless --path . -s res://game/presentation/theme/tests/test_vibeliving_theme.gd

const THEME_PATH := "res://game/presentation/theme/vibeliving_theme.tres"
const GALLERY_PATH := "res://game/presentation/theme/theme_gallery.tscn"
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

const REQUIRED_STYLES: Array = [
	["Button", "normal"], ["Button", "hover"], ["Button", "pressed"], ["Button", "disabled"], ["Button", "focus"],
	["Panel", "panel"], ["PanelContainer", "panel"],
	["ProgressBar", "background"], ["ProgressBar", "fill"],
	["LineEdit", "normal"], ["LineEdit", "focus"],
]
const BAR_VARIATIONS: Dictionary = {
	&"SleepBar": Palette.SLEEP,
	&"StressBar": Palette.STRESS,
	&"StressCriticalBar": Palette.STRESS_CRITICAL,
	&"RuminationBar": Palette.RUMINATION,
}

var _failures: int = 0


func _initialize() -> void:
	var theme: Theme = load(THEME_PATH)
	_check(theme != null, "theme loads")
	if theme == null:
		quit(1)
		return

	for pair in REQUIRED_STYLES:
		_check(theme.has_stylebox(pair[1], pair[0]), "%s/%s stylebox defined" % pair)
	_check(theme.has_color("font_color", "Label"), "Label font_color defined")

	for variation in BAR_VARIATIONS:
		_check(theme.get_type_variation_base(variation) == &"ProgressBar", "%s extends ProgressBar" % variation)
		var fill: StyleBoxFlat = theme.get_stylebox("fill", variation) as StyleBoxFlat
		_check(fill != null and fill.bg_color.is_equal_approx(BAR_VARIATIONS[variation]), "%s fill matches palette" % variation)

	_check(theme.get_type_variation_base(&"DopamineBar") == &"ProgressBar", "DopamineBar extends ProgressBar")
	_check(theme.get_stylebox("fill", &"DopamineBar") is StyleBoxTexture, "DopamineBar fill is the rainbow gradient")

	var gallery: Control = (load(GALLERY_PATH) as PackedScene).instantiate()
	root.add_child(gallery)
	_check(gallery.theme == theme, "gallery root uses the shared theme")
	await process_frame
	_check(gallery.get_node("Margin/Columns/Swatches").get_child_count() == 9, "gallery builds 9 palette swatches")
	gallery.free()

	if _failures == 0:
		print("PASS test_vibeliving_theme")
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
