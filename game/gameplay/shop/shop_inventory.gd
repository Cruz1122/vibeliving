class_name ShopInventory
extends RefCounted

const STAGES: Array[StringName] = [&"freelancer", &"startup", &"enterprise"]
## Uses one instance of each consumable allows before it is thrown away.
## Products missing here fall back to a single use.
const CONSUMABLE_USES: Dictionary[StringName, int] = {&"papas": 5, &"speedmin": 1}
const DEFAULT_QUICK_ITEMS: Array[StringName] = [&"phone", &"vaper", &"papas", &"speedmin"]

var _economy: EconomyState
var _products: Dictionary[StringName, ShopItemData] = {}
var _items: Dictionary[int, StringName] = {}
## Uses left per owned instance. An instance at 0 is empty but stays owned
## until [method discard_empty_consumables] removes it after its throw.
var _uses: Dictionary[int, int] = {}
var _next_item := 1
var _installed: Dictionary[int, StringName] = {}
var _placed: Dictionary[int, Transform3D] = {}
var _quick_items: Array[StringName] = DEFAULT_QUICK_ITEMS.duplicate()


func _init(economy: EconomyState, catalog: Array[ShopItemData]) -> void:
	_economy = economy
	for entry: ShopItemData in catalog:
		_products[entry.id] = entry


func get_products(shop: StringName, stage: StringName) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for product: ShopItemData in _products.values():
		if product.shop_id == shop:
			entries.append({
				"id": product.id, "display_name": product.display_name,
				"price": product.price, "description": product.description,
				"locked": _is_locked(product, stage),
				"affordable": _economy.get_balance() >= product.price,
			})
	return entries


func get_sellable_assets() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for item: int in _items:
		var product := _products[_items[item]]
		if product.resellable and not _installed.has(item) and not _placed.has(item):
			entries.append({
				"asset_id": StringName(str(item)), "display_name": product.display_name,
				"description": product.description, "resale_price": _resale_price(product),
			})
	return entries


func purchase(shop: StringName, id: StringName, stage: StringName) -> StringName:
	var product: ShopItemData = _products.get(id)
	if product == null or product.shop_id != shop:
		return &"unknown_item"
	if _is_locked(product, stage):
		return &"stage_locked"
	if not _economy.try_purchase(product.price, StringName("inventory_buy:%d" % _next_item)):
		return &"insufficient_balance"
	_items[_next_item] = id
	_uses[_next_item] = max_uses(id)
	_next_item += 1
	return &""


func sell(asset_id: StringName) -> StringName:
	var item := String(asset_id).to_int()
	if not _items.has(item) or _installed.has(item) or _placed.has(item):
		return &"unknown_asset"
	var product := _products[_items[item]]
	if not product.resellable or not _economy.credit(_resale_price(product), StringName("inventory_sale:%d" % item)):
		return &"unavailable"
	_items.erase(item)
	_uses.erase(item)
	return &""


func available_computer() -> int:
	for item: int in _items:
		if not _installed.has(item) and _products[_items[item]].category == &"computer":
			return item
	return 0


func count_owned(product: StringName) -> int:
	return _items.values().count(product)


func product_name(product: StringName) -> String:
	var data: ShopItemData = _products.get(product)
	return data.display_name if data != null else String(product)


func owned_products() -> Array[StringName]:
	var products: Array[StringName] = []
	for product: StringName in _items.values():
		if product not in products:
			products.append(product)
	return products


func available_units(product: StringName) -> Array[int]:
	var units: Array[int] = []
	for item: int in _items:
		if _items[item] == product and not _placed.has(item) and not _installed.has(item):
			units.append(item)
	return units


func placed_furniture() -> Dictionary[int, Transform3D]:
	return _placed.duplicate()


func item_product(item: int) -> StringName:
	return _items.get(item, &"")


func place_furniture(item: int, pose: Transform3D) -> bool:
	if not _can_place(item_product(item)) or _placed.has(item) or not pose.is_finite():
		return false
	_placed[item] = pose
	return true


func store_furniture(item: int) -> bool:
	return _placed.erase(item)


func quick_items() -> Array[StringName]:
	return _quick_items.duplicate()


func assign_quick_item(index: int, product: StringName) -> void:
	if index >= 0 and index < _quick_items.size() and _is_quick_item(product):
		_quick_items[index] = product


