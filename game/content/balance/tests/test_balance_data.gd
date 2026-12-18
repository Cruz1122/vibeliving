extends SceneTree
## Headless validation test for balance data resources (#146 / R5-15).
##
## Run with:
##   godot --headless --path . -s res://game/content/balance/tests/test_balance_data.gd

const BALANCE_ROOT: String = "res://game/content/balance"
const CONTRACTS_ROOT: String = "res://game/content/contracts"
const CONTRACT_RULES_PATH: String = "res://game/content/balance/contract_rules.tres"
const WELLBEING_RATES_PATH: String = "res://game/content/balance/wellbeing_rates.tres"
const VIBECODING_CONFIG_PATH: String = "res://game/content/balance/vibecoding_config.tres"
const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0


func _initialize() -> void:
	var all_paths: Array[String] = _collect_tres_paths(BALANCE_ROOT)
	_check(not all_paths.is_empty(), "balance directory contains .tres resources")

	var tools: Array[ToolTierData] = []
	var computers: Array[ComputerTierData] = []
	var shop_items: Array[ShopItemData] = []
	var employees: Array[EmployeeArchetypeData] = []
	var vibecoding_config: VibecodingConfigData = null
	var contract_rules: ContractRulesData = null
	var wellbeing_rates: WellbeingRatesData = null

	for res_path: String in all_paths:
		var loaded: Resource = ResourceLoader.load(res_path)
		_check(loaded != null, "resource loads cleanly: %s" % res_path)
		if loaded == null:
			continue

		if res_path.begins_with(BALANCE_ROOT + "/tools/"):
			_check(loaded is ToolTierData, "tools resource is ToolTierData: %s" % res_path)
			if loaded is ToolTierData:
				tools.append(loaded as ToolTierData)
		elif res_path.begins_with(BALANCE_ROOT + "/computers/"):
			_check(loaded is ComputerTierData, "computers resource is ComputerTierData: %s" % res_path)
			if loaded is ComputerTierData:
				computers.append(loaded as ComputerTierData)
		elif res_path.begins_with(BALANCE_ROOT + "/shop/"):
			_check(loaded is ShopItemData, "shop resource is ShopItemData: %s" % res_path)
			if loaded is ShopItemData:
				shop_items.append(loaded as ShopItemData)
		elif res_path.begins_with(BALANCE_ROOT + "/employees/"):
			_check(loaded is EmployeeArchetypeData, "employees resource is EmployeeArchetypeData: %s" % res_path)
			if loaded is EmployeeArchetypeData:
				employees.append(loaded as EmployeeArchetypeData)
		elif res_path == CONTRACT_RULES_PATH:
			_check(loaded is ContractRulesData, "contract rules are ContractRulesData")
			if loaded is ContractRulesData:
				contract_rules = loaded as ContractRulesData
		elif res_path == WELLBEING_RATES_PATH:
			_check(loaded is WellbeingRatesData, "wellbeing rates are WellbeingRatesData")
			if loaded is WellbeingRatesData:
				wellbeing_rates = loaded as WellbeingRatesData
		elif res_path == VIBECODING_CONFIG_PATH:
			_check(loaded is VibecodingConfigData, "vibecoding config is VibecodingConfigData")
			if loaded is VibecodingConfigData:
				vibecoding_config = loaded as VibecodingConfigData
		elif res_path.begins_with(BALANCE_ROOT + "/leisure/"):
			continue  # Validated by game/content/balance/leisure/tests/test_leisure_consumption_data.gd (#191)
		else:
			_check(false, "unexpected balance resource location: %s" % res_path)

	_test_tools(tools)
	_test_computers(computers)
	_test_shop_items(shop_items, computers)
	_test_employees(employees)
	_test_contract_expected_quality()
	_test_vibecoding_config(vibecoding_config)
	_test_contract_rules(contract_rules)
	_test_wellbeing_rates(wellbeing_rates)

	if _failures == 0:
		print("PASS test_balance_data (%d resources validated)" % all_paths.size())
	else:
		printerr("FAIL test_balance_data: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _collect_tres_paths(dir_path: String) -> Array[String]:
	var collected: Array[String] = []
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		_check(false, "cannot open directory: %s" % dir_path)
		return collected

	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		if not entry.begins_with("."):
			var full_path: String = dir_path + "/" + entry
			if dir.current_is_dir():
				collected.append_array(_collect_tres_paths(full_path))
			elif entry.ends_with(".tres"):
				collected.append(full_path)
		entry = dir.get_next()
	dir.list_dir_end()
	collected.sort()
	return collected


func _test_tools(tools: Array[ToolTierData]) -> void:
	_check(tools.size() == 5, "expected 5 tool tiers (contingency + 4 GDD tiers), got %d" % tools.size())
	var seen_ids: Dictionary = {}
	var by_tier: Dictionary = {}

	for tool_data: ToolTierData in tools:
		_check(tool_data.id != &"", "tool id is non-empty")
		_check(not seen_ids.has(tool_data.id), "tool id is unique: %s" % tool_data.id)
		seen_ids[tool_data.id] = true
		_check(not tool_data.display_name.strip_edges().is_empty(), "tool display_name is non-empty: %s" % tool_data.id)
		_check(
			tool_data.work_factor >= ToolTierData.MIN_WORK_FACTOR
			and tool_data.work_factor <= ToolTierData.MAX_WORK_FACTOR,
			"tool work_factor is positive and bounded (VIB-016): %s" % tool_data.id
		)
		_check(ToolTierData.VALID_STAGES.has(tool_data.min_stage), "tool min_stage is valid: %s" % tool_data.id)
		_check(not by_tier.has(tool_data.tier), "tool tier number is unique: %d" % tool_data.tier)
		by_tier[tool_data.tier] = tool_data

	_check(by_tier.has(0), "contingency tool tier 0 exists")
	if by_tier.has(0):
		var contingency: ToolTierData = by_tier[0]
		_check(contingency.is_contingency, "tier 0 is marked is_contingency")
		_check(contingency.price_per_5_days == 0, "contingency price is 0")
		_check(is_equal_approx(contingency.work_factor, 0.5), "contingency work_factor is 0.5")
		_check(contingency.min_stage == &"always", "contingency min_stage is always")

	var expected_prices: Array[int] = [80, 150, 300, 1000]
	var expected_factors: Array[float] = [1.0, 1.5, 2.5, 5.0]
	var expected_stages: Array[StringName] = [&"freelancer", &"freelancer", &"startup", &"enterprise"]
	var expected_names: Array[String] = [
		"Optical Studio con Copassanger",
		"OpenVibe desde la terminal",
		"Vibex",
		"Pointer con Clawd",
	]
	var actual_prices: Array[int] = []

	for idx: int in range(4):
		var tier_num: int = idx + 1
		_check(by_tier.has(tier_num), "paid tool tier %d exists" % tier_num)
		if not by_tier.has(tier_num):
			continue
		var paid_tool: ToolTierData = by_tier[tier_num]
		actual_prices.append(paid_tool.price_per_5_days)
		_check(not paid_tool.is_contingency, "tier %d is not contingency" % tier_num)
		_check(not paid_tool.is_provisional, "GDD tier %d price is marked non-provisional" % tier_num)
		_check(paid_tool.display_name == expected_names[idx], "tier %d display_name matches GDD" % tier_num)
		_check(is_equal_approx(paid_tool.work_factor, expected_factors[idx]), "tier %d work_factor matches baseline" % tier_num)
		_check(paid_tool.min_stage == expected_stages[idx], "tier %d min_stage matches OQ-20" % tier_num)

	_check(actual_prices == expected_prices, "exact GDD tool prices are [80, 150, 300, 1000], got %s" % str(actual_prices))

	# VIB-019: each higher tier has an equal or wider zone than the one below.
	var previous_zone := 0.0
	for tier_num: int in range(0, 5):
		if not by_tier.has(tier_num):
			continue
		var zone_factor: float = (by_tier[tier_num] as ToolTierData).zone_factor
		_check(zone_factor >= ToolTierData.MIN_ZONE_FACTOR and zone_factor <= ToolTierData.MAX_ZONE_FACTOR, "tool zone_factor is bounded: tier %d" % tier_num)
		_check(zone_factor >= previous_zone, "tool zone_factor is monotonic (VIB-019): tier %d" % tier_num)
		previous_zone = zone_factor
	_check(is_equal_approx((by_tier[1] as ToolTierData).zone_factor, 1.0), "tier I keeps the base zone")
	_check((by_tier[4] as ToolTierData).zone_factor > (by_tier[1] as ToolTierData).zone_factor, "tier IV has a wider zone than tier I")


func _test_computers(computers: Array[ComputerTierData]) -> void:
	_check(computers.size() == 4, "expected 4 computer tiers, got %d" % computers.size())
	var seen_ids: Dictionary = {}
	var by_tier: Dictionary = {}

	for comp: ComputerTierData in computers:
		_check(comp.id != &"", "computer id is non-empty")
		_check(not seen_ids.has(comp.id), "computer id is unique: %s" % comp.id)
		seen_ids[comp.id] = true
		_check(not comp.display_name.strip_edges().is_empty(), "computer display_name is non-empty: %s" % comp.id)
		_check(comp.price > 0, "computer price > 0: %s" % comp.id)
		_check(
			comp.equipment_factor >= ComputerTierData.MIN_EQUIPMENT_FACTOR
			and comp.equipment_factor <= ComputerTierData.MAX_EQUIPMENT_FACTOR,
			"computer equipment_factor is positive and bounded (VIB-016): %s" % comp.id
		)
		_check(ComputerTierData.VALID_STAGES.has(comp.min_stage), "computer min_stage is valid: %s" % comp.id)
		_check(comp.shop_id == &"ntronix", "computer is sold at ntronix: %s" % comp.id)
		_check(is_equal_approx(comp.resell_ratio, 0.5), "computer resell_ratio is 0.5: %s" % comp.id)
		_check(not by_tier.has(comp.tier), "computer tier number is unique: %d" % comp.tier)
		by_tier[comp.tier] = comp

	var expected_prices: Array[int] = [300, 900, 3000, 9000]
	var expected_factors: Array[float] = [1.0, 1.25, 1.5, 2.0]
	var expected_stages: Array[StringName] = [&"freelancer", &"freelancer", &"startup", &"enterprise"]
	var expected_names: Array[String] = [
		"Portátil básico",
		"Computador de escritorio",
		"Estación de trabajo",
		"Torre de alto rendimiento",
	]

	for idx: int in range(4):
		var tier_num: int = idx + 1
		_check(by_tier.has(tier_num), "computer tier %d exists" % tier_num)
		if not by_tier.has(tier_num):
			continue
		var comp: ComputerTierData = by_tier[tier_num]
		_check(comp.display_name == expected_names[idx], "computer tier %d display_name matches baseline" % tier_num)
		_check(comp.price == expected_prices[idx], "computer tier %d price matches baseline" % tier_num)
		_check(is_equal_approx(comp.equipment_factor, expected_factors[idx]), "computer tier %d equipment_factor matches baseline" % tier_num)
		_check(comp.min_stage == expected_stages[idx], "computer tier %d min_stage matches OQ-43" % tier_num)


func _test_shop_items(shop_items: Array[ShopItemData], computers: Array[ComputerTierData]) -> void:
	_check(shop_items.size() >= 18, "shop catalog contains all baseline items, got %d" % shop_items.size())
	var by_id: Dictionary = {}
	var d2_count: int = 0
	var ntronix_stages: Dictionary = {}
	var decoration_count: int = 0

	for item: ShopItemData in shop_items:
		_check(item.id != &"", "shop item id is non-empty")
		_check(not by_id.has(item.id), "shop item id is unique: %s" % item.id)
		by_id[item.id] = item
		_check(not item.display_name.strip_edges().is_empty(), "shop item display_name is non-empty: %s" % item.id)
		_check(ShopItemData.VALID_SHOPS.has(item.shop_id), "shop item shop_id is valid: %s" % item.id)
		_check(item.category != &"", "shop item category is non-empty: %s" % item.id)
		_check(item.price > 0, "shop item price > 0: %s" % item.id)
		_check(item.min_stage != &"", "shop item min_stage is non-empty: %s" % item.id)
		_check(ShopItemData.VALID_STAGES.has(item.min_stage), "shop item min_stage is valid: %s" % item.id)
		_check(not item.description.strip_edges().is_empty(), "shop item description is non-empty: %s" % item.id)

		if item.category == &"consumable":
			_check(not item.resellable, "consumable is non-resellable: %s" % item.id)
			_check(is_equal_approx(item.resell_ratio, 0.0), "consumable resell_ratio is 0.0: %s" % item.id)
		else:
			_check(item.resellable, "non-consumable asset is resellable: %s" % item.id)
			_check(is_equal_approx(item.resell_ratio, 0.5), "resellable asset resell_ratio is 0.5: %s" % item.id)

		if item.shop_id == &"d2":
			d2_count += 1
		elif item.shop_id == &"ntronix":
			ntronix_stages[item.min_stage] = int(ntronix_stages.get(item.min_stage, 0)) + 1

		if item.category == &"decoration":
			decoration_count += 1
			_check(item.price >= 30 and item.price <= 200, "decoration price within 30..200: %s" % item.id)

	_check(d2_count == 2, "D2 catalog has 2 consumables (papas and speedmin), got %d" % d2_count)
	_check(not by_id.has(&"human"), "retired Human consumable is absent from D2 shop catalog")
	_check(ntronix_stages.get(&"freelancer", 0) > 0, "Ntronix has freelancer items")
	_check(ntronix_stages.get(&"startup", 0) > 0, "Ntronix unlocks additional items at startup (WLD-014/WLD-018)")
	_check(ntronix_stages.get(&"enterprise", 0) > 0, "Ntronix unlocks additional items at enterprise (WLD-014/WLD-018)")
	_check(decoration_count >= 3, "at least 3 decoration items exist within 30..200")

	var expected_prices: Dictionary = {
		&"papas": 35,
		&"speedmin": 70,
		&"escritorio": 120,
		&"silla": 40,
		&"mesa_reuniones": 300,
		&"ducha": 500,
		&"wastestation": 1200,
		&"celular_nivel_2": 800,
		&"celular_nivel_3": 4000,
		&"vaper_nivel_1": 100,
		&"vaper_nivel_2": 400,
		&"vaper_nivel_3": 1500,
	}
	for item_id: StringName in expected_prices:
		_check(by_id.has(item_id), "baseline shop item exists: %s" % item_id)
		if by_id.has(item_id):
			var item: ShopItemData = by_id[item_id]
			_check(item.price == expected_prices[item_id], "baseline price matches for %s" % item_id)

	for comp: ComputerTierData in computers:
		_check(by_id.has(comp.id), "computer has matching Ntronix shop entry: %s" % comp.id)
		if by_id.has(comp.id):
			var shop_comp: ShopItemData = by_id[comp.id]
			_check(shop_comp.shop_id == comp.shop_id, "computer shop_id matches shop entry: %s" % comp.id)
			_check(shop_comp.price == comp.price, "computer price matches shop entry: %s" % comp.id)
			_check(shop_comp.min_stage == comp.min_stage, "computer min_stage matches shop entry: %s" % comp.id)


func _test_employees(employees: Array[EmployeeArchetypeData]) -> void:
	_check(employees.size() == 4, "expected 4 employee archetypes, got %d" % employees.size())
	var by_id: Dictionary = {}

	for emp: EmployeeArchetypeData in employees:
		_check(emp.id != &"", "employee id is non-empty")
		_check(not by_id.has(emp.id), "employee id is unique: %s" % emp.id)
		by_id[emp.id] = emp
		_check(not emp.display_name.strip_edges().is_empty(), "employee display_name is non-empty: %s" % emp.id)
		_check(EmployeeArchetypeData.VALID_LEVELS.has(emp.level), "employee level is valid: %s" % emp.id)
		_check(emp.work_units_per_hour > 0.0, "employee work_units_per_hour > 0: %s" % emp.id)
		_check(emp.productivity > 0.0 and emp.productivity <= 1.0, "employee productivity in (0, 1]: %s" % emp.id)
		_check(emp.discipline > 0.0 and emp.discipline <= 1.0, "employee discipline in (0, 1]: %s" % emp.id)
		_check(
			emp.scrolltok_dependency >= 0.0 and emp.scrolltok_dependency <= 1.0,
			"employee scrolltok_dependency in [0, 1]: %s" % emp.id
		)
		_check(emp.daily_salary > 0, "employee daily_salary > 0: %s" % emp.id)
		_check(not emp.description.strip_edges().is_empty(), "employee description is non-empty: %s" % emp.id)

	var expected_archetypes: Dictionary = {
		&"junior_entusiasta": [&"junior", 150, 4.0],
		&"senior_agotado": [&"senior", 550, 9.0],
		&"experto_parecer_productivo": [&"intermediate", 300, 6.0],
		&"coordinador_reuniones": [&"intermediate", 300, 6.0],
	}
	for arch_id: StringName in expected_archetypes:
		_check(by_id.has(arch_id), "required employee archetype exists: %s" % arch_id)
		if by_id.has(arch_id):
			var emp: EmployeeArchetypeData = by_id[arch_id]
			var spec: Array = expected_archetypes[arch_id]
			_check(emp.level == spec[0], "%s level matches baseline" % arch_id)
			_check(emp.daily_salary == spec[1], "%s daily_salary matches baseline" % arch_id)
			_check(is_equal_approx(emp.work_units_per_hour, spec[2]), "%s work_units_per_hour matches baseline" % arch_id)

	if by_id.has(&"experto_parecer_productivo") and by_id.has(&"junior_entusiasta") and by_id.has(&"coordinador_reuniones"):
		var expert: EmployeeArchetypeData = by_id[&"experto_parecer_productivo"]
		var junior: EmployeeArchetypeData = by_id[&"junior_entusiasta"]
		var coord: EmployeeArchetypeData = by_id[&"coordinador_reuniones"]
		_check(expert.discipline < junior.discipline, "experto_parecer_productivo has lower discipline than junior")
		_check(expert.discipline < coord.discipline, "experto_parecer_productivo has lower discipline than coordinator")
		_check(expert.scrolltok_dependency > junior.scrolltok_dependency, "experto_parecer_productivo has higher scrolltok_dependency")
		_check(expert.scrolltok_dependency > coord.scrolltok_dependency, "experto_parecer_productivo has higher scrolltok_dependency than coordinator")


## CON-001: every catalog contract states the quality its client expects, inside
## [0, 100], and a harder contract never expects less than an easier one.
func _test_contract_expected_quality() -> void:
	var by_difficulty: Dictionary = {}
	var checked: int = 0
	for res_path: String in _collect_tres_paths(CONTRACTS_ROOT):
		var loaded: Resource = ResourceLoader.load(res_path)
		if not loaded is ContractData:
			continue
		var contract: ContractData = loaded
		checked += 1
		_check(contract.expected_quality >= 0.0 and contract.expected_quality <= 100.0,
			"contract expected_quality is within [0, 100]: %s" % contract.id)
		if not contract.is_intro:
			var seen: Array = by_difficulty.get(contract.difficulty, [])
			seen.append(contract.expected_quality)
			by_difficulty[contract.difficulty] = seen
	_check(checked > 0, "the contract catalog has resources to validate")
	var previous_max: float = 0.0
	var difficulties: Array = by_difficulty.keys()
	difficulties.sort()
	for difficulty: int in difficulties:
		var values: Array = by_difficulty[difficulty]
		_check(values.min() >= previous_max,
			"expected_quality does not drop as difficulty rises (difficulty %d)" % difficulty)
		previous_max = float(values.max())


## ECO-018 / T-539: the vibecoding tunables are data. game/app/session/tests/test_vibecoding_config.gd
## checks that SessionContent hands them to the session with no literal left in code.
func _test_vibecoding_config(config: VibecodingConfigData) -> void:
	_check(config != null, "vibecoding_config.tres exists in content/balance")
	if config == null:
		return
	var expected: Dictionary = {
		"zone_ratio": 0.20, "min_zone_ratio": 0.12, "base_crossing_seconds": 2.0,
		"speed_factor": 0.88, "min_crossing_seconds": 0.9, "zone_shrink_factor": 0.95,
		"hit_work_units": 1.0, "zone_jump_distance": 0.25, "miss_quality_delta": -0.5,
		"miss_stress_delta": 0.02,
	}
	for key: String in expected:
		_check(is_equal_approx(float(config.get(key)), float(expected[key])),
			"vibecoding config %s keeps the shipped value %s" % [key, expected[key]])
	_check(config.min_zone_ratio <= config.zone_ratio, "the zone floor is below the starting zone")
	_check(config.min_crossing_seconds <= config.base_crossing_seconds, "the sweep floor is below the starting sweep")


## ECO-018 / T-540: the shipped .tres equal the values the code used before the move.
func _test_contract_rules(rules: ContractRulesData) -> void:
	_check(rules != null, "contract_rules.tres exists in content/balance")
	if rules == null:
		return
	_check_fields(rules, {
		"starting_quality": 100.0, "default_quality_expected": 80.0, "quality_tolerance": 25.0,
		"late_payout_ratio": 0.6, "poor_quality_payout_ratio": 0.5, "graded_payout_floor_ratio": 0.7,
		"default_client_esteem": 50.0, "esteem_reward": 8.0, "esteem_minor_penalty": -3.0,
		"esteem_major_penalty": -10.0, "esteem_late_penalty": -8.0, "esteem_cancel_penalty": -12.0,
		"esteem_recovery_fail_penalty": -15.0, "esteem_decline_delta": 0.0,
	}, "contract rules")
	_check(rules.graded_payout_floor_ratio >= rules.poor_quality_payout_ratio, "the graded floor is not below the poor ratio")


func _test_wellbeing_rates(rates: WellbeingRatesData) -> void:
	_check(rates != null, "wellbeing_rates.tres exists in content/balance")
	if rates == null:
		return
	_check_fields(rates, {
		"start_dopamine": 50.0, "start_sleep": 0.0, "start_stress": 20.0, "start_rumination": 0.0,
		"dopamine_awake_hour": -3.0, "dopamine_working_hour": -5.0, "sleep_awake_hour": 4.0,
		"rumination_awake_hour": 3.0, "rumination_vibecoding_hour": 6.0, "stress_late_project_hour": 3.0,
		"stress_leisure_hour": -4.0, "sleep_hour_loss": -10.0, "stress_sleep_drop": -30.0,
		"shower_stress_delta": -5.0, "psychosis_sleep_threshold": 90.0, "psychosis_stress_threshold": 90.0,
		"buff_duration_seconds": 30.0,
	}, "wellbeing rates")


func _check_fields(resource: Resource, expected: Dictionary, label: String) -> void:
	for key: String in expected:
		_check(is_equal_approx(float(resource.get(key)), float(expected[key])),
			"%s %s keeps the shipped value %s, got %s" % [label, key, expected[key], resource.get(key)])


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
