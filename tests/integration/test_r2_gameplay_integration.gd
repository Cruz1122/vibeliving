extends SceneTree
## Headless integration test of all R2 gameplay modules wired into SessionFlow
## through the real main scene: UnexpectedEvents, DailyMeetings, ScopeChanges,
## ConsumablesInventory, EnterprisePolicies, AserradorMeeting/Rules, and Continue
## persistence across restarts.
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_r2_gameplay_integration.gd

const MAIN := preload("res://game/app/app_root.tscn")
const SLEEP_FADE_WAIT_SECONDS := 12.0

var _failures: int = 0
var _save_path: String = "user://r2_gameplay_integration_%d_%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := _open_game()
	var flow := app.get_node("SessionFlow")
	var ui := app.presentation_mount
	var title: Control = ui.get_node("TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	# The R4 pass puts «Crea tu personaje» before the intro; confirming it starts the run.
	(ui.get_node("CharacterCreator") as Control).confirm()
	var intro: Control = ui.get_node("IntroCinematic")
	intro.cinematic_finished.emit(&"intro_resignation")
	await process_frame
	# Freeze random day-4+ event rolls so scripted scenarios stay deterministic.
	flow.events.from_save({"last_day": 999, "active": []})

	# Fund the run and promote to Startup so offers, stations, and dailies unlock.
	flow.economy.credit(250000, &"r2_integration_grant")
	await _interact(app, &"door_startup")
	_check(flow.progression.get_stage() == CompanyProgression.STAGE_STARTUP, "Startup unlocks via door interaction")

	# Sleep once to roll day 2 Startup offers; El Aserrador stays locked until S04 (T-543).
	await _interact(app, &"bed")
	await process_frame
	_check(not flow.aserrador_rules.is_aserrador_unlocked(), "sleeping on day 1 without S04 keeps El Aserrador rules locked")

	await _test_unexpected_events_and_continue(app)

	app = _open_game()
	_continue_game(app)
	await _test_consumables_and_continue(app)

	app = _open_game()
	_continue_game(app)
	await _test_daily_meetings_startup_and_enterprise(app)
	await _test_scope_changes_and_continue(app)

	app = _open_game()
	_continue_game(app)
	await _test_scope_restore_and_enterprise_policies(app)

	_stop_audio(app)
	await process_frame
	await create_timer(0.1).timeout
	app.free()

	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)
	if _failures == 0:
		print("PASS test_r2_gameplay_integration: events, consumables, daily meetings, scope changes, policies, Continue")
	quit(0 if _failures == 0 else 1)


