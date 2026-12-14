extends SceneTree
## Headless unit test for the contracts state module (#116).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/contracts/tests/test_contracts_state.gd

const ContractsStateScript: GDScript = preload("res://game/gameplay/contracts/contracts_state.gd")
const EconomyStateScript: GDScript = preload("res://game/gameplay/economy/economy_state.gd")

const INTRO_ID: StringName = &"contract_intro"
const REGULAR_ID: StringName = &"contract_regular"
const CLIENTS_ID: StringName = &"contract_clients"
const UNKNOWN_ID: StringName = &"contract_unknown"

const CLIENT_INTRO: StringName = &"client_intro"
const CLIENT_REGULAR: StringName = &"client_regular"

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1


var _failures: int = 0
var _status_events: Array = []
var _meetings: Array[StringName] = []


func _initialize() -> void:
	_test_new_state_is_empty()
	_test_intro_contract_pays_once()
	_test_work_caps_and_ready_state()
	_test_full_work_with_low_quality()
	_test_deadline_marks_late()
	_test_deadline_changes_move_by_whole_hours()
	_test_late_flips_on_the_deadline_hour()
	_test_late_delivery_is_allowed()
	_test_late_contract_can_be_cancelled()
	_test_negotiation_can_be_cancelled_for_free()
	_test_late_contract_is_workable_and_pays_the_late_ratio()
	_test_delivery_needs_the_work_done()
	_test_meeting_only_after_sawing_unlock()
	_test_invalid_transitions_are_rejected()
	_test_cancel_and_lost_states()
	_test_declining_an_offer_is_free()
	_test_new_contract_starts_with_a_margin_over_the_expected_quality()
	_test_offer_carries_its_expected_quality()
	_test_payout_is_linear_inside_the_tolerance_band()
	_test_tool_one_at_ninety_percent_accuracy_pays_the_full_price()
	_test_contract_view_exposes_the_collaborator_api()
	_test_instances_are_independent()
	_test_recovery_delivery_pays_by_outcome()
	_test_perfect_recovery_pays_the_on_time_quality_grade()

	if _failures == 0:
		print("PASS test_contracts_state")
	else:
		printerr("FAIL test_contracts_state: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _new_state() -> ContractsState:
	_status_events.clear()
	_meetings.clear()
	var contracts: ContractsState = ContractsStateScript.new({
		"sawing_unlock_day": 3,
		"starting_quality": 80.0,
	})
	contracts.contract_status_changed.connect(_on_status_changed)
	contracts.meeting_requested.connect(_on_meeting_requested)
	return contracts


func _on_status_changed(contract_id: StringName, status: StringName) -> void:
	_status_events.append([contract_id, status])


func _on_meeting_requested(contract_id: StringName) -> void:
	_meetings.append(contract_id)


func _intro_definition() -> Dictionary:
	return {
		"id": INTRO_ID,
		"client_id": CLIENT_INTRO,
		"work_required": 20.0,
		"agreed_price": 200,
		"deadline_days": 3,
		"quality_expected": 80.0,
	}


func _regular_definition(id: StringName = REGULAR_ID) -> Dictionary:
	return {
		"id": id,
		"client_id": CLIENT_REGULAR,
		"work_required": 10.0,
		"agreed_price": 100,
		"deadline_days": 2,
		"quality_expected": 80.0,
	}


func _test_new_state_is_empty() -> void:
	var contracts: ContractsState = _new_state()

	_check(contracts.get_contract_ids().is_empty(), "a new state has no contracts")
	_check(not contracts.has_contract(UNKNOWN_ID), "an unknown contract is not tracked")
	_check(contracts.get_status(UNKNOWN_ID) == ContractsStateScript.STATUS_NONE, "an unknown contract has no status")
	_check(contracts.add_work(UNKNOWN_ID, 5.0) == 0.0, "work on an unknown contract applies nothing")
	_check(not contracts.deliver(UNKNOWN_ID, null), "delivering an unknown contract fails")


func _test_intro_contract_pays_once() -> void:
	var contracts: ContractsState = _new_state()
	var economy: EconomyState = EconomyStateScript.new()

	_check(contracts.add_offer(_intro_definition()), "the intro contract becomes an offer")
	_check(contracts.get_status(INTRO_ID) == ContractsStateScript.STATUS_OFFER, "an added contract is an offer")
	_check(contracts.accept(INTRO_ID, 1), "the intro contract is accepted on day 1")
	_check(contracts.get_status(INTRO_ID) == ContractsStateScript.STATUS_ACTIVE, "an accepted contract is active")
	_check(contracts.get_deadline_day(INTRO_ID) == 4, "a 3-day deadline accepted on day 1 ends on day 4")

	_check(not contracts.deliver(INTRO_ID, economy), "an unfinished contract cannot be delivered")
	_check(economy.get_balance() == -80, "a rejected delivery pays nothing")

	_check(contracts.add_work(INTRO_ID, 20.0) == 20.0, "the intro contract takes its 20 work units")
	_check(contracts.get_status(INTRO_ID) == ContractsStateScript.STATUS_READY, "full work leaves the contract ready")

	_check(contracts.deliver(INTRO_ID, economy), "the ready contract is delivered")
	_check(contracts.get_status(INTRO_ID) == ContractsStateScript.STATUS_DELIVERED, "a delivered contract stays delivered")
	_check(economy.get_balance() == 120, "accepting and delivering the intro contract leaves the balance at 120")

	_check(not contracts.deliver(INTRO_ID, economy), "delivering twice is rejected")
	_check(economy.get_balance() == 120, "delivering twice pays once")


func _test_work_caps_and_ready_state() -> void:
	var contracts: ContractsState = _new_state()
	contracts.add_offer(_intro_definition())
	contracts.accept(INTRO_ID, 1)

	_check(contracts.add_work(INTRO_ID, 15.0) == 15.0, "partial work is fully applied")
	_check(contracts.get_remaining_work(INTRO_ID) == 5.0, "remaining work drops to 5")
	_check(contracts.get_status(INTRO_ID) == ContractsStateScript.STATUS_ACTIVE, "a partially worked contract is still active")
	_check(contracts.add_work(INTRO_ID, 10.0) == 5.0, "work is capped at what is missing")
	_check(contracts.get_work_done(INTRO_ID) == 20.0, "work never exceeds the requirement")
	_check(contracts.get_remaining_work(INTRO_ID) == 0.0, "no work remains")
	_check(contracts.add_work(INTRO_ID, 5.0) == 0.0, "a ready contract takes no more work")


func _test_full_work_with_low_quality() -> void:
	var contracts: ContractsState = _new_state()
	contracts.add_offer(_intro_definition())
	contracts.accept(INTRO_ID, 1)

	_check(contracts.get_quality(INTRO_ID) == 80.0, "quality starts at the injected 80")
	_check(contracts.apply_quality_delta(INTRO_ID, -40.0), "a miss can lower quality")
	_check(contracts.get_quality(INTRO_ID) == 40.0, "quality is 40, below 50")
	contracts.add_work(INTRO_ID, 20.0)

	_check(contracts.get_status(INTRO_ID) == ContractsStateScript.STATUS_READY, "the contract is ready at 100% work")
	_check(contracts.get_quality(INTRO_ID) == 40.0, "progress does not overwrite quality")


func _test_deadline_marks_late() -> void:
	var contracts: ContractsState = _new_state()
	contracts.add_offer(_intro_definition())
	contracts.add_offer(_regular_definition())
	contracts.accept(INTRO_ID, 1)
	contracts.accept(REGULAR_ID, 1)
	contracts.add_work(REGULAR_ID, 10.0)

	_check(contracts.advance_day(4) == 1, "the 2-day contract flips on day 4, the 3-day one is still on time")
	_check(contracts.get_status(REGULAR_ID) == ContractsStateScript.STATUS_LATE, "a ready contract past its deadline becomes late")
	_check(contracts.get_status(INTRO_ID) == ContractsStateScript.STATUS_ACTIVE, "an active contract before its deadline stays active")
	_check(contracts.advance_day(5) == 1, "the 3-day contract flips once its deadline passed")
	_check(contracts.get_status(INTRO_ID) == ContractsStateScript.STATUS_LATE, "an active contract past its deadline becomes late")


func _test_late_delivery_is_allowed() -> void:
	var contracts: ContractsState = _new_state()
	var economy: EconomyState = EconomyStateScript.new()
	contracts.add_offer(_intro_definition())
	contracts.accept(INTRO_ID, 1)
	contracts.add_work(INTRO_ID, 20.0)
	contracts.advance_day(6)

	_check(contracts.get_status(INTRO_ID) == ContractsStateScript.STATUS_LATE, "the contract is late")
	_check(contracts.deliver(INTRO_ID, economy), "a late contract can still be delivered")
	_check(contracts.get_status(INTRO_ID) == ContractsStateScript.STATUS_DELIVERED, "the late contract ends delivered")


## The deadline is stored as an absolute game hour (days start at 08:00, so a
## 2-day project accepted on day 1 ends at 04:00 of day 3 = hour 68) and a
## negotiated change moves it by exactly that many hours (T-523, A24-008).
func _test_deadline_changes_move_by_whole_hours() -> void:
	var contracts: ContractsState = _new_state()
	contracts.add_offer(_regular_definition())
	contracts.accept(REGULAR_ID, 1)
	_check(contracts.get_deadline_hour(REGULAR_ID) == 68, "a 2-day deadline accepted on day 1 ends at hour 68")
	_check(contracts.get_deadline_day(REGULAR_ID) == 3, "and that hour falls on day 3")
	_check(contracts.apply_negotiated_change(REGULAR_ID, &"deadline", 12.0), "+12 hours is accepted")
	_check(contracts.get_deadline_hour(REGULAR_ID) == 80, "+12 hours moves the deadline exactly 12 hours")
	_check(contracts.get_deadline_day(REGULAR_ID) == 4, "the deadline day follows the hour (16:00 of day 4)")
	_check(contracts.apply_negotiated_change(REGULAR_ID, &"deadline", -12.0), "-12 hours is accepted")
	_check(contracts.get_deadline_hour(REGULAR_ID) == 68, "-12 hours moves it back")
	_check(contracts.apply_negotiated_change(REGULAR_ID, &"deadline", 1.0), "+1 hour is accepted")
	_check(contracts.get_deadline_hour(REGULAR_ID) == 69, "a single hour is not rounded up to a day")
	_check(contracts.apply_negotiated_change(REGULAR_ID, &"deadline", -1000.0), "a huge cut is accepted")
	_check(contracts.get_deadline_hour(REGULAR_ID) == 44, "a deadline keeps at least one day from the acceptance")
	_check(contracts.get_deadline_day(REGULAR_ID) == 2, "the shortest deadline ends on the day after the acceptance")
	_check(contracts.get_contract(REGULAR_ID)["deadline_days"] == 1, "deadline_days follows the day")


## A project turns late once the clock passes its deadline hour, not at the next
## day change (T-523).
func _test_late_flips_on_the_deadline_hour() -> void:
	var contracts: ContractsState = _new_state()
	contracts.add_offer(_regular_definition())
	contracts.accept(REGULAR_ID, 1)
	contracts.apply_negotiated_change(REGULAR_ID, &"deadline", 12.0)
	_check(contracts.advance_hour(4, 16) == 0, "the deadline hour itself is still on time")
	_check(contracts.get_status(REGULAR_ID) == ContractsStateScript.STATUS_ACTIVE, "so the project stays active")
	_check(contracts.advance_hour(4, 17) == 1, "one hour later the project flips")
	_check(contracts.get_status(REGULAR_ID) == ContractsStateScript.STATUS_LATE, "to late")
	_check(contracts.advance_hour(4, 18) == 0, "a late project is not flipped twice")

	var whole_days: ContractsState = _new_state()
	whole_days.add_offer(_regular_definition())
	whole_days.accept(REGULAR_ID, 1)
	_check(whole_days.advance_hour(3, 4) == 0, "a day-granular deadline is on time until 04:00 of its day")
	_check(whole_days.advance_hour(3, 5) == 1, "and late once the day is over")
	var by_day: ContractsState = _new_state()
	by_day.add_offer(_regular_definition())
	by_day.accept(REGULAR_ID, 1)
	_check(by_day.advance_day(3) == 0 and by_day.advance_day(4) == 1, "the day change still flips a day-granular deadline")


func _test_late_contract_can_be_cancelled() -> void:
	var contracts: ContractsState = _new_state()
	var economy: EconomyState = EconomyStateScript.new()
	contracts.add_offer(_regular_definition())
	contracts.accept(REGULAR_ID, 1)
	contracts.add_work(REGULAR_ID, 4.0)
	var esteem: float = contracts.get_client_esteem(REGULAR_ID)
	contracts.advance_day(4)

	_check(contracts.get_status(REGULAR_ID) == ContractsStateScript.STATUS_LATE, "the unfinished contract went late")
	_check(not contracts.deliver(REGULAR_ID, economy), "a late contract with work left cannot be delivered")
	_check(economy.get_balance() == -80, "the refused late delivery pays nothing")
	_check(contracts.cancel(REGULAR_ID), "a late contract can be cancelled")
	_check(contracts.get_status(REGULAR_ID) == ContractsStateScript.STATUS_CANCELLED, "cancelling a late contract sets cancelled")
	_check(is_equal_approx(contracts.get_client_esteem(REGULAR_ID), esteem - 12.0),
		"cancelling a late contract applies the cancellation penalty")


## A scheduled negotiation has not started work: cancelling it costs no esteem.
func _test_negotiation_can_be_cancelled_for_free() -> void:
	var contracts: ContractsState = _new_state()
	contracts.add_offer(_regular_definition())
	var esteem: float = contracts.get_client_esteem(REGULAR_ID)
	_check(contracts.schedule_offer(REGULAR_ID, 1), "the offer waits for its meeting")
	_check(contracts.cancel(REGULAR_ID), "a contract in negotiation can be cancelled")
	_check(contracts.get_status(REGULAR_ID) == ContractsStateScript.STATUS_CANCELLED, "cancelling a negotiation sets cancelled")
	_check(is_equal_approx(contracts.get_client_esteem(REGULAR_ID), esteem), "cancelling a negotiation costs no esteem")
	_check(not contracts.cancel(REGULAR_ID), "a cancelled negotiation cannot be cancelled again")


func _test_late_contract_is_workable_and_pays_the_late_ratio() -> void:
	var contracts: ContractsState = _new_state()
	var economy: EconomyState = EconomyStateScript.new()
	contracts.add_offer(_regular_definition())
	contracts.accept(REGULAR_ID, 1)
	contracts.add_work(REGULAR_ID, 4.0)
	contracts.advance_day(4)
	var view: Object = contracts.create_view(REGULAR_ID)

	_check(contracts.needs_development(REGULAR_ID), "a late contract with work left still needs development")
	_check(not contracts.can_deliver(REGULAR_ID), "a late contract with work left is not deliverable")
	_check(not view.is_ready(), "the vibecoding view keeps going while late work is missing")
	_check(view.add_work(10.0) == 6.0, "a late contract takes the missing work")
	_check(contracts.get_status(REGULAR_ID) == ContractsStateScript.STATUS_LATE, "finishing the work keeps it late")
	_check(contracts.can_deliver(REGULAR_ID), "a late contract with no work left is deliverable")
	_check(view.is_ready(), "the vibecoding view stops once the late work is complete")
	_check(contracts.deliver(REGULAR_ID, economy), "the complete late contract is delivered")
	_check(economy.get_balance() == -80 + 60, "a late delivery pays the 0.6 late ratio of 100")


func _test_delivery_needs_the_work_done() -> void:
	var contracts: ContractsState = _new_state()
	var economy: EconomyState = EconomyStateScript.new()
	contracts.add_offer(_regular_definition())
	contracts.accept(REGULAR_ID, 1)
	contracts.add_work(REGULAR_ID, 10.0)
	_check(contracts.get_status(REGULAR_ID) == ContractsStateScript.STATUS_READY, "the finished contract is ready")
	_check(contracts.apply_negotiated_change(REGULAR_ID, &"work_units", 5.0), "a meeting adds scope to a ready contract")
	_check(contracts.get_status(REGULAR_ID) == ContractsStateScript.STATUS_ACTIVE, "added scope reopens the ready contract")
	_check(not contracts.can_deliver(REGULAR_ID), "a contract with work left is not deliverable")
	_check(not contracts.deliver(REGULAR_ID, economy), "a contract with work left cannot be delivered")
	_check(economy.get_balance() == -80, "the refused delivery pays nothing")
	_check(contracts.add_work(REGULAR_ID, 5.0) == 5.0, "the reopened contract takes the added work")
	_check(contracts.get_status(REGULAR_ID) == ContractsStateScript.STATUS_READY, "the added work leaves it ready again")
	_check(contracts.apply_negotiated_change(REGULAR_ID, &"work_units", 0.1), "a meeting adds a little scope")
	_check(contracts.add_work(REGULAR_ID, 0.05) > 0.0, "part of it is built")
	_check(contracts.apply_negotiated_change(REGULAR_ID, &"work_units", -0.05 + 1e-7), "a meeting removes the rest, with float residue")
	_check(contracts.get_status(REGULAR_ID) == ContractsStateScript.STATUS_READY, "the residue still leaves it ready")
	_check(contracts.can_deliver(REGULAR_ID), "and deliverable")
	contracts.apply_negotiated_change(REGULAR_ID, &"work_units", 5.0)
	contracts.add_work(REGULAR_ID, 5.0)

	# A save written before this rule can hold a ready record with work left.
	var section: Dictionary = contracts.to_save()
	section[ContractsStateScript.SAVE_KEY_CONTRACTS][REGULAR_ID]["work_required"] = 30.0
	var loaded: ContractsState = _new_state()
	_check(loaded.from_save(section), "a ready record with work left still loads")
	_check(loaded.get_status(REGULAR_ID) == ContractsStateScript.STATUS_ACTIVE, "it loads as active so the work can finish")
	_check(not loaded.deliver(REGULAR_ID, economy), "and it cannot be delivered for free")
	_check(loaded.needs_development(REGULAR_ID), "and it is offered for development")


func _test_meeting_only_after_sawing_unlock() -> void:
	var contracts: ContractsState = _new_state()
	contracts.add_offer(_intro_definition())
	contracts.add_offer(_regular_definition())

	_check(contracts.accept(INTRO_ID, 1), "the intro contract is accepted before day 3")
	_check(_meetings.is_empty(), "before El Aserrador, accepting opens no meeting")

	_check(contracts.accept(REGULAR_ID, 3), "a contract is accepted on day 3")
	_check(_meetings.size() == 1, "from the unlock day, accepting requests one meeting")
	_check(_meetings[0] == REGULAR_ID, "the meeting names the accepted contract")


func _test_invalid_transitions_are_rejected() -> void:
	var contracts: ContractsState = _new_state()
	var economy: EconomyState = EconomyStateScript.new()

	_check(not contracts.accept(INTRO_ID, 1), "accepting an unknown contract fails")
	contracts.add_offer(_intro_definition())
	_check(not contracts.add_offer(_intro_definition()), "duplicate offers are rejected")
	_check(not contracts.add_offer({"id": INTRO_ID}), "incomplete definitions are rejected")

	contracts.accept(INTRO_ID, 1)
	_check(not contracts.accept(INTRO_ID, 2), "accepting twice is rejected")
	_check(not contracts.add_work(INTRO_ID, 0.0), "zero work is rejected")
	_check(not contracts.add_work(INTRO_ID, -5.0), "negative work is rejected")
	_check(not contracts.deliver(INTRO_ID, null), "delivering without an economy fails")

	contracts.add_work(INTRO_ID, 20.0)
	_check(not contracts.cancel(INTRO_ID + &"_missing"), "cancelling an unknown contract fails")
	contracts.deliver(INTRO_ID, economy)
	_check(not contracts.cancel(INTRO_ID), "a delivered contract cannot be cancelled")


func _test_cancel_and_lost_states() -> void:
	var contracts: ContractsState = _new_state()
	var economy: EconomyState = EconomyStateScript.new()

	contracts.add_offer(_intro_definition())
	contracts.accept(INTRO_ID, 1)
	_check(contracts.cancel(INTRO_ID), "an active contract can be cancelled")
	_check(contracts.get_status(INTRO_ID) == ContractsStateScript.STATUS_CANCELLED, "cancelling sets the cancelled status")
	_check(not contracts.add_work(INTRO_ID, 5.0), "a cancelled contract takes no work")
	_check(not contracts.deliver(INTRO_ID, economy), "a cancelled contract does not pay")

	contracts.add_offer(_regular_definition(CLIENTS_ID))
	contracts.accept(CLIENTS_ID, 1)
	_check(contracts.mark_lost(CLIENTS_ID), "an active contract can be lost")
	_check(contracts.get_status(CLIENTS_ID) == ContractsStateScript.STATUS_LOST, "marking lost sets the lost status")


func _test_declining_an_offer_is_free() -> void:
	var contracts: ContractsState = _new_state()
	contracts.add_offer(_regular_definition())
	contracts.add_offer(_regular_definition(CLIENTS_ID))
	contracts.add_offer(_intro_definition())
	var esteem: float = contracts.get_client_esteem(REGULAR_ID)

	_check(contracts.decline_offer(REGULAR_ID), "an offer can be declined")
	_check(contracts.get_status(REGULAR_ID) == ContractsStateScript.STATUS_CANCELLED, "a declined offer is closed")
	_check(is_equal_approx(contracts.get_client_esteem(REGULAR_ID), esteem), "declining an offer costs no esteem (BUG-D3)")
	_check(not contracts.decline_offer(REGULAR_ID), "a closed offer cannot be declined twice")
	_check(contracts.cancel(CLIENTS_ID), "cancel() still closes an offer")
	_check(is_equal_approx(contracts.get_client_esteem(CLIENTS_ID), esteem), "cancel() on an offer is a free decline")

	contracts.accept(INTRO_ID, 1)
	var intro_esteem: float = contracts.get_client_esteem(INTRO_ID)
	_check(not contracts.decline_offer(INTRO_ID), "an accepted contract is not declined")
	_check(contracts.cancel(INTRO_ID), "an accepted contract is cancelled")
	_check(is_equal_approx(contracts.get_client_esteem(INTRO_ID), intro_esteem - 12.0), "cancelling an accepted contract keeps the -12 penalty")


## A contract is created with the default config (BAL-D8): quality starts at 85
## while the client still expects 80, so a few misses do not cost money.
func _test_new_contract_starts_with_a_margin_over_the_expected_quality() -> void:
	var contracts: ContractsState = ContractsStateScript.new({"sawing_unlock_day": 3})
	var definition: Dictionary = _regular_definition()
	definition.erase("quality_expected")
	contracts.add_offer(definition)

	_check(contracts.get_quality(REGULAR_ID) == 85.0, "quality starts at 85")
	_check(contracts.get_quality_expected(REGULAR_ID) == 80.0, "an offer without a figure expects 80")


## CON-001: the quality a client expects comes from the offer, inside [0, 100].
func _test_offer_carries_its_expected_quality() -> void:
	var contracts: ContractsState = _new_state()
	var definition: Dictionary = _regular_definition()
	definition["quality_expected"] = 70.0
	contracts.add_offer(definition)
	_check(contracts.get_quality_expected(REGULAR_ID) == 70.0, "an offer expecting 70 builds a record expecting 70")
	var too_high: Dictionary = _regular_definition(&"too_high")
	too_high["quality_expected"] = 101.0
	_check(not contracts.add_offer(too_high), "an expected quality above 100 is refused")


## On-time payout: 100 % at or above the expected quality, a linear share from
## 100 % down to 70 % across the 25-point tolerance, and 50 % beyond it.
func _test_payout_is_linear_inside_the_tolerance_band() -> void:
	var cases: Array[Array] = [
		[0.0, 1000], [-5.0, 1000], [12.5, 850], [25.0, 700], [30.0, 500],
	]
	for case: Array in cases:
		var gap: float = case[0]
		var contracts: ContractsState = ContractsStateScript.new({"sawing_unlock_day": 3})
		var economy: EconomyState = EconomyStateScript.new()
		var definition: Dictionary = _regular_definition()
		definition["agreed_price"] = 1000
		contracts.add_offer(definition)
		contracts.accept(REGULAR_ID, 1)
		contracts.add_work(REGULAR_ID, 10.0)
		contracts.apply_quality_delta(REGULAR_ID, 80.0 - gap - contracts.get_quality(REGULAR_ID))
		var before: int = economy.get_balance()
		_check(contracts.deliver(REGULAR_ID, economy), "gap %s delivers" % gap)
		_check(economy.get_balance() - before == case[1], "gap %s pays %d (got %d)" % [gap, case[1], economy.get_balance() - before])


## A tool I contract takes 90 hits; at 90 % accuracy that is 9 misses of -0.5
## (OQ-52), so the contract still ends at or above the expected quality.
func _test_tool_one_at_ninety_percent_accuracy_pays_the_full_price() -> void:
	var contracts: ContractsState = ContractsStateScript.new({"sawing_unlock_day": 3})
	var economy: EconomyState = EconomyStateScript.new()
	var definition: Dictionary = _regular_definition()
	definition["agreed_price"] = 1000
	definition["work_required"] = 90.0
	contracts.add_offer(definition)
	contracts.accept(REGULAR_ID, 1)
	for _hit: int in 81:
		contracts.add_work(REGULAR_ID, 1.0)
	for _miss: int in 9:
		contracts.apply_quality_delta(REGULAR_ID, -0.5)
	contracts.add_work(REGULAR_ID, 9.0)
	var gap: float = contracts.get_quality_expected(REGULAR_ID) - contracts.get_quality(REGULAR_ID)

	_check(gap <= 0.0, "a 90-hit contract at 90 %% accuracy ends with gap <= 0 (gap %s)" % gap)
	var before: int = economy.get_balance()
	_check(contracts.deliver(REGULAR_ID, economy), "the contract delivers")
	_check(economy.get_balance() - before == 1000, "it pays the full price")


func _test_contract_view_exposes_the_collaborator_api() -> void:
	var contracts: ContractsState = _new_state()
	contracts.add_offer(_intro_definition())
	contracts.accept(INTRO_ID, 1)
	var view: Object = contracts.create_view(INTRO_ID)

	_check(view != null, "an active contract offers a collaborator view")
	_check(view.get_remaining_work() == 20.0, "the view reports the remaining work")
	_check(view.add_work(5.0) == 5.0, "the view forwards work")
	_check(view.apply_quality_delta(-10.0), "the view forwards quality changes")
	_check(view.get_quality() == 70.0, "the view reflects the stored quality")
	_check(not view.is_ready(), "the view is not ready with work missing")

	view.add_work(15.0)
	_check(view.is_ready(), "the view reports readiness")

	_check(contracts.create_view(UNKNOWN_ID) == null, "an unknown contract has no view")


func _test_instances_are_independent() -> void:
	var first: ContractsState = _new_state()
	var second: ContractsState = _new_state()

	first.add_offer(_intro_definition())
	first.accept(INTRO_ID, 1)

	_check(first.get_status(INTRO_ID) == ContractsStateScript.STATUS_ACTIVE, "the first state tracks its contract")
	_check(not second.has_contract(INTRO_ID), "the second state is unaffected")


## A perfect recovery is an on-time delivery, so a quality gap still grades the
## payout; a partial recovery pays the full agreed price whatever the quality.
func _test_perfect_recovery_pays_the_on_time_quality_grade() -> void:
	for outcome: StringName in [&"perfect", &"partial"]:
		var contracts: ContractsState = _new_state()
		var economy: EconomyState = EconomyStateScript.new()
		var definition: Dictionary = _regular_definition()
		definition["agreed_price"] = 1000
		contracts.add_offer(definition)
		contracts.accept(REGULAR_ID, 1)
		contracts.add_work(REGULAR_ID, 10.0)
		contracts.apply_quality_delta(REGULAR_ID, 80.0 - 12.5 - contracts.get_quality(REGULAR_ID))
		contracts.advance_day(4)
		var before: int = economy.get_balance()
		_check(contracts.deliver_recovered(REGULAR_ID, economy, outcome), "%s recovery delivers" % outcome)
		var expected: int = 850 if outcome == &"perfect" else 1000
		_check(economy.get_balance() - before == expected,
			"%s recovery with a 12.5 quality gap pays %d (got %d)" % [outcome, expected, economy.get_balance() - before])


## A recovery meeting (CON-021, OQ-10) delivers a late, complete contract
## ignoring the late ratio: perfect pays full with the on-time reward, partial
## pays full with the late penalty, and failure loses it with the -15 penalty.
func _test_recovery_delivery_pays_by_outcome() -> void:
	var perfect: ContractsState = _new_state()
	var perfect_economy: EconomyState = EconomyStateScript.new()
	perfect.add_offer(_regular_definition())
	perfect.accept(REGULAR_ID, 1)
	perfect.add_work(REGULAR_ID, 10.0)
	perfect.advance_day(4)
	var perfect_esteem: float = perfect.get_client_esteem(REGULAR_ID)
	var perfect_balance: int = perfect_economy.get_balance()
	_check(perfect.get_status(REGULAR_ID) == ContractsStateScript.STATUS_LATE, "the contract is late and complete")
	_check(perfect.deliver_recovered(REGULAR_ID, perfect_economy, &"perfect"), "a perfect recovery delivers")
	_check(perfect.get_status(REGULAR_ID) == ContractsStateScript.STATUS_DELIVERED, "a perfect recovery ends delivered")
	_check(perfect_economy.get_balance() - perfect_balance == 100, "a perfect recovery pays the full price")
	_check(is_equal_approx(perfect.get_client_esteem(REGULAR_ID), perfect_esteem + 8.0),
		"a perfect recovery gives the on-time esteem reward")

	var partial: ContractsState = _new_state()
	var partial_economy: EconomyState = EconomyStateScript.new()
	partial.add_offer(_regular_definition())
	partial.accept(REGULAR_ID, 1)
	partial.add_work(REGULAR_ID, 10.0)
	partial.advance_day(4)
	var partial_esteem: float = partial.get_client_esteem(REGULAR_ID)
	var partial_balance: int = partial_economy.get_balance()
	_check(partial.deliver_recovered(REGULAR_ID, partial_economy, &"partial"), "a partial recovery delivers")
	_check(partial.get_status(REGULAR_ID) == ContractsStateScript.STATUS_DELIVERED, "a partial recovery ends delivered")
	_check(partial_economy.get_balance() - partial_balance == 100, "a partial recovery pays the full price")
	_check(is_equal_approx(partial.get_client_esteem(REGULAR_ID), partial_esteem - 8.0),
		"a partial recovery applies the late penalty")

	var failed: ContractsState = _new_state()
	var failed_economy: EconomyState = EconomyStateScript.new()
	failed.add_offer(_regular_definition())
	failed.accept(REGULAR_ID, 1)
	failed.add_work(REGULAR_ID, 10.0)
	failed.advance_day(4)
	var failed_esteem: float = failed.get_client_esteem(REGULAR_ID)
	var failed_balance: int = failed_economy.get_balance()
	_check(failed.deliver_recovered(REGULAR_ID, failed_economy, &"failed"), "a failed recovery loses the contract")
	_check(failed.get_status(REGULAR_ID) == ContractsStateScript.STATUS_LOST, "a failed recovery ends lost")
	_check(failed_economy.get_balance() == failed_balance, "a failed recovery pays nothing")
	_check(is_equal_approx(failed.get_client_esteem(REGULAR_ID), failed_esteem - 15.0),
		"a failed recovery applies the -15 penalty")

	var busy: ContractsState = _new_state()
	var busy_economy: EconomyState = EconomyStateScript.new()
	busy.add_offer(_regular_definition())
	busy.accept(REGULAR_ID, 1)
	busy.add_work(REGULAR_ID, 4.0)
	busy.advance_day(4)
	_check(not busy.deliver_recovered(REGULAR_ID, busy_economy, &"perfect"), "an incomplete late contract cannot recover")
	_check(busy.get_status(REGULAR_ID) == ContractsStateScript.STATUS_LATE, "the incomplete late contract stays late")
	_check(not busy.deliver_recovered(REGULAR_ID, null, &"perfect"), "recovery needs an economy collaborator")
	_check(not busy.deliver_recovered(REGULAR_ID, busy_economy, &"weird"), "an unknown outcome is ignored")


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)