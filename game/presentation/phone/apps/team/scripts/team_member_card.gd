extends PanelContainer
## One candidate of the day or one hired employee in the team view (#138, UIX-006).
## Shows what it receives: name, role and level, salary, the attributes of GDD tabla 20
## and, for employees, station, project and state. It only emits what the player asked
## for (hire, assign, fire) and never adds, moves or removes anybody. Nodes are built
## once and updated in place, so a refresh never eats a click or the focus.

signal hire_pressed(id: StringName)
signal project_chosen(id: StringName, project_id: StringName)
## Only after the player confirmed it.
signal fire_confirmed(id: StringName)

const Style = preload("res://game/presentation/phone/apps/team/scripts/team_style.gd")
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const CANDIDATE := &"candidate"
const EMPLOYEE := &"employee"

var _kind: StringName = CANDIDATE
var _entry: Dictionary = {}
var _context: Dictionary = {}
var _picker_open: bool = false
var _confirming: bool = false
var _picker_key: String = ""

var _name: Label
var _role: Label
var _status_pill: PanelContainer
var _status_box: StyleBoxFlat
var _status: Label
var _station: Label
var _project: Label
var _experience: Label
var _salary: Label
var _attributes: Dictionary[StringName, Label] = {}
var _bars: Dictionary[StringName, Control] = {}
var _hire: Button
var _hire_lock: Control
var _assign: Button
var _fire: Button
var _picker: VBoxContainer
var _options: VBoxContainer
var _confirm_box: VBoxContainer
var _confirm_text: Label
var _confirm: Button
var _keep: Button


## [param entry]: the phone's candidate or employee dictionary (see get_team()).
## [param context]: {projects: [{id, label}], can_hire, salary_period,
## attribute_scale}.
func show_entry(kind: StringName, entry: Dictionary, context: Dictionary) -> void:
	_entry = entry.duplicate()
	if _name == null:
		_kind = kind
		_build()
	_context = context
	_name.text = entry.get("name", Style.DASH)
	_role.text = "%s · %s" % [Style.text_or_dash(Style.ROLE_TEXT, entry.get("role", &"")), Style.text_or_dash(Style.LEVEL_TEXT, entry.get("level", &""))]
	var salary: int = entry.get("salary", -1)
	_salary.text = "Salario: %s" % (Style.DASH if salary < 0 else "%s%s" % [CurrencyFormat.format(salary), context.get("salary_period", "")])
	var values: Dictionary = entry.get("attributes", {})
	for attribute in Style.ATTRIBUTES:
		var value: int = values.get(attribute, -1)
		_attributes[attribute].text = "%s %s" % [Style.ATTRIBUTE_TEXT[attribute], str(value) if value >= 0 else Style.DASH]
		_bars[attribute].set_meta(&"fill", clampf(value / maxf(1.0, context.get("attribute_scale", 100.0)), 0.0, 1.0) if value >= 0 else 0.0)
		_bars[attribute].queue_redraw()
	if _kind == EMPLOYEE:
		var status: StringName = entry.get("status", &"")
		_status.text = Style.text_or_dash(Style.STATUS_TEXT, status)
		_status_box.bg_color = Style.STATUS_COLORS.get(status, Style.LOCKED)
		_station.text = "Estación: %s" % entry.get("station_label", Style.DASH)
		var current_eta: String = entry.get("project_etas", {}).get(entry.get("project_id", &""), "")
		_project.text = "Proyecto: %s" % entry.get("project_label", Style.DASH) + (" · %s" % current_eta if not current_eta.is_empty() else "")
		_experience.text = "Experiencia: %s" % Style.hours_text(entry.get("experience_hours", -1.0))
		if _pending() != &"":
			_picker_open = false
			_confirming = false
	_refresh_actions()


func get_id() -> StringName:
	return _entry.get("id", &"")


func get_kind() -> StringName:
	return _kind


func is_confirming() -> bool:
	return _confirming


## Back inside the card: closes the "fire?" question or the project list. false if
## neither was open.
func handle_back() -> bool:
	if _confirming:
		_confirming = false
		_refresh_actions()
		_grab(_fire)
		return true
	if _picker_open:
		_picker_open = false
		_refresh_actions()
		_grab(_assign)
		return true
	return false


## First button that can be pressed now, or null.
func get_first_button() -> Button:
	for button in [_hire, _keep, _assign, _fire]:
		if button != null and button.is_visible_in_tree() and not button.disabled:
			return button
	return null


# --- State -----------------------------------------------------------------------

