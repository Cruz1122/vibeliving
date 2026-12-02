extends SceneTree
## Headless tests for the purchase label (docs/contracts/presentation_shop.md).
## Run: godot --headless --path . -s res://game/presentation/shop/tests/test_shop.gd

const THEME_PATH := "res://game/presentation/theme/vibeliving_theme.tres"
const SHOP_PATH := "res://game/presentation/shop/shop.tscn"
const VIEW_FILES: PackedStringArray = [
	"res://game/presentation/shop/shop.tscn",
	"res://game/presentation/shop/sell_panel.tscn",
	"res://game/presentation/shop/scenes/shop_row.tscn",
	"res://game/presentation/shop/scripts/shop.gd",
	"res://game/presentation/shop/scripts/sell_panel.gd",
	"res://game/presentation/shop/scripts/shop_row.gd",
]
const SIZES: Array[Vector2] = [Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1200)]

var _failures: int = 0
var _purchases: Array[StringName] = []
var _cancels: Array[StringName] = []
var _confirm_open_on_emit: Array[bool] = []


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
	await _test_label_shows_data()
	await _test_label_follows_object()
	await _test_locked_item()
	await _test_insufficient_balance()
	await _test_purchase_flow()
	await _test_results()
	await _test_confirm_vs_world_changes()
	await _test_escape()
	await _test_keyboard()
	await _test_mouse()
	await _test_state_before_ready()
	await _test_invalid_data()
	await _test_layout()
	if _failures == 0:
		print("test_shop: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_label_shows_data() -> void:
	print("- the label shows name, price, level and the action, from the received data")
	var shop: Control = await _open()
	_check(shop.theme == load(THEME_PATH), "the scene uses the shared theme")
	_check(not shop.is_prompt_visible() and not shop.get_node("%Prompt").visible, "nothing shows until R1 asks")
	shop.show_item_prompt(&"tower", _tower(), Vector2(900, 600))
	await process_frame
	_check(shop.is_prompt_visible() and shop.get_prompt_item_id() == &"tower", "show_item_prompt shows the label of that item")
	_check(shop.get_node("%PromptName").text == "Torre de prueba", "the label shows the name")
	_check(shop.get_node("%PromptPrice").text == "9.000 lucas", "the price is in lucas, thousands with a dot")
	_check(shop.get_node("%PromptTag").visible and shop.get_node("%PromptTag").text == "Nivel 3", "the optional level is shown")
	_check(shop.get_node("%PromptAction").visible and shop.get_node("%PromptKey").text == "E" and shop.get_node("%PromptActionText").text == "Comprar", "the action reads E · Comprar")
	_check(shop.get_action_text() == "E · Comprar", "the action text is E · Comprar")
	_check(not shop.get_node("%PromptStatus").visible and shop.get_prompt_state() == &"available", "an available item has no warning line")
	var data := _tower()
	data.erase("level")
	data["price"] = 41
	shop.show_item_prompt(&"tower", data, Vector2(900, 600))
	_check(shop.get_node("%PromptPrice").text == "41 lucas" and not shop.get_node("%PromptTag").visible, "changing the data changes the label")
	shop.hide_item_prompt()
	_check(not shop.is_prompt_visible() and not shop.get_node("%Prompt").visible and shop.get_prompt_item_id() == &"", "hide_item_prompt hides it")
	for path in VIEW_FILES:
		if not FileAccess.file_exists(path):
			_check(false, "%s exists" % path.get_file())
			continue
		var source: String = FileAccess.get_file_as_string(path).to_lower()
		for word in ["papas", "speedmin", "human", "wastestation", "vaper", "ntronix", "silla", "9000", "lámpara"]:
			_check(not source.contains(word), "%s has no catalog data (%s)" % [path.get_file(), word])
	shop.free()


func _test_label_follows_object() -> void:
	print("- the label sits over the object and stays on screen")
	var box: Control = _box(Vector2(1920, 1080))
	var shop: Control = await _open(box)
	var point := Vector2(960, 600)
	shop.show_item_prompt(&"snack", _snack(), point)
	await _settle()
	var card: Rect2 = shop.get_node("%Prompt").get_global_rect()
	_check(card.end.y <= point.y and card.end.y >= point.y - 60.0, "the label sits just above the object (%s)" % card)
	_check(absf(card.get_center().x - point.x) < 2.0, "and it is centered on it")
	var pointer: Rect2 = shop.get_node("%PromptPointer").get_global_rect()
	_check(shop.get_node("%PromptPointer").visible and pointer.position.y >= card.end.y - 2.0 and pointer.end.y <= point.y + 1.0, "a pointer joins label and object")
	shop.show_item_prompt(&"snack", _snack(), Vector2(1200, 640))
	await _settle()
	_check(absf(shop.get_node("%Prompt").get_global_rect().get_center().x - 1200.0) < 2.0, "calling it again with a new point moves it (follows the object)")
	shop.show_item_prompt(&"snack", _snack(), Vector2(960, 20))
	await _settle()
	card = shop.get_node("%Prompt").get_global_rect()
	_check(card.position.y >= 20.0 and Rect2(Vector2.ZERO, box.size).encloses(card), "near the top it flips below the object")
	for corner in [Vector2(0, 0), Vector2(1920, 0), Vector2(0, 1080), Vector2(1920, 1080), Vector2(-300, 500), Vector2(2400, 1400)]:
		shop.show_item_prompt(&"snack", _snack(), corner)
		await _settle()
		_check(Rect2(Vector2.ZERO, box.size).encloses(shop.get_node("%Prompt").get_global_rect()), "at %s the label stays inside the screen" % corner)
	box.free()


func _test_locked_item() -> void:
	print("- an item of a later stage is locked, said with text and an icon")
	var shop: Control = await _open()
	shop.show_item_prompt(&"tower", _tower(true), Vector2(900, 600))
	await process_frame
	_check(shop.get_prompt_state() == &"locked", "state is locked")
	_check(shop.get_node("%PromptStatus").visible and shop.get_node("%PromptStatusText").text == "Disponible desde la etapa Enterprise", "the label says which stage opens it")
	_check(shop.get_node("%PromptStatusIcon").kind == &"lock", "with a padlock, not only a color")
	_check(not shop.get_node("%PromptAction").visible, "the buy action is not offered")
	_check(not shop.open_purchase_confirm() and not shop.is_confirm_open(), "E does not open the confirmation")
	_check(_purchases.is_empty() and _cancels.is_empty(), "nothing is emitted")
	var data := _tower(true)
	data["lock_reason"] = "Ya no queda ninguna."
	shop.show_item_prompt(&"tower", data, Vector2(900, 600))
	_check(shop.get_node("%PromptStatusText").text == "Ya no queda ninguna.", "a received lock reason wins over the stage text")
	shop.show_item_prompt(&"tower", _tower(false), Vector2(900, 600))
	_check(shop.get_prompt_state() == &"available" and shop.get_node("%PromptAction").visible, "unlocking in the data offers the purchase")
	shop.free()


func _test_insufficient_balance() -> void:
	print("- insufficient balance shows on the label and nothing changes")
	var shop: Control = await _open()
	var data := _snack()
	data["affordable"] = false
	shop.show_item_prompt(&"snack", data, Vector2(900, 600))
	await process_frame
	_check(shop.get_prompt_state() == &"insufficient_balance", "state is insufficient_balance")
	_check(shop.get_node("%PromptStatus").visible and shop.get_node("%PromptStatusText").text == "Saldo insuficiente", "the label says Saldo insuficiente")
	_check(shop.get_node("%PromptStatusIcon").kind == &"warning", "with a warning icon, not only a color")
	_check(shop.get_node("%PromptPrice").text == "137 lucas", "the price is still shown")
	_check(not shop.open_purchase_confirm() and _purchases.is_empty() and _cancels.is_empty(), "E does not buy and emits nothing")
	var both := _tower(true)
	both["affordable"] = false
	shop.show_item_prompt(&"tower", both, Vector2(900, 600))
	_check(shop.get_prompt_state() == &"locked", "a locked item reads locked even without balance")
	shop.free()


func _test_purchase_flow() -> void:
	print("- E opens a small yes/no confirmation; yes emits purchase_requested(item_id)")
	var shop: Control = await _open()
	_check(not shop.open_purchase_confirm(), "with no label there is nothing to confirm")
	shop.show_item_prompt(&"snack", _snack(), Vector2(900, 600))
	await process_frame
	_check(shop.open_purchase_confirm(), "open_purchase_confirm returns true on an available item")
	await process_frame
	_check(shop.is_confirm_open() and shop.get_node("%Confirm").visible and shop.get_confirm_item_id() == &"snack", "the confirmation shows")
	_check(not shop.get_node("%Prompt").visible, "it takes the place of the label")
	var text: String = shop.get_node("%ConfirmText").text
	_check(text.contains("Papas de prueba") and text.contains("137 lucas"), "it names the item and its price (%s)" % text)
	_check(shop.get_node("%ConfirmYes").text == "Sí" and shop.get_node("%ConfirmNo").text == "No", "the answers are Sí and No")
	_check(shop.get_node("%ConfirmYes").has_focus(), "Sí has the focus")
	_check(_purchases.is_empty(), "opening emits nothing")
	_check(shop.open_purchase_confirm() and _cancels.is_empty(), "pressing E again keeps the same confirmation")
	await _click(shop.get_node("%ConfirmNo"))
	_check(not shop.is_confirm_open() and _purchases.is_empty() and _cancels == [&"snack"], "No closes it and emits purchase_cancelled once")
	_check(shop.get_node("%Prompt").visible, "the label comes back")
	shop.open_purchase_confirm()
	await process_frame
	await _click(shop.get_node("%ConfirmYes"))
	_check(_purchases == [&"snack"] and _cancels == [&"snack"], "Sí emits purchase_requested(&\"snack\") once")
	_check(_confirm_open_on_emit == [false], "the confirmation is closed before the signal")
	_check(shop.get_notice() == "", "without an answer no notice shows")
	shop.hide()
	_check(_cancels == [&"snack"], "hiding with no confirmation emits nothing")
	shop.show()
	shop.open_purchase_confirm()
	shop.hide()
	_check(not shop.is_confirm_open() and _cancels == [&"snack", &"snack"], "hiding the scene cancels an open confirmation")
	shop.free()


func _test_results() -> void:
	print("- the answer of R2 shows as a short notice next to the label")
	var shop: Control = await _open()
	shop.notice_seconds = 0.3
	shop.show_item_prompt(&"snack", _snack(), Vector2(900, 600))
	shop.show_purchase_result(&"snack", true)
	await _settle()
	_check(shop.get_notice() == "Compraste Papas de prueba." and not shop.is_notice_error(), "an accepted purchase is announced")
	_check(shop.get_node("%Notice").visible and shop.get_node("%NoticeIcon").kind == &"check", "with a check icon")
	var notice: Rect2 = shop.get_node("%Notice").get_global_rect()
	_check(not notice.intersects(shop.get_node("%Prompt").get_global_rect()), "the notice does not cover the label")
	_check(notice.get_center().distance_to(Vector2(900, 600)) < 400.0, "and it sits next to it")
	shop.show_purchase_result(&"snack", false, &"insufficient_balance")
	_check(shop.get_notice() == "Saldo insuficiente para Papas de prueba." and shop.is_notice_error(), "insufficient balance has its text")
	_check(shop.get_node("%NoticeIcon").kind == &"warning", "and a warning icon")
	shop.show_purchase_result(&"snack", false, &"stage_locked")
	_check(shop.get_notice() == "Papas de prueba aún no está disponible en tu etapa.", "the stage reason has its own text")
	shop.show_purchase_result(&"snack", false, &"cosmic_rays")
	_check(shop.get_notice() == "No se pudo comprar Papas de prueba.", "an unknown reason still gets a clear notice")
	shop.hide_item_prompt()
	shop.show_purchase_result(&"snack", false, &"insufficient_balance")
	_check(shop.get_notice() == "Saldo insuficiente para Papas de prueba." and shop.get_node("%Notice").visible, "the notice names the item after the label was hidden")
	shop.show_purchase_result(&"ghost", false, &"insufficient_balance")
	_check(shop.get_notice() == "Saldo insuficiente.", "an unknown id still shows the reason")
	await create_timer(0.6).timeout
	_check(not shop.get_node("%Notice").visible and shop.get_notice() == "", "the notice goes away by itself")
	shop.free()


func _test_confirm_vs_world_changes() -> void:
	print("- the confirmation and the label are independent")
	var shop: Control = await _open()
	shop.show_item_prompt(&"snack", _snack(), Vector2(900, 600))
	shop.open_purchase_confirm()
	shop.hide_item_prompt()
	_check(shop.is_confirm_open() and _cancels.is_empty(), "hiding the label (R1 locks the player) keeps the confirmation")
	await _click(shop.get_node("%ConfirmYes"))
	_check(_purchases == [&"snack"] and not shop.get_node("%Prompt").visible, "it can still be confirmed, and the label stays hidden")
	shop.show_item_prompt(&"snack", _snack(), Vector2(900, 600))
	shop.open_purchase_confirm()
	shop.show_item_prompt(&"tower", _tower(), Vector2(300, 600))
	_check(shop.is_confirm_open() and shop.get_confirm_item_id() == &"snack", "another label behind does not change what is being confirmed")
	shop.show_item_prompt(&"snack", _snack(), Vector2(900, 600))
	_check(shop.is_confirm_open(), "the same data again keeps it open")
	var changed := _snack()
	changed["price"] = 999
	shop.show_item_prompt(&"snack", changed, Vector2(900, 600))
	_check(not shop.is_confirm_open() and _cancels == [&"snack"] and _purchases == [&"snack"], "if its price changes while confirming, it closes and emits purchase_cancelled")
	shop.open_purchase_confirm()
	var locked := _snack()
	locked["locked"] = true
	shop.show_item_prompt(&"snack", locked, Vector2(900, 600))
	_check(not shop.is_confirm_open() and _cancels.size() == 2, "if it locks while confirming, it closes too")
	shop.free()


func _test_escape() -> void:
	print("- Esc cancels the confirmation without pausing; with only the label, Esc pauses")
	var parent := Node.new()
	var before := PauseProbe.new()
	var after := PauseProbe.new()
	root.add_child(parent)
	parent.add_child(before)
	var shop: Control = await _open(parent)
	parent.add_child(after)
	shop.show_item_prompt(&"snack", _snack(), Vector2(900, 600))
	_push_key(KEY_ESCAPE)
	await process_frame
	_check(before.hits > 0 and after.hits > 0 and shop.is_prompt_visible(), "the label alone does not take Esc: the game pauses")
	before.hits = 0
	after.hits = 0
	shop.open_purchase_confirm()
	_push_key(KEY_ESCAPE)
	await process_frame
	_check(not shop.is_confirm_open() and _cancels == [&"snack"] and _purchases.is_empty(), "Esc cancels the confirmation")
	_check(before.hits == 0 and after.hits == 0 and not paused, "and it never reaches the pause")
	shop.open_purchase_confirm()
	_push_key(KEY_ESCAPE, true)
	await process_frame
	_check(shop.is_confirm_open() and before.hits == 0, "a held Esc (echo) does not cancel and does not leak")
	for action in [&"ui_back", &"ui_cancel", &"pause"]:
		shop.open_purchase_confirm()
		var event := InputEventAction.new()
		event.action = action
		event.pressed = true
		root.push_input(event)
		await process_frame
		_check(not shop.is_confirm_open() and before.hits == 0 and after.hits == 0, "%s cancels too, without leaking" % action)
	parent.free()


func _test_keyboard() -> void:
	print("- keyboard")
	var shop: Control = await _open()
	shop.show_item_prompt(&"snack", _snack(), Vector2(900, 600))
	shop.open_purchase_confirm()
	await process_frame
	for key in [KEY_TAB, KEY_RIGHT, KEY_DOWN, KEY_LEFT, KEY_UP]:
		_push_key(key)
		await process_frame
		var owner: Control = root.gui_get_focus_owner()
		_check(owner != null and shop.get_node("%Confirm").is_ancestor_of(owner), "%s keeps the focus in the confirmation" % OS.get_keycode_string(key))
	shop.get_node("%ConfirmNo").grab_focus()
	_push_key(KEY_ENTER)
	await process_frame
	_check(_cancels == [&"snack"] and _purchases.is_empty(), "Enter on No cancels")
	shop.open_purchase_confirm()
	await process_frame
	_push_key(KEY_ENTER)
	await process_frame
	_check(_purchases == [&"snack"], "Enter on Sí buys")
	_check(root.gui_get_focus_owner() == null or not shop.is_ancestor_of(root.gui_get_focus_owner()), "after closing, the label keeps no focus (the world gets the keys)")
	shop.set_reduce_motion(true)
	_check(shop.get_node("%ConfirmYes").reduce_motion and shop.get_node("%ConfirmNo").reduce_motion, "reduce motion reaches the buttons")
	shop.free()


func _test_mouse() -> void:
	print("- the label never blocks the world; the confirmation takes its clicks")
	var clicked: Array[int] = [0]
	var behind := Button.new()
	behind.size = Vector2(1920, 1080)
	behind.pressed.connect(func() -> void: clicked[0] += 1)
	root.add_child(behind)
	var shop: Control = await _open()
	_check(shop.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the layer ignores the mouse")
	shop.show_item_prompt(&"snack", _snack(), Vector2(900, 600))
	await _settle()
	await _click_at(shop.get_node("%Prompt").get_global_rect().get_center())
	await _click_at(Vector2(30, 30))
	_check(clicked[0] == 2, "clicks on the label or the empty layer reach what is behind")
	shop.open_purchase_confirm()
	await _settle()
	var confirm: Rect2 = shop.get_node("%Confirm").get_global_rect()
	_check(confirm.size.x <= 720.0 and confirm.size.y <= 360.0, "the confirmation is small (%s)" % confirm.size)
	await _click_at(confirm.position + Vector2(12, 12))
	_check(clicked[0] == 2 and shop.is_confirm_open(), "a click on the confirmation panel does not go through")
	behind.free()
	shop.free()


func _test_state_before_ready() -> void:
	print("- methods work before the node is in the tree")
	var shop: Control = (load(SHOP_PATH) as PackedScene).instantiate()
	shop.show_item_prompt(&"tower", _tower(true), Vector2(400, 400))
	shop.set_reduce_motion(true)
	root.add_child(shop)
	await process_frame
	_check(shop.get_node("%Prompt").visible and shop.get_node("%PromptStatusText").text == "Disponible desde la etapa Enterprise", "the label set before _ready is shown")
	shop.free()
	shop = (load(SHOP_PATH) as PackedScene).instantiate()
	root.add_child(shop)
	await process_frame
	_check(not shop.get_node("%Prompt").visible and not shop.get_node("%Confirm").visible and not shop.get_node("%Notice").visible, "the scene opens alone, empty")
	shop.free()


func _test_invalid_data() -> void:
	print("- invalid data (the WARNING lines below are expected)")
	var shop: Control = await _open()
	shop.show_item_prompt(&"", _snack(), Vector2(400, 400))
	_check(not shop.is_prompt_visible(), "an empty id shows nothing")
	for bad_price in [-5, "15", null, 2.5]:
		var data := _snack()
		data["price"] = bad_price
		shop.show_item_prompt(&"snack", data, Vector2(400, 400))
		_check(not shop.is_prompt_visible(), "price %s shows nothing" % [bad_price])
	var no_lock := _snack()
	no_lock.erase("locked")
	shop.show_item_prompt(&"snack", no_lock, Vector2(400, 400))
	_check(shop.get_prompt_state() == &"locked" and not shop.open_purchase_confirm(), "without `locked` it shows locked (safe side)")
	var no_name := _snack()
	no_name.erase("display_name")
	shop.show_item_prompt(&"snack", no_name, Vector2(400, 400))
	_check(shop.get_node("%PromptName").text == "snack", "without a name the id is shown")
	shop.free()


func _test_layout() -> void:
	print("- layout")
	for box_size in SIZES:
		var box: Control = _box(box_size)
		var shop: Control = await _open(box)
		var area := Rect2(box.global_position, box_size)
		_check(shop.get_global_rect().is_equal_approx(area), "%s: the layer fills its container" % box_size)
		var long := _tower(true)
		long["display_name"] = "Producto con un nombre bastante largo para la etiqueta"
		long["min_stage"] = &"enterprise"
		long["price"] = 99999
		shop.show_item_prompt(&"long", long, Vector2(box_size.x - 10, 8))
		shop.show_purchase_result(&"long", false, &"insufficient_balance")
		await _settle()
		var card: Rect2 = shop.get_node("%Prompt").get_global_rect()
		_check(area.encloses(card), "%s: a long label in a corner fits (%s)" % [box_size, card])
		_check(card.size.x <= 520.0, "%s: the label stays small (%s)" % [box_size, card.size])
		_check(area.encloses(shop.get_node("%Notice").get_global_rect()), "%s: the notice fits" % box_size)
		for label_path in ["%PromptName", "%PromptStatusText", "%PromptPrice"]:
			_check(card.encloses(shop.get_node(label_path).get_global_rect()), "%s: %s stays inside the label" % [box_size, label_path])
		long["locked"] = false
		shop.show_item_prompt(&"long", long, Vector2(10, box_size.y - 4))
		shop.open_purchase_confirm()
		await _settle()
		var confirm: Rect2 = shop.get_node("%Confirm").get_global_rect()
		_check(area.encloses(confirm), "%s: the confirmation fits (%s)" % [box_size, confirm])
		_check(confirm.encloses(shop.get_node("%ConfirmYes").get_global_rect()) and confirm.encloses(shop.get_node("%ConfirmNo").get_global_rect()), "%s: its buttons stay inside" % box_size)
		for label in shop.find_children("*", "Label", true, false):
			if (label as Label).get_theme_font_size(&"font_size") < 24:
				_check(false, "%s: %s is smaller than 24 px" % [box_size, label.name])
		box.free()


func _open(parent: Node = null) -> Control:
	_purchases.clear()
	_cancels.clear()
	_confirm_open_on_emit.clear()
	var shop: Control = (load(SHOP_PATH) as PackedScene).instantiate()
	(parent if parent != null else root as Node).add_child(shop)
	shop.purchase_requested.connect(func(id: StringName) -> void:
		_purchases.append(id)
		_confirm_open_on_emit.append(shop.is_confirm_open()))
	shop.purchase_cancelled.connect(func(id: StringName) -> void: _cancels.append(id))
	await process_frame
	await process_frame
	return shop


func _box(box_size: Vector2) -> Control:
	var box := Control.new()
	box.size = box_size
	root.add_child(box)
	return box


func _snack() -> Dictionary:
	return {"display_name": "Papas de prueba", "price": 137, "min_stage": &"freelancer", "locked": false}


func _tower(locked: bool = false) -> Dictionary:
	return {"display_name": "Torre de prueba", "price": 9000, "level": 3, "min_stage": &"enterprise", "locked": locked}


func _settle() -> void:
	for i in 3:
		await process_frame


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
