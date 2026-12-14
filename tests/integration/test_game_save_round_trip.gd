extends SceneTree
## Headless integration test of the gameplay save round trip (#207): the real
## economy, contracts, clients, company, progression, vitals, inventory,
## attributes, milestones and clock. No stub providers.
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_game_save_round_trip.gd
##
## The modules are wired the way `SessionFlow` wires them: the same section ids,
## one `GameSession` that saves on every day change, and a handler that processes
## the day change synchronously. The test saves by sleeping, frees the first
## world, and loads the file into fresh instances.

const GameSessionScript: GDScript = preload("res://game/app/session/game_session.gd")
const RunMilestonesScript: GDScript = preload("res://game/app/session/run_milestones.gd")
const EVENTS_CONFIG: EventsConfigData = preload("res://game/gameplay/events/data/events_config.tres")
const PHRASES: AserradorPhraseBankData = preload("res://game/content/aserrador/aserrador_phrases.tres")
const LAPTOP: ShopItemData = preload("res://game/content/balance/shop/ntronix_portatil_basico.tres")
const PAPAS: ShopItemData = preload("res://game/content/balance/shop/d2_papas.tres")
const SPEEDMIN: ShopItemData = preload("res://game/content/balance/shop/d2_speedmin.tres")

const CLIENT_A: StringName = &"client_alpha"
const CLIENT_B: StringName = &"client_beta"
const OFFER_ID: StringName = &"roundtrip_offer"
const ACTIVE_ID: StringName = &"roundtrip_active"
## The employee's project must outlast a whole workday at tier IV (20 units an
## hour from 09:00); a project that finishes earlier leaves the employee idle.
const ACTIVE_WORK_REQUIRED := 2000.0
const READY_ID: StringName = &"roundtrip_ready"
const DELIVERED_ID: StringName = &"roundtrip_delivered"
const STATION_ID: StringName = &"desk_roundtrip"
const PLAYER_STATION_ID: StringName = &"computer"

## The sections of a playable save, in the registration order of `SessionFlow`
## followed by the clock that `GameSession` registers first.
const SECTION_IDS: Array[StringName] = [
	&"clock",
	&"economy",
	&"vitals",
	&"contracts",
	&"client_relations",
	&"attributes",
	&"progression",
	&"company",
	&"inventory",
	&"milestones",
	&"events",
	&"aserrador",
	&"meetings",
	&"scope_changes",
	&"consumables",
	&"policies",
	&"offer_ledger",
]

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _directory: String = ""
var _saved_events: int = 0
var _load_emissions: int = 0
var _clock_signals: Array = []


## One running game: a fresh `GameSession` plus the real providers of
## `SessionFlow`. The clock is frozen so only `sleep()` moves time.
class GameWorld extends RefCounted:
	var session: GameSession
	var economy: EconomyState
	var progression: CompanyProgression
	var contracts: ContractsState
	var company: CompanyState
	var attributes: ProtagonistAttributes
	var vitals: VitalsState
	var inventory: ShopInventory
	var milestones: RefCounted
	var events: UnexpectedEvents
	var aserrador_rules: AserradorRules
	var daily_meetings: DailyMeetings
	var scope_changes: ScopeChanges
	var consumables: ConsumablesInventory
	var policies: EnterprisePolicies
	var offer_ledger: OfferLedger
	var day_changes: int = 0

	## The same synchronous work `SessionFlow._on_day_changed()` does. A save
	## connected with CONNECT_DEFERRED sees every value after this handler.
	func _on_day_changed(day: int) -> void:
		day_changes += 1
		if day > GameClock.FIRST_DAY:
			aserrador_rules.on_sleep(day - 1)
		daily_meetings.expire_before(day)
		contracts.advance_day(day)
		contracts.get_clients().recover_day()
		company.advance_day(day)
		scope_changes.roll_day(day, aserrador_rules.is_aserrador_unlocked(), day)
		events.advance_day(day)
		progression.advance_day(day)


