extends PanelContainer
## One Enterprise policy in the team view (#203, AUT-002): name, what it filters, the
## value the domain has ("Fijado: …"), a stepper to prepare a new value, "Fijar" and the
## switch that turns it on or off. The stepper is presentation only; nothing changes
## until the domain answers with set_policy. Before Enterprise the whole card is locked.

signal value_chosen(id: StringName, value: int)
signal toggle_chosen(id: StringName, enabled: bool)

const Style = preload("res://game/presentation/phone/apps/team/scripts/team_style.gd")
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")

## Opacity of the stepper and buttons while the section is locked (presentation only).
const LOCKED_ALPHA := 0.45

var _entry: Dictionary = {}
var _context: Dictionary = {}
var _draft: int = 0
var _draft_from: int = -1   # the received value the draft started from
var _has_draft: bool = false

var _title: Label
var _state_label: Label
var _state_box: StyleBoxFlat
var _check: Control
var _lock: Control
var _controls: VBoxContainer
var _help: Label
var _fixed: Label
var _value: Label
var _minus: Button
var _plus: Button
var _set: Button
var _toggle: Button


## [param entry]: {id, value, known, enabled, pending (&"", &"value", &"toggle"), min,
## max, step}. [param context]: {locked, currency_suffix}.
func show_entry(entry: Dictionary, context: Dictionary) -> void:
	if _title == null:
		_build()
	var was_pending: StringName = _entry.get("pending", &"")
	_entry = entry.duplicate()
	_context = context
	var id: StringName = entry.get("id", &"")
	_title.text = Style.POLICY_TEXT.get(id, String(id))
	_help.text = Style.POLICY_HELP.get(id, "")
	var value: int = entry.get("value", -1) if entry.get("known", false) else -1
	_fixed.text = "Fijado: %s" % Style.policy_value(id, value, context.get("currency_suffix", ""))
	# A new value from the domain, or its answer to "Fijar", resets the stepper to it.
	if not _has_draft or value != _draft_from or (was_pending == &"value" and entry.get("pending", &"") == &""):
		_draft = clampi(value if value >= 0 else entry.get("min", 0), entry.get("min", 0), entry.get("max", 0))
	_draft_from = value
	_has_draft = true
	_refresh()


func get_id() -> StringName:
	return _entry.get("id", &"")


## Nothing to close inside a policy card.
func handle_back() -> bool:
	return false


func get_first_button() -> Button:
	for button in [_toggle, _plus, _minus]:
		if button != null and button.is_visible_in_tree() and not button.disabled:
			return button
	return null


func _refresh() -> void:
	var id: StringName = get_id()
	var locked: bool = _context.get("locked", true)
	var pending: StringName = _entry.get("pending", &"")
	# Locked before Enterprise: the badge says so with a padlock, not "Activa" /
	# "Inactiva", and the stepper and buttons fade out on top of their disabled look.
	var enabled: bool = _entry.get("enabled", false)
	_state_label.text = "Bloqueada" if locked else ("Activa" if enabled else "Inactiva")
	_state_box.bg_color = Style.LOCKED if locked or not enabled else Palette.BUTTON
	_check.visible = enabled and not locked
	_lock.visible = locked
	_controls.modulate.a = LOCKED_ALPHA if locked else 1.0
	var busy: bool = locked or pending != &""
	var received: int = _entry.get("value", -1) if _entry.get("known", false) else -1
	var label: String = Style.policy_value(id, _draft, _context.get("currency_suffix", ""))
	_value.text = label.left(1).to_upper() + label.substr(1)
	_minus.disabled = busy or _draft <= _entry.get("min", 0)
	_plus.disabled = busy or _draft >= _entry.get("max", 0)
	_set.disabled = busy or _draft == received
	_set.text = "Enviando…" if pending == &"value" else "Fijar"
	_toggle.disabled = busy
	_toggle.text = "Enviando…" if pending == &"toggle" else ("Desactivar" if enabled else "Activar")


func _step(direction: int) -> void:
	if _context.get("locked", true) or _entry.get("pending", &"") != &"":
		return
	_draft = clampi(_draft + direction * maxi(1, _entry.get("step", 1)), _entry.get("min", 0), _entry.get("max", 0))
	_refresh()


func _on_set() -> void:
	if not _set.disabled:
		value_chosen.emit(get_id(), _draft)


func _on_toggle() -> void:
	if not _toggle.disabled:
		toggle_chosen.emit(get_id(), not _entry.get("enabled", false))


func _build() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_stylebox_override(&"panel", Style.box(Style.CARD, UiTokens.BORDER, Palette.OUTLINE, UiTokens.RADIUS_L, UiTokens.SPACE_3, UiTokens.SPACE_4))
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	column.add_child(top)
	_title = Style.wrapped("", 20, Style.INK, true)
	top.add_child(_title)
	var pill := PanelContainer.new()
	pill.name = "State"
	pill.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_state_box = Style.box(Style.LOCKED, UiTokens.BORDER_THIN, Palette.OUTLINE, UiTokens.RADIUS_S, UiTokens.SPACE_1, UiTokens.SPACE_2)
	pill.add_theme_stylebox_override(&"panel", _state_box)
	top.add_child(pill)
	var pill_row := HBoxContainer.new()
	pill_row.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	pill.add_child(pill_row)
	_check = Style.check_icon(Palette.OUTLINE)
	pill_row.add_child(_check)
	_lock = Style.lock_icon(Palette.OUTLINE)
	_lock.hide()
	pill_row.add_child(_lock)
	_state_label = Style.label("", 15, Palette.OUTLINE, true)
	pill_row.add_child(_state_label)
	_help = Style.wrapped("", 16, Style.MUTED, false)
	column.add_child(_help)
	_fixed = Style.wrapped("", 17, Style.INK, true)
	_fixed.name = "Fixed"
	column.add_child(_fixed)
	_controls = VBoxContainer.new()   # stepper + actions, faded as a whole while locked
	_controls.name = "Controls"
	_controls.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	column.add_child(_controls)
	var stepper := HBoxContainer.new()
	stepper.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	_controls.add_child(stepper)
	_minus = Style.button("Minus", "−", &"plain", stepper)
	_minus.custom_minimum_size = Vector2(52, 48)
	_minus.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_minus.tooltip_text = "Bajar"
	_value = Style.label("", 19, Style.INK, true)
	_value.name = "Value"
	_value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	stepper.add_child(_value)
	_plus = Style.button("Plus", "+", &"plain", stepper)
	_plus.custom_minimum_size = Vector2(52, 48)
	_plus.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_plus.tooltip_text = "Subir"
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	_controls.add_child(actions)
	_set = Style.button("SetValue", "Fijar", &"primary", actions)
	_toggle = Style.button("Toggle", "Activar", &"plain", actions)
	_minus.pressed.connect(_step.bind(-1))
	_plus.pressed.connect(_step.bind(1))
	_set.pressed.connect(_on_set)
	_toggle.pressed.connect(_on_toggle)
