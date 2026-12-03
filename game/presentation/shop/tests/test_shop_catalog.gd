extends SceneTree
## Headless layout tests for the shop catalog (shop_catalog.tscn, created by R1 in #249,
## layout by R4). The catalog is mounted over the HUD as R1 does (HUD first, catalog after
## it) in a 1920x1080 screen, and filled with a few products shaped like
## ShopInventory.get_products.
## Run: godot --headless --path . -s res://game/presentation/shop/tests/test_shop_catalog.gd

const CATALOG_PATH := "res://game/presentation/shop/shop_catalog.tscn"
const HUD_PATH := "res://game/presentation/hud/hud.tscn"
const SCREEN := Vector2(1920, 1080)
const HUD_AREAS: Array[String] = ["Margin/Rows", "BalancePill", "QuickAccess/Slots"]

var _failures: int = 0
var _purchases: Array[StringName] = []
var _closes: int = 0


func _initialize() -> void:
	if not ResourceLoader.exists(CATALOG_PATH):
		printerr("  FAIL shop_catalog.tscn exists")
		quit(1)
		return
	await _test_label_never_covers_description()
	await _test_panel_clears_hud()
	await _test_keyboard_and_mouse()
	await _test_api_kept()
	if _failures == 0:
		print("test_shop_catalog: all checks passed")
	quit(0 if _failures == 0 else 1)


func _products() -> Array[Dictionary]:
	return [
		{"id": &"phone_2", "display_name": "Celular nivel 2", "price": 800, "description": "Teléfono móvil de gama media del catálogo de Ntronix con carcasa actualizada.", "locked": false, "affordable": false},
		{"id": &"chair", "display_name": "Silla", "price": 40, "description": "Silla.", "locked": false, "affordable": true},
		{"id": &"computer_high_end_tower", "display_name": "Torre de alto rendimiento", "price": 9000, "description": "Torre de alto rendimiento de Ntronix desbloqueada en etapa Enterprise, con refrigeración líquida, luces de colores y un ventilador que suena a avión al despegar cuando se compila.", "locked": true, "affordable": false},
		{"id": &"mega", "display_name": "Escritorio ejecutivo con nombre larguísimo de prueba en varias líneas", "price": 12500, "description": "Un escritorio enorme.", "locked": false, "affordable": false},
	]


func _test_label_never_covers_description() -> void:
	print("- the purchase label and its notice never cover the description")
	var setup: Array = await _open(&"ntronix", "Ntronix")
	var catalog: Control = setup[1]
	var list: ItemList = catalog.get_node("%Products")
	var description: Control = catalog.get_node("%Description")
	var panel: Control = catalog.get_node("Panel")
	var prompt: Control = catalog.get_node("Shop/Prompt")
	var notice: Control = catalog.get_node("Shop/Notice")
	for i in list.item_count:
		list.select(i)
		list.item_selected.emit(i)
		await _settle()
		var name: String = _products()[i]["display_name"]
		_check(prompt.visible and catalog.get_node("%Shop").get_prompt_item_id() == _products()[i]["id"], "%s: its label is shown" % name)
		_check(description.text == _products()[i]["description"], "%s: its description is shown" % name)
		_check(not prompt.get_global_rect().intersects(description.get_global_rect()), "%s: label %s clear of description %s" % [name, prompt.get_global_rect(), description.get_global_rect()])
		_check(panel.get_global_rect().encloses(prompt.get_global_rect()), "%s: the label stays inside the card" % name)
		catalog.show_purchase_result(_products()[i]["id"], &"insufficient_balance")
		await _settle()
		_check(notice.visible and not notice.get_global_rect().intersects(description.get_global_rect()), "%s: notice %s clear of description" % [name, notice.get_global_rect()])
		_check(not notice.get_global_rect().intersects(prompt.get_global_rect()), "%s: notice clear of the label" % name)
		_check(not notice.get_global_rect().intersects(list.get_global_rect()), "%s: notice clear of the list" % name)
	var price: Label = catalog.get_node("Shop/Prompt/PriceLine/PromptPrice")
	_check(not price.text.contains("lucas"), "the label price has no «lucas» (the «$» badge says it)")
	_check((catalog.get_node("Shop") as Control).get_action_text() == "Mantén E para comprar", "the label still reads «Mantén E para comprar»")
	setup[0].queue_free()
	await _settle()


func _test_panel_clears_hud() -> void:
	print("- the card clears the HUD (bars, balance, quick access) at scale 1 and 1.25, with no backdrop over it")
	for scale: float in [1.0, 1.25]:
		var setup: Array = await _open(&"d2", "D2", scale)
		var hud: Control = setup[2]
		var catalog: Control = setup[1]
		var panel_rect: Rect2 = (catalog.get_node("Panel") as Control).get_global_rect()
		_check(Rect2(Vector2.ZERO, SCREEN).encloses(panel_rect), "scale %.2f: the card %s fits the 1920x1080 screen" % [scale, panel_rect])
		for path: String in HUD_AREAS:
			var area: Rect2 = (hud.get_node(path) as Control).get_global_rect()
			_check(not panel_rect.intersects(area), "scale %.2f: the card is clear of %s %s" % [scale, path, area])
		var bars: Rect2 = (hud.get_node("Margin/Rows") as Control).get_global_rect()
		var cover: Array[String] = []
		for item: Node in _drawn_backgrounds(catalog):
			if (item as Control).get_global_rect().intersects(bars):
				cover.append(str(catalog.get_path_to(item)))
		_check(cover.is_empty(), "scale %.2f: nothing of the catalog dims the bars %s" % [scale, cover])
		setup[0].queue_free()
		await _settle()


