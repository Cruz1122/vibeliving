extends SceneTree
## Headless tests for the shop screen (docs/contracts/presentation_shop.md).
## Run: godot --headless --path . -s res://game/presentation/shop/tests/test_shop.gd

const THEME_PATH := "res://game/presentation/theme/vibeliving_theme.tres"
const SHOP_PATH := "res://game/presentation/shop/shop.tscn"
const PLAYGROUND_PATH := "res://game/presentation/shop/shop_playground.tscn"
const VIEW_FILES: PackedStringArray = [
	"res://game/presentation/shop/shop.tscn",
	"res://game/presentation/shop/scenes/shop_row.tscn",
	"res://game/presentation/shop/scripts/shop.gd",
	"res://game/presentation/shop/scripts/shop_row.gd",
]

var _failures: int = 0
var _purchases: Array[StringName] = []
var _sales: Array[StringName] = []
var _closes: int = 0


## Stands for R1's pause: records every Esc that gets past the shop.
class PauseProbe extends Node:
	var hits: int = 0

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed(&"pause"):
			hits += 1

	func _unhandled_key_input(event: InputEvent) -> void:
		if event.is_action_pressed(&"pause"):
			hits += 1

	func _shortcut_input(event: InputEvent) -> void:
		if event.is_action_pressed(&"pause"):
			hits += 1


