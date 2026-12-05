extends PanelContainer
## One work station in the team view (#138, VIB-021, UIX-012): who sits there, its tool
## (icon, name, price every 5 days) and the selector of the four tool levels. Levels
## of a future stage show "Bloqueado · <etapa>" with a lock; the current one "Actual"
## with a check. Choosing a level only emits the intent: the station keeps showing its
## tool until the domain answers.

signal tool_chosen(id: StringName, level: int)

const Style = preload("res://game/presentation/phone/apps/team/scripts/team_style.gd")
const ToolIcon = preload("res://game/presentation/phone/apps/team/scripts/tool_icon.gd")
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const NO_PENDING := -99

var _entry: Dictionary = {}
var _context: Dictionary = {}
var _open: bool = false

var _icon: Control
var _label: Label
var _occupant: Label
var _tool: Label
var _price: Label
var _toggle: Button
var _list: VBoxContainer
var _options: Array[Button] = []
var _states: Array[Label] = []
var _prices: Array[Label] = []
var _locks: Array[Control] = []
var _checks: Array[Control] = []


## [param entry]: {id, label, tool_level, free, occupant, pending_level}.
## [param context]: {tools: [{level, name, price, locked, unlock_stage}], currency_suffix}.
func show_entry(entry: Dictionary, context: Dictionary) -> void:
	if _label == null:
		_build()
	_entry = entry.duplicate()
	_context = context
	var level: int = entry.get("tool_level", -1)
	_icon.level = level
	_label.text = entry.get("label", Style.DASH)
	var occupant: String = entry.get("occupant", "")
	_occupant.text = "Libre" if entry.get("free", false) else ("Ocupada · %s" % occupant if not occupant.is_empty() else "Ocupada")
	_tool.text = "Herramienta: %s" % Style.tool_name(level)
	_price.text = _price_text(level) if level >= 0 and level < Style.TOOL_PRICES.size() else "Sin costo de herramienta"
	if _pending() != NO_PENDING:
		_open = true   # the player sees which level waits
	_refresh()


func get_id() -> StringName:
	return _entry.get("id", &"")


## Back inside the card: closes the tool list. false if it was closed.
func handle_back() -> bool:
	if not _open:
		return false
	_open = false
	_refresh()
	if _toggle.is_visible_in_tree():
		_toggle.grab_focus()
	return true


func get_first_button() -> Button:
	return _toggle if _toggle != null and _toggle.is_visible_in_tree() else null


func _pending() -> int:
	return _entry.get("pending_level", NO_PENDING)


func _price_text(level: int) -> String:
	return "%s%s / 5 días" % [Style.thousands(Style.TOOL_PRICES[level]), _context.get("currency_suffix", "")]


func _refresh() -> void:
	_toggle.text = "Cerrar herramientas" if _open else "Cambiar herramienta"
	_list.visible = _open
	var tools: Array = _context.get("tools", [])
	var current: int = _entry.get("tool_level", -1)
	var pending: int = _pending()
	for level in _options.size():
		var info: Dictionary = tools[level] if level < tools.size() else {}
		var locked: bool = info.get("locked", false)
		var option: Button = _options[level]
		var state: String
		if level == current:
			state = "Actual"
		elif locked:
			state = "Bloqueado · %s" % Style.text_or_dash(Style.STAGE_TEXT, info.get("unlock_stage", &""))
		elif pending == level:
			state = "Enviando…"
		elif pending != NO_PENDING:
			state = "Espera"
		else:
			state = "Elegir"
		_states[level].text = state
		_states[level].add_theme_color_override(&"font_color", Style.ACCENT if level == current else (Style.MUTED if locked else Style.INK))
		_prices[level].text = _price_text(level)
		_checks[level].visible = level == current
		_locks[level].visible = locked and level != current
		option.disabled = level == current or locked or pending != NO_PENDING
		option.tooltip_text = "Disponible en %s" % Style.text_or_dash(Style.STAGE_TEXT, info.get("unlock_stage", &"")) if locked else ""


func _on_option(level: int) -> void:
	if _options[level].disabled:
		return
	tool_chosen.emit(get_id(), level)


func _on_toggle() -> void:
	_open = not _open
	_refresh()


func _build() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := Style.box(Style.CARD, UiTokens.BORDER, Palette.OUTLINE, UiTokens.RADIUS_L, UiTokens.SPACE_3, UiTokens.SPACE_4)
	style.shadow_color = Color(0.12, 0.1, 0.17, 0.18)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0, 3)
	add_theme_stylebox_override(&"panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	column.add_child(top)
	_icon = ToolIcon.new()
	_icon.custom_minimum_size = Vector2(54, 54)
	top.add_child(_icon)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override(&"separation", 0)
	top.add_child(texts)
	_label = Style.wrapped("", 21, Style.INK, true)
	texts.add_child(_label)
	_occupant = Style.wrapped("", 17, Style.MUTED, false)
	texts.add_child(_occupant)
	_tool = Style.wrapped("", 18, Style.INK, true)
	column.add_child(_tool)
	_price = Style.wrapped("", 17, Style.MUTED, false)
	column.add_child(_price)
	_toggle = Style.button("ChangeTool", "Cambiar herramienta", &"plain", column)
	_toggle.pressed.connect(_on_toggle)
	_list = VBoxContainer.new()
	_list.name = "Tools"
	_list.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	_list.hide()
	column.add_child(_list)
	for level in Style.TOOL_NAMES.size():
		_list.add_child(_option(level))


## A level to choose: icon, name, price and a written state (Actual / Bloqueado /
## Enviando… / Elegir). The button grows with its content, so long names wrap.
func _option(level: int) -> Button:
	var option: Button = Style.button("Tool%d" % level, "", &"plain", null)
	option.custom_minimum_size = Vector2(0, UiTokens.SPACE_6 * 2 + UiTokens.SPACE_3)
	option.pressed.connect(_on_option.bind(level))
	var inner := MarginContainer.new()
	inner.name = "Inner"
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		inner.add_theme_constant_override("margin_" + side, UiTokens.SPACE_3)
	for side in ["top", "bottom"]:
		inner.add_theme_constant_override("margin_" + side, UiTokens.SPACE_2)
	option.add_child(inner)
	inner.minimum_size_changed.connect(func() -> void:
		option.custom_minimum_size.y = maxf(76.0, inner.get_combined_minimum_size().y))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(row)
	var icon: Control = ToolIcon.new()
	icon.level = level
	row.add_child(icon)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override(&"separation", 0)
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(texts)
	texts.add_child(Style.wrapped(Style.tool_name(level), 18, Style.INK, true))
	var price := Style.wrapped("", 16, Style.MUTED, false)
	texts.add_child(price)
	_prices.append(price)
	var state_row := HBoxContainer.new()
	state_row.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	state_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(state_row)
	var check: Control = Style.check_icon(Style.ACCENT)
	state_row.add_child(check)
	var lock: Control = Style.lock_icon(Style.MUTED)
	state_row.add_child(lock)
	var state := Style.wrapped("", 16, Style.ACCENT, true)
	state_row.add_child(state)
	_options.append(option)
	_states.append(state)
	_locks.append(lock)
	_checks.append(check)
	return option