func _test_keyboard_and_mouse() -> void:
	print("- the list works with keyboard and mouse and the label follows it")
	var setup: Array = await _open(&"ntronix", "Ntronix")
	var catalog: Control = setup[1]
	var list: ItemList = catalog.get_node("%Products")
	var shop: Control = catalog.get_node("%Shop")
	_check(list.has_focus(), "the list has the focus when it opens")
	_check(shop.get_prompt_item_id() == &"phone_2", "the first product is selected")
	_push_key(KEY_DOWN)
	await _settle()
	_check(list.is_selected(1) and shop.get_prompt_item_id() == &"chair", "Down selects the next product and its label")
	var row: Rect2 = list.get_item_rect(2)
	await _click_at(list.get_global_transform() * row.get_center())
	await _settle()
	_check(list.is_selected(2) and shop.get_prompt_item_id() == &"computer_high_end_tower", "a click selects a product and its label")
	list.select(1)
	list.item_selected.emit(1)
	await _settle()
	Input.action_press(&"interact")  # the label reads the held key from Input
	_key(KEY_E, true)
	await create_timer(shop.hold_seconds + 0.3).timeout
	Input.action_release(&"interact")
	_key(KEY_E, false)
	await _settle()
	_check(_purchases == [&"chair"], "holding E buys the selected product")
	_push_key(KEY_ESCAPE)
	await _settle()
	_check(_closes == 1, "Esc asks to close")
	setup[0].queue_free()
	await _settle()


func _test_api_kept() -> void:
	print("- R1's calls keep working")
	var setup: Array = await _open(&"ntronix", "Ntronix")
	var catalog: Control = setup[1]
	for method: String in ["configure", "set_products", "set_assets", "show_purchase_result", "show_sale_result"]:
		_check(catalog.has_method(method), "%s() is there" % method)
	for sig: String in ["purchase_requested", "sale_requested", "close_requested"]:
		_check(catalog.has_signal(sig), "signal %s is there" % sig)
	_check((catalog.get_node("%Sell") as Control).visible, "Ntronix shows «Vender»")
	catalog.set_products([] as Array[Dictionary])
	await _settle()
	_check(not catalog.get_node("%Shop").is_prompt_visible() and catalog.get_node("%Description").text == "", "an empty catalog shows no label and no description")
	catalog.configure(&"d2", "D2", _products())
	await _settle()
	_check(not (catalog.get_node("%Sell") as Control).visible, "D2 hides «Vender»")
	setup[0].queue_free()
	await _settle()


## Visible catalog nodes that paint a background (the label and the hidden sell panel aside).
func _drawn_backgrounds(catalog: Control) -> Array[Node]:
	var found: Array[Node] = []
	var pending: Array[Node] = [catalog]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		if node.name == &"Shop" or node.name == &"SellPanel":
			if not (node as Control).visible:
				continue
			if node.name == &"Shop":
				continue
		if node is Control and (node as Control).is_visible_in_tree():
			if node is ColorRect or node is Panel or node is PanelContainer or node is TextureRect:
				found.append(node)
		pending.append_array(node.get_children())
	return found


## [screen, catalog, hud]: a 1920x1080 screen with the HUD and, over it, the catalog.
func _open(id: StringName, display_name: String, ui_scale: float = 1.0) -> Array:
	_purchases.clear()
	_closes = 0
	var screen := Control.new()
	screen.size = SCREEN
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(screen)
	var hud: Control = (load(HUD_PATH) as PackedScene).instantiate()
	screen.add_child(hud)
	hud.set_ui_scale(ui_scale)
	var catalog: Control = (load(CATALOG_PATH) as PackedScene).instantiate()
	screen.add_child(catalog)
	catalog.get_node("%Shop").hold_seconds = 0.3
	catalog.purchase_requested.connect(func(item: StringName) -> void: _purchases.append(item))
	catalog.close_requested.connect(func() -> void: _closes += 1)
	await _settle()
	catalog.configure(id, display_name, _products())
	catalog.set_assets([] as Array[Dictionary], -80)
	await _settle()
	return [screen, catalog, hud]


func _settle() -> void:
	for i in 4:
		await process_frame


func _click_at(point: Vector2) -> void:
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = point
		click.global_position = point
		root.push_input(click, true)
	await process_frame


func _key(keycode: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = pressed
	root.push_input(event)


func _push_key(keycode: Key) -> void:
	_key(keycode, true)
	_key(keycode, false)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