## The request already sent: candidates keep a bool, employees `&"assign"` / `&"fire"`.
func _pending() -> StringName:
	var value: Variant = _entry.get("pending", &"")
	if value is bool:
		return &"hire" if value else &""
	return value


func _refresh_actions() -> void:
	var pending: StringName = _pending()
	if _kind == CANDIDATE:
		var can_hire: bool = _context.get("can_hire", false)
		_hire.disabled = pending != &"" or not can_hire
		_hire.text = "Enviando…" if pending != &"" else ("Contratar" if can_hire else "Sin estación libre")
		_hire_lock.visible = pending == &"" and not can_hire
		_hire.tooltip_text = "" if can_hire else "Todas las estaciones están ocupadas."
		return
	var administrative: bool = _entry.get("role", &"") == &"administrative"
	_assign.disabled = pending != &"" or administrative
	_fire.disabled = pending != &""
	_assign.text = "Enviando…" if pending == &"assign" else ("Espera" if pending != &"" else ("Cerrar lista" if _picker_open else "Asignar"))
	_fire.text = "Enviando…" if pending == &"fire" else ("Espera" if pending != &"" else "Despedir")
	_confirm_text.text = "¿Despedir a %s? Su estación queda libre." % _entry.get("name", Style.DASH)
	_confirm_box.visible = _confirming
	_assign.get_parent().visible = not _confirming and not administrative
	_picker.visible = _picker_open and not _confirming
	if _picker.visible:
		_fill_picker()


func _on_hire() -> void:
	if _kind == CANDIDATE and not _hire.disabled:
		hire_pressed.emit(get_id())


func _on_assign() -> void:
	if _pending() != &"":
		return
	_picker_open = not _picker_open
	_refresh_actions()
	if _picker_open:
		var first: Button = _first_option()
		_grab(first if first != null else _assign)


func _on_fire() -> void:
	if _pending() != &"":
		return
	_confirming = true
	_picker_open = false
	_refresh_actions()
	_grab(_keep)   # the safe answer


func _on_confirm() -> void:
	if not _confirming or _pending() != &"":
		return
	_confirming = false
	_refresh_actions()
	_grab(_fire)
	fire_confirmed.emit(get_id())


func _on_option(project_id: StringName) -> void:
	if _pending() != &"" or project_id == _entry.get("project_id", &""):
		return
	project_chosen.emit(get_id(), project_id)


## Project list: the active projects received, plus "Sin proyecto" when assigned.
## Rebuilt only when the projects or the current one change.
func _fill_picker() -> void:
	var projects: Array = _context.get("projects", [])
	var current: StringName = _entry.get("project_id", &"")
	var etas: Dictionary = _entry.get("project_etas", {})
	var key: String = "%s|%s|%s" % [str(projects), current, str(etas)]
	if key == _picker_key:
		return
	_picker_key = key
	for child in _options.get_children():
		_options.remove_child(child)
		child.queue_free()
	if projects.is_empty():
		_options.add_child(Style.wrapped("No hay proyectos activos para asignar.", 18, Style.MUTED, false))
	for project in projects:
		var label: String = project["label"]
		if etas.has(project["id"]):
			label = "%s · %s" % [etas[project["id"]], label]  # ETA first: long titles get trimmed at the end.
		_options.add_child(_option("Project_%s" % project["id"], label, project["id"], project["id"] == current))
	if current != &"":
		_options.add_child(_option("Project_none", "Sin proyecto", &"", false))


func _first_option() -> Button:
	for child in _options.get_children():
		if child is Button and not child.disabled:
			return child
	return null


func _grab(button: Button) -> void:
	if button != null and button.is_visible_in_tree() and not button.disabled:
		button.grab_focus()


