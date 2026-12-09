extends SceneTree
## Headless test of the shop playground: simulated exhibitors, balance stub, label,
## hold-to-buy and the sell panel wired the way R1 would.
## Run: godot --headless --path . -s res://game/presentation/shop/tests/test_shop_playground.gd

const PLAYGROUND_PATH := "res://game/presentation/shop/shop_playground.tscn"
const HOLD := 0.3  # hold time used by the test, in seconds

var _failures: int = 0
var _playground: Control


func _initialize() -> void:
	var playground: Control = (load(PLAYGROUND_PATH) as PackedScene).instantiate()
	_playground = playground
	var box := Control.new()
	box.size = Vector2(1920, 1080)
	root.add_child(box)
	box.add_child(playground)
	await _settle()
	var shop: Control = playground.get_node("%Shop")
	var sell: Control = playground.get_node("%SellPanel")
	var stub: Node = playground.get_node("%Stub")
	shop.hold_seconds = HOLD

	print("- exhibitors show their label (keys 1-4 or the cursor)")
	_check(not shop.is_prompt_visible() and not sell.visible, "the floor starts with no label and no panel")
	_push_key(KEY_1)
	await _settle()
	var stand: Rect2 = playground.get_node("%Exhibitor1").get_global_rect()
	var card: Rect2 = shop.get_node("%Prompt").get_global_rect()
	_check(shop.get_prompt_item_id() == &"silla" and shop.get_prompt_state() == &"available", "1 shows the label of the first exhibitor")
	_check(card.end.y <= stand.position.y + 1.0 and absf(card.get_center().x - stand.get_center().x) < 2.0, "the label sits over its exhibitor")
	_check(shop.get_node("%PromptPrice").text == "40 lukas", "with the price of the stub data")
	_mouse_to(playground.get_node("%Exhibitor2").get_global_rect().get_center())
	await _settle()
	_check(shop.get_prompt_item_id() == &"celular", "the cursor over the second exhibitor shows its label")
	_check(shop.get_prompt_state() == &"insufficient_balance" and shop.get_node("%PromptStatus").text == "Saldo insuficiente", "500 lukas with 200: saldo insuficiente on the label")
	_mouse_to(Vector2(1900, 1060))
	await _settle()
	_check(not shop.is_prompt_visible(), "moving the cursor away hides it")
	_push_key(KEY_3)
	await _settle()
	_check(shop.get_prompt_item_id() == &"mesa" and shop.get_prompt_state() == &"locked", "the third exhibitor is locked at Freelancer")
	_push_key(KEY_4)
	await _settle()
	_check(shop.get_prompt_item_id() == &"torre" and shop.get_prompt_state() == &"locked" and not shop.get_node("%PromptStatus").visible, "the fourth is locked too, with no lock line")

	print("- buying by holding the interact button")
	_push_key(KEY_4)
	await _hold_interact(HOLD * 1.6)
	_check(stub.balance == 200 and shop.get_hold_progress() == 0.0, "holding the interact button on a locked item buys nothing")
	_push_key(KEY_2)
	await _hold_interact(HOLD * 1.6)
	_check(stub.balance == 200, "holding the interact button without balance buys nothing")
	_push_key(KEY_1)
	await _settle()
	await _hold_interact(HOLD * 0.4)
	_check(stub.balance == 200 and shop.get_notice() == "", "a short hold on an available item buys nothing")
	_interact_press(true)
	await create_timer(HOLD * 0.5).timeout
	_check(shop.is_holding() and shop.get_hold_progress() > 0.0, "holding the interact button fills the button")
	await create_timer(HOLD).timeout
	_interact_press(false)
	await _settle()
	_check(stub.balance == 160 and shop.get_notice() == "Compraste Silla.", "when full it buys: the stub charges 40 and the notice confirms it")
	playground.get_node("%Poor").pressed.emit()
	await _settle()
	_check(shop.get_prompt_state() == &"insufficient_balance", "with 10 lukas the open label turns to saldo insuficiente")
	await _hold_interact(HOLD * 1.6)
	_check(stub.balance == 10, "and holding the interact button changes nothing")
	playground.get_node("%Rich").pressed.emit()
	playground.get_node("%NextStage").pressed.emit()
	_push_key(KEY_3)
	await _settle()
	_check(shop.get_prompt_state() == &"available", "at Startup the third exhibitor unlocks")
	var pauses: int = playground.get_pause_count()
	_push_key(KEY_ESCAPE)
	await _settle()
	_check(playground.get_pause_count() == pauses + 1 and stub.balance == 10000, "with the label, Esc pauses and buys nothing")

	print("- selling at the counter")
	_push_key(KEY_5)
	await _settle()
	_check(sell.visible and sell.get_asset_ids().has(&"asset_200") and not shop.is_prompt_visible(), "5 opens the sell panel; the lamp cost 200")
	_check(sell.get_asset_row(&"asset_200").get_node("%Price").text == "100 lukas", "it offers 100 for it")
	stub.set_balance(0)
	sell.hold_seconds = HOLD
	sell.get_asset_row(&"asset_200").set_hold_seconds(HOLD)
	_push_key_down(KEY_ENTER, true)
	await create_timer(HOLD * 1.6).timeout
	_push_key_down(KEY_ENTER, false)
	await _settle()
	_check(stub.balance == 100 and sell.get_node("%Balance").text == "100 lukas", "selling the 200-luka asset adds 100")
	_check(not sell.get_asset_ids().has(&"asset_200") and sell.get_notice() == "Vendiste Lámpara.", "the asset leaves and the notice names it")
	_push_key(KEY_1)
	await _settle()
	_check(not shop.is_prompt_visible(), "while selling, the exhibitors do not answer")
	pauses = playground.get_pause_count()
	_push_key(KEY_ESCAPE)
	await _settle()
	_check(not sell.visible and playground.get_pause_count() == pauses, "Esc closes the panel without pausing")
	_push_key(KEY_ESCAPE)
	await _settle()
	_check(playground.get_pause_count() == pauses + 1, "with the panel closed Esc pauses again")

	print("- layout of the playground")
	for box_size in [Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1200)]:
		box.size = box_size
		await _settle()
		var area := Rect2(Vector2.ZERO, box_size)
		var inside: bool = true
		for node_name in ["%Exhibitor1", "%Exhibitor2", "%Exhibitor3", "%Exhibitor4", "%Counter", "%Tools", "%Help"]:
			inside = inside and area.encloses(playground.get_node(node_name).get_global_rect())
		_check(inside, "%s: exhibitors, counter and tools fit" % box_size)
		var tools: Rect2 = playground.get_node("%Tools").get_global_rect()
		_check(not tools.intersects(playground.get_node("%Exhibitor1").get_global_rect()), "%s: the tools do not cover the exhibitors" % box_size)
	box.free()
	if _failures == 0:
		print("test_shop_playground: all checks passed")
	quit(0 if _failures == 0 else 1)


func _settle() -> void:
	for i in 3:
		await process_frame


func _mouse_to(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)


## Holds the interact action as R1 would after the right click reaches the label.
func _interact_press(pressed: bool) -> void:
	if pressed:
		_playground._interact()
		Input.action_press(&"interact")
	else:
		Input.action_release(&"interact")


func _hold_interact(seconds: float) -> void:
	_interact_press(true)
	await create_timer(seconds).timeout
	_interact_press(false)
	await _settle()


func _push_key_down(keycode: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = pressed
	root.push_input(event)


func _push_key(keycode: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		root.push_input(event)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
