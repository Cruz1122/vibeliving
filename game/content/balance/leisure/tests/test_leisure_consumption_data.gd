extends SceneTree
## Headless validation test for leisure & consumption data resources (#191 / R5-20).
##
## Run with:
##   godot --headless --path . -s res://game/content/balance/leisure/tests/test_leisure_consumption_data.gd

const LEISURE_ROOT: String = "res://game/content/balance/leisure"
const SHOP_ROOT: String = "res://game/content/balance/shop"
const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

## Forbidden terms for WEL-019 (zero health advice / medical claims / consumption encouragement)
## and NAR-024 (zero real-world brands).
const FORBIDDEN_WEL019_TERMS: PackedStringArray = [
	"saludable",
	"beneficio médico",
	"beneficio medico",
	"terapéutico",
	"terapeutico",
	"curar",
	"medicina",
	"vitamina",
	"nutritivo",
	"dieta",
	"debes fumar",
	"debes vapear",
	"prueba el vaper",
	"recomiendo fumar",
	"recomiendo vapear",
	"fuma para",
	"vapea para",
	"toma speedmin para",
	"te quita el estrés",
	"te quita el estres",
	"sana el estrés",
	"sana el estres",
	"clínico",
	"clinico",
	"terapia",
]

const FORBIDDEN_REAL_BRANDS: PackedStringArray = [
	"nvidia",
	"apple",
	"iphone",
	"samsung",
	"spotify",
	"tiktok",
	"linkedin",
	"red bull",
	"monster",
	"alkosto",
	"ktronix",
	"playstation",
	"xbox",
	"nintendo",
]

var _failures: int = 0


func _initialize() -> void:
	var all_paths: Array[String] = _collect_tres_paths(LEISURE_ROOT)
	_check(not all_paths.is_empty(), "leisure directory contains .tres resources")

	var phones: Array[PhoneTierData] = []
	var vapers: Array[VaperTierData] = []
	var consumables: Array[ConsumableEffectData] = []
	var vendors: Array[VendorDialogueData] = []
	var streak_configs: Array[StreakConfigData] = []

	for res_path: String in all_paths:
		var loaded: Resource = ResourceLoader.load(res_path)
		_check(loaded != null, "resource loads cleanly: %s" % res_path)
		if loaded == null:
			continue

		if res_path.begins_with(LEISURE_ROOT + "/phones/"):
			_check(loaded is PhoneTierData, "phones resource is PhoneTierData: %s" % res_path)
			if loaded is PhoneTierData:
				phones.append(loaded as PhoneTierData)
		elif res_path.begins_with(LEISURE_ROOT + "/vapers/"):
			_check(loaded is VaperTierData, "vapers resource is VaperTierData: %s" % res_path)
			if loaded is VaperTierData:
				vapers.append(loaded as VaperTierData)
		elif res_path.begins_with(LEISURE_ROOT + "/consumables/"):
			_check(loaded is ConsumableEffectData, "consumables resource is ConsumableEffectData: %s" % res_path)
			if loaded is ConsumableEffectData:
				consumables.append(loaded as ConsumableEffectData)
		elif res_path.begins_with(LEISURE_ROOT + "/vendors/"):
			_check(loaded is VendorDialogueData, "vendors resource is VendorDialogueData: %s" % res_path)
			if loaded is VendorDialogueData:
				vendors.append(loaded as VendorDialogueData)
		elif res_path == LEISURE_ROOT + "/streak_config.tres":
			_check(loaded is StreakConfigData, "streak_config.tres is StreakConfigData")
			if loaded is StreakConfigData:
				streak_configs.append(loaded as StreakConfigData)
		else:
			_check(false, "unexpected leisure resource location: %s" % res_path)

	var shop_by_id: Dictionary = _load_shop_catalog()

	_test_phones(phones, shop_by_id)
	_test_vapers(vapers, shop_by_id)
	_test_consumables(consumables, shop_by_id)
	_test_streak_config(streak_configs)
	_test_vendors(vendors)

	if _failures == 0:
		print("PASS test_leisure_consumption_data (%d resources validated)" % all_paths.size())
	else:
		printerr("FAIL test_leisure_consumption_data: %d failure(s)" % _failures)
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


