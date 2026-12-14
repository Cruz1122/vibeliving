extends SceneTree
## T-526 (CON-007, OQ-08): the client of the day stands on the street from 09:00 to 17:00
## and offers one contract with E. Drives the real path (day change, OfferBoard.roll_day,
## OfferSupply slots, save and load) instead of emitting the board's signal by hand.
##
## Rule under test: the client always appears, once per day; the street offer takes a
## slot like any phone offer, so with none free E gets a line and consumes nothing, and
## it offers as soon as a slot frees; a reload or a stage change keeps today's client
## and never brings back one who already left.
## Run: godot --headless --path . -s res://tests/integration/test_client_of_day.gd

const MAIN := preload("res://game/app/main.tscn")
const StreetClient := preload("res://game/app/session/street_client.gd")
const HOUR := GameClock.REAL_SECONDS_PER_GAME_HOUR

var _failures := 0
var _save_path := "user://client_of_day_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := _open_game()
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

	# Day 2 starts the board. The tutorial cap (1 open contract) is already used by the intro
	# offer, so no offer is published: the client of the day must still be there.
	clock.sleep()
	await process_frame
	var day: int = clock.get_day()
	_check(flow._offer_supply.slots_to_publish(flow.contracts, flow._offers, day, flow.progression.get_stage(), flow._offer_tutorial_cap_active()) == 0,
		"the tutorial cap leaves no free slot on day 2")
	var client: Dictionary = flow._offers.get_client_of_day()
	_check(not client.is_empty() and int(client.get("day", 0)) == day,
		"the day change publishes the client of the day even when no slot is free, got %s" % [client])
	var client_id: StringName = StringName(client.get("client_id", &""))
	var client_name: String = str(client.get("display_name", ""))
	_check(_find_street_client(world) == null, "street client does not spawn before 09:00 (at 08:00)")

	# 09:00: the street client spawns with an interactable prompt.
	clock.advance(HOUR)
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

	# Exactly one client per day: rolls the same day (a Freelancer delivery tops the board up)
	# must not dismiss or replace the client the player is looking at.
	var npc_id: int = npc.get_instance_id() if npc != null else 0
	flow._offers.roll_day(day, 0, 11)
	flow._offers.roll_day(day, 0, 12)
	flow._publish_daily_offers(day)
	await process_frame
	await physics_frame
	await process_frame
	var still_there: Node3D = _find_street_client(world)
	_check(still_there != null and still_there.get_instance_id() == npc_id and not still_there.is_leaving(),
		"a second roll the same day keeps the same street client on the street")
	_check(flow._offers.get_client_of_day().get("client_id", &"") == client_id,
		"a second roll the same day keeps the same client of the day")
	_check(_count_street_clients(world) == 1, "one street client on the street, got %d" % _count_street_clients(world))

	# No free slot: E gets a line and neither registers an offer nor opens the phone.
	var offers_before: Array[StringName] = flow.contracts.get_ids_with_status(ContractsState.STATUS_OFFER)
	if npc != null:
		await _aim_and_interact_body(app, npc, &"street_client")
	await process_frame
	_check(flow.contracts.get_ids_with_status(ContractsState.STATUS_OFFER) == offers_before,
		"with the slots full the street client registers no offer")
	_check(flow._view == flow.View.WORLD, "with the slots full E does not open the phone")
	_check(flow._prompt.text.contains(StreetClient.LINE_FULL), "with the slots full the client says so, got '%s'" % flow._prompt.text)

	# A slot frees (the tutorial offer is declined): the same client now offers through the phone.
	_check(flow.contracts.cancel(ContractsState.INTRO_CONTRACT_ID), "the tutorial offer can be declined")
	_check(flow._offer_supply.slots_to_publish(flow.contracts, flow._offers, day, flow.progression.get_stage(), flow._offer_tutorial_cap_active()) == 1,
		"declining the tutorial offer frees the single tutorial slot")
	offers_before = flow.contracts.get_ids_with_status(ContractsState.STATUS_OFFER)
	if npc != null:
		await _aim_and_interact_body(app, npc, &"street_client")
	await process_frame
	var street_offer_id: StringName = &""
	for id: StringName in flow.contracts.get_ids_with_status(ContractsState.STATUS_OFFER):
		if id not in offers_before and flow.contracts.get_client_id(id) == client_id:
			street_offer_id = id
			break
	_check(street_offer_id != &"", "once a slot is free, E registers a real contract offer for the street client")
	_check(flow._view == flow.View.PHONE and phone.get_current_app() == phone.contracts_app,
		"E opens the phone on the contracts app to show the offer card")
	var shown_offers: Array = phone.get_contract_offers().filter(
		func(entry: Dictionary) -> bool: return entry["id"] == street_offer_id
	)
	_check(shown_offers.size() == 1, "the offer card is visible in the phone offer list")

	# Accept through the normal phone accept flow: the client leaves and does not come back.
	if street_offer_id != &"":
		phone.contract_accept_requested.emit(street_offer_id)
		await process_frame
		_check(flow.contracts.get_status(street_offer_id) == ContractsState.STATUS_NEGOTIATION,
			"accepting the street offer follows the normal negotiation flow")
		_check(flow.appointments.get_state(street_offer_id) == Appointments.STATE_SCHEDULED,
			"accepting the street offer books the acquisition appointment")
		_check(not is_instance_valid(npc) or npc.is_leaving(),
			"once accepted, the street client starts leaving")
	phone.phone_close_requested.emit()

	# Save and load later the same day: the client who already offered stays away.
	clock.advance(HOUR)
	_check(flow.session.save_service.save_now() == OK, "the day can be saved after the street offer")
	app.free()
	await process_frame
	app = _open_game()
	flow = app.get_node("SessionFlow")
	clock = flow.session.clock
	await _continue(app)
	world = flow._world
	_check(clock.get_day() == day and clock.get_hour() >= 9 and clock.get_hour() < 17, "Continue restores day %d inside the window" % day)
	_check(_find_street_client(world) == null or _find_street_client(world).is_leaving(),
		"a client who already offered does not respawn after a reload")

	# Day 3: the client of the day survives a stage rebuild and a reload.
	clock.sleep()
	await process_frame
	day = clock.get_day()
	client = flow._offers.get_client_of_day()
	client_id = StringName(client.get("client_id", &""))
	_check(not client.is_empty() and int(client.get("day", 0)) == day, "day 3 has a client of the day")
	clock.advance(2.0 * HOUR)
	await physics_frame
	await process_frame
	_check(_find_street_client(world) != null, "day 3 client stands on the street at 10:00")

	flow._configure_stage()  # what a promotion does: a new OfferBoard
	await physics_frame
	await process_frame
	_check(flow._offers.get_client_of_day().get("client_id", &"") == client_id,
		"a rebuilt offer board still knows today's client")
	_check(_find_street_client(world) != null and flow._street_client.visits.client_id == client_id,
		"the client is back on the street after the stage rebuild")
	_check(_count_street_clients(world) == 1, "one street client after the stage rebuild, got %d" % _count_street_clients(world))

	_check(flow.session.save_service.save_now() == OK, "day 3 can be saved mid-day")
	app.free()
	await process_frame
	app = _open_game()
	flow = app.get_node("SessionFlow")
	await _continue(app)
	world = flow._world
	await physics_frame
	await process_frame
	_check(flow.session.clock.get_day() == day and flow.session.clock.get_hour() == 10, "Continue restores day 3 at 10:00")
	_check(flow._offers.get_client_of_day().get("client_id", &"") == client_id, "the client of the day survives save and load")
	_check(_find_street_client(world) != null and flow._street_client.visits.client_id == client_id,
		"the client of the day is on the street after Continue")
	_check(_count_street_clients(world) == 1, "one street client after Continue, got %d" % _count_street_clients(world))

	# 17:00: the client leaves.
	var npc_day3: Node3D = _find_street_client(world)
	flow.session.clock.advance(7.0 * HOUR)  # 10:00 -> 17:00
	await process_frame
	_check(not is_instance_valid(npc_day3) or npc_day3.is_leaving(), "at 17:00 the street client leaves the street")

	app.free()
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)
	if _failures == 0:
		print("PASS test_client_of_day")
	quit(0 if _failures == 0 else 1)


func _open_game() -> AppRoot:
	var app := MAIN.instantiate() as AppRoot
	app.save_path = _save_path
	app.physical_displays = false
	root.add_child(app)
	return app


func _continue(app: AppRoot) -> void:
	var title: Control = app.presentation_mount.get_node("TitleMenu")
	title.continue_requested.emit()
	title.exit_transition_finished.emit()
	await physics_frame
	await process_frame


func _count_street_clients(world: Node) -> int:
	var total := 0
	if not is_instance_valid(world):
		return total
	for child: Node in world.get_children():
		var talk := WorldInteractable.find_for_collider(child)
		if talk != null and talk.interactable_id == &"street_client" and not child.is_queued_for_deletion():
			total += 1
	return total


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
