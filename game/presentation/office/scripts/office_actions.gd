extends Control

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

signal action_requested(action: StringName, value: Variant)
signal closed

var _content: VBoxContainer
var _feedback: Label
var _wallet_balance := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	focus_mode = Control.FOCUS_ALL
	var overlay := ColorRect.new()
	overlay.color = Color(0.02, 0.03, 0.05, 0.82)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel", _surface(Palette.PANEL, Palette.PANEL_BORDER, 12))
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		margin.add_theme_constant_override("margin_%s" % ["left", "top", "right", "bottom"][side], 20)
	panel.add_child(margin)
	var layout := VBoxContainer.new()
	margin.add_child(layout)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 480
	layout.add_child(scroll)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 12)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_content)
	var footer := VBoxContainer.new()
	layout.add_child(footer)
	_feedback = Label.new()
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_feedback)
	var close_button := Button.new()
	close_button.text = "Cerrar"
	close_button.pressed.connect(close_dialog)
	footer.add_child(close_button)
	set_process_unhandled_key_input(true)


func show_employee(employee: Dictionary, projects: Array[Dictionary], box_balance: int, wallet_balance: int) -> void:
	_wallet_balance = wallet_balance
	_open()
	_heading("Empleado")
	_line("%s · %s · %s · salario %d" % [employee.get("display_name", "Sin nombre"), _role_name(str(employee.get("role", ""))), _status_name(str(employee.get("status", ""))), int(employee.get("salary", 0))])
	if employee.has("hint"):
		_line(str(employee["hint"]))
	if employee.has("progress"):
		_line("Progreso: %s" % str(employee["progress"]))
	if employee.get("role") == "development":
		_line("Proyecto actual: %s" % str(employee.get("project_title", employee.get("project_id", "Sin asignar"))))
		for project in projects:
			_add_action("%s · %s · %s" % [project.get("title", "Proyecto"), project.get("eta", "ETA sin definir"), "Asignar"], &"assign_project", StringName(str(project.get("id", ""))))
		_add_action("Desasignar proyecto", &"assign_project", &"")
	else:
		_add_action("Asignar a Crews", &"assign_duty", &"crews")
		if employee.get("operations_unlocked", false):
			_add_action("Asignar a Operations", &"assign_duty", &"operations")
		else:
			_line("Operations · requiere Enterprise")
		_add_action("Sin tarea", &"assign_duty", &"")
		_line("Tarea actual: %s" % _duty_name(str(employee.get("admin_duty", ""))))
	_heading("Nómina y fondos")
	_line("Caja disponible: %d" % box_balance)
	_line("Cartera personal: %d" % _wallet_balance)
	var deposit := SpinBox.new()
	deposit.min_value = 0
	deposit.max_value = maxi(0, wallet_balance)
	deposit.step = 1
	deposit.accessibility_name = "Cantidad para depositar de la cartera a la caja"
	_content.add_child(deposit)
	var deposit_button := Button.new()
	deposit_button.text = "Depositar"
	deposit_button.disabled = wallet_balance <= 0
	deposit_button.pressed.connect(func() -> void: action_requested.emit(&"deposit", int(deposit.value)))
	_content.add_child(deposit_button)


func show_computer(station_name: String, tool_entries: Array[Dictionary], reason: String = "", wallet_balance: int = 0, can_watch := false) -> void:
	_wallet_balance = wallet_balance
	_open()
	_heading("Computador · %s" % station_name)
	_line("Estación de trabajo · herramientas IA")
	_add_action("Abrir Vibecode", &"vibecode", null, not reason.is_empty(), reason)
	if not reason.is_empty():
		_line("Acceso bloqueado: %s" % reason)
	if can_watch:
		_add_action("Ver trabajo en directo", &"watch_work", null)
	for entry in tool_entries:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _surface(Palette.BACKGROUND, Palette.PANEL_BORDER, 8))
		_content.add_child(card)
		var details := VBoxContainer.new()
		details.add_theme_constant_override("separation", 5)
		card.add_child(details)
		_line_into(details, "%s · %s" % [entry.get("name", "Herramienta IA"), _tier_name(int(entry.get("tier", 0)))])
		_line_into(details, "Costo: %d · renovación cada 4 días" % int(entry.get("price", 0)))
		if entry.get("selected", false):
			_line_into(details, "INSTALADA · renovación día %s" % str(entry.get("renewal_day", "—")))
		elif not entry.get("available", true):
			_line_into(details, "NO DISPONIBLE · %s" % str(entry.get("reason", "Condición no cumplida")))
		else:
			_line_into(details, "Disponible · renovación día %s" % str(entry.get("renewal_day", "—")))
		details.add_child(_action_button("Instalar %s" % str(entry.get("name", "herramienta")), &"install_tool", int(entry.get("tier", 0)), entry.get("selected", false) or not entry.get("available", true)))


func set_feedback(text: String) -> void:
	_feedback.text = text


func _open() -> void:
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_feedback.text = ""
	visible = true
	grab_focus()


func _heading(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", Palette.TEXT)
	_content.add_child(label)


func _line(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", Palette.TEXT_MUTED)
	_content.add_child(label)


func _add_action(text: String, action: StringName, value: Variant, disabled := false, tooltip := "") -> void:
	_content.add_child(_action_button(text, action, value, disabled, tooltip))


func _action_button(text: String, action: StringName, value: Variant, disabled := false, tooltip := "") -> Button:
	var button := Button.new()
	button.text = text
	button.disabled = disabled
	button.tooltip_text = tooltip
	button.custom_minimum_size.y = 40
	button.add_theme_color_override("font_color", Palette.TEXT)
	button.add_theme_stylebox_override("normal", _surface(Palette.PANEL, Palette.PANEL_BORDER, 7))
	button.add_theme_stylebox_override("hover", _surface(Palette.PANEL_BORDER, Palette.BUTTON, 7))
	button.pressed.connect(func() -> void: action_requested.emit(action, value))
	return button


func _line_into(parent: Control, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", Palette.TEXT_MUTED)
	parent.add_child(label)


func _surface(fill: Color, border: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


func close_dialog() -> void:
	if visible:
		visible = false
		closed.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close_dialog()
		get_viewport().set_input_as_handled()


func _role_name(role: String) -> String:
	return {"development": "Desarrollo", "administrative": "Administración"}.get(role, role)


func _status_name(status: String) -> String:
	return {"active": "Activo", "inactive": "Inactivo", "available": "Disponible", "busy": "Ocupado"}.get(status, status)


func _duty_name(duty: String) -> String:
	return {"crews": "Crews", "operations": "Operations", "meetings": "Reuniones", "": "Sin tarea"}.get(duty, duty)


func _tier_name(tier: int) -> String:
	return {1: "Inicial", 2: "Intermedio", 3: "Avanzado", 4: "Experto"}.get(tier, str(tier))
