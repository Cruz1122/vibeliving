extends Control
## Phone wallpaper: purple base with two soft glows (dopamine-like magenta and
## cyan, from the "Torre de control" gradient). Decorative only.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var steps: int = 18
	for i in steps:
		var k: float = 1.0 - float(i) / steps
		draw_circle(Vector2(w * 0.25, h * 0.22), w * 0.55 * k, Color(Palette.CONTROL_TOWER_START, 0.012))
		draw_circle(Vector2(w * 0.78, h * 0.78), w * 0.6 * k, Color(Palette.CONTROL_TOWER_END, 0.01))
