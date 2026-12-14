extends PanelContainer
## Panel that opens when the player presses E on a hired employee (EMP-007, GDD tabla 17:
## "Consultar estado, asignar tarea o despedir", #189). Three tabs: Estado (the four bars,
## experience, station, project, salary and the last effect on quality, WEL-001, EMP-011,
## EMP-012), Asignar tarea and Despedir. It shows what it receives and only emits
## intents: an answer waits ("Enviando…") until the domain sends the employee again.
## Internal to hud.tscn; the HUD root is the only public API
## (docs/contracts/presentation_hud.md).

## The player chose a project (`&""` = none) for the employee.
signal assign_pressed(employee_id: StringName, project_id: StringName)
## The player confirmed "Sí, despedir".
signal fire_pressed(employee_id: StringName)
## The player closed the panel (Cerrar or Esc).
signal closed(employee_id: StringName)

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
## Every button of the panel (tabs, projects, Cerrar, answers) has this height and text size.
const BUTTON_HEIGHT: int = 52
const BUTTON_FONT: int = 24
const BAR_ROW: PackedScene = preload("res://game/presentation/hud/scenes/hud_bar_row.tscn")
const BarIcon = preload("res://game/presentation/hud/scripts/hud_bar_icon.gd")
const TABS: Array[StringName] = [&"state", &"assign", &"fire"]
const TAB_TEXT: Dictionary[StringName, String] = {&"state": "Estado", &"assign": "Asignar tarea", &"fire": "Despedir"}
## Same texts as the team view of the phone (#138).
const ROLE_TEXT: Dictionary[StringName, String] = {&"development": "Desarrollo", &"coordination": "Coordinación", &"acquisition": "Adquisición"}
const LEVEL_TEXT: Dictionary[StringName, String] = {&"junior": "Junior", &"intermediate": "Intermedio", &"senior": "Senior"}
const STATUS_TEXT: Dictionary[StringName, String] = {
	&"working": "Trabajando", &"distracted": "Distraído", &"idle": "Sin tarea",
	&"off_shift": "Fuera de jornada", &"in_meeting": "En reunión", &"absent": "Ausente hoy",
}
## Status chip behind its text (shared palette of 2/12: the text names the status).
const STATUS_COLORS: Dictionary[StringName, Color] = {
	&"working": Palette.BUTTON, &"distracted": Palette.PANEL_BORDER,
	&"idle": Palette.PANEL_BORDER, &"off_shift": Palette.PANEL_BORDER, &"in_meeting": Palette.PANEL_BORDER,
	&"absent": Palette.PANEL_BORDER,
}
## The four bars, with the colors and icons of the player's HUD rows (never red).
const BARS: Array = [
	[&"dopamine", "Dopamina", BarIcon.Kind.SPARK, Palette.DOPAMINE],
	[&"sleep", "Sueño", BarIcon.Kind.SLEEP, Palette.SLEEP],
	[&"stress", "Estrés", BarIcon.Kind.THERMOMETER, Palette.STRESS],
	[&"rumination", "Elucubración", BarIcon.Kind.BRAIN, Palette.RUMINATION],
]
const EXPERIENCE_COLOR := Color(0.298, 0.765, 0.353)
const EXPERIENCE_CAP_HOURS: float = 40.0
const DASH := "—"

var salary_period: String = "/día"
var _id: StringName = &""
var _state: Dictionary = {}
var _tab: StringName = &"state"
var _pending: StringName = &""   # &"assign" or &"fire" while the domain answers
var _built: bool = false
var _name: Label
var _subtitle: Label
var _status_label: Label
var _status_box: StyleBoxFlat
var _tab_buttons: Dictionary[StringName, Button] = {}
var _pages: Dictionary[StringName, Control] = {}
var _rows: Dictionary[StringName, Node] = {}
var _info: Dictionary[StringName, Label] = {}
var _projects: VBoxContainer
var _fire_text: Label
var _fire_confirm: Button
var _fire_back: Button
var _close: Button


