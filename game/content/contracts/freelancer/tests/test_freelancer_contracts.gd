extends SceneTree
## Headless data validation test for Freelancer contracts and clients (#145).
##
## Run with:
##   godot --headless --path . -s res://game/content/contracts/freelancer/tests/test_freelancer_contracts.gd

const ContractDataScript: GDScript = preload("res://game/core/schemas/contracts/contract_data.gd")
const ClientProfileDataScript: GDScript = preload("res://game/core/schemas/contracts/client_profile_data.gd")

const FREELANCER_DIR: String = "res://game/content/contracts/freelancer"
const CLIENTS_DIR: String = "res://game/content/contracts/freelancer/clients"
const INTRO_PATH: String = "res://game/content/contracts/freelancer/intro_contract.tres"

const STAGE_FREELANCER: StringName = &"freelancer"
const ELIGIBILITY_NONE: StringName = &"none"

const EXPECTED_CLIENT_COUNT: int = 4
const EXPECTED_INTRO_COUNT: int = 1
const EXPECTED_FREELANCER_CONTRACT_COUNT: int = 10
const EXPECTED_INITIAL_ESTEEM: int = 50

const INITIAL_DEBT_BALANCE: int = -80
const EXPECTED_POST_INTRO_BALANCE: int = 120
const INTRO_WORK_UNITS: int = 20
const INTRO_BASE_PRICE: int = 200
const INTRO_DEADLINE_DAYS: int = 3
const INTRO_DIFFICULTY: int = 1

const FREELANCER_WORK_MIN: int = 30
const FREELANCER_WORK_MAX: int = 150
const FREELANCER_PRICE_PER_UNIT: int = 6
const FREELANCER_DEADLINE_MIN: int = 2
const FREELANCER_DEADLINE_MAX: int = 4
const DIFFICULTY_MIN: int = 1
const DIFFICULTY_MAX: int = 5

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0


