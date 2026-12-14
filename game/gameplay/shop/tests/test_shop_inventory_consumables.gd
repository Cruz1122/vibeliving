extends SceneTree
## Headless test for consumable use counts (#146, task B).
## One chips packet allows exactly five bites and leaves the inventory only
## after the throw; a Speedmin can holds the sips set in d2_speedmin.tres.
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/shop/tests/test_shop_inventory_consumables.gd

const ShopInventoryScript: GDScript = preload("res://game/gameplay/shop/shop_inventory.gd")
const EconomyStateScript: GDScript = preload("res://game/gameplay/economy/economy_state.gd")

const PAPAS: ShopItemData = preload("res://game/content/balance/shop/d2_papas.tres")
const SPEEDMIN: ShopItemData = preload("res://game/content/balance/shop/d2_speedmin.tres")
const PAPAS_EFFECT: ConsumableEffectData = preload("res://game/content/balance/leisure/consumables/consumable_papas.tres")
const SPEEDMIN_EFFECT: ConsumableEffectData = preload("res://game/content/balance/leisure/consumables/consumable_speedmin.tres")
const TOOL_BY_STAGE: Dictionary[StringName, ToolTierData] = {
	&"freelancer": preload("res://game/content/balance/tools/tool_tier_1_optical_studio.tres"),
	&"startup": preload("res://game/content/balance/tools/tool_tier_2_openvibe.tres"),
	&"enterprise": preload("res://game/content/balance/tools/tool_tier_3_vibex.tres"),
}
## Hits per real second of an aimed player (finding A28-010 model).
const MODEL_HITS_PER_SECOND: float = 0.83
## One real second is two game minutes.
const GAME_MINUTES_PER_REAL_SECOND: float = 2.0
const MIN_PRICE_SHARE: float = 0.2

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0