func _ready() -> void:
	_ensure_built()
	if _state.is_empty() and _id == &"":
		hide()
	else:
		_refresh()   # values sent before the panel entered the tree
	_apply_mouse()


func apply_style(style: HudStyle) -> void:
	salary_period = style.salary_period
	_ensure_built()
	for row in _rows.values():
		row.apply_style(style)
	if not _state.is_empty():
		_refresh()


## Opens (or refreshes) the panel for [param employee_id] with [param state]. A new call
## is the domain's answer: it ends a pending assign or fire request. Another employee
## opens on the Estado tab.
func open(employee_id: StringName, state: Dictionary) -> void:
	_ensure_built()
	if employee_id != _id or not visible:
		_tab = &"state"
	_id = employee_id
	_state = state.duplicate(true)
	_pending = &""
	show()
	_refresh()
	_focus_later.call_deferred(_tab_buttons[_tab])


## Hides the panel without asking anything (R1 closes it, for example after a firing).
func close_panel() -> void:
	hide()
	_pending = &""
	_apply_mouse()


func get_employee_id() -> StringName:
	return _id if visible else &""


func get_tab() -> StringName:
	return _tab


func get_pending() -> StringName:
	return _pending


## Opens one of the three tabs: `&"state"`, `&"assign"`, `&"fire"`.
func open_tab(tab: StringName) -> void:
	if not TABS.has(tab):
		return
	_tab = tab
	_refresh()
	if visible:
		_focus_later.call_deferred(_tab_buttons[tab])   # the focus ring follows the open tab


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed(&"ui_cancel") or (InputMap.has_action(&"ui_back") and event.is_action_pressed(&"ui_back")):
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		if _tab == &"fire" and _pending == &"":
			open_tab(&"state")
		else:
			_request_close()


func _request_close() -> void:
	var id: StringName = _id
	close_panel()
	closed.emit(id)


func _on_project_pressed(project_id: StringName) -> void:
	if _pending != &"" or project_id == _state.get("project_id", &""):
		return
	_pending = &"assign"
	_refresh()
	assign_pressed.emit(_id, project_id)


func _on_fire_confirmed() -> void:
	if _pending != &"":
		return
	_pending = &"fire"
	_refresh()
	fire_pressed.emit(_id)


# --- Refresh ---------------------------------------------------------------------------

func _refresh() -> void:
	var display_name: String = _state.get("name", "")
	if display_name.is_empty():
		display_name = DASH
	_name.text = display_name
	_subtitle.text = "%s · %s" % [_text(ROLE_TEXT, _state.get("role", &"")), _text(LEVEL_TEXT, _state.get("level", &""))]
	var status: StringName = _state.get("status", &"")
	_status_label.text = _text(STATUS_TEXT, status)
	_status_box.bg_color = STATUS_COLORS.get(status, Palette.PANEL_BORDER)
	for tab in TABS:
		_tab_buttons[tab].set_pressed_no_signal(tab == _tab)
		_pages[tab].visible = tab == _tab
	var bars: Dictionary = _state.get("bars", {})
	for bar in BARS:
		_set_row(bar[0], bars.get(bar[0], null))
	_set_experience_row(_state.get("experience", null))
	var station: String = _state.get("station_label", "")
	_info[&"station"].text = "Estación: %s" % (station if not station.is_empty() else DASH)
	var project_id: StringName = _state.get("project_id", &"")
	var project_label: String = _state.get("project_label", "")
	_info[&"project"].text = "Proyecto: %s" % ("Sin proyecto" if project_id == &"" else (project_label if not project_label.is_empty() else DASH))
	var salary: Variant = _state.get("salary", null)
	_info[&"salary"].text = "Salario: %s" % (("%s%s" % [CurrencyFormat.format(int(salary)), salary_period]) if (salary is int or salary is float) else DASH)
	var effect: Variant = _state.get("quality_effect", null)
	var effect_text: String = DASH
	if effect is int or effect is float:
		var value: int = int(effect)
		effect_text = ("+%d" % value) if value > 0 else (("−%d" % -value) if value < 0 else "0")
	_info[&"quality"].text = "Calidad del proyecto en su última jornada: %s" % effect_text
	_refresh_projects(project_id)
	_fire_text.text = "¿Despedir a %s? Su estación queda libre. Esto no se deshace." % display_name
	_fire_confirm.disabled = _pending != &""
	_fire_confirm.text = "Enviando…" if _pending == &"fire" else "Sí, despedir"
	_fire_back.disabled = _pending == &"fire"
	for tab in TABS:
		_tab_buttons[tab].disabled = _pending == &"fire" and tab != &"fire"
	_apply_mouse()


