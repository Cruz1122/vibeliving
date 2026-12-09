extends SceneTree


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
	dialog.show_employee({"role": "development", "display_name": "Ana", "salary": 12, "status": "active", "project_id": "p1"}, projects, -5, 10)
	assert(dialog.visible)
	var assign: Button = dialog._content.get_children().filter(func(node: Node) -> bool: return node is Button and node.text.contains("Demo"))[0]
	await process_frame
	_click(assign)
	assert(actions == [[&"assign_project", &"p2"]])
	assert(dialog.visible, "Emitir intención no cierra modal")
	var deposit: SpinBox = dialog._content.get_children().filter(func(node: Node) -> bool: return node is SpinBox)[0]
	deposit.value = 3
	var deposit_button: Button = dialog._content.get_children().filter(func(node: Node) -> bool: return node is Button and node.text == "Depositar")[0]
	deposit_button.pressed.emit()
	assert(actions[-1] == [&"deposit", 3])
	dialog.set_feedback("Compra fallida")
	assert(dialog._feedback.text == "Compra fallida")
	var tools: Array[Dictionary] = [{"tier": 2, "name": "Vibex", "price": 50, "available": true, "selected": false, "renewal_day": 4}]
	dialog.show_computer("Puesto 1", tools, "Sin permiso", 23)
	var vibecode: Button = dialog._content.get_children().filter(func(node: Node) -> bool: return node is Button and node.text == "Abrir Vibecode")[0]
	assert(vibecode.disabled and vibecode.tooltip_text == "Sin permiso")
	assert(dialog._wallet_balance == 23)
	assert(dialog._content.get_children().filter(func(node: Node) -> bool: return node is Label and node.text.contains("Acceso bloqueado: Sin permiso")).size() == 1)
	var tool := _find_button(dialog, "Instalar Vibex")
	await process_frame
	_click(tool)
	assert(actions[-1] == [&"install_tool", 2])
	var condition_tools: Array[Dictionary] = [{"tier": 3, "name": "Pointer", "price": 100, "available": false, "reason": "Enterprise requerido"}]
	dialog.show_computer("Puesto 1", condition_tools)
	assert(dialog._content.get_children().filter(func(node: Node) -> bool: return node is PanelContainer).size() == 1)
	assert(_find_button(dialog, "Instalar Pointer").disabled)
	var no_projects: Array[Dictionary] = []
	dialog.show_employee({"role": "administrative", "display_name": "Sol", "salary": 1, "status": "active", "admin_duty": "crews"}, no_projects, 0, 4)
	assert(dialog.visible, "Refresh conserva modal")
	var positive_deposit: SpinBox = dialog._content.get_children().filter(func(node: Node) -> bool: return node is SpinBox)[0]
	positive_deposit.value = 3
	dialog._content.get_children().filter(func(node: Node) -> bool: return node is Button and node.text == "Depositar")[0].pressed.emit()
	assert(actions[-1] == [&"deposit", 3])
	assert(dialog._content.get_children().filter(func(node: Node) -> bool: return node is Label and node.text.contains("requiere Enterprise")).size() == 1)
	dialog.show_employee({"role": "administrative", "display_name": "Sol", "salary": 1, "status": "active", "operations_unlocked": true}, no_projects, 0, 4)
	var operations: Button = dialog._content.get_children().filter(func(node: Node) -> bool: return node is Button and node.text == "Asignar a Operations")[0]
	operations.pressed.emit()
	assert(actions[-1] == [&"assign_duty", &"operations"])
	dialog.close_dialog()
	assert(closures.size() == 1 and not dialog.visible)
	dialog.close_dialog()
	assert(closures.size() == 1, "Cerrar oculto no emite de nuevo")
	quit()


func _find_button(dialog: Control, text: String) -> Button:
	for node: Node in dialog.find_children("*", "Button", true, false):
		if (node as Button).text == text:
			return node as Button
	return null


func _click(button: Button) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = button.get_global_rect().get_center()
	event.pressed = true
	root.push_input(event, true)
	var release := event.duplicate() as InputEventMouseButton
	release.pressed = false
	root.push_input(release, true)