func _load_shop_catalog() -> Dictionary:
	var by_id: Dictionary = {}
	var shop_paths: Array[String] = _collect_tres_paths(SHOP_ROOT)
	_check(not shop_paths.is_empty(), "shop catalog from #146 is available for price cross-checks")
	for shop_path: String in shop_paths:
		var loaded: Resource = ResourceLoader.load(shop_path)
		if loaded is ShopItemData:
			var item: ShopItemData = loaded as ShopItemData
			by_id[item.id] = item
	return by_id


func _test_phones(phones: Array[PhoneTierData], shop_by_id: Dictionary) -> void:
	_check(phones.size() == 3, "expected 3 phone levels, got %d" % phones.size())
	var seen_ids: Dictionary = {}
	var by_level: Dictionary = {}

	for phone: PhoneTierData in phones:
		_check(phone.id != &"", "phone id is non-empty")
		_check(not seen_ids.has(phone.id), "phone id is unique: %s" % phone.id)
		seen_ids[phone.id] = true
		_check(not phone.display_name.strip_edges().is_empty(), "phone display_name is non-empty: %s" % phone.id)
		_check(
			phone.dopamine_factor >= PhoneTierData.MIN_DOPAMINE_FACTOR
			and phone.dopamine_factor <= PhoneTierData.MAX_DOPAMINE_FACTOR,
			"phone dopamine_factor is positive and bounded: %s" % phone.id
		)
		_check(PhoneTierData.VALID_STAGES.has(phone.min_stage), "phone min_stage is valid: %s" % phone.id)
		_check(not by_level.has(phone.level), "phone level is unique: %d" % phone.level)
		by_level[phone.level] = phone

	var expected_prices: Array[int] = [0, 800, 4000]
	var expected_factors: Array[float] = [1.0, 1.5, 2.0]
	var expected_shop_ids: Array[StringName] = [&"", &"celular_nivel_2", &"celular_nivel_3"]
	var expected_appearances: Array[String] = ["phone_tier1", "phone_tier2", "phone_tier3"]
	var actual_prices: Array[int] = []
	var actual_factors: Array[float] = []

	for idx: int in range(3):
		var lvl: int = idx + 1
		_check(by_level.has(lvl), "phone level %d exists" % lvl)
		if not by_level.has(lvl):
			continue
		var phone: PhoneTierData = by_level[lvl]
		actual_prices.append(phone.price)
		actual_factors.append(phone.dopamine_factor)
		_check(is_equal_approx(phone.dopamine_factor, expected_factors[idx]), "phone level %d dopamine_factor matches OQ-31" % lvl)
		_check(phone.shop_item_id == expected_shop_ids[idx], "phone level %d shop_item_id matches catalog" % lvl)
		_check(phone.unlocked_features.has(expected_appearances[idx]), "phone level %d unlocks appearance %s" % [lvl, expected_appearances[idx]])

		if lvl >= 2:
			_check(not phone.unlocked_features.is_empty(), "phone level %d defines non-empty unlocked_features (APP-011)" % lvl)
			_check(shop_by_id.has(phone.shop_item_id), "phone level %d exists in #146 shop catalog: %s" % [lvl, phone.shop_item_id])
			if shop_by_id.has(phone.shop_item_id):
				var shop_item: ShopItemData = shop_by_id[phone.shop_item_id]
				_check(phone.price == shop_item.price, "phone level %d price matches #146 shop item" % lvl)
				_check(phone.min_stage == shop_item.min_stage, "phone level %d min_stage matches #146 shop item" % lvl)

		for feature: String in phone.unlocked_features:
			_check(not feature.strip_edges().is_empty(), "phone level %d unlocked_feature entry is non-empty" % lvl)
			_check(not feature.to_lower().contains("linkedout"), "phone upgrade never unlocks LinkedOut opportunities (APP-012)")

	_check(actual_prices == expected_prices, "phone prices are [0, 800, 4000], got %s" % str(actual_prices))
	_check(actual_factors.size() == 3, "collected all 3 phone dopamine factors")