func _test_unexpected_events_and_continue(app: AppRoot) -> void:
	var flow := app.get_node("SessionFlow")
	var ui := app.presentation_mount
	var hud: Control = ui.get_node("Hud")
	var phone: Control = ui.get_node("Phone")

	# 1. Connectivity blocks ScrollTok & Crews and updates HUD notices cleanly.
	_check(flow.events.trigger_event(UnexpectedEvents.EVENT_CONNECTIVITY), "connectivity event triggers")
	_check(hud.get_active_events() == [UnexpectedEvents.EVENT_CONNECTIVITY], "HUD shows active connectivity chip")
	_press_action(&"open_phone")
	phone.open_app(&"scrolltok")
	phone.scrolltok_start_requested.emit()
	_check(not phone.is_scrolltok_active_shown(), "connectivity blocks ScrollTok activation")
	_check(is_equal_approx(flow.session.clock.time_scale, 1.0), "connectivity keeps clock time_scale at 1.0")
	phone.policy_toggle_requested.emit(EnterprisePolicies.POLICY_MIN_PROFIT, true)
	_check(not flow.policies.is_policy_enabled(EnterprisePolicies.POLICY_MIN_PROFIT), "connectivity blocks policy mutations")
	phone.request_close()

	flow.session.clock.advance(GameClock.REAL_SECONDS_PER_GAME_HOUR)
	_check(not flow.events.is_event_active(UnexpectedEvents.EVENT_CONNECTIVITY), "connectivity ends after 1 game hour")
	_check(hud.get_active_events().is_empty(), "HUD clears connectivity chip when event ends")

	# 2. AI Outage downgrades station work factor to contingency tier and survives Continue.
	_check(flow.company.change_tool(&"computer", 3), "home computer upgrades to tier 3 before AI outage")
	var offers: Array[Dictionary] = phone.get_contract_offers()
	_check(not offers.is_empty(), "day 2 has contract offers for vibecoding contingency check")
	if not offers.is_empty():
		var first_id: StringName = offers[0]["id"]
		phone.contract_accept_requested.emit(first_id)
		var story: Control = ui.get_node_or_null("AserradorCinematic")
		if story != null:
			for beat: int in range(story.get_beat_count() + 1):
				story.skip_beat()
		var sawing: Control = ui.get_node_or_null("SawingMinigame")
		if sawing != null:
			_solve_sawing_perfect(sawing)

	_check(flow.events.trigger_event(UnexpectedEvents.EVENT_AI_OUTAGE), "ai_outage event triggers")
	_check(hud.get_active_events().has(UnexpectedEvents.EVENT_AI_OUTAGE), "HUD shows active ai_outage chip")
	await _interact(app, &"computer")
	var computer: Control = ui.get_node("ComputerScreen")
	_check(computer.visible and flow._vibecoding.is_active(), "computer opens during ai_outage")
	var contingency_factor: float = CompanyState.TOOL_TIERS[CompanyState.CONTINGENCY_TIER].work_factor
	_check(
		is_equal_approx(flow.events.get_station_work_factor(&"computer"), contingency_factor),
		"ai_outage forces contingency work factor on player computer"
	)
	_check(
		is_equal_approx(flow._vibecoding._tool_factor, contingency_factor),
		"vibecoding session uses contingency tool factor during ai_outage"
	)
	computer.computer_close_requested.emit()

	# Save via sleep; hour-based ai_outage stays active across sleep and Continue.
	await _interact(app, &"bed")
	await process_frame
	app.free()


func _test_consumables_and_continue(app: AppRoot) -> void:
	var flow := app.get_node("SessionFlow")
	var ui := app.presentation_mount
	var hud: Control = ui.get_node("Hud")

	# Verify AI outage persisted across Continue and expires after 2 game hours.
	_check(flow.events.is_ai_outage_active(), "Continue preserves active ai_outage")
	_check(hud.get_active_events().has(UnexpectedEvents.EVENT_AI_OUTAGE), "Continue restores ai_outage HUD chip")
	flow.session.clock.advance(GameClock.REAL_SECONDS_PER_GAME_HOUR * 2.0)
	_check(not flow.events.is_ai_outage_active(), "ai_outage ends after 2 game hours post-Continue")
	_check(hud.get_active_events().is_empty(), "HUD clears restored ai_outage chip on end")

	# Buy Speedmin from real D2 shop, drink via HUD quick slot + viewmodel, verify multiplier & Continue.
	await _interact(app, &"shop_d2")
	var shop: Control = ui.get_node("SellPanel")
	_check(shop.visible, "the D2 counter opens the sell panel")
	flow._purchase_item(&"d2", &"speedmin")
	flow._purchase_item(&"d2", &"speedmin")
	shop.close_requested.emit()
	# New games start with an empty hotbar, so the slot the test presses gets its item first.
	_check(hud.get_quick_slot_ids() == [&"phone", &"vaper", &"papas", &"speedmin"], "the quick slots keep their order")
	flow._assign_quick_item(3, &"speedmin")
	flow._refresh_quick_inventory()
	_check(flow._inventory.count_owned(&"speedmin") == 2, "D2 purchase adds 2 Speedmin to ShopInventory")
	_check(flow.consumables.get_count(&"speedmin") == 2, "D2 purchase adds 2 Speedmin to ConsumablesInventory")
	_check(hud.get_quick_slot_count(&"speedmin") == 2, "HUD quick slot shows 2 Speedmin")

	hud.quick_slot_select_requested.emit(&"speedmin")
	var view: CanvasLayer = flow._viewmodel
	var anim: AnimationPlayer = view.find_child("AnimationPlayer", true, false)
	anim.advance(anim.get_animation(&"equip").length + 0.03)
	# Holding use drinks one sip per tick (d2_speedmin.tres); the last sip ends
	# the hold and the throw follows.
	flow._use_selected_item(true)
	_check(view._holding, "Speedmin can be consumed from quick slot")
	for _frame: int in 200:
		if not view._holding:
			break
		view._process(0.05)
	flow._use_selected_item(false)
	anim.advance(anim.get_animation(&"use").length + 0.03)
	anim.advance(anim.get_animation(view.THROW_CLIP).length + 0.03)

	_check(flow.consumables.is_effect_active() and flow.consumables.get_active_item_id() == &"speedmin", "drinking Speedmin activates its effect")
	_check(flow._work_source.get_work_multiplier() >= 1.25, "Speedmin raises combined WorkMultiplierSource >= 1.25")
	_check(flow.consumables.get_count(&"speedmin") == 1, "drinking consumes 1 Speedmin from ConsumablesInventory")
	_check(hud.get_quick_slot_count(&"speedmin") == 1, "HUD quick slot drops to 1 Speedmin after throw")

	# Save mid-day and Continue with Speedmin active, then advance 2h for natural stress crash.
	# A night ages the effect since T-130 (A09-004; test_sleep_flow pins that), so the save
	# that has to carry an active effect is written without sleeping.
	_check(flow.session.save_service.save_now() == OK, "the run saves mid-day with Speedmin active")
	app.free()

	app = _open_game()
	_continue_game(app)
	flow = app.get_node("SessionFlow")
	var vitals: VitalsState = app.get_player_vitals()
	_check(flow.consumables.is_effect_active() and is_equal_approx(flow.consumables.get_remaining_game_hours(), 2.0), "Continue preserves active Speedmin duration (2.0h)")
	var stress_before_expiry: float = vitals.get_bar_value(&"stress")
	flow.session.clock.advance(GameClock.REAL_SECONDS_PER_GAME_HOUR * 2.0)
	_check(not flow.consumables.is_effect_active(), "Speedmin expires after 2 game hours")
	_check(
		is_equal_approx(vitals.get_bar_value(&"stress"), minf(1.0, stress_before_expiry + 0.10)),
		"expired Speedmin applies +0.10 stress penalty to player vitals"
	)
	await _interact(app, &"bed")
	await process_frame
	app.free()


