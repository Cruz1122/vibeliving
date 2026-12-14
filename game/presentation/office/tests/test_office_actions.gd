extends SceneTree

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var script = load("res://game/presentation/office/scripts/office_actions.gd")
	var dialog = script.new()
	root.add_child(dialog)
	await process_frame
	var actions: Array = []
	var closures: Array[bool] = []
	var projects: Array[Dictionary] = [{"id": "p2", "title": "Demo", "eta": "2 días"}]
	dialog.action_requested.connect(func(action: StringName, value: Variant) -> void: actions.append([action, value]))
	dialog.closed.connect(func() -> void: closures.append(true))
	dialog.show_employee({"id": &"emp_1", "role": "development", "display_name": "Ana", "salary": 12, "status": "active", "project_id": "p1", "attributes": {"productivity": 70, "social": 40, "discipline": 55, "scrolltok": 20}}, projects, -5, 10)
	_check(dialog.visible, "employee dialog opens")
	await process_frame
	_check(root.gui_get_focus_owner() is Button and dialog._content.is_ancestor_of(root.gui_get_focus_owner()),
		"employee dialog focuses first actionable button")
	var preview: Node = dialog.find_child("WorkerPreview", true, false)
	_check(preview != null and preview.get_script() == load("res://game/presentation/menus/scripts/title_icon.gd"), "worker preview uses the menu tile when there is no portrait")
	_check(dialog.find_child("Quality_productivity", true, false) is HSlider, "qualities use the options slider")
	var salary_found := false
	for node in dialog.find_children("*", "Label", true, false):
		var text: String = (node as Label).text
		if text.contains("Salario") and text.contains("lucas") and text.contains("/ día"):
			salary_found = true
	_check(salary_found, "salary label shows currency and daily period")
	var assign := _find_button_containing(dialog, "Demo")
	_check(assign != null and assign.find_child("Shape", true, false) != null, "an encargo uses the conversation hexagon")
	await process_frame
	_click(assign)
	_check(actions == [[&"assign_project", &"p2"]], "assign emits the project")
	_check(dialog.visible, "Emitir intención no cierra modal")
	var deposit := _find_spin(dialog)
	var deposit_button := _find_button(dialog, "Depositar")
	_check(int(deposit.value) == 10 and not deposit_button.disabled,
		"deposit defaults to min(wallet=10, salary=12) and enables button (got %d)" % int(deposit.value))
	deposit.value = 0
	_check(deposit_button.disabled, "deposit button disables when amount is 0")
	deposit.value = 3
	_check(not deposit_button.disabled, "deposit button re-enables when amount > 0")
	deposit_button.pressed.emit()
	_check(actions[-1] == [&"deposit", 3], "deposit emits the amount")
	# Refreshing the same employee preserves the entered deposit amount.
	dialog.show_employee({"id": &"emp_1", "role": "development", "display_name": "Ana", "salary": 12, "status": "active", "project_id": "p1"}, projects, -2, 7)
	_check(int(_find_spin(dialog).value) == 3, "refreshing same employee keeps entered deposit value")
	# Opening with wallet > salary defaults to salary when closed and reopened.
	dialog.close_dialog()
	dialog.show_employee({"id": &"emp_1", "role": "development", "display_name": "Ana", "salary": 12, "status": "active"}, projects, 0, 50)
	_check(int(_find_spin(dialog).value) == 12, "reopening defaults to lower of wallet(50) and salary(12)")
	dialog.set_feedback("Compra fallida")
	_check(dialog._feedback.text == "Compra fallida", "feedback is shown")
	var tools: Array[Dictionary] = [{"tier": 2, "name": "Vibex", "effect": "Avance ×2.5 · zona +20%", "price": 50, "available": true, "selected": false, "renewal_day": 4}]
	dialog.show_computer("Puesto 1", tools, "Sin permiso", 23)
	await process_frame
	var vibecode := _find_button(dialog, "¡VIVE CODEAR!")
	_check(vibecode.disabled and vibecode.tooltip_text == "Sin permiso", "blocked vibecode")
	_check(dialog._feedback.text == "Sin permiso", "blocked reason is visible in feedback")
	_check(vibecode.get_script() == load("res://game/presentation/menus/scripts/juicy_button.gd"), "vibecode is a menu button")
	_check(dialog._wallet_balance == 23, "wallet is kept")
	var title: Node = dialog._content.find_child("TitleLogo", true, false)
	_check(title.get_script() == load("res://game/presentation/menus/scripts/title_logo.gd") and title.first_word == "Puesto 1", "computer title is the menu logo")
	var column: Node = dialog._content.find_child("ToolColumn", true, false)
	var icon: Node = column.find_child("TitleIcon", true, false)
	_check(icon.kind == 1 and icon.tile_color == dialog.TITLE_TILES[1], "tool tile matches its tier")
	var name_label := column.find_child("Name", true, false) as Label
	var effect_label := column.find_child("Effect", true, false) as Label
	var price_label := column.find_child("Price", true, false) as Label
	_check(name_label != null and name_label.text == "Vibex", "tool column shows visible Name label")
	_check(effect_label != null and effect_label.text == "Avance ×2.5 · zona +20%", "tool column shows visible Effect label")
	_check(price_label != null and price_label.text.contains("50 lucas") and price_label.text.contains("/ 5 días"),
		"tool column shows recurring price with currency and '/ 5 días'")
	var tool := _find_button(dialog, "Instalar")
	_check(tool.custom_minimum_size.y >= 48.0, "install button meets >=48 px height target (got %.1f)" % tool.custom_minimum_size.y)
	_check(root.gui_get_focus_owner() == tool, "blocked computer menu focuses first enabled actionable button")
	_check(tool.tooltip_text.contains("Vibex") and tool.tooltip_text.contains("50 lucas") and tool.tooltip_text.contains("/ 5 días"),
		"install tooltip shows name, currency and period (got '%s')" % tool.tooltip_text)
	await process_frame
	_click(tool)
	_check(actions[-1] == [&"install_tool", 2], "install emits the tier")
	var four: Array[Dictionary] = [
		{"tier": 1, "name": "Optical Studio con Copassanger", "effect": "Avance ×1 · zona base", "price": 80, "available": true, "selected": true, "renewal_day": 4},
		{"tier": 2, "name": "OpenVibe", "effect": "Avance ×1.5 · zona +10%", "price": 150, "available": true, "selected": false, "renewal_day": 4},
		{"tier": 3, "name": "Vibex", "effect": "Avance ×2.5 · zona +20%", "price": 300, "available": true, "selected": false, "renewal_day": 4},
		{"tier": 4, "name": "Pointer con Clawd", "effect": "Avance ×5 · zona +30%", "price": 1000, "available": false, "reason": "Enterprise requerido", "renewal_day": 4},
	]
	dialog.show_computer("Equipo de oficina", four, "Ana está trabajando en este equipo", 23, true, "Ana")
	await process_frame
	var enter := _find_button(dialog, "Ver a Ana trabajar")
	_check(enter != null and not enter.disabled, "watch path labels button 'Ver a Ana trabajar' and is enabled")
	_check(dialog._feedback.text == "Ana está trabajando en este equipo", "occupied station shows busy reason in feedback")
	_check(root.gui_get_focus_owner() == enter, "computer dialog focuses primary actionable button on open")
	enter.pressed.emit()
	_check(actions[-1] == [&"watch_work", null], "watch emits")
	var columns: Array[Node] = []
	for node in dialog._content.find_child("ToolColumns", true, false).get_children():
		columns.append(node)
	_check(columns.size() == 4, "four tool columns")
	await process_frame
	var view: Rect2 = dialog.get_viewport_rect()
	var panel_rect: Rect2 = dialog._panel.get_global_rect()
	_check(panel_rect.position.x >= -1.0 and panel_rect.end.x <= view.end.x + 1.0, "panel stays on screen")
	var row: Control = dialog._content.find_child("ToolColumns", true, false)
	_check(row.get_global_rect().end.x <= panel_rect.end.x + 1.0, "tiles stay inside the panel")
	var title_rect: Rect2 = dialog._content.find_child("TitleLogo", true, false).get_global_rect()
	_check(title_rect.end.x <= panel_rect.end.x + 1.0, "title stays inside the panel")
	for level in 4:
		var tile := columns[level].find_child("TitleIcon", true, false) as Control
		_check(tile.kind == level and tile.tile_color == dialog.TITLE_TILES[level], "tier %d tile" % level)
		var install := columns[level].find_child("Install", true, false) as Button
		_check(install.text == ["Instalada", "Instalar", "Instalar", "No disponible"][level], "tier %d label" % level)
		_check(install.custom_minimum_size.y >= 48.0, "tier %d install button >= 48 px" % level)
	var installed_icon := columns[0].find_child("TitleIcon", true, false) as Control
	var locked_icon := columns[3].find_child("TitleIcon", true, false) as Control
	_check(installed_icon.modulate.is_equal_approx(Color.WHITE), "installed tile is full color")
	_check(locked_icon.modulate.r < 0.6 and locked_icon.modulate.g < 0.6, "locked tile is dim")
	_check((columns[0].find_child("State", true, false) as Label).text.begins_with("Instalada"), "installed state")
	_check((columns[1].find_child("State", true, false) as Label).text.begins_with("Disponible"), "available state")
	_check((columns[3].find_child("State", true, false) as Label).text == "Enterprise requerido", "locked reason")
	_check((columns[0].find_child("Install", true, false) as Button).disabled, "installed button disabled")
	_check((columns[3].find_child("Install", true, false) as Button).disabled, "locked button disabled")
	_check((columns[3].find_child("Install", true, false) as Button).tooltip_text == "Enterprise requerido", "locked tooltip")
	(columns[1].find_child("Install", true, false) as Button).pressed.emit()
	_check(actions[-1] == [&"install_tool", 2], "second install emits tier 2")
	var no_projects: Array[Dictionary] = []
	dialog.show_employee({"id": &"emp_2", "role": "administrative", "display_name": "Sol", "salary": 1, "status": "active", "admin_duty": "crews"}, no_projects, 0, 4)
	_check(dialog.visible, "Refresh conserva modal")
	var crews_btn := _find_button(dialog, "Asignar a Coordinación de equipo")
	_check(crews_btn != null, "admin crews duty has Spanish name")
	var has_crews_caption := false
	for node in dialog.find_children("*", "Label", true, false):
		if (node as Label).text.contains("Coordina reuniones"):
			has_crews_caption = true
	_check(has_crews_caption, "admin crews duty shows one-line explanation")
	var positive_deposit := _find_spin(dialog)
	positive_deposit.value = 3
	_find_button(dialog, "Depositar").pressed.emit()
	_check(actions[-1] == [&"deposit", 3], "admin deposit")
	var locked := 0
	for node in dialog.find_children("*", "Label", true, false):
		if (node as Label).text.contains("requiere Enterprise"):
			locked += 1
	_check(locked == 1, "operations stays locked")
	dialog.show_employee({"id": &"emp_2", "role": "administrative", "display_name": "Sol", "salary": 1, "status": "active", "operations_unlocked": true}, no_projects, 0, 4)
	var operations := _find_button(dialog, "Asignar a Operaciones")
	_check(operations != null, "admin operations duty has Spanish name")
	var has_ops_caption := false
	for node in dialog.find_children("*", "Label", true, false):
		if (node as Label).text.contains("nómina"):
			has_ops_caption = true
	_check(has_ops_caption, "admin operations duty shows one-line explanation")
	operations.pressed.emit()
	_check(actions[-1] == [&"assign_duty", &"operations"], "operations duty")
	dialog.close_dialog()
	_check(closures.size() == 2 and not dialog.visible, "close emits once per open")
	dialog.close_dialog()
	_check(closures.size() == 2, "Cerrar oculto no emite de nuevo")
	if _failures > 0:
		quit(1)
		return
	print("PASS test_office_actions")
	quit()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL test_office_actions: %s" % message)


func _find_button(dialog: Control, text: String) -> Button:
	for node: Node in dialog.find_children("*", "Button", true, false):
		if (node as Button).text == text:
			return node as Button
	return null


func _find_button_containing(dialog: Control, text: String) -> Button:
	for node: Node in dialog.find_children("*", "Button", true, false):
		if (node as Button).text.contains(text):
			return node as Button
	return null


func _find_spin(dialog: Control) -> SpinBox:
	return dialog.find_children("*", "SpinBox", true, false)[0] as SpinBox


func _click(button: Button) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = button.get_global_rect().get_center()
	event.pressed = true
	root.push_input(event, true)
	var release := event.duplicate() as InputEventMouseButton
	release.pressed = false
	root.push_input(release, true)