func _test_vapers(vapers: Array[VaperTierData], shop_by_id: Dictionary) -> void:
	_check(vapers.size() == 3, "expected 3 vaper levels, got %d" % vapers.size())
	var seen_ids: Dictionary = {}
	var by_level: Dictionary = {}

	for vaper: VaperTierData in vapers:
		_check(vaper.id != &"", "vaper id is non-empty")
		_check(not seen_ids.has(vaper.id), "vaper id is unique: %s" % vaper.id)
		seen_ids[vaper.id] = true
		_check(not vaper.display_name.strip_edges().is_empty(), "vaper display_name is non-empty: %s" % vaper.id)
		_check(vaper.price > 0, "vaper price > 0: %s" % vaper.id)
		_check(VaperTierData.VALID_STAGES.has(vaper.min_stage), "vaper min_stage is valid: %s" % vaper.id)
		_check(vaper.effect_duration_game_minutes > 0.0, "vaper has positive effect duration: %s" % vaper.id)
		_check(vaper.dopamine_delta > 0.0, "vaper raises dopamine (WEL-016): %s" % vaper.id)
		_check(vaper.stress_delta < 0.0, "vaper lowers stress (19_state_modifiers.md): %s" % vaper.id)
		_check(is_zero_approx(vaper.rumination_delta), "vaper leaves rumination unchanged (WEL-016): %s" % vaper.id)
		_check(not by_level.has(vaper.level), "vaper level is unique: %d" % vaper.level)
		by_level[vaper.level] = vaper

	var expected_prices: Array[int] = [100, 400, 1500]
	var expected_dopamine: Array[float] = [15.0, 25.0, 40.0]
	var expected_stress: Array[float] = [-3.0, -5.0, -8.0]
	var expected_shop_ids: Array[StringName] = [&"vaper_nivel_1", &"vaper_nivel_2", &"vaper_nivel_3"]
	var actual_prices: Array[int] = []
	var prev_dopamine: float = 0.0

	for idx: int in range(3):
		var lvl: int = idx + 1
		_check(by_level.has(lvl), "vaper level %d exists" % lvl)
		if not by_level.has(lvl):
			continue
		var vaper: VaperTierData = by_level[lvl]
		actual_prices.append(vaper.price)
		_check(is_equal_approx(vaper.dopamine_delta, expected_dopamine[idx]), "vaper level %d dopamine_delta matches OQ-31" % lvl)
		_check(vaper.dopamine_delta > prev_dopamine, "vaper level %d scales dopamine strictly above previous level" % lvl)
		prev_dopamine = vaper.dopamine_delta
		_check(is_equal_approx(vaper.stress_delta, expected_stress[idx]), "vaper level %d stress_delta matches 19_state_modifiers.md" % lvl)
		_check(vaper.shop_item_id == expected_shop_ids[idx], "vaper level %d shop_item_id matches catalog" % lvl)
		_check(shop_by_id.has(vaper.shop_item_id), "vaper level %d exists in #146 shop catalog: %s" % [lvl, vaper.shop_item_id])
		if shop_by_id.has(vaper.shop_item_id):
			var shop_item: ShopItemData = shop_by_id[vaper.shop_item_id]
			_check(vaper.price == shop_item.price, "vaper level %d price matches #146 shop item" % lvl)
			_check(vaper.min_stage == shop_item.min_stage, "vaper level %d min_stage matches #146 shop item" % lvl)

	_check(actual_prices == expected_prices, "vaper prices are [100, 400, 1500], got %s" % str(actual_prices))


