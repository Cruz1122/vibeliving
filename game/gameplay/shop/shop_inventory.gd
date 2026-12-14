class_name ShopInventory
extends RefCounted

const STAGES: Array[StringName] = [&"freelancer", &"startup", &"enterprise"]
const DEFAULT_QUICK_ITEMS: Array[StringName] = [&"", &"", &"", &""]
## Preserve the old starter hotbar only when loading saves that predate its saved field.
const LEGACY_QUICK_ITEMS: Array[StringName] = [&"phone", &"vaper", &"papas", &"speedmin"]

var _economy: EconomyState
var _products: Dictionary[StringName, ShopItemData] = {}
var _items: Dictionary[int, StringName] = {}
## Uses left per owned instance. An instance at 0 is empty but stays owned
## until [method discard_empty_consumables] removes it after its throw.
var _uses: Dictionary[int, int] = {}
var _next_item := 1
var _installed: Dictionary[int, StringName] = {}
var _placed: Dictionary[int, Transform3D] = {}
## Wall-mount flag per placed unit. Missing keys mean floor placement.
var _placed_wall: Dictionary[int, bool] = {}
var _quick_items: Array[StringName] = DEFAULT_QUICK_ITEMS.duplicate()
var _home_furnished := false
## Older homes were furnished with one desk chair. The second is added once.
var _home_second_chair := false


func _init(economy: EconomyState, catalog: Array[ShopItemData]) -> void:
	_economy = economy
	for entry: ShopItemData in catalog:
		_products[entry.id] = entry


func get_products(shop: StringName, stage: StringName) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for product: ShopItemData in _products.values():
		if _sold_in(product, shop):
			entries.append({
				"id": product.id, "display_name": product.display_name,
				"price": _price_at(product, stage), "description": product.description,
				"locked": _is_locked(product, stage),
				"affordable": _economy.get_balance() >= _price_at(product, stage),
				"owned": is_single_owned(product.id),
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


func get_all_products(stage: StringName = &"enterprise") -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for product: ShopItemData in _products.values():
		entries.append({
			"id": product.id,
			"display_name": product.display_name,
			"shop_id": product.shop_id,
			"category": product.category,
			"price": _price_at(product, stage),
			"min_stage": product.min_stage,
			"resellable": product.resellable,
			"locked": _is_locked(product, stage),
			"owned": count_owned(product.id),
		})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["id"]) < String(b["id"]))
	return entries


func purchase(shop: StringName, id: StringName, stage: StringName) -> StringName:
	var product: ShopItemData = _products.get(id)
	if product == null or not _sold_in(product, shop):
		return &"unknown_item"
	if _is_locked(product, stage):
		return &"stage_locked"
	if is_single_owned(id):
		return &"already_owned"
	if not _economy.try_purchase(_price_at(product, stage), StringName("inventory_buy:%d" % _next_item)):
		return &"insufficient_balance"
	_add_unit(id)
	return &""


## Grants [param count] owned instances of [param id] without charging economy.
## Returns the number of instances added (0 for unknown item or non-positive count).
func grant(id: StringName, count: int = 1) -> int:
	if not _products.has(id) or count <= 0:
		return 0
	for _i: int in range(count):
		_items[_next_item] = id
		_uses[_next_item] = max_uses(id)
		_next_item += 1
	return count


func furnish_starting_home(layout: Array[Dictionary]) -> void:
	if _home_furnished:
		if not _home_second_chair:
			_add_second_home_chair(layout)
			_home_second_chair = true
		return
	for entry in layout:
		var product: StringName = entry["product"]
		if not _can_place(product):
			continue
		var unit := 0
		# Older Playground saves already seeded these two devices.
		if product in [&"wastestation", &"computer_basic_laptop"] and count_owned(product) > 0:
			var units := available_units(product)
			if units.is_empty():
				continue
			unit = units[0]
		else:
			unit = _add_unit(product)
		place_furniture(unit, entry["pose"], entry["wall"])
	_home_furnished = true
	_home_second_chair = true


func _add_second_home_chair(layout: Array[Dictionary]) -> void:
	var poses: Array[Transform3D] = []
	for entry: Dictionary in layout:
		if StringName(entry.get("product", &"")) != &"silla":
			continue
		var pose: Variant = entry.get("pose", null)
		if pose is Transform3D and (pose as Transform3D).is_finite():
			var seat: Transform3D = pose
			poses.append(seat)
	if poses.size() < 2:
		return
	var extra: Transform3D = poses[poses.size() - 1]
	for item: int in _placed:
		if _placed[item].origin.distance_to(extra.origin) < 0.45:
			return
	place_furniture(_add_unit(&"silla"), extra, false)


func _add_unit(product: StringName) -> int:
	var unit := _next_item
	_next_item += 1
	_items[unit] = product
	_uses[unit] = max_uses(product)
	return unit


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
		if not _installed.has(item) and not _placed.has(item) and _products[_items[item]].category == &"computer":
			return item
	return 0


func count_owned(product: StringName) -> int:
	return _items.values().count(product)


## Phones and vapers are unique per tier: one owned copy blocks another buy.
func is_single_ownership(product: StringName) -> bool:
	var data: ShopItemData = _products.get(product)
	return data != null and data.category in [&"phone", &"vaper"]


## Whether this unique product already has an owned instance.
func is_single_owned(product: StringName) -> bool:
	return is_single_ownership(product) and count_owned(product) > 0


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


