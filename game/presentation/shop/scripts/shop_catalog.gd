extends Control

signal purchase_requested(item_id: StringName)
signal sale_requested(asset_id: StringName)
signal close_requested

var _products: Array[Dictionary] = []

@onready var _list: ItemList = %Products
@onready var _buy: Control = %Shop
@onready var _sell: Control = %SellPanel
@onready var _sell_button: Button = %Sell
@onready var _title: Label = %ShopName
@onready var _description: Label = %Description


func _ready() -> void:
	_list.item_selected.connect(_select)
	_buy.purchase_requested.connect(purchase_requested.emit)
	_sell.sale_requested.connect(sale_requested.emit)
	_sell.close_requested.connect(_close_sell_panel)
	_sell_button.pressed.connect(_open_sell_panel)
	%Close.pressed.connect(close_requested.emit)
	_sell.hide()


func configure(id: StringName, display_name: String, products: Array[Dictionary]) -> void:
	_title.text = display_name
	_sell.configure_shop(id, display_name)
	_sell_button.visible = id == &"ntronix"
	_close_sell_panel()
	set_products(products)
	_list.grab_focus()


func set_products(products: Array[Dictionary]) -> void:
	var selected: int = _list.get_selected_items()[0] if _list.is_anything_selected() else 0
	_products = products
	_list.clear()
	for entry: Dictionary in products:
		var suffix := " · ya lo tienes" if entry.get("owned", false) else ""
		_list.add_item("%s · %d lucas%s" % [entry["display_name"], entry["price"], suffix])
	if not products.is_empty():
		selected = mini(selected, products.size() - 1)
		_list.select(selected)
		_select(selected)


func set_assets(assets: Array[Dictionary], balance: int) -> void:
	_sell.set_assets(assets)
	_sell.set_balance(balance)


func show_purchase_result(id: StringName, result: StringName) -> void:
	_buy.show_purchase_result(id, result == &"", result)


func show_sale_result(id: StringName, result: StringName) -> void:
	_sell.show_sale_result(id, result == &"", result)


func _select(index: int) -> void:
	var product := _products[index]
	_description.text = product["description"]
	var anchor := _description.get_global_rect().get_center()
	_buy.show_item_prompt(product["id"], product, anchor)


func _open_sell_panel() -> void:
	_buy.hide()
	_sell.show()


func _close_sell_panel() -> void:
	_sell.hide()
	_buy.show()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _sell.visible:
		return
	if event.is_action_pressed(&"pause") and not event.is_echo():
		close_requested.emit()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.is_action_pressed(&"interact") and not event.is_echo():
		_buy.start_purchase_hold()
		get_viewport().set_input_as_handled()
