extends Control
## Subtitle of a spoken line (#187): who speaks and what, at the bottom centre, on a dark
## panel. It shows what it receives (connect audio_director.subtitle_requested to
## show_line) and hides by itself. Not shown by colour alone: the speaker's name is text.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const FontSizes = preload("res://game/presentation/theme/scripts/font_sizes.gd")

## Extra seconds the line stays after its voice ends. # PROVISIONAL (R5: reading time)
@export var hold_seconds: float = 1.5
## Widest the panel gets before wrapping. # PROVISIONAL (R5: subtitle layout)
@export var max_width: float = 1200.0
## Text size. GDD p. 41: readable subtitles. # PROVISIONAL (R5: minimum text size)
@export var font_size: int = 30

## Smallest text the scale may leave, so a small HUD scale never makes subtitles hard to read.
const MIN_FONT_SIZE: int = 24

var _ui_scale: float = 1.0
var _panel: PanelContainer
var _speaker: Label
var _text: Label
var _left: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var anchor := VBoxContainer.new()
	anchor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	anchor.alignment = BoxContainer.ALIGNMENT_END
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_theme_constant_override("separation", 0)
	add_child(anchor)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_bottom", 48)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_child(margin)
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(Palette.OUTLINE, 0.9)
	box.set_corner_radius_all(14)
	box.set_border_width_all(2)
	box.border_color = Palette.PANEL_BORDER.lightened(0.3)
	box.content_margin_left = 28
	box.content_margin_right = 28
	box.content_margin_top = 14
	box.content_margin_bottom = 14
	_panel.add_theme_stylebox_override("panel", box)
	margin.add_child(_panel)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 2)
	_panel.add_child(lines)
	_speaker = Label.new()
	_speaker.name = "Speaker"
	_speaker.theme_type_variation = &"BoldLabel"
	_speaker.add_theme_color_override("font_color", Palette.BRAND_YELLOW)
	_speaker.add_theme_font_size_override("font_size", FontSizes.bold(_scaled_font() - 4))  # bold Fredoka (#178)
	lines.add_child(_speaker)
	_text = Label.new()
	_text.name = "Text"
	_text.add_theme_color_override("font_color", Palette.TEXT)
	_text.add_theme_font_size_override("font_size", _scaled_font())
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(_text)
	_panel.visible = false


## Shows "[param speaker]: [param text]" for [param seconds] plus hold_seconds. Empty text
## clears the subtitle.
func show_line(speaker: String, text: String, seconds: float) -> void:
	if text.strip_edges().is_empty():
		clear()
		return
	_speaker.text = speaker
	_text.text = text
	var font: Font = _text.get_theme_font(&"font")
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _scaled_font()).x
	_text.custom_minimum_size.x = minf(width + 2.0, max_width)
	_panel.visible = true
	_left = maxf(seconds, 0.0) + hold_seconds


## Scales the text with the HUD scale option (never below MIN_FONT_SIZE). A line already
## on screen keeps its old size until the next one.
func set_ui_scale(ui_scale: float) -> void:
	if is_nan(ui_scale):
		return
	_ui_scale = ui_scale
	if is_node_ready():
		_speaker.add_theme_font_size_override("font_size", FontSizes.bold(_scaled_font() - 4))
		_text.add_theme_font_size_override("font_size", _scaled_font())


func get_text_font_size() -> int:
	return _scaled_font()


func _scaled_font() -> int:
	return maxi(roundi(font_size * _ui_scale), MIN_FONT_SIZE)


func clear() -> void:
	_panel.visible = false
	_left = 0.0


func is_showing() -> bool:
	return _panel.visible


func get_speaker_text() -> String:
	return _speaker.text


func get_line_text() -> String:
	return _text.text


func get_panel_rect() -> Rect2:
	return _panel.get_global_rect()


func _process(delta: float) -> void:
	if _left > 0.0:
		_left -= delta
		if _left <= 0.0:
			clear()
