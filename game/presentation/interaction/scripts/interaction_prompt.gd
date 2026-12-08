extends Label
## The interaction prompt under the reticle. A text "keys · action" (keyboard or gamepad,
## see key_cap.gd) is shown as keycaps plus the action; any other text (notices like
## "Mando conectado") stays a plain label. Callers keep setting [member text].

const KeyCap = preload("res://game/presentation/theme/scripts/key_cap.gd")
const CAP_SIZE: int = 20

var _shown: String = ""
var _line: Control
var _hold_progress := -1.0


func set_hold_progress(progress: float) -> void:
	_hold_progress = progress
	queue_redraw()


func _draw() -> void:
	if _hold_progress < 0.0:
		return
	var center := Vector2(size.x * 0.5, -24.0)
	draw_arc(center, 17.0, 0.0, TAU, 48, Color(0.04, 0.04, 0.05, 0.8), 5.0, true)
	draw_arc(center, 17.0, -PI / 2.0, -PI / 2.0 + TAU * _hold_progress, 48, Color.WHITE, 3.0, true)


func _process(_delta: float) -> void:
	if text == _shown:
		return
	_shown = text
	if is_instance_valid(_line):
		_line.queue_free()
		_line = null
	var caps: bool = KeyCap.is_key_entry(text)
	self_modulate.a = 0.0 if caps else 1.0
	if not caps:
		return
	_line = KeyCap.line(text, CAP_SIZE)
	for row: Node in _line.get_children():
		for hint: Node in row.get_children():
			var label: Label = hint.get_node_or_null("Text")
			if label != null:
				label.add_theme_color_override(&"font_outline_color", get_theme_color(&"font_outline_color"))
				label.add_theme_constant_override(&"outline_size", get_theme_constant(&"outline_size"))
	add_child(_line)
	_line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## The keycap line shown, or null when the prompt is plain text (tests).
func get_key_line() -> Control:
	return _line
