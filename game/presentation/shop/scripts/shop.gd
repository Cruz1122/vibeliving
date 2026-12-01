extends Control
## Shop screen: one scene for every shop. It paints the products, assets and balance
## it receives and emits intents. It never changes the balance or the inventory, and
## it never decides whether a purchase can be paid.
## Public API: docs/contracts/presentation_shop.md.

const ShopRow = preload("res://game/presentation/shop/scripts/shop_row.gd")
const ROW_SCENE: PackedScene = preload("res://game/presentation/shop/scenes/shop_row.tscn")

## The player confirmed the purchase of [param item_id].
signal purchase_requested(item_id: StringName)
## The player confirmed the sale of [param asset_id].
signal sale_requested(asset_id: StringName)
## The player wants to leave the shop (button or Esc). The owner hides the scene.
signal close_requested()

const TAB_BUY := &"buy"
const TAB_SELL := &"sell"
const CLOSE_ACTIONS: Array[StringName] = [&"ui_cancel", &"ui_back", &"pause"]
## Display names of the stages of #146. Unknown stages get a generic text.
const STAGE_NAMES: Dictionary[StringName, String] = {
	&"freelancer": "Freelancer",
	&"startup": "Startup",
	&"enterprise": "Enterprise",
}
const NOTICE_OK := Color(0.224, 0.545, 0.278)
const NOTICE_ERROR := Color(0.694, 0.137, 0.169)

var _shop_id: StringName = &""
var _shop_name: String = ""
var _accepts_sales: bool = false
var _products: Dictionary[StringName, Dictionary] = {}
var _assets: Dictionary[StringName, Dictionary] = {}
var _product_rows: Dictionary[StringName, ShopRow] = {}
var _asset_rows: Dictionary[StringName, ShopRow] = {}
var _balance_text: String = "—"
var _tab: StringName = TAB_BUY
var _motion_off: bool = false
var _notice_text: String = ""
var _notice_error: bool = false
var _confirm_tab: StringName = &""  # empty while there is no open confirmation
var _confirm_id: StringName = &""
var _confirm_entry: Dictionary = {}  # what the player is being asked about
var _requested_id: StringName = &""  # last confirmed entry: it may leave the list
var _requested_title: String = ""    # before its result arrives
var _open_tween: Tween

@onready var _backdrop: ColorRect = $Backdrop
@onready var _panel: Control = %Panel
@onready var _content: Control = %Content
@onready var _name_label: Label = %ShopName
@onready var _balance: Label = %Balance
@onready var _close: Button = %CloseButton
@onready var _tabs: Control = %Tabs
@onready var _buy_tab: Button = %BuyTab
@onready var _sell_tab: Button = %SellTab
@onready var _buy_scroll: ScrollContainer = %BuyScroll
@onready var _sell_scroll: ScrollContainer = %SellScroll
@onready var _buy_list: Container = %BuyList
@onready var _sell_list: Container = %SellList
@onready var _buy_empty: Label = %BuyEmpty
@onready var _sell_empty: Label = %SellEmpty
@onready var _notice: PanelContainer = %Notice
@onready var _notice_label: Label = %NoticeText
@onready var _notice_icon: Control = %NoticeIcon
@onready var _confirm: Control = %Confirm
@onready var _confirm_text: Label = %ConfirmText
@onready var _confirm_yes: Button = %ConfirmYes
@onready var _confirm_no: Button = %ConfirmNo


func _ready() -> void:
	_close.pressed.connect(func() -> void: close_requested.emit())
	_buy_tab.pressed.connect(select_tab.bind(TAB_BUY))
	_sell_tab.pressed.connect(select_tab.bind(TAB_SELL))
	_confirm_yes.pressed.connect(_on_confirmed)
	_confirm_no.pressed.connect(_close_confirm)
	visibility_changed.connect(_on_visibility_changed)
	_confirm.hide()
	_refresh_products()
	_refresh_assets()
	_refresh_notice()
	set_reduce_motion(_motion_off)
	_on_visibility_changed()


## Turns the screen into the shop [param shop_id]: clears products, assets, notice and
## confirmation, and shows the sell tab only when [param accepts_sales] is true.
func configure_shop(shop_id: StringName, shop_name: String, accepts_sales: bool) -> void:
	_shop_id = shop_id
	_shop_name = shop_name
	_accepts_sales = accepts_sales
	_products = {}
	_assets = {}
	_tab = TAB_BUY
	_notice_text = ""
	if is_node_ready():
		_close_confirm()
		_refresh_products()
		_refresh_assets()
		_refresh_notice()


