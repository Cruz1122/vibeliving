extends PanelContainer
## A client's change request for one active project (CON-015, OQ-12, #189), shown inside
## the client's conversation in Crews. It shows what it receives: the project, the
## client's words and the terms the domain sends for each answer. "Aceptar",
## "Negociar" and "Rechazar" only emit; the answers stay disabled, with no "Enviando…"
## (comment of 2/12), until the domain answers with a new state. It never applies the
## terms. The nodes are built once and updated in place, so a refresh never eats a click
## or the focus. Look: shared palette of 2/12 (panel border, muted chips, light text).

## The player pressed "Aceptar", "Negociar" or "Rechazar".
signal accept_pressed(id: StringName)
signal negotiate_pressed(id: StringName)
signal reject_pressed(id: StringName)

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const FontSizes = preload("res://game/presentation/theme/scripts/font_sizes.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
## Text of each state. Unknown states are shown as received, with no actions.
const STATE_TEXT: Dictionary[StringName, String] = {
	&"pending": "Por responder", &"negotiating": "En negociación",
	&"accepted": "Aceptado", &"rejected": "Rechazado",
}
const STATE_COLORS: Dictionary[StringName, Color] = {
	&"pending": Palette.PANEL_BORDER, &"negotiating": Palette.PANEL_BORDER,
	&"accepted": Palette.BUTTON, &"rejected": Palette.PANEL,
}
## What each finished state means, in one line under the card.
const STATE_NOTE: Dictionary[StringName, String] = {
	&"negotiating": "Se negocia en una reunión. El resultado llega después.",
	&"accepted": "El cambio quedó en este proyecto.",
	&"rejected": "Las condiciones del proyecto siguen iguales.",
}
const ACCENT := Palette.TEXT_MUTED
const OTHER_STATE_COLOR := Palette.PANEL
const FOCUS_BORDER := 2

var _entry: Dictionary = {}
var _project: Label
var _body: Label
var _state_label: Label
var _state_box: StyleBoxFlat
var _terms: Dictionary[StringName, Label] = {}
var _note: Label
var _actions: VBoxContainer
var _accept: Button
var _negotiate: Button
var _reject: Button


## Shows [param entry]: {id, client, project, body, work_percent, price_percent,
## esteem_cost, state, pending (`&""`, `&"accept"`, `&"negotiate"` or `&"reject"`)}.
## A negative term did not arrive and its line is hidden.
func show_entry(entry: Dictionary) -> void:
	if _project == null:
		_build()
	_entry = entry.duplicate()
	_project.text = "Proyecto: %s" % entry.get("project", "—")
	_body.text = entry.get("body", "—")
	var state: StringName = get_state()
	_state_label.text = STATE_TEXT.get(state, String(state))
	_state_box.bg_color = STATE_COLORS.get(state, OTHER_STATE_COLOR)
	_set_term(&"work", entry.get("work_percent", -1), "Aceptar: +%d %% de trabajo en este proyecto.")
	_set_term(&"price", entry.get("price_percent", -1), "Negociar: una reunión; si la ganas, +%d %% de precio.")
	_set_term(&"esteem", entry.get("esteem_cost", -1), "Rechazar: todo sigue igual y la estima del cliente baja %d.")
	_note.text = STATE_NOTE.get(state, "")
	_note.visible = not _note.text.is_empty()
	_refresh_actions()


func get_id() -> StringName:
	return _entry.get("id", &"")


func get_state() -> StringName:
	return _entry.get("state", &"")


## Whether the answers can be pressed now: a pending request with nothing sent yet.
func can_answer() -> bool:
	return get_state() == &"pending" and _entry.get("pending", &"") == &""


## First button that can be pressed now, or null.
func get_first_button() -> Button:
	for button: Button in [_accept, _negotiate, _reject]:
		if button.is_visible_in_tree() and not button.disabled:
			return button
	return null


func _set_term(key: StringName, value: int, text: String) -> void:
	_terms[key].visible = value >= 0
	_terms[key].text = text % value if value >= 0 else ""


func _refresh_actions() -> void:
	var pending: StringName = _entry.get("pending", &"")
	_actions.visible = get_state() == &"pending"
	var open: bool = can_answer()
	for pair in [[_accept, &"accept", "Aceptar"], [_negotiate, &"negotiate", "Negociar"], [_reject, &"reject", "Rechazar"]]:
		var button: Button = pair[0]
		button.disabled = not open
		button.text = pair[2]   # no waiting text (comment of 2/12): disabled until the answer


func _press(which: Signal) -> void:
	if can_answer():
		which.emit(get_id())


# --- View --------------------------------------------------------------------------

func _build() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := _box(Color(Palette.PANEL, 0.97), UiTokens.BORDER, Palette.PANEL_BORDER, UiTokens.RADIUS_L, UiTokens.SPACE_4, UiTokens.SPACE_4)
	style.shadow_color = Color(0, 0, 0, 0.2)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0, 2)
	add_theme_stylebox_override(&"panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	add_child(box)

	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	box.add_child(top)
	var icon := Control.new()
	icon.name = "Icon"
	icon.custom_minimum_size = Vector2(26, 26)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(_draw_icon.bind(icon))
	top.add_child(icon)
	var kicker := _label("CAMBIO DE ALCANCE", UiTokens.CAPTION, ACCENT, true)
	kicker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kicker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(kicker)
	var state_pill := PanelContainer.new()
	state_pill.name = "State"
	state_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_state_box = _box(Palette.PANEL_BORDER, UiTokens.BORDER_THIN, Palette.PANEL_BORDER, UiTokens.RADIUS_S, UiTokens.SPACE_1, UiTokens.SPACE_2)
	state_pill.add_theme_stylebox_override(&"panel", _state_box)
	_state_label = _label("", UiTokens.CAPTION, Palette.TEXT, true)
	state_pill.add_child(_state_label)
	top.add_child(state_pill)

	_project = _wrapped("", UiTokens.CAPTION, Palette.TEXT_MUTED, true)
	_project.name = "Project"
	box.add_child(_project)
	_body = _wrapped("", UiTokens.BODY, Palette.TEXT, false)
	_body.name = "Body"
	box.add_child(_body)
	var terms := VBoxContainer.new()
	terms.name = "Terms"
	terms.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	box.add_child(terms)
	for key in [&"work", &"price", &"esteem"]:
		var line := _wrapped("", UiTokens.CAPTION, Palette.TEXT_MUTED, false)
		line.name = "Term_%s" % key
		terms.add_child(line)
		_terms[key] = line
	_note = _wrapped("", UiTokens.CAPTION, Palette.TEXT, true)
	_note.name = "Note"
	box.add_child(_note)

	_actions = VBoxContainer.new()   # one answer per line: three never fit side by side
	_actions.name = "Actions"
	_actions.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	box.add_child(_actions)
	_accept = _button("Accept", "Aceptar", false)
	_negotiate = _button("Negotiate", "Negociar", false)
	_reject = _button("Reject", "Rechazar", true)
	_reject.pressed.connect(_press.bind(reject_pressed))
	_negotiate.pressed.connect(_press.bind(negotiate_pressed))
	_accept.pressed.connect(_press.bind(accept_pressed))


func _button(node_name: String, text: String, danger: bool) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = Vector2(0, UiTokens.SPACE_6 + UiTokens.SPACE_5)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	button.add_theme_font_size_override(&"font_size", UiTokens.BODY)
	if danger:   # quiet secondary button: the text says what it does, no red
		button.add_theme_stylebox_override(&"normal", _box(Palette.PANEL_BORDER, UiTokens.BORDER_THIN, Palette.PANEL_BORDER, UiTokens.RADIUS_L, UiTokens.SPACE_2, UiTokens.SPACE_2))
		button.add_theme_stylebox_override(&"hover", _box(Palette.PANEL_BORDER.lightened(0.12), UiTokens.BORDER_THIN, Palette.TEXT_MUTED, UiTokens.RADIUS_L, UiTokens.SPACE_2, UiTokens.SPACE_2))
		button.add_theme_stylebox_override(&"pressed", _box(Palette.PANEL_BORDER.darkened(0.15), UiTokens.BORDER_THIN, Palette.TEXT_MUTED, UiTokens.RADIUS_L, UiTokens.SPACE_2, UiTokens.SPACE_2))
		button.add_theme_stylebox_override(&"disabled", _box(Color(Palette.PANEL_BORDER, 0.5), UiTokens.BORDER_THIN, Palette.PANEL_BORDER, UiTokens.RADIUS_L, UiTokens.SPACE_2, UiTokens.SPACE_2))
	button.add_theme_stylebox_override(&"focus", _box(Color(0, 0, 0, 0), FOCUS_BORDER, Palette.TEXT_MUTED, UiTokens.RADIUS_L, UiTokens.SPACE_2, UiTokens.SPACE_2))
	_actions.add_child(button)
	return button


## A sheet with a "+" badge: more work on the same project.
func _draw_icon(icon: Control) -> void:
	icon.draw_style_box(_box(Color(0, 0, 0, 0), UiTokens.BORDER, ACCENT, UiTokens.RADIUS_S, 0, 0), Rect2(2, 1, 17, 22))
	for i in 3:
		icon.draw_line(Vector2(6, 7 + i * 5), Vector2(15, 7 + i * 5), ACCENT, 2.0)
	icon.draw_circle(Vector2(19, 19), 6.5, Palette.PANEL, true, -1.0, true)
	icon.draw_arc(Vector2(19, 19), 6.0, 0, TAU, 20, ACCENT, 2.0, true)
	icon.draw_line(Vector2(16, 19), Vector2(22, 19), ACCENT, 2.0)
	icon.draw_line(Vector2(19, 16), Vector2(19, 22), ACCENT, 2.0)


func _label(text: String, font_size: int, color: Color, bold: bool) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"BoldLabel" if bold else &""
	label.add_theme_font_size_override(&"font_size", FontSizes.bold(font_size) if bold else font_size)
	label.add_theme_color_override(&"font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = text
	return label


## A label that never widens the card: it wraps, also inside a long word.
func _wrapped(text: String, font_size: int, color: Color, bold: bool) -> Label:
	var label := _label(text, font_size, color, bold)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _box(bg: Color, border: int, border_color: Color, radius: int, pad_v: int = 8, pad_h: int = 14) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border_color
	box.set_border_width_all(border)
	box.set_corner_radius_all(radius)
	box.content_margin_top = pad_v
	box.content_margin_bottom = pad_v
	box.content_margin_left = pad_h
	box.content_margin_right = pad_h
	box.anti_aliasing = true
	return box
