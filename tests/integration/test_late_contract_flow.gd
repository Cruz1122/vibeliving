extends SceneTree
## A Freelancer contract that goes late while active stays workable at the laptop,
## is delivered with the late penalty from its phone card, and never stops the
## daily offers (T-101, X-D2, X-D5).
## Run: godot --headless --path . -s res://tests/integration/test_late_contract_flow.gd

const MAIN := preload("res://game/app/app_root.tscn")
const INTRO_ID := &"intro_dashboard_chispazo"
const OFFERS: Array[ContractData] = [
	preload("res://game/content/contracts/freelancer/freelancer_02.tres"),
	preload("res://game/content/contracts/freelancer/freelancer_03.tres"),
]

var _failures := 0
var _save_path := "user://late_contract_flow_%d.save" % OS.get_process_id()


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
	_check(flow.contracts.get_status(INTRO_ID) == &"active", "the intro project is active")

	var computer: Control = ui.get_node("ComputerScreen")
	await _interact(app, &"computer")
	_check(computer.is_session_running(), "the laptop works the active project")
	for hit: int in range(3):
		computer.attempt_requested.emit(_zone_middle(computer), VibecodingSession.NO_CROSSING)
	computer.computer_close_requested.emit()
	_check(flow.contracts.get_remaining_work(INTRO_ID) > 0.0, "the project still has work left")

	var clock: GameClock = flow.session.clock
	while clock.get_day() <= flow.contracts.get_deadline_day(INTRO_ID):
		_check(flow.contracts.get_ids_with_status(&"offer").is_empty(), "an active project holds back the Freelancer offers")
		clock.sleep()
	_check(flow.contracts.get_status(INTRO_ID) == &"late", "the unfinished project went late while active")
	_check(not flow.contracts.get_ids_with_status(&"offer").is_empty(),
		"a Freelancer with only a late contract receives an offer after the day change")

	flow.contracts.add_work(INTRO_ID, flow.contracts.get_remaining_work(INTRO_ID) - 0.4)
	_check(_shown(phone).get("work_done", 0) < _shown(phone).get("work_required", 0),
		"a late card never shows complete work while 0.4 units are left")
	await _interact(app, &"computer")
	_check(computer.is_session_running(), "the laptop still works the late project")
	for hit: int in range(40):
		if not computer.is_session_running():
			break
		computer.attempt_requested.emit(_zone_middle(computer), VibecodingSession.NO_CROSSING)
	_check(is_equal_approx(computer.get_progress(), 1.0), "the late project is vibecoded to completion")
	_check(not computer.is_session_running(), "the final hit stops the session")
	_check(flow.contracts.get_status(INTRO_ID) == &"late", "the finished project stays late")
	computer.computer_close_requested.emit()

	var shown := _shown(phone)
	_check(shown.get("state") == &"late" and shown.get("work_done") == shown.get("work_required"),
		"the phone card receives the late project with its work complete")
	var balance: int = flow.economy.get_balance()
	phone.delivery_requested.emit(INTRO_ID)
	_check(flow.contracts.get_status(INTRO_ID) == &"delivered", "the card's Entregar delivers the late project")
	_check(flow.economy.get_balance() > balance, "the late delivery pays")

	_check_negotiation_cancel(flow, phone)
	_check_cancel_refused_while_meeting_runs(flow, phone)
	_check_cancel_dismisses_the_visitor(flow, phone)

	app.free()
	DirAccess.remove_absolute(_save_path)
	if _failures == 0:
		print("PASS test_late_contract_flow")
	quit(0 if _failures == 0 else 1)


## Cancelling a negotiation cancels its appointment too and costs no esteem (T-522).
func _check_negotiation_cancel(flow: Node, phone: Control) -> void:
	var offer_id: StringName = flow.contracts.get_ids_with_status(&"offer")[0]
	var esteem: float = flow.contracts.get_client_esteem(offer_id)
	flow.contracts.schedule_offer(offer_id, flow.session.clock.get_day())
	flow.appointments.schedule(offer_id, flow.session.clock.get_day(), &"freelancer")
	_check(flow.appointments.get_state(offer_id) == &"scheduled", "the negotiation has a booked meeting")
	phone.contract_cancel_requested.emit(offer_id)
	_check(flow.contracts.get_status(offer_id) == &"cancelled", "the negotiation is cancelled")
	_check(flow.appointments.get_state(offer_id) == &"", "its appointment is cancelled with it")
	_check(is_equal_approx(flow.contracts.get_client_esteem(offer_id), esteem), "cancelling it costs no esteem")


