extends SceneTree
## Headless tests for the compact sell panel (docs/contracts/presentation_shop.md).
## Run: godot --headless --path . -s res://game/presentation/shop/tests/test_sell_panel.gd

const THEME_PATH := "res://game/presentation/theme/vibeliving_theme.tres"
const PANEL_PATH := "res://game/presentation/shop/sell_panel.tscn"

var _failures: int = 0
var _sales: Array[StringName] = []
var _closes: int = 0
var _confirm_open_on_emit: Array[bool] = []


## Stands for R1's pause: records every Esc that gets past the panel.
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
	if not ResourceLoader.exists(PANEL_PATH):
		printerr("  FAIL sell_panel.tscn exists")
		quit(1)
		return
	await _test_assets_come_from_data()
	await _test_sale_flow()
	await _test_escape()
	await _test_keyboard_and_mouse()
	await _test_refresh_keeps_selection()
	await _test_state_before_ready()
	await _test_invalid_data()
	await _test_layout()
	await _test_list_fits_content()
	if _failures == 0:
		print("test_sell_panel: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_assets_come_from_data() -> void:
	print("- assets, resale prices and the shop name come from the received data")
	var panel: Control = await _open()
	_check(panel.theme == load(THEME_PATH), "the panel uses the shared theme")
	_check(panel.get_shop_id() == &"store" and panel.get_node("%ShopName").text == "Tienda de prueba", "it shows where the player sells")
	_check(panel.get_node("%Title").text == "Vender", "its title says Vender")
	_check(panel.get_asset_ids() == [&"desk_1", &"lamp_1"], "assets keep the received order")
	var row: Control = panel.get_asset_row(&"desk_1")
	_check(row.get_node("%Name").text == "Escritorio de prueba", "the row shows the name")
	_check(row.get_node("%Price").text == "73 lucas", "the resale price is the received one, not computed")
	_check(row.get_node("%Action").text == "Vender", "the action is Vender")
	_check(panel.get_asset_row(&"lamp_1").get_node("%Tag").text == "Nivel 2", "the optional level is shown")
	panel.set_balance(-80)
	_check(panel.get_node("%Balance").text == "−80 lucas", "a negative balance is shown")
	panel.configure_shop(&"other", "Otra")
	_check(panel.get_asset_ids().is_empty() and panel.get_node("%SellEmpty").visible, "configuring again clears the list and says so")
	panel.free()


func _test_sale_flow() -> void:
	print("- selling asks for confirmation and emits sale_requested(asset_id)")
	var panel: Control = await _open()
	var row: Control = panel.get_asset_row(&"desk_1")
	await _click(row.get_node("%Action"))
	_check(panel.is_confirm_open() and _sales.is_empty(), "a click opens the confirmation and emits nothing yet")
	var text: String = panel.get_node("%ConfirmText").text
	_check(text.contains("Escritorio de prueba") and text.contains("73 lucas"), "the confirmation names the asset and what the player receives")
	await _click(panel.get_node("%ConfirmNo"))
	_check(not panel.is_confirm_open() and _sales.is_empty(), "cancelling emits nothing")
	await _click(row.get_node("%Action"))
	await _click(panel.get_node("%ConfirmYes"))
	_check(_sales == [&"desk_1"] and _confirm_open_on_emit == [false], "confirming emits sale_requested(&\"desk_1\") once, after closing")
	_check(panel.get_asset_ids().size() == 2 and panel.get_node("%Balance").text == "200 lucas", "the asset and the balance stay until the owner updates them")
	panel.show_sale_result(&"desk_1", true)
	_check(panel.get_notice() == "Vendiste Escritorio de prueba." and not panel.is_notice_error(), "an accepted sale is announced")
	_check(panel.get_node("%NoticeIcon").visible and panel.get_node("%NoticeIcon").kind == &"check", "with a check icon")
	panel.set_assets([_assets()[1]] as Array[Dictionary])
	_check(panel.get_asset_ids() == [&"lamp_1"], "the sold asset leaves the list")
	panel.show_sale_result(&"desk_1", false, &"whatever")
	_check(panel.get_notice() == "No se pudo vender Escritorio de prueba." and panel.is_notice_error(), "a rejected sale still names the asset after it left")
	_check(panel.get_node("%NoticeIcon").kind == &"warning", "and it has a warning icon, not only a color")
	panel.get_asset_row(&"lamp_1").get_node("%Action").pressed.emit()
	panel.set_assets([] as Array[Dictionary])
	_check(not panel.is_confirm_open() and panel.get_node("%SellEmpty").visible, "if the asset leaves while confirming, the confirmation closes")
	_check(_sales == [&"desk_1"], "and nothing is emitted")
	panel.free()


func _test_escape() -> void:
	print("- Esc closes without pausing")
	var parent := Node.new()
	var before := PauseProbe.new()
	var after := PauseProbe.new()
	root.add_child(parent)
	parent.add_child(before)
	var panel: Control = await _open(parent)
	parent.add_child(after)
	_push_key(KEY_ESCAPE)
	await process_frame
	_check(_closes == 1 and before.hits == 0 and after.hits == 0 and not paused, "Esc emits close_requested and never reaches the pause")
	_check(panel.visible, "the panel does not hide itself: the owner decides")
	_push_key(KEY_ESCAPE, true)
	await process_frame
	_check(_closes == 1 and before.hits == 0, "holding Esc does not close twice")
	panel.get_asset_row(&"desk_1").get_node("%Action").pressed.emit()
	_push_key(KEY_ESCAPE)
	await process_frame
	_check(not panel.is_confirm_open() and _closes == 1 and after.hits == 0, "Esc on the confirmation only cancels it")
	for action in [&"pause", &"ui_back", &"ui_cancel"]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = true
		root.push_input(event)
	await process_frame
	_check(_closes == 4 and before.hits == 0 and after.hits == 0, "pause, ui_back and ui_cancel close it too, without leaking")
	await _click(panel.get_node("%CloseButton"))
	_check(_closes == 5, "the close button emits close_requested")
	panel.hide()
	_push_key(KEY_ESCAPE)
	await process_frame
	_check(_closes == 5 and before.hits > 0 and after.hits > 0, "a hidden panel lets Esc reach the pause")
	parent.free()


func _test_keyboard_and_mouse() -> void:
	print("- keyboard and mouse")
	var panel: Control = await _open()
	var button: Button = panel.get_asset_row(&"desk_1").get_node("%Action")
	_check(button.has_focus() and panel.get_asset_row(&"desk_1").is_highlighted(), "the first asset has the focus on open, highlighted")
	_push_key(KEY_ENTER)
	await process_frame
	_check(panel.is_confirm_open() and panel.get_node("%ConfirmYes").has_focus(), "Enter opens the confirmation and focuses it")
	for key in [KEY_DOWN, KEY_UP, KEY_TAB]:
		_push_key(key)
	await process_frame
	var owner: Control = root.gui_get_focus_owner()
	_check(owner != null and panel.get_node("%Confirm").is_ancestor_of(owner), "the focus cannot leave the confirmation")
	panel.get_node("%ConfirmYes").grab_focus()
	_push_key(KEY_ENTER)
	await process_frame
	_check(_sales == [&"desk_1"] and button.has_focus(), "the whole sale works with the keyboard and the focus returns")
	panel.hide()
	panel.show()
	await process_frame
	_check(button.has_focus(), "reopening focuses the first asset again")
	panel.set_reduce_motion(true)
	_check(button.reduce_motion and panel.get_node("%CloseButton").reduce_motion, "reduce motion reaches the buttons")
	var clicked: Array[int] = [0]
	var behind := Button.new()
	behind.set_anchors_preset(Control.PRESET_FULL_RECT)
	behind.pressed.connect(func() -> void: clicked[0] += 1)
	root.add_child(behind)
	root.move_child(behind, 0)
	await process_frame
	await _click_at(Vector2(4, 4))
	_check(clicked[0] == 0, "clicks do not go through the panel")
	behind.free()
	panel.free()


func _test_refresh_keeps_selection() -> void:
	print("- refreshing the data keeps the selection")
	var panel: Control = await _open()
	var assets: Array[Dictionary] = []
	for i in 12:
		assets.append({"asset_id": StringName("a%d" % i), "display_name": "Activo %d" % i, "resale_price": 10 + i, "effect": "Una línea.\nOtra línea.\nY otra más para que la fila sea más alta que su botón."})
	panel.set_assets(assets)
	await process_frame
	panel.get_asset_row(&"a5").get_node("%Action").grab_focus()
	await process_frame
	assets.remove_at(1)
	panel.set_assets(assets)
	_check(panel.get_asset_row(&"a5").get_node("%Action").has_focus(), "another asset leaving keeps the focus")
	assets.remove_at(4)
	panel.set_assets(assets)
	_check(panel.get_asset_row(&"a6").get_node("%Action").has_focus(), "when the selected asset is sold, the next one gets the focus")
	var scroll: ScrollContainer = panel.get_node("%SellScroll")
	for key in [KEY_DOWN, KEY_UP]:
		var whole: bool = true
		for i in 9:
			_push_key(key)
			for frame in 3:
				await process_frame
			for id in panel.get_asset_ids():
				var row: Control = panel.get_asset_row(id)
				if row.is_highlighted():
					whole = whole and scroll.get_global_rect().grow(2.0).encloses(row.get_global_rect())
		_check(whole, "the list scrolls to show the whole selected row (%s)" % OS.get_keycode_string(key))
		if key == KEY_DOWN:
			_check(panel.get_asset_row(&"a11").get_node("%Action").has_focus(), "the arrows reach the last asset")
	panel.set_assets([] as Array[Dictionary])
	_check(panel.get_node("%CloseButton").has_focus(), "with nothing left to sell the focus goes to Cerrar")
	panel.free()


func _test_state_before_ready() -> void:
	print("- methods work before the node is in the tree")
	var panel: Control = (load(PANEL_PATH) as PackedScene).instantiate()
	panel.configure_shop(&"store", "Tienda de prueba")
	panel.set_assets(_assets())
	panel.set_balance(321)
	panel.set_reduce_motion(true)
	root.add_child(panel)
	await process_frame
	_check(panel.get_node("%Balance").text == "321 lucas" and panel.get_asset_row(&"desk_1") != null and panel.get_node("%ShopName").text == "Tienda de prueba", "the state set before _ready is shown")
	panel.free()
	panel = (load(PANEL_PATH) as PackedScene).instantiate()
	root.add_child(panel)
	await process_frame
	_check(panel.get_node("%SellEmpty").visible, "the scene opens alone, empty")
	panel.free()


func _test_invalid_data() -> void:
	print("- invalid data (the WARNING lines below are expected)")
	var panel: Control = await _open()
	panel.set_assets([
		{"display_name": "Sin id", "resale_price": 5},
		{"asset_id": &"neg", "display_name": "Negativo", "resale_price": -5},
		{"asset_id": &"noprice", "display_name": "Sin precio"},
		{"asset_id": &"ok", "display_name": "Bien", "resale_price": 5},
		{"asset_id": &"ok", "display_name": "Repetido", "resale_price": 6},
	] as Array[Dictionary])
	_check(panel.get_asset_ids() == [&"ok"], "invalid and repeated assets are skipped")
	_check(panel.get_asset_row(&"ghost") == null, "an unknown id has no row")
	panel.show_sale_result(&"ghost", false, &"whatever")
	_check(panel.get_notice() == "No se pudo vender.", "a result for an unknown id still shows a notice")
	panel.free()


func _test_layout() -> void:
	print("- layout")
	for box_size in [Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1200)]:
		var box := Control.new()
		box.size = box_size
		root.add_child(box)
		var panel: Control = await _open(box)
		var assets: Array[Dictionary] = []
		for i in 20:
			assets.append({"asset_id": StringName("a%d" % i), "display_name": "Activo con un nombre bastante largo %d" % i, "resale_price": 99999, "level": 3, "description": "Una descripción muy larga que ocupa más de una línea para comprobar que el texto se parte y no empuja el precio ni el botón fuera de la fila."})
		panel.set_assets(assets)
		panel.show_sale_result(&"a0", false, &"whatever")
		await process_frame
		await process_frame
		var area := Rect2(box.global_position, box_size)
		_check(panel.get_global_rect().is_equal_approx(area), "%s: the backdrop fills its container" % box_size)
		var rect: Rect2 = panel.get_node("%Panel").get_global_rect()
		_check(area.encloses(rect), "%s: the panel fits %s" % [box_size, rect])
		_check(rect.size.x <= 1200.0 and rect.size.y <= 820.0, "%s: the panel is compact (%s)" % [box_size, rect.size])
		_check(absf(rect.get_center().x - area.get_center().x) < 2.0 and absf(rect.get_center().y - area.get_center().y) < 2.0, "%s: the panel is centered" % box_size)
		for node_name in ["%Title", "%ShopName", "%Balance", "%CloseButton", "%SellScroll", "%Notice"]:
			_check(rect.encloses((panel.get_node(node_name) as Control).get_global_rect()), "%s: %s stays inside the panel" % [box_size, node_name])
		var scroll: Rect2 = panel.get_node("%SellScroll").get_global_rect()
		var row: Control = panel.get_asset_row(&"a1")
		_check(row.get_global_rect().end.x <= scroll.end.x and row.get_global_rect().encloses(row.get_node("%Action").get_global_rect()), "%s: rows do not overflow sideways" % box_size)
		_check(scroll.size.y >= 300.0, "%s: the list keeps useful height" % box_size)
		for label in panel.find_children("*", "Label", true, false):
			if (label as Label).get_theme_font_size(&"font_size") < 24:
				_check(false, "%s: %s is smaller than 24 px" % [box_size, label.name])
		panel.get_asset_row(&"a0").get_node("%Action").pressed.emit()
		await process_frame
		await process_frame
		_check(rect.encloses(panel.get_node("%ConfirmPanel").get_global_rect()), "%s: the confirmation fits" % box_size)
		box.free()