func _test_daily_meetings_startup_and_enterprise(app: AppRoot) -> void:
	var flow := app.get_node("SessionFlow")
	var ui := app.presentation_mount
	var phone: Control = ui.get_node("Phone")

	# Ensure we have at least 2 active non-intro contracts in Startup.
	_open_projects(flow, phone, 2)
	var active_ids: Array[StringName] = flow.contracts.get_ids_with_status(ContractsState.STATUS_ACTIVE)
	_check(active_ids.size() >= 2, "Startup run has at least 2 active projects for daily meetings")

	# Advance from 08:00 -> 09:00: Startup publishes one daily meeting per active project.
	flow.session.clock.advance(GameClock.REAL_SECONDS_PER_GAME_HOUR)
	var meetings: Array[DailyMeetings.DailyMeeting] = flow.daily_meetings.get_meetings()
	_check(meetings.size() == active_ids.size(), "09:00 publishes one daily meeting per active project")
	_check(phone.get_daily_meetings().size() == active_ids.size(), "Phone receives generated daily meetings")

	if meetings.size() >= 2:
		var m_attend: DailyMeetings.DailyMeeting = meetings[0]
		var m_skip: DailyMeetings.DailyMeeting = meetings[1]
		var won_before: int = flow.attributes.get_won_meetings()
		phone.meeting_attend_requested.emit(m_attend.get_id())
		var sawing: Control = ui.get_node_or_null("SawingMinigame")
		_check(sawing != null and sawing.is_running(), "attending a daily meeting opens SawingMinigame")
		if sawing != null:
			_solve_sawing_perfect(sawing)
		_check(flow.daily_meetings.get_meeting(m_attend.get_id()).get_state() == DailyMeetings.STATE_ATTENDED, "attended daily meeting transitions to attended")
		_check(flow.attributes.get_won_meetings() == won_before + 1, "winning daily SawingMinigame increments won_meetings")

		var skipped_project: StringName = m_skip.get_project_id()
		var skipped_client: StringName = m_skip.get_client_id()
		var quality_before: float = flow.contracts.get_quality(skipped_project)
		var esteem_before: float = flow.contracts.get_clients().get_esteem(skipped_client)
		phone.meeting_skip_requested.emit(m_skip.get_id())
		_check(flow.daily_meetings.get_meeting(m_skip.get_id()).get_state() == DailyMeetings.STATE_SKIPPED, "skipping daily meeting marks state skipped")
		_check(is_equal_approx(flow.contracts.get_quality(skipped_project), quality_before - 3.0), "skipping daily meeting drops project quality by 3")
		_check(is_equal_approx(flow.contracts.get_clients().get_esteem(skipped_client), esteem_before - 1.0), "skipping daily meeting drops client esteem by 1")

	# Advance past 13:00 on next day to verify pending daily expiration.
	await _interact(app, &"bed")
	await process_frame
	flow.session.clock.advance(GameClock.REAL_SECONDS_PER_GAME_HOUR) # 09:00
	var next_meetings: Array[DailyMeetings.DailyMeeting] = flow.daily_meetings.get_meetings()
	_check(not next_meetings.is_empty(), "next day at 09:00 generates fresh daily meetings")
	flow.session.clock.advance(GameClock.REAL_SECONDS_PER_GAME_HOUR * 4.0) # 13:00
	for meeting: DailyMeetings.DailyMeeting in flow.daily_meetings.get_meetings():
		_check(meeting.get_state() == DailyMeetings.STATE_EXPIRED, "13:00 clock tick expires pending daily meeting")

	# Promote to Enterprise and hire coordination + acquisition + development roles across days.
	await _interact(app, &"door_enterprise")
	_check(flow.progression.get_stage() == CompanyProgression.STAGE_ENTERPRISE, "Enterprise unlocks via door interaction")
	await _hire_enterprise_roles(app)

	# On a fresh morning at 09:00 in Enterprise, delegate a pending meeting to coordinator.
	await _interact(app, &"bed")
	await process_frame
	flow.session.clock.advance(GameClock.REAL_SECONDS_PER_GAME_HOUR) # 09:00
	var enterprise_meetings: Array[DailyMeetings.DailyMeeting] = flow.daily_meetings.get_pending_meetings()
	_check(not enterprise_meetings.is_empty(), "Enterprise 09:00 has pending daily meeting to delegate")
	if not enterprise_meetings.is_empty():
		var target_id: StringName = enterprise_meetings[0].get_id()
		phone.meeting_delegate_requested.emit(target_id)
		_check(not ui.has_node("SawingMinigame"), "delegating daily meeting does not open SawingMinigame")
		_check(flow.daily_meetings.get_meeting(target_id).get_state() == DailyMeetings.STATE_DELEGATED, "Enterprise daily meeting delegates cleanly")


