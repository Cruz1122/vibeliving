extends PanelContainer
## One contract offer or project with its eight data (UIX-005): client, brief, price,
## deadline, work, expected quality, difficulty and state. Used by the contracts view
## and by the offers inside a Mensajes conversation (#135).
## It shows what it receives and only enables the actions the received state allows;
## it never changes a state, a payment or the work. The nodes are built once and
## updated in place, so a refresh never eats a click or the focus.
## Look: shared palette of 2/12 (brand purple panel, one action green, thin borders,
## light text; states and warnings are told by their text, not by yellow, blue or red).

## The player pressed "Aceptar" / "Rechazar" on an offer.
signal accept_pressed(id: StringName)
signal reject_pressed(id: StringName)
## The player pressed "Entregar" on a project that is ready.
signal deliver_pressed(id: StringName)
## The player pressed "Pedir recuperación" on a late project with its work done.
signal recover_pressed(id: StringName)
## The player pressed "Cancelar" and confirmed it.
signal cancel_confirmed(id: StringName)

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const FontSizes = preload("res://game/presentation/theme/scripts/font_sizes.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const OFFER := &"offer"
const CONTRACT := &"contract"
const DASH := "—"

## Text shown for each contract state (CON-016). Unknown states show as received.
const STATE_TEXT: Dictionary[StringName, String] = {
	&"offer": "Oferta", &"negotiation": "En negociación", &"active": "Activo",
	&"ready": "Listo para entregar", &"late": "Atrasado", &"delivered": "Entregado",
	&"cancelled": "Cancelado", &"lost": "Perdido",
}
## What the player reads before asking for the recovery meeting (CON-021, OQ-10).
const RECOVERY_RISK_TEXT := "Reunión de recuperación: 5 frases de 5 s. Todas bien: cobras como si hubieras entregado a tiempo. 3 o 4 bien: cobras el precio completo, pero pierdes 8 de confianza. Si falla: pierdes el contrato, no cobras y pierdes 15 de confianza."
## Actions each state of a project allows: deliver when ready (CON-018), cancel while
## negotiating, active, ready or late (CON-022). A late project is delivered with the late penalty
## once the received work is complete (CON-020); until then it can only be cancelled.
const STATE_ACTIONS: Dictionary[StringName, Array] = {
	&"negotiation": [&"cancel"],
	&"active": [&"cancel"],
	&"ready": [&"cancel", &"deliver"],
	&"late": [&"cancel", &"deliver", &"recover"],
}
## Chip behind each state; its text (light) names the state. Ready is the one actionable
## state, so it takes the action green.
const STATE_COLORS: Dictionary[StringName, Color] = {
	&"offer": Palette.PANEL_BORDER, &"negotiation": Palette.PANEL_BORDER, &"active": Palette.PANEL_BORDER,
	&"ready": Palette.BUTTON, &"late": Palette.PANEL_BORDER,
}
const FINISHED_COLOR := Palette.PANEL
## Next step shown under a project in negotiation: its date is the acquisition meeting,
## not the delivery (T-308). Display only; the domain decides what happens.
const NEGOTIATION_NEXT_STEP := "Siguiente: la reunión con el cliente. Si ese día duermes sin hacerla, se pierde."
## Thin light border of the focused button (shared palette of 2/12).
const FOCUS_BORDER := 2

## Set by the Mensajes chat before the first [method show_entry] (comment of 2/12):
## a request that waits keeps the buttons' own text and only disables them, with no
## "Enviando…". The contracts view (#135) leaves it off.
var quiet_pending: bool = false

var _entry: Dictionary = {}
var _kind: StringName = OFFER
var _confirming: bool = false
var _recover_confirming: bool = false

var _client: Label
var _state_label: Label
var _state_box: StyleBoxFlat
var _summary: Label
var _payment: Label
var _near_chip: PanelContainer
var _policy_chip: PanelContainer
var _fields: Dictionary[StringName, Label] = {}
var _next_step: Label
var _actions_row: HBoxContainer
var _confirm_box: VBoxContainer
var _recover_box: VBoxContainer
var _recover_yes: Button
var _recover_no: Button
var _accept: Button
var _reject: Button
var _deliver: Button
var _recover: Button
var _cancel: Button
var _keep: Button
var _confirm: Button


## Shows [param entry]: {id, client, summary, payment, deadline, work_required,
## expected_quality, difficulty, pending} and, for projects, {work_done, state, near}.
## An optional `locked: true` (the tutorial contract) hides Rechazar and Cancelar.
## [param kind] is [constant OFFER] or [constant CONTRACT] and cannot change later.
func show_entry(kind: StringName, entry: Dictionary) -> void:
	if _client == null:
		_kind = kind
		_build()
	_entry = entry.duplicate()
	_client.text = entry["client"]
	_summary.text = entry["summary"]
	_payment.text = "Pago %s" % CurrencyFormat.format(int(entry["payment"]))
	_fields[&"deadline"].text = date_text(entry.get("state", &""), entry["deadline"])
	_fields[&"work"].text = "Trabajo: %s" % _work_text()
	_fields[&"quality"].text = "Calidad esperada: %s" % _number(&"expected_quality")
	_fields[&"difficulty"].text = "Dificultad: %s" % _number(&"difficulty")
	var state: StringName = get_state()
	_state_label.text = STATE_TEXT.get(state, String(state))
	_state_box.bg_color = STATE_COLORS.get(state, FINISHED_COLOR)
	_near_chip.visible = entry.get("near", false)
	_next_step.visible = state == &"negotiation"
	_policy_chip.visible = _kind == OFFER and entry.get("policy_match", false)
	if not _allows(&"cancel"):
		_confirming = false
	if not _allows(&"recover"):
		_recover_confirming = false
	_refresh_actions()


## The date line of an entry: the meeting time while in negotiation, else the delivery.
static func date_text(state: StringName, date: String) -> String:
	return ("Reunión: %s" if state == &"negotiation" else "Entrega: %s") % date


func get_id() -> StringName:
	return _entry.get("id", &"")


func get_kind() -> StringName:
	return _kind


## The state received; offers are always `&"offer"`.
func get_state() -> StringName:
	return OFFER if _kind == OFFER else _entry.get("state", &"")


func is_confirming() -> bool:
	return _confirming or _recover_confirming


## Closes the "cancel this project?" question without cancelling anything.
func dismiss_confirmation() -> void:
	if not _confirming and not _recover_confirming:
		return
	_confirming = false
	_recover_confirming = false
	_refresh_actions()
	if _cancel.is_visible_in_tree() and not _cancel.disabled:
		_cancel.grab_focus()


## First button that can be pressed now, or null.
func get_first_button() -> Button:
	for button in [_accept, _deliver, _recover, _keep, _recover_no, _cancel, _reject]:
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
	if _entry.get("locked", false) and (action == &"reject" or action == &"cancel"):
		return false
	if _kind == OFFER:
		return action == &"accept" or action == &"reject"
	if action == &"deliver" and get_state() == &"late" and not _work_complete():
		return false
	if action == &"recover" and (get_state() != &"late" or not _work_complete()):
		return false
	return STATE_ACTIONS.get(get_state(), []).has(action)


## Work received as done covers the work required. Missing data counts as not done.
func _work_complete() -> bool:
	var required: int = _entry.get("work_required", -1)
	return required >= 0 and int(_entry.get("work_done", -1)) >= required


## The request already sent, `&""` if none. Offers keep a plain bool.
func _pending() -> StringName:
	var value: Variant = _entry.get("pending", &"")
	if value is bool:
		return &"sent" if value else &""
	return value


func _refresh_actions() -> void:
	var pending: StringName = &"" if quiet_pending else _pending()
	if _kind == OFFER:
		_accept.disabled = not _allows(&"accept")
		_reject.disabled = not _allows(&"reject")
		_accept.text = "Enviando…" if pending != &"" else "Aceptar"
		_reject.text = "Espera" if pending != &"" else "Rechazar"
		_reject.visible = not _entry.get("locked", false)
		return
	_deliver.disabled = not _allows(&"deliver")
	_cancel.disabled = not _allows(&"cancel")
	_deliver.text = "Enviando…" if pending == &"deliver" else ("Espera" if pending != &"" else "Entregar")
	_cancel.text = "Enviando…" if pending == &"cancel" else ("Espera" if pending != &"" else "Cancelar")
	_cancel.visible = not _entry.get("locked", false)
	if _recover != null:
		_recover.disabled = not _allows(&"recover")
		_recover.text = "Espera" if pending != &"" else "Pedir recuperación"
		_recover.visible = get_state() == &"late" and not _entry.get("locked", false)
	_confirm_box.visible = _confirming
	_recover_box.visible = _recover_confirming
	_actions_row.visible = not _confirming and not _recover_confirming and STATE_ACTIONS.has(get_state())


func _on_cancel() -> void:
	if not _allows(&"cancel"):
		return
	_confirming = true
	_recover_confirming = false
	_refresh_actions()
	if _keep.is_visible_in_tree():
		_keep.grab_focus()   # the safe answer


## Shows the risk of the recovery meeting first; nothing is asked of the domain
## until the player confirms (CON-021).
func _on_recover() -> void:
	if not _allows(&"recover"):
		return
	_recover_confirming = true
	_confirming = false
	_refresh_actions()
	if _recover_no.is_visible_in_tree():
		_recover_no.grab_focus()   # the safe answer


func _on_recover_confirm() -> void:
	if not _recover_confirming or not _allows(&"recover"):
		return
	_recover_confirming = false
	_refresh_actions()
	recover_pressed.emit(get_id())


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
	var style := _box(Color(Palette.PANEL, 0.97), UiTokens.BORDER, Palette.PANEL_BORDER, UiTokens.RADIUS_L, UiTokens.SPACE_4, UiTokens.SPACE_4)
	style.shadow_color = UiTokens.SHADOW_COLOR
	style.shadow_size = UiTokens.SHADOW_SIZE
	style.shadow_offset = UiTokens.SHADOW_OFFSET
	add_theme_stylebox_override(&"panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	add_child(box)

	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	box.add_child(top)
	var kicker := _label("OFERTA DE CONTRATO" if _kind == OFFER else "PROYECTO", UiTokens.CAPTION, Palette.TEXT_MUTED, true)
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

	_client = _wrapped("", UiTokens.BODY, Palette.TEXT, true)
	box.add_child(_client)
	_summary = _wrapped("", UiTokens.CAPTION, Palette.TEXT, false)
	box.add_child(_summary)

	var chips := HFlowContainer.new()   # chips wrap instead of widening the card
	chips.add_theme_constant_override(&"h_separation", UiTokens.SPACE_2)
	chips.add_theme_constant_override(&"v_separation", UiTokens.SPACE_2)
	box.add_child(chips)
	_payment = _label("", UiTokens.CAPTION, Palette.TEXT, true)
	chips.add_child(_chip(_payment, Palette.PANEL_BORDER, &"coin"))
	var near_label := _label("Vence pronto", UiTokens.CAPTION, Palette.TEXT, true)
	_near_chip = _chip(near_label, Palette.PANEL_BORDER, &"clock")
	_near_chip.name = "NearDeadline"
	_near_chip.hide()
	chips.add_child(_near_chip)
	# Enterprise (#203): the domain says the active policies would take this offer.
	var policy_label := _label("Tus políticas la aceptarían", UiTokens.CAPTION, Palette.TEXT, true)
	_policy_chip = _chip(policy_label, Palette.PANEL_BORDER, &"policy")
	_policy_chip.name = "PolicyMatch"
	_policy_chip.hide()
	chips.add_child(_policy_chip)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", UiTokens.SPACE_3)
	grid.add_theme_constant_override(&"v_separation", UiTokens.SPACE_1)
	box.add_child(grid)
	for field in [&"deadline", &"work", &"quality", &"difficulty"]:
		var label := _wrapped("", UiTokens.CAPTION, Palette.TEXT_MUTED, false)
		label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		grid.add_child(label)
		_fields[field] = label
	_next_step = _wrapped(NEGOTIATION_NEXT_STEP, UiTokens.CAPTION, Palette.TEXT, false)
	_next_step.name = "NextStep"
	_next_step.hide()
	box.add_child(_next_step)

	_actions_row = HBoxContainer.new()
	_actions_row.name = "Actions"
	_actions_row.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	box.add_child(_actions_row)
	if _kind == OFFER:
		_reject = _button("Reject", "Rechazar", true, _actions_row)
		_accept = _button("Accept", "Aceptar", false, _actions_row)
		_reject.pressed.connect(func() -> void: _press(&"reject", reject_pressed))
		_accept.pressed.connect(func() -> void: _press(&"accept", accept_pressed))
		return
	_cancel = _button("Cancel", "Cancelar", true, _actions_row)
	_recover = _button("Recover", "Pedir recuperación", true, _actions_row)
	_deliver = _button("Deliver", "Entregar", false, _actions_row)
	_cancel.pressed.connect(_on_cancel)
	_recover.pressed.connect(_on_recover)
	_deliver.pressed.connect(func() -> void: _press(&"deliver", deliver_pressed))
	_confirm_box = VBoxContainer.new()
	_confirm_box.name = "ConfirmRow"
	_confirm_box.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	_confirm_box.hide()
	box.add_child(_confirm_box)
	_confirm_box.add_child(_wrapped("¿Seguro que quieres cancelar este proyecto?", UiTokens.CAPTION, Palette.TEXT, true))
	var answers := HBoxContainer.new()
	answers.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	_confirm_box.add_child(answers)
	_confirm = _button("ConfirmCancel", "Sí, cancelar", true, answers)
	_keep = _button("KeepContract", "No, seguir", false, answers)
	_confirm.pressed.connect(_on_confirm)
	_keep.pressed.connect(dismiss_confirmation)
	_recover_box = VBoxContainer.new()
	_recover_box.name = "RecoverRow"
	_recover_box.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	_recover_box.hide()
	box.add_child(_recover_box)
	_recover_box.add_child(_wrapped(RECOVERY_RISK_TEXT, UiTokens.CAPTION, Palette.TEXT, true))
	var recover_answers := HBoxContainer.new()
	recover_answers.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	_recover_box.add_child(recover_answers)
	_recover_yes = _button("ConfirmRecover", "Sí, pedirla", false, recover_answers)
	_recover_no = _button("KeepRecover", "No, ahora no", false, recover_answers)
	_recover_yes.pressed.connect(_on_recover_confirm)
	_recover_no.pressed.connect(dismiss_confirmation)


func _button(node_name: String, text: String, danger: bool, parent: Control) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = Vector2(0, UiTokens.SPACE_6 + UiTokens.SPACE_5)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	button.add_theme_font_size_override(&"font_size", UiTokens.BODY)
	if danger:   # quiet secondary button: the text says what it does, no red
		button.add_theme_stylebox_override(&"normal", _box(Palette.PANEL_BORDER, UiTokens.BORDER_THIN, Palette.PANEL_BORDER, UiTokens.RADIUS_L))
		button.add_theme_stylebox_override(&"hover", _box(Palette.PANEL_BORDER.lightened(0.12), UiTokens.BORDER_THIN, Palette.TEXT_MUTED, UiTokens.RADIUS_L))
		button.add_theme_stylebox_override(&"pressed", _box(Palette.PANEL_BORDER.darkened(0.15), UiTokens.BORDER_THIN, Palette.TEXT_MUTED, UiTokens.RADIUS_L))
		button.add_theme_stylebox_override(&"disabled", _box(Color(Palette.PANEL_BORDER, 0.5), UiTokens.BORDER_THIN, Palette.PANEL_BORDER, UiTokens.RADIUS_L))
	button.add_theme_stylebox_override(&"focus", _box(Color(0, 0, 0, 0), FOCUS_BORDER, Palette.TEXT_MUTED, UiTokens.RADIUS_L))
	parent.add_child(button)
	return button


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


func _chip(label: Label, bg: Color, icon: StringName) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override(&"panel", _box(bg, UiTokens.BORDER_THIN, bg, UiTokens.RADIUS_S, UiTokens.SPACE_1, UiTokens.SPACE_2))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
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
	# Light line glyphs on the muted chips (shared palette of 2/12).
	var ink: Color = Palette.TEXT_MUTED
	if icon == &"coin":
		glyph.draw_arc(c, 8.0, 0, TAU, 24, ink, 2.0, true)
		glyph.draw_rect(Rect2(c + Vector2(-1.25, -4), Vector2(2.5, 8)), ink)
	elif icon == &"policy":   # a check inside a round badge
		glyph.draw_arc(c, 8.0, 0, TAU, 24, ink, 2.0, true)
		glyph.draw_polyline(PackedVector2Array([c + Vector2(-4, 0), c + Vector2(-1, 3), c + Vector2(4, -3)]), ink, 2.2, true)
	else:
		glyph.draw_arc(c, 8.0, 0, TAU, 24, ink, 2.0, true)
		glyph.draw_line(c, c + Vector2(0, -5), ink, 2.0)
		glyph.draw_line(c, c + Vector2(4, 2), ink, 2.0)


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
