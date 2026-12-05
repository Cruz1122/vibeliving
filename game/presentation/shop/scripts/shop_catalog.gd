extends Control
## Catalog of a shop (D2, Ntronix) opened from its counter. Created by R1 in #249; layout by
## R4: a card to the right of the HUD bars, the product list on the left and a details column
## on the right, with the description on top and the purchase label (shop.tscn) in a reserved
## slot under it, so the label never covers the description. No backdrop: the HUD stays
## readable. Public API used by R1 (game/app/session/session_flow.gd): configure,
## set_products, set_assets, show_purchase_result, show_sale_result and the three signals.

signal purchase_requested(item_id: StringName)
signal sale_requested(asset_id: StringName)
signal close_requested

var _products: Array[Dictionary] = []
const NOTICE_ROOM := 12.0  # px over the answer: shop.tscn leaves 6 between it and the label

var _selected: int = -1  # product whose label is shown, -1 with none
var _slot_height: float = 0.0  # reserved height of the slot, from the scene

@onready var _list: ItemList = %Products
@onready var _buy: Control = %Shop
@onready var _sell: Control = %SellPanel
@onready var _sell_button: Button = %Sell
@onready var _title: Label = %ShopName
@onready var _description: Label = %Description
@onready var _prompt_slot: Control = %PromptSlot
@onready var _prompt: Control = _buy.get_node("Prompt")  # the label inside shop.tscn
@onready var _notice: Label = _buy.get_node("Notice")    # its answer line


func _ready() -> void:
	_title.theme_type_variation = &"SubtitleLabel"  # design guide (#178): panel title size
	_list.item_selected.connect(_select)
	_buy.purchase_requested.connect(purchase_requested.emit)
	_sell.sale_requested.connect(sale_requested.emit)
	_sell.close_requested.connect(_close_sell_panel)
	_sell_button.pressed.connect(_open_sell_panel)
	%Close.pressed.connect(close_requested.emit)
	_sell.hide()
	# The slot moves when the screen, the card or the columns change: the label follows it.
	for control: Control in [self, %Panel, %Details, _prompt_slot]:
		control.item_rect_changed.connect(_place_prompt)
	visibility_changed.connect(_place_prompt)
	# Inside the card the answer wraps to the details column instead of running over the
	# list, and the slot grows (the description shrinks) when the label and the answer
	# need more than the reserved height.
	_slot_height = _prompt_slot.custom_minimum_size.y
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	%Details.resized.connect(_fit_slot)
	for control: Control in [_prompt, _notice]:
		control.resized.connect(_fit_slot)
		control.visibility_changed.connect(_fit_slot)
	_fit_slot()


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
		_list.add_item("%s · %d lucas" % [entry["display_name"], entry["price"]])
	if not products.is_empty():
		selected = mini(selected, products.size() - 1)
		_list.select(selected)
		_select(selected)
	else:
		_selected = -1
		_description.text = ""
		_buy.hide_item_prompt()


func set_assets(assets: Array[Dictionary], balance: int) -> void:
	_sell.set_assets(assets)
	_sell.set_balance(balance)


func show_purchase_result(id: StringName, result: StringName) -> void:
	_buy.show_purchase_result(id, result == &"", result)


func show_sale_result(id: StringName, result: StringName) -> void:
	_sell.show_sale_result(id, result == &"", result)


func _select(index: int) -> void:
	_selected = index
	_description.text = _products[index]["description"]
	_place_prompt()


## The label sits at the bottom of its slot, centered: shop.tscn draws it above the anchor
## (gap included) and its notice above the label, in the free top of the slot.
func _place_prompt() -> void:
	if _selected < 0 or _selected >= _products.size():
		return
	var product := _products[_selected]
	var bottom := Vector2(_prompt_slot.size.x / 2.0, _prompt_slot.size.y + _buy.prompt_gap)
	_buy.show_item_prompt(product["id"], product, _prompt_slot.get_global_transform_with_canvas() * bottom)


func _fit_slot() -> void:
	_notice.custom_minimum_size.x = %Details.size.x
	var needed: float = _prompt.size.y if _prompt.visible else 0.0
	if _notice.visible:
		needed += _notice.size.y + NOTICE_ROOM
	_prompt_slot.custom_minimum_size.y = maxf(_slot_height, needed)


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