func is_product_placed(product: StringName) -> bool:
	for item: int in _placed:
		if _items[item] == product:
			return true
	return false


## Product installed in [param station], or an empty id when the slot is empty.
func station_product(station: StringName) -> StringName:
	for item: int in _installed:
		if _installed[item] == station:
			return _items[item]
	return &""


func item_product(item: int) -> StringName:
	return _items.get(item, &"")


func place_furniture(item: int, pose: Transform3D, wall_mounted := false) -> bool:
	if not _can_place(item_product(item)) or _placed.has(item) or _installed.has(item) or not pose.is_finite():
		return false
	_placed[item] = pose
	_placed_wall[item] = wall_mounted
	return true


## Moves a piece that is already placed. The world model has to follow the pose.
func move_placed(item: int, pose: Transform3D) -> bool:
	if not _placed.has(item) or not pose.is_finite():
		return false
	_placed[item] = pose
	return true


func store_furniture(item: int) -> bool:
	_placed_wall.erase(item)
	return _placed.erase(item)


## Whether the placed unit was mounted flat against a wall. False when unplaced.
func is_placed_on_wall(item: int) -> bool:
	return _placed_wall.get(item, false)


func quick_items() -> Array[StringName]:
	return _quick_items.duplicate()


func assign_quick_item(index: int, product: StringName) -> void:
	if index >= 0 and index < _quick_items.size() and _is_quick_item(product):
		_quick_items[index] = product


func _can_place(product: StringName) -> bool:
	if not _products.has(product):
		return false
	# The WasteStation is the one leisure item that mounts in the world: it is
	# both the console and the display surface the player links with T.
	return _products[product].category in [&"furniture", &"decoration", &"computer"] or product == &"wastestation"


func _is_quick_item(product: StringName) -> bool:
	if product in [&"", &"phone", &"vaper"]:
		return true
	return _products.has(product) and (_can_place(product) or _products[product].category in [&"consumable", &"phone", &"vaper"])


## Uses one full instance of [param product] allows, from
## [member ShopItemData.uses_per_unit]. Unknown products fall back to 1.
func max_uses(product: StringName) -> int:
	return _products[product].uses_per_unit if _products.has(product) else 1


## Seconds of held use per portion of [param product], from
## [member ShopItemData.hold_tick_seconds]. 0 for per-animation portions or an
## unknown product.
func hold_tick_seconds(product: StringName) -> float:
	return _products[product].hold_tick_seconds if _products.has(product) else 0.0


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
		"placed": _placed.duplicate(), "placed_wall": _placed_wall.duplicate(),
		"quick_items": _quick_items.duplicate(), "home_furnished": _home_furnished,
		"home_second_chair": _home_second_chair,
		"uses": _uses.duplicate()}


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
	var quick: Variant = data.get("quick_items", LEGACY_QUICK_ITEMS)
	if not placed is Dictionary or not quick is Array or quick.size() != DEFAULT_QUICK_ITEMS.size():
		return false
	var restored_placed: Dictionary[int, Transform3D] = {}
	for item: Variant in placed:
		if not restored.has(item) or restored_installed.has(item) or not _can_place(restored[item]):
			return false
		var pose: Variant = placed[item]
		if not pose is Transform3D or not pose.is_finite():
			return false
		restored_placed[item] = pose
	var placed_wall: Variant = data.get("placed_wall", {})
	if not placed_wall is Dictionary:
		return false
	var restored_placed_wall: Dictionary[int, bool] = {}
	for item: Variant in placed_wall:
		if not restored_placed.has(item) or not placed_wall[item] is bool:
			return false
		restored_placed_wall[item] = placed_wall[item]
	var restored_quick: Array[StringName] = []
	for product: Variant in quick:
		if not product is StringName or not _is_quick_item(product):
			return false
		restored_quick.append(product)
	var home_furnished: Variant = data.get("home_furnished", false)
	if not home_furnished is bool:
		return false
	var home_second_chair: Variant = data.get("home_second_chair", false)
	if not home_second_chair is bool:
		return false
	# Saves from before uses were stored have no key: their instances start full.
	var uses: Variant = data.get("uses", {})
	if not uses is Dictionary:
		return false
	var restored_uses: Dictionary[int, int] = {}
	for item: int in restored:
		restored_uses[item] = max_uses(restored[item])
	for item: Variant in uses:
		if items.has(item) and not restored.has(item):
			continue  # A retired product skipped above.
		if not restored.has(item) or not uses[item] is int or uses[item] < 0 or uses[item] > max_uses(restored[item]):
			return false
		restored_uses[item] = uses[item]
	_items = restored
	_installed = restored_installed
	_placed = restored_placed
	_placed_wall = restored_placed_wall
	_quick_items = restored_quick
	_home_furnished = home_furnished
	_home_second_chair = home_second_chair
	_next_item = next
	_uses = restored_uses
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


## Price the player pays at [param stage]: the stage's own price when the item
## lists one, otherwise its single price.
func _price_at(product: ShopItemData, stage: StringName) -> int:
	return product.stage_prices.get(stage, product.price)


## Home shop or an extra outlet (the barrio resells D2 papas at the same price).
static func _sold_in(product: ShopItemData, shop: StringName) -> bool:
	return product.shop_id == shop or product.also_sold_in.has(shop)


func _resale_price(product: ShopItemData) -> int:
	return roundi(product.price * product.resell_ratio)
