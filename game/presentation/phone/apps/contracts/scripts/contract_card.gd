extends PanelContainer
## One contract offer or project with its eight data (UIX-005): client, brief, price,
## deadline, work, expected quality, difficulty and state. Used by the contracts view
## and by the offers inside a Mensajes conversation (#135).
## It shows what it receives and only enables the actions the received state allows;
## it never changes a state, a payment or the work. The nodes are built once and
## updated in place, so a refresh never eats a click or the focus.

## The player pressed "Aceptar" / "Rechazar" on an offer.
signal accept_pressed(id: StringName)
signal reject_pressed(id: StringName)
## The player pressed "Entregar" on a project that is ready.
signal deliver_pressed(id: StringName)
## The player pressed "Cancelar" and confirmed it.
signal cancel_confirmed(id: StringName)

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const OFFER := &"offer"
const CONTRACT := &"contract"
const DASH := "—"

## Text shown for each contract state (CON-016). Unknown states show as received.
const STATE_TEXT: Dictionary[StringName, String] = {
	&"offer": "Oferta", &"negotiation": "En negociación", &"active": "Activo",
	&"ready": "Listo para entregar", &"late": "Atrasado", &"delivered": "Entregado",
	&"cancelled": "Cancelado", &"lost": "Perdido",
}
## Actions each state of a project allows: deliver when ready (CON-018), cancel while
## active, ready or late (CON-022). How a late project is delivered (penalty or
## recovery meeting, CON-020 / CON-021) is not part of this view.
const STATE_ACTIONS: Dictionary[StringName, Array] = {
	&"active": [&"cancel"],
	&"ready": [&"cancel", &"deliver"],
	&"late": [&"cancel"],
}
const STATE_COLORS: Dictionary[StringName, Color] = {
	&"offer": Palette.BRAND_YELLOW, &"negotiation": Palette.BRAND_YELLOW, &"active": Color(0.45, 0.72, 1.0),
	&"ready": Palette.BUTTON, &"late": Color(1.0, 0.45, 0.42),
}
const FINISHED_COLOR := Color(0.6, 0.57, 0.68)

var _entry: Dictionary = {}
var _kind: StringName = OFFER
var _confirming: bool = false

var _client: Label
var _state_label: Label
var _state_box: StyleBoxFlat
var _summary: Label
var _payment: Label
var _near_chip: PanelContainer
var _policy_chip: PanelContainer
var _fields: Dictionary[StringName, Label] = {}
var _actions_row: HBoxContainer
var _confirm_box: VBoxContainer
var _accept: Button
var _reject: Button
var _deliver: Button
var _cancel: Button
var _keep: Button
var _confirm: Button


## Shows [param entry]: {id, client, summary, payment, deadline, work_required,
## expected_quality, difficulty, pending} and, for projects, {work_done, state, near}.
## [param kind] is [constant OFFER] or [constant CONTRACT] and cannot change later.
func show_entry(kind: StringName, entry: Dictionary, currency_suffix: String) -> void:
	if _client == null:
		_kind = kind
		_build()
	_entry = entry.duplicate()
	_client.text = entry["client"]
	_summary.text = entry["summary"]
	_payment.text = "Pago %s%s" % [thousands(entry["payment"]), currency_suffix]
	_fields[&"deadline"].text = "Entrega: %s" % entry["deadline"]
	_fields[&"work"].text = "Trabajo: %s" % _work_text()
	_fields[&"quality"].text = "Calidad esperada: %s" % _number(&"expected_quality")
	_fields[&"difficulty"].text = "Dificultad: %s" % _number(&"difficulty")
	var state: StringName = get_state()
	_state_label.text = STATE_TEXT.get(state, String(state))
	_state_box.bg_color = STATE_COLORS.get(state, FINISHED_COLOR)
	_near_chip.visible = entry.get("near", false)
	_policy_chip.visible = _kind == OFFER and entry.get("policy_match", false)
	if not _allows(&"cancel"):
		_confirming = false
	_refresh_actions()


func get_id() -> StringName:
	return _entry.get("id", &"")


func get_kind() -> StringName:
	return _kind


## The state received; offers are always `&"offer"`.
func get_state() -> StringName:
	return OFFER if _kind == OFFER else _entry.get("state", &"")


func is_confirming() -> bool:
	return _confirming


## Closes the "cancel this project?" question without cancelling anything.
func dismiss_confirmation() -> void:
	if not _confirming:
		return
	_confirming = false
	_refresh_actions()
	if _cancel.is_visible_in_tree() and not _cancel.disabled:
		_cancel.grab_focus()


## First button that can be pressed now, or null.
func get_first_button() -> Button:
	for button in [_accept, _deliver, _keep, _cancel, _reject]:
		if button != null and button.is_visible_in_tree() and not button.disabled:
			return button
	return null


