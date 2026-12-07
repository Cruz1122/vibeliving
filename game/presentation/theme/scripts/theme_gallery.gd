extends Control
## Theme gallery: fills the palette swatch row from palette.gd so the documented
## colors and the code constants can be compared side by side.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")

const SWATCHES: Array = [
	["Dopamina", Palette.DOPAMINE],
	["Sueño", Palette.SLEEP],
	["Estrés", Palette.STRESS],
	["Elucubración", Palette.RUMINATION],
	["Estrés 100 %", Palette.STRESS_CRITICAL],
	["Fondo", Palette.BACKGROUND],
	["Panel HUD", Palette.HUD_PANEL],
	["Botón", Palette.BUTTON],
	["Amarillo marca", Palette.BRAND_YELLOW],
]

@onready var _swatches: HFlowContainer = $Margin/Columns/Swatches
@onready var _scale: HBoxContainer = $Margin/Columns/Scale


func _ready() -> void:
	for entry in SWATCHES:
		_swatches.add_child(_make_swatch(entry[0], entry[1]))
	_build_scale()


func _make_swatch(caption: String, color: Color) -> Control:
	var box := VBoxContainer.new()
	var rect := ColorRect.new()
	rect.color = color
	rect.custom_minimum_size = Vector2(160, 72)
	var label := Label.new()
	label.text = "%s\n#%s" % [caption, color.to_html(false).to_upper()]
	label.theme_type_variation = &"MutedLabel"
	box.add_child(rect)
	box.add_child(label)
	return box


## Design guide: one square per spacing step, the three radii and the four text sizes.
func _build_scale() -> void:
	for space in UiTokens.SPACES:
		var box := VBoxContainer.new()
		var rect := ColorRect.new()
		rect.color = Palette.BUTTON
		rect.custom_minimum_size = Vector2(space, space)
		rect.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var label := Label.new()
		label.text = "%d" % space
		label.theme_type_variation = &"CaptionLabel"
		box.add_child(rect)
		box.add_child(label)
		_scale.add_child(box)
	for radius in [UiTokens.RADIUS_S, UiTokens.RADIUS_M, UiTokens.RADIUS_L]:
		var chip := PanelContainer.new()
		var style := UiTokens.panel_style(UiTokens.SPACE_2)
		style.set_corner_radius_all(radius)
		chip.add_theme_stylebox_override(&"panel", style)
		var label := Label.new()
		label.text = "r %d" % radius
		label.theme_type_variation = &"CaptionLabel"
		chip.add_child(label)
		_scale.add_child(chip)
	for entry in [["TitleLabel", "Título"], ["SubtitleLabel", "Subtítulo"], ["Label", "Cuerpo"], ["CaptionLabel", "Pie"]]:
		var label := Label.new()
		label.text = entry[1]
		label.theme_type_variation = StringName(entry[0])
		label.size_flags_vertical = Control.SIZE_SHRINK_END
		_scale.add_child(label)
