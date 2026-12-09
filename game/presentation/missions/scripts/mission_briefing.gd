extends Control

signal completed

const Tokens := preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const EDGE := 18.0
const GAP := 36.0

var _steps: Array[Dictionary]
var _target_rect: Callable
var _step := 0
var _accent := Color.WHITE
var _spot := Rect2()
var _panel := PanelContainer.new()
var _panel_style: StyleBoxFlat
var _counter := Label.new()
var _heading := Label.new()
var _body := RichTextLabel.new()
var _note := RichTextLabel.new()
var _back := Button.new()
var _next := Button.new()


func setup(steps: Array[Dictionary], target_rect: Callable) -> void:
	_steps = steps
	_target_rect = target_rect
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_panel_style = Tokens.panel_style(20, true)
	_panel_style.bg_color = Color("211d32")
	_panel.add_theme_stylebox_override(&"panel", _panel_style)
	add_child(_panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override(&"separation", 10)
	_panel.add_child(content)
	_counter.add_theme_font_size_override(&"font_size", 14)
	_heading.add_theme_font_size_override(&"font_size", 28)
	for paragraph in [_body, _note]:
		paragraph.bbcode_enabled = true
		paragraph.fit_content = true
		paragraph.scroll_active = false
		paragraph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		paragraph.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_theme_font_size_override(&"normal_font_size", 17)
	_note.add_theme_color_override(&"default_color", Color("cec5df"))
	_note.add_theme_font_size_override(&"normal_font_size", 15)
	for label in [_counter, _heading, _body, _note]:
		content.add_child(label)
	var buttons := HBoxContainer.new()
	content.add_child(buttons)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	_back.text = "Atrás"
	_back.pressed.connect(_show_step.bind(-1))
	_next.pressed.connect(_advance)
	for button in [_back, _next]:
		button.custom_minimum_size = Vector2(94, 42)
		buttons.add_child(button)
	_show_step(0)


func _show_step(offset: int) -> void:
	_step = clampi(_step + offset, 0, _steps.size() - 1)
	var entry: Dictionary = _steps[_step]
	_accent = entry.accent
	_panel_style.border_color = _accent.darkened(0.35)
	_counter.text = "%d / %d" % [_step + 1, _steps.size()]
	_counter.add_theme_color_override(&"font_color", _accent)
	_heading.text = entry.title
	_body.text = entry.body
	_note.text = entry.get("note", "")
	_note.visible = not _note.text.is_empty()
	_back.disabled = _step == 0
	_next.text = "Entendido" if _step == _steps.size() - 1 else "Siguiente"
	_next.grab_focus()
	_update_layout()


func _advance() -> void:
	if _step == _steps.size() - 1:
		completed.emit()
	else:
		_show_step(1)


func _process(_delta: float) -> void:
	_update_layout()


func _update_layout() -> void:
	var canvas_rect: Rect2 = _target_rect.call(_steps[_step].target)
	_spot = (get_global_transform_with_canvas().affine_inverse() * canvas_rect).grow(6.0)
	var right := size.x - _spot.end.x - GAP - EDGE
	var beside := right >= 300.0
	var width := minf(430.0, right if beside else size.x - 2.0 * EDGE)
	_body.custom_minimum_size.x = maxf(1.0, width - 40.0)
	_note.custom_minimum_size.x = _body.custom_minimum_size.x
	_panel.size = Vector2(width, _panel.get_combined_minimum_size().y)
	if beside:
		_panel.position = Vector2(_spot.end.x + GAP,
			clampf(_spot.get_center().y - _panel.size.y * 0.26, EDGE, maxf(EDGE, size.y - _panel.size.y - EDGE)))
	else:
		var below := _spot.end.y + GAP
		var y := below if below + _panel.size.y <= size.y - EDGE else _spot.position.y - GAP - _panel.size.y
		_panel.position = Vector2(EDGE, maxf(EDGE, y))
	queue_redraw()


func _draw() -> void:
	if _spot.size == Vector2.ZERO:
		return
	var shade := Color(0.035, 0.025, 0.065, 0.69)
	draw_rect(Rect2(0, 0, size.x, _spot.position.y), shade)
	draw_rect(Rect2(0, _spot.end.y, size.x, size.y - _spot.end.y), shade)
	draw_rect(Rect2(0, _spot.position.y, _spot.position.x, _spot.size.y), shade)
	draw_rect(Rect2(_spot.end.x, _spot.position.y, size.x - _spot.end.x, _spot.size.y), shade)
	draw_rect(_spot, Color(_accent, 0.15), false, 7.0)
	draw_rect(_spot, _accent, false, 2.0)
	var card := Rect2(_panel.position, _panel.size)
	var tip := _spot.get_center()
	var tail := card.get_center()
	if card.position.x > _spot.end.x:
		tip.x = _spot.end.x + 4.0
		tail = Vector2(card.position.x, clampf(tip.y, card.position.y + 18.0, card.end.y - 18.0))
	else:
		var below := card.position.y > _spot.end.y
		tip.y = _spot.end.y + 4.0 if below else _spot.position.y - 4.0
		tail = Vector2(clampf(tip.x, card.position.x + 20.0, card.end.x - 20.0),
			card.position.y if below else card.end.y)
	var direction := tail.direction_to(tip)
	var wing := direction.orthogonal() * 6.0
	var base := tip - direction * 11.0
	draw_line(tail, base, _accent, 2.0, true)
	draw_colored_polygon(PackedVector2Array([tip, base + wing, base - wing]), _accent)
