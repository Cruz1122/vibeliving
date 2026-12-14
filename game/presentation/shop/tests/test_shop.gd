extends SceneTree
## Headless tests for the purchase label (docs/contracts/presentation_shop.md).
## Run: godot --headless --path . -s res://game/presentation/shop/tests/test_shop.gd

const THEME_PATH := "res://game/presentation/theme/vibeliving_theme.tres"
const SHOP_PATH := "res://game/presentation/shop/shop.tscn"
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const VIEW_FILES: PackedStringArray = [
	"res://game/presentation/shop/shop.tscn",
	"res://game/presentation/shop/sell_panel.tscn",
	"res://game/presentation/shop/scenes/shop_row.tscn",
	"res://game/presentation/shop/scenes/hold_button.tscn",
	"res://game/presentation/shop/scripts/shop.gd",
	"res://game/presentation/shop/scripts/sell_panel.gd",
	"res://game/presentation/shop/scripts/shop_row.gd",
	"res://game/presentation/shop/scripts/hold_button.gd",
]
const SIZES: Array[Vector2] = [Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1200)]
const HOLD := 0.3  # hold time used by the tests, in seconds

var _failures: int = 0
var _purchases: Array[StringName] = []
var _holding_on_emit: Array[bool] = []


## Stands for R1's pause: records every Esc that gets past the shop.
class PauseProbe extends Node:
	var hits: int = 0

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed(&"pause"):
			hits += 1