## A meeting that is running cannot be cancelled from the phone (T-522).
func _check_cancel_refused_while_meeting_runs(flow: Node, phone: Control) -> void:
	var offer_id: StringName = _add_offer(flow, OFFERS[0])
	var day: int = flow.session.clock.get_day()
	flow.contracts.schedule_offer(offer_id, day)
	flow.appointments.schedule(offer_id, day, &"freelancer")
	flow.appointments.begin(offer_id)
	phone.contract_cancel_requested.emit(offer_id)
	_check(flow.contracts.get_status(offer_id) == &"negotiation", "a negotiation in its meeting is not cancelled")
	_check(flow.appointments.get_state(offer_id) == &"in_progress", "and its meeting keeps running")
	flow.appointments.retry(offer_id)
	phone.contract_cancel_requested.emit(offer_id)
	_check(flow.contracts.get_status(offer_id) == &"cancelled", "once the meeting is not running it can be cancelled")


## Cancelling a negotiation whose client is already on the way sends them away.
func _check_cancel_dismisses_the_visitor(flow: Node, phone: Control) -> void:
	var offer_id: StringName = _add_offer(flow, OFFERS[1])
	var day: int = flow.session.clock.get_day()
	flow.contracts.schedule_offer(offer_id, day)
	flow.appointments.schedule(offer_id, day, &"freelancer")
	flow._spawn_negotiation_visitor(offer_id)
	var visits = flow._client_visits
	_check(visits.contract_id == offer_id and is_instance_valid(visits.visitor), "the client of the booked meeting is on the map")
	phone.contract_cancel_requested.emit(offer_id)
	_check(flow.contracts.get_status(offer_id) == &"cancelled", "the negotiation with a visitor is cancelled")
	_check(not is_instance_valid(visits.visitor) or visits.visitor.is_leaving(), "the visitor is sent away")
	_check(flow.appointments.get_state(offer_id) == &"", "the visitor's appointment is gone")


func _add_offer(flow: Node, data: ContractData) -> StringName:
	if not flow.contracts.has_contract(data.id):
		flow.contracts.add_offer(flow._content.offer_definition(data))
	return data.id


func _shown(phone: Control) -> Dictionary:
	for entry: Dictionary in phone.get_contracts():
		if entry["id"] == INTRO_ID:
			return entry
	return {}


func _interact(app: AppRoot, id: StringName) -> void:
	var player := app.world_mount.get_node("FpsController") as FpsController
	if player.is_lying():
		player.wake_up()
	for target: Node3D in get_nodes_in_group(&"world_interaction_target"):
		if target.get_meta(&"interactable_id") != id:
			continue
		var point := target.global_position
		for child: Node in target.get_children():
			if child is CollisionShape3D:
				point = child.global_position
				break
		await _aim_and_interact(player, point, id)
		return
	_check(false, "world exposes interaction %s" % id)


func _aim_and_interact(player: CharacterBody3D, point: Vector3, id: StringName) -> void:
	var head: Node3D = player.get_node("Head")
	var ray: RayCast3D = head.get_node("Camera3D/InteractionRay")
	# Try each side because some objects sit against a wall.
	for direction: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD]:
		player.global_position = Vector3(point.x, 0.05, point.z) + direction * 1.45
		player.velocity = Vector3.ZERO
		player.rotation.y = 0.0
		head.look_at(point)
		await physics_frame
		await physics_frame
		var hit := WorldInteractable.find_for_collider(ray.get_collider())
		if hit != null and hit.interactable_id == id and player.try_interact():
			return
	_check(false, "FPS ray activates %s" % id)


## Middle of the zone the laptop shows now; the zone moves after every hit.
func _zone_middle(computer: Control) -> float:
	var zone: Vector2 = computer.get_zone()
	return (zone.x + zone.y) * 0.5


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL test_late_contract_flow: %s" % message)
