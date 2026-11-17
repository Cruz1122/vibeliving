extends Control
## Theme gallery: fills the palette swatch row from palette.gd so the documented
## colors and the code constants can be compared side by side.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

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


func _ready() -> void:
	for entry in SWATCHES:
		_swatches.add_child(_make_swatch(entry[0], entry[1]))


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