## Opens offers as projects through the staff-automation path (ContractsState.accept).
## The player path now waits for the acquisition meeting and its furniture setup, which
## test_narrative_scene_triggers and test_freelancer_run cover; these scenarios only need
## active projects.
func _open_projects(flow: Node, phone: Control, wanted: int) -> void:
	for offer: Dictionary in phone.get_contract_offers():
		if flow.contracts.get_ids_with_status(ContractsState.STATUS_ACTIVE).size() >= wanted:
			return
		flow.contracts.accept(offer["id"], flow.session.clock.get_day())


func _test_scope_changes_and_continue(app: AppRoot) -> void:
	var flow := app.get_node("SessionFlow")
	var ui := app.presentation_mount
	var phone: Control = ui.get_node("Phone")

	# Ensure at least 3 active contracts inside [30%, 80%] progress so ScopeChanges rolls 3 requests.
	# Bounded: a day that rolls no offers must fail the check below instead of hanging the run.
	for _day: int in 5:
		_open_projects(flow, phone, 3)
		if flow.contracts.get_ids_with_status(ContractsState.STATUS_ACTIVE).size() >= 3:
			break
		await _interact(app, &"bed")
		await process_frame

	var active_ids: Array[StringName] = flow.contracts.get_ids_with_status(ContractsState.STATUS_ACTIVE)
	_check(active_ids.size() >= 3, "have 3 active contracts for accept/reject/negotiate scope tests")
	for cid: StringName in active_ids:
		var req_work: float = flow.contracts.get_work_required(cid)
		var done_work: float = flow.contracts.get_work_done(cid)
		if done_work < req_work * 0.45:
			flow.contracts.add_work(cid, req_work * 0.45 - done_work)
	flow.scope_changes._roll = func(_chance: float) -> bool: return true

	# Disable policies briefly so Enterprise day change does not auto-alter offers prematurely.
	for policy_id: StringName in EnterprisePolicies.POLICY_IDS:
		flow.policies.set_policy(policy_id, int(flow.policies.get_policy(policy_id)["value"]), false)

	# Unlock El Aserrador via S04 milestone so day change rolls scope changes (T-543).
	flow._milestones.mark_scene(&"S04")
	flow.aserrador_rules.unlock_from_cinematic()

	await _interact(app, &"bed")
	await process_frame
	var requests: Array[ScopeChanges.ScopeChangeRequest] = flow.scope_changes.get_pending_requests()
	_check(requests.size() >= 3, "day change rolls pending ScopeChanges for active mid-progress contracts")
	_check(phone.get_change_requests().size() >= 3, "Phone shows rolled scope change requests")

	if requests.size() >= 3:
		# 1. Accept
		var r_accept: ScopeChanges.ScopeChangeRequest = requests[0]
		var c_accept: StringName = r_accept.get_contract_id()
		var work_before_accept: float = flow.contracts.get_work_required(c_accept)
		phone.change_request_accept_requested.emit(r_accept.get_id())
		_check(flow.scope_changes.get_request(r_accept.get_id()).get_state() == ScopeChanges.STATE_ACCEPTED, "accepting scope change marks request accepted")
		_check(is_equal_approx(flow.contracts.get_work_required(c_accept), work_before_accept * 1.20), "accepting scope change increases work_required by 20%")

		# 2. Reject
		var r_reject: ScopeChanges.ScopeChangeRequest = requests[1]
		var c_reject: StringName = r_reject.get_contract_id()
		var esteem_before: float = flow.contracts.get_clients().get_esteem(r_reject.get_client_id())
		phone.change_request_reject_requested.emit(r_reject.get_id())
		_check(flow.scope_changes.get_request(r_reject.get_id()).get_state() == ScopeChanges.STATE_REJECTED, "rejecting scope change marks request rejected")
		_check(is_equal_approx(flow.contracts.get_clients().get_esteem(r_reject.get_client_id()), esteem_before - float(ScopeChanges.ESTEEM_COST)), "rejecting scope change drops client esteem by 3")

		# 3. The phone requests an in-person negotiation. The physical world
		# and its minigame are exercised by the narrative integration test.
		var r_neg: ScopeChanges.ScopeChangeRequest = requests[2]
		var c_neg: StringName = r_neg.get_contract_id()
		var work_before_neg: float = flow.contracts.get_work_required(c_neg)
		var price_before_neg: int = flow.contracts.get_agreed_price(c_neg)
		phone.change_request_negotiate_requested.emit(r_neg.get_id())
		_check(ui.get_node_or_null("SawingMinigame") == null, "the phone waits for the face-to-face negotiation")
		_check(flow._client_visits.scope_request_id == r_neg.get_id(), "the requested scope change has a client visit")
		_check(flow.scope_changes.resolve_negotiation(r_neg.get_id(), true), "apply the result of a won scope negotiation")
		flow._client_visits.clear()
		_check(flow.scope_changes.get_request(r_neg.get_id()).get_state() == ScopeChanges.STATE_ACCEPTED, "winning scope negotiation marks request accepted")
		_check(is_equal_approx(flow.contracts.get_work_required(c_neg), work_before_neg * 1.20), "won scope negotiation increases work_required by 20%")
		_check(flow.contracts.get_agreed_price(c_neg) == roundi(float(price_before_neg) * 1.25), "won scope negotiation increases agreed_price by 25%")
		var phone_card: Dictionary = _find_phone_contract(phone, c_neg)
		_check(int(phone_card.get("payment", 0)) == flow.contracts.get_agreed_price(c_neg), "Phone contract card refreshes negotiated payment")
		_check(int(phone_card.get("work_required", 0)) == roundi(flow.contracts.get_work_required(c_neg)), "Phone contract card refreshes negotiated work_required")

	# Save via sleep and Continue in the next step.
	await _interact(app, &"bed")
	await process_frame
	app.free()