func _set_row(key: StringName, value: Variant) -> void:
	var row: Node = _rows[key]
	var known: bool = (value is float or value is int) and float(value) >= 0.0
	row.show_value(clampf(float(value), 0.0, 1.0) if known else 0.0, 0.0)
	if not known and row.is_node_ready():
		(row.get_node("Bar/Percent") as Label).text = DASH


func _set_experience_row(value: Variant) -> void:
	var row: Node = _rows[&"experience"]
	var known: bool = (value is float or value is int) and float(value) >= 0.0
	var hours: float = float(value) if known else 0.0
	row.show_value(clampf(hours / EXPERIENCE_CAP_HOURS, 0.0, 1.0) if known else 0.0, 0.0)
	if row.is_node_ready():
		(row.get_node("Bar/Percent") as Label).text = _format_experience_hours(hours) if known else DASH


static func _format_experience_hours(hours: float) -> String:
	var rounded: float = roundf(hours * 10.0) / 10.0
	if is_equal_approx(rounded, roundf(rounded)):
		return "%d h" % roundi(rounded)
	return "%.1f h" % rounded


func _refresh_projects(current: StringName) -> void:
	for child in _projects.get_children():
		_projects.remove_child(child)
		child.queue_free()
	var options: Array = [{"id": &"", "label": "Sin proyecto"}]
	options.append_array(_state.get("projects", []))
	if options.size() == 1:
		_projects.add_child(_text_label("No hay proyectos activos para asignar.", 22, Palette.TEXT_MUTED, false))
	for option in options:
		var button := Button.new()
		var project_id: StringName = option.get("id", &"")
		button.name = "Project_%s" % (project_id if project_id != &"" else &"none")
		var is_current: bool = project_id == current
		# "Actual · " goes first so a long project name never cuts it off.
		button.text = "%s%s" % ["Actual · " if is_current else "", option.get("label", DASH)]
		button.tooltip_text = button.text
		button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
		button.clip_text = true
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override(&"font_size", BUTTON_FONT)
		button.disabled = is_current or _pending != &""
		button.pressed.connect(_on_project_pressed.bind(project_id))
		_projects.add_child(button)
	if _pending == &"assign":
		var wait := _text_label("Enviando…", 22, Palette.TEXT_MUTED, true)
		wait.name = "AssignPending"
		_projects.add_child(wait)


## The HUD never takes the mouse from the world: only the open panel (its background and
## its buttons) catches clicks; closed, every node ignores the mouse.
func _apply_mouse() -> void:
	var open_now: bool = visible
	mouse_filter = Control.MOUSE_FILTER_STOP if open_now else Control.MOUSE_FILTER_IGNORE
	for node in find_children("*", "Control", true, false):
		var control := node as Control
		if control is BaseButton:
			control.mouse_filter = Control.MOUSE_FILTER_STOP if open_now else Control.MOUSE_FILTER_IGNORE
		else:
			control.mouse_filter = Control.MOUSE_FILTER_IGNORE


# --- Build -----------------------------------------------------------------------------

