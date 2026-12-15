extends RefCounted

signal employee_assigned(employee_id: StringName, project_id: StringName)

var _company: CompanyState
var _phone: Control
var _audio: Node
var _can_interact: Callable = Callable()
var _refresh_queued := false
var _refreshed_frame := -1


func _init(company: CompanyState, phone: Control, audio: Node, can_interact: Callable = Callable()) -> void:
	_company = company
	_phone = phone
	_audio = audio
	_can_interact = can_interact
	_phone.hire_requested.connect(_hire)
	_phone.fire_requested.connect(_fire)
	_phone.assign_requested.connect(_assign)
	_phone.tool_change_requested.connect(_change_tool)
	_company.team_changed.connect(_queue_refresh)


## A hire, an assignment and the minute's work can each emit team_changed in one
## frame (A02-025). The first refreshes at once, because callers read the phone
## right after a hire; the rest share one refresh at the end of the frame.
func _queue_refresh() -> void:
	var frame := Engine.get_process_frames()
	if _refreshed_frame != frame:
		_refreshed_frame = frame
		refresh()
	elif not _refresh_queued:
		_refresh_queued = true
		_flush_refresh.call_deferred()


func _flush_refresh() -> void:
	_refresh_queued = false
	refresh()


func refresh() -> void:
	var before: Dictionary = _phone.get_team()
	var candidates := _company.get_candidates()
	var employees := _company.get_employees()
	var stations := _company.get_stations()
	for entry: Dictionary in before["candidates"]:
		if not _has_entry(candidates, entry["id"]):
			_phone.remove_candidate(entry["id"])
	for entry: Dictionary in before["employees"]:
		if not _has_entry(employees, entry["id"]):
			_phone.remove_employee(entry["id"])
	for entry: Dictionary in before["stations"]:
		if not _has_entry(stations, entry["id"]):
			_phone.remove_station(entry["id"])
	for entry: Dictionary in candidates:
		_phone.show_candidate(entry["id"], entry["display_name"], entry["role"], entry["level"], entry["salary"], entry["attributes"])
	for entry: Dictionary in stations:
		var label := "Portátil de casa" if entry["id"] == &"computer" else "Estación %s" % entry["id"]
		_phone.show_station(entry["id"], label, int(entry["tier"]) - 1, entry["free"])
	var working := 0
	var project_ids: Array[StringName] = []
	for project: Dictionary in before["projects"]:
		project_ids.append(project["id"])
	for entry: Dictionary in employees:
		_phone.show_employee(entry["id"], entry["display_name"], entry["role"], entry["level"], entry["salary"], entry["station_id"], entry["project_id"], entry["status"], entry["attributes"],
			_team_extras(entry, project_ids))
		if entry["status"] == CompanyState.STATUS_WORKING:
			working += 1
	_phone.set_hiring_capacity(_company.get_hiring_capacity())
	_audio.set_working_employees(working)


## What the Crews team card shows besides the phone's own data: worked hours (the only
## experience readout until a level model exists) and an ETA per assignable project, so the
## player sees it before choosing who gets which project. Only developers can produce.
func _team_extras(entry: Dictionary, project_ids: Array[StringName]) -> Dictionary:
	var etas: Dictionary = {}
	if entry["role"] == CompanyState.ROLE_DEVELOPMENT:
		for project_id in project_ids:
			etas[project_id] = _company.format_project_eta(entry["id"], project_id)
	return {"experience_hours": float(entry["experience"]), "project_etas": etas}


func _is_available() -> bool:
	return not _can_interact.is_valid() or bool(_can_interact.call())


# The player's own requests refresh at once, whatever team_changed coalesced this
# frame: the phone shows the answer to the tap that asked for it.
func _hire(id: StringName) -> void:
	if _is_available():
		_company.hire(id)
	refresh()


func _fire(id: StringName) -> void:
	if _is_available():
		_company.fire(id)
	refresh()


func _assign(id: StringName, project: StringName) -> void:
	if _is_available() and _company.assign(id, project) and project != &"":
		employee_assigned.emit(id, project)
	refresh()


func _change_tool(station: StringName, level: int) -> void:
	if _is_available():
		_company.change_tool(station, level + 1)
	refresh()


func _has_entry(entries: Array[Dictionary], id: StringName) -> bool:
	for entry: Dictionary in entries:
		if entry["id"] == id:
			return true
	return false
