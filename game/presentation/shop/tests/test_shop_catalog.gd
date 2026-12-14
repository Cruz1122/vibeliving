extends SceneTree
## Headless tests for the retired shop catalog (shop_catalog.tscn, created by R1 in #249).
## By the user's decision there is no purchase menu: configure() shows a short notice with the
## shop name and emits close_requested by itself. R1's API stays.
## Run: godot --headless --path . -s res://game/presentation/shop/tests/test_shop_catalog.gd

const CATALOG_PATH := "res://game/presentation/shop/shop_catalog.tscn"

var _failures: int = 0
var _closes: int = 0


func _initialize() -> void:
	if not ResourceLoader.exists(CATALOG_PATH):
		printerr("  FAIL shop_catalog.tscn exists")
		quit(1)
		return
	await _test_no_menu()
	await _test_notice_and_auto_close()
	await _test_api_kept()
	await _test_configure_before_ready()
	if _failures == 0:
		print("test_shop_catalog: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_configure_before_ready() -> void:
	print("- configure() before the node is ready applies on _ready without crashing")
	_closes = 0
	var catalog: Control = (load(CATALOG_PATH) as PackedScene).instantiate()
	catalog.close_requested.connect(func() -> void: _closes += 1)
	catalog.configure(&"d2", "D2", _products())
	catalog.set_assets([] as Array[Dictionary], 100)
	root.add_child(catalog)
	await process_frame
	var notice: Label = catalog.get_node("%Notice")
	_check(notice.visible and notice.text == "Entra a D2 y acércate a un producto para comprarlo", "the pending notice shows on _ready (got '%s')" % notice.text)
	await create_timer(2.8).timeout
	_check(_closes == 1, "the pending notice also closes by itself")
	catalog.queue_free()
	await process_frame


func _products() -> Array[Dictionary]:
	return [{"id": &"chair", "display_name": "Silla", "price": 40, "description": "Silla.", "locked": false, "affordable": true}]


func _open(id: StringName, display_name: String) -> Control:
	_closes = 0
	var catalog: Control = (load(CATALOG_PATH) as PackedScene).instantiate()
	root.add_child(catalog)
	catalog.close_requested.connect(func() -> void: _closes += 1)
	await process_frame
	catalog.configure(id, display_name, _products())
	catalog.set_assets([] as Array[Dictionary], 100)
	await process_frame
	return catalog


func _test_no_menu() -> void:
	print("- no menu: no list, no buttons, no panel, no input taken")
	var catalog: Control = await _open(&"d2", "D2")
	var found: Array[String] = []
	var pending: Array[Node] = [catalog]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		if node is ItemList or node is BaseButton or node is PanelContainer or node is Panel:
			found.append(str(catalog.get_path_to(node)))
		if node is Control and node != catalog:
			_check((node as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE, "%s ignores the mouse" % node.name)
		pending.append_array(node.get_children())
	_check(found.is_empty(), "no list, button or panel %s" % [found])
	_check(catalog.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the root ignores the mouse")
	_check(catalog.get_viewport().gui_get_focus_owner() == null, "nothing grabs the focus")
	catalog.queue_free()
	await process_frame


func _test_notice_and_auto_close() -> void:
	print("- the notice names the shop and the catalog closes by itself")
	var catalog: Control = await _open(&"ntronix", "Ntronix")
	var notice: Label = catalog.get_node("%Notice")
	_check(notice.visible, "the notice is shown")
	_check(notice.text == "Entra a Ntronix y acércate a un producto para comprarlo", "the notice reads «%s»" % notice.text)
	_check(_closes == 0, "it does not close at once")
	await create_timer(1.5).timeout
	_check(_closes == 0 and notice.visible, "still shown at 1.5 s")
	await create_timer(1.3).timeout
	_check(_closes == 1, "close_requested emitted once by itself (%d)" % _closes)
	_check(not notice.visible, "the notice hides")
	catalog.queue_free()
	await process_frame


func _test_api_kept() -> void:
	print("- R1's calls keep working")
	var catalog: Control = await _open(&"d2", "D2")
	for method: String in ["configure", "set_products", "set_assets", "show_purchase_result", "show_sale_result"]:
		_check(catalog.has_method(method), "%s() is there" % method)
	for sig: String in ["purchase_requested", "sale_requested", "close_requested"]:
		_check(catalog.has_signal(sig), "signal %s is there" % sig)
	catalog.set_products([] as Array[Dictionary])
	catalog.show_purchase_result(&"chair", &"ok")
	catalog.show_sale_result(&"chair", &"ok")
	_check(catalog.get_notice_text().contains("D2"), "the no-op calls keep the notice")
	catalog.queue_free()
	await process_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
