extends SceneTree
## T-526 (CON-007, OQ-08): while OfferBoard's client of the day is active between
## 09:00 and 17:00, that client appears on the street with an E interaction that
## opens the offer card through the normal accept flow.
## Run: godot --headless --path . -s res://tests/integration/test_client_of_day.gd

const MAIN := preload("res://game/app/main.tscn")

var _failures := 0
var _save_path := "user://client_of_day_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := MAIN.instantiate() as AppRoot
	app.save_path = _save_path
	app.physical_displays = false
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

	# Ensure the house can accept a negotiated contract (2 chairs facing a table).
	_ensure_meeting_furniture(flow)
	await process_frame

	var clock: GameClock = flow.session.clock
	var phone: Control = flow._phone
	var world: Node3D = flow._world

	# Advance to day 2 at 08:00: client of the day is not on the street before 09:00.
	clock.sleep()
	await process_frame
	var day: int = clock.get_day()
	var board_client: Dictionary = flow._offers.get_clients()[0]
	var client_id: StringName = board_client["id"]
	var client_name: String = board_client["display_name"]
	flow._offers.client_of_day_changed.emit({
		"client_id": client_id,
		"display_name": client_name,
		"day": day,
		"start_hour": 9,
		"end_hour": 17,
	})
	await process_frame
	_check(_find_street_client(world) == null, "street client does not spawn before 09:00 (at 08:00)")

	# Advance to 09:00: the street client spawns with an interactable prompt.
	clock.advance(GameClock.REAL_SECONDS_PER_GAME_HOUR)
	await physics_frame
	await process_frame
	var npc: Node3D = _find_street_client(world)
	_check(npc != null, "street client spawns on the street at 09:00")
	var talk: WorldInteractable = WorldInteractable.find_for_collider(npc) if npc != null else null
	_check(talk != null and talk.interactable_id == &"street_client" and talk.can_interact(),
		"street client exposes a usable WorldInteractable")
	if talk != null:
		_check(talk.get_prompt_text().contains(client_name),
			"street client prompt names the client: '%s'" % talk.get_prompt_text())

	# Pressing E on the street client opens their offer card through the normal phone flow.
	var offers_before: Array[StringName] = flow.contracts.get_ids_with_status(ContractsState.STATUS_OFFER)
	if npc != null:
		await _aim_and_interact_body(app, npc, &"street_client")
	await process_frame
	var offers_after: Array[StringName] = flow.contracts.get_ids_with_status(ContractsState.STATUS_OFFER)
	var street_offer_id: StringName = &""
	for id: StringName in offers_after:
		if id not in offers_before and flow.contracts.get_client_id(id) == client_id:
			street_offer_id = id
			break
	_check(street_offer_id != &"", "interacting with E registers a real contract offer for the street client")
	_check(flow._view == flow.View.PHONE and phone.get_current_app() == phone.contracts_app,
		"E opens the phone on the contracts app to show the offer card")
	var shown_offers: Array = phone.get_contract_offers().filter(
		func(entry: Dictionary) -> bool: return entry["id"] == street_offer_id
	)
	_check(shown_offers.size() == 1, "the offer card is visible in the phone offer list")

	# Accept through the normal phone accept flow -> schedules negotiation and dismisses street client.
	if street_offer_id != &"":
		phone.contract_accept_requested.emit(street_offer_id)
		await process_frame
		_check(flow.contracts.get_status(street_offer_id) == ContractsState.STATUS_NEGOTIATION,
			"accepting the street offer follows the normal negotiation flow")
		_check(flow.appointments.get_state(street_offer_id) == Appointments.STATE_SCHEDULED,
			"accepting the street offer books the acquisition appointment")
		_check(not is_instance_valid(npc) or npc.is_leaving(),
			"once accepted, the street client starts leaving")

	# On the next day, client of the day spawns at 10:00 and leaves at 17:00.
	phone.phone_close_requested.emit()
	clock.sleep()
	await process_frame
	var day3: int = clock.get_day()
	clock.advance(2.0 * GameClock.REAL_SECONDS_PER_GAME_HOUR)  # 08:00 -> 10:00
	flow._offers.client_of_day_changed.emit({
		"client_id": client_id,
		"display_name": client_name,
		"day": day3,
		"start_hour": 9,
		"end_hour": 17,
	})
	await physics_frame
	await process_frame
	var npc_day3: Node3D = _find_street_client(world)
	_check(npc_day3 != null and not npc_day3.is_leaving(), "emitting client_of_day_changed at 10:00 spawns immediately")
	clock.advance(7.0 * GameClock.REAL_SECONDS_PER_GAME_HOUR)  # 10:00 -> 17:00
	await process_frame
	_check(not is_instance_valid(npc_day3) or npc_day3.is_leaving(), "at 17:00 the street client leaves the street")

	app.free()
	DirAccess.remove_absolute(_save_path)
	if _failures == 0:
		print("PASS test_client_of_day")
	quit(0 if _failures == 0 else 1)


func _find_street_client(world: Node) -> Node3D:
	if not is_instance_valid(world):
		return null
	return world.get_node_or_null(^"StreetClientVisitor") as Node3D


func _ensure_meeting_furniture(flow: Node) -> void:
	if flow.is_meeting_ready():
		return
	var house := flow._world.get_node_or_null(^"House") as Node3D
	if house == null:
		return
	flow._place_meeting_piece(&"mesa_reuniones",
		house.global_transform * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.30, 0.115, 0.0)))
	flow._place_meeting_piece(&"silla",
		house.global_transform * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(0.80, 0.115, 0.25)))
	flow._place_meeting_piece(&"silla",
		house.global_transform * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-1.40, 0.115, 0.25)))


func _aim_and_interact_body(app: AppRoot, body: Node3D, id: StringName) -> void:
	var player := app.world_mount.get_node("FpsController") as FpsController
	if player.is_lying():
		player.wake_up()
	var head: Node3D = player.get_node("Head")
	var ray: RayCast3D = head.get_node("Camera3D/InteractionRay")
	var point := body.global_position + Vector3(0.0, 0.9, 0.0)
	for direction: Vector3 in [Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT, Vector3.LEFT]:
		player.global_position = Vector3(body.global_position.x, body.global_position.y, body.global_position.z) + direction * 1.4
		player.velocity = Vector3.ZERO
		player.rotation.y = 0.0
		head.look_at(point)
		await physics_frame
		await physics_frame
		var hit := WorldInteractable.find_for_collider(ray.get_collider())
		if hit != null and hit.interactable_id == id and player.try_interact():
			return
	_check(false, "FPS ray activates %s" % id)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL test_client_of_day: %s" % message)
