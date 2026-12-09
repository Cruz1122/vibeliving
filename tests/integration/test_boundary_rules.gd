extends SceneTree
## Headless integration test of the boundary gameplay rules (#167, R2-30):
## ECO-004, ECO-005, PRG-002, PRG-005 and PRG-006.
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_boundary_rules.gd
##
## Every check uses the real modules: EconomyState, CompanyProgression,
## ContractsState, CompanyState, ShopInventory, VibecodingSession, GameClock and
## SaveService. The vibecoding config and the shop catalog come from the same
## content the game composes, and the clock only moves through begin_day().

const EconomyStateScript: GDScript = preload("res://game/gameplay/economy/economy_state.gd")
const CompanyProgressionScript: GDScript = preload("res://game/gameplay/progression/company_progression.gd")
const ContractsStateScript: GDScript = preload("res://game/gameplay/contracts/contracts_state.gd")
const CompanyStateScript: GDScript = preload("res://game/gameplay/company/company_state.gd")
const ShopInventoryScript: GDScript = preload("res://game/gameplay/shop/shop_inventory.gd")
const VibecodingSessionScript: GDScript = preload("res://game/gameplay/vibecoding/vibecoding_session.gd")
const GameClockScript: GDScript = preload("res://game/core/clock/game_clock.gd")
const SaveServiceScript: GDScript = preload("res://game/core/save/save_service.gd")
const SessionContentScript: GDScript = preload("res://game/app/session/session_content.gd")

const BASIC_LAPTOP: ShopItemData = preload("res://game/content/balance/shop/ntronix_portatil_basico.tres")

const FREELANCER: StringName = &"freelancer"
const STARTUP: StringName = &"startup"
const ENTERPRISE: StringName = &"enterprise"
const PLAYER_STATION: StringName = &"computer"
const HOME_ROOM: StringName = &"home"
const CONTINGENCY_TOOL: StringName = &"0"
const TEAM_LEVEL: int = 1

## A new player station renews five days after day 1: the first due day is 6.
const FIRST_RENEWAL_DAY: int = 6
const FIFTY_DAYS: int = 50

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _endings: int = 0
var _directory: String = ""
var _vibecoding_config: Dictionary = {}


