extends Control
## Text drawn with a left-to-right color gradient, one glyph at a time
## ("Torre de control": #D63AF9 -> #22D3EE, see theme/scripts/palette.gd).

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

@export var text: String = "Torre de control":
	set(value):
		text = value
		_update_size()
@export var font_size: int = 44:
	set(value):
		font_size = value
		_update_size()
@export var color_start: Color = Palette.CONTROL_TOWER_START
@export var color_end: Color = Palette.CONTROL_TOWER_END


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_update_size()


func _draw() -> void:
	var font: Font = _font()
	var total: float = maxf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x, 1.0)
	var x: float = 0.0
	var baseline: float = font.get_ascent(font_size)
	for i in text.length():
		var ch: String = text[i]
		var color: Color = color_start.lerp(color_end, clampf(x / total, 0.0, 1.0))
		draw_string(font, Vector2(x, baseline), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
		x += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func _font() -> Font:
	return get_theme_font(&"font", &"Button")  # bold font from the shared theme


func _update_size() -> void:
	if not is_inside_tree():
		return
	var font: Font = _font()
	custom_minimum_size = Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x, font.get_height(font_size))
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE or what == NOTIFICATION_THEME_CHANGED:
		_update_size()