func _initialize() -> void:
	var clients_by_id: Dictionary = _load_and_validate_clients()
	var contracts_by_id: Dictionary = _load_and_validate_contracts(clients_by_id)
	_validate_client_contract_links(clients_by_id, contracts_by_id)

	if _failures == 0:
		print("PASS test_freelancer_contracts")
	else:
		printerr("FAIL test_freelancer_contracts: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _list_tres_paths(dir_path: String) -> Array[String]:
	var paths: Array[String] = []
	var dir: DirAccess = DirAccess.open(dir_path)
	_check(dir != null, "directory opens: %s" % dir_path)
	if dir == null:
		return paths

	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		if not dir.current_is_dir() and entry.ends_with(".tres"):
			paths.append("%s/%s" % [dir_path, entry])
		entry = dir.get_next()
	dir.list_dir_end()
	paths.sort()
	return paths


func _load_and_validate_clients() -> Dictionary:
	var client_paths: Array[String] = _list_tres_paths(CLIENTS_DIR)
	_check(
		client_paths.size() == EXPECTED_CLIENT_COUNT,
		"expected %d client .tres files, found %d" % [EXPECTED_CLIENT_COUNT, client_paths.size()]
	)

	var clients_by_id: Dictionary = {}
	for path: String in client_paths:
		var res: Resource = ResourceLoader.load(path)
		_check(res != null, "client resource loads: %s" % path)
		if res == null:
			continue
		_check(
			res.get_script() == ClientProfileDataScript,
			"client uses ClientProfileData schema: %s" % path
		)
		var client: ClientProfileData = res as ClientProfileData
		_check(client != null, "client casts to ClientProfileData: %s" % path)
		if client == null:
			continue

		_check(not String(client.id).is_empty(), "client id is non-empty: %s" % path)
		_check(not clients_by_id.has(client.id), "client id is unique: %s" % client.id)
		clients_by_id[client.id] = client

		_check(not client.display_name.strip_edges().is_empty(), "client has display_name: %s" % client.id)
		_check(not client.role_title.strip_edges().is_empty(), "client has role_title: %s" % client.id)
		_check(not client.company_name.strip_edges().is_empty(), "client has company_name: %s" % client.id)
		_check(client.stage_min == STAGE_FREELANCER, "client stage_min is freelancer: %s" % client.id)
		_check(
			client.initial_esteem == EXPECTED_INITIAL_ESTEEM,
			"client initial_esteem is %d: %s" % [EXPECTED_INITIAL_ESTEEM, client.id]
		)
		_check(not client.speech_style.strip_edges().is_empty(), "client has speech_style: %s" % client.id)
		_check(not client.availability_note.strip_edges().is_empty(), "client has availability_note: %s" % client.id)
		_check(not client.conditions_note.strip_edges().is_empty(), "client has conditions_note: %s" % client.id)
		_check(not client.contract_ids.is_empty(), "client lists contract_ids: %s" % client.id)
		_check(not String(client.base_model_id).is_empty(), "client has base_model_id: %s" % client.id)
		_check(not String(client.outfit_id).is_empty(), "client has outfit_id: %s" % client.id)
		_check(not String(client.color_palette_id).is_empty(), "client has color_palette_id: %s" % client.id)
		_check(not String(client.hair_id).is_empty(), "client has hair_id: %s" % client.id)
		_check(client.is_provisional, "client is marked provisional: %s" % client.id)

	return clients_by_id


func _load_and_validate_contracts(clients_by_id: Dictionary) -> Dictionary:
	var contract_paths: Array[String] = _list_tres_paths(FREELANCER_DIR)
	var expected_total: int = EXPECTED_INTRO_COUNT + EXPECTED_FREELANCER_CONTRACT_COUNT
	_check(
		contract_paths.size() == expected_total,
		"expected %d contract .tres files (1 intro + 10 freelancer), found %d"
			% [expected_total, contract_paths.size()]
	)

	var contracts_by_id: Dictionary = {}
	var intro_contracts: Array[ContractData] = []
	var freelancer_contracts: Array[ContractData] = []
	var freelancer_prices_by_client: Dictionary = {}

	for path: String in contract_paths:
		var res: Resource = ResourceLoader.load(path)
		_check(res != null, "contract resource loads: %s" % path)
		if res == null:
			continue
		_check(
			res.get_script() == ContractDataScript,
			"contract uses ContractData schema: %s" % path
		)
		var contract: ContractData = res as ContractData
		_check(contract != null, "contract casts to ContractData: %s" % path)
		if contract == null:
			continue

		_check(not String(contract.id).is_empty(), "contract id is non-empty: %s" % path)
		_check(not contracts_by_id.has(contract.id), "contract id is unique: %s" % contract.id)
		contracts_by_id[contract.id] = contract

		_check(
			clients_by_id.has(contract.client_id),
			"contract client_id '%s' exists in clients catalog: %s" % [contract.client_id, contract.id]
		)
		_check(contract.stage == STAGE_FREELANCER, "contract stage is freelancer: %s" % contract.id)
		_check(not contract.title.strip_edges().is_empty(), "contract has title: %s" % contract.id)
		_check(not contract.description.strip_edges().is_empty(), "contract has description: %s" % contract.id)
		_check(
			contract.difficulty >= DIFFICULTY_MIN and contract.difficulty <= DIFFICULTY_MAX,
			"contract difficulty (%d) in 1..5: %s" % [contract.difficulty, contract.id]
		)
		_check(contract.base_price >= 0, "contract base_price (%d) is non-negative: %s" % [contract.base_price, contract.id])
		_check(contract.deadline_days >= 1, "contract deadline_days is positive: %s" % contract.id)
		_check(contract.work_units >= 1, "contract work_units is positive: %s" % contract.id)
		_check(contract.eligibility == ELIGIBILITY_NONE, "contract eligibility is &'none': %s" % contract.id)
		_check(contract.is_provisional, "contract is marked provisional: %s" % contract.id)

		var mentions_dashboard: bool = (
			"dashboard" in contract.title.to_lower()
			and "dashboard" in contract.description.to_lower()
		)
		_check(mentions_dashboard, "contract asks for a dashboard in title and description: %s" % contract.id)

		if contract.is_intro:
			intro_contracts.append(contract)
			_check(path == INTRO_PATH, "intro contract lives at %s (got %s)" % [INTRO_PATH, path])
			_check(contract.work_units == INTRO_WORK_UNITS, "intro work_units == %d" % INTRO_WORK_UNITS)
			_check(contract.base_price == INTRO_BASE_PRICE, "intro base_price == %d" % INTRO_BASE_PRICE)
			_check(contract.deadline_days == INTRO_DEADLINE_DAYS, "intro deadline_days == %d" % INTRO_DEADLINE_DAYS)
			_check(contract.difficulty == INTRO_DIFFICULTY, "intro difficulty == %d" % INTRO_DIFFICULTY)
			_check(
				INITIAL_DEBT_BALANCE + contract.base_price == EXPECTED_POST_INTRO_BALANCE,
				"delivering intro with balance %d yields %d"
					% [INITIAL_DEBT_BALANCE, EXPECTED_POST_INTRO_BALANCE]
			)
		else:
			freelancer_contracts.append(contract)
			_check(path != INTRO_PATH, "non-intro contract is not at intro_contract.tres: %s" % contract.id)
			_check(
				contract.work_units >= FREELANCER_WORK_MIN and contract.work_units <= FREELANCER_WORK_MAX,
				"freelancer work_units (%d) in %d..%d: %s"
					% [contract.work_units, FREELANCER_WORK_MIN, FREELANCER_WORK_MAX, contract.id]
			)
			var expected_price: int = contract.work_units * FREELANCER_PRICE_PER_UNIT
			_check(
				contract.base_price == expected_price,
				"freelancer base_price (%d) == work_units * %d (%d): %s"
					% [contract.base_price, FREELANCER_PRICE_PER_UNIT, expected_price, contract.id]
			)
			_check(
				contract.deadline_days >= FREELANCER_DEADLINE_MIN
					and contract.deadline_days <= FREELANCER_DEADLINE_MAX,
				"freelancer deadline_days (%d) in %d..%d: %s"
					% [contract.deadline_days, FREELANCER_DEADLINE_MIN, FREELANCER_DEADLINE_MAX, contract.id]
			)

			var prices: Array = freelancer_prices_by_client.get(contract.client_id, [])
			prices.append(contract.base_price)
			freelancer_prices_by_client[contract.client_id] = prices

	_check(
		intro_contracts.size() == EXPECTED_INTRO_COUNT,
		"expected %d intro contract, found %d" % [EXPECTED_INTRO_COUNT, intro_contracts.size()]
	)
	_check(
		freelancer_contracts.size() == EXPECTED_FREELANCER_CONTRACT_COUNT,
		"expected %d freelancer contracts, found %d"
			% [EXPECTED_FREELANCER_CONTRACT_COUNT, freelancer_contracts.size()]
	)

	var has_recurring_client_with_higher_second_price: bool = false
	for client_id: StringName in freelancer_prices_by_client.keys():
		var prices: Array = freelancer_prices_by_client[client_id]
		if prices.size() >= 2 and int(prices[1]) > int(prices[0]):
			has_recurring_client_with_higher_second_price = true
	_check(
		has_recurring_client_with_higher_second_price,
		"at least one recurring client has 2+ freelancer contracts with a strictly higher second base_price"
	)

	return contracts_by_id


func _validate_client_contract_links(clients_by_id: Dictionary, contracts_by_id: Dictionary) -> void:
	for client_id: StringName in clients_by_id.keys():
		var client: ClientProfileData = clients_by_id[client_id]
		var listed_ids: Dictionary = {}
		var previous_price: int = -1

		for contract_id: StringName in client.contract_ids:
			_check(not listed_ids.has(contract_id), "client %s has no duplicate contract_id %s" % [client_id, contract_id])
			listed_ids[contract_id] = true
			_check(
				contracts_by_id.has(contract_id),
				"client %s contract_id %s exists in contracts" % [client_id, contract_id]
			)
			if not contracts_by_id.has(contract_id):
				continue
			var contract: ContractData = contracts_by_id[contract_id]
			_check(
				contract.client_id == client_id,
				"contract %s client_id matches %s" % [contract_id, client_id]
			)
			if previous_price >= 0:
				_check(
					contract.base_price > previous_price,
					"client %s contract %s price (%d) > previous (%d)"
						% [client_id, contract_id, contract.base_price, previous_price]
				)
			previous_price = contract.base_price

		for contract_id: StringName in contracts_by_id.keys():
			var contract: ContractData = contracts_by_id[contract_id]
			if contract.client_id == client_id:
				_check(
					listed_ids.has(contract_id),
					"client %s lists contract %s in contract_ids" % [client_id, contract_id]
				)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