## Replaces the catalog. Fields (names of #146): `id`, `display_name`, `price`, `locked`
## and the optional `min_stage`, `lock_reason`, `effect`, `description`, `level`.
func set_products(products: Array[Dictionary]) -> void:
	var was_empty: bool = _products.is_empty()
	_products = _index_entries(products, &"id", &"price")
	for id in _products:
		if not _products[id].has("locked"):
			push_warning("Shop.set_products: '%s' has no `locked`; it stays locked." % id)
	if is_node_ready():
		_refresh_products()
		_close_stale_confirm(TAB_BUY, _products)
		if was_empty and _tab == TAB_BUY:
			_focus_first()


## Replaces the sellable assets. Fields: `asset_id`, `display_name`, `resale_price`
## (already computed by the owner) and the optional `effect`, `description`, `level`.
func set_assets(assets: Array[Dictionary]) -> void:
	_assets = _index_entries(assets, &"asset_id", &"resale_price")
	if is_node_ready():
		_refresh_assets()
		_close_stale_confirm(TAB_SELL, _assets)


## Shows the balance. It can be negative.
func set_balance(balance: int) -> void:
	_balance_text = ShopRow.format_lucas(balance)
	if is_node_ready():
		_balance.text = _balance_text


## Announces the answer to [signal purchase_requested]. It changes nothing else.
## [param reason] when rejected: &"insufficient_balance", &"stage_locked" or any other id.
func show_purchase_result(item_id: StringName, accepted: bool, reason: StringName = &"") -> void:
	_show_result(_title_of(_products, item_id), accepted, reason, "Compraste", "comprar")


## Announces the answer to [signal sale_requested]. It changes nothing else.
func show_sale_result(asset_id: StringName, accepted: bool, reason: StringName = &"") -> void:
	_show_result(_title_of(_assets, asset_id), accepted, reason, "Vendiste", "vender")


## Shows &"buy" or &"sell" (the latter only if the shop accepts sales).
func select_tab(tab: StringName) -> void:
	if tab != TAB_BUY and tab != TAB_SELL:
		push_warning("Shop.select_tab: unknown tab '%s'." % tab)
		return
	if tab == TAB_SELL and not _accepts_sales:
		return
	_tab = tab
	_notice_text = ""
	if is_node_ready():
		_close_confirm()
		_refresh_header()
		_refresh_notice()


## Turns the entrance and the button animations off or on.
func set_reduce_motion(enabled: bool) -> void:
	_motion_off = enabled
	if not is_node_ready():
		return
	for button in [_close, _confirm_yes, _confirm_no]:
		button.reduce_motion = enabled
	for row: ShopRow in _product_rows.values() + _asset_rows.values():
		row.set_reduce_motion(enabled)


func get_shop_id() -> StringName:
	return _shop_id


func get_selected_tab() -> StringName:
	return _tab


## Ids of the products shown, in order.
func get_item_ids() -> Array[StringName]:
	return _products.keys()


## Ids of the assets shown, in order.
func get_asset_ids() -> Array[StringName]:
	return _assets.keys()


## Row of a product, or null (tests and playgrounds only).
func get_item_row(item_id: StringName) -> Control:
	return _product_rows.get(item_id)


## Row of an asset, or null (tests and playgrounds only).
func get_asset_row(asset_id: StringName) -> Control:
	return _asset_rows.get(asset_id)


## Text of the visible notice; empty when there is none.
func get_notice() -> String:
	return _notice_text


func is_notice_error() -> bool:
	return _notice_error


func is_confirm_open() -> bool:
	return _confirm_tab != &""


## _input instead of _unhandled_input: Esc must be consumed before any pause handler,
## wherever it sits in the tree.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_pressed() or not _is_close_event(event):
		return
	get_viewport().set_input_as_handled()
	if event.is_echo():
		return
	if is_confirm_open():
		_close_confirm()
	else:
		close_requested.emit()


func _is_close_event(event: InputEvent) -> bool:
	for action in CLOSE_ACTIONS:
		if InputMap.has_action(action) and event.is_action(action):
			return true
	return false


func _index_entries(entries: Array[Dictionary], id_key: StringName, price_key: StringName) -> Dictionary[StringName, Dictionary]:
	var result: Dictionary[StringName, Dictionary] = {}
	for entry in entries:
		var id := StringName(str(entry.get(id_key, "")))
		var price: Variant = entry.get(price_key)
		if id == &"" or result.has(id):
			push_warning("Shop: entry with empty or repeated %s '%s' skipped." % [id_key, id])
		elif typeof(price) != TYPE_INT or price < 0:
			push_warning("Shop: '%s' needs a non-negative integer %s; skipped." % [id, price_key])
		else:
			result[id] = entry.duplicate(true)
	return result