func _ensure_built() -> void:
	if _built:
		return
	_built = true
	var style := StyleBoxFlat.new()
	style.bg_color = Color(Palette.PANEL, 0.95)
	style.set_border_width_all(2)
	style.border_color = Palette.PANEL_BORDER
	style.set_corner_radius_all(UiTokens.RADIUS_L)
	style.content_margin_left = UiTokens.SPACE_5
	style.content_margin_right = UiTokens.SPACE_5
	style.content_margin_top = UiTokens.SPACE_4
	style.content_margin_bottom = UiTokens.SPACE_4
	style.shadow_color = UiTokens.SHADOW_COLOR
	style.shadow_size = UiTokens.SHADOW_SIZE
	style.shadow_offset = UiTokens.SHADOW_OFFSET
	add_theme_stylebox_override(&"panel", style)
	# Focus of every button inside: a thin light border, no yellow (shared palette of 2/12).
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.border_color = Palette.TEXT_MUTED
	focus.set_corner_radius_all(UiTokens.BUTTON_RADIUS)
	var local_theme := Theme.new()
	local_theme.set_stylebox(&"focus", &"Button", focus)
	theme = local_theme
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	add_child(column)

	var header := HBoxContainer.new()
	header.add_theme_constant_override(&"separation", UiTokens.SPACE_4)
	column.add_child(header)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override(&"separation", 0)
	header.add_child(titles)
	_name = _text_label("", 32, Palette.TEXT, true)
	_name.name = "EmployeeName"
	_name.autowrap_mode = TextServer.AUTOWRAP_OFF
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	titles.add_child(_name)
	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	titles.add_child(sub_row)
	_subtitle = _text_label("", 22, Palette.TEXT_MUTED, false)
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_OFF
	sub_row.add_child(_subtitle)
	var pill := PanelContainer.new()
	pill.name = "Status"
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_status_box = StyleBoxFlat.new()
	_status_box.set_border_width_all(0)
	_status_box.border_color = Palette.PANEL_BORDER
	_status_box.set_corner_radius_all(UiTokens.RADIUS_S)
	_status_box.content_margin_left = UiTokens.SPACE_3
	_status_box.content_margin_right = UiTokens.SPACE_3
	_status_box.content_margin_top = UiTokens.SPACE_1
	_status_box.content_margin_bottom = UiTokens.SPACE_1
	pill.add_theme_stylebox_override(&"panel", _status_box)
	_status_label = _text_label("", 18, Palette.TEXT, true)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	pill.add_child(_status_label)
	sub_row.add_child(pill)
	_close = Button.new()
	_close.name = "Close"
	_close.text = "Cerrar"
	_close.tooltip_text = "Cerrar (Esc)"
	_close.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	_close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_close.add_theme_font_size_override(&"font_size", BUTTON_FONT)
	_close.pressed.connect(_request_close)
	header.add_child(_close)

	var tabs := HBoxContainer.new()
	tabs.name = "Tabs"
	tabs.add_theme_constant_override(&"separation", 8)
	column.add_child(tabs)
	var group := ButtonGroup.new()
	for tab in TABS:
		var button := Button.new()
		button.name = "Tab_%s" % tab
		button.text = TAB_TEXT[tab]
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override(&"font_size", BUTTON_FONT)
		var selected := StyleBoxFlat.new()
		selected.bg_color = Palette.PANEL_BORDER   # open tab: thin light border, no yellow
		selected.set_border_width_all(2)
		selected.border_color = Palette.TEXT_MUTED
		selected.set_corner_radius_all(UiTokens.BUTTON_RADIUS)
		button.add_theme_stylebox_override(&"pressed", selected)
		button.add_theme_color_override(&"font_pressed_color", Palette.TEXT)
		button.add_theme_color_override(&"font_hover_pressed_color", Palette.TEXT)
		button.pressed.connect(open_tab.bind(tab))
		tabs.add_child(button)
		_tab_buttons[tab] = button

	# Estado
	var state_page := VBoxContainer.new()
	state_page.name = "Page_state"
	state_page.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	column.add_child(state_page)
	_pages[&"state"] = state_page
	for bar in BARS + [[&"experience", "Experiencia", BarIcon.Kind.STAR, EXPERIENCE_COLOR]]:
		var row: Node = BAR_ROW.instantiate()
		row.name = "Row_%s" % bar[0]
		row.display_name = bar[1]
		row.icon_kind = bar[2]
		row.fill_color = bar[3]
		state_page.add_child(row)
		(row.get_node("Name") as Label).custom_minimum_size.x = 176
		(row.get_node("Bar") as Control).custom_minimum_size.x = 290
		_rows[bar[0]] = row
	var info := VBoxContainer.new()
	info.name = "Info"
	info.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	state_page.add_child(info)
	for key in [&"station", &"project", &"salary", &"quality"]:
		var label := _text_label("", 21, Palette.TEXT, false)
		label.name = "Info_%s" % key
		info.add_child(label)
		_info[key] = label

	# Asignar tarea
	var assign_page := VBoxContainer.new()
	assign_page.name = "Page_assign"
	assign_page.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	column.add_child(assign_page)
	_pages[&"assign"] = assign_page
	assign_page.add_child(_text_label("Elige el proyecto activo en el que trabajará. Uno a la vez.", 22, Palette.TEXT_MUTED, false))
	_projects = VBoxContainer.new()
	_projects.name = "Projects"
	_projects.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	assign_page.add_child(_projects)

	# Despedir
	var fire_page := VBoxContainer.new()
	fire_page.name = "Page_fire"
	fire_page.add_theme_constant_override(&"separation", UiTokens.SPACE_4)
	column.add_child(fire_page)
	_pages[&"fire"] = fire_page
	_fire_text = _text_label("", 24, Palette.TEXT, true)
	fire_page.add_child(_fire_text)
	var answers := HBoxContainer.new()
	answers.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	fire_page.add_child(answers)
	_fire_back = Button.new()
	_fire_back.name = "FireBack"
	_fire_back.text = "No, volver"
	_fire_back.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	_fire_back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fire_back.add_theme_font_size_override(&"font_size", BUTTON_FONT)
	_fire_back.pressed.connect(open_tab.bind(&"state"))
	answers.add_child(_fire_back)
	_fire_confirm = Button.new()
	_fire_confirm.name = "FireConfirm"
	_fire_confirm.text = "Sí, despedir"
	_fire_confirm.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	_fire_confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fire_confirm.add_theme_font_size_override(&"font_size", BUTTON_FONT)
	# Quiet button: the text says what it does, no red (shared palette of 2/12).
	var fire_colors: Dictionary = {&"normal": Palette.PANEL_BORDER, &"hover": Palette.PANEL_BORDER.lightened(0.12), &"pressed": Palette.PANEL_BORDER.darkened(0.15), &"disabled": Color(Palette.PANEL_BORDER, 0.5)}
	for state in fire_colors:
		var box := StyleBoxFlat.new()
		box.bg_color = fire_colors[state]
		box.set_border_width_all(1)
		box.border_color = Palette.TEXT_MUTED if state == &"hover" else Palette.PANEL_BORDER
		box.set_corner_radius_all(UiTokens.BUTTON_RADIUS)
		_fire_confirm.add_theme_stylebox_override(state, box)
	_fire_confirm.pressed.connect(_on_fire_confirmed)
	answers.add_child(_fire_confirm)


func _text_label(text: String, font_size: int, color: Color, bold: bool) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"BoldLabel" if bold else &""
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = text
	return label


func _text(table: Dictionary, key: StringName) -> String:
	return DASH if key == &"" else table.get(key, String(key))


func _focus_later(control: Variant) -> void:
	if is_instance_valid(control) and control is Control and control.is_visible_in_tree():
		(control as Control).grab_focus()
