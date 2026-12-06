extends SceneTree
## Headless test for consumable use counts (#146, task B).
## One chips packet allows exactly five bites and leaves the inventory only
## after the throw; a Speedmin can is a single use.
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/shop/tests/test_shop_inventory_consumables.gd

const ShopInventoryScript: GDScript = preload("res://game/gameplay/shop/shop_inventory.gd")
const EconomyStateScript: GDScript = preload("res://game/gameplay/economy/economy_state.gd")

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0


func _initialize() -> void:
	_test_five_bites_keep_the_packet()
	_test_fifth_bite_empties_the_packet()
	_test_empty_packet_is_discarded_once()
	_test_speedmin_is_a_single_use()
	_test_one_counter_per_packet()
	_test_non_consumables_are_rejected()
	_test_save_keeps_items_and_refills_uses()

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


func _test_speedmin_is_a_single_use() -> void:
	var inventory: ShopInventory = _new_inventory(1000)
	inventory.purchase(&"d2", &"speedmin", &"freelancer")
	_check(inventory.get_remaining_uses(&"speedmin") == 1, "a can starts with one use")
	_check(inventory.use_consumable(&"speedmin") == 0, "the use empties the can")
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


func _test_save_keeps_items_and_refills_uses() -> void:
	var inventory: ShopInventory = _new_inventory(1000)
	inventory.purchase(&"d2", &"papas", &"freelancer")
	inventory.use_consumable(&"papas")
	inventory.use_consumable(&"papas")
	var restored: ShopInventory = _new_inventory(1000)
	_check(restored.from_save(inventory.to_save()), "the inventory section loads")
	_check(restored.count_owned(&"papas") == 1, "loading keeps the packet")
	_check(restored.get_remaining_uses(&"papas") == 5, "loading starts the packet full again")


func _new_inventory(balance: int) -> ShopInventory:
	var catalog: Array[ShopItemData] = [
		_item(&"papas", &"d2", &"consumable", 15),
		_item(&"speedmin", &"d2", &"consumable", 40),
		_item(&"computer_basic_laptop", &"ntronix", &"computer", 300),
	]
	return ShopInventoryScript.new(EconomyStateScript.new(balance), catalog)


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
