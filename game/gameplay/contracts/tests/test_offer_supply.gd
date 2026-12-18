extends SceneTree
## Headless unit tests for OfferSupply (T-402, X-D5, BAL-D3).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/contracts/tests/test_offer_supply.gd

const OfferBoardScript: GDScript = preload("res://game/gameplay/contracts/offer_board.gd")
const OfferSupplyScript: GDScript = preload("res://game/gameplay/contracts/offer_supply.gd")
const ContractsStateScript: GDScript = preload("res://game/gameplay/contracts/contracts_state.gd")
const EconomyStateScript: GDScript = preload("res://game/gameplay/economy/economy_state.gd")

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0


func _initialize() -> void:
	_test_day_one_never_publishes()
	_test_tutorial_cap_allows_one_and_ignores_late()
	_test_freelancer_post_m06_keeps_three_open_and_counts_late()
	_test_freelancer_delivery_same_day_top_up_produces_unique_ids()
	_test_startup_and_enterprise_top_up_with_pending_negotiations()
	_test_custom_data_config_overrides_limits()
	_test_delivered_contracts_never_raise_the_catalog_price()
	_test_full_board_still_has_a_client_of_the_day()

	if _failures == 0:
		print("PASS test_offer_supply")
	else:
		printerr("FAIL test_offer_supply: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


## T-526 (CON-007): a board with no free slot publishes no offers, yet the street client of
## the day is there; day 1 (no board) has none.
func _test_full_board_still_has_a_client_of_the_day() -> void:
	var fixture: Dictionary = _make_fixture()
	var contracts: ContractsState = fixture["contracts"]
	var board: OfferBoard = fixture["board"]
	var supply: OfferSupply = fixture["supply"]
	_check(supply.publish(contracts, board, 1, OfferBoard.STAGE_FREELANCER, true).is_empty() and board.get_client_of_day().is_empty(),
		"day 1 has no board and no street client")
	var first: Array[Dictionary] = supply.publish(contracts, board, 2, OfferBoard.STAGE_FREELANCER, true)
	_check(first.size() == 1, "the tutorial cap publishes the one offer")
	var client: Dictionary = board.get_client_of_day()
	var again: Array[Dictionary] = supply.publish(contracts, board, 2, OfferBoard.STAGE_FREELANCER, true)
	_check(again.is_empty(), "a full board publishes nothing more")
	_check(client.get("day", 0) == 2 and board.get_client_of_day() == client, "the client of the day is published and stays the same")
	var full: Dictionary = _make_fixture()
	var full_contracts: ContractsState = full["contracts"]
	var full_board: OfferBoard = full["board"]
	var full_supply: OfferSupply = full["supply"]
	for index: int in range(3):
		full_contracts.add_offer(full_board.make_client_offer(&"client_a", 2, index))
	_check(full_supply.publish(full_contracts, full_board, 2, OfferBoard.STAGE_FREELANCER, false).is_empty(),
		"three open offers fill the Freelancer board")
	_check(full_board.get_client_of_day().get("day", 0) == 2, "a full Freelancer board still has its client of the day")


func _make_fixture(
	stage: StringName = OfferBoardScript.STAGE_FREELANCER,
	board_config: Dictionary = {},
	supply_config: Dictionary = {},
) -> Dictionary:
	var contracts: ContractsState = ContractsStateScript.new()
	var clients: Array = [
		{
			"id": &"client_a",
			"display_name": "Client A",
			"catalog": [{
				"id": &"web_app",
				"client_id": &"client_a",
				"work_required": 90.0,
				"agreed_price": 540,
				"deadline_days": 2,
				"quality_expected": 80.0,
			}],
			"conditions": {},
			"availability": [],
			"esteem": 50.0,
		},
	]
	var board: OfferBoard = OfferBoardScript.new(clients, contracts.get_clients(), board_config)
	board.set_stage(stage)
	var supply: OfferSupply = OfferSupplyScript.new(supply_config)
	return {"contracts": contracts, "board": board, "supply": supply}


func _test_day_one_never_publishes() -> void:
	var fx: Dictionary = _make_fixture()
	var supply: OfferSupply = fx["supply"]
	var published: Array = supply.publish(fx["contracts"], fx["board"], 1, OfferBoardScript.STAGE_FREELANCER, false)
	_check(published.is_empty(), "day 1 publishes no offers")


func _test_tutorial_cap_allows_one_and_ignores_late() -> void:
	var fx: Dictionary = _make_fixture()
	var contracts: ContractsState = fx["contracts"]
	var board: OfferBoard = fx["board"]
	var supply: OfferSupply = fx["supply"]

	var day2: Array = supply.publish(contracts, board, 2, OfferBoardScript.STAGE_FREELANCER, true)
	_check(day2.size() == 1, "tutorial cap publishes 1 offer when nothing is open")
	_check(supply.publish(contracts, board, 3, OfferBoardScript.STAGE_FREELANCER, true).is_empty(),
		"tutorial cap blocks new offers while 1 offer is waiting")

	var first_id: StringName = day2[0]["id"]
	contracts.accept(first_id, 2)
	_check(supply.publish(contracts, board, 3, OfferBoardScript.STAGE_FREELANCER, true).is_empty(),
		"tutorial cap blocks new offers while 1 project is active")

	# Move first project to LATE -> tutorial cap must NOT count LATE (X-D5).
	contracts.advance_day(5)
	_check(contracts.get_status(first_id) == ContractsStateScript.STATUS_LATE, "first project becomes late")
	var while_late: Array = supply.publish(contracts, board, 5, OfferBoardScript.STAGE_FREELANCER, true)
	_check(while_late.size() == 1, "tutorial cap ignores LATE contracts and publishes 1 offer (X-D5)")
	_check(supply.publish(contracts, board, 6, OfferBoardScript.STAGE_FREELANCER, true).is_empty(),
		"tutorial cap still caps non-late open contracts at 1")


func _test_freelancer_post_m06_keeps_three_open_and_counts_late() -> void:
	var fx: Dictionary = _make_fixture()
	var contracts: ContractsState = fx["contracts"]
	var board: OfferBoard = fx["board"]
	var supply: OfferSupply = fx["supply"]

	var day2: Array = supply.publish(contracts, board, 2, OfferBoardScript.STAGE_FREELANCER, false)
	_check(day2.size() == 3, "post-m06 Freelancer publishes 3 offers from empty board")
	_check(supply.publish(contracts, board, 3, OfferBoardScript.STAGE_FREELANCER, false).is_empty(),
		"post-m06 Freelancer publishes nothing when 3 contracts are already open")

	# Accept one, turn it LATE, decline the other two -> 1 open (LATE), so top-up adds 2 (not 3).
	var late_id: StringName = day2[0]["id"]
	contracts.accept(late_id, 2)
	contracts.decline_offer(day2[1]["id"])
	contracts.decline_offer(day2[2]["id"])
	contracts.advance_day(5)
	_check(contracts.get_status(late_id) == ContractsStateScript.STATUS_LATE, "project is late")
	var day5: Array = supply.publish(contracts, board, 5, OfferBoardScript.STAGE_FREELANCER, false)
	_check(day5.size() == 2, "post-m06 Freelancer counts LATE toward the 3-open limit (adds 2)")
	_check(supply.count_open_freelancer(contracts, false) == 3, "open Freelancer count is 3 including LATE")


func _test_freelancer_delivery_same_day_top_up_produces_unique_ids() -> void:
	var fx: Dictionary = _make_fixture()
	var contracts: ContractsState = fx["contracts"]
	var board: OfferBoard = fx["board"]
	var supply: OfferSupply = fx["supply"]
	var economy: EconomyState = EconomyStateScript.new()

	var morning: Array = supply.publish(contracts, board, 3, OfferBoardScript.STAGE_FREELANCER, false)
	_check(morning.size() == 3, "morning publishes 3 Freelancer offers")
	var first_id: StringName = morning[0]["id"]
	contracts.accept(first_id, 3)
	contracts.add_work(first_id, contracts.get_work_required(first_id))
	_check(contracts.deliver(first_id, economy), "first contract delivers")

	var afternoon: Array = supply.publish(contracts, board, 3, OfferBoardScript.STAGE_FREELANCER, false)
	_check(afternoon.size() == 1, "same-day delivery top-up publishes 1 replacement offer")
	_check(supply.count_open_freelancer(contracts, false) == 3, "Freelancer stays at 3 open contracts")
	if not afternoon.is_empty():
		_check(afternoon[0]["id"] != first_id, "replacement offer has a unique id on the same day")


func _test_startup_and_enterprise_top_up_with_pending_negotiations() -> void:
	var fx_s: Dictionary = _make_fixture(OfferBoardScript.STAGE_STARTUP)
	var contracts_s: ContractsState = fx_s["contracts"]
	var board_s: OfferBoard = fx_s["board"]
	var supply_s: OfferSupply = fx_s["supply"]

	var day2_s: Array = supply_s.publish(contracts_s, board_s, 2, OfferBoardScript.STAGE_STARTUP, false)
	_check(day2_s.size() == 3, "Startup publishes 3 offers on day 2")
	contracts_s.schedule_offer(day2_s[0]["id"], 2)
	contracts_s.decline_offer(day2_s[1]["id"])
	# 1 waiting offer + 1 pending negotiation -> Startup should publish 2 more to reach 3 waiting offers.
	var day3_s: Array = supply_s.publish(contracts_s, board_s, 3, OfferBoardScript.STAGE_STARTUP, false)
	_check(day3_s.size() == 2, "Startup tops up to offers_per_day minus waiting offers even with pending negotiation")
	_check(contracts_s.get_ids_with_status(ContractsStateScript.STATUS_OFFER).size() == 3,
		"Startup has 3 waiting offers after top-up")

	var fx_e: Dictionary = _make_fixture(OfferBoardScript.STAGE_ENTERPRISE)
	var contracts_e: ContractsState = fx_e["contracts"]
	var board_e: OfferBoard = fx_e["board"]
	var supply_e: OfferSupply = fx_e["supply"]
	var day2_e: Array = supply_e.publish(contracts_e, board_e, 2, OfferBoardScript.STAGE_ENTERPRISE, false)
	_check(day2_e.size() == 4, "Enterprise publishes 4 offers on day 2")
	contracts_e.schedule_offer(day2_e[0]["id"], 2)
	contracts_e.schedule_offer(day2_e[1]["id"], 2)
	# 2 waiting offers + 2 pending negotiations -> Enterprise should publish 2 more to reach 4 waiting offers.
	var day3_e: Array = supply_e.publish(contracts_e, board_e, 3, OfferBoardScript.STAGE_ENTERPRISE, false)
	_check(day3_e.size() == 2, "Enterprise tops up to 4 waiting offers even with pending negotiations")


func _test_custom_data_config_overrides_limits() -> void:
	var fx: Dictionary = _make_fixture(
		OfferBoardScript.STAGE_FREELANCER,
		{"offers_per_day": {
			OfferBoardScript.STAGE_FREELANCER: 2,
			OfferBoardScript.STAGE_STARTUP: 5,
			OfferBoardScript.STAGE_ENTERPRISE: 6,
		}},
		{"freelancer_open_limit": 4, "tutorial_open_limit": 2},
	)
	var contracts: ContractsState = fx["contracts"]
	var board: OfferBoard = fx["board"]
	var supply: OfferSupply = fx["supply"]

	_check(supply.slots_to_publish(contracts, board, 2, OfferBoardScript.STAGE_FREELANCER, true) == 2,
		"custom tutorial_open_limit is read from config")
	var published: Array = supply.publish(contracts, board, 2, OfferBoardScript.STAGE_FREELANCER, false)
	_check(published.size() == 4, "custom freelancer_open_limit (4) is read from config even across multiple rolls")

	board.set_stage(OfferBoardScript.STAGE_STARTUP)
	_check(supply.slots_to_publish(ContractsStateScript.new(), board, 2, OfferBoardScript.STAGE_STARTUP, false) == 5,
		"Startup daily offer count is read from board config")


## BAL-D4: the catalog price is the price. Past deliveries add no factor, so
## contracts cannot snowball (the old rule added 8 % per delivered contract).
func _test_delivered_contracts_never_raise_the_catalog_price() -> void:
	var fx: Dictionary = _make_fixture()
	var contracts: ContractsState = fx["contracts"]
	var board: OfferBoard = fx["board"]
	var supply: OfferSupply = fx["supply"]
	var economy: EconomyState = EconomyStateScript.new()

	for day: int in range(2, 12):
		var offers: Array = supply.publish(contracts, board, day, OfferBoardScript.STAGE_FREELANCER, false)
		for offer: Dictionary in offers:
			_check(offer["agreed_price"] == 540, "day %d offer keeps the catalog price (got %s)" % [day, offer["agreed_price"]])
		var open_offers: Array[StringName] = contracts.get_ids_with_status(ContractsStateScript.STATUS_OFFER)
		if open_offers.is_empty():
			continue
		contracts.accept(open_offers[0], day)
		contracts.add_work(open_offers[0], contracts.get_work_required(open_offers[0]))
		contracts.deliver(open_offers[0], economy)
	_check(contracts.get_ids_with_status(ContractsStateScript.STATUS_DELIVERED).size() >= 8,
		"the fixture delivers at least 8 contracts")


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL test_offer_supply: ", label)