func _test_scope_restore_and_enterprise_policies(app: AppRoot) -> void:
	var flow := app.get_node("SessionFlow")
	var ui := app.presentation_mount
	var phone: Control = ui.get_node("Phone")

	_check(phone.get_change_requests().size() >= 3, "Continue restores ScopeChanges cards on Phone")

	# Configure Enterprise policies via Phone signals and verify live offer policy_match updates.
	phone.policy_value_requested.emit(EnterprisePolicies.POLICY_MIN_PROFIT, 1000)
	phone.policy_toggle_requested.emit(EnterprisePolicies.POLICY_MIN_PROFIT, true)
	phone.policy_value_requested.emit(EnterprisePolicies.POLICY_MAX_DIFFICULTY, 5)
	phone.policy_toggle_requested.emit(EnterprisePolicies.POLICY_MAX_DIFFICULTY, true)

	_check(flow.policies.is_policy_enabled(EnterprisePolicies.POLICY_MIN_PROFIT), "Phone signal enables min_profit policy")
	_check(int(flow.policies.get_policy(EnterprisePolicies.POLICY_MIN_PROFIT)["value"]) == 1000, "Phone signal updates min_profit value")
	var offers: Array[Dictionary] = phone.get_contract_offers()
	_check(not offers.is_empty(), "Enterprise offers exist to test policy_match badges")
	for offer: Dictionary in offers:
		var rec: Dictionary = flow.contracts.get_contract(offer["id"])
		var data: ContractData = flow._content.get_contract(offer["id"])
		var match_dict := {
			"id": offer["id"],
			"agreed_price": rec.get("agreed_price", 0),
			"deadline_days": rec.get("deadline_days", 0),
			"difficulty": data.difficulty if data != null else 1,
		}
		_check(
			bool(offer.get("policy_match", false)) == flow.policies.matches_policies(match_dict),
			"Phone offer policy_match matches EnterprisePolicies evaluation"
		)

	# Broaden policies to guarantee acceptance on next day's rolled offers, force 0 error roll,
	# and confirm EnterprisePolicies.run_day runs automatically on day change.
	phone.policy_value_requested.emit(EnterprisePolicies.POLICY_MIN_PROFIT, 0)
	flow.policies._error_roll = func(_chance: float) -> bool: return false
	# The morning board stays quiet while an offer is waiting, so clear the ones the badge
	# checks above left open; the day change then rolls fresh offers for the policies.
	for offer: Dictionary in phone.get_contract_offers():
		phone.contract_reject_requested.emit(offer["id"])
	await _interact(app, &"bed")
	await process_frame

	var day_decisions: Array[Dictionary] = flow.policies.get_last_decisions()
	_check(not day_decisions.is_empty(), "day change executes EnterprisePolicies.run_day on rolled offers")
	# The 08:00 board ran while staff was still off-shift, so it reserved no one.
	# Advance to the 09:00 shift start and re-evaluate the still-open offers.
	flow.session.clock.advance(GameClock.REAL_SECONDS_PER_GAME_HOUR)
	var decisions: Array[Dictionary] = flow.policies.run_day(flow.session.clock.get_day())
	var any_accepted := false
	for decision: Dictionary in decisions:
		if bool(decision.get("accepted", false)) and decision.get("assigned_to", &"") != &"":
			any_accepted = true
			break
	_check(any_accepted, "EnterprisePolicies automatically accepts and assigns a matching offer to a free developer")