## Whole number with the Spanish thousands separator.
static func thousands(value: int) -> String:
	var digits: String = str(absi(value))
	var out: String = ""
	while digits.length() > 3:
		out = "." + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	return ("-" if value < 0 else "") + digits + out


# --- State -----------------------------------------------------------------------

func _allows(action: StringName) -> bool:
	if _entry.is_empty() or _pending() != &"":
		return false
	if _kind == OFFER:
		return action == &"accept" or action == &"reject"
	return STATE_ACTIONS.get(get_state(), []).has(action)


## The request already sent, `&""` if none. Offers keep a plain bool.
func _pending() -> StringName:
	var value: Variant = _entry.get("pending", &"")
	if value is bool:
		return &"sent" if value else &""
	return value


func _refresh_actions() -> void:
	var pending: StringName = _pending()
	if _kind == OFFER:
		_accept.disabled = not _allows(&"accept")
		_reject.disabled = not _allows(&"reject")
		_accept.text = "Enviando…" if pending != &"" else "Aceptar"
		_reject.text = "Espera" if pending != &"" else "Rechazar"
		return
	_deliver.disabled = not _allows(&"deliver")
	_cancel.disabled = not _allows(&"cancel")
	_deliver.text = "Enviando…" if pending == &"deliver" else ("Espera" if pending != &"" else "Entregar")
	_cancel.text = "Enviando…" if pending == &"cancel" else ("Espera" if pending != &"" else "Cancelar")
	_confirm_box.visible = _confirming
	_actions_row.visible = not _confirming and STATE_ACTIONS.has(get_state())


func _on_cancel() -> void:
	if not _allows(&"cancel"):
		return
	_confirming = true
	_refresh_actions()
	if _keep.is_visible_in_tree():
		_keep.grab_focus()   # the safe answer


func _on_confirm() -> void:
	if not _confirming or not _allows(&"cancel"):
		return
	_confirming = false
	_refresh_actions()
	if _cancel.is_visible_in_tree():
		_cancel.grab_focus()
	cancel_confirmed.emit(get_id())


func _press(action: StringName, which: Signal) -> void:
	if _allows(action):
		which.emit(get_id())


func _work_text() -> String:
	var required: int = _entry.get("work_required", -1)
	if required < 0:
		return DASH
	var done: int = _entry.get("work_done", -1)
	if _kind == CONTRACT and done >= 0:
		return "%s / %s uds." % [thousands(done), thousands(required)]
	return "%s uds." % thousands(required)


## A value as received; negative means it did not arrive.
func _number(key: StringName) -> String:
	var value: int = _entry.get(String(key), -1)
	return str(value) if value >= 0 else DASH


# --- View --------------------------------------------------------------------------

func _build() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := _box(Color(0.106, 0.106, 0.141, 0.97), 4, Palette.BRAND_YELLOW if _kind == OFFER else Color(0.45, 0.72, 1.0), 20, 14, 16)
	style.shadow_color = Color(0, 0, 0, 0.4)
	style.shadow_size = 8
	style.shadow_offset = Vector2(0, 4)
	add_theme_stylebox_override(&"panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	add_child(box)

	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 8)
	box.add_child(top)
	var kicker := _label("OFERTA DE CONTRATO" if _kind == OFFER else "PROYECTO", 16, Palette.BRAND_YELLOW if _kind == OFFER else Color(0.45, 0.72, 1.0), true)
	kicker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kicker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(kicker)
	var state_pill := PanelContainer.new()
	state_pill.name = "State"
	state_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_state_box = _box(Palette.BRAND_YELLOW, 2, Palette.OUTLINE, 12, 1, 10)
	state_pill.add_theme_stylebox_override(&"panel", _state_box)
	_state_label = _label("", 16, Palette.OUTLINE, true)
	state_pill.add_child(_state_label)
	top.add_child(state_pill)

	_client = _wrapped("", 21, Palette.TEXT, true)
	box.add_child(_client)
	_summary = _wrapped("", 19, Palette.TEXT, false)
	box.add_child(_summary)

	var chips := HFlowContainer.new()   # chips wrap instead of widening the card
	chips.add_theme_constant_override(&"h_separation", 8)
	chips.add_theme_constant_override(&"v_separation", 6)
	box.add_child(chips)
	_payment = _label("", 17, Palette.OUTLINE, true)
	chips.add_child(_chip(_payment, Palette.BUTTON, &"coin"))
	var near_label := _label("Vence pronto", 17, Palette.OUTLINE, true)
	_near_chip = _chip(near_label, Color(1.0, 0.62, 0.25), &"clock")
	_near_chip.name = "NearDeadline"
	_near_chip.hide()
	chips.add_child(_near_chip)
	# Enterprise (#203): the domain says the active policies would take this offer.
	var policy_label := _label("Tus políticas la aceptarían", 17, Palette.OUTLINE, true)
	_policy_chip = _chip(policy_label, Color(0.45, 0.72, 1.0), &"policy")
	_policy_chip.name = "PolicyMatch"
	_policy_chip.hide()
	chips.add_child(_policy_chip)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 12)
	grid.add_theme_constant_override(&"v_separation", 4)
	box.add_child(grid)
	for field in [&"deadline", &"work", &"quality", &"difficulty"]:
		var label := _wrapped("", 17, Palette.TEXT_MUTED, true)
		label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		grid.add_child(label)
		_fields[field] = label

	_actions_row = HBoxContainer.new()
	_actions_row.name = "Actions"
	_actions_row.add_theme_constant_override(&"separation", 10)
	box.add_child(_actions_row)
	if _kind == OFFER:
		_reject = _button("Reject", "Rechazar", true, _actions_row)
		_accept = _button("Accept", "Aceptar", false, _actions_row)
		_reject.pressed.connect(func() -> void: _press(&"reject", reject_pressed))
		_accept.pressed.connect(func() -> void: _press(&"accept", accept_pressed))
		return
	_cancel = _button("Cancel", "Cancelar", true, _actions_row)
	_deliver = _button("Deliver", "Entregar", false, _actions_row)
	_cancel.pressed.connect(_on_cancel)
	_deliver.pressed.connect(func() -> void: _press(&"deliver", deliver_pressed))
	_confirm_box = VBoxContainer.new()
	_confirm_box.name = "ConfirmRow"
	_confirm_box.add_theme_constant_override(&"separation", 8)
	_confirm_box.hide()
	box.add_child(_confirm_box)
	_confirm_box.add_child(_wrapped("¿Seguro que quieres cancelar este proyecto?", 18, Palette.BRAND_YELLOW, true))
	var answers := HBoxContainer.new()
	answers.add_theme_constant_override(&"separation", 10)
	_confirm_box.add_child(answers)
	_confirm = _button("ConfirmCancel", "Sí, cancelar", true, answers)
	_keep = _button("KeepContract", "No, seguir", false, answers)
	_confirm.pressed.connect(_on_confirm)
	_keep.pressed.connect(dismiss_confirmation)