func _initialize() -> void:
	if not ResourceLoader.exists(SHOP_PATH):
		printerr("  FAIL shop.tscn exists")
		quit(1)
		return
	await _test_label_shows_data()
	await _test_label_is_text_over_the_world()
	await _test_label_follows_object()
	await _test_locked_item()
	await _test_insufficient_balance()
	await _test_owned_item()
	await _test_hold_buys()
	await _test_release_cancels()
	await _test_hold_vs_world_changes()
	await _test_results()
	await _test_invalid_warns_once()
	await _test_escape()
	await _test_mouse()
	await _test_state_before_ready()
	await _test_invalid_data()
	await _test_layout()
	Input.action_release(&"interact")
	if _failures == 0:
		print("test_shop: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_label_shows_data() -> void:
	print("- the label shows only the name, the price in words (no dollar badge) and the hold button, from the received data")
	var shop: Control = await _open()
	_check(shop.theme == load(THEME_PATH), "the scene uses the shared theme")
	_check(not shop.is_prompt_visible() and not shop.get_node("%Prompt").visible, "nothing shows until R1 asks")
	shop.show_item_prompt(&"tower", _tower(), Vector2(900, 600))
	await process_frame
	_check(shop.is_prompt_visible() and shop.get_prompt_item_id() == &"tower", "show_item_prompt shows the label of that item")
	_check(shop.get_node("%PromptName").text == "Torre de prueba", "the label shows the name")
	_check(shop.get_node("%PromptPrice").text == "9 palos", "the price uses the normalized palo/luca scale")
	_check(shop.get_node_or_null("%PromptCurrency") == null, "no \"$\" badge goes with the price (UX-D2)")
	_check(not shop.get_node("%PromptPrice").text.contains("$"), "the price carries no \"$\"")
	var button: Control = shop.get_node("%PromptAction")
	_check(button.visible and button.get_text() == "Mantén E para comprar" and button.is_enabled(), "the button reads Mantén E para comprar")
	_check(shop.get_action_text() == "Mantén E para comprar", "get_action_text says the same")
	_check(not shop.get_node("%PromptStatus").visible and shop.get_prompt_state() == &"available", "an available item has no status line")
	var visible_labels: Array[String] = []
	for label: Label in shop.get_node("%Prompt").find_children("*", "Label", true, false):
		if label.is_visible_in_tree():
			visible_labels.append(label.text)
	_check(visible_labels == ["Torre de prueba", "9 palos", "Mantén", "E", "para comprar"], "nothing else is written: no level, no extra lines (%s)" % [visible_labels])
	var data := _tower()
	data["price"] = 41
	shop.show_item_prompt(&"tower", data, Vector2(900, 600))
	_check(shop.get_node("%PromptPrice").text == "41 lucas", "changing the data changes the label")
	shop.hide_item_prompt()
	_check(not shop.is_prompt_visible() and not shop.get_node("%Prompt").visible and shop.get_prompt_item_id() == &"", "hide_item_prompt hides it")
	for path in VIEW_FILES:
		if not FileAccess.file_exists(path):
			_check(false, "%s exists" % path.get_file())
			continue
		var source: String = FileAccess.get_file_as_string(path).to_lower()
		for word in ["papas", "speedmin", "wastestation", "vaper", "ntronix", "silla", "9000", "lámpara"]:
			_check(not source.contains(word), "%s has no catalog data (%s)" % [path.get_file(), word])
	var script_source: String = FileAccess.get_file_as_string("res://game/presentation/shop/scripts/shop.gd")
	_check(script_source.contains("@export var hold_seconds") and script_source.contains("# PROVISIONAL (R5: tiempo de mantener"), "the hold time is a PROVISIONAL export")
	shop.free()


func _test_label_is_text_over_the_world() -> void:
	print("- no panel behind the label: text with a soft shadow, short palette, no alert colors")
	var shop: Control = await _open()
	var prompt: Control = shop.get_node("%Prompt")
	_check(not prompt is PanelContainer and not prompt.has_theme_stylebox_override(&"panel"), "the label has no panel")
	_check(not shop.has_node("%Confirm") and not shop.has_node("%PromptPointer"), "no confirmation and no pointer: one single step")
	for state in [_snack(), _short(), _tower(true)]:
		shop.show_item_prompt(&"x", state, Vector2(900, 600))
		await process_frame
		for label: Label in shop.find_children("*", "Label", true, false):
			if not label.is_visible_in_tree():
				continue
			var color: Color = label.get_theme_color(&"font_color")
			_check(color.is_equal_approx(Palette.TEXT) or color.is_equal_approx(Palette.TEXT_MUTED), "%s is TEXT or TEXT_MUTED (%s)" % [label.name, color])
			_check(label.get_theme_constant(&"outline_size") == 0, "%s has no dark outline" % label.name)
			var shadow: Color = label.get_theme_color(&"font_shadow_color")
			_check(shadow.a > 0.0 and shadow.a <= 0.7 and label.get_theme_constant(&"shadow_offset_y") <= 3, "%s has a soft shadow (%s)" % [label.name, shadow])
	var fill: Color = shop.get_node("%PromptAction")._fill.bg_color
	_check(Color(fill, 1.0).is_equal_approx(Palette.ACCENT) and fill.a <= 0.4, "the fill is a faint action green (%s)" % fill)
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
	print("- an item of a later stage writes no lock line; its button is dimmed and does not fill")
	var shop: Control = await _open()
	shop.show_item_prompt(&"tower", _tower(true), Vector2(900, 600))
	await process_frame
	_check(shop.get_prompt_state() == &"locked", "state is locked")
	_check(not shop.get_node("%PromptStatus").visible, "no \"Disponible desde la etapa\" line (team review of 2/12)")
	_check(shop.get_node("%PromptName").text == "Torre de prueba" and shop.get_node("%PromptPrice").text == "9 palos", "name and price stay")
	_check(not shop.get_node("%PromptAction").is_enabled(), "the button is dimmed")
	await _hold_for(shop, HOLD * 2.0)
	_check(_purchases.is_empty() and shop.get_hold_progress() == 0.0 and not shop.is_holding(), "holding E does not fill it and buys nothing")
	var data := _tower(true)
	data["lock_reason"] = "Ya no queda ninguna."
	shop.show_item_prompt(&"tower", data, Vector2(900, 600))
	_check(shop.get_prompt_state() == &"locked" and not shop.get_node("%PromptStatus").visible, "a received lock reason is not written either")
	shop.show_item_prompt(&"tower", _tower(false), Vector2(900, 600))
	_check(shop.get_prompt_state() == &"available" and shop.get_node("%PromptAction").is_enabled() and not shop.get_node("%PromptStatus").visible, "unlocking in the data offers the purchase")
	shop.free()


func _test_insufficient_balance() -> void:
	print("- insufficient balance shows as text on the label and holding buys nothing")
	var shop: Control = await _open()
	shop.show_item_prompt(&"snack", _short(), Vector2(900, 600))
	await process_frame
	_check(shop.get_prompt_state() == &"insufficient_balance", "state is insufficient_balance")
	_check(shop.get_node("%PromptStatus").visible and shop.get_node("%PromptStatus").text == "Saldo insuficiente", "the label says Saldo insuficiente")
	_check(shop.get_node("%PromptPrice").text == "137 lucas", "the price is still shown")
	await _hold_for(shop, HOLD * 2.0)
	_check(_purchases.is_empty() and shop.get_hold_progress() == 0.0, "without balance, holding E does not fill the button and emits nothing")
	var both := _tower(true)
	both["affordable"] = false
	shop.show_item_prompt(&"tower", both, Vector2(900, 600))
	_check(shop.get_prompt_state() == &"locked" and not shop.get_node("%PromptStatus").visible, "a locked item reads locked even without balance, with no line")
	shop.free()


func _test_owned_item() -> void:
	print("- an owned item says Ya lo tienes and cannot be bought again")
	var shop: Control = await _open()
	var data := _snack()
	data["owned"] = true
	shop.show_item_prompt(&"snack", data, Vector2(900, 600))
	await process_frame
	_check(shop.get_prompt_state() == &"owned", "state is owned")
	_check(shop.get_node("%PromptStatus").visible and shop.get_node("%PromptStatus").text == "Ya lo tienes", "the label says Ya lo tienes")
	_check(not shop.get_node("%PromptAction").is_enabled(), "the button is disabled")
	await _hold_for(shop, HOLD * 2.0)
	_check(_purchases.is_empty() and not shop.is_holding(), "holding E buys nothing")
	shop.show_purchase_result(&"snack", false, &"already_owned")
	_check(shop.get_notice() == "Ya tienes Papas de prueba." and shop.is_notice_error(), "the already owned result has its own notice")
	shop.free()


func _test_hold_buys() -> void:
	print("- holding E fills the button and, when full, emits purchase_requested(item_id) once")
	var shop: Control = await _open()
	_check(not shop.start_purchase_hold(), "with no label there is nothing to hold")
	shop.show_item_prompt(&"snack", _snack(), Vector2(900, 600))
	await process_frame
	Input.action_press(&"interact")
	_check(shop.start_purchase_hold() and shop.is_holding(), "start_purchase_hold starts filling an available item")
	_check(shop.start_purchase_hold(), "calling it again keeps the same hold")
	await create_timer(HOLD * 0.5).timeout
	var half: float = shop.get_hold_progress()
	_check(half > 0.15 and half < 0.9 and _purchases.is_empty(), "half way the button is partly full and nothing is emitted (%.2f)" % half)
	await create_timer(HOLD * 0.8).timeout
	_check(_purchases == [&"snack"], "when full it emits purchase_requested(&\"snack\")")
	_check(_holding_on_emit == [false] and shop.get_hold_progress() == 0.0, "the button is already empty when the signal arrives")
	await create_timer(HOLD * 1.5).timeout
	_check(_purchases.size() == 1, "keeping the key down does not buy again")
	Input.action_release(&"interact")
	await process_frame
	Input.action_press(&"interact")
	shop.start_purchase_hold()
	await create_timer(HOLD * 1.5).timeout
	Input.action_release(&"interact")
	_check(_purchases == [&"snack", &"snack"], "a new press and hold buys again")
	_check(shop.get_notice() == "", "without an answer no notice shows")
	shop.free()


func _test_release_cancels() -> void:
	print("- letting go before the end cancels without emitting")
	var shop: Control = await _open()
	shop.show_item_prompt(&"snack", _snack(), Vector2(900, 600))
	await process_frame
	Input.action_press(&"interact")
	shop.start_purchase_hold()
	await create_timer(HOLD * 0.5).timeout
	Input.action_release(&"interact")
	await _settle()
	_check(not shop.is_holding() and shop.get_hold_progress() == 0.0, "releasing E empties the button")
	await create_timer(HOLD).timeout
	_check(_purchases.is_empty(), "and nothing is emitted")
	Input.action_press(&"interact")
	shop.start_purchase_hold()
	await create_timer(HOLD * 0.5).timeout
	shop.stop_purchase_hold()
	await create_timer(HOLD).timeout
	Input.action_release(&"interact")
	_check(_purchases.is_empty() and shop.get_hold_progress() == 0.0, "stop_purchase_hold cancels too")
	shop.start_purchase_hold()
	await create_timer(HOLD * 1.5).timeout
	_check(_purchases.is_empty() and not shop.is_holding(), "a hold started without the key down stops at once")
	shop.free()


func _test_hold_vs_world_changes() -> void:
	print("- the hold ends without buying when the world changes")
	var shop: Control = await _open()
	Input.action_press(&"interact")
	var cases: Dictionary = {
		"hiding the label (the player looked away)": func() -> void: shop.hide_item_prompt(),
		"another item": func() -> void: shop.show_item_prompt(&"tower", _tower(), Vector2(300, 600)),
		"its price changes": func() -> void:
			var changed := _snack()
			changed["price"] = 999
			shop.show_item_prompt(&"snack", changed, Vector2(900, 600)),
		"it runs out of balance": func() -> void: shop.show_item_prompt(&"snack", _short(), Vector2(900, 600)),
		"hiding the scene": func() -> void: shop.hide(),
	}
	for what: String in cases:
		shop.show()
		shop.show_item_prompt(&"snack", _snack(), Vector2(900, 600))
		await process_frame
		shop.start_purchase_hold()
		await create_timer(HOLD * 0.4).timeout
		(cases[what] as Callable).call()
		await create_timer(HOLD).timeout
		_check(_purchases.is_empty() and not shop.is_holding(), "%s: cancelled, nothing emitted" % what)
	shop.show()
	shop.show_item_prompt(&"snack", _snack(), Vector2(900, 600))
	await process_frame
	shop.start_purchase_hold()
	for i in 4:
		shop.show_item_prompt(&"snack", _snack(), Vector2(900 + i * 10, 600))
		await create_timer(HOLD * 0.3).timeout
	_check(_purchases == [&"snack"], "following the object with the same data does not interrupt it")
	Input.action_release(&"interact")
	shop.free()


func _test_results() -> void:
	print("- the answer of R2 shows as a short line of text next to the label")
	var shop: Control = await _open()
	shop.notice_seconds = 0.3
	shop.show_item_prompt(&"snack", _snack(), Vector2(900, 600))
	shop.show_purchase_result(&"snack", true)
	await _settle()
	_check(shop.get_notice() == "Compraste Papas de prueba." and not shop.is_notice_error(), "an accepted purchase is announced")
	var notice: Control = shop.get_node("%Notice")
	_check(notice is Label and notice.visible and notice.text == shop.get_notice(), "as plain text, no box")
	_check(not notice.get_global_rect().intersects(shop.get_node("%Prompt").get_global_rect()), "the notice does not cover the label")
	_check(notice.get_global_rect().get_center().distance_to(Vector2(900, 600)) < 400.0, "and it sits next to it")
	shop.show_purchase_result(&"snack", false, &"insufficient_balance")
	_check(shop.get_notice() == "Saldo insuficiente para Papas de prueba." and shop.is_notice_error(), "insufficient balance has its text")
	_check(notice.get_theme_color(&"font_color").is_equal_approx(Palette.TEXT), "said with words, not with an alert color")
	shop.show_purchase_result(&"snack", false, &"stage_locked")
	_check(shop.get_notice() == "Papas de prueba aún no está disponible en tu etapa.", "the stage reason has its own text")
	shop.show_purchase_result(&"snack", false, &"cosmic_rays")
	_check(shop.get_notice() == "No se pudo comprar Papas de prueba.", "an unknown reason still gets a clear notice")
	shop.hide_item_prompt()
	shop.show_purchase_result(&"snack", false, &"insufficient_balance")
	_check(shop.get_notice() == "Saldo insuficiente para Papas de prueba." and notice.visible, "the notice names the item after the label was hidden")
	shop.show_purchase_result(&"ghost", false, &"insufficient_balance")
	_check(shop.get_notice() == "Saldo insuficiente.", "an unknown id still shows the reason")
	await create_timer(0.6).timeout
	_check(not notice.visible and shop.get_notice() == "", "the notice goes away by itself")
	shop.free()


func _test_escape() -> void:
	print("- the label never takes Esc: the game pauses, also while holding")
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
	_check(before.hits > 0 and after.hits > 0 and shop.is_prompt_visible(), "with the label, Esc reaches the pause")
	Input.action_press(&"interact")
	shop.start_purchase_hold()
	_push_key(KEY_ESCAPE)
	await process_frame
	_check(before.hits > 1 and after.hits > 1, "while holding, Esc reaches the pause too")
	Input.action_release(&"interact")
	parent.free()


func _test_mouse() -> void:
	print("- the label never blocks the world")
	var clicked: Array[int] = [0]
	var behind := Button.new()
	behind.size = Vector2(1920, 1080)
	behind.pressed.connect(func() -> void: clicked[0] += 1)
	root.add_child(behind)
	var shop: Control = await _open()
	_check(shop.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the layer ignores the mouse")
	shop.show_item_prompt(&"snack", _snack(), Vector2(900, 600))
	shop.show_purchase_result(&"snack", true)
	await _settle()
	await _click_at(shop.get_node("%PromptAction").get_global_rect().get_center())
	await _click_at(shop.get_node("%PromptName").get_global_rect().get_center())
	await _click_at(shop.get_node("%Notice").get_global_rect().get_center())
	await _click_at(Vector2(30, 30))
	_check(clicked[0] == 4, "clicks on the label, its button, the notice or the empty layer reach what is behind (%d)" % clicked[0])
	behind.free()
	shop.free()


func _test_state_before_ready() -> void:
	print("- methods work before the node is in the tree")
	var shop: Control = (load(SHOP_PATH) as PackedScene).instantiate()
	shop.show_item_prompt(&"tower", _tower(true), Vector2(400, 400))
	shop.set_reduce_motion(true)
	_check(not shop.start_purchase_hold() and not shop.is_holding() and shop.get_hold_progress() == 0.0, "hold methods are safe before _ready")
	root.add_child(shop)
	await process_frame
	_check(shop.get_node("%Prompt").visible and shop.get_node("%PromptPrice").text == "9 palos" and shop.get_prompt_state() == &"locked" and not shop.get_node("%PromptAction").is_enabled(), "the label set before _ready is shown")
	shop.free()
	shop = (load(SHOP_PATH) as PackedScene).instantiate()
	root.add_child(shop)
	await process_frame
	_check(not shop.get_node("%Prompt").visible and not shop.get_node("%Notice").visible, "the scene opens alone, empty")
	shop.free()


func _test_invalid_warns_once() -> void:
	print("- the same invalid item warns once, not every frame (WARNING lines below are expected)")
	var shop: Control = await _open()
	var bad := _snack()
	bad["price"] = "15"
	for _frame in 5:
		shop.show_item_prompt(&"snack", bad, Vector2(400, 400))
		await process_frame
	_check(shop.get_warning_count() == 1, "five frames of the same invalid data warn once (got %d)" % shop.get_warning_count())
	var other := bad.duplicate()
	other["price"] = -3
	shop.show_item_prompt(&"snack", other, Vector2(400, 400))
	_check(shop.get_warning_count() == 2, "different invalid data warns again")
	shop.show_item_prompt(&"snack", _snack(), Vector2(400, 400))
	shop.show_item_prompt(&"snack", bad, Vector2(400, 400))
	_check(shop.get_warning_count() == 3, "invalid data after a valid frame warns again")
	shop.queue_free()
	await process_frame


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
	_check(shop.get_prompt_state() == &"locked" and not shop.start_purchase_hold(), "without `locked` it shows locked (safe side)")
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
		var long := _tower()
		long["display_name"] = "Producto con un nombre bastante largo para la etiqueta"
		long["affordable"] = false  # the longest label: it has the status line
		long["price"] = 99999
		shop.show_item_prompt(&"long", long, Vector2(box_size.x - 10, 8))
		shop.show_purchase_result(&"long", false, &"insufficient_balance")
		await _settle()
		var card: Rect2 = shop.get_node("%Prompt").get_global_rect()
		_check(area.encloses(card), "%s: a long label in a corner fits (%s)" % [box_size, card])
		_check(card.size.x <= 520.0, "%s: the label stays small (%s)" % [box_size, card.size])
		_check(area.encloses(shop.get_node("%Notice").get_global_rect()), "%s: the notice fits" % box_size)
		for path in ["%PromptName", "%PromptStatus", "%PromptPrice", "%PromptAction"]:
			_check(card.encloses(shop.get_node(path).get_global_rect()), "%s: %s stays inside the label" % [box_size, path])
		for label in shop.find_children("*", "Label", true, false):
			if (label as Label).get_theme_font_size(&"font_size") < 24:
				_check(false, "%s: %s is smaller than 24 px" % [box_size, label.name])
		box.free()


## Holds the interact key for [param seconds] after asking to start the hold, then lets go.
func _hold_for(shop: Control, seconds: float) -> void:
	Input.action_press(&"interact")
	shop.start_purchase_hold()
	await create_timer(seconds).timeout
	Input.action_release(&"interact")
	await process_frame


func _open(parent: Node = null) -> Control:
	Input.action_release(&"interact")
	_purchases.clear()
	_holding_on_emit.clear()
	var shop: Control = (load(SHOP_PATH) as PackedScene).instantiate()
	shop.hold_seconds = HOLD
	(parent if parent != null else root as Node).add_child(shop)
	shop.purchase_requested.connect(func(id: StringName) -> void:
		_purchases.append(id)
		_holding_on_emit.append(shop.is_holding()))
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


func _short() -> Dictionary:
	var data := _snack()
	data["affordable"] = false
	return data


func _tower(locked: bool = false) -> Dictionary:
	return {"display_name": "Torre de prueba", "price": 9000, "level": 3, "min_stage": &"enterprise", "locked": locked}


func _settle() -> void:
	for i in 3:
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
