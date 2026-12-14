extends SceneTree
## Headless unit test for one El Aserrador meeting (#121).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/meetings/tests/test_aserrador_meeting.gd

const ContractsStateScript: GDScript = preload("res://game/gameplay/contracts/contracts_state.gd")
const EconomyStateScript: GDScript = preload("res://game/gameplay/economy/economy_state.gd")
const MeetingScript: GDScript = preload("res://game/gameplay/meetings/aserrador_meeting.gd")
const RulesScript: GDScript = preload("res://game/gameplay/meetings/aserrador_rules.gd")

const CONTRACT: StringName = &"contract_meeting"
const OTHER: StringName = &"contract_other"
const CLIENT: StringName = &"client_meeting"
const OTHER_CLIENT: StringName = &"client_other"
const MEETING: StringName = &"meeting_1"

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _resolutions: Array = []


func _initialize() -> void:
	_test_normal_meeting_applies_three_hits()
	_test_partial_meeting_keeps_the_contract()
	_test_failed_acquisition_loses_the_contract()
	_test_recovery_perfect_partial_and_failure()
	_test_recovery_ignores_added_work()
	_test_recovery_that_cannot_settle()
	_test_scope_change_leaves_the_conditions_to_163()
	_test_daily_failure_never_loses_the_contract()
	_test_team_daily_applies_the_phrases_to_every_listed_project()
	_test_cancel_applies_nothing()
	_test_real_bank_feeds_normal_and_recovery_lines()
	_test_accept_before_day_three_requests_no_meeting()

	if _failures == 0:
		print("PASS test_aserrador_meeting")
	else:
		printerr("FAIL test_aserrador_meeting: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _new_contracts() -> ContractsState:
	return ContractsStateScript.new({
		"sawing_unlock_day": 3,
		"starting_quality": 80.0,
	})


func _add_contract(
	contracts: ContractsState,
	contract_id: StringName = CONTRACT,
	client_id: StringName = CLIENT,
	work_required: float = 100.0,
	price: int = 1000,
	deadline_days: int = 3,
	accepted_day: int = 1,
) -> void:
	contracts.add_offer({
		"id": contract_id,
		"client_id": client_id,
		"work_required": work_required,
		"agreed_price": price,
		"deadline_days": deadline_days,
		"quality_expected": 80.0,
	})
	contracts.accept(contract_id, accepted_day)


func _phrase(
	id: StringName,
	context: StringName,
	condition: StringName,
	favorable: float,
	unfavorable: float,
) -> AserradorPhraseData:
	var phrase: AserradorPhraseData = AserradorPhraseData.new()
	phrase.id = id
	phrase.meeting_type = &"daily" if context == RulesScript.CONTEXT_DAILY else &"project_meeting"
	phrase.meeting_subcontext = context
	phrase.speaker = "Interlocutor"
	phrase.text = "Frase de prueba sin la palabra"
	phrase.keyword = "clave"
	phrase.blurt = "palabra absurda"
	phrase.word_length = 5
	phrase.vocabulary_level = 1
	phrase.affected_condition = condition
	phrase.favorable_delta = favorable
	phrase.unfavorable_delta = unfavorable
	return phrase


func _bank(phrases: Array[AserradorPhraseData]) -> AserradorPhraseBankData:
	var bank: AserradorPhraseBankData = AserradorPhraseBankData.new()
	bank.phrases = phrases
	return bank


func _normal_bank() -> AserradorPhraseBankData:
	return _bank([
		_phrase(&"price", RulesScript.CONTEXT_ACQUISITION, &"price", 100.0, -100.0),
		_phrase(&"work", RulesScript.CONTEXT_ACQUISITION, &"work_units", -10.0, 10.0),
		_phrase(&"quality", RulesScript.CONTEXT_ACQUISITION, &"quality", 5.0, -5.0),
	])


func _recovery_bank() -> AserradorPhraseBankData:
	var phrases: Array[AserradorPhraseData] = []
	for index: int in RulesScript.RECOVERY_PHRASE_COUNT:
		phrases.append(_phrase(
			StringName("recovery_%d" % index), RulesScript.CONTEXT_RECOVERY,
			&"price", 100.0, -100.0
		))
	return _bank(phrases)


func _new_meeting(
	contracts: ContractsState,
	bank: AserradorPhraseBankData,
	economy: Object = null,
) -> AserradorMeeting:
	_resolutions.clear()
	var meeting: AserradorMeeting = MeetingScript.new(contracts, bank, null, economy)
	meeting.meeting_resolved.connect(func(
		_id: StringName, result: StringName, hits: int, misses: int
	) -> void:
		_resolutions.append([result, hits, misses])
	)
	return meeting


func _test_normal_meeting_applies_three_hits() -> void:
	var contracts: ContractsState = _new_contracts()
	_add_contract(contracts)
	_add_contract(contracts, OTHER, OTHER_CLIENT)
	var meeting: AserradorMeeting = _new_meeting(contracts, _normal_bank())

	_check(meeting.is_configured(), "the meeting is configured with contracts and a bank")
	_check(meeting.start(MEETING, CONTRACT, RulesScript.CONTEXT_ACQUISITION), "an active contract starts a normal meeting")
	_check(meeting.is_active(), "the meeting is active")
	_check(meeting.get_phrase_count() == 3, "a normal meeting selects 3 phrases")
	_check(meeting.get_seconds_per_phrase() == 8.0, "a normal meeting gives 8 seconds per phrase")
	var lines: Array[Dictionary] = meeting.get_lines()
	_check(lines.size() == 3, "the view receives one line per phrase")
	_check(lines[0].has("speaker") and lines[0].has("text") and lines[0].has("word") and lines[0].has("blurt") and lines[0].has("failure_response"), "every line carries the view fields including failure_response")
	_check(String(lines[0]["word"]) == "clave", "the line carries the bank keyword")

	_check(meeting.resolve_phrase(0, true), "phrase 0 resolves a hit")
	_check(meeting.resolve_phrase(1, true), "phrase 1 resolves a hit")
	_check(meeting.resolve_phrase(2, true), "phrase 2 resolves a hit")
	_check(not meeting.resolve_phrase(0, false), "a phrase resolves only once")
	_check(meeting.close() == RulesScript.RESULT_PERFECT, "three hits are perfect")
	_check(meeting.get_hits() == 3 and meeting.get_misses() == 0, "the meeting counts 3 hits and 0 misses")
	_check(_resolutions.size() == 1, "closing emits one resolution")

	_check(contracts.get_agreed_price(CONTRACT) == 1100, "the hit price delta applies to the meeting contract")
	_check(contracts.get_work_required(CONTRACT) == 90.0, "the favorable work delta lowers the required work")
	_check(contracts.get_quality(CONTRACT) == 85.0, "the hit quality delta raises the quality")
	_check(contracts.get_status(CONTRACT) == ContractsState.STATUS_ACTIVE, "a won meeting keeps the contract active")
	_check(contracts.get_agreed_price(OTHER) == 1000, "the other contract keeps its price")
	_check(contracts.get_work_required(OTHER) == 100.0, "the other contract keeps its work")
	_check(contracts.get_quality(OTHER) == 80.0, "the other contract keeps its quality")

	_check(meeting.close() == RulesScript.RESULT_PERFECT, "closing twice returns the same result")
	_check(contracts.get_agreed_price(CONTRACT) == 1100, "closing twice applies the price once")
	_check(contracts.get_work_required(CONTRACT) == 90.0, "closing twice applies the work once")
	_check(contracts.get_quality(CONTRACT) == 85.0, "closing twice applies the quality once")
	_check(_resolutions.size() == 1, "closing twice emits once")


func _test_partial_meeting_keeps_the_contract() -> void:
	var contracts: ContractsState = _new_contracts()
	_add_contract(contracts)
	var meeting: AserradorMeeting = _new_meeting(contracts, _normal_bank())
	meeting.start(MEETING, CONTRACT, RulesScript.CONTEXT_ACQUISITION)

	meeting.resolve_phrase(0, true)
	meeting.resolve_phrase(1, true)
	meeting.resolve_phrase(2, false)

	_check(meeting.close() == RulesScript.RESULT_PARTIAL, "two hits win partially")
	_check(contracts.get_status(CONTRACT) == ContractsState.STATUS_ACTIVE, "a partial normal meeting does not lose the contract")
	_check(contracts.get_agreed_price(CONTRACT) == 1100, "the hit price applies")
	_check(contracts.get_work_required(CONTRACT) == 90.0, "the hit work applies")
	_check(contracts.get_quality(CONTRACT) == 75.0, "the missed quality applies")


func _test_failed_acquisition_loses_the_contract() -> void:
	var contracts: ContractsState = _new_contracts()
	_add_contract(contracts)
	var meeting: AserradorMeeting = _new_meeting(contracts, _normal_bank())
	meeting.start(MEETING, CONTRACT, RulesScript.CONTEXT_ACQUISITION)

	_check(meeting.close() == RulesScript.RESULT_FAILED, "an unresolved normal meeting fails")
	_check(meeting.get_hits() == 0 and meeting.get_misses() == 3, "unresolved phrases count as misses")
	_check(contracts.get_status(CONTRACT) == ContractsState.STATUS_LOST, "a failed acquisition loses the contract")
	_check(contracts.get_agreed_price(CONTRACT) == 900, "the unfavorable price delta still applies before the loss")
	_check(contracts.get_work_required(CONTRACT) == 110.0, "the unfavorable work delta still applies before the loss")


func _test_recovery_perfect_partial_and_failure() -> void:
	var perfect: ContractsState = _new_contracts()
	_add_contract(perfect, CONTRACT, CLIENT, 100.0, 1000, 1, 1)
	perfect.advance_day(3)
	perfect.add_work(CONTRACT, 100.0)
	var perfect_economy: EconomyState = EconomyStateScript.new()
	var perfect_meeting: AserradorMeeting = _new_meeting(perfect, _recovery_bank(), perfect_economy)
	_check(perfect.get_status(CONTRACT) == ContractsState.STATUS_LATE, "the recovery starts on a late contract")
	_check(perfect_meeting.start(MEETING, CONTRACT, RulesScript.CONTEXT_RECOVERY), "a late contract starts a recovery")
	_check(perfect_meeting.get_phrase_count() == 5, "a recovery selects 5 phrases")
	_check(perfect_meeting.get_seconds_per_phrase() == 5.0, "a recovery gives 5 seconds per phrase")
	for index: int in 5:
		perfect_meeting.resolve_phrase(index, true)
	_check(perfect_meeting.close() == RulesScript.RESULT_PERFECT, "5 recovery hits are perfect")
	_check(perfect.get_agreed_price(CONTRACT) == 1500, "all favorable recovery deltas apply")
	_check(perfect.get_status(CONTRACT) == ContractsState.STATUS_DELIVERED, "a perfect recovery delivers the contract")
	_check(perfect.get_client_esteem(CONTRACT) == 58.0, "a perfect recovery gives the on-time esteem reward")

	var partial: ContractsState = _new_contracts()
	_add_contract(partial, CONTRACT, CLIENT, 100.0, 1000, 1, 1)
	partial.advance_day(3)
	partial.add_work(CONTRACT, 100.0)
	var partial_economy: EconomyState = EconomyStateScript.new()
	var partial_meeting: AserradorMeeting = _new_meeting(partial, _recovery_bank(), partial_economy)
	partial_meeting.start(MEETING, CONTRACT, RulesScript.CONTEXT_RECOVERY)
	partial_meeting.resolve_phrase(0, true)
	partial_meeting.resolve_phrase(1, true)
	partial_meeting.resolve_phrase(2, true)
	_check(partial_meeting.close() == RulesScript.RESULT_PARTIAL, "3 recovery hits win partially")
	_check(partial.get_agreed_price(CONTRACT) == 1100, "the partial recovery applies 3 hits and 2 misses")
	_check(partial.get_status(CONTRACT) == ContractsState.STATUS_DELIVERED, "a partial recovery delivers the contract")
	_check(partial.get_client_esteem(CONTRACT) == 42.0, "a partial recovery applies the late penalty")

	var failed: ContractsState = _new_contracts()
	_add_contract(failed, CONTRACT, CLIENT, 100.0, 1000, 1, 1)
	failed.advance_day(3)
	failed.add_work(CONTRACT, 100.0)
	var failed_economy: EconomyState = EconomyStateScript.new()
	var failed_balance: int = failed_economy.get_balance()
	var failed_meeting: AserradorMeeting = _new_meeting(failed, _recovery_bank(), failed_economy)
	failed_meeting.start(MEETING, CONTRACT, RulesScript.CONTEXT_RECOVERY)
	failed_meeting.resolve_phrase(0, true)
	_check(failed_meeting.close() == RulesScript.RESULT_FAILED, "1 recovery hit fails")
	_check(failed.get_status(CONTRACT) == ContractsState.STATUS_LOST, "a failed recovery loses the contract")
	_check(failed.get_client_esteem(CONTRACT) == 35.0, "a failed recovery applies the -15 penalty")
	_check(not failed.deliver(CONTRACT, failed_economy), "a lost recovery cannot be delivered")
	_check(failed_economy.get_balance() == failed_balance, "a failed recovery pays 0")


## The settlement can be refused (the economy rejects the credit, or the contract
## stopped being late). A won recovery then leaves the contract as it was and says
## so; a failed one keeps the behavior from before the recovery payout existed.
func _test_recovery_that_cannot_settle() -> void:
	var broke: ContractsState = _new_contracts()
	_add_contract(broke, CONTRACT, CLIENT, 100.0, 1000, 1, 1)
	broke.advance_day(3)
	broke.add_work(CONTRACT, 100.0)
	var meeting: AserradorMeeting = _new_meeting(broke, _recovery_bank(), null)
	meeting.start(MEETING, CONTRACT, RulesScript.CONTEXT_RECOVERY)
	for index: int in 5:
		meeting.resolve_phrase(index, true)
	_check(meeting.close() == RulesScript.RESULT_PERFECT, "5 hits are still a perfect recovery")
	_check(not meeting.was_recovery_settled(), "a won recovery with no economy is not settled")
	_check(broke.get_status(CONTRACT) == ContractsState.STATUS_LATE, "the contract stays late")

	var settled: ContractsState = _new_contracts()
	_add_contract(settled, CONTRACT, CLIENT, 100.0, 1000, 1, 1)
	settled.advance_day(3)
	settled.add_work(CONTRACT, 100.0)
	var ok_meeting: AserradorMeeting = _new_meeting(settled, _recovery_bank(), EconomyStateScript.new())
	ok_meeting.start(MEETING, CONTRACT, RulesScript.CONTEXT_RECOVERY)
	for index: int in 5:
		ok_meeting.resolve_phrase(index, true)
	ok_meeting.close()
	_check(ok_meeting.was_recovery_settled(), "a paid recovery is settled")

	# The contract left LATE while the meeting ran (delivered from the phone).
	var gone: ContractsState = _new_contracts()
	_add_contract(gone, CONTRACT, CLIENT, 100.0, 1000, 1, 1)
	gone.advance_day(3)
	gone.add_work(CONTRACT, 100.0)
	var gone_economy: EconomyState = EconomyStateScript.new()
	var gone_meeting: AserradorMeeting = _new_meeting(gone, _recovery_bank(), gone_economy)
	gone_meeting.start(MEETING, CONTRACT, RulesScript.CONTEXT_RECOVERY)
	gone.deliver(CONTRACT, gone_economy)
	var balance: int = gone_economy.get_balance()
	gone_meeting.resolve_phrase(0, true)
	_check(gone_meeting.close() == RulesScript.RESULT_FAILED, "1 hit fails the recovery")
	_check(not gone_meeting.was_recovery_settled(), "a failed recovery of a delivered contract settles nothing")
	_check(gone.get_status(CONTRACT) == ContractsState.STATUS_DELIVERED, "a delivered contract is not lost by it")
	_check(gone_economy.get_balance() == balance, "and nothing is paid twice")

	# Work was added to a late contract: the failure keeps losing it, as before.
	var busy: ContractsState = _new_contracts()
	_add_contract(busy, CONTRACT, CLIENT, 100.0, 1000, 1, 1)
	busy.advance_day(3)
	var busy_meeting: AserradorMeeting = _new_meeting(busy, _recovery_bank(), EconomyStateScript.new())
	busy_meeting.start(MEETING, CONTRACT, RulesScript.CONTEXT_RECOVERY)
	busy_meeting.resolve_phrase(0, true)
	busy_meeting.close()
	_check(busy.get_status(CONTRACT) == ContractsState.STATUS_LOST, "a failed recovery still loses a late contract with work left")


func _test_recovery_ignores_added_work() -> void:
	var contracts: ContractsState = _new_contracts()
	_add_contract(contracts, CONTRACT, CLIENT, 100.0, 1000, 1, 1)
	contracts.advance_day(3)
	contracts.add_work(CONTRACT, 100.0)
	var phrases: Array[AserradorPhraseData] = []
	for index: int in RulesScript.RECOVERY_PHRASE_COUNT:
		phrases.append(_phrase(
			StringName("work_%d" % index), RulesScript.CONTEXT_RECOVERY, &"work_units", -10.0, 10.0
		))
	var economy: EconomyState = EconomyStateScript.new()
	var meeting: AserradorMeeting = _new_meeting(contracts, _bank(phrases), economy)
	meeting.start(MEETING, CONTRACT, RulesScript.CONTEXT_RECOVERY)
	for index: int in 3:
		meeting.resolve_phrase(index, true)
	_check(meeting.close() == RulesScript.RESULT_PARTIAL, "3 recovery hits are partial")
	_check(contracts.get_status(CONTRACT) == ContractsState.STATUS_DELIVERED,
		"missed work phrases do not add work that blocks a recovery delivery")


func _test_scope_change_leaves_the_conditions_to_163() -> void:
	var contracts: ContractsState = _new_contracts()
	_add_contract(contracts)
	var bank: AserradorPhraseBankData = _bank([
		_phrase(&"scope_price", RulesScript.CONTEXT_SCOPE_CHANGE, &"price", 240.0, -160.0),
		_phrase(&"scope_work", RulesScript.CONTEXT_SCOPE_CHANGE, &"work_units", -45.0, 45.0),
		_phrase(&"scope_quality", RulesScript.CONTEXT_SCOPE_CHANGE, &"quality", 7.0, -7.0),
	])
	var meeting: AserradorMeeting = _new_meeting(contracts, bank)
	meeting.start(MEETING, CONTRACT, RulesScript.CONTEXT_SCOPE_CHANGE)
	for index: int in 3:
		meeting.resolve_phrase(index, true)

	_check(meeting.close() == RulesScript.RESULT_PERFECT, "a scope change uses the normal meeting result")
	_check(contracts.get_agreed_price(CONTRACT) == 1000, "the scope bank deltas do not change the price by themselves")
	_check(contracts.get_work_required(CONTRACT) == 100.0, "the scope bank deltas do not change the work by themselves")
	_check(contracts.get_quality(CONTRACT) == 80.0, "the scope bank deltas do not change the quality by themselves")
	_check(contracts.get_status(CONTRACT) == ContractsState.STATUS_ACTIVE, "a lost scope negotiation never loses the contract")


func _test_daily_failure_never_loses_the_contract() -> void:
	var contracts: ContractsState = _new_contracts()
	_add_contract(contracts)
	var bank: AserradorPhraseBankData = _bank([
		_phrase(&"daily_quality", RulesScript.CONTEXT_DAILY, &"quality", 5.0, -5.0),
		_phrase(&"daily_work", RulesScript.CONTEXT_DAILY, &"work_units", -25.0, 25.0),
		_phrase(&"daily_quality_2", RulesScript.CONTEXT_DAILY, &"quality", 7.0, -7.0),
	])
	var meeting: AserradorMeeting = _new_meeting(contracts, bank)
	meeting.start(MEETING, CONTRACT, RulesScript.CONTEXT_DAILY)

	_check(meeting.close() == RulesScript.RESULT_FAILED, "an unanswered daily fails")
	_check(contracts.get_status(CONTRACT) == ContractsState.STATUS_ACTIVE, "a failed daily keeps the contract active")
	_check(contracts.get_quality(CONTRACT) == 68.0, "the daily misses apply their quality deltas")
	_check(contracts.get_work_required(CONTRACT) == 125.0, "the daily miss applies its work delta")


func _test_team_daily_applies_the_phrases_to_every_listed_project() -> void:
	var contracts: ContractsState = _new_contracts()
	_add_contract(contracts)
	_add_contract(contracts, OTHER, OTHER_CLIENT)
	var bank: AserradorPhraseBankData = _bank([
		_phrase(&"daily_quality", RulesScript.CONTEXT_DAILY, &"quality", 5.0, -5.0),
		_phrase(&"daily_work", RulesScript.CONTEXT_DAILY, &"work_units", -25.0, 25.0),
		_phrase(&"daily_quality_2", RulesScript.CONTEXT_DAILY, &"quality", 7.0, -7.0),
	])
	var meeting: AserradorMeeting = _new_meeting(contracts, bank)
	var also: Array[StringName] = [OTHER, CONTRACT, &"unknown_project"]
	_check(meeting.start(MEETING, CONTRACT, RulesScript.CONTEXT_DAILY, 0, also), "a team daily starts with several projects")
	_check(meeting.close() == RulesScript.RESULT_FAILED, "an unanswered team daily fails")
	_check(contracts.get_quality(CONTRACT) == 68.0, "the first project takes the phrase deltas once")
	_check(contracts.get_quality(OTHER) == 68.0, "the second project takes the same phrase deltas")
	_check(contracts.get_work_required(OTHER) == 125.0, "the second project takes the work delta")

	var single: AserradorMeeting = _new_meeting(contracts, bank)
	single.start(MEETING, CONTRACT, RulesScript.CONTEXT_DAILY)
	single.close()
	_check(contracts.get_quality(CONTRACT) == 56.0 and contracts.get_quality(OTHER) == 68.0,
		"a meeting started without extra projects touches only its own contract")


func _test_cancel_applies_nothing() -> void:
	var contracts: ContractsState = _new_contracts()
	_add_contract(contracts)
	var meeting: AserradorMeeting = _new_meeting(contracts, _normal_bank())
	meeting.start(MEETING, CONTRACT, RulesScript.CONTEXT_ACQUISITION)
	meeting.resolve_phrase(0, true)

	_check(meeting.cancel(), "an active meeting can be cancelled")
	_check(not meeting.is_active(), "a cancelled meeting stops being active")
	_check(meeting.close() == RulesScript.RESULT_NONE, "closing a cancelled meeting returns no result")
	_check(contracts.get_agreed_price(CONTRACT) == 1000, "a cancelled meeting applies no price")
	_check(contracts.get_work_required(CONTRACT) == 100.0, "a cancelled meeting applies no work")
	_check(contracts.get_quality(CONTRACT) == 80.0, "a cancelled meeting applies no quality")
	_check(_resolutions.is_empty(), "a cancelled meeting emits no resolution")


func _test_real_bank_feeds_normal_and_recovery_lines() -> void:
	var contracts: ContractsState = _new_contracts()
	_add_contract(contracts, CONTRACT, CLIENT, 100.0, 1000, 1, 1)
	var normal: AserradorMeeting = MeetingScript.new(contracts)
	_check(normal.start(MEETING, CONTRACT, RulesScript.CONTEXT_ACQUISITION), "the approved bank feeds a normal meeting")
	_check(normal.get_phrase_count() == 3, "the approved bank has enough acquisition phrases")
	_check(normal.get_lines().size() == 3, "the normal meeting exposes 3 approved lines")
	for i: int in normal.get_phrase_count():
		var phrase: AserradorPhraseData = normal.get_phrase(i)
		var expected_s: float = 10.0 if phrase.word_length > 8 else 8.0
		_check(is_equal_approx(normal.get_phrase_seconds(i), expected_s), "normal phrase %d (%s, len %d) gets %.1f s" % [i, phrase.keyword, phrase.word_length, expected_s])

	contracts.advance_day(3)
	var recovery: AserradorMeeting = MeetingScript.new(contracts)
	_check(recovery.start(&"meeting_2", CONTRACT, RulesScript.CONTEXT_RECOVERY), "the approved bank feeds a recovery")
	_check(recovery.get_phrase_count() == 5, "the approved bank has enough recovery phrases")
	_check(recovery.get_lines().size() == 5, "the recovery exposes 5 approved lines")


func _test_accept_before_day_three_requests_no_meeting() -> void:
	var contracts: ContractsState = _new_contracts()
	var requested: Array[StringName] = []
	contracts.meeting_requested.connect(func(id: StringName) -> void: requested.append(id))
	var rules: AserradorRules = RulesScript.new()

	_add_contract(contracts, &"early_1", CLIENT, 10.0, 100, 2, 1)
	_add_contract(contracts, &"early_2", CLIENT, 10.0, 100, 2, 2)
	_check(requested.is_empty(), "before day 3 accepting a contract opens no meeting")
	_check(not rules.is_aserrador_unlocked(), "the rules stay locked before the third sleep")

	_check(rules.on_sleep(3), "the third sleep unlocks the rules")
	_add_contract(contracts, &"unlocked", CLIENT, 10.0, 100, 2, 3)
	_check(requested == [&"unlocked"], "from day 3 accepting a contract requests exactly one meeting")


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