func _initialize() -> void:
	_directory = "user://test_boundary_rules_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(_directory)

	_test_extreme_balances_round_trip()
	_test_negative_balance_recovers_with_contracts_and_sales()
	_test_enterprise_gate_rejects_in_freelancer()
	_test_manual_contract_in_enterprise_without_tools()
	_test_fifty_freelancer_days_do_not_force_progression()

	for file_name: String in DirAccess.get_files_at(_directory):
		DirAccess.remove_absolute("%s/%s" % [_directory, file_name])
	DirAccess.remove_absolute(_directory)
	if _failures == 0:
		print("PASS test_boundary_rules")
	else:
		printerr("FAIL test_boundary_rules: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


## ECO-005: the balance is exact far outside the expected range, in both
## directions, after the real save service writes and reads it.
func _test_extreme_balances_round_trip() -> void:
	# Beyond 2^53: a float conversion would lose the low digits.
	var extremes: Array[int] = [-9_007_199_254_740_993, 9_007_199_254_740_993]
	for index: int in extremes.size():
		_round_trip_balance(extremes[index], "extreme_%d" % index)


func _round_trip_balance(balance: int, save_name: String) -> void:
	var save_path: String = "%s/%s.save" % [_directory, save_name]
	var saved_economy: EconomyState = EconomyStateScript.new(balance)
	var writer: SaveService = SaveServiceScript.new()
	writer.save_path = save_path
	_check(writer.register_provider(&"economy", saved_economy), "%s registers the real economy" % save_name)
	_check(writer.save_now() == OK, "%s saves the balance %d" % [save_name, balance])
	var expected: Dictionary = saved_economy.to_save()
	writer.free()

	var loaded_economy: EconomyState = EconomyStateScript.new()
	var reader: SaveService = SaveServiceScript.new()
	reader.save_path = save_path
	_check(reader.register_provider(&"economy", loaded_economy), "%s registers the real economy again" % save_name)
	_check(reader.load_game() == OK, "%s loads" % save_name)
	reader.free()

	_check(loaded_economy.get_balance() == balance, "%s reads back exactly %d" % [save_name, balance])
	_check(
		var_to_bytes(loaded_economy.to_save()) == var_to_bytes(expected),
		"%s restores the whole economy section byte-identically" % save_name
	)


## ECO-004: from a negative balance with no employees and no paid tool, the
## player uses a hand-worked contract and an asset sale to go positive again.
func _test_negative_balance_recovers_with_contracts_and_sales() -> void:
	var economy: EconomyState = EconomyStateScript.new(300)
	var inventory: ShopInventory = _inventory(economy)
	_check(
		inventory.purchase(&"ntronix", BASIC_LAPTOP.id, FREELANCER) == &"",
		"the fixture buys the real resellable laptop before the debt"
	)
	_check(economy.get_balance() == 0, "the purchase consumes the whole starting balance")
	_check(economy.charge_obligation(200, &"boundary_recovery_debt"), "the fixture forces the account into debt")
	_check(economy.get_balance() == -200, "the recovery starts at -200")

	var progression: CompanyProgression = CompanyProgressionScript.new(economy)
	var contracts: ContractsState = ContractsStateScript.new()
	var company: CompanyState = CompanyStateScript.new(economy, progression, contracts)
	_check(company.add_player_station(PLAYER_STATION, HOME_ROOM), "the player owns the starting station")
	company.advance_day(FIRST_RENEWAL_DAY)
	_check(company.get_tool_tier(PLAYER_STATION) == 0, "the unpaid renewal leaves the station on contingency")
	_check(company.get_employees().is_empty(), "the recovery has no employees")

	var contract_id: StringName = &"boundary_recovery"
	_check(contracts.add_offer(_offer(contract_id, 120, 2.0, 10)), "a real contract offer is registered")
	_check(contracts.accept(contract_id, FIRST_RENEWAL_DAY), "the negative-balance player accepts the offer")
	_check(_work_by_hand(contracts, contract_id), "the contingency player completes the contract by hand")
	_check(contracts.deliver(contract_id, economy), "the completed contract is delivered")
	_check(contracts.get_status(contract_id) == ContractsState.STATUS_DELIVERED, "the contract ends delivered")
	_check(economy.get_balance() == -80, "the contract payment alone leaves the balance negative")

	var assets: Array[Dictionary] = inventory.get_sellable_assets()
	_check(assets.size() == 1, "the recovery owns one sellable asset")
	if assets.is_empty():
		return
	_check(inventory.sell(assets[0]["asset_id"]) == &"", "the owned laptop is sold back")
	_check(economy.get_balance() == 70, "contract plus sale return the player to a positive balance")
	_check(inventory.get_sellable_assets().is_empty(), "the sold asset leaves the inventory")


## PRG-002: the Enterprise door in Freelancer rejects the purchase even when
## the full 100,000 fee is available.
func _test_enterprise_gate_rejects_in_freelancer() -> void:
	var economy: EconomyState = EconomyStateScript.new(100_000)
	var progression: CompanyProgression = CompanyProgressionScript.new(economy)
	_check(progression.get_stage() == FREELANCER, "the gate test starts in Freelancer")
	_check(
		economy.get_balance() >= progression.get_promotion_fee(ENTERPRISE),
		"the fixture holds the full Enterprise fee"
	)
	_check(not progression.try_promote(ENTERPRISE, 1), "the Enterprise gate rejects the Freelancer")
	_check(progression.get_stage() == FREELANCER, "the rejected gate keeps Freelancer")
	_check(economy.get_balance() == 100_000, "the rejected gate charges nothing")
	_check(progression.get_next_stage() == STARTUP, "Startup remains the only offered door")
	_check(not progression.has_reached(ENTERPRISE), "the Enterprise building stays closed")


## PRG-005: in Enterprise, with no employees and no paid tool, the player still
## completes a contract by hand (the vibecoding session uses contingency).
func _test_manual_contract_in_enterprise_without_tools() -> void:
	var economy: EconomyState = EconomyStateScript.new(105_000)
	var progression: CompanyProgression = CompanyProgressionScript.new(economy)
	_check(progression.try_promote(STARTUP, 1), "setup: 5,000 buys Startup")
	_check(progression.try_promote(ENTERPRISE, 2), "setup: 100,000 buys Enterprise")
	_check(progression.get_stage() == ENTERPRISE, "the manual test starts in Enterprise")
	_check(economy.get_balance() == 0, "the promotions leave no operating reserve")

	var contracts: ContractsState = ContractsStateScript.new()
	var company: CompanyState = CompanyStateScript.new(economy, progression, contracts)
	_check(company.add_player_station(PLAYER_STATION, HOME_ROOM), "the player station exists in Enterprise")
	company.advance_day(FIRST_RENEWAL_DAY)
	_check(company.get_tool_tier(PLAYER_STATION) == 0, "no paid tool survives the unpaid renewal")
	_check(company.get_employees().is_empty(), "the manual test employs nobody")

	var contract_id: StringName = &"boundary_enterprise_manual"
	_check(contracts.add_offer(_offer(contract_id, 500, 3.0, 10)), "a real Enterprise contract is registered")
	_check(contracts.accept(contract_id, FIRST_RENEWAL_DAY), "the Enterprise contract is accepted")
	_check(_work_by_hand(contracts, contract_id), "the Enterprise player completes the contract by hand")
	_check(contracts.is_ready(contract_id), "the hand-worked contract is ready")
	_check(contracts.deliver(contract_id, economy), "the ready contract is delivered")
	_check(economy.get_balance() == 500, "the manual delivery pays the agreed price")


## PRG-006: a save that stays in Freelancer for 50 game days triggers no
## forced progression and no ending, before or after a save and load.
func _test_fifty_freelancer_days_do_not_force_progression() -> void:
	var clock: GameClock = GameClockScript.new()
	var economy: EconomyState = EconomyStateScript.new()
	var contracts: ContractsState = ContractsStateScript.new()
	var progression: CompanyProgression = CompanyProgressionScript.new(economy)
	var company: CompanyState = CompanyStateScript.new(economy, progression, contracts)
	_endings = 0
	progression.ending_triggered.connect(_on_ending_triggered)

	for day: int in range(2, FIFTY_DAYS + 1):
		_check(clock.begin_day(day), "day %d begins" % day)
		progression.advance_day(day)
		contracts.advance_day(day)
		company.advance_day(day)
	_check(clock.get_day() == FIFTY_DAYS, "the clock reaches day 50")
	_check(progression.get_stage() == FREELANCER, "50 game days in Freelancer keep the stage")
	_check(_endings == 0, "50 game days in Freelancer fire no ending")

	var save_path: String = "%s/fifty_days.save" % _directory
	var writer: SaveService = SaveServiceScript.new()
	writer.save_path = save_path
	_check(writer.register_provider(&"clock", clock), "the day-50 save registers the real clock")
	_check(writer.register_provider(&"economy", economy), "the day-50 save registers the real economy")
	_check(writer.register_provider(&"contracts", contracts), "the day-50 save registers the real contracts")
	_check(writer.register_provider(&"progression", progression), "the day-50 save registers the real progression")
	_check(writer.register_provider(&"company", company), "the day-50 save registers the real company")
	_check(writer.save_now() == OK, "the day-50 Freelancer save is written")
	var expected_clock: Dictionary = clock.to_save()
	var expected_progression: Dictionary = progression.to_save()
	writer.free()

	var loaded_clock: GameClock = GameClockScript.new()
	var loaded_economy: EconomyState = EconomyStateScript.new()
	var loaded_contracts: ContractsState = ContractsStateScript.new()
	var loaded_progression: CompanyProgression = CompanyProgressionScript.new(loaded_economy)
	var loaded_company: CompanyState = CompanyStateScript.new(
		loaded_economy, loaded_progression, loaded_contracts
	)
	var reader: SaveService = SaveServiceScript.new()
	reader.save_path = save_path
	_check(reader.register_provider(&"clock", loaded_clock), "the reader registers the real clock")
	_check(reader.register_provider(&"economy", loaded_economy), "the reader registers the real economy")
	_check(reader.register_provider(&"contracts", loaded_contracts), "the reader registers the real contracts")
	_check(reader.register_provider(&"progression", loaded_progression), "the reader registers the real progression")
	_check(reader.register_provider(&"company", loaded_company), "the reader registers the real company")
	_check(reader.load_game() == OK, "the day-50 Freelancer save loads")
	reader.free()

	_check(loaded_clock.get_day() == FIFTY_DAYS, "the load restores day 50")
	_check(loaded_progression.get_stage() == FREELANCER, "the load restores the Freelancer stage")
	_check(not loaded_progression.is_ending_triggered(), "the load restores no ending")
	_check(
		var_to_bytes(loaded_clock.to_save()) == var_to_bytes(expected_clock),
		"the clock section comes back byte-identically"
	)
	_check(
		var_to_bytes(loaded_progression.to_save()) == var_to_bytes(expected_progression),
		"the progression section comes back byte-identically"
	)

	_check(loaded_clock.begin_day(FIFTY_DAYS + 1), "day 51 begins after the load")
	loaded_progression.advance_day(FIFTY_DAYS + 1)
	loaded_company.advance_day(FIFTY_DAYS + 1)
	_check(loaded_progression.get_stage() == FREELANCER, "day 51 still does not force progression")
	_check(not loaded_progression.is_ending_triggered(), "day 51 still fires no ending")

	loaded_clock.free()
	clock.free()


func _on_ending_triggered() -> void:
	_endings += 1


func _inventory(economy: EconomyState) -> ShopInventory:
	var catalog: Array[ShopItemData] = [BASIC_LAPTOP]
	return ShopInventoryScript.new(economy, catalog)


func _offer(contract_id: StringName, price: int, work: float, deadline_days: int) -> Dictionary:
	return {
		"id": contract_id,
		"client_id": &"boundary_client",
		"work_required": work,
		"agreed_price": price,
		"deadline_days": deadline_days,
	}


## Plays one contract by hand with the real vibecoding session at contingency.
## Returns true when the contract reached ready and the session closed itself.
func _work_by_hand(contracts: ContractsState, contract_id: StringName) -> bool:
	var session: VibecodingSession = VibecodingSessionScript.new(_config())
	if not session.start(
		contract_id,
		PLAYER_STATION,
		contracts.create_view(contract_id),
		CONTINGENCY_TOOL,
		TEAM_LEVEL
	):
		return false
	var attempts: int = 0
	while not contracts.is_ready(contract_id) and attempts < 1000:
		if not session.attempt(session.get_zone_center()):
			return false
		attempts += 1
	return contracts.is_ready(contract_id) and not session.is_active()


func _config() -> Dictionary:
	if _vibecoding_config.is_empty():
		var content: Object = SessionContentScript.new()
		_vibecoding_config = content.vibecoding_config()
	return _vibecoding_config


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	printerr("FAIL test_boundary_rules: %s" % message)
