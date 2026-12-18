extends SceneTree
## Headless unit test for the economy state module (#115).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/economy/tests/test_economy_state.gd

const EconomyStateScript: GDScript = preload("res://game/gameplay/economy/economy_state.gd")

const ID_INTRO_CONTRACT: StringName = &"contract_intro_delivery"
const ID_FIRST_SUBSCRIPTION: StringName = &"tool_subscription_initial"
const ID_SALARY: StringName = &"payroll_day_1"
const ID_SHOP_FOOD: StringName = &"shop_food_1"
const ID_UNKNOWN: StringName = &"unknown_movement"
const EMPTY_ID: StringName = &""

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _events: Array[int] = []


func _initialize() -> void:
	_test_new_game_starts_in_debt()
	_test_credit_applies_once_and_emits()
	_test_credit_rejects_invalid_input()
	_test_purchase_requires_funds()
	_test_rejected_purchase_can_be_retried()
	_test_purchase_applies_once()
	_test_obligation_allows_negative_balance()
	_test_obligation_applies_once()
	_test_ids_are_shared_across_movements()
	_test_applied_ids_stay_bounded_over_a_long_run()
	_test_replays_of_today_and_yesterday_are_rejected()
	_test_day_gap_expires_old_movement_ids()
	_test_debt_never_accrues_interest()
	_test_instances_are_independent()
	_test_initial_balance_can_be_injected()

	if _failures == 0:
		print("PASS test_economy_state")
	else:
		printerr("FAIL test_economy_state: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _new_state(initial_balance: int = EconomyStateScript.STARTING_BALANCE) -> EconomyState:
	_events.clear()
	var economy: EconomyState = EconomyStateScript.new(initial_balance)
	economy.balance_changed.connect(_on_balance_changed)
	return economy


func _on_balance_changed(balance: int) -> void:
	_events.append(balance)


func _test_new_game_starts_in_debt() -> void:
	var economy: EconomyState = _new_state()

	_check(economy.get_balance() == -80, "a new game starts at -80")
	_check(_events.is_empty(), "creating the account emits no events")


func _test_credit_applies_once_and_emits() -> void:
	var economy: EconomyState = _new_state()

	_check(economy.credit(200, ID_INTRO_CONTRACT), "credit with a fresh id is accepted")
	_check(economy.get_balance() == 120, "the intro contract leaves the balance at 120")
	_check(_events == [120], "credit emits one event with the new balance")

	_check(not economy.credit(200, ID_INTRO_CONTRACT), "replaying the same credit id is rejected")
	_check(economy.get_balance() == 120, "replaying a credit id does not pay twice")
	_check(_events == [120], "a replayed credit id emits no event")

	_check(economy.credit(30, ID_UNKNOWN), "a second movement with another id is accepted")
	_check(economy.get_balance() == 150, "credits accumulate")
	_check(_events == [120, 150], "each accepted credit emits its own event")


func _test_credit_rejects_invalid_input() -> void:
	var economy: EconomyState = _new_state()
	economy.credit(100, ID_SHOP_FOOD)
	var baseline: int = economy.get_balance()
	_events.clear()

	_check(not economy.credit(0, ID_UNKNOWN), "a zero credit is rejected")
	_check(not economy.credit(-50, ID_UNKNOWN), "a negative credit is rejected")
	_check(not economy.credit(100, EMPTY_ID), "a credit without id is rejected")
	_check(economy.get_balance() == baseline, "rejected credits do not change the balance")
	_check(_events.is_empty(), "rejected credits emit no events")

	_check(not economy.credit(100, ID_SHOP_FOOD), "reusing an applied credit id is rejected")
	_check(economy.get_balance() == baseline, "reusing an applied credit id changes nothing")


func _test_purchase_requires_funds() -> void:
	var economy: EconomyState = _new_state(10)
	_events.clear()

	_check(not economy.try_purchase(50, ID_SHOP_FOOD), "a purchase above the balance is rejected")
	_check(economy.get_balance() == 10, "a rejected purchase keeps the balance")
	_check(_events.is_empty(), "a rejected purchase emits no event")

	_check(economy.try_purchase(10, ID_SHOP_FOOD), "a purchase equal to the balance is accepted")
	_check(economy.get_balance() == 0, "paying the exact price leaves the balance at 0")
	_check(_events == [0], "an accepted purchase emits the new balance")


func _test_rejected_purchase_can_be_retried() -> void:
	var economy: EconomyState = _new_state(10)

	_check(not economy.try_purchase(50, ID_SHOP_FOOD), "the purchase fails while there is no money")
	_check(economy.credit(100, ID_INTRO_CONTRACT), "income arrives under another id")
	_check(economy.try_purchase(50, ID_SHOP_FOOD), "the same purchase id succeeds once funded")
	_check(economy.get_balance() == 60, "the retried purchase charges exactly once")


func _test_purchase_applies_once() -> void:
	var economy: EconomyState = _new_state(100)

	_check(economy.try_purchase(40, ID_SHOP_FOOD), "the purchase is accepted")
	_check(not economy.try_purchase(40, ID_SHOP_FOOD), "replaying the purchase id is rejected")
	_check(economy.get_balance() == 60, "a replayed purchase charges only once")

	_check(not economy.try_purchase(0, ID_UNKNOWN), "a zero price is rejected")
	_check(not economy.try_purchase(-20, ID_UNKNOWN), "a negative price is rejected")
	_check(not economy.try_purchase(10, EMPTY_ID), "a purchase without id is rejected")
	_check(economy.get_balance() == 60, "invalid purchases do not change the balance")


func _test_obligation_allows_negative_balance() -> void:
	var economy: EconomyState = _new_state(10)
	_events.clear()

	_check(economy.charge_obligation(50, ID_SALARY), "an obligation larger than the balance is charged")
	_check(economy.get_balance() == -40, "a salary of 50 with balance 10 leaves -40")
	_check(_events == [-40], "the obligation emits the negative balance")

	_check(
		economy.charge_obligation(60, StringName("payroll_day_2")),
		"an obligation is charged even when the balance is already negative"
	)
	_check(economy.get_balance() == -100, "the second obligation deepens the debt to -100")

	_check(not economy.charge_obligation(60, ID_SALARY), "a replayed obligation id is rejected")
	_check(economy.get_balance() == -100, "a replayed obligation id does not charge twice")

	_check(not economy.charge_obligation(0, ID_UNKNOWN), "a zero obligation is rejected")
	_check(not economy.charge_obligation(-5, ID_UNKNOWN), "a negative obligation is rejected")
	_check(not economy.charge_obligation(5, EMPTY_ID), "an obligation without id is rejected")
	_check(economy.get_balance() == -100, "invalid obligations do not change the balance")


func _test_obligation_applies_once() -> void:
	var economy: EconomyState = _new_state(100)
	_events.clear()

	_check(economy.charge_obligation(30, ID_FIRST_SUBSCRIPTION), "the first obligation is charged")
	_check(not economy.charge_obligation(30, ID_FIRST_SUBSCRIPTION), "replaying the obligation is rejected")
	_check(economy.get_balance() == 70, "the obligation charges exactly once")
	_check(_events == [70], "a replayed obligation emits no event")


func _test_ids_are_shared_across_movements() -> void:
	var economy: EconomyState = _new_state(100)

	_check(economy.credit(50, ID_INTRO_CONTRACT), "the id is first used by a credit")
	_check(not economy.try_purchase(10, ID_INTRO_CONTRACT), "the same id cannot pay a purchase")
	_check(not economy.charge_obligation(10, ID_INTRO_CONTRACT), "the same id cannot pay an obligation")
	_check(economy.get_balance() == 150, "the three movements stay applied once each")
	_check(_events == [150], "only the accepted movement emitted an event")


## A07-008: a long run keeps only two days of movement ids, not every id ever.
func _test_applied_ids_stay_bounded_over_a_long_run() -> void:
	var economy: EconomyState = _new_state(0)
	for day: int in range(1, 1001):
		economy.begin_day(day)
		economy.credit(100, StringName("contract_delivery:%d" % day))
		economy.charge_obligation(40, StringName("company_payroll_%d" % day))
		economy.try_purchase(10, StringName("inventory_buy:%d" % day))
	var saved: Dictionary = economy.to_save()
	var kept: int = saved["applied_ids"].size() + saved.get("previous_ids", []).size()
	_check(kept == 6, "after 1000 days only today's and yesterday's ids are kept (got %d)" % kept)
	_check(economy.get_balance() == 1000 * 50, "every day applied its movements once")


func _test_replays_of_today_and_yesterday_are_rejected() -> void:
	var economy: EconomyState = _new_state(1000)
	economy.begin_day(5)
	_check(economy.charge_obligation(40, &"company_payroll_5"), "day 5 payroll is charged")
	economy.begin_day(6)
	_check(not economy.charge_obligation(40, &"company_payroll_5"), "yesterday's payroll is not charged again")
	_check(economy.charge_obligation(40, &"company_payroll_6"), "day 6 payroll is charged")
	_check(not economy.charge_obligation(40, &"company_payroll_6"), "today's payroll is not charged again")
	economy.begin_day(6)
	economy.begin_day(5)
	_check(not economy.charge_obligation(40, &"company_payroll_5"), "a replayed or past day change forgets nothing")
	economy.begin_day(7)
	_check(not economy.charge_obligation(40, &"company_payroll_6"), "day 6 is still yesterday on day 7")
	_check(not economy.to_save()["applied_ids"].has(&"company_payroll_5"), "day 5 ids are pruned on day 7")
	_check(not economy.to_save()["previous_ids"].has(&"company_payroll_5"), "day 5 ids are not kept as yesterday")
	_check(economy.get_balance() == 1000 - 80, "only the two first payrolls were charged")


func _test_day_gap_expires_old_movement_ids() -> void:
	var economy: EconomyState = _new_state(100)
	economy.begin_day(1)
	_check(economy.credit(10, &"reusable_after_day_gap"), "day 1 movement is accepted")
	economy.begin_day(3)
	_check(economy.credit(10, &"reusable_after_day_gap"), "a movement older than yesterday can be applied again")
	_check(economy.get_balance() == 120, "the day gap expires only the old movement id")
	economy.begin_day(4)
	_check(not economy.credit(10, &"reusable_after_day_gap"), "yesterday's movement id remains protected")
	_check(economy.get_balance() == 120, "a consecutive day replay does not change the balance")


func _test_debt_never_accrues_interest() -> void:
	var economy: EconomyState = _new_state(0)
	_events.clear()

	var all_charged: bool = true
	for day: int in range(20):
		all_charged = economy.charge_obligation(50, StringName("payroll_day_%d" % (day + 1))) and all_charged
	_check(all_charged, "twenty payroll days are charged")
	_check(economy.get_balance() == -1000, "twenty days of debt charge no interest")
	_check(_events.size() == 20, "each day emits one balance change")

	_check(economy.credit(200, ID_INTRO_CONTRACT), "the account still accepts income after twenty days of debt")
	_check(economy.get_balance() == -800, "income from debt is exact, with no penalty")


func _test_instances_are_independent() -> void:
	var first: EconomyState = _new_state()
	var second: EconomyState = _new_state()

	first.credit(200, ID_INTRO_CONTRACT)

	_check(first.get_balance() == 120, "the first account keeps its balance")
	_check(second.get_balance() == -80, "the second account is not affected")
	_check(second.credit(200, ID_INTRO_CONTRACT), "the same id applies once per instance")
	_check(second.get_balance() == 120, "each instance tracks its own applied ids")


func _test_initial_balance_can_be_injected() -> void:
	var economy: EconomyState = _new_state(500)

	_check(economy.get_balance() == 500, "an injected starting balance is respected")
	_check(_events.is_empty(), "injecting a starting balance emits no event")


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
