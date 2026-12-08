extends Label
## The interaction prompt under the reticle. A text "keys · action" (keyboard or gamepad,
## see key_cap.gd) is shown as keycaps plus the action; any other text (notices like
## "Mando conectado") stays a plain label. Callers keep setting [member text].

const KeyCap = preload("res://game/presentation/theme/scripts/key_cap.gd")
const CAP_SIZE: int = 20

var _shown: String = ""
var _line: Control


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