func _test_list_fits_content() -> void:
	print("- the list area grows with the assets instead of leaving an empty block")
	var panel: Control = await _open()
	var body: Control = panel.get_node("%SellScroll").get_parent()
	var few: float = body.size.y
	var rows_height: float = panel.get_node("%SellList").get_combined_minimum_size().y
	_check(few < panel.list_max_height and few <= rows_height + 40.0,
		"two assets: the list is about as tall as its rows (%.0f px for %.0f px of rows)" % [few, rows_height])
	var many: Array[Dictionary] = []
	for i in 12:
		many.append({"asset_id": StringName("a%d" % i), "display_name": "Activo %d" % i, "resale_price": 10 + i})
	panel.set_assets(many)
	await process_frame
	await process_frame
	_check(is_equal_approx(body.size.y, panel.list_max_height), "twelve assets: the list stops at list_max_height and scrolls")
	panel.set_assets([] as Array[Dictionary])
	await process_frame
	await process_frame
	_check(body.size.y >= panel.list_min_height - 0.5 and panel.get_node("%SellEmpty").visible,
		"no assets: the empty message keeps a minimum height")
	panel.free()


func _open(parent: Node = null) -> Control:
	_sales.clear()
	_closes = 0
	_confirm_open_on_emit.clear()
	var panel: Control = (load(PANEL_PATH) as PackedScene).instantiate()
	(parent if parent != null else root as Node).add_child(panel)
	panel.sale_requested.connect(func(id: StringName) -> void:
		_sales.append(id)
		_confirm_open_on_emit.append(panel.is_confirm_open()))
	panel.close_requested.connect(func() -> void: _closes += 1)
	panel.configure_shop(&"store", "Tienda de prueba")
	panel.set_assets(_assets())
	panel.set_balance(200)
	await process_frame
	await process_frame
	return panel


func _assets() -> Array[Dictionary]:
	return [
		{"asset_id": &"desk_1", "display_name": "Escritorio de prueba", "resale_price": 73, "description": "Comprado hace poco."},
		{"asset_id": &"lamp_1", "display_name": "Lámpara de prueba", "resale_price": 12, "level": 2},
	]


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
