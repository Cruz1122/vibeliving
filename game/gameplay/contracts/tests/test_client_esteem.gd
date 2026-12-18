extends SceneTree
## Headless unit test for client esteem and quality-based payment (#123).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/contracts/tests/test_client_esteem.gd

const ContractsStateScript: GDScript = preload("res://game/gameplay/contracts/contracts_state.gd")
const ClientRelationsScript: GDScript = preload("res://game/gameplay/contracts/client_relations.gd")
const EconomyStateScript: GDScript = preload("res://game/gameplay/economy/economy_state.gd")

const CLIENT: StringName = &"client_acme"
const OTHER_CLIENT: StringName = &"client_other"
const CONTRACT_A: StringName = &"contract_a"
const CONTRACT_B: StringName = &"contract_b"

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

const CONFIG: Dictionary = {
	"sawing_unlock_day": 3,
	"starting_quality": 80.0,
	"default_client_esteem": 50.0,
}

var _failures: int = 0


func _initialize() -> void:
	_test_new_client_starts_at_fifty()
	_test_expected_quality_pays_full_and_raises_esteem()
	_test_thirty_points_below_pays_half()
	_test_up_to_twenty_five_below_pays_a_graded_share()
	_test_late_delivery_pays_sixty_percent()
	_test_cancel_lowers_esteem_and_client_can_still_offer()
	_test_low_esteem_blocks_offers_and_recovers_daily()
	_test_good_delivery_repairs_a_damaged_relationship()
	_test_esteem_is_clamped_and_shared_per_client()
	_test_instances_are_independent()

	if _failures == 0:
		print("PASS test_client_esteem")
	else:
		printerr("FAIL test_client_esteem: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _new_relations() -> ClientRelations:
	return ClientRelationsScript.new({
		"default_esteem": 50.0,
		"min_offer_esteem": 20.0,
		"daily_recovery": 2.0,
	})


func _new_contracts(relations: ClientRelations = null) -> ContractsState:
	return ContractsStateScript.new(CONFIG, relations)


func _definition(id: StringName, client_id: StringName = CLIENT, price: int = 100, expected: float = 80.0) -> Dictionary:
	return {
		"id": id,
		"client_id": client_id,
		"work_required": 10.0,
		"agreed_price": price,
		"deadline_days": 2,
		"quality_expected": expected,
	}


func _ready_contract(contracts: ContractsState, definition: Dictionary, day: int = 1) -> bool:
	if not contracts.add_offer(definition):
		return false
	if not contracts.accept(definition["id"], day):
		return false
	return contracts.add_work(definition["id"], float(definition["work_required"])) == float(definition["work_required"])


func _test_new_client_starts_at_fifty() -> void:
	var relations: ClientRelations = _new_relations()
	var contracts: ContractsState = _new_contracts(relations)
	contracts.add_offer(_definition(CONTRACT_A))

	_check(relations.has_client(CLIENT), "adding an offer registers its client")
	_check(relations.get_esteem(CLIENT) == 50.0, "a new client starts at esteem 50")
	_check(relations.can_offer(CLIENT), "a new client can offer")


func _test_expected_quality_pays_full_and_raises_esteem() -> void:
	var relations: ClientRelations = _new_relations()
	var contracts: ContractsState = _new_contracts(relations)
	var economy: EconomyState = EconomyStateScript.new()

	_check(_ready_contract(contracts, _definition(CONTRACT_A)), "the contract reaches ready at the expected quality")
	_check(contracts.deliver(CONTRACT_A, economy), "the contract is delivered")
	_check(economy.get_balance() == 20, "the agreed price is paid in full")
	_check(relations.get_esteem(CLIENT) == 58.0, "an on-time delivery with expected quality raises esteem by 8")


func _test_thirty_points_below_pays_half() -> void:
	var relations: ClientRelations = _new_relations()
	var contracts: ContractsState = _new_contracts(relations)
	var economy: EconomyState = EconomyStateScript.new()

	contracts.add_offer(_definition(CONTRACT_A))
	contracts.accept(CONTRACT_A, 1)
	contracts.apply_quality_delta(CONTRACT_A, -30.0)
	contracts.add_work(CONTRACT_A, 10.0)

	_check(contracts.get_quality(CONTRACT_A) == 50.0, "quality is 30 points below the expected 80")
	_check(contracts.deliver(CONTRACT_A, economy), "the poor-quality contract is still delivered")
	_check(economy.get_balance() == -30, "quality 30 below pays half of the agreed price")
	_check(relations.get_esteem(CLIENT) == 40.0, "quality more than 25 below lowers esteem by 10")


func _test_up_to_twenty_five_below_pays_a_graded_share() -> void:
	var relations: ClientRelations = _new_relations()
	var contracts: ContractsState = _new_contracts(relations)
	var economy: EconomyState = EconomyStateScript.new()

	contracts.add_offer(_definition(CONTRACT_A))
	contracts.accept(CONTRACT_A, 1)
	contracts.apply_quality_delta(CONTRACT_A, -20.0)
	contracts.add_work(CONTRACT_A, 10.0)

	_check(contracts.deliver(CONTRACT_A, economy), "the contract is delivered")
	_check(economy.get_balance() == -4, "quality 20 below pays 76 % of the price (BAL-D8)")
	_check(relations.get_esteem(CLIENT) == 47.0, "quality up to 25 below lowers esteem by 3")


func _test_late_delivery_pays_sixty_percent() -> void:
	var relations: ClientRelations = _new_relations()
	var contracts: ContractsState = _new_contracts(relations)
	var economy: EconomyState = EconomyStateScript.new()

	contracts.add_offer(_definition(CONTRACT_A))
	contracts.accept(CONTRACT_A, 1)
	contracts.add_work(CONTRACT_A, 10.0)
	contracts.advance_day(4)

	_check(contracts.get_status(CONTRACT_A) == ContractsStateScript.STATUS_LATE, "the contract is late")
	_check(contracts.deliver(CONTRACT_A, economy), "a late contract is delivered")
	_check(economy.get_balance() == -20, "a late delivery pays 60 percent of the agreed price")
	_check(relations.get_esteem(CLIENT) == 42.0, "a late delivery lowers esteem by 8")


func _test_cancel_lowers_esteem_and_client_can_still_offer() -> void:
	var relations: ClientRelations = _new_relations()
	var contracts: ContractsState = _new_contracts(relations)

	contracts.add_offer(_definition(CONTRACT_A))
	contracts.accept(CONTRACT_A, 1)
	_check(contracts.cancel(CONTRACT_A), "the active contract is cancelled")
	_check(relations.get_esteem(CLIENT) == 38.0, "cancelling lowers esteem by 12")
	_check(relations.can_offer(CLIENT), "a client at esteem 38 can still offer")


func _test_low_esteem_blocks_offers_and_recovers_daily() -> void:
	var relations: ClientRelations = _new_relations()
	relations.set_esteem(CLIENT, 18.0)

	_check(not relations.can_offer(CLIENT), "a client below esteem 20 does not offer")
	_check(relations.recover_day() == 1, "one client recovers on the day")
	_check(relations.get_esteem(CLIENT) == 20.0, "the client recovers 2 points per day")
	_check(relations.can_offer(CLIENT), "the client can offer again at esteem 20")
	_check(relations.recover_day() == 0, "a client at esteem 20 recovers nothing")


func _test_good_delivery_repairs_a_damaged_relationship() -> void:
	var relations: ClientRelations = _new_relations()
	relations.set_esteem(CLIENT, 30.0)
	var contracts: ContractsState = _new_contracts(relations)
	var economy: EconomyState = EconomyStateScript.new()

	_check(_ready_contract(contracts, _definition(CONTRACT_A)), "the first repair contract is ready")
	contracts.deliver(CONTRACT_A, economy)
	_check(relations.get_esteem(CLIENT) == 38.0, "a good delivery raises a damaged relationship")
	_check(_ready_contract(contracts, _definition(CONTRACT_B)), "the second repair contract is ready")
	contracts.deliver(CONTRACT_B, economy)
	_check(relations.get_esteem(CLIENT) == 46.0, "the relationship keeps recovering with good work")


func _test_esteem_is_clamped_and_shared_per_client() -> void:
	var relations: ClientRelations = _new_relations()
	var contracts: ContractsState = _new_contracts(relations)
	var economy: EconomyState = EconomyStateScript.new()

	contracts.add_offer(_definition(CONTRACT_A))
	contracts.add_offer(_definition(CONTRACT_B))
	contracts.accept(CONTRACT_A, 1)
	contracts.add_work(CONTRACT_A, 10.0)
	contracts.deliver(CONTRACT_A, economy)

	_check(contracts.get_client_esteem(CONTRACT_B) == 58.0, "two contracts of the same client share one esteem")
	_check(relations.adjust_esteem(CLIENT, 100.0) == 100.0, "esteem is clamped at 100")
	_check(relations.adjust_esteem(CLIENT, -1000.0) == 0.0, "esteem is clamped at 0")


func _test_instances_are_independent() -> void:
	var first: ClientRelations = _new_relations()
	var second: ClientRelations = _new_relations()

	first.adjust_esteem(CLIENT, 20.0)

	_check(first.get_esteem(CLIENT) == 70.0, "the first registry keeps its esteem")
	_check(second.get_esteem(CLIENT) == 50.0, "the second registry is unaffected")


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