func _initialize() -> void:
	if not ResourceLoader.exists(SHOP_PATH):
		printerr("  FAIL shop.tscn exists")
		quit(1)
		return
	await _test_products_come_from_data()
	await _test_locked_product()
	await _test_purchase_flow()
	await _test_insufficient_balance()
	await _test_sale_flow()
	await _test_escape()
	await _test_keyboard_and_focus()
	await _test_refresh_keeps_selection()
	await _test_state_before_ready()
	await _test_invalid_data()
	await _test_layout()
	await _test_playground()
	if _failures == 0:
		print("test_shop: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_products_come_from_data() -> void:
	print("- products, prices and shop name come from the received data")
	var shop: Control = await _open()
	_check(shop.theme == load(THEME_PATH), "shop uses the shared theme")
	_check((shop.get_node("%ShopName") as Label).text == "D2", "the shop name is the received one")
	_check(shop.get_item_ids() == [&"snack", &"tower"], "products keep the received order")
	var row: Control = shop.get_item_row(&"snack")
	_check(row.get_node("%Name").text == "Papas de prueba", "row shows the name")
	_check(row.get_node("%Price").text == "137 lucas", "row shows the received price")
	_check(row.get_node("%Effect").text == "Sube algo.", "row shows the effect")
	_check(shop.get_item_row(&"tower").get_node("%Price").text == "9.000 lucas", "thousands use a dot")
	var products := _products()
	products[0]["price"] = 41
	products[0].erase("effect")
	products[0]["description"] = "Paquete ficticio."
	shop.set_products(products)
	_check(row.get_node("%Price").text == "41 lucas", "changing the data changes the price shown")
	_check(row.get_node("%Effect").text == "Paquete ficticio.", "without effect it shows the #146 description")
	products[0]["level"] = 2
	shop.set_products(products)
	_check(row.get_node("%Tag").visible and row.get_node("%Tag").text == "Nivel 2", "the optional level is shown")
	shop.set_balance(-80)
	_check((shop.get_node("%Balance") as Label).text == "−80 lucas", "a negative balance is shown")
	for path in VIEW_FILES:
		var source: String = FileAccess.get_file_as_string(path).to_lower()
		for word in ["papas", "speedmin", "human", "wastestation", "vaper", "ntronix"]:
			_check(not source.contains(word), "%s has no catalog data (%s)" % [path.get_file(), word])
	shop.configure_shop(&"ntronix", "Ntronix", true)
	_check(shop.get_shop_id() == &"ntronix" and shop.get_node("%ShopName").text == "Ntronix", "the same scene becomes the other shop")
	_check(shop.get_item_ids().is_empty() and shop.get_node("%BuyEmpty").visible, "a new shop starts with an empty list and says so")
	shop.free()


func _test_locked_product() -> void:
	print("- a product of a later stage is locked")
	var shop: Control = await _open()
	var row: Control = shop.get_item_row(&"tower")
	var button: Button = row.get_node("%Action")
	_check(button.disabled and button.text == "Bloqueado", "the locked product's button is disabled")
	_check(row.get_node("%Lock").visible and row.get_node("%LockLine").visible and row.get_node("%Lock").text == "Disponible desde la etapa Enterprise", "the lock says which stage opens it")
	button.grab_focus()
	_push_key(KEY_ENTER)
	await process_frame
	await _click(button)
	button.pressed.emit()
	_check(not shop.is_confirm_open() and _purchases.is_empty(), "keyboard, mouse or a forced press never open or emit the purchase")
	var products := _products()
	products[1]["locked"] = false
	shop.set_products(products)
	_check(not button.disabled and not row.get_node("%LockLine").visible, "unlocking in the data enables it")
	button.pressed.emit()
	_check(shop.is_confirm_open(), "the unlocked product asks for confirmation")
	shop.set_products(_products())
	_check(not shop.is_confirm_open(), "if it locks while confirming, the confirmation closes")
	products[1]["locked"] = true
	products[1]["lock_reason"] = "Ya no queda ninguna."
	shop.set_products(products)
	_check(row.get_node("%Lock").text == "Ya no queda ninguna.", "a received lock reason wins over the stage text")
	shop.free()


func _test_purchase_flow() -> void:
	print("- buying asks for confirmation and emits purchase_requested(item_id)")
	var shop: Control = await _open()
	var button: Button = shop.get_item_row(&"snack").get_node("%Action")
	await _click(button)
	_check(shop.is_confirm_open() and _purchases.is_empty(), "a click opens the confirmation and emits nothing yet")
	_check(shop.get_node("%ConfirmText").text.contains("Papas de prueba") and shop.get_node("%ConfirmText").text.contains("137 lucas"), "the confirmation shows the product and its price")
	await _click(shop.get_node("%ConfirmNo"))
	_check(not shop.is_confirm_open() and _purchases.is_empty(), "cancelling emits nothing")
	await _click(button)
	await _click(shop.get_node("%ConfirmYes"))
	_check(_purchases == [&"snack"], "confirming emits purchase_requested(&\"snack\") once")
	_check(shop.get_node("%Balance").text == "200 lucas" and shop.get_notice() == "", "without an answer nothing changes on screen")
	shop.show_purchase_result(&"snack", true)
	_check(shop.get_notice() == "Compraste Papas de prueba." and not shop.is_notice_error(), "an accepted purchase is announced")
	_check(shop.get_node("%NoticeIcon").kind == &"check", "with a check icon")
	_check(shop.get_node("%Balance").text == "200 lucas", "the view never changes the balance by itself")
	shop.free()


func _test_insufficient_balance() -> void:
	print("- rejected purchase: clear notice, nothing changes")
	var shop: Control = await _open()
	shop.set_balance(10)
	shop.purchase_requested.connect(func(id: StringName) -> void: shop.show_purchase_result(id, false, &"insufficient_balance"))
	var button: Button = shop.get_item_row(&"snack").get_node("%Action")
	_check(not button.disabled, "the view does not decide by balance: the product stays enabled")
	await _click(button)
	await _click(shop.get_node("%ConfirmYes"))
	_check(_purchases == [&"snack"], "the intent is emitted even with a low balance (R2 rejects it)")
	_check(shop.get_notice() == "Saldo insuficiente para Papas de prueba." and shop.is_notice_error(), "the notice says saldo insuficiente")
	_check(shop.get_node("%Notice").self_modulate.a == 1.0 and shop.get_node("%NoticeText").text == shop.get_notice(), "the notice is visible")
	_check(shop.get_node("%NoticeIcon").visible and shop.get_node("%NoticeIcon").kind == &"warning", "and it has a warning icon, not only a color")
	_check(shop.get_node("%Balance").text == "10 lucas" and shop.get_item_ids().size() == 2 and shop.get_asset_ids().size() == 1, "balance, catalog and assets did not change")
	shop.show_purchase_result(&"snack", false, &"cosmic_rays")
	_check(shop.get_notice() == "No se pudo comprar Papas de prueba." and shop.is_notice_error(), "an unknown reason still gets a clear notice")
	shop.show_purchase_result(&"snack", false, &"stage_locked")
	_check(shop.get_notice() == "Papas de prueba aún no está disponible en tu etapa.", "the stage reason has its own text")
	await _click(button)
	_check(shop.get_notice() == "", "a new attempt clears the old notice")
	shop.free()


func _test_sale_flow() -> void:
	print("- selling emits sale_requested(asset_id)")
	var shop: Control = await _open()
	_check(not shop.get_node("%Tabs").visible, "a shop that does not buy assets has no sell tab")
	shop.select_tab(&"sell")
	_check(shop.get_selected_tab() == &"buy", "and it cannot be selected")
	shop.configure_shop(&"ntronix", "Ntronix", true)
	shop.set_products(_products())
	shop.set_assets(_assets())
	await process_frame
	await _click(shop.get_node("%SellTab"))
	_check(shop.get_selected_tab() == &"sell" and shop.get_node("%SellScroll").visible and not shop.get_node("%BuyScroll").visible, "the sell tab shows the assets")
	var row: Control = shop.get_asset_row(&"desk_1")
	_check(row.get_node("%Price").text == "73 lucas", "the resale price is the received one, not computed")
	await process_frame
	await _click(row.get_node("%Action"))
	_check(shop.is_confirm_open() and shop.get_node("%ConfirmText").text.contains("73 lucas"), "selling also asks for confirmation")
	await _click(shop.get_node("%ConfirmYes"))
	_check(_sales == [&"desk_1"] and _purchases.is_empty(), "confirming emits sale_requested(&\"desk_1\") once")
	_check(shop.get_asset_ids() == [&"desk_1"] and shop.get_node("%Balance").text == "200 lucas", "the asset and the balance stay until the owner updates them")
	shop.show_sale_result(&"desk_1", true)
	_check(shop.get_notice() == "Vendiste Escritorio de prueba.", "an accepted sale is announced")
	shop.set_assets([] as Array[Dictionary])
	_check(shop.get_asset_ids().is_empty() and shop.get_node("%SellEmpty").visible, "the sold asset leaves the list and the empty text shows")
	shop.show_sale_result(&"desk_1", false, &"whatever")
	_check(shop.get_notice().begins_with("No se pudo vender") and shop.is_notice_error(), "a rejected sale is announced")
	shop.free()


func _test_escape() -> void:
	print("- Esc closes without pausing")
	var parent := Node.new()
	var before := PauseProbe.new()
	var after := PauseProbe.new()
	root.add_child(parent)
	parent.add_child(before)
	var shop: Control = await _open(parent)
	parent.add_child(after)
	_push_key(KEY_ESCAPE)
	await process_frame
	_check(_closes == 1, "Esc emits close_requested")
	_check(before.hits == 0 and after.hits == 0, "the event is marked as handled: the pause never sees it, wherever it sits in the tree")
	_check(not paused, "the tree is not paused")
	_check(shop.visible, "the view does not hide itself: the owner decides")
	_push_key(KEY_ESCAPE, true)
	await process_frame
	_check(_closes == 1 and before.hits == 0, "holding Esc does not close twice")
	shop.get_item_row(&"snack").get_node("%Action").pressed.emit()
	_push_key(KEY_ESCAPE)
	await process_frame
	_check(not shop.is_confirm_open() and _closes == 1 and after.hits == 0, "Esc on the confirmation only cancels it")
	_push_key(KEY_ESCAPE)
	await process_frame
	_check(_closes == 2, "the next Esc closes the shop")
	for action in [&"pause", &"ui_back", &"ui_cancel"]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = true
		root.push_input(event)
	await process_frame
	_check(_closes == 5 and before.hits == 0 and after.hits == 0, "pause, ui_back and ui_cancel close it too, without leaking")
	await _click(shop.get_node("%CloseButton"))
	_check(_closes == 6, "the close button emits close_requested")
	shop.hide()
	_push_key(KEY_ESCAPE)
	await process_frame
	_check(_closes == 6 and before.hits > 0 and after.hits > 0, "a hidden shop lets Esc reach the pause")
	parent.free()


func _test_keyboard_and_focus() -> void:
	print("- keyboard and mouse")
	var shop: Control = await _open()
	var button: Button = shop.get_item_row(&"snack").get_node("%Action")
	_check(button.has_focus(), "the first product has the focus on open")
	_check(shop.get_item_row(&"snack").is_highlighted(), "the focused row is highlighted")
	_push_key(KEY_ENTER)
	await process_frame
	_check(shop.is_confirm_open() and shop.get_node("%ConfirmYes").has_focus(), "Enter opens the confirmation and focuses it")
	_push_key(KEY_DOWN)
	_push_key(KEY_UP)
	_push_key(KEY_TAB)
	await process_frame
	var owner: Control = root.gui_get_focus_owner()
	_check(owner != null and shop.get_node("%Confirm").is_ancestor_of(owner), "the focus cannot leave the confirmation")
	shop.get_node("%ConfirmYes").grab_focus()
	_push_key(KEY_ENTER)
	await process_frame
	_check(_purchases == [&"snack"], "the whole purchase works with the keyboard")
	_check(button.has_focus(), "the focus goes back to the product")
	_push_key(KEY_DOWN)
	await process_frame
	_check(shop.get_item_row(&"tower").get_node("%Action").has_focus(), "the arrows reach the locked product so it can be read")
	_check(button.get_theme_stylebox(&"focus") is StyleBoxFlat, "the focus border comes from the theme")
	shop.hide()
	shop.show()
	await process_frame
	_check(button.has_focus(), "reopening focuses the first product again")
	shop.set_reduce_motion(true)
	_check(button.reduce_motion, "reduce motion reaches the rows")
	var clicked: Array[int] = [0]
	var behind := Button.new()
	behind.set_anchors_preset(Control.PRESET_FULL_RECT)
	behind.pressed.connect(func() -> void: clicked[0] += 1)
	root.add_child(behind)
	root.move_child(behind, 0)
	await process_frame
	await _click_at(Vector2(4, 4))
	_check(clicked[0] == 0, "clicks do not go through the shop")
	behind.free()
	shop.free()


func _test_refresh_keeps_selection() -> void:
	print("- refreshing the data keeps the selection")
	var shop: Control = await _open()
	shop.configure_shop(&"ntronix", "Ntronix", true)
	var assets: Array[Dictionary] = []
	for i in 12:
		assets.append({"asset_id": StringName("a%d" % i), "display_name": "Activo %d" % i, "resale_price": 10 + i, "effect": "Una línea.\nOtra línea.\nY otra más para que la fila sea más alta que su botón."})
	shop.set_assets(assets)
	shop.select_tab(&"sell")
	await process_frame
	shop.get_asset_row(&"a5").get_node("%Action").grab_focus()
	await process_frame
	assets.remove_at(1)
	shop.set_assets(assets)
	_check(shop.get_asset_row(&"a5").get_node("%Action").has_focus(), "another asset leaving keeps the focus")
	assets.remove_at(4)
	shop.set_assets(assets)
	_check(shop.get_asset_row(&"a6").get_node("%Action").has_focus(), "when the selected asset is sold, the next one gets the focus")
	var scroll: ScrollContainer = shop.get_node("%SellScroll")
	for key in [KEY_DOWN, KEY_UP]:
		var whole: bool = true
		for i in 9:
			_push_key(key)
			for frame in 3:
				await process_frame
			for id in shop.get_asset_ids():
				var row: Control = shop.get_asset_row(id)
				if row.is_highlighted():
					whole = whole and scroll.get_global_rect().grow(2.0).encloses(row.get_global_rect())
		_check(whole, "the list scrolls to show the whole selected row (%s)" % OS.get_keycode_string(key))
		if key == KEY_DOWN:
			_check(shop.get_asset_row(&"a11").get_node("%Action").has_focus(), "the arrows reach the last asset")
	shop.free()


func _test_state_before_ready() -> void:
	print("- methods work before the node is in the tree")
	var shop: Control = (load(SHOP_PATH) as PackedScene).instantiate()
	shop.configure_shop(&"ntronix", "Ntronix", true)
	shop.set_products(_products())
	shop.set_assets(_assets())
	shop.set_balance(321)
	shop.set_reduce_motion(true)
	shop.select_tab(&"sell")
	root.add_child(shop)
	await process_frame
	_check(shop.get_node("%Balance").text == "321 lucas" and shop.get_item_ids().size() == 2 and shop.get_asset_row(&"desk_1") != null and shop.get_selected_tab() == &"sell", "the state set before _ready is shown")
	shop.free()
	shop = (load(SHOP_PATH) as PackedScene).instantiate()
	root.add_child(shop)
	await process_frame
	_check(shop.get_node("%BuyEmpty").visible, "the scene opens alone, empty")
	shop.free()


func _test_invalid_data() -> void:
	print("- invalid data (the WARNING lines below are expected)")
	var shop: Control = await _open()
	var bad: Array[Dictionary] = [
		{"display_name": "Sin id", "price": 5, "locked": false},
		{"id": &"neg", "display_name": "Negativo", "price": -5, "locked": false},
		{"id": &"noprice", "display_name": "Sin precio", "locked": false},
		{"id": &"ok", "display_name": "Bien", "price": 5, "locked": false},
		{"id": &"ok", "display_name": "Repetido", "price": 6, "locked": false},
		{"id": &"nolock", "display_name": "Sin bloqueo", "price": 6},
	]
	shop.set_products(bad)
	_check(shop.get_item_ids() == [&"ok", &"nolock"], "invalid and repeated products are skipped")
	_check(shop.get_item_row(&"nolock").get_node("%Action").disabled, "a product without `locked` stays locked (safe side)")
	shop.set_assets([{"asset_id": &"x", "display_name": "Sin precio"}] as Array[Dictionary])
	_check(shop.get_asset_ids().is_empty(), "invalid assets are skipped")
	shop.select_tab(&"nope")
	_check(shop.get_selected_tab() == &"buy", "an unknown tab is ignored")
	_check(shop.get_item_row(&"ghost") == null, "an unknown id has no row")
	shop.show_purchase_result(&"ghost", false, &"insufficient_balance")
	_check(shop.get_notice() == "Saldo insuficiente.", "a result for an unknown id still shows the reason")
	shop.free()


func _test_layout() -> void:
	print("- layout")
	for box_size in [Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1200)]:
		var box := Control.new()
		box.size = box_size
		root.add_child(box)
		var shop: Control = await _open(box)
		shop.configure_shop(&"ntronix", "Ntronix", true)
		var products: Array[Dictionary] = []
		for i in 20:
			products.append({"id": StringName("p%d" % i), "display_name": "Producto con un nombre bastante largo %d" % i, "price": 99999, "locked": i % 2 == 1, "min_stage": &"enterprise", "description": "Una descripción muy larga que ocupa más de una línea para comprobar que el texto se parte y no empuja el precio ni el botón fuera de la fila de la tienda."})
		shop.set_products(products)
		shop.show_purchase_result(&"p0", false, &"insufficient_balance")
		await process_frame
		await process_frame
		var area := Rect2(box.global_position, box_size)
		_check(shop.get_global_rect().is_equal_approx(area), "%s: the screen fills its container" % box_size)
		var panel: Rect2 = shop.get_node("%Panel").get_global_rect()
		_check(area.encloses(panel), "%s: the panel fits %s" % [box_size, panel])
		_check(absf(panel.get_center().x - area.get_center().x) < 2.0 and absf(panel.get_center().y - area.get_center().y) < 2.0, "%s: the panel is centered" % box_size)
		for node_name in ["%ShopName", "%Balance", "%CloseButton", "%BuyScroll", "%Notice", "%Tabs"]:
			_check(panel.encloses((shop.get_node(node_name) as Control).get_global_rect()), "%s: %s stays inside the panel" % [box_size, node_name])
		var scroll: Rect2 = shop.get_node("%BuyScroll").get_global_rect()
		var row: Control = shop.get_item_row(&"p1")
		_check(row.get_global_rect().end.x <= scroll.end.x and row.get_global_rect().encloses(row.get_node("%Action").get_global_rect()), "%s: rows do not overflow sideways" % box_size)
		_check(scroll.size.y >= 400.0, "%s: the list keeps useful height" % box_size)
		for label in shop.find_children("*", "Label", true, false):
			if (label as Label).get_theme_font_size(&"font_size") < 24:
				_check(false, "%s: %s is smaller than 24 px" % [box_size, label.name])
		shop.get_item_row(&"p0").get_node("%Action").pressed.emit()
		await process_frame
		await process_frame
		_check(panel.encloses(shop.get_node("%ConfirmPanel").get_global_rect()), "%s: the confirmation fits" % box_size)
		box.free()


