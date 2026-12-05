class_name ShopInventory
extends RefCounted

const STAGES: Array[StringName] = [&"freelancer", &"startup", &"enterprise"]

var _economy: EconomyState
var _products: Dictionary[StringName, ShopItemData] = {}
var _items: Dictionary[int, StringName] = {}
var _next_item := 1
var _installed: Dictionary[int, StringName] = {}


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
		if product.resellable and not _installed.has(item):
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
	_next_item += 1
	return &""


func sell(asset_id: StringName) -> StringName:
	var item := String(asset_id).to_int()
	if not _items.has(item) or _installed.has(item):
		return &"unknown_asset"
	var product := _products[_items[item]]
	if not product.resellable or not _economy.credit(_resale_price(product), StringName("inventory_sale:%d" % item)):
		return &"unavailable"
	_items.erase(item)
	return &""


func available_computer() -> int:
	for item: int in _items:
		if not _installed.has(item) and _products[_items[item]].category == &"computer":
			return item
	return 0


func count_owned(product: StringName) -> int:
	return _items.values().count(product)


func use_consumable(product: StringName) -> bool:
	if not _products.has(product) or _products[product].category != &"consumable":
		return false
	for item: int in _items.keys():
		if _items[item] == product:
			_items.erase(item)
			return true
	return false


func install_computer(item: int, station: StringName) -> void:
	_installed[item] = station


func to_save() -> Dictionary:
	return {"next_item": _next_item, "items": _items.duplicate(), "installed": _installed.duplicate()}


func from_save(data: Dictionary) -> bool:
	var next: Variant = data.get("next_item")
	var items: Variant = data.get("items")
	var installed: Variant = data.get("installed")
	if not (next is int) or next < 1 or not (items is Dictionary) or not (installed is Dictionary):
		return false
	var restored: Dictionary[int, StringName] = {}
	for item: Variant in items:
		if not (item is int) or item < 1 or item >= next or not _products.has(items[item]):
			return false
		restored[item] = items[item]
	var restored_installed: Dictionary[int, StringName] = {}
	for item: Variant in installed:
		if not restored.has(item) or _products[restored[item]].category != &"computer":
			return false
		if not (installed[item] is StringName) or installed[item].is_empty() or restored_installed.values().has(installed[item]):
			return false
		restored_installed[item] = installed[item]
	_items = restored
	_installed = restored_installed
	_next_item = next
	return true


func _is_locked(product: ShopItemData, stage: StringName) -> bool:
	return STAGES.find(product.min_stage) > STAGES.find(stage)


func _resale_price(product: ShopItemData) -> int:
	return roundi(product.price * product.resell_ratio)