func _hire_enterprise_roles(app: AppRoot) -> void:
	var flow := app.get_node("SessionFlow")
	flow.company.set_run_seed(1337)
	var needed_roles: Array[StringName] = [
		CompanyState.ROLE_COORDINATION,
		CompanyState.ROLE_ACQUISITION,
		CompanyState.ROLE_DEVELOPMENT,
	]
	# Place 4 stations across Startup/Enterprise rooms so staff & free developers fit.
	for i: int in range(4):
		var station_id := StringName("r2_station_%d" % i)
		flow.company.add_station(station_id, &"startup_1")
		# PR #355: only a developer at a level I+ station is eligible for policies.
		# Register the desk in the billing map so the developer seat can buy a tool.
		flow._office_billing.register_station(station_id, i)

	var day_guard: int = 0
	while not needed_roles.is_empty() and day_guard < 10:
		day_guard += 1
		for candidate: Dictionary in flow.company.get_candidates():
			var role: StringName = candidate["role"]
			if not needed_roles.has(role):
				continue
			var free_station := _find_free_station(flow)
			if free_station == &"":
				break
			var emp_id: StringName = flow.company.hire(candidate["id"], free_station)
			if emp_id != &"":
				needed_roles.erase(role)
				if role == CompanyState.ROLE_DEVELOPMENT:
					flow.company.change_tool(free_station, 1)
		if not needed_roles.is_empty():
			await _interact(app, &"bed")
			await process_frame
	_check(needed_roles.is_empty(), "hired coordination, acquisition, and development staff in Enterprise")


