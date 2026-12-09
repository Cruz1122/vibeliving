extends PanelContainer
## One daily meeting in Crews (#203, ASE-023, ASE-024): its project, when it opens and
## when it expires, its state in text and, while pending, the actions Atender, Saltar
## and (only when the host allows it) Delegar. It only emits the request and waits.

signal attend_pressed(id: StringName)
signal skip_pressed(id: StringName)
signal delegate_pressed(id: StringName)

const Style = preload("res://game/presentation/phone/apps/team/scripts/team_style.gd")
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")

var _entry: Dictionary = {}
var _can_delegate: bool = false

var _state_label: Label
var _state_box: StyleBoxFlat
var _project: Label
var _times: Label
var _actions: HBoxContainer
var _attend: Button
var _skip: Button
var _delegate: Button


## [param entry]: {id, project_label, opens, due, state, pending (&"", &"attend",
## &"skip", &"delegate")}. [param can_delegate]: Enterprise with a coordinator.
func show_entry(entry: Dictionary, can_delegate: bool) -> void:
	if _project == null:
		_build()
	_entry = entry.duplicate()
	_can_delegate = can_delegate
	var state: StringName = entry.get("state", &"")
	_state_label.text = Style.text_or_dash(Style.MEETING_STATE_TEXT, state)
	_state_box.bg_color = Style.MEETING_STATE_COLORS.get(state, Style.LOCKED)
	_project.text = "Proyecto: %s" % entry.get("project_label", Style.DASH)
	_times.text = "Abre %s · Vence %s" % [entry.get("opens", Style.DASH), entry.get("due", Style.DASH)]
	var pending: StringName = entry.get("pending", &"")
	_actions.visible = state == &"pending"
	_delegate.visible = can_delegate
	for pair in [[_attend, &"attend", "Atender"], [_skip, &"skip", "Saltar"], [_delegate, &"delegate", "Delegar"]]:
		var button: Button = pair[0]
		button.disabled = pending != &""
		button.text = "Enviando…" if pending == pair[1] else ("Espera" if pending != &"" else pair[2])


func get_id() -> StringName:
	return _entry.get("id", &"")


func handle_back() -> bool:
	return false


func get_first_button() -> Button:
	for button in [_attend, _skip, _delegate]:
		if button != null and button.is_visible_in_tree() and not button.disabled:
			return button
	return null


func _press(button: Button, which: Signal) -> void:
	if button.is_visible_in_tree() and not button.disabled and _entry.get("state", &"") == &"pending":
		which.emit(get_id())


func _build() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := Style.box(Style.CARD, UiTokens.BORDER, Palette.OUTLINE, UiTokens.RADIUS_L, UiTokens.SPACE_3, UiTokens.SPACE_4)
	style.border_width_left = 9   # calendar-like stripe
	style.border_color = Palette.OUTLINE
	add_theme_stylebox_override(&"panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	column.add_child(top)
	var kicker := Style.label("REUNIÓN DIARIA", 16, Style.ACCENT, true)
	kicker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kicker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(kicker)
	var pill := PanelContainer.new()
	pill.name = "State"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_state_box = Style.box(Style.LOCKED, UiTokens.BORDER_THIN, Palette.OUTLINE, UiTokens.RADIUS_S, UiTokens.SPACE_1, UiTokens.SPACE_2)
	pill.add_theme_stylebox_override(&"panel", _state_box)
	_state_label = Style.label("", 15, Palette.OUTLINE, true)
	pill.add_child(_state_label)
	top.add_child(pill)
	_project = Style.wrapped("", 19, Style.INK, true)
	column.add_child(_project)
	var time_row := HBoxContainer.new()
	time_row.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	column.add_child(time_row)
	var clock := Control.new()
	clock.custom_minimum_size = Vector2(20, 20)
	clock.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock.draw.connect(func() -> void:
		var c: Vector2 = clock.size * 0.5 + Vector2(0, 2)
		clock.draw_arc(c, 8.0, 0, TAU, 24, Style.INK, 2.4, true)
		clock.draw_line(c, c + Vector2(0, -5), Style.INK, 2.4)
		clock.draw_line(c, c + Vector2(4, 2), Style.INK, 2.4))
	time_row.add_child(clock)
	_times = Style.wrapped("", 17, Style.MUTED, true)
	time_row.add_child(_times)
	_actions = HBoxContainer.new()
	_actions.name = "Actions"
	_actions.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	column.add_child(_actions)
	_attend = Style.button("Attend", "Atender", &"primary", _actions)
	_skip = Style.button("Skip", "Saltar", &"plain", _actions)
	_delegate = Style.button("Delegate", "Delegar", &"plain", _actions)
	for button in [_attend, _skip, _delegate]:
		button.add_theme_font_size_override(&"font_size", UiTokens.CAPTION)
	_attend.pressed.connect(func() -> void: _press(_attend, attend_pressed))
	_skip.pressed.connect(func() -> void: _press(_skip, skip_pressed))
	_delegate.pressed.connect(func() -> void: _press(_delegate, delegate_pressed))
