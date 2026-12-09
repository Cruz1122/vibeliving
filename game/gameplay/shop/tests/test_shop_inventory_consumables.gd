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
