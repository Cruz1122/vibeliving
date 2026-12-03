extends Node
## Simulated unexpected events and employees for the HUD events playground and tests
## (#189). It imitates what R1 would forward from R2: `event_started` / `event_ended`
## (#164) and the state of an employee with four bars, experience and the daily effect on
## quality (#166). It answers the panel's intents as if the domain had accepted them. NO
## domain rules: no event chances or effects, no bar rates, no experience gain, no
## quality formula. Discard it when R2's events and employees exist.

## Emitted for every call or intent, for on-screen logs.
signal logged(description: String)

## Seconds an event lasts in the playground (the real durations are game hours, OQ-13).
## # PROVISIONAL (playground only)
@export var event_seconds: float = 8.0
## Seconds before the stub answers an intent, so the pending state can be seen.
@export var answer_delay: float = 0.0

## Placeholder employees, not content nor balance.
var employees: Dictionary[StringName, Dictionary] = {
	&"e1": {
		"name": "Ana Torres", "role": &"development", "level": &"intermediate", "status": &"working",
		"salary": 300, "station_label": "Estación 2", "project_id": &"p1",
		"bars": {&"dopamine": 0.42, &"sleep": 0.35, &"stress": 0.78, &"rumination": 0.6},
		"experience": 0.35, "quality_effect": -2,
	},
	&"e2": {
		"name": "Iván Restrepo", "role": &"development", "level": &"senior", "status": &"distracted",
		"salary": 550, "station_label": "Estación 3", "project_id": &"",
		"bars": {&"dopamine": 0.8, &"sleep": 0.2, &"stress": 0.15, &"rumination": 1.0},
		"experience": 0.82, "quality_effect": 1,
	},
}
## Active projects the employees can take (placeholder).
var projects: Array = [
	{"id": &"p1", "label": "Gimnasio Músculo Fino · App de reservas"},
	{"id": &"p2", "label": "Tía Marta · Página de arepas"},
]

var _hud: Node = null


func bind_hud(hud: Node) -> void:
	_hud = hud
	hud.employee_assign_requested.connect(_on_assign)
	hud.employee_fire_requested.connect(_on_fire)
	hud.employee_panel_closed.connect(func(id: StringName) -> void: logged.emit("employee_panel_closed(&\"%s\")" % id))


## The player pressed E on [param employee_id] (R1 would call this from the world).
func interact(employee_id: StringName) -> void:
	if not employees.has(employee_id):
		return
	_hud.show_employee_panel(employee_id, state_of(employee_id))
	logged.emit("(stub) show_employee_panel(&\"%s\")" % employee_id)


func state_of(employee_id: StringName) -> Dictionary:
	var state: Dictionary = employees[employee_id].duplicate(true)
	state["projects"] = projects
	state["project_label"] = ""
	for project in projects:
		if project["id"] == state["project_id"]:
			state["project_label"] = project["label"]
	return state


## The "domain" starts an event and ends it after [member event_seconds].
func start_event(event_id: StringName, detail: String = "") -> void:
	_hud.show_event_started(event_id, detail)
	logged.emit("(stub) show_event_started(&\"%s\")" % event_id)
	if event_seconds > 0.0 and is_inside_tree():
		await get_tree().create_timer(event_seconds).timeout
		if is_instance_valid(_hud) and _hud.get_active_events().has(event_id):
			end_event(event_id)


func end_event(event_id: StringName) -> void:
	_hud.show_event_ended(event_id)
	logged.emit("(stub) show_event_ended(&\"%s\")" % event_id)


func _on_assign(employee_id: StringName, project_id: StringName) -> void:
	logged.emit("employee_assign_requested(&\"%s\", &\"%s\")" % [employee_id, project_id])
	await _wait()
	if not employees.has(employee_id):
		return
	employees[employee_id]["project_id"] = project_id
	employees[employee_id]["status"] = &"working" if project_id != &"" else &"idle"
	_hud.show_employee_panel(employee_id, state_of(employee_id))


func _on_fire(employee_id: StringName) -> void:
	logged.emit("employee_fire_requested(&\"%s\")" % employee_id)
	await _wait()
	employees.erase(employee_id)
	_hud.close_employee_panel()


func _wait() -> void:
	if answer_delay > 0.0 and is_inside_tree():
		await get_tree().create_timer(answer_delay).timeout
