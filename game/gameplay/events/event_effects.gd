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
## It is a save provider (section `event_effects`) that keeps the quality each
## requirements change really took, so a change clamped at 0 or 100 gives back only
## that after a load. A save without the section (v1.0.0) falls back to the
## configured delta. After a load call [method adopt_active_events].

const SAVE_KEY_APPLIED: String = "applied"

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
## requirements change that is still active, so remember the amount to take back
## (the saved one, else the configured delta) and drop anything stale.
func adopt_active_events() -> void:
	var project_id: StringName = _events.get_requirements_project_id()
	var amount: float = _applied.get(project_id, _events.get_project_quality_delta(project_id))
	_applied.clear()
	if project_id != UnexpectedEvents.NO_ID:
		_applied[project_id] = amount


## Save provider: the quality each active requirements change really took.
func to_save() -> Dictionary:
	return {SAVE_KEY_APPLIED: _applied.duplicate()}


## Replaces the amounts with [param data] from `to_save()`. Returns false, changing
## nothing, for other keys or a project id and amount of the wrong type.
func from_save(data: Dictionary) -> bool:
	var saved: Variant = data.get(SAVE_KEY_APPLIED)
	if data.size() != 1 or not (saved is Dictionary):
		return false
	var restored: Dictionary[StringName, float] = {}
	for project_id: Variant in saved:
		var amount: Variant = saved[project_id]
		if not (project_id is StringName) or not (amount is float) or not is_finite(amount):
			return false
		restored[project_id] = amount
	_applied = restored
	return true


func _on_event_started(event_id: StringName) -> void:
	if event_id != UnexpectedEvents.EVENT_REQUIREMENTS_CHANGE:
		return
	var project_id: StringName = _events.get_requirements_project_id()
	var before: float = _contracts.get_quality(project_id)
	if _contracts.apply_negotiated_change(project_id, &"quality", _events.get_project_quality_delta(project_id)):
		_applied[project_id] = _contracts.get_quality(project_id) - before


func _on_event_ended(event_id: StringName) -> void:
	if event_id != UnexpectedEvents.EVENT_REQUIREMENTS_CHANGE:
		return
	# Negotiable statuses include late: the day change makes a contract late
	# before the event ends, and the change must still be taken back.
	for project_id: StringName in _applied:
		_contracts.apply_negotiated_change(project_id, &"quality", -_applied[project_id])
	_applied.clear()