func _test_consumables(consumables: Array[ConsumableEffectData], shop_by_id: Dictionary) -> void:
	_check(consumables.size() == 2, "expected 2 consumables (papas and speedmin), got %d" % consumables.size())
	var by_shop_id: Dictionary = {}
	var seen_ids: Dictionary = {}

	for item: ConsumableEffectData in consumables:
		_check(item.id != &"", "consumable id is non-empty")
		_check(not seen_ids.has(item.id), "consumable id is unique: %s" % item.id)
		seen_ids[item.id] = true
		_check(item.shop_item_id != &"", "consumable shop_item_id is non-empty: %s" % item.id)
		_check(not by_shop_id.has(item.shop_item_id), "consumable shop_item_id is unique: %s" % item.shop_item_id)
		by_shop_id[item.shop_item_id] = item
		_check(not item.display_name.strip_edges().is_empty(), "consumable display_name is non-empty: %s" % item.id)
		_check(item.price > 0, "consumable price > 0: %s" % item.id)
		_check(item.duration_game_minutes > 0.0, "consumable defines positive duration_game_minutes: %s" % item.id)
		_check(
			item.work_multiplier >= ConsumableEffectData.MIN_WORK_MULTIPLIER
			and item.work_multiplier <= ConsumableEffectData.MAX_WORK_MULTIPLIER,
			"consumable work_multiplier is positive and bounded: %s" % item.id
		)
		_check(item.work_multiplier > 1.0, "consumable boosts work per hit (OQ-30): %s" % item.id)
		_check(not item.description.strip_edges().is_empty(), "consumable description is non-empty: %s" % item.id)
		_check_text_compliance(item.description, "consumable %s description" % item.id)

	_check(not by_shop_id.has(&"human"), "retired Human consumable is absent from leisure consumables")

	var expected_order: Array[StringName] = [&"papas", &"speedmin"]
	var expected_prices: Array[int] = [15, 40]
	var expected_work_multipliers: Array[float] = [1.25, 1.5]
	var expected_end_stress: Array[float] = [0.0, 10.0]
	var expected_durations: Array[float] = [120.0, 120.0]
	# Instant deltas per use, 19_state_modifiers.md section 1: [dopamine, stress, sleep, rumination].
	var expected_instant: Array = [[30.0, -30.0, 0.0, 0.0], [30.0, -8.0, -35.0, 0.0]]
	var actual_prices: Array[int] = []

	for idx: int in range(expected_order.size()):
		var shop_id: StringName = expected_order[idx]
		_check(by_shop_id.has(shop_id), "consumable exists for D2 item: %s" % shop_id)
		if not by_shop_id.has(shop_id):
			continue
		var consumable: ConsumableEffectData = by_shop_id[shop_id]
		actual_prices.append(consumable.price)
		_check(consumable.price == expected_prices[idx], "consumable %s price matches baseline (%d)" % [shop_id, expected_prices[idx]])
		_check(is_equal_approx(consumable.work_multiplier, expected_work_multipliers[idx]), "consumable %s work_multiplier matches OQ-30" % shop_id)
		_check(is_equal_approx(consumable.end_stress_delta, expected_end_stress[idx]), "consumable %s end_stress_delta matches OQ-30" % shop_id)
		_check(is_equal_approx(consumable.duration_game_minutes, expected_durations[idx]), "consumable %s duration matches OQ-30" % shop_id)
		var instant: Array[float] = [consumable.dopamine_delta, consumable.stress_delta, consumable.sleep_delta, consumable.rumination_delta]
		for bar: int in range(instant.size()):
			_check(is_equal_approx(instant[bar], expected_instant[idx][bar]), "consumable %s instant delta %d matches 19_state_modifiers.md" % [shop_id, bar])
		_check(shop_by_id.has(shop_id), "D2 shop item exists in #146 catalog: %s" % shop_id)
		if shop_by_id.has(shop_id):
			var shop_item: ShopItemData = shop_by_id[shop_id]
			_check(shop_item.shop_id == &"d2", "D2 consumable shop_id is d2: %s" % shop_id)
			_check(consumable.price == shop_item.price, "consumable %s price matches #146 d2_%s.tres" % [shop_id, shop_id])

	_check(actual_prices == expected_prices, "consumable prices are [15, 40], got %s" % str(actual_prices))


