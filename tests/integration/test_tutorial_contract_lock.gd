extends SceneTree
## The tutorial (intro) contract cannot be rejected or cancelled: the phone shows
## no Rechazar or Cancelar for it, the session ignores a forced reject or cancel,
## and the tutorial still progresses through its delivery, even when it went late
## (T-102, A30-016).
## Run: godot --headless --path . -s res://tests/integration/test_tutorial_contract_lock.gd

const MAIN := preload("res://game/app/app_root.tscn")
const INTRO_ID := &"intro_dashboard_chispazo"

var _failures := 0
var _save_path := "user://tutorial_contract_lock_%d.save" % OS.get_process_id()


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
	_check(_entry(phone.get_contract_offers()).get("locked", false), "the intro offer reaches the phone locked")
	phone.contract_reject_requested.emit(INTRO_ID)
	_check(flow.contracts.get_status(INTRO_ID) == &"offer", "a forced reject leaves the intro offer open")
	phone.contract_accept_requested.emit(INTRO_ID)
	_check(flow.contracts.get_status(INTRO_ID) == &"active", "the intro can still be accepted")
	_check(_entry(phone.get_contracts()).get("locked", false), "the intro project stays locked on the phone")
	phone.contract_cancel_requested.emit(INTRO_ID)
	_check(flow.contracts.get_status(INTRO_ID) == &"active", "a forced cancel leaves the intro project active")

	var clock: GameClock = flow.session.clock
	while clock.get_day() <= flow.contracts.get_deadline_day(INTRO_ID):
		clock.sleep()
	_check(flow.contracts.get_status(INTRO_ID) == &"late", "the intro went late")
	phone.contract_cancel_requested.emit(INTRO_ID)
	_check(flow.contracts.get_status(INTRO_ID) == &"late", "a forced cancel leaves the late intro open")

	var computer: Control = ui.get_node("ComputerScreen")
	await _interact(app, &"computer")
	_check(computer.is_session_running(), "the late intro is still workable")
	for hit: int in range(40):
		if not computer.is_session_running():
			break
		computer.attempt_requested.emit(_zone_middle(computer), VibecodingSession.NO_CROSSING)
	computer.computer_close_requested.emit()
	var delivered_before: int = flow.attributes.get_delivered_contracts()
	phone.delivery_requested.emit(INTRO_ID)
	_check(flow.contracts.get_status(INTRO_ID) == &"delivered", "the late intro is delivered from the phone")
	_check(flow.attributes.get_delivered_contracts() == delivered_before + 1, "the delivery counts for the tutorial progress")

	app.free()
	DirAccess.remove_absolute(_save_path)
	if _failures == 0:
		print("PASS test_tutorial_contract_lock")
	quit(0 if _failures == 0 else 1)


func _entry(entries: Array[Dictionary]) -> Dictionary:
	for entry: Dictionary in entries:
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
		push_error("FAIL test_tutorial_contract_lock: %s" % message)
