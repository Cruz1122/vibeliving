extends SceneTree
## T-524 (VIB-001, OQ-20): with more than one active or late project needing work,
## opening a station lists them on the computer screen and starts the chosen one.
## Run: godot --headless --path . -s res://tests/integration/test_project_choice.gd

const MAIN := preload("res://game/app/app_root.tscn")
const INTRO_ID := &"intro_dashboard_chispazo"
const EXTRA_OFFERS: Array[ContractData] = [
	preload("res://game/content/contracts/freelancer/freelancer_02.tres"),
	preload("res://game/content/contracts/freelancer/freelancer_03.tres"),
]

var _failures := 0
var _save_path := "user://project_choice_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := MAIN.instantiate() as AppRoot
	app.save_path = _save_path
	root.add_child(app)
	var flow := app.get_node("SessionFlow")
	var ui := app.presentation_mount
	var title: Control = ui.get_node("TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(ui.get_node("CharacterCreator") as Control).confirm()
	(ui.get_node("IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	flow.events.from_save({"last_day": 999, "active": []})

	var phone: Control = ui.get_node("Phone")
	phone.linkedout_profile_submitted.emit()
	phone.contract_accept_requested.emit(INTRO_ID)
	var computer: Control = ui.get_node("ComputerScreen")

	# Single workable project: starts immediately without showing the picker.
	flow._open_computer(0)
	await process_frame
	_check(computer.is_session_running(), "one active project starts immediately")
	_check(not computer.is_project_picker_visible(), "one active project does not show the picker")
	_check(computer.get_contract_id() == INTRO_ID, "the single active project is loaded")
	computer.computer_close_requested.emit()
	await process_frame

	# Make INTRO_ID late with work left and a third contract late with no work left,
	# then accept a fresh active contract so active + late workable are both present.
	var done_late_id: StringName = _accept_extra(flow, EXTRA_OFFERS[1])
	flow.contracts.add_work(done_late_id, flow.contracts.get_work_required(done_late_id))
	var target_day: int = maxi(
		flow.contracts.get_deadline_day(INTRO_ID),
		flow.contracts.get_deadline_day(done_late_id),
	) + 1
	flow.contracts.advance_day(target_day)
	var active_id: StringName = _accept_extra(flow, EXTRA_OFFERS[0], target_day)
	_check(flow.contracts.get_status(active_id) == ContractsState.STATUS_ACTIVE, "fresh project is active")
	_check(flow.contracts.get_status(INTRO_ID) == ContractsState.STATUS_LATE \
		and flow.contracts.needs_development(INTRO_ID), "intro project is late with work left")
	_check(flow.contracts.get_status(done_late_id) == ContractsState.STATUS_LATE \
		and not flow.contracts.needs_development(done_late_id),
		"finished late project needs no development")

	# Open station with 2 workable projects: picker lists active first, then late with work left.
	flow._open_computer(0)
	await process_frame
	_check(computer.is_project_picker_visible(), "two workable projects open the project picker")
	_check(not computer.is_session_running(), "session waits for the player to pick a project")
	var choices: Array[Dictionary] = computer.get_project_choices()
	var ids: Array[StringName] = []
	for entry: Dictionary in choices:
		ids.append(entry["id"])
	_check(ids == [active_id, INTRO_ID], "picker lists active then late workable projects, got %s" % [ids])

	# Click the second project's button in the picker to start vibecoding it.
	var list: Node = computer.get_node("%ProjectList")
	var buttons: Array[Button] = []
	for child: Node in list.get_children():
		if child is Button:
			buttons.append(child as Button)
	_check(buttons.size() == 2, "picker shows two clickable buttons")
	var before_first: float = flow.contracts.get_work_done(active_id)
	var before_second: float = flow.contracts.get_work_done(INTRO_ID)
	if buttons.size() == 2:
		buttons[1].pressed.emit()
	await process_frame
	_check(not computer.is_project_picker_visible(), "picking a project closes the picker")
	_check(computer.is_session_running(), "picking the second project starts the session")
	_check(computer.get_contract_id() == INTRO_ID, "the computer loaded the second project")
	computer.attempt_requested.emit(_zone_middle(computer), VibecodingSession.NO_CROSSING)
	_check(flow.contracts.get_work_done(INTRO_ID) > before_second, "a hit adds work to the chosen second project")
	_check(is_equal_approx(flow.contracts.get_work_done(active_id), before_first), "the unchosen first project is untouched")

	computer.computer_close_requested.emit()
	await process_frame
	_check(computer.get_project_choices().is_empty(), "closing the computer clears project choices")

	app.free()
	DirAccess.remove_absolute(_save_path)
	if _failures == 0:
		print("PASS test_project_choice")
	quit(0 if _failures == 0 else 1)


func _accept_extra(flow: Node, data: ContractData, day: int = -1) -> StringName:
	if not flow.contracts.has_contract(data.id):
		flow.contracts.add_offer(flow._content.offer_definition(data))
	var accept_day: int = day if day > 0 else flow.session.clock.get_day()
	flow.contracts.accept(data.id, accept_day)
	return data.id


func _zone_middle(computer: Control) -> float:
	var zone: Vector2 = computer.get_zone()
	return (zone.x + zone.y) * 0.5


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL test_project_choice: %s" % message)