func _test_streak_config(streak_configs: Array[StreakConfigData]) -> void:
	_check(streak_configs.size() == 1, "expected exactly 1 streak_config.tres, got %d" % streak_configs.size())
	if streak_configs.is_empty():
		return
	var cfg: StreakConfigData = streak_configs[0]
	_check(cfg.id != &"", "streak config id is non-empty")
	_check(cfg.consecutive_hits_threshold >= 3, "streak consecutive_hits_threshold >= 3 (got %d)" % cfg.consecutive_hits_threshold)
	_check(cfg.dopamine_bonus > 0.0, "streak dopamine_bonus > 0 (got %f)" % cfg.dopamine_bonus)
	_check(cfg.resets_on_miss, "streak resets on miss (VIB-009)")
	_check(not cfg.notes.strip_edges().is_empty(), "streak config notes is non-empty")


func _test_vendors(vendors: Array[VendorDialogueData]) -> void:
	_check(vendors.size() == 2, "expected 2 vendor dialogue files (d2 and ntronix), got %d" % vendors.size())
	var by_shop: Dictionary = {}
	var seen_vendor_ids: Dictionary = {}

	for vendor: VendorDialogueData in vendors:
		_check(vendor.vendor_id != &"", "vendor_id is non-empty")
		_check(not seen_vendor_ids.has(vendor.vendor_id), "vendor_id is unique: %s" % vendor.vendor_id)
		seen_vendor_ids[vendor.vendor_id] = true
		_check(VendorDialogueData.VALID_SHOPS.has(vendor.shop_id), "vendor shop_id is valid: %s" % vendor.vendor_id)
		_check(not by_shop.has(vendor.shop_id), "one dialogue bank per shop: %s" % vendor.shop_id)
		by_shop[vendor.shop_id] = vendor

		_check_dialogue_bank(vendor.greetings, "%s.greetings" % vendor.vendor_id)
		_check_dialogue_bank(vendor.purchase_lines, "%s.purchase_lines" % vendor.vendor_id)
		_check_dialogue_bank(vendor.no_funds_lines, "%s.no_funds_lines" % vendor.vendor_id)
		_check_dialogue_bank(vendor.idle_chatter, "%s.idle_chatter" % vendor.vendor_id)

	_check(by_shop.has(&"d2"), "D2 vendor dialogue exists")
	_check(by_shop.has(&"ntronix"), "Ntronix vendor dialogue exists")
	if by_shop.has(&"d2"):
		var d2_vendor: VendorDialogueData = by_shop[&"d2"]
		for line: String in d2_vendor.greetings:
			_check(not line.to_lower().contains("human"), "D2 vendor greeting does not mention retired Human item")


func _check_dialogue_bank(lines: PackedStringArray, label: String) -> void:
	_check(not lines.is_empty(), "%s is non-empty" % label)
	for idx: int in range(lines.size()):
		var line: String = lines[idx]
		_check(not line.strip_edges().is_empty(), "%s[%d] is non-empty" % [label, idx])
		_check_text_compliance(line, "%s[%d]" % [label, idx])


func _check_text_compliance(text: String, label: String) -> void:
	var lowered: String = text.to_lower()
	for term: String in FORBIDDEN_WEL019_TERMS:
		_check(not lowered.contains(term), "%s violates WEL-019 (matched '%s')" % [label, term])
	for brand: String in FORBIDDEN_REAL_BRANDS:
		_check(not lowered.contains(brand), "%s references real brand '%s' (NAR-024)" % [label, brand])


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