func _test_playground() -> void:
	print("- playground with the balance stub")
	var playground: Control = (load(PLAYGROUND_PATH) as PackedScene).instantiate()
	root.add_child(playground)
	await process_frame
	await process_frame
	var shop: Control = playground.get_node("%Shop")
	var stub: Node = playground.get_node("%Stub")
	playground.open_shop(&"d2")
	_check(shop.get_item_ids() == [&"papas", &"speedmin", &"human"], "D2 sells three products")
	_check(not shop.get_node("%Tabs").visible, "D2 does not buy assets")
	stub.set_balance(50)
	await _confirm(shop, shop.get_item_row(&"human"))
	_check(stub.balance == 50 and shop.get_node("%Balance").text == "50 lucas" and shop.get_notice().begins_with("Saldo insuficiente"), "60 with 50 lucas: saldo insuficiente and nothing changes")
	await _confirm(shop, shop.get_item_row(&"speedmin"))
	_check(stub.balance == 10 and shop.get_node("%Balance").text == "10 lucas", "an accepted purchase updates the balance shown")
	playground.open_shop(&"ntronix")
	stub.set_balance(0)
	var assets: Array[StringName] = shop.get_asset_ids()
	_check(shop.get_node("%Tabs").visible and assets.has(&"asset_200"), "Ntronix buys assets; one cost 200 lucas")
	shop.select_tab(&"sell")
	await _confirm(shop, shop.get_asset_row(&"asset_200"))
	_check(stub.balance == 100 and shop.get_node("%Balance").text == "100 lucas", "selling the 200-luca asset adds 100")
	_check(not shop.get_asset_ids().has(&"asset_200"), "and the asset leaves the list")
	_check(shop.get_notice() == "Vendiste Lámpara.", "the notice names the asset even after it left the list")
	_check(shop.get_node("%SellTab").has_focus(), "with nothing left to sell the focus goes to the tab, not to the close button")
	var pauses: int = playground.get_pause_count()
	_push_key(KEY_ESCAPE)
	await process_frame
	_check(not shop.visible and playground.get_pause_count() == pauses, "Esc closes the shop and does not pause")
	_push_key(KEY_ESCAPE)
	await process_frame
	_check(playground.get_pause_count() == pauses + 1, "with the shop closed Esc pauses again")
	playground.free()


