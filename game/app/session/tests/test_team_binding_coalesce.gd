extends SceneTree
## team_changed fired several times in one frame refreshes the phone's team at
## most twice: the first change at once, the rest together at the end of the
## frame (T-220: A02-025).
## Run: godot --headless --path . -s res://game/app/session/tests/test_team_binding_coalesce.gd

const TeamBinding = preload("res://game/app/session/team_binding.gd")


class PhoneStub:
	extends Control
	signal hire_requested(id: StringName)
	signal fire_requested(id: StringName)
	signal assign_requested(id: StringName, project: StringName)
	signal tool_change_requested(station: StringName, level: int)
	var refreshes := 0

	func get_team() -> Dictionary:
		refreshes += 1
		return {"candidates": [], "employees": [], "stations": [], "projects": []}

	func remove_candidate(_id: StringName) -> void:
		pass

	func remove_employee(_id: StringName) -> void:
		pass

	func remove_station(_id: StringName) -> void:
		pass

	func show_candidate(_id: StringName, _name: String, _role: StringName, _level: StringName, _salary: int, _attributes: Dictionary) -> void:
		pass

	func show_station(_id: StringName, _label: String, _tier: int, _free: bool) -> void:
		pass

	func show_employee(_id: StringName, _name: String, _role: StringName, _level: StringName, _salary: int, _station: StringName, _project: StringName, _status: StringName, _attributes: Dictionary, _extras: Dictionary = {}) -> void:
		pass

	func set_hiring_capacity(_capacity: int) -> void:
		pass


class AudioStub:
	extends Node

	func set_working_employees(_count: int) -> void:
		pass


var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var economy := EconomyState.new(1000)
	var progression := CompanyProgression.new(economy)
	var company := CompanyState.new(economy, progression, ContractsState.new())
	var phone := PhoneStub.new()
	root.add_child(phone)
	var audio := AudioStub.new()
	var binding: RefCounted = TeamBinding.new(company, phone, audio)
	await process_frame

	company.team_changed.emit()
	_check(phone.refreshes == 1, "the first team change of a frame refreshes at once (got %d)" % phone.refreshes)
	company.team_changed.emit()
	company.team_changed.emit()
	company.team_changed.emit()
	_check(phone.refreshes == 1, "later changes in the frame wait (got %d)" % phone.refreshes)
	await process_frame
	_check(phone.refreshes == 2, "four changes in one frame refresh twice, not four times (got %d)" % phone.refreshes)
	await process_frame
	company.team_changed.emit()
	_check(phone.refreshes == 3, "the next frame's first change refreshes at once (got %d)" % phone.refreshes)

	binding = null
	phone.free()
	audio.free()
	if _failures == 0:
		print("PASS test_team_binding_coalesce")
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL: %s" % message)