func _refresh_header() -> void:
	_name_label.text = _shop_name
	_balance.text = _balance_text
	_tabs.visible = _accepts_sales
	_buy_tab.set_pressed_no_signal(_tab == TAB_BUY)
	_sell_tab.set_pressed_no_signal(_tab == TAB_SELL)
	_buy_scroll.visible = _tab == TAB_BUY and not _products.is_empty()
	_sell_scroll.visible = _tab == TAB_SELL and not _assets.is_empty()
	_buy_empty.visible = _tab == TAB_BUY and _products.is_empty()
	_sell_empty.visible = _tab == TAB_SELL and _assets.is_empty()


func _refresh_products() -> void:
	var focus_index: int = _sync_rows(_products, _product_rows, _buy_list, TAB_BUY)
	for id in _products:
		var entry: Dictionary = _products[id]
		var locked: bool = entry.get("locked", true)
		_product_rows[id].show_entry(_title_of(_products, id), _effect_of(entry), _tag_of(entry),
			entry["price"], "Bloqueado" if locked else "Comprar", locked, _lock_text_of(entry))
	_refresh_header()
	_restore_focus(focus_index, _product_rows, _products)


func _refresh_assets() -> void:
	var focus_index: int = _sync_rows(_assets, _asset_rows, _sell_list, TAB_SELL)
	for id in _assets:
		var entry: Dictionary = _assets[id]
		_asset_rows[id].show_entry(_title_of(_assets, id), _effect_of(entry), _tag_of(entry),
			entry["resale_price"], "Vender", false, "")
	_refresh_header()
	_restore_focus(focus_index, _asset_rows, _assets)


## Reuses the rows by id, so a refresh keeps the focus and the scroll position.
## Returns the index of the focused row when it left the list, or -1.
func _sync_rows(entries: Dictionary[StringName, Dictionary], rows: Dictionary[StringName, ShopRow], list: Container, tab: StringName) -> int:
	var focus_index: int = -1
	for id: StringName in rows.keys():
		if entries.has(id):
			continue
		var gone: ShopRow = rows[id]
		if gone.has_action_focus():
			focus_index = gone.get_index()
		rows.erase(id)
		list.remove_child(gone)
		gone.queue_free()
	var index: int = 0
	for id in entries:
		if not rows.has(id):
			var row: ShopRow = ROW_SCENE.instantiate()
			list.add_child(row)
			row.set_reduce_motion(_motion_off)
			row.action_pressed.connect(_open_confirm.bind(tab, id))
			row.selected.connect(_reveal_next_frame)
			rows[id] = row
		list.move_child(rows[id], index)
		index += 1
	return focus_index


## Shows the whole selected row (follow_focus reveals only its button), once the layout
## has settled.
func _reveal_next_frame() -> void:
	if not get_tree().process_frame.is_connected(_reveal_selected):
		get_tree().process_frame.connect(_reveal_selected, CONNECT_ONE_SHOT)


func _reveal_selected() -> void:
	for row: ShopRow in _product_rows.values() + _asset_rows.values():
		if row.has_action_focus() and row.is_visible_in_tree():
			(_buy_scroll if _buy_list.is_ancestor_of(row) else _sell_scroll).ensure_control_visible(row)


func _restore_focus(focus_index: int, rows: Dictionary[StringName, ShopRow], entries: Dictionary[StringName, Dictionary]) -> void:
	if focus_index < 0 or not is_visible_in_tree():
		return
	if entries.is_empty() and _tabs.visible:
		(_buy_tab if _tab == TAB_BUY else _sell_tab).grab_focus()
	elif entries.is_empty():
		_close.grab_focus()
	else:
		rows[entries.keys()[mini(focus_index, entries.size() - 1)]].focus_action()


func _title_of(entries: Dictionary[StringName, Dictionary], id: StringName) -> String:
	if entries.has(id):
		return str(entries[id].get("display_name", id))
	return _requested_title if id == _requested_id else ""


func _effect_of(entry: Dictionary) -> String:
	return str(entry.get("effect", entry.get("description", "")))


func _tag_of(entry: Dictionary) -> String:
	return "Nivel %s" % entry["level"] if entry.has("level") else ""


func _lock_text_of(entry: Dictionary) -> String:
	if entry.has("lock_reason"):
		return str(entry["lock_reason"])
	var stage := StringName(str(entry.get("min_stage", "")))
	if STAGE_NAMES.has(stage):
		return "Disponible desde la etapa %s" % STAGE_NAMES[stage]
	return "Aún no disponible"