func _find_free_station(flow: Node) -> StringName:
	for station: Dictionary in flow.company.get_stations():
		if bool(station.get("free", false)):
			return station["id"]
	return &""


func _find_phone_contract(phone: Control, contract_id: StringName) -> Dictionary:
	for entry: Dictionary in phone.get_contracts():
		if entry["id"] == contract_id:
			return entry
	return {}


func _solve_sawing_perfect(sawing: Control) -> void:
	sawing.advance(sawing.intro_seconds + 0.01)
	var guard: int = 0
	while sawing.is_running() and sawing.get_phase_name() != "summary" and guard < 60:
		guard += 1
		var phase: String = sawing.get_phase_name()
		if phase == "speak":
			sawing.advance(sawing.speak_seconds + 0.01)
		elif phase == "typing":
			var target: String = sawing._lines[sawing.get_line_index()]["target"]
			for i: int in range(target.length()):
				sawing.type_letter(target.substr(i, 1))
			if sawing.get_phase_name() == "feedback":
				sawing.advance(sawing.feedback_seconds + 0.01)
		elif phase == "feedback":
			sawing.advance(sawing.feedback_seconds + 0.01)
		else:
			sawing.advance(0.1)
	if sawing.is_running() and sawing.get_phase_name() == "summary":
		sawing.advance(sawing.summary_seconds + 0.01)


func _open_game() -> AppRoot:
	var app := MAIN.instantiate() as AppRoot
	app.save_path = _save_path
	root.add_child(app)
	return app


func _continue_game(app: AppRoot) -> void:
	var title: Control = app.presentation_mount.get_node("TitleMenu")
	_check(title.get_save_status() == &"READY", "reopening game offers Continue")
	title.continue_requested.emit()
	title.exit_transition_finished.emit()


func _press_action(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	root.push_input(event)


func _interact(app: AppRoot, id: StringName) -> void:
	var player := app.world_mount.get_node("FpsController") as FpsController
	# T-130 (A01-011): the bed ignores a new sleep while the previous fade runs, so a
	# scripted night waits for the fade like a player would.
	if id == &"bed":
		await _wait_for_sleep_fade(app)
	# The lying animation freezes look and interaction until the fade wakes the player.
	# The domain transition is already done, so the test wakes the player early.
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


func _wait_for_sleep_fade(app: AppRoot) -> void:
	var flow := app.get_node("SessionFlow")
	var waited := 0.0
	while flow._fade_running and waited < SLEEP_FADE_WAIT_SECONDS:
		await create_timer(0.1).timeout
		waited += 0.1
	_check(not flow._fade_running, "the previous sleep fade ends before the bed is used again")


func _aim_and_interact(player: CharacterBody3D, point: Vector3, id: StringName) -> void:
	var head: Node3D = player.get_node("Head")
	var ray: RayCast3D = head.get_node("Camera3D/InteractionRay")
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


func _stop_audio(app: AppRoot) -> void:
	var flow := app.get_node_or_null("SessionFlow")
	if flow == null or flow._audio == null:
		return
	flow._audio.stop_voices()
	for player_node: Node in flow._audio.find_children("*", "AudioStreamPlayer", true, false):
		(player_node as AudioStreamPlayer).stop()
	for player_3d: Node in flow._audio.find_children("*", "AudioStreamPlayer3D", true, false):
		(player_3d as AudioStreamPlayer3D).stop()


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	printerr("FAIL test_r2_gameplay_integration: %s" % message)