func _initialize() -> void:
	_test_five_bites_keep_the_packet()
	_test_fifth_bite_empties_the_packet()
	_test_empty_packet_is_discarded_once()
	_test_speedmin_sips_come_from_content()
	_test_one_counter_per_packet()
	_test_non_consumables_are_rejected()
	_test_save_keeps_items_and_uses_left()
	_test_legacy_save_without_uses_refills()
	_test_new_quickbar_starts_empty_and_legacy_load_keeps_defaults()
	_test_one_phone_and_vaper_per_tier()
	_test_consumable_prices_scale_with_the_stage()
	_test_item_without_stage_prices_charges_its_single_price()
	_test_stage_price_is_at_least_a_fifth_of_the_modelled_extra_work()

	if _failures == 0:
		print("PASS test_shop_inventory_consumables")
	else:
		printerr("FAIL test_shop_inventory_consumables: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _test_five_bites_keep_the_packet() -> void:
	var inventory: ShopInventory = _new_inventory(1000)
	_check(inventory.purchase(&"d2", &"papas", &"freelancer") == &"", "papas purchase succeeds")
	_check(inventory.get_remaining_uses(&"papas") == 5, "a new packet starts with five bites")
	for bite in 4:
		_check(inventory.use_consumable(&"papas") == 4 - bite, "bite %d leaves %d" % [bite + 1, 4 - bite])
		_check(inventory.count_owned(&"papas") == 1, "bite %d keeps the packet owned" % [bite + 1])
		_check(not inventory.discard_empty_consumables(), "a packet with bites is not discarded")


func _test_fifth_bite_empties_the_packet() -> void:
	var inventory: ShopInventory = _new_inventory(1000)
	inventory.purchase(&"d2", &"papas", &"freelancer")
	for _bite in 5:
		inventory.use_consumable(&"papas")
	_check(inventory.get_remaining_uses(&"papas") == 0, "the fifth bite leaves zero")
	_check(inventory.count_owned(&"papas") == 1, "the empty packet is still owned before the throw")
	_check(inventory.use_consumable(&"papas") == 0, "a sixth call cannot go below zero")
	_check(inventory.count_owned(&"papas") == 1, "the sixth call does not remove the packet")


func _test_empty_packet_is_discarded_once() -> void:
	var inventory: ShopInventory = _new_inventory(1000)
	inventory.purchase(&"d2", &"papas", &"freelancer")
	for _bite in 5:
		inventory.use_consumable(&"papas")
	_check(inventory.discard_empty_consumables(), "the empty packet is discarded after the throw")
	_check(inventory.count_owned(&"papas") == 0, "the discarded packet leaves the inventory")
	_check(not inventory.discard_empty_consumables(), "a second discard is a no-op")


func _test_speedmin_sips_come_from_content() -> void:
	var inventory: ShopInventory = _new_inventory(1000)
	inventory.purchase(&"d2", &"speedmin", &"freelancer")
	var sips: int = SPEEDMIN.uses_per_unit
	_check(sips > 1, "a can holds more than one sip")
	_check(inventory.max_uses(&"speedmin") == sips, "the sip limit is read from d2_speedmin.tres")
	_check(is_equal_approx(inventory.hold_tick_seconds(&"speedmin"), SPEEDMIN.hold_tick_seconds), "the sip tick is read from d2_speedmin.tres")
	_check(is_zero_approx(inventory.hold_tick_seconds(&"papas")), "papas have no hold tick")
	_check(is_zero_approx(inventory.hold_tick_seconds(&"missing")), "an unknown product has no hold tick")
	_check(inventory.get_remaining_uses(&"speedmin") == sips, "a can starts with every sip")
	for sip: int in range(sips - 1):
		_check(inventory.use_consumable(&"speedmin") == sips - 1 - sip, "sip %d keeps the can" % [sip + 1])
	_check(not inventory.discard_empty_consumables(), "a can with sips left is not discarded")
	_check(inventory.use_consumable(&"speedmin") == 0, "the last sip empties the can")
	_check(inventory.count_owned(&"speedmin") == 1, "the empty can stays owned until the throw")
	_check(inventory.discard_empty_consumables(), "the empty can is discarded")
	_check(inventory.count_owned(&"speedmin") == 0, "the can leaves the inventory once")


func _test_one_counter_per_packet() -> void:
	var inventory: ShopInventory = _new_inventory(1000)
	inventory.purchase(&"d2", &"papas", &"freelancer")
	inventory.purchase(&"d2", &"papas", &"freelancer")
	for _bite in 5:
		inventory.use_consumable(&"papas")
	_check(inventory.count_owned(&"papas") == 2, "both packets are owned")
	_check(inventory.discard_empty_consumables(), "the empty packet is thrown away")
	_check(inventory.count_owned(&"papas") == 1, "the second packet is untouched")
	_check(inventory.get_remaining_uses(&"papas") == 5, "the second packet has its own five bites")


func _test_non_consumables_are_rejected() -> void:
	var inventory: ShopInventory = _new_inventory(1000)
	inventory.purchase(&"ntronix", &"computer_basic_laptop", &"freelancer")
	_check(inventory.use_consumable(&"computer_basic_laptop") == -1, "a computer cannot be consumed")
	_check(inventory.use_consumable(&"missing") == -1, "an unknown product cannot be consumed")
	_check(inventory.count_owned(&"computer_basic_laptop") == 1, "the computer is untouched")


func _test_save_keeps_items_and_uses_left() -> void:
	var inventory: ShopInventory = _new_inventory(1000)
	inventory.purchase(&"d2", &"papas", &"freelancer")
	inventory.purchase(&"d2", &"speedmin", &"freelancer")
	inventory.use_consumable(&"papas")
	inventory.use_consumable(&"papas")
	inventory.use_consumable(&"speedmin")
	var restored: ShopInventory = _new_inventory(1000)
	_check(restored.from_save(inventory.to_save()), "the inventory section loads")
	_check(restored.count_owned(&"papas") == 1, "loading keeps the packet")
	_check(restored.get_remaining_uses(&"papas") == 3, "loading keeps the bites left")
	_check(restored.get_remaining_uses(&"speedmin") == SPEEDMIN.uses_per_unit - 1, "loading keeps the sips left")
	var broken: Dictionary = inventory.to_save()
	broken["uses"] = {1: 99}
	_check(not _new_inventory(1000).from_save(broken), "more uses than the item holds is rejected")


func _test_legacy_save_without_uses_refills() -> void:
	var inventory: ShopInventory = _new_inventory(1000)
	inventory.purchase(&"d2", &"papas", &"freelancer")
	inventory.use_consumable(&"papas")
	var legacy: Dictionary = inventory.to_save()
	legacy.erase("uses")
	var restored: ShopInventory = _new_inventory(1000)
	_check(restored.from_save(legacy), "a save from before uses were stored loads")
	_check(restored.get_remaining_uses(&"papas") == 5, "a legacy packet starts full again")


func _test_new_quickbar_starts_empty_and_legacy_load_keeps_defaults() -> void:
	var inventory: ShopInventory = _new_inventory(0)
	_check(inventory.quick_items() == [&"", &"", &"", &""],
		"a new inventory starts with four empty quick slots")
	var legacy: Dictionary = inventory.to_save()
	legacy.erase("quick_items")
	var restored: ShopInventory = _new_inventory(0)
	_check(restored.from_save(legacy), "a legacy inventory without quick slots still loads")
	_check(restored.quick_items() == [&"phone", &"vaper", &"papas", &"speedmin"],
		"a legacy save keeps its original quick-slot defaults")


func _test_one_phone_and_vaper_per_tier() -> void:
	var economy: EconomyState = EconomyState.new(10000)
	var inventory: ShopInventory = ShopInventoryScript.new(economy, _catalog())
	_check(inventory.purchase(&"ntronix", &"celular_nivel_2", &"freelancer") == &"",
		"first celular_nivel_2 purchase succeeds")
	_check(inventory.is_single_ownership(&"celular_nivel_2"), "a phone is single-ownership")
	_check(inventory.is_single_owned(&"celular_nivel_2"), "the owned phone is reported")
	var phone_balance: int = economy.get_balance()
	_check(inventory.purchase(&"ntronix", &"celular_nivel_2", &"freelancer") == &"already_owned",
		"a second celular_nivel_2 is rejected")
	_check(economy.get_balance() == phone_balance, "the rejected phone charges nothing")
	_check(inventory.count_owned(&"celular_nivel_2") == 1, "only one celular_nivel_2 is owned")
	_check(_owned_flag(inventory, &"celular_nivel_2"), "get_products marks the phone as owned")
	_check(inventory.purchase(&"ntronix", &"celular_nivel_3", &"freelancer") == &"",
		"a different phone tier still sells")

	_check(inventory.purchase(&"ntronix", &"vaper_nivel_1", &"freelancer") == &"",
		"first vaper_nivel_1 purchase succeeds")
	var vaper_balance: int = economy.get_balance()
	_check(inventory.purchase(&"ntronix", &"vaper_nivel_1", &"freelancer") == &"already_owned",
		"a second vaper_nivel_1 is rejected")
	_check(economy.get_balance() == vaper_balance, "the rejected vaper charges nothing")
	_check(inventory.count_owned(&"vaper_nivel_1") == 1, "only one vaper_nivel_1 is owned")
	_check(inventory.purchase(&"ntronix", &"vaper_nivel_2", &"freelancer") == &"",
		"vaper_nivel_2 still sells")
	_check(inventory.purchase(&"ntronix", &"vaper_nivel_3", &"freelancer") == &"",
		"vaper_nivel_3 still sells")

	var phone_asset := _asset_for(inventory, &"celular_nivel_2")
	_check(phone_asset != &"" and inventory.sell(phone_asset) == &"", "the owned phone can be sold")
	_check(inventory.count_owned(&"celular_nivel_2") == 0
		and not inventory.is_single_owned(&"celular_nivel_2"), "selling clears the ownership")
	_check(inventory.purchase(&"ntronix", &"celular_nivel_2", &"freelancer") == &"",
		"the sold phone can be rebought")
	_check(inventory.count_owned(&"celular_nivel_2") == 1, "the rebought phone is owned once")


func _owned_flag(inventory: ShopInventory, product: StringName) -> bool:
	for entry: Dictionary in inventory.get_products(&"ntronix", &"freelancer"):
		if entry["id"] == product:
			return entry.get("owned", false)
	return false


func _asset_for(inventory: ShopInventory, product: StringName) -> StringName:
	for entry: Dictionary in inventory.get_sellable_assets():
		if entry["display_name"] == String(product):
			return entry["asset_id"]
	return &""


func _test_consumable_prices_scale_with_the_stage() -> void:
	var expected: Dictionary[StringName, Array] = {
		&"papas": [35, 120, 375],
		&"speedmin": [70, 240, 750],
	}
	var stages: Array[StringName] = [&"freelancer", &"startup", &"enterprise"]
	for id: StringName in expected:
		for index: int in stages.size():
			var stage: StringName = stages[index]
			var price: int = expected[id][index]
			var listed: int = _listed_price(_new_inventory(100000), id, stage)
			_check(listed == price, "%s is listed at %d in %s (got %d)" % [id, price, stage, listed])
			var economy: EconomyState = EconomyStateScript.new(100000)
			var inventory: ShopInventory = ShopInventoryScript.new(economy, _catalog())
			_check(inventory.purchase(&"d2", id, stage) == &"", "%s is bought in %s" % [id, stage])
			_check(economy.get_balance() == 100000 - price, "%s charges %d in %s (got %d)" % [id, price, stage, 100000 - economy.get_balance()])
	var poor: ShopInventory = ShopInventoryScript.new(EconomyStateScript.new(100), _catalog())
	_check(poor.purchase(&"d2", &"papas", &"startup") == &"insufficient_balance", "100 lucas do not buy Startup papas")
	var entries: Array[Dictionary] = poor.get_products(&"d2", &"startup")
	for entry: Dictionary in entries:
		if entry["id"] == &"papas":
			_check(not entry["affordable"], "Startup papas are listed as unaffordable at 100 lucas")


func _test_item_without_stage_prices_charges_its_single_price() -> void:
	for stage: StringName in [&"freelancer", &"startup", &"enterprise"]:
		var economy: EconomyState = EconomyStateScript.new(1000)
		var inventory: ShopInventory = ShopInventoryScript.new(economy, _catalog())
		_check(inventory.purchase(&"ntronix", &"computer_basic_laptop", stage) == &"", "the laptop is bought in %s" % stage)
		_check(economy.get_balance() == 700, "the laptop costs 300 in %s" % stage)


## Finding A28-010: a unit must stay a real decision. The model is the extra
## work of one use: (multiplier - 1) x real seconds x hits per second x work per
## hit of the stage's tool x lucas per work unit of the stage's contracts.
func _test_stage_price_is_at_least_a_fifth_of_the_modelled_extra_work() -> void:
	var pairs: Array[Array] = [[PAPAS, PAPAS_EFFECT], [SPEEDMIN, SPEEDMIN_EFFECT]]
	for pair: Array in pairs:
		var item: ShopItemData = pair[0]
		var effect: ConsumableEffectData = pair[1]
		for stage: StringName in TOOL_BY_STAGE:
			var value: float = (effect.work_multiplier - 1.0) \
				* effect.duration_game_minutes / GAME_MINUTES_PER_REAL_SECOND \
				* MODEL_HITS_PER_SECOND * TOOL_BY_STAGE[stage].work_factor \
				* _lucas_per_work_unit(stage)
			var price: int = _listed_price(_new_inventory(100000), item.id, stage)
			_check(value > 0.0, "%s has a positive modelled value in %s" % [item.id, stage])
			_check(float(price) >= MIN_PRICE_SHARE * value,
				"%s in %s costs %d, below 20%% of its modelled extra work %.0f" % [item.id, stage, price, value])


func _listed_price(inventory: ShopInventory, id: StringName, stage: StringName) -> int:
	for entry: Dictionary in inventory.get_products(&"d2", stage):
		if entry["id"] == id:
			return entry["price"]
	return -1


## Mean base price per work unit of the stage's non-intro contracts.
func _lucas_per_work_unit(stage: StringName) -> float:
	var directory: String = "res://game/content/contracts/%s/" % stage
	var total: float = 0.0
	var count: int = 0
	for file: String in ResourceLoader.list_directory(directory):
		if not file.ends_with(".tres"):
			continue
		var contract := load(directory + file) as ContractData
		if contract == null or contract.is_intro:
			continue
		total += float(contract.base_price) / float(contract.work_units)
		count += 1
	return total / float(count) if count > 0 else 0.0


func _new_inventory(balance: int) -> ShopInventory:
	return ShopInventoryScript.new(EconomyStateScript.new(balance), _catalog())


func _catalog() -> Array[ShopItemData]:
	return [
		PAPAS,
		SPEEDMIN,
		_item(&"computer_basic_laptop", &"ntronix", &"computer", 300),
		_item(&"celular_nivel_2", &"ntronix", &"phone", 800),
		_item(&"celular_nivel_3", &"ntronix", &"phone", 1200),
		_item(&"vaper_nivel_1", &"ntronix", &"vaper", 100),
		_item(&"vaper_nivel_2", &"ntronix", &"vaper", 200),
		_item(&"vaper_nivel_3", &"ntronix", &"vaper", 300),
	]


func _item(id: StringName, shop: StringName, category: StringName, price: int) -> ShopItemData:
	var product := ShopItemData.new()
	product.id = id
	product.display_name = String(id)
	product.shop_id = shop
	product.category = category
	product.price = price
	product.resellable = category != &"consumable"
	return product


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	printerr("FAIL test_shop_inventory_consumables: %s" % message)
