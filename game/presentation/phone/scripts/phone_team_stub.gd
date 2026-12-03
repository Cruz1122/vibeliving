extends Node
## Simulated team for the phone playground and tests (#138). It imitates what R1 would
## forward from R2's employees and tools (#118, #119) and answers the intents as if the
## domain had accepted them. NO domain rules: no salaries charged, no subscriptions, no
## productivity. Discard it when R2's employees and tools exist.

## Emitted for every call or intent, for on-screen logs.
signal logged(description: String)

## Placeholder candidates: [name, role, level, salary, productivity, social, discipline,
## scrolltok]. Names and numbers are not content nor balance.
const FAKE_CANDIDATES := [
	["Valentina Ríos", &"development", &"junior", 150, 55, 70, 40, 85],
	["Bruno Díaz", &"development", &"intermediate", 300, 72, 35, 66, 50],
	["Sara Gil", &"development", &"junior", 150, 48, 62, 80, 30],
	["Mateo Cárdenas", &"coordination", &"intermediate", 300, 40, 88, 60, 45],
	["Lucía Patiño", &"acquisition", &"senior", 550, 60, 92, 75, 20],
	["Iván Restrepo", &"development", &"senior", 550, 90, 30, 50, 70],
]
const STAGES: Array[StringName] = [&"freelancer", &"startup", &"enterprise"]

## Seconds before the stub answers an intent, so the pending state can be seen.
@export var answer_delay: float = 0.0

var _phone: Node = null
var _stage: int = 1
var _next_candidate: int = 0
var _next_employee: int = 2
var _next_station: int = 5


func bind_phone(phone: Node) -> void:
	_phone = phone
	phone.set_company_stage(STAGES[_stage])
	phone.show_station(&"s1", "Tu estación", 0, false)
	phone.show_station(&"s2", "Estación 2", 1, false)
	phone.show_station(&"s3", "Estación 3", 0, true)
	phone.show_station(&"s4", "Estación 4", 0, true)
	phone.show_employee(&"e1", "Ana Torres", &"development", &"intermediate", 300, &"s2", &"", &"working",
		{&"productivity": 74, &"social": 50, &"discipline": 38, &"scrolltok": 90})
	new_candidates()
	phone.hire_requested.connect(_on_hire)
	phone.assign_requested.connect(_on_assign)
	phone.fire_requested.connect(_on_fire)
	phone.tool_change_requested.connect(_on_tool)


## A new day: the candidates left are replaced by three new ones.
func new_candidates() -> void:
	for candidate in _phone.get_team()["candidates"]:
		_phone.remove_candidate(candidate["id"])
	for i in 3:
		var data: Array = FAKE_CANDIDATES[_next_candidate % FAKE_CANDIDATES.size()]
		_next_candidate += 1
		_phone.show_candidate(StringName("k%d" % _next_candidate), data[0], data[1], data[2], data[3],
			{&"productivity": data[4], &"social": data[5], &"discipline": data[6], &"scrolltok": data[7]})
	logged.emit("(stub) 3 candidatos nuevos")


## Freelancer -> Startup -> Enterprise -> Freelancer, to see the locked tool levels.
func next_stage() -> void:
	_stage = (_stage + 1) % STAGES.size()
	_phone.set_company_stage(STAGES[_stage])
	logged.emit("(stub) set_company_stage(&\"%s\")" % STAGES[_stage])


## The "domain" installs one more free station.
func add_station() -> void:
	var station_id := StringName("s%d" % _next_station)
	_phone.show_station(station_id, "Estación %d" % _next_station, 0, true)
	_next_station += 1
	logged.emit("(stub) show_station(&\"%s\", …, libre)" % station_id)


func _on_hire(candidate_id: StringName) -> void:
	logged.emit("hire_requested(&\"%s\")" % candidate_id)
	await _wait()
	var candidate: Dictionary = _find(&"candidates", candidate_id)
	var station: Dictionary = {}
	for entry in _phone.get_team()["stations"]:
		if entry["free"]:
			station = entry
			break
	if candidate.is_empty() or station.is_empty():
		if not candidate.is_empty():   # refused: shown again
			_phone.show_candidate(candidate_id, candidate["name"], candidate["role"], candidate["level"], candidate["salary"], candidate["attributes"])
		return
	_phone.remove_candidate(candidate_id)
	_phone.show_station(station["id"], station["label"], station["tool_level"], false)
	var employee_id := StringName("e%d" % _next_employee)
	_next_employee += 1
	_phone.show_employee(employee_id, candidate["name"], candidate["role"], candidate["level"], candidate["salary"], station["id"], &"", &"idle", candidate["attributes"])


func _on_assign(employee_id: StringName, project_id: StringName) -> void:
	logged.emit("assign_requested(&\"%s\", &\"%s\")" % [employee_id, project_id])
	await _wait()
	var employee: Dictionary = _find(&"employees", employee_id)
	if not employee.is_empty():
		_phone.show_employee(employee_id, employee["name"], employee["role"], employee["level"], employee["salary"],
			employee["station_id"], project_id, &"working" if project_id != &"" else &"idle", employee["attributes"])


func _on_fire(employee_id: StringName) -> void:
	logged.emit("fire_requested(&\"%s\")" % employee_id)
	await _wait()
	var employee: Dictionary = _find(&"employees", employee_id)
	if employee.is_empty():
		return
	var station: Dictionary = _find(&"stations", employee["station_id"])
	_phone.remove_employee(employee_id)
	if not station.is_empty():
		_phone.show_station(station["id"], station["label"], station["tool_level"], true)


func _on_tool(station_id: StringName, tool_level: int) -> void:
	logged.emit("tool_change_requested(&\"%s\", %d)" % [station_id, tool_level])
	await _wait()
	var station: Dictionary = _find(&"stations", station_id)
	if not station.is_empty():
		_phone.show_station(station_id, station["label"], tool_level, station["free"])


func _find(list: StringName, id: StringName) -> Dictionary:
	for entry in _phone.get_team()[list]:
		if entry["id"] == id:
			return entry
	return {}


func _wait() -> void:
	if answer_delay > 0.0 and is_inside_tree():
		await get_tree().create_timer(answer_delay).timeout