func _can_place(product: StringName) -> bool:
	return _products.has(product) and _products[product].category in [&"furniture", &"decoration"]


func _is_quick_item(product: StringName) -> bool:
	if product in [&"", &"phone", &"vaper"]:
		return true
	return _products.has(product) and (_can_place(product) or _products[product].category in [&"consumable", &"phone", &"vaper"])


## Uses one instance of a consumable still allows. 0 when the player owns none.
func max_uses(product: StringName) -> int:
	return CONSUMABLE_USES.get(product, 1)


## Uses left in the first owned instance of [param product], or 0 when none is owned.
## An empty instance keeps its place in the inventory until it is thrown away.
func get_remaining_uses(product: StringName) -> int:
	var item := _first_item(product)
	return _remaining(item) if item != 0 else 0


## Spends one use of [param product] and returns the uses left afterwards.
## Returns -1 when the player owns no such consumable. The instance is not
## removed here: a packet with 0 uses stays owned until the throw animation
## finishes and the caller invokes [method discard_empty_consumables].
func use_consumable(product: StringName) -> int:
	if not _products.has(product) or _products[product].category != &"consumable":
		return -1
	var item := _first_item(product)
	if item == 0:
		return -1
	var left := maxi(_remaining(item) - 1, 0)
	_uses[item] = left
	return left


## Removes every owned consumable instance with no uses left. Returns true when
## at least one empty instance was removed. Called once, after the throw.
func discard_empty_consumables() -> bool:
	var discarded := false
	for item: int in _items.keys():
		if _remaining(item) <= 0:
			_items.erase(item)
			_uses.erase(item)
			discarded = true
	return discarded


func install_computer(item: int, station: StringName) -> void:
	_installed[item] = station


func to_save() -> Dictionary:
	return {"next_item": _next_item, "items": _items.duplicate(), "installed": _installed.duplicate(),
		"placed": _placed.duplicate(), "quick_items": _quick_items.duplicate()}


func from_save(data: Dictionary) -> bool:
	var next: Variant = data.get("next_item")
	var items: Variant = data.get("items")
	var installed: Variant = data.get("installed")
	if not (next is int) or next < 1 or not (items is Dictionary) or not (installed is Dictionary):
		return false
	var restored: Dictionary[int, StringName] = {}
	for item: Variant in items:
		if not (item is int) or item < 1 or item >= next:
			return false
		# Saves created before this drink was retired still load.
		if items[item] == &"human":
			continue
		if not _products.has(items[item]):
			return false
		restored[item] = items[item]
	var restored_installed: Dictionary[int, StringName] = {}
	for item: Variant in installed:
		if not restored.has(item) or _products[restored[item]].category != &"computer":
			return false
		if not (installed[item] is StringName) or installed[item].is_empty() or restored_installed.values().has(installed[item]):
			return false
		restored_installed[item] = installed[item]
	var placed: Variant = data.get("placed", {})
	var quick: Variant = data.get("quick_items", DEFAULT_QUICK_ITEMS)
	if not placed is Dictionary or not quick is Array or quick.size() != DEFAULT_QUICK_ITEMS.size():
		return false
	var restored_placed: Dictionary[int, Transform3D] = {}
	for item: Variant in placed:
		if not restored.has(item) or not _can_place(restored[item]):
			return false
		var pose: Variant = placed[item]
		if not pose is Transform3D or not pose.is_finite():
			return false
		restored_placed[item] = pose
	var restored_quick: Array[StringName] = []
	for product: Variant in quick:
		if not product is StringName or not _is_quick_item(product):
			return false
		restored_quick.append(product)
	_items = restored
	_installed = restored_installed
	_placed = restored_placed
	_quick_items = restored_quick
	_next_item = next
	# Uses are runtime-only state: a loaded instance starts full again.
	_uses.clear()
	for item: int in _items:
		_uses[item] = max_uses(_items[item])
	return true


func _first_item(product: StringName) -> int:
	for item: int in _items.keys():
		if _items[item] == product:
			return item
	return 0


func _remaining(item: int) -> int:
	return _uses.get(item, max_uses(_items[item]))


func _is_locked(product: ShopItemData, stage: StringName) -> bool:
	return STAGES.find(product.min_stage) > STAGES.find(stage)


func _resale_price(product: ShopItemData) -> int:
	return roundi(product.price * product.resell_ratio)
