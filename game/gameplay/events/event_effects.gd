class_name EventEffects
extends RefCounted
## Applies the staff and quality effects of the unexpected events (#164, CON-026).
##
## [UnexpectedEvents] only schedules events and answers effect queries. This
## class is the one place that turns those answers into changes, so the HUD
## notice and the rules agree:
##
## - employee absence: [CompanyState] adds no work for the absent employee (the
##   salary is still paid, because payroll never reads the event);
## - AI outage: [CompanyState] works every station at the contingency factor;
## - requirements change: the event's quality delta is applied to the affected
##   project when the event starts and taken back when it ends.
##
## Nothing here is saved. A loaded game calls [method adopt_active_events] so an
## event restored mid-way still reverts its quality change.

var _events: UnexpectedEvents = null
var _contracts: ContractsState = null
## Project id -> quality the event actually changed (clamping can make it smaller
## than the configured delta).
var _applied: Dictionary[StringName, float] = {}


func _init(events: UnexpectedEvents, company: CompanyState, contracts: ContractsState) -> void:
	_events = events
	_contracts = contracts
	company.use_event_effects(events.is_ai_outage_active, events.is_employee_absent)
	events.event_started.connect(_on_event_started)
	events.event_ended.connect(_on_event_ended)


## After a load: the saved contract already carries the quality change of a
## requirements change that is still active, so remember it to take it back.
func adopt_active_events() -> void:
	_applied.clear()
	var project_id: StringName = _events.get_requirements_project_id()
	if project_id != UnexpectedEvents.NO_ID:
		_applied[project_id] = _events.get_project_quality_delta(project_id)


func _on_event_started(event_id: StringName) -> void:
	if event_id != UnexpectedEvents.EVENT_REQUIREMENTS_CHANGE:
		return
	var project_id: StringName = _events.get_requirements_project_id()
	var before: float = _contracts.get_quality(project_id)
	if _contracts.apply_quality_delta(project_id, _events.get_project_quality_delta(project_id)):
		_applied[project_id] = _contracts.get_quality(project_id) - before


func _on_event_ended(event_id: StringName) -> void:
	if event_id != UnexpectedEvents.EVENT_REQUIREMENTS_CHANGE:
		return
	for project_id: StringName in _applied:
		_contracts.apply_quality_delta(project_id, -_applied[project_id])
	_applied.clear()
