extends SceneTree
## Headless tests for the team view in Crews (#138, UIX-006): candidates, employees with
## station and project, hire / assign / fire / change tool intents, locked tool levels
## and the drawn tool icons.
## Run: godot --headless --path . -s res://game/presentation/phone/tests/test_team_view.gd

const PHONE_PATH := "res://game/presentation/phone/phone.tscn"
const VIEW_PATH := "res://game/presentation/phone/apps/team/team_view.tscn"
const PLAYGROUND_PATH := "res://game/presentation/phone/phone_playground.tscn"
const ToolIcon = preload("res://game/presentation/phone/apps/team/scripts/tool_icon.gd")
const ATTRS := {&"productivity": 70, &"social": 40, &"discipline": 55, &"scrolltok": 80}

var _failures: int = 0


func _initialize() -> void:
	await _test_lists()
	await _test_hire_needs_free_station()
	await _test_assign()
	await _test_fire_confirmation()
	await _test_tool_levels()
	await _test_tool_icons()
	await _test_view_decides_nothing()
	await _test_lives_in_crews()
	await _test_unknown_ids()
	await _test_layouts()
	await _test_playground_loop()
	if _failures == 0:
		print("test_team_view: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_lists() -> void:
	var phone: Control = await _phone_with_team()
	var view: Control = _view(phone)
	_check(_app(phone).is_team_open() and _app(phone).find_child("Subtitle", true, false).text != "", "open_team opens the team view inside Crews")
	for id in [&"k1", &"k2", &"k3"]:
		_check(view.get_card(&"candidate", id) != null, "candidate %s is listed" % id)
	var candidate: Node = view.get_card(&"candidate", &"k1")
	for text in ["Valentina Ríos", "Desarrollo · Junior", "Salario: 150 lukas/día", "Productividad 70", "Social 40", "Disciplina 55", "ScrollTok 80"]:
		_check(_has_text(candidate, text), "the candidate shows '%s'" % text)
	var employee: Node = view.get_card(&"employee", &"e1")
	for text in ["Ana Torres", "Desarrollo · Intermedio", "Estación: Estación 2", "Proyecto: Camila · Tablero de ventas", "Trabajando", "Salario: 300 lukas/día"]:
		_check(_has_text(employee, text), "the employee shows '%s'" % text)
	var idle: Node = view.get_card(&"employee", &"e2")
	_check(_has_text(idle, "Estación: Estación 3") and _has_text(idle, "Proyecto: Sin proyecto"), "an employee with no project says so, and still shows the station")
	phone.set_employee_status(&"e1", &"distracted")
	_check(_has_text(view.get_card(&"employee", &"e1"), "Distraído"), "set_employee_status changes the state shown")
	phone.set_employee_status(&"e1", &"inventado")
	_check(_has_text(view.get_card(&"employee", &"e1"), "inventado"), "an unknown state is shown as received")
	phone.show_candidate(&"k9", "Sin datos", &"", &"", -1, {})
	_check(_has_text(view.get_card(&"candidate", &"k9"), "Productividad —") and _has_text(view.get_card(&"candidate", &"k9"), "Salario: —"), "data that did not arrive shows a dash")
	_check(_has_text(view, "Estaciones libres: 1 de 4"), "the view says how many stations are free")
	phone.go_back()
	_check(phone.get_current_app() == &"crews" and not _app(phone).is_team_open(), "Back closes the team view and stays in Crews")
	phone.free()


func _test_hire_needs_free_station() -> void:
	var phone: Control = await _phone_with_team()
	var view: Control = _view(phone)
	var hired: Array = []
	phone.hire_requested.connect(func(id: StringName) -> void: hired.append(id))
	var hire_k1: Button = _button(view, &"candidate", &"k1", "Hire")
	_check(not hire_k1.disabled and hire_k1.text == "Contratar", "with a free station Contratar is on")
	hire_k1.pressed.emit()
	hire_k1.pressed.emit()
	_check(hired == [&"k1"], "Contratar emits hire_requested(candidate_id) exactly once")
	_check(hire_k1.disabled and hire_k1.text == "Enviando…", "the candidate waits pending")
	var hire_k2: Button = _button(view, &"candidate", &"k2", "Hire")
	_check(hire_k2.disabled and hire_k2.text == "Sin estación libre", "the only free station is taken by the request: the others say so in text")
	_check(_lock_visible(view.get_card(&"candidate", &"k2")), "and with a lock icon, not only a color")
	hire_k2.pressed.emit()
	_check(hired.size() == 1, "a disabled Contratar emits nothing")
	# The domain answers: the candidate leaves the list, an employee arrives, the station is taken.
	phone.remove_candidate(&"k1")
	phone.show_station(&"s4", "Estación 4", 0, false)
	phone.show_employee(&"e3", "Valentina Ríos", &"development", &"junior", 150, &"s4", &"", &"idle", ATTRS)
	_check(view.get_card(&"candidate", &"k1") == null and view.get_card(&"employee", &"e3") != null, "the hire shows only when the domain says so")
	_check(_button(view, &"candidate", &"k2", "Hire").disabled and _has_text(view, "Estaciones libres: 0 de 4"), "no free station: Contratar disabled")
	phone.show_station(&"s4", "Estación 4", 0, true)
	_check(not _button(view, &"candidate", &"k2", "Hire").disabled, "a station freed by the domain turns Contratar on again")
	phone.show_candidate(&"k2", "Bruno Díaz", &"development", &"intermediate", 300, ATTRS)
	_button(view, &"candidate", &"k2", "Hire").pressed.emit()
	phone.show_candidate(&"k2", "Bruno Díaz", &"development", &"intermediate", 300, ATTRS)
	_check(not _button(view, &"candidate", &"k2", "Hire").disabled, "show_candidate again is a refusal: it can be requested again")
	phone.free()


func _test_assign() -> void:
	var phone: Control = await _phone_with_team()
	var view: Control = _view(phone)
	var assigned: Array = []
	phone.assign_requested.connect(func(e: StringName, p: StringName) -> void: assigned.append([e, p]))
	var card: Node = view.get_card(&"employee", &"e2")
	_check(card.find_child("Project_c1", true, false) == null or not card.find_child("Project_c1", true, false).is_visible_in_tree(), "the project list is closed until Asignar")
	_button(view, &"employee", &"e2", "Assign").pressed.emit()
	var option: Button = card.find_child("Project_c1", true, false)
	_check(option != null and option.is_visible_in_tree() and not option.disabled, "Asignar lists the active projects")
	_check(card.find_child("Project_c2", true, false) == null, "a delivered project cannot be assigned (GDD, tabla 13: activo)")
	_check(card.find_child("Project_none", true, false) == null, "with no project there is no 'Sin proyecto' option")
	option.pressed.emit()
	option.pressed.emit()
	_check(assigned == [[&"e2", &"c1"]], "choosing a project emits assign_requested(employee_id, project_id) once")
	_check(_button(view, &"employee", &"e2", "Assign").disabled and _button(view, &"employee", &"e2", "Assign").text == "Enviando…", "the employee waits pending")
	_check(_has_text(view.get_card(&"employee", &"e2"), "Proyecto: Sin proyecto"), "the view does not assign by itself")
	phone.set_employee_status(&"e2", &"working")
	_check(_button(view, &"employee", &"e2", "Assign").disabled, "a status change is not the answer: still pending")
	phone.show_employee(&"e2", "Luis Mejía", &"development", &"junior", 150, &"s3", &"c1", &"working", ATTRS)
	_check(not _button(view, &"employee", &"e2", "Assign").disabled and _has_text(view.get_card(&"employee", &"e2"), "Proyecto: Camila · Tablero de ventas"), "show_employee is the answer: the new project is shown")
	_button(view, &"employee", &"e2", "Assign").pressed.emit()
	var current: Button = view.get_card(&"employee", &"e2").find_child("Project_c1", true, false)
	_check(current.disabled and _has_text(current, "Actual"), "the current project is marked 'Actual' in text")
	(view.get_card(&"employee", &"e2").find_child("Project_none", true, false) as Button).pressed.emit()
	_check(assigned[-1] == [&"e2", &""], "'Sin proyecto' asks to unassign with an empty project id")
	phone.free()


func _test_fire_confirmation() -> void:
	var phone: Control = await _phone_with_team()
	var view: Control = _view(phone)
	var fired: Array = []
	phone.fire_requested.connect(func(id: StringName) -> void: fired.append(id))
	_button(view, &"employee", &"e1", "Fire").pressed.emit()
	_check(fired.is_empty(), "Despedir alone emits nothing")
	var confirm: Button = _button(view, &"employee", &"e1", "ConfirmFire")
	_check(confirm.is_visible_in_tree() and _has_text(view.get_card(&"employee", &"e1"), "¿Despedir a Ana Torres? Su estación queda libre."), "Despedir asks for confirmation")
	_check(_button(view, &"employee", &"e1", "KeepEmployee").has_focus(), "the safe answer takes the focus")
	_button(view, &"employee", &"e1", "KeepEmployee").pressed.emit()
	_check(fired.is_empty() and not confirm.is_visible_in_tree(), "'No' closes the question without firing")
	_button(view, &"employee", &"e1", "Fire").pressed.emit()
	phone.go_back()
	_check(fired.is_empty() and not confirm.is_visible_in_tree() and _app(phone).is_team_open(), "Back closes the question first, without firing")
	_button(view, &"employee", &"e1", "Fire").pressed.emit()
	confirm.pressed.emit()
	confirm.pressed.emit()
	_check(fired == [&"e1"], "'Sí, despedir' emits fire_requested(employee_id) exactly once")
	_check(_button(view, &"employee", &"e1", "Fire").text == "Enviando…" and view.get_card(&"employee", &"e1") != null, "the employee stays, pending, until the domain removes it")
	phone.remove_employee(&"e1")
	_check(view.get_card(&"employee", &"e1") == null, "remove_employee takes the card off")
	phone.free()


func _test_tool_levels() -> void:
	var phone: Control = await _phone_with_team()
	var view: Control = _view(phone)
	var changes: Array = []
	phone.tool_change_requested.connect(func(s: StringName, level: int) -> void: changes.append([s, level]))
	var station: Node = view.get_card(&"station", &"s1")
	_check(_has_text(station, "Herramienta: I · Optical Studio con Copassanger"), "the station shows its tool")
	_button(view, &"station", &"s1", "ChangeTool").pressed.emit()
	var names: Array = ["I · Optical Studio con Copassanger", "II · OpenVibe", "III · Vibex", "IV · Pointer con Clawd"]
	var prices: Array = ["80 lukas / 5 días", "150 lukas / 5 días", "300 lukas / 5 días", "1 palo / 5 días"]
	for level in 4:
		var option: Button = station.find_child("Tool%d" % level, true, false)
		_check(option != null and _has_text(option, names[level]) and _has_text(option, prices[level]), "level %d shows its name and the GDD price (%s)" % [level, prices[level]])
	_check(_tool_state(station, 0) == "current" and _has_text(station.find_child("Tool0", true, false), "Actual"), "the current level says 'Actual' and cannot be chosen")
	_check(_tool_state(station, 1) == "open" and _tool_state(station, 2) == "open", "Startup: levels II and III can be chosen")
	_check(_tool_state(station, 3) == "locked" and _has_text(station.find_child("Tool3", true, false), "Bloqueado · Enterprise"), "Startup: level IV is locked and says why")
	_check(_lock_visible(station.find_child("Tool3", true, false)), "locked levels carry a lock icon, not only a color")
	phone.set_company_stage(&"freelancer")
	_check(_tool_state(station, 2) == "locked" and _has_text(station.find_child("Tool2", true, false), "Bloqueado · Startup"), "Freelancer: level III is locked")
	(station.find_child("Tool2", true, false) as Button).pressed.emit()
	_check(changes.is_empty(), "a locked level emits nothing")
	phone.set_company_stage(&"enterprise")
	_check(_tool_state(station, 3) == "open", "Enterprise: level IV opens")
	(station.find_child("Tool3", true, false) as Button).pressed.emit()
	(station.find_child("Tool3", true, false) as Button).pressed.emit()
	_check(changes == [[&"s1", 3]], "choosing a level emits tool_change_requested(station_id, level) once")
	_check(_tool_state(station, 1) == "pending" and _has_text(station.find_child("Tool3", true, false), "Enviando…"), "the station waits pending")
	_check(_has_text(station, "Herramienta: I · Optical Studio con Copassanger"), "and keeps showing the tool it has")
	phone.show_station(&"s1", "Tu estación", 3, false)
	_check(_has_text(station, "Herramienta: IV · Pointer con Clawd") and _tool_state(station, 3) == "current", "show_station is the answer")
	phone.show_station(&"s1", "Tu estación", -1, false)
	_check(_has_text(station, "Herramienta: Sin suscripción"), "a station without a paid tool says so")
	phone.free()


func _test_tool_icons() -> void:
	var shapes: Dictionary = {}
	for level in range(-1, 4):
		var icon: Control = ToolIcon.new()
		icon.level = level
		shapes[icon.get_shape()] = level
		icon.free()
	_check(shapes.size() == 5, "each tool level (and none) draws its own icon shape: %s" % [shapes.keys()])
	var phone: Control = await _phone_with_team()
	var station: Node = _view(phone).get_card(&"station", &"s1")
	_button(_view(phone), &"station", &"s1", "ChangeTool").pressed.emit()
	for level in 4:
		var icon: Node = station.find_child("Tool%d" % level, true, false).find_child("ToolIcon", true, false)
		_check(icon != null and icon.level == level, "option %d carries the icon of its level" % level)
	phone.free()


func _test_view_decides_nothing() -> void:
	var phone: Control = await _phone_with_team()
	var view: Control = _view(phone)
	var before: Dictionary = phone.get_team()
	_button(view, &"candidate", &"k1", "Hire").pressed.emit()
	_button(view, &"employee", &"e1", "Fire").pressed.emit()
	_button(view, &"employee", &"e1", "ConfirmFire").pressed.emit()
	_button(view, &"station", &"s3", "ChangeTool").pressed.emit()
	(view.get_card(&"station", &"s3").find_child("Tool1", true, false) as Button).pressed.emit()
	var after: Dictionary = phone.get_team()
	_check(after["candidates"].size() == before["candidates"].size() and after["employees"].size() == before["employees"].size(), "intents add or remove nobody")
	_check(after["stations"][2]["tool_level"] == 0 and after["stations"][2]["free"] == before["stations"][2]["free"], "intents change no tool and no station")
	phone.free()


func _test_lives_in_crews() -> void:
	var phone: Control = (load(PHONE_PATH) as PackedScene).instantiate()
	root.add_child(phone)
	await process_frame
	_check(phone.APP_IDS.size() == 6 and not phone.APP_IDS.has(&"team"), "no new icon on the home screen")
	phone.open_app(&"chateo")
	_check(_app(phone).find_child("TeamRow", true, false) == null, "Chateo does not show the team row")
	phone.open_app(&"crews")
	var row: Button = _app(phone).find_child("TeamRow", true, false)
	_check(row != null, "Crews shows the team row on top of its chats (OQ-14)")
	row.pressed.emit()
	_check(_app(phone).is_team_open(), "the row opens the team view")
	_check(_has_text(_view(phone), "Sin candidatos hoy. Podrás contratar desde Startup."), "an empty team view says why in Freelancer")
	phone.go_home()
	phone.open_team()
	_check(phone.get_current_app() == &"crews" and _app(phone).is_team_open(), "open_team() opens Crews on the team view")
	phone.free()


func _test_unknown_ids() -> void:
	var phone: Control = await _phone_with_team()
	phone.remove_candidate(&"nope")
	phone.remove_employee(&"nope")
	phone.remove_station(&"nope")
	phone.set_employee_status(&"nope", &"working")
	phone.set_company_stage(&"galactic")
	_check(phone.get_team()["stage"] == &"galactic", "an unknown stage is kept as received (warning)")
	_check(_tool_state(_view(phone).get_card(&"station", &"s1"), 2) == "locked", "and unlocks nothing beyond Freelancer")
	phone.show_employee(&"e9", "Sin estación", &"development", &"junior", 150, &"zz", &"zz", &"idle", ATTRS)
	_check(_has_text(_view(phone).get_card(&"employee", &"e9"), "Estación: —") and _has_text(_view(phone).get_card(&"employee", &"e9"), "Proyecto: —"), "an unknown station or project shows a dash")
	phone.free()


func _test_layouts() -> void:
	var phone: Control = await _phone_with_team()
	phone.show_employee(&"long", "Maximiliano de la Santísima Trinidad Restrepo Orozco", &"coordination", &"senior", 1234567, &"s2", &"c1", &"off_shift", ATTRS)
	phone.show_station(&"s9", "Estación del rincón junto a la ventana que no abre", 3, true)
	await process_frame
	var view: Control = _view(phone)
	_button(view, &"employee", &"long", "Assign").pressed.emit()
	_button(view, &"station", &"s9", "ChangeTool").pressed.emit()
	await process_frame
	await process_frame
	var screen: Rect2 = view.get_global_rect()
	var header := _app(phone).find_child("Header", true, false) as Control
	_check(screen.position.y >= header.get_global_rect().end.y - 0.5, "the view starts below the header")
	_check(screen.size.x > 300.0 and screen.end.x <= phone.get_global_rect().end.x + 0.5, "the view fits inside the phone")
	for kind_id in [[&"employee", &"long"], [&"station", &"s9"], [&"candidate", &"k1"]]:
		var card: Node = view.get_card(kind_id[0], kind_id[1])
		_check(_overflow(card, screen) == "", "nothing on %s is wider than the screen: %s" % [kind_id, _overflow(card, screen)])
	_app(phone).close_team()
	_app(phone).open_team()
	for i in 4:
		await process_frame
	_check((view.find_child("TeamScroll", true, false) as ScrollContainer).scroll_vertical == 0, "the view opens at the top")
	_check(_app(phone).find_child("ChatsBack", true, false).has_focus(), "with the focus on its back button")
	phone.free()
	for box in [Vector2(2520, 1080), Vector2(1920, 1200), Vector2(1920, 1080)]:
		var holder := Control.new()
		holder.size = box
		root.add_child(holder)
		var playground: Control = (load(PLAYGROUND_PATH) as PackedScene).instantiate()
		holder.add_child(playground)
		playground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		await process_frame
		await process_frame
		_check(playground.size == box and _overflow(playground.get_node("Center/Row"), Rect2(Vector2.ZERO, box), true) == "", "the playground fits %s: %s" % [box, _overflow(playground.get_node("Center/Row"), Rect2(Vector2.ZERO, box), true)])
		holder.free()
		var holder_view := Control.new()
		holder_view.size = box
		root.add_child(holder_view)
		var alone: Control = (load(VIEW_PATH) as PackedScene).instantiate()
		holder_view.add_child(alone)
		alone.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		alone.set_team({})
		await process_frame
		_check(alone.size == box, "the view opens alone and fills %s" % box)
		holder_view.free()


func _test_playground_loop() -> void:
	var playground: Control = (load(PLAYGROUND_PATH) as PackedScene).instantiate()
	root.add_child(playground)
	await process_frame
	var phone: Control = playground.get_node("%Phone")
	playground.get_node("TeamStub").answer_delay = 0.0
	playground.get_node("PhoneStateStub").answer_delay = 0.0
	playground.get_node("ContractsStub").answer_delay = 0.0
	# An accepted offer gives an active project to assign (contracts stub, #135).
	phone.open_contracts()
	var offer: StringName = phone.get_contract_offers()[0]["id"]
	(_app(phone).find_child("ContractsView", true, false).get_card(&"offer", offer).find_child("Accept", true, false) as Button).pressed.emit()
	await process_frame
	playground.get_node("%OpenTeam").pressed.emit()
	await process_frame
	var view: Control = _view(phone)
	_check(view != null and phone.get_team()["candidates"].size() == 3, "playground: the team view opens with 3 candidates of the day")
	var candidate: StringName = phone.get_team()["candidates"][0]["id"]
	var employees_before: int = phone.get_team()["employees"].size()
	_button(view, &"candidate", candidate, "Hire").pressed.emit()
	await process_frame
	_check(phone.get_team()["employees"].size() == employees_before + 1, "playground: hire")
	var employee: StringName = phone.get_team()["employees"][-1]["id"]
	_button(view, &"employee", employee, "Assign").pressed.emit()
	var project: Node = view.get_card(&"employee", employee).find_child("Project_*", true, false)
	_check(project != null, "playground: there is an active project to assign")
	if project != null:
		(project as Button).pressed.emit()
		await process_frame
		_check(phone.get_team()["employees"][-1]["project_id"] != &"", "playground: assign")
	var station: StringName = phone.get_team()["stations"][0]["id"]
	_button(view, &"station", station, "ChangeTool").pressed.emit()
	(view.get_card(&"station", station).find_child("Tool1", true, false) as Button).pressed.emit()
	await process_frame
	_check(phone.get_team()["stations"][0]["tool_level"] == 1, "playground: change the tool")
	_button(view, &"employee", employee, "Fire").pressed.emit()
	_button(view, &"employee", employee, "ConfirmFire").pressed.emit()
	await process_frame
	_check(phone.get_team()["employees"].size() == employees_before, "playground: fire")
	playground.free()


# --- Helpers ---------------------------------------------------------------------

## Startup phone: 4 stations (only s4 free), 3 candidates, two employees (e1 on c1,
## e2 idle), an active (c1) and a delivered (c2) project. Team view open.
func _phone_with_team() -> Control:
	var phone: Control = (load(PHONE_PATH) as PackedScene).instantiate()
	root.add_child(phone)
	await process_frame
	phone.set_company_stage(&"startup")
	phone.show_contract(&"c1", "Camila", "Tablero de ventas", 200, "Día 4", 20, 5, 70, 1, &"active")
	phone.show_contract(&"c2", "Gladys", "Otro tablero", 200, "Día 2", 20, 20, 70, 1, &"delivered")
	phone.show_station(&"s1", "Tu estación", 0, false)
	phone.show_station(&"s2", "Estación 2", 1, false)
	phone.show_station(&"s3", "Estación 3", 0, false)
	phone.show_station(&"s4", "Estación 4", 0, true)
	phone.show_candidate(&"k1", "Valentina Ríos", &"development", &"junior", 150, ATTRS)
	phone.show_candidate(&"k2", "Bruno Díaz", &"development", &"intermediate", 300, ATTRS)
	phone.show_candidate(&"k3", "Sara Gil", &"development", &"junior", 150, ATTRS)
	phone.show_employee(&"e1", "Ana Torres", &"development", &"intermediate", 300, &"s2", &"c1", &"working", ATTRS)
	phone.show_employee(&"e2", "Luis Mejía", &"development", &"junior", 150, &"s3", &"", &"idle", ATTRS)
	phone.open_team()
	await process_frame
	return phone


func _app(phone: Control) -> Control:
	return phone.get_node("%Content").get_child(1) as Control


func _view(phone: Control) -> Control:
	return _app(phone).find_child("TeamView", true, false) as Control


func _button(view: Control, kind: StringName, id: StringName, button_name: String) -> Button:
	return view.get_card(kind, id).find_child(button_name, true, false) as Button


## "current", "locked", "pending" or "open" for the tool option [param level].
func _tool_state(station: Node, level: int) -> String:
	var option: Button = station.find_child("Tool%d" % level, true, false)
	if option == null:
		return "missing"
	if _has_text(option, "Actual"):
		return "current"
	if _has_text(option, "Bloqueado", true):
		return "locked"
	if option.disabled:
		return "pending"
	return "open"


func _lock_visible(node: Node) -> bool:
	if node == null:
		return false
	var lock: Node = node.find_child("Lock", true, false)
	return lock != null and lock.is_visible_in_tree()


func _has_text(node: Node, text: String, prefix: bool = false) -> bool:
	if node == null:
		return false
	if node is CanvasItem and not node.visible:
		return false
	if (node is Label or node is Button) and (node.text == text or (prefix and node.text.begins_with(text))):
		return true
	for child in node.get_children():
		if _has_text(child, text, prefix):
			return true
	return false


## Name of the first visible Control that sticks out of [param area] ("" if none).
func _overflow(node: Node, area: Rect2, vertical: bool = false, depth: int = 0) -> String:
	if node is Control and node.is_visible_in_tree():
		var rect: Rect2 = node.get_global_rect()
		if rect.position.x < area.position.x - 0.5 or rect.end.x > area.end.x + 0.5:
			return String(node.name)
		if vertical and depth < 2 and (rect.position.y < area.position.y - 0.5 or rect.end.y > area.end.y + 0.5):
			return String(node.name)
	if vertical and depth >= 2:
		return ""
	for child in node.get_children():
		var found: String = _overflow(child, area, vertical, depth + 1)
		if found != "":
			return found
	return ""


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
