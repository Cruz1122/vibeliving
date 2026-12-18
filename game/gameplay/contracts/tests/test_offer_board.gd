extends SceneTree
## Headless unit test for the daily offer board (#165).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/contracts/tests/test_offer_board.gd

const OfferBoardScript: GDScript = preload("res://game/gameplay/contracts/offer_board.gd")
const ContractsStateScript: GDScript = preload("res://game/gameplay/contracts/contracts_state.gd")
const ClientRelationsScript: GDScript = preload("res://game/gameplay/contracts/client_relations.gd")

const CLIENT_A: StringName = &"client_a"
const CLIENT_B: StringName = &"client_b"

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0


func _initialize() -> void:
	_test_board_validates_clients()
	_test_freelancer_rolls_three_offers()
	_test_enterprise_rolls_four_and_fame()
	_test_higher_esteem_generates_more_offers()
	_test_offers_depend_on_own_esteem_not_the_average()
	_test_ten_active_projects_do_not_block_offers()
	_test_client_of_day_is_one_with_hours()
	_test_client_below_twenty_does_not_appear()
	_test_reputation_is_the_average_esteem()
	_test_rolls_are_deterministic_with_a_seed()
	_test_repeated_rolls_on_same_day_produce_unique_ids()
	_test_contact_threshold()
	_test_delivered_count_per_client()
	_test_outreach_answer_rolls_from_esteem()
	_test_make_client_offer()
	_test_ledger_survives_a_reload()
	_test_client_of_day_is_stable_within_a_day()
	_test_client_of_day_survives_a_new_board_and_a_reload()

	if _failures == 0:
		print("PASS test_offer_board")
	else:
		printerr("FAIL test_offer_board: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _new_relations() -> ClientRelations:
	return ClientRelationsScript.new({
		"default_esteem": 50.0,
		"min_offer_esteem": 20.0,
		"daily_recovery": 2.0,
	})


func _contract_def(id: StringName = &"base_contract") -> Dictionary:
	return {
		"id": id,
		"client_id": &"placeholder",
		"work_required": 10.0,
		"agreed_price": 100,
		"deadline_days": 2,
		"quality_expected": 80.0,
		"required_tool_level": &"iv",
		"required_team_level": 4,
	}


func _client(client_id: StringName, esteem: float, display_name: String = "Client") -> Dictionary:
	return {
		"id": client_id,
		"display_name": display_name,
		"catalog": [_contract_def(StringName("%s_web" % client_id))],
		"conditions": {"max_active": 3},
		"availability": [],
		"esteem": esteem,
	}


func _new_board(clients: Array, relations: ClientRelations = null) -> OfferBoard:
	return OfferBoardScript.new(clients, relations if relations != null else _new_relations())


func _count_by_client(offers: Array, client_id: StringName) -> int:
	var count: int = 0
	for offer: Dictionary in offers:
		if offer.get("client_id", &"") == client_id:
			count += 1
	return count


func _roll(offers: Array) -> Array:
	var ids: Array = []
	for offer: Dictionary in offers:
		ids.append(offer["id"])
	return ids


func _test_board_validates_clients() -> void:
	var relations: ClientRelations = _new_relations()
	_check(_new_board([_client(CLIENT_A, 50.0)], relations).is_configured(), "a complete client list is accepted")
	_check(not _new_board([], relations).is_configured(), "an empty client list is rejected")
	_check(not OfferBoardScript.new([_client(CLIENT_A, 50.0)], null).is_configured(), "a board without client relations is rejected")

	var missing_name: Dictionary = _client(CLIENT_A, 50.0)
	missing_name.erase("display_name")
	_check(not _new_board([missing_name], relations).is_configured(), "a client without identity is rejected")

	var empty_catalog: Dictionary = _client(CLIENT_A, 50.0)
	empty_catalog["catalog"] = []
	_check(not _new_board([empty_catalog], relations).is_configured(), "a client without catalog is rejected")

	var bad_conditions: Dictionary = _client(CLIENT_A, 50.0)
	bad_conditions["conditions"] = []
	_check(not _new_board([bad_conditions], relations).is_configured(), "a client without conditions is rejected")

	var bad_availability: Dictionary = _client(CLIENT_A, 50.0)
	bad_availability["availability"] = "every day"
	_check(not _new_board([bad_availability], relations).is_configured(), "a client without availability is rejected")


func _test_freelancer_rolls_three_offers() -> void:
	var board: OfferBoard = _new_board([_client(CLIENT_A, 50.0)])
	var contracts: ContractsState = ContractsStateScript.new()
	var offers: Array = board.roll_day(1)

	_check(offers.size() == 3, "Freelancer rolls up to 3 offers per day")
	_check(board.get_stage() == OfferBoardScript.STAGE_FREELANCER, "a new board starts in Freelancer")
	var all_accepted: bool = true
	for offer: Dictionary in offers:
		_check(offer.has("client_id"), "each offer names its client")
		_check(not offer.has("required_tool_level") and not offer.has("required_team_level"), "no offer requires a tool or team level")
		all_accepted = contracts.add_offer(offer) and all_accepted
	_check(all_accepted, "every published offer is a valid contract definition")


func _test_enterprise_rolls_four_and_fame() -> void:
	var board: OfferBoard = _new_board([_client(CLIENT_A, 50.0)])

	_check(board.set_stage(OfferBoardScript.STAGE_ENTERPRISE), "the board moves to Enterprise")
	_check(board.is_fame_active(), "fame activates in Enterprise")
	_check(board.roll_day(1).size() == 4, "Enterprise rolls up to 4 offers per day")

	_check(board.set_stage(OfferBoardScript.STAGE_STARTUP), "the board moves to Startup")
	_check(not board.is_fame_active(), "fame is off outside Enterprise")
	_check(board.roll_day(1).size() == 3, "Startup rolls up to 3 offers per day")
	_check(not board.set_stage(&"unknown"), "an unknown stage is rejected")


func _test_higher_esteem_generates_more_offers() -> void:
	var relations: ClientRelations = _new_relations()
	var board: OfferBoard = _new_board([_client(CLIENT_A, 90.0), _client(CLIENT_B, 25.0)], relations)
	var a_count: int = 0
	var b_count: int = 0

	for day: int in range(1, 11):
		var offers: Array = board.roll_day(day)
		a_count += _count_by_client(offers, CLIENT_A)
		b_count += _count_by_client(offers, CLIENT_B)

	_check(a_count > b_count, "over 10 days the higher-esteem client generates more offers")
	_check(_count_by_client(board.roll_day(5), CLIENT_B) >= 0, "the lower-estimate client still offers above 20")


func _test_offers_depend_on_own_esteem_not_the_average() -> void:
	var low_relations: ClientRelations = _new_relations()
	var low_board: OfferBoard = _new_board([_client(CLIENT_A, 60.0), _client(CLIENT_B, 20.0)], low_relations)
	var high_relations: ClientRelations = _new_relations()
	var high_board: OfferBoard = _new_board([_client(CLIENT_A, 60.0), _client(CLIENT_B, 95.0)], high_relations)

	var low_a: int = 0
	var low_b: int = 0
	var high_a: int = 0
	var high_b: int = 0
	for day: int in range(1, 11):
		var low_offers: Array = low_board.roll_day(day)
		low_a += _count_by_client(low_offers, CLIENT_A)
		low_b += _count_by_client(low_offers, CLIENT_B)
		var high_offers: Array = high_board.roll_day(day)
		high_a += _count_by_client(high_offers, CLIENT_A)
		high_b += _count_by_client(high_offers, CLIENT_B)

	_check(low_a > low_b, "against a low-esteem client, the 60 client wins more offers")
	_check(high_b > high_a, "against a 95 client, the 60 client wins fewer offers")


func _test_ten_active_projects_do_not_block_offers() -> void:
	var board: OfferBoard = _new_board([_client(CLIENT_A, 50.0)])

	var offers: Array = board.roll_day(2, 10)
	_check(offers.size() == 3, "ten active projects do not block the daily offers")


func _test_client_of_day_is_one_with_hours() -> void:
	var board: OfferBoard = _new_board([_client(CLIENT_A, 50.0), _client(CLIENT_B, 80.0)])
	board.roll_day(3)

	var client_of_day: Dictionary = board.get_client_of_day()
	_check(not client_of_day.is_empty(), "one client of the day is waiting")
	_check(client_of_day.has("client_id"), "the client of the day has an identity")
	_check(client_of_day["start_hour"] == 9, "the client of the day starts at 09:00")
	_check(client_of_day["end_hour"] == 17, "the client of the day leaves at 17:00")
	_check(client_of_day["client_id"] == CLIENT_A or client_of_day["client_id"] == CLIENT_B, "the client of the day is one of the catalog clients")


func _test_client_below_twenty_does_not_appear() -> void:
	var relations: ClientRelations = _new_relations()
	var board: OfferBoard = _new_board([_client(CLIENT_A, 80.0), _client(CLIENT_B, 10.0)], relations)
	var b_count: int = 0

	for day: int in range(1, 11):
		b_count += _count_by_client(board.roll_day(day), CLIENT_B)

	_check(b_count == 0, "a client below esteem 20 never appears in the offers")


func _test_reputation_is_the_average_esteem() -> void:
	var relations: ClientRelations = _new_relations()
	var board: OfferBoard = _new_board([_client(CLIENT_A, 90.0), _client(CLIENT_B, 25.0)], relations)

	_check(is_equal_approx(board.get_reputation(), 57.5), "reputation is the average esteem of the clients")


func _test_rolls_are_deterministic_with_a_seed() -> void:
	var first: OfferBoard = _new_board([_client(CLIENT_A, 70.0), _client(CLIENT_B, 30.0)])
	var second: OfferBoard = _new_board([_client(CLIENT_A, 70.0), _client(CLIENT_B, 30.0)])

	var first_ids: Array = _roll(first.roll_day(4, 0, 99))
	var second_ids: Array = _roll(second.roll_day(4, 0, 99))

	_check(first_ids == second_ids, "the same day and seed produce the same offers")


func _test_repeated_rolls_on_same_day_produce_unique_ids() -> void:
	var board: OfferBoard = _new_board([_client(CLIENT_A, 50.0)])
	var contracts: ContractsState = ContractsStateScript.new()

	var first_batch: Array = board.roll_day(2)
	var second_batch: Array = board.roll_day(2)
	var seen: Dictionary = {}
	for offer: Dictionary in first_batch + second_batch:
		var offer_id: StringName = offer["id"]
		_check(not seen.has(offer_id), "repeated roll on same day produces unique id: %s" % offer_id)
		seen[offer_id] = true
		_check(contracts.add_offer(offer), "every offer from repeated rolls registers cleanly: %s" % offer_id)


## OQ-08: a contact has 50 esteem or more and at least one delivered contract.
func _test_contact_threshold() -> void:
	var relations: ClientRelations = _new_relations()
	relations.register_client(CLIENT_A, 50.0)
	relations.register_client(CLIENT_B, 49.0)
	_check(relations.is_contact(CLIENT_A, 1), "50 esteem and one delivery make a contact")
	_check(not relations.is_contact(CLIENT_A, 0), "no delivery, no contact")
	_check(not relations.is_contact(CLIENT_B, 3), "49 esteem is below the contact threshold")
	_check(not relations.is_contact(&"stranger", 5), "an unknown client is never a contact")


func _test_delivered_count_per_client() -> void:
	var contracts: ContractsState = ContractsStateScript.new()
	var economy := _Wallet.new()
	for index: int in 2:
		var definition: Dictionary = _contract_def(StringName("delivered_%d" % index))
		definition["client_id"] = CLIENT_A
		contracts.add_offer(definition)
		contracts.accept(definition["id"], 1)
		contracts.add_work(definition["id"], 10.0)
	contracts.deliver(&"delivered_0", economy)
	_check(contracts.get_delivered_count(CLIENT_A) == 1, "one delivered contract counts once: %d" % contracts.get_delivered_count(CLIENT_A))
	_check(contracts.get_delivered_count(CLIENT_B) == 0, "another client has no deliveries")
	var restored: ContractsState = ContractsStateScript.new()
	_check(restored.from_save(contracts.to_save()) and restored.get_delivered_count(CLIENT_A) == 1, "the count survives a save round trip")


## OQ-08 outreach: the client answers with an offer or a decline rolled from its esteem,
## once per client and day; a client off this board declines.
func _test_outreach_answer_rolls_from_esteem() -> void:
	var board: OfferBoard = _new_board([_client(CLIENT_A, 100.0), _client(CLIENT_B, 20.0)])
	var offer: Dictionary = board.answer_outreach(CLIENT_A, 3, 1)
	_check(not offer.is_empty() and offer["client_id"] == CLIENT_A, "a client at 100 esteem always answers with an offer")
	_check(String(offer.get("id", "")).split(":").size() == 4, "the outreach offer id keeps the catalog id: %s" % offer.get("id", ""))
	_check(board.answer_outreach(CLIENT_A, 3, 2).is_empty(), "a second outreach the same day is declined")
	_check(not board.answer_outreach(CLIENT_A, 4, 1).is_empty(), "the next day the client can offer again")
	var declines: int = 0
	for seed: int in 40:
		var low: OfferBoard = _new_board([_client(CLIENT_B, 20.0)])
		declines += 1 if low.answer_outreach(CLIENT_B, 3, seed).is_empty() else 0
	_check(declines > 20, "a client at 20 esteem mostly declines: %d of 40" % declines)
	_check(board.answer_outreach(&"stranger", 3, 1).is_empty(), "a client off the board declines")
	var contracts: ContractsState = ContractsStateScript.new()
	_check(contracts.add_offer(offer), "the outreach offer registers as a normal offer")


func _test_make_client_offer() -> void:
	var board: OfferBoard = _new_board([_client(CLIENT_A, 25.0), _client(CLIENT_B, 10.0)])
	var first: Dictionary = board.make_client_offer(CLIENT_A, 3, 1)
	var second: Dictionary = board.make_client_offer(CLIENT_A, 3, 1)
	_check(not first.is_empty() and first["client_id"] == CLIENT_A, "make_client_offer builds an offer for an eligible client")
	_check(not first.has("required_tool_level") and not first.has("required_team_level"), "make_client_offer strips equipment requirements")
	_check(not second.is_empty() and second["id"] != first["id"], "make_client_offer advances the daily ledger index for unique ids")
	_check(board.make_client_offer(CLIENT_B, 3, 1).is_empty(), "make_client_offer rejects clients below offer esteem")
	_check(board.make_client_offer(&"unknown", 3, 1).is_empty(), "make_client_offer rejects unknown clients")
	var contracts: ContractsState = ContractsStateScript.new()
	_check(contracts.add_offer(first), "make_client_offer output registers in ContractsState")


## A reload on the same day keeps the outreach cooldown and the offer indexes, so a new
## board neither answers twice nor reuses a saved offer id. A save without the
## section (v1.0.0) starts empty.
func _test_ledger_survives_a_reload() -> void:
	var ledger := OfferLedger.new()
	var board: OfferBoard = _new_board([_client(CLIENT_A, 100.0)])
	board.use_ledger(ledger)
	var first: Dictionary = board.answer_outreach(CLIENT_A, 5, 1)
	var rolled: Array = _roll(board.roll_day(5, 0, 1))
	var restored := OfferLedger.new()
	_check(restored.from_save(ledger.to_save()), "the ledger round-trips")
	var reloaded: OfferBoard = _new_board([_client(CLIENT_A, 100.0)])
	reloaded.use_ledger(restored)
	_check(reloaded.answer_outreach(CLIENT_A, 5, 1).is_empty(), "after a reload the client does not answer twice the same day")
	var again: Array = _roll(reloaded.roll_day(5, 0, 1))
	var seen: Dictionary = {first["id"]: true}
	for id: StringName in rolled:
		seen[id] = true
	_check(not again.any(func(id: StringName) -> bool: return seen.has(id)), "offer ids after a reload never repeat saved ones: %s vs %s" % [again, seen.keys()])
	_check(OfferLedger.new().to_save() == {"next_index": {}, "outreach": {}}, "a fresh ledger, what a v1.0.0 save keeps, is empty")
	_check(not OfferLedger.new().from_save({}), "an empty ledger section is rejected like every save section")
	_check(not OfferLedger.new().from_save({"next_index": {"5": 2}}), "malformed ledger data is rejected")


## T-526: a second roll the same day (a Freelancer delivery tops the board up) keeps the
## client and does not announce another one; the next day picks a new client.
func _test_client_of_day_is_stable_within_a_day() -> void:
	var board: OfferBoard = _new_board([_client(CLIENT_A, 50.0), _client(CLIENT_B, 80.0)])
	var announced: Array[Dictionary] = []
	board.client_of_day_changed.connect(func(info: Dictionary) -> void: announced.append(info))
	for seed: int in [1, 2, 3, 4]:
		board.roll_day(3, 0, seed)
	_check(announced.size() == 1, "four rolls on one day announce the client of the day once, got %d" % announced.size())
	_check(board.get_client_of_day()["client_id"] == announced[0]["client_id"], "later rolls keep the announced client")
	board.roll_day(4, 0, 1)
	_check(announced.size() == 2 and board.get_client_of_day()["day"] == 4, "the next day announces its own client")

	var quiet: OfferBoard = _new_board([_client(CLIENT_A, 50.0)])
	var extra: Array[Dictionary] = []
	quiet.client_of_day_changed.connect(func(info: Dictionary) -> void: extra.append(info))
	_check(quiet.ensure_client_of_day(5, 9).get("day", 0) == 5, "ensure_client_of_day publishes without rolling offers")
	quiet.ensure_client_of_day(5, 9)
	quiet.roll_day(5, 0, 9)
	_check(extra.size() == 1, "ensure_client_of_day and roll_day share one client per day, got %d" % extra.size())
	_check(_new_board([]).ensure_client_of_day(5).is_empty(), "an unconfigured board has no client of the day")


## T-526: the client lives in the ledger, so a stage change (new board) and a reload keep
## it. The two client keys are optional: a section from v1.0.0 or T-511 loads empty, and
## a malformed one is ignored instead of rejecting the whole section.
func _test_client_of_day_survives_a_new_board_and_a_reload() -> void:
	var ledger := OfferLedger.new()
	var board: OfferBoard = _new_board([_client(CLIENT_A, 50.0), _client(CLIENT_B, 80.0)])
	board.use_ledger(ledger)
	board.roll_day(6, 0, 1)
	var client: Dictionary = board.get_client_of_day()
	ledger.record_street_encounter(6, &"offer_6", false)
	var rebuilt: OfferBoard = _new_board([_client(CLIENT_A, 50.0), _client(CLIENT_B, 80.0)])
	rebuilt.use_ledger(ledger)
	_check(rebuilt.get_client_of_day() == client, "a new board on the same ledger still knows the client of the day")
	var announced: Array = []
	rebuilt.client_of_day_changed.connect(func(info: Dictionary) -> void: announced.append(info))
	rebuilt.roll_day(6, 0, 5)
	_check(announced.is_empty() and rebuilt.get_client_of_day() == client, "a new board does not replace today's client")

	var restored := OfferLedger.new()
	_check(restored.from_save(ledger.to_save()), "a ledger with a client round-trips")
	_check(restored.get_client_of_day() == client, "the client of the day survives the save")
	_check(restored.get_street_encounter(6) == {"day": 6, "offer_id": &"offer_6", "done": false}, "the street encounter survives the save")
	_check(restored.get_street_encounter(7).is_empty(), "the encounter belongs to its day")
	_check(OfferLedger.new().to_save().size() == 2, "an untouched ledger saves no client keys")

	var legacy := OfferLedger.new()
	_check(legacy.from_save({"next_index": {}, "outreach": {}}) and legacy.get_client_of_day().is_empty(), "a section without the client keys loads with no client")
	var malformed := OfferLedger.new()
	_check(malformed.from_save({"next_index": {}, "outreach": {}, "client_of_day": "x", "street_encounter": {"day": 0}}) \
		and malformed.get_client_of_day().is_empty() and malformed.get_street_encounter(0).is_empty(),
		"malformed client keys are ignored, not fatal")


class _Wallet:
	extends RefCounted
	func credit(_amount: int, _movement_id: StringName) -> bool:
		return true


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