# --- View --------------------------------------------------------------------------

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
	top.add_child(Style.avatar(_entry.get("name", "?") if not _entry.is_empty() else "?", 46))
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_theme_constant_override(&"separation", 0)
	top.add_child(names)
	_name = Style.wrapped("", 21, Style.INK, true)
	_name.name = "DisplayName"
	names.add_child(_name)
	_role = Style.wrapped("", 17, Style.MUTED, false)
	names.add_child(_role)
	if _kind == EMPLOYEE:
		_status_pill = PanelContainer.new()
		_status_pill.name = "Status"
		_status_pill.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		_status_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_status_box = Style.box(Style.LOCKED, UiTokens.BORDER_THIN, Palette.OUTLINE, UiTokens.RADIUS_S, UiTokens.SPACE_1, UiTokens.SPACE_2)
		_status_pill.add_theme_stylebox_override(&"panel", _status_box)
		_status = Style.label("", 15, Palette.OUTLINE, true)
		_status_pill.add_child(_status)
		top.add_child(_status_pill)
		_station = Style.wrapped("", 18, Style.INK, true)
		column.add_child(_station)
		_project = Style.wrapped("", 18, Style.INK, true)
		column.add_child(_project)
		_experience = Style.wrapped("", 18, Style.INK, true)
		_experience.name = "Experience"
		column.add_child(_experience)
	_salary = Style.wrapped("", 17, Style.MUTED, true)
	column.add_child(_salary)

	var grid := GridContainer.new()
	grid.name = "Attributes"
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", UiTokens.SPACE_3)
	grid.add_theme_constant_override(&"v_separation", UiTokens.SPACE_1)
	column.add_child(grid)
	for attribute in Style.ATTRIBUTES:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
		grid.add_child(cell)
		var text := Style.label("", 16, Style.INK, false)
		text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cell.add_child(text)
		_attributes[attribute] = text
		var bar := Control.new()
		bar.custom_minimum_size = Vector2(0, 7)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.set_meta(&"fill", 0.0)
		bar.draw.connect(_draw_bar.bind(bar))
		cell.add_child(bar)
		_bars[attribute] = bar

	var actions := HBoxContainer.new()
	actions.name = "Actions"
	actions.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	column.add_child(actions)
	if _kind == CANDIDATE:
		_hire = Style.button("Hire", "Contratar", &"primary", actions)
		_hire.pressed.connect(_on_hire)
		_hire_lock = Style.lock_icon(Style.MUTED)
		_hire_lock.anchor_top = 0.5   # vertically centered, at the left of the text
		_hire_lock.anchor_bottom = 0.5
		_hire_lock.offset_left = 18
		_hire_lock.offset_right = 38
		_hire_lock.offset_top = -11
		_hire_lock.offset_bottom = 11
		_hire.add_child(_hire_lock)
		return
	_assign = Style.button("Assign", "Asignar", &"primary", actions)
	_fire = Style.button("Fire", "Despedir", &"danger", actions)
	_assign.pressed.connect(_on_assign)
	_fire.pressed.connect(_on_fire)

	_picker = VBoxContainer.new()
	_picker.name = "Projects"
	_picker.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	_picker.hide()
	column.add_child(_picker)
	_picker.add_child(Style.label("Asignar a un proyecto activo:", 17, Style.MUTED, true))
	_options = VBoxContainer.new()
	_options.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	_picker.add_child(_options)

	_confirm_box = VBoxContainer.new()
	_confirm_box.name = "ConfirmRow"
	_confirm_box.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	_confirm_box.hide()
	column.add_child(_confirm_box)
	_confirm_text = Style.wrapped("", 18, Palette.STRESS_CRITICAL.darkened(0.2), true)
	_confirm_box.add_child(_confirm_text)
	var answers := HBoxContainer.new()
	answers.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	_confirm_box.add_child(answers)
	_confirm = Style.button("ConfirmFire", "Sí, despedir", &"danger", answers)
	_keep = Style.button("KeepEmployee", "No, conservar", &"primary", answers)
	_confirm.pressed.connect(_on_confirm)
	_keep.pressed.connect(handle_back)


## A project to choose. The current one is disabled and says "Actual" with a check.
func _option(node_name: String, text: String, project_id: StringName, current: bool) -> Button:
	var option: Button = Style.button(node_name, "", &"plain", null)
	option.disabled = current
	option.tooltip_text = text
	option.pressed.connect(_on_option.bind(project_id))
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 14
	row.offset_right = -12
	row.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	option.add_child(row)
	var name_label := Style.label(text, 18, Style.INK if not current else Style.MUTED, false)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(name_label)
	if current:
		row.add_child(Style.check_icon(Style.ACCENT))
		var mark := Style.label("Actual", 17, Style.ACCENT, true)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(mark)
	return option


func _draw_bar(bar: Control) -> void:
	var fill: float = bar.get_meta(&"fill", 0.0) if bar.has_meta(&"fill") else 0.0
	var rect := Rect2(Vector2.ZERO, bar.size)
	bar.draw_style_box(Style.box(Style.CARD_SOFT, UiTokens.BORDER_THIN, Color(Palette.OUTLINE, 0.5), UiTokens.RADIUS_S, 0, 0), rect)
	if fill > 0.0:
		bar.draw_style_box(Style.box(Style.ACCENT, 0, Style.ACCENT, UiTokens.RADIUS_S, 0, 0), Rect2(rect.position, Vector2(rect.size.x * fill, rect.size.y)))
