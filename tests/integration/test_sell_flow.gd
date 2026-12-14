extends SceneTree
## Integration test: the Ntronix counter opens the sell panel, holding "Vender" on an owned
## asset removes it and credits half its purchase price, and Esc closes only the panel
## (it must not also open the pause menu).
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_sell_flow.gd

const MAIN := preload("res://game/app/app_root.tscn")
const PLAYTEST_MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const ASSET_PRODUCT := &"armario"

var _failures := 0
var _save_path := "user://sell_flow_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := MAIN.instantiate() as AppRoot
	app.world_scene = PLAYTEST_MAP
	app.physical_displays = true
	app.save_path = _save_path
	root.add_child(app)
	var flow := app.get_node("SessionFlow")
	var ui := app.presentation_mount
	var title: Control = ui.get_node("TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(ui.get_node("CharacterCreator") as Control).confirm()
	var intro: Control = ui.get_node("IntroCinematic")
	if intro != null:
		intro.cinematic_finished.emit(&"intro_resignation")
	for _frame in 6:
		await process_frame

	var price := _price_of(flow, ASSET_PRODUCT)
	_check(price > 0, "the test product has a catalog price")
	flow.economy.credit(1000, &"test_funds")
	_check(flow._inventory.purchase(&"ntronix", ASSET_PRODUCT, flow.progression.get_stage()) == &"", "the player buys the asset")

	flow._on_interaction(&"shop_ntronix", &"shop", null)
	await process_frame
	var panel := ui.get_node_or_null("SellPanel") as Control
	_check(panel != null and panel.visible, "the Ntronix counter opens the sell panel")
	_check(flow._view == flow.View.SHOP, "the session is in the shop view while the panel is open")
	if panel == null:
		_finish(app)
		return
	var ids: Array[StringName] = panel.get_asset_ids()
	_check(ids.size() == 1, "the panel lists the one owned asset")
	var asset_id: StringName = ids[0] if not ids.is_empty() else &""
	var row: Control = panel.get_asset_row(asset_id)
	_check(row != null, "the asset has a row")
	if row == null:
		_finish(app)
		return

	var before: int = flow.economy.get_balance()
	row.action_pressed.emit()
	await process_frame
	_check(flow.economy.get_balance() - before == roundi(price * 0.5), "selling credits half the purchase price (%d)" % roundi(price * 0.5))
	_check(flow._inventory.count_owned(ASSET_PRODUCT) == 0, "the sold asset leaves the inventory")
	_check(panel.get_asset_ids().is_empty(), "the panel no longer lists the sold asset")
	_check(panel.get_notice().begins_with("Vendiste"), "the panel confirms the sale")

	# A real key event: it matches both `ui_cancel` and `pause`, like the player's Esc.
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	_check(esc.is_action(&"pause") and esc.is_action(&"ui_cancel"), "the test key is both pause and ui_cancel")
	root.push_input(esc)
	await process_frame
	_check(flow._view == flow.View.WORLD, "Esc closes the panel and returns to the world")
	_check(not panel.visible, "the panel is hidden after Esc")
	_check(flow._view != flow.View.PAUSE and not flow._pause.visible, "the same Esc does not also open the pause menu")
	_finish(app)


func _price_of(flow: Node, product: StringName) -> int:
	for entry: Dictionary in flow._inventory.get_products(&"ntronix", flow.progression.get_stage()):
		if entry["id"] == product:
			return int(entry["price"])
	return 0


func _finish(app: Node) -> void:
	app.free()
	await process_frame
	await process_frame
	if FileAccess.file_exists(_save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_save_path))
	if _failures == 0:
		print("PASS test_sell_flow: the counter sells owned assets at 50 % and Esc closes only the panel.")
		quit(0)
		return
	push_error("FAIL test_sell_flow: %d checks failed" % _failures)
	quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL test_sell_flow: %s" % message)