func _open_confirm(tab: StringName, id: StringName) -> void:
	_set_notice("", false)
	_confirm_tab = tab
	_confirm_id = id
	if tab == TAB_BUY:
		_confirm_entry = _products[id]
		_confirm_text.text = "¿Comprar %s por %s?" % [_title_of(_products, id), ShopRow.format_lucas(_confirm_entry["price"])]
		_confirm_yes.text = "Comprar"
	else:
		_confirm_entry = _assets[id]
		_confirm_text.text = "¿Vender %s? Recibes %s." % [_title_of(_assets, id), ShopRow.format_lucas(_confirm_entry["resale_price"])]
		_confirm_yes.text = "Vender"
	_confirm.show()
	_content.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_confirm_yes.grab_focus()


func _close_confirm() -> void:
	if not is_confirm_open():
		return
	var row: ShopRow = (_product_rows if _confirm_tab == TAB_BUY else _asset_rows).get(_confirm_id)
	_confirm_tab = &""
	_confirm_id = &""
	_content.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	_confirm.hide()
	if row != null and row.is_visible_in_tree():
		row.focus_action()
	else:
		_focus_first()


## Closes the confirmation when its entry left the list, got locked or changed.
func _close_stale_confirm(tab: StringName, entries: Dictionary[StringName, Dictionary]) -> void:
	if _confirm_tab == tab and entries.get(_confirm_id, {}) != _confirm_entry:
		_close_confirm()


func _on_confirmed() -> void:
	var tab: StringName = _confirm_tab
	var id: StringName = _confirm_id
	_requested_id = id
	_requested_title = str(_confirm_entry.get("display_name", id))
	_close_confirm()
	if tab == TAB_BUY:
		purchase_requested.emit(id)
	elif tab == TAB_SELL:
		sale_requested.emit(id)


func _show_result(title: String, accepted: bool, reason: StringName, done_verb: String, verb: String) -> void:
	var named: bool = not title.is_empty()
	if accepted:
		_set_notice("%s %s." % [done_verb, title] if named else "Listo.", false)
	elif reason == &"insufficient_balance":
		_set_notice("Saldo insuficiente para %s." % title if named else "Saldo insuficiente.", true)
	elif reason == &"stage_locked":
		_set_notice("%s aún no está disponible en tu etapa." % title if named else "Aún no está disponible en tu etapa.", true)
	else:
		_set_notice("No se pudo %s%s." % [verb, " " + title if named else ""], true)


func _set_notice(text: String, is_error: bool) -> void:
	_notice_text = text
	_notice_error = is_error
	if is_node_ready():
		_refresh_notice()


func _refresh_notice() -> void:
	# The strip keeps its height when empty, so the list does not jump.
	_notice_label.text = _notice_text
	_notice_icon.visible = not _notice_text.is_empty()
	_notice_icon.kind = &"warning" if _notice_error else &"check"  # never by color alone
	_notice.self_modulate = Color(NOTICE_ERROR if _notice_error else NOTICE_OK, 0.0 if _notice_text.is_empty() else 1.0)
	if _notice_text.is_empty() or _motion_off:
		_notice_label.modulate.a = 1.0
		return
	_notice_label.modulate.a = 0.0
	_notice.create_tween().tween_property(_notice_label, "modulate:a", 1.0, 0.15)


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		_close_confirm()
		return
	_focus_first.call_deferred()
	if _open_tween != null:
		_open_tween.kill()
	var blur := _backdrop.material as ShaderMaterial
	if _motion_off:
		_panel.scale = Vector2.ONE
		_panel.modulate.a = 1.0
		blur.set_shader_parameter(&"fade", 1.0)
		return
	_panel.pivot_offset = _panel.size / 2.0
	_panel.scale = Vector2(0.92, 0.92)
	_panel.modulate.a = 0.0
	_open_tween = create_tween().set_parallel(true)
	_open_tween.tween_property(_panel, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_open_tween.tween_property(_panel, "modulate:a", 1.0, 0.16)
	_open_tween.tween_method(func(v: float) -> void: blur.set_shader_parameter(&"fade", v), 0.0, 1.0, 0.22)


func _focus_first() -> void:
	if not is_visible_in_tree() or is_confirm_open():
		return
	var buying: bool = _tab == TAB_BUY
	var ids: Array[StringName] = get_item_ids() if buying else get_asset_ids()
	if ids.is_empty():
		_close.grab_focus()
	else:
		(_product_rows if buying else _asset_rows)[ids[0]].focus_action()