func _initialize() -> void:
	_directory = "user://test_game_save_round_trip_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(_directory)

	await _test_round_trip_and_no_replay()

	for file_name: String in DirAccess.get_files_at(_directory):
		DirAccess.remove_absolute("%s/%s" % [_directory, file_name])
	DirAccess.remove_absolute(_directory)
	if _failures == 0:
		print("PASS test_game_save_round_trip")
	else:
		printerr("FAIL test_game_save_round_trip: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _shop_catalog() -> Array[ShopItemData]:
	var catalog: Array[ShopItemData] = [LAPTOP, PAPAS, SPEEDMIN]
	return catalog


## Builds one world and registers its providers under the ids `SessionFlow` and
## `GameSession` use. Every provider is a real module.
func _new_world(file_name: String) -> GameWorld:
	var world := GameWorld.new()
	world.session = GameSessionScript.new()
	world.session.save_service.save_path = "%s/%s.save" % [_directory, file_name]
	world.economy = EconomyState.new()
	world.progression = CompanyProgression.new(world.economy)
	world.contracts = ContractsState.new()
	world.company = CompanyState.new(
		world.economy,
		world.progression,
		world.contracts,
		func(_chance: float) -> bool: return false
	)
	world.attributes = ProtagonistAttributes.new()
	world.vitals = VitalsState.new()
	world.inventory = ShopInventory.new(world.economy, _shop_catalog())
	world.milestones = RunMilestonesScript.new()
	var events_rng := RandomNumberGenerator.new()
	events_rng.seed = 42
	world.events = UnexpectedEvents.new(
		EVENTS_CONFIG,
		world.session.clock,
		world.progression,
		world.company,
		world.contracts,
		events_rng
	)
	world.aserrador_rules = AserradorRules.new({"unlock_day": GameClock.FIRST_DAY})
	world.daily_meetings = DailyMeetings.new(world.contracts, world.company, PHRASES)
	world.scope_changes = ScopeChanges.new(
		world.contracts,
		{"min_progress": 0.0},
		func(_chance: float) -> bool: return true
	)
	world.consumables = ConsumablesInventory.new(_shop_catalog())
	world.policies = EnterprisePolicies.new(
		world.company,
		world.contracts,
		func(_chance: float) -> bool: return false
	)
	world.offer_ledger = OfferLedger.new()

	var providers: Dictionary[StringName, Object] = {
		&"economy": world.economy,
		&"vitals": world.vitals,
		&"contracts": world.contracts,
		&"client_relations": world.contracts.get_clients(),
		&"attributes": world.attributes,
		&"progression": world.progression,
		&"company": world.company,
		&"inventory": world.inventory,
		&"milestones": world.milestones,
		&"events": world.events,
		&"aserrador": world.aserrador_rules,
		&"meetings": world.daily_meetings,
		&"scope_changes": world.scope_changes,
		&"consumables": world.consumables,
		&"policies": world.policies,
		&"offer_ledger": world.offer_ledger,
	}
	for id: StringName in providers:
		_check(world.session.save_service.register_provider(id, providers[id]), "provider '%s' is registered" % id)

	world.session.save_service.finished_source = func() -> bool: return false
	world.session.save_service.saved.connect(func() -> void: _saved_events += 1)
	world.session.clock.process_mode = Node.PROCESS_MODE_DISABLED
	world.session.clock.day_changed.connect(world._on_day_changed)
	root.add_child(world.session)
	return world


## Builds a game with money, contracts in four statuses, one employee on a
## project at a subscribed station, a bought and installed laptop, moved bars and
## a first Enterprise day. It ends by sleeping once, which runs the day handler
## and the deferred autosave.
func _play_one_day(world: GameWorld) -> void:
	_check(world.company.add_player_station(PLAYER_STATION_ID, &"home"), "the player's station is placed")
	_check(world.vitals.set_bar_value(&"dopamine", 0.42), "dopamine is set")
	_check(world.vitals.set_bar_value(&"sleep", 0.31), "sleep is set")
	_check(world.vitals.set_bar_value(&"stress", 0.67), "stress is set")
	_check(world.vitals.set_bar_value(&"rumination", 0.12), "rumination is set")
	_check(world.vitals.set_attribute_value(&"vibecoding", 0.4), "vibecoding attribute is set")
	_check(world.vitals.set_attribute_value(&"sawing", 0.2), "sawing attribute is set")
	_check(world.vitals.set_attribute_value(&"stamina", 0.9), "stamina attribute is set")

	_check(world.contracts.add_offer(_definition(OFFER_ID, CLIENT_A, 1.0, 150)), "an untouched offer exists")
	_check(world.contracts.add_offer(_definition(ACTIVE_ID, CLIENT_B, ACTIVE_WORK_REQUIRED, 300)), "a long active contract exists")
	_check(world.contracts.add_offer(_definition(READY_ID, CLIENT_A, 1.0, 250)), "a ready contract exists")
	_check(world.contracts.add_offer(_definition(DELIVERED_ID, CLIENT_B, 1.0, 200)), "a delivered contract exists")
	for id: StringName in [ACTIVE_ID, READY_ID, DELIVERED_ID]:
		_check(world.contracts.accept(id, 1), "contract '%s' is accepted on day 1" % id)
	world.contracts.add_work(ACTIVE_ID, 0.35)
	world.contracts.apply_quality_delta(ACTIVE_ID, -8.5)
	world.contracts.add_work(READY_ID, 1.0)
	world.contracts.add_work(DELIVERED_ID, 1.0)
	_check(world.contracts.deliver(DELIVERED_ID, world.economy), "the ready contract is delivered")
	world.attributes.register_delivery()
	world.attributes.register_meeting_won()

	# The delivery paid and left the account positive; this grant only supplies
	# the stage fees. Every id is deterministic so the replay check can reuse it.
	_check(world.economy.credit(200000, &"roundtrip_grant"), "the stage fees are funded")
	_check(world.economy.charge_obligation(37, &"roundtrip_obligation"), "a fixed obligation is charged")
	_check(world.progression.try_promote(CompanyProgression.STAGE_STARTUP, 1), "Startup is bought on day 1")
	_check(world.progression.try_promote(CompanyProgression.STAGE_ENTERPRISE, 1), "Enterprise is bought on day 1")

	_check(world.company.add_station(STATION_ID, &"startup_1"), "a staff station is placed")
	_check(world.company.change_tool(STATION_ID, 4), "the staff station subscribes to tier IV")
	var candidates: Array[Dictionary] = world.company.get_candidates()
	_check(not candidates.is_empty(), "Enterprise offers candidates")
	var candidate_id: StringName = &""
	for candidate: Dictionary in candidates:
		if candidate["role"] == &"development":
			candidate_id = candidate["id"]
			break
	_check(not candidate_id.is_empty(), "Enterprise offers a development candidate")
	var employee_id: StringName = world.company.hire(candidate_id, STATION_ID)
	_check(not employee_id.is_empty(), "an employee is hired")
	_check(world.company.assign(employee_id, ACTIVE_ID), "the employee is assigned to the active project")

	_check(world.inventory.purchase(&"ntronix", &"computer_basic_laptop", &"freelancer") == &"", "a laptop is bought")
	_check(world.inventory.purchase(&"d2", &"speedmin", &"freelancer") == &"", "a consumable is bought")
	world.inventory.install_computer(1, STATION_ID)

	world.milestones.profile_submitted = true
	world.milestones.set_mission_state({
		"active_mission": &"m09_startup_pretend",
		"completed_missions": [&"m01_first_steps", &"m02_phone_unemployment"],
		"task_progress": {&"m09_startup_pretend/startup": 1.0},
		"counters": {&"event:delivery": 1.0},
	})

	world.daily_meetings.set_stage(DailyMeetings.STAGE_ENTERPRISE)
	world.daily_meetings.advance_hour(1, 9)
	_check(world.events.trigger_event(UnexpectedEvents.EVENT_AI_OUTAGE), "ai_outage unexpected event triggers on day 1 and ends over the night")
	_check(world.consumables.add(&"speedmin", 2) == 2, "speedmin units are stocked in consumables inventory")
	_check(world.consumables.use(&"speedmin"), "speedmin consumable is activated")
	_check(world.policies.set_policy(EnterprisePolicies.POLICY_MIN_PROFIT, 250, true), "min_profit policy is configured")
	_check(world.policies.set_policy(EnterprisePolicies.POLICY_MAX_DIFFICULTY, 3, true), "max_difficulty policy is configured")
	# Day-2 entries, so the prune on day 2 keeps them: what a reload of that day needs.
	world.offer_ledger.take_indexes(2, 3)
	world.offer_ledger.record_outreach(CLIENT_A, 2)

	# Sleeping processes day 2 synchronously and then saves it deferred. The
	# balance snapshot must already include payroll, and the day must be 2.
	_saved_events = 0
	var ended_over_the_night: Array[StringName] = []
	world.events.event_ended.connect(func(event_id: StringName) -> void: ended_over_the_night.append(event_id))
	world.session.clock.sleep()
	_check(world.day_changes == 1, "sleeping processes the day change once")
	_check(world.session.clock.get_day() == 2, "sleeping wakes on day 2")
	# T-136: an hour event never carries into the next day.
	_check(ended_over_the_night == [UnexpectedEvents.EVENT_AI_OUTAGE], "the day-1 outage ended once over the night")
	_check(not world.events.is_ai_outage_active(), "the day-1 outage is not active on day 2")
	# The save is deferred, so an event started now is part of it: a real round
	# trip of an active event and its hours left.
	_check(world.events.trigger_event(UnexpectedEvents.EVENT_AI_OUTAGE), "an outage starts on day 2")


func _test_round_trip_and_no_replay() -> void:
	var world: GameWorld = _new_world("roundtrip")
	_play_one_day(world)
	await process_frame
	await process_frame
	var save_path: String = world.session.save_service.save_path
	_check(_saved_events == 1, "the day change saves once, deferred")
	_check(FileAccess.file_exists(save_path), "sleeping writes the save")
	_check(world.economy.get_balance() > 0, "payroll of day 2 already moved the balance")
	var saved_bytes: PackedByteArray = FileAccess.get_file_as_bytes(save_path)

	var saved_sections: Dictionary[StringName, Dictionary] = {}
	for id: StringName in SECTION_IDS:
		saved_sections[id] = _section(world, id)
	_check(saved_sections[&"clock"]["day"] == 2, "the deferred save sees the new clock day")
	_check(saved_sections[&"company"]["day"] == 2, "the deferred save sees the processed payroll day")
	var saved_balance: int = world.economy.get_balance()
	var saved_employees: Array[Dictionary] = world.company.get_employees()
	var saved_stations: Array[Dictionary] = world.company.get_stations()
	var saved_tool_tier: int = world.company.get_tool_tier(STATION_ID)
	var saved_enterprise_day: int = int(world.progression.to_save()[CompanyProgression.KEY_ENTERPRISE_DAY])
	var saved_mission_state: Dictionary = saved_sections[&"milestones"]["mission_state"]
	var saved_payroll: int = 0
	for employee: Dictionary in saved_employees:
		saved_payroll += int(employee["salary"])

	_check(saved_tool_tier == 4, "the saved station keeps its tier IV subscription")
	_check(saved_enterprise_day == 1, "the fixture promotes to Enterprise on day 1")
	_check(saved_employees.size() == 1, "the fixture has one employee")
	_check(not saved_employees.is_empty() and saved_employees[0]["station_id"] == STATION_ID, "the employee is at its station")
	_check(not saved_employees.is_empty() and saved_employees[0]["project_id"] == ACTIVE_ID, "the employee keeps its project")
	_check(saved_payroll > 0, "the fixture has a payroll")

	world.session.free()
	world = null

	var loaded: GameWorld = _new_world("roundtrip")
	_watch_load_signals(loaded)
	_check(loaded.session.save_service.load_game() == OK, "the real save loads into fresh instances")
	_check(loaded.milestones.get_mission_state() == saved_mission_state, "the mission snapshot loads with the run")
	_check(_load_emissions == 0, "loading emits no balance, contract, team, ending, vital, esteem or R2 signal")
	_check(_clock_signals.is_empty(), "loading emits no clock signal")
	_check(FileAccess.get_file_as_bytes(save_path) == saved_bytes, "loading does not write the file")

	for id: StringName in SECTION_IDS:
		_check(
			var_to_bytes(_section(loaded, id)) == var_to_bytes(saved_sections[id]),
			"section '%s' comes back byte-identical" % id
		)
	_check(loaded.economy.get_balance() == saved_balance, "the balance comes back")
	_check(loaded.progression.get_stage() == CompanyProgression.STAGE_ENTERPRISE, "the stage comes back")
	_check(loaded.contracts.get_status(ACTIVE_ID) == ContractsState.STATUS_ACTIVE, "the active contract comes back")
	_check(loaded.contracts.get_work_done(ACTIVE_ID) == 0.35, "the work in progress comes back")
	_check(loaded.contracts.get_status(DELIVERED_ID) == ContractsState.STATUS_DELIVERED, "the delivered contract stays delivered")
	_check(loaded.contracts.get_status(OFFER_ID) == ContractsState.STATUS_OFFER, "the untouched offer stays an offer")
	_check(loaded.company.get_tool_tier(STATION_ID) == saved_tool_tier, "the tool subscription comes back")
	_check(loaded.company.get_employees() == saved_employees, "the employees come back with attributes, station and schedule")
	_check(loaded.company.get_stations() == saved_stations, "the stations and their subscriptions come back")
	_check(loaded.session.clock.get_day() == 2 and loaded.session.clock.get_hour() == 8, "the clock comes back at day 2, 08:00")
	_check(loaded.progression.to_save()[CompanyProgression.KEY_ENTERPRISE_DAY] == saved_enterprise_day, "the first Enterprise day does not change on load")
	_check(not loaded.progression.is_ending_triggered(), "the load does not fire the ending")
	_check(loaded.events.is_ai_outage_active() and loaded.events.get_remaining_hours(UnexpectedEvents.EVENT_AI_OUTAGE) == 2, "the day-2 unexpected event and its hours left come back")
	_check(loaded.aserrador_rules.is_aserrador_unlocked(), "El Aserrador unlock state comes back")
	_check(loaded.daily_meetings.get_stage() == DailyMeetings.STAGE_ENTERPRISE and loaded.daily_meetings.get_meetings().size() == 1, "daily meetings stage and board come back")
	_check(loaded.scope_changes.get_pending_requests().size() == 1, "pending scope change requests come back")
	_check(loaded.consumables.get_count(&"speedmin") == 1 and loaded.consumables.get_active_item_id() == &"speedmin" and is_equal_approx(loaded.consumables.get_remaining_game_hours(), 2.0), "consumables inventory and active effect come back")
	_check(loaded.policies.is_policy_enabled(EnterprisePolicies.POLICY_MIN_PROFIT) and int(loaded.policies.get_policy(EnterprisePolicies.POLICY_MIN_PROFIT)["value"]) == 250, "enterprise policies come back")
	_check(loaded.offer_ledger.answered_outreach_on(CLIENT_A, 2), "today's outreach answer comes back")
	_check(loaded.offer_ledger.take_indexes(2, 1) == 3, "today's next offer index comes back")
	for id: StringName in VitalsState.BAR_IDS:
		_check(
			loaded.vitals.get_bar_value(id) == saved_sections[&"vitals"][VitalsState.SAVE_KEY_BARS][id],
			"bar '%s' comes back" % id
		)

	# Replaying the saved day and the saved charges must be a no-op. The ledger
	# guards are the economy's applied ids, not a flag in the test.
	_load_emissions = 0
	var balance_after_load: int = loaded.economy.get_balance()
	var company_after_load: PackedByteArray = var_to_bytes(loaded.company.to_save())
	var contracts_after_load: PackedByteArray = var_to_bytes(loaded.contracts.to_save())
	var progression_after_load: PackedByteArray = var_to_bytes(loaded.progression.to_save())
	_check(loaded.contracts.advance_day(2) == 0, "replaying day 2 flips no contract")
	loaded.company.advance_day(2)
	loaded.progression.advance_day(2)
	loaded.progression.advance_day(saved_enterprise_day)
	loaded.events.advance_day(2)
	_check(not loaded.aserrador_rules.on_sleep(1), "replaying sleep for day 1 does not unlock twice")
	_check(loaded.scope_changes.roll_day(2, true, 2).is_empty(), "replaying day 2 creates no duplicate scope request")
	_check(loaded.economy.get_balance() == balance_after_load, "replaying day 2 charges no payroll or renewal")
	_check(var_to_bytes(loaded.company.to_save()) == company_after_load, "replaying day 2 changes no company state")
	_check(var_to_bytes(loaded.contracts.to_save()) == contracts_after_load, "replaying day 2 changes no contract")
	_check(var_to_bytes(loaded.progression.to_save()) == progression_after_load, "replaying day 2 changes no progression")
	_check(not loaded.progression.is_ending_triggered(), "replaying the first Enterprise day does not fire the ending")
	_check(
		not loaded.economy.charge_obligation(saved_payroll, StringName("company_payroll_2")),
		"the payroll of the saved day cannot be charged again"
	)
	_check(not loaded.economy.charge_obligation(37, &"roundtrip_obligation"), "a fixed obligation cannot be charged twice")
	_check(not loaded.contracts.deliver(DELIVERED_ID, loaded.economy), "a delivered contract cannot be paid again")
	_check(loaded.economy.get_balance() == balance_after_load, "the replay leaves the balance untouched")
	_check(_load_emissions == 0, "the replay emits no charging, paying or ending signal")
	var load_emissions_after_replay: int = _load_emissions
	var clock_signals_after_replay: int = _clock_signals.size()

	# from_save() validates its own section: an empty section is rejected and
	# changes nothing, for every provider.
	for id: StringName in SECTION_IDS:
		var before: Dictionary = _section(loaded, id)
		_check(not _provider(loaded, id).call(&"from_save", {}), "provider '%s' rejects an empty section" % id)
		_check(var_to_bytes(_section(loaded, id)) == var_to_bytes(before), "provider '%s' changes nothing on rejection" % id)
	_check(_load_emissions == 0, "rejected sections emit no signal")

	# The loaded game keeps running: the next sleep processes exactly one day
	# and charges payroll once.
	var balance_before_sleep: int = loaded.economy.get_balance()
	loaded.session.clock.sleep()
	await process_frame
	await process_frame
	_check(loaded.day_changes == 1, "sleeping after a load processes one day change")
	_check(loaded.economy.get_balance() == balance_before_sleep - saved_payroll, "day 3 charges payroll once")
	_check(_load_emissions > load_emissions_after_replay, "the next day charges through the normal path, not through the load")
	_check(_clock_signals == [[&"day", 3]], "the next sleep emits exactly one day change")

	# The departure schedule derives from the restored discipline (75, leaves at
	# 18:30): the employee still works at 18:00 and is off shift at 19:00.
	loaded.company.advance_hour(18)
	_check(
		loaded.company.get_employees()[0]["status"] == CompanyState.STATUS_WORKING,
		"the restored employee keeps the schedule: working at 18:00"
	)
	loaded.company.advance_hour(19)
	_check(
		loaded.company.get_employees()[0]["status"] == CompanyState.STATUS_OFF_SHIFT,
		"the restored employee keeps the schedule: off shift at 19:00"
	)

	print("EVIDENCE balance=%d stage=%s enterprise_day=%d tool_tier=%d contracts=%d bars=%s" % [
		saved_balance,
		CompanyProgression.STAGE_ENTERPRISE,
		saved_enterprise_day,
		saved_tool_tier,
		saved_sections[&"contracts"][ContractsState.SAVE_KEY_CONTRACTS].size(),
		saved_sections[&"vitals"][VitalsState.SAVE_KEY_BARS],
	])
	print("EVIDENCE employees=%s" % [saved_employees])
	print("EVIDENCE stations=%s" % [saved_stations])
	print("EVIDENCE no replay: load_emissions=%d clock_signals=%d duplicate_payroll=false duplicate_delivery=false balance=%d" % [
		load_emissions_after_replay,
		clock_signals_after_replay,
		balance_after_load,
	])
	loaded.session.free()
	loaded = null


func _definition(id: StringName, client_id: StringName, work: float, price: int) -> Dictionary:
	return {
		"id": id,
		"client_id": client_id,
		"work_required": work,
		"agreed_price": price,
		"deadline_days": 4,
		"quality_expected": 70.0,
	}


func _section(world: GameWorld, id: StringName) -> Dictionary:
	match id:
		&"clock":
			return world.session.clock.to_save()
		&"economy":
			return world.economy.to_save()
		&"vitals":
			return world.vitals.to_save()
		&"contracts":
			return world.contracts.to_save()
		&"client_relations":
			return world.contracts.get_clients().to_save()
		&"attributes":
			return world.attributes.to_save()
		&"progression":
			return world.progression.to_save()
		&"company":
			return world.company.to_save()
		&"inventory":
			return world.inventory.to_save()
		&"milestones":
			return world.milestones.to_save()
		&"events":
			return world.events.to_save()
		&"aserrador":
			return world.aserrador_rules.to_save()
		&"meetings":
			return world.daily_meetings.to_save()
		&"scope_changes":
			return world.scope_changes.to_save()
		&"consumables":
			return world.consumables.to_save()
		&"policies":
			return world.policies.to_save()
		&"offer_ledger":
			return world.offer_ledger.to_save()
	return {}


func _provider(world: GameWorld, id: StringName) -> Object:
	match id:
		&"clock":
			return world.session.clock
		&"economy":
			return world.economy
		&"vitals":
			return world.vitals
		&"contracts":
			return world.contracts
		&"client_relations":
			return world.contracts.get_clients()
		&"attributes":
			return world.attributes
		&"progression":
			return world.progression
		&"company":
			return world.company
		&"inventory":
			return world.inventory
		&"milestones":
			return world.milestones
		&"events":
			return world.events
		&"aserrador":
			return world.aserrador_rules
		&"meetings":
			return world.daily_meetings
		&"scope_changes":
			return world.scope_changes
		&"consumables":
			return world.consumables
		&"policies":
			return world.policies
		&"offer_ledger":
			return world.offer_ledger
	return null


## Counts every signal that would mean a load charged, paid or ended the run.
## The clock signals are collected apart because they also prove that no day
## change was replayed.
func _watch_load_signals(world: GameWorld) -> void:
	_load_emissions = 0
	_clock_signals.clear()
	world.economy.balance_changed.connect(_count_load_emission.unbind(1))
	world.contracts.contract_status_changed.connect(_count_load_emission.unbind(2))
	world.contracts.work_added.connect(_count_load_emission.unbind(3))
	world.contracts.quality_changed.connect(_count_load_emission.unbind(2))
	world.contracts.meeting_requested.connect(_count_load_emission.unbind(1))
	world.contracts.delivered.connect(_count_load_emission.unbind(2))
	world.contracts.get_clients().esteem_changed.connect(_count_load_emission.unbind(2))
	world.company.team_changed.connect(_count_load_emission)
	world.company.employee_resigned.connect(_count_load_emission.unbind(1))
	world.progression.ending_triggered.connect(_count_load_emission)
	world.vitals.value_changed.connect(_count_load_emission.unbind(6))
	world.events.event_started.connect(_count_load_emission.unbind(1))
	world.events.event_ended.connect(_count_load_emission.unbind(1))
	world.daily_meetings.meetings_generated.connect(_count_load_emission.unbind(2))
	world.daily_meetings.meeting_changed.connect(_count_load_emission.unbind(2))
	world.daily_meetings.meeting_delegated.connect(_count_load_emission.unbind(5))
	world.scope_changes.scope_change_requested.connect(_count_load_emission.unbind(5))
	world.scope_changes.negotiation_requested.connect(_count_load_emission.unbind(2))
	world.scope_changes.request_answered.connect(_count_load_emission.unbind(2))
	world.consumables.item_used.connect(_count_load_emission.unbind(2))
	world.consumables.effect_started.connect(_count_load_emission.unbind(2))
	world.consumables.effect_ended.connect(_count_load_emission.unbind(1))
	world.consumables.stress_penalty_requested.connect(_count_load_emission.unbind(1))
	world.policies.policy_changed.connect(_count_load_emission.unbind(3))
	world.policies.decision_made.connect(_count_load_emission.unbind(1))
	world.session.clock.hour_changed.connect(func(hour: int) -> void: _clock_signals.append([&"hour", hour]))
	world.session.clock.day_changed.connect(func(day: int) -> void: _clock_signals.append([&"day", day]))
	world.session.clock.day_locked.connect(func() -> void: _clock_signals.append([&"locked"]))


func _count_load_emission() -> void:
	_load_emissions += 1


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	printerr("FAIL test_game_save_round_trip: %s" % message)