func _confirm(shop: Control, row: Control) -> void:
	row.get_node("%Action").pressed.emit()
	await process_frame
	shop.get_node("%ConfirmYes").pressed.emit()
	await process_frame


func _open(parent: Node = null) -> Control:
	_purchases.clear()
	_sales.clear()
	_closes = 0
	var shop: Control = (load(SHOP_PATH) as PackedScene).instantiate()
	(parent if parent != null else root as Node).add_child(shop)
	shop.purchase_requested.connect(func(id: StringName) -> void: _purchases.append(id))
	shop.sale_requested.connect(func(id: StringName) -> void: _sales.append(id))
	shop.close_requested.connect(func() -> void: _closes += 1)
	shop.configure_shop(&"d2", "D2", false)
	shop.set_products(_products())
	shop.set_assets(_assets())
	shop.set_balance(200)
	await process_frame
	await process_frame
	return shop


func _products() -> Array[Dictionary]:
	return [
		{"id": &"snack", "display_name": "Papas de prueba", "price": 137, "effect": "Sube algo.", "min_stage": &"freelancer", "locked": false},
		{"id": &"tower", "display_name": "Torre de prueba", "price": 9000, "effect": "Rinde más.", "min_stage": &"enterprise", "locked": true},
	]


func _assets() -> Array[Dictionary]:
	return [{"asset_id": &"desk_1", "display_name": "Escritorio de prueba", "resale_price": 73}]


func _click(control: Control) -> void:
	await process_frame
	await _click_at(control.get_global_rect().get_center())


func _click_at(point: Vector2) -> void:
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = point
		click.global_position = point
		root.push_input(click, true)
	await process_frame


func _push_key(keycode: Key, echo: bool = false) -> void:
	for pressed in [true, false]:
		if echo and not pressed:
			continue
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		event.echo = echo
		root.push_input(event)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