func _button(node_name: String, text: String, danger: bool, parent: Control) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = Vector2(0, 54)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	button.add_theme_font_size_override(&"font_size", 24)
	if danger:
		button.add_theme_stylebox_override(&"normal", _box(Color(0.24, 0.2, 0.3), 3, Palette.OUTLINE, 14))
		button.add_theme_stylebox_override(&"hover", _box(Color(0.42, 0.2, 0.26), 3, Palette.STRESS_CRITICAL, 14))
		button.add_theme_stylebox_override(&"pressed", _box(Color(0.3, 0.14, 0.18), 3, Palette.STRESS_CRITICAL, 14))
		button.add_theme_stylebox_override(&"disabled", _box(Color(0.2, 0.18, 0.25, 0.6), 3, Palette.OUTLINE, 14))
		button.add_theme_stylebox_override(&"focus", _box(Color(0, 0, 0, 0), 4, Palette.BRAND_YELLOW, 14))
	parent.add_child(button)
	return button


func _label(text: String, font_size: int, color: Color, bold: bool) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"BoldLabel" if bold else &""
	label.add_theme_font_size_override(&"font_size", font_size)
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


func _chip(label: Label, bg: Color, icon: StringName) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override(&"panel", _box(bg, 2, Palette.OUTLINE, 12, 2, 10))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	chip.add_child(row)
	var glyph := Control.new()
	glyph.custom_minimum_size = Vector2(20, 20)
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.draw.connect(_draw_icon.bind(glyph, icon))
	row.add_child(glyph)
	row.add_child(label)
	return chip


func _draw_icon(glyph: Control, icon: StringName) -> void:
	var c: Vector2 = glyph.size * 0.5
	if icon == &"coin":
		glyph.draw_circle(c, 9.0, Palette.OUTLINE, true, -1.0, true)
		glyph.draw_circle(c, 7.0, Palette.BRAND_YELLOW, true, -1.0, true)
		glyph.draw_rect(Rect2(c + Vector2(-1.5, -4), Vector2(3, 8)), Palette.OUTLINE)
	elif icon == &"policy":   # a check inside a gear-like badge
		glyph.draw_circle(c, 9.0, Palette.OUTLINE, true, -1.0, true)
		glyph.draw_polyline(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(-1, 4), c + Vector2(5, -4)]), Color.WHITE, 2.6, true)
	else:
		glyph.draw_arc(c, 8.0, 0, TAU, 24, Palette.OUTLINE, 2.5, true)
		glyph.draw_line(c, c + Vector2(0, -5), Palette.OUTLINE, 2.5)
		glyph.draw_line(c, c + Vector2(4, 2), Palette.OUTLINE, 2.5)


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
